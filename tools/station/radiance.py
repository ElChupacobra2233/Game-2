"""Trace the light in the south hall and pack it for the game.

Run radiance.gd first to export the furnished station, then:

    python tools/station/radiance.py            # full quality, 51 minutes on four shared cores
    python tools/station/radiance.py --draft    # noisier, under a minute
    python tools/station/radiance.py --pack     # new shares in SIDES, no tracing

Requires Mitsuba 3 (pip install mitsuba). Nothing here ships. The outputs are

    game/world/finishes/hall_light.png   walls, floor, ceiling and door, 6.25 mm
    game/world/finishes/hall_shade.png   annex spill, glass and lantern visibility, contact
    game/world/finishes/hall_field.png   directional volume for everything else
    game/world/hall_scale.gdshaderinc    decoding constants for the three above

Every source keeps its own layer, so the game can fade the storm, cut the
lantern, or put somebody between the glass and the hall without a new bake.
"""
from __future__ import annotations

import argparse
import json
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import mitsuba as mi

mi.set_variant('llvm_ad_rgb')
import drjit as dr  # noqa: E402  (the variant has to be chosen first)

ROOT = Path(__file__).resolve().parents[2]
FINISHES = ROOT / 'game/world/finishes'
SOURCE = ROOT / 'build/station/radiance.bin'

# Station metres. World +X is screen left when facing the door.
HALF, NEAR, FAR, HEIGHT = .89, 4., 8., 2.85
TEXEL = 160
GUTTER = 2
GLASS = np.array([0., 1.604, 7.976])
PANE = np.array([.782, .784])
OPENING = (5.16, 6.10, 2.15)
FIELD_ORIGIN = np.array([-.96, -.02, 3.88])
FIELD_STEP = .04
FIELD_SIZE = (48, 72, 104)

# Diffuse colours used for the bounce: the linear means of the sheets that
# tools/station/hall_finishes.py makes, with the share of dirt and damp that the
# shaders lay over them.
BOUNCE = {
    'hall': (.063, .066, .047), 'plaster': (.063, .066, .047), 'panel': (.078, .036, .017),
    'strap': (.032, .014, .006), 'trim': (.032, .014, .006), 'oak': (.033, .015, .008),
    'acoustic': (.30, .29, .25), 'entry_tile': (.154, .128, .099), 'iron': (.040, .048, .043),
    'shader_hall_door': (.031, .035, .029), 'ink_file_end': (.105, .120, .116),
    'arch': (.080, .085, .066), 'shader_hall_hardware': (.075, .08, .072),
    'shader_hall_coat': (.36, .25, .11), 'shader_hall_spare': (.060, .065, .053), 'shader_hall_hook': (.05, .04, .03),
    'shader_hall_finish': (.09, .05, .03),
    'papers': (.33, .276, .186),
}
METAL = {'steel': .34, 'chrome': .5, 'grille': .09, 'oxidized': .28, 'pewter': .3, 'brass': .3,
         'nickel': .42, 'satin': .45, 'tinned': .42, 'tube_steel': .55, 'rivets': .5, 'sill': .4, 'tack': .5}
JAR = .079  # Square metres of glowing glass that the lantern's output refers to.
WEIGHT = {'glass': (.18, .40, .42), 'lantern': (.86, .12, .02), 'office': (.45, .37, .18), 'annex': (.3, .4, .3)}

# What the hall gets from the dispatch room: centre, half size, the way it
# faces and its share. Each is traced in a scene of its own, because a
# rectangle that shines also stands in the way of whatever lies behind it.
# The shares are applied on packing and can be changed without a new trace.
SIDES = {
    # The lamp and the lit desk, eight metres straight up the hall from the
    # door. The tubes themselves hide behind the lintel.
    'desk': ((.1, 1.34, -.4), (.8, .46), '+z', .68),
    # What the paint above the cabinet hands across to the coats, drawn
    # together and turned up the way a cameraman would do it. Without it the
    # right-hand side of the hall is a black hole behind an amber coat.
    'coats': ((.80, 2.15, 5.05), (.25, .12), '-x', .76),
}


