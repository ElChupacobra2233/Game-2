"""Everything that stands, hangs or lies in Alice Dunn's house, in metres.

    python tools/town/house/things.py        # numpy only, some seconds

Shapes come from tools/station/hall_shapes.py. Each fixture becomes one node per
stock in game/town/house/things.glb, named fixture__stock. Fixed things are
modelled where they stand, movable ones round their own origin.
COLOR_0: tone in rgb, exposure (1 open face, 0 worn arris) in alpha.
"""
import json
import struct
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/kit"))
from shapes import Mesh, box, curve, dirt, join, lathe, lumps, mitred, plate, rounded, sheet, smooth, strip, tube

OUT = ROOT/"game/town/house/things.glb"
FLOOR, UPPER, RISE, TREAD, FOOT, STAIR_X = .36, 2.94, .215, .24, -4.6, -2.41
fixtures = {}


def add(name, stock, *meshes):
    fixtures.setdefault(name, {}).setdefault(stock, []).extend(meshes)


def block(a, b, r=.003, seg=1):
    a, b = np.minimum(a, b), np.maximum(a, b)
    return box(*(b-a), r, seg).move(*((a+b)/2))


def slab(a, b):
    """A board of which nobody sees the arrises."""
    a, b = np.minimum(a, b), np.maximum(a, b)
    m = box(*(b-a), .001, inner=0)
    m.e[:] = .8
    return m.move(*((a+b)/2))


def rod(a, b, r, n=8, r2=None):
    return tube([a, b], [r, r2 or r], n=n, caps=True)


def screw_at(name, x, y, z, r=.004):
    add(name, "steel", lathe([(r, 0), (r, .0007), (r*.6, .0014), (0, .0016)], 9, .0002, axis="z").move(x, y, z))


# Kitchen -----------------------------------------------------------------------

def icebox():
    n = "icebox"
    x0, x1, z0, z1 = -1.78, -1.05, -7.72, -7.05
    cx = (x0+x1)/2
    # A round-shouldered refrigerator of 1941. The door is a shell in front of the box.
    add(n, "enamel", box(.73, 1.50, .55, .055, 4).move(cx, FLOOR+.86, z0+.275).shade(dirt(3, .5, .12, FLOOR+.4, FLOOR+.1)))
    door = box(.715, 1.26, .092, .042, 4, cut=(4, 6, 0))
    door = door.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .014*(1-(p[:, 0]/.36)**2)*(p[:, 2] > 0)], 1))
    add(n, "enamel", door.move(cx, FLOOR+.97, z1-.052).shade(dirt(4, .4, .10)))
    add(n, "rubber", block((x0+.02, FLOOR+.36, z0+.54), (x1-.02, FLOOR+1.58, z1-.09)))
    add(n, "enamel", box(.70, .20, .06, .02, 4).move(cx, FLOOR+.21, z1-.06).shade(.93))
    add(n, "chrome", tube(curve([(x1-.075, FLOOR+1.12, z1+.004), (x1-.075, FLOOR+1.10, z1+.034), (x1-.078, FLOOR+1.0, z1+.045), (x1-.085, FLOOR+.90, z1+.040)], 7), .011, .007, 10, caps=True))
    add(n, "chrome", box(.045, .085, .016, .006, 3).move(x1-.075, FLOOR+1.12, z1+.002))
    add(n, "chrome", box(.12, .020, .006, .003, 2).move(cx, FLOOR+1.50, z1+.002))
    for y in (.55, 1.38):
        add(n, "chrome", rod((x0+.012, FLOOR+y-.045, z1-.05), (x0+.012, FLOOR+y+.045, z1-.05), .009))
    for x in (x0+.06, x1-.06):
        add(n, "steel", rod((x, FLOOR, z1-.09), (x, FLOOR+.12, z1-.09), .013))


def drainboard():
    n = "drainboard"
    x0, x1, z0, z1, top = 1.12, 1.70, -7.5, -5.75, 1.27
    bowl = (1.20, 1.60, -7.14, -6.66)
    # Cast iron under enamel: a frame round the bowl, a ribbed board falling towards it.
    for a, b in (((x0, z0), (x1, bowl[2])), ((x0, bowl[3]), (x1, z1)), ((x0, bowl[2]), (bowl[0], bowl[3])), ((bowl[1], bowl[2]), (x1, bowl[3]))):
        add(n, "enamel", block((a[0], top-.045, a[1]), (b[0], top, b[1]), .004, 2))
    add(n, "enamel", block((x0-.012, top-.13, z0), (x0+.018, top+.004, z1), .012, 2))
    add(n, "enamel", block((x1-.022, top, z0), (x1, top+.30, z1), .010, 2))
    for z in np.arange(bowl[3]+.10, z1-.05, .052):
        add(n, "enamel", tube([(x0+.07, top+.001, z), (x1-.06, top+.001, z)], .008, .0035, 6, caps=True))
    y = top-.19
    add(n, "enamel", block((bowl[0], y-.01, bowl[2]), (bowl[1], y, bowl[3])).shade(.82))
    for a, b in (((bowl[0]-.012, bowl[2]), (bowl[0], bowl[3])), ((bowl[1], bowl[2]), (bowl[1]+.012, bowl[3])),
                 ((bowl[0], bowl[2]-.012), (bowl[1], bowl[2])), ((bowl[0], bowl[3]), (bowl[1], bowl[3]+.012))):
        add(n, "enamel", block((a[0], y-.01, a[1]), (b[0], top-.002, b[1])).shade(.88))
    add(n, "chrome", lathe([(.0, .002), (.026, .002), (.034, .005), (.037, .001)], 18).move(1.40, y, -6.90))
    # Swing spout and two cross handles on the splash.
    add(n, "chrome", tube(curve([(1.675, top+.17, -6.9), (1.62, top+.175, -6.9), (1.52, top+.19, -6.9), (1.43, top+.18, -6.9), (1.415, top+.135, -6.9)], 4), .011, n=9, caps=True))
    add(n, "chrome", rod((1.668, top+.17, -7.01), (1.668, top+.17, -6.79), .015, 12))
    for z in (-7.01, -6.79):
        add(n, "chrome", rod((1.668, top+.17, z), (1.625, top+.185, z), .009))
        for a in (.4, .4+pi/2):
            d = np.array([.012, .03*sin(a), .03*cos(a)])
            c = np.array([1.618, top+.187, z])
            add(n, "chrome", rod(c-d, c+d, .0055))
    # Skirt of printed cotton on a wire, legs behind it.
    line = np.linspace(z0+.02, z1-.02, 150)

    def skirt(u, v):
        z = z0+.02+(z1-z0-.04)*u
        fold = .014*np.sin(z*92+1.8*np.sin(z*9))+.006*np.sin(z*171)
        return x0+.045-fold*(1.15-v*.75)-.012*(1-v), FLOOR+.04+(top-.17-FLOOR)*v, z
    add(n, "cotton", sheet(skirt, 130, 4, thick=.0008))
    for z in (z0+.05, z1-.05):
        add(n, "enamel", rod((x1-.08, FLOOR, z), (x1-.08, top-.05, z), .02), rod((x0+.10, FLOOR, z), (x0+.10, top-.05, z), .02))
    # A rack with two plates, a cup and a folded cloth. The good platter leaned beside it.
    for k in range(7):
        z = -6.50+k*.045
        add(n, "steel", tube(curve([(1.30, top+.008, z), (1.31, top+.10, z), (1.45, top+.10, z), (1.46, top+.008, z)], 3), .0016, n=4))
    for z in (-6.47, -6.38):
        add(n, "china", lathe([(0, 0), (.055, .001), (.062, .006), (.108, .017), (.110, .019), (.060, .009), (0, .004)], 20).turn("x", 82).move(1.38, top+.115, z))
    add(n, "cotton", sheet(lambda u, v: (1.30+.26*u, top+.012+.004*np.sin(9*u+4*v), -5.98+.16*v), 12, 8, thick=.006))


