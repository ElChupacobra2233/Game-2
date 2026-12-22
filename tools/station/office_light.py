"""Trace the light in the dispatch room and pack it for the game.

Run office_light.gd first to export the furnished room, then:

    python tools/station/office_light.py            # full quality
    python tools/station/office_light.py --draft    # noisier, a few minutes

Requires Mitsuba 3 (pip install mitsuba). Nothing here ships. The outputs are

    game/world/finishes/room_field.png    the whole room, 6 cm cells
    game/world/finishes/room_desk.png     on and above the desk, 2 cm cells
    game/world/finishes/room_faces.png    walls, floor, ceiling and desk top: lamp
    game/world/finishes/room_shares.png   the same faces: tubes, sky, exit, beacon
    game/world/finishes/room_small.png    the same faces: screens, contact, views
    game/world/finishes/room_view.png     what polished surfaces see of the room
    game/world/room_scale.gdshaderinc     decoding constants

Every source keeps its own layer. The bulb of the desk lamp is the exception:
its direct light needs live shadows of hands and handsets, so the game draws it
and only the light that has already touched something is stored here.
"""
from __future__ import annotations

import argparse
import sys
import tempfile
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import radiance as hall
from quiet import quiet
from radiance import FINISHES, ROOT, dr, mi

SOURCE = ROOT / 'build/station/office.bin'
CACHE = ROOT / 'build/station/office_cache.npz'

BULB = np.array([.485, 1.1032, -.149])
WEST, EAST, NORTH, SOUTH, HEIGHT = -3.7, 3.7, -1.7, 4., 2.85
DESK = (-1.32, 1.32, -.525, .535, .7602)

# Linear diffuse colours on and around the desk. The rest of the room takes
# its colours from the finishes, averaged, exactly as the south hall does.
PAINT = {
    'desk_RedLacquer': (.27, .022, .014), 'desk_RedBed': (.27, .022, .014), 'desk_RedKeys': (.42, .37, .27),
    'desk_RedCable': (.22, .014, .010), 'desk_IvoryResin': (.47, .39, .27), 'desk_IvoryCable': (.42, .33, .20),
    'desk_IvoryBed': (.40, .33, .22), 'desk_DialPad': (.05, .047, .045), 'desk_Case': (.40, .33, .23),
    'desk_CaseDark': (.20, .15, .09), 'desk_Keytops': (.38, .31, .21), 'desk_Enamel': (.10, .095, .08),
    'desk_Metal': (.22, .21, .19), 'desk_Chrome': (.38, .37, .35), 'desk_Rubber': (.022, .021, .020),
    'desk_Ink': (.03, .03, .03), 'desk_Gloss': (.10, .05, .03), 'desk_Iron': (.055, .05, .04),
    'desk_Rim': (.15, .12, .08), 'desk_Atlas': (.25, .23, .18), 'desk_Wood': (.17, .088, .045),
    'desk_Photo': (.2, .2, .19), 'desk_Duty': (.50, .45, .35), 'desk_Transfer': (.50, .30, .03),
    'desk_shader_field': (.33, .33, .22), 'desk_plain_RawEdge': (.4, .32, .2), 'desk_Brass': (.35, .24, .09),
    'desk_Bronze': (.2, .13, .06), 'desk_Edge': (.3, .2, .08), 'desk_Japan': (.04, .045, .04),
    'desk_Steel': (.33, .32, .30), 'desk_Reflector': (.72, .66, .54), 'desk_Ceramic': (.52, .47, .38),
    'desk_Live': (.1, .05, .02), 'desk_DialWindow': (.03, .03, .03), 'desk_Frequency': (.03, .03, .03),
    'desk_KitWindow': (.03, .03, .03), 'desk_Meter': (.2, .18, .14), 'desk_RadioGuide': (.2, .18, .14),
    'desk_RadioInk': (.3, .27, .2), 'desk_Terminal': (.02, .018, .015), 'desk_Brew': (.02, .01, .005),
    'cart_Case': (.18, .17, .14), 'cart_Enamel': (.25, .25, .22), 'cart_Rail': (.2, .19, .17),
    'cart_Rubber': (.02, .02, .02), 'cart_Steel': (.3, .29, .27), 'cart_Video': (.03, .03, .03),
    'chair_CountySeat': (.06, .05, .045), 'shader_visitor': (.06, .055, .05), 'shader_brewer': (.12, .12, .12),
    'shader_room_hardware': (.14, .14, .12),
}
CLEAR = {'shader_dial_glass', 'shader_carafe', 'desk_Opal'}
SHARED = {'plaster', 'panel', 'hall', 'iron', 'oak', 'trim', 'strap', 'acoustic'}