def linear(value):
    value = np.asarray(value, dtype='float64')
    return np.where(value <= .04045, value / 12.92, ((value + .055) / 1.055)**2.4)


def finish(name, stock):
    if name in BOUNCE:
        return BOUNCE[name]
    if name not in stock:
        return (.1, .1, .1)
    entry = stock[name]
    tint = linear([int(entry['color'][i:i + 2], 16) / 255 for i in (0, 2, 4)])
    if entry['texture']:
        with Image.open(ROOT / 'game' / entry['texture'].removeprefix('res://')) as file:
            tint = tint * linear(np.asarray(file.convert('RGB').resize((32, 32)), dtype='float64') / 255).mean((0, 1))
    if name in METAL:
        tint = tint * METAL[name]
    return tuple(np.clip(tint, .01, .85))


def read(path):
    with path.open('rb') as file:
        head = json.loads(file.readline())
        for name, count in zip(head['groups'], head['counts']):
            points = np.frombuffer(file.read(12 * count), '<f4').reshape(-1, 3, 3)
            file.read(12 * count)
            # The engine winds its front faces clockwise.
            yield name, points[:, [0, 2, 1]].reshape(-1, 3), head['materials']


def silhouette(size=192):
    """Where a person at the glass blocks the sky, seen from inside."""
    y, x = np.mgrid[:size, :size] / size
    def blob(cx, cy, rx, ry, soft=.12):
        return np.clip((1. - np.hypot((x - cx) / rx, (y - cy) / ry)) / soft + .5, 0., 1.)
    body = np.maximum.reduce([blob(.55, .345, .125, .165), blob(.55, .50, .10, .14),
                              blob(.55, .92, .37, .36), blob(.22, .70, .10, .30), blob(.215, .62, .12, .16)])
    return ndimage.gaussian_filter(body, 2.)


def sky(size=192):
    """Uneven storm light: brightest high on the right, falling to the sill."""
    y, x = np.mgrid[:size, :size] / size
    glow = .42 + .78 * np.exp(-(((x - .64) / .46)**2 + ((y - .24) / .44)**2))
    return glow * (1. - .3 * y)


def emitter(radiance):
    return {'type': 'area', 'radiance': {'type': 'rgb', 'value': [float(radiance)] * 3}}


def panel(center, half, radiance, facing):
    """A rectangle light. The bitmap, if any, is upright as seen from the hall."""
    turn = {'+z': [0, 1, 0, 0.], '-z': [0, 1, 0, 180.], '-x': [0, 1, 0, -90.]}[facing]
    pose = mi.ScalarTransform4f().translate(list(map(float, center))).rotate(turn[:3], turn[3]).scale([*map(float, half), 1.])
    light = emitter(1.)
    if np.ndim(radiance):
        image = np.repeat(np.asarray(radiance, dtype='float32')[::-1, :, None], 3, axis=2)
        light['radiance'] = {'type': 'bitmap', 'bitmap': mi.Bitmap(image.copy()), 'raw': True, 'wrap_mode': 'clamp'}
    else:
        light = emitter(radiance)
    return {'type': 'rectangle', 'to_world': pose, 'emitter': light}


