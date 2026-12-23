"""Furniture and things of the sheriff's office, in metres.

Run with build/venv/bin/python tools/town/cells/office_prints.py first, then
build/venv/bin/python tools/town/cells/office.py
Writes game/town/cells/office.glb, one node per stock, named fixture__stock.

Whatever stands still is modelled where it stands, see PLAN.md. The keys hang on
the board of the cells and are taken off it, so each of them, key_front to
key_boiler, is modelled round its hook: x to the right, y up, z towards the room.
COLOR_0 holds shelter times a tint in rgb and the exposure of edges in alpha.
"""
from math import pi, sin, cos, hypot
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]/"station"))
sys.path.insert(0, str(HERE))
import hall_set as shop
import wing_set as wing
from hall_set import ROOT, Fixture, rubs
import hall_shapes as shapes
from hall_shapes import Mesh, bump, curve, dirt, join, lumps, sheet, smooth, strip
from office_prints import CELLS, KEYS, SIZE

shop.CELLS, shop.SIZE = CELLS, SIZE		# Folders and sheaves of hall_set.py take their paper from our sheet.
OUT = ROOT/"game/town/cells/office.glb"
HOOKS = [(.42+.133*i, 1.5, -4.92) for i in range(6)]
NAMES = ("key_front", "key_cars", "key_evidence", "key_cells", "key_blank", "key_boiler")
COFFEE = (.105, .050, .026)
BEIGE = np.array([1.22, 1.12, .92])


# --- Shop tools -------------------------------------------------------------
# The same tools as in hall_shapes.py, but without the extra lines that keep the
# wear close to an edge. A room full of things has to be made of fewer triangles.

def ticks(half, r, inner, cut):
    """Lines across one side of a block: its ends, and only the cuts that were asked for."""
    a = half-r
    if not hasattr(cut, "__len__"): cut = [] if cut < 2 else np.linspace(-a, a, int(cut)+1)[1:-1]
    return np.array(sorted({round(t, 6) for t in (-a, a, *[c for c in cut if abs(c) < a-.0015])}))


def box(x, y, z, r=.0015, seg=1, cut=(0, 0, 0), skip=""):
    if r < .010: seg = 1
    # Two or three millimetres of eased edge are nothing from a metre and a half.
    if seg == 1 and (max(x, y, z) < .036 or (r <= .0032 and max(x, y, z) < .33 or r <= .0011) and not np.any(cut)): return chip(x, y, z, skip)
    was, shapes._ticks = shapes._ticks, ticks
    m = shapes.box(x, y, z, r, seg, cut, 9., skip)
    shapes._ticks = was
    half = np.array([x, y, z])/2
    q = min(r, half.min()*.62)
    many = [len(ticks(half[k], q, 9., cut[k])) for k in range(3)]
    at = 0
    for a in range(3):
        u, v = many[(a+1) % 3], many[(a+2) % 3]
        for s in (-1, 1):
            if ("xyz"[a] if s > 0 else "XYZ"[a]) not in skip: m.e[at:at+u*v] = 1.; at += u*v
            at += 2*(seg+1)*many[a]
    return m


def softened(points):
    """Gentle bends need no edge of their own: one line with a slanting normal will do."""
    out = [tuple(points[0])]
    for a, b, c in zip(points[:-2], points[1:-1], points[2:]):
        d, e = np.subtract(b[:2], a[:2]), np.subtract(c[:2], b[:2])
        bend = abs(np.arctan2(d[0]*e[1]-d[1]*e[0], d@e))
        out.append((*b[:2], 0) if len(b) < 3 and bend < .95 else tuple(b))
    return out+[tuple(points[-1])]


def lathe(points, n=20, r=.0008, seg=1, axis="y", inner=.05, keep=0., fine=False):
    if r <= .0010: points = [tuple(p)[:2]+(0,) if len(p) < 3 else p for p in points]
    return shapes.lathe(softened(points), max(6, round(n*.58)), r, seg if fine else 1, axis, inner, keep)


def run(points, x0, x1, r=.0015, seg=1, closed=False, ticks=(), caps="both", inner=.05):
    if r <= .0010: points = [tuple(p)[:2]+(0,) if len(p) < 3 else p for p in points]
    return shapes.run(softened(points), x0, x1, r, 1, closed, ticks, caps, inner)


def mitred(points, corners, closed=True, r=.0008, seg=1, inner=.05, joint=0., cuts=1):
    if r <= .0010: points = [tuple(p)[:2]+(0,) if len(p) < 3 else p for p in points]
    return shapes.mitred(softened(points), corners, closed, r, seg, inner, joint, cuts)


def plate(outline, thick, r=.001, inner=9., base=0.):
    """hall_shapes.plate, but thin sheet is cut square: nobody sees half a millimetre of bevel."""
    n = len(outline)
    square = r < .0016
    m = shapes.plate(outline, thick, 1e-6 if square else r, inner, base)
    m.e[:n] = .8
    if square:
        t = np.asarray(m.t); sides = t[len(t)-4*n:].reshape(n, 4, 3)[:, :2].reshape(-1, 3)
        m = Mesh(m.p, m.n, np.concatenate([t[:len(t)-4*n], sides]), m.e)
        m.e[:n] = .35
    return m


def mirrored(p):
    """The other half of a plate that lies on z = 0."""
    q = p.like(p.p*[1, 1, -1], p.n*[1, 1, -1])
    return Mesh(q.p, q.n, q.t, q.e)


def rivet(r=.0042, h=.0018, n=6):
    return shapes.lathe([(r, -.0004), (r*.86, h*.68, 0), (0, h)], min(n, 7), .0002, axis="z", inner=.05).kept(.25)


def rounded(w, h, r, n=4, cx=0., cy=0.):
    return shapes.rounded(w, h, r, 1 if max(w, h) < .13 else n, cx, cy)


def tube(path, a, b=None, n=8, **kw):
    return shapes.tube(path, a, b, max(3, n-2 if n > 5 else n-1), **kw)


def chip(x, y, z, skip=""):
    """A block too small for an edge of its own: 12 triangles."""
    P, N, T = [], [], []
    half = np.array([x, y, z])/2
    for a in range(3):
        for s in (-1, 1):
            if ("xyz"[a] if s > 0 else "XYZ"[a]) in skip: continue
            c = np.zeros((4, 3)); c[:, a] = s
            c[:, (a+1) % 3], c[:, (a+2) % 3] = (-1, 1, 1, -1), (-1, -1, 1, 1)
            T += [[len(P)*4, len(P)*4+1, len(P)*4+2], [len(P)*4, len(P)*4+2, len(P)*4+3]]
            P.append(c*half); N.append(np.tile(np.eye(3)[a]*s, (4, 1)))
    return Mesh(np.concatenate(P), np.concatenate(N), T, .65)


def screw(r=.0042, turn=0., dome=.0012):
    """Slotted head seen from +Z, with its slot cut dark."""
    head = shapes.lathe([(r, dome*.35, 0), (0, dome*1.1)], 8, .0002, axis="z", inner=.05).kept(.35)
    return head, slot(r*1.6, r*.30).shade(.3).move(0, 0, dome*1.2).turn("z", turn)


def fix(fx, stock, spots, z, r=.0042, seed=1, slot="iron", tone=1.):
    rng = np.random.default_rng(seed)
    for x, y in spots:
        head, cut = screw(r, rng.uniform(0, 180))
        fx.add(stock, head.shade(tone).move(x, y, z)); fx.add(slot, cut.move(x, y, z))


def slot(w, h):
    """A cut in a panel, seen from +Z, painted on."""
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, 0*u), 1, 1, back=False)


def face(name, u=(0., 1.), v=(0., 1.)):
    """Cell of the sheet of prints as (left, top, width, height) in shares of it."""
    x, y, w, h = CELLS[name]
    x, y, w, h = x+w*u[0], y+h*v[0], w*(u[1]-u[0]), h*(v[1]-v[0])
    return ((x+1)/SIZE, (y+1)/SIZE, (w-2)/SIZE, (h-2)/SIZE)


def card(name, w, h, bend=0., back=False, fine=1, cell=None):
    """A flat print facing +Z, or one that has bowed a little."""
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, bend*(2*u-1)**2), fine if bend else 1, 1, cell or face(name), back=back, rim=1.)


def pile(rng, w, d, height, thin, count, top="page_a", slip=.006):
    """Reports and folders on one another, cheaper than heap() of hall_set.py."""
    y, out = 0., []
    for k in range(count):
        h = rng.uniform(*thin)*height
        card = k < count-1 and rng.random() < .55
        tint = np.array([1.02, .84, .56] if card else [1., 1., 1.])*rng.uniform(.72, 1.)
        out.append(shop.slab(w*rng.uniform(.94, 1.03), d*rng.uniform(.94, 1.02), h, rng, "folder" if card else top, .005, 2, tint).turn("y", rng.normal(0, 3.2)).move(rng.normal(0, slip), y, rng.normal(0, slip)))
        y += h+.0003
    return join(out)


def leaf(name, w, d, seed, lift=.004, fine=3, back=False):
    """A sheet that lies on something, face up, its head to -Z. Corners rise by themselves."""
    k = np.random.default_rng(seed).uniform(0, 1, 4)*lift

    def f(u, v):
        up = sum(a*np.maximum(0, 1-np.hypot(u-i, v-j)/.6)**2 for a, (i, j) in zip(k, ((0, 0), (1, 0), (0, 1), (1, 1))))
        return (u-.5)*w, .0004+up, (.5-v)*d
    return sheet(f, fine, fine, face(name), thick=.0003, back=back, rim=1.)


def hung(name, w, h, seed, curl=.012, top=.03, fine=(3, 6)):
    """Paper held at the head: it hangs away from the wall towards its foot."""
    r = np.random.default_rng(seed)
    side, bow = r.uniform(-.6, .6), r.uniform(.4, 1.)*curl

    def f(u, v):
        down = np.clip(1-top-v, 0, 1)
        return (u-.5)*w, (v-.5)*h, .0012+bow*down**2*(1+side*(2*u-1))+.30*curl*down*(2*u-1)**2
    return sheet(f, *fine, face(name), back=False, rim=1.)


def bar(a, b, skip=""):
    """between(), without eased edges: for rails let in flush between their neighbours."""
    a, b = np.minimum(a, b), np.maximum(a, b)
    return chip(*(b-a), skip).kept(.5).move(*((a+b)/2))


def bx(x, y, z, r=.0015, skip=""):
    """A plain block: 44 triangles."""
    return box(x, y, z, r, skip=skip)


def between(a, b, r=.0015, skip="", **kw):
    a, b = np.array(a, float), np.array(b, float)
    size, mid = abs(b-a), (a+b)/2
    return box(*size, r, skip=skip, **kw).move(*mid)


def soft(x, y, z, r, puff=0., seg=2, seed=0, cut=(2, 0, 2)):
    """Upholstery: a round-edged pad with air in it, and dents where somebody sits."""
    m = box(x, y, z, r, seg=seg, cut=cut)
    wave = lumps(seed+77, .16)

    def f(p):
        q = p.copy()
        q[:, 1] += np.sign(p[:, 1])*puff*np.cos(np.clip(p[:, 0]/x*2, -1, 1)*pi/2)*np.cos(np.clip(p[:, 2]/z*2, -1, 1)*pi/2)+.0022*wave(p)
        return q
    return m.warp(f).kept(.7)


def bent(points, r, n=6, count=3, e=.6, low=None, **kw):
    """Wire or cable through points; it does not go below `low`."""
    way = curve(points, min(count, 2) if len(points) > 5 else min(count, 3))
    if low is not None: way[:, 1] = np.maximum(way[:, 1], low)
    return tube(way, r, n=n, e=e, **kw)


