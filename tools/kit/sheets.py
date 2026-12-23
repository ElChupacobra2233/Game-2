"""Finishes in metres, ready to use, and the tools to make more.

    python tools/kit/sheets.py                    # all of them, about two minutes
    python tools/kit/sheets.py plaster carpet     # only these
    python tools/kit/sheets.py --look             # one picture of all, build/town/sheets.png

Nothing is photographed or downloaded. Each sheet is built in the order the real one
was: stock, coats, then years of hands, shoes, water. It repeats without a seam and is
kept clean of anything one would recognise twice; what happened in one place of a room
belongs into wear() of its plan. Files in game/town/finishes:

    <name>.webp         RGB colour as the eye sees it, A roughness, 0 mirror to 1 matt
    <name>_relief.webp  R slope towards +u, G slope towards the top, B open 1 or sunk 0,
                        A height, .5 is the face. Slopes are a unit normal, n = 2*c-1

A place makes its own the same way: from sheets import *; then save(folder/name, ...).
stock.py says how many metres each one covers.
"""
from __future__ import annotations

import json
import sys
import time
from math import pi
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import fft, ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT/'game/town/finishes'
F = np.float32


# --- Helpers ---------------------------------------------------------------

def fade(low, high, x):
    t = np.clip((x - low) / (high - low), 0., 1.)
    return t * t * (3. - 2. * t)


def lerp(a, b, t):
    return a + (b - a) * t


def linear(rgb):
    c = np.asarray(rgb, dtype='f8')
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055)**2.4)


def display(light):
    c = np.clip(light, 0., 1.)
    return np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9)**(1 / 2.4) - .055)


def tint(rgb):
    """A linear colour, ready to be broadcast over a sheet."""
    return np.asarray(rgb, dtype=F).reshape(1, 1, 3)


def cover(under, over, amount):
    return under + (over - under) * amount[..., None].astype(F)


