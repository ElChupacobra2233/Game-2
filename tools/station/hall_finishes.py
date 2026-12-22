"""Finishes for the south hall: paint, boards, tile, steel, brass and the door.

    python tools/station/hall_finishes.py               # every sheet
    python tools/station/hall_finishes.py boards door   # only these

Needs NumPy, SciPy and Pillow. Nothing is photographed or downloaded. Each
sheet is built in metres and in the order the real one was: stock, coats, then
sixty years of hands, shoes, water and repainting. Every finish makes two maps
in game/world/finishes:

    hall_<name>.png         RGB  colour, as display values
                            A    roughness, 0 mirror to 1 matt
    hall_<name>_relief.png  R    slope of the surface towards +u, .5 is flat
                            G    slope towards the top of the picture
                            B    height, .5 is the original face. On the steel
                                 1 where the enamel is whole and 0 in chips and
                                 rust, on brass and the kick plate 1 where the
                                 metal is clean and 0 under tarnish or dirt
                            A    how open the point is, 0 deep in a crack

R and G hold the unit normal, n = 2*c-1 with z = sqrt(1-x*x-y*y).
"""
from __future__ import annotations

import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import fft, ndimage

OUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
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
    """A flat piece of the station in metres. X runs right and Y runs down."""

    def __init__(self, width, height, columns, rows, seed, wrap=(True, True)):
        self.size = width, height
        self.shape = rows, columns
        self.dx, self.dy = width / columns, height / rows
        self.x = ((np.arange(columns, dtype=F) + .5) * self.dx)[None, :]
        self.y = ((np.arange(rows, dtype=F) + .5) * self.dy)[:, None]
        self.wrap = wrap
        self.rng = np.random.default_rng(seed)

    def noise(self, coarse, fine, tilt=1., pull=(1., 1.)):
        """Periodic noise with unit deviation between two wavelengths."""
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

    def save(self, name, albedo, rough, height, cavity, reach=None, seed=5, metal=None):
        """Write both maps. Ordered dither keeps the gentle slopes from banding."""
        r = np.random.default_rng(seed)
        nx, ny = self.slopes(height)
        reach = reach or max(4. * float(height.std()), 1e-6)
        colour = np.dstack([display(albedo), np.clip(rough, .04, 1.)])
        level = .5 + .5 * np.clip(height / reach, -1., 1.) if metal is None else np.clip(metal, 0., 1.)
        relief = np.dstack([.5 + .5 * nx, .5 + .5 * ny, level, np.clip(cavity, 0., 1.)])
        for suffix, maps in (('', colour), ('_relief', relief)):
            step = 255. * maps + r.random(maps.shape, dtype=F)
            Image.fromarray(np.clip(step, 0, 255).astype('u1')).save(OUT / f'hall_{name}{suffix}.png', compress_level=9)
        mean = np.asarray(albedo, dtype='f8').mean((0, 1))
        size = sum((OUT / f'hall_{name}{s}.png').stat().st_size for s in ('', '_relief')) / 1e6
        print(f'{name:9} {self.shape[1]}x{self.shape[0]}  linear albedo ({mean[0]:.3f}, {mean[1]:.3f}, {mean[2]:.3f})  '
              f'roughness {rough.mean():.2f} ({np.quantile(rough, .05):.2f} to {np.quantile(rough, .95):.2f})  '
              f'slope {np.sqrt((nx * nx + ny * ny).mean()):.3f}  {size:.1f} MB', flush=True)


# --- Boards ----------------------------------------------------------------

PITCH = .08


def figure(r, wander, rough, fibre, x, y, sawn):
    """Growth rings of one board, cut from its own place in its own log."""
    flat = r.random() < sawn
    heart = r.uniform(-.018, .018) if flat else r.choice([-1., 1.]) * r.uniform(.05, .13)
    depth = r.uniform(.010, .030) if flat else r.uniform(.02, .10)
    ring = r.uniform(.0024, .0042) if flat else r.uniform(.0013, .0024)
    lean = r.choice([-1., 1.]) * r.uniform(.030, .075)
    drift, sink = wander
    out = np.hypot(x - heart - .0035 * drift[:, None] - .010 * r.standard_normal() * (y / .86 - .5), depth + .0020 * sink[:, None])
    out = out + lean * y + rough
    # The rings part around a branch, and the branch is harder and darker.
    knot, ringed = np.zeros(out.shape, dtype=F), np.zeros(out.shape, dtype=F)
    if r.random() < .55:
        kx, ky, size = r.uniform(-.026, .026), r.uniform(.05, .80), r.uniform(.0025, .0062)
        far = np.hypot(x - kx, (y - ky) * .62) * (1. + .10 * np.sin(3. * np.arctan2(y - ky, x - kx) + 2.))
        out = out + ring * 4.2 * np.exp(-(far / (size * 2.6))**1.3)
        knot = 1. - fade(size * .72, size * 1.12, far + .10 * rough)
        ringed = np.exp(-((far - size) / (size * .20))**2)
    phase = out / ring
    phase = phase + .60 * np.interp(phase / 5.3, np.arange(600) - 100., r.standard_normal(600)).astype(F)
    count = np.floor(phase)
    t = phase - count
    weight = r.uniform(.35, 1., 4096).astype(F)[count.astype(int) % 4096]
    late = fade(.25, .92, t) * (1. - fade(.95, 1., t)) * weight
    return np.clip(.10 + .72 * late + .18 * fibre, 0., 1.2), knot, ringed


def boards():
    """Varnished tongue and groove, 16 boards, from the dado down to the skirting.

    Seen from across the hall it is one dark wall. Soot, damp and wear cross it in
    patches as wide as a man, and the joints are no more than pencil lines.
    """
    s = Sheet(1.28, .86, 2048, 1376, 19310417, (True, False))
    r = s.rng
    rows, columns = s.shape
    count, wide, fine = 16, columns // 16, 3
    up = .956 - s.y
    board = np.floor(s.x / PITCH).astype(int)
    off = s.x - (board + .5) * PITCH

    # Stock. Each board comes from another tree and another part of it.
    rough = s.noise(.12, .030, 1.2, (1., 10.)) * .00075 + s.noise(.030, .006, 1., (1., 14.)) * .00013
    fibre = s.noise(.006, .0012, .3, (1., 70.))
    drift, sink = s.line(1.2, .30, count, 1.4), s.line(1.2, .35, count, 1.4)
    grain, knot, bark = (np.zeros(s.shape, dtype=F) for _ in range(3))
    side = ((np.arange(wide * fine, dtype=F) + .5) / (wide * fine) - .5) * PITCH
    for b in range(count):
        cut = np.s_[:, b * wide:(b + 1) * wide]
        made = figure(r, (drift[b], sink[b]), np.repeat(rough[cut], fine, 1), np.repeat(fibre[cut], fine, 1), side[None, :], s.y, .22)
        for field, part in zip((grain, knot, bark), made):
            field[cut] = part.reshape(rows, wide, fine).mean(2)
    pores = fade(2.1, 3.0, s.noise(.0016, .0011, 0., (1., 9.)))
    stock = np.exp(lerp(np.log(tint((.222, .128, .076))), np.log(tint((.164, .090, .051))), grain[..., None]))
    stock = cover(stock, tint((.062, .030, .016)), knot * .75)
    stock = cover(stock, tint((.018, .010, .006)), bark * .80)
    stock = cover(stock, tint((.040, .020, .011)), .40 * pores)
    warm = r.uniform(-1., 1., count).astype(F)[board]
    stock = stock * (1. + warm[..., None] * tint((.05, .0, -.06)))

    # Shape. A shallow V where the boards meet, and no two lie level.
    edge = PITCH * .5 - np.abs(off)
    mouth = .0018
    ragged = .00020 * s.noise(.05, .004, .8, (1., 7.))
    groove = np.clip(1. - (edge + ragged) / mouth, 0., 1.)
    gap = 1. - fade(.0003, .0009, edge)
    proud = r.uniform(-.00016, .00016, count).astype(F)[board]
    lean = np.array([.022, -.017, .006, -.030, .012, .027, -.009, -.022, .018, -.004, .031, -.026, .009, -.014, .024, -.019], dtype=F)
    tilt = .45 * lean[board] + (.007 * s.line(.90, .30, count, 1.3))[board, np.arange(rows)[:, None]]
    cup = (.00022 * (.35 + r.standard_normal(count))).astype(F)[board]
    height = proud + tilt * off + cup * (off / (.5 * PITCH))**2 + s.noise(.60, .20, 1.4, (1., 2.)) * .00022
    height = height + (knot - .8 * bark) * .00010

    # Wear. Coats, crates and hips have gone through the varnish in patches that
    # end in a comb of streaks. A joint only shifts them a little.
    own = np.array([.55, -.50, .20, .85, -.35, -.80, .35, -.10, .75, -.60, .05, .60, -.85, .30, -.20, -.45], dtype=F)[board]
    slow = s.line(1.1, .30, count, 1.3)[board, np.arange(rows)[:, None]]
    comb = s.noise(.080, .0024, 1.15, (1., 16.))
    patch = s.noise(.46, .035, 1.55, (1., 1.5))
    touch = .75 * np.exp(-((up - .55) / .22)**2) - .22 * fade(.76, .93, up) - .35 * (1. - fade(.12, .34, up))
    use = -.42 + .20 * own + .20 * slow + .80 * patch + touch + .40 * comb
    worn = fade(-1.55, 2.05, use)
    bare = fade(1.25, 2.35, use + .20 * comb + .10 * s.noise(.010, .002, .7, (1., 8.)))

    # Varnish. Brushed on upright, thick beside the joints and where nobody
    # could reach to rub it, and black with sixty years of coal smoke there.
    brush = s.noise(.012, .0018, .5, (1., 80.))
    pool = np.exp(-np.maximum(edge - mouth, 0.) / .0050)
    body = 1.10 - .66 * worn + .16 * s.noise(.30, .06, 1.2, (1., 2.2)) + .075 * brush + .10 * pool + .08 * fade(.72, .95, up)
    sag = np.zeros(s.shape, dtype=F)
    for _ in range(26):
        x, y, run = r.random() * 1.28, r.uniform(0., .7), r.uniform(.015, .09)
        t = np.linspace(0., 1., 7)
        path = np.stack([x + .0012 * np.cumsum(r.standard_normal(7)) * .5, y + t * run], 1)
        s.mark(sag, path, r.uniform(.0016, .0034), r.uniform(.4, 1.), .8)
        s.mark(sag, path[-2:], r.uniform(.0030, .0046), 1., .8, False)
    body = np.maximum(body + .30 * sag * (1. - worn), .16)
    seen = stock * np.exp(-body[..., None] * tint((.85, 1.10, 1.32)))
    # Rubbed thin it lets the red heart of the wood through.
    glow = fade(.42, .86, worn + .10 * comb)
    seen *= 1. + glow[..., None] * (tint((1.19, 1.00, .77)) - 1.)
    smoke = np.clip(.24 * (1. - worn) + .10 * s.noise(.20, .004, 1.2, (1., 3.)), 0., .8)
    seen = cover(seen, tint((.0240, .0155, .0100)), smoke)
    # Hands and damp went over the wall as a whole and did not stop at a joint.
    cloud = s.noise(.42, .035, 1.5, (1., 1.7))
    seen *= np.exp(-.46 * fade(-.4, 1.9, cloud) + .16 * fade(.4, 2., -cloud))[..., None]
    # Dust stuck in the last coat, and pinholes where bubbles broke.
    mote = s.noise(.0042, .0012, .2)
    seen *= (1. + .35 * fade(2.2, 3.4, mote) - .35 * fade(2.2, 3.4, -mote))[..., None]
    # Bare wood goes grey and takes dirt into its soft rings.
    dry = stock * tint((.80, .66, .50)) * (1. - .22 * fade(.0, 1.6, s.noise(.02, .003, .7, (1., 10.))))[..., None]
    seen = cover(seen, dry, .85 * bare)

    # Crazing. Under the dado the oldest varnish has shrunk into little plates.
    plate, seam = s.cells(.0036, (.8, 1.5), .0006)
    craze = (1. - fade(.0, .00042, seam)) * fade(.2, 1.2, .7 * s.noise(.16, .030) + .8 * fade(.62, .92, up)) * (1. - worn)
    seen *= (1. - .16 * craze)[..., None]
    height -= craze * .000014

    # Water has stood above the skirting. It climbs the open rings first, so
    # its edge is a comb, and every board drank its own share.
    drink = r.uniform(-.040, .055, count).astype(F)[board]
    ragged_tide = .0042 * s.noise(.020, .0024, .8, (1., 40.)) + .0085 * s.noise(.12, .02, 1.2, (1., 3.)) + .003 * (grain - .4)
    tide = up - (.215 + drink + ragged_tide)
    soak = 1. - fade(-.050, .020, tide)
    line = np.exp(-(np.maximum(tide, 0.) / .0030)**2) * np.exp(np.minimum(tide, 0.) / .012) * fade(-1., .8, s.noise(.10, .02))
    seen *= (1. - .42 * soak - .16 * line)[..., None]
    mould = soak * fade(1.1, 2.4, s.noise(.020, .0016, 1.0, (1., 3.)) + 1.0 * (1. - fade(.120, .19, up)))
    seen = cover(seen, tint((.0062, .0054, .0044)), .50 * mould)
    bloom = soak * fade(1.0, 2.2, s.noise(.06, .004, 1., (1., 5.)))
    seen = cover(seen, tint((.060, .050, .038)), .16 * bloom)
    height += s.soften(soak, .007) * .00022

    # Shoes: black rubber dragged sideways, dents, and the odd clean gouge.
    low = np.clip(1.15 * (1. - fade(.13, .36, up)), 0., 1.) + .10 * np.exp(-((up - .48) / .17)**2)
    low = np.broadcast_to(low, s.shape)
    rubber = s.scratches(70, (.018, .13), (.0014, .0052), 0., .30, low, .10, .5)
    rubber *= fade(-.5, .9, s.noise(.010, .0018, .6, (6., 1.)))
    seen = cover(seen, tint((.0095, .0082, .0072)), .80 * rubber)
    nick = s.scratches(90, (.006, .05), (.0006, .0012), .35, 1.1, .35 * low + .10, .05)
    gouge = s.scratches(16, (.008, .055), (.0010, .0022), .2, .9, .5 * low + .05, .05)
    cutin = np.maximum(nick * .7, gouge)
    seen = cover(seen, stock * tint((.90, .86, .82)), .75 * fade(.25, .8, cutin))
    height -= gouge * .00026 + nick * .00007
    for _ in range(26):
        x, y, size = r.random() * 1.28, .956 - r.uniform(.13, .55), r.uniform(.003, .010)
        dent = np.exp(-((((s.x - x + .64) % 1.28 - .64) / size)**2 + ((s.y - y) / (size * r.uniform(.7, 1.8)))**2))
        height -= dent * r.uniform(.00012, .00045)

    # Two rows of filled nails. The filling of some has fallen out.
    for b in range(count):
        for level in (.215, .865):
            if r.random() < .30: continue
            x, y = (b + .5) * PITCH + r.uniform(-.012, .012), .956 - level + r.uniform(-.006, .006)
            far = np.hypot(s.x - x, s.y - y) + 1.5 * ragged
            seen = cover(seen, tint((.012, .009, .007)), .8 * (1. - fade(.0011, .0019, far)))
            height -= .00022 * np.exp(-(far / .0019)**2)

    # The joints are black. Beside them the brush left a dark line that never
    # gets wiped, and here and there an edge is rubbed down to pale wood.
    height -= groove * mouth * .90 + gap * .0008
    shore = np.exp(-(np.maximum(edge - .5 * mouth, 0.) / .0024)**1.4) * np.clip(.30 + .42 * s.noise(.16, .012, 1.2, (1., 4.)), 0., 1.2)
    seen *= np.exp(-.72 * shore)[..., None]
    dirt = fade(.25, .95, groove)
    seen *= (1. - .58 * dirt)[..., None] * (1. - .85 * gap)[..., None]
    flank = np.where(off > 0., s.line(.70, .035, count, 1.2)[board, np.arange(rows)[:, None]], s.line(.70, .035, count, 1.2)[(board + 5) % count, np.arange(rows)[:, None]])
    rubbed = fade(1.15, 1.75, flank + .35 * own + .25 * s.noise(.012, .002, .7, (1., 5.)) + .25 * touch)
    arris = np.exp(-((edge - mouth * 1.02) / .0009)**2) * rubbed
    seen = cover(seen, stock * tint((.80, .77, .74)), .75 * np.clip(arris, 0., 1.))
    lint = fade(.35, .75, groove) * (1. - gap) * fade(.9, 1.9, s.noise(.14, .004, 1., (1., 4.)) + .5 * (1. - fade(.1, .5, up)))
    seen = cover(seen, tint((.050, .043, .034)), .40 * lint)

    # What is left of the varnish shines. Where it has gone the wood is dull.
    gloss = .760 + .025 * s.noise(.40, .08, 1.2, (1., 2.)) + .014 * comb + r.uniform(-.018, .018, count).astype(F)[board] - .085 * fade(.70, .93, up)
    gloss = lerp(gloss, .80, .8 * worn)
    gloss = lerp(gloss, .87, bare)
    gloss += .05 * craze + .12 * bloom + .08 * mould + .10 * soak + .20 * dirt + .08 * np.clip(shore, 0., 1.)
    gloss = lerp(gloss, .52, .6 * rubber)
    height += (sag * .00020 * (1. - worn) + brush * .0000030) * (1. - bare) + pores * -.000012
    height += (grain - .4) * (.000008 + .00003 * bare)
    cavity = s.open(height, .0011, .0035) * (1. - .55 * dirt) * (1. - .75 * gap) * (1. - .10 * craze)
    s.save('boards', seen, np.clip(gloss, .2, .95), height, cavity, .0042)


