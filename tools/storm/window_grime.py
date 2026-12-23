"""What nineteen winters have left on the office windows.

    python tools/storm/window_grime.py           # a few seconds

Requires NumPy, Pillow and SciPy. No photograph enters the map. It is

    game/storm/pane_grime.png   dust and dried drops, wiping, what mists over first, slope of the film

It covers 1.37 m each way like the water of window_water.py and wraps sideways
too. glass.gdshader lights it, and decides where the corners are.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates

OUTPUT = Path(__file__).resolve().parents[2] / 'game/storm'
N = 1024
MM = N / 1365.333               # texels to a millimetre
R = np.random.default_rng(1978)


def fade(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def cloud(size, seed):
    g = gaussian_filter(np.random.default_rng(seed).standard_normal((N, N)), size, mode=('reflect', 'wrap'))
    return g / g.std()


def dried():
    """Hard water. A drop that dries leaves most of its lime along its edge."""
    a = np.zeros((N, N), 'f4')
    for _ in range(1500):
        r = min(6., .9 * np.exp(R.normal(0, .55))) * MM
        x, y, n = R.random() * N, R.random() * N, int(r * 1.5) + 3
        rows = np.arange(max(0, int(y) - n), min(N, int(y) + n + 1))
        cols = np.arange(int(x) - n, int(x) + n + 1)
        v, u = np.meshgrid(rows - y, cols - x, indexing='ij')
        t = np.arctan2(v, u)
        q = R.random(3) * 6.283
        d = np.hypot(u, v * R.uniform(.72, 1.)) / (r * (1 + .10 * np.cos(2 * t + q[0]) + .06 * np.cos(3 * t + q[1]) + .04 * np.cos(5 * t + q[2])))
        soft = .55 / r
        edge = np.exp(-((d - .93) / max(.10, soft))**2) * (.55 + .45 * np.cos(t + q[0])) + .22 * (d < 1)
        k = np.ix_(rows, cols % N)
        a[k] = np.maximum(a[k], edge * R.uniform(.25, 1.) * min(1., r / 1.1))
    return a


def wiped():
    """A cloth goes to and fro from the elbow. Each stroke leaves the lines of its
    folds and a ridge of dirt where it stopped."""
    y, x = np.mgrid[:N, :N] / MM
    a = np.full((N, N), .5, 'f4')
    for k in range(13):
        cx, cy = R.uniform(0, 1365), R.uniform(500, 2100)
        reach, wide, turn = R.uniform(330, 760), R.uniform(65, 115), R.uniform(-.9, .9)
        dx = (x - cx + 682.7) % 1365.333 - 682.7
        d = np.hypot(dx, y - cy) - reach + 9 * np.sin(np.arctan2(dx, cy - y) * 3 + k)
        t = np.arctan2(dx, cy - y) - turn
        span = R.uniform(.45, .95)
        lines = np.interp(d, np.linspace(-90, 90, 512), gaussian_filter1d(np.random.default_rng(100 + k).standard_normal(512), 2.2))
        lines /= .35
        inside = fade(wide * .5, wide * .5 - 7, abs(d)) * fade(span, span - .10, abs(t))
        ridge = np.exp(-((abs(d) - wide * .5) / 2.6)**2) * fade(span, span - .10, abs(t))
        a = a * (1 - .75 * inside) + inside * (.30 + .16 * np.clip(lines, -1.6, 1.6)) + .22 * ridge * R.uniform(.3, 1.)
    return np.clip(a, 0, 1)


def breath():
    """How thick breath stands, with half the scale for its mean. Where it has
    gathered it runs: crooked, now and then into the way of another, and every
    run stops where its water is used up. There a bead stands, above one half."""
    r = np.random.default_rng(300)
    y = np.arange(N, dtype=float)
    a = .5 + .060 * cloud(46, 6) + .034 * cloud(15, 7) + .016 * cloud(5., 8)
    runs = []
    for k in range(26):
        q = np.random.default_rng(301 + k)
        x = (k + r.uniform(.05, .95)) / 26 * N + np.cumsum(gaussian_filter1d(q.standard_normal(N), 9)) * r.uniform(.15, .8)
        # It gives way to a grain of dirt and goes on beside it.
        for _ in range(r.poisson(2.6)):
            at = r.uniform(.70, 1.) * N
            x = x + r.choice([-1, 1]) * r.uniform(1., 6.) * fade(at, at + r.uniform(5, 16), y)
        top = (1. - r.uniform(.03, .20)) * N
        runs.append([x, top, min(N + 6., top + r.uniform(.02, .15)**1.0 * N), r.uniform(.55, 1.25) * MM])
    for i, one in enumerate(runs):
        for two in runs[:i]:
            meet = (y > max(one[1], two[1]) + 8) & (y < min(one[2], two[2]) - 6) & (abs(one[0] - two[0]) < 4.5)
            if meet.any():
                one[2] = float(np.argmax(meet))
                two[3] = min(two[3] * 1.2, 1.6 * MM)
                break
    clear, bead = np.zeros((N, N)), np.zeros((N, N))
    for x, top, foot, w in runs:
        for j in range(int(top), int(min(N, foot))):
            s = j - top
            half = w * (1 + .20 * np.sin(s * .19 + x[0]) + .12 * np.sin(s * .47)) * (.4 + .6 * min(1., s / 26.))
            i = np.arange(int(x[j] - half - 5), int(x[j] + half + 6))
            clear[j, i % N] = np.maximum(clear[j, i % N], fade(half + 1.6, half - 1.2, abs(i + .5 - x[j])) * fade(0, 22, s) * .86)
        if foot < N - 4:
            q, cx = w * r.uniform(1.5, 2.1), x[int(foot) - 1]
            i, j = np.arange(int(cx - q - 5), int(cx + q + 6)), np.arange(int(foot - q - 6), min(N, int(foot + q * 1.3 + 6)))
            v, u = np.meshgrid(j + .5 - foot, i + .5 - cx, indexing='ij')
            k = np.ix_(j, i % N)
            d = np.hypot(u, v / 1.22)
            clear[k] = np.maximum(clear[k], fade(q + 1.2, q - .6, d) * .9)
            bead[k] = np.maximum(bead[k], fade(q + .9, q - .9, d) * fade(-.3 * q, .9 * q, v))
    return np.maximum(np.clip(a, .30, .70) * (1 - clear), bead * .97)


def main():
    rows = np.linspace(0, 1, N)[:, None]
    # Rain has washed the outside in stripes.
    wash = cloud((70, 2.4), 1) * .6 + cloud((130, 7.), 2) * .7 + cloud((22, .8), 3) * .35
    dust = .34 + .10 * cloud((46, 40), 4) + .11 * wash + .055 * cloud(1.1, 5) + .10 * rows
    specks = np.zeros((N, N), 'f4')
    specks[R.integers(0, N, 2600), R.integers(0, N, 2600)] = R.random(2600)**2
    specks = gaussian_filter(specks, .55, mode='wrap') * 3.2
    dust = np.clip(dust * .62 + .46 * dried() + specks, 0, 1)
    mist = breath()
    # A thin sheet of water drains over the glass between the drops.
    yy, xx = np.mgrid[:N, :N]
    sway = gaussian_filter1d(np.random.default_rng(9).standard_normal(N), 40, mode='wrap')
    sheet = cloud((130, 5.), 10) + .5 * cloud((44, 2.6), 11)
    sheet = map_coordinates(sheet, [yy, (xx + 9 * sway[:, None] / sway.std()) % N], order=1, mode='grid-wrap')
    slope = np.gradient(np.pad(sheet, ((0, 0), (1, 1)), 'wrap'), axis=1)[:, 1:-1]
    slope = slope / slope.std()
    # The film is used twice at different speeds, so it has to wrap downwards as well.
    seam = fade(0, .12, np.minimum(rows, 1 - rows))
    slope = slope * seam + np.roll(slope, N // 2, 0) * (1 - seam)
    rgba = np.dstack([dust, wiped(), np.clip(mist, 0, 1), np.clip(.5 + slope * .13, 0, 1)])
    Image.fromarray((255 * rgba + .5).astype('u1')).save(OUTPUT / 'pane_grime.png', compress_level=9)
    print(f'pane_grime {(OUTPUT / "pane_grime.png").stat().st_size // 1024} kB', rgba.mean((0, 1)).round(3))


if __name__ == '__main__':
    main()