class Sheet:
    """A flat piece of a surface in metres. X runs right and Y runs down."""

    def __init__(self, width, height, columns, rows, seed, wrap=(True, True)):
        self.size = width, height
        self.shape = rows, columns
        self.dx, self.dy = width / columns, height / rows
        self.x = ((np.arange(columns, dtype=F) + .5) * self.dx)[None, :]
        self.y = ((np.arange(rows, dtype=F) + .5) * self.dy)[:, None]
        self.wrap = wrap
        self.rng = np.random.default_rng(seed)

    def noise(self, coarse, fine, tilt=1., pull=(1., 1.)):
        """Periodic noise with unit deviation between two wavelengths. pull=(1, 16) draws
        it out along Y, sixteen times as long as wide."""
        rows, columns = self.shape
        white = self.rng.standard_normal(self.shape, dtype=F)
        fy = fft.fftfreq(rows, self.dy)[:, None] * pull[1]
        fx = fft.rfftfreq(columns, self.dx)[None, :] * pull[0]
        f = np.hypot(fy, fx).astype(F)
        f[0, 0] = 1. / coarse
        gain = f**-tilt / (1. + (f * fine)**6) / (1. + (1. / (f * coarse))**6)
        gain[0, 0] = 0.
        field = fft.irfft2(fft.rfft2(white, workers=2) * gain, s=self.shape, workers=2).astype(F)
        return field / max(field.std(), 1e-9)

    def line(self, coarse, fine, count, tilt=1., along='y'):
        """Independent wandering curves, one per row of the result."""
        size = self.shape[0 if along == 'y' else 1]
        step = self.dy if along == 'y' else self.dx
        f = fft.rfftfreq(size, step)
        f[0] = 1. / coarse
        gain = f**-(tilt + .5) / (1. + (f * fine)**6) / (1. + (1. / (f * coarse))**6)
        gain[0] = 0.
        out = fft.irfft(fft.rfft(self.rng.standard_normal((count, size)), axis=1) * gain, n=size, axis=1)
        return (out / np.maximum(out.std(1, keepdims=True), 1e-12)).astype(F)

    def mode(self):
        return ['wrap' if self.wrap[1] else 'nearest', 'wrap' if self.wrap[0] else 'nearest']

    def soften(self, field, radius):
        """Gaussian blur, radius in metres."""
        return ndimage.gaussian_filter(field, (radius / self.dy, radius / self.dx), mode=self.mode(), truncate=3.)

    def calm(self, colour, fine, broad, left):
        """Take out part of the contrast between two sizes, as brown varnish does."""
        light = np.log(np.maximum(colour, 1e-4))
        out = light.copy()
        for c in range(3):
            out[..., c] -= (1. - left) * (self.soften(light[..., c], fine) - self.soften(light[..., c], broad))
        return np.exp(out)

    def bend(self, field, across, down, order=1):
        """Look a field up at a displaced position, in metres."""
        j, i = np.mgrid[:self.shape[0], :self.shape[1]].astype(F)
        return ndimage.map_coordinates(field, [j + down / self.dy, i + across / self.dx], order=order, mode='grid-wrap')

    def reach(self, mask):
        """Distance in metres from each point to the nearest marked one."""
        if not mask.any():
            return np.full(self.shape, 9., dtype=F)
        py, px = [min(96, n // 3) if w else 0 for n, w in zip(self.shape, self.wrap[::-1])]
        big = np.pad(~mask, ((py, py), (px, px)), mode='wrap')
        far = ndimage.distance_transform_edt(big, sampling=(self.dy, self.dx)).astype(F)
        return far[py:py + self.shape[0], px:px + self.shape[1]]

    def cells(self, size, pull=(1., 1.), warp=0.):
        """Broken plates: the plate at each point, and the distance to its edge."""
        w, h = self.size
        nx, ny = max(2, round(w / size / pull[0])), max(2, round(h / size / pull[1]))
        gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
        px = ((gx + self.rng.random(gx.shape)) / nx * self.shape[1]).astype(int).ravel() % self.shape[1]
        py = ((gy + self.rng.random(gy.shape)) / ny * self.shape[0]).astype(int).ravel() % self.shape[0]
        seeds = np.ones(self.shape, dtype=bool)
        seeds[py, px] = False
        order = np.zeros(self.shape, dtype=np.int32)
        order[py, px] = np.arange(1, len(px) + 1)
        pad = 80
        big = np.pad(seeds, pad, mode='wrap')
        at = ndimage.distance_transform_edt(big, sampling=(self.dy / pull[1], self.dx / pull[0]),
                                            return_distances=False, return_indices=True)
        plate = np.pad(order, pad, mode='wrap')[at[0], at[1]][pad:-pad, pad:-pad]
        if warp:
            plate = self.bend(plate, warp * self.noise(size * 2, size / 5), warp * self.noise(size * 2, size / 5), 0)
        edge = (plate != np.roll(plate, 1, 0)) | (plate != np.roll(plate, 1, 1))
        return plate, self.reach(edge)

    def per_plate(self, plate, field=None):
        """One random number per plate, or the mean of a field over it."""
        count = plate.max() + 1
        if field is None:
            return self.rng.random(count).astype(F)[plate]
        total = np.bincount(plate.ravel(), field.ravel(), count)
        return (total / np.maximum(np.bincount(plate.ravel(), minlength=count), 1)).astype(F)[plate]

    def mark(self, canvas, points, width, strength=1., soft=.35, taper=True):
        """Draw a stroke in metres. Later strokes keep the stronger value."""
        points = np.asarray(points, dtype='f8')
        steps = np.hypot(*np.diff(points, axis=0).T)
        total = max(steps.sum(), 1e-9)
        done = 0.
        rows, columns = self.shape
        blur = max(soft * width, .6 * max(self.dx, self.dy))
        rim = .5 * width + blur
        for a, b, step in zip(points[:-1], points[1:], steps):
            x0, x1 = sorted((a[0], b[0]))
            y0, y1 = sorted((a[1], b[1]))
            i = np.arange(int((x0 - rim) / self.dx) - 1, int((x1 + rim) / self.dx) + 2)
            j = np.arange(int((y0 - rim) / self.dy) - 1, int((y1 + rim) / self.dy) + 2)
            if not self.wrap[0]:
                i = i[(i >= 0) & (i < columns)]
            if not self.wrap[1]:
                j = j[(j >= 0) & (j < rows)]
            if not len(i) or not len(j):
                done += step
                continue
            px = (i + .5)[None, :] * self.dx - a[0]
            py = (j + .5)[:, None] * self.dy - a[1]
            d = b - a
            q = np.clip((px * d[0] + py * d[1]) / max(step * step, 1e-12), 0., 1.)
            along = (done + q * step) / total
            slim = np.sqrt(np.clip(4. * along * (1. - along), 0., 1.)) if taper else 1.
            far = np.hypot(px - q * d[0], py - q * d[1])
            ink = strength * (1. - fade(-blur, blur, far - .5 * width * slim)) * (slim if taper else 1.)
            spot = np.ix_(j % rows, i % columns)
            canvas[spot] = np.maximum(canvas[spot], ink.astype(F))
            done += step

    def scratches(self, count, length, width, lean, spread, where=None, bow=.06, soft=.35):
        """Loose scratches. Lean is the usual direction in radians from +X."""
        canvas = np.zeros(self.shape, dtype=F)
        r = self.rng
        for _ in range(count):
            for _ in range(24):
                x, y = r.random() * self.size[0], r.random() * self.size[1]
                if where is None or r.random() < where[int(y / self.dy) % self.shape[0], int(x / self.dx) % self.shape[1]]:
                    break
            a = lean + spread * r.standard_normal()
            reach = length[0] * (length[1] / length[0])**r.random()
            t = np.linspace(-.5, .5, 6)
            curve = bow * reach * r.standard_normal() * (t * t - .08)
            path = np.stack([x + t * reach * np.cos(a) - curve * np.sin(a), y + t * reach * np.sin(a) + curve * np.cos(a)], 1)
            self.mark(canvas, path, width[0] * (width[1] / width[0])**r.random(), .25 + .75 * r.random(), soft)
        return canvas

    def slopes(self, height):
        """Unit normal of a height field in metres, X right and Y up."""
        def step(axis, size, wrap):
            if wrap:
                return (np.roll(height, -1, axis) - np.roll(height, 1, axis)) / (2. * size)
            return np.gradient(height, size, axis=axis)
        gx = step(1, self.dx, self.wrap[0])
        gy = step(0, self.dy, self.wrap[1])
        scale = 1. / np.sqrt(1. + gx * gx + gy * gy)
        return -gx * scale, gy * scale

    def open(self, height, *radii):
        """How open each point is to the room, from its depth below its surroundings."""
        shut = np.zeros(self.shape, dtype=F)
        for radius in radii:
            shut += np.maximum(0., self.soften(height, radius) - height) / radius
        return np.exp(-1.6 * shut)


def save(path, s, albedo, rough, height, cavity=None, reach=None, half=False, seed=5):
    """Write the two maps of a sheet with their sidecars, and note its mean colour. albedo
    is linear, height in metres. half: the relief at half the size, for smooth things."""
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    nx, ny = s.slopes(height)
    cavity = s.open(height, .0012, .004) if cavity is None else cavity
    reach = reach or max(3. * float(height.std()), 1e-6)
    r = np.random.default_rng(seed)
    colour = np.dstack([display(albedo), np.broadcast_to(np.clip(rough, .04, 1.), s.shape)])
    Image.fromarray(np.clip(255. * colour + r.random(colour.shape, dtype=F), 0, 255).astype('u1')).save(path.with_suffix('.webp'), quality=92, alpha_quality=92, method=5)
    relief = np.dstack([.5 + .5 * nx, .5 + .5 * ny, np.clip(cavity, 0., 1.), .5 + .5 * np.clip((height - height.mean()) / reach, -1., 1.)])
    if half: relief = (relief[0::2, 0::2] + relief[1::2, 0::2] + relief[0::2, 1::2] + relief[1::2, 1::2]) / 4
    # The graphics card keeps no more than this of it, and the rest would only fill the disk.
    step = np.array([2, 2, 4, 4])
    relief = np.clip(np.round(255. * relief / step + r.uniform(-.35, .35, relief.shape)) * step, 0, 255).astype('u1')
    Image.fromarray(relief).save(path.with_name(path.name + '_relief.webp'), lossless=True, quality=80, method=4, exact=True)
    from light import picture_sidecar
    picture_sidecar(path.with_suffix('.webp'), mode=2, mip=True)
    picture_sidecar(path.with_name(path.name + '_relief.webp'), mode=2, mip=True)
    mean = np.asarray(albedo, dtype='f8').mean((0, 1))
    note(path.name, mean)
    size = (path.with_suffix('.webp').stat().st_size + path.with_name(path.name + '_relief.webp').stat().st_size) / 1e6
    print(f'{path.name:15} {s.shape[1]}x{s.shape[0]}  mean ({mean[0]:.3f}, {mean[1]:.3f}, {mean[2]:.3f})  rough {np.mean(rough):.2f}  slope {np.sqrt((nx * nx + ny * ny).mean()):.3f}  {size:.1f} MB', flush=True)


def note(name, mean):
    """Keep the mean colour of a sheet for the traced light."""
    path = HERE/'means.json'
    known = json.loads(path.read_text()) if path.exists() else {}
    known[name] = [round(float(v), 4) for v in mean]
    path.write_text(json.dumps(dict(sorted(known.items())), indent=0) + '\n')


def rgb(text):
    """A linear colour from what the eye sees, "8a7c60", ready to be laid over a sheet."""
    return tint(linear([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)]))


def flat(s, text):
    return np.broadcast_to(rgb(text), s.shape + (3,)).astype(F).copy()


def unit(x):
    """Noise to 0..1, most of it in the middle."""
    return np.clip(.5 + x * .22, 0., 1.)


def grain(s, across, ring=.0045, knots=0, along='y', pores=1.):
    """Wood in the light of a plain-sawn board: rings that run along it, pulled round
    knots. Gives (tone 0..1, pores 0..1)."""
    w, h = s.size
    x = s.x if along == 'y' else s.y
    y = s.y if along == 'y' else s.x
    pull = (1., 16.) if along == 'y' else (16., 1.)
    r = x + s.noise(.35, .02, 1.6, pull) * .010 + s.noise(.05, .004, 1.2, pull) * .0011
    for _ in range(knots):
        kx, ky, size = s.rng.random() * w, s.rng.random() * h, s.rng.uniform(.004, .013)
        dx = (x - kx + w / 2) % w - w / 2; dy = (y - ky + h / 2) % h - h / 2
        r = r + np.sign(dx) * np.exp(-(dx * dx + (dy * .30)**2) / (size * 2.6)**2) * size * 1.5
    turns = max(1, round((w if along == 'y' else h) / ring))
    rings = np.sin(2 * pi * r * turns / (w if along == 'y' else h) + across * 6. * np.sin(2 * pi * x / (w if along == 'y' else h)))
    late = fade(.1, .95, .5 + .5 * rings)
    fibre = s.noise(.02, .0006, .6, pull)
    pore = fade(1.1, 2.4, s.noise(.004, .0005, .1, (1., 28.) if along == 'y' else (28., 1.))) * pores
    return np.clip(.55 * late + .25 * unit(fibre) + .20 * unit(s.noise(.4, .03, 1.5, pull)), 0, 1), pore


def cracks(s, count, length, width):
    """Hairline cracks that wander. Gives a mask."""
    canvas = np.zeros(s.shape, dtype=F)
    r = s.rng
    for _ in range(count):
        x, y = r.random() * s.size[0], r.random() * s.size[1]
        a = r.random() * 2 * pi
        path = [(x, y)]
        for _ in range(int(length / .02)):
            a += r.normal(0, .32)
            x, y = x + .02 * np.cos(a), y + .02 * np.sin(a)
            path.append((x, y))
        s.mark(canvas, path, width, r.uniform(.5, 1.))
    return canvas


def weave(s, threads, twill=0):
    """Plain or twill cloth: height 0..1 of the threads, the tone of each thread, and which
    of the two lies on top. threads: how many across and down, whole numbers."""
    nx, ny = threads
    u, v = s.x / s.size[0] * nx + .10 * s.noise(.06, .004, 1.), s.y / s.size[1] * ny + .10 * s.noise(.06, .004, 1.)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    top = ((i + j) % (twill + 1)) < (twill + 1) / 2 if twill else (i + j) % 2 == 0
    warp, weft = np.sin(pi * (u - np.floor(u))), np.sin(pi * (v - np.floor(v)))
    h = np.where(top, warp * (.92 if twill else .55 + .45 * weft), weft * (.92 if twill else .55 + .45 * warp))
    a, b = s.rng.normal(0, 1, nx), s.rng.normal(0, 1, ny)
    return h.astype(F), np.where(top, a[i % nx], b[j % ny]).astype(F) * .25, top


def serge(s, threads, nap=1.):
    """Thick wool in twill: ribs of four threads that run up to the right, felted over by
    a short nap. Height, tone and how much of the nap stands up."""
    u = s.x / s.size[0] * threads + .16 * s.noise(.05, .004, 1.)
    v = s.y / s.size[1] * threads + .16 * s.noise(.05, .004, 1.)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    rib = .5 + .5 * np.sin(2 * pi * (u + v) / 4)
    warp, weft = np.sin(pi * (u - np.floor(u))), np.sin(pi * (v - np.floor(v)))
    over = np.clip((rib - .28) * 3., 0, 1)
    h = over * (.45 + .55 * warp) + (1 - over) * .42 * weft
    a, b = s.rng.normal(0, 1, threads), s.rng.normal(0, 1, threads)
    tone = over * a[i % threads] + (1 - over) * b[j % threads]
    fuzz = np.clip(.5 + .30 * s.noise(.0016, .0007, .2) + .24 * s.noise(.007, .002, .6), 0, 1) * nap
    h = h * (1 - .30 * fuzz) + .30 * fuzz
    return h.astype(F), (tone * .5).astype(F), fuzz.astype(F)


# --- Walls and ceilings -------------------------------------------------------

def plaster():
    """Plasterboard, taped at 1.2 m, rolled three times, last around 1980."""
    s = Sheet(2.4, 2.4, 2048, 2048, 19540612)
    h = s.noise(.012, .0022, .8) * .000060 + s.noise(.0045, .0015, .2) * .000022 + s.noise(.5, .05, 2.) * .00030
    seam = np.minimum(np.abs(s.x - .6), np.abs(s.x - 1.8))
    h = h + .00035 * np.exp(-(seam / .05)**2) - .00016 * np.exp(-((seam - .055) / .006)**2)
    nails = np.zeros(s.shape, F)
    for x in (.6, 1.0, 1.4, 1.8, 2.2):
        for y in np.arange(.1, 2.4, .2):
            if s.rng.random() < .35:
                d = np.hypot(s.x - x - s.rng.normal(0, .004), s.y - y - s.rng.normal(0, .012))
                nails = np.maximum(nails, s.rng.uniform(.3, 1.) * np.exp(-(d / .0065)**2))
    h = h + nails * .00022
    line = cracks(s, 5, .5, .0009)
    h = h - line * .0004
    cloud = s.noise(.9, .08, 1.7)
    soil = unit(s.noise(.3, .01, 1.4))
    c = flat(s, 'b9ae92') * (1. + .030 * cloud + .018 * s.noise(.006, .0015, .3))[..., None]
    c = c * lerp(1., rgb('dccfae') / rgb('ffffff'), (.35 * soil)[..., None])
    scuff = s.scratches(26, (.02, .14), (.0008, .003), .2, 1.2)
    c = c * (1. - .22 * scuff)[..., None]
    c = cover(c, rgb('5f5644'), np.clip(line * .75, 0, 1))
    save(OUT/'plaster', s, c, np.clip(.66 + .05 * unit(cloud) - .10 * scuff + .02 * s.noise(.01, .002, .5), .3, .95), h, s.open(h, .003, .010), half=True)


def ceiling():
    """Sprayed ceiling, gone yellow with smoke."""
    s = Sheet(2.4, 2.4, 2048, 2048, 19680311)
    blob = np.maximum(s.noise(.010, .0030, .4), -.2) + .5 * np.maximum(s.noise(.005, .002, .2) - .8, 0.)
    h = blob * .00065
    soil = unit(s.noise(1.1, .06, 1.8))
    c = flat(s, 'aaa088') * (1. + .05 * s.noise(.01, .003, .4) + .05 * s.noise(.8, .1, 2.))[..., None]
    c = c * lerp(1., .80, soil[..., None] * .5)
    save(OUT/'ceiling', s, c, np.full(s.shape, .92, F), h, s.open(h, .003, .008), half=True)


def panelling():
    """Mahogany-stained panelling, 1.22 by 2.44, with V grooves at uneven distances."""
    s = Sheet(1.22, 2.44, 1024, 2048, 19540901)
    edges = np.array([0, .102, .229, .356, .432, .584, .711, .813, .965, 1.067, 1.22])
    tone, pore = grain(s, .4, ring=.0062)
    plank = np.clip(np.searchsorted(edges, s.x[0], side='right') - 1, 0, 9)
    shifted, pores = np.zeros(s.shape, F), np.zeros(s.shape, F)
    for k in range(10):
        m, dy = plank == k, int(s.rng.random() * s.shape[0])
        a, b = np.roll(tone, dy, 0), np.roll(pore, dy, 0)
        if k % 2: a, b = a[::-1], b[::-1]
        shifted[:, m], pores[:, m] = a[:, m], b[:, m]
    lift = s.rng.normal(1., .10, 10)[plank][None].astype(F)
    c = lerp(rgb('3b2416'), rgb('7a4f2c'), shifted[..., None]) * lift[..., None]
    c = cover(c, rgb('24150c'), pores * .55)
    seam = np.broadcast_to(np.min(np.abs(s.x[0][:, None] - edges[None]), 1)[None], s.shape)
    groove = np.clip(1. - seam / .0024, 0, 1).astype(F)
    c = cover(c, rgb('150d08'), fade(.15, .8, groove))
    h = (-groove * .0016 - pores * .00005 + shifted * .00002 + s.noise(.3, .03, 1.8) * .00010).astype(F)
    film = unit(s.noise(.25, .01, 1.3, (1., 2.5)))
    c = c * (1. - .10 * film)[..., None]
    rough = .30 + .22 * film + .12 * pores + .30 * groove - .06 * s.scratches(60, (.02, .22), (.0005, .0014), pi / 2, .5)
    save(OUT/'panelling', s, c, np.clip(rough, .16, .9), h, s.open(h, .002, .006))


def wallpaper():
    """Paper of the fifties, 53 cm wide: small sprigs on a pale stripe, browned by smoke."""
    s = Sheet(1.06, 1.06, 1536, 1536, 19540622)
    k = 2 * 1536 / 1.06
    im = Image.new('L', (3072, 3072), 0); leaf = Image.new('L', im.size, 0)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(leaf)
    for row in range(8):
        for col in range(8):
            x, y = (col + .5) * .1325, (row + (.25 if col % 2 else .75)) * .1325
            for px in (x - 1.06, x, x + 1.06):
                for py in (y - 1.06, y, y + 1.06):
                    if not (-.1 < px < 1.16 and -.1 < py < 1.16): continue
                    side = 1 if (row + col) % 2 else -1
                    pts = [(px + side * .016 * np.sin(t * 2.4), py + .038 - t * .062) for t in np.linspace(0, 1, 12)]
                    e.line([(a * k, b * k) for a, b in pts], fill=200, width=5)
                    for t, r_, away in ((.25, .010, 1), (.45, .011, -1), (.65, .009, 1)):
                        a, b = pts[int(t * 11)]
                        cx, cy = a + away * .009, b - .004
                        e.polygon([((cx + r_ * np.cos(q)) * k, (cy + r_ * .42 * np.sin(q) - away * np.cos(q) * .004) * k) for q in np.linspace(0, 2 * pi, 14)], fill=230)
                    a, b = pts[-1]
                    for q in range(5):
                        cx, cy = a + .0062 * np.cos(q * 2 * pi / 5 + .3), b + .0062 * np.sin(q * 2 * pi / 5 + .3)
                        d.ellipse([(cx - .0052) * k, (cy - .0052) * k, (cx + .0052) * k, (cy + .0052) * k], fill=235)
                    d.ellipse([(a - .0026) * k, (b - .0026) * k, (a + .0026) * k, (b + .0026) * k], fill=90)
    flower = np.asarray(im.resize((1536, 1536), Image.LANCZOS), F) / 255
    green = np.asarray(leaf.resize((1536, 1536), Image.LANCZOS), F) / 255
    ink = np.clip(.72 + .25 * s.noise(.004, .001, .3), 0, 1)
    stripe = .5 + .5 * np.sign(np.sin(2 * pi * s.x / .06625))
    c = flat(s, 'b8aa86') * (1. - .055 * stripe)[..., None]
    c = cover(c, rgb('6f7452'), green * ink * .75)
    c = cover(c, rgb('99553f'), flower * ink * .70)
    c = c * (1. + .05 * s.noise(.6, .05, 1.8) + .02 * s.noise(.003, .001, .2))[..., None]
    c = c * lerp(1., rgb('d8c49a') / rgb('ffffff'), (.45 * unit(s.noise(.5, .02, 1.5)))[..., None])
    seam = np.minimum(np.abs(s.x - .53), np.minimum(s.x, 1.06 - s.x))
    h = s.noise(.002, .0008, .2) * .000010 + np.maximum(s.noise(.12, .03, 1.6) - 1.1, 0.) * .00045 + .00018 * fade(.004, .0, seam) + s.noise(.4, .05, 2.) * .00018
    c = c * (1. - .28 * fade(.0014, .0, seam))[..., None]
    save(OUT/'wallpaper', s, c, .80 - .06 * flower, h.astype(F), half=True)


def tile():
    """Bathroom tile, 108 mm, white gone to cream, crazed, with grey joints."""
    s = Sheet(.864, .864, 1024, 1024, 19540704)
    p = .108
    u, v = (s.x % p) - p / 2, (s.y % p) - p / 2
    edge = p / 2 - np.maximum(np.abs(u), np.abs(v))
    at = np.broadcast_to((s.y // p).astype(int), s.shape) % 8, np.broadcast_to((s.x // p).astype(int), s.shape) % 8
    pick = s.rng.normal(0, 1, (8, 8))[at]
    joint = fade(.0021, .0009, edge)
    dome = np.clip(edge / .006, 0, 1)**.5
    tilt = s.rng.normal(0, .0011, (8, 8, 2))[at]
    h = (dome * .0011 + (tilt[..., 0] * u + tilt[..., 1] * v)) * (1 - joint) + joint * (s.noise(.004, .001, .5) * .00008)
    plate, far = s.cells(.009, warp=.002)
    craze = np.exp(-(far / .00035)**2) * unit(s.noise(.2, .03, 1.2))
    c = flat(s, 'c3bba2') * (1. + .045 * pick + .02 * s.noise(.05, .006, 1.))[..., None]
    c = cover(c, rgb('8d7f62'), craze * .38)
    c = cover(c, rgb('5a5346') * (.7 + .6 * unit(s.noise(.15, .006, 1.1)))[..., None], joint)
    save(OUT/'tile', s, c, np.clip(.13 + .10 * unit(s.noise(.08, .004, 1.)) + .7 * joint, .05, .95), h.astype(F), np.clip(1. - .55 * joint, 0, 1))


def _concrete(s, base, holes=1.):
    cloud, sand = s.noise(1.2, .03, 1.7), s.noise(.004, .0014, .1)
    pit = np.zeros(s.shape, F)
    for _ in range(int(900 * holes)):
        x, y, r = s.rng.random() * s.size[0], s.rng.random() * s.size[1], s.rng.uniform(.0008, .0042)
        s.mark(pit, [(x, y), (x + r * .3, y + r * .2)], r * 2, 1., .2, False)
    h = s.noise(.4, .03, 1.8) * .0006 + sand * .00006 - pit * .0012 + s.noise(.03, .004, 1.) * .00012
    c = flat(s, base) * (1. + .085 * cloud + .05 * sand + .05 * s.noise(.06, .005, 1.1))[..., None]
    return c * (1. - .5 * pit)[..., None], h, cloud, pit


def concrete():
    """Bare cast concrete with the lines of its boards."""
    s = Sheet(2.4, 2.4, 2048, 2048, 19610502)
    c, h, cloud, pit = _concrete(s, '7f7a6e')
    which = np.broadcast_to((s.y // .2).astype(int), s.shape) % 12
    line = fade(.0966, .0995, np.abs(((s.y + .0015 * s.noise(.5, .1, 1.5)) % .2) - .1))
    h = h + s.rng.normal(0, .0007, 12)[which] + line * .0011
    c = c * (1. + s.rng.uniform(-.06, .06, 12)[which] - .12 * line)[..., None]
    crack = cracks(s, 4, .9, .0014)
    c = c * (1. - .55 * crack)[..., None]; h = h - crack * .001
    save(OUT/'concrete', s, c, .86 - .05 * unit(cloud), h.astype(F), s.open(h, .003, .01), half=True)


def concrete_paint():
    """Floor paint on concrete, grey-green, worn through where feet turn."""
    s = Sheet(2.4, 2.4, 2048, 2048, 19610503)
    c, h, cloud, pit = _concrete(s, '7a766b', .5)
    skin = 1. - fade(.95, 1.45, s.noise(.35, .008, 1.25) + .35 * s.noise(.01, .002, .4))
    paint = flat(s, '596257') * (1. + .05 * s.noise(.5, .02, 1.6) + .02 * s.noise(.004, .0014, .2))[..., None]
    c = cover(c, paint, skin * .97)
    c = c * (1. - .16 * s.scratches(160, (.03, .30), (.0006, .0022), .6, 1.4))[..., None]
    h = h * (1. - .5 * skin) + skin * .00016
    save(OUT/'concrete_paint', s, c, np.clip(.82 - .36 * skin + .04 * s.noise(.2, .01, 1.2), .2, .95), h.astype(F), s.open(h, .003, .01), half=True)


def block():
    """Painted concrete block: 40 by 20 cm, sand faces, struck joints, three coats."""
    s = Sheet(1.2192, 1.2192, 1536, 1536, 19580203)
    W, H = .4064, .2032
    row = np.floor(s.y / H).astype(int)
    u = (s.x + (row % 2) * W / 2) % W; v = s.y % H
    col = np.floor((s.x + (row % 2) * W / 2) / W).astype(int) % 3
    edge = np.minimum(np.minimum(u, W - u), np.minimum(v, H - v)) + .0008 * s.noise(.03, .004, 1.)
    joint = fade(.0068, .0036, edge)
    pick = s.rng.normal(0, 1, (6, 3))[np.broadcast_to(row, s.shape), np.broadcast_to(col, s.shape)]
    sand = np.maximum(s.noise(.006, .0018, .3), -1.5)
    pit = fade(1.5, 2.3, s.noise(.008, .0025, .3))
    h = (sand * .00022 - pit * .0011) * (1 - joint) - joint * .0030 + pick * .0005 * (1 - joint) + s.noise(.004, .0014, .1) * .00005
    c = flat(s, 'a8a58e') * (1. + .03 * pick + .05 * s.noise(.6, .04, 1.7))[..., None]
    c = c * (1. - .30 * joint * unit(s.noise(.1, .01, 1.)) - .28 * pit)[..., None]
    save(OUT/'block', s, c, np.clip(.50 + .10 * unit(s.noise(.2, .01, 1.2)) + .2 * pit, .2, .95), h.astype(F), s.open(h, .003, .009))


def brick():
    """Common red brick, 203 by 68 mm with its joint, sooty."""
    s = Sheet(1.016, 1.016, 1536, 1536, 19310419)
    W, H = .2032, 1.016 / 15
    row = np.floor(s.y / H).astype(int)
    shift = (row % 2) * W / 2
    u = (s.x + shift) % W; v = s.y % H
    col = np.floor((s.x + shift) / W).astype(int) % 5
    edge = np.minimum(np.minimum(u, W - u), np.minimum(v, H - v)) + .0010 * s.noise(.02, .003, 1.)
    joint = fade(.0062, .0036, edge)
    at = np.broadcast_to(row, s.shape) % 15, np.broadcast_to(col, s.shape)
    pick, warm = s.rng.normal(0, 1, (15, 5))[at], s.rng.random((15, 5))[at]
    face = s.noise(.012, .0016, .7)
    h = (face * .00022 + pick * .0007) * (1 - joint) - joint * .0052 + joint * s.noise(.005, .0014, .2) * .00025
    c = lerp(rgb('74402d'), rgb('5a3a30'), warm[..., None]) * (1. + .10 * pick + .10 * face)[..., None]
    c = cover(c, rgb('827a6b') * (1. + .15 * s.noise(.01, .002, .5))[..., None], joint)
    c = c * (1. - .30 * unit(s.noise(.5, .03, 1.6)))[..., None]
    save(OUT/'brick', s, np.maximum(c, .002), np.full(s.shape, .88, F), h.astype(F), s.open(h, .004, .012))


# --- Floors -------------------------------------------------------------------

def linoleum():
    """Sheet linoleum of the fifties: marbled, waxed for thirty years, traffic in it."""
    s = Sheet(1.83, 1.83, 2048, 2048, 19540815)
    swirl = s.bend(s.noise(.25, .004, 1.3, (1., .35)), .03 * s.noise(.3, .05, 1.5), .05 * s.noise(.3, .05, 1.5))
    vein = np.exp(-(np.abs(s.bend(s.noise(.18, .006, 1.4, (.5, 1.2)), .04 * s.noise(.2, .04, 1.5), 0.)) / .13)**2)
    c = lerp(rgb('5b4a35'), rgb('8a7450'), unit(swirl)[..., None])
    c = cover(c, rgb('b09a70'), vein * .45)
    c = cover(c, rgb('3a2c20'), fade(1.2, 2.2, s.noise(.05, .003, 1., (1., .4))) * .6)
    wax = unit(s.noise(.5, .02, 1.5))
    scratch = s.scratches(420, (.01, .16), (.0004, .0014), .4, 1.5)
    c = c * (1. + .06 * s.noise(.7, .1, 1.8) - .10 * scratch)[..., None]
    h = s.noise(.5, .06, 2.) * .00030 + s.noise(.01, .002, .5) * .000006 - scratch * .00004
    save(OUT/'linoleum', s, c, np.clip(.26 + .20 * wax + .22 * scratch, .1, .9), h.astype(F), half=True)


def vinyl():
    """Asphalt tile, 30 cm, two browns laid in turns with the marble crosswise."""
    s = Sheet(1.2192, 1.2192, 1536, 1536, 19540816)
    T = .3048
    at = np.broadcast_to(np.floor(s.y / T).astype(int), s.shape) % 4, np.broadcast_to(np.floor(s.x / T).astype(int), s.shape) % 4
    odd = (at[0] + at[1]) % 2 == 1
    streak = np.where(odd, s.noise(.16, .002, 1., (1., 8.)), s.noise(.16, .002, 1., (8., 1.)))
    c = np.where(odd[..., None], lerp(rgb('45362a'), rgb('5f4a37'), unit(streak)[..., None]), lerp(rgb('8d7c5e'), rgb('a59372'), unit(streak)[..., None]))
    c = c * (1. + .05 * s.rng.normal(0, 1, (4, 4))[at])[..., None]
    u, v = s.x % T, s.y % T
    joint = np.broadcast_to(fade(.0011, .0003, np.minimum(np.minimum(u, T - u), np.minimum(v, T - v))), s.shape)
    c = cover(c, rgb('1c1712'), joint * .85)
    scratch = s.scratches(300, (.01, .14), (.0004, .0014), .4, 1.5)
    tilt = s.rng.normal(0, .0022, (4, 4, 2))[at]
    h = tilt[..., 0] * (u - T / 2) + tilt[..., 1] * (v - T / 2) - joint * .0007 - scratch * .00004
    save(OUT/'vinyl', s, c * (1. - .10 * scratch)[..., None], np.clip(.30 + .16 * unit(s.noise(.4, .02, 1.5)) + .25 * scratch + .3 * joint, .1, .9), h.astype(F), np.clip(1. - .5 * joint, 0, 1))


def carpet():
    """Low loop pile, rust and brown, flattened and matted."""
    s = Sheet(.90, .90, 1536, 1536, 19790210)
    n = 200
    gx, gy = np.meshgrid(np.arange(n), np.arange(n))
    off = s.rng.normal(0, .20, (n, n, 2))
    px, py = ((gx + .5 + (gy % 2) * .5 + off[..., 0]) / n) % 1., ((gy + .5 + off[..., 1]) / n) % 1.
    order = np.zeros(s.shape, dtype=np.int32)
    order[(py * s.shape[0]).astype(int).ravel() % s.shape[0], (px * s.shape[1]).astype(int).ravel() % s.shape[1]] = np.arange(1, n * n + 1)
    big = np.pad(order, 40, mode='wrap')
    far, at = ndimage.distance_transform_edt(big == 0, return_indices=True)
    far = far[40:-40, 40:-40].astype(F) * s.dx
    tuft = big[at[0], at[1]][40:-40, 40:-40]
    lean = s.rng.normal(0, 1, n * n + 1)[tuft].astype(F)
    mix = s.rng.random(n * n + 1)[tuft]
    worn = unit(s.noise(.35, .03, 1.4))
    loop = np.clip(1. - (far / .0030)**2, 0, 1)
    fibre = s.noise(.0020, .0012, 0.)
    h = loop * (.0013 - .0005 * worn) + lean * .00022 + fibre * .00007
    c = np.where((mix < .52)[..., None], rgb('6a4026'), np.where((mix < .82)[..., None], rgb('4a3322'), rgb('8a6a40')))
    c = c * (1. + .08 * fibre + .06 * lean)[..., None] * (.42 + .58 * loop)[..., None]
    c = c * lerp(1., rgb('b9a88c') / rgb('e8e0d0'), (worn * .5)[..., None])
    save(OUT/'carpet', s, np.maximum(c, .002), np.full(s.shape, .97, F), h.astype(F), np.clip(.25 + .75 * loop, 0, 1))


# --- Wood and metal, laid by the texture places of the mesh, V along the length -------

def varnish():
    """Oak or fir trim under brown varnish that has gone dark and dull."""
    s = Sheet(.60, 2.40, 512, 2048, 19540911)
    tone, pore = grain(s, .3, ring=.0052, knots=2)
    c = cover(lerp(rgb('4a2e18'), rgb('8b6236'), tone[..., None]), rgb('2a190c'), pore * .6)
    film = unit(s.noise(.3, .008, 1.3, (1., 3.)))
    c = c * (1. - .16 * film)[..., None]
    h = -pore * .00006 + tone * .00002 + s.noise(.2, .02, 1.6) * .00006
    save(OUT/'varnish', s, c, np.clip(.28 + .24 * film + .14 * pore, .12, .9), h.astype(F))


def woodpaint():
    """Boards under many coats of oil paint: brush marks along, chips at random."""
    s = Sheet(.60, 2.40, 512, 2048, 19540912)
    tone, pore = grain(s, .3, ring=.0055, knots=2)
    brush = s.noise(.010, .0010, .5, (1., 50.)) + .5 * s.noise(.03, .003, 1., (1., 20.))
    lumps = s.noise(.05, .0025, 1.)
    chip = fade(2.55, 2.75, lumps + .5 * s.noise(.4, .05, 1.5))
    c = flat(s, 'b8ae93') * (1. + .018 * brush + .04 * s.noise(.5, .05, 1.6))[..., None]
    c = cover(c, lerp(rgb('6b4a2a'), rgb('a07a4c'), tone[..., None]), chip)
    h = brush * .000022 + tone * .00005 - chip * .00035 + s.noise(.25, .03, 1.7) * .0001
    save(OUT/'woodpaint', s, c, np.clip(.44 + .05 * brush + .35 * chip, .2, .95), h.astype(F))


def enamel():
    """Stoved enamel on sheet steel: orange peel, fine scratches, few chips with rust."""
    s = Sheet(.80, .80, 1024, 1024, 19610715)
    peel = s.noise(.004, .0016, .4)
    scratch = s.scratches(160, (.01, .20), (.0004, .0012), .3, 1.4)
    n = s.noise(.06, .003, 1.) + .5 * s.noise(.3, .05, 1.5)
    chip, rust = fade(2.75, 2.9, n), fade(2.2, 2.8, n)
    c = flat(s, 'b4b09f') * (1. + .03 * s.noise(.5, .05, 1.6))[..., None]
    c = c * (1. - .18 * scratch)[..., None]
    c = cover(cover(c, rgb('5a3318'), rust * .55), rgb('2a1c14'), chip)
    h = peel * .0000045 - chip * .00012 - scratch * .00001 + s.noise(.3, .05, 1.8) * .0002
    save(OUT/'enamel', s, c, np.clip(.32 + .10 * unit(s.noise(.2, .01, 1.2)) + .14 * scratch + .45 * chip, .1, .95), h.astype(F))


# --- Cloth, laid by the texture places of the mesh in metres -----------------------

def upholstery():
    """Coarse woven cover of a motel chair, olive and brown."""
    s = Sheet(.40, .40, 1024, 1024, 19660102)
    h, tone, top = weave(s, (170, 170))
    c = np.where(top[..., None], rgb('5d5636'), rgb('7a6a42')) * (1. + .22 * tone + .10 * s.noise(.1, .01, 1.2))[..., None]
    c = c * (.55 + .45 * h)[..., None]
    save(OUT/'upholstery', s, np.maximum(c, .002), np.full(s.shape, .93, F), h * .00055 + s.noise(.05, .01, 1.5) * .0002, np.clip(.45 + .55 * h, 0, 1))


def bedlinen():
    """Percale, washed four hundred times, with soft creases."""
    s = Sheet(.60, .60, 1024, 1024, 19880404)
    n = s.noise(.0022, .0012, .1)
    crease = s.bend(np.abs(s.noise(.11, .012, 1.5)), .02 * s.noise(.2, .04, 1.5), 0.)
    soft = s.noise(.09, .012, 1.7)
    h = n * .000020 + np.exp(-(crease / .10)**2) * .00055 + soft * .00055
    c = flat(s, 'c9c5b8') * (1. + .02 * s.noise(.3, .03, 1.5) + .012 * n)[..., None]
    save(OUT/'bedlinen', s, c, np.full(s.shape, .90, F), h.astype(F), np.clip(1. - .08 * np.maximum(-soft, 0), 0, 1))


def felted(s, c, threads):
    """Colour and relief of a thick wool blanket, milled until the weave is only guessed:
    a soft cloudy nap, pale single hairs, and the ribs of the twill underneath."""
    h, tone, fuzz = serge(s, threads)
    low = .5 * s.noise(.16, .02, 1.6) + .5 * s.noise(.05, .008, 1.5)
    nap = s.noise(.0030, .0008, .7)
    tuft = s.noise(.011, .0035, .9)
    c = c * (1. + .070 * low + .055 * tuft + .075 * nap + .012 * tone + .055 * (h - .5))[..., None]
    area = s.size[0] * s.size[1] / .384
    c = cover(c, c * 1.55 + .012, s.scratches(int(9000 * area), (.001, .006), (.00016, .0003), .7, 1.6, bow=.45) * .22)
    c = cover(c, c * .62, s.scratches(int(5000 * area), (.001, .005), (.00016, .0003), .2, 1.6, bow=.45) * .30)
    c = cover(c, rgb('b4b1a6'), s.scratches(int(420 * area), (.004, .018), (.00016, .0003), .7, 1.6, bow=.5) * .55)
    return np.maximum(c, .002), (h * .00006 + nap * .00005 + tuft * .00006 + low * .00045).astype(F), h


def blanket():
    """Gray army wool, felted: a cloudy nap and a stray hair here and there."""
    s = Sheet(.50, .50, 1024, 1024, 19650120)
    c, height, h = felted(s, flat(s, '5e5f5e'), 240)
    save(OUT/'blanket', s, c, np.full(s.shape, .97, F), height, np.clip(.86 + .14 * h, 0, 1))


def chenille():
    """Tufted bedspread: soft rows of tufts on cotton."""
    s = Sheet(.64, .64, 1024, 1024, 19570602)
    p = .020
    u = (s.x + .0012 * s.noise(.2, .02, 1.2)) % p - p / 2
    row = np.exp(-(u / .0058)**2)
    beat = .5 + .5 * np.sin(2 * pi * s.y / .0080 + s.rng.random(32)[np.broadcast_to((s.x // p).astype(int), s.shape) % 32] * 6)
    nap = s.noise(.0022, .0010, .3)
    h = row * (.0024 + .0007 * beat + .0006 * nap) + nap * .00012
    c = flat(s, 'a29077') * (1. + .06 * nap + .06 * s.noise(.3, .03, 1.5))[..., None]
    c = c * (.84 + .16 * row * (.7 + .3 * beat))[..., None]
    save(OUT/'chenille', s, c, np.full(s.shape, .97, F), h.astype(F), np.clip(.70 + .30 * row, 0, 1))


def curtain():
    """Lined cotton in a big faded weave of leaves, mustard on brown."""
    s = Sheet(.60, .60, 1024, 1024, 19710330)
    h, tone, top = weave(s, (300, 300))
    a, b = s.noise(.12, .012, 1.6), s.noise(.10, .012, 1.6)
    field = np.sin(a * 2.4) * np.cos(b * 2.2)
    c = lerp(rgb('5e4a30'), rgb('8f7440'), fade(.25, .4, field)[..., None])
    c = cover(c, rgb('3a2c1e'), np.exp(-(np.abs(field - .3) / .05)**2) * .6)
    c = c * (1. + .10 * tone + .05 * s.noise(.3, .03, 1.5))[..., None] * (.75 + .25 * h)[..., None]
    save(OUT/'curtain', s, np.maximum(c, .002), np.full(s.shape, .92, F), h * .00012 + s.noise(.05, .008, 1.5) * .0002, np.clip(.6 + .4 * h, 0, 1))


def knit():
    """Stocking stitch in soft wool, 26 stitches to ten centimetres."""
    s = Sheet(.20, .20, 1024, 1024, 19850912)
    u, v = s.x / .20 * 52 + .06 * s.noise(.05, .004, 1.), s.y / .20 * 70 + .08 * s.noise(.05, .004, 1.)
    a = u - np.floor(u)
    side, off = np.where(a < .5, 1., -1.), np.abs(a - .5) - .25
    b = v + side * off * 1.7
    b = b - np.floor(b)
    leg = np.clip(1. - (off / .235)**2, 0, 1)**.5
    ply = .5 + .5 * np.sin(2 * pi * (b * 2.2 + side * off * 5.))
    h = leg * (.55 + .45 * np.clip(1. - (np.abs(b - .5) / .56)**4, 0, 1))
    fuzz = s.noise(.0014, .0006, .2)
    hair = s.scratches(700, (.002, .012), (.00020, .0004), .7, 1.6, bow=.4)
    c = flat(s, '7b6f63') * (1. + .07 * fuzz + .05 * s.noise(.08, .01, 1.3))[..., None] * (.38 + .50 * h + .12 * ply * h)[..., None]
    c = cover(c, rgb('b0a594'), hair * .35)
    save(OUT/'knit', s, np.maximum(c, .002), np.full(s.shape, .97, F), (h * .0011 + ply * h * .00012 + fuzz * .00007 + hair * .0002).astype(F), np.clip(.25 + .75 * h, 0, 1))


def leather():
    """Brown vinyl or leather with pores, wrinkles and rubbed ridges."""
    s = Sheet(.50, .50, 1024, 1024, 19620711)
    plate, far = s.cells(.0032, warp=.0008)
    fold = np.exp(-(np.abs(s.noise(.10, .006, 1.4)) / .10)**2)
    top = np.clip(far / .0011, 0, 1)
    h = top**.6 * .00011 - fold * .00030 + s.noise(.1, .01, 1.5) * .0002
    c = flat(s, '4d2f1f') * (1. + .10 * s.noise(.2, .02, 1.4))[..., None]
    c = cover(c, rgb('7d5638'), fade(.4, 1., s.noise(.1, .004, 1.2)) * top * .35)
    save(OUT/'leather', s, np.maximum(c * (1. - .35 * fold)[..., None], .002), np.clip(.44 + .10 * unit(s.noise(.1, .01, 1.2)), .2, .9), h.astype(F))


# --- Shared by everything ----------------------------------------------------------

def grit():
    """128 mm of pores, brush hairs and dust, for a nose against the wall. Slopes in rg,
    four times as steep as they are, soft noise in blue, specks in alpha."""
    s = Sheet(.128, .128, 512, 512, 19970814)
    height = s.noise(.0045, .0006, .7) * .0000135 + s.noise(.0016, .0005, 0.) * .0000022
    nx, ny = s.slopes(height)
    _plain('grit', np.dstack([.5 + 2. * nx, .5 + 2. * ny, .5 + .19 * s.noise(.064, .0009, 1.25), .5 + .17 * s.noise(.0030, .0005, .2)]), s)


def patina():
    """384 mm of age for small parts: film in red, spots in green, scratches in blue, and
    in alpha a fibre along U for wood."""
    s = Sheet(.384, .384, 1024, 1024, 19970815)
    film = unit(s.noise(.12, .003, 1.1) * 1.2)
    spots = unit(s.noise(.02, .0012, .7) * 1.1 + .4 * s.noise(.2, .02, 1.4))
    lines = np.clip(.5 + .5 * s.scratches(340, (.006, .10), (.0003, .0009), .1, .5) - .12 * s.scratches(260, (.006, .10), (.0003, .0009), 1.3, 1.), 0, 1)
    _plain('patina', np.dstack([film, spots, lines, unit(s.noise(.05, .0010, .8, (16., 1.)) * 1.3)]), s)


def _plain(name, maps, s):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(255. * maps + s.rng.random(maps.shape, dtype=F), 0, 255).astype('u1')).save(OUT/f'{name}.png', compress_level=9)
    from light import picture_sidecar
    picture_sidecar(OUT/f'{name}.png', mode=2, mip=True)
    print(f'{name:15} {s.shape[1]}x{s.shape[0]}', flush=True)


SHEETS = {f.__name__: f for f in (plaster, ceiling, panelling, wallpaper, tile, concrete, concrete_paint, block, brick, linoleum, vinyl, carpet, varnish, woodpaint, enamel,
                                  upholstery, bedlinen, blanket, chenille, curtain, knit, leather, grit, patina)}


def overview(folder=OUT, out=None):
    """All colour sheets side by side, to look at."""
    files = sorted(f for f in Path(folder).glob('*.webp') if not f.stem.endswith('_relief'))
    side = 380
    page = Image.new('RGB', (side * 6, (side + 24) * -(-len(files) // 6)), (20, 20, 20))
    draw = ImageDraw.Draw(page)
    for i, f in enumerate(files):
        im = Image.open(f).convert('RGB')
        k = min(im.size)
        x, y = i % 6 * side, i // 6 * (side + 24)
        page.paste(im.crop((0, 0, k, k)).resize((side - 6, side - 6), Image.LANCZOS), (x, y))
        draw.text((x + 4, y + side - 2), f.stem, fill=(220, 220, 220))
    out = Path(out or ROOT/'build/town/sheets.png')
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out)
    print(out)


if __name__ == '__main__':
    sys.path.insert(0, str(HERE))
    names = [a for a in sys.argv[1:] if not a.startswith('--')]
    if '--look' not in sys.argv or names:
        for name in names or SHEETS:
            start = time.time()
            SHEETS[name]()
            print(f'{"":15} {time.time() - start:.0f} s', flush=True)
    if '--look' in sys.argv: overview()
