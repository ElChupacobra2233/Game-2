"""Trees, ferns and grass that a player can walk up to.

  python trees.py [--look=DIR] [--to=DIR]

Writes game/town/air/trees_sheet.png (colour, coverage), trees_form.png (slope right
and up, thickness, distance from the stalk) and trees.glb, one mesh to a plant, for
air/needles.gdshader. A spray is drawn needle by needle, seen from above with its
root at the bottom. The limbs follow the growth rules of tools/storm/land/conifers.py.
"""
import json
import struct
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = next(d for d in (*Path(__file__).resolve().parents, Path.cwd()) if (d/"game/project.godot").exists())
AIR = Path(next((a[5:] for a in sys.argv[1:] if a.startswith("--to=")), ROOT/"game/town/air"))
SIZE, SCALE, FINE = 2048, 640, 3
# Where each patch lies on the sheet, with eight pixels round it.
PLACES = {"bark_fir": (0, 0), "fir_a": (496, 0), "fir_b": (1104, 0), "bark_alder": (1712, 0), "alder_a": (496, 848), "alder_b": (1024, 848),
    "fern_a": (1552, 848), "fern_b": (1776, 848), "dead": (0, 1040), "grass_a": (496, 1472), "grass_b": (936, 1472),
    "mat": (1384, 1504), "litter": (0, 1728), "sod": (504, 1840)}
UP = np.array([0., 1., 0.])
rng = np.random.default_rng(19971115)


def unit(v): return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def soft(a, lo, hi):
    t = np.clip((a-lo)/(hi-lo), 0., 1.)
    return t*t*(3.-2.*t)


def cloud(h, w, size, stretch=(1., 1.)):
    a = ndimage.gaussian_filter(rng.normal(size=(h, w)), (size*stretch[0], size*stretch[1]), mode="wrap")
    return a/max(1e-6, a.std())


# Sprays. ---------------------------------------------------------------------

class Spray:
    """Strokes on three canvases at once. Metres, root at (0, 0), y towards the tip."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = (int(w*SCALE), int(h*SCALE))
        big = (self.px[0]*FINE, self.px[1]*FINE)
        self.colour = Image.new("RGB", big)
        self.form = Image.new("RGB", big, (128, 128, 0))
        self.out = Image.new("L", big)
        self.cover = Image.new("L", big)
        self.pens = [ImageDraw.Draw(i) for i in (self.colour, self.form, self.out, self.cover)]

    def at(self, p): return ((p[0]+self.w*.5)*SCALE*FINE, (self.h-p[1])*SCALE*FINE)

    def stroke(self, points, width, colour, slope=(0., 0.), thick=0., out=0.):
        q = [self.at(p) for p in points]
        w = max(1, int(round(width*SCALE*FINE)))
        c = tuple(int(np.clip(v, 0, 255)) for v in colour)
        f = (int(127.5+127.5*np.clip(slope[0], -1, 1)), int(127.5+127.5*np.clip(slope[1], -1, 1)), int(255*thick))
        for pen, ink in zip(self.pens, (c, f, int(255*np.clip(out, 0, 1)), 255)): pen.line(q, ink, w)

    def leaf(self, points, colour, slope=(0., 0.), thick=0., out=1.):
        q = [self.at(p) for p in points]
        c = tuple(int(np.clip(v, 0, 255)) for v in colour)
        f = (int(127.5+127.5*np.clip(slope[0], -1, 1)), int(127.5+127.5*np.clip(slope[1], -1, 1)), int(255*thick))
        for pen, ink in zip(self.pens, (c, f, int(255*np.clip(out, 0, 1)), 255)): pen.polygon(q, ink)

    def done(self):
        cover = np.asarray(self.cover.resize(self.px, Image.BOX), float)/255.
        def mean(im):
            a = np.asarray(im, float)/255.
            m = np.asarray(self.cover, float)/255.
            a = a.reshape(*a.shape[:2], -1)*m[..., None]
            a = a.reshape(self.px[1], FINE, self.px[0], FINE, -1).mean((1, 3))
            return a/np.maximum(cover, 1e-3)[..., None]
        colour, form, out = mean(self.colour), mean(self.form), mean(self.out)
        # Under the gaps lies the colour of what is next to them, or the rims go black.
        gap = cover < .02
        near = ndimage.distance_transform_edt(gap, return_distances=False, return_indices=True)
        colour, form, out = (a[near[0], near[1]] for a in (colour, form, out))
        dense = np.clip(ndimage.gaussian_filter(cover, 7.)*1.25, 0., 1.)
        colour = colour*(1.-.42*dense[..., None]**2)
        return np.dstack([colour, cover]), np.dstack([form[..., :2], np.maximum(form[..., 2], .55*dense), .35+.65*out[..., 0]])


def turned(d, a): return np.array([d[0]*np.cos(a)-d[1]*np.sin(a), d[0]*np.sin(a)+d[1]*np.cos(a)])


def course(root, way, length, bend, n=9):
    p, d, out = np.array(root, float), unit(np.array(way, float)), []
    for _ in range(n):
        out.append(p.copy())
        p = p+d*length/(n-1)
        d = turned(d, bend/(n-1))
    return np.array(out)


def conifer(w, h, needle, spacing, fork, share, step, green, seed, hang=0.):
    """One limb end: a twig, twigs on it, twigs on those, and needles on all of them."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    lines = []      # points, half width of the wood, how far out
    main = course((r.uniform(-.02, .02), 0.), (r.normal(0, .05), 1.), h*.93, r.normal(0, .18), 14)
    lines.append((main, .0045, 0.))
    n = int(h*.93/step)
    for i in range(n):
        t = (i+r.uniform(.2, .8))/n
        if t < .05 or r.random() < .06: continue
        side = -1. if i % 2 else 1.
        k = min(12, int(t*13))
        p = main[k]+(main[k+1]-main[k])*(t*13-k)
        d = unit(main[k+1]-main[k])
        l = (share*(1.-t)**.72+.05)*r.uniform(.7, 1.15)
        l = min(l, (w*.5-abs(p[0]))/np.sin(fork)*.98)
        way = turned(d, side*(fork*(1.-.38*t)+r.normal(0, .07)))
        line = course(p, way, l, -side*r.uniform(.1, .45), 9)
        lines.append((line, .0022, .25+.6*t))
        m = int(l/(step*.72))
        for j in range(1, m):
            u = (j+r.uniform(-.3, .3))/m
            if r.random() < .10: continue
            kk = min(7, int(u*8))
            q = line[kk]+(line[kk+1]-line[kk])*(u*8-kk)
            dd = unit(line[kk+1]-line[kk])
            ss = -1. if j % 2 else 1.
            ll = (.46*l*(1.-u)**.8+.028)*r.uniform(.6, 1.1)
            lines.append((course(q, turned(dd, ss*(fork*.92*(1.-.3*u)+r.normal(0, .1))), ll, -ss*r.uniform(0, .4), 6), .0013, .4+.6*max(t, u)))
    jobs = []
    for line, wood, out in lines:
        seg = np.linalg.norm(np.diff(line, axis=0), axis=1)
        far = np.concatenate([[0.], np.cumsum(seg)])
        count = int(far[-1]/spacing)
        tone = r.normal(1., .10)
        for i in range(count):
            u = (i+r.uniform(0, 1))/count*far[-1]
            k = min(len(seg)-1, int(np.searchsorted(far, u, "right")-1))
            p = line[k]+(line[k+1]-line[k])*((u-far[k])/seg[k])
            d = unit(line[k+1]-line[k])
            tip = u/far[-1]
            side = r.choice((-1., 1.))
            roll = r.uniform(-1., 1.)       # -1 below the twig, 1 on top of it
            a = side*np.radians(r.normal(62.-24.*tip, 9.))
            l = needle*r.uniform(.72, 1.1)*(1.-.35*abs(roll))*(.72+.28*np.sin(np.pi*min(1., tip*.9+.1)))
            e = turned(d, a)
            q = p+e*l+np.array([0., -hang*l*.5])
            across = np.array([-e[1], e[0]])
            light = tone*(.74+.30*(roll*.5+.5)+r.normal(0, .06))*(.56+.44*max(tip**.8, .35*out))
            fresh = max(0., tip-.72)*1.4*(out > .5)
            c = (np.array(green)*(1.-fresh)+np.array((112, 124, 66))*fresh)*light
            if r.random() < .012: c = np.array((118, 82, 44))*light
            jobs.append((roll, p, q, c, across*r.uniform(-.45, .45)+e*.55, out))
    jobs.sort(key=lambda j: j[0])
    half = int(np.searchsorted([j[0] for j in jobs], .05))
    def needles(some):
        for roll, p, q, c, sl, out in some: s.stroke((p, p+(q-p)*.55+np.array([0., -.0006]), q), .00135, c, sl, .1, .35+.65*out)
    needles(jobs[:half])
    for line, wood, out in lines:
        for k in range(len(line)-1):
            s.stroke(line[k:k+2], 2.*wood*(1.-.62*k/len(line)), np.array((82, 62, 44))*r.uniform(.85, 1.1), (r.uniform(-.3, .3), 0.), .8, out)
    needles(jobs[half:])
    return s