def coil(path, r, gauge, turns, steps=5, n=4):
    """Helix round a line: the cord of a receiver."""
    p = curve(path, 14)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    t = np.linspace(0, far[-1], turns*steps+1)
    c = np.stack([np.interp(t, far, p[:, k]) for k in range(3)], 1)
    d = np.gradient(c, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    side = np.cross(d, [.13, 1., .21]); side /= np.linalg.norm(side, axis=1, keepdims=True)
    a = np.arange(len(t))*2*pi/steps
    ease = np.minimum(1, np.minimum(np.arange(len(t)), np.arange(len(t))[::-1])/steps)[:, None]
    return tube(c+r*ease*(np.cos(a)[:, None]*side+np.sin(a)[:, None]*np.cross(d, side)), gauge, n=n, e=.8)


def washer(outer, inner, thick, r=.0004):
    """Flat ring between two loops of as many points, both faces, arrises eased."""
    o, i = np.asarray(outer, float), np.asarray(inner, float)
    if thick < .004: r = 1e-6

    def out(c):
        d = np.roll(c, -1, 0)-np.roll(c, 1, 0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        return np.stack([d[:, 1], -d[:, 0]], 1)
    no, ni = out(o), -out(i)
    flat = lambda c, z: np.column_stack([c, np.full(len(c), z)])
    up, dn = np.array([0, 0, 1.]), np.array([0, 0, -1.])
    pairs = [(flat(i+ni*r, 0), dn, flat(o-no*r, 0), dn, .8), (flat(o, r), flat(no, 0), flat(o, thick-r), flat(no, 0), .5), (flat(o, thick-r), flat(no, 0), flat(o-no*r, thick), up, 0.),
             (flat(o-no*r, thick), up, flat(i-ni*r, thick), up, .8), (flat(i-ni*r, thick), up, flat(i, thick-r), flat(ni, 0), 0.), (flat(i, thick-r), flat(ni, 0), flat(i, r), flat(ni, 0), .5)]
    if thick < .004: pairs = [pairs[k] for k in (0, 1, 3, 5)]
    parts = []
    for a, na, b, nb, e in pairs:
        rows = np.stack([a, b]); rows = np.concatenate([rows, rows[:, :1]], 1)
        n = np.stack([np.broadcast_to(na, a.shape), np.broadcast_to(nb, b.shape)]); n = np.concatenate([n, n[:, :1]], 1)
        parts.append(strip(rows, n, e))
    return join(parts)


def oval(a, b, n=18, power=1.):
    t = np.arange(n)*2*pi/n
    return np.stack([a*np.sign(np.cos(t))*abs(np.cos(t))**power, b*np.sign(np.sin(t))*abs(np.sin(t))**power], 1)


def ring(r, g, n=12, k=5, e=.4):
    t = np.arange(n)*2*pi/n
    return tube(np.stack([r*np.sin(t), r*np.cos(t), 0*t], 1), g, n=k, closed=True, e=e)


def wad(r, seed):
    """A sheet of paper, crumpled in a fist."""
    f, g = lumps(seed, r*1.5), lumps(seed+9, r*.7)
    u, v = np.meshgrid(np.linspace(0, 1, 7), np.linspace(.02, .98, 5), indexing="ij")
    way = np.stack([np.sin(pi*v)*np.cos(2*pi*u), np.cos(pi*v), np.sin(pi*v)*np.sin(2*pi*u)], -1)
    p = way*(r*(1+.22*f(way*r)+.16*g(way*r)))[..., None]
    x, y, w, h = face("crumple")
    m = strip(p, way, .8)
    corner = m.p[m.t]
    n = np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    n = np.where((n*corner.mean(1)).sum(1, keepdims=True) < 0, -n, n)
    uv = np.stack([x+w*u, y+h*v], -1).reshape(-1, 2)[m.t]
    return Mesh(corner.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(corner)*3).reshape(-1, 3), .9, uv.reshape(-1, 2))


def round_print(name, r, n=28, dome=0.):
    """A round face cut out of its cell, towards +Z."""
    x, y, w, h = face(name)
    a = np.arange(n)*2*pi/n
    p = np.concatenate([[[0, 0, dome]], np.stack([r*np.cos(a), r*np.sin(a), 0*a], 1)])
    uv = np.stack([x+w*(.5+p[:, 0]/r*.492), y+h*(.5-p[:, 1]/r*.492)], 1)
    return Mesh(p, np.tile([0, 0, 1.], (n+1, 1)), [(0, k+1, (k+1) % n+1) for k in range(n)], 1., uv)


def tack(fx, x, y, z, seed, place=lambda m: m):
    r = np.random.default_rng(seed)
    head = lathe([(.0024, 0), (.0048, .0068, 0), (0, .0094)], 9, .0002, axis="z").kept(.5)
    tint = ((.9, .28, .20), (.35, .55, .75), (1.1, 1.05, .9), (1., .82, .25), (.3, .3, .3))[int(r.integers(5))]
    fx.add("porcelain", place(head.turn("x", r.uniform(-12, 12)).move(x, y, z).shade(tint)))


def mug(fx, x, z, y, turn, tint, name=None, r=.041, h=.094, fill=None, upside=False):
    """Heavy canteen mug. Glazed, with a bare foot, and a brown line where the coffee stood."""
    t = .0042
    line = [(r*.70, 0), (r*.80, 0), (r, .022, 0), (r, h, .0021), (r-t, h, .0021), (r-t, .013, 0), (0, .0070)]
    body = lathe(line, 23 if name or not upside and z > .1 else 18, .0012).kept(.8)
    inside = (np.hypot(body.p[:, 0], body.p[:, 2]) < r-t*.6) & (body.p[:, 1] > .005)
    stain = np.where(inside & (body.p[:, 1] < h*.75), .62, 1.)[:, None]*np.array([1., .97, .90])
    handle = bent([(0, h*.80, r-.003), (0, h*.86, r+.017), (0, h*.66, r+.033), (0, h*.36, r+.027), (0, h*.24, r-.002)], .0046, 6, 2, .8)
    place = lambda m: (m.turn("x", 180).move(0, h, 0) if upside else m).turn("y", turn).move(x, y, z)
    fx.add("porcelain", place(Mesh(body.p, body.n, body.t, body.e, None, stain*np.asarray(tint))), place(handle.shade(tint)))
    if name:
        a0 = 1.9
        fx.add("prints", place(sheet(lambda u, v: ((r+.0003)*np.cos(a0+(1-u)*2.2-pi), h*(.24+.50*v), (r+.0003)*np.sin(a0+(1-u)*2.2-pi)), 9, 1, face(name), back=False)))
    if fill:
        # The edge climbs the glaze by a millimetre.
        fx.add("porcelain", place(lathe([(r-t-.0002, fill+.0012), (r-t-.002, fill), (0, fill)], 20, 0.).kept(1.).shade(COFFEE)))


# --- Counter ----------------------------------------------------------------

TOP = 1.060
# Kept clear for a cable reel that somebody brings as evidence: 45 by 45 cm round (.02, 1.06, -1.75).


def counter():
    """Oak carcass of 1961 with a linoleum top. The last sixty centimetres lift on two hinges."""
    fx = Fixture("counter")
    front, back, west, split, east = -1.505, -1.995, -2.985, .285, .885
    grain = dirt(701, .7, .16, .30, .02)
    oak = lambda *m: fx.add("oak", *[p.shade(grain) for p in m])
    # Kick board and floor of the carcass.
    oak(between((west, .005, front-.055), (split, .100, front-.040), .001, "Y"), between((west, .005, back+.040), (split, .100, back+.055), .001, "Y"))
    fx.add("oak", between((west, .100, back+.012), (split, .118, front-.012), .001).shade(.75))
    lines = [west, west+.818, west+1.635, west+2.453, split]
    for z, s in ((front, 1), (back, -1)):
        bays = lines if s > 0 else [west, west+1.09, -.780, split]
        out = lambda d0, d1: sorted((z-s*d0, z-s*d1))
        a, b = out(0, .020)
        for k, x in enumerate(bays):
            w = .074
            x0 = min(max(x-w/2, west), split-w)
            oak(bar((x0, .100, a), (x0+w, 1.024, b), "zZ"[s > 0]+"yY"))
        for x0, x1 in zip(bays[:-1], bays[1:]):
            x0, x1 = x0+(.074 if x0 == west else .037), x1-(.074 if x1 == split else .037)
            oak(bar((x0, .100, a), (x1, .196, b-.0004*(s > 0)), "xXY"), bar((x0, .936, a), (x1, 1.024, b-.0004*(s > 0)), "xXy"))
            if s < 0 and x0 > west+.9 and x1 < -.7: continue
            p, q = out(.013, .019)
            oak(between((x0, .196, p), (x1, .936, q), .0006, "xXyY"+"zZ"[s > 0]))
            # Quarter bead round the panel.
            bead = mitred([(-.008, 0), (-.006, .005), (0, .007)], [(-(x1-x0)/2, .196), ((x1-x0)/2, .196), ((x1-x0)/2, .936), (-(x1-x0)/2, .936)], r=.001)
            oak((bead if s > 0 else bead.turn("y", 180)).move((x0+x1)/2, 0, z-s*.0135))
    # Boots have been at the rail in front, and a screwed brass strip has been added.
    fx.add("brass", between((west+.4, .112, front), (split-.02, .158, front+.0014), .0006, "Z", cut=(3, 0, 0)).shade(dirt(702, .25, .5)))
    fix(fx, "brass", [(x, .135) for x in np.linspace(west+.43, split-.05, 6)], front+.0014, .0038, 703, "iron")
    # The open bay on the deputies' side, with what they need every day.
    x0, x1 = west+1.09+.037, -.780-.037
    inner = back+.40
    oak(between((x0-.02, .118, back+.02), (x0, 1.02, inner), .001, "X"), between((x1, .118, back+.02), (x1+.02, 1.02, inner), .001, "x"),
        between((x0, .118, inner), (x1, 1.02, inner+.01), .001, "zxX"), between((x0, .560, back+.022), (x1, .580, inner), .0018, "xXz", cut=(3, 0, 0)))
    mid = (x0+x1)/2
    for k, (stock, tint) in enumerate((("canvas", (.55, .62, .75)), ("rubber", 1.), ("canvas", (.75, .40, .32)), ("rubber", 1.2))):
        x, w, h = x0+.045+.066*k, .058, .292
        lean = -(2.+k*.9)
        put = lambda m: m.turn("z", lean).move(x+.006*k, .5800+.0015*k, back+.165)
        fx.add(stock, put(bx(w, h, .270, .0022, "Yz").move(0, h/2, 0).shade(tint)))
        fx.add("prints", put(card(f"spine_{k}", .034, .128).turn("y", 180).move(0, h*.62, -.1354)))
        fx.add("steel", put(lathe([(.0095, 0), (.0118, .0012), (.0118, 0)], 12, .0003, axis="z").kept(.4).turn("y", 180).move(0, .062, -.1352)))
    rng = np.random.default_rng(710)
    fx.add("prints", pile(rng, .215, .280, .08, (.12, .24), 4).turn("y", 184).move(mid+.12, .580, back+.185), pile(rng, .215, .280, .05, (.3, .5), 2, 'form_a').turn("y", 178).move(mid+.36, .580, back+.180),
           pile(rng, .300, .235, .16, (.1, .2), 4, 'page_b').turn("y", 182).move(mid+.27, .118, back+.170))
    fx.add("enamel", between((x0+.05, .118, back+.05), (x0+.36, .262, back+.33), .004, cut=(0, 0, 0)).shade(np.array([.75, .82, .70])*.8), between((x0+.045, .250, back+.045), (x0+.365, .272, back+.335), .004).shade(np.array([.75, .82, .70])*.86))
    fx.add("chrome", bent([(x0+.165, .276, back+.19), (x0+.168, .296, back+.19), (x0+.205, .301, back+.19), (x0+.242, .296, back+.19), (x0+.245, .276, back+.19)], .0032, 6, 3))
    # End of the fixed part, seen when the flap is up, and the post that carries it.
    oak(between((split-.020, .005, back+.004), (split, 1.024, front-.004), .0020, "X"))
    oak(between((east-.052, .005, back), (east, 1.024, back+.052), .003, "Y"), between((east-.052, .005, front-.052), (east, 1.024, front), .003, "Y"))
    oak(between((east-.040, .150, back+.050), (east-.022, .990, front-.050), .001, "zZ"))
    for y0, y1 in ((.100, .196), (.936, 1.024)): oak(between((east-.046, y0, back+.050), (east-.004, y1, front-.050), .0022, "zZ"))
    # Wicket under the flap: one framed leaf that has dropped on its hinges.
    wicket = lambda m: m.turn("z", -.45, (split, .9, 0))
    a, b = split+.005, east-.056
    for z0, z1, y0, y1, c in ((a, a+.070, .110, 1.010, 0), (b-.070, b, .110, 1.010, 0), (a+.070, b-.070, .110, .206, 1), (a+.070, b-.070, .922, 1.010, 1)):
        oak(wicket(bar((z0, y0, front-.026), (z1, y1, front-.004-.0006*(c == 1)))))
    oak(wicket(between((a+.070, .206, front-.020), (b-.070, .922, front-.012), .0006, "xXyY")))
    for y in (.260, .860):
        fx.add("brass", wicket(lathe([(0, -.030), (.0052, -.030), (.0052, .030), (0, .030)], 10, .0008).move(split+.0010, y, front+.0010)), wicket(plate(rounded(.030, .062, .002, 2), .0018, .0005).move(split+.0180, y, front-.0042)))
        fix(fx, "brass", [(split+.022, y-.019), (split+.022, y+.019)], front-.0026, .0030, int(y*900), "iron")
    fx.add("brass", wicket(plate(rounded(.050, .032, .002, 2), .0022, .0006).move(b-.034, .80, front-.0042)), wicket(between((b-.028, .795, front-.002), (b+.030, .805, front+.006), .002)), wicket(lathe([(.0045, 0), (.0045, .010), (.0075, .014), (.006, .020), (0, .021)], 10, .001, axis="z").move(b-.042, .80, front)))
    # Tops: oak all round, the field let in.
    lean = lumps(705, .5)
    for x0, x1, sink in ((-3., split-.002, 0.), (split+.003, .900, -.0015)):
        fold = lambda m: m.turn("z", -.12 if sink else 0, (split, TOP, 0)).move(0, sink, 0)
        slab_ = between((x0, 1.024, -2.030), (x1, TOP, -1.470), .0060, seg=2, cut=(8 if not sink else 2, 0, 0))
        # Hips and forearms have taken the varnish off the front arris.
        worn = smooth(-1.53, -1.47, slab_.p[:, 2])*smooth(-2.6, -1.2, slab_.p[:, 0])
        slab_.e = np.clip(slab_.e*(1-.7*worn*smooth(-.4, .6, lean(slab_.p))), 0, 1)
        fx.add("oak", fold(slab_.shade(dirt(706, .5, .14))))
        a, b, c, d = x0+(.036 if not sink else .034), x1-.034, -1.504, -1.996

        def field(u, v):
            x, z = a+(b-a)*u, c+(d-c)*v
            return x, 0*x+TOP+.0004, z
        f = sheet(field, 12 if not sink else 3, [0, .10, .24, .6, 1], back=False, rim=.5)
        near = smooth(-1.72, -1.52, f.p[:, 2])*smooth(-2.7, -1.6, f.p[:, 0])
        f.e = np.clip(f.e-.55*near*smooth(-.7, .6, lean(f.p*1.7)), .1, 1)
        fx.add("lino", fold(f.shade(dirt(707, .35, .20))))
    laid = lambda name, w, d, x, z, y=TOP+.0011, turn=0.: fx.add("prints", sheet(lambda u, v: ((u-.5)*w, 0*u, (.5-v)*d), 1, 1, face(name), back=False).turn("y", turn).move(x, y, z))
    laid("worn", 1.02, .182, -.66, -1.5955)
    fx.add("prints", sheet(lambda u, v: (.585+(u-.5)*.50, TOP+.0009+0*u, -1.5505+(.5-v)*.090), 1, 1, face("worn"), back=False).turn("z", -.12, (split, TOP, 0)).move(0, -.0015, 0))
    laid("worn", .74, .110, -1.92, -1.9400, turn=180.)
    laid("ring_a", .100, .100, -1.42, -1.86); laid("ring_b", .098, .098, -1.36, -1.80); laid("scratch", .44, .30, -.30, -1.78); laid("scratch", .40, .28, -2.30, -1.70, turn=170.)
    laid("ash", .05, .05, -1.05, -1.93); laid("burn", .034, .019, .17, -1.945, turn=75.)
    # Let into the top behind the last bay: two long hinges of the flap.
    for z in (-1.60, -1.90):
        fx.add("brass", plate(rounded(.090, .034, .003, 2), .0016, .0005).turn("x", -90).move(split, TOP, z), lathe([(0, -.015), (.0036, -.015), (.0036, .015), (0, .015)], 10, .0006).turn("x", 90).move(split, TOP+.0018, z))
        for x in (-.030, .030): fx.add("brass", *[m.turn("x", -90).move(split+x, TOP+.0014, z+.004) for m in screw(.0030, 40+x*900)][:1])
    # The board that says what to do stands on its own foot.
    foot = lambda m: m.turn("x", -14).turn("y", 4).move(-1.52, TOP+.0355, -1.60)
    fx.add("oak", foot(bx(.300, .078, .012, .002)), bx(.300, .016, .046, .002).turn("y", 4).move(-1.52, TOP+.0082, -1.606))
    fx.add("prints", foot(card("sign_in", .290, .0696).move(0, .002, .0063)))
    return fx


def bell():
    """Desk bell. The top is bright where palms land."""
    fx = Fixture("bell", (-.440, TOP+.0006, -1.640), 12)
    fx.add("iron", lathe([(.0400, 0), (.0420, .0040), (.0390, .0080), (.0060, .0110)], 26, .001).kept(.6))
    dome = [(.0425, .0148), (.0420, .0180), (.0375, .0270), (.0270, .0415), (.0050, .0485)]
    m = lathe([(r, h, 0) for r, h in dome], 26, .004)
    m.e = np.clip(1-.7*smooth(.020, .046, m.p[:, 1]), 0, 1)
    fx.add("brass", m.shade(dirt(720, .03, .22)), lathe([(.0050, .0480), (.0050, .0560), (.0090, .0590), (.0070, .0630), (0, .0636)], 11, .0008).handled(.2))
    # A tent card, typed and taped down.
    for s in (-1, 1):
        side = card("bell", .105, .061) if s > 0 else card("sheet", .105, .061)
        fx.add("prints", side.turn("x", -22).turn("y", 0 if s > 0 else 180).move(.135, .0285, .0118*s))
    return fx


def book():
    fx = Fixture("book", (-.945, TOP+.0006, -1.735), 5)
    w, d = .250, .355
    fx.add("canvas", box(2*w+.016, .0032, d+.012, .0012, cut=(2, 0, 0)).move(0, .0018, 0).shade((.42, .50, .46)))
    x, y, cw, ch = face("book")
    for s in (-1, 1):
        rise = .014 if s < 0 else .010

        def page(u, v, s=s, rise=rise):
            k = np.clip(u if s > 0 else 1-u, 0, 1)
            return s*k*w, .0035+rise*np.minimum(1, (k*7)**.7)*(1-.45*k**2)+.0035*(s > 0)*np.maximum(0, k+1-v-1.62)**1.3*6, (.5-v)*d
        cuts = [0, .04, .1, .2, .45, .75, 1]
        fx.add("prints", sheet(page, cuts if s > 0 else [1-c for c in cuts[::-1]], 3, (x+(cw/2 if s > 0 else 0), y, cw/2, ch), back=False, rim=1.))
        for z in (-d/2, d/2):
            q = lambda u, v, z=z: (np.where(z > 0, 1, -1)*(2*u-1)*0+s*(u if (s > 0) == (z > 0) else 1-u)*w, .0035+v*(page(np.where(s > 0, (u if (s > 0) == (z > 0) else 1-u), 1-(u if (s > 0) == (z > 0) else 1-u)), 0*u+(.0 if z > 0 else 1.))[1]-.0035), 0*u+z)
            fx.add("prints", sheet(q, cuts, 1, face("leaves", (.0, .6), (.1, .5)), back=False))
        fx.add("prints", sheet(lambda u, v: (0*u+s*w, .0035+v*(rise*.55), (-s*(u-.5))*d*1.), 1, 1, face("leaves", (0, .9), (.2, .6)), back=False))
    # The pen, on a chain of beads that has been mended with string.
    pen = lathe([(0, 0), (.0008, .0010), (.0034, .0110), (.0040, .0200), (.0040, .1240), (.0032, .1290), (0, .1300)], 9, .0006).kept(.7)
    fx.add("rubber", pen.turn("z", 90).turn("y", -24).move(.150, .0195, .085))
    fx.add("steel", bent([(.030, .0190, .034), (.02, .0165, -.06), (.10, .0150, -.150), (.18, .0085, -.190), (.27, .0035, -.185), (.33, .0032, -.150), (.36, .0032, -.185)], .0011, 4, 7))
    fx.add("brass", rivet(.0050, .0022, 9).turn("x", -90).move(.36, .0005, -.185))
    return fx


def tray():
    """Pressed letter tray, two high, with forms in it that people still fill in."""
    fx = Fixture("tray", (-2.045, TOP+.0006, -1.770), -7)
    rng = np.random.default_rng(730)
    w, d = .262, .345
    for k, y in enumerate((.0, .088)):
        q = lambda m: m.move(0, y, -.010*k)
        t = .0014
        fx.add("enamel", *[q(m).shade(BEIGE*.55) for m in (chip(w, .0022, d).move(0, .010, 0), chip(t*1.6, .046, d).move(-w/2, .032, 0), chip(t*1.6, .046, d).move(w/2, .032, 0), chip(w, .046, t*1.6).move(0, .032, -d/2),
               chip(.060, .030, t*1.6).move(-w/2+.030, .024, d/2), chip(.060, .030, t*1.6).move(w/2-.030, .024, d/2))])
        for s in (-1, 1): fx.add("enamel", q(tube([(s*w/2, .054, -d/2), (s*w/2, .054, d/2)], .0024, n=6).kept(.4).shade(BEIGE*.6)))
        name, other = ("form_a", "form_b")[k], ("form_b", "form_a")[k]
        fx.add("prints", q(shop.slab(.210, .272, .021-.010*k, rng, name, .003, 4).move(.004, .0115, .010)))
    for x in (-w/2, w/2):
        for z in (-d/2+.012, d/2-.012): fx.add("steel", tube([(x, .050, z), (x, .098, z-.010)], .0030, n=6, e=.4))
    for x in (-w/2+.02, w/2-.02): fx.add("rubber", chip(.012, .010, d-.03).move(x, .005, 0))
    fx.add("prints", leaf("form_a", .200, .262, 731, .010).turn("y", 19).move(.245, 0, .060))
    return fx


def leaflets():
    """Oak rack with four pockets, one of them empty but for a rubber band."""
    fx = Fixture("leaflets", (-2.62, TOP+.0006, -1.770), 9)
    rng = np.random.default_rng(740)
    w, tilt = .500, -13
    lean = lambda m: m.turn("x", tilt).move(0, .012, .030)
    fx.add("oak", bx(w+.03, .012, .150, .002).move(0, .006, 0), lean(between((-w/2, 0, -.010), (w/2, .255, -.002), .002, cut=(2, 2, 0))), lean(between((-w/2, 0, .030), (w/2, .095, .037), .002, cut=(3, 0, 0))), lean(between((-w/2, 0, -.002), (w/2, .010, .030), .001)))
    for k in range(5): fx.add("oak", lean(chip(.008, .098, .033, "Y").move(-w/2+k*(w-.008)/4+.004, .049, .0145)))
    for i, many in enumerate((9, 5, 2, 7)):
        x = -w/2+.004+(i+.5)*(w-.008)/4
        for j in range(min(many, 2)):
            z = .003+.0019*(many-j*(many/3))+.004*(j == 0)
            slope = rng.normal(0, 1.6)
            fx.add("prints", lean(sheet(lambda u, v: ((u-.5)*.095, .012+.200*v, z+.010*np.maximum(0, v-.45)**2*(1+j)+.002*(2*u-1)**2), 1, 4, face(f"leaflet_{i}"), back=j == 0, rim=1.).turn("z", slope, (0, .02, 0)).move(x, rng.uniform(-.001, .006)-.002*j, 0)))
        fx.add("prints", lean(chip(.095, .195, .0016*many, "ZY").shade(.92).move(x, .108, .001+.0008*many)))
    uv = face("leaves")
    for m in fx.parts["prints"]:
        if not m.uv.any(): m.uv = np.tile([uv[0]+uv[2]/2, uv[1]+uv[3]/2], (len(m.p), 1))
    return fx


# --- Desk -------------------------------------------------------------------

DESK = (-.300, 0, -3.550)
D = .760


def desk():
    """Steel tanker desk of the sixties, gray, with a linoleum top. Five sheriffs have kicked it."""
    fx = Fixture("desk", DESK)
    wave = lumps(801, .5)
    tone = dirt(802, .5, .18, .22, .05)

    def steel(m, hits=()):
        def f(p):
            q = p+m0*.0012*wave(p)[:, None]
            for at, r, way in hits: q = q+np.outer(bump(p, at, r), way)
            return q
        m0 = m.n*0+1.
        n = m.n.copy()
        out = Mesh(m.p+n*.0010*wave(m.p)[:, None], m.n, m.t, m.e, None, m.tone)
        if hits: out = out.warp(lambda p: p+sum(np.outer(bump(p, at, r), way) for at, r, way in hits))
        fx.add("enamel", out.shade(tone))
    top = box(1.500, .036, .750, .0130, seg=2, cut=(0, 0, 0)).move(0, D-.018, 0)
    fx.add("steel", top.shade(dirt(803, .3, .20)))
    f = sheet(lambda u, v: ((u-.5)*1.472, 0*u+D+.0004, (.5-v)*.722), 7, 4, back=False, rim=.3)
    f.e = np.clip(f.e-.5*np.exp(-((f.p[:, 0]+.05)/.35)**2-((f.p[:, 2]-.36)/.13)**2), 0, 1)
    fx.add("lino", f.shade(dirt(804, .3, .22)))
    for s in (-1, 1):
        x = s*.535
        hits = [((s*.745, .30, -.05), .06, (-s*.006, 0, 0)), ((s*.745, .20, .22), .035, (-s*.005, 0, 0))]
        steel(box(.420, .640, .680, .0080, seg=2, cut=(0, 2, 2), skip="y").move(x, .404, -.005), hits)
        fx.add("iron", bx(.380, .084, .620, .002, "Yy").move(x, .042, -.010))
        rows = ((.125, .398), (.412, .556), (.570, .714)) if s < 0 else ((.125, .420), (.434, .714))
        for k, (y0, y1) in enumerate(rows):
            h = y1-y0
            front = box(.388, h, .018, .0040, cut=(2, 0, 0), skip="Z").warp(lambda p: p-np.outer(.0012*np.cos(p[:, 0]/.194*1.4)*np.cos(p[:, 1]/h*2.8)*(p[:, 2] > .006), [0, 0, 1.]))
            fx.add("enamel", front.turn("z", (.12, -.2, .1)[k]*s).move(x, (y0+y1)/2, .338+.0022*((k+s) % 2)).shade(dirt(810+k+s, .16, .14)))
            y = y1-.040
            # Aluminium bar pull with finger room above it.
            grip = run([(0, -.011), (.017, -.012), (.0205, -.007), (.0205, .006), (.0165, .010), (.0150, .009), (.0165, .004), (.0165, -.005), (.013, -.008), (0, -.007)], -.075, .075, .001).kept(.35)
            fx.add("chrome", grip.move(x, y, .347))
            fx.add("prints", card(f"card_{(k+3*(s > 0)) % 8}", .058, .022).move(x-.02*s, y+.0255, .3485)) if h > .2 else None
        fx.add("steel", lathe([(.0085, 0), (.0085, .003), (.0065, .0042), (0, .0042)], 12, .0005, axis="z").move(x+.16*s, .690, .347), bx(.0012, .006, .0006, .0002).move(x+.16*s, .690, .3514).shade(.2))
    steel(between((-.326, .650, -.330), (.326, .722, .312), .003, "Y"))
    fx.add("enamel", box(.630, .066, .018, .0040, seg=2, cut=(3, 0, 0), skip="Z").move(0, .688, .322).shade(dirt(820, .16, .16)))
    fx.add("chrome", run([(0, -.008), (.015, -.009), (.0185, -.005), (.0185, .005), (.0145, .008), (0, .006)], -.070, .070, .001).kept(.35).move(.02, .690, .331))
    steel(between((-.330, .090, -.336), (.330, .660, -.324), .002, "", cut=(3, 3, 0)), [((.10, .33, -.336), .09, (0, 0, .009)), ((-.17, .22, -.336), .05, (0, 0, .006))])
    fx.add("prints", card("badge", .062, .0205).turn("y", 180).move(-.55, .640, -.3462))
    flat = lambda name, w, d, x, z, turn=0.: fx.add("prints", sheet(lambda u, v: ((u-.5)*w, 0*u, (.5-v)*d), 1, 1, face(name), back=False).turn("y", turn).move(x, D+.0011, z))
    flat("ring_b", .094, .094, .395, .285); flat("burn", .036, .020, .310, .345, 82); flat("burn", .030, .017, .270, .344, 100); flat("scratch", .34, .24, .50, .16, 12); flat("scratch", .30, .2, -.47, .22, 160)
    return fx


def blotter():
    """What lies on the desk: blotter with its corners, the pad, a pencil, loose slips."""
    fx = Fixture("blotter", (-.335, D+.0008, -3.425))
    w, d = .560, .400
    fx.add("prints", bx(w, .0030, d, .001).move(0, .0015, 0), sheet(lambda u, v: ((u-.5)*w, 0*u+.0032, (.5-v)*d), 1, 1, face("blotter"), back=False))
    x, y, cw, ch = face("folder")
    fx.parts["prints"][0].uv[:] = (x+cw/2, y+ch/2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            tri = plate([(0, 0), (-sx*.072, 0), (0, -sz*-1*.072)], .0016, .0006)
            fx.add("rubber", tri.turn("x", -90).move(sx*(w/2+.001), .0030, sz*(d/2+.001)).shade((.72, .50, .38)))
    r = np.random.default_rng(830)
    pad = lambda m: m.turn("y", 11).move(-.175, .0034, .085)
    fx.add("prints", pad(shop.slab(.127, .178, .009, r, "pad", .003, 4)))
    pencil = lambda m: m.turn("z", 90).turn("y", 38).move(-.105, .0165, .112)
    fx.add("pine", pencil(lathe([(.0036, .010), (.0036, .150)], 6, 0.).kept(1.).shade((1.1, .82, .25))), pencil(lathe([(.0008, -.006), (.0036, .010)], 6, 0.).kept(1.)))
    fx.add("brass", pencil(lathe([(.0038, .150), (.0038, .160)], 8, 0.).kept(.5))); fx.add("rubber", pencil(lathe([(.0036, .160), (.0036, .167), (0, .168)], 8, .0008).shade((3.2, 1.7, 1.5))))
    fx.add("prints", leaf("slip_0", .100, .073, 831, .010).turn("y", -9).move(.235, .0036, .105), leaf("slip_2", .072, .052, 833, .012).turn("y", 16).move(.105, .0036, .158))
    return fx


def radio():
    """Base set of the sheriff, on the blotter, with its microphone. Nobody has switched it off."""
    fx = Fixture("radio", (-.300, D+.0030, -3.600))
    w, h, d = .458, .166, .285
    y0 = .012
    case = lambda *m: fx.add("enamel", *[p.shade((.50, .52, .50)).shade(dirt(841, .3, .15)) for p in m])
    case(box(w, h, d, .0050, seg=2, cut=(0, 0, 2), skip="z").move(0, y0+h/2, 0))
    for sx in (-1, 1):
        for sz in (-1, 1): fx.add("rubber", chip(.020, .013, .020, "yY").move(0, .0065, 0).move(sx*.195, 0, sz*.112))
    z = d/2
    fx.add("prints", card("radio", w-.018, .152).move(0, y0+h/2, z+.0010))
    fx.add("steel", mitred([(0, 0), (.009, 0), (.009, .008), (.006, .010), (.002, .009), (0, .005)], [(-w/2+.009, y0+.007), (w/2-.009, y0+.007), (w/2-.009, y0+h-.007), (-w/2+.009, y0+h-.007)], r=.001).move(0, 0, z-.002).shade(.62))
    at = lambda px, py: (-(w-.018)/2+px/480*(w-.018), y0+h/2+.076-py/168*.152)
    x, y = at(66, 84)
    fx.add("prints", card("speaker", .112, .116).move(x, y, z+.0016))
    fx.add("steel", mitred([(0, 0), (.004, 0), (.004, .003), (0, .003)], [(x-.056, y-.058), (x+.056, y-.058), (x+.056, y+.058), (x-.056, y+.058)], r=.0006).move(0, 0, z+.0008).shade(.6))
    for k, px in enumerate((346, 432)):
        x, y = at(px, 104)
        knob = lathe([(.0165, 0), (.0165, .004), (.0135, .0055), (.0120, .0195), (0, .0195)], 18, .0008, axis="z").kept(.5)
        fx.add("rubber", knob.move(x, y, z+.001)); fx.add("steel", bx(.0016, .010, .0008, .0002).turn("z", (38, -70)[k]).move(x+(-.0045, .006)[k], y+(.0055, .002)[k], z+.0206).shade(1.3))
    for k in range(5):
        x, y = at(254-48+24*k, 118)
        fx.add("rubber" if k != 1 else "enamel", bx(.0175, .012, .008-.0045*(k == 1), .0012).move(x, y, z+.003).shade(1. if k != 1 else BEIGE*.8))
    x, y = at(178, 116)
    fx.add("rubber", bx(.0150, .0260, .007, .0014).turn("x", 9).move(x, y, z+.003))
    for py, tint in ((34, (.55, .10, .08)), (64, (.12, .42, .16))):
        x, y = at(158, py)
        fx.add("chrome", lathe([(.0062, 0), (.0062, .002), (.0048, .003)], 12, .0004, axis="z").move(x, y, z+.001)); fx.add("porcelain", lathe([(.0048, .001), (.0046, .0035), (.0026, .0058), (0, .0064)], 12, .0006, axis="z").move(x, y, z+.001).shade(tint))
    x, y = at(254, 48)
    fx.add("glass", bx(.096, .056, .0030, .0010, "Z").move(x, y, z+.0030))
    for s in (-1, 1):
        fx.add("steel", bent([(s*(w/2-.004), y0+.030, z+.002), (s*(w/2-.004), y0+.034, z+.026), (s*(w/2-.004), y0+.055, z+.032), (s*(w/2-.004), y0+h-.055, z+.032), (s*(w/2-.004), y0+h-.034, z+.026), (s*(w/2-.004), y0+h-.030, z+.002)], .0042, 6, 1).kept(.4))
        for k in range(8): fx.add("iron", slot(.120, .0034).turn("y", 90*s).move(s*(w/2+.0003), y0+.05+.010*k, -.02).shade(.35))
    for k in range(11): fx.add("iron", slot(.0050, .110).turn("x", -90).move(-.10+.020*k, y0+h+.0003, -.040).shade(.35))
    # Fins, aerial and supply at the back, which the gate looks at.
    fx.add("iron", bx(.210, .128, .010, .002).move(-.075, y0+h/2, -d/2-.004))
    for k in range(12): fx.add("iron", chip(.0028, .124, .026, "zyY").move(-.170+.0173*k, y0+h/2, -d/2-.021).kept(.35))
    fx.add("steel", lathe([(.0125, 0), (.0125, .003), (.0080, .0035), (.0095, .014, 0), (.0095, .030), (.0060, .033), (.0060, .040)], 11, .0006, axis="z").turn("y", 180).move(.120, y0+.115, -d/2))
    ground = -D-.0030		# The floor, from here.
    fx.add("rubber", bent([(.120, y0+.115, -d/2-.038), (.122, y0+.110, -d/2-.085), (.115, y0+.02, -d/2-.150), (.112, -.04, -d/2-.185), (.105, -.30, -d/2-.192), (.12, -.60, -d/2-.18), (.16, ground+.006, -d/2-.20), (.40, ground+.006, -d/2-.23), (.66, ground+.006, -d/2-.16)], .0052, 4, 3, low=ground+.0055),
           bent([(.075, y0+.040, -d/2), (.080, y0+.025, -d/2-.050), (.060, .000, -d/2-.120), (.050, -.05, -d/2-.180), (.060, -.35, -d/2-.187), (.03, ground+.005, -d/2-.19), (-.2, ground+.005, -d/2-.21), (-.42, ground+.005, -d/2-.13)], .0034, 4, 3, low=ground+.0038))
    fx.add("prints", card("badge", .055, .018).turn("y", 180).move(.115, y0+.060, -d/2-.0006))
    # Desk microphone: cast foot, talk bar, stem and a grille with a dent.
    m = lambda p: p.turn("y", -14).move(.212, .0012, .225)
    foot = box(.098, .024, .130, .010, seg=2, cut=(0, 0, 2)).move(0, .013, 0).warp(lambda p: np.stack([p[:, 0]*(1-.10*smooth(0, .026, p[:, 1])), p[:, 1]*(1-.35*smooth(-.03, .065, p[:, 2])), p[:, 2]], 1))
    fx.add("enamel", m(foot.shade((.42, .44, .43))))
    fx.add("rubber", m(bx(.060, .008, .030, .003).turn("x", 12).move(0, .0195, .036)))
    fx.add("chrome", m(lathe([(.012, 0), (.012, .004), (.0062, .008), (.0052, .100)], 12, .001).move(0, .022, -.030)))
    head = lathe([(0, 0), (.0190, .001), (.0215, .012), (.0215, .034), (.0170, .046, 0), (0, .050)], 18, .002, seg=2, axis="z")
    k = lambda p: m(p.turn("x", -12).move(0, .140, -.040))
    fx.add("chrome", k(head.kept(.4)))
    for t in range(5): fx.add("iron", k(bx(.034-.004*abs(t-2), .0022, .003, .0004).move(0, -.012+.006*t, .0485).shade(.35)))
    fx.add("enamel", k(tube([(0, -.030, .018), (0, -.016, .018)], .009, n=8).shade((.42, .44, .43))))
    fx.add("rubber", coil([(.222, .012, .160), (.226, .012, .135), (.200, .012, .128), (.12, .014, .165), (.05, .012, .170), (-.02, .012, .160), (-.030, .030, .150)], .0052, .0014, 7))
    return fx


def phone():
    """Touch-tone set on the corner of the desk: a wedge with a cradle on its back."""
    fx = Fixture("phone", (.235, D+.0008, -3.385), -16)
    place = lambda m: m
    p = lambda *m: fx.add("rubber", *m)
    side = [(-.112, .012), (.112, .012), (.114, .028, .010), (.018, .080, .012), (-.012, .104, .010), (-.040, .108, .006), (-.050, .092, .006), (-.085, .090, .008), (-.108, .072, .014)]
    body = run(side, -.098, .098, .006, seg=2, closed=True, inner=.008, ticks=(-.092, .092)).warp(lambda q: np.stack([q[:, 0]*(1+.06*(1-smooth(0, .07, q[:, 1]))), q[:, 1], q[:, 2]], 1))
    p(body)
    for sx in (-1, 1):
        p(bx(.034, .026, .016, .005).move(sx*.076, .110, -.040), bx(.034, .018, .014, .005).move(sx*.076, .099, -.094))
        fx.add("chrome", place(bx(.013, .012, .012, .003).move(sx*.030, .106, -.046)))
        for z in (-.085, .085): fx.add("rubber", place(chip(.018, .013, .018, "yY").move(sx*.080, .0065, z)))
    # Slope of the face, from (.114,.028) to (.018,.080).
    tip = pi/2-np.arctan2(.052, .096)
    on = lambda q: q.turn("x", -90+np.degrees(np.arctan2(.052, .096))).move(0, .0551, .0672)
    grip = lambda q: q.move(0, .134, -.064)
    x, y, w, h = face("keypad")
    fx.add("prints", place(on(card("keypad", .066, .086).move(0, .004, .0008).shade(.80))))
    for r in range(4):
        for c in range(3):
            b = bx(.0150, .0130, .0062, .0014, "Z").kept(.6).move(0, 0, .0031)
            b.uv = np.stack([x+w*((c+.5)/3+b.p[:, 0]/.066), y+h*((r+.5)/4-b.p[:, 1]/.086)], 1)
            fx.add("prints", place(on(b.move(-.022+.022*c, .004+.03225-.0215*r, .0010))))
    fx.add("prints", place(on(card("number", .046, .0205).move(0, -.054, .0009))))
    # Receiver.
    bow = curve([(-.088, -.006, 0), (-.066, .010, 0), (0, .016, 0), (.066, .010, 0), (.088, -.006, 0)], 4)
    p(*[grip(q) for q in (tube(bow, .0125, .0100, 10, up=(0, 0, 1), power=.75, e=.8),
        *[lathe([(0, -.030), (.0225, -.029), (.0245, -.012), (.0190, .007), (0, .014)], 18, .003).kept(.6).turn("z", -8*sx).move(sx*.091, -.002, 0) for sx in (-1, 1)])])
    fx.add("rubber", coil([(-.094, .108, -.060), (-.118, .080, -.050), (-.135, .030, -.020), (-.150, .009, .040), (-.120, .008, .105), (-.05, .008, .140), (.03, .008, .132), (.075, .012, .118)], .0066, .0017, 9),
           bent([(.03, .020, -.112), (.05, .008, -.150), (.13, .0045, -.19), (.10, .0045, -.30), (.13, .0045, -.43), (.135, -.012, -.545), (.135, -.20, -.560), (.13, -.60, -.555), (.14, -.754, -.58)], .0026, 5, 4))
    return fx


def ashtray():
    fx = Fixture("ashtray", (.035, D+.0008, -3.520), 30)
    line = [(.050, .0008), (.0555, .008), (.0560, .026, 0), (.0525, .029, 0), (.0480, .025, 0), (.0430, .0075, 0), (0, .0065)]
    tint = (.36, .26, .16)
    m = lathe(line, 26, .001, seg=2).kept(.8)
    a = np.arctan2(m.p[:, 0], m.p[:, 2])
    dip = sum(np.exp(-(((a-t+pi) % (2*pi)-pi)/.13)**2) for t in (0, 2.09, -2.09))
    m.p[:, 1] -= .007*dip*(m.p[:, 1] > .015)
    fx.add("porcelain", m.shade(tint)); fx.add("prints", sheet(lambda u, v: ((u-.5)*.082, 0*u+.0078, (.5-v)*.082), 1, 1, face("ash"), back=False))
    r = np.random.default_rng(850)
    for k in range(5):
        a, s = r.uniform(0, 360), r.uniform(.6, 1.)
        butt = lambda q: q.turn("z", 90+r2).turn("y", a).move(.018*cos(k*1.7), .0125+.002*(k % 3), .018*sin(k*1.7))
        r2 = r.uniform(-9, 4)
        fx.add("prints", butt(paint(lathe([(.0038, 0), (.0038, .011*s, 0), (0, .0135*s)], 7, .0004), "sheet"))); fx.add("pine", butt(lathe([(.0039, -.017), (.0039, 0)], 7, 0.).kept(1.).shade((1.1, .80, .50))), butt(lathe([(0, -.017), (.0039, -.017), (.0039, -.0165)], 7, 0.)))
    return fx


def paint(mesh, name):
    """A thing of one plain paper: the middle of a cell."""
    x, y, w, h = face(name)
    mesh.uv = np.tile([x+w/2, y+h*.93], (len(mesh.p), 1))
    return mesh


def desk_lamp():
    fx = Fixture("desk_lamp", (.355, D+.0008, -3.835))
    green = (.42, .56, .47)
    fx.add("enamel", lathe([(0, 0), (.074, 0), (.078, .006), (.072, .017), (.018, .030), (.010, .036), (0, .036)], 26, .003, seg=2).shade(green).shade(dirt(861, .1, .25)))
    fx.add("rubber", bx(.013, .006, .022, .002).move(.030, .031, .032))
    neck = curve([(0, .034, 0), (0, .16, -.006), (-.020, .285, .004), (-.095, .365, .050), (-.185, .352, .110), (-.222, .318, .135)], 3)
    fx.add("steel", tube(neck, .0056, n=7, e=.45))
    way = np.array([-.42, -.80, .30]); way /= np.linalg.norm(way)
    line = [(.0100, -.012), (.0170, -.006, 0), (.0215, .040, 0), (.0360, .062, 0), (.0660, .100, 0), (.0725, .122)]
    inner = [(.0708, .122), (.0645, .101, 0), (.0345, .064, 0), (0, .040)]
    shade = lathe(line+inner, 25, .002)
    far = np.hypot(shade.p[:, 0], shade.p[:, 2])
    lining = shade.n[:, 0]*shade.p[:, 0]+shade.n[:, 2]*shade.p[:, 2] < -.2*far
    head = lambda q: wing.point(q, way).move(*neck[-1])
    fx.add("enamel", head(shade.shade(np.where(lining[:, None], np.array([1.25, 1.2, 1.1]), np.array(green)))))
    fx.add("porcelain", head(lathe([(.013, .046), (.014, .060, 0), (.028, .092, 0), (.021, .116, 0), (0, .121)], 14, .004).shade(.92)))
    fx.add("brass", head(lathe([(.012, -.018), (.012, -.010), (.006, -.008)][::-1], 10, .001)))
    fx.add("rubber", bent([(.02, .008, -.074), (.01, .004, -.085), (-.01, .003, -.0905), (-.012, -.03, -.103), (-.02, -.4, -.112), (-.03, -.754, -.11), (-.2, -.757, -.13)], .0026, 5, 4, low=-D+.0022))
    return fx


def reports():
    fx = Fixture("reports", (.115, D+.0008, -3.770), 183)
    rng = np.random.default_rng(870)
    fx.add("prints", pile(rng, .200, .265, .11, (.10, .19), 7, 'page_b'))
    fx.add("rubber", bent([(-.06, .120, -.135), (-.06, .1235, 0), (-.058, .121, .135)], .001, 4, 3).shade((3., 1.9, 1.2)))
    return fx


def typewriter():
    """Office electric of the seventies. The letter in it was never finished."""
    fx = Fixture("typewriter", (-.795, D+.0008, -3.640), 7)
    tint = np.array([.72, .80, .78])
    side = [(-.175, .014), (.170, .014), (.176, .022), (.174, .040, .006), (.156, .050, .004), (.150, .041, .001), (.052, .080, .001), (.050, .094, .004), (.030, .128, .014), (-.002, .140, .008), (-.018, .124, .002), (-.082, .124, .002), (-.096, .142, .008), (-.160, .132, .014), (-.178, .090, .010)]
    m = run(side, -.196, .196, .003, seg=2, closed=True, inner=.006, ticks=(-.186, 0, .186))
    fx.add("enamel", m.warp(lambda p: np.stack([p[:, 0]*(1-.035*smooth(.06, .14, p[:, 1])), p[:, 1], p[:, 2]], 1)).shade(tint).shade(dirt(881, .12, .18)))
    for s in (-1, 1): fx.add("enamel", box(.026, .040, .112, .005, seg=2).turn("x", 21.7).move(s*.176, .064, .102).shade(tint))
    fx.add("iron", bx(.330, .0016, .108, .0005).turn("x", 21.7).move(0, .0620, .1010).shade(.4))
    for sx in (-1, 1):
        for z in (-.15, .15): fx.add("rubber", chip(.022, .015, .022, "yY").move(sx*.16, .0075, z))
    x, y, w, h = face("keyboard")
    slope = lambda q: q.turn("x", 21.7).move(0, .0700, .1010)
    for r, row in enumerate((12, 11, 11, 10)):
        for c in range(row):
            k = chip(.0142, .0075, .0142, "YZ").kept(.75).warp(lambda p: np.stack([p[:, 0]*(1-.16*(p[:, 1] > 0)), p[:, 1]-.0010*(p[:, 1] > .003), p[:, 2]*(1-.16*(p[:, 1] > 0))], 1))
            k.uv = np.stack([x+w*(c+.5+k.p[:, 0]/.0178)/12, y+h*(r+.5+k.p[:, 2]/.0168)/4], 1)
            sink = .0008*((r*7+c*3) % 3)
            fx.add("prints", slope(k.move(-.0985+.0178*c+(0, .0085, .0125, .0215)[r]-.004, .0045-sink, -.0400+.0182*r)))
    for q in ((.108, .0142, -.012, .0335),): fx.add("rubber", slope(bx(.108, .0075, .0130, .002).move(-.012, .0040, .0335)))
    for sx, z in ((-1, .0), (-1, .0182), (1, .0), (1, .0182)): fx.add("rubber", slope(bx(.026, .0075, .0142, .002).move(sx*.128, .0045, z-.004)))
    # Platen with its knobs, the bail and the sheet.
    fx.add("rubber", lathe([(0, -.170), (.0185, -.170), (.0185, .170), (0, .170)], 16, .001, axis="x").move(0, .137, -.050))
    for s in (-1, 1): fx.add("rubber", lathe([(.0190, 0), (.0190, .021), (0, .024)], 18, .001, axis="x").turn("z", 0 if s > 0 else 180).move(s*.184, .137, -.050))
    fx.add("chrome", tube([(-.165, .160, -.036), (.165, .160, -.036)], .0022, n=6), *[tube([(s*.165, .160, -.036), (s*.168, .140, -.030)], .002, n=5) for s in (-1, 1)])
    for t in (-.05, .06): fx.add("rubber", lathe([(0, -.006), (.0052, -.006), (.0052, .006), (0, .006)], 8, .0006, axis="x").move(t, .160, -.036))

    def paper(u, v):
        # Round the platen in front, then up and over backwards.
        s = v*.236-.020
        a = np.clip(s/.0195, -1.2, 1.15)
        rest = np.maximum(0, s-1.15*.0195)
        lean = .42+1.35*rest
        yy = .137+.0195*np.sin(a)+np.where(rest > 0, rest*np.cos(.5*(.42+lean)), 0)
        zz = -.050+.0195*np.cos(a)-np.where(rest > 0, rest*np.sin(.5*(.42+lean)), 0)
        return (u-.5)*.216-.006, yy+.002*np.sin(3*u)*v, zz
    fx.add("prints", sheet(paper, 3, [0, .06, .12, .18, .30, .5, .75, 1], face("typed", (0, 1), (0, .92)), thick=.0003, rim=1.))
    fx.add("prints", card("maker", .046, .0155).turn("x", -52).move(.135, .1125, .0428))
    fx.add("rubber", bent([(.10, .030, -.175), (.10, .012, -.20), (.09, -.004, -.262), (.095, -.05, -.285), (.10, -.5, -.28), (.09, -.755, -.27)], .0034, 5, 4))
    return fx


def chair():
    """Steel swivel armchair. Whoever sat in it got up quickly and it rolled round."""
    fx = Fixture("chair", (-.735, 0, -2.690), 142)
    vinyl = (1.25, 1.02, .86)
    # Four feet of pressed steel on casters.
    for k in range(4):
        q = lambda m: m.turn("y", 90*k+21)
        leg = tube([(0, .150, .030), (0, .100, .240), (0, .090, .275)], [.017, .012, .011], [.020, .011, .010], 7, up=(1, 0, 0), power=.6, e=.6, caps=True)
        fx.add("steel", q(leg).shade(dirt(890+k, .1, .3)))
        c = lambda m: q(m.turn("y", (40, -70, 130, 15)[k], (0, 0, .268)))
        fx.add("rubber", *[c(lathe([(0, -.009), (.024, -.006, 0), (.024, .006, 0), (0, .009)], 12, .001, axis="x").move(s*.0125, .0245, .282)) for s in (-1, 1)])
        fx.add("steel", c(bx(.012, .034, .034, .003).move(0, .040, .274)), c(chip(.012, .044, .012, "yY").move(0, .071, .268)))
    fx.add("steel", lathe([(.034, .125), (.034, .180), (.020, .188), (.020, .330), (.0165, .333), (.0165, .400)], 14, .002)); fx.add("iron", bx(.180, .034, .220, .006).move(0, .402, 0), tube([(.09, .404, .03), (.20, .398, .05)], .004, n=6), lathe([(0, 0), (.008, .002), (.008, .022), (0, .024)], 8, .002, axis="x").move(.195, .398, .05))
    seat = lambda m: m.turn("x", -4).turn("z", 1.5).move(0, .452, .010)
    fx.add("rubber", seat(soft(.480, .078, .460, .034, .012, 1, 895, (3, 0, 3))).shade(vinyl).shade(dirt(896, .16, .22)))
    fx.add("steel", seat(box(.450, .020, .430, .006).move(0, -.046, 0)).shade(.75))
    # Welt round the cushion, and the split that somebody has taped.
    o = np.array(rounded(.484, .464, .040, 2))
    fx.add("rubber", seat(tube(np.stack([o[:, 0], 0*o[:, 0]+.021, o[:, 1]], 1), .0032, n=5, closed=True, e=.8)).shade(np.array(vinyl)*.8))
    fx.add("zinc", seat(sheet(lambda u, v: (.075+(u-.5)*.050+.004*np.sin(9*v), .0398+.0125*np.cos((.075/.24)*pi/2)*np.cos(np.clip((.115+.09*v)/.23, 0, 1)*pi/2)+.0006+0*u, .115+.09*(1-v)), 2, 4, back=False, rim=.7)).shade(.9))
    back = lambda m: m.turn("x", 90).turn("x", -12).move(0, .770, -.235)
    fx.add("rubber", back(soft(.440, .062, .300, .028, .010, 1, 899, (3, 0, 2))).shade(vinyl).shade(dirt(897, .16, .22)))
    fx.add("steel", back(soft(.446, .024, .306, .010, .006, 1, 898, (2, 0, 2)).move(0, -.036, 0)).shade(.8))
    fx.add("steel", tube(curve([(0, .400, -.08), (0, .398, -.215), (0, .430, -.268), (0, .56, -.262), (0, .74, -.292)], 3), .022, .005, 8, up=(1, 0, 0), power=.5))
    for s in (-1, 1):
        fx.add("chrome", bent([(s*.215, .415, .130), (s*.262, .430, .140), (s*.272, .50, .142), (s*.270, .610, .125), (s*.268, .640, .070), (s*.266, .645, -.060), (s*.262, .620, -.150), (s*.240, .585, -.225), (s*.18, .60, -.262)], .0105, 7, 2, .5))
        pad = box(.044, .026, .240, .011, cut=(0, 0, 0)).turn("x", 1.5).move(s*.267, .660, .005)
        fx.add("rubber", pad.shade(vinyl).kept(.6))
    return fx


def wastebasket():
    fx = Fixture("wastebasket", (-1.245, 0, -3.300))
    r0, r1, h = .118, .148, .318
    m = lathe([(r0, 0), ((r0+r1)/2, h/2, 0), (r1, h), (r1+.0045, h+.004), (r1-.003, h+.007), (r0-.003, .010), (0, .010)], 25, .001)
    m = m.warp(lambda p: p+np.outer(bump(p, (.10, .23, .10), .05), [-.012, 0, -.012])+np.outer(bump(p, (-.12, .12, .05), .05), [.010, 0, -.004]))
    fx.add("enamel", m.shade((.62, .70, .60)).shade(dirt(901, .2, .25, .10, .0)))
    r = np.random.default_rng(902)
    for k in range(4): fx.add("prints", wad(r.uniform(.030, .046), 903+k).move(.062*cos(k*2.4)*(k > 0), .150+.017*k, .062*sin(k*2.4)*(k > 0)))
    fx.add("prints", wad(.034, 921).move(.245, .030, .170))
    cup = lathe([(0, .001), (.028, 0), (.038, .093), (.0395, .095), (.0365, .094), (.027, .005), (0, .005)], 16, .0006)
    fx.add("prints", paint(cup, "sheet").turn("z", 62).turn("y", 40).move(-.030, .292, .055))
    fx.add("prints", sheet(lambda u, v: ((u-.5)*.18, .30+.07*v+.02*np.sin(4*u), -.06+.05*np.sin(3*v+u)), 4, 4, face("page_b"), thick=.0004, rim=1.).turn("y", 24))
    return fx


# --- Coffee -----------------------------------------------------------------

def side_table():
    """Kitchen table that came from somebody's mother: pine, painted once, one drawer."""
    fx = Fixture("side_table", (-2.68, 0, -3.05), 90)
    old = lambda *m: fx.add("pine", *[p.shade(dirt(930, .3, .22, .20, .03)) for p in m])
    old(box(1.100, .026, .600, .0050, cut=(4, 0, 2)).move(0, .887, 0))
    for sx in (-1, 1):
        for sz in (-1, 1):
            leg = box(.052, .870, .052, .004, cut=(0, 2, 0), skip="y").move(0, .439, 0).warp(lambda p: np.stack([p[:, 0]*(.62+.38*smooth(0, .7, p[:, 1])), p[:, 1], p[:, 2]*(.62+.38*smooth(0, .7, p[:, 1]))], 1))
            old(leg.move(sx*.500, 0, sz*.250))
    old(between((-.480, .776, .254), (-.215, .874, .272), .002), between((.215, .776, .254), (.480, .874, .272), .002), between((-.480, .776, -.272), (.480, .874, -.254), .002))
    for s in (-1, 1): old(between((s*.503-.009, .776, -.226), (s*.503+.009, .874, .226), .002))
    old(between((-.211, .780, .256), (.211, .870, .275), .003, cut=(2, 0, 0)).turn("z", .5))
    fx.add("porcelain", lathe([(.007, 0), (.007, .008), (.0165, .015), (.0165, .021), (.010, .026), (0, .027)], 14, .002, seg=2, axis="z").move(0, .826, .275).shade(.9))
    old(between((-.480, .200, -.250), (.480, .218, .250), .003, cut=(0, 0, 0)))
    for k, x in enumerate((-.30, -.02)):
        fx.add("prints", shop.wrap(between((x-.13, .2185, -.17), (x+.13, .365+.05*k, .13), .002, "Y").turn("y", 6-9*k, (x, 0, 0)), "folder", (17*k, 0), 900, .2185))
    fx.add("prints", card("creamer", .10, .08).turn("y", 6).move(-.30, .30, .1365))
    fx.add("canvas", soft(.26, .05, .20, .020, .012, 1, 935).move(.30, .245, .06).shade((.8, .8, .75)))
    y = .9006
    flat = lambda name, w, d, x, z, turn=0.: fx.add("prints", sheet(lambda u, v: ((u-.5)*w, 0*u+y+.0004, (.5-v)*d), 1, 1, face(name), back=False).turn("y", turn, (0, 0, 0)).move(x, 0, z))
    flat("ring_a", .088, .088, .145, .215); flat("ring_b", .086, .086, .205, .180, 40); flat("scratch", .5, .35, -.1, .05); flat("grime", .30, .22, -.05, .19, 90)
    return fx


def coffee():
    """Burner plate with its carafe, two fingers left in it, boiled down since the evening."""
    fx = Fixture("coffee", (-2.68, .9006, -3.05), 90)
    bx0 = -.050
    e = lambda *m: fx.add("steel", *[p.shade(dirt(941, .1, .35)) for p in m])
    e(box(.200, .058, .215, .008, seg=2).move(bx0, .035, -.030))
    for sx in (-1, 1):
        for sz in (-1, 1): fx.add("rubber", chip(.018, .008, .018, "yY").move(bx0+sx*.082, .004, -.030+sz*.090))
    fx.add("iron", lathe([(.080, 0), (.080, .008), (.072, .0085), (0, .0080)], 30, .001).move(bx0, .063, -.040))
    fx.add("rubber", bx(.024, .014, .008, .002).turn("x", 12).move(bx0+.050, .036, .078))
    fx.add("porcelain", lathe([(.006, 0), (.0055, .004), (0, .0062)], 10, .001, axis="z").move(bx0+.015, .036, .077).shade((.75, .22, .10)))
    fx.add("prints", card("maker", .050, .0165).move(bx0-.045, .036, .0776))
    fx.add("rubber", bent([(bx0+.06, .022, -.138), (bx0+.09, .004, -.175), (bx0+.22, .003, -.235), (bx0+.30, .003, -.285), (bx0+.31, -.02, -.3065), (bx0+.32, -.3, -.314), (bx0+.30, -.45, -.312)], .0032, 5, 3))
    c = lambda m: m.move(bx0+.003, .0715, -.040)
    r = .0775
    out = [(.066, .001), (.074, .008, 0), (r, .035, 0), (.074, .078, 0), (.055, .108, 0), (.046, .121, 0), (.049, .143)]
    fx.add("glass", c(lathe(out, 30, .004, seg=2).kept(1.)))
    # The coffee fills the glass to the wall and hangs a little at its edge.
    lvl = .036
    fx.add("porcelain", c(lathe([(.064, .0025), (.0725, .009, 0), (.0762, lvl, 0), (.0740, lvl-.0014, 0), (0, lvl-.0014)], 30, .001).kept(1.).shade(COFFEE)))
    fx.add("prints", c(sheet(lambda u, v: (.0764*np.cos(2*pi*u)*(1-.03*v), lvl+.022*v, .0764*np.sin(2*pi*u)*(1-.03*v)), 12, 1, face("drip", (0, 1), (.0, .25)), back=False)))
    fx.add("steel", c(lathe([(.0480, .112), (.0500, .112), (.0500, .126), (.0480, .126)], 24, .0006).kept(.35)))
    fx.add("rubber", c(lathe([(.052, .139), (.053, .147), (.042, .155, 0), (0, .158)], 26, .002)), c(bx(.026, .010, .022, .003).move(.044, .150, 0)))
    fx.add("rubber", c(tube(curve([(.048, .119, 0), (.075, .125, 0), (.104, .118, 0), (.112, .090, 0), (.106, .050, 0), (.098, .034, 0)], 2), .0060, .0105, 9, up=(0, 0, 1), power=.7, caps=True).turn("y", -58)))
    # Four mugs, one of them left half full.
    mug(fx, .190, .115, 0, -30, (1.05, 1.03, .96), "mug", fill=.050)
    mug(fx, .300, -.060, 0, 65, (.40, .56, .66), r=.040, h=.090)
    mug(fx, .375, .090, 0, 200, (1.0, .95, .80), r=.042, h=.088)
    mug(fx, .372, -.170, .0012, 20, (.62, .30, .22), r=.039, h=.092, upside=True)
    fx.add("prints", leaf("towel", .270, .270, 951, .012, 5, True).turn("y", 14).move(.355, 0, -.150))
    # Sugar, its spout torn, a jar of whitener, a spoon with a crust.
    s = lambda m: m.turn("y", 17).move(-.300, 0, -.120)
    carton = between((-.052, 0, -.036), (.052, .172, .036), .0016, "Y")
    p, k = carton.p, np.abs(carton.n).argmax(1)
    x, y, w, h = face("sugar")
    carton.uv = np.stack([x+w*np.where(k == 0, .02+.18*(p[:, 2]/.072+.5), .5+p[:, 0]/.108), y+h*np.where(k == 1, .03, 1-p[:, 1]/.176)], 1)
    fx.add("prints", s(carton)); fx.add("steel", s(bx(.0012, .024, .026, .0004).turn("z", -34).move(.056, .152, .006)))
    j = lambda m: m.move(-.395, 0, .040)
    body = lathe([(.037, 0), (.039, .006), (.039, .084), (.033, .092)], 22, .002).kept(1.)
    a = np.arctan2(body.p[:, 0], body.p[:, 2])
    x, y, w, h = face("creamer")
    body.uv = np.stack([x+w*np.clip(.5+a/2.4, .02, .98), y+h*np.clip(1-body.p[:, 1]/.092, .02, .98)], 1)
    fx.add("prints", j(body)); fx.add("rubber", j(lathe([(.037, .086), (.037, .104), (.034, .107), (0, .107)], 20, .001)).shade((.75, .5, .35)))
    fx.add("steel", tube(curve([(-.03, .0022, .200), (.02, .0050, .205), (.07, .0030, .208), (.085, .0025, .209)], 2), [.0030]*2+[.0022]*4+[.0030], .0012, 5, up=(0, 1, 0)), lathe([(0, .0008), (.0145, .0062), (.0130, .0060), (0, .0020)], 13, .0008).warp(lambda q: q*[1.45, 1, 1]).move(.100, 0, .210))
    fx.add("prints", sheet(lambda u, v: (.10+(u-.5)*.07, 0*u+.0003, .205+(.5-v)*.07), 1, 1, face("ring_b"), back=False))
    return fx


# --- East wall --------------------------------------------------------------

def link(l, w, g):
    t = np.arange(6)*2*pi/6
    c, s = np.cos(t), np.sin(t)
    return tube(np.stack([np.sign(c)*(w/2)*np.minimum(1, abs(c)*1.15), s*l/2, 0*t], 1), g, n=3, closed=True, e=.35)


def padlock(shut):
    """Laminated lock. The shackle has been left open."""
    s = 0 if shut else 1
    body = join([box(.040, .0336, .020, .0022).move(0, -.0170, 0), *[slot(.0385, .0008).move(0, -.0056*k, .0101).shade(.3) for k in range(1, 6)]])
    path = curve([(-.012, -.004, 0), (-.012, .020+.010*s, 0), (-.007, .030+.010*s, 0), (.0, .0325+.010*s, 0), (.007, .030+.010*s, 0), (.012, .020+.010*s, 0), (.012, .001+.012*s, 0)], 3)
    return body, tube(path, .0032, n=7, e=.4, caps=True).turn("y", 48*s, (-.012, 0, 0))


def gun_rack():
    """Oak rack for six long guns, with green felt in it. All six cradles are empty."""
    fx = Fixture("gun_rack", (3., 0, -3.400), -90)
    grain = dirt(961, .5, .20, 0, 0)
    oak = lambda *m: fx.add("oak", *[p.shade(grain) for p in m])
    # Back of five matched boards.
    edges = np.linspace(-.590, .590, 6)
    for a, b in zip(edges[:-1], edges[1:]): oak(between((a, .710, .004), (b, 1.990, .024), .0026, "Z"))
    cheek = plate([(0, .700), (.235, .700), (.235, .800), (.215, .850), (.110, .940), (.090, 1.000), (.090, 1.560), (.130, 1.610), (.140, 1.700), (.060, 1.900), (.040, 2.000), (0, 2.000)], .011, .003)
    back = Mesh(cheek.p*[1, 1, -1], cheek.n*[1, 1, -1], cheek.t, cheek.e)
    for s in (-1, 1): oak(*[m.turn("y", -90).move(s*.600, 0, 0) for m in (cheek, back)])
    oak(between((-.590, 1.930, .024), (.590, 1.985, .044), .003))
    pitch = .176
    xs = [(i-2.5)*pitch for i in range(6)]
    # Cross piece with a notch for every barrel, seen from above, and one for the butts.
    notch = []
    for x in xs: notch += [(x-.024, .118), (x-.019, .080), (x-.009, .066), (x+.009, .066), (x+.019, .080), (x+.024, .118)]
    bar = plate([(-.588, .024), (.588, .024), (.588, .118), *notch[::-1], (-.588, .118)], .030, .003)
    # plate() faces +Z: turned on its back it lies with its face up.
    lay = lambda m, y: m.like(np.stack([m.p[:, 0], m.p[:, 2]+y, m.p[:, 1]], 1), np.stack([m.n[:, 0], m.n[:, 2], m.n[:, 1]], 1))
    turn = lambda m: Mesh(m.p, m.n, m.t, m.e, m.uv, m.tone)
    oak(turn(lay(bar, 1.620)), between((-.588, 1.6195, .024), (.588, 1.6215, .064), .0005, "XxY"))
    for x in xs:
        U = np.array([(x-.0235, .1185), (x-.0180, .081), (x-.0085, .0675), (x+.0085, .0675), (x+.0180, .081), (x+.0235, .1185)])
        rows = np.stack([np.column_stack([U[:, 0], np.full(6, y), U[:, 1]]) for y in (1.6185, 1.6515)])
        n = np.column_stack([(x-U[:, 0])/.024, 0*U[:, 0], np.array([.2, .4, 1, 1, .4, .2])]); n /= np.linalg.norm(n, axis=1, keepdims=True)
        fx.add("wool", strip(rows, np.broadcast_to(n, rows.shape), .7).shade((.42, .60, .40)))
    oak(between((-.588, .715, .024), (.588, .742, .225), .003), between((-.588, .742, .205), (.588, .778, .228), .004))
    for k in range(7): oak(between(((k-3)*pitch-.011, .742, .024), ((k-3)*pitch+.011, .770, .205), .003))
    rng = np.random.default_rng(965)
    for k, x in enumerate(xs):
        # Felt under the butts, worn through at the toe.
        f = sheet(lambda u, v: (x+(u-.5)*(pitch-.024), 0*u+.7432, .115+(.5-v)*.178), 2, 3, back=False, rim=.8)
        fx.add("wool", f.shade(np.array([.42, .60, .40])).shade(lambda p: 1-.45*bump(p*[1, 0, .55], (x+rng.uniform(-.01, .01), 0, .13*.55), .036)))
        d = chip(.030, .022, .0012, "Z").move(x, 1.6345, .1191)
        fx.add("brass", d.kept(.4))
        px, py, pw, ph = CELLS["duty"]
        fx.add("prints", sheet(lambda u, v: (x+(u-.5)*.020, 1.6345+(v-.5)*.018, 0*u+.1200), 1, 1, ((px+29)/SIZE, (py+156+28*k)/SIZE, 20/SIZE, 21/SIZE), back=False))
        # The varnish is gone where barrels have been leaned.
        fx.add("prints", card("grime", .060, .30).move(x, 1.36, .0247))
    for s, x in ((-1, -.555), (1, .555)):
        fx.add("steel", plate(rounded(.030, .044, .004, 2), .0025, .0006).move(x, 1.450, .0242), ring(.0105, .0024, 10, 4).turn("y", 90).turn("z", 0).move(x, 1.446, .0350)); fix(fx, "steel", [(x, 1.4645), (x, 1.4355)], .0268, .0028, 966+s, "iron")
    # The chain that should run through six trigger guards.
    g, l, w = .0034, .0600, .0245
    way = curve([(-.555, 1.436, .036), (-.550, 1.20, .040), (-.545, .95, .046), (-.538, .800, .060), (-.515, .7480, .090), (-.450, .7475, .135), (-.405, .7475, .175)], 16)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
    many = int(far[-1]/(l-2*g*1.05))
    for k in range(many):
        s = (k+.5)*(l-2*g*1.05)
        at = np.array([np.interp(s, far, way[:, j]) for j in range(3)]); d = np.array([np.interp(s+.004, far, way[:, j])-np.interp(s-.004, far, way[:, j]) for j in range(3)])
        flat = at[1] < .76
        fx.add("zinc", wing.point(link(l, w, g).turn("y", (90 if k % 2 else 0)+(38 if flat else 12)), d).move(*at))
    body, bow = padlock(False)
    hang = lambda m: m.turn("z", -9).move(.5555, 1.3970, .0385)
    fx.add("brass", hang(body.shade(dirt(967, .03, .3)))); fx.add("steel", hang(bow))
    c = lambda m: m.turn("z", -1.6, (0, .2, 0)).move(.790, 1.420, .0)
    clip(fx, c, "signout", .216, .280, 970)
    fx.add("steel", bent([(.790+.075, 1.572, .016), (.790+.100, 1.50, .022), (.790+.112, 1.36, .018), (.790+.110, 1.262, .016)], .0010, 4, 4)); fx.add("rubber", lathe([(0, 0), (.0008, .001), (.0036, .012), (.0036, .120), (0, .121)], 8, .0005).turn("x", 2).move(.900, 1.142, .010).shade((.5, .8, 1.9)))
    return fx


def clip(fx, place, name, w, h, seed, more=0):
    """Clipboard on a nail, with a spring clip and one sheet that counts."""
    bw, bh = w+.014, h+.042
    fx.add("pine", place(plate(rounded(bw, bh, .010, 3), .0036, .001).shade((.55, .42, .32)).move(0, 0, .0045)))
    for k in range(more): fx.add("prints", place(hung("sheet", w, h, seed+20+k, .006, .02).turn("z", .8*(-1)**k).move(.001*k, -.012, .0078+.0004*k)))
    fx.add("prints", place(hung(name, w, h, seed, .009, .03).move(0, -.012, .0088)))
    jaw = run([(.0090, -.0160), (.0150, -.0165), (.0185, -.0080), (.0175, .0060), (.0120, .0165), (.0100, .0160), (.0160, -.0060)], -.050, .050, .0006, closed=True)
    y = bh/2-.022
    fx.add("steel", place(jaw.warp(lambda p: np.stack([p[:, 0]*(1-.35*smooth(-.01, .016, p[:, 1])), p[:, 1], p[:, 2]], 1)).kept(.4).move(0, y, 0)), place(bent([(-.014, .010, .013), (-.015, .024, .012), (0, .036, .009), (.015, .024, .012), (.014, .010, .013)], .0013, 5, 3).move(0, y, 0)))
    nail = lathe([(.0017, -.004), (.0017, .0135), (.0040, .0140), (.0040, .0150), (0, .0155)], 8, .0002, axis="z").kept(.4)
    fx.add("steel", place(nail.move(0, y+.0335, 0)))


def bulletin():
    """Cork in an oak frame, by the public side. Notices three deep."""
    fx = Fixture("bulletin", (3., 1.500, -1.480), -90)
    w, h = 1.300, .880
    x, y, cw, ch = face("cork")
    for i in range(3):
        for j in range(2):
            u, v = (i % 2), (j % 2)
            cell = (x+cw*u, y+ch*v, cw*(1-2*u), ch*(1-2*v))
            fx.add("prints", sheet(lambda a, b, i=i, j=j: (-w/2+w*(i+a)/3, -h/2+h*(j+b)/2, 0*a+.0120+.0006*np.sin(7*a+i)), 2, 2, cell, back=False))
    fx.add("oak", mitred([(-.012, .010), (-.012, .018), (-.006, .024), (.024, .024), (.030, .018), (.030, 0)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.002, joint=.0002, cuts=2).shade(dirt(980, .3, .2)))
    items = [("notice_road", .205, .262, -.50, .245, 2.), ("notice_bags", .190, .246, -.265, .215, -1.4), ("notice_supper", .165, .215, -.045, .255, 3.2), ("notice_hunt", .180, .238, .175, .250, -.8), ("memo", .205, .262, .435, .235, 1.2),
             ("notice_burn", .180, .238, -.515, -.115, -2.6), ("notice_dog", .150, .200, -.295, -.155, 1.6), ("form_b", .200, .258, -.045, -.130, -1.), ("phones", .150, .212, .215, -.110, 2.4), ("slip_1", .085, .062, .385, -.020, -6.), ("slip_3", .085, .062, .475, -.115, 5.), ("leaflet_1", .095, .200, .375, -.240, -3.)]
    for k, (name, a, b, u, v, t) in enumerate(items):
        place = lambda m: m.turn("z", t).move(u, v, .0128+.0010*(k % 3))
        fx.add("prints", place(hung(name, a, b, 985+k, .020 if b > .1 else .010, .05, (2, 3))))
        tack(fx, *(np.array([sin(np.radians(-t))*b*.45, b*.455, 0])+[u, v, .0134+.0010*(k % 3)]), 1000+k)
    for k, (u, v) in enumerate(((.55, -.30), (.52, -.33), (-.12, .02), (.30, -.36))): tack(fx, u, v, .0125, 1020+k)
    fx.add("prints", card("nails", .20, .10).move(.52, -.22, .0128))
    # A picture used to hang below. Four holes and a clean patch say so.
    return fx


# --- North wall -------------------------------------------------------------

def clock():
    fx = Fixture("clock", (-1.420, 2.440, -5.))
    r = .172
    fx.add("enamel", lathe([(r-.010, 0), (r, .006), (r+.002, .034), (r-.013, .046), (r-.017, .020)], 36, .002, seg=2, axis="z").shade((.30, .29, .27)).kept(.5))
    fx.add("prints", round_print("clock", r-.016, 36).move(0, 0, .0205))
    fx.add("glass", lathe([(r-.0165, .0400), (r*.55, .0440), (0, .0465)], 32, 0., axis="z").kept(1.))
    fx.add("zinc", bent([(.060, r-.002, .012), (.062, r+.10, .010), (.062, .358, .010)], .0078, 8, 2))
    return fx


def clock_hands():
    fx = Fixture("clock_hands", (-1.420, 2.440, -4.976))
    a, b = 1*30+26*.5, 26*6
    fx.add("iron", plate([(-.0045, -.022), (.0045, -.022), (.0036, .086), (-.0036, .086)], .0010, .0003).turn("z", -a), plate([(-.0036, -.028), (.0036, -.028), (.0024, .130), (-.0024, .130)], .0010, .0003).turn("z", -b).move(0, 0, .0026), lathe([(.007, 0), (.007, .005), (0, .0056)], 12, .0006, axis="z"))
    return fx


def frame(fx, name, w, h, place, seed, bar=.028):
    fx.add("prints", place(sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, .0060+.0010*np.sin(4*u+2*v)), 3, 3, face(name), back=False)))
    fx.add("oak", place(mitred([(-.004, .006), (-.004, .012), (.004, .019), (bar*.6, .022), (bar, .016), (bar, 0)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.002, joint=.0002, cuts=2).shade((.62, .50, .42)).shade(dirt(seed, .3, .2))))
    fx.add("glass", place(sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, 0*u+.0095), 1, 1, back=False)))