PLATE = [(0., .000), (.100, .000), (.106, -.004), (.112, .000), (.122, .009), (.176, .021), (.180, .0235), (.177, .0255), (.120, .0140), (.108, .0060), (0., .0050)]


def platter():
    # Its face looks along +Y here. The place stands it on its rim.
    add("platter", "platter", _flat_uv(lathe(PLATE, 56), .182))
    rng = np.random.default_rng(1911)
    # Broken along spokes and rings. Every piece keeps its curve and lies as it fell.
    top = np.array([(.0, .005), (.108, .006), (.120, .014), (.177, .0255), (.180, .0235)])
    under = np.array([(.0, .0), (.106, -.003), (.122, .009), (.176, .021), (.180, .0235)])
    spokes = np.sort(rng.uniform(0, 2*pi, 9)+np.arange(9)*.0)
    spokes = np.linspace(0, 2*pi, 10)[:-1]+rng.uniform(-.22, .22, 9)
    k = 0
    for i in range(9):
        a0, a1 = spokes[i], spokes[(i+1) % 9]+(2*pi if i == 8 else 0)
        split = rng.uniform(.075, .125)
        for r0, r1 in ((.004, split), (split, .180)):
            wob = rng.uniform(-.10, .10, 2)
            jag = lumps(100+k, .03)

            def skin(face, r0=r0, r1=r1, a0=a0, a1=a1, wob=wob, jag=jag):
                def f(u, v):
                    r = r0+(r1-r0)*v
                    a = a0+(a1-a0)*u+(wob[0]*(1-u)+wob[1]*u)*(v-.5)
                    q = np.stack([r*np.sin(a), 0*r, r*np.cos(a)], -1)
                    inner = (v < .02) & (r0 > .01) | (v > .98) & (r1 < .17)
                    r = r+.004*jag(q.reshape(-1, 3)).reshape(r.shape)*inner
                    return r*np.sin(a), np.interp(r, face[:, 0], face[:, 1]), r*np.cos(a)
                return f
            piece = join([sheet(skin(top), 8, 6, back=False), sheet(skin(under), 8, 6, back=False)])
            under_half = len(piece.p)//2
            piece.n[under_half:] *= -1
            piece = Mesh(piece.p, piece.n, piece.t, piece.e, piece.uv, piece.tone)
            piece = _flat_uv(piece, .182)
            c = piece.p.mean(0)
            away = np.array([c[0], 0, c[2]])/max(.02, np.hypot(c[0], c[2]))
            throw = rng.uniform(.03, .30)*(1.1 if r1 > .17 else .5)
            piece = piece.move(*(-c)).turn("y", rng.uniform(-70, 70)).turn("x", rng.choice([0, 180], p=[.72, .28])+rng.uniform(-7, 7)).turn("z", rng.uniform(-7, 7))
            low = piece.p[:, 1].min()
            at = c*[1, 0, 1]+away*throw
            add("shards", "platter", piece.move(at[0], .001-low, at[2]))
            k += 1
    for _ in range(46):
        a, r, s = rng.uniform(0, 2*pi), rng.uniform(.05, .62), rng.uniform(.002, .008)
        add("shards", "china", box(s, s*.5, s*.8, s*.1).turn("y", rng.uniform(0, 90)).move(r*sin(a), s*.25, r*cos(a)))


def _flat_uv(m, r):
    m.uv = np.stack([.5+m.p[:, 0]/(2*r), .5+m.p[:, 2]/(2*r)], 1)
    return m


