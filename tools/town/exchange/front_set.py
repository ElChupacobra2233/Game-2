"""The exchange from the lot: block front, doors, steps, rail, meter, roof, apple tree.

	python tools/town/exchange/front_set.py		# game/town/exchange/front.glb, with the baked shade

For the open-air kit. One surface for every stock, its colour in COLOR_0, and in
its alpha the share of the sky (tools/kit/shade.py). UV2 and UV3 hold the lamps:
group 0 is
the headlight of the truck, group 2 the lamp of the pole to the west. Nodes: front, sign (UV 0..1 over
papers/sign.png) and leaf_front, the lot's half of the east door, which turns about its
hinge together with leaf of house_set.py. FINISH says what each stock is made of.
"""
from math import pi, sin, cos
from pathlib import Path
from struct import pack
import json
import subprocess
import sys

HERE = Path(__file__).resolve().parent
for where in (HERE, HERE.parents[1]/"kit"):
    if str(where) not in sys.path: sys.path.append(str(where))
import numpy as np
from front_sheets import WOOD
from house_set import (DOOR, FRONT, HEAD, LEAF, SILL, SHADE, between, brick, ceiling, front_sash, half, lean, leaf_parts, oriented, pressed, reveal, squares, threshold, turned)
from shapes import Mesh, box, curve, dirt, join, lathe, lumps, mitred, plate, quad, rounded, run, sheet, smooth, strip, tube

ROOT = HERE.parents[2]
OUT = ROOT/"game"/"town"/"exchange"
GROUND = -.72
WESTEND, EASTEND = -1.23, 10.40
HINGE = (.78, 0, -.11)

# stock: colour, rough, metal, grain. For air.plain(). Those in SHEETS have
# sheets in game/town/exchange/front.gd, and their colour is only a tint.
FINISH = {
    "block": ("dcdacf", .9, 0, 0), "cement": ("c9c7bc", .92, 0, 0), "door_wood": ("f4f4f4", .62, 0, .55), "timber": ("4c4238", .85, 0, 1),
    "sash_paint": ("4a5346", .6, .1, 0), "zinc": ("6e726f", .55, .8, 0), "iron": ("2a2624", .7, .5, 0), "brass": ("8a6f3e", .4, .9, 0),
    "enamel": ("2f4a3a", .3, 0, 0), "enamel_in": ("c9c6b8", .35, 0, 0), "felt": ("26272a", .95, 0, 0), "porcelain": ("8f938c", .25, 0, 0),
    "bark": ("e8e6e0", .95, 0, .8), "leaf": ("5d4a26", .8, 0, 0), "apple": ("1d1512", .55, 0, 0), "pane": ("10140f", .06, 0, 0), "bulb": ("e8dcc0", .3, 0, 0), "sign": ("2a2a28", .8, 0, 0),
}


SHEETS = ("block", "cement", "door_wood", "bark")


def tangents(m):
    """Which way u runs on every corner, and on which side of it the picture has its top."""
    a, b, c = (m.p[m.t[:, k]] for k in range(3)); u, v, w = (m.uv[m.t[:, k]] for k in range(3))
    (s1, t1), (s2, t2) = (v-u).T, (w-u).T
    d = s1*t2-s2*t1; d = np.sign(d)
    side, up = (((b-a)*t2[:, None]-(c-a)*t1[:, None])*d[:, None]), (-((c-a)*s1[:, None]-(b-a)*s2[:, None])*d[:, None])
    T, U = np.zeros_like(m.p), np.zeros_like(m.p)
    for k in range(3): np.add.at(T, m.t[:, k], side); np.add.at(U, m.t[:, k], up)
    T -= m.n*(T*m.n).sum(1, keepdims=True)
    size = np.linalg.norm(T, axis=1, keepdims=True)
    lost = size[:, 0] < 1e-9
    T[lost] = np.cross(np.where(abs(m.n[lost, 1:2]) < .9, [[0, 1., 0]], [[0, 0, -1.]]), m.n[lost])
    T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
    return np.c_[T, np.where((np.cross(m.n, T)*U).sum(1) < 0, -1., 1.)]


