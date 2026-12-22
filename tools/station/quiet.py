"""Take the grain of the path tracer out of the baked light of the dispatch room.

office_light.py calls quiet() for the charts of the big surfaces and for the
cells of the volumes that light everything else.

    python tools/station/quiet.py OUT      # cleans copies of the packed sheets, to compare

With a hundred samples a texel the tubes, the sky and the lamp leave 20 to 45 %
of noise from one texel to the next. On a painted wall that reads as moss, on a
steel cabinet as clouds. Every value is averaged with those close by that lie in
the same light, which is judged from a blurred copy and then again from the first
result, so shadows and the lines of trim keep their edges.

Nothing is thrown away. Few paths find the hot spot under the lamp, and those that
do are too bright, but together they are right. What a spark has too much is given
to its surroundings, so the sum of the light stays as it was traced.
"""
from __future__ import annotations

import itertools
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

from radiance import spread


def blurred(light, seen, sigma):
    share = ndimage.gaussian_filter(seen, sigma) + 1e-9
    return np.stack([ndimage.gaussian_filter(light[..., k] * seen, sigma) / share for k in range(light.shape[-1])], -1)


def settle(light, seen, limit, tone, near, tones):
    """Cut down what is brighter than the limit and share the rest out near by,
    most of it where most light is: a dark corner behind a door stays dark."""
    kept = light * np.minimum(1., limit / np.maximum(tone, 1e-12))[..., None]
    base = kept[..., :tones].mean(-1, keepdims=True)
    share = base / np.maximum(blurred(base, seen, near), 1e-12)
    return kept + blurred(light - kept, seen, near) * np.minimum(share, 4.)


def quiet(image, valid=None, reach=8, step=(.34, .20), sparks=0., near=None, axes=2, tones=None):
    """image holds linear light on a grid of so many axes, with or without channels.
    The first channels, as many as tones says, judge the light; the others follow.
    A spark outshines the middle of its surroundings by more than that factor, and
    what it has too much is shared out over about so many cells as near says."""
    if valid is not None and not np.any(valid): return image
    flat = image.ndim == axes
    shape = image.shape[:axes]
    light = np.asarray(image, 'f4').reshape(*shape, -1)
    seen = np.ones(shape, 'f4') if valid is None else np.asarray(valid, 'f4')
    tones = tones or light.shape[-1]
    if sparks:
        filled = light if valid is None else spread(light, np.asarray(valid, bool)).astype('f4')
        tone = filled[..., :tones].mean(-1)
        every = 2 if axes == 2 else 1
        limit = ndimage.median_filter(tone[(slice(None, None, every),) * axes], 2 * reach + 1)
        for axis in range(axes): limit = np.repeat(limit, every, axis)
        light = settle(light, seen, sparks * limit[tuple(slice(0, n) for n in shape)], tone, near or .5 * reach, tones)
    guide = blurred(light[..., :tones], seen, .34 * reach)
    for pas, range_ in enumerate(step):
        if pas: guide = blurred(out[..., :tones], seen, .7)
        tone = guide.mean(-1)
        level = np.log(np.maximum(tone, 0.) + .03 * float(np.median(tone)) + 1e-12)
        total, weight = light * seen[..., None], seen.copy()
        # Half of the neighbours is enough, each pair serves both of its ends.
        for d in itertools.product(range(-reach, reach + 1), repeat=axes):
            away = sum(k * k for k in d)
            if d <= (0,) * axes or away > reach * reach + 1: continue
            here = tuple(slice(max(0, -k), n - max(0, k)) for k, n in zip(d, shape))
            there = tuple(slice(max(0, k), n - max(0, -k)) for k, n in zip(d, shape))
            far = (level[here] - level[there]) / range_
            alike = np.exp(-.5 * far * far - away / (.75 * reach)**2)
            a, b = alike * seen[there], alike * seen[here]
            total[here] += a[..., None] * light[there]
            weight[here] += a
            total[there] += b[..., None] * light[here]
            weight[there] += b
        out = np.where(weight[..., None] > 0., total / np.maximum(weight[..., None], 1e-9), light)
    if valid is not None: out = spread(out, np.asarray(valid, bool)).astype('f4')
    return out[..., 0] if flat else out


def main(folder):
    from PIL import Image
    sheets = Path(__file__).resolve().parents[2] / 'game' / 'world' / 'finishes'
    if len(sys.argv) > 2: sheets = Path(sys.argv[2])
    read = lambda n: (np.asarray(Image.open(sheets / f'room_{n}.png'), 'f4') / 255.)
    faces, shares, small = read('faces'), read('shares'), read('small')
    r = np.random.default_rng(3)
    pack = lambda v: np.clip(np.cbrt(np.maximum(v, 0.)) * 255. + r.random(v.shape), 0, 255).astype('u1')
    from office_light import CHARTS, FIELDS, GUTTER, TILES, layout
    lamp, light, tiny = faces[..., :3]**3, shares**3, small[..., 0]**3
    shape, place, _ = layout()
    for name in CHARTS:
        # The desk is charted four times finer and is clean already.
        if name == 'desk': continue
        x, y = place[name]
        into = np.s_[y - GUTTER:y + shape[name][1] + GUTTER, x - GUTTER:x + shape[name][0] + GUTTER]
        # In the sheets every spark has been drawn out to a spot of a dozen texels, which takes a wider look
        # than the bake does. No light falls straight from the lamp onto the ceiling.
        up = name == 'ceiling'
        lamp[into] = quiet(lamp[into], reach=16 if up else 12, sparks=1.5 if up else 2.5, near=40. if up else 28.)
        for k in range(4): light[into][..., k] = quiet(light[into][..., k], sparks=(0., 0., 4., 4.)[k])
        tiny[into] = quiet(tiny[into], sparks=4.)
    out = Path(folder)
    Image.fromarray(np.dstack([pack(lamp), (faces[..., 3] * 255 + .5).astype('u1')])).save(out / 'room_faces.png')
    Image.fromarray(pack(light)).save(out / 'room_shares.png')
    keep = (small * 255 + .5).astype('u1')
    keep[..., 0] = pack(tiny)
    Image.fromarray(keep).save(out / 'room_small.png')
    # A volume lies in slices, with one tile a source: how the light leans, and how much there is of it.
    for name, (_, _, (nx, ny, nz), columns) in FIELDS.items():
        sheet = np.asarray(Image.open(sheets / f'{name}.png'))
        rows = nz // columns
        block = sheet.reshape(rows, ny, columns, -1, 4).transpose(0, 2, 1, 3, 4).reshape(nz, ny, -1, 4).copy()
        for i, tile in enumerate(TILES):
            if tile == 'tint': continue
            into = np.s_[:, :, i * nx:(i + 1) * nx]
            cell = block[into] / 255.
            mean = cell[..., 3:]**3
            both = quiet(np.concatenate([mean, (cell[..., :3] * 2. - 1.) * mean], -1), reach=3, sparks=3., near=8., axes=3, tones=1)
            lean = np.clip(both[..., 1:] / np.maximum(both[..., :1], 1e-9), -1., 1.)
            block[into] = np.concatenate([np.clip((lean * .5 + .5) * 255. + .5, 0, 255).astype('u1'), pack(both[..., :1])], -1)
        sheet = block.reshape(rows, columns, ny, -1, 4).transpose(0, 2, 1, 3, 4).reshape(sheet.shape)
        Image.fromarray(sheet).save(out / f'{name}.png')


if __name__ == '__main__':
    main(sys.argv[1])
