"""Water on the south door's wired glass and the storm behind it.

    python tools/station/pane_plate.py           # under a minute

Requires NumPy, Pillow and SciPy. No photograph enters the maps. They are

    game/world/finishes/pane_beads.png   slope of the water, light let through, sky gathered
    game/world/finishes/pane_runs.png    nearest track, its lag and number, what mists over first
    game/world/finishes/pane_storm.png   cloud, cloud under lightning, two strokes
    game/world/finishes/pane_rain.png    falling rain at three depths, ripple in the film

Every drop is drawn as a cap of water sixteen times finer than it is kept,
then read as a lens: refraction through its slope finds either the glass
beyond or a small upside-down picture of the sky. Those two shares are stored
instead of the shape, so a bead still glares when it is less than a pixel.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates, zoom

OUTPUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
PANE = .782, .784
OPEN = .378                     # half the daylight between the gaskets
LANES = 32                      # threshold.gdshader counts on it
FINE = 4096
MM = FINE / PANE[0] / 1000.     # texels to a millimetre while drawing
PLATE, SPAN = 1024, 1.6         # the storm covers 1.6 m so that it can slide
rng = np.random.default_rng(5)


def fade(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def wander(n, scale, seed):
    g = gaussian_filter1d(np.random.default_rng(seed).standard_normal(n), scale, mode='reflect')
    return g / g.std()


def pack(name, *channels):
    rgba = np.dstack([np.clip(255 * c + .5, 0, 255).astype('u1') for c in channels])
    Image.fromarray(rgba).save(OUTPUT / f'{name}.png', compress_level=7)
    print(f'{name} {rgba.shape[1]}x{rgba.shape[0]}, {(OUTPUT / f"{name}.png").stat().st_size // 1024} kB')


# Standing water

class Sheet:
    """Thickness of the water in texels, and where it is already taken."""

    def __init__(self):
        self.h = np.zeros((FINE, FINE), 'f4')
        self.taken = np.zeros((FINE // 8, FINE // 8), bool)

    def free(self, x, y, r):
        a, j, i, k = self.taken, int(y / 8), int(x / 8), max(0, int(np.ceil(r / 8)))
        if not (0 <= j < a.shape[0] and 0 <= i < a.shape[1]):
            return False
        return not a[max(0, j - k):j + k + 1, max(0, i - k):i + k + 1].any()

    def claim(self, x, y, r):
        a, k = self.taken, int(np.ceil(r / 8))
        ys, xs = np.mgrid[-k:k + 1, -k:k + 1]
        near = np.hypot(ys, xs) * 8 <= r + 4
        j, i = ys[near] + int(y / 8), xs[near] + int(x / 8)
        ok = (j >= 0) & (i >= 0) & (j < a.shape[0]) & (i < a.shape[1])
        a[j[ok], i[ok]] = True

    def drop(self, x, y, r, sag=0., tall=1., wet=48., merge=0.):
        """A heavy drop hangs into its lower edge. 'wet' is the contact angle."""
        n = int(r * 1.55 * max(1, tall)) + 3
        ix, iy = int(round(x)), int(round(y))
        x0, x1, y0, y1 = max(0, ix - n), min(FINE, ix + n + 1), max(0, iy - n), min(FINE, iy + n + 1)
        if x0 >= x1 or y0 >= y1:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype('f4')
        u, v = (xx - x) / r, (yy - y) / (r * tall)
        u = u / (1 + .13 * sag * v - .06 * sag * v * v)
        a, q = np.arctan2(v, u), rng.random(4) * 6.283
        edge = 1 + .045 * np.cos(2 * a + q[0]) + .030 * np.cos(3 * a + q[1]) + .018 * np.cos(5 * a + q[2])
        p = np.hypot(u, v) / edge
        low = v / np.maximum(np.hypot(u, v), 1e-3)      # 1 at the lower rim, -1 at the upper one
        t = np.radians(np.clip(wet + sag * (13 * low - 3), 16, 72))
        s = 1 / np.sin(t)
        h = r * (np.sqrt(np.maximum(s * s - p * p, 0)) - 1 / np.tan(t))
        h[p > 1] = 0
        part = self.h[y0:y1, x0:x1]
        if merge:
            k = merge * r
            d = np.clip(.5 + .5 * (h - part) / k, 0, 1)
            part[:] = np.where((h > 0) | (part > 0), part * (1 - d) + h * d + k * d * (1 - d), part)
        else:
            np.maximum(part, h, out=part)

    def thread(self, path, y0, y1, w, lean=.86, swell=.58):
        """Water that has not broken up yet: a ridge that swells towards its foot."""
        y = np.arange(int(max(0, y0)), int(min(FINE, y1)))
        k = np.clip((y - y0) / (y1 - y0), 0, 1)
        half = w * (1 - swell + swell * k**1.6) * (1 + .10 * np.sin(k * 37 + y0) + .08 * np.sin(k * 17 + y0 * .7)) * np.sqrt(np.clip(k * 9, 0, 1))
        for j, q, x in zip(y, half, path[y]):
            if q < .8:
                continue
            i = np.arange(int(x - q - 1), int(x + q + 2))
            i = i[(i >= 0) & (i < FINE)]
            p = np.abs(i - x) / q
            r = q / np.sin(lean)
            h = np.sqrt(np.maximum(r * r - (p * q)**2, 0)) - r * np.cos(lean)
            self.h[j, i[p < 1]] = np.maximum(self.h[j, i[p < 1]], h[p < 1])


class Run:
    """One way that heavy drops have taken down the glass."""

    def __init__(self, path, weight, top, foot, seed):
        self.path, self.weight, self.top, self.foot = path, weight, top, foot
        # What it carries changes all the way down, and it leaves most of it high up.
        self.load = np.exp(.34 * wander(FINE, 24 * MM, seed) + .14 * wander(FINE, 7 * MM, seed + 1)) * (1.62 - .92 * fade(.02, .60, np.arange(FINE) / FINE))


STANDING = (2, 9, 13, 21, 28)


def lanes():
    """Water comes off the head of the frame at uneven distances. Some of it
    starts half way down, some dries up, some steps aside round a drop, and a
    few runs find a neighbour and join it."""
    y = np.arange(FINE)
    gaps = np.maximum(rng.lognormal(0, .70, LANES + 1), .34)
    out = []
    for k, u in enumerate(np.cumsum(gaps)[:-1] / gaps.sum()):
        path = u * FINE + (wander(FINE, 80 * MM, 300 + k) * rng.uniform(.6, 4.6) + wander(FINE, 21 * MM, 100 + k) * rng.uniform(.25, 1.2)
            + wander(FINE, 6 * MM, 200 + k) * .20) * MM
        for _ in range(rng.poisson(3.8)):
            at = rng.uniform(.03, .96) * FINE
            path += rng.choice([-1, 1]) * rng.uniform(1., 6.8) * MM * fade(at, at + rng.uniform(4, 17) * MM, y)
        top = 0. if rng.random() < .76 else rng.uniform(.05, .58) * FINE
        foot = FINE * 1.01 if rng.random() < .40 else min(FINE * .97, top + rng.uniform(.13, .66) * FINE)
        out.append(Run(path, float(np.clip(rng.lognormal(.10, .34), .56, 1.8)), top, foot, 500 + 2 * k))
    out.sort(key=lambda r: r.path[0])
    joined = 0
    for a, b in rng.permutation([(i, i + d) for i in range(LANES) for d in (-1, 1) if 0 <= i + d < LANES]):
        if joined == 6 or out[a].foot < FINE or getattr(out[a], 'met', False) or getattr(out[b], 'met', False):
            continue
        at = int(rng.uniform(.18, .86) * FINE)
        apart = abs(out[a].path[at] - out[b].path[at])
        if not 9 * MM < apart < 62 * MM:
            continue
        turn = fade(at - apart * rng.uniform(1.1, 2.4), at, y)
        out[b].path = out[b].path * (1 - turn) + out[a].path * turn
        out[b].foot, out[b].top = at, min(out[b].top, .25 * at)
        out[a].load = out[a].load * (1 + .30 * fade(at - 4 * MM, at + 8 * MM, y))
        out[a].met = out[b].met = True
        joined += 1
    # Under a broad dry stretch the head of the frame fills until it spills
    # over there as well, and that run starts out heavy.
    high = int(.10 * FINE)
    for share, weight, foot in ((.42, 1.35, .62), (.55, 1.44, .47), (.47, 1.53, 1.01), (.58, 1.62, .55), (.44, 1.71, .80), (.53, 1.80, .41)):
        wet = sorted((r for r in out if r.top < high < r.foot), key=lambda r: r.path[high])
        at = np.array([r.path[high] for r in wet])
        gaps = np.diff(at)
        k = int(gaps.argmax())
        crowded = [(min(gaps[i - 1], gaps[i]) * wet[i].weight, i) for i in range(1, len(wet) - 1) if not getattr(wet[i], 'met', False)]
        r = wet[min(crowded)[1]]
        r.path = r.path - r.path[high] + at[k] + gaps[k] * share
        r.weight, r.top, r.foot, r.met = weight, 0., foot * FINE, True
    for r in out:
        r.path = np.clip(r.path, 2 * MM, FINE - 2 * MM)
    return out


def patches():
    """How readily a drop stays put, over the pane. Some of it has been swept."""
    r = np.random.default_rng(55).standard_normal((256, 256))
    a, b = gaussian_filter(r, (30, 11)), gaussian_filter(r[::-1], (12, 5))
    y = np.linspace(0, 1, 256)[:, None]
    return np.clip(.05 + .95 * fade(-.8, 1.7, a / a.std() + .7 * b / b.std() + .25 - .8 * fade(.45, 1., y)), 0, 1)


def fill(s, run):
    """Water left standing in one run. A thread breaks into beads of its own
    width. Now and then one of them lets go and takes all below it along."""
    at = lambda y: run.path[int(np.clip(y, 0, FINE - 1))]
    # The glass stays wet along most of it, a strip too flat to shine.
    y = run.top
    while y < run.foot:
        n = rng.uniform(25, 150) * MM
        s.thread(run.path, y, min(y + n, run.foot), rng.uniform(.75, 1.35) * MM * run.weight**.5, rng.uniform(.30, .50), .25)
        y += n + rng.exponential(16.) * MM
    y = run.top + rng.uniform(0, 9) * MM
    while y < run.foot:
        load = run.weight * run.load[int(min(y, FINE - 1))]
        luck = rng.random()
        if luck < .20:
            # It slid this far, left a clean strip and stands at the foot of it.
            n, r = rng.uniform(7, 40) * MM, rng.uniform(1.5, 2.7) * MM * load**.5
            tall, end = rng.uniform(1.2, 2.05), y + n
            if end > FINE - 4 * MM:
                break
            if rng.random() < .62:
                s.thread(run.path, end - n * rng.uniform(.25, .9), end, r * rng.uniform(.26, .46))
            s.drop(at(end), end, r, sag=1., tall=tall, wet=rng.uniform(44, 60), merge=.5)
            s.claim(at(end), end, r * tall * 1.1)
            y = end + r * tall + (rng.exponential(6.) + 1.) * MM
        elif luck < .36:
            # Still in one piece.
            n, w = rng.uniform(9, 58) * MM, rng.uniform(.55, 1.05) * MM * load**.5
            s.thread(run.path, y, y + n, w)
            y += n
            r = w * rng.uniform(1.5, 2.3)
            s.drop(at(y), y, r, sag=.9, tall=rng.uniform(1.2, 1.8), wet=rng.uniform(42, 57), merge=.5)
            s.claim(at(y), y, r * 1.6)
            y += r * 2. + rng.exponential(4.) * MM
        else:
            size = np.clip(rng.lognormal(.12, .42) * load, .45, 2.8)
            pitch, wet, end = rng.uniform(1.5, 3.7), rng.uniform(37, 60), min(run.foot, y + rng.uniform(12, 90) * MM)
            while y < end:
                r = np.clip(size * rng.lognormal(0, .27), .28, 3.) * MM
                x = at(y) + rng.normal(0, .26) * MM
                if rng.random() < .88 and s.free(x, y, r * .7):
                    tall = rng.uniform(1., 1.25) if r < 1.1 * MM else rng.uniform(1.12, 1.85)
                    s.drop(x, y, r, sag=.4 if r < 1.1 * MM else .95, tall=tall, wet=np.clip(wet + rng.normal(0, 5), 20, 60))
                    s.claim(x, y, r * 1.15)
                    if r > 1.6 * MM and rng.random() < .30:
                        q, a = r * rng.uniform(.4, .75), rng.uniform(-.8, .8)
                        s.drop(x + np.sin(a) * r * 1.1, y - np.cos(a) * r * tall * 1.1, q, sag=.3, wet=46, merge=.45)
                y += (r / MM * .9 + size * pitch * rng.uniform(.38, 1.05)) * MM
            y += rng.exponential(2.6) * MM + (rng.uniform(10, 60) * MM if rng.random() < .10 + .20 * y / FINE else 0.)
    if run.foot < FINE:
        # Where it ran dry a last one hangs on.
        r = rng.uniform(1.6, 2.7) * MM * run.weight**.4
        s.drop(at(run.foot), run.foot, r, sag=1., tall=rng.uniform(1.2, 1.7), wet=rng.uniform(48, 60), merge=.5)
        s.claim(at(run.foot), run.foot, r * 1.7)
    for y in np.arange(run.top, min(FINE, run.foot), 3 * MM):
        s.claim(run.path[int(y)], y, 1.9 * MM)


def rain_on_glass():
    s, ways = Sheet(), lanes()
    # Most of the pane is only covered with still drops. A few runs stand in it,
    # far apart and none like the next: more of them read as a curtain of beads.
    for k in STANDING:
        ways[k].load = ways[k].load * np.clip(.75 + .75 * wander(FINE, 38 * MM, 900 + k), .12, 1.7)
        fill(s, ways[k])
    # Beads that hang in the gasket all the way round.
    lip = (PANE[0] / 2 - OPEN) * 1000 * MM
    far = FINE - lip

    def seam(place, gap, sizes, sag, full):
        at, thick = lip + rng.uniform(0, gap) * MM, np.clip(.5 + .42 * wander(FINE, 22 * MM, int(gap * 100) + full), .06, 1.)
        while at < far:
            k = thick[int(at)]
            r = (sizes[0] + (sizes[1] - sizes[0]) * rng.random() * k**.7) * MM
            x, y = place(at, r)
            s.drop(x, y, r, sag=sag, tall=rng.uniform(.95, 1.35), wet=rng.uniform(30, 60), merge=.3)
            s.claim(x, y, r * 1.1)
            at += 1.8 * r + rng.exponential(gap / k) * MM

    seam(lambda a, r: (a, lip + rng.uniform(.0, .95) * r), 4.2, (.7, 2.7), .9, 1)
    seam(lambda a, r: (lip + rng.uniform(-.1, .7) * r, a), 6.8, (.5, 2.0), .4, 2)
    seam(lambda a, r: (far - rng.uniform(-.1, .7) * r, a), 7.4, (.5, 2.0), .4, 3)
    seam(lambda a, r: (a, far - rng.uniform(.1, .9) * r), 1.6, (.8, 2.9), .2, 4)
    seam(lambda a, r: (a, far - rng.uniform(1., 3.8) * r), 9., (.7, 2.0), .5, 5)
    # Broad strokes where something large went down a moment ago.
    for k in range(11):
        y = np.arange(rng.uniform(-.2, .62) * FINE, FINE, 4 * MM)
        y = y[(y >= 0) & (y < y[0] + rng.uniform(.18, .75) * FINE)]
        x = rng.random() * FINE + wander(FINE, 60 * MM, 700 + k)[y.astype(int)] * rng.uniform(1., 5.) * MM
        for a, b in zip(x, y):
            s.claim(a, b, rng.uniform(3.4, 4.4) * MM * (1 + k % 3 * .55))
    # Loose drops, large ones first. Small ones keep clear of their neighbours,
    # and there are fewer of them where water keeps sweeping the glass. A flat
    # one hardly bends the light, so no two are equally bright.
    stays = patches()
    for n, lo, hi, clear, sag, flat, even in ((70, 2.2, 3.5, 1.5, 1., 40, .50), (600, 1.25, 2.3, 1.7, .85, 25, .40), (2600, .75, 1.25, 1.35, .6, 22, .3), (8200, .34, .75, 1.16, .3, 18, .1)):
        done = tries = 0
        while done < n and tries < n * 24:
            tries += 1
            x, y = rng.random(2) * FINE
            r = (lo + (hi - lo) * rng.random()**1.8) * MM
            if rng.random() < even + (1 - even) * stays[int(y) * 256 // FINE, int(x) * 256 // FINE] and s.free(x, y, r * clear):
                tall = 1 + (.55 * rng.random()**2 if r > 1.2 * MM else .16 * rng.random())
                s.drop(x, y, r, sag=sag, tall=tall, wet=flat + (59 - flat) * rng.random()**1.35)
                s.claim(x, y, r * clear)
                done += 1
                if r > 1.3 * MM and rng.random() < .35:
                    a, q = rng.uniform(0, 6.28), r * rng.uniform(.45, .85)
                    s.drop(x + np.cos(a) * r * 1.05, y + np.sin(a) * r * 1.05, q, sag=.4, wet=46, merge=.45)
                    s.claim(x + np.cos(a) * r, y + np.sin(a) * r, q * 1.1)
    # A gust tears some of them out sideways before they fall apart.
    for _ in range(70):
        x, y = rng.random(2) * FINE
        n, a, w = rng.uniform(4, 15) * MM, rng.choice([-1, 1], p=[.7, .3]) * rng.uniform(.25, 1.05), rng.uniform(.28, .62) * MM
        if s.free(x, y, 3 * MM) and rng.random() < stays[int(y) * 256 // FINE, int(x) * 256 // FINE] + .2:
            for t in np.arange(0, 1, .7 * w / n):
                q = w * (.55 + .75 * t) * (1 + .25 * np.sin(t * 19 + x))
                s.drop(x + np.sin(a) * n * t, y + np.cos(a) * n * t + 1.5 * MM * t * t, q, wet=40, merge=.35)
            s.claim(x + np.sin(a) * n * .5, y + np.cos(a) * n * .5, n * .5)
    # Spray too fine to run.
    x, y, r = rng.random(52000) * FINE, rng.random(52000) * FINE, (.13 + .22 * rng.random(52000)**2) * MM
    for a, b, c in zip(x, y, r):
        if not s.taken[min(int(b / 8), FINE // 8 - 1), min(int(a / 8), FINE // 8 - 1)] and rng.random() < .25 + stays[int(b) * 256 // FINE, int(a) * 256 // FINE]:
            s.drop(a, b, c, wet=rng.uniform(26, 50))
    return s.h, np.array([run.path for run in ways])


def film():
    """A thin sheet draining over the glass between the drops. Surface tension
    irons out anything narrower than a few millimetres."""
    n = 1024
    r = np.random.default_rng(77)
    layers = [(gaussian_filter(r.standard_normal((n, n)), size, mode='wrap'), k) for size, k in (((150, 6.5), 1.), ((60, 3.6), .42), ((26, 12), .8))]
    f = sum(a / a.std() * k for a, k in layers)
    yy, xx = np.mgrid[:n, :n]
    walk = wander(n, 40, 78) * 3.2 + wander(n, 14, 79) * .8
    f = map_coordinates(f, [yy, (xx + walk[:, None]) % n], order=1, mode='grid-wrap')
    return zoom(f, FINE / n, order=1).astype('f4')


def lens(sx, sy):
    """What a slope of the water shows: the share seen straight through and the
    share of open sky. threshold.gdshader reads its running drops the same way."""
    t = np.hypot(sx, sy)
    sin = t / np.sqrt(1 + t * t)
    inside = 1.333 * sin < 1                            # beyond that nothing leaves the drop
    out = np.minimum(1.333 * sin, 1.)
    k = np.tan(np.minimum(np.arcsin(out) - np.arcsin(sin), 1.2)) / np.maximum(t, 1e-5)
    ex, ey = k * sx, k * sy                             # the way the light came, up is positive
    ci, co = np.sqrt(1 - sin * sin), np.sqrt(1 - out * out)
    rs, rp = ((1.333 * ci - co) / (1.333 * ci + co))**2, ((ci - 1.333 * co) / (ci + 1.333 * co))**2
    keep = np.where(inside, 1 - .5 * (rs + rp), 0)
    above = np.where(ey > 0, 1 + 1.6 * fade(.02, .50, ey), np.exp(np.minimum(ey, 0) * 7.)) * (1 - .70 * fade(.10, .60, abs(ex)))
    # Out to the sides lies the dark yard, and high up the lit break in the
    # cloud. Every drop carries a picture of it.
    above += 13. * np.exp(-((ex - .05) / .21)**2 - ((ey - .36) / .15)**2)
    straight = np.exp(-(ex * ex + ey * ey) / .17**2) * np.minimum(above, 1)
    return straight * keep, np.maximum(above - straight, 0) * keep


def water():
    h, paths = rain_on_glass()
    gy, gx = np.gradient(gaussian_filter(h, .7))
    fy, fx = np.gradient(film())
    sx, sy = gx + fx * .55, -(gy + fy * .55)
    through, sky = lens(sx, sy)
    # Water stands on the lower gasket and creeps along the other three.
    y, x = np.mgrid[:FINE, :FINE].astype('f4') / MM / 1000.
    x -= PANE[0] / 2
    y -= PANE[1] / 2

    def ragged(seed, lo, hi):
        r = wander(FINE, 26 * MM, seed) * .55 + wander(FINE, 7 * MM, seed + 1) * .55 + wander(FINE, 2.2 * MM, seed + 2) * .45
        return lo + (hi - lo) * fade(-1.1, 1.3, r)

    bed = ragged(400, .0016, .0046)[None, :]
    pool = np.exp(-((OPEN - y - .0007 - bed * .60) / (bed * .40))**2) * ragged(410, .25, 1.)[None, :]
    top = np.exp(-((y + OPEN - .0008) / .0009)**2) * ragged(420, .0, .8)[None, :]
    left = np.exp(-((x + OPEN - .0007) / .0008)**2) * ragged(430, .0, .7)[:, None]
    right = np.exp(-((OPEN - x - .0007) / .0008)**2) * ragged(440, .0, .7)[:, None]
    near = np.minimum(np.minimum(x + OPEN, OPEN - x), np.minimum(y + OPEN, OPEN - y))
    seat = np.exp(-np.maximum(near, 0) / .0044) * (.55 + .45 * np.maximum(ragged(450, 0, 1)[None, :], ragged(460, 0, 1)[:, None]))
    sky += 9. * pool + .50 * np.maximum(top, np.maximum(left, right)) + .16 * seat
    through *= 1 - .75 * np.clip(pool, 0, 1)
    through, sky, sx, sy = (a.reshape(FINE // 2, 2, FINE // 2, 2).mean((1, 3)) for a in (through, sky, sx, sy))
    pack('pane_beads', .5 + sx / 3., .5 + sy / 3., through, sky / 8.)
    tracks(paths)


def tracks(paths):
    """The way to the nearest track. Heavy drops keep running down these."""
    n = 1024
    k = FINE // n
    r = np.random.default_rng(3)
    off = np.arange(n)[None, None, :] + .5 - (paths[:, k // 2::k] / k)[:, :, None]
    i = np.abs(off).argmin(0)
    millimetres = np.take_along_axis(off, i[None], 0)[0] * PANE[0] * 1000. / n
    number = ((r.permutation(len(paths)) + .5) / len(paths))[i]
    lag = np.array([gaussian_filter(r.standard_normal(n), 46, mode='reflect') for _ in paths])
    lag /= abs(lag).max(1, keepdims=True)
    lag = np.take_along_axis(lag[:, :, None] * np.ones((1, 1, n)), i[None], 0)[0]
    q = np.random.default_rng(8)
    blot = [gaussian_filter(q.standard_normal((n, n)), size) for size in (3.2, 11.)]
    pack('pane_runs', .5 + millimetres / 24., .5 + .5 * lag, number, .5 + .20 * blot[0] / blot[0].std() + .13 * blot[1] / blot[1].std())


# The storm

def octaves(seed, cells, count, squash=1.):
    r = np.random.default_rng(seed)
    out, a = np.zeros((PLATE, PLATE)), 1.
    for k in range(count):
        s = PLATE / (cells * 2**k) * .42
        g = gaussian_filter(r.standard_normal((PLATE, PLATE)), (s * squash, s), mode='wrap')
        out += a * g / g.std()
        a *= .52
    return out / out.std()


def folded(f, dx, dy):
    y, x = np.mgrid[:PLATE, :PLATE]
    return map_coordinates(f, [(y + dy) % PLATE, (x + dx) % PLATE], order=1, mode='grid-wrap')


def clouds():
    """Low cloud torn by wind, brightest above the shoulder of whoever stands there."""
    y, x = np.mgrid[:PLATE, :PLATE]
    u, v = ((x + .5) / PLATE - .5) * SPAN / PANE[0] + .5, ((y + .5) / PLATE - .5) * SPAN / PANE[1] + .5
    a, b = octaves(5, 2.6, 5, .72), octaves(6, 2.6, 5, .72)
    c, d = octaves(7, 3.4, 6, .70), octaves(12, 7.5, 5, .75)
    m = folded(folded(c, a * 34, b * 24), octaves(8, 3.6, 4) * 17, octaves(9, 3.6, 4) * 13)
    f = 1 - abs(folded(d, a * 52 + b * 12, b * 34)) / 2.2       # billows, creased between

    def glow(cu, cv, ru, rv):
        return np.exp(-(((u - cu) / ru)**2 + ((v - cv) / rv)**2))

    calm = .058 + .74 * glow(.70, -.04, .27, .27) + .13 * glow(.57, .30, .27, .22) + .19 * glow(.31, .45, .24, .24)
    calm += .12 * glow(.93, .64, .18, .30) + .05 * glow(.05, .62, .25, .30) - .034 * glow(.05, -.05, .38, .34)
    # Nothing dark hangs where a head might be taken for one.
    torn = m + .62 * f + 1.5 * glow(.60, .46, .24, .26)
    calm = .84 * (1 - np.exp(-gaussian_filter(calm * (.26 + 1.50 * fade(-1.5, 1.8, torn - .32)), 3.0) / .64))
    lit = (.13 + 1.25 * glow(.71, .06, .27, .29) + .34 * glow(.56, .34, .56, .50)) * (.20 + 1.45 * fade(-1.5, 1.9, m + .7 * f - .3 + .25 * c))
    return calm, gaussian_filter(lit, 2.4)


def leader(r, a, b, width, depth, out):
    """A stepped channel from a to b with side channels that sink away from it."""
    a, b = np.array(a, float), np.array(b, float)
    length = np.linalg.norm(b - a)
    points, step = [a, b], .098 * length
    for _ in range(max(3, int(np.log2(length / 3.2)))):
        q = [points[0]]
        for p0, p1 in zip(points, points[1:]):
            d = p1 - p0
            q += [p0 + d * r.uniform(.36, .64) + np.array([-d[1], d[0]]) / max(np.linalg.norm(d), 1e-6) * r.normal(0, step) * .72, p1]
        points, step = q, step * .54
    points = np.array(points)
    out.append((points, width))
    if depth <= 0:
        return
    way = (b - a) / length
    for _ in range(r.integers(4, 7) if depth > 1 else r.integers(1, 4)):
        i, turn = int(len(points) * r.uniform(.08, .86)), r.choice([-1, 1]) * r.uniform(.42, 1.05)
        d = np.array([way[0] * np.cos(turn) - way[1] * np.sin(turn), way[0] * np.sin(turn) + way[1] * np.cos(turn)]) * .62 + [0, .62]
        end = points[i] + d / np.linalg.norm(d) * length * r.uniform(.16, .42) * (1. if depth > 1 else .7)
        leader(r, points[i], end, width * r.uniform(.26, .52), depth - 1, out)


def stroke(seed, route):
    """One lightning channel and the glow it leaves in the cloud round it."""
    r = np.random.default_rng(seed)

    def at(u, v):
        return ((u - .5) * PANE[0] / SPAN + .5) * PLATE, ((v - .5) * PANE[1] / SPAN + .5) * PLATE

    paths, trunks = [], []
    for a, b, width, depth in route:
        trunks.append(len(paths))
        leader(r, at(*a), at(*b), width, depth, paths)
    core = np.zeros((PLATE * 2, PLATE * 2))
    for points, width in paths:
        layer = Image.new('L', (PLATE * 2, PLATE * 2))
        pen = ImageDraw.Draw(layer)
        for i, (p, q) in enumerate(zip(points * 2, points[1:] * 2)):
            f = 1 - .55 * (i / len(points))
            pen.line([tuple(p), tuple(q)], fill=int(255 * min(1, f)), width=max(1, int(round(width * 2 * (.75 + .5 * f)))))
        core = np.maximum(core, np.asarray(layer) / 255. * min(1., .34 + .66 * width / 2.))
    y, x = np.mgrid[:PLATE, :PLATE]
    core = core.reshape(PLATE, 2, PLATE, 2).mean((1, 3)) * fade(*[at(0, v)[1] for v in (-.52, -.16)], y)
    halo = 1.0 * gaussian_filter(core, 3.) + 1.5 * gaussian_filter(core, 11) + 1.6 * gaussian_filter(core, 38)
    # High up the rain round it is lit through like a shaft, which narrows on
    # the way to where the channel parts.
    shaft = np.zeros((PLATE, PLATE))
    for t, part in enumerate(trunks[:2]):
        way = paths[part][0]
        for k, (cx, cy) in zip(np.linspace(t - 1, t, 90), way[np.linspace(0, len(way) - 1, 90).astype(int)]):
            wide = 34 * (1 - max(k, 0))**1.15 + 4.
            strong = (.16 + .80 * (1 - max(k, 0))**1.1) * fade(-1., -.15, k)
            j, i = slice(max(0, int(cy - 130)), max(0, int(cy + 130))), slice(max(0, int(cx - 130)), int(cx + 130))
            shaft[j, i] = np.maximum(shaft[j, i], strong * np.exp(-(np.hypot(x[j, i] - cx, y[j, i] - cy) / wide)**1.6))
    return 1 - np.exp(-(1.35 * core + .40 * halo + gaussian_filter(shaft, 3)))


def storm():
    calm, lit = clouds()
    pack('pane_storm', np.clip(calm, 0, 1)**.5, np.clip(lit / 2.2, 0, 1)**.5,
        stroke(23, [((.44, -.50), (.62, -.08), 3.8, 1), ((.62, -.08), (.80, .205), 3.4, 2), ((.80, .205), (1.10, .37), 2.1, 1), ((.80, .205), (.845, .47), 1.7, 1)]),
        stroke(41, [((1.02, -.50), (.90, -.08), 3.8, 1), ((.90, -.08), (.765, .17), 3.2, 2), ((.765, .17), (.845, .38), 2.0, 1), ((.765, .17), (.60, .285), 1.5, 1)]))


def rain(w=512, h=1024):
    r = np.random.default_rng(11)

    def layer(count, wide, lo, hi, strong):
        f = np.zeros((h, w))
        for _ in range(count):
            x, y, length = r.random() * w, r.random() * h, r.uniform(lo, hi)
            a, s = strong * r.uniform(.25, 1.)**1.5, wide * r.uniform(.7, 1.35)
            xs, ys = np.arange(int(x - 4 * s - 1), int(x + 4 * s + 2)), np.arange(int(y), int(y + length) + 1)
            f[np.ix_(ys % h, xs % w)] += a * (np.sin(np.pi * np.clip((ys - y) / length, 0, 1))**.55)[:, None] * np.exp(-.5 * ((xs - x) / s)**2)
        return f

    far, middle, near = layer(1500, .62, 46, 130, .75), layer(420, .95, 120, 300, .9), layer(85, 2.1, 420, 860, .62)
    ripple = gaussian_filter(r.standard_normal((h, w)), (15, 3.4), mode='wrap')
    pack('pane_rain', far, middle, near, .5 + .2 * ripple / ripple.std())


if __name__ == '__main__':
    water()
    storm()
    rain()