def county_map():
    """Under glass, a little crooked since the day the gate was hung."""
    fx = Fixture("county_map", (-.345, 1.560, -5.), 0)
    frame(fx, "map", .820, .610, lambda m: m.turn("x", .9, (0, -.333, 0)).turn("z", -.9).move(0, 0, .004), 1031)
    return fx


def key_board():
    """Six brass hooks on an oak board that hands have polished round each of them."""
    fx = Fixture("key_board", (.750, 1.450, -4.995))
    board = box(.860, .500, .050, .0060, seg=2, cut=(5, 2, 0)).move(0, 0, .025)
    lines = lumps(1041, .3)
    near = sum(np.exp(-((board.p[:, 0]-(x-.75))/.045)**2-((board.p[:, 1]+.02)/.07)**2) for x, _, _ in HOOKS)
    board.e = np.clip(board.e-.45*near*(board.p[:, 2] > .045), 0, 1)
    fx.add("oak", board.shade(dirt(1042, .4, .16)))
    front = .0500
    fix(fx, "brass", [(s*.405, t*.225) for s in (-1, 1) for t in (-1, 1)], front+.0002, .0052, 1043, "iron")
    for k, (x, y, z) in enumerate(HOOKS):
        q = lambda m: m.move(x-.750, y-1.450, z+4.995)
        base = front-(z+4.995)
        fx.add("brass", q(lathe([(.0095, 0), (.0095, .0012), (.0026, .0042)], 14, .0005, axis="z").move(0, -.0036, base)), q(bent([(0, -.0036, base+.002), (0, -.0042, .000), (0, .0010, .0105), (0, .0095, .0120), (0, .0150, .0090)], .0021, 6, 2, .35, caps=True)))
        label = lambda m: m.turn("z", (.4, -.7, .3, .9, -1.6, -.3)[k]).move(x-.750, .1270, front)
        a, b = .0500, .0152
        fx.add("brass", label(mitred([(-.0014, .0014), (.0010, .0028), (.0040, 0)], [(-a, -b), (a, -b), (a, b), (-a, b)], r=.0005).kept(.3).shade(dirt(1050+k, .05, .3))), *[label(chip(.012, .010, .0010, "Z").move(s*.0585, 0, .0005)) for s in (-1, 1)], *[label(slot(.0030, .0030).move(s*.0605, 0, .0011)).shade(.35) for s in (-1, 1)])
        fx.add("prints", label(card(f"key_{k}", .1000, .0284, .0010, fine=3).move((.0, .0, .0, .0, .0035, 0)[k], (0, 0, 0, 0, -.0022, 0)[k], .0008)))
        # Every key has swung against the board for years.
        fx.add("prints", card("grime", .085, .150).move(x-.750, -.035, front+.0004), card("scratch", .055, .034).turn("z", 90).move(x-.750, -.050, front+.0005))
    fx.add("prints", card("top", .260, .0440).move(-.004, .2000, front+.0004))
    for s in (-1, 1): fx.add("brass", rivet(.0030, .0018, 9).move(-.004+s*.122, .2000, front+.0004))
    return fx