class Tracer:
    """The furnished hall with exactly one group of sources switched on."""

    def __init__(self, layer, folder):
        self.weight = np.array(WEIGHT['glass' if layer in ('figure', 'glass') else 'office' if layer in SIDES else layer])
        scene = {'type': 'scene'}
        for index, (name, points, stock) in enumerate(read(SOURCE)):
            if layer == 'annex' and name in ('shader_hall_hardware', 'shader_hall_print'):
                # The service opening stands open in the extended shift.
                tri = points.reshape(-1, 3, 3).mean(1)
                shut = (tri[:, 0] > .66) & (tri[:, 2] > OPENING[0] - .02) & (tri[:, 2] < OPENING[1] + .02) & (tri[:, 1] < OPENING[2] + .02)
                points = points.reshape(-1, 3, 3)[~shut].reshape(-1, 3)
            if not len(points):
                continue
            mesh = mi.Mesh(f'part{index}', len(points), len(points) // 3)
            data = mi.traverse(mesh)
            data['vertex_positions'] = np.ravel(points)
            data['faces'] = np.arange(len(points), dtype='u4')
            data.update()
            path = f'{folder}/{layer}_{index}.ply'
            mesh.write_ply(path)
            part = {'type': 'ply', 'filename': path, 'face_normals': True,
                    'bsdf': {'type': 'twosided', 'inner': {'type': 'diffuse', 'reflectance': {
                        'type': 'rgb', 'value': [float(v) for v in finish(name, stock)]}}}}
            if name == 'bulkhead' and layer == 'lantern':
                # The bulb gives the same light whatever the size of its jar.
                tri = points.reshape(-1, 3, 3)
                area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1).sum() / 2
                part['emitter'] = emitter(JAR / area)
            scene[f'part{index}'] = part
        mask = silhouette()
        if layer == 'figure':
            scene['pane'] = panel(GLASS, PANE / 2, sky() * mask, '-z')
        elif layer == 'glass':
            scene['pane'] = panel(GLASS, PANE / 2, sky() * (1. - mask), '-z')
            scene['sill'] = panel((0., .0125, 7.934), (.465, .0060), 28., '-z')
        elif layer in SIDES:
            centre, half, way, _ = SIDES[layer]
            scene['side'] = panel(centre, half, 1., way)
        elif layer == 'annex':
            scene['door'] = panel((.93, 1.16, .5 * (OPENING[0] + OPENING[1])), (.44, 1.02), 1., '-x')
        self.scene = mi.load_dict(scene)
        self.paths = mi.load_dict({'type': 'path', 'max_depth': 6, 'hide_emitters': True})
        self.seed = 1

    # Kernels are compiled once per shape of problem. Seeds and extents stay
    # opaque so that every further batch reuses the compiled code.
    BATCH = 6_000_000

    def _batches(self, count, samples):
        while samples > 0:
            share = min(samples, max(1, self.BATCH // count))
            samples -= share
            self.seed += 1
            sampler = mi.load_dict({'type': 'independent'})
            sampler.seed(dr.opaque(mi.UInt32, self.seed), count * share)
            index = dr.arange(mi.UInt32, count * share) // dr.opaque(mi.UInt32, share)
            yield share, index, sampler

    def _collect(self, value, share):
        """Average neighbouring samples of one receiver, weighted to this source."""
        w = self.weight / self.weight.sum()
        if not isinstance(value, mi.Float):
            value = value[0] * float(w[0]) + value[1] * float(w[1]) + value[2] * float(w[2])
        value = dr.select(dr.isfinite(value), value, 0.)
        return np.array(dr.block_sum(value, share), dtype='float64') / share

    @staticmethod
    def _load(points):
        return mi.Point3f(*np.asarray(points, dtype='float32').T)

    def surface(self, points, normals, direct, indirect):
        """Reflected radiance of a white wall, and the visible share of the source."""
        count = len(points)
        lit, seen, bounce = np.zeros(count), np.zeros(count), np.zeros(count)
        at, facing = self._load(points), self._load(normals)

        def patch(index):
            si = dr.zeros(mi.SurfaceInteraction3f, dr.width(index))
            si.p = dr.gather(mi.Point3f, at, index)
            si.n = mi.Normal3f(dr.gather(mi.Point3f, facing, index))
            si.t = 1.
            si.sh_frame = mi.Frame3f(si.n)
            return si

        for share, index, sampler in self._batches(count, direct):
            si = patch(index)
            sample, value = self.scene.sample_emitter_direction(si, sampler.next_2d(), False)
            cosine = dr.maximum(dr.dot(si.n, sample.d), 0.)
            clear = (cosine > 0.) & (sample.pdf > 0.) & ~self.scene.ray_test(si.spawn_ray_to(sample.p))
            value = value * cosine * dr.select(clear, dr.inv_pi, 0.)
            dr.eval(value, clear)
            lit += self._collect(value, share) * share / direct
            seen += self._collect(dr.select(clear, mi.Float(1.), 0.), share) * share / direct
        for share, index, sampler in self._batches(count, indirect):
            si = patch(index)
            ray = si.spawn_ray(si.to_world(mi.warp.square_to_cosine_hemisphere(sampler.next_2d())))
            value, _, _ = self.paths.sample(self.scene, sampler, mi.RayDifferential3f(ray))
            bounce += self._collect(value, share) * share / indirect
        return lit, seen, bounce

    def volume(self, points, direct, indirect):
        """Mean radiance and its first moment at free points in the room."""
        count = len(points)
        at = self._load(points)
        mean, moment = np.zeros(count), np.zeros((count, 3))

        def add(value, d, share, samples):
            nonlocal mean, moment
            w = self.weight / self.weight.sum()
            grey = value[0] * float(w[0]) + value[1] * float(w[1]) + value[2] * float(w[2])
            grey = dr.select(dr.isfinite(grey), grey, 0.)
            dr.eval(grey, d)
            mean += self._collect(grey, share) * share / samples
            for axis in range(3):
                moment[:, axis] += self._collect(grey * d[axis], share) * share / samples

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

    def buried(self, points, rays=24):
        """Points inside a closed solid see mostly the backs of its faces."""
        backs = np.zeros(len(points))
        at = self._load(points)
        for share, index, sampler in self._batches(len(points), rays):
            d = mi.warp.square_to_uniform_sphere(sampler.next_2d())
            hit = self.scene.ray_intersect(mi.Ray3f(dr.gather(mi.Point3f, at, index), d))
            behind = hit.is_valid() & (dr.dot(hit.n, d) > 0.)
            backs += self._collect(dr.select(behind, mi.Float(1.), 0.), share) * share / rays
        return backs > .3

    def contact(self, points, normals, reach=.34, rays=48):
        """Open share of the hemisphere within arm's reach."""
        total = np.zeros(len(points))
        at, facing = self._load(points), self._load(normals)
        for share, index, sampler in self._batches(len(points), rays):
            si = dr.zeros(mi.SurfaceInteraction3f, dr.width(index))
            si.p = dr.gather(mi.Point3f, at, index)
            si.n = mi.Normal3f(dr.gather(mi.Point3f, facing, index))
            si.t, si.sh_frame = 1., mi.Frame3f(si.n)
            ray = si.spawn_ray(si.to_world(mi.warp.square_to_cosine_hemisphere(sampler.next_2d())))
            ray.maxt = reach
            total += self._collect(dr.select(self.scene.ray_test(ray), mi.Float(0.), 1.), share) * share / rays
        return total


# One chart per plane: size in metres, a map from chart to room, and the way in.
CHARTS = {
    'lantern': ((4., HEIGHT), lambda u, v: (HALF, HEIGHT - v, NEAR + u), (1, 0, 0)),
    'coats': ((4., HEIGHT), lambda u, v: (-HALF, HEIGHT - v, NEAR + u), (-1, 0, 0)),
    'door': ((2 * HALF, HEIGHT), lambda u, v: (u - HALF, HEIGHT - v, FAR), (0, 0, 1)),
    'floor': ((4., 2 * HALF), lambda u, v: (v - HALF, 0., NEAR + u), (0, -1, 0)),
    'ceiling': ((4., 2 * HALF), lambda u, v: (v - HALF, HEIGHT, NEAR + u), (0, 1, 0)),
}
DEPTH = {'lantern': .07, 'coats': .07, 'door': .118, 'floor': .03, 'ceiling': .03}


def layout(texel):
    """Pixel rectangles, in atlas order. The shader repeats these numbers."""
    shape = {k: (round(size[0] * texel), round(size[1] * texel)) for k, (size, _, _) in CHARTS.items()}
    edge = 2 * GUTTER
    place = {'lantern': (GUTTER, GUTTER)}
    place['coats'] = (GUTTER, place['lantern'][1] + shape['lantern'][1] + edge)
    place['door'] = (GUTTER + shape['lantern'][0] + edge, GUTTER)
    place['floor'] = (GUTTER, place['coats'][1] + shape['coats'][1] + edge)
    place['ceiling'] = (GUTTER, place['floor'][1] + shape['floor'][1] + edge)
    width = max(place[k][0] + shape[k][0] for k in shape) + GUTTER
    height = max(place[k][1] + shape[k][1] for k in shape) + GUTTER
    return shape, place, (4 * -(-width // 4), 4 * -(-height // 4))


def receivers(tracer, name, texel):
    """The front of the panelling, rails, notices and tiles, texel by texel."""
    size, room, inward = CHARTS[name]
    w, h = round(size[0] * texel), round(size[1] * texel)
    v, u = np.mgrid[:h, :w]
    u, v = (u.ravel() + .5) / w * size[0], (v.ravel() + .5) / h * size[1]
    plane = np.stack(np.broadcast_arrays(*[np.asarray(c, dtype='float64') for c in room(u, v)]), 1)
    inward = np.array(inward, dtype='float64')
    start = plane - inward * DEPTH[name]
    ray = mi.Ray3f(mi.Point3f(*start.T.astype('f4')), mi.Vector3f(*np.broadcast_to(inward, start.shape).T.astype('f4')))
    ray.maxt = DEPTH[name] + .012
    hit = tracer.scene.ray_intersect(ray)
    valid = np.array(hit.is_valid())
    travel = np.where(valid, np.array(hit.t), DEPTH[name])
    normal = np.array(hit.n).reshape(3, -1).T * -1.
    facing = normal @ inward
    normal = np.where((facing > .55)[:, None], -normal, -inward)
    return start + inward * (travel[:, None] - .0012), normal, valid.reshape(h, w)


def spread(image, valid):
    """Carry the nearest traced value into texels that nobody can see."""
    if valid.all():
        return image
    _, index = ndimage.distance_transform_edt(~valid, return_indices=True)
    return image[tuple(index)]


def soften(image, sigma):
    return ndimage.gaussian_filter(image, (sigma, sigma), mode='nearest')


def bake_surfaces(args, folder, layers):
    shape, place, size = layout(TEXEL)
    for k in ('figure', 'glass', 'lantern', *SIDES, 'annex', 'glass_seen', 'lantern_seen', 'contact'):
        layers.setdefault(k, np.zeros(size[::-1]))
    coarse = 24 if args.draft else 40
    direct, indirect = (24, 96) if args.draft else (96, 512)

    def store(layer, name, image):
        padded = np.pad(image, GUTTER, mode='edge')
        x, y = place[name][0] - GUTTER, place[name][1] - GUTTER
        layers[layer][y:y + padded.shape[0], x:x + padded.shape[1]] = padded

    for layer in ('figure', 'glass', 'lantern', *SIDES, 'annex'):
        if args.source and args.source not in (layer, 'glass' if layer == 'figure' else 'office' if layer in SIDES else ''):
            continue
        start = time.time()
        tracer = Tracer(layer, folder)
        for name in CHARTS:
            points, normals, valid = receivers(tracer, name, TEXEL)
            lit, seen, _ = tracer.surface(points, normals, direct, 0)
            lit, seen = (spread(v.reshape(valid.shape), valid) for v in (lit, seen))
            points, normals, rough = receivers(tracer, name, coarse)
            _, _, bounce = tracer.surface(points, normals, 0, indirect)
            bounce = soften(spread(bounce.reshape(rough.shape), rough), 1.15 if args.draft else .7)
            zoom = [a / b for a, b in zip(valid.shape, rough.shape)]
            grid = np.mgrid[:valid.shape[0], :valid.shape[1]].astype('float64')
            grid = [(g + .5) / z - .5 for g, z in zip(grid, zoom)]
            bounce = ndimage.map_coordinates(bounce, grid, order=1, mode='nearest')
            store(layer, name, soften(lit, .9 if args.draft else .55) + bounce)
            if layer in ('glass', 'lantern'):
                store(layer + '_seen', name, soften(seen, .8))
            if layer == 'glass':
                points, normals, valid = receivers(tracer, name, TEXEL)
                contact = tracer.contact(points, normals, rays=24 if args.draft else 96)
                store('contact', name, soften(spread(contact.reshape(valid.shape), valid), .8))
        print(f'  surfaces {layer:8} {time.time() - start:5.1f} s  peak {layers[layer].max():.4f}  p99 {np.quantile(layers[layer], .99):.5f}  median {np.median(layers[layer]):.6f}', flush=True)
    return layers


def bake_field(args, folder, fields):
    nx, ny, nz = FIELD_SIZE
    z, y, x = np.mgrid[:nz, :ny, :nx]
    points = np.stack([x, y, z], -1).reshape(-1, 3) * FIELD_STEP + FIELD_ORIGIN + FIELD_STEP * .5
    direct, indirect = (24, 48) if args.draft else (64, 256)
    for layer in ('glass', 'lantern', *SIDES, 'annex'):
        if args.source and args.source not in (layer, 'office' if layer in SIDES else ''):
            continue
        start = time.time()
        parts = ['figure', 'glass'] if layer == 'glass' else [layer]
        mean, moment, buried = 0., 0., None
        for part in parts:
            tracer = Tracer(part, folder)
            m, d = tracer.volume(points, direct // len(parts), indirect // len(parts))
            mean, moment = mean + m, moment + d
            if buried is None:
                buried = tracer.buried(points).reshape(nz, ny, nx)
        mean = mean.reshape(nz, ny, nx)
        moment = moment.reshape(nz, ny, nx, 3)
        # Blur only between free voxels, then push the result into the solids.
        free = (~buried).astype('float64')
        share = ndimage.gaussian_filter(free, .6) + 1e-9
        mean = ndimage.gaussian_filter(mean * free, .6) / share
        moment = np.stack([ndimage.gaussian_filter(moment[..., i] * free, .6) / share for i in range(3)], -1)
        _, index = ndimage.distance_transform_edt(buried, return_indices=True)
        fields[layer] = (mean[tuple(index)], moment[tuple(index)])
        print(f'  field    {layer:8} {time.time() - start:5.1f} s  p99 {np.quantile(mean, .99):.5f}  median {np.median(mean):.6f}  buried {buried.mean():.2f}', flush=True)
    return fields


def encode(value, scale):
    return np.clip((np.maximum(value, 0.) / scale)**(1 / 3) * 255. + .5, 0, 255).astype('uint8')


def pack(layers, fields):
    layers = {**layers, 'office': sum(share * layers[k] for k, (*_, share) in SIDES.items())}
    fields = {**fields, 'office': [sum(share * fields[k][i] for k, (*_, share) in SIDES.items()) for i in (0, 1)]}
    order = ('figure', 'glass', 'lantern', 'office')
    scale = {k: float(np.quantile(layers[k], .9995)) for k in (*order, 'annex')}
    Image.fromarray(np.stack([encode(layers[k], scale[k]) for k in order], -1), 'RGBA').save(FINISHES / 'hall_light.png', optimize=True)
    plain = lambda v: np.clip(v * 255. + .5, 0, 255).astype('uint8')
    Image.fromarray(np.stack([encode(layers['annex'], scale['annex']), plain(layers['glass_seen']),
                              plain(layers['lantern_seen']), plain(layers['contact'])], -1), 'RGBA').save(FINISHES / 'hall_shade.png', optimize=True)
    nx, ny, nz = FIELD_SIZE
    names = ('glass', 'lantern', 'office', 'annex')
    ambient = {k: float(np.quantile(fields[k][0], .9995)) for k in names}
    block = np.zeros((nz, ny, nx * 4, 4), 'uint8')
    for i, k in enumerate(names):
        mean, moment = fields[k]
        lean = np.clip(moment / np.maximum(mean, 1e-9)[..., None], -1., 1.)
        part = np.concatenate([lean * .5 + .5, np.zeros((*mean.shape, 1))], -1)
        block[:, :, i * nx:(i + 1) * nx, :3] = np.clip(part[..., :3] * 255. + .5, 0, 255)
        block[:, :, i * nx:(i + 1) * nx, 3] = encode(mean, ambient[k])
    columns, rows = 8, nz // 8
    sheet = block.reshape(rows, columns, ny, nx * 4, 4).transpose(0, 2, 1, 3, 4).reshape(rows * ny, columns * nx * 4, 4)
    Image.fromarray(sheet, 'RGBA').save(FINISHES / 'hall_field.png', optimize=True)
    shape, place, size = layout(TEXEL)
    rows_text = '\n'.join(
        f'const vec4 HALL_{k.upper()} = vec4({place[k][0] / size[0]:.7f},{place[k][1] / size[1]:.7f},{shape[k][0] / size[0]:.7f},{shape[k][1] / size[1]:.7f});'
        for k in CHARTS)
    vector = lambda values: ','.join(f'{v:.7f}' for v in values)
    (ROOT / 'game/world/hall_scale.gdshaderinc').write_text(f'''// Written by tools/station/radiance.py with the maps that it describes.
const vec4 HALL_SURFACE_SCALE = vec4({vector(scale[k] for k in order)});
const float HALL_ANNEX_SCALE = {scale['annex']:.7f};
const vec4 HALL_FIELD_SCALE = vec4({vector(ambient[k] for k in names)});
const vec3 HALL_FIELD_ORIGIN = vec3({vector(FIELD_ORIGIN)});
const vec3 HALL_FIELD_SPAN = vec3({vector(np.array(FIELD_SIZE) * FIELD_STEP)});
// Offset and size of each chart in the atlas.
{rows_text}
''')
    for name in ('hall_light', 'hall_shade', 'hall_field'):
        print(f'  {name}.png {(FINISHES / (name + ".png")).stat().st_size / 1e6:.2f} MB')


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--draft', action='store_true')
    parser.add_argument('--only', choices=['surfaces', 'field'])
    parser.add_argument('--source', choices=['glass', 'lantern', 'office', *SIDES, 'annex'],
                        help='trace this source again and keep the others from the last bake')
    parser.add_argument('--pack', action='store_true', help='write the maps again from the last bake')
    args = parser.parse_args()
    if not args.pack and not SOURCE.exists():
        sys.exit('Export the station first: godot --headless --path game -s ../tools/station/radiance.gd')
    cache = ROOT / 'build/station/radiance_cache.npz'
    kept = dict(np.load(cache, allow_pickle=True)) if cache.exists() else {}
    if args.pack:
        return pack(kept['layers'].item(), kept['fields'].item())
    with tempfile.TemporaryDirectory() as folder:
        layers = kept['layers'].item() if 'layers' in kept else {}
        fields = kept['fields'].item() if 'fields' in kept else {}
        if args.only != 'field' or not layers:
            layers = bake_surfaces(args, folder, layers)
        if args.only != 'surfaces' or not fields:
            fields = bake_field(args, folder, fields)
    np.savez(cache, layers=np.array(layers, dtype=object), fields=np.array(fields, dtype=object))
    pack(layers, fields)


if __name__ == '__main__':
    main()
