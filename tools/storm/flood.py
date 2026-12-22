"""Waves for the flooded lot, from the physics of short waves on shallow fetch.

    python tools/storm/flood.py            every map
    python tools/storm/flood.py ring scum  some of them

Requires Python 3, Pillow, NumPy and SciPy. The game only uses the committed textures.
All of it is seeded and gives the same files each time.

    flood_swell.png  512  wind waves of 20 to 90 cm on a tile of 12.8 m
    flood_chop.png   512  6 to 22 cm on 3.6 m
    flood_fine.png   512  1.6 to 6 cm on 1.02 m
    flood_rain.png   512  the rings of some four hundred drops, all over each other, on 1.6 m
    flood_ring.png   128  one drop: slope over distance (0 to 16 cm) and age (0 to 0.72 s)
    flood_scum.png   1024 what the water carries, on 4.8 m: foam, the film that keeps small
                          waves down, needles and bark. x runs with the current.

A wave map holds the slope of the surface as a complex number, one for each axis:
R, G are the real and the imaginary part along x, B, A the same along y. A band is
narrow, so all of it turns at one rate w and drifts with its group velocity u:

    slope(p,t) = Re( S(p - u t) exp(-i w t) )

Crests then run through their groups at the right speed and in every direction the
wind sends them. One texture read, and nothing ever loops.
"""
from pathlib import Path
import sys

from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.special import j1

OUT = Path(__file__).resolve().parents[2] / "game" / "storm"
G, TENSION = 9.81, 7.28e-5
TAU = 2 * np.pi

# Tile in metres, shortest and longest wave, and how narrowly it follows the wind.
# A wind ten times as fast as the waves raises them short-crested and every way.
BANDS = {"swell": (12.8, .20, .90, 3.4), "chop": (3.6, .057, .215, 3.2), "fine": (1.02, .0160, .061, 1.6)}
RAIN_TILE, SCUM_TILE = 1.6, 4.8
RING_REACH, RING_LIFE = .16, .72
PEAK = TAU / .27      # Dominant wave at 40 m of fetch and 6 to 8 m/s.
SPAN = 4.2            # A map covers this many standard deviations to either side.


def omega(k):
    return np.sqrt(G * k + TENSION * k ** 3)


def group(k):
    return (G + 3 * TENSION * k * k) / (2 * omega(k))


def lattice(n, tile):
    f = np.fft.fftfreq(n, 1 / n) * TAU / tile
    kx, ky = np.meshgrid(f, f)
    k = np.hypot(kx, ky)
    return kx, ky, np.where(k == 0, 1e-9, k)


def saturation(k):
    """Slope variance for each step of ln k. A young sea is steep at its peak."""
    r = np.sqrt(k / PEAK)
    peak = 2.2 ** np.exp(-(r - 1) ** 2 / (2 * .12 ** 2))
    gravity = .0062 * peak * np.exp(-1.25 * (PEAK / k) ** 2)
    # Capillary waves carry on the parasitic ripples ahead of every steep crest.
    return gravity * np.exp(-(k / 900.) ** 2) + .0032 * np.exp(-.5 * (np.log(k / 330.) / .55) ** 2)


def edge(k, low, high):
    """Bands hand over to each other without a gap: their squares add up to one."""
    x = np.clip(np.log(k / low) / np.log(high / low), 0, 1)
    return np.sin(.5 * np.pi * x) ** 2


def band_spectrum(name, kx, ky, k):
    tile, short, long_, narrow = BANDS[name]
    b = saturation(k)
    # Neighbouring bands share a third of an octave around their common edge.
    b = b * edge(k, TAU / long_ / 1.12, TAU / long_ * 1.12) * (1 - edge(k, TAU / short / 1.12, TAU / short * 1.12))
    angle = np.arctan2(ky, kx)
    spread = np.cos(.5 * angle) ** (2 * narrow)
    ring = np.linspace(-np.pi, np.pi, 721)
    spread /= (np.cos(.5 * ring) ** (2 * narrow)).mean() * TAU
    # From ln k and angle to the density over kx and ky, for the height.
    return b / k ** 4 * spread


