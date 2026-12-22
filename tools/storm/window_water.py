"""Rain on the office windows, drop by drop.

    python tools/storm/window_water.py           # about a minute

Requires NumPy, Pillow and SciPy. No photograph enters the maps. They are

    game/storm/pane_water.png   mean slope of the water, share of the glass it covers, spread of its slope
    game/storm/pane_runs.png    nearest track and its number, water out of focus: drops, threads

One light of glass, 1.37 m each way, is rained on until heavy drops begin to run
off. What touches runs together, a heavy one lets go, takes along what is
in its way and leaves beads behind. Then the runs of the last quarter of an
hour are laid over it, the oldest first. The plate wraps sideways, so every
light in the building shows another part of it. The water is drawn as caps and
ridges six times finer than a millimetre and kept as slopes with their spread,
which is all that glass.gdshader has to know to say which way the yard is seen
through it and where a lamp glints.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, zoom

OUTPUT = Path(__file__).resolve().parents[2] / 'game/storm'
WIDE = HIGH = 1365.333          # millimetres. The panes stretch the height a little.
SIDE = 2048                     # texels of the plate each way
FINE = 8192
Q = FINE / WIDE                 # fine texels to a millimetre
CAP = .60                       # volume of a cap over its radius cubed, on glass like this
CELL = 6.6
LANES = 23                      # glass.gdshader counts on it
RUNS = 84
PUPIL = 7.                      # an eye on the horizon spreads each drop over this


def fade(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def wander(n, scale, seed, mode='reflect'):
    g = gaussian_filter1d(np.random.default_rng(seed).standard_normal(n), scale, mode=mode)
    return g / g.std()


class Glass:
    def __init__(self, seed):
        self.r = random.Random(seed)
        n = np.random.default_rng(seed)
        self.x, self.y, self.v, self.lobes, self.tail, self.tall, self.spare = [], [], [], [], [], [], []
        self.where = 0
        self.cols, self.rows = int(WIDE // CELL), int(HIGH // CELL) + 1
        self.cell = WIDE / self.cols
        self.cells = [set() for _ in range(self.cols * self.rows)]
        self.clock = 0
        # How well a drop holds on, place by place: dirt, and old wiping.
        shape = int(HIGH / 12) + 2, self.cols
        a, b = (gaussian_filter(n.standard_normal(shape), s, mode='wrap') for s in ((3.4, 2.), .7))
        self.grip = np.clip(1 + .15 * a / a.std() + .07 * b / b.std(), .62, 1.5)
        # Gusts wet one part of the glass and spare another. The eave keeps some off the top.
        a, b = (gaussian_filter(n.standard_normal(shape), s, mode=('reflect', 'wrap')) for s in ((13., 8.5), (4.5, 3.)))
        down = np.arange(shape[0])[:, None] * 12. / 260.
        self.gust = np.clip(.40 * np.exp(.95 * a / a.std() + .45 * b / b.std()), .035, 1.) * (.30 + .70 * np.minimum(1., down))
        self.threads = []

    def hold(self, x, y):
        return self.grip[min(self.grip.shape[0] - 1, int(max(0, y) / 12)), int(x / self.cell) % self.cols]

    def spared(self, x, y):
        return self.r.random() > self.gust[min(self.gust.shape[0] - 1, int(y / 12)), int(x / self.cell) % self.cols]

    def put(self, x, y, v, lobes=(), tail=None):
        x %= WIDE
        if self.spare:
            i = self.spare.pop()
            self.x[i], self.y[i], self.v[i], self.lobes[i], self.tail[i] = x, y, v, list(lobes), tail
        else:
            i = len(self.x)
            for a, b in zip((self.x, self.y, self.v, self.lobes, self.tail, self.tall), (x, y, v, list(lobes), tail, 0.)):
                a.append(b)
        self.tall[i] = 0.
        self.where = i
        self.cells[int(y // CELL) * self.cols + int(x / self.cell) % self.cols].add(i)

    def take(self, i):
        self.cells[int(self.y[i] // CELL) * self.cols + int(self.x[i] / self.cell) % self.cols].discard(i)
        self.v[i] = 0.
        self.spare.append(i)

    def touching(self, x, y, r, slack=0.):
        """Whatever a drop there would run into, and how far off it is sideways."""
        out = []
        ci, cj = int((x % WIDE) / self.cell), int(y // CELL)
        X, Y, V = self.x, self.y, self.v
        for j in range(max(0, cj - 1), min(self.rows, cj + 2)):
            for i in (ci - 1, ci, ci + 1):
                for k in self.cells[j * self.cols + i % self.cols]:
                    dx = (X[k] - x + WIDE * .5) % WIDE - WIDE * .5
                    dy = Y[k] - y
                    q = r + (V[k] / CAP)**.33333 + slack
                    if dx * dx + dy * dy < q * q:
                        out.append((k, dx, dy))
        return out

    def land(self, x, y, v):
        """Something arrives. It joins whatever it touches."""
        lobes, tail = [], None
        for _ in range(4):
            r = (v / CAP)**.33333
            near = self.touching(x, y, r * .92)
            if not near:
                break
            for k, dx, dy in near:
                q = self.v[k]
                a = (q / CAP)**.33333
                # The contact line still holds on where each of them stood.
                if min(r, a) > .45:
                    lobes.append((x + dx, y + dy, a) if q < v else (x, y, r))
                    lobes += self.lobes[k][-2:]
                if q > v and self.tail[k]:
                    tail = self.tail[k]
                t = q / (v + q)
                t = t * t * (3 - 2 * t)
                x, y, v = x + dx * t, y + dy * t, v + q
                self.take(k)
                r = (v / CAP)**.33333
        if r > 2.45 * self.hold(x, y):
            self.slide(x, y, v)
        else:
            self.put(x, y, v, lobes[-3:], tail)

    def slide(self, x, y, v):
        R = self.r
        lean, left, since, step = R.gauss(0, .05), 0., 0., .9
        stop, film = R.uniform(1.15, 1.85), R.uniform(.010, .030)
        path = [(x, y)]
        while True:
            r = (v / CAP)**.33333
            # It feels its way: straight down, unless something wet is beside it.
            lean += R.gauss(0, .055) - lean * .06
            pull = 0.
            for k, dx, dy in self.touching(x, y + r * 1.1, r * .75, .4):
                a = (self.v[k] / CAP)**.33333
                pull += math.copysign(min(.35, abs(dx) / r), dx) * .30
                if dx * dx + (dy + r * 1.1)**2 < (r * .9 + a * .8)**2:
                    v += self.v[k]
                    self.take(k)
            a = lean + max(-.6, min(.6, pull))
            x += math.sin(a) * step
            y += math.cos(a) * step
            path.append((x, y))
            lost = film * r * r * .55 * step
            v -= lost
            left += lost
            since += step
            size = R.uniform(.20, .64) * r
            if left > CAP * size**3 and since > r * R.uniform(.8, 3.4):
                left -= CAP * size**3
                since = 0.
                up = y - r * R.uniform(1.25, 1.7)
                if up > 0:
                    self.put(x + R.gauss(0, .22 * r), up, CAP * size**3)
            if y > HIGH - .5:
                return
            r = (v / CAP)**.33333
            if r < stop * self.hold(x, y):
                for k, _, _ in self.touching(x, y, r * .92):
                    v += self.v[k]
                    self.take(k)
                self.put(x, y, v, [(x, y - r * .9, r * .72)], (self.clock, path[-140:]))
                return

    def sweep(self, path, y0, y1, reach):
        """Clear the glass along a path. What hung there went down with the rest."""
        for y in np.arange(max(1., y0), min(HIGH - 1, y1), 1.6):
            for k, _, _ in self.touching(float(path(y)), float(y), reach):
                self.take(k)

    def bead(self, x, y, r, tall=1.):
        if 0 < y < HIGH - .2:
            self.put(float(x), float(y), CAP * r**3, (), None)
            self.tall[self.where] = tall

    def trail(self, path, top, foot, load, age, seed):
        """What one run has left on the glass. At first it is a thread. That
        breaks into beads of its own width, and later rain picks those off."""
        R = np.random.default_rng(seed)
        w = 1.3 * load
        self.sweep(path, top, foot, w * 1.5)
        y = top
        # Water stays in one piece where the run was slow, most of all near its foot.
        while y < foot:
            left = foot - y
            n = min(left, R.uniform(14, 95))
            whole = math.exp(-2.2 * age) * (.40 + .60 * math.exp(-left / 260.))
            if R.random() < whole:
                self.threads.append((path, y, y + n, w * R.uniform(.44, .80), R.uniform(20, 31)))
                y += n
                self.bead(path(y), y, w * R.uniform(.9, 1.35), R.uniform(1.2, 1.9))
                y += w * 2 + R.exponential(5.)
                continue
            size, pitch, end = w * R.uniform(.45, 1.02), R.uniform(1.7, 4.4) * (1 + 1.1 * age), y + n
            while y < min(end, foot):
                r = float(np.clip(size * R.lognormal(0, .32), .22, 2.1))
                if R.random() < 1 - .45 * age:
                    self.bead(path(y) + R.normal(0, .24), y, r, R.uniform(1., 1.35) if r < 1 else R.uniform(1.1, 2.0))
                y += r * .9 + size * pitch * R.uniform(.35, 1.15)
            y += R.exponential(3.) + (R.uniform(12, 70) if R.random() < .16 else 0)
        if foot < HIGH - 4:
            # Where it ran dry a last one hangs on.
            r = R.uniform(1.5, 2.35) * load**.4
            if age < .5:
                self.threads.append((path, foot - R.uniform(18, 80), foot, r * R.uniform(.30, .5), 27.))
            self.bead(path(foot), foot, r, R.uniform(1.15, 1.75))

    def rain(self, count):
        R = self.r
        for _ in range(count):
            self.clock += 1
            u, x = R.random(), R.uniform(0, WIDE)
            if u < .10:
                # Splashes from the sill.
                y = HIGH - 1 - R.expovariate(1 / 48.)
                if y > 1:
                    self.land(x, y, CAP * R.uniform(.2, .6)**3)
            else:
                y = R.uniform(1, HIGH - 1)
                if not self.spared(x, y):
                    self.land(x, y, CAP * min(2., .47 * math.exp(R.gauss(0, .52)) + .12)**3)

    def standing(self):
        return [(self.x[k], self.y[k], (self.v[k] / CAP)**.33333, self.lobes[k], self.tail[k], self.tall[k]) for k in range(len(self.x)) if self.v[k] > 0]

    def seam(self, seed):
        """Beads that hang under the head of the frame, thick in places and gone in others."""
        R = np.random.default_rng(seed)
        thick = fade(-1.1, 1.5, wander(int(WIDE), 38, seed + 1, 'wrap') + .5 * wander(int(WIDE), 9, seed + 2, 'wrap'))
        x = 0.
        while x < WIDE:
            k = float(thick[int(x)])
            r = .45 + 1.5 * k * R.random()**1.6
            if R.random() < .25 + .75 * k:
                self.bead(x, r * R.uniform(.1, 1.) + (R.uniform(0, 7) if R.random() < .3 * k else 0), r, R.uniform(.9, 1.5))
            x += r * R.uniform(1.1, 2.) + R.exponential(3.2 / (.12 + k))


# The shape of it

class Relief:
    """Height of the water in millimetres, six times finer than one."""

    def __init__(self, seed):
        self.h = np.zeros((FINE, FINE), 'f4')
        self.ridge = np.zeros((FINE // 8, FINE // 8), 'f4')
        self.r = np.random.default_rng(seed)

    def window(self, x, y, nx, ny):
        i, j = int(x * Q), int(y * Q)
        y0, y1 = max(0, j - ny), min(FINE, j + ny + 1)
        cols = np.arange(i - nx, i + nx + 1)
        return y0, y1, cols % FINE, cols

    def cap(self, x, y, r, wet, tall=1., sag=0., rough=True, merge=0.):
        """A heavy drop hangs into its lower edge. 'wet' is the contact angle."""
        n = int(r * Q * 1.35) + 2, int(r * Q * 1.4 * tall) + 2
        y0, y1, cols, at = self.window(x, y, *n)
        if y0 >= y1:
            return
        u = (at[None, :] + .5 - x * Q) / (r * Q)
        v = (np.arange(y0, y1)[:, None] + .5 - y * Q) / (r * Q * tall)
        if sag:
            u = u / (1 + .14 * sag * v - .07 * sag * v * v)
        p = u * u + v * v
        low = v / np.maximum(np.sqrt(p), 1e-3)
        if rough:
            a, q = np.arctan2(v, u), self.r.random(3) * 6.283
            p = p / (1 + .05 * np.cos(2 * a + q[0]) + .035 * np.cos(3 * a + q[1]) + .02 * np.cos(5 * a + q[2]))**2
        t = np.radians(np.clip(wet + sag * (12 * low - 3), 12, 68))
        s = 1 / np.sin(t)
        h = r * (np.sqrt(np.maximum(s * s - p, 0)) - 1 / np.tan(t))
        h[p > 1] = 0
        part = self.h[y0:y1, cols]
        if merge:
            k = merge * r
            d = np.clip(.5 + .5 * (h - part) / k, 0, 1)
            part = np.where((h > 0) | (part > 0), part * (1 - d) + h * d + k * d * (1 - d) * ((h > 0) & (part > 0)), part)
        else:
            part = np.maximum(part, h)
        self.h[y0:y1, cols] = part

    def thread(self, xs, ys, halves, wet):
        """Water that has not broken up yet: a low ridge along a path."""
        y = np.arange(int(max(0, ys[0]) * Q), int(min(HIGH - .01, ys[-1]) * Q))
        x, w = np.interp(y / Q, ys, xs) * Q, np.interp(y / Q, ys, halves) * Q
        # Where it leans it does not draw a lamp out into an upright line.
        plumb = 1 - fade(.14, .42, abs(gaussian_filter1d(np.gradient(x), 4 * Q))) if len(y) > 1 else np.ones(len(y))
        t = np.radians(wet)
        for j, a, q, k in zip(y, x, w, plumb):
            if q < .7:
                continue
            i = np.arange(int(a - q - 1), int(a + q + 2))
            p = (i + .5 - a) / q
            s = 1 / math.sin(t)
            h = q / Q * (np.sqrt(np.maximum(s * s - p * p, 0)) - 1 / math.tan(t))
            h[abs(p) >= 1] = 0
            self.h[j, i % FINE] = np.maximum(self.h[j, i % FINE], h)
            self.ridge[j // 8, (i // 8) % (FINE // 8)] = k


def draw(glass, seed):
    s, R = Relief(seed), np.random.default_rng(seed + 1)
    for path, y0, y1, w, wet in glass.threads:
        ys = np.arange(max(0., y0), min(HIGH, y1) + 1, 1.)
        k = np.clip((ys - y0) / (y1 - y0), 0, 1)
        swell = (.55 + .45 * k**1.5) * (1 + .15 * np.sin(k * (y1 - y0) * .23 + y0) + .10 * np.sin(k * (y1 - y0) * .61 + y0 * .7))
        s.thread(path(ys), ys, w * swell * np.sqrt(np.clip(k * 9, 0, 1)), wet)
    drops = sorted(glass.standing(), key=lambda d: d[2])
    for x, y, r, lobes, tail, tall in drops:
        if r < .8:
            s.cap(x, y, r, R.uniform(18, 42), tall=max(1., tall), rough=r > .4)
            continue
        big = min(1., (r - .8) / 1.4)
        if tail:
            # The way it came is still wet for a hand's breadth or two.
            age = (glass.clock - tail[0]) / 30000.
            n = R.uniform(30, 125) * math.exp(-1.1 * age)
            path = [p for p in tail[1] if p[1] > y - n]
            if len(path) > 6:
                px, py = np.array(path).T
                k = np.linspace(0, 1, len(path))
                s.thread(px, py, r * R.uniform(.30, .52) * (.35 + .65 * k**1.4) * (1 + .12 * np.sin(k * 31 + x)), R.uniform(24, 36))
        s.cap(x, y, r / max(1., tall)**.33, R.uniform(28, 46), tall=tall or 1 + big * R.uniform(.05, .6), sag=big, merge=.3 if tail or tall else 0)
        for a, b, c in lobes:
            s.cap(a, b, c * .85, 38, merge=.35)
    # What stands on the lower bead, and creeps up where dirt lets it.
    y = np.arange(FINE) / Q
    bed = 2.2 + 1.5 * fade(-1, 1.6, wander(FINE, 30 * Q, seed + 5, 'wrap')) + .7 * wander(FINE, 5 * Q, seed + 6, 'wrap').clip(-1, 1)
    n = int(12 * Q)
    up = (HIGH - y[-n:])[:, None]
    s.h[-n:] = np.maximum(s.h[-n:], (1.5 * np.sqrt(np.clip(1 - up / bed[None], 0, 1))).astype('f4'))
    return s


def ways(count, seed, loose):
    """Ways down the glass at uneven distances, as functions of the height."""
    R = np.random.default_rng(seed)
    n = int(HIGH) + 2
    y = np.arange(n)
    gaps = np.maximum(R.lognormal(0, loose, count), .25)
    out = []
    for k, u in enumerate(np.cumsum(gaps) / gaps.sum()):
        path = u * WIDE + wander(n, 95, seed + 300 + k) * R.uniform(.5, 7.) + wander(n, 24, seed + 100 + k) * R.uniform(.2, 1.5) + wander(n, 6, seed + 200 + k) * .22
        for _ in range(R.poisson(3.)):
            at = R.uniform(.03, .96) * HIGH
            path += R.choice([-1, 1]) * R.uniform(1., 6.) * fade(at, at + R.uniform(5, 18), y)
        out.append(lambda at, p=path: np.interp(at, y, p))
    return out


def tracks(seed):
    """Paths that heavy drops keep taking."""
    n = SIDE // 2
    y, x = np.arange(n) * HIGH / n, (np.arange(n) + .5) * WIDE / n
    paths = np.array([path(y) for path in ways(LANES, seed, .55)])
    off = (x[None, None, :] - paths[:, :, None] + WIDE / 2) % WIDE - WIDE / 2
    i = abs(off).argmin(0)
    way = np.take_along_axis(off, i[None], 0)[0]
    number = np.random.default_rng(seed + 1).permutation(LANES)[i]
    # The side is kept with the number, so that neither is mistaken where two texels blend.
    return np.clip(abs(way) / 16., 0, 1), (number + .25 + .5 * (way > 0)) / LANES


def disc(a, r):
    """Every point spread evenly over a round pupil. The plate wraps sideways."""
    n = int(math.ceil(r)) + 1
    yy, xx = np.mgrid[-n:n + 1, -n:n + 1]
    k = np.clip(r + .5 - np.hypot(yy, xx), 0, 1)
    k /= k.sum()
    p = np.pad(np.pad(a, ((0, 0), (n, n)), 'wrap'), ((n, n), (0, 0)), 'edge')
    size = p.shape
    f = np.fft.irfft2(np.fft.rfft2(p) * np.fft.rfft2(np.roll(np.pad(k, ((0, size[0] - 2 * n - 1), (0, size[1] - 2 * n - 1))), (-n, -n), (0, 1))), size)
    return f[n:-n, n:-n]


def pack(name, *channels):
    rgba = np.dstack([np.clip(255 * c + .5, 0, 255).astype('u1') for c in channels])
    Image.fromarray(rgba).save(OUTPUT / f'{name}.png', compress_level=9)
    print(f'{name} {rgba.shape[1]}x{rgba.shape[0]}, {(OUTPUT / f"{name}.png").stat().st_size // 1024} kB', flush=True)


def main():
    glass = Glass(11)
    # It starts out wet. Much more rain than this evens out what the gusts have spared.
    for _ in range(90000):
        x, y = glass.r.uniform(0, WIDE), glass.r.uniform(1, HIGH - 1)
        if not glass.spared(x, y):
            glass.land(x, y, CAP * min(2., .55 * math.exp(glass.r.gauss(0, .5)))**3)
    glass.rain(80000)
    print(f'{len(glass.x) - len(glass.spare)} drops', flush=True)
    R = np.random.default_rng(3)
    routes = ways(RUNS, 60, .95)
    for k, i in enumerate(R.permutation(RUNS)):
        top = 0. if R.random() < .55 else HIGH * R.uniform(.03, .7)
        foot = HIGH if R.random() < .35 else min(HIGH, top + HIGH * R.uniform(.08, .75))
        load = float(np.clip(R.lognormal(-.10, .46), .42, 2.1))
        way, other = routes[i], routes[(i + 1) % RUNS]
        at = R.uniform(.35, .9) * foot
        if i + 1 < RUNS and top < at - 90 and load < 1.2 and other(at) - way(at) < 46:
            # It finds the wet way beside it and goes on in that.
            foot = at
            way = lambda y, a=way, b=other, d=R.uniform(16, 70): a(y) + (b(y) - a(y)) * fade(at - d, at, y)
        glass.trail(way, top, foot, load, 1 - (k + 1) / RUNS, 1000 + i)
        if k % 6 == 0:
            glass.rain(900)
    glass.seam(70)
    s = draw(glass, 5)
    k = FINE // SIDE
    maps = np.zeros((4, SIDE, SIDE), 'f4')
    for j in range(0, FINE, 512):
        part = s.h[max(0, j - 1):j + 513]
        gy, gx = np.gradient(np.pad(part, ((0, 0), (1, 1)), 'wrap'))
        a = 1 if j else 0
        gx, gy = gx[a:a + 512, 1:-1] * Q, -gy[a:a + 512, 1:-1] * Q
        wet = (part[a:a + 512] > 0).astype('f4')
        for m, c in zip(maps, (gx, gy, wet, gy * gy)):
            m[j // k:(j + 512) // k] = c.reshape(512 // k, k, SIDE, k).mean((1, 3))
    pack('pane_water', .5 + maps[0] * .5, .5 + maps[1] * .5, maps[2], maps[3])
    n = SIDE // 2
    cover = maps[2].reshape(n, 2, n, 2).mean((1, 3))
    ridge = zoom(s.ridge, n / s.ridge.shape[0], order=1) if s.ridge.shape[0] != n else s.ridge
    ridge = np.clip(gaussian_filter(ridge, .6, mode=('nearest', 'wrap')) * 1.6, 0, 1)
    size = PUPIL / 2 * n / WIDE
    pack('pane_runs', *tracks(21), disc(cover * (1 - ridge), size) * 1.6, disc(cover * ridge, size) * 1.6)


if __name__ == '__main__':
    main()
