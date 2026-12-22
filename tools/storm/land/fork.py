"""Draw two strokes to the ground into land_fork.webp.

A channel bends at every scale by about the same angle, so it is laid by halving
its length over and over and pushing the middle aside. Branches leave it
downwards, carry a small part of its light and lose it towards their ends. One
sheet covers .6 rad across and .6 rad up from just below the horizon.

Red and blue hold the two channels, green and alpha the glow of each in the
wet air. All of them are square roots. night_cloud.gdshaderinc reads them.

  python fork.py [--out DIR]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[3]/"game"/"storm"
SIZE = 1024
PER_RAD = SIZE/.6
FOOT = -.02				# elevation of the last row


def row(up):
    return SIZE-(up-FOOT)*PER_RAD


def bend(rng, a, b, rough, least=2.2):
    """A crooked way from a to b."""
    path = [np.array(a, float), np.array(b, float)]
    while np.hypot(*(path[1]-path[0])) > least:
        out = [path[0]]
        for p, q in zip(path, path[1:]):
            d = q-p
            push = np.clip(rng.normal(0., rough), -2.1*rough, 2.1*rough)
            m = p+d*rng.uniform(.38, .62)+np.array([-d[1], d[0]])*push
            out += [m, q]
        path = out
    return np.array(path)


def wander(rng, n, scale):
    """Slow variation along a channel, about 1."""
    x = np.arange(n)/scale
    return np.exp(sum(a*np.sin(x*f+rng.uniform(0., 6.28)) for f, a in ((.21, .22), (.53, .20), (1.3, .17), (2.9, .13))))


def stroke(rng, top, foot):
    """Lists of (path, light at each point, width)."""
    main = bend(rng, top, foot, .135)
    n = len(main)
    parts = [(main, wander(rng, n, 9.), 1.12)]

    def branch(path, light, at, side, reach, depth):
        k = int(at*(len(path)-1))
        d = path[min(k+6, len(path)-1)]-path[max(k-6, 0)]
        d /= max(np.hypot(*d), 1e-6)
        turn = np.radians(rng.uniform(22., 58.))*side
        c, s = np.cos(turn), np.sin(turn)
        way = np.array([d[0]*c-d[1]*s, d[0]*s+d[1]*c])
        # Every branch goes down in the end.
        way = way+np.array([0., rng.uniform(.10, .55)])
        way /= np.hypot(*way)
        new = bend(rng, path[k], path[k]+way*reach, .17, 2.6)
        x = np.linspace(0., 1., len(new))
        glow = light*(1.-x)**.75*wander(rng, len(new), 5.)
        parts.append((new, glow, .78 if depth else .88))
        if depth < 3 and reach > 34.:
            for _ in range(rng.poisson(1.+reach/80.)):
                x = rng.uniform(.12, .85)
                branch(new, light*rng.uniform(.3, .8)*(1.-x)**.75, x, rng.choice([-1., 1.]), reach*rng.uniform(.18, .55), depth+1)

    side = rng.choice([-1., 1.])
    for at in np.linspace(.14, .74, 11)+rng.uniform(-.03, .03, 11):
        side = -side if rng.random() < .72 else side
        branch(main, .30*np.exp(rng.normal(-.8, .7)), at, side, np.exp(rng.normal(4.8, .5)), 0)
    return parts


def draw(parts):
    layers = {}
    for path, light, width in parts:
        seg = np.hypot(*np.diff(path, axis=0).T)
        s = np.concatenate([[0.], np.cumsum(seg)])
        t = np.arange(0., s[-1], .2)
        x, y, v = np.interp(t, s, path[:, 0]), np.interp(t, s, path[:, 1]), np.interp(t, s, light)*.2
        a = layers.setdefault(width, np.zeros((SIZE, SIZE), np.float32))
        i, j = np.floor(y-.5).astype(int), np.floor(x-.5).astype(int)
        fy, fx = y-.5-i, x-.5-j
        for di, dj, w in ((0, 0, (1-fy)*(1-fx)), (0, 1, (1-fy)*fx), (1, 0, fy*(1-fx)), (1, 1, fy*fx)):
            ok = (i+di >= 0) & (i+di < SIZE) & (j+dj >= 0) & (j+dj < SIZE)
            np.add.at(a, (i[ok]+di, j[ok]+dj), (v*w)[ok])
    return sum(gaussian_filter(a, w, mode="constant")*w*np.sqrt(2.*np.pi) for w, a in layers.items())


def main():
    out = OUT
    for i, a in enumerate(sys.argv):
        if a == "--out":
            out = Path(sys.argv[i+1])
    sheet = np.zeros((SIZE, SIZE, 4))
    for k, seed in enumerate((2, 4)):
        rng = np.random.default_rng(seed)
        top, foot = rng.uniform(.38, .62)*SIZE, rng.uniform(.40, .60)*SIZE
        a = draw(stroke(rng, (top, row(.55)), (foot, row(.04))))
        # What the wet air spreads round it: near, wide, and as far as the sheet
        # goes. The hills keep the foot of the channel from doing so.
        up = np.clip(((SIZE-np.arange(SIZE))/PER_RAD+FOOT-.17)/.09, 0., 1.)
        seen = a*(up*up*(3.-2.*up))[:, None]
        glow = sum(w*gaussian_filter(np.pad(seen, 200), s)[200:-200, 200:-200]*s*2.5 for s, w in ((4., .22), (11., .17), (30., .14), (80., .13)))
        edge = np.minimum(np.arange(SIZE), np.arange(SIZE)[::-1])/(SIZE*.16)
        edge = np.clip(edge, 0., 1.)
        edge = edge*edge*(3.-2.*edge)
        print("glow up to", round(float(glow.max()), 2))
        glow *= edge[None, :]*np.where(np.arange(SIZE) < SIZE/2, edge, 1.)[:, None]
        sheet[..., 2*k] = np.sqrt(np.clip(a/1.7, 0., 1.))
        sheet[..., 2*k+1] = np.sqrt(np.clip(glow/4.4, 0., 1.))
    s = np.rint(sheet*255.).astype(np.uint8)
    s[..., [1, 3]] = np.rint(s[..., [1, 3]]/255.*127.).astype(np.uint8)*2
    s[..., 3] = np.maximum(s[..., 3], 1)
    Image.fromarray(s).save(out/"land_fork.webp", lossless=True, exact=True, quality=90, method=4)
    print("land_fork.webp", (out/"land_fork.webp").stat().st_size//1024, "KB")


if __name__ == "__main__":
    main()