def bare(w, h, seed, lichen=1.):
    """What is left of a limb in the shade: twigs, and beard moss on them."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    lines = [(course((-.02, 0), (.10, 1), h*.96, .16, 12), .006)]
    main = lines[0][0]
    for i in range(int(h/.055)):
        t = min(.97, .08+.9*(i+r.uniform(0, 1))/(h/.055))
        k = min(10, int(t*11))
        p = main[k]+(main[k+1]-main[k])*(t*11-k)
        side = r.choice((-1., 1.))
        l = min(r.uniform(.12, .46)*(1.1-t*.8)*h*.6, (w*.5-side*p[0]-.03)*1.15)
        if l < .03: continue
        line = course(p, turned(unit(main[k+1]-main[k]), side*r.normal(.95, .2)), l, side*r.normal(-.3, .6), 7)
        lines.append((line, .0028))
        for j in range(int(l/.06)):
            q = line[r.integers(1, 6)]
            lines.append((course(q, turned(unit(line[-1]-line[0]), r.choice((-1., 1.))*r.normal(.9, .25)), r.uniform(.03, .13), r.normal(0, .8), 5), .0013))
    for line, wood in lines:
        for k in range(len(line)-1):
            s.stroke(line[k:k+2], 2.*wood*(1.-.7*k/len(line)), np.array((96, 88, 76))*r.uniform(.8, 1.1), (r.uniform(-.5, .5), 0), .8, k/len(line))
    for line, wood in lines:
        for _ in range(int(len(line)*lichen*3)):
            p = line[r.integers(0, len(line))]+r.normal(0, .004, 2)
            for _ in range(r.integers(3, 11)):
                l = r.uniform(.008, .05)*r.uniform(.4, 1.3)
                e = turned(np.array([0., -1.]), r.normal(0, .8))
                q = p+e*l
                s.stroke((p, (p+q)*.5+r.normal(0, .003, 2), q), .0010, np.array((132, 142, 112))*r.uniform(.72, 1.1), r.uniform(-.6, .6, 2), .2, .9)
    return s


def alder(w, h, seed):
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    def grow(p, d, l, wood, depth):
        line, a = [np.array(p, float)], d
        n = max(3, int(l/.05))
        for k in range(n):
            a = turned(a, (.16 if k % 2 else -.16)+r.normal(0, .05)+(.04*np.sign(-a[0]) if depth else 0.))
            line.append(line[-1]+a*l/n)
        for k in range(n):
            s.stroke(line[k:k+2], 2.*wood*(1.-.72*k/n), np.array((74, 62, 54))*r.uniform(.72, 1.1), (r.uniform(-.5, .5), 0), .8, k/n)
            s.stroke((line[k+1], line[k+1]+turned(a, r.choice((-1., 1.))*.6)*.009), .0036, (84, 46, 40), (0, .3), .7, 1.)
            if depth < 2 and k > 0 and r.random() < (.62 if depth == 0 else .42):
                grow(line[k+1], turned(a, r.choice((-1., 1.))*r.normal(.72, .14)), l*(1.-k/n)*r.uniform(.42, .72)+.03, wood*.55, depth+1)
        end = line[-1]
        kind = r.random()
        if kind < .42:      # Catkins for the spring, in a bunch.
            for _ in range(r.integers(2, 5)):
                a2 = np.array([r.normal(0, .3), -1.])
                q = end+unit(a2)*r.uniform(.022, .038)
                s.stroke((end, (end+q)*.5+r.normal(0, .002, 2), q), .0058, np.array((122, 78, 50))*r.uniform(.8, 1.1), (r.uniform(-.4, .4), .2), .6, 1.)
        elif kind < .62:    # Last year's cones.
            for _ in range(r.integers(1, 4)):
                c = end+r.normal(0, .010, 2)
                s.stroke((end, c), .0012, (70, 58, 48), (0, 0), .7, 1.)
                s.leaf([c+np.array((np.cos(b)*.0050, np.sin(b)*.0078)) for b in np.linspace(0, 6.28, 9)[:-1]], np.array((52, 40, 32))*r.uniform(.8, 1.2), (r.uniform(-.3, .3), .3), .9)
        elif kind > .955:   # A leaf that hangs on.
            a2 = turned(np.array([0., -1.]), r.normal(0, .5))
            b2 = np.array([-a2[1], a2[0]])
            l2 = r.uniform(.04, .065)
            s.leaf([end+a2*l2*t+b2*side*l2*.42*np.sin(np.pi*min(1., t*1.05))**.8 for side in (1., -1.) for t in (np.linspace(0, 1, 7) if side > 0 else np.linspace(1, 0, 7))], np.array((116, 78, 36))*r.uniform(.7, 1.1), r.uniform(-.5, .5, 2), .15)
    grow((0, 0), np.array([r.normal(0, .05), 1.]), h*.9, .0062, 0)
    return s


def frond(w, h, seed, brown):
    """Sword fern after three weeks of rain."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    line = course((0, 0), (0, 1), h*.98, r.normal(0, .16), 30)
    n = int(h/.0165)
    for i in range(n):
        t = (i+.5)/n
        if t < .07: continue
        k = min(28, int(t*29))
        p = line[k]+(line[k+1]-line[k])*(t*29-k)
        d = unit(line[min(29, k+1)]-line[k])
        for side in (1., -1.):
            if r.random() < .035: continue
            l = min(w*.49, (.150*np.sin(np.pi*min(1., t*.80+.20))**.75+.006))*r.uniform(.86, 1.05)
            e = turned(d, side*(1.32-.42*t+r.normal(0, .05)))
            bend = np.array([0., -.10*l])
            q = np.array([-e[1], e[0]])
            wide = .0086*(.55+.45*np.sin(np.pi*min(1, t+.2)))
            up, down = [], []
            for u in np.linspace(0, 1, 7):
                c = p+e*l*u+bend*u*u
                x = wide*(1.-u)**.55*(1. if u > .02 else .5)
                up.append(c+q*x)
                down.append(c-q*x*.9)
            old = brown+r.normal(0, .16)+.5*max(0., .22-t)
            c = np.array((66, 88, 42))*(1.-np.clip(old, 0, 1))+np.array((112, 76, 40))*np.clip(old, 0, 1)
            c = c*r.uniform(.80, 1.12)
            s.leaf(up+down[::-1], c, (q[0]*.45*side, q[1]*.45*side+.15), .15, .3+.7*t)
            s.stroke((p, p+e*l*.9+bend*.81), .0011, c*1.25, (0, 0), .3, t)
    for k in range(29): s.stroke(line[k:k+2], .0046*(1.-.7*k/29), np.array((104, 88, 46))*r.uniform(.9, 1.1), (r.uniform(-.3, .3), 0), .7, k/29)
    return s


