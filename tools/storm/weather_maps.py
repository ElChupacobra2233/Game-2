"""Rebuild the storm's cutout trees and tileable weather fields. All art is procedural.

    python tools/storm/weather_maps.py

Requires Python 3, Pillow, NumPy and SciPy. The game only uses the committed textures.
"""
from math import cos, sin, pi
from pathlib import Path
import random

from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = Path(__file__).resolve().parents[2] / "game" / "storm"
OUT.mkdir(exist_ok=True)
random.seed(199711)
rng = np.random.default_rng(4439)
rand = random.uniform


def fir(d, cx, y, h, r, variant):
    """Silhouette of an unpruned Douglas fir, layered in profile at different depths."""
    tx = rand(-20, 20)

    def point(v):
        return (cx + tx * v * v + 1.0 * sin(v * 42.6 + variant), y - h * v)

    for i in range(130):
        w = 1 + round((1 - i / 130) ** 1.6 * 0.016 * h)
        d.line([point(i / 130), point((i + 1) / 130)], fill=80, width=w)
    branches = []
    azimuth = 0.0
    start_y = rand(.04, .31)
    for tier in range(110):
        v = start_y + (tier + 1) / 110 * (1.0 - start_y)
        azimuth += 2.39996
        # A few dead limbs under the canopy.
        dead = tier < 8 or (tier < 40 and random.random() < .05)
        if variant == 2 and 18 < tier < 25:
            continue
        for side in (-1, 1):
            a = azimuth + rand(-.20, .2)
            length = r * max(0.0004, 1.0 - v) ** (.60 + variant * .02) * rand(.60, 1.15)
            if dead:
                length *= .68
            dx = cos(a) * length * side
            dz = sin(a) * length * side
            droop = rand(.17, .51) + (.16 if variant == 3 else .01)
            if v > .89:
                droop -= .52
            x0, y0 = point(v)
            branches.append((dz, x0, y0, dx, length, droop, dead))

    for dz, x0, y0, dx, length, droop, dead in sorted(branches):
        def stem(k):
            return x0 + dx * k, y0 + length * (k * droop - .36 * k ** 4) + dz * .19 * k
        grey = round(rand(68, 127) + (dz / r + 1.0) * 34)
        prev = (x0, y0)
        sections = 3 + int(length / 4)
        for j in range(1, sections + 1):
            u = j / sections
            x, y = stem(u)
            d.line([prev, (x, y)], fill=grey, width=1 + int((1 - u) * length * .026))
            prev = x, y
            if dead:
                continue
            for side in (-1, 1):
                width = rand(.048, .22) * length * (.99 - u * .55)
                tx = x + width * (dx / length * .50 + side * rand(.15, 1.25))
                ty = y + (rand(-1.55, .1) if variant != 3 else rand(-.42, 1.85)) * width
                g = max(0, min(255, grey + random.randint(-34, 25)))
                d.line([(x, y), (tx, ty)], fill=g, width=round(rand(1.0, 3.6)))
                for n in range(8):
                    t = n / 8
                    sx = x + (tx - x) * t
                    sy = y + (ty - y) * t
                    w = (1.15 - t) * (width * rand(.3, .91) + 1.4)
                    d.polygon([(sx - 2, sy), (sx + 2, sy - 1),
                               (sx + w * rand(-.98, .98), sy + w * rand(-1.1, 1.1))], fill=g)


def trees():
    layer = Image.new("L", (2048, 1536))
    draw = ImageDraw.Draw(layer)
    for i in range(4):
        fir(draw, 256 + 512 * i, 1534, 1517, [236, 268, 217, 248][i], i)
    gray = np.array(layer)
    pic = Image.fromarray(np.dstack((gray, gray, gray, np.where(gray > 0, 255, 0).astype(np.uint8))))
    pic.resize((1536, 1152), Image.Resampling.LANCZOS).save(OUT / "fir.png", optimize=True)


def field(n, width, height, order=3):
    """Periodic random lattice, evaluated in texture space."""
    y, x = np.mgrid[:n, :n] / n
    return map_coordinates(rng.random((height, width)), (y * height, x * width),
                           order=order, mode="grid-wrap")


def map01(a):
    return np.clip((a - a.min()) / np.ptp(a), 0, 1)


def weather():
    n = 512
    cloud = sum(field(n, 6 * 2**i, 5 * 2**i) * .61**i for i in range(7))
    waves = sum(field(n, 8 * 2**i, 50 * 2**i) * .61**i for i in range(4))
    beads = np.zeros((n, n))
    # Shallow crown rings on water, scattered with different ages and sizes.
    dy, dx = np.mgrid[-22:23, -22:23]
    for x, y, radius, strength in rng.random((560, 4)):
        dist = np.sqrt(dx ** 2 + dy ** 2) - (1 + radius ** 2 * 18)
        ring = np.exp(-dist ** 2 * .28) * np.cos(dist * 1.63)
        beads[(dy + int(y * n)) % n, (dx + int(x * n)) % n] += ring * strength
    Image.fromarray((255 * np.dstack((map01(cloud), map01(waves), map01(beads)))).astype(np.uint8)).save(
        OUT / "weather.png", optimize=True)


def glass():
    n = 768
    droplets = np.zeros((n, n))
    rivulets = np.zeros((n, n))
    spine = np.zeros((n, n))
    dy, dx = np.mgrid[-10:11, -10:11]
    for x, y, radius, strength in rng.random((2650, 4)):
        radius = .61 + radius ** 4 * 4.25
        dist = (dx ** 2 + ((dy - .6) * (1.0 if radius < 2.2 else .72)) ** 2) / radius**2
        shape = np.sqrt(np.maximum(.0, 1 - dist)) * (.56 + strength * .44) * radius
        pos = (dy + int(y * n)) % n, (dx + int(x * n)) % n
        droplets[pos] = np.maximum(droplets[pos], shape)
    # Long branching paths, tapered at both ends, tile seamlessly.
    for _ in range(92):
        x, y = rand(0, n), rand(0, n)
        v = rand(-.06, .06)
        length = random.randint(28, 490)
        width = rand(.60, 2.5)
        for step in range(length):
            v = v * .93 + rand(-.048, .048)
            x += v
            w = width * (.12 + .88 * min(1, step / 25, (length - step) / 10))
            xs = np.arange(round(x) - 5, round(x) + 6)
            pos = (round(y + step) % n, xs % n)
            spine[pos] = np.maximum(spine[pos], .8 * np.sqrt(np.maximum(0, w*w - (xs - x) ** 2)))
        tip = (dy + round(y + length)) % n, (dx + round(x)) % n
        rivulets[tip] = np.maximum(rivulets[tip], np.sqrt(np.maximum(0, 4 * width**2 - dx**2 - dy**2 * .5)))
    h = gaussian_filter(np.maximum(droplets, spine), .65, mode="wrap")
    flow = gaussian_filter(np.maximum(rivulets, spine), .61, mode="wrap")
    # Surface normals for fixed and moving drops in RG / BA.
    data = [np.roll(a, 1, axis) - np.roll(a, -1, axis) for a in (h, flow) for axis in (1, 0)]
    # Keep alpha nonzero for Godot texture import.
    Image.fromarray((np.clip(np.dstack(data) * 53 + 128, 1, 255)).astype(np.uint8)).save(
        OUT / "glass.png", optimize=True)


if __name__ == "__main__":
    trees()
    weather()
    glass()
