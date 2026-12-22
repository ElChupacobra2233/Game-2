"""The grain of one oak strip as it shows from arm's length.

    python tools/duty/board.py

writes game/duty/board.png: 256 mm at 1024 dots, tiling, the grain along x.
Red and green are the slope of the surface (level at 127.5, full scale 0.5),
blue scales the pigment (127.5 leaves it alone), alpha is how much varnish is
left. mill.py keeps what is larger than a finger: strips, knots, rings, wear.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2] / 'game/duty/board.png'
SIZE, SPAN, FINE = 1024, 256., 3
DOT = SIZE / SPAN


def noise(rng, across, along):
    """Unit noise with the given reach in mm across and along the grain."""
    field = ndimage.gaussian_filter(rng.standard_normal((SIZE, SIZE)), (across * DOT, along * DOT), mode='wrap')
    return field / field.std()


def strokes(items):
    """Lines given in mm as (x, y, angle, length, width, value), wrapped."""
    side = SIZE * FINE
    sheet = Image.new('L', (side, side))
    pen = ImageDraw.Draw(sheet)
    k = DOT * FINE
    for x, y, angle, length, width, value in items:
        dx, dy = np.cos(angle) * length * .5, np.sin(angle) * length * .5
        for ox in (-SPAN, 0, SPAN):
            for oy in (-SPAN, 0, SPAN):
                if abs(x + ox - SPAN / 2) > SPAN / 2 + length or abs(y + oy - SPAN / 2) > SPAN / 2 + length: continue
                bend = .06 * length * np.sin(x * 7.)
                run = [((x + ox + t * dx - (1 - t * t) * bend * np.sin(angle)) * k, (y + oy + t * dy + (1 - t * t) * bend * np.cos(angle) * .3) * k) for t in (-1, -.5, 0, .5, 1)]
                pen.line(run, int(value), max(1, round(width * k)), joint='curve')
    return np.asarray(sheet.resize((SIZE, SIZE), Image.Resampling.BOX), float) / 255.


def main():
    rng = np.random.default_rng(1961)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / DOT
    # Rings run the length of the strip. The pores of each spring lie in rows.
    drift = 1.5 * noise(rng, 9, 60) + .35 * noise(rng, 2.5, 22)
    rings = 74
    phase = (y + drift) * rings / SPAN % 1.
    spring = np.exp(-(np.minimum(phase, 1 - phase) / .17) ** 2)
    pores = []
    while len(pores) < 15500:
        px, py = rng.uniform(0, SPAN, 2)
        there = spring[int(py * DOT), int(px * DOT)]
        if rng.random() > .10 + .90 * there ** 1.6: continue
        pores.append((px, py, rng.normal(0, .022), .8 + rng.gamma(1.7, 1.9) * (.55 + .7 * there), rng.uniform(.10, .15 + .17 * there), rng.uniform(110, 255)))
    pore = strokes(pores)
    # Rays of the quartered cut: pale, dense, a little proud and smoother.
    flecks = []
    for k in range(330):
        flecks.append((*rng.uniform(0, SPAN, 2), rng.normal(.13, .10), 3. + rng.gamma(1.6, 4.2), rng.uniform(.3, 1.15), rng.uniform(80, 220)))
    fleck = ndimage.gaussian_filter(strokes(flecks), (.7, 1.6), mode='wrap')
    fleck *= np.clip(.62 + .42 * noise(rng, .5, 2.6), 0, 1.3)
    streak = .55 * noise(rng, .13, 9.) + .55 * noise(rng, .42, 20.) + .35 * noise(rng, .08, 2.4)
    # Old film checks across the grain, in patches where the sun got at it.
    seeds = rng.uniform(0, SPAN, (1500, 2)) * (1., .5)
    wrapped = np.concatenate([seeds + (a, b) for a in (-SPAN, 0, SPAN) for b in (-SPAN / 2, 0, SPAN / 2)])
    gap, _ = cKDTree(wrapped).query(np.stack([x + .6 * noise(rng, 1, 1), (y + .6 * noise(rng, 1, 1)) * .5], -1), 2)
    check = np.exp(-((gap[..., 1] - gap[..., 0]) / .16) ** 2)
    check *= np.clip(noise(rng, 14, 18) * .8 - .25, 0, 1) * np.clip(.6 + .5 * noise(rng, .6, .6), 0, 1)
    # Buckles, pens and the feet of trays.
    cuts = [(*rng.uniform(0, SPAN, 2), rng.normal(0, .55), 4 + rng.gamma(1.3, 13.), rng.uniform(.07, .19), rng.uniform(60, 230)) for k in range(170)]
    cut = strokes(cuts)

    height = -.085 * ndimage.gaussian_filter(pore, .7, mode='wrap') + .010 * streak + .016 * fleck + .020 * spring * -1.
    height += .030 * noise(rng, 2.2, 16.) + .006 * noise(rng, .25, .3) - .030 * check - .045 * ndimage.gaussian_filter(cut, .6, mode='wrap')
    slope = [(np.roll(height, -1, axis) - np.roll(height, 1, axis)) * .5 * DOT for axis in (1, 0)]
    ink = 1. + .105 * streak - .075 * (spring - spring.mean()) + .34 * fleck
    ink *= 1. - .62 * ndimage.gaussian_filter(pore, .45, mode='wrap')
    ink *= 1. - .30 * check
    ink += .42 * cut
    ink /= ink.mean()
    film = np.clip(.80 + .10 * noise(rng, .7, 7.) - .55 * pore - .5 * check - .7 * cut + .12 * fleck, 0, 1)
    sheet = np.stack([.5 + s for s in slope] + [ink * .5, film], -1)
    Image.fromarray(np.clip(np.round(sheet * 255.), 0, 255).astype('u1'), 'RGBA').save(OUT, optimize=True)
    print('board.png slope', [round(float(s.std()), 3) for s in slope], 'ink', np.percentile(ink, [2, 50, 98]).round(2), 'film', round(float(film.mean()), 2))


if __name__ == '__main__':
    main()