def rate(k, weight):
    """The one rate and drift that stand for a whole band."""
    mean = np.exp((np.log(k) * weight).sum() / weight.sum())
    u = group(mean)
    return mean, u, omega(mean) - u * mean


def encode(parts, scale):
    data = np.dstack(parts) / (SPAN * scale)
    return np.clip(np.round(data * 127 + 128), 1, 255).astype(np.uint8)


def store(name, data):
    Image.fromarray(data).save(OUT / name, optimize=True)


def wind_band(name, n=512):
    tile, *_ = BANDS[name]
    rng = np.random.default_rng([199711, sorted(BANDS).index(name)])
    kx, ky, k = lattice(n, tile)
    s = band_spectrum(name, kx, ky, k)
    s[0, 0] = 0
    step = (TAU / tile) ** 2
    a = np.sqrt(s * step) * (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n)))
    sx, sy = (np.fft.ifft2(1j * q * a) * n * n for q in (kx, ky))
    weight = s * k * k
    mean, u, w = rate(k, weight)
    total = np.sqrt((sx.real ** 2 + sy.real ** 2).mean())
    store(f"flood_{name}.png", encode((sx.real, sx.imag, sy.real, sy.imag), total))
    along = np.sqrt((sx.real ** 2).mean()) / total
    print(f"{name}: variance {total ** 2:.4f}, {along:.2f} of the slope lies along the wind, "
          f"mean wave {TAU / mean * 100:.1f} cm, u {u:.3f} m/s, w {w:.2f} 1/s, whole turn {omega(mean):.2f}")


def rain(n=512):
    rng = np.random.default_rng(3317)
    kx, ky, k = lattice(n, RAIN_TILE)
    z = np.zeros((n, n), complex)
    w = omega(k)
    for x, y, size, when, force in rng.random((430, 5)):
        radius = .0060 + .0085 * size ** 2
        age = .02 + .60 * when
        spectrum = (k * radius) ** 2 * np.exp(-.5 * (k * radius) ** 2) * radius ** 2 * (.5 + force)
        fade = np.exp(-(2.6 + 6e-6 * k * k) * age)
        z += spectrum * fade * np.exp(-1j * (kx * x * RAIN_TILE + ky * y * RAIN_TILE + w * age))
    sx, sy = (np.fft.ifft2(1j * q * z) for q in (kx, ky))
    weight = np.abs(z) ** 2 * k * k
    mean = np.exp((np.log(k) * weight).sum() / weight.sum())
    total = np.sqrt((sx.real ** 2 + sy.real ** 2).mean())
    store("flood_rain.png", encode((sx.real, sx.imag, sy.real, sy.imag), total))
    print(f"rain: mean wave {TAU / mean * 100:.1f} cm, whole turn {omega(mean):.1f} 1/s")


def ring(width=128, height=128):
    """One drop from the moment it strikes. A crater with a raised rim collapses,
    a jet stands up in the middle, and the wave train runs out: the shortest
    ripples lead, the long ones follow, the centre comes to rest."""
    r = (np.arange(width) + .5) / width * RING_REACH
    t = (np.arange(height) + .5) / height * RING_LIFE
    k = np.linspace(4., 1500., 1800)
    radius = .0082
    spectrum = (k * radius) ** 2 * np.exp(-.5 * (k * radius) ** 2) * radius ** 2
    dk = k[1] - k[0]
    bessel = j1(np.outer(r, k))
    slope = np.empty((height, width))
    for i, age in enumerate(t):
        fade = np.exp(-(2.2 + 7e-6 * k * k) * age)
        slope[i] = bessel @ (spectrum * k * k * np.cos(omega(k) * age) * fade) * dk
    # The table ends in still water on every side but the first moment.
    slope *= 1 - np.clip((r / RING_REACH - .80) / .20, 0, 1) ** 2
    slope *= (1 - np.clip((t / RING_LIFE - .72) / .28, 0, 1) ** 2)[:, None]
    # Later rings are low but wide, so keep the root of the slope.
    top = np.abs(slope[4:]).max()
    slope = np.clip(slope / top, -1, 1)
    root = np.sign(slope) * np.sqrt(np.abs(slope))
    # Water thrown up: the crown for the first instants, then the jet.
    cm = r * 100
    ms = t * 1000
    crown = np.exp(-((cm[None] - .35 - ms[:, None] * .016) / .32) ** 2) * np.exp(-(ms[:, None] / 42) ** 2)
    jet = np.exp(-(cm[None] / .34) ** 2) * np.exp(-((ms[:, None] - 78) / 30) ** 2)
    spray = np.clip(crown * .8 + jet, 0, 1)
    data = np.dstack((np.round(root * 127 + 128), np.round(spray * 255), np.zeros_like(root), np.full_like(root, 255)))
    store("flood_ring.png", np.clip(data, 0, 255).astype(np.uint8)[:, :, :3])
    print(f"ring: steepest {top:.3g} in units of the crater")


