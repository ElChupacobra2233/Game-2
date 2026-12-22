"""Creases that hands leave in paper: a tile for the map, the pad and forms.

    python tools/desk/crumple.py

writes game/desk/crumple.png, 240 mm at 1024 dots. Red and green hold the
slope of the sheet (127.5 is level, full scale is 0.5), blue how far the ink
has cracked along a crease. Sharp folds with flat facets between them, and
long soft waves where damp has relaxed the stock.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SIZE = 1024
SPAN = 240.
DOT = SIZE / SPAN


def main():
    rng = np.random.default_rng(1965)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / DOT
    height, crack = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))

    def crease(cx, cy, angle, length, rise, reach):
        """A fold of the given length in mm. The sheet falls off in planes."""
        dx = (x - cx + SPAN / 2) % SPAN - SPAN / 2
        dy = (y - cy + SPAN / 2) % SPAN - SPAN / 2
        along = dx * np.cos(angle) + dy * np.sin(angle)
        off = -dx * np.sin(angle) + dy * np.cos(angle)
        off = off + .9 * np.sin(along * .11 + cx) + .35 * np.sin(along * .37 + cy)
        end = np.clip(1. - np.abs(along) / (.5 * length), 0., 1.)
        end = end * end * (3. - 2. * end)
        body = np.clip(1. - np.abs(off) / reach, 0., 1.)
        height[:] += rise * end * body ** 1.35
        crack[:] = np.maximum(crack, end ** .5 * np.exp(-(off / .34) ** 2) * min(1., abs(rise) / .42))

    for k in range(46):
        crease(*rng.uniform(0, SPAN, 2), rng.uniform(0, np.pi), rng.uniform(26, 96), rng.normal(0, .34), rng.uniform(8, 26))
    # One corner was screwed up in a fist and pulled flat again.
    for k in range(70):
        a = rng.uniform(0, 2 * np.pi)
        r = 34. * rng.random() ** .6
        crease(150 + r * np.cos(a), 92 + r * np.sin(a), rng.uniform(0, np.pi), rng.uniform(8, 34), rng.normal(0, .23), rng.uniform(3, 9))
    waves = ndimage.gaussian_filter(rng.standard_normal((SIZE, SIZE)), 11 * DOT, mode='wrap')
    height += waves / waves.std() * .30
    tooth = ndimage.gaussian_filter(rng.standard_normal((SIZE, SIZE)), .8, mode='wrap')
    fine = height + tooth / tooth.std() * .0035
    slope = [(np.roll(fine, -1, axis) - np.roll(fine, 1, axis)) * .5 * DOT for axis in (1, 0)]
    crack *= np.clip(.55 + 1.1 * ndimage.gaussian_filter(rng.standard_normal((SIZE, SIZE)), 1.1, mode='wrap') * 1.9, 0., 1.)
    sheet = np.stack([.5 + s for s in slope] + [crack], -1)
    Image.fromarray(np.clip(np.round(sheet * 255.), 0, 255).astype('u1')).save(ROOT / 'game/desk/crumple.png', optimize=True)
    print('crumple.png slope', [round(float(s.std()), 4) for s in slope], round(float(np.abs(slope[0]).max()), 3), round(float(crack.mean()), 4))


if __name__ == '__main__':
    main()
