"""Trace the light in the line room and pack it for the game.

Run wing_light.gd first to export the furnished room, then:

    python tools/station/wing_light.py --draft    # noisy, 4 minutes of processor time
    python tools/station/wing_light.py            # full quality, 33 minutes on four shared cores

Requires Mitsuba 3 (pip install mitsuba). Nothing here ships. The outputs are

    game/world/finishes/wing_field.png    the whole room, 5 cm cells
    game/world/finishes/wing_hue.png      colours of tubes and strip in it, 10 cm cells
    game/world/finishes/wing_faces.png    walls, floor and ceiling, 7.8 mm, board and
                                          console, 3.9 mm: four sources
    game/world/finishes/wing_tones.png    the same faces: colours of tubes and strip
    game/world/finishes/wing_shares.png   the same faces: how much of tubes and strip
                                          can be seen from there, and contact
    game/world/finishes/wing_view.png     what polished surfaces see of the room
    game/world/wing_scale.gdshaderinc     decoding constants, places of the lamps
    game/world/wing_leaves.gd             what leaves through the doorway
    tools/station/wing_lamps.json         the same for radiance.py

Four sources keep a layer each: the tubes under the ceiling, the lamps in the
hood over the board, the emergency lens, and the hall behind the doorway. Their
levels are not in here, see game/world/wing.gd.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import office_light as office
import radiance as hall
import wing_plan as plan
from radiance import FINISHES, ROOT, dr, mi

SOURCE = ROOT / 'build/station/wing.bin'
CACHE = ROOT / 'build/station/wing_cache.npz'
GREY = np.array([.2126, .7152, .0722])
LAYERS = ('tubes', 'strip', 'lens', 'hall')

# Radiance of the lamps in a level of one. A tube is darker towards its ends,
# and the older one has gone pink there.
COOL = np.array([.72, 1., .95])
STALE = np.array([.90, .95, .79]) * .66
BURNT = np.array([.90, .46, .36]) * .30
TUNGSTEN = np.array([1., .60, .26])
SOOT = [1., .96, .42, .90]			# What the glass of each lamp in the hood still lets out.
RED = np.array([1., .105, .022])
# The hall as one white screen in the doorway: the sky behind the glass of the
# front door, the lantern and what is left of the light from the dispatch room.
DUSK = np.array([.96, 1., 1.16])

# Linear colours of what stands in the room, for the light that it sends on.
PAINT = {
    # The shell: walls, floor, slab and what is built into them.
    'blocks': (.355, .315, .230), 'dado': (.056, .096, .084), 'lino': (.082, .070, .053), 'slab': (.186, .185, .178),
    'cove': (.020, .019, .017), 'frame': (.070, .096, .080), 'leaf': (.120, .062, .026), 'beam': (.080, .087, .075),
    'mortar': (.250, .225, .175), 'zinc': (.230, .238, .220), 'steel': (.26, .27, .25), 'tin': (.42, .43, .40),
    'brass': (.26, .17, .06), 'grip': (.36, .25, .11), 'iron': (.045, .052, .048), 'void': (.002, .002, .002),
    'stoved': (.600, .550, .410), 'urea': (.500, .435, .290), 'porcelain': (.680, .640, .530), 'hood': (.040, .057, .044),
    'lead': (.105, .108, .106), 'cloth': (.052, .034, .023), 'pvc': (.140, .143, .130), 'twine': (.270, .205, .115),
    'matting': (.028, .026, .022), 'prints': (.300, .270, .200), 'seal': (.012, .013, .012),
    'rubber': (.012, .013, .012), 'ivory': (.50, .46, .33), 'wine': (.15, .022, .014),
    # The equipment.
    'grille': (.085, .088, .080), 'arch': (.15, .13, .092), 'copper': (.30, .12, .05), 'oak': (.14, .075, .035),
    'coil': (.035, .032, .030), 'rack': (.098, .120, .098), 'kick': (.165, .175, .145), 'cabinet': (.120, .145, .128), 'tray': (.130, .140, .115),
    'shelf': (.034, .033, .025), 'ebonite': (.052, .052, .049), 'pitch': (.006, .005, .005), 'nickel': (.52, .48, .40), 'enamel': (.62, .59, .50), 'flex': (.012, .012, .011), 'strap_lead': (.20, .22, .23), 'salt': (.36, .40, .36), 'bulb': (.45, .42, .35), 'clear': (.09, .10, .09),
    'bottle': (.022, .062, .045), 'enamel_black': (.006, .006, .005), 'stick': (.14, .07, .030), 'rag': (.20, .16, .11), 'form': (.28, .23, .14),
    'strand': (.26, .21, .13), 'cord': (.15, .10, .07), 'paper': (.33, .28, .19), 'bakelite': (.016, .009, .006),
    'board': (.110, .118, .092), 'drums': (.09, .08, .05),
    'console': (.150, .140, .100), 'desk': (.092, .102, .083), 'chrome': (.36, .36, .33), 'pilots': (.10, .09, .07),
}

# One chart per plane, all from the hall side of the doorway to the far walls.
LOW = np.array([plan.SILL, 0., plan.NORTH])
HIGH = np.array([plan.EAST, plan.HEIGHT, plan.SOUTH])
LONG, DEEP = HIGH[0] - LOW[0], HIGH[2] - LOW[2]
DENSITY = 128
CHARTS = {
    'north': ((LONG, plan.HEIGHT), lambda u, v: (LOW[0] + u, plan.HEIGHT - v, plan.NORTH), (0, 0, -1), DENSITY, .012),
    'east': ((DEEP, plan.HEIGHT), lambda u, v: (plan.EAST, plan.HEIGHT - v, LOW[2] + u), (1, 0, 0), DENSITY, .012),
    'south': ((LONG, plan.HEIGHT), lambda u, v: (LOW[0] + u, plan.HEIGHT - v, plan.SOUTH), (0, 0, 1), DENSITY, .012),
    'west': ((DEEP, plan.HEIGHT), lambda u, v: (plan.WEST, plan.HEIGHT - v, LOW[2] + u), (-1, 0, 0), DENSITY, .012),
    'floor': ((LONG, DEEP), lambda u, v: (LOW[0] + u, 0., LOW[2] + v), (0, -1, 0), DENSITY, .016),
    'ceiling': ((LONG, DEEP), lambda u, v: (LOW[0] + u, plan.HEIGHT, LOW[2] + v), (0, 1, 0), DENSITY, .012),
}

def upright(middle, size, u, v):
    """Point u from the left and v from the top on the face of the console."""
    return tuple(middle[i] + (u - size[0] / 2 if i == 0 else 0.) + (size[1] / 2 - v) * plan.PANEL_UP[i] for i in range(3))


# What stands out there by less than the last number is part of the same chart.
CHARTS.update({
    'board': (plan.BOARD_SIZE, lambda u, v: (plan.BOARD[0], plan.BOARD[1] + plan.BOARD_SIZE[1] / 2 - v, plan.BOARD[2] - plan.BOARD_SIZE[0] / 2 + u), (1, 0, 0), 256, .062),
    'console': (plan.PANEL_SIZE, lambda u, v: upright(plan.PANEL, plan.PANEL_SIZE, u, v), tuple(-plan.PANEL_OUT), 256, .062),
    'racks': (plan.RACKS_SIZE, lambda u, v: (plan.RACKS[0] - plan.RACKS_SIZE[0] / 2 + u, plan.RACKS[1] + plan.RACKS_SIZE[1] / 2 - v, plan.RACKS[2]), (0, 0, 1), 112, .090),
})
ROWS = (('north', 'east'), ('south', 'west'), ('floor', 'ceiling'), ('board', ('console', 'racks')))
WEAR = 992, 1232			# wing_wear.png lies over the walls in the first three rows.
GUTTER = 2
ORIGIN, CELL, CELLS, COLUMNS = np.array([.86, -.02, 4.06]), .05, (80, 58, 80), 8

VIEW = np.array([2.72, 1.42, 6.02])
LEVELS = {'sharp': (256, 0., (0, 0)), 'satin': (128, .1225, (256, 0)), 'dull': (64, .3025, (256, 128))}
SHEET = (384, 256)

FINE = {'direct': 64, 'bounce': 256, 'coarse': 2.5, 'soft': 1.4, 'near': 48, 'far': 128, 'step': 1, 'contact': 64, 'view': 256}
DRAFT = {'direct': 16, 'bounce': 64, 'coarse': 5., 'soft': 1.5, 'near': 16, 'far': 40, 'step': 2, 'contact': 16, 'view': 48}
# The two weak layers have no edges that would need more.
CALM = {'lens': .5, 'hall': .5}


# The room is exposed for its lamps, and film would lose the corners. Let every
# surface but the sheet at the lamps send on a little more than its paint does.
FILL = 1.35


def colour(name, stock):
    if name in PAINT:
        tone = PAINT[name]
    else:
        tone = hall.finish(name, stock)
    return tone if name == 'stoved' else tuple(min(.78, v * FILL) for v in tone)


def lamps():
    """Every glowing part as (layer, start, end, radius, radiance)."""
    out = []
    for ends, body, share in ((plan.NEW, COOL, .0), (plan.OLD, STALE, 1.)):
        at = np.array([0., .035, .085, .17, .83, .915, .965, 1.])
        for a, b in zip(at[:-1], at[1:]):
            near = min(.5 * (a + b), 1. - .5 * (a + b))
            burnt = np.exp(-near / .045)
            tone = body * (1. - .55 * burnt) if not share else body * (1. - burnt) + BURNT * burnt
            out.append(('tubes', ends[0] + (ends[1] - ends[0]) * a, ends[0] + (ends[1] - ends[0]) * b, plan.TUBE, tone))
    for z, clear in zip(plan.ROW, SOOT):
        a = np.array([plan.LAMP_AT[0], plan.LAMP_AT[1], z - plan.LAMP[1]])
        out.append(('strip', a, a + [0., 0., 2 * plan.LAMP[1]], plan.LAMP[0], TUNGSTEN * clear))
    return out


# White sheet right beside the lamps. It is small, far brighter than anything else
# and hardly ever met by chance, so it is measured first and then counts as a lamp.
MIRROR = {'tubes': lambda x: x < 3.6, 'strip': lambda x: x > 3.6}


class Wing(office.Room):
    """The furnished line room with exactly one group of sources switched on."""

    BATCH = 3_000_000

    def __init__(self, layer, folder, depth=7):
        self.layer, self.folder = layer, folder
        scene, sheet = {'type': 'scene'}, None
        for index, (name, points, stock) in enumerate(hall.read(SOURCE)):
            parts = [points]
            if name == 'stoved' and layer in MIRROR:
                near = np.repeat(MIRROR[layer](points.reshape(-1, 3, 3)[..., 0].mean(1)), 3)
                parts, sheet = [points[~near]], (f'part{index}n', points[near], colour(name, stock))
                scene[sheet[0]] = self.part(*sheet)
            for k, part in enumerate(parts):
                scene[f'part{index}{k}'] = self.part(f'part{index}{k}', part, colour(name, stock))
        glow = lambda v: {'type': 'area', 'radiance': {'type': 'rgb', 'value': [float(x) for x in v]}}
        for index, (group, a, b, radius, tone) in enumerate(lamps()):
            if group == layer:
                scene[f'lamp{index}'] = {'type': 'cylinder', 'p0': [float(v) for v in a], 'p1': [float(v) for v in b],
                                         'radius': float(radius), 'emitter': glow(tone)}
        if layer == 'lens':
            scene['lens'] = {'type': 'sphere', 'center': [float(v) for v in plan.LENS], 'radius': .030, 'emitter': glow(RED)}
        if layer == 'hall':
            pose = mi.ScalarTransform4f().translate([plan.SILL - .04, plan.LINTEL / 2, (plan.NEAR + plan.FAR) / 2]).rotate([0, 1, 0], 90.)
            scene['door'] = {'type': 'rectangle', 'emitter': glow(DUSK),
                             'to_world': pose.scale([(plan.FAR - plan.NEAR) / 2, plan.LINTEL / 2, 1.])}
        self.scene, self.lit, self.sheet = mi.load_dict(scene), None, None
        self.lamps = [lamp[1:] for lamp in lamps() if lamp[0] == layer]
        self.shell = scene
        self.paths = mi.load_dict({'type': 'path', 'max_depth': depth, 'hide_emitters': True})
        self.direct, self.seed, self.weight = True, 1, GREY
        if sheet:
            del (rest := dict(scene))[sheet[0]]
            self.lit = mi.load_dict({**rest, **self.shine(*sheet)})

    def part(self, name, points, tone):
        """One finish of the room."""
        mesh = mi.Mesh(name, len(points), len(points) // 3)
        data = mi.traverse(mesh)
        data['vertex_positions'] = np.ravel(points.astype('f4'))
        data['faces'] = np.arange(len(points), dtype='u4')
        data.update()
        path = f'{self.folder}/{self.layer}_{name}.ply'
        mesh.write_ply(path)
        return {'type': 'ply', 'filename': path, 'face_normals': True, 'bsdf': {'type': 'twosided', 'inner': {'type': 'diffuse', 'reflectance': {
            'type': 'rgb', 'value': [float(v) for v in tone]}}}}

    def shine(self, name, points, tone, spots=24, steps=40):
        """The same sheet as lamps: every triangle with what it gives off, all
        bounces included. Triangles that are about as bright share one."""
        tri = points.reshape(-1, 3, 3).astype('f8')
        normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        size = np.linalg.norm(normal, axis=1, keepdims=True)
        normal = np.repeat(normal / np.maximum(size, 1e-12), spots, 0)
        a, b = np.random.default_rng(3).random((2, len(tri), spots, 1))
        a, b = np.where(a + b > 1., 1. - a, a), np.where(a + b > 1., 1. - b, b)
        at = (tri[:, None, 0] + a * (tri[:, None, 1] - tri[:, None, 0]) + b * (tri[:, None, 2] - tri[:, None, 0])).reshape(-1, 3)
        light, _ = office.Room.face(self, at + normal * 1e-4, normal, 16, 64)
        light = light.reshape(len(tri), spots, 3).mean(1) * np.array(tone)
        power = grey(light) * size[:, 0]
        # In the order of their places, so that even steps spread over them.
        row = np.argsort(tri.mean(1) @ np.array([1., .1, 1.]))
        row = row[power[row] > 0.]
        self.sheet = tri[row], normal[::spots][row], light[row], .5 * size[row, 0], np.cumsum(power[row]) / power[row].sum()
        order = np.argsort(grey(light))
        step = np.minimum((np.cumsum(power[order]) / power.sum() * steps).astype(int), steps - 1)
        out = {}
        for k in np.unique(step):
            own = order[step == k]
            own = own[size[own, 0] > 1e-10]
            if not len(own): continue
            mean = np.average(light[own], 0, size[own, 0])
            made = self.part(f'{name}_{k}', tri[own].reshape(-1, 3), (0., 0., 0.))
            made['emitter'] = {'type': 'area', 'radiance': {'type': 'rgb', 'value': [float(v) for v in mean]}, 'sampling_weight': 12. / steps}
            out[f'{name}_{k}'] = made
        return out

    def bright(self, sample, *args):
        """Sample the room with that sheet among the lamps."""
        if not self.lit: return sample(self, *args)
        plain, self.scene = self.scene, self.lit
        value = sample(self, *args)
        self.scene = plain
        return value

    def spots(self, points, count, sheet=False):
        """Even steps along the lamps, or over the sheet beside them. Yields the way
        to each spot, its light times the angle it covers, and whether it is seen."""
        random = np.random.default_rng(self.seed)
        self.seed += 1
        shift = random.random((2, len(points)))
        for step in range(count):
            # Every point takes other steps, and no two of its steps are close.
            u = (step + (shift[0] + step * .618034) % 1.) / count
            v = (shift[1] + step * .754878) % 1.
            if sheet:
                tri, normal, light, size, sums = self.sheet
                k = np.minimum(np.searchsorted(sums, u), len(sums) - 1)
                w = random.random(len(points))
                v, w = np.where(v + w > 1., 1. - v, v)[:, None], np.where(v + w > 1., 1. - w, w)[:, None]
                spot = tri[k, 0] + v * (tri[k, 1] - tri[k, 0]) + w * (tri[k, 2] - tri[k, 0])
                share = np.diff(sums, prepend=0.)[k]
                way = spot - points
                far = np.linalg.norm(way, axis=1)
                way /= far[:, None]
                value = light[k] * (size[k] / share * np.maximum(-(way * normal[k]).sum(1), 0.) / far**2 / count)[:, None]
                short = np.full(len(points), 1e-3)
            elif self.lamps:
                a, b, radius, tone = (np.array(v) for v in zip(*self.lamps))
                size = np.linalg.norm(b - a, axis=1)
                ends = np.cumsum(size)
                k = np.minimum(np.searchsorted(ends, u * ends[-1]), len(ends) - 1)
                along = (b[k] - a[k]) / size[k, None]
                spot = a[k] + along * (u * ends[-1] - ends[k] + size[k])[:, None]
                way = spot - points
                far = np.linalg.norm(way, axis=1)
                across = np.cross(way, along)
                sine = np.linalg.norm(across, axis=1)
                spot = spot + across / np.maximum(sine, 1e-9)[:, None] * ((v - .5) * 1.9 * radius[k])[:, None]
                value = tone[k] * (2. * radius[k] * ends[-1] / count * (sine / far) / far**2)[:, None]
                way = spot - points
                far = np.linalg.norm(way, axis=1)
                way /= far[:, None]
                # Seen at an angle, more of the tube lies in front of its middle.
                short = 1.1 * radius[k] / np.maximum(np.linalg.norm(np.cross(way, along), axis=1), .05)
            elif self.layer == 'lens':
                way = np.array(plan.LENS) - points
                far = np.linalg.norm(way, axis=1)
                one = np.cross(way, [.31, .95, .02])
                one /= np.linalg.norm(one, axis=1)[:, None]
                two = np.cross(way, one) / far[:, None]
                spot = np.array(plan.LENS) + .030 * np.sqrt(u)[:, None] * (np.cos(2. * np.pi * v)[:, None] * one + np.sin(2. * np.pi * v)[:, None] * two)
                value = RED * (np.pi * .030**2 / far**2 / count)[:, None]
                way = spot - points
                far = np.linalg.norm(way, axis=1)
                way /= far[:, None]
                short = np.full(len(points), .036)
            else:
                spot = np.stack([np.full(len(points), plan.SILL - .04), plan.LINTEL * u, plan.NEAR + (plan.FAR - plan.NEAR) * v], 1)
                way = spot - points
                far = np.linalg.norm(way, axis=1)
                way /= far[:, None]
                value = DUSK * (plan.LINTEL * (plan.FAR - plan.NEAR) * np.maximum(-way[:, 0], 0.) / far**2 / count)[:, None]
                short = np.full(len(points), 1e-3)
            ray = mi.Ray3f(self._load(points), self._load(way), mi.Float((far - short).astype('f4')), 0., [])
            yield way, value, ~np.array(self.scene.ray_test(ray))

    def struck(self, points, normals, count, sheet=False):
        """What a white patch gets straight from the lamps, and how much of them it sees."""
        light, seen = np.zeros((len(points), 3)), np.zeros(len(points))
        for way, value, clear in self.spots(points + normals * 2e-4, count, sheet):
            facing = (way * normals).sum(1)
            clear = clear & (facing > 0.)
            light += value * (np.where(clear, facing, 0.) / np.pi)[:, None]
            seen += clear / count
        return light, seen

    def face(self, points, normals, direct, indirect):
        light, seen = np.zeros((len(points), 3)), np.zeros(len(points))
        if direct:
            light, seen = self.struck(points, normals, direct)
            if self.sheet: light += self.struck(points, normals, direct, True)[0]
        if indirect: light += self.bright(office.Room.face, points, normals, 0, indirect)[0]
        return light, seen

    def cells(self, points, direct, indirect):
        mean, moment = self.bright(office.Room.cells, points, 0, indirect)
        for sheet in (False, True) if self.sheet else (False,):
            for way, value, clear in self.spots(points, direct, sheet):
                value = value * (clear / (4. * np.pi))[:, None]
                mean += value
                moment += way * grey(value)[:, None]
        return mean, moment

    def picture(self, center, size, samples):
        """What stands around that place. The lamps are drawn by the shader."""
        lens = mi.load_dict({'type': 'path', 'max_depth': 6, 'hide_emitters': self.layer in ('tubes', 'strip')})
        total, rounds = np.zeros((size * size, 3)), max(1, samples // 16)
        random = np.random.default_rng(7)
        for turn in range(rounds):
            jitter = random.random((size, size, 16, 2))
            y, x = np.mgrid[:size, :size]
            d = office.unfold((x[..., None] + jitter[..., 0]) / size, (y[..., None] + jitter[..., 1]) / size).reshape(-1, 3)
            sampler = mi.load_dict({'type': 'independent'})
            sampler.seed(1000 + turn, len(d))
            ray = mi.Ray3f(mi.Point3f(*[float(v) for v in center]), mi.Vector3f(*d.T.astype('f4')))
            value, _, _ = lens.sample(self.scene, sampler, mi.RayDifferential3f(ray))
            value = dr.select(dr.isfinite(value), value, 0.)
            dr.eval(value)
            total += np.stack([np.array(v, dtype='float64') for v in value], -1).reshape(size * size, 16, 3).mean(1) / rounds
        return total.reshape(size, size, 3)


def grey(value):
    return value @ GREY


def tones(value):
    """Red and blue share of a colour, square rooted so that a weak blue survives."""
    total = np.maximum(value.sum(-1), 1e-12)
    return np.sqrt(np.clip(value[..., [0, 2]] / total[..., None], 0., 1.))


def bake_faces(room, faces, dose, only=()):
    layer, calm = room.layer, CALM.get(room.layer, 1.)
    for name, (_, _, _, density, _) in CHARTS.items():
        if only and name not in only: continue
        start = time.time()
        points, normals, valid = office.receivers(room, name, density)
        light, seen = room.struck(points, normals, int(dose['direct'] * calm))
        light, seen = light.reshape(*valid.shape, 3), seen.reshape(valid.shape)
        light = office.smooth(light, valid, .55 if dose is FINE else .8)
        if room.sheet:
            # The sheet is a hand wide. Its shadows are never sharp.
            wide, _ = room.struck(points, normals, int(dose['direct'] * calm), True)
            light += office.smooth(wide.reshape(*valid.shape, 3), valid, 1.8 if dose is FINE else 3.)
        points, normals, rough = office.receivers(room, name, density / dose['coarse'])
        bounce, _ = room.face(points, normals, 0, int(dose['bounce'] * calm))
        bounce = office.enlarge(office.smooth(bounce.reshape(*rough.shape, 3), rough, dose['soft']), valid.shape)
        faces[layer, name] = (light + bounce).astype('f4')
        faces[layer + '_seen', name] = office.smooth(seen, valid, .9).astype('f4')
        if layer == 'tubes':
            points, normals, valid = office.receivers(room, name, density / 2)
            shut = room.contact(points, normals, reach=.30, rays=dose['contact'])
            faces['contact', name] = office.smooth(shut.reshape(valid.shape), valid, .7).astype('f4')
        print(f'  {layer:6} {name:8} {time.time() - start:5.1f} s  median {np.median(grey(faces[layer, name])):.2e}', flush=True)


def bake_cells(room, cells, dose):
    layer, start, calm = room.layer, time.time(), CALM.get(room.layer, 1.)
    step = dose['step']
    nx, ny, nz = [n // step for n in CELLS]
    z, y, x = np.mgrid[:nz, :ny, :nx]
    points = (np.stack([x, y, z], -1).reshape(-1, 3) + .5) * CELL * step + ORIGIN
    mean, moment = room.cells(points, int(dose['near'] * calm), int(dose['far'] * calm))
    buried = room.buried(points).reshape(nz, ny, nx)
    mean, moment = mean.reshape(nz, ny, nx, 3), moment.reshape(nz, ny, nx, 3)
    free = (~buried).astype('float64')
    share = ndimage.gaussian_filter(free, .55) + 1e-9
    _, index = ndimage.distance_transform_edt(buried, return_indices=True)

    def clean(v):
        out = np.stack([(ndimage.gaussian_filter(v[..., i] * free, .55) / share)[tuple(index)] for i in range(3)], -1)
        if step > 1:
            grid = [(np.arange(n) + .5) / step - .5 for n in (CELLS[2], CELLS[1], CELLS[0])]
            grid = np.stack(np.meshgrid(*grid, indexing='ij'))
            out = np.stack([ndimage.map_coordinates(out[..., i], grid, order=1, mode='nearest') for i in range(3)], -1)
        return out.astype('f4')

    cells[layer] = (clean(mean), clean(moment))
    print(f'  {layer:6} cells    {time.time() - start:5.1f} s  buried {buried.mean():.2f}  median {np.median(grey(mean)):.2e}', flush=True)


def bake_view(room, views, dose):
    start = time.time()
    picture = room.picture(VIEW, 256, dose['view'])
    mean, moment = room.cells(VIEW[None], 1 << 14, 1 << (18 if dose is DRAFT else 20))
    views[room.layer] = (picture.astype('f4'), mean[0], moment[0])
    print(f'  {room.layer:6} view     {time.time() - start:5.1f} s  brightest {picture.max():.3f}', flush=True)


def bake_leaves(room, leaves, dose):
    """The light that goes out to the hall, as the radiance of a screen in the
    doorway that would send the same through it, and where in it that comes from."""
    size = (24, 11)
    y, z = np.mgrid[:size[0], :size[1]]
    y, z = (y.ravel() + .5) / size[0] * plan.LINTEL, plan.NEAR + (z.ravel() + .5) / size[1] * (plan.FAR - plan.NEAR)
    points = np.stack([np.full(len(y), plan.SILL - .01), y, z], 1)
    light, _ = room.face(points, np.broadcast_to([1., 0., 0.], points.shape), 512, 512 if dose is DRAFT else 4096)
    leaves[room.layer] = light.reshape(*size, 3)


def encode(value, scale):
    return office.encode(value, scale)


def vector(values):
    text = [f'{v:.7g}' for v in values]
    return ','.join(v if '.' in v or 'e' in v else v + '.' for v in text)


def pack(faces, cells, views, leaves):
    plain = lambda v: np.clip(v * 255. + .5, 0, 255).astype('uint8')
    # Reflections ---------------------------------------------------------
    sheet, brightest, mean_seen, lean_seen = np.zeros((SHEET[1], SHEET[0], 4), 'uint8'), [], [], []
    for i, layer in enumerate(LAYERS):
        picture, mean, moment = views[layer]
        tiles = {k: grey(office.gloss(picture, size, width)) for k, (size, width, _) in LEVELS.items()}
        brightest.append(max(float(v.max()) for v in tiles.values()))
        for k, (size, _, (x, y)) in LEVELS.items():
            sheet[y:y + size, x:x + size, i] = encode(tiles[k], brightest[-1])
        # The picture has no lamps in it. Compare it with the light around it.
        mean_seen.append(max(float(grey(mean)), 1e-9))
        lean_seen.append(moment / mean_seen[-1])
    lean_seen = np.array(lean_seen)
    Image.fromarray(sheet, 'RGBA').save(FINISHES / 'wing_view.png', optimize=True)
    # Volume --------------------------------------------------------------
    nx, ny, nz = CELLS
    block, field = np.zeros((nz, ny, nx * 4, 4), 'uint8'), []
    for i, layer in enumerate(LAYERS):
        mean, moment = cells[layer]
        mean = grey(mean)
        field.append(float(np.quantile(mean, .9997)))
        lean = np.clip(moment / np.maximum(mean, 1e-9)[..., None], -1., 1.)
        into = np.s_[:, :, i * nx:(i + 1) * nx]
        block[into][..., :3] = np.clip((lean * .5 + .5) * 255. + .5, 0, 255)
        block[into][..., 3] = encode(mean, field[-1])

    def slices(block, columns):
        depth, high, wide, _ = block.shape
        assert depth % columns == 0
        return block.reshape(depth // columns, columns, high, wide, 4).transpose(0, 2, 1, 3, 4).reshape(depth // columns * high, columns * wide, 4)

    Image.fromarray(slices(block, COLUMNS), 'RGBA').save(FINISHES / 'wing_field.png', optimize=True)
    halve = lambda v: v.reshape(nz // 2, 2, ny // 2, 2, nx // 2, 2, 3).mean((1, 3, 5))
    hue = np.concatenate([tones(halve(cells[k][0])) for k in ('tubes', 'strip')], -1)
    Image.fromarray(slices(plain(hue), COLUMNS), 'RGBA').save(FINISHES / 'wing_hue.png', optimize=True)
    # Faces ---------------------------------------------------------------
    place, y = {}, GUTTER
    shape = {k: faces['tubes', k].shape[1::-1] for k in CHARTS}
    even = {k: tuple(2 * -(-v // 2) for v in shape[k]) for k in shape}
    for row in ROWS:
        x, low = GUTTER, y
        for stack in row:
            down, stack = y, (stack,) if isinstance(stack, str) else stack
            for k in stack:
                place[k] = (x, down)
                down += even[k][1] + 2 * GUTTER
            x += max(even[k][0] for k in stack) + 2 * GUTTER
            low = max(low, down)
        y = low
    width = 8 * -(-(max(place[k][0] + shape[k][0] for k in shape) + GUTTER) // 8)
    height = 8 * -(-(max(place[k][1] + shape[k][1] for k in shape) + GUTTER) // 8)
    sheets = {'wing_faces': np.zeros((height, width, 4), 'uint8'), 'wing_tones': np.zeros((height // 2, width // 2, 4), 'uint8'),
              'wing_shares': np.zeros((height // 2, width // 2, 4), 'uint8')}

    def store(sheet, channel, name, image):
        part = 1 if sheet == 'wing_faces' else 2
        size = [round(v / part) for v in shape[name][::-1]]
        if image.shape != tuple(size):
            image = office.enlarge(ndimage.uniform_filter(image, part)[..., None], size)[..., 0]
        rim = GUTTER // part
        padded = np.pad(image, ((rim, rim + 1), (rim, rim + 1)), mode='edge')
        x, y = place[name][0] // part - rim, place[name][1] // part - rim
        into = sheets[sheet][y:y + padded.shape[0], x:x + padded.shape[1], channel]
        into[...] = padded[:into.shape[0], :into.shape[1]]

    # The board hangs right under its lamps. Put on one scale with it, the walls
    # would keep too few steps.
    near = [k for row in ROWS[3:] for stack in row for k in ((stack,) if isinstance(stack, str) else stack)]
    peak = lambda names: [float(np.quantile(np.concatenate([grey(faces[k, n]).ravel() for n in names]), .9997)) for k in LAYERS]
    scale, close = peak([k for k in CHARTS if k not in near]), peak(near)
    for name in CHARTS:
        for i, layer in enumerate(LAYERS):
            store('wing_faces', i, name, encode(grey(faces[layer, name]), (close if name in near else scale)[i]))
        for i, layer in enumerate(('tubes', 'strip')):
            soft = np.stack([ndimage.gaussian_filter(faces[layer, name][..., c], 2.5, mode='nearest') for c in range(3)], -1)
            for c in range(2):
                store('wing_tones', 2 * i + c, name, plain(tones(soft)[..., c]).astype('float64'))
            store('wing_shares', i, name, plain(faces[layer + '_seen', name]).astype('float64'))
        store('wing_shares', 2, name, plain(faces['contact', name]).astype('float64'))
        store('wing_shares', 3, name, np.full(faces['contact', name].shape, 255.))
    for key, sheet in sheets.items():
        Image.fromarray(sheet, 'RGBA').save(FINISHES / f'{key}.png', optimize=True)
    # Numbers -------------------------------------------------------------
    unit = lambda v: v / (v @ GREY)
    burn = lambda group: [(np.linalg.norm(b - a), tone) for g, a, b, _, tone in lamps() if g == group]
    new, old = burn('tubes')[:7], burn('tubes')[7:]
    average = lambda parts: sum(s * t for s, t in parts) / sum(s for s, _ in parts)
    row = burn('strip')
    from_, to = plan.ROW[0] - plan.LAMP[1], plan.ROW[-1] + plan.LAMP[1]
    glow = sum(s * t for s, t in row) / (to - from_)
    charts = '\n'.join(f'const vec4 WING_{k.upper()} = vec4({vector([place[k][0] / width, place[k][1] / height, shape[k][0] / width, shape[k][1] / height])});' for k in CHARTS)
    tiles = '\n'.join(f'const vec3 WING_{k.upper()} = vec3({vector([*at, size])});' for k, (size, _, at) in LEVELS.items())
    (ROOT / 'game/world/wing_scale.gdshaderinc').write_text(f'''// Written by tools/station/wing_light.py with the maps that it describes.
const vec3 WING_LOW = vec3({vector(LOW)});
const vec3 WING_HIGH = vec3({vector(HIGH)});
const vec2 WING_WALLS = vec2({vector([plan.WEST, plan.NORTH])});	// West and north wall.
const vec3 WING_ORIGIN = vec3({vector(ORIGIN)});
const vec3 WING_SPAN = vec3({vector(np.array(CELLS) * CELL)});
const vec3 WING_CELLS = vec3({vector(CELLS)});
const vec4 WING_FIELD_SCALE = vec4({vector(field)});
const vec4 WING_FACE_SCALE = vec4({vector(scale)});
const vec4 WING_NEAR_SCALE = vec4({vector(close)});		// For the charts below this height in the sheet.
const float WING_NEAR = {vector([(min(place[k][1] for k in near) - GUTTER) / height])};
// Offset and size of each chart in the three face sheets, and how those places
// are found in the sheet with the wear of the walls.
{charts}
const vec2 WING_WEAR = vec2({vector([width / WEAR[0], height / WEAR[1]])});
// Middle and size of the board, of the face of the console and of the terminal
// frame. WING_PANEL_UP is the upward edge of the console's face, in y and z.
const vec3 WING_BOARD_AT = vec3({vector(plan.BOARD)});
const vec2 WING_BOARD_SIZE = vec2({vector(plan.BOARD_SIZE)});
const vec3 WING_PANEL = vec3({vector(plan.PANEL)});
const vec2 WING_PANEL_SIZE = vec2({vector(plan.PANEL_SIZE)});
const vec2 WING_PANEL_UP = vec2({vector(plan.PANEL_UP[1:])});
const vec3 WING_RACKS_AT = vec3({vector(plan.RACKS)});
const vec2 WING_RACKS_SIZE = vec2({vector(plan.RACKS_SIZE)});
// The lamps, for their highlights: both tubes, then the row in the hood. The
// colours are radiances in a level of one.
const vec3 WING_TUBE_A = vec3({vector(plan.NEW[0])});
const vec3 WING_TUBE_B = vec3({vector(plan.NEW[1])});
const vec3 WING_TUBE_C = vec3({vector(plan.OLD[0])});
const vec3 WING_TUBE_D = vec3({vector(plan.OLD[1])});
const float WING_TUBE_RADIUS = {vector([plan.TUBE])};
const vec3 WING_TUBE_NEW = vec3({vector(average(new))});
const vec3 WING_TUBE_OLD = vec3({vector(average(old))});
const vec3 WING_ROW_A = vec3({vector([*plan.LAMP_AT, from_])});
const vec3 WING_ROW_B = vec3({vector([*plan.LAMP_AT, to])});
const float WING_ROW_RADIUS = {vector([plan.LAMP[0]])};
const vec3 WING_ROW = vec3({vector(glow)});
const vec3 WING_DUE = vec3({vector([grey(average(new)), grey(average(old)), grey(glow)])});
// Colours of the two weak sources.
const vec3 WING_LENS = vec3({vector(unit(RED))});
const vec3 WING_HALL = vec3({vector(unit(DUSK))});
// The pictures for reflections: where they were taken, the brightest value of
// each source, and the mean and the lean of its light at that place.
const vec3 WING_VIEW = vec3({vector(VIEW)});
const vec2 WING_VIEW_SHEET = vec2({vector(SHEET)});
{tiles}
const vec4 WING_VIEW_SCALE = vec4({vector(brightest)});
const vec4 WING_VIEW_MEAN = vec4({vector(mean_seen)});
const vec4 WING_VIEW_X = vec4({vector(lean_seen[:, 0])});
const vec4 WING_VIEW_Y = vec4({vector(lean_seen[:, 1])});
const vec4 WING_VIEW_Z = vec4({vector(lean_seen[:, 2])});
''')
    report(leaves)
    for key in ('wing_field', 'wing_hue', *sheets, 'wing_view'):
        print(f'  {key}.png {(FINISHES / (key + ".png")).stat().st_size / 1e6:.2f} MB')


def levels():
    """The levels of the lamps, straight from the script that sets them."""
    text = (ROOT / 'game/world/wing.gd').read_text()
    pick = lambda name: [float(v) for v in re.search(rf'const {name} := (?:Vector2\()?([-\d.,]+)', text)[1].strip(',').split(',')]
    return {'tubes': pick('TUBES') + [0.], 'strip': pick('STRIP'), 'lens': pick('LENS')}


def report(leaves):
    """What the lamps of this room send into the hall."""
    table, unit = {}, {}
    for layer in ('tubes', 'strip', 'lens'):
        light = leaves[layer]
        unit[layer] = float(grey(light).mean())
        high = grey(light).mean(1)
        table[layer] = {'colour': [round(float(v), 4) for v in light.mean((0, 1)) / max(unit[layer], 1e-12)],
                        'mains': round(unit[layer] * levels()[layer][0], 6), 'battery': round(unit[layer] * levels()[layer][1], 6),
                        'by_height': [round(float(v), 3) for v in high.reshape(6, -1).mean(1) / max(unit[layer], 1e-12)]}
    (ROOT / 'tools/station/wing_lamps.json').write_text(json.dumps({
        'what': 'Radiance of a white screen in the doorway of the line room (x .92, z 5.16 to 6.10, y 0 to 2.15) that sends the '
                'same light into the hall as the lamps behind it. by_height goes from the sill to the lintel. The tubes burn with '
                'the wall switch and the mains, strip and lens on either supply. wing_light.py writes this file.',
        'lamps': table}, indent=1) + '\n')
    (ROOT / 'game/world/wing_leaves.gd').write_text(f'''extends RefCounted
## Written by tools/station/wing_light.py together with the maps.
const TUBES := {unit['tubes']:.6f}
const STRIP := {unit['strip']:.6f}
const LENS := {unit['lens']:.6f}
''')
    print('  leaves', {k: (v['mains'], v['battery']) for k, v in table.items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--draft', action='store_true')
    parser.add_argument('--layers', default=','.join(LAYERS), help='trace only these again')
    parser.add_argument('--only', choices=['faces', 'cells', 'views'])
    parser.add_argument('--charts', default='', help='with --only faces: trace only these again')
    parser.add_argument('--pack', action='store_true', help='write the maps from the last bake')
    parser.add_argument('--threads', type=int, default=2)
    args = parser.parse_args()
    if not SOURCE.exists():
        sys.exit('Export the room first: godot --headless --path game -s ../tools/station/wing_light.gd')
    dr.set_thread_count(args.threads)
    office.CHARTS, office.GUTTER = CHARTS, GUTTER
    faces, cells, views, leaves = {}, {}, {}, {}
    if CACHE.exists():
        kept = np.load(CACHE, allow_pickle=True)
        faces, cells, views, leaves = (kept[k].item() for k in ('faces', 'cells', 'views', 'leaves'))
    dose = DRAFT if args.draft else FINE
    if not args.pack:
        with tempfile.TemporaryDirectory() as folder:
            for layer in args.layers.split(','):
                start = time.time()
                room = Wing(layer, folder)
                if args.only in (None, 'faces'):
                    bake_faces(room, faces, dose, args.charts.split(',') if args.charts else ())
                    bake_leaves(room, leaves, dose)
                if args.only in (None, 'cells'):
                    bake_cells(room, cells, dose)
                if args.only in (None, 'views'):
                    bake_view(room, views, dose)
                # Keep finished layers if a later one is interrupted.
                np.savez(CACHE, **{k: np.array(v, dtype=object) for k, v in
                                   {'faces': faces, 'cells': cells, 'views': views, 'leaves': leaves}.items()})
                print(f'{layer} {time.time() - start:.0f} s', flush=True)
    pack(faces, cells, views, leaves)


if __name__ == '__main__':
    main()