def table():
    n = "table"
    x0, x1, z0, z1, top = .72, 1.66, -5.25, -4.25, 1.10
    cx, cz = (x0+x1)/2, (z0+z1)/2
    add(n, "laminate", plate(rounded(x1-x0, z1-z0, .07, 4), .028, .002).turn("x", -90).move(cx, top-.028, cz))
    edge = np.array(rounded(x1-x0+.004, z1-z0+.004, .072, 4))
    ring = [(cx+a, top-.016, cz+b) for a, b in edge]
    add(n, "chrome", tube(ring, .0035, .015, 6, closed=True, up=(0, 1, 0)).kept(.6))
    for sx in (-1, 1):
        for sz in (-1, 1):
            a, b = cx+sx*.36, cz+sz*.39
            add(n, "chrome", tube(curve([(a-.05*sx, top-.04, b-.05*sz), (a, top-.10, b), (a+.02*sx, FLOOR+.35, b+.02*sz), (a+.035*sx, FLOOR+.008, b+.035*sz)], 5), .014, n=8))
            add(n, "rubber", lathe([(0, 0), (.019, 0), (.018, .024), (.0, .026)], 10).move(a+.035*sx, FLOOR, b+.035*sz))
    add(n, "laminate", block((x0+.09, top-.09, z0+.09), (x1-.09, top-.028, z1-.09)).shade(.7))
    # Pillbox of seven days. Tonight's lid is the only one that is still shut.
    for i in range(7):
        x, z = .95+i*.03, -4.95
        add("pillbox", "bluebox", block((x-.0145, top, z-.018), (x+.0145, top+.016, z+.018), .002))
        if i == 5: add("pillbox", "bluebox", block((x-.013, top+.016, z-.017), (x+.013, top+.0185, z+.017), .001).shade(1.15))
        else:
            lid = block((-.013, 0, -.034), (.013, .0022, 0), .001).turn("x", 68).move(x, top+.017, z-.017)
            add("pillbox", "bluebox", lid.shade(1.15))
            add("pillbox", "void", block((x-.0115, top+.0162, z-.0145), (x+.0115, top+.0166, z+.0145), .0001))
    for name, x, z, pill in (("white", .86, -4.72, "white"), ("yellow", .98, -4.62, "yolk")):
        add(name, "amber", lathe([(0, 0), (.0165, 0), (.0170, .002), (.0170, .050), (.0145, .054), (.0145, .058)], 24).move(x, top, z))
        add(name, "ivory", lathe([(0, .076), (.0160, .076), (.0172, .073), (.0172, .058), (.0150, .057)], 26, .001, 2).move(x, top, z))
        label = [(x+.01725*sin(a), z+.01725*cos(a)) for a in np.linspace(-1.5, 1.5, 15)]
        rows = np.array([[(p, top+y, q) for y in (.010, .046)] for p, q in label])
        norm = np.array([[(sin(a), 0, cos(a))]*2 for a in np.linspace(-1.5, 1.5, 15)])
        m = strip(rows, norm, np.ones((15, 2)))
        m.uv = np.array([[(i/14, 1-j) for j in (0, 1)] for i in range(15)]).reshape(-1, 2)
        add(name, "label_"+name, m)
        rng = np.random.default_rng(len(name))
        for _ in range(9):
            a, r = rng.uniform(0, 2*pi), rng.uniform(0, .010)
            t = lathe([(0, 0), (.004, 0), (.0045, .001), (.0045, .0022), (.004, .0032), (0, .0036)], 5).turn("x", rng.uniform(-60, 60))
            add(name, pill, t.move(x+r*sin(a), top+rng.uniform(.004, .022), z+r*cos(a)))
    add("cutter", "bluebox", block((1.135, top, -4.765), (1.185, top+.018, -4.675), .004, 2))
    add("cutter", "bluebox", block((-.024, 0, -.044), (.024, .009, .044), .004, 2).move(0, 0, .044).turn("x", -48).move(1.16, top+.019, -4.764).shade(1.1))
    add("cutter", "steel", block((1.158, top+.022, -4.75), (1.1595, top+.034, -4.72), .0002))
    for i, z in enumerate((-4.9, -4.8, -4.7)):
        name = "glass" if i == 1 else "glasses"
        add(name, "glass", tumbler().move(1.36, top, z))
    # Oil lamp with its wick turned low. The lights went at eleven.
    lamp("oil", 1.30, top, -5.05)


def tumbler():
    return lathe([(0, .006), (.0245, .006), (.0275, .012), (.0330, .112), (.0338, .1135), (.0345, .112), (.0292, .002), (.027, 0), (0, 0)], 18, .0006)


def lamp(name, x, y, z):
    add(name, "glass_green", lathe([(0, 0), (.062, 0), (.065, .004), (.050, .016), (.022, .034), (.020, .050), (.052, .068), (.062, .092), (.055, .120), (.026, .134), (.022, .138)], 24, .002).move(x, y, z))
    add(name, "brass", lathe([(.024, .136), (.028, .138), (.028, .156), (.034, .160), (.036, .176), (.022, .186), (.010, .192), (0, .193)], 24).move(x, y, z))
    add(name, "brass", rod((x+.030, y+.165, z), (x+.056, y+.165, z), .0018), lathe([(0, 0), (.010, 0), (.010, .003), (0, .003)], 12, axis="x").move(x+.056, y+.165, z))
    add(name, "chimney", lathe([(.030, .170), (.034, .205), (.040, .228), (.036, .256), (.0245, .300), (.0235, .372), (.0250, .376)], 20, .001).move(x, y, z))
    flame = lathe([(0, 0), (.0045, .003), (.0052, .008), (.003, .017), (0, .025)], 12)
    flame = flame.like(flame.p*[1.5, 1, .45], flame.n)
    add(name, "flame", flame.move(x, y+.193, z))


