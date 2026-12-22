"""What rain looks like for the fortieth of a second a shutter is open.

    python tools/storm/splash.py [burst] [veil]

Requires Python 3, Pillow and NumPy. The game only uses the committed textures.
Seeded, the same files each time.

    rain_burst.png  1024 x 1024, eight ages across. Down: three strikes on water
                    and one on something hard, then the same four again
                    as lightning stops them. Water is 4 cm across, hard 9 cm.
    rain_veil.png   256 x 1024, a sheet of air 1.28 m wide and 5.12 m high that
                    repeats both ways: fine rain, large drops, thick and thin.
"""
from pathlib import Path
import sys

from PIL import Image
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "game" / "storm"
TILE = 128
SHUTTER, STROKE = 1 / 40, 1 / 1500
G = 9.81
# Seconds after the strike, for water and for a hard edge.
WATER_AGES = (.008, .020, .036, .056, .080, .104, .128, .150)
HARD_AGES = (.004, .010, .018, .028, .042, .060, .082, .110)


def dab(sheet, x, y, r, amount):
    """One round drop of water, in pixels, softened by the lens."""
    r = max(r, .45)
    reach = int(np.ceil(r + 2))
    x0, y0 = int(np.floor(x)), int(np.floor(y))
    for j in range(y0 - reach, y0 + reach + 1):
        for i in range(x0 - reach, x0 + reach + 1):
            if 1 <= i < sheet.shape[1] - 1 and 1 <= j < sheet.shape[0] - 1:
                d = np.hypot(i + .5 - x, j + .5 - y)
                sheet[j, i] += amount * np.clip(r + .5 - d, 0, 1)


def flight(sheet, at, v, r, born, age, shutter, unit, weight=1.):
    """A droplet thrown from a point, smeared over the time the shutter is open."""
    steps = max(1, int(np.ceil(np.hypot(*v) * shutter * unit / 1.1)))
    for s in range(steps):
        t = age - born + shutter * (s + .5) / steps
        if t < 0:
            continue
        x = at[0] + v[0] * t
        y = at[1] + v[1] * t - .5 * G * t * t
        if y < -.0005:
            continue
        dab(sheet, TILE / 2 + x * unit, TILE - 3 - y * unit, r * unit, weight / steps * min(1., (r * unit / .45) ** 2))


def water(rng, shutter):
    """A crown with a ragged rim, then the jet that shoots up where it closes."""
    unit = TILE / .040
    size = rng.uniform(.8, 1.15)
    lean = rng.normal(0, .06)
    rim = [(rng.uniform(0, 2 * np.pi), rng.uniform(.75, 1.25), rng.uniform(.0003, .0008)) for _ in range(26)]
    spurs = [(rng.uniform(0, 2 * np.pi), rng.uniform(.35, .75), rng.uniform(.6, 1.15), rng.uniform(.00025, .0006)) for _ in range(10)]
    peak, width = rng.uniform(.020, .031) * size, rng.uniform(.0014, .0021) * size
    frames = []
    for age in WATER_AGES:
        sheet = np.zeros((TILE, TILE))
        steps = 10 if shutter > .01 else 1
        for s in range(steps):
            t = age + shutter * s / steps
            # Crown: the wall widens, stands for an instant and sinks back.
            tall = .0095 * size * np.sin(np.pi * np.clip(t / .046, 0, 1))
            wide = size * (.0035 + .0052 * (1 - np.exp(-t / .016)))
            if tall > .0004:
                for a, uneven, r in rim:
                    for h in np.linspace(.1, 1, 6):
                        out = wide * (1 + .28 * h * h)
                        dab(sheet, TILE / 2 + np.cos(a) * out * unit, TILE - 3 - (tall * h * uneven + .16 * out * np.sin(a) + .0012) * unit, r * unit * (.6 + .9 * (h == 1)), .42 / steps * (.4 + .6 * h))
            # Jet: up, thins, lets a bead go, and falls back.
            u = np.clip((t - .046) / .112, 0, 1)
            top = peak * 4 * u * (1 - u) * (1.12 - .24 * u)
            if top > .001:
                for h in np.arange(0, top, .7 / unit):
                    k = h / peak
                    r = width * (1.25 * np.exp(-k * 7) + .62 * (1 - .45 * k))
                    dab(sheet, TILE / 2 + lean * h * unit, TILE - 3 - h * unit, r * unit, .62 / steps)
                dab(sheet, TILE / 2 + lean * top * unit, TILE - 3 - (top + (.004 * size if u > .45 else 0)) * unit, width * 1.25 * unit, 1. / steps)
        for a, sx, sy, r in spurs:
            flight(sheet, (np.cos(a) * .006 * size, .004), (np.cos(a) * sx, sy), r, .004, age, shutter, unit, 1.6)
        frames.append(np.clip(sheet, 0, 1))
    return frames