# Meshes that glow in each layer, with a relative strength. The exit sign
# includes the lantern in the hall, whose light comes in through the doorway.
GLOW = {
    'tubes': {'tube': 1., 'ink_troffer': .035},
    'exit': {'safety': 1., 'bulkhead': 1.6, 'ink_exit': .5},
    'beacon': {'ruby': 1.},
    'crt': {'desk_Terminal': 1.},
    'cctv': {'cart_Video': 1.},
    'strip': {'route_strip': 1.},
    'lamp': {}, 'sky': {},
}
TINT = {'lamp': (1., .60, .28), 'tubes': (.82, 1., .86), 'sky': (.42, .66, 1.), 'exit': (1., .12, .035),
        'beacon': (1., .16, .05), 'crt': (1., .52, .13), 'cctv': (.62, .92, .86), 'strip': (1., .62, .28)}
LAYERS = tuple(GLOW)
SMALL = ('crt', 'cctv', 'strip')

FIELDS = {
    # origin, cell, size, slices per row of the sheet
    'room_field': (np.array([-3.72, -.02, -1.72]), .06, (124, 48, 96), 8),
    'room_desk': (np.array([-1.36, .70, -.60]), .02, (136, 34, 66), 6),
}
TILES = ('lamp', 'tint', 'tubes', 'sky', 'exit', 'beacon', 'small')

# Four pictures of the room from above the desk, for reflections. Whatever
# stands on the desk stays out of them: it is too near for a single picture to
# serve every place. Each level is as blurred as the gloss that reads it.
VIEW = np.array([.12, 1.06, .22])
VIEW_LAYERS = ('lamp', 'tubes', 'sky', 'exit')
VIEW_LEVELS = {'sharp': (256, 0., (0, 0)), 'satin': (128, .1225, (256, 0)), 'dull': (64, .3025, (256, 128))}
VIEW_SHEET = (384, 256)


def colour(name, stock):
    if name in PAINT:
        return PAINT[name]
    if name.startswith(('desk_', 'cart_', 'chair_')):
        return .12, .12, .11
    if name in SHARED:
        # The hall is darker than the office although they share these names.
        kept = hall.BOUNCE.pop(name, None)
        try:
            return hall.finish(name, stock)
        finally:
            if kept is not None:
                hall.BOUNCE[name] = kept
    return hall.finish(name, stock)