# --- Paint -----------------------------------------------------------------

def runs(s, count, top, length, width, where=None):
    """Water that ran down a wall: the washed track, and the tide line it left."""
    r = s.rng
    rows, columns = s.shape
    track, rim = np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F)
    for _ in range(count):
        for _ in range(24):
            x = r.random() * s.size[0]
            if where is None or r.random() < where[int(x / s.dx) % columns]:
                break
        start = r.uniform(*top)
        size = length[0] * (length[1] / length[0])**r.random()
        half = .5 * width[0] * (width[1] / width[0])**r.random()
        j = np.arange(max(0, int(start / s.dy)), min(rows, int((start + size) / s.dy)))
        if len(j) < 4: continue
        t = (j - j[0]) / len(j)
        walk = np.cumsum(ndimage.gaussian_filter1d(r.standard_normal(len(j)), .012 / s.dy)) * .55 * s.dy
        flow = 1. + .35 * ndimage.gaussian_filter1d(r.standard_normal(len(j)), .03 / s.dy) * np.sqrt(.03 / s.dy)
        w = half * np.clip(flow, .35, 2.2) * (1. - .55 * t) * fade(0., .02, t)
        lay(s, track, rim, j, x + walk, w, r.uniform(.35, 1.) * (1. - fade(.45, 1., t)))
    return track, rim


def lay(s, track, rim, j, cx, w, weight):
    """Fill one run, given its middle and half width on each row, and mark its two edges."""
    i = np.arange(int((cx.min() - 3. * w.max()) / s.dx) - 3, int((cx.max() + 3. * w.max()) / s.dx) + 4)
    far = np.abs((i[None, :] + .5) * s.dx - cx[:, None])
    soft = max(.0009, 1.1 * s.dx)
    weight = np.broadcast_to(weight, j.shape)[:, None]
    spot = np.ix_(j, i % s.shape[1])
    inside = weight * (1. - fade(-soft, soft, far - w[:, None]))
    edge = weight * np.exp(-((far - w[:, None]) / (.9 * soft))**2)
    track[spot] = np.maximum(track[spot], inside.astype(F))
    rim[spot] = np.maximum(rim[spot], edge.astype(F))


def weep(s, sources):
    """Years of dirty water from a few places. Every drop takes nearly the same
    way down, dries up a little further on, and leaves its dirt at both sides.

    A source is x, y, spread, drops, usual length and half width, in metres.
    """
    r = s.rng
    rows, columns = s.shape
    clean, dirt = np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F)
    for x0, y0, spread, drops, reach, half in sources:
        bend = .0030 * s.line(.90, .16, 1, 1.3)[0]
        own = .0007 * s.line(.30, .05, 24, 1.2)
        for k in range(drops):
            start = max(0., y0 + abs(.012 * r.standard_normal()))
            j = np.arange(int(start / s.dy), min(rows, int((start + .03 + reach * r.exponential()) / s.dy) + 6))
            if len(j) < 6: continue
            t = (j - j[0]) / len(j)
            w = half * np.exp(.50 * r.standard_normal()) * (1. - .45 * t * t)
            cx = x0 + spread * r.standard_normal() + bend[j] - bend[j[0]] + own[k % 24][j] + .004 * r.standard_normal() * t
            i = np.arange(int((cx.min() - 3. * w.max()) / s.dx) - 2, int((cx.max() + 3. * w.max()) / s.dx) + 3)
            far = np.abs((i[None, :] + .5) * s.dx - cx[:, None])
            soft = np.maximum(.35 * w, s.dx)[:, None]
            weight = (r.uniform(.10, 1.)**1.7 * (1. - fade(.35, 1., t)))[:, None]
            spot = np.ix_(j, i % columns)
            clean[spot] += (weight * (1. - fade(-soft, soft, far - w[:, None]))).astype(F)
            dirt[spot] += (weight * np.exp(-((far - w[:, None]) / soft)**2)).astype(F)
    return 1. - np.exp(-.55 * clean), 1. - np.exp(-.42 * dirt)


def trickle(s, paths):
    """Water that is on its way down now: x, y, length and half width in metres."""
    r = s.rng
    rows, _ = s.shape
    track, rim = np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F)
    for x, y, size, half in paths:
        j = np.arange(int(y / s.dy), min(rows, int((y + size) / s.dy)))
        t = (j - j[0]) / len(j)
        cx = x + (.0045 * s.line(.7, .10, 1, 1.4)[0] + .0008 * s.line(.12, .02, 1, 1.)[0])[j]
        w = half * (.72 + .30 * s.line(.25, .012, 1, 1.)[0][j].clip(-1.6, 1.8)) * fade(0., .06, t)
        tail = (j[-1] - j) * s.dy
        # It hangs on the wall by a round drop.
        w = w * (1. + .55 * np.exp(-((tail / half - 1.5) / 1.4)**2)) * np.sqrt(np.clip(1. - (1. - tail / (1.5 * half)).clip(0., 1.)**2, 0., 1.))
        lay(s, track, rim, j, cx, np.maximum(w, 0.), 1.)
    return track


def domes(s, places, tall=1.):
    """Round caps standing on the wall, water or blistered paint: x, y, radius
    and rise in metres. Returns their height and how much of each point they cover."""
    rows, columns = s.shape
    height, cover_of = np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F)
    for x, y, radius, rise in places:
        i = np.arange(int((x - radius) / s.dx) - 1, int((x + radius) / s.dx) + 2)
        j = np.arange(int((y - radius * tall) / s.dy) - 1, int((y + radius * tall) / s.dy) + 2)
        j = j[(j >= 0) & (j < rows)]
        if not len(j): continue
        # It hangs a little: rounder and fuller below than above.
        v = ((j + .5) * s.dy - y) / (radius * tall)
        w = 1. - .22 * np.clip(-v, 0., 1.)
        q = np.hypot((((i + .5) * s.dx - x) / radius)[None, :] / w[:, None], v[:, None])
        spot = np.ix_(j, i % columns)
        height[spot] = np.maximum(height[spot], (rise * np.sqrt(np.clip(1. - q * q, 0., 1.))).astype(F))
        cover_of[spot] = np.maximum(cover_of[spot], (1. - fade(1. - .7 * s.dx / radius, 1. + .7 * s.dx / radius, q)).astype(F))
    return height, cover_of