class Front:
    """As much of a shop as this needs: nodes, stocks, one file."""

    def __init__(self):
        self.nodes, self.at = {}, {}

    def fixture(self, name, at=(0, 0, 0)):
        self.at[name] = at
        stocks = self.nodes.setdefault(name, {})
        class Part:
            def add(_, stock, *meshes):
                assert stock in FINISH, stock
                stocks.setdefault(stock, []).extend(oriented(m) for m in meshes if len(m.t))
        return Part()

    def write(self, path):
        blob, views, access, meshes, nodes = bytearray(), [], [], [], []
        names = sorted({s for n in self.nodes.values() for s in n})
        def put(a, kind, target, box_=False):
            while len(blob) % 4: blob.append(0)
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target)); blob.extend(a.tobytes())
            d = dict(bufferView=len(views)-1, componentType={"f": 5126, "u": 5125}[a.dtype.kind], count=len(a), type=kind)
            if box_: d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            access.append(d)
            return len(access)-1
        for name, stocks in self.nodes.items():
            prims = []
            for stock, parts in stocks.items():
                m = join(parts)
                srgb = np.array([int(FINISH[stock][0][k:k+2], 16) for k in (0, 2, 4)])/255
                tone = np.asarray(m.tone, float).reshape(len(m.p), -1)
                colour = np.clip(srgb*tone[:, :1]**(1/2.2)*(1+.12*(1-np.asarray(m.e, float).reshape(-1, 1))*(stock not in ("leaf", "apple", "pane"))), 0, 1)
                f = lambda a: np.ascontiguousarray(a, "<f4")
                prims.append(dict(attributes=dict(POSITION=put(f(m.p), "VEC3", 34962, True), NORMAL=put(f(m.n/np.maximum(np.linalg.norm(m.n, axis=1, keepdims=True), 1e-9)), "VEC3", 34962), TEXCOORD_0=put(f(m.uv), "VEC2", 34962), COLOR_0=put(f(np.c_[colour, np.ones(len(colour))]), "VEC4", 34962), **(dict(TANGENT=put(f(tangents(m)), "VEC4", 34962)) if stock in ("door_wood", "bark") else {})),
                                  indices=put(np.ascontiguousarray(m.t.reshape(-1), "<u4"), "SCALAR", 34963), material=names.index(stock)))
            meshes.append(dict(name=name, primitives=prims))
            nodes.append(dict(name=name, mesh=len(meshes)-1, translation=list(map(float, self.at[name]))))
        while len(blob) % 4: blob.append(0)
        text = dict(asset=dict(version="2.0", generator="tools/town/exchange/front_set.py"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes,
                    materials=[dict(name=n) for n in names], accessors=access, bufferViews=views, buffers=[dict(byteLength=len(blob))])
        text = json.dumps(text, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(pack("<III", 0x46546C67, 2, 28+len(text)+len(blob))+pack("<II", len(text), 0x4E4F534A)+text+pack("<II", len(blob), 0x004E4942)+blob)

    def count(self):
        out = {}
        for n, s in self.nodes.items():
            for k, parts in s.items(): out[f"{n}/{k}"] = sum(len(m.t) for m in parts)
        return out


def rough(m, seed, wave, deep):
    a, b, c = lumps(seed, wave), lumps(seed+1, wave), lumps(seed+2, wave)
    return m.like(m.p+np.stack([a(m.p), b(m.p), c(m.p)], 1)*deep, m.n)


# --- Walls, steps, roof -------------------------------------------------------------

def walls(shop):
    fx = shop.fixture("front")
    top = 2.62
    holes = [(DOOR[0], DOOR[1], 0, DOOR[2])]+[(a, b, SILL, HEAD) for a, b in FRONT]
    fx.add("block", squares([WESTEND, EASTEND, *[v for h in holes for v in h[:2]], *np.arange(-1, 10, 1.4)], [GROUND, -.10, .4, 2.145, 2.52, top, *[v for h in holes for v in h[2:]]], lambda u, v: np.stack([u, v, 0*u], 1), (0, 0, 1), holes).shade(lambda p: 1-.10*smooth(.25, -.72, p[:, 1])-.12*smooth(2.1, 2.6, p[:, 1])))
    for x, s in ((WESTEND, -1), (EASTEND, 1)):
        P = [(x, GROUND, 0), (x, GROUND, -6.4), (x, float(ceiling(-6.4)), -6.4), (x, float(ceiling(0)), 0)]
        fx.add("block", Mesh(P, [(s, 0, 0)]*4, [(0, 1, 2), (0, 2, 3)] if s < 0 else [(0, 2, 1), (0, 3, 2)], 1., [(p[2], p[1]) for p in P], .8))
    for a, b in FRONT: fx.add("block", reveal(a, b, SILL, HEAD, 0, -.095, foot=False).shade(.75))
    fx.add("block", reveal(DOOR[0], DOOR[1], 0, DOOR[2], 0, -.065, foot=False).shade(.7))
    # Cast sills: they slope, and the rain has run off their ends.
    for k, (a, b) in enumerate(FRONT):
        fx.add("cement", rough(run([(.050, -.062), (.050, -.008), (-.09, .016), (-.09, -.062)], a-.04, b+.04, .004, ticks=np.linspace(a-.04, b+.04, 5)[1:-1]), 700+k, .1, .003).move(0, SILL, 0).shade(dirt(710+k, .12, .3)))
        fx.add("sash_paint", half(front_sash(k), -.090, True).shade(dirt(720, .15, .35)))
        fx.add("pane", quad((a+.02, SILL+.02, -.088), (b-a-.04, 0, 0), (0, HEAD-SILL-.03, 0)))


def steps(shop):
    fx = shop.fixture("front")
    rng = np.random.default_rng(5)
    x0, x1 = -1.0, 1.07
    for k, (y, z) in enumerate(((-.02, .36), (-.20, .66), (-.38, .96), (-.56, 1.26))):
        back = -.10 if k == 0 else z-.32
        xs = np.linspace(x0-.012*k, x1+.012*k, 9)
        # Worn hollow in the middle, where they stood in the photograph. The nose has gone round.
        worn = lambda x: .010*np.exp(-((x+.02)/.36)**2)
        line = [(back, 0, 0, 1), (z-.055, 0, .05, 1), (z-.018, -.005, .4, .9), (z-.002, -.022, .95, .3), (z, -.060, 1, 0), (z+.004, -.185, 1, 0)]
        rows, nn = [], []
        for zz, yy, a, b in line:
            chip = rng.uniform(0, 1, len(xs))**6*.014*(.2 < a < .97)
            rows.append(np.stack([xs, y+yy-worn(xs)*(yy > -.03)-chip*.7, zz-chip-worn(xs)*.5*(a > .3)], 1)); nn.append(np.tile([0, b, a], (len(xs), 1)))
        rows, nn = np.array(rows), np.array(nn, float)
        m = strip(rows, nn/np.linalg.norm(nn, axis=2, keepdims=True), np.array([1, .9, .3, .3, 1, 1])[:, None]*np.ones(len(xs)))
        if m.n[0]@np.cross(*(m.p[m.t[0, 1:]]-m.p[m.t[0, 0]])) < 0: m = Mesh(m.p, m.n, m.t[:, ::-1], m.e, m.uv, m.tone)
        m.uv = np.stack([m.p[:, 0], m.p[:, 1]-m.p[:, 2]], 1)
        fx.add("cement", m.shade(dirt(730+k, .22, .35)))
        for s, x in ((-1, xs[0]), (1, xs[-1])):
            q = np.array([(x, y-.185, back), (x, y-.185, z+.004), (x, y-.03, z), (x, y-.004, z-.03), (x, y, back)])
            t = [(0, j, j+1) for j in range(1, 4)]
            fx.add("cement", Mesh(q, [(s, 0, 0)]*5, t if s < 0 else [f[::-1] for f in t], 1., q[:, [2, 1]], .8))


def rail(shop):
    fx = shop.fixture("front")
    x, r = 1.03, .0168
    y = lambda z: .83-.41*max(0, z-.16)
    line = curve([(x, .54, .115), (x, .74, .115), (x, .815, .135), (x, y(.19), .19), (x, y(.25), .25), (x, y(.5), .5), (x, y(.74), .74), (x, y(.80), .80), (x, y(.86)-.05, .855), (x, y(.86)-.15, .85)], 1)
    fx.add("iron", tube(line, r, n=8, e=.7, caps=True).shade(dirt(740, .08, .4)))
    fx.add("iron", tube([(x, -.02, .12), (x, .80, .12)], r, n=8, e=.8), tube([(x, -.38, .80), (x, y(.80), .80)], r, n=8, e=.8), tube([(x, .42, .12), (x, y(.80)-.40, .80)], .0135, n=7, e=.8))
    for yy, z in ((-.022, .12), (-.382, .80)): fx.add("iron", turned([(r, .012), (.030, .010), (.046, .008), (.046, 0)][::-1], 10).kept(.5).move(x, yy, z))


def roof(shop):
    fx = shop.fixture("front")
    rise = lambda z: float(ceiling(z))+.075
    a, b, eave, back = WESTEND-.16, EASTEND+.18, .40, -6.62
    # Rafter tails, sawn off in 1951 and never painted since.
    for k, x in enumerate(np.arange(WESTEND+.12, EASTEND, .535)):
        m = brick((x-.0225, -.098, -.01), (x+.0225, 0, eave-.03+.012*sin(k*7)), "Zy")
        m.p[:, 1] += [rise(z) for z in m.p[:, 2]]
        fx.add("timber", m.shade(.72+.2*sin(k*3.1)))
    P = lambda x, z, d=0: (x, rise(z)+d, z)
    under = [P(a, eave), P(b, eave), P(b, 0), P(a, 0)]
    fx.add("timber", Mesh(under, [(0, -1, 0)]*4, [(0, 2, 1), (0, 3, 2)], 1., [(p[0], p[2]) for p in under], .55))
    fx.add("block", quad((WESTEND, 2.60, .0005), (EASTEND-WESTEND, 0, 0), (0, .06, 0)).shade(.45))
    # Felt: torn and curled along the edge, moss where the tree drips.
    xs = np.linspace(a, b, 24)
    rng = np.random.default_rng(9)
    lip = .010+.030*rng.uniform(0, 1, 24)**3
    rows = np.array([[P(x, back, .040) for x in xs], [P(x, eave-.05, .040) for x in xs], [(x, rise(eave)+.036+.4*l, eave+.012+l*.3) for x, l in zip(xs, lip)], [(x, rise(eave)-.006-l, eave+.022) for x, l in zip(xs, lip)]])
    m = strip(rows, np.tile(np.array([[0, 1, -.15], [0, 1, 0], [0, .7, .7], [0, 0, 1]])[:, None], (1, 24, 1)), 1.)
    if m.n[0]@np.cross(*(m.p[m.t[0, 1:]]-m.p[m.t[0, 0]])) < 0: m = Mesh(m.p, m.n, m.t[:, ::-1], m.e, m.uv, m.tone)
    fx.add("felt", m)
    for x, s in ((a, -1), (b, 1)):
        q = [P(x, eave, -.12), P(x, back, -.12), P(x, back, .04), P(x, eave, .04)]
        fx.add("timber", Mesh(q, [(s, 0, 0)]*4, [(0, 1, 2), (0, 2, 3)] if s < 0 else [(0, 2, 1), (0, 3, 2)], 1., None, .8))
    # Half round gutter. It has come off one hook and hangs.
    n = 12
    gx = np.linspace(a-.01, b+.01, n)
    drop = .010*(gx-a)/(b-a)+.045*np.exp(-((gx-7.4)/.9)**2)
    def shell(r, sign):
        ang = np.linspace(-.05, pi+.05, 5)
        rows = np.array([np.stack([gx, rise(eave)-.030-r*sin(t)-drop, .470+r*cos(t)+0*gx], 1) for t in ang])
        nn = np.array([np.tile([0, -sign*sin(t), sign*cos(t)], (n, 1)) for t in ang])
        m = strip(rows, nn, 1.)
        return m if m.n[0]@np.cross(*(m.p[m.t[0, 1:]]-m.p[m.t[0, 0]])) > 0 else Mesh(m.p, m.n, m.t[:, ::-1], m.e, m.uv, m.tone)
    fx.add("zinc", shell(.052, 1).shade(dirt(750, .3, .4)), shell(.050, -1).shade(.4), tube([(gx[0], rise(eave)-.030, .522), *[(x, rise(eave)-.030-d, .522) for x, d in zip(gx[1:], drop[1:])]], .0055, n=5))
    for x in (a-.01, b+.01):
        t = np.linspace(0, pi, 7); q = np.stack([0*t+x, rise(eave)-.030-.052*np.sin(t)-(.01 if x > 0 else 0), .470+.052*np.cos(t)], 1)
        f = [(0, j, j+1) for j in range(1, 6)]; fx.add("zinc", Mesh(q, [(np.sign(x), 0, 0)]*7, f, 1., None, .8))
    y = rise(eave)-.09
    fx.add("zinc", tube(curve([(10.30, y, .47), (10.32, y-.10, .46), (10.30, y-.26, .10), (10.30, y-.38, .055), (10.30, 0, .055), (10.30, -.60, .06), (10.30, -.68, .15)], 1), .033, n=6, e=.9).shade(dirt(755, .2, .4)))
    # The stove went out long before the lamp.
    fx.add("zinc", turned([(.070, 0), (.072, .55), (.066, .56)], 12).move(3.86, rise(-2.2), -2.2).shade(.6), turned([(.150, .60), (.02, .70), (0, .70)], 12).move(3.86, rise(-2.2), -2.2).shade(.6))


# --- Doors ------------------------------------------------------------------------------

def doors(shop):
    def laid(m, by=(0, 0, 0), sill=False):
        """Its place on the picture of both doors. What lies flat goes on the strip under them."""
        p = m.p+by
        y = -.03+(p[:, 2]-.036)*.75 if sill else p[:, 1]
        m.uv = np.stack([(p[:, 0]-WOOD[0])/WOOD[2], 1-(y-WOOD[1])/WOOD[3]], 1)
        return m
    names = {"door_oak": "door_wood", "glass": "pane", "iron": "iron", "brass": "brass"}
    out = lambda stock, m: half(m, 0, True).shade(dirt(760, .25, .12)) if stock != "glass" else half(m, 0, True)
    T = LEAF[2]/2
    fx = shop.fixture("leaf_front", HINGE)
    for stock, m in leaf_parts(-1, 700): fx.add(names[stock], laid(out(stock, m), HINGE))
    x = -LEAF[0]+.062
    fx.add("brass", plate(rounded(.072, .230, .003, 1, x, .861), .0018, .0006).move(0, 0, T).handled(.6))
    grip = [(x, .776, T), (x, .776, T+.034), (x, .790, T+.040), (x, .932, T+.040), (x, .946, T+.034), (x, .946, T)]
    fx.add("brass", tube(grip, .0075, n=7, e=.4), turned([(.017, 0), (.017, .004), (.010, .006), (0, .006)], 12, "z").kept(.5).move(x, 1.165, T))
    fx = shop.fixture("front")
    west = lambda m: m.move(-.78, 0, HINGE[2])
    for stock, m in leaf_parts(1, 720, pressed): fx.add(names[stock], laid(west(out(stock, m))))
    fr = lambda lo, hi, sk: fx.add("door_wood", laid(between(lo, hi, .002, sk).shade(.75)))
    a, b, top = -.78, .78, 2.070
    fr((DOOR[0], 0, -.110), (a, DOOR[2], -.050), "XYyZ"); fr((b, 0, -.110), (DOOR[1], DOOR[2], -.050), "xYyZ"); fr((a, top, -.110), (b, DOOR[2], -.050), "yXxZ")
    fr((-.022, .016, HINGE[2]+T), (.018, 2.06, HINGE[2]+T+.012), "Z")		# Astragal on the leaf that never opens.
    fx.add("door_wood", laid(threshold(True, 7).shade(.7), sill=True))
    fx.add("zinc", between((-.84, 2.098, 0), (.84, 2.103, .045), .001), between((-.84, 2.078, .041), (.84, 2.100, .045), .001))


# --- What was screwed to the wall --------------------------------------------------------

def meter(shop):
    fx = shop.fixture("front")
    X, Y = 2.12, 1.06
    fx.add("zinc", box(.29, .375, .15, .008, inner=9.).move(X, Y, .077).shade(dirt(770, .1, .35)), lean(.30, .012, .17, .002).move(X, Y+.194, .085), lean(.262, .300, .006, .002).move(X+.004, Y-.01, .155))
    fx.add("zinc", turned([(.098, 0), (.098, .018), (.088, .024)], 12, "z").move(X, Y+.03, .158), turned([(.070, .024), (.070, .060), (.055, .078), (0, .084)], 12, "z").shade(.35).move(X, Y+.03, .158))
    fx.add("iron", lean(.02, .034, .012, .002).move(X+.145, Y-.02, .152))
    pipe = lambda pts, r, n=6: fx.add("zinc", tube(curve(pts, 1), r, n=n, e=.9).shade(dirt(771, .2, .3)))
    top = float(ceiling(.40))+.075
    pipe([(X-.05, Y+.19, .055), (X-.05, 1.60, .055), (X-.05, 2.14, .055), (X-.02, 2.27, .075), (X+.10, 2.315, .22), (X+.28, 2.32, .36), (X+.34, 2.36, .425)], .021)
    pipe([(X-.145, Y+.10, .06), (X-.20, Y+.11, .05), (X-.215, Y+.02, .035), (X-.215, .62, .035), (X-.215, .45, .035)], .010, 6)
    pipe([(X+.02, Y-.18, .055), (X+.02, .2, .055), (X+.02, -.70, .055)], .021)
    fx.add("zinc", lean(.07, .10, .05, .003).move(X-.215, .42, .03))
    for x, y, w in ((X-.05, 1.75, .06), (X+.02, .45, .06), (X+.02, -.25, .06), (X-.215, .70, .04)): fx.add("zinc", brick((x-w, y-.011, .0), (x+w, y+.011, .004), "Z"), lean(w*.9, .022, .062, .003).move(x, y, .045))
    mx, mz = X+.37, .425
    fx.add("timber", lean(.092, 1.02, .092, .008).move(mx, 2.56, mz).shade(.6))
    fx.add("iron", brick((mx-.05, 2.44, .05), (mx-.02, 2.47, .40)))
    for k, y in enumerate((2.86, 2.98)):
        fx.add("iron", tube([(mx+.04, y, mz), (mx+.13, y, mz), (mx+.135, y+.02, mz)], .006, n=5))
        fx.add("porcelain", turned([(.012, -.01), (.026, 0), (.028, .022), (.016, .030), (.024, .038), (.020, .058), (0, .064)], 7).move(mx+.135, y+.01, mz))
        # The wires to the pole were cut in 1965. A yard of each was left.
        fx.add("iron", tube(curve([(mx+.135, y+.042, mz+.018), (mx+.20, y-.02, mz+.03), (mx+.235, y-.17, mz+.02), (mx+.22+.03*k, y-.42+.1*k, mz+.03)], 2), .0032, n=3),
               tube(curve([(mx+.12, y+.040, mz), (mx+.08, y-.14, mz+.06), (mx+.01, y-.34, mz+.075), (mx-.03, 2.42, mz+.02), (mx-.03, 2.37, mz)], 1), .0036, n=3))


def lamp(shop):
    """The gooseneck. It is dead."""
    fx = shop.fixture("front")
    n = 14
    line = [(r*.98, h) for r, h in SHADE]
    out, inn = turned(line[:7][::-1], n), turned(line[6:][::-1], n)
    y, z = 2.262, .300
    put = lambda m: m.turn("x", 5).move(0, y, z)
    fx.add("enamel", put(out).shade(dirt(780, .07, .4))); fx.add("enamel_in", put(inn))
    fx.add("zinc", put(turned([(.030, -.049), (.034, -.030), (.034, .030), (.018, .046), (.012, .060)], 12)))
    fx.add("bulb", put(turned([(0, -.127), (.016, -.124), (.030, -.108), (.031, -.088), (.014, -.045)], 8)))
    fx.add("zinc", tube(curve([(0, 2.385, 0), (0, 2.400, .10), (0, 2.415, .20), (0, 2.395, .275), (0, y+.05, z)], 3), .0105, n=7), turned([(.042, 0), (.042, .006), (.022, .018), (.011, .020)], 12, "z").move(0, 2.385, 0))


def sign(shop):
    fx = shop.fixture("sign")
    fx.add("sign", Mesh([(.875, 1.57, .0015), (2.105, 1.57, .0015), (2.105, 2.19, .0015), (.875, 2.19, .0015)], [(0, 0, 1)]*4, [(0, 1, 2), (0, 2, 3)], 1., [(0, 1), (1, 1), (1, 0), (0, 0)]))


# --- The apple tree -------------------------------------------------------------------------

def tree(shop):
    """The one from the photograph. Nobody pruned it for thirty years; one limb lies in the west door."""
    fx = shop.fixture("front")
    rng = np.random.default_rng(1965)
    face = -.110+LEAF[2]/2

    def skin(m, line, n, r, turn=0.):
        """Bark that goes round with the wood: whole tiles about it, and it winds as it grows."""
        rows = len(line); far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        k = max(1, round(2*pi*r/.30)); j = np.arange(n+1)/n
        size = .60 if r > .02 else .30
        uv = np.stack([np.tile(j*k, (rows, 1))+turn*far[:, None], np.tile(-far[:, None]/size, (1, n+1))], 2).reshape(-1, 2)
        ends = m.p[len(uv):]
        m.uv = np.r_[uv, ends[:, [0, 1]]/.3]
        return m

    def limb(points, r, n, seed, step=2, gnarl=.10, caps=True, turn=.45):
        """Knobbed wood along a line."""
        line = curve([(p[0], p[1], p[2]) for p in points], step)
        rr = np.interp(np.linspace(0, 1, len(line)), np.linspace(0, 1, len(r)), r)
        bumps = np.random.default_rng(seed).normal(0, 1, len(line))
        rr = rr*(1+gnarl*bumps*.8)
        m = skin(tube(line, rr, n=n, e=1., caps=caps), line, n, np.median(rr), turn)
        a = lumps(seed, .11)
        q = m.p+m.n*(a(m.p)*np.interp(np.linalg.norm(m.p-line[0], axis=1), [0, 3], [.8, .4])*np.median(rr)*.42)[:, None]
        return m.like(q, m.n), line

    def knuckled(points, r, n, swell=1.42):
        """Wood that turned at every bud it lost: straight between thick joints."""
        p, line, rr = np.array(points, float), [], []
        for i in range(len(p)):
            if i:
                line.append(p[i-1]*.5+p[i]*.5); rr.append((r[i-1]+r[i])*.5*.86)
            line.append(p[i]); rr.append(r[i]*(swell if 0 < i < len(p)-1 else 1))
            if 0 < i < len(p)-1:
                line.append(p[i]+(p[i+1]-p[i])*min(.22, r[i]*1.1/np.linalg.norm(p[i+1]-p[i]))); rr.append(r[i]*1.12)
        line = np.array(line)
        return skin(tube(line, rr, n=n, e=1., caps=True), line, n, r[0], .8), line
    bark = lambda m, k: fx.add("bark", m.shade(dirt(790+k, .09, .45)))
    trunk, _ = limb([(-1.78, -.86, .78), (-1.75, -.62, .75), (-1.70, -.25, .74), (-1.76, .18, .68), (-1.69, .55, .62), (-1.62, .86, .58)], [.235, .168, .140, .132, .140, .120], 10, 1, 2, .05)
    bark(trunk, 0)
    for k, a in enumerate((.3, 1.7, 2.9, 4.4, 5.4)):
        d = np.array([cos(a), 0, sin(a)])
        m, _ = limb([np.array([-1.77, -.48, .765])+d*.09, np.array([-1.77, -.66, .765])+d*.20, np.array([-1.77, -.80, .765])+d*.42], [.075, .062, .02], 5, 20+k, 2)
        bark(m, 1)
    # The heavy limb: over the steps' west end, into the boards, and up again along them.
    lean_, lead = limb([(-1.62, .80, .59), (-1.42, 1.02, .46), (-1.18, 1.10, .27), (-.93, 1.16, .115), (-.72, 1.225, .000), (-.50, 1.32, -.040), (-.28, 1.40, -.032), (-.17, 1.435, .005)], [.112, .095, .086, .080, .074, .066, .056, .047], 9, 2, 2, .09)
    # Where it lies in the door it has grown flat.
    q = lean_.p.copy()
    inside = (q[:, 0] > -.80) & (q[:, 0] < -.05)
    q[inside, 2] = np.maximum(q[inside, 2], face-.022)
    bark(Mesh(q, lean_.n, lean_.t, lean_.e, lean_.uv, lean_.tone), 2)
    # Past the last board it is free, and old: knuckles, and long thin wood from each of them.
    hand, _ = knuckled([(-.19, 1.43, -.002), (-.095, 1.475, .050), (-.045, 1.570, .085), (.030, 1.592, .130)], [.045, .037, .030, .023], 7)
    bark(hand, 2)
    for p, r in (([(.022, 1.590, .125), (.085, 1.560, .165), (.120, 1.475, .180), (.180, 1.440, .200), (.196, 1.365, .196)], .0135),
                 ([(.026, 1.594, .130), (.070, 1.665, .175), (.150, 1.690, .200), (.185, 1.765, .235)], .0125),
                 ([(-.045, 1.568, .085), (-.070, 1.655, .125), (-.030, 1.735, .165), (-.055, 1.820, .200)], .0110),
                 ([(-.094, 1.472, .052), (-.050, 1.420, .100), (-.020, 1.330, .118), (.035, 1.285, .140), (.040, 1.215, .138)], .0120)):
        m, _ = knuckled(p, np.linspace(r, .0032, len(p)), 5, 1.5)
        bark(m, 2)
    # Spurs along it, where it once bore fruit.
    for (x, y, z), way in (((-.60, 1.325, .025), (.2, 1, .5)), ((-.36, 1.340, .040), (-.1, -.6, 1)), ((-.92, 1.215, .165), (.3, .5, 1)), ((-1.22, 1.17, .33), (-.3, 1, .4))):
        p = np.array([x, y, z]); w = np.array(way)/np.linalg.norm(way)
        m, _ = knuckled([p-w*.02, p+w*.030, p+w*.055+[.012, .012, 0]], [.017, .013, .010], 5, 1.25)
        bark(m, 2)
    # Crown to the west and over the roof edge.
    big = [([(-1.62, .82, .58), (-1.66, 1.20, .66), (-1.90, 1.62, .78), (-2.02, 2.05, .74), (-2.32, 2.50, .80), (-2.42, 3.02, .72)], [.100, .080, .070, .055, .040, .020]),
           ([(-1.68, 1.22, .67), (-1.50, 1.60, .92), (-1.36, 2.05, 1.08), (-1.02, 2.42, 1.15), (-.72, 2.62, 1.22)], [.062, .055, .044, .030, .014]),
           ([(-1.95, 1.72, .77), (-2.35, 1.92, 1.05), (-2.80, 1.98, 1.22), (-3.18, 2.20, 1.42)], [.052, .043, .030, .013]),
           ([(-2.03, 2.10, .74), (-1.70, 2.48, .60), (-1.50, 2.92, .52), (-1.12, 3.20, .56)], [.044, .034, .024, .010])]
    lines = [lead[4:]]
    for k, (p, r) in enumerate(big):
        m, line = limb(p, r, 6 if k == 0 else 5, 3+k, 2)
        bark(m, 3+k); lines.append(line[2:])
    # A sawn stub, and it bled.
    m, _ = limb([(-1.72, .50, .66), (-1.82, .60, .82), (-1.86, .66, .90)], [.07, .052, .050], 8, 12, 1); bark(m, 4)
    # Twigs: three sides, zigzag from bud to bud, up more than out.
    ends = []
    def twig(p, way, long, r, deep=0):
        n = max(3, int(long/.14))
        q, w = [np.array(p)], way/np.linalg.norm(way)
        for i in range(n):
            w = w+rng.normal(0, .26, 3)+[0, .10-.05*deep, 0]
            w /= np.linalg.norm(w)
            q.append(q[-1]+w*long/n)
        q = np.array(q)
        bad = np.flatnonzero((q[:, 2] < .06) & (q[:, 1] < 2.95) & (np.arange(len(q)) > 1))
        if len(bad): q = q[:bad[0]]
        if len(q) < 3: return
        fx.add("bark", skin(tube(q, np.linspace(r, r*.35, len(q)), n=3, e=1.), q, 3, r).shade(.8))
        ends.append(q[-1])
        if deep < 1:
            for i in range(1, len(q)-1):
                if rng.random() < .50: twig(q[i], w+rng.normal(0, .8, 3), long*rng.uniform(.3, .6), r*.55, deep+1)
    for k, line in enumerate(lines):
        many = (5, 11, 9, 9, 8)[k]
        for i in np.linspace(len(line)*(.2 if k else .0), len(line)-1, many).astype(int):
            out = rng.normal(0, 1, 3)*[1, .6, 1]+[0, .55, .25]
            twig(line[i], out, rng.uniform(.22, .62)*(.7 if k == 0 else 1), rng.uniform(.0045, .0085))
    ends = np.array(ends)
    for i in rng.choice(len(ends), 18, False):
        # Brown, curled, held by nothing.
        a, l, w = rng.uniform(0, 2*pi), rng.uniform(.045, .07), rng.uniform(.018, .026)
        m = sheet(lambda u, v: ((v-.5)*2*w*np.sin(pi*np.clip(u*.94+.03, 0, 1))**.7, -u*l, .016*np.sin(u*3)+.012*(2*v-1)**2), 2, 2, back=False)
        fx.add("leaf", m.turn("y", a*57).turn("x", rng.uniform(-30, 30)).move(*ends[i]).shade(rng.uniform(.5, 1.1)))
    low = ends[np.argsort(ends[:, 1]+rng.normal(0, .5, len(ends)))]
    for i in range(7):
        r = rng.uniform(.024, .031); p = low[i*4]
        m = turned([(.0, -.82), (.45, -.92), (.92, -.40), (1., .15), (.70, .78), (0, .66)], 7)
        m = rough(m.like(m.p*r, m.n), 60+i, .03, .0018)
        fx.add("apple", m.move(p[0], p[1]-.045, p[2])); fx.add("bark", tube([(p[0], p[1]+.004, p[2]), (p[0]+.003, p[1]-.03, p[2])], .0018, n=3))
    for i in range(3):
        x, z, r = rng.uniform(-2.8, -1.1), rng.uniform(.4, 2.1), rng.uniform(.022, .032)
        m = turned([(0, -.55), (.7, -.6), (1., 0), (.7, .62), (0, .5)], 6); fx.add("apple", rough(m.like(m.p*r, m.n), 80+i, .03, .006).move(x, GROUND+r*.4, z))


ALL = (walls, steps, rail, roof, doors, meter, lamp, sign, tree)


def main(path=OUT/"front.glb"):
    shop = Front()
    for make in ALL: make(shop)
    for k, v in shop.count().items(): print(f"{k:24} {v:6}  {FINISH[k.split('/')[1]]}")
    print(sum(shop.count().values()), "triangles")
    shop.write(path)
    lamps = HERE/"front_lamps.json"
    # The headlight of the truck, and the lamp of the pole on the way home. The gooseneck is dead.
    lamps.write_text(json.dumps([dict(at=[2.78, .15, 8.95], group=0, size=.09, power=40), dict(at=[-36., 6.13, 13.3], group=2, size=.2, power=40)])+"\n")
    if "--plain" not in sys.argv:
        subprocess.run([sys.executable, str(HERE.parents[1]/"kit"/"shade.py"), str(path), f"--lamps={lamps}", f"--ground={GROUND}"], check=True)


if __name__ == "__main__": main()