def tag(name, w=.030, h=.0465):
    """Fibre tag with an eyelet. Its hole is at the origin and it hangs from there."""
    o = np.array([(-w/2+.008, .0085), (-w/2, .0005), (-w/2, .0085-h), (w/2, .0085-h), (w/2, .0005), (w/2-.008, .0085)])
    body = plate(o, .0012, .0003).move(0, 0, -.0006)
    x, y, cw, ch = face(name)
    out = []
    for s in (1, -1):
        m = plate(o*[.97, .985], .0002, .00005).move(0, 0, .0007)
        m.uv = np.stack([x+cw*(.5+m.p[:, 0]/w), y+ch*(.0085-m.p[:, 1])/h], 1)
        out.append(m if s > 0 else m.turn("y", 180))
    body.uv = np.tile([x+cw*.1, y+ch*.9], (len(body.p), 1))
    return join([body, *out]), lathe([(.0022, .0008), (.0034, .0016, 0), (.0046, .0006)], 9, .0002, axis="z")


def flat_key(bow, blade, length, thick, cuts, hole=.32, wide=.0085):
    """Pin-tumbler key: pierced bow at the top, cuts along one side, a milled groove."""
    n = 12
    outer = oval(*bow, n, .72)
    inner = oval(min(bow)*hole, min(bow)*hole, n)+[0, bow[1]*.42]
    head = washer(outer, inner, thick).move(0, -bow[1], -thick/2)
    y0 = -2*bow[1]+.002
    pts = [(-wide/2, y0), (-wide/2, y0-.004), (-wide*.36, y0-.005), (-wide*.36, y0-length+.004), (-.0004, y0-length)]
    step = (length-.013)/len(cuts)
    pts += [(wide*.40, y0-length+.004)]
    for k, c in enumerate(cuts):
        y = y0-length+.0055+step*k
        pts += [(wide*.40-c, y), (wide*.40-c, y+step*.42), (wide*.40, y+step*.80)]
    pts += [(wide*.40, y0-.005), (wide/2, y0-.004), (wide/2, y0)]
    stem = plate(pts, thick/2, .0003)
    groove = slot(.0011, length*.82).move(-wide*.10, y0-length*.50, thick/2+.0001).shade(.45)
    return join([head, stem, mirrored(stem), groove, groove.turn("y", 180, (-wide*.10, 0, 0))])