def fill(s, canvas, points, strength=1., zoom=4):
    """Paint the inside of an outline given in metres, with smooth edges."""
    points = np.asarray(points, dtype='f8') / (s.dx, s.dy)
    low, high = np.floor(points.min(0)).astype(int) - 1, np.ceil(points.max(0)).astype(int) + 2
    size = high - low
    ink = Image.new('L', tuple(int(v) for v in size * zoom))
    ImageDraw.Draw(ink).polygon([tuple(p) for p in (points - low) * zoom], fill=255)
    mask = np.asarray(ink.resize(tuple(int(v) for v in size), Image.BOX), dtype=F) / 255. * strength
    j, i = np.arange(low[1], high[1]), np.arange(low[0], high[0])
    down, along = (np.ones(len(q), dtype=bool) if w else (q >= 0) & (q < n) for q, n, w in zip((j, i), s.shape, s.wrap[::-1]))
    if not down.any() or not along.any(): return
    spot = np.ix_(j[down] % s.shape[0], i[along] % s.shape[1])
    canvas[spot] = np.maximum(canvas[spot], mask[np.ix_(down, along)])


def shard(s, canvas, x, y, wide, tall, strength=1.):
    """One flake that has come off. It broke along straight lines, not quite clean."""
    r = s.rng
    n = int(r.integers(5, 9))
    a = (np.arange(n) + r.uniform(-.38, .38, n)) / n * 2. * np.pi + r.random() * 6.3
    reach = r.uniform(.55, 1., n)
    p = np.stack([x + .5 * wide * reach * np.cos(a), y + .5 * tall * reach * np.sin(a)], 1)
    for part in (.085, .06, .05):
        q = np.roll(p, -1, 0)
        d = q - p
        mid = p + d * r.uniform(.35, .65, len(p))[:, None] + d[:, ::-1] * (1., -1.) * (part * r.standard_normal(len(p)))[:, None]
        p = np.stack([p, mid], 1).reshape(-1, 2)
    fill(s, canvas, p, strength)


