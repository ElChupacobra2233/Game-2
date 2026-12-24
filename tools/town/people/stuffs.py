"""Tiles of what the room kit has no sheet for: hair, curls, felt, plain weave.

    python tools/town/people/stuffs.py            # game/town/people/<name>.webp and <name>_relief.webp

Colour is close to white, the dye comes with the figure. relief: slopes, how sunk, how high.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

OUT = Path(__file__).resolve().parents[3] / 'game/town/people'
N = 512

SIDE = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://town/people/{name}"

[params]

compress/mode=2
compress/high_quality=true
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
'''


def even(a):
    a = a - a.min()
    return a / max(a.max(), 1e-9)


def threads(count, length, width, bend, seed, along=None, spread=.12):
    """many fine threads laid over each other, repeating at the borders. Height and a tone of their own"""
    rng = np.random.default_rng(seed)
    high, tone = np.zeros((N, N)), np.full((N, N), .5)
    yy, xx = np.mgrid[-2:3, -2:3]
    for i in range(count):
        a = rng.uniform(0, 2 * np.pi) if along is None else along + rng.normal(0, spread)
        p = rng.uniform(0, N, 2)
        n = int(length * rng.uniform(.6, 1.3))
        t = np.arange(n)
        w = a + bend * np.sin(t / n * rng.uniform(3, 9) + rng.uniform(0, 6)) + (bend * 2 * t / n if along is None else 0)
        q = p + np.cumsum(np.stack([np.sin(w), np.cos(w)], 1), 0)
        h = (i / count) * .6 + .4 * np.sin(np.pi * t / n)
        c = rng.uniform(.2, 1.)
        for d in np.arange(-width, width + .5, .5):
            x = (q + d * np.stack([np.cos(w), -np.sin(w)], 1)).astype(int) % N
            e = h * (1 - (d / (width + .5)) ** 2 * .7)
            m = e > high[x[:, 0], x[:, 1]]
            high[x[m, 0], x[m, 1]] = e[m]; tone[x[m, 0], x[m, 1]] = c
    return ndimage.gaussian_filter(high, .6, mode='wrap'), ndimage.gaussian_filter(tone, .5, mode='wrap')


def save(name, high, tone, gain, rough, dark=.45, dye=(1., 1., 1.)):
    gy, gx = np.gradient(np.pad(high, 2, mode='wrap'))
    gx, gy = gx[2:-2, 2:-2] * gain, gy[2:-2, 2:-2] * gain
    slope = np.stack([-gx, gy], -1)
    l = np.maximum(1, np.hypot(*slope.T).T)[..., None]
    slope = slope / l
    sunk = np.clip(1 - 2.2 * np.maximum(ndimage.gaussian_filter(high, 6, mode='wrap') - high, 0), .25, 1)
    shade = (1 - dark + dark * tone)
    rgba = lambda *c: (np.clip(np.stack(np.broadcast_arrays(*c), -1), 0, 1) * 255 + .5).astype('u1')
    Image.fromarray(rgba(shade * dye[0], shade * dye[1], shade * dye[2], rough + .15 * (tone - .5)), 'RGBA').save(OUT / (name + '.webp'), quality=92, method=4, exact=True)
    Image.fromarray(rgba(.5 + .5 * slope[..., 0], .5 + .5 * slope[..., 1], sunk, even(high)), 'RGBA').save(OUT / (name + '_relief.webp'), quality=94, method=4, exact=True)
    for f in (name + '.webp', name + '_relief.webp'):
        side = OUT / (f + '.import')
        if not side.exists():
            side.write_text(SIDE.format(name=f))
    print(name, 'mean', shade.mean().round(3))


def drops(n, metres, seed):
    """rain on something that no water gets into, seen square on: a few drops, more of them here than there, and some
    that have run down (-v) and left a trail. Height in metres"""
    rng = np.random.default_rng(seed)
    px = metres / n
    high = np.zeros((n, n))
    many = ndimage.gaussian_filter(rng.standard_normal((n, n)), n * .075, mode='wrap')
    many = np.clip((many - many.mean()) / many.std() * .55 + .35, 0, 1)

    def drop(y, x, r, long=1., full=.80):
        k = int(r * 1.4 * long / px) + 2
        y0, x0 = int(y), int(x)
        yy, xx = np.mgrid[-k:k + 1, -k:k + 1]
        iy, ix = (yy + y0) % n, (xx + x0) % n
        a, d = np.arctan2(yy, xx), np.hypot(yy / long, xx) * px
        t = np.clip(d / (r * (1 + .12 * np.sin(2 * a + rng.uniform(0, 6)) + .07 * np.sin(3 * a + rng.uniform(0, 6)))), 0, 1)
        high[iy, ix] = np.maximum(high[iy, ix], (np.sqrt(1.45 - t ** 2) - np.sqrt(.45)) * r * full * (t < 1))
    for low, top, count, full in ((.0027, .0042, 16, .42), (.0017, .0027, 44, .62), (.0009, .0017, 300, .80), (.0004, .0009, 3400, .80)):
        while count:
            y, x = rng.uniform(0, n, 2)
            if rng.random() < many[int(y), int(x)]:
                drop(y, x, rng.uniform(low, top), rng.uniform(1., 1.35), full); count -= 1
    for _ in range(12):
        y, x = rng.uniform(0, n, 2); r = rng.uniform(.0016, .0026)
        drop(y, x, r, 1.45)
        for _ in range(int(rng.uniform(.05, .14) / .0023)):
            y -= rng.uniform(.0010, .0036) / px; x += rng.normal(0, .00035) / px
            drop(y, x, rng.uniform(.0004, .0010), rng.uniform(1., 1.8))
    return high, high > 0


def make(want):
    go = lambda n: not want or n in want
    if go('hair'):                          # combed, along v
        h, t = threads(5200, 300, 1.1, .10, 3, along=np.pi / 2, spread=.05)
        h, t = h.T * 0 + h, t
        save('hair', h.T if False else h, t, 2.2, .62, .60)
    if go('curl'):
        h, t = threads(5200, 90, 1.1, 1.5, 5)
        save('curl', h, t, 2.4, .78, .50)
    if go('felt'):
        h, t = threads(9000, 46, .9, .9, 7)
        save('felt', h, t, 1.2, .95, .22)
    if go('weave'):                         # plain weave, 64 threads to a tile
        y, x = np.mgrid[:N, :N] / N
        rng = np.random.default_rng(9)
        k = 64
        a, b = np.floor(x * k).astype(int) % k, np.floor(y * k).astype(int) % k
        u, v = (x * k) % 1 - .5, (y * k) % 1 - .5
        over = (a + b) % 2 == 0
        hi = np.where(over, (1 - (2 * u) ** 2 * .8) * (1 - .55 * (2 * v) ** 2), (1 - (2 * v) ** 2 * .8) * (1 - .55 * (2 * u) ** 2))
        thick = rng.uniform(.75, 1.05, (2, k))
        hi = hi * np.where(over, thick[0][a], thick[1][b])
        tone = np.where(over, rng.uniform(.3, 1, k)[a], rng.uniform(.3, 1, k)[b])
        save('weave', ndimage.gaussian_filter(hi, .5, mode='wrap'), tone, 1.6, .88, .07)
    if go('wool'):                          # a gray blanket: twill of thick mixed yarn, with its nap raised. 56 threads to a tile
        y, x = np.mgrid[:N, :N] / N
        rng = np.random.default_rng(12)
        k = 56
        n = lambda s_, a: ndimage.gaussian_filter(rng.standard_normal((N, N)), s_, mode='wrap') * s_ * 3.5 * a
        x, y = x + n(9, .0016), y + n(9, .0016)
        a, b = np.floor(x * k).astype(int) % k, np.floor(y * k).astype(int) % k
        u, v = (x * k) % 1 - .5, (y * k) % 1 - .5
        turn_ = (a + b) % 4
        warp = turn_ < 2
        part = np.where(warp, (y * k + a) % 4, (x * k + b + 2) % 4)          # how far along the float over two threads
        bow = np.sin(np.pi * np.clip(part / 2, 0, 1)) ** .6
        hi = np.where(warp, 1 - (2 * u) ** 2 * .7, 1 - (2 * v) ** 2 * .7) * (.55 + .45 * bow)
        own = np.where(warp, rng.uniform(.25, .9, k)[a], rng.uniform(.25, .9, k)[b]) + n(2.2, .16) + n(14, .10)
        h, t = threads(5200, 30, .7, 1.1, 14)
        hi = ndimage.gaussian_filter(hi, 1.1, mode='wrap') * .62 + h * .55
        save('wool', hi, np.clip(own * .42 + .22 * t + .52 * even(hi) ** 1.3, 0, 1), 2.2, .96, .55, dye=(.517, .521, .512))
    if go('crease'):                        # what stays in cloth that has been worn wet: ridges between flat places
        fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
        rng = np.random.default_rng(21)

        def field(k, wide, lean=0., long=1.):
            c, s_ = np.cos(lean), np.sin(lean)
            r = np.hypot((fx * c + fy * s_) * long, (fy * c - fx * s_) / long)
            n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-((r - k) / wide) ** 2)).real
            return n / n.std()
        yy, xx = np.mgrid[:N, :N].astype(float)

        def warped(a, by):
            u, v = field(2.5, 1.2), field(2.5, 1.2)
            return ndimage.map_coordinates(a, [(yy + by * u) % N, (xx + by * v) % N], order=1, mode='grid-wrap')
        ridge = lambda n: np.exp(-np.abs(n) * 1.6)
        h = 1.0 * ridge(warped(field(4, 1.6, .3, 1.5), 22)) * np.clip(field(3, 1.5) * .5 + .6, 0, 1.2) + .55 * ridge(warped(field(9, 3., -.5, 1.4), 14)) * np.clip(field(4, 2) * .6 + .45, 0, 1.2) + .22 * ridge(warped(field(19, 5.), 8)) * np.clip(field(5, 2) * .6 + .4, 0, 1.)
        save('crease', ndimage.gaussian_filter(h, 1.6, mode='wrap'), np.full((N, N), .5), 9., .8, 0.)

    if go('crumple'):                       # what stays in thin plastic: flat places that meet in hard straight lines. u across a piece, v down it
        rng = np.random.default_rng(8); yy, xx = np.mgrid[:N, :N] / N
        def cloud(k, wide):
            fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
            n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-((np.hypot(fx, fy) - k) / wide) ** 2)).real
            return n / n.std()
        h = np.zeros((N, N))
        for kx, ky, high in ((3, 1, 1.), (2, -1, .8), (5, -2, .85), (4, 3, .55), (7, 1, .5), (1, 3, .30), (8, -5, .34), (11, 4, .26), (3, 7, .20), (13, -9, .16)):
            t = np.abs((kx * xx + ky * yy + rng.uniform() + .085 * cloud(2., 1.)) % 1 - .5) * 2         # a fold there and a fold back
            h += high / np.hypot(kx, ky) * t ** 1.25 * np.clip(.62 + .55 * cloud(2.5, 1.3), 0, 1.5)
        h = ndimage.gaussian_filter(h, 1.3, mode='wrap'); save('crumple', even(h), np.full((N, N), .5), 34. * np.ptp(h), .8, 0.)
        for f in ('crumple.webp', 'crumple.webp.import'): (OUT / f).unlink()            # Only its relief is used.

    if go('raincoat'):                      # smooth plastic with some of the rain still on it. .48 m, twice as fine as the others
        n, metres = 1024, .48
        high, on = drops(n, metres, 33)
        rng = np.random.default_rng(34)
        soft = lambda s_: even(ndimage.gaussian_filter(rng.standard_normal((n, n)), s_, mode='wrap'))
        up, right = np.roll(high, 1, 0) - np.roll(high, -1, 0), np.roll(high, -1, 1) - np.roll(high, 1, 1)
        slope = np.stack([-right, up], -1) / (2 * metres / n)
        slope = slope / np.maximum(1., np.hypot(*slope.T).T)[..., None]
        wet = ndimage.gaussian_filter(on.astype(float), .6, mode='wrap')
        dust = np.clip((soft(4) * .45 + soft(22) * .55 - .53) * 5, 0, 1) * (1 - wet)            # dried on in patches
        shade = .82 + .05 * (soft(44) - .5) - .04 * dust + wet * (.16 * np.clip(high / .0013, 0, 1) - .10)
        rough = (.215 + .05 * (soft(9) - .5) + .07 * dust) * (1 - wet) + .06 * wet
        rgba = lambda *c: (np.clip(np.stack(np.broadcast_arrays(*c), -1), 0, 1) * 255 + .5).astype('u1')
        Image.fromarray(rgba(shade, shade, shade, rough), 'RGBA').save(OUT / 'raincoat.webp', quality=92, method=4, exact=True)
        Image.fromarray(rgba(.5 + .5 * slope[..., 0], .5 + .5 * slope[..., 1], 1., even(high)), 'RGBA').save(OUT / 'raincoat_relief.webp', quality=94, method=4, exact=True)
        for f in ('raincoat.webp', 'raincoat_relief.webp'):
            if not (OUT / (f + '.import')).exists():
                (OUT / (f + '.import')).write_text(SIDE.format(name=f))
        print('raincoat drops cover', on.mean().round(3))


if __name__ == '__main__':
    make(sys.argv[1:])