def lever_key(length, r, bow, bit, notch, tip=True):
    """Solid key for a lever lock: ring bow, collar, round shank with a pin, and its bit."""
    b = oval(*bow, 10)
    parts = [tube(np.column_stack([b, 0*b[:, 0]])-[0, bow[1], 0], .0023, n=5, closed=True, e=.4)]
    y0 = -2*bow[1]
    end = [(0, -length-.004), (r*.62, -length-.0035), (r*.70, -length), (r, -length)] if tip else [(0, -length), (r, -length)]
    parts.append(lathe(end+[(r, -.016, 0), (r*1.7, -.0145, 0), (r*1.7, -.0095, 0), (r*1.05, -.007, 0), (r*1.2, .001, 0)], 10, .0003).move(0, y0, 0))
    w, h = bit
    a, b2 = -length+.003, -length+.003+h
    o = [(r*.6, a), (r+w, a), (r+w, a+h*.22), (r+w-notch[0], a+h*.22), (r+w-notch[0], a+h*.40), (r+w, a+h*.40), (r+w, a+h*.62), (r+w-notch[1], a+h*.62), (r+w-notch[1], a+h*.80), (r+w, a+h*.80), (r+w, b2), (r*.6, b2)]
    p = plate(o, .0014, .0004)
    parts += [p.move(0, y0, 0), mirrored(p).move(0, y0, 0)]
    return join(parts)