def crack(s, canvas, start, heading, length, width, wander, fork=0.):
    """One crack. It keeps its heading, jogs, and sometimes forks."""
    r = s.rng
    step = max(.0022, length / 90.)
    count = max(4, int(length / step))
    sway = np.zeros(count)
    for i in range(1, count):
        sway[i] = .86 * sway[i - 1] + wander * r.standard_normal()
    lean = heading + sway + 1.4 * wander * np.sign(r.standard_normal(count))
    path = np.cumsum(np.stack([np.cos(lean), np.sin(lean)], 1) * step, 0) + start
    s.mark(canvas, path, width, r.uniform(.55, 1.), .25)
    for _ in range(r.poisson(fork)):
        i = r.integers(count // 6, count)
        crack(s, canvas, path[i], lean[i] + r.choice([-1., 1.]) * r.uniform(.6, 1.3), length * r.uniform(.12, .38), width * .75, wander, fork * .35)


def around(s, x, y, pull=1.):
    """Distance in metres from one point on a sheet that repeats sideways."""
    w = s.size[0]
    return np.hypot((s.x - x + 1.5 * w) % w - .5 * w, (s.y - y) / pull)


def band_of(up):
    """How often a shoulder or a palm reaches this height."""
    return np.exp(-((up - 1.34) / .17)**2) + .55 * np.exp(-((up - 1.08) / .09)**2)


def paint():
    """Olive oil paint over cream over grey on plaster, from the ceiling to the dado.

    The strips beside the front door show X .55 to .89 and .99 to 1.33. The wall
    left of the lantern lies round X .0, the wall that the glass skims from 1.4 on and
    round again to .45.
    """
    s = Sheet(1.875, 1.875, 2048, 2048, 19620308, (True, False))
    r = s.rng
    up = 2.85 - s.y
    ones = np.ones(s.shape, dtype=F)

    # Hand floated plaster rolls over half a metre and is smooth to the palm.
    height = s.noise(.80, .22, 1.6) * .00052 + s.noise(.20, .08, 1.2) * .000035
    # Rolled on in passes a hand wide. The nap leaves a fine peel, and where one
    # pass laps the last there are two coats.
    peel = s.noise(.0042, .0021, .3, (1., 1.25))
    peel = np.tanh(.8 * peel + .25)
    height += peel * (.0000115 + .0000035 * s.noise(.30, .08, 1.))
    width = 1.875 / 8.
    wobble = .010 * s.line(1.2, .25, 1, 1.3)[0][:, None]
    across = (s.x + wobble) / width
    turn = np.floor(across).astype(int) % 8
    seam = np.abs(across - np.round(across)) * width
    lap = np.exp(-(seam / .0075)**2) * fade(-1.2, .8, s.noise(.40, .05, 1., (1., 3.)))
    height += lap * .000014

    olive = tint((.0715, .0755, .0545))
    tone = 1. + .060 * s.noise(.90, .20, 1.3, (1., 1.3)) + .026 * s.noise(.055, .010, 1., (1., 1.6)) + r.uniform(-.022, .022, 8).astype(F)[turn] - .018 * lap
    seen = olive * tone[..., None] * (1. + .016 * s.noise(.9, .25, 1.2)[..., None] * tint((1., .1, -1.2)))
    # An eggshell shine that has gone in some places and was polished in others.
    gloss = .535 + .034 * s.noise(.95, .30, 1.4, (1., 2.)) + .007 * s.noise(.10, .02, 1., (1., 4.)) + r.uniform(-.026, .026, 8).astype(F)[turn] - .030 * lap

    # Whoever washed the walls down began at the top and never finished.
    wash = s.noise(.022, .0036, 1.1, (1., 42.)) * fade(-1.2, 1.0, s.noise(.42, .10, 1.2, (1., 2.4)))
    seen *= (1. + .050 * wash)[..., None]
    gloss -= .014 * wash

    # Later hands have cut patches in with a roller and another tin.
    for x, y, w, h, shift, dull in ((.12, 1.30, .17, .21, .90, .05), (1.52, .62, .24, .15, 1.09, -.05), (.95, 1.62, .13, .16, .93, .04)):
        lip = .004 * s.noise(.12, .030, 1.)
        inside = fade(-.010, .010, w - around(s, x, 0., 1e6) + lip) * fade(-.030, .030, h - np.abs(s.y - y) + 3. * lip)
        seen = lerp(seen, seen * tint(shift * np.array((1.01, 1., .96))), inside[..., None])
        gloss += inside * dull
        height += .00016 * inside * (1. - inside) + .00002 * inside

    # Runs in the paint itself: a loaded brush along the ceiling and under the hooks.
    sag = np.zeros(s.shape, dtype=F)
    for _ in range(15):
        x, y, run = r.random() * 1.875, r.choice([r.uniform(0., .12), r.uniform(.5, 1.5)]), r.uniform(.03, .22)
        t = np.linspace(0., 1., 9)
        path = np.stack([x + .0007 * np.cumsum(r.standard_normal(9)), y + t * run], 1)
        wide = r.uniform(.0028, .0052)
        s.mark(sag, path, wide, r.uniform(.40, .80), .7)
        s.mark(sag, path[-2:] + [0., .002], wide * 1.45, 1., .7, False)
    sag = s.soften(sag, .0009)
    height += sag * .00026

    # Filled holes, sanded flat, and a few nails that were only painted over.
    for x, y, size in ((.70, .42, .018), (1.17, 1.06, .024), (.31, 1.52, .013), (1.66, .95, .020), (1.40, 1.48, .012)):
        far = around(s, x, y, r.uniform(1., 1.6)) + .14 * size * s.noise(.03, .006)
        inside = 1. - fade(size * .80, size, far)
        height = lerp(height, s.soften(height, .004) - .00012 * inside * np.cos(np.minimum(far / size, 1.) * 2.), inside)
        seen = cover(seen, seen * tint((1.18, 1.15, 1.12)), .55 * inside)
        gloss = lerp(gloss, .63, inside)
    nails = np.zeros(s.shape, dtype=F)
    for x, y in ((.62, .88), (.83, .885), (1.08, .52), (1.29, 1.24), (.22, .70), (1.55, 1.36), (1.78, .40)):
        far = around(s, x, y)
        height += .00032 * np.exp(-(far / .0028)**4)
        nails = np.maximum(nails, np.exp(-(far / .0022)**2))
        rust = np.zeros(s.shape, dtype=F)
        t = np.linspace(0., 1., 9)
        s.mark(rust, np.stack([x + .0006 * np.cumsum(r.standard_normal(9)), y + t * r.uniform(.05, .24)], 1), .0040, r.uniform(.4, .9), .9)
        seen = cover(seen, tint((.060, .031, .013)), .42 * s.soften(rust, .0012) + .6 * np.exp(-(far / .0021)**2))

    # The house has settled. Long hairlines come through from the plaster, and
    # short ones hang under the ceiling and stand on the dado.
    hair = np.zeros(s.shape, dtype=F)
    for x, y, a, size in ((.56, .0, 1.42, 1.15), (1.31, .0, 1.72, .80), (1.02, .74, .30, .52), (.06, 1.88, -1.25, .70), (1.74, 1.05, 2.70, .60)):
        crack(s, hair, (x, y), a, size, .0008, .085, 3.)
    split = np.zeros(s.shape, dtype=F)
    for x, y, wide, count in ((.80, .10, .05, 9), (1.10, .16, .06, 11), (.40, .30, .05, 7), (.75, 1.62, .045, 9), (1.22, 1.58, .05, 8), (1.60, .22, .05, 8), (.03, 1.40, .04, 6), (.31, 1.02, .05, 8), (1.45, 1.70, .06, 7)):
        for _ in range(count):
            at = (x + wide * r.standard_normal(), y + 2.2 * wide * r.standard_normal())
            size = .010 * 14.**r.random()
            crack(s, split, at, 1.5708 + .09 * r.standard_normal(), size, r.uniform(.0004, .0007) + .004 * size, .10, .15)
    # Under the ceiling and on the dado five coats lie on one another, and in
    # places the film has parted into plates that curl at their edges.
    shrunk = .8 * s.noise(.26, .030, 1.6, (2.2, 1.)) + 1.5 * fade(2.70, 2.86, up) + 1.5 * (1. - fade(.965, 1.09, up)) - 1.75
    tired = fade(-.10, .45, shrunk)
    _, joint = s.cells(.0125, (.85, 1.35), .0011)
    plates = (1. - fade(.0001, .0009, joint)) * tired
    height += (s.soften(np.maximum(split, hair), .0024) * .00011 - np.maximum(np.maximum(split, hair), .7 * plates) * .00016
               + tired * np.exp(-joint / .0022) * .000045)
    split = np.maximum(split, .80 * hair)

    # Chips. Paint lets go beside the splits, round nails and along the dado. It
    # breaks along its own fine cracks, so a loss is bounded by whole plates, and
    # every older coat holds on a little further in than the one above it.
    place, below, bottom = (np.full(s.shape, -9., dtype=F) for _ in range(3))
    for x, y, wide, tall, deep in ((.79, 1.56, .050, .075, .9), (.60, 1.22, .015, .052, .3), (1.21, .86, .017, .080, .7), (1.05, 1.40, .030, .040, .5), (.33, .55, .012, .034, .2), (.64, .885, .014, .018, .2),
                                   (.16, 1.73, .070, .050, .9), (1.47, 1.80, .085, .055, .9), (1.72, .90, .016, .046, .4), (.48, 1.33, .013, .022, .2), (.93, .30, .014, .038, .3), (1.62, 1.28, .024, .032, .5),
                                   (1.30, 1.795, .045, .030, .6), (.57, 1.82, .055, .034, .6), (1.13, 1.83, .036, .024, .5), (.86, .035, .050, .034, .7), (1.24, .03, .040, .045, .6), (1.76, .05, .06, .03, .6)):
        for field, size, off in ((place, .56, 0.), (below, .40 * deep, .17), (bottom, .24 * deep, .24)):
            u, v = off * r.standard_normal(2)
            away = np.hypot(around(s, x + u * wide, 0., 1e6) / (size * wide), (s.y - y - v * tall) / (size * tall))
            np.maximum(field, 1. - away, out=field)
    broad, _ = s.cells(.0088, (.8, 1.35), .0007)
    small, _ = s.cells(.0048, (.9, 1.2), .0005)
    torn = lambda plate, field, much, size: s.per_plate(plate, field + much * s.noise(size, .006, 1.2, (1., 1.5))) > 0.
    lost = torn(broad, place, .24, .034) | torn(small, place - .05, .20, .020)
    under = torn(small, below, .22, .022) & (s.reach(~lost) > .0012)
    core = torn(small, bottom, .20, .018) & (s.reach(~under) > .0010)
    cream, grey, chalk = (s.soften(mask.astype(F), .00042) for mask in (lost, under, core))
    for _ in range(9):
        x0, y0, wide = r.random() * 1.875, .45 + 1.4 * r.random()**.6, r.uniform(.008, .040)
        for _ in range(r.integers(2, 9)):
            size = .0012 * 3.4**r.random()
            shard(s, cream, x0 + wide * r.standard_normal(), y0 + 1.6 * wide * r.standard_normal(), size, size * r.uniform(.8, 2.2))
    # Sixty years of soot have settled into the holes as well.
    dirty = lerp(.62, 1., fade(-1.5, 1.3, s.noise(.026, .0030, 1.3, (1., 2.0))))[..., None]
    seen = cover(seen, tint((.176, .150, .104)) * dirty, cream)
    seen = cover(seen, tint((.112, .108, .092)) * dirty, grey)
    seen = cover(seen, tint((.250, .228, .184)) * lerp(1., dirty, .7), chalk)
    height += (grey * s.noise(.004, .0018, .5) * .000016 + chalk * s.noise(.0035, .0018, .3) * .000050)
    outside, within = s.reach(cream > .5), s.reach(cream < .5)
    # The paint round a loss has let go of the wall as well and stands off it.
    height += np.exp(-np.maximum(outside - .0004, 0.) / .0026) * (1. - cream) * fade(-.7, .9, s.noise(.03, .006)) * .00030
    height -= cream * .00017 + grey * .00012 + chalk * .00030
    lip = np.exp(-(outside / .0010)**2) * (1. - cream) + .7 * np.exp(-(within / .0010)**2) * cream
    gloss = lerp(gloss, .66, cream)
    gloss = lerp(gloss, .86, chalk)

    # Knocks and scratches from things carried through.
    score = s.scratches(34, (.03, .34), (.0006, .0013), .05, .50, .10 + .90 * np.exp(-((up - 1.18) / .17)**2) * ones, .05)
    score *= fade(-1.1, .2, s.noise(.03, .003, .8))
    seen = cover(seen, tint((.185, .168, .125)), .50 * score)
    height -= score * .00008
    gloss += .14 * score

    # Water from above: out of the ceiling at a few places, off the lantern's
    # pipe, and from nails and chips. It washes the soot down with it.
    soot = .26 * fade(2.42, 2.85, up) + .15 * (1. - fade(.975, 1.075, up)) + .05 * fade(-.3, 2., s.noise(.6, .10))
    seen *= (1. - soot)[..., None]
    rinsed, tide = weep(s, [(.325, .0, .018, 34, .60, .0034), (.36, .0, .040, 30, .30, .0030), (.61, .0, .009, 18, .80, .0050), (.75, .0, .045, 40, .40, .0030), (.865, .0, .014, 22, .70, .0058), (1.03, .0, .010, 13, .50, .0040),
                            (1.27, .0, .022, 26, .60, .0032), (1.50, .0, .060, 26, .30, .0028), (1.80, .0, .034, 24, .50, .0038), (.45, .60, .008, 10, .35, .0024), (1.21, .90, .006, 13, .30, .0024),
                            (.58, .0, .030, 22, 1.1, .0021), (.70, .0, .050, 26, 1.0, .0024), (.82, .0, .030, 20, 1.2, .0021), (1.05, .0, .050, 26, 1.1, .0023), (1.18, .0, .050, 26, 1.1, .0021), (1.29, .0, .030, 18, 1.0, .0024),
                            (.79, 1.59, .014, 14, .12, .0022), (.62, .88, .002, 6, .30, .0020), (1.08, .52, .002, 6, .34, .0020), (1.55, 1.36, .002, 6, .20, .0020), (.10, .0, .05, 14, .25, .0030)])
    damp = s.soften(rinsed, .011)
    seen *= (1. + .60 * soot * rinsed)[..., None]
    seen *= np.exp(-.13 * damp - .06 * rinsed - .60 * tide)[..., None]
    seen = cover(seen, tint((.040, .032, .021)), .36 * tide)
    gloss += .05 * tide - .10 * damp * fade(-1.1, .8, s.noise(.50, .12, 1., (1., 2.)))

    # Tar and nicotine sweat out of the wall and set in short dark drips.
    tar = np.zeros(s.shape, dtype=F)
    crowd = [(r.random() * 1.875, r.uniform(.02, 1.7), r.uniform(.02, .10)) for _ in range(20)]
    crowd += [(.04, 1.30, .09), (.20, 1.48, .08), (1.84, 1.12, .07), (.62, .80, .06), (.76, 1.20, .07), (1.08, .75, .06), (1.22, 1.15, .07), (.70, 1.55, .06), (1.18, 1.60, .06)] * 2
    for _ in range(520):
        x0, y0, wide = crowd[r.integers(len(crowd))]
        x, y = x0 + wide * r.standard_normal(), abs(y0 + 1.6 * wide * r.standard_normal())
        t = np.linspace(0., 1., 4)
        s.mark(tar, np.stack([x + .0004 * np.cumsum(r.standard_normal(4)), y + t * .005 * 11.**r.random()], 1), .0010 * 3.8**r.random(), r.uniform(.25, .95), .5)
    seen = cover(seen, tint((.027, .020, .012)), .80 * tar)
    height += tar * .00005
    gloss = lerp(gloss, .36, .5 * tar)

    # Left of the lantern, and beside the door where the glass skims the wall,
    # the paint sweats. Dew stands on it until a drop grows heavy, lets go and
    # wipes its way down, so what the wall mirrors comes back in upright pieces.
    wall = lambda x, wide, y, tall: np.exp(-(around(s, x, 0., 1e6) / wide)**4 - ((s.y - y) / tall)**4)
    lamp = wall(.03, .27, 1.27, .42)
    paths = [(.055, .30, .70, .0024), (.140, .15, .95, .0028), (.196, .50, .42, .0020), (.262, .18, 1.10, .0030), (.322, .10, 1.32, .0034), (.371, .30, .95, .0027), (.415, .20, .60, .0021),
             (.455, .45, .80, .0026), (1.420, .12, .90, .0026), (1.505, .05, .52, .0022), (1.570, .30, 1.05, .0030), (1.640, .62, .35, .0020), (1.705, .0, 1.20, .0032), (1.780, .0, .95, .0028), (1.835, .40, .50, .0022)]
    for k in range(38):
        paths.append(((.03 + .24 * (2. * (k + r.random()) / 38. - 1.)) % 1.875, r.uniform(.78, 1.34), .05 * 11.**r.random(), .0013 * 2.3**r.random()))
    for k in range(26):
        paths.append((1.62 + .27 * (2. * (k + r.random()) / 26. - 1.), r.uniform(.30, 1.25), .05 * 11.**r.random(), .0013 * 2.2**r.random()))
    sweat = trickle(s, paths)
    wiped = fade(.02, .5, s.soften(sweat, .0022))
    sweat = s.soften(sweat, .0006)
    wet = np.clip(np.maximum(wall(.05, .44, 1.14, .55), .8 * wall(1.62, .28, 1.00, .70)) * fade(-1.15, .55, s.noise(.34, .035, 1.1, (1., 5.))), 0., 1.)
    gloss = lerp(gloss, .335, .80 * wet)
    # There a film of water also comes down the wall in a few broad tongues, and
    # by the lantern in many narrow ones over paint that old damp has cockled.
    skim = wall(1.66, .36, .90, .95)
    tongue = skim * fade(.55, 1.75, s.noise(.13, .012, 1.25, (1., 10.)) + .55 * s.noise(.50, .14, 1.3, (1., 1.8)))
    film = lamp * fade(.10, 1.05, s.noise(.050, .009, 1.2, (1., 11.)) + .5 * s.noise(.26, .08, 1.2, (1., 2.2)))
    height += s.soften(tongue, .003) * .00030 + s.soften(film, .002) * .00008
    height += lamp * (.35 + .65 * film) * s.noise(.026, .0085, .9, (1., 2.6)) * .000085
    gloss = lerp(gloss, .22, .92 * np.maximum(tongue, film))
    seen *= (1. - .10 * wet - .10 * film)[..., None]
    raised, dew = [], []
    while len(raised) < 22:
        x0, y0 = r.random() * 1.875, r.random() * 1.875
        if r.random() > wet[int(y0 / s.dy), int(x0 / s.dx)]: continue
        for _ in range(r.integers(1, 5)):
            size = .0035 * 3.0**r.random()
            raised.append((x0 + .030 * r.standard_normal(), y0 + .034 * r.standard_normal(), size, size * r.uniform(.025, .050)))
    while len(dew) < 5200:
        x, y = r.random() * 1.875, r.random() * 1.875
        j, i = int(y / s.dy), int(x / s.dx)
        if r.random() > .010 + .97 * wet[j, i] * (1. - .96 * wiped[j, i]): continue
        size = .00085 * 2.7**(r.random()**2.2)
        dew.append((x, y, size, size * .32))
    lifted, _ = domes(s, raised, 1.15)
    beads, bead = domes(s, dew, 1.12)
    height += s.soften(lifted, .0012) + sweat * .00016 + beads
    gloss = lerp(gloss, .13, np.clip(fade(.25, .75, sweat) + bead, 0., 1.))
    seen *= (1. - .22 * np.clip(np.maximum(sweat, bead), 0., 1.))[..., None]

    # Shoulders and palms. The band is darker, smoother and smeared sideways.
    grease = np.clip(band_of(up) * (.55 + .45 * s.noise(.40, .05, 1.2, (2.4, 1.))), 0., 1.2)
    seen *= (1. - .19 * grease)[..., None] * (1. - grease[..., None] * tint((.0, .025, .07)))
    gloss -= .085 * grease

    # What is left in every crack, lip and pore.
    ink = np.clip(.90 * split * fade(-1.9, .1, s.noise(.018, .003)) + .34 * plates + .60 * lip * (.45 + .55 * fade(-1., 1., s.noise(.02, .004))), 0., .92)
    seen = cover(seen, tint((.015, .013, .009)), ink)
    speck = fade(3.3, 3.9, s.noise(.004, .0016, 0.)) + .7 * fade(3.4, 4.0, s.noise(.008, .003, 0.))
    seen = cover(seen, tint((.016, .013, .009)), .7 * np.clip(speck, 0., 1.))
    height += .00006 * np.clip(speck, 0., 1.)
    gloss += .10 * split + .10 * lip
    cavity = s.open(height, .0016, .005) * (1. - .45 * split) * (1. - .30 * lip)
    s.save('paint', seen, gloss, height, cavity, .0016)


# --- Front door ------------------------------------------------------------

def at(s, x, y, pull=1.):
    """Distance in metres from one point on a sheet that does not repeat."""
    return np.hypot(s.x - x, (s.y - y) / pull)


def smear(s, count, where, length, width, lean, spread, bow=.25, soft=.8):
    """Broad rub marks: rubber, cloth, the side of a crate."""
    mark = s.scratches(count, length, width, lean, spread, where, bow, soft)
    return mark * fade(-1.2, .9, s.noise(.012, .0014, .7, (4., 1.)))


def door():
    """The leaf: dark enamel on sheet steel, one sheet for one door.

    X and Y are metres from its top left corner, seen from the hall. Glass is
    at y .15 to .93, bolt at .97, knob at (.124, 1.151), kick plate from 1.894.
    """
    s = Sheet(1.01, 2.145, 2048, 2048, 19580211, (False, False))
    r = s.rng
    ones = np.ones(s.shape, dtype=F)
    below = fade(.945, .955, s.y)
    knob = at(s, .124, 1.151)
    bolt = np.hypot(np.maximum(np.abs(s.x - .155) - .13, 0.), np.maximum(np.abs(s.y - .968) - .035, 0.))
    side = np.minimum(s.x, 1.01 - s.x)

    # Sheet steel is never flat. Sixty years of trolleys have seen to the rest.
    height = s.noise(.55, .16, 1.5) * .00050 + s.noise(.12, .035, 1.2) * .000085
    dents = [(.36, 1.79, .030, .0011), (.41, 1.83, .018, .0008), (.55, 1.71, .040, .0010), (.68, 1.80, .022, .0009), (.29, 1.60, .016, .0005),
             (.77, 1.52, .028, .0007), (.47, 1.36, .013, .0004), (.62, 1.18, .020, .0004), (.84, 1.83, .024, .0010), (.20, 1.74, .015, .0006), (.51, 1.55, .011, .0005)]
    for x, y, size, deep in dents:
        far = at(s, x, y, r.uniform(.7, 1.5)) / size + .10 * s.noise(.05, .012)
        height -= deep * np.exp(-far**2) - .22 * deep * np.exp(-((far - 1.5) / .5)**2)
    # The stiles are folded separately. Dirt and rust sit in the joint.
    seam = np.zeros(s.shape, dtype=F)
    for x in (.088, .922):
        seam = np.maximum(seam, np.exp(-((s.x - x) / .0011)**2) * below)
    height -= seam * .00055

    # Coats: enamel laid on thick and even, with a lap here and a run there.
    orange = s.noise(.0060, .0024, .4)
    height += orange * .0000105 + s.noise(.060, .020, 1.) * .000012
    tone = 1. + .085 * s.noise(.70, .16, 1.3) + .022 * s.noise(.12, .020, 1., (1., 1.6))
    seen = tint((.0270, .0330, .0275)) * tone[..., None] * (1. + .015 * s.noise(.7, .2, 1.2)[..., None] * tint((1., .1, -.9)))
    gloss = .415 + .028 * s.noise(.5, .12, 1.2) + .008 * s.noise(.04, .008, .8)
    for _ in range(3):
        x, y, w, h = r.uniform(.2, .8), r.uniform(1.0, 1.8), r.uniform(.08, .22), r.uniform(.06, .16)
        lap = .006 * s.noise(.08, .012, 1.)
        inside = fade(-.010, .010, w - np.abs(s.x - x) + lap) * fade(-.016, .016, h - np.abs(s.y - y) + lap)
        seen = lerp(seen, seen * tint(r.uniform(.88, 1.16) * np.array((1.02, 1., .97))), .8 * inside[..., None])
        gloss += inside * r.uniform(-.04, .05)
        height += .00016 * inside * (1. - inside)
    sag = np.zeros(s.shape, dtype=F)
    for _ in range(20):
        x, y, run = r.random() * 1.01, r.uniform(.95, 1.75), r.uniform(.02, .14)
        t = np.linspace(0., 1., 8)
        s.mark(sag, np.stack([x + .0007 * np.cumsum(r.standard_normal(8)), y + t * run], 1), r.uniform(.003, .006), r.uniform(.4, .9), .7)
    height += s.soften(sag, .0009) * .00030

    # Where it wears. The boot finds the same place above the plate, the
    # shoulder the middle of the panel, keys and rings the skin round the knob.
    push = 1.66 * np.exp(-(at(s, .45, 1.800, .62) / .172)**2) + 1.24 * np.exp(-(at(s, .27, 1.630, .80) / .118)**2) + .55 * np.exp(-(at(s, .60, 1.86, .30) / .20)**2)
    lean = .62 * np.exp(-(at(s, .47, 1.12, .9) / .13)**2) + .50 * np.exp(-(at(s, .60, 1.36, .8) / .085)**2) + .42 * np.exp(-(at(s, .36, 1.02, .5) / .10)**2)
    hand = .80 * np.exp(-((knob - .078) / .024)**2) * fade(-.9, .5, (.124 - s.x) / np.maximum(knob, .01) + .55 * (s.y - 1.151) / np.maximum(knob, .01)) + .55 * np.exp(-(bolt / .020)**2) * below
    rims = .85 * np.exp(-side / .0045) + .50 * np.exp(-(2.145 - s.y) / .02) + .28 * np.exp(-side / .018)
    ragged = .40 * s.noise(.12, .0110, 1.7) + .10 * s.noise(.014, .0030, 1.1) + .10 * s.noise(.10, .005, 1., (1., 5.))
    rub = push + lean + hand + rims + ragged
    thin = fade(.42, 1.35, rub)
    # What is left of the enamel there sits in islands with clean edges.
    gone = .88 * fade(1.02, 1.12, rub + .07 * s.noise(.011, .0026, 1.)) * fade(.25, .55, push + lean + hand + rims)
    raw = fade(1.62, 1.74, rub + .28 * s.noise(.02, .002, .8)) * fade(.2, .5, push + rims)
    # Single knocks, thrown in handfuls.
    crowd = np.zeros(s.shape, dtype=F)
    for _ in range(18):
        crowd += r.uniform(.4, 1.1) * np.exp(-(at(s, r.uniform(.14, .90), r.uniform(1.0, 1.86), r.uniform(.6, 2.)) / r.uniform(.012, .055))**2)
    # Most of them where a trolley leans on the hinge side.
    crowd += .85 * np.exp(-((s.x - .855) / .035)**2) * fade(1.02, 1.30, s.y) * fade(-.3, 1.2, s.noise(.20, .03))
    nick = fade(3.75, 4.10, s.noise(.0066, .0018, .2, (1., 1.3)) + 1.55 * np.minimum(crowd, 1.1) + .45 * push)
    fleck = fade(3.30, 3.75, s.noise(.0036, .0012, 0., (1., 1.6)) + 1.45 * np.minimum(crowd, 1.2) + .45 * lean + .3 * push)
    chip = np.clip(np.maximum(gone, nick), 0., 1.)
    # Most knocks never got through. They only left the enamel paler.
    pecked = fade(1.35, 2.3, s.noise(.013, .0024, .6, (1., 1.3)) + .60 * s.noise(.16, .030, 1.3) + .70 * np.minimum(crowd, 1.2) + .75 * (push + lean) - .30)
    primer = tint((.102, .102, .088)) * (.88 + .14 * s.noise(.06, .0030, 1.1))[..., None]
    steel = tint((.108, .103, .094)) * (.75 + .25 * s.noise(.02, .002, .8))[..., None]
    seen = cover(seen, seen * tint((1.75, 1.60, 1.42)) + tint((.006, .005, .004)), .62 * thin * (.55 + .45 * fade(-.9, .9, s.noise(.02, .002, .8))))
    gloss = lerp(gloss, .30, .5 * thin * (1. - fade(.2, .7, push)))
    seen = cover(seen, tint((.074, .072, .063)), .62 * pecked * below)
    seen = cover(seen, primer, chip * .92)
    seen = cover(seen, primer * .85, fleck * .8)
    seen = cover(seen, steel, raw)
    gloss = lerp(lerp(gloss, .60, np.maximum(chip, fleck)), .46, raw)
    outside = s.reach(chip > .5)
    height += np.exp(-np.maximum(outside - .0004, 0.) / .0018) * (1. - chip) * .00010 - s.soften(chip, .0004) * .00011
    lip = np.exp(-(outside / .0011)**2) * (1. - chip)

    # Rust starts at the raw places, the joint and the lower edge, then runs.
    source = np.clip(.45 * raw * fade(.2, 1.4, s.noise(.02, .003, .9)) + .9 * seam * fade(-.6, .9, s.noise(.12, .01, 1., (1., 3.))) + 1.1 * fade(.62, 1.1, rims + .35 * ragged), 0., 1.)
    trail = np.zeros(s.shape, dtype=F)
    for _ in range(52):
        for _ in range(60):
            x, y = r.random() * 1.01, r.uniform(.95, 2.12)
            if source[int(y / s.dy), int(x / s.dx)] > .45: break
        t = np.linspace(0., 1., 8)
        s.mark(trail, np.stack([x + .0005 * np.cumsum(r.standard_normal(8)), y + t * r.uniform(.02, .16)], 1), r.uniform(.0025, .007), r.uniform(.3, .9), .9)
    for x, y, run, wide, dark in ((.118, 1.205, .30, .010, .95), (.130, 1.21, .19, .006, .7), (.108, 1.20, .15, .005, .6), (.262, 1.01, .34, .006, .75), (.052, 1.01, .22, .006, .6)):
        t = np.linspace(0., 1., 12)
        s.mark(trail, np.stack([x + .0006 * np.cumsum(r.standard_normal(12)), y + t * run], 1), wide, dark, .9)
    trail = s.soften(trail, .0014) * fade(-1.5, .7, s.noise(.05, .0025, .9, (1., 4.)))
    rust = np.clip(source * (.6 + .4 * s.noise(.006, .0016, .6)), 0., 1.)
    bleed = s.soften(seam, .0035) * 3.2 * fade(-.7, 1.1, s.noise(.16, .012, 1.1, (1., 3.)))
    seen = cover(seen, tint((.052, .032, .018)), np.clip(.70 * trail + .45 * bleed, 0., .85))
    seen = cover(seen, tint((.120, .052, .019)) * (.65 + .35 * s.noise(.008, .0016, .6))[..., None], .85 * rust)
    gloss = lerp(gloss, .84, np.clip(rust + .45 * trail + .3 * bleed, 0., 1.))
    height += rust * .00006 * s.noise(.004, .0014, .3)

    # Rain gets round the glazing and runs down the panel. Each run rinses its
    # middle, leaves lime along its edges and hangs on in beads.
    leak = np.where(np.abs(s.x[0] - .505) < .40, .5 + .5 * fade(-.5, 1., s.line(.3, .03, 1, .8, 'x')[0]), .04)
    wide, tide = runs(s, 13, (.935, .965), (.22, .95), (.004, .015), leak)
    thin2, _ = runs(s, 24, (.935, 1.30), (.05, .60), (.0014, .004), leak)
    pull = s.noise(.05, .005, .9, (1., 8.))
    wide, tide = s.soften(wide, .0011) * below, s.soften(tide, .0006) * 1.4 * below
    lime = np.clip(tide + .6 * thin2 * below, 0., 1.) * fade(-.6, 1.2, pull)
    seen *= np.exp(-.20 * wide * fade(-.6, 1., pull))[..., None]
    seen = cover(seen, tint((.140, .134, .120)), .40 * lime)
    gloss += .10 * lime - .08 * wide
    bead = fade(1.95, 2.5, s.noise(.011, .0040, .3) + 1.6 * np.clip(wide + thin2 * below, 0., 1.) + .4 * below * fade(1.35, .95, s.y)) * below
    bead *= fade(.35, .75, np.clip(wide + thin2, 0., 1.) + .25 * fade(1.12, .96, s.y))
    height += s.soften(bead, .0008) * .00055
    gloss = lerp(gloss, .10, fade(.35, .7, s.soften(bead, .0006)))

    # Hands, boots and the road outside.
    grease = np.clip(np.exp(-((knob - .05) / .085)**2) * fade(.045, .066, knob) + .8 * np.exp(-(bolt / .05)**2) * below + .45 * np.exp(-(at(s, .30, 1.13, 1.) / .12)**2), 0., 1.) * (.62 + .38 * s.noise(.05, .006, 1.))
    seen *= (1. - .22 * np.clip(grease, 0., 1.))[..., None]
    gloss -= .11 * np.clip(grease, 0., 1.) * (1. - chip)
    keys = np.zeros(s.shape, dtype=F)
    for _ in range(90):
        size, a, turn = r.uniform(.066, .108), r.uniform(1.4, 4.2), r.uniform(.05, .45)
        arc = a + np.linspace(0., turn, 7)
        s.mark(keys, np.stack([.124 + size * np.cos(arc), 1.151 + size * np.sin(arc)], 1), r.uniform(.0005, .0011), r.uniform(.25, .9), .3)
    near = np.exp(-(bolt / .05)**2) * below + .15 * below
    score = np.maximum(keys, s.scratches(110, (.012, .16), (.0005, .0012), .35, .7, near, .08))
    score = np.maximum(score, s.scratches(70, (.03, .28), (.0006, .0016), .06, .30, .1 + .9 * np.exp(-((s.y - 1.80) / .12)**2) * ones, .10))
    seen = cover(seen, tint((.120, .108, .080)), .58 * score * (1. - chip))
    height -= score * .00006
    gloss += .12 * score
    boots = smear(s, 34, fade(1.60, 1.80, s.y) * ones, (.03, .15), (.004, .013), .12, .55)
    seen = cover(seen, tint((.010, .010, .010)), .62 * boots)
    gloss = lerp(gloss, .58, .7 * boots)
    splash = fade(1.95, 2.6, s.noise(.006, .0018, .4) + 1.55 * fade(1.45, 2.10, s.y) * (.6 + .4 * s.noise(.25, .04, 1.)))
    film = fade(1.50, 2.145, s.y + .06 * s.noise(.2, .012, 1.)) * .30 + .07
    film *= .75 + .25 * s.noise(.03, .003, .8)
    seen = cover(seen, tint((.070, .061, .046)), np.clip(.30 * splash + .34 * film, 0., .5))
    gloss = np.clip(gloss + .14 * splash + .25 * film, .08, .95)
    seen = cover(seen, tint((.011, .009, .007)), np.clip(.80 * seam + .55 * lip, 0., .9))
    cavity = s.open(height, .0016, .005) * (1. - .55 * seam) * (1. - .25 * lip)
    s.save('door', seen, gloss, height, cavity, .0010)


def kick():
    """The plate that the boots hit. Brushed once, brown since."""
    s = Sheet(.927, .208, 2048, 512, 19740530, (False, False))
    r = s.rng
    ones = np.ones(s.shape, dtype=F)
    up = .208 - s.y
    height = s.noise(.30, .07, 1.4) * .00040 + s.noise(.05, .014, 1.1) * .000045
    for _ in range(19):
        x, y, size = r.uniform(.05, .88), r.uniform(.03, .18), r.uniform(.006, .026)
        far = np.hypot(s.x - x, (s.y - y) * r.uniform(.7, 1.6)) / size + .10 * s.noise(.03, .008)
        height -= size * r.uniform(.020, .045) * (np.exp(-far**2) - .22 * np.exp(-((far - 1.5) / .5)**2))
    brush = s.noise(.0022, .0008, 0., (60., 1.)) * .6 + s.noise(.012, .0012, .4, (45., 1.)) * .5
    height += brush * .0000022
    screws = [(x + .4635, .208 - (y - .043)) for x in (-.443, -.219, 0., .219, .443) for y in (.059, .235)]
    ring = np.min([np.hypot(s.x - x, s.y - y) for x, y in screws], 0)

    # Oxide, then what traffic keeps polishing off again.
    rough = s.noise(.13, .010, 1.1, (1.4, 1.))
    traffic = np.exp(-((s.x - .43) / .22)**2) * (.45 + .55 * fade(.02, .17, up)) + .55 * np.exp(-(up - .205)**2 / .0035**2)
    brown = fade(-1.9, 1.5, .55 * rough + .10 * s.noise(.014, .0016, .9) + 1.0 - 1.30 * traffic + .16 * s.noise(.05, .004, 1., (5., 1.)) - .10 * brush)
    metal = tint((.134, .117, .098)) * (1. + .040 * brush + .05 * rough)[..., None]
    patina = tint((.071, .059, .047)) * (.93 + .07 * s.noise(.05, .003, .9))[..., None]
    seen = cover(metal, patina, .90 * brown)
    gloss = .33 + .14 * brown + .025 * s.noise(.04, .003, .8) - .010 * brush
    bare = 1. - .55 * brown

    # The flood has stood against it more than once.
    for level, dark in ((.052, .55), (.081, .30), (.031, .45), (.118, .22)):
        line = level + .0022 * s.line(.25, .012, 1, 1., 'x') + .0008 * s.noise(.01, .002, .8)
        tide = np.exp(-((up - line) / .0016)**2) + .30 * fade(0., 1., (line - up) / .02) * fade(-.06, 0., up - line)
        amount = np.clip(dark * tide * (.65 + .35 * s.noise(.06, .004, .9)), 0., 1.)
        seen = cover(seen, tint((.046, .031, .019)), amount)
        gloss += .22 * amount
        bare = bare * (1. - .6 * amount)
    drops, trail = runs(s, 70, (-.01, .08), (.03, .18), (.0012, .0060))
    seen *= np.exp(-.20 * s.soften(drops, .001) - .34 * trail - .05 * s.noise(.05, .003, 1., (12., 1.)))[..., None]
    gloss += .12 * trail - .04 * drops
    halo = np.exp(-np.maximum(ring - .0045, 0.) / .0045) * (.7 + .3 * s.noise(.01, .002, .7))
    freckle = fade(2.4, 3.1, s.noise(.006, .0014, .3) + 1.1 * (1. - fade(.0, .06, up)) + .7 * halo)
    rust = np.clip(.75 * halo + freckle, 0., 1.)
    seen = cover(seen, tint((.095, .042, .017)) * (.75 + .25 * s.noise(.006, .0014, .5))[..., None], .85 * rust)
    gloss = lerp(gloss, .82, rust)
    bare *= 1. - .9 * rust
    score = np.maximum(s.scratches(170, (.01, .13), (.0004, .0010), .05, .40, .08 + .92 * np.clip(traffic, 0., 1.) * ones, .12, .3),
                       s.scratches(26, (.015, .06), (.0008, .0020), .2, .6, ones, .2, .5) * .6)
    seen = cover(seen, tint((.330, .300, .250)), .34 * score * (1. - .6 * rust))
    gloss = lerp(gloss, .27, .6 * score)
    height -= score * .000022
    boots = smear(s, 26, ones, (.03, .14), (.004, .012), .1, .5)
    seen = cover(seen, tint((.020, .018, .016)), .55 * boots)
    gloss = lerp(gloss, .56, .6 * boots)
    bare *= (1. - .8 * boots) * (.4 + .6 * bare)
    cavity = s.open(height, .0015, .005)
    s.save('kick', seen, gloss, height, cavity, metal=bare)


# --- Floor -----------------------------------------------------------------

FOOT = .3048


def tile():
    """Sixteen vinyl tiles in brown mastic, waxed for thirty years.

    The sheet repeats. X = 0 is the middle of the hall, where everybody walks.
    """
    s = Sheet(4. * FOOT, 4. * FOOT, 2048, 2048, 19680902)
    r = s.rng
    i, j = np.floor(s.x / FOOT).astype(int), np.floor(s.y / FOOT).astype(int)
    number = j * 4 + i
    turned = ((i + j) % 2).astype(bool)
    dx, dy = s.x - (i + .5) * FOOT, s.y - (j + .5) * FOOT
    edge = FOOT * .5 - np.maximum(np.abs(dx), np.abs(dy))
    corner = np.hypot(FOOT * .5 - np.abs(dx), FOOT * .5 - np.abs(dy))
    lane = np.minimum(s.x, s.size[0] - s.x) * np.ones(s.shape, dtype=F)

    def laid(make):
        """Each tile is laid across its neighbour, so the grain turns."""
        return np.where(turned, make((1., 1.7)), make((1.7, 1.)))

    # Stock: a plain ground with a few chips of darker vinyl rolled into it.
    # No two boxes had the same colour, and three tiles came from another lot.
    batch = r.uniform(-1., 1., (16, 3)).astype(F)
    tone = 1. + .13 * batch[:, 0]
    tone[[1, 6, 11, 12]] = (.70, .60, .76, 1.16)
    olive = np.zeros(16, dtype=F)
    olive[[1, 6, 11]] = (.5, .8, .6)
    base = tint((.226, .187, .147))
    seen = base * tone[number][..., None] * (1. + batch[:, 1][number][..., None] * tint((.030, .0, -.035)))
    seen = seen * (1. + olive[number][..., None] * tint((-.10, .02, .0)))
    cloud = laid(lambda pull: s.noise(.09, .020, 1.2, pull))
    small = laid(lambda pull: s.noise(.0075, .0025, .5, pull))
    seen = seen * (1. + .040 * cloud + .030 * small)[..., None]
    ragged = laid(lambda pull: s.noise(.030, .0024, 1.05, pull))
    swarm = .50 * batch[:, 2][number] + .80 * s.noise(.26, .05, 1.3)
    dark = fade(1.86, 2.44, ragged + .62 * swarm)
    dark = np.maximum(dark, fade(2.20, 2.86, laid(lambda pull: s.noise(.070, .0028, 1.35, pull)) + .45 * swarm))
    pale = fade(1.95, 2.15, laid(lambda pull: s.noise(.026, .0026, 1., pull)))
    seen = cover(seen, seen * tint((1.30, 1.32, 1.34)), .55 * pale)
    seen = cover(seen, tint((.064, .052, .038)), (.70 + .10 * small) * dark)
    seen = cover(seen, tint((.060, .050, .038)), .55 * fade(2.7, 3.1, s.noise(.0060, .0022, .2) + .3 * swarm))
    # Polish has turned black in the low places, in flecks that come in crowds.
    crowd = .85 * s.noise(.24, .040, 1.25) + .35 * batch[:, 1][number]
    fleck = fade(1.38, 1.68, s.noise(.032, .0050, .95, (1.5, 1.)) + .95 * crowd)
    seen = cover(seen, tint((.042, .033, .023)), (.62 + .10 * small) * fleck)

    # Shape: not one of them lies level any more, and the edges curl.
    lean = (r.standard_normal((16, 2)) * .0011).astype(F)
    level = (r.uniform(-.00022, .00022, 16)).astype(F)
    curl = np.exp(-corner / .030) * (.3 + r.random(64).astype(F)[(number * 4 + (dx > 0) + 2 * (dy > 0))]) * .00042
    height = level[number] + lean[number, 0] * dx + lean[number, 1] * dy + curl
    height = height + s.noise(.30, .08, 1.5) * .000080 + s.noise(.030, .010, 1.1) * .0000060 - .000012 * dark
    round_over = np.exp(-np.maximum(edge - .0006, 0.) / .0011)
    bitten = .00022 * s.noise(.012, .002, .7)
    joint = 1. - fade(.00055, .00125, edge + bitten)
    height -= .00035 * round_over + .0011 * joint

    # Broken corners and a crack or two, black with mastic.
    broken = np.zeros(s.shape, dtype=F)
    shard = .0045 * s.noise(.020, .0018, .9)
    for n, cx, cy, size in ((1, 1, 1, .022), (4, -1, 1, .013), (6, 1, -1, .030), (7, -1, -1, .011), (10, 1, 1, .016), (13, -1, -1, .025), (15, 1, -1, .012), (8, 1, 1, .008), (3, -1, 1, .009)):
        u, v = FOOT * .5 - cx * dx, FOOT * .5 - cy * dy
        broken = np.maximum(broken, (number == n) * fade(-.0010, .0004, size - u - v * r.uniform(.6, 1.5) + shard))
    nibble = fade(.0, .0008, .0011 + .0016 * s.noise(.03, .002, .8) - edge) * fade(.4, 1.4, s.noise(.10, .02))
    broken = np.maximum(broken, nibble)
    splits = np.zeros(s.shape, dtype=F)
    for x, y, a, size in ((.352, .66, .35, .20), (.93, .325, 1.9, .24)):
        crack(s, splits, (x, y), a, size, .0009, .12, 1.4)
    height -= .00130 * broken + .0004 * splits

    # Pits, scratches, and grit that was walked in and waxed over.
    pits = fade(3.0, 3.6, s.noise(.0062, .0018, .3) + .35 * np.exp(-(lane / .22)**2))
    gravel = fade(3.35, 3.8, s.noise(.0036, .0013, 0.))
    height -= pits * .000075
    walked = np.exp(-(lane / .235)**4) * (.80 + .20 * s.noise(.30, .03, 1.1, (1., 2.5)))
    worn = np.clip(walked + .12 * s.noise(.10, .006, 1.), 0., 1.1)
    drag = s.scratches(240, (.008, .14), (.0005, .0011), 1.5708, .55, .12 + .88 * np.clip(walked, 0., 1.), .10, .3)
    height -= drag * .000022

    # Wax. Gone where people walk, yellow and thick against the walls, and
    # smeared by the mop in long arcs.
    mop = s.noise(.16, .0045, 1., (5., 1.2))
    wax = np.clip(1. - .92 * worn, 0., 1.) * (.72 + .28 * fade(-1., 1.2, s.noise(.22, .012, 1.)))
    seen = seen * (1. + wax[..., None] * tint((-.05, -.085, -.150))) * (1. - .018 * mop * wax)[..., None]
    gloss = .575 - .235 * wax + .035 * mop * (.4 + wax) + .030 * s.noise(.03, .003, .8) + .10 * drag
    seen = seen * (1. - np.clip(worn, 0., 1.)[..., None] * tint((.17, .13, .06)) * (.85 + .15 * s.noise(.08, .010, 1.))[..., None])
    seen = cover(seen, tint((.215, .190, .145)), .26 * drag * np.clip(worn, 0., 1.))

    # Dirt: in the joints and beside them, along the walls, under old drips.
    haze = np.exp(-np.maximum(edge - .001, 0.) / .0065) * (.55 + .45 * s.noise(.05, .003, .9)) + .5 * np.exp(-np.maximum(edge, 0.) / .024)
    shore = fade(.30, .58, lane + .05 * s.noise(.16, .008, 1.2))
    patch = fade(.65, 1.8, s.noise(.30, .012, 1.5) + .70 * shore)
    grime = np.clip(.42 * haze + .28 * patch + .20 * shore, 0., .85)
    seen = cover(seen, tint((.046, .037, .027)), grime * (.85 + .15 * s.noise(.020, .003, .8)))
    gloss += .11 * grime
    for x, y, size in ((.17, .43, .031), (.21, .47, .020), (.86, .87, .042), (.48, 1.07, .026), (1.05, .18, .023)):
        far = np.hypot((s.x - x), (s.y - y) * r.uniform(.8, 1.25)) + .10 * size * s.noise(.03, .005, 1.)
        ring = np.exp(-((far - size) / .0013)**2) * (.5 + .5 * fade(-.8, .8, s.noise(.02, .003)))
        seen = cover(seen, tint((.075, .056, .038)), .55 * ring)
        seen *= (1. - .06 * (far < size))[..., None]
        gloss += .10 * ring + .05 * (far < size)
    heels = smear(s, 46, .15 + .85 * np.exp(-((lane - .17) / .16)**2), (.012, .085), (.0025, .0095), 1.35, .75, .5, .5)
    seen = cover(seen, tint((.013, .012, .011)), .72 * heels)
    gloss = lerp(gloss, .50, .6 * heels)
    burn = np.zeros(s.shape, dtype=F)
    for x, y, a in ((.415, .188, .5), (.77, 1.13, 2.2)):
        s.mark(burn, [(x, y), (x + .017 * np.cos(a), y + .017 * np.sin(a))], .0062, 1., .4, False)
    seen = cover(seen, tint((.030, .017, .009)), .85 * burn)
    height -= s.soften(burn, .001) * .00016

    black = np.clip(np.maximum(.94 * joint, np.maximum(.95 * broken, .9 * splits)), 0., 1.)
    seen = cover(seen, tint((.021, .016, .012)) * (1. + .35 * s.noise(.004, .0014, .5))[..., None], black)
    seen = cover(seen, tint((.034, .026, .018)), np.clip(.72 * pits + .80 * gravel, 0., .9))
    gloss = lerp(gloss, .80, np.clip(black + .5 * pits, 0., 1.))
    cavity = s.open(height, .0016, .005) * (1. - .55 * joint) * (1. - .30 * pits)
    s.save('tile', seen, np.clip(gloss, .22, .92), height, cavity, .0012)


# --- Trim ------------------------------------------------------------------

def rail():
    """Dado, skirting, shelves: one long varnished plank. X runs with the grain."""
    s = Sheet(1.6, .4, 2048, 512, 19310418)
    r = s.rng
    across = s.y - .2
    ring = np.zeros(s.shape, dtype=F)
    rough = s.noise(.20, .040, 1.2, (8., 1.)) * .0011 + s.noise(.030, .005, 1., (14., 1.)) * .00016
    fibre = s.noise(.006, .0010, .3, (70., 1.))
    drift, sink = s.line(1.6, .35, 2, 1.4, 'x')
    out = np.hypot(across - .03 - .010 * drift[None, :], .022 + .006 * sink[None, :]) + rough
    for x, y, size in ((.33, .11, .0055), (1.12, .30, .0042), (1.38, .07, .0030)):
        far = np.hypot(((s.x - x + .8) % 1.6 - .8) * .55, s.y - y)
        out = out + .014 * np.exp(-(far / (size * 2.8))**1.3)
        ring = np.maximum(ring, 1. - fade(size * .7, size * 1.1, far + .15 * rough))
    phase = out / .0033
    phase = phase + .60 * np.interp(phase / 5.3, np.arange(600) - 100., r.standard_normal(600)).astype(F)
    count = np.floor(phase)
    part = phase - count
    late = fade(.25, .92, part) * (1. - fade(.95, 1., part)) * r.uniform(.35, 1., 4096).astype(F)[count.astype(int) % 4096]
    grain = np.clip(.10 + .72 * late + .18 * fibre, 0., 1.2)
    stock = np.exp(lerp(np.log(tint((.164, .081, .039))), np.log(tint((.100, .046, .022))), grain[..., None]))
    stock = cover(stock, tint((.040, .020, .011)), .75 * ring)
    height = s.noise(.50, .12, 1.4, (3., 1.)) * .00010 + ring * .00005

    # Four coats of brown varnish, brushed along. They are almost black by now
    # and even, but for the laps where the painter took up his brush again.
    brush = s.noise(.012, .0016, .5, (80., 1.))
    slow = s.noise(.55, .14, 1.3, (3., 1.))
    body = 1.55 + .09 * slow + .035 * brush
    seen = stock * np.exp(-body[..., None] * tint((.82, .90, .94)))
    seen = cover(seen, tint((.0140, .0095, .0068)), np.clip(.30 + .05 * slow, 0., 1.))
    lap = np.zeros(s.shape, dtype=F)
    for x in (.21, .74, 1.19, 1.46):
        lap += np.exp(-np.abs((s.x - x + .8) % 1.6 - .8 + .006 * s.noise(.03, .004)) / .0016) * fade(-.4, .8, s.noise(.06, .01))
    height += .000022 * lap + brush * .0000026
    gloss = .720 + .022 * slow + .012 * s.noise(.05, .008, .9, (6., 1.)) + .008 * brush

    # Knocks and scrapes from sixty years of shoes and crates, each one its own.
    knock = np.zeros(s.shape, dtype=F)
    for _ in range(15):
        x0, y0 = r.random() * 1.6, r.random() * .4
        for _ in range(r.integers(1, 6)):
            size = .0022 * 4.5**r.random()
            shard(s, knock, x0 + .035 * r.standard_normal(), y0 + .010 * r.standard_normal(), size * r.uniform(1.2, 3.4), size)
    score = s.scratches(46, (.01, .20), (.0006, .0015), 0., .30, None, .06)
    score *= fade(-1., .3, s.noise(.03, .003, .8, (3., 1.)))
    hurt = np.clip(knock + .60 * score, 0., 1.)
    seen = cover(seen, stock * tint((.86, .82, .78)) * (.8 + .2 * s.noise(.01, .002, .8, (3., 1.)))[..., None], .88 * hurt)
    seen *= (1. - .45 * np.exp(-(s.reach(knock > .5) / .0009)**2) * (1. - knock))[..., None]
    height -= knock * .00016 + score * .00006
    gloss = lerp(gloss, .80, hurt)
    scuff = s.scratches(30, (.02, .16), (.0020, .0060), 0., .16, None, .05, .6) * fade(-.4, 1., s.noise(.014, .002, .7, (6., 1.)))
    seen = cover(seen, tint((.0075, .0066, .0060)), .6 * scuff)
    gloss += .10 * scuff
    dust = fade(.6, 2.4, s.noise(.18, .010, 1.1, (3., 1.)))
    seen = cover(seen, tint((.055, .047, .036)), .07 * dust)
    gloss = np.clip(gloss + .10 * dust, .2, .9)
    seen = cover(seen, tint((.007, .006, .004)), .7 * fade(3.4, 3.9, s.noise(.004, .0014, .1)))
    s.save('boards_rail', seen, gloss, height, s.open(height, .0014, .004), .0006)


# --- Metal -----------------------------------------------------------------

def steel():
    """Stoved enamel on the filing cabinet, and on every painted iron part.

    The side of the cabinet lies at X .01 to .32 of this sheet and the drawers
    at X .34 to .75, with the floor at Y 1.42. The front corner is on the left.
    """
    s = Sheet(.76, 1.42, 1024, 2048, 19610714)
    r = s.rng
    up = 1.42 - s.y
    ones = np.ones(s.shape, dtype=F)
    height = s.noise(.45, .12, 1.5) * .00042 + s.noise(.07, .02, 1.2) * .000040
    for _ in range(16):
        x, y, size = r.random() * .76, r.random() * 1.42, r.uniform(.006, .026)
        far = around(s, x, y, r.uniform(.6, 1.6)) / size + .10 * s.noise(.05, .012)
        height -= size * r.uniform(.015, .035) * (np.exp(-far**2) - .22 * np.exp(-((far - 1.5) / .5)**2))
    peel = s.noise(.0055, .0022, .4)
    height += peel * .0000085 + s.noise(.018, .006, .7) * .000011

    # Olive grey out of the oven, then smoke, hands and damp.
    cloud = s.noise(.34, .030, 1.35, (1., 1.3))
    small = s.noise(.050, .003, 1.05, (1., 1.6))
    runs = s.noise(.060, .0016, 1.0, (1., 18.))
    seen = tint((.1010, .1130, .1060)) * (1. + .13 * cloud + .050 * small + .060 * runs + .012 * peel)[..., None]
    gloss = .43 + .022 * cloud + .008 * small
    sag = np.zeros(s.shape, dtype=F)
    for _ in range(16):
        x, y, run = r.random() * .76, r.random() * 1.2, r.uniform(.02, .10)
        t = np.linspace(0., 1., 7)
        s.mark(sag, np.stack([x + .0006 * np.cumsum(r.standard_normal(7)), y + t * run], 1), r.uniform(.003, .006), r.uniform(.4, .9), .7)
    height += s.soften(sag, .0009) * .00022
    # The drawers have yellowed under hands and smoke. The side kept its colour.
    kept = (1. - fade(.315, .345, s.x)) * fade(-.004, .006, s.x) + fade(.752, .760, s.x)
    seen *= 1. + kept[..., None] * (tint((1.18, 1.26, 1.36)) - 1.)
    stain = fade(.4, 3.0, .85 * s.noise(.24, .030, 1.6, (1., 2.2)) + .10 * s.noise(.03, .005, 1., (1., 3.)) + .45 * cloud)
    stain *= lerp(1., .55, fade(.315, .345, s.x))
    seen *= np.exp(-stain[..., None] * tint((.50, .53, .55)))
    gloss += .07 * stain
    # Damp has got under the enamel in dark brown spots, and wet sleeves have
    # left dull smears down it.
    mould = fade(1.35, 3.4, s.noise(.040, .0050, 1.5, (1., 1.3)) + .75 * s.noise(.26, .06, 1.2, (1., 1.5)) + .16 * s.noise(.006, .0018, .6))
    seen = cover(seen, tint((.036, .029, .021)), mould * lerp(.60, .22, fade(.29, .35, s.x)))
    wiped = fade(.5, 2.2, s.noise(.060, .006, 1.1, (1., 9.)) + .5 * s.noise(.30, .08))
    seen *= (1. + .08 * wiped)[..., None]
    gloss += .10 * mould + .05 * wiped

    # Hips and trolleys have rubbed the side near the front corner. The enamel is
    # thin and brown there, the primer only shows in the middle, and nobody ever
    # touched up the rust.
    push = 1.50 * np.exp(-(around(s, .044, .490, 1.9) / .046)**2) + .80 * np.exp(-(around(s, .030, .405, 1.6) / .026)**2) + .60 * np.exp(-(around(s, .070, .580, 1.3) / .040)**2)
    faint = push + .62 * np.exp(-(around(s, .165, .455, 1.2) / .030)**2) + .52 * np.exp(-(around(s, .215, .290, 1.3) / .026)**2) + .62 * np.exp(-(around(s, .55, 1.24, .7) / .060)**2) + .55 * np.exp(-(around(s, .30, 1.22, 1.) / .045)**2)
    ragged = .36 * s.noise(.060, .0080, 1.6, (1., 1.4)) + .15 * s.noise(.014, .0028, 1.) + .08 * s.noise(.06, .004, 1., (1., 5.))
    rub = push + ragged
    near = fade(.12, .60, push)
    thin = fade(.10, 1.20, faint + .8 * ragged) * fade(.03, .45, faint)
    # Towards its edge it breaks up into crumbs and has no outline.
    gone = .86 * fade(.92, 1.62, rub + .30 * s.noise(.0060, .0016, .9)) * near
    wiped = .75 * fade(.315, .345, s.x)  # The clerk keeps the drawers clean.
    nick = fade(3.75, 4.15, s.noise(.0062, .0020, .2) + .6 * fade(.3, 1.6, cloud) + .9 * push - wiped)
    fleck = fade(3.65, 4.05, s.noise(.0034, .0014, 0.) + .9 * push - wiped)
    primer = tint((.074, .060, .046)) * (.86 + .22 * s.noise(.05, .003, 1.1))[..., None]
    seen = cover(seen, seen * tint((1.80, 1.48, 1.30)), .95 * thin * (.7 + .3 * fade(-.9, .9, s.noise(.020, .003, 1., (1., 2.)))))
    chip = np.clip(np.maximum(gone, .8 * np.maximum(nick, fleck)), 0., 1.)
    # Small knocks have long since gone brown.
    seen = cover(seen, primer * lerp(.55, 1., gone[..., None]), chip)
    outside = s.reach(chip > .5)
    lip = np.exp(-(outside / .0010)**2) * (1. - chip)
    height -= s.soften(chip, .0006) * .00004
    gloss = lerp(gloss, .62, chip)
    # Rust comes through the primer in specks, thickest at the bottom of the
    # patch where the damp stood.
    spots = fade(2.30, 2.75, s.noise(.0074, .0018, .5) + 1.15 * gone + .30 * cloud + .55 * gone * fade(.46, .58, s.y))
    spots = np.maximum(spots, fade(2.60, 3.00, s.noise(.0036, .0014, .2) + 1.25 * gone))
    spots = np.maximum(spots, fade(3.7, 4.1, s.noise(.0062, .0020, .3) - wiped))
    trail = np.zeros(s.shape, dtype=F)
    for _ in range(46):
        for _ in range(80):
            x, y = r.random() * .76, r.random() * 1.40
            if spots[int(y / s.dy), int(x / s.dx)] > .5: break
        t = np.linspace(0., 1., 7)
        s.mark(trail, np.stack([x + .0004 * np.cumsum(r.standard_normal(7)), y + t * r.uniform(.01, .10)], 1), r.uniform(.002, .005), r.uniform(.3, .9), .9)
    seen = cover(seen, tint((.058, .031, .015)), .60 * s.soften(trail, .0011))
    seen = cover(seen, tint((.040, .019, .009)) * (.8 + .4 * r.random(s.shape, dtype=F))[..., None], .92 * spots)
    height += s.soften(spots, .0006) * .00005 + s.soften(spots, .0004) * .000018 * s.noise(.003, .0015, .2)
    gloss = lerp(gloss, .86, np.clip(spots + .35 * trail, 0., 1.))

    # Four pulls, four dark smears. The tidemark is from the last flood.
    grease = np.zeros(s.shape, dtype=F)
    for i in range(4):
        middle = 1.42 - (.1675 + .285 * i)
        grease += np.exp(-(np.hypot(around(s, .546, 0., 1e6) / .085, (s.y - middle) / .040))**2) * r.uniform(.6, 1.)
    grease = np.clip(grease * (.65 + .35 * s.noise(.03, .004, 1., (2., 1.))), 0., 1.)
    seen *= (1. - .30 * grease)[..., None]
    gloss -= .12 * grease
    score = s.scratches(150, (.01, .15), (.0006, .0014), .2, .8, .25 + .75 * grease, .10)
    seen = cover(seen, tint((.105, .098, .084)), .55 * score)
    height -= score * .00005
    gloss = lerp(gloss, .45, .5 * score)
    for level, dark in ((.095, .55), (.137, .28)):
        line = level + .004 * s.line(.76, .03, 1, 1., 'x') + .001 * s.noise(.01, .002, .8)
        tide = np.exp(-((up - line) / .0022)**2) + .32 * fade(0., 1., (line - up) / .05) * fade(-.12, 0., up - line)
        seen = cover(seen, tint((.060, .047, .031)), np.clip(dark * tide * (.65 + .35 * s.noise(.05, .004, .9)), 0., 1.))
        gloss += .20 * dark * np.clip(tide, 0., 1.)
    dust = .08 * fade(-.8, 1.8, s.noise(.16, .020, 1.2)) + .12 * fade(2.8, 3.5, s.noise(.004, .0016, .1))
    seen = cover(seen, tint((.105, .092, .070)), dust * .6)
    gloss = np.clip(gloss + .4 * dust, .2, .92)
    seen = cover(seen, tint((.013, .010, .007)), lerp(.55, .03, near) * lip)
    s.save('steel', seen, gloss, height, s.open(height, .0016, .005) * (1. - .25 * lip), metal=np.clip(1. - np.maximum(np.maximum(chip, spots), .30 * thin), 0., 1.))


def brass():
    """Cast and turned brass that is only polished by being used."""
    s = Sheet(.32, .32, 1024, 1024, 19580212)
    r = s.rng
    height = s.noise(.05, .010, 1.2) * .000050 + s.noise(.006, .0016, .7) * .0000040
    turned = s.noise(.0016, .0007, 0., (40., 1.))
    cloud, small = s.noise(.09, .008, 1.3), s.noise(.016, .0012, 1.)
    dark = fade(-1.3, 2.1, .85 * cloud + .28 * small)
    metal = tint((.560, .400, .225)) * (1. + .05 * cloud + .02 * turned)[..., None]
    seen = metal * np.exp(-(.40 + .72 * dark[..., None]) * tint((1.18, 1.36, 1.52)))
    gloss = .47 + .12 * dark + .03 * small
    bare = .90 - .62 * dark

    # Pits in the casting keep the old polish, gone green.
    pits = fade(2.3, 3.1, s.noise(.0050, .0011, .5) + .45 * cloud)
    seen = cover(seen, tint((.072, .078, .046)), .80 * pits)
    gloss = lerp(gloss, .80, pits)
    bare *= 1. - .92 * pits
    height -= pits * .000035
    spots = np.zeros(s.shape, dtype=F)
    for _ in range(34):
        x, y, size = r.random() * .32, r.random() * .32, r.uniform(.0012, .006)
        far = np.hypot((s.x - x + .16) % .32 - .16, (s.y - y + .16) % .32 - .16) + .16 * size * small
        spots = np.maximum(spots, r.uniform(.3, .9) * (1. - fade(size * .7, size, far)) + .5 * np.exp(-((far - size) / .00035)**2))
    seen = cover(seen, tint((.095, .052, .022)), .75 * np.clip(spots, 0., 1.))
    gloss += .18 * spots
    bare *= 1. - .6 * np.clip(spots, 0., 1.)
    score = s.scratches(420, (.004, .07), (.00025, .0007), 0., .9, None, .10, .3)
    seen = cover(seen, tint((.66, .480, .270)), .50 * score)
    gloss = lerp(gloss, .28, .5 * score)
    height -= score * .000010
    height += turned * .0000007
    s.save('brass', seen, np.clip(gloss, .16, .9), height, s.open(height, .0010, .003), metal=bare)


# --- Close up --------------------------------------------------------------

def grit():
    """128 mm of pores, brush hairs and dust, for a nose against the wall.

    R and G are a slope as above, B is soft noise and A is specks, both about .5.
    """
    s = Sheet(.128, .128, 512, 512, 19970814)
    height = s.noise(.0045, .0006, .7) * .0000135 + s.noise(.0016, .0005, 0.) * .0000022
    nx, ny = s.slopes(height)
    soft = .5 + .19 * s.noise(.064, .0009, 1.25)
    speck = .5 + .17 * s.noise(.0030, .0005, .2)
    maps = np.dstack([.5 + 2. * nx, .5 + 2. * ny, soft, speck])
    step = 255. * maps + s.rng.random(maps.shape, dtype=F)
    Image.fromarray(np.clip(step, 0, 255).astype('u1')).save(OUT / 'hall_paint_grit.png', compress_level=9)
    print(f'grit      512x512  slope {np.sqrt((nx * nx + ny * ny).mean()):.3f}, stored four times as steep', flush=True)


SHEETS = {'paint': paint, 'boards': boards, 'rail': rail, 'tile': tile, 'steel': steel, 'brass': brass, 'door': door, 'kick': kick, 'grit': grit}

if __name__ == '__main__':
    for name in sys.argv[1:] or SHEETS:
        start = time.time()
        SHEETS[name]()
        print(f'{"":9} {time.time() - start:.0f} s', flush=True)