def phone():
    n = "phone"
    x, y, z = -1.80, 1.62, -6.15
    # Wall set of the fifties, ivory gone yellow. It faces +X.
    shell = box(.150, .215, .085, .022, 4, cut=(3, 4, 0)).warp(lambda p: p*np.stack([1-.10*(p[:, 1]+.107)/.215*(p[:, 2] > 0), 1+0*p[:, 1], 1-.32*(p[:, 1]+.107)/.215], 1))
    add(n, "ivory", shell.turn("y", 90).move(x+.043, y-.01, z).shade(dirt(8, .12, .18)))
    dial = [lathe([(0, .004), (.017, .004), (.018, .0055), (.020, .003), (.036, .003), (.038, 0)], 26, axis="x")]
    add(n, "chrome", dial[0].move(x+.082, y-.035, z))
    add(n, "void", lathe([(0, .002), (.041, .002), (.044, 0)], 26, axis="x").move(x+.0805, y-.035, z).shade(3.))
    for k in range(10):
        a = .9+k*.52
        add(n, "ivory", lathe([(0, .0012), (.0048, .0012), (.0052, 0)], 12, axis="x").move(x+.0852, y-.035+.0275*cos(a), z+.0275*sin(a)).shade(.75))
    for s in (-1, 1):
        add(n, "chrome", box(.030, .012, .012, .004, 3).move(x+.075, y+.088, z+.034*s))
    # The receiver has its own origin: it is lifted.
    r = "receiver"
    bar = tube(curve([(0, .085, 0), (.022, .055, 0), (.028, 0, 0), (.022, -.055, 0), (0, -.085, 0)], 8), .012, .016, 14, up=(0, 0, 1))
    add(r, "ivory", bar)
    for s in (-1, 1):
        cup = lathe([(0, -.002), (.026, -.002), (.030, .002), (.030, .012), (.022, .022), (.0, .026)], 26, .002, 2, axis="x").move(-.022, 0, 0).turn("z", -12*s).move(0, .092*s, 0)
        add(r, "ivory", cup)
        for k in range(6): add(r, "void", lathe([(0, .0003), (.0018, .0003)], 6, axis="x").turn("z", 180).move(-.0243, .092*s+.010*cos(k*pi/3), .010*sin(k*pi/3)))
    add("cord_down", "ivory", coil([(0, 0, 0), (.004, -.02, 0), (.002, -.30, 0), (0, -.60, 0), (0, -.625, 0)], 60))
    # Its own origin is where the cord leaves the set. The receiver hangs by its mouthpiece.
    hang = [(x+.05, y-.115, z-.045), (x+.055, y-.35, z-.05), (x+.06, y-.60, z-.02), (x+.055, y-.36, z+.02), (x+.07, y-.13, z+.005)]
    add("cord_up", "ivory", coil(hang, 84))


def coil(points, turns):
    t = np.linspace(0, 1, turns*5)
    hang = curve(points, 60)
    path = np.stack([np.interp(t, np.linspace(0, 1, len(hang)), hang[:, i]) for i in range(3)], 1)
    a = t*2*pi*turns
    return tube(path+.0062*np.stack([np.cos(a), 0*a, np.sin(a)], 1), .0016, n=4).shade(.85)


def pan():
    add("pan", "enamel", lathe([(0, .004), (.105, .004), (.118, .012), (.142, .098), (.150, .102), (.153, .099), (.146, .096), (.121, .004), (.108, 0), (0, 0)], 40, .002).move(-.55, FLOOR, -7.35))
    add("pan", "water", lathe([(0, .046), (.127, .046)], 40).move(-.55, FLOOR, -7.35))


# Stair and landing --------------------------------------------------------------

def stairs():
    n = "stairs"
    w = .98
    rng = np.random.default_rng(1926)
    for i in range(1, 13):
        y, z = FLOOR+i*RISE, FOOT+(i-1)*TREAD
        deep = TREAD+.026 if i < 12 else .09
        board = box(w, .030, deep, .009, 1, cut=(8, 0, 0))
        off = rng.uniform(-.05, .05)

        # Seventy years of the same two feet: dished either side of the middle, the nose worst.
        def worn(p, off=off, deep=deep, i=i):
            feet = np.exp(-((p[:, 0]-off-.13)/.11)**2)+np.exp(-((p[:, 0]-off+.12)/.11)**2)
            nose = smooth(deep*.4, -deep/2, p[:, 2])
            drop = (.0065*feet*(.35+.65*nose))*(p[:, 1] > 0)
            tilt = -.006*(p[:, 0]/w+.5)*(i == 5)
            return p+np.stack([0*drop, tilt-drop, 0*drop], 1)
        tone = lambda p, off=off: 1-.42*np.exp(-((p[:, 0]-off)/.24)**2)*(p[:, 1] > .005)*smooth(.10, -.10, p[:, 2])
        board = board.warp(worn)
        board = board.shade(1.12-tone(board.p)*.12)
        board.e = np.minimum(board.e, np.where(board.p[:, 1] > .002, 1-.75*np.exp(-((board.p[:, 0]-off)/.21)**2), 1))
        add(n, "tread", board.move(STAIR_X, y-.015, z+deep/2-.026))
        add(n, "riser", slab((STAIR_X-w/2, y-RISE, z), (STAIR_X+w/2, y-.028, z+.018)).shade(dirt(40+i, .3, .25, y-RISE+.06, y-RISE)))
        if i == 5:      # one nail stands proud
            add(n, "steel", lathe([(.0035, 0), (.0038, .0025), (0, .003)], 8).move(STAIR_X+.31, y, z+.03))
    up = np.array([0, 12*RISE, 12*TREAD])
    x = STAIR_X-w/2+.008
    outline = [(-(FOOT-.05), FLOOR), (-(FOOT-.05), FLOOR+.24), (-(FOOT+11.6*TREAD), UPPER+.16), (-(FOOT+11.6*TREAD), UPPER-.2), (-(FOOT+.35), FLOOR)]
    add(n, "riser", plate(outline, .016, .002).turn("y", 90).move(x-.008, 0, 0))
    # Towards the parlor the string is cut to the steps, so that feet can be seen on them.
    x = STAIR_X+w/2-.004
    steps = []
    for i in range(12): steps += [(-(FOOT+i*TREAD), FLOOR+i*RISE), (-(FOOT+i*TREAD), FLOOR+(i+1)*RISE-.031)]
    outline = steps+[(-(FOOT+12*TREAD), UPPER-.031), (-(FOOT+12*TREAD), UPPER-1.2), (-(FOOT+1.3), FLOOR)]
    add(n, "string", plate(outline, .012, .001).turn("y", 90).move(x-.008, 0, 0))
    # Rail on the outer wall, dark from hands.
    a, b = np.array([-2.885, FLOOR+.98, FOOT-.05]), np.array([-2.885, UPPER+.92, FOOT+11.2*TREAD])
    # Its ends turn into the wall, so that no sleeve is caught.
    way = (b-a)/np.linalg.norm(b-a)
    turn = lambda p, w: [p+w*.030+[-.004, 0, 0], p+w*.050+[-.016, 0, 0], p+w*.056+[-.036, 0, 0]]
    add(n, "rail", tube(np.array(turn(a, -way)[::-1]+list(np.linspace(a, b, 6))+turn(b, way)), .020, .026, 14, caps=True))
    for f in (.08, .5, .92):
        p = a+(b-a)*f
        add(n, "iron", tube(curve([p-[0, .022, 0], p-[.01, .065, 0], p-[.035, .075, 0]], 5), .006, n=8, caps=True))
        add(n, "iron", lathe([(0, .005), (.020, .004), (.024, 0)], 16, axis="x").move(-2.92, p[1]-.075, p[2]))