def hollow_key():
    """The old one without a name. A barrel key: its shank is a tube, and the mouth of
    the tube looks at whoever stands before the board, because the bow has been
    pushed over the hook as far as it goes and stands off from it."""
    L, R, bore = .078, .0062, .0043
    bow = oval(.0165, .0125, 16, .9)
    parts = [tube(np.column_stack([bow, 0*bow[:, 0]])-[0, .0125, 0], .0031, .0036, n=8, closed=True, up=(0, 0, 1), e=.35)]
    y0 = -.0255
    mouth = [(0, -L+.030), (bore, -L+.030), (bore, -L+.0008), (bore+.0006, -L), (R-.0005, -L), (R, -L+.0006), (R, -.020), (R*1.38, -.0185), (R*1.38, -.0150), (R*1.10, -.0135), (R*1.10, -.0105), (R*1.45, -.0085), (R*1.25, -.0020), (0, .0010)]
    shank = lathe(mouth, 20, .0002)
    # The mouth has been bright for ninety years; the bore never.
    inside = (np.hypot(shank.p[:, 0], shank.p[:, 2]) < bore+.0002) & (shank.p[:, 1] < -.02)
    shank.tone = shank.tone*np.where(inside, np.where(shank.p[:, 1] < -L+.002, .45, .10), 1.)[:, None]
    shank.e = np.where((shank.p[:, 1] < -L+.0010) & ~inside, 0., np.maximum(shank.e, .75))
    parts.append(shank.move(0, y0, 0))
    a = -L+.0055
    o = [(R*.7, a), (R+.0145, a), (R+.0145, a+.0045), (R+.0085, a+.0045), (R+.0085, a+.0070), (R+.0145, a+.0070), (R+.0145, a+.0165), (R+.0110, a+.0165), (R+.0110, a+.0190), (R*.7, a+.0190)]
    p = plate(o, .0020, .0005)
    parts += [p.move(0, y0, 0), mirrored(p).move(0, y0, 0)]
    return join(parts)