def tuft(w, h, seed, straw, count=170):
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    order = np.argsort(r.uniform(0, 1, count))
    for i in order:
        x = np.clip(r.normal(0, .055), -.14, .14)
        l = h*r.uniform(.45, 1.02)*(1.-.5*abs(x)/.14)
        lean = r.normal(x*2.4, .17)
        line = course((x, -.01), (lean, 1.), l, -np.sign(lean)*r.uniform(.1, 1.1), 9)
        line = line[:max(3, int(np.searchsorted(np.abs(line[:, 0]), w*.48)))] if np.abs(line[-1, 0]) > w*.48 else line
        line[:, 1] = np.minimum(line[:, 1], h*.99)
        dry = r.random() < straw
        c = np.array((118, 106, 76) if dry else (66, 80, 42))*r.uniform(.55, 1.12)
        wide = r.uniform(.0018, .0040)
        sl = r.uniform(-.7, .7)
        for k in range(len(line)-1): s.stroke(line[k:k+2], wide*(1.-(k/(len(line)-1.))**2*.85), c*(.55+.45*min(1., k/3.)), (sl, .1), .2, k/8)
    return s


def mat(w, h, seed):
    """Last summer's grass, beaten down by the rain."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    for i in range(560):
        y = h*(.5+.42*r.uniform(-1, 1)*r.uniform(.3, 1.))
        l = r.uniform(.14, .42)
        x = r.uniform(-w*.48, w*.48-l*.6)
        line = course((x, y), (1., r.normal(0, .22)), l, r.normal(0, .5), 8)
        line = line[(np.abs(line[:, 0]) < w*.49) & (line[:, 1] > .006) & (line[:, 1] < h-.006)]
        if len(line) < 3: continue
        deep = .50+.62*i/560.
        c = np.array(((104, 92, 64), (76, 66, 46), (62, 68, 38), (120, 108, 80))[r.choice(4, p=(.42, .33, .15, .10))])*deep*r.uniform(.8, 1.12)
        sl = r.uniform(-.6, .6, 2)
        for k in range(len(line)-1): s.stroke(line[k:k+2], r.uniform(.0020, .0040)*(1.-.6*k/len(line)), c, sl, .25, k/len(line))
    return s


def litter(w, h, seed):
    """Wet leaves in a heap, each tilted its own way, thinner towards the rim."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    for i in range(190):
        a0 = r.uniform(0, 6.28)
        far = r.uniform(0, 1)**.62
        c0 = np.array([np.cos(a0)*far*w*.42, h*.5+np.sin(a0)*far*h*.38])
        l = r.uniform(.035, .072)
        d = unit(r.normal(0, 1, 2))
        q = np.array([-d[1], d[0]])
        t = np.linspace(0, 1, 9)
        wide = l*r.uniform(.30, .42)*np.sin(np.pi*np.minimum(1., t*.97+.03))**.75*(1.+.07*np.cos(t*50.))
        up, down = [c0+d*l*(u-.5)+q*x for u, x in zip(t, wide)], [c0+d*l*(u-.5)-q*x for u, x in zip(t, wide)]
        deep = 1.05+.65*i/190.
        c = np.array(((62, 44, 30), (92, 64, 34), (112, 78, 38), (52, 42, 34), (128, 98, 46))[r.choice(5, p=(.36, .26, .14, .18, .06))])*deep*r.uniform(.8, 1.12)
        tilt = r.normal(0, .42, 2)
        s.leaf([p+np.array((.0018, -.0022)) for p in up+down[::-1]], c*.35, (0, 0), .5, .1)
        s.leaf(up+down[::-1], c, tilt, .3, 1.)
        s.stroke((up[0], (up[0]+up[-1])*.5, up[-1]), .0013, c*1.35, tilt, .4, 1.)
    for _ in range(90):
        p, d = np.array([r.uniform(-w*.40, w*.40), r.uniform(h*.12, h*.88)]), unit(r.normal(0, 1, 2))
        s.stroke((p, p+d*r.uniform(.012, .024)), .0011, np.array((96, 66, 34))*r.uniform(.6, 1.1), (0, 0), .3, .8)
    return s


def sod(w, h, seed):
    """The torn edge of a meadow over a cut: roots that hang down, and grass. y runs downwards."""
    r = np.random.default_rng(seed)
    s = Spray(w, h)
    lip = lambda x: .050+.022*np.sin(x*9.+1.)+.014*np.sin(x*23.)
    for i in range(1500):       # Earth held together by fine roots.
        x = r.uniform(-w*.49, w*.49)
        y = lip(x)*r.uniform(0, 1.15)
        q = np.array([x+r.normal(0, .012), y+r.uniform(.004, .022)])
        s.stroke(((x, y), q), r.uniform(.003, .010), np.array((62, 47, 34))*r.uniform(.45, 1.15), r.uniform(-.6, .6, 2), .75, r.uniform(.3, .9))
    for i in range(150):
        x = r.uniform(-w*.48, w*.48)
        l = min(r.uniform(.05, .24)*r.uniform(.5, 1.2), h*.96-lip(x)*.6)
        line, d = [np.array([x, lip(x)*r.uniform(.2, .9)])], np.array([r.normal(0, .35), 1.])
        thick = r.uniform(.0009, .0030)*(1.+1.4*(r.random() < .12))
        for k in range(9):
            d = unit(d+np.array([r.normal(0, .38), .16]))
            line.append(line[-1]+d*l/9.)
        c = np.array(((96, 70, 48), (70, 52, 38), (122, 96, 68))[r.integers(0, 3)])*r.uniform(.7, 1.1)
        for k in range(9):
            if line[k+1][1] > h*.98: break
            s.stroke(line[k:k+2], 2.*thick*(1.-.75*k/9.), c, (r.uniform(-.5, .5), .2), .5, k/9.)
            if r.random() < .35: s.stroke((line[k], line[k]+unit(np.array([r.choice((-1., 1.)), r.uniform(.2, 1.)]))*r.uniform(.01, .045)), .0011, c*.9, (0, 0), .4, .8)
    for i in range(420):        # Grass falls over the edge.
        x = r.uniform(-w*.485, w*.485)
        l = r.uniform(.06, .19)
        line = course((x, r.uniform(0., .03)), (r.normal(0, .5), 1.), l, r.normal(0, .5), 7)
        line = line[np.abs(line[:, 0]) < w*.49]
        dry = r.random() < .62
        c = np.array((112, 100, 70) if dry else (62, 76, 38))*r.uniform(.5, 1.1)
        for k in range(len(line)-1): s.stroke(line[k:k+2], r.uniform(.0018, .0036)*(1.-.7*k/7.), c, (r.uniform(-.6, .6), .3), .2, .4+.6*k/7.)
    return s