class Room(hall.Tracer):
    """The furnished room with exactly one group of sources switched on."""

    BATCH = 4_000_000

    def __init__(self, layer, folder, depth=6):
        self.layer = layer
        scene, near = {'type': 'scene'}, set()
        for index, (name, points, stock) in enumerate(hall.read(SOURCE)):
            if name in CLEAR:
                continue
            parts = [points]
            if name == 'ruby':
                # One ruby lens is the alert above the breakers. The others
                # belong to the unlit covers of the exit unit.
                tri = points.reshape(-1, 3, 3)
                over = (tri[..., 0].mean(1) > 2.) & (tri[..., 1].mean(1) > 1.9)
                parts = [tri[over].reshape(-1, 3), tri[~over].reshape(-1, 3)]
            for k, part in enumerate(parts):
                if not len(part):
                    continue
                mesh = mi.Mesh(f'part{index}{k}', len(part), len(part) // 3)
                data = mi.traverse(mesh)
                data['vertex_positions'] = np.ravel(part.astype('f4'))
                data['faces'] = np.arange(len(part), dtype='u4')
                data.update()
                path = f'{folder}/{layer}_{index}_{k}.ply'
                mesh.write_ply(path)
                item = {'type': 'ply', 'filename': path, 'face_normals': True,
                        'bsdf': {'type': 'twosided', 'inner': {'type': 'diffuse', 'reflectance': {
                            'type': 'rgb', 'value': [float(v) for v in colour(name, stock)]}}}}
                if k == 0 and name in GLOW[layer]:
                    item['emitter'] = hall.emitter(GLOW[layer][name])
                scene[f'part{index}{k}'] = item
                if name.startswith(('desk_', 'chair_')):
                    near.add(f'part{index}{k}')
        if layer == 'lamp':
            # A 54 mm opal globe of unit intensity: radiance times its disc.
            scene['bulb'] = {'type': 'sphere', 'center': [float(v) for v in BULB], 'radius': .027,
                             'emitter': hall.emitter(1. / (np.pi * .027**2))}
            near.add('bulb')
        elif layer == 'sky':
            # Low storm cloud over both window banks, the flooded lot below.
            def far(center, turn, half, value):
                pose = mi.ScalarTransform4f().translate(center).rotate([0, 1, 0], turn).scale([*half, 1.])
                return {'type': 'rectangle', 'to_world': pose, 'emitter': hall.emitter(value)}
            scene['north'] = far([-.46, 5.2, -6.], 0., [9., 4.2], 1.)
            scene['lot'] = far([-.46, -1.6, -6.], 0., [9., 2.6], .16)
            scene['west'] = far([-8., 5.2, .24], 90., [9., 4.2], .8)
            scene['drain'] = far([-8., -1.6, .24], 90., [9., 2.6], .13)
        self.scene = mi.load_dict(scene)
        self.shell = {k: v for k, v in scene.items() if k not in near}
        self.paths = mi.load_dict({'type': 'path', 'max_depth': depth, 'hide_emitters': True})
        self.direct = layer != 'lamp'
        self.seed = 1
        tint = np.array(TINT[layer]) * np.array([.2126, .7152, .0722])
        self.weight = tint

    def _three(self, value, share):
        value = dr.select(dr.isfinite(value), value, 0.)
        return np.stack([np.array(dr.block_sum(value[i], share), dtype='float64') / share for i in range(3)], -1)

    def face(self, points, normals, direct, indirect):
        """Radiance of a white patch in three channels, and the visible share of the source."""
        count = len(points)
        light, seen = np.zeros((count, 3)), np.zeros(count)
        at, facing = self._load(points), self._load(normals)

        def patch(index):
            si = dr.zeros(mi.SurfaceInteraction3f, dr.width(index))
            si.p = dr.gather(mi.Point3f, at, index)
            si.n = mi.Normal3f(dr.gather(mi.Point3f, facing, index))
            si.t = 1.
            si.sh_frame = mi.Frame3f(si.n)
            return si

        if direct:
            for share, index, sampler in self._batches(count, direct):
                si = patch(index)
                sample, value = self.scene.sample_emitter_direction(si, sampler.next_2d(), False)
                cosine = dr.maximum(dr.dot(si.n, sample.d), 0.)
                clear = (cosine > 0.) & (sample.pdf > 0.) & ~self.scene.ray_test(si.spawn_ray_to(sample.p))
                value = value * cosine * dr.select(clear, dr.inv_pi, 0.)
                dr.eval(value, clear)
                if self.direct:
                    light += self._three(value, share) * share / direct
                seen += self._collect(dr.select(clear, mi.Float(1.), 0.), share) * share / direct
        if indirect:
            for share, index, sampler in self._batches(count, indirect):
                si = patch(index)
                ray = si.spawn_ray(si.to_world(mi.warp.square_to_cosine_hemisphere(sampler.next_2d())))
                value, _, _ = self.paths.sample(self.scene, sampler, mi.RayDifferential3f(ray))
                dr.eval(value)
                light += self._three(value, share) * share / indirect
        return light, seen

    def cells(self, points, direct, indirect):
        """Mean radiance in three channels and the lean of its luminance at free points."""
        count = len(points)
        at = self._load(points)
        mean, moment = np.zeros((count, 3)), np.zeros((count, 3))
        w = self.weight / self.weight.sum()

        def add(value, d, share, samples):
            nonlocal mean, moment
            value = dr.select(dr.isfinite(value), value, 0.)
            grey = value[0] * float(w[0]) + value[1] * float(w[1]) + value[2] * float(w[2])
            dr.eval(value, grey, d)
            mean += self._three(value, share) * share / samples
            for axis in range(3):
                moment[:, axis] += self._collect(grey * d[axis], share) * share / samples

        if direct and self.direct:
            for share, index, sampler in self._batches(count, direct):
                it = dr.zeros(mi.SurfaceInteraction3f, dr.width(index))
                it.p, it.t = dr.gather(mi.Point3f, at, index), 1.
                sample, value = self.scene.sample_emitter_direction(it, sampler.next_2d(), False)
                ray = mi.Ray3f(it.p + sample.d * 1e-3, sample.d, sample.dist * .9985 - 2e-3, 0., [])
                clear = (sample.pdf > 0.) & ~self.scene.ray_test(ray)
                add(value * dr.select(clear, .25 * dr.inv_pi, 0.), sample.d, share, direct)
        for share, index, sampler in self._batches(count, indirect):
            d = mi.warp.square_to_uniform_sphere(sampler.next_2d())
            ray = mi.RayDifferential3f(mi.Ray3f(dr.gather(mi.Point3f, at, index), d))
            value, _, _ = self.paths.sample(self.scene, sampler, ray)
            add(value, d, share, indirect)
        return mean, moment


    def picture(self, center, size, samples):
        """The room as seen from one place, with its lamps and windows in it."""
        shell = mi.load_dict(self.shell)
        lens = mi.load_dict({'type': 'path', 'max_depth': 6, 'hide_emitters': False})
        random = np.random.default_rng(7)
        total = np.zeros((size * size, 3))
        rounds = max(1, samples // 16)
        for turn in range(rounds):
            jitter = random.random((size, size, 16, 2))
            y, x = np.mgrid[:size, :size]
            d = unfold((x[..., None] + jitter[..., 0]) / size, (y[..., None] + jitter[..., 1]) / size).reshape(-1, 3)
            way = mi.Vector3f(*d.T.astype('f4'))
            origin = mi.Point3f(*[float(v) for v in center])
            hit = shell.ray_intersect(mi.Ray3f(origin, way))
            near = dr.maximum(hit.t - .02, 0.)
            sampler = mi.load_dict({'type': 'independent'})
            sampler.seed(1000 + turn, len(d))
            value, _, _ = lens.sample(self.scene, sampler, mi.RayDifferential3f(mi.Ray3f(origin + way * near, way)))
            value = dr.select(dr.isfinite(value) & hit.is_valid(), value, 0.)
            total += np.stack([np.array(v, dtype='float64') for v in value], -1).reshape(size * size, 16, 3).mean(1) / rounds
        return total.reshape(size, size, 3)


def unfold(u, v):
    """Directions of an octahedral picture, y up. Beyond its edge it folds back."""
    x, z = np.asarray(u) * 2. - 1., np.asarray(v) * 2. - 1.
    over = np.abs(x) > 1.
    x, z = np.where(over, np.sign(x) * 2. - x, x), np.where(over, -z, z)
    over = np.abs(z) > 1.
    x, z = np.where(over, -x, x), np.where(over, np.sign(z) * 2. - z, z)
    y = 1. - np.abs(x) - np.abs(z)
    under = np.maximum(-y, 0.)
    d = np.stack([x - np.sign(x) * under, y, z - np.sign(z) * under], -1)
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


def fold(d):
    d = d / np.abs(d).sum(-1, keepdims=True)
    x, y, z = np.moveaxis(d, -1, 0)
    side = lambda v: np.where(v >= 0., 1., -1.)
    q = np.where((y >= 0.)[..., None], np.stack([x, z], -1), np.stack([(1. - np.abs(z)) * side(x), (1. - np.abs(x)) * side(z)], -1))
    return q * .5 + .5


def gloss(picture, size, width):
    """The picture as a surface of this gloss reflects it, with a one texel rim."""
    v, u = np.mgrid[:size, :size]
    out = unfold((u - .5) / (size - 2), (v - .5) / (size - 2)).reshape(-1, 3)
    n = picture.shape[0]
    if width <= 0.:
        at = fold(out) * n - .5
        return np.stack([ndimage.map_coordinates(picture[..., i], at.T[::-1], order=1, mode='nearest') for i in range(3)], -1).reshape(size, size, 3)
    # A wide lobe does not need every texel of the sharp picture.
    while n > size:
        n //= 2
        picture = picture.reshape(n, 2, n, 2, 3).mean((1, 3))
    y, x = np.mgrid[:n, :n]
    way = unfold((x + .5) / n, (y + .5) / n).reshape(-1, 3).astype('f4')
    # The flat octahedron is denser near its corners.
    extent = np.abs(way).sum(-1)**3
    source, out = picture.reshape(-1, 3).astype('f4'), out.astype('f4')
    result = np.zeros((len(out), 3))
    for start in range(0, len(out), 512):
        toward = out[start:start + 512] @ way.T
        half = np.clip(.5 + .5 * toward, 0., 1.)
        lobe = (width**2 / (half * (width**2 - 1.) + 1.)**2) * np.maximum(toward, 0.) * extent
        result[start:start + 512] = lobe @ source / lobe.sum(-1, keepdims=True)
    return result.reshape(size, size, 3)


# One chart per plane: size in metres, a map from chart to room, the way in,
# texels per metre and how far trim and notices stand off the plane.
CHARTS = {
    'north': ((7.4, HEIGHT), lambda u, v: (WEST + u, HEIGHT - v, NORTH), (0, 0, -1), 80, .115),
    'south': ((7.4, HEIGHT), lambda u, v: (WEST + u, HEIGHT - v, SOUTH), (0, 0, 1), 80, .115),
    'west': ((5.7, HEIGHT), lambda u, v: (WEST, HEIGHT - v, NORTH + u), (-1, 0, 0), 80, .115),
    'east': ((5.7, HEIGHT), lambda u, v: (EAST, HEIGHT - v, NORTH + u), (1, 0, 0), 80, .115),
    'floor': ((7.4, 5.7), lambda u, v: (WEST + u, 0., NORTH + v), (0, -1, 0), 80, .03),
    'ceiling': ((7.4, 5.7), lambda u, v: (WEST + u, HEIGHT, NORTH + v), (0, 1, 0), 60, .045),
    'desk': ((DESK[1] - DESK[0], DESK[3] - DESK[2]), lambda u, v: (DESK[0] + u, DESK[4], DESK[2] + v), (0, -1, 0), 320, .032),
}
GUTTER = 2


def layout():
    shape = {k: (round(c[0][0] * c[3]), round(c[0][1] * c[3])) for k, c in CHARTS.items()}
    edge = 2 * GUTTER
    place, y = {}, GUTTER
    for pair in (('north', 'west'), ('south', 'east'), ('floor', 'ceiling'), ('desk',)):
        x = GUTTER
        for k in pair:
            place[k] = (x, y)
            x += shape[k][0] + edge
        y += max(shape[k][1] for k in pair) + edge
    width = max(place[k][0] + shape[k][0] for k in shape) + GUTTER
    height = max(place[k][1] + shape[k][1] for k in shape) + GUTTER
    return shape, place, (4 * -(-width // 4), 4 * -(-height // 4))


def receivers(room, name, density):
    """The nearest thing on each plane, texel by texel."""
    size, place, inward, _, depth = CHARTS[name]
    w, h = round(size[0] * density), round(size[1] * density)
    v, u = np.mgrid[:h, :w]
    u, v = (u.ravel() + .5) / w * size[0], (v.ravel() + .5) / h * size[1]
    plane = np.stack(np.broadcast_arrays(*[np.asarray(c, dtype='float64') for c in place(u, v)]), 1)
    inward = np.array(inward, dtype='float64')
    start = plane - inward * depth
    ray = mi.Ray3f(mi.Point3f(*start.T.astype('f4')), mi.Vector3f(*np.broadcast_to(inward, start.shape).T.astype('f4')))
    ray.maxt = depth + .015
    hit = room.scene.ray_intersect(ray)
    valid = np.array(hit.is_valid())
    travel = np.where(valid, np.array(hit.t), depth)
    normal = np.array(hit.n).reshape(3, -1).T * -1.
    facing = normal @ inward
    # A ray that starts inside a phone meets the back of its shell.
    valid &= facing > .35
    normal = np.where((facing > .55)[:, None], -normal, -inward)
    return start + inward * (travel[:, None] - .0012), normal, valid.reshape(h, w)


def smooth(image, valid, sigma):
    """Blur between visible texels only, then carry the result under objects."""
    share = ndimage.gaussian_filter(valid.astype('float64'), sigma, mode='nearest') + 1e-9
    blur = lambda v: ndimage.gaussian_filter(v * valid, sigma, mode='nearest') / share
    out = np.stack([blur(image[..., i]) for i in range(image.shape[-1])], -1) if image.ndim == 3 else blur(image)
    return hall.spread(out, valid) if valid.any() else out


def enlarge(image, shape):
    zoom = [a / b for a, b in zip(shape, image.shape)]
    grid = np.mgrid[:shape[0], :shape[1]].astype('float64')
    grid = [(g + .5) / z - .5 for g, z in zip(grid, zoom)]
    return np.stack([ndimage.map_coordinates(image[..., i], grid, order=1, mode='nearest') for i in range(image.shape[-1])], -1)


def bake_faces(args, room, faces):
    """Direct light at full density, bounced light on a coarser grid."""
    layer = room.layer
    direct, indirect = (24, 64) if args.draft else (96, 400)
    for name, (_, _, _, density, _) in CHARTS.items():
        start = time.time()
        points, normals, valid = receivers(room, name, density)
        light, seen = room.face(points, normals, direct if room.direct or name == 'desk' else 0, 0)
        light, seen = light.reshape(*valid.shape, 3), seen.reshape(valid.shape)
        coarse = density / (4 if name == 'desk' else (4 if args.draft else 2.5))
        points, normals, rough = receivers(room, name, coarse)
        bounce, _ = room.face(points, normals, 0, indirect)
        bounce = enlarge(quiet(bounce.reshape(*rough.shape, 3), rough, reach=5, sparks=3., near=16.), valid.shape)
        faces[layer, name] = (quiet(light, valid) + bounce).astype('f4')
        if layer in ('tubes', 'sky'):
            faces[layer + '_seen', name] = smooth(seen, valid, .9).astype('f4')
        if layer == 'lamp':
            points, normals, valid = receivers(room, name, density)
            open_share = room.contact(points, normals, reach=.12 if name == 'desk' else .4, rays=24 if args.draft else 96)
            faces['contact', name] = smooth(open_share.reshape(valid.shape), valid, .8).astype('f4')
        print(f'  {layer:7} {name:8} {time.time() - start:5.1f} s  median {np.median(faces[layer, name]):.2e}', flush=True)


def bake_cells(args, room, cells):
    layer = room.layer
    direct, indirect = (24, 48) if args.draft else (64, 256)
    for name, (origin, step, (nx, ny, nz), _) in FIELDS.items():
        start = time.time()
        z, y, x = np.mgrid[:nz, :ny, :nx]
        points = np.stack([x, y, z], -1).reshape(-1, 3) * step + origin + step * .5
        mean, moment = room.cells(points, direct, indirect)
        buried = room.buried(points).reshape(nz, ny, nx)
        mean, moment = mean.reshape(nz, ny, nx, 3), moment.reshape(nz, ny, nx, 3)
        mean, moment = np.split(quiet(np.concatenate([mean, moment], -1), ~buried, reach=3, sparks=3., near=8., axes=3, tones=3), 2, -1)
        free = (~buried).astype('float64')
        sigma = .75 if args.draft else .55
        share = ndimage.gaussian_filter(free, sigma) + 1e-9
        _, index = ndimage.distance_transform_edt(buried, return_indices=True)
        clean = lambda v: np.stack([(ndimage.gaussian_filter(v[..., i] * free, sigma) / share)[tuple(index)] for i in range(3)], -1)
        cells[layer, name] = (clean(mean).astype('f4'), clean(moment).astype('f4'))
        print(f'  {layer:7} {name:10} {time.time() - start:5.1f} s  buried {buried.mean():.2f}  median {np.median(mean):.2e}', flush=True)


def bake_view(args, room, views):
    layer = room.layer
    start = time.time()
    picture = room.picture(VIEW, VIEW_LEVELS['sharp'][0], 64 if args.draft else 512)
    if layer == 'sky':
        # Hills and trees stand in front of the bright cloud.
        size = len(picture)
        y, x = np.mgrid[:size, :size]
        d = unfold((x + .5) / size, (y + .5) / size)
        rise = d[..., 1] / np.hypot(d[..., 0], d[..., 2])
        turn = np.arctan2(d[..., 0], d[..., 2])
        ridge = .15 + .035 * np.sin(turn * 5. + .7) + .018 * np.sin(turn * 17.) + .012 * np.sin(turn * 41. + 2.)
        clear = np.clip((rise - ridge) / .05 + .5, 0., 1.)
        outside = picture[..., 1] > .5
        picture = np.where(outside[..., None], picture * (.16 + .84 * clear[..., None]), picture)
    mean, moment = room.cells(VIEW[None], 1 << 14, 1 << (18 if args.draft else 21))
    views[layer] = (picture.astype('f4'), mean[0], moment[0])
    print(f'  {layer:7} view       {time.time() - start:5.1f} s  brightest {picture.max():.2f}  mean {grey(layer, mean)[0]:.2e}', flush=True)


def encode(value, scale):
    return np.clip((np.maximum(value, 0.) / scale)**(1 / 3) * 255. + .5, 0, 255).astype('uint8')


def grey(layer, value):
    w = np.array(TINT[layer]) * np.array([.2126, .7152, .0722])
    return value @ (w / w.sum())


def territory(points):
    """Three small sources share one layer. Their light hardly overlaps."""
    x, z = points[..., 0], points[..., 2]
    strip = np.clip((x - 1.55) / .4, 0., 1.)
    video = np.clip((z - 1.35) / .4, 0., 1.) * (1. - strip)
    return {'strip': strip, 'cctv': video, 'crt': 1. - np.maximum(strip, video)}


def pack(faces, cells, views):
    scale = {}
    # Reflections --------------------------------------------------------
    sheet = np.zeros((VIEW_SHEET[1], VIEW_SHEET[0], 4), 'uint8')
    lean_seen, mean_seen = [], []
    for i, layer in enumerate(VIEW_LAYERS):
        picture, mean, moment = views[layer]
        tiles = {k: grey(layer, gloss(picture, size, width)) for k, (size, width, _) in VIEW_LEVELS.items()}
        scale['view', layer] = max(float(v.max()) for v in tiles.values())
        for k, (size, _, (x, y)) in VIEW_LEVELS.items():
            sheet[y:y + size, x:x + size, i] = encode(tiles[k], scale['view', layer])
        mean_seen.append(grey(layer, mean))
        lean_seen.append(moment / max(mean_seen[-1], 1e-9))
    lean_seen = np.array(lean_seen)
    Image.fromarray(sheet, 'RGBA').save(FINISHES / 'room_view.png', optimize=True)
    # Volumes -------------------------------------------------------------
    for name, (origin, step, (nx, ny, nz), columns) in FIELDS.items():
        z, y, x = np.mgrid[:nz, :ny, :nx]
        points = np.stack([x, y, z], -1) * step + origin + step * .5
        part = {}
        for layer in LAYERS:
            mean, moment = cells[layer, name]
            part[layer] = (grey(layer, mean), moment)
        shares = territory(points)
        weight = {k: SMALL_LEVEL[k] * shares[k] for k in SMALL}
        part['small'] = (sum(part[k][0] * weight[k] for k in SMALL), sum(part[k][1] * weight[k][..., None] for k in SMALL))
        block = np.zeros((nz, ny, nx * len(TILES), 4), 'uint8')
        for i, tile in enumerate(TILES):
            into = np.s_[:, :, i * nx:(i + 1) * nx]
            if tile == 'tint':
                mean = cells['lamp', name][0]
                ratio = mean / np.maximum(grey('lamp', mean), 1e-9)[..., None]
                block[into][..., :3] = np.clip(ratio * TINT_SCALE * 255. + .5, 0, 255)
                block[into][..., 3] = 255
                continue
            mean, moment = part[tile]
            scale.setdefault((name, tile), float(np.quantile(mean, .9996)))
            lean = np.clip(moment / np.maximum(mean, 1e-9)[..., None], -1., 1.)
            block[into][..., :3] = np.clip((lean * .5 + .5) * 255. + .5, 0, 255)
            block[into][..., 3] = encode(mean, scale[name, tile])
        rows = nz // columns
        assert rows * columns == nz
        sheet = block.reshape(rows, columns, ny, nx * len(TILES), 4).transpose(0, 2, 1, 3, 4)
        sheet = sheet.reshape(rows * ny, columns * nx * len(TILES), 4)
        Image.fromarray(sheet, 'RGBA').save(FINISHES / f'{name}.png', optimize=True)
    # Faces ---------------------------------------------------------------
    shape, place, size = layout()
    sheets = {k: np.zeros((size[1], size[0], 4), 'uint8') for k in ('room_faces', 'room_shares', 'room_small')}

    def store(sheet, channel, name, image):
        padded = np.pad(image, GUTTER, mode='edge')
        x, y = place[name][0] - GUTTER, place[name][1] - GUTTER
        sheets[sheet][y:y + padded.shape[0], x:x + padded.shape[1], channel] = padded

    lamp = np.concatenate([faces['lamp', k].reshape(-1, 3) for k in CHARTS])
    scale['face', 'lamp'] = float(np.quantile(lamp, .9996))
    for layer in ('tubes', 'sky', 'exit', 'beacon'):
        scale['face', layer] = float(np.quantile(np.concatenate([grey(layer, faces[layer, k]).ravel() for k in CHARTS]), .9996))
    small = {}
    for name, (extent, room, _, _, _) in CHARTS.items():
        h, w = faces['lamp', name].shape[:2]
        v, u = np.mgrid[:h, :w]
        points = np.stack(np.broadcast_arrays(*[np.asarray(c, dtype='float64') for c in room((u + .5) / w * extent[0], (v + .5) / h * extent[1])]), -1)
        shares = territory(points)
        small[name] = sum(grey(k, faces[k, name]) * SMALL_LEVEL[k] * shares[k] for k in SMALL)
    scale['face', 'small'] = float(np.quantile(np.concatenate([v.ravel() for v in small.values()]), .9996))
    plain = lambda v: np.clip(v * 255. + .5, 0, 255).astype('uint8')
    for name in CHARTS:
        for i in range(3):
            store('room_faces', i, name, encode(faces['lamp', name][..., i], scale['face', 'lamp']))
        store('room_faces', 3, name, plain(faces['contact', name]))
        for i, layer in enumerate(('tubes', 'sky', 'exit', 'beacon')):
            store('room_shares', i, name, encode(grey(layer, faces[layer, name]), scale['face', layer]))
        store('room_small', 0, name, encode(small[name], scale['face', 'small']))
        store('room_small', 1, name, plain(faces['tubes_seen', name]))
        store('room_small', 2, name, plain(faces['sky_seen', name]))
        store('room_small', 3, name, np.full(small[name].shape, 255, 'uint8'))
    for key, sheet in sheets.items():
        Image.fromarray(sheet, 'RGBA').save(FINISHES / f'{key}.png', optimize=True)
    vector = lambda values: ','.join(f'{v:.8g}' if '.' in f'{v:.8g}' or 'e' in f'{v:.8g}' else f'{v:.8g}.' for v in values)
    charts = '\n'.join(
        f'const vec4 ROOM_{k.upper()} = vec4({vector([place[k][0] / size[0], place[k][1] / size[1], shape[k][0] / size[0], shape[k][1] / size[1]])});'
        for k in CHARTS)
    fields = '\n'.join(f'''const vec3 {key}_ORIGIN = vec3({vector(FIELDS[name][0])});
const vec3 {key}_SPAN = vec3({vector(np.array(FIELDS[name][2]) * FIELDS[name][1])});
const vec3 {key}_CELLS = vec3({vector(FIELDS[name][2])});
const float {key}_LAMP = {vector([scale[name, 'lamp']])};
const vec4 {key}_SCALE = vec4({vector(scale[name, k] for k in ('tubes', 'sky', 'exit', 'beacon'))});
const float {key}_SMALL = {vector([scale[name, 'small']])};''' for key, name in (('ROOM_FIELD', 'room_field'), ('ROOM_FINE', 'room_desk')))
    tiles = '\n'.join(f'const vec3 ROOM_{k.upper()} = vec3({vector([*at, size])});' for k, (size, _, at) in VIEW_LEVELS.items())
    (ROOT / 'game/world/room_scale.gdshaderinc').write_text(f'''// Written by tools/station/office_light.py with the maps that it describes.
const float ROOM_TILES = {len(TILES)}.;
const float ROOM_TINT = {1. / TINT_SCALE:.6g};
{fields}
const float ROOM_FACE_LAMP = {vector([scale['face', 'lamp']])};
const vec4 ROOM_FACE_SCALE = vec4({vector(scale['face', k] for k in ('tubes', 'sky', 'exit', 'beacon'))});
const float ROOM_FACE_SMALL = {vector([scale['face', 'small']])};
// Offset and size of each chart in the three face sheets.
{charts}
// The pictures for reflections: where they were taken, the brightest value of
// each source, and the mean and the lean of its light at that place.
const vec3 ROOM_VIEW = vec3({vector(VIEW)});
const vec2 ROOM_VIEW_SHEET = vec2({vector(VIEW_SHEET)});
{tiles}
const vec4 ROOM_VIEW_SCALE = vec4({vector(scale['view', k] for k in VIEW_LAYERS)});
const vec4 ROOM_VIEW_MEAN = vec4({vector(mean_seen)});
const vec4 ROOM_VIEW_X = vec4({vector(lean_seen[:, 0])});
const vec4 ROOM_VIEW_Y = vec4({vector(lean_seen[:, 1])});
const vec4 ROOM_VIEW_Z = vec4({vector(lean_seen[:, 2])});
''')
    for key in (*FIELDS, *sheets, 'room_view'):
        print(f'  {key}.png {(FINISHES / (key + ".png")).stat().st_size / 1e6:.2f} MB')


# The screens and the map lamp are scaled to a common range before packing.
SMALL_LEVEL = {'crt': 1., 'cctv': 1., 'strip': 1.}
TINT_SCALE = .28


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--draft', action='store_true')
    parser.add_argument('--layers', default=','.join(LAYERS), help='trace only these again')
    parser.add_argument('--only', choices=['faces', 'cells', 'views'])
    parser.add_argument('--pack', action='store_true', help='write the maps from the last bake')
    args = parser.parse_args()
    if not SOURCE.exists():
        sys.exit('Export the room first: godot --headless --path game -s ../tools/station/office_light.gd')
    faces, cells, views = {}, {}, {}
    if CACHE.exists():
        kept = np.load(CACHE, allow_pickle=True)
        faces, cells = kept['faces'].item(), kept['cells'].item()
        views = kept['views'].item() if 'views' in kept else {}
    if not args.pack:
        with tempfile.TemporaryDirectory() as folder:
            for layer in args.layers.split(','):
                start = time.time()
                room = Room(layer, folder)
                if args.only in (None, 'faces'):
                    bake_faces(args, room, faces)
                if args.only in (None, 'cells'):
                    bake_cells(args, room, cells)
                if args.only in (None, 'views') and layer in VIEW_LAYERS:
                    bake_view(args, room, views)
                # Keep finished layers if a later one is interrupted.
                np.savez(CACHE, faces=np.array(faces, dtype=object), cells=np.array(cells, dtype=object), views=np.array(views, dtype=object))
                print(f'{layer} {time.time() - start:.0f} s', flush=True)
    pack(faces, cells, views)


if __name__ == '__main__':
    main()