def keys():
    """Each round its own hook. The ring sits in the bend, four millimetres below the point."""
    low = -.0020
    r = .0125
    split = lambda: ring(r, .0013, 10, 4).move(0, low-r, 0)
    under = low-2*r+.0010

    def tagged(fx, i, x, tilt, z=.0050):
        body, eye = tag(f"tag_{i}")
        q = lambda m: m.turn("z", tilt).move(x, under-.0005, z)
        fx.add("prints", q(body)); fx.add("brass", q(eye))

    fx = Fixture(NAMES[0], HOOKS[0])
    fx.add("steel", split()); fx.add("brass", flat_key((.0125, .0115), 0, .031, .0021, (.0012, .0026, .0008, .0021, .0016)).shade(dirt(1101, .02, .3)).turn("z", -9).move(-.004, under+.0042, .0000))
    tagged(fx, 0, .006, 7)

    fx = Fixture(NAMES[1], HOOKS[1])
    fx.add("steel", split())
    # Ignition key with a rubber head, and the smaller one for the trunk.
    car = flat_key((.0130, .0125), 0, .034, .0022, (.0018, .0008, .0024, .0012, .0020, .0006)).turn("z", 12).move(.003, under+.0045, -.0022)
    head = washer(oval(.0148, .0145, 18, .6), oval(.0042, .0042, 18)+[0, .0054], .0056, .0012).move(0, -.0126, -.0028).turn("z", 12).move(.003, under+.0045, -.0022)
    fx.add("steel", car, flat_key((.0095, .0095), 0, .025, .0018, (.0014, .0022, .0006, .0018), wide=.0072).turn("z", -17).move(-.005, under+.0040, .0025)); fx.add("rubber", head)
    tagged(fx, 1, -.001, -4, .0070)

    fx = Fixture(NAMES[2], HOOKS[2])
    fx.add("steel", split()); fx.add("steel", flat_key((.0110, .0125), 0, .023, .0020, (.0020, .0008, .0015, .0024), hole=.38, wide=.0090).turn("z", 6).move(.004, under+.0045, -.0010).shade((1.0, .93, .80)))
    tagged(fx, 2, -.007, -10, .0040)

    # The ring of three for the cells. It is too big for the hook and hangs askew.
    fx = Fixture(NAMES[3], HOOKS[3])
    big = .0315
    fx.add("iron", ring(big, .0022, 22, 5).move(0, .0002-big, 0).turn("z", 0)); fx.add("brass", lathe([(.0032, -.006), (.0036, -.005), (.0036, .005), (.0032, .006)], 10, .0004, axis="x").move(0, .0002-2*big, 0))
    for a, L, bow, bit, cut, z, t in ((-24, .066, (.0125, .0105), (.0100, .0150), (.0035, .0055), .0045, -9), (3, .072, (.0135, .0110), (.0105, .0165), (.0055, .0030), -.0010, 2), (31, .061, (.0120, .0105), (.0095, .0145), (.0045, .0045), .0040, 13)):
        s, c = sin(np.radians(a)), cos(np.radians(a))
        fx.add("steel", lever_key(L, .0040, bow, bit, cut).turn("y", 25*np.sign(a)+8).shade(dirt(int(1110+a), .02, .35)).turn("z", t).move(big*s, .0002-big-big*c+.0045, z))

    fx = Fixture(NAMES[4], HOOKS[4])
    old = hollow_key().move(0, .0060, 0).turn("y", 24).turn("x", -47).turn("z", 5)
    fx.add("steel", old.move(0, .0010, .0020).shade((.66, .60, .54)).shade(dirt(1121, .03, .35)))

    fx = Fixture(NAMES[5], HOOKS[5])
    fx.add("steel", split()); fx.add("iron", lever_key(.058, .0046, (.0145, .0120), (.0110, .0135), (.0030, .0060)).turn("y", -14).turn("z", 5).move(-.003, under+.0045, -.0010).shade((1.3, 1.15, 1.)))
    tagged(fx, 3, .008, 12, .0070)


def duty():
    """Tonight's sheet on its clipboard, right of the keys."""
    fx = Fixture("duty", (1.405, 1.470, -5.), 0)
    clip(fx, lambda m: m.turn("z", 1.2, (0, .16, 0)), "duty", .216, .280, 1131, 2)
    return fx


# --- West and south ---------------------------------------------------------

def files(number, z, seed, tint, ajar):
    """Four-drawer letter file, against the west wall behind the coffee."""
    fx = Fixture(f"files_{number}", (-2.985, 0, z), 90)
    W, H, F = .382, 1.320, .640
    tint = np.array(tint)
    wave = lumps(seed, .5)
    e = lambda m, s=seed+1: fx.add("enamel", m.shade(tint).shade(dirt(s, .4, .20, .25, .03)))
    for s in (-1, 1):
        side = box(.012, H-.03, F-.018, .002, cut=(0, 2, 2), skip="x" if s < 0 else "X").move(s*(W/2-.006), H/2, F/2-.01)
        e(side.warp(lambda p: p-np.outer(s*(.004*bump(p, (s*W/2, .42, .50), .07)+.0015*wave(p)*smooth(0, .1, p[:, 1]-.02)), [1., 0, 0])))
    top = box(W+.004, .028, F, .006, seg=2, cut=(2, 0, 2)).move(0, H-.014, F/2)
    e(top.warp(lambda p: p-np.outer(.0022*np.cos(p[:, 0]/W*3)*np.cos((p[:, 2]-F/2)/F*3)+.004*bump(p, (W*.4, H, F), .025), [0, 1., 0])))
    fx.add("iron", between((-W/2+.012, .010, F-.060), (W/2-.012, H-.03, F-.052), .001, "Z").shade(.30), between((-W/2+.015, .0, .03), (W/2-.015, .055, F-.045), .001, "Yy"))
    e(between((-W/2+.010, .040, F-.040), (W/2-.010, .062, F-.004), .002))
    r = np.random.default_rng(seed)
    pitch = (H-.092)/4
    for k in range(4):
        y, out = .062+pitch*(k+.5), .001+.0025*r.random()+(ajar if k == 2 else 0)
        w, h = W-.030, pitch-.0095
        near = [s*t for s in (-1, 1) for t in (.5,)]
        front = box(w, h, .020, .0032, cut=([s*(w/2-.019) for s in (-1, 1)], [s*(h/2-.019) for s in (-1, 1)], 0), skip="Z")
        spots = [(r.choice([-1, 1])*r.uniform(.135, .155), r.uniform(-.1, .10), r.uniform(.018, .030), r.uniform(.002, .004)) for _ in range(2)]

        def press(p):
            q = p.copy(); f = p[:, 2] > .006
            q[:, 2] += f*.0022*smooth(.012, .0189, w/2-abs(p[:, 0]))*smooth(.012, .0189, h/2-abs(p[:, 1]))
            for a, b, c, d in spots: q[:, 2] -= f*d*bump(p*[1, 1, 0], (a, b, 0), c)
            return q
        front = front.warp(press).turn("z", r.normal(0, .15)).move(0, y, F-.012+out)
        e(front, seed+3+k)
        if ajar and k == 2:
            # Left open by a hand's breadth: sides, and the heads of the folders.
            for s in (-1, 1): e(between((s*(w/2-.012)-.001, y-h/2+.01, F-.055), (s*(w/2-.012)+.001, y+.045, F+out-.02), .0004))
            for j in range(7): fx.add("prints", paint(bx(w-.045-.012*(j % 3), .235, .0016+.003*(j % 2), .0004), "folder").turn("x", -4-2*(j % 3)).move(.004*(j % 3-1), y-.030+.006*(j % 2), F+out-.036-.012*j))
        z1 = F-.002+out+.0022
        fx.add("chrome", tube(curve([(-.058, y-.038, z1-.002), (-.052, y-.038, z1+.022), (0, y-.038, z1+.029), (.052, y-.038, z1+.022), (.058, y-.038, z1-.002)], 1), .0032, .0056, 8, up=(0, 1, 0), power=.9, e=.3))
        for s in (-1, 1): fx.add("chrome", chip(.018, .024, .002, "Z").move(s*.058, y-.038, z1+.0002).kept(.3))
        fx.add("chrome", mitred([(.0060, 0), (.0060, .0024), (.0025, .0040), (0, .0010)], [(-.040, y+.030), (.040, y+.030), (.040, y+.074), (-.040, y+.074)], r=.0007).kept(.35).move(0, 0, z1-.0008))
        fx.add("prints", card(f"card_{(k+4*(number-1)) % 8}", .079, .0420, .0008, fine=3).turn("z", r.normal(0, .9)).move(0, y+.052, z1))
        fx.add("prints", card("grime", .20, .11).move(.0, y-.060, z1+.0002))
    fx.add("chrome", lathe([(.0095, 0), (.0095, .0035), (.0072, .0050), (0, .0050)], 14, .0005, axis="z").move(.145, .062+pitch*3.5+.085, F+.003))
    if number == 1:
        rng = np.random.default_rng(seed+30)
        fx.add("prints", pile(rng, .215, .285, .12, (.12, .24), 5, 'page_b', .010).turn("y", 12).move(-.03, H, .33))
    else:
        fx.add("prints", shop.wrap(between((-.155, H+.0004, .16), (.155, H+.250, .54), .002, "Y").turn("y", -5, (0, 0, .35)), "folder", (9, 0), 700, H), card("card_7", .110, .056).turn("y", -5).turn("z", 1.4).move(.03-.016, H+.15, .5425))
        fx.add("prints", shop.wrap(between((-.160, H+.215, .155), (.160, H+.256, .545), .002).turn("y", -5, (0, 0, .35)), "folder", (60, 9), 700, H))
    return fx