# Bark. -----------------------------------------------------------------------

RUNS = .40      # Where across the bark of an alder the water runs down.


def bark(w, h, kind):
    n = (int(h*SCALE), int(w*SCALE))
    if kind == "fir":
        # Plates between furrows that run together and apart.
        warp = cloud(*n, 30., (2.2, .55))*15.
        y, x = np.mgrid[:n[0], :n[1]].astype(float)
        ridges = sum(a*np.abs(((x+warp*m+q*37.)/n[1]*f) % 1.-.5)*2. for f, a, m, q in ((6, .55, 1.3, 0), (10, .45, -1., 1)))
        high = soft(ridges+.10*cloud(*n, 6., (4., 1.))+.06*cloud(*n, 2., (3., 1.)), .18, .72)
        high *= 1.-.55*soft(np.abs(cloud(*n, 11., (.55, 2.)))*-1., -.10, .0)*soft(high, .3, .8)
        high += .10*cloud(*n, 1.6, (3., 1.))+.10*cloud(*n, 9.)
        deep = .022
        base = np.array((92, 77, 64))*(.30+.74*np.clip(high, 0, 1.2))[..., None]
        base = base*(1.+.10*cloud(*n, 5.)+.07*cloud(*n, 1.2))[..., None]
        moss = soft(cloud(*n, 30.)+.4*cloud(*n, 6.), .5, 2.)*soft(high, .3, .9)
        base = base*(1.-.62*moss[..., None])+np.array((78, 88, 44))*(.62*moss[..., None])
        crust = soft(cloud(*n, 7.)+.5*cloud(*n, 2.), 1.35, 1.9)*soft(high, .5, .9)
        base = base*(1.-.5*crust[..., None])+np.array((140, 144, 126))*(.5*crust[..., None])
    else:
        y, x = np.mgrid[:n[0], :n[1]].astype(float)/SCALE
        high = .5+.10*cloud(*n, 3., (.5, 2.))+.12*cloud(*n, 40.)
        deep = .009
        base = np.array((98, 91, 81))*(1.+.14*cloud(*n, 22.)+.06*cloud(*n, 3.))[..., None]
        for size, lo, hi, c, a in ((30., .25, .70, (168, 168, 155), .92), (24., .45, .85, (46, 42, 35), .90), (9., 1.2, 1.6, (74, 84, 56), .8), (5., 1.5, 1.9, (178, 178, 166), .8)):
            m = soft(cloud(*n, size)+.45*cloud(*n, size*.25)+.22*cloud(*n, 1.3), lo, hi)[..., None]*a
            base = base*(1.-m)+np.array(c)*m
        # Wrinkles that run round the stem, and short raised pores in rows.
        wavy = y+.010*cloud(*n, 24., (.5, 2.))+.0025*cloud(*n, 5., (.4, 2.))
        stripe = np.zeros(n)
        for at in np.arange(.03, h, .047)+rng.uniform(-.018, .018, len(np.arange(.03, h, .047))):
            here = soft(cloud(*n, 26., (.3, 1.))+rng.uniform(-.5, .5), -.2, .8)
            stripe = np.maximum(stripe, here*(1.-soft(np.abs(wavy-at), .0009, rng.uniform(.0042, .0090))))
        pore = soft(cloud(*n, 1.7, (.55, 3.8)), 1.7, 2.3)
        high += .30*pore-.55*stripe
        dirt = np.clip(.72*stripe+.62*pore, 0, .85)[..., None]
        base = base*(1.-dirt)+np.array((44, 36, 30))*dirt
        # Water runs down the weather side and leaves it black. rod() turns this part there.
        for at in (RUNS*w)+np.array((-.085, -.045, -.012, .030, .052, .094)):
            way = np.abs(x-at-.012*cloud(*n, 50., (2.5, .5))-.003*cloud(*n, 9.))
            wide = rng.uniform(.010, .024)*np.clip(1.+.45*cloud(*n, 26., (2.4, .7)), .25, 2.2)
            run = np.exp(-(way/wide)**2)*soft(cloud(*n, 46., (2.4, .6)), -.5, .7)
            base = base*(1.-.66*run[..., None])
        # An eye with a brow over it stays where a limb fell off.
        for _ in range(5):
            cx, cy, r0 = rng.uniform(.06, w-.06), rng.uniform(.1, h-.1), rng.uniform(.011, .020)
            dx, dy = (x-cx)/r0, (y-cy)/(r0*.72)
            rim = np.hypot(dx, dy)*(1.+.08*cloud(*n, 4.))
            brow = (1.-soft(np.abs(dy+1.9-.42*dx*dx*.55), .10, .55))*(1.-soft(np.abs(dx), 1.9, 2.9))
            m = np.clip((1.-soft(rim, .75, 1.15))+.75*brow, 0, 1)[..., None]
            base = base*(1.-.85*m)+np.array((34, 28, 24))*.85*m
            high += .7*np.exp(-(rim-1.25)**2*6.)-.5*(1.-soft(rim, .6, 1.))
    g = high*deep*SCALE
    dx = (np.roll(g, -1, 1)-np.roll(g, 1, 1))*.5
    dy = -(np.roll(g, -1, 0)-np.roll(g, 1, 0))*.5
    hollow = np.clip(1.-1.1*np.maximum(0., ndimage.gaussian_filter(high, 9., mode="wrap")-high), .2, 1.)
    return np.dstack([np.clip(base/255., 0, 1), np.ones(n)]), np.dstack([np.clip(.5-.5*dx, 0, 1), np.clip(.5-.5*dy, 0, 1), np.ones(n), hollow])


# Plants. ---------------------------------------------------------------------