def hard(rng, shutter):
    """Nothing to sink into: the drop flies apart at a flat angle."""
    unit = TILE / .090
    bits = []
    for _ in range(64):
        a = rng.uniform(0, 2 * np.pi)
        speed = rng.uniform(.5, 2.3) * rng.uniform(.6, 1.)
        lift = np.radians(rng.uniform(12, 62))
        bits.append((np.cos(a) * np.cos(lift) * speed, np.sin(lift) * speed, rng.uniform(.00022, .00080), rng.uniform(0, .004)))
    frames = []
    for age in HARD_AGES:
        sheet = np.zeros((TILE, TILE))
        for vx, vy, r, born in bits:
            flight(sheet, (0, .001), (vx, vy), r, born, age, shutter, unit, 2.4 if shutter > .01 else 1.)
        frames.append(np.clip(sheet, 0, 1))
    return frames


def burst():
    rows = []
    for shutter in (SHUTTER, STROKE):
        for seed in (11, 27, 40):
            rows.append(np.hstack(water(np.random.default_rng(seed), shutter)))
        rows.append(np.hstack(hard(np.random.default_rng(63), shutter)))
    data = np.vstack(rows)
    Image.fromarray(np.round(data * 255).astype(np.uint8)).save(OUT / "rain_burst.png", optimize=True)
    print(f"burst: {data.shape[1]} x {data.shape[0]}, {(data > .02).mean():.3f} covered")


def veil(width=256, height=1024):
    """Three things about the same air. Red: fine rain, many short faint threads,
    even on the whole. Green: the few large drops, long and each of its own
    brightness. Blue: how unevenly the wind has mixed it."""
    rng = np.random.default_rng(5150)
    cell = 1.28 / width
    yy = np.arange(height) + .5

    def lines(count, sizes, stretch, soft, taper):
        sheet = np.zeros((height, width))
        for size, share in zip(sizes, rng.random(count)):
            speed = 9.65 - 10.3 * np.exp(-.6 * size)
            long_ = speed * SHUTTER * stretch(share) / cell
            top, x = rng.uniform(0, height), rng.uniform(0, width)
            down = (yy - top) % height
            body = np.clip(down / (taper * long_), 0, 1) * np.clip((long_ - down) / (taper * long_), 0, 1)
            # Light passed on by a drop, spread over the length of its fall.
            amount = size ** 1.4 / long_
            for step in range(-2, 4):
                i = int(np.floor(x)) + step
                sheet[:, i % width] += body * (amount * np.exp(-((i + .5 - x) / soft) ** 2))
        return sheet

    fine = lines(15000, np.minimum(.8 + rng.exponential(.42, 15000), 2.6), lambda s: .55 + .6 * s, .95, .35)
    fine /= fine.mean()
    large = lines(64, rng.uniform(2.6, 5.6, 64) * rng.uniform(.45, 1., 64), lambda s: 1.15 + 1.2 * s * s, .62, .22)
    large /= np.percentile(large[large > 0], 99)
    # Clouds of drops, taller than wide.
    fy, fx = np.meshgrid(np.fft.fftfreq(height, cell), np.fft.rfftfreq(width, cell), indexing="ij")
    f = np.hypot(fx, fy * 2.1)
    band = np.where(f > 0, 1 / np.maximum(f, .7) ** 1.7, 0) * np.exp(-(f * .11) ** 2)
    mixed = np.fft.irfft2(np.fft.rfft2(rng.normal(size=(height, width))) * band, (height, width))
    mixed = .5 + .19 * mixed / mixed.std()
    data = np.dstack((fine * 90, np.clip(large, 0, 1) ** .8 * 255, mixed * 255))
    Image.fromarray(np.round(np.clip(data, 0, 255)).astype(np.uint8)).save(OUT / "rain_veil.png", optimize=True)
    print(f"veil: fine {data[..., 0].mean():.1f} +- {data[..., 0].std():.1f}, large on {(data[..., 1] > 24).mean():.3f}, mixed {data[..., 2].mean():.1f}")


if __name__ == "__main__":
    for part in sys.argv[1:] or ("burst", "veil"):
        {"burst": burst, "veil": veil}[part]()
