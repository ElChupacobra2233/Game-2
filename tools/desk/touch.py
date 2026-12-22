"""What thirty-six years of hands leave on plastic, metal and varnish.

    python tools/desk/touch.py

writes game/desk/touch.png, one tile of 192 mm at 1024 dots, for everything
that stands on the desk (game/desk/desk_light.gdshaderinc):

    red     grease: prints with their ridges, thumbs that slid, wiped streaks
    green   dust: grains, lint, short hairs, thicker where nobody wipes
    blue    hair lines, strength * cos(2 * angle)
    alpha   hair lines, strength * sin(2 * angle)

The double angle blends without a preferred side, so a lower mip level is a
haze and not a wrong direction.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SIZE = 1024
SPAN = 192.                 # Millimetres.
DOT = SIZE / SPAN
RNG = np.random.default_rng(3103)


def cloud(scale, seed, octaves=1):
    """Tiling noise with a feature size in millimetres, 0 to 1."""
    rng = np.random.default_rng(seed)
    out = np.zeros((SIZE, SIZE))
    for k in range(octaves):
        out += ndimage.gaussian_filter(rng.standard_normal((SIZE, SIZE)), scale * DOT / 2.4 / 2 ** k, mode='wrap') \
            * (scale * DOT / 2 ** k) * .62 ** k
    order = np.argsort(np.argsort(out, axis=None)).reshape(out.shape)
    return order / (out.size - 1)


def stamp(sheet, x, y, patch, mode='max'):
    """Lay a patch down around a middle point and wrap it round the tile."""
    h, w = patch.shape
    rows = (np.arange(h) + int(round(y)) - h // 2) % SIZE
    cols = (np.arange(w) + int(round(x)) - w // 2) % SIZE
    at = np.ix_(rows, cols)
    sheet[at] = np.maximum(sheet[at], patch) if mode == 'max' else sheet[at] + patch


def fingerprint(seed, slide=0.):
    """One pad of a finger, 16 by 22 mm, with ridges 0.48 mm apart."""
    rng = np.random.default_rng(seed)
    r = int(15 * DOT)
    y, x = np.mgrid[-r:r + 1, -r:r + 1] / DOT
    a = rng.uniform(-.5, .5) + (np.pi if rng.random() < .5 else 0.)
    x, y = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a)
    core = rng.uniform(-1.4, 1.4), rng.uniform(-1., 3.)
    # A loop: rings round the core that open out towards one side.
    wide = 1. + .022 * (y - core[1])
    ring = np.hypot((x - core[0]) * wide, (y - core[1]) * np.where(y < core[1], .82, .45))
    warp = ndimage.gaussian_filter(rng.standard_normal(x.shape), 2.4 * DOT) * 2.4 * DOT * 1.6
    ridge = .5 + .5 * np.cos(2 * np.pi * (ring + warp * .32) / .52)
    ridge = np.clip(ridge * 1.9 - .30, 0., 1.)
    pad = np.hypot(x / 7.2, y / 9.8)
    pressed = np.clip((1. - pad) * 4.2, 0., 1.)
    spot = ndimage.gaussian_filter(rng.standard_normal(x.shape), .9 * DOT) * .9 * DOT * 3.4
    pressed *= np.clip(.74 + .30 * spot, 0., 1.)
    out = pressed * (.26 + .74 * ridge)
    if slide:
        n = int(slide * DOT)
        out = ndimage.uniform_filter1d(out, n, axis=0, mode='constant') * 1.35 + .35 * out
    return np.clip(out, 0., 1.)


def grease():
    out = np.zeros((SIZE, SIZE))
    # The heel of a hand and a sleeve leave large dull patches first.
    film = np.clip((cloud(34., 11, 3) - .50) * 2.6, 0., 1.) * (.45 + .55 * cloud(3., 12, 2))
    out += .34 * film
    for k in range(17):
        x, y = RNG.uniform(0, SIZE, 2)
        group = 1 if k % 3 else 3
        for j in range(group):
            power = RNG.uniform(.34, .92)
            stamp(out, x + j * 17.5 * DOT, y + (j == 1) * -5. * DOT + RNG.normal(0, 9),
                  fingerprint(100 + 7 * k + j, RNG.uniform(4., 13.) if RNG.random() < .4 else 0.) * power)
    # A cloth drags what it does not lift into long faint arcs.
    y, x = np.mgrid[0:SIZE, 0:SIZE] / DOT
    for k in range(5):
        cx, cy = RNG.uniform(-150, 340, 2)
        ring = np.hypot(x - cx, y - cy)
        thread = np.random.default_rng(700 + k).standard_normal(4096)
        thread = ndimage.gaussian_filter1d(thread, 2.2) * 3.2
        lane = np.interp(ring * 5.2, np.arange(4096), thread)
        mid = RNG.uniform(110, 210)
        inside = np.exp(-((ring - mid) / 13.) ** 2)
        fade = np.clip(x / 26., 0, 1) * np.clip((SPAN - x) / 26., 0, 1) * np.clip(y / 26., 0, 1) * np.clip((SPAN - y) / 26., 0, 1)
        out *= 1. - .55 * inside * fade
        out += np.clip(lane, 0., 1.) * .30 * inside * fade
    return np.clip(out, 0., 1.)


def hair(length, seed, bend):
    """Points of a curved thread in millimetres."""
    rng = np.random.default_rng(seed)
    n = max(6, int(length * DOT * 1.6))
    turn = np.cumsum(rng.normal(0., bend, n)) + rng.uniform(0, 2 * np.pi)
    turn = ndimage.gaussian_filter1d(turn, 5, mode='nearest')
    step = length / n
    return np.stack([np.cumsum(np.cos(turn)) * step, np.cumsum(np.sin(turn)) * step], 1), turn


def splat(sheet, points, weight):
    """Add points given in dots with bilinear weights, wrapped."""
    x, y = points[:, 0], points[:, 1]
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - ix, y - iy
    for dx, dy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        np.add.at(sheet, ((iy + dy) % SIZE, (ix + dx) % SIZE), w * weight)


def dust():
    rng = np.random.default_rng(41)
    drift = .35 + .95 * cloud(26., 42, 3)
    grain = rng.exponential(1., (SIZE, SIZE)) ** 1.6
    grain = np.clip(grain / 7.5, 0., 1.)
    speck = np.zeros((SIZE, SIZE))
    n = 5200
    at = rng.uniform(0, SIZE, (n, 2))
    splat(speck, at, rng.lognormal(-.35, .75, n) * drift[at[:, 1].astype(int), at[:, 0].astype(int)])
    speck = np.maximum(speck, ndimage.gaussian_filter(speck, .55, mode='wrap') * 1.5)
    lint = np.zeros((SIZE, SIZE))
    for k in range(120):
        points, _ = hair(rng.lognormal(.75, .55), 4000 + k, .09)
        splat(lint, points * DOT + rng.uniform(0, SIZE, 2), rng.uniform(.22, .6))
    for k in range(260):
        points, _ = hair(rng.uniform(.4, 1.3), 5000 + k, .22)
        splat(lint, points * DOT + rng.uniform(0, SIZE, 2), rng.uniform(.25, .7))
    out = .30 * drift + .42 * grain * drift + .62 * np.clip(speck, 0, 1.4) + .75 * np.clip(lint, 0, 1.)
    return np.clip(out * .72, 0., 1.)


def lines():
    """Hair lines with their direction. Most follow a cloth, some a ring or
    the corner of a book, and a few are deep."""
    rng = np.random.default_rng(77)
    c, s = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))

    def draw(start, angle, length, bend, power):
        n = max(4, int(length * DOT * 1.5))
        t = np.linspace(0., 1., n)
        turn = angle + bend * (t - .5)
        step = length * DOT / n
        points = np.stack([start[0] + np.cumsum(np.cos(turn)) * step, start[1] + np.cumsum(np.sin(turn)) * step], 1)
        # Pressure comes and goes along a stroke.
        press = power * np.clip(np.sin(np.pi * np.clip(t, .02, .98)) ** .5, 0, 1) \
            * (.62 + .38 * np.sin(t * rng.uniform(5, 19) + rng.uniform(0, 6)))
        press *= DOT * length / n
        splat(c, points, press * np.cos(2 * turn))
        splat(s, points, press * np.sin(2 * turn))

    for k in range(2100):
        draw(rng.uniform(0, SIZE, 2), rng.uniform(0, np.pi), rng.lognormal(2.1, .62), rng.normal(0, .25), rng.lognormal(-1.35, .5))
    for k in range(64):
        at, angle, arc = rng.uniform(0, SIZE, 2), rng.uniform(0, np.pi), rng.normal(0, .8)
        for j in range(rng.integers(5, 22)):
            off = rng.normal(0, 4.2 * DOT, 2)
            draw(at + off, angle + rng.normal(0, .035), rng.uniform(12, 46), arc, rng.lognormal(-1.55, .45))
    for k in range(70):
        draw(rng.uniform(0, SIZE, 2), rng.uniform(0, np.pi), rng.uniform(3, 26), rng.normal(0, .3), rng.uniform(.6, 1.))
    size = np.hypot(c, s)
    keep = np.minimum(size, 1.) / np.maximum(size, 1e-6)
    return c * keep, s * keep


def main():
    c, s = lines()
    sheet = np.stack([grease(), dust(), .5 + .5 * c, .5 + .5 * s], -1)
    data = np.clip(np.round(sheet * 255.), 0, 255).astype('u1')
    Image.fromarray(data, 'RGBA').save(ROOT / 'game/desk/touch.png', optimize=True)
    print('touch.png', [round(float(sheet[..., k].mean()), 3) for k in range(4)], round(float(np.hypot(c, s).mean()), 3))


if __name__ == '__main__':
    main()