class Plant:
    """Grids of corners. Rows run from the root to the tip, columns to the right."""

    def __init__(self, patches): self.patches, self.parts = patches, {"wood": [], "spray": []}

    def grid(self, p, n, right, uv, colour, stuff="spray"):
        k, m = p.shape[:2]
        i = np.arange(k*m).reshape(k, m)+sum(len(q[0]) for q in self.parts[stuff])
        a, b, c, d = i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]
        faces = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
        right = unit(right-n*(right*n).sum(-1, keepdims=True))
        self.parts[stuff].append([v.reshape(k*m, -1).astype(np.float32) for v in (p, n, right, uv, colour)]+[faces])

    def card(self, line, right, name, size, tint, sky, wind, roof=.22, whole=False, puff=.35, middle=None, flat=False):
        """A spray along a line. Size is its length in metres: a short one is the end of a long one."""
        x, y, w, h, mw, mh = self.patches[name]
        share = 1. if whole else min(1., size/mh)
        wide = (1. if whole else min(1., share**.80*1.04))
        half = mw*.5*wide*(size/mh if whole or size > mh else 1.)
        k = len(line)
        ahead = unit(np.gradient(line, axis=0))
        right = unit(right-ahead*(right*ahead).sum(-1, keepdims=True))
        up = np.cross(right, ahead)
        side = np.array([-1., 1.]) if flat else np.array([-1., 0., 1.])
        roof, m = 0. if flat else roof, len(side)
        p = line[:, None]+right[:, None]*(side*half)[None, :, None]-up[:, None]*(np.abs(side)*half*roof)[None, :, None]
        n = unit(up[:, None]+right[:, None]*(side*roof*1.4)[None, :, None])
        if middle is not None: n = unit(n*(1.-puff)+unit(p-middle)*puff*np.where((n*(p-middle)).sum(-1, keepdims=True) < 0., -1., 1.))
        t = np.linspace(0., 1., k)
        u = np.broadcast_to(x+w*(.5+side*.5*wide), (k, m))
        v = np.broadcast_to((y+h*(share*(1.-t)))[:, None], (k, m))
        colour = np.empty((k, m, 4))
        colour[..., 0], colour[..., 1], colour[..., 2] = tint, 0., wind*t[:, None]
        colour[..., 3] = sky(p) if callable(sky) else sky
        self.grid(p, n, np.repeat(right[:, None], m, 1), np.stack([u, v], -1), colour)

    def rod(self, line, radius, name, sides, sky=.6, lobes=0., moss=0., tint=.5, wet=None):
        """A stem with bark that goes round it a whole number of times and is mirrored upwards.
        Wet is the bearing of its weather side, for bark on which the water shows."""
        x, y, w, h, mw, mh = self.patches[name]
        length = np.concatenate([[0.], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        round_ = 2.*np.pi*float(np.median(radius[:max(2, len(radius)*2//3)]))
        wraps = max(1, int(round(round_/mw)))
        per = max(2, int(np.ceil(sides/wraps)))
        stretch = mh if round_ > mw*.5 else mh*.5
        cuts = np.unique(np.concatenate([length, np.arange(stretch, length[-1], stretch)]))
        ahead = np.gradient(line, axis=0)
        first = 0. if wet is None else .5*np.pi-wet-2.*np.pi*RUNS/wraps
        for piece in range(int(np.ceil(length[-1]/stretch-1e-6))):
            lo, hi = piece*stretch, min((piece+1)*stretch, length[-1])
            rows = cuts[(cuts >= lo-1e-6) & (cuts <= hi+1e-6)]
            if len(rows) < 2: continue
            c = np.stack([np.interp(rows, length, line[:, i]) for i in range(3)], -1)
            r = np.interp(rows, length, radius)
            d = unit(np.stack([np.interp(rows, length, ahead[:, i]) for i in range(3)], -1))
            ref = np.where(np.abs(d[:, 1:2]) > .5, np.array([0., 0., 1.]), UP)
            e1 = unit(np.cross(np.cross(d, ref), d))
            e2 = np.cross(d, e1)
            v = (rows-lo)/stretch
            v = v if piece % 2 == 0 else 1.-v
            for q in range(wraps):
                a = first+2.*np.pi*(q+np.linspace(0., 1., per+1))/wraps
                n = e1[:, None]*np.cos(a)[None, :, None]+e2[:, None]*np.sin(a)[None, :, None]
                rr = r[:, None]*(1.+lobes*np.exp(-np.maximum(0., rows)/.45)[:, None]*(np.cos(a*5.+1.)+.5*np.cos(a*3.))[None])
                turn = np.cross(d[:, None], n)
                uv = np.stack([np.broadcast_to(x+w*np.linspace(0., 1., per+1), n.shape[:2]), np.broadcast_to((y+h*(1.-v))[:, None], n.shape[:2])], -1)
                shade = np.empty(n.shape[:2]+(4,))
                shade[..., 0], shade[..., 1], shade[..., 2] = tint(n) if callable(tint) else tint, moss(c, n) if callable(moss) else moss, 0.
                shade[..., 3] = sky(c)[:, None] if callable(sky) else sky
                self.grid(c[:, None]+n*rr[..., None], n, turn, uv, shade, "wood")


def low_moss(wet, tall):
    """Moss and splashed dirt: all round at the ground, higher up only on the side the rain comes from."""
    def share(c, n):
        h = np.maximum(0., c[:, None, 1])
        side = .5+.5*(n[..., 0]*np.cos(wet)+n[..., 2]*np.sin(wet))
        return np.clip(1.15*np.exp(-h/(.30*tall))+.75*side**2*np.exp(-h/(2.6*tall)), 0., 1.)
    return share


def rained_on(wet):
    """The side the rain comes from is soaked and darker, all the way up."""
    return lambda n: .78-.74*(.5+.5*(n[..., 0]*np.cos(wet)+n[..., 2]*np.sin(wet)))**2.2


def skirt(it, radius, r):
    """Leaves that the wind has driven against a stem. They hide where it meets the ground."""
    turn = r.uniform(0, 6.28)
    for i in range(5):
        a = turn+i*1.2566+r.normal(0, .15)
        out = np.array([np.cos(a), 0., np.sin(a)])
        far, high = radius+r.uniform(.30, .44), r.uniform(.07, .15)
        t = np.linspace(0., 1., 4)[:, None]
        line = out*(far+(radius*.85-far)*t)+UP*(-.035+(high+.035)*t**2.2)
        it.card(line, np.repeat(np.cross(out, UP)[None], 4, 0), "litter", r.uniform(.40, .52), r.uniform(.2, .8), .55, 0., .10, True)


AGES = {
    # height, foot of the crown, half width, whorls, limbs in each, shape, angles, sag, lift, dead limbs, thickness
    "fir_young": dict(H=3.3, crown=.035, wide=.27, whorl=.23, each=6, shape=.85, high=50., low=2., sag=.10, lift=.16, dead=0, stout=.0105, near=2),
    "fir_middle": dict(H=9.5, crown=.05, wide=.20, whorl=.37, each=6, shape=.78, high=48., low=-12., sag=.14, lift=.20, dead=5, stout=.0095, near=1),
    "fir_old": dict(H=24., crown=.27, wide=.135, whorl=.60, each=5, shape=.72, high=44., low=-18., sag=.15, lift=.22, dead=22, stout=.0120, near=0),
}


def conifer_tree(patches, seed, H, crown, wide, whorl, each, shape, high, low, sag, lift, dead, stout, near):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    s1, s2 = r.uniform(0, 6.28, 2)
    lean = r.normal(0, .014, 2)
    bend = .035*H**.8*.25
    def spine(h):
        t = np.asarray(h)/H
        return np.stack([bend*(np.sin(t*4.1+s1)-np.sin(s1))+lean[0]*h, np.asarray(h, float), bend*(np.sin(t*3.3+s2)-np.sin(s2))+lean[1]*h], -1)
    def girth(h): return stout*H*((1.-np.clip(np.asarray(h)/H, 0, 1))**.85+.03+.40*np.exp(-np.maximum(0., h)/(.03*H)))
    foot, reach = crown*H, wide*H
    def around(h): return reach*np.clip((H-h)/(H-foot), .02, 1.)**shape+.12
    def sky(p):
        c = spine(p[..., 1])
        inner = np.clip(np.linalg.norm((p-c)[..., [0, 2]], axis=-1)/around(p[..., 1]), 0., 1.)
        t = np.clip(p[..., 1]/H, 0., 1.)
        return (.16+.84*inner**1.4)*(.42+.58*t**.7)
    levels = np.concatenate([[-.4, 0., .12, .3, .6, 1.], np.linspace(1.4, H*.97, max(5, int(H*.55)))])
    wet = r.uniform(0, 6.28)
    it.rod(spine(levels), girth(levels)*(1.+.035*np.sin(levels*2.3+wet)), "bark_fir", 14 if H > 15 else 9, lambda c: .30+.45*np.clip(1.-c[..., 1]/max(foot, .5), 0., 1.)*(H > 15), .20 if H > 6 else 0., low_moss(wet, .8 if H > 6 else .3))
    if H > 6: skirt(it, girth(0.)*1.1, r)
    turn = r.uniform(0, 6.28)
    for w in range(int((H*.985-foot)/whorl)):
        n = max(2, each+r.integers(-1, 2))
        turn += 2.4+r.normal(0, .3)
        for i in range(n):
            h = foot+(w+r.uniform(-.38, .38))*whorl
            if h < .15 or h > H*.975: continue
            t = max(0., (h-foot)/(H-foot))
            if r.random() < (.07 if near == 2 else .14 if h < 11. else .24): continue
            az = turn+i*2.*np.pi/n+r.normal(0, .24)
            L = around(h)*r.uniform(.72, 1.12)*(1.-.30*np.exp(-t/.05)*(near == 0))
            e0 = np.radians(low+(high-low)*t**1.2+r.normal(0, 7.))
            sg, lf, sw = sag*r.uniform(.6, 1.5), lift*r.uniform(.5, 1.4), r.normal(0, .12)
            out, across = np.array([np.cos(az), 0., np.sin(az)]), np.array([-np.sin(az), 0., np.cos(az)])
            root = spine(h)+out*girth(h)*.6
            def limb(s):
                s = np.asarray(s, float)[:, None]
                return root+out*(L*s*np.cos(e0))+UP*(L*(np.sin(e0)*s-sg*s*s+lf*s**4))+across*(L*sw*s*s)
            tint = np.clip(r.normal(.5, .22), 0, 1)
            wind = np.clip(L/2.5, .1, 1.)
            middle = spine(h-.3*L)
            name = r.choice(("fir_a", "fir_b"))
            low_down = h < (3.2 if near else 9.2)
            if L > .55 and low_down: it.rod(limb(np.linspace(0., .8, 4)), (.007*L+.004)*(1.-np.linspace(0., .8, 4))**.7+.002, "bark_fir", 3, sky)
            roll = r.normal(0, .22)
            flat = across*np.cos(roll)+UP*np.sin(roll)
            if L <= 1.35:
                it.card(limb(np.linspace(0., 1., 4 if low_down else 3)), np.repeat(flat[None], 4 if low_down else 3, 0), name, L*1.05, tint, sky, wind, middle=middle, flat=not low_down)
                if near or low_down:
                    a = roll+r.choice((-1., 1.))*r.uniform(.9, 1.35)
                    it.card(limb(np.linspace(.10, .92, 3)), np.repeat((across*np.cos(a)+UP*np.sin(a))[None], 3, 0), "fir_a" if name == "fir_b" else "fir_b", L*.74, tint*.8, sky, wind, .1, middle=middle, flat=True)
                continue
            # A long limb carries sprays on both sides, and one at its end.
            end = min(1.35, .55*L)
            it.card(limb(np.linspace(1.-end/L, 1., 4 if low_down else 3)), np.repeat(flat[None], 4 if low_down else 3, 0), name, end, tint, sky, wind, middle=middle, flat=not low_down)
            count = int(np.clip((2.4 if near else 1.7)*L, 2, 6 if near else 4))
            for j in range(count):
                s = .16+.70*(j+r.uniform(.2, .8))/count
                p = limb(np.array([s, min(1., s+.02)]))
                d = unit(p[1]-p[0])
                side = 1. if j % 2 else -1.
                f = np.radians(r.normal(54., 8.))
                way = unit(d*np.cos(f)+across*side*np.sin(f)+UP*r.normal(-.10, .10))
                l = np.clip(.50*L*(1.-s)**.55*r.uniform(.8, 1.15)+.18, .3, 1.35)
                q = np.linspace(0., 1., 3)[:, None]
                line = p[0]+way*(l*q)-UP*(l*(.16+.10*r.random())*q*q)
                it.card(line, np.repeat(np.cross(way, UP)[None]+UP*r.normal(0, .18), 3, 0), r.choice(("fir_a", "fir_b")), l, np.clip(tint+r.normal(0, .1), 0, 1), sky, wind, middle=middle, flat=not low_down)
    for i in range(2):
        a = r.uniform(0, 3.14)
        it.card(spine(np.linspace(H*.93, H*1.02, 3)), np.repeat(np.array([[np.cos(a), 0, np.sin(a)]]), 3, 0), "fir_a", H*.09+.12, .7, 1., .8, 0.)
    # Dead limbs in the shade below, with beard moss.
    for i in range(dead):
        h = r.uniform(.05*H+.6, foot*1.12 if H > 15 else H*.3)
        az, l = r.uniform(0, 6.28), r.uniform(.35, 1.)**1.3*min(1.7, .12*H)+.15
        way = unit(np.array([np.cos(az), r.normal(-.12, .16), np.sin(az)]))
        q = np.linspace(0., 1., 4)[:, None]
        line = spine(h)+way*(girth(h)*.7+l*q)-UP*(l*r.uniform(.05, .3)*q*q)
        it.rod(line[::1 if l > .8 else 3], np.linspace(.012*l+.006, .003, 4)[::1 if l > .8 else 3], "bark_fir", 3, .6)
        flat = np.cross(way, UP)*np.cos(i*2.1)+UP*np.sin(i*2.1)
        it.card(line[::3], np.repeat(flat[None], 2, 0), "dead", l, r.uniform(.2, .8), .62, .25, flat=True)
    return it


def alder_tree(patches, seed, H, stems):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    wet = r.uniform(0, 6.28)
    skirt(it, .16 if stems == 1 else .26, r)
    for k in range(stems):
        a = k*2.4+r.normal(0, .4)
        side = np.array([np.cos(a), 0., np.sin(a)])
        h = H*r.uniform(.80, 1.)
        # It leaves the ground aslant and bends towards the light, with a kink where a limb went.
        levels = np.concatenate([[0., .12, .22, .34, .50, .75, 1.1], np.arange(1.6, h, .62), [h]])
        d = unit(side*r.uniform(.28, .42)+UP)
        points = [side*(.13 if stems > 1 else 0.)-UP*.14]
        for l0, l1 in zip(levels, levels[1:]):
            points.append(points[-1]+d*(l1-l0))
            d = unit(d+r.normal(0, .085, 3)*[1., 0., 1.]*min(1., (l1-l0)*1.6)+UP*(.16*(l1-l0) if l0 < 1.6 else .035)+side*.012*(l0 > 1.6))
        line, t = np.array(points), levels/h
        stout = .0100*h+.010
        up = np.maximum(0., levels-.14)
        radius = stout*(1.-t)**.8*(1.+.09*np.sin(levels*1.9+k)+r.normal(0, .045, len(t)))+.006+stout*(1.05*np.exp(-up/.085)+.40*np.exp(-up/.42))
        it.rod(line, radius, "bark_alder", 9, lambda c: .55+.35*np.clip(c[..., 1]/H, 0, 1), .15, low_moss(wet, .85), rained_on(wet), wet)
        n = int(2.6*h)
        for i in range(n):
            u = np.clip(.20+.78*(i+r.uniform(0, 1))/n, 0, .985)
            p = np.array([np.interp(u, t, line[:, j]) for j in range(3)])
            thick = np.interp(u, t, radius)
            az = i*2.4+r.normal(0, .5)
            l = .30*h*(1.05-u)**.75*r.uniform(.5, 1.1)+.25
            e = np.radians(r.normal(24., 9.))
            d = np.array([np.cos(az)*np.cos(e), np.sin(e), np.sin(az)*np.cos(e)])
            # Out of a knob, level at first, then up.
            q = np.array([0., .035, .10, .30, .62, 1.])
            bough = p+d*(thick*.55+l*q)[:, None]+UP*(l*r.uniform(.26, .46)*q**1.7)[:, None]+np.cumsum(r.normal(0, .030*l, (6, 3)), 0)*np.minimum(1., q*4.)[:, None]
            own = min(thick*.50, .0095*l+.004)
            some = [0, 1, 2, 3, 4, 5] if u < .45 else [0, 2, 3, 5]
            wood = own*(1.-.78*q**.8)*np.array([2.3, 1.7, 1.12, 1., 1., 1.])+.0014
            it.rod(bough[some], wood[some], "bark_alder", 4 if u < .45 else 3, .8, tint=.30, moss=.25)
            for j in range(int(np.clip(l*3.2, 2, 6))):
                at = min(.30+.70*(j+r.uniform(0, 1))/max(1, int(l*3.2)), .97)
                b = np.array([np.interp(at, q[some], bough[some, c]) for c in range(3)])
                f = unit(d+UP*.45+r.normal(0, .50, 3))
                size = r.uniform(.55, 1.0)*min(1., .45+.35*l)
                g = np.array([[0.], [1.]])
                it.card(b+f*(size*g), np.repeat(unit(np.cross(f, r.normal(0, 1, 3)))[None], 2, 0), r.choice(("alder_a", "alder_b")), size, r.uniform(.1, .6), .9, .6, flat=True)
    return it


# What lies on the ground. y is up from it.

def lying(patches, seed, name, cards, size, high, roof):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    for i in range(cards):
        a = np.pi*i/cards+r.normal(0, .3)
        ahead = np.array([np.cos(a), 0., np.sin(a)])
        l = size*r.uniform(.85, 1.1)
        t = np.linspace(0., 1., 4)
        line = ahead*(l*(t-.5))[:, None]+UP*(high*r.uniform(.7, 1.1)*np.sin(np.pi*t)+.006)[:, None]+np.array([r.normal(0, .08), 0., r.normal(0, .08)])
        it.card(line, np.repeat(np.cross(ahead, UP)[None], 4, 0), name, l, r.uniform(.1, .9), .85, 0., roof, True)
    return it


def edge(patches):
    """Two metres of torn sod. z looks out over the cut, y is up, and it hangs from the origin."""
    it = Plant(patches)
    x, y, w, h, mw, mh = patches["sod"]
    z, up = np.array([-.13, .02, .11, .15]), np.array([.035, .045, -.075, -.215])
    c = np.linspace(-1., 1., 5)
    p = np.stack([np.broadcast_to(-c*mw*.5, (4, 5)), up[:, None]+.02*np.sin(c*5.)*[[0.], [.4], [1.], [1.]], z[:, None]+.03*np.cos(c*4.)*[[0.], [.5], [1.], [1.]]], -1)
    n = np.repeat(unit(np.array([(0., 1., .1), (0., 1., .7), (0., .4, 1.), (0., .1, 1.)]))[:, None], 5, 1)
    uv = np.stack([np.broadcast_to(x+w*(.5+.5*c), (4, 5)), np.broadcast_to((y+h*(1.-np.array([0., .20, .56, 1.])))[:, None], (4, 5))], -1)
    colour = np.broadcast_to(np.array([.5, 0., .15, .8]), (4, 5, 4)).copy()
    colour[2:, :, 3] = .5
    it.grid(p, n, np.broadcast_to(np.array([-1., 0., 0.]), p.shape), uv, colour)
    return it


def stick(patches, seed):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    x = np.linspace(-.62, .62, 5)
    line = np.stack([x, .018+.02*r.uniform(0, 1, 5), np.cumsum(r.normal(0, .035, 5))], -1)
    it.rod(line, np.array([.013, .011, .0095, .007, .003]), "bark_alder", 4, .8, moss=.35, tint=.2)
    for i in range(2):
        a = r.normal(0, .35)+i*.7
        f = np.array([np.cos(a), .06, np.sin(a)])
        root = line[1+i]
        it.card(np.stack([root, root+f*.75]), np.repeat(np.cross(f, UP)[None]+UP*r.normal(0, .3), 2, 0), ("alder_a", "alder_b")[i], .85, .3, .8, 0., flat=True)
    return it


def fern(patches, seed, size, fronds):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    for i in range(fronds):
        a = i*2.39996+r.normal(0, .25)
        out = np.array([np.cos(a), 0., np.sin(a)])
        l = size*r.uniform(.72, 1.12)
        e = np.radians(r.uniform(38., 74.))
        t = np.linspace(0., 1., 5)
        # Up, over, and down under the weight of the rain.
        ang = e-t*np.radians(r.uniform(62., 105.))
        step = np.stack([np.cos(ang)[:, None]*out+np.sin(ang)[:, None]*UP], 0)[0]*l/4.
        line = out*.03+np.concatenate([[np.zeros(3)], np.cumsum(step[:-1], 0)])
        line[:, 1] = np.maximum(line[:, 1], .02+.02*t)
        flat = np.cross(UP, out)*-1.+UP*r.normal(0, .2)
        it.card(line, np.repeat(flat[None], 5, 0), "fern_b" if r.random() < .3 else "fern_a", l, r.uniform(.2, .9), lambda p: .35+.65*np.clip(np.linalg.norm(p[..., [0, 2]], axis=-1)/size*1.4, 0, 1), .5, .20, True, flat=True)
    return it


def grass(patches, seed, size, cards):
    r = np.random.default_rng(seed)
    it = Plant(patches)
    for i in range(cards):
        a = np.pi*i/cards+r.normal(0, .2)
        right = np.array([np.cos(a), 0., np.sin(a)])
        out = np.cross(right, UP)*r.choice((-1., 1.))
        t = np.linspace(0., 1., 4)[:, None]
        l = size*r.uniform(.8, 1.1)
        line = out*r.uniform(-.05, .09)+UP*(l*t*(1.-.18*t))+out*(l*r.uniform(.15, .55)*t*t)
        line[:, 1] -= .03
        it.card(line, np.repeat(right[None], 4, 0), r.choice(("grass_a", "grass_b")), l, r.uniform(.1, .9), lambda p: .35+.65*np.clip(p[..., 1]/size*1.3, 0, 1), .8, .0, True, flat=True)
    return it


# Files. ----------------------------------------------------------------------

def write(path, plants):
    blob, views, holds, meshes, nodes = bytearray(), [], [], [], []
    def put(a, kind, shape, target, ends=False, norm=False):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob.extend(a.tobytes())
        h = {"bufferView": len(views)-1, "componentType": kind, "count": len(a), "type": shape}
        if norm: h["normalized"] = True
        if ends: h |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
        holds.append(h)
        return len(holds)-1
    for name, it in plants.items():
        pieces, told = [], []
        for k, (stuff, parts) in enumerate(it.parts.items()):
            if not parts: continue
            p, n, t, uv, c = (np.concatenate([q[i] for q in parts]) for i in range(5))
            f = np.concatenate([q[5] for q in parts]).astype(np.uint32).ravel()
            t = np.concatenate([t, np.ones((len(t), 1), np.float32)], 1)
            pieces.append({"material": k, "indices": put(f, 5125, "SCALAR", 34963), "attributes": {
                "POSITION": put(p, 5126, "VEC3", 34962, True), "NORMAL": put(n, 5126, "VEC3", 34962), "TANGENT": put(t, 5126, "VEC4", 34962),
                "TEXCOORD_0": put(uv, 5126, "VEC2", 34962), "COLOR_0": put(np.round(np.clip(c, 0, 1)*65535.).astype(np.uint16), 5123, "VEC4", 34962, norm=True)}})
            told.append(f"{len(f)//3} of {stuff}")
        meshes.append({"name": name, "primitives": pieces})
        nodes.append({"name": name, "mesh": len(meshes)-1})
        print(f"  {name:12s} triangles", ", ".join(told))
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
        "materials": [{"name": "wood", "doubleSided": True}, {"name": "spray", "doubleSided": True}], "accessors": holds, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}).encode()
    head += b" "*(-len(head) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(head)+len(blob))+struct.pack("<I4s", len(head), b"JSON")+head+struct.pack("<I4s", len(blob), b"BIN\0")+bytes(blob))


def main():
    look = [Path(a[7:]) for a in sys.argv[1:] if a.startswith("--look=")]
    AIR.mkdir(parents=True, exist_ok=True)
    began = time.time()
    fork, dark = np.radians(56.), (60, 82, 44)
    made = {
        "bark_fir": lambda: bark(.74, 1.60, "fir"),
        "fir_a": lambda: conifer(.92, 1.30, .028, .0020, fork, .44, .041, dark, 11).done(),
        "fir_b": lambda: conifer(.92, 1.30, .027, .0020, fork, .45, .044, (56, 78, 46), 24, .3).done(),
        "bark_alder": lambda: bark(.50, 1.20, "alder"),
        "alder_a": lambda: alder(.80, .95, 5).done(), "alder_b": lambda: alder(.80, .95, 9).done(),
        "fern_a": lambda: frond(.32, .98, 1, .06).done(), "fern_b": lambda: frond(.32, .98, 2, .55).done(),
        "dead": lambda: bare(.72, 1.05, 3).done(),
        "grass_a": lambda: tuft(.66, .52, 1, .35).done(), "grass_b": lambda: tuft(.66, .52, 2, .70).done(),
        "mat": lambda: mat(1., .50, 4).done(), "litter": lambda: litter(.74, .47, 6).done(),
        "sod": lambda: sod(2.38, .30, 7).done(),
    }
    done = {name: make() for name, make in made.items()}
    print("painted in", round(time.time()-began, 1), "s")
    sheet, form = np.zeros((SIZE, SIZE, 4)), np.zeros((SIZE, SIZE, 4))
    sheet[..., :3], form[...] = (.2, .22, .15), (.5, .5, .5, .5)
    patches, gap = {}, 8
    for name, (a, b) in done.items():
        h, w = a.shape[:2]
        x, y = PLACES[name]
        pad = "wrap" if name.startswith("bark") else "edge"
        for to, v in ((sheet, a), (form, b)): to[y:y+h+2*gap, x:x+w+2*gap] = np.pad(v, ((gap, gap), (gap, gap), (0, 0)), pad)
        if pad == "edge": sheet[y:y+h+2*gap, x:x+w+2*gap, 3] = np.pad(a[..., 3], gap)
        patches[name] = ((x+gap)/SIZE, (y+gap)/SIZE, w/SIZE, h/SIZE, w/SCALE, h/SCALE)
    Image.fromarray(np.round(np.clip(sheet, 0, 1)*255.).astype(np.uint8), "RGBA").save(AIR/"trees_sheet.png", optimize=True)
    small = form.reshape(SIZE//2, 2, SIZE//2, 2, 4).mean((1, 3))
    Image.fromarray(np.round(np.clip(small, 0, 1)*255.).astype(np.uint8), "RGBA").save(AIR/"trees_form.png", optimize=True)
    plants = {name: conifer_tree(patches, 7+i, **age) for i, (name, age) in enumerate(AGES.items())}
    plants |= {"alder_a": alder_tree(patches, 3, 9.5, 3), "alder_b": alder_tree(patches, 8, 7.0, 2),
               "fern_a": fern(patches, 1, .95, 13), "fern_b": fern(patches, 2, .75, 10), "grass_a": grass(patches, 1, .52, 5), "grass_b": grass(patches, 2, .44, 4),
               "mat": lying(patches, 1, "mat", 3, .50, .075, .13), "leaves": lying(patches, 2, "litter", 3, .47, .045, .10), "stick": stick(patches, 4), "sod": edge(patches)}
    write(AIR/"trees.glb", plants)
    print(*(f"{f} {(AIR/f).stat().st_size/1e6:.1f} MB" for f in ("trees_sheet.png", "trees_form.png", "trees.glb")), round(time.time()-began, 1), "s")
    for d in look:
        d.mkdir(parents=True, exist_ok=True)
        rgb = sheet[..., :3]*sheet[..., 3:]+np.array((.42, .44, .48))*(1.-sheet[..., 3:])
        Image.fromarray(np.round(np.clip(rgb, 0, 1)*255.).astype(np.uint8)).save(d/"trees.png")


if __name__ == "__main__": main()