def panel_door(name, w, h, t, stock, both=True):
    """Four panels. Hinge at z=0, opening towards +Z along its width, faces along X."""
    stile, top, mid, foot = .115, .115, .17, .22
    lock = .80
    solid = [((0, 0), (stile, h)), ((w-stile, 0), (w, h)), ((stile, 0), (w-stile, foot)), ((stile, h-top), (w-stile, h)), ((stile, lock), (w-stile, lock+mid)),
             ((w/2-.05, foot), (w/2+.05, lock)), ((w/2-.05, lock+mid), (w/2+.05, h-top))]
    for k, (a, b) in enumerate(solid):
        add(name, stock, block((-t/2, a[1], a[0]), (t/2, b[1], b[0]), .0012).shade(dirt(60+k, .5, .14, .35, 0)))
    for z0, z1 in ((stile, w/2-.05), (w/2+.05, w-stile)):
        for y0, y1 in ((foot, lock), (lock+mid, h-top)):
            add(name, stock, block((-t/2+.013, y0, z0), (t/2-.013, y1, z1)).shade(.92))
            for s in ((-1, 1) if both else (-1,)):
                bead = mitred([(0, 0), (-.004, .009), (-.013, .008), (-.018, 0)], [(z0, y0), (z1, y0), (z1, y1), (z0, y1)], True, .001)
                bead = Mesh(np.stack([s*(t/2-.013+bead.p[:, 2]), bead.p[:, 1], bead.p[:, 0]], 1), np.stack([s*bead.n[:, 2], bead.n[:, 1], bead.n[:, 0]], 1), bead.t, bead.e, bead.uv, bead.tone)
                add(name, stock, bead)


def her_door():
    # Origin at the hinge. Two centimetres of air under it.
    m = "her_door"
    panel_door(m, .82, 1.99, .040, "paint")
    for stock, parts in fixtures[m].items(): fixtures[m][stock] = [p.move(0, .021, 0) for p in parts]
    add(m, "iron", plate(rounded(.055, .17, .012, 3), .003).turn("y", -90).move(-.020, .95, .75))
    add(m, "iron", plate(rounded(.055, .17, .012, 3), .003).turn("y", 90).move(.020, .95, .75))
    add(m, "void", lathe([(0, .0008), (.0045, .0008)], 10, axis="x").turn("y", 180).move(-.0235, .895, .75))
    for s in (-1, 1):      # its knob turns by itself: the outer one is a fixture of its own
        k = lathe([(0, .052), (.014, .051), (.025, .044), (.0275, .034), (.022, .022), (.010, .015), (.009, 0)], 28, .003, 2, axis="x")
        if s < 0: add("knob", "porcelain", k.turn("y", 180))
        else: add(m, "porcelain", k.move(.022, .97, .75))
    add("knob", "brass", lathe([(.0095, 0), (.0125, 0), (.0125, .010), (.0095, .012)], 18, axis="x").turn("y", 180))
    # Casing and threshold round the opening, seen from the landing.
    c = "casing"
    x = -1.92
    for z0, z1 in ((-1.605, -1.525), (-.685, -.605)):
        add(c, "paint", block((x-.018, UPPER, z0), (x, UPPER+2.10, z1), .004, 2).shade(dirt(71, .4, .15, UPPER+.3, UPPER)))
    add(c, "paint", block((x-.022, UPPER+2.02, -1.63), (x, UPPER+2.12, -.58), .004, 2))
    for z in (-1.522, -.688): add(c, "paint", block((-1.92, UPPER, z-.008), (-1.80, UPPER+2.02, z+.008)))
    add(c, "tread", block((-1.93, UPPER-.004, -1.52), (-1.79, UPPER+.006, -.69), .003, 2))


def chair():
    n = "chair"
    cx, cz, y = -2.67, -.24, UPPER
    seat = box(.40, .022, .38, .009, 3, cut=(8, 0, 8)).warp(lambda p: p-np.stack([0*p[:, 0], .010*np.exp(-(p[:, 0]/.13)**2-(p[:, 2]/.13)**2)*(p[:, 1] > 0), 0*p[:, 0]], 1))
    add(n, "oak", seat.move(cx, y+.445, cz))
    for sx in (-1, 1):
        x = cx+.17*sx
        add(n, "oak", tube([(x, y, cz-.16), (x, y+.22, cz-.158), (x, y+.436, cz-.155)], [.013, .018, .016], n=12))
        add(n, "oak", tube(curve([(x, y, cz+.19), (x, y+.44, cz+.165), (x, y+.72, cz+.172), (x, y+.98, cz+.20)], 5), .016, .015, 12, caps=True))
        add(n, "oak", rod((x, y+.17, cz-.158), (x, y+.17, cz+.178), .010))
    for yy, zz in ((.13, -.159), (.25, -.158)): add(n, "oak", rod((cx-.17, y+yy, cz+zz), (cx+.17, y+yy, cz+zz), .010))
    for yy in (.58, .74, .90):
        z = cz+np.interp(yy, [.44, .72, .98], [.165, .172, .20])
        add(n, "oak", sheet(lambda u, v, yy=yy, z=z: (cx-.16+.32*u, y+yy-.03+.06*v+.008*np.sin(pi*u)*v, z+.022*np.sin(pi*u)), 12, 3, thick=.009))


# Parlor -------------------------------------------------------------------------