def smooth(rng, n, tile, short, long_, stretch=1.):
    """Even noise between two wavelengths, longer along x by stretch."""
    kx, ky, _ = lattice(n, tile)
    k = np.hypot(kx * stretch, ky)
    keep = np.exp(-(k * short / TAU) ** 2) * (1 - np.exp(-(k * long_ / TAU) ** 2)) / np.where(k == 0, 1e9, k) ** 1.2
    field = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * keep).real
    return field / field.std()


def scum(n=1024):
    """Foam rides on the current, is wound up by its eddies and drawn out into strings
    wherever the surface sinks away. What the river brought along ends up there too."""
    rng = np.random.default_rng(88121)
    grid = 384
    cell = SCUM_TILE / grid
    slope = lambda f, axis: (np.roll(f, -1, axis) - np.roll(f, 1, axis)) / (2 * cell)
    # Four moments of the eddies. They are longer along the stream than across it.
    flow = []
    for _ in range(4):
        turn = smooth(rng, grid, SCUM_TILE, .34, 2.2, 2.4)
        sink = smooth(rng, grid, SCUM_TILE, .30, 1.8, 2.6)
        flow.append((slope(turn, 0) * .0105 + slope(sink, 1) * .0036, -slope(turn, 1) * .0076 + slope(sink, 0) * .0026))

    def carry(points, steps, stir):
        for step in range(steps):
            i, f = divmod(3 * step / steps, 1)
            at = np.array([points[:, 1], points[:, 0]]) * grid
            here = [map_coordinates(flow[int(i)][a] * (1 - f) + flow[int(i) + 1][a] * f, at, order=1, mode="grid-wrap") for a in (0, 1)]
            points = (points + (np.stack(here, 1) * .10 + rng.normal(size=points.shape) * stir) / SCUM_TILE) % 1
        return points

    fine = n * 2
    pixel = SCUM_TILE / fine

    def drop(points, weight=1.):
        sheet = np.zeros((fine, fine))
        np.add.at(sheet, tuple((points[:, ::-1] * fine).astype(int).T % fine), weight)
        return sheet

    froth = drop(carry(rng.random((260000, 2)), 130, .0011))
    crowd = gaussian_filter(froth, .02 / pixel, mode="wrap")
    crowd /= crowd.mean()
    froth = gaussian_filter(froth, .0032 / pixel, mode="wrap")
    froth /= froth.mean()
    # It lies one bubble deep. What finds no room is pushed aside, and some of it bursts.
    for _ in range(70):
        over = np.clip(froth - 5.5, 0, None)
        froth += gaussian_filter(over, .0056 / pixel, mode="wrap") * .985 - over
    axis = np.minimum(np.arange(fine), fine - np.arange(fine)) * pixel
    far = np.hypot(*np.meshgrid(axis, axis))
    stamp = lambda points, shape, weight=1.: np.fft.irfft2(np.fft.rfft2(drop(points, weight)) * np.fft.rfft2(shape), s=shape.shape)
    # The rain keeps punching holes into it, and they take a second to close.
    torn = np.clip(smooth(rng, n, SCUM_TILE, .025, .30, 1.4).repeat(2, 0).repeat(2, 1) * .5 + .62, 0, 1)
    for radius, count in ((.006, 15000), (.010, 8000), (.015, 1900)):
        torn = np.minimum(torn, 1 - np.clip(stamp(rng.random((count, 2)), np.clip((radius - far) / pixel * .6 + .5, 0, 1), rng.uniform(.4, 1., count)), 0, 1))
    grain = np.clip(gaussian_filter(rng.normal(size=(fine, fine)), .0021 / pixel, mode="wrap") * .75 / .28 + .85, .1, 2)
    foam = 1 - np.exp(-np.clip(froth * torn * grain - 1.7, 0, None) * .15)
    # Larger bubbles among it: a bright rim around a dark window.
    for radius, count in ((.0040, 3600), (.0064, 700), (.0096, 110)):
        shape = np.exp(-((far - radius * .80) / (radius * .22 + pixel * .4)) ** 2) + .35 * np.exp(-(far / radius) ** 4)
        foam = np.maximum(foam, np.clip(stamp(carry(rng.random((count, 2)), 118, .003), shape, rng.uniform(.15, .55, count)), 0, .8))

    big = n * 4
    sheet = Image.new("L", (big, big))
    pen = ImageDraw.Draw(sheet)
    unit = big / SCUM_TILE

    def stroke(points, draw):
        low, high = points.min(0), points.max(0)
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                shift = np.array([ox, oy])
                if ((high + shift) >= 0).all() and ((low + shift) < big).all():
                    draw([tuple(q) for q in points + shift])

    for x, y in carry(rng.random((760, 2)), 105, .0024) * big:
        # Fir needles for the most part, two or three to a tuft.
        heading = rng.normal(0, .9)
        for _ in range(rng.integers(1, 4)):
            a = heading + rng.normal(0, .5)
            long_ = rng.uniform(.016, .034) if rng.random() < .8 else rng.uniform(.045, .08)
            way = np.array([np.cos(a), np.sin(a)])
            bend = np.array([-way[1], way[0]]) * rng.normal(0, .10)
            start = np.array([x, y]) + rng.normal(0, .010, 2) * unit
            line = np.array([start + (way * s + bend * s * (1 - s)) * long_ * unit for s in np.linspace(0, 1, 5)])
            grey, wide = int(rng.uniform(130, 255)), 2
            stroke(line, lambda q: pen.line(q, fill=grey, width=wide))
    for x, y in carry(rng.random((150, 2)), 90, .003) * big:
        # Bark, and the odd leaf.
        size = rng.uniform(.006, .016) if rng.random() < .85 else rng.uniform(.018, .030)
        a = np.sort(rng.uniform(0, TAU, 7))
        r = size * rng.uniform(.55, 1., 7)
        turned = rng.uniform(0, TAU)
        q = np.stack((np.cos(a) * r, np.sin(a) * r * rng.uniform(.35, .8)), 1)
        q = q @ np.array([[np.cos(turned), -np.sin(turned)], [np.sin(turned), np.cos(turned)]])
        grey = int(rng.uniform(170, 255))
        stroke(np.array([x, y]) + q * unit, lambda q: pen.polygon(q, fill=grey))
    litter = np.asarray(sheet, float).reshape(n, 4, n, 4).mean((1, 3)) / 255
    foam = foam.reshape(n, 2, n, 2).mean((1, 3))
    # Where foam has drawn together there is a skin that damps the ripples.
    film = gaussian_filter(crowd.reshape(n, 2, n, 2).mean((1, 3)), .03 * n / SCUM_TILE, mode="wrap")
    film = np.clip((film - .75) / 1.3, 0, 1)
    store("flood_scum.png", np.round(np.dstack((np.clip(foam, 0, 1), film, np.clip(litter * 1.25, 0, 1))) * 255).astype(np.uint8))
    print(f"scum: foam covers {foam.mean():.3f}, needles and bark {litter.mean():.3f}, film {film.mean():.2f}")


MAPS = {"swell": lambda: wind_band("swell"), "chop": lambda: wind_band("chop"), "fine": lambda: wind_band("fine"),
        "rain": rain, "ring": ring, "scum": scum}

if __name__ == "__main__":
    for name in sys.argv[1:] or MAPS:
        MAPS[name]()