def calendar():
    fx = Fixture("calendar", (-3., 1.640, -3.300), 90)
    w, h = .300, .450
    fx.add("prints", *[hung("sheet", w, h, 1201+k, .010, .02).move(.0006*k, -.001*k, .0004*k) for k in range(2)], hung("calendar", w, h, 1204, .020, .02, (4, 7)).turn("z", .8).move(0, 0, .0020))
    fx.add("steel", bx(w+.004, .012, .0030, .0010).turn("z", .8).move(0, h/2-.004, .0030)); fx.add("brass", rivet(.0040, .0030, 9).move(-.003, h/2-.002, .0046))
    return fx


def coat_hooks():
    """Rail with four hooks at the public end, and a hat that nobody has asked for."""
    fx = Fixture("coat_hooks", (-3., 1.700, -.760), 90)
    fx.add("oak", box(.860, .110, .020, .0045, seg=2, cut=(4, 0, 0)).move(0, 0, .010).shade(dirt(1211, .4, .2)))
    fix(fx, "brass", [(-.395, 0), (.395, .002)], .0202, .0050, 1212, "iron")
    for k, x in enumerate((-.300, -.100, .100, .300)):
        q = lambda m: m.turn("z", (0, 1, -3, .5)[k]).move(x, 0, .020)
        fx.add("iron", q(plate(rounded(.026, .078, .010, 3), .004, .0012)), q(bent([(0, -.012, .003), (0, -.032, .022), (0, -.026, .046), (0, .000, .056)], .0046, 5, 2)), q(bent([(0, .020, .003), (0, .036, .034), (0, .072, .076)], .0046, 5, 2)),
               q(lathe([(0, -.007), (.0068, -.0026, 0), (.0068, .0026, 0), (0, .007)], 10, .002).move(0, .002, .056)), q(lathe([(0, -.007), (.0068, -.0026, 0), (.0068, .0026, 0), (0, .007)], 10, .002).move(0, .074, .077)))
        fx.add("steel", *[q(screw(.0036, 50)[0].move(0, t, .004)) for t in (-.031, .031)])
    fx.add("prints", card("grime", .62, .42).move(0, -.24, .0004))
    # Campaign hat: stiff brim, four dents in the crown, band and strap.
    n = 37
    line = [(.086, .001), (.186, .0014), (.190, .0032, .0012), (.186, .0050), (.150, .0046), (.100, .0050, .010), (.0915, .016), (.0890, .050), (.0820, .088), (.0700, .112, .012), (.040, .1190), (0, .1200)]

    def shape(p):
        q = p.copy()
        rr, a = np.hypot(p[:, 0], p[:, 2]), np.arctan2(p[:, 0], p[:, 2])
        oval_ = 1+.09*np.cos(2*a)
        q[:, 0] = p[:, 0]*oval_; q[:, 2] = p[:, 2]*oval_
        high = smooth(.045, .112, p[:, 1])
        pinch = sum(np.exp(-(((a-t+pi) % (2*pi)-pi)/.42)**2) for t in (pi/4, 3*pi/4, -pi/4, -3*pi/4))
        q[:, [0, 2]] *= (1-.30*high*pinch)[:, None]
        q[:, 1] -= .020*pinch*high*smooth(0, .06, rr)
        q[:, 1] += .0075*np.cos(2*a+pi)*smooth(.10, .19, rr)*(p[:, 1] < .010)+.0022*np.sin(3*a+1)*smooth(.1, .19, rr)*(p[:, 1] < .010)
        return q
    hat = lathe(line, n, .002, seg=2)
    # Finer rings on the crown, so that the dents have something to bend.
    place = lambda m: m.turn("y", 187).turn("x", 82).turn("z", 9).move(-.300, -.070, .030)
    fx.add("wool", place(hat.warp(shape).kept(.8)).shade(np.array([1.05, .86, .62])).shade(lambda p: 1-.12*smooth(-.2, .8, lumps(1215, .09)(p))))
    band = lathe([(.0915, .006), (.0935, .008, 0), (.0915, .031, 0)], n, .001)
    fx.add("rubber", place(band.warp(shape)).shade((1.5, 1.05, .75)))
    star = [(.0165*(1 if k % 2 == 0 else .46)*sin(k*pi/6), .0165*(1 if k % 2 == 0 else .46)*cos(k*pi/6)) for k in range(12)]
    fx.add("brass", place(plate(star, .002, .0005).kept(.4).turn("x", -4).move(0, .034, .0975)), place(rivet(.0045, .002, 10).move(0, .034, .0995)))
    return fx


def switch():
    """Switch by the door, conduit up the wall and over to the lamp that has no current."""
    fx = Fixture("switch", (2.245, 1.220, 0), 180)
    fx.add("zinc", rubs(box(.072, .118, .046, .006, 2).move(0, 0, .023), 1221, .05))
    fx.add("steel", plate(rounded(.074, .120, .004, 3), .0014, .0005).move(0, 0, .0462).kept(.45).shade(dirt(1222, .03, .35)))
    fx.add("iron", bx(.011, .025, .001, .0003).move(0, 0, .0479).shade(.4)); fx.add("rubber", bx(.0082, .013, .022, .0024).turn("x", -24).move(0, -.004, .054).shade((2.6, 2.2, 1.7)))
    fix(fx, "steel", [(0, .030), (0, -.030)], .0476, .0034, 1223, "iron")
    fx.add("prints", card("grime", .20, .27).move(.015, .01, .0003), card("nails", .09, .045).move(-.10, .10, .0004))
    top = 2.8-1.220
    lamp = (2.245-.02, 0, 2.55)		# The lamp, from here: to the left of whoever faces the door from inside.
    path = [(0, .059, .016), (0, top-.014, .016), (0, top-.014, 2.55), (1.60, top-.014, 2.55)]
    wing.conduit(fx, path, .0092, "zinc", (((0, .085, .016), (0, 1, 0)), ((0, top-.014, 1.45), (0, 0, 1)), ((.8, top-.014, 2.55), (1, 0, 0))), 1224, 4)
    fx.add("zinc", lathe([(.0095, 0), (.0150, 0), (.0150, .006), (.0095, .006)], 8, .0008).move(0, .059, .016))
    turn = lambda m: m
    for y in (.42, .95, 1.42):
        omega = [(0, -.022), (.0014, -.022), (.0014, -.0106), *[(.016+.0106*sin(a), .0106*-cos(a)) for a in np.linspace(.4, pi-.4, 3)], (.0014, .0106), (0, .0106)]
        band = run([(p, q) for p, q in omega], -.008, .008, .0004).kept(.3).turn("z", 90)
        fx.add("zinc", band.move(0, y, 0)); fix(fx, "steel", [(.0165, y)], .0014, .0036, int(y*100), "iron")
    for q in (.75, 1.9):
        fx.add("zinc", bx(.050, .0014, .016, .0004).move(0, top-.0010, q)); fx.add("zinc", bx(.022, .0014, .016, .0004).move(0, top-.0240, q))
    return fx


def striplight():
    """Two forty-watt tubes on a pan under the ceiling. Dead with everything else."""
    fx = Fixture("striplight", (0, 2.800, -2.550))
    white = np.array([1.25, 1.23, 1.12])
    pan = run([(-.066, 0), (-.066, -.010), (-.040, -.052, .004), (.040, -.052, .004), (.066, -.010), (.066, 0)], -.625, .625, .002, ticks=(-.61, 0, .61))
    fx.add("enamel", pan.shade(white*.85).shade(dirt(1231, .4, .2)))
    for z in (-.048, .048):
        old = lathe([(0, -.604), (.0120, -.604), (.0190, -.596), (.0190, .596), (.0120, .604), (0, .604)], 14, .002, axis="x")
        # Both ends have gone dark long ago.
        fx.add("porcelain", old.kept(1.).move(0, -.078, z).shade(lambda p: 1-.72*smooth(.50, .585, abs(p[:, 0]))))
        for s in (-1, 1): fx.add("steel", lathe([(0, -.012), (.0196, -.012), (.0196, .008), (0, .008)], 10, .0006, axis="x").move(s*.598, -.078, z)); fx.add("porcelain", bx(.012, .052, .024, .003).move(s*.616, -.070, z).shade(.85))
    fx.add("steel", bx(.10, .0012, .05, .0004).move(.2, -.0528, 0))
    return fx


def skirting():
    """Oak board and quarter round. It keeps clear of the openings."""
    fx = Fixture("skirting")
    line = [(.0145, .0), (.0145, .100, .003), (.0095, .112, .003), (.0, .116)]
    shoe = [(.0285, .0), (.0265, .0085, .004), (.0145, .0165)]
    spans = [((-1.965, -3.), (0, 0), 0), ((3., -.880), (0, 0), 0)]
    walls = [(0, (0, 0, -5.), [(-3., -1.970), (-.880, 3.)]), (180, (0, 0, 0), [(-3., -2.060), (-.850, 3.)]), (90, (-3., 0, 0), [(0., 5.)]), (-90, (3., 0, 0), [(-5., 0.)])]
    rng = np.random.default_rng(1241)
    for yaw, at, runs in walls:
        for x0, x1 in runs:
            cuts = [x0, *sorted(rng.uniform(x0+.6, x1-.6, int((x1-x0)/3.))), x1] if x1-x0 > 2.4 else [x0, x1]
            for a, b in zip(cuts[:-1], cuts[1:]):
                out = rng.uniform(0, .0012)
                m = run(line, a+.0004, b-.0004, .002, ticks=())+run(shoe, a, b, .002, ticks=())
                fx.add("oak", m.move(0, 0, out).turn("y", yaw).move(*at).shade((.72, .60, .50)).shade(dirt(1242, .6, .25, .08, 0)))
    return fx


def mat():
    """Ribbed rubber inside the door. One corner has turned up and stayed so."""
    fx = Fixture("mat", (1.440, 0, -.530), 2.5)
    w, d = .920, .600
    many = 10
    z = [-d/2+.030+(d-.060)*k/many for k in range(many+1)]
    line = [(-d/2, .0), (-d/2, .0042)]
    for a, b in zip(z[:-1], z[1:]): line += [(a, .0050, 0), (a+(b-a)*.30, .0088, 0), (a+(b-a)*.62, .0088, 0), (a+(b-a)*.92, .0050, 0)]
    line += [(d/2, .0042), (d/2, .0)]
    m = run(line[::-1], -w/2, w/2, .001, ticks=(.3,), caps="none")
    lift = lambda p: p+np.outer(.030*np.maximum(0, (p[:, 0]-.22+p[:, 2]-.10)/.38)**2, [0, 1., 0])+np.outer(.0015*lumps(1251, .4)(p*[1, 0, 1]), [0, 1., 0])
    fx.add("rubber", m.warp(lift).shade(dirt(1252, .25, .30)))
    for s in (-1, 1): fx.add("rubber", box(.030, .0050, d, .0015, cut=(0, 0, 2), skip="Y").move(s*(w/2-.004), .0028, 0).warp(lift).shade(.9))
    return fx


# --- Together ---------------------------------------------------------------

THINGS = (counter, bell, book, tray, leaflets, desk, blotter, radio, phone, ashtray, desk_lamp, reports, typewriter, chair, wastebasket, side_table, coffee, gun_rack, bulletin,
          clock, clock_hands, county_map, key_board, keys, duty, calendar, coat_hooks, switch, striplight, skirting, mat)
WALLS = [box(.1, 3., 5.4, .001).move(x, 1.45, -2.5) for x in (-3.05, 3.05)]+[box(3.95, 3., .1, .001).move(-1.025, 1.45, .05), box(1.05, 3., .1, .001).move(2.475, 1.45, .05), box(1., .88, .1, .001).move(1.45, 2.56, .05),
         box(1.1, 3., .1, .001).move(-2.45, 1.45, -5.05), box(3.95, 3., .1, .001).move(1.025, 1.45, -5.05), box(.95, .9, .1, .001).move(-1.425, 2.55, -5.05), box(6.2, .1, 5.4, .001).move(0, -.05, -2.5), box(6.2, .1, 5.4, .001).move(0, 2.85, -2.5)]


def shut(m):
    """Cards against a wall keep half a millimetre, so that nothing fights in the depth buffer."""
    return m


def build():
    for make in THINGS: make()
    files(1, -4.175, 1301, (.80, .84, .78), .055)
    files(2, -4.600, 1331, (1.02, .92, .74), 0.)
    clear = {"glass"}
    keep = {name: {k: fx.parts.pop(k) for k in list(fx.parts) if k in clear} for name, fx in shop.fixtures.items()}
    wing.sheltered(WALLS)
    for name, parts in keep.items(): shop.fixtures[name].parts.update(parts)
    homes = {}
    for name, fx in shop.fixtures.items():
        fx.parts = {k: [fx.world(m) for m in v] for k, v in fx.parts.items()}
        homes[name], fx.at, fx.yaw = fx.at, (0, 0, 0), 0.
    if "whole" not in sys.argv:
        # Eyes in front of the counter and behind it, standing and crouched, and one in the gate.
        wing.STANDS = ((.95, 2.70), (1.00, 1.75), (-2.60, -.20)), ((-2.25, 2.55), (.98, 1.75), (-4.85, -2.15))
        wing.FREE = (1.10, 2.30), (-4.60, -.30)
        wing.WHOLE = set(NAMES)
        wing.SHEER = {"prints", "glass"}
        Fixture("lamps").add("glow", bx(.3, .3, .3).move(-1.4, 1., -6.), bx(.3, .3, .3).move(-1.9, 1.5, -.7))
        wing.in_sight(WALLS)
        del shop.fixtures["lamps"]
    for name in NAMES: shop.fixtures[name].parts = {k: [m.move(*-np.array(homes[name])) for m in v] for k, v in shop.fixtures[name].parts.items()}
    shop.export(OUT, "tools/town/cells/office.py")


if __name__ == "__main__":
    build()