def drape(name, x0, x1, seed, full=1.62):
    """Lined cloth, 1.62 m of it, hung on rings. Whatever width it is given, it keeps its length."""
    w = x1-x0
    folds = 8
    rng = np.random.default_rng(seed)
    push = rng.uniform(.75, 1.25, folds*2+2)
    # Amplitude for which the wave is as long as the cloth.
    amp = w/folds/(2*pi)*np.sqrt(max(0, (full/w)**2-1))*1.55
    amp = min(amp, .058)

    def f(u, v):
        s = u*folds
        k = np.interp(s*2, np.arange(folds*2+2), push)
        a = amp*k*(.55+.45*smooth(1., .8, v))*(1+.12*np.sin(7*v+s))
        z = a*np.sin(2*pi*s)+.004*np.sin(23*v+5*s)
        x = x0+w*u+.30*a*np.sin(4*pi*s)+.006*np.sin(6*v+seed)*(1-v)
        y = .012+2.05*v+.010*np.sin(2*pi*s+1)*(1-v)**4
        return x, y, z
    m = sheet(f, folds*8, 7, thick=.0025)
    m = m.shade(lambda p: np.clip(.62+.38*(p[:, 2]/max(amp, .01)*.5+.5), .35, 1.))
    add(name, "velvet", m)
    for k in range(folds+1):
        ring = [(x0+w*k/folds, 2.085+.020*cos(a), .020*sin(a)) for a in np.linspace(0, 2*pi, 9)[:-1]]
        add(name, "brass", tube(ring, .0022, n=3, closed=True))


def curtains():
    # Origins: floor, line of the rod. The left one, as she sees it, is drawn to the outside.
    drape("drape_left", -.545, .545, 11)
    drape("drape_drawn", .17, .545, 11)
    drape("drape_right", -.545, .545, 12)
    n = "rods"
    for cx in (.85, -.85):
        y, z = FLOOR+2.105, -.36
        add(n, "brass", rod((cx-.59, y, z), (cx+.59, y, z), .008, 10))
        for s in (-1, 1):
            add(n, "brass", lathe([(0, .026), (.014, .020), (.016, .010), (.009, 0)], 14, axis="x").turn("y", 0 if s > 0 else 180).move(cx+.59*s, y, z))
            add(n, "brass", tube(curve([(cx+.50*s, y-.004, z), (cx+.50*s, y-.03, z+.10), (cx+.50*s, y-.03, z+.355)], 5), .005, n=8))


def boots():
    # A pair of black rubber boots, toes along -Z, heels to the wall. Size eleven. Nobody has stood
    # in them for a while: the shafts have sunk a little and lean on each other.
    mud = lumps(31, .035)
    for side in (-1, 1):
        key = np.array([(.115, .004, .047, .064), (.16, .018, .050, .057), (.24, .026, .057, .062), (.33, .030, .061, .066), (.345, .030, .062, .066)])
        ys = np.concatenate([np.linspace(.115, .215, 11), np.linspace(.245, .345, 4)])
        at = lambda k: np.interp(ys, key[:, 0], key[:, k])
        # Folds where the foot bends the shaft.
        fold = 1+.075*np.sin((ys-.115)*175+side)*smooth(.215, .150, ys)

        def slack(p, s=side):
            """Squashed at the top, lower in front, leaning inwards."""
            up = smooth(.20, .345, p[:, 1])
            x, z = p[:, 0], p[:, 2]-.030
            return np.stack([x*(1-(.24+.05*s)*up)-s*.016*up+.010*s*up*np.sin(z*38), p[:, 1]+up*(.16*z-.012*np.cos(x*40+s)), .030+z*(1+.13*up)+.006*up], 1)
        shaft = tube(np.stack([0*ys, ys, at(1)], 1), at(2)*fold, at(3)*(1+(fold-1)*1.4), 22, up=(0, 0, 1)).warp(slack)
        foot = []
        for z, hx, hy, y in ((.070, .012, .035, .052), (.062, .031, .046, .058), (.035, .040, .058, .070), (0., .043, .060, .072), (-.045, .043, .047, .059), (-.095, .046, .037, .049), (-.14, .049, .031, .043), (-.175, .043, .027, .039), (-.198, .029, .021, .034), (-.207, .008, .010, .031)):
            foot.append((side*.006*sin((z+.05)*14), y, z, hx, hy))
        foot = np.array(foot)
        vamp = tube(foot[:, :3], foot[:, 3], foot[:, 4], 22, up=(0, 1, 0), power=.86, caps=True)
        outline = [(0, 0, .080), (.030, 0, .066), (.043, 0, .020), (.042, 0, -.05), (.051, 0, -.12), (.046, 0, -.17), (.026, 0, -.205), (0, 0, -.214), (-.026, 0, -.205), (-.044, 0, -.17), (-.047, 0, -.12), (-.041, 0, -.05), (-.043, 0, .020), (-.030, 0, .066), (0, 0, .080)]
        sole = [(side*(.006*(p[2] < -.02)+p[0]), p[2]) for p in curve(outline, 3)[:-1]]
        if side < 0: sole = sole[::-1]
        tread = plate([(x, -z) for x, z in sole], .018, .005).turn("x", -90)
        a = np.linspace(0, 2*pi, 25)[:-1]
        rim = tube(np.stack([.062*np.sin(a), 0*a+.345, .030+.066*np.cos(a)], 1), .0040, n=6, closed=True).warp(slack)
        inner = tube([(0, .344, .030), (0, .24, .026), (0, .17, .018)], [.058, .053, .046], [.062, .058, .054], 22, up=(0, 0, 1)).warp(slack)
        inner = Mesh(inner.p, -inner.n, inner.t, inner.e, inner.uv, inner.tone)
        put = lambda m: m.turn("y", -4*side).move(.082*side, 0, 0)
        for m in (shaft.shade(dirt(20+side, .1, .25, .12, .0)), vamp.shade(dirt(22+side, .1, .35, .10, .0)), tread.shade(.8)):
            # Dried mud up to a hand's breadth, thickest at the welt.
            c = m.p[m.t].mean(1)
            low = c[:, 1] < .030+.030*mud(c)+.018*(c[:, 2] > 0)
            m = put(m)
            for kind, keep in (("mud", low), ("rubber_wet", ~low)):
                if keep.any(): add("boots", kind, Mesh(m.p, m.n, m.t[keep], m.e, m.uv, m.tone))
        add("boots", "rubber_wet", put(rim), put(inner.shade(.5)))
        print_ = plate([(x, -z) for x, z in sole], .0006, .0001).turn("x", -90)
        add("wet_marks", "water", put(print_))
    puddle = lumps(9, .16)
    ring = [((.21+.035*puddle(np.array([[sin(a)*.2, 0, cos(a)*.2]]))[0])*sin(a), (.17+.03*puddle(np.array([[sin(a)*.2, .1, cos(a)*.2]]))[0])*cos(a)) for a in np.linspace(0, 2*pi, 40)[:-1]]
    add("wet_marks", "water", plate(ring, .0004, .0001).turn("x", -90).move(0, 0, -.05))


def mat():
    """A rubber mat by the kitchen door, ribbed. Its origin is its middle."""
    add("mat", "rubber", plate(rounded(.62, .40, .02, 4), .006, .001).turn("x", -90))
    for k in range(20): add("mat", "rubber", block((-.29, .005, -.181+k*.0190), (.29, .0095, -.172+k*.0190), .001).shade(1.12))


def sofa():
    n = "sofa"
    y = FLOOR
    # It stands against the stair wall and faces +X. Every part once in cloth, once in plastic.
    parts = [((-1.76, y+.13, -3.08), (-1.02, y+.30, -1.22), .03), ((-1.78, y+.14, -3.10), (-1.55, y+.88, -1.20), .08),
             ((-1.70, y+.20, -3.12), (-1.00, y+.62, -2.90), .085), ((-1.70, y+.20, -1.40), (-1.00, y+.62, -1.18), .085),
             ((-1.58, y+.29, -2.895), (-.98, y+.46, -2.155), .05), ((-1.58, y+.29, -2.145), (-.98, y+.46, -1.405), .05)]
    crease = lumps(77, .11, 9), lumps(78, .045, 9)
    for a, b, r in parts:
        size = np.subtract(b, a)
        cut = tuple(int(max(2, s/.19)) for s in size)
        m = box(*size, r, 2, cut=cut).move(*(np.add(a, b)/2))
        soft = lambda p, a=np.array(a), b=np.array(b): p+np.stack([0*p[:, 0], .014*np.prod(np.sin(pi*np.clip((p[:, [0, 2]]-a[[0, 2]])/(b-a)[[0, 2]], 0, 1)), 1)*(p[:, 1] > a[1]+.05), 0*p[:, 0]], 1)
        m = m.warp(soft)
        add(n, "brocade", m)
        size = size+.012
        film = box(*size, r+.005, 3, cut=tuple(int(max(3, s/.15)) for s in size)).move(*(np.add(a, b)/2)).warp(soft)
        film = film.warp(lambda p: p*1.+.0030*crease[0](p)[:, None]*np.array([.4, 1, .4])+.0012*np.abs(crease[1](p))[:, None]*np.array([.5, 1, .5]))
        add(n, "plastic", film)
    for z in (-3.02, -1.28):
        for x in (-1.70, -1.08): add(n, "oak", tube([(x, y, z), (x, y+.14, z)], [.014, .024], n=10))


def photographs():
    n = "photographs"
    rng = np.random.default_rng(7)
    for i in range(5):
        w, h = [(.20, .26), (.15, .20), (.26, .20), (.13, .18), (.18, .24)][i]
        z, y = -3.35+i*.42, FLOOR+1.42+[.02, -.06, .05, .10, -.02][i]
        f = mitred([(0, 0), (0, .013), (-.006, .017), (-.018, .012), (-.022, .006)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], True, .001)
        tilt = rng.uniform(-1.8, 1.8)
        put = lambda m: m.turn("z", tilt).turn("y", -90).move(1.80, y, z)
        add(n, "oak", put(f))
        pane = sheet(lambda u, v: ((u-.5)*(w-.03), (v-.5)*(h-.03), 0*u+.005), 1, 1, cell=(i/5, 0, .2, 1), back=False)
        add(n, "photo", put(pane))
    # A low table with a doily and a cup nobody has used for years.
    add(n, "oak", block((1.08, FLOOR+.42, -2.58), (1.74, FLOOR+.45, -1.92), .008, 3))
    for x in (1.13, 1.69):
        for z in (-2.53, -1.97): add(n, "oak", tube([(x, FLOOR, z), (x, FLOOR+.42, z)], [.012, .02], n=10))
    add(n, "cotton", lathe([(0, .0015), (.14, .0015), (.143, 0)], 40).move(1.42, FLOOR+.45, -2.25))


# Alice --------------------------------------------------------------------------

def alice():
    """Eighty-one, 1.51 m, from behind: hair pinned up, a cardigan over a nightgown.
    She looks along -Z. There is nothing in front of her head but hair in shadow."""
    n = "alice"

    def body(rows, seg=44, wrinkle=0., seed=1, folds=0.):
        rows = np.array(rows, float)          # height, half width, half depth, z
        t = np.linspace(0, 1, len(rows)*5)
        r = np.stack([np.interp(t, np.linspace(0, 1, len(rows)), smooth_line(rows[:, k])) for k in range(4)], 1)
        ang = np.linspace(0, 2*pi, seg+1)
        f = lumps(seed, .10, 9)
        low = smooth(.9, .1, r[:, 0])
        ring = 1+folds*low[:, None]*np.sin(ang*13+.6*np.sin(ang*4))[None]
        p = np.stack([r[:, 1:2]*np.sin(ang)[None]*ring, np.repeat(r[:, :1], seg+1, 1), r[:, 3:]+r[:, 2:3]*np.cos(ang)[None]*ring], -1)
        q = p.reshape(-1, 3)
        out = np.stack([np.sin(ang), 0*ang, np.cos(ang)], 1)
        p = p+wrinkle*(f(q*[1, 1.9, 1]).reshape(p.shape[:2])[..., None])*out[None]
        du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0)
        du[:, [0, -1]] = (du[:, [0]]+du[:, [-1]])/2
        nn = np.cross(dv, du)
        nn /= np.maximum(np.linalg.norm(nn, axis=2, keepdims=True), 1e-9)
        nn *= np.sign((nn*out[None]).sum(-1, keepdims=True))
        return strip(p, nn, np.ones(p.shape[:2]))
    add(n, "gown", body([(.10, .205, .185, .0), (.30, .200, .175, .0), (.55, .190, .160, .005), (.80, .180, .145, .01), (.95, .17, .13, .01)], folds=.055, wrinkle=.003, seed=5))
    knit = body([(.72, .196, .165, .010), (.76, .205, .170, .010), (.90, .200, .160, .014), (1.05, .188, .145, .018), (1.17, .186, .128, .018), (1.245, .165, .105, .008), (1.285, .110, .078, -.006), (1.315, .062, .058, -.016)], wrinkle=.0045, seed=6)
    add(n, "knit", knit)
    for k in range(3): add(n, "knit", tube([(.197*sin(a), .725+.012*k, .010+.167*cos(a)) for a in np.linspace(0, 2*pi, 41)[:-1]], .0052, n=6, closed=True).shade(.92))
    add(n, "knit", tube([(.066*sin(a), 1.312, -.014+.060*cos(a)) for a in np.linspace(0, 2*pi, 25)[:-1]], .009, n=8, closed=True))
    # The left arm holds the cardigan shut in front, the right one is out on the rail. No hand leaves its sleeve.
    left = curve([(-.118, 1.222, .006), (-.176, 1.150, .014), (-.212, 1.05, .022), (-.215, .95, .01), (-.165, .90, -.10), (-.05, .93, -.17)], 7)
    right = curve([(.118, 1.222, .006), (.180, 1.150, .012), (.226, 1.06, .006), (.262, .985, -.03), (.300, .945, -.13), (.325, .935, -.225)], 7)
    for path in (left, right):
        s = np.linspace(0, 1, len(path))
        wide = (.058-.019*s)*(.72+.28*np.clip(s/.16, 0, 1))+.004*np.sin(s*31)+.007*np.exp(-((s-.98)/.03)**2)
        add(n, "knit", tube(path, wide, wide*.94, 18, caps=True))
    # The collar of the nightgown stands up under the hair and is all there is of a neck.
    neck = lathe([(.062, 1.295), (.055, 1.330), (.0535, 1.362), (.057, 1.374), (.054, 1.376), (.048, 1.355)], 28, .001, 2).warp(lambda p: p*[1+.02, 1, 1.06]).move(0, 0, -.018)
    add(n, "gown", neck.shade(dirt(83, .06, .12)))
    skull = body([(1.335, .040, .044, -.024), (1.355, .062, .078, -.030), (1.40, .074, .092, -.028), (1.445, .077, .095, -.027), (1.485, .066, .080, -.028), (1.508, .036, .044, -.030), (1.513, .004, .005, -.030)], seg=40, wrinkle=.0012, seed=8)
    add(n, "hair", skull)
    rng = np.random.default_rng(81)
    for k in range(80):            # strands combed back and up into the knot
        a = rng.uniform(-2.5, 2.5)
        y = rng.uniform(1.35, 1.49)
        w = np.interp(y, [1.35, 1.40, 1.445, 1.49], [.055, .075, .078, .062])
        d = np.interp(y, [1.35, 1.40, 1.445, 1.49], [.070, .093, .096, .075])
        a0 = np.array([w*sin(a), y, -.028+d*cos(a)])
        knot = np.array([rng.uniform(-.018, .018), 1.445+rng.uniform(-.018, .018), .072])
        mid = (a0+knot)/2
        out = mid-[0, 1.43, -.028]
        mid = np.array([0, 1.43, -.028])+out/np.linalg.norm(out/[.080, .085, .100])*1.012
        add(n, "hair", tube(curve([a0, mid, knot], 5), .0017, .0011, 4).shade(rng.uniform(.82, 1.08)))
    for k in range(5):             # the knot itself
        a = np.linspace(0, 2*pi, 25)[:-1]
        r = .026-.004*k
        add(n, "hair", tube(np.stack([r*np.sin(a), 1.445+r*np.cos(a), .074+.006*k+.004*np.sin(2*a+k)], 1), .0085, .0075, 8, closed=True).shade(.9+.03*k))
    for x in (-.012, .016): add(n, "steel", rod((x, 1.470, .096), (x*1.6, 1.428, .100), .0009, 5))
    for s in (-1, 1):
        m = box(.082, .060, .235, .026, 5, cut=(0, 0, 6)).move(.075*s, .030, -.03)
        add(n, "slipper", m)
        add(n, "shade", tube([(.075*s, .05, .02), (.075*s, .16, .01)], .030, n=12))


def smooth_line(v):
    return np.asarray(v, float)


# --------------------------------------------------------------------------------

def export():
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, extra=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(extra or {})})
        return len(accessors)-1
    total = 0
    for name, stocks in fixtures.items():
        for stock, parts in stocks.items():
            m = join(parts)
            if not np.isfinite(m.p).all() or not np.isfinite(m.n).all(): raise ValueError(f"{name} {stock}: not a number")
            total += len(m.t)
            p = m.p.astype("<f4")
            colour = np.clip(np.column_stack([m.tone, m.e])*200+.5, 0, 255).astype("u1")      # 200 is white: tones up to 1.27
            at = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}),
                  "NORMAL": put(m.n.astype("<f4"), "VEC3", 5126, 34962), "COLOR_0": put(colour, "VEC4", 5121, 34962, {"normalized": True}),
                  "TEXCOORD_0": put(m.uv.astype("<f4"), "VEC2", 5126, 34962)}
            meshes.append({"name": f"{name}__{stock}", "primitives": [{"attributes": at, "indices": put(m.t.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]})
            nodes.append({"name": f"{name}__{stock}", "mesh": len(meshes)-1})
        print(f"{name:14s}{sum(len(m.t) for q in stocks.values() for m in q):7d}  {', '.join(stocks)}")
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0", "generator": "tools/town/house/things.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    OUT.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
    print(f"{OUT.relative_to(ROOT)}  {total} triangles  {OUT.stat().st_size} bytes")


if __name__ == "__main__":
    for make in (icebox, drainboard, platter, table, phone, pan, stairs, her_door, chair, curtains, boots, mat, sofa, photographs, alice): make()
    export()
