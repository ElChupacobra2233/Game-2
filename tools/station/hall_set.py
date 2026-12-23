"""Furniture, joinery and ironmongery of the south hall, in metres.

Run hall_papers.py first, then, with numpy and mitsuba installed:
python3 tools/station/hall_set.py

Each fixture keeps its own origin with +Z towards the corridor and Y up, and
becomes one node per stock in game/world/hall_set.glb, named fixture__stock.
Stocks are finishes from fixtures.gd or threshold.gd. COLOR_0 holds the shelter
of a point in rgb, traced among its neighbours, and its exposure in alpha:
1 on an open face, 0 at an arris where the paint goes first.
"""
from math import pi, sin, cos
from pathlib import Path
import json
import struct
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from hall_papers import CELLS, SIZE
from hall_shapes import (Mesh, box, bump, curve, dirt, join, lathe, lumps, mitred, plate, rounded, run, sheet, smooth, tube)

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"game/world/hall_set.glb"
fixtures = {}


class Fixture:
    def __init__(self, name, at=(0, 0, 0), yaw=0.):
        self.at, self.yaw, self.parts = at, yaw, {}
        fixtures[name] = self

    def add(self, stock, *meshes):
        self.parts.setdefault(stock, []).extend(meshes)

    def world(self, mesh):
        return mesh.turn("y", self.yaw).move(*self.at)


def cell(name, inset=2):
    x, y, w, h = CELLS[name]
    return ((x+inset)/SIZE, (y+inset)/SIZE, (w-2*inset)/SIZE, (h-2*inset)/SIZE)


def wrap(mesh, name, at=(0., 0.), scale=3000., base=None):
    """Lay a print over a block from each side. Bottoms stay at the foot of the cell."""
    x, y, w, h = CELLS[name]
    p, a = mesh.p, np.abs(mesh.n)
    low = p[:, 1].min() if base is None else base
    axis = a.argmax(1)
    u = np.where(axis == 0, p[:, 2]*np.sign(mesh.n[:, 0]), p[:, 0])*scale
    v = np.where(axis == 1, -p[:, 2]*scale, (p[:, 1]-low)*scale)
    v = np.where(axis == 1, v-v[axis == 1].min() if (axis == 1).any() else v, v)
    u = at[0]+u-u.min()+axis*37.
    fold = lambda t, size: size-4-np.abs((t % (2*(size-8)))-(size-8))
    out = Mesh(mesh.p, mesh.n, mesh.t, mesh.e, None, mesh.tone)
    out.uv = np.stack([(x+fold(u, w))/SIZE, (y+h-fold(v+at[1], h))/SIZE], 1)
    return out


def screw(r=.0042, slot=0., dome=.0012):
    """Slotted head seen from +Z, with its slot cut dark."""
    head = lathe([(r, -.0004), (r, dome*.45), (r*.62, dome), (0, dome*1.12)], 9, .0002, axis="z").kept(.35)
    cut = sheet(lambda u, v: ((u-.5)*r*1.72, (v-.5)*r*.30, 0*u+dome*1.16), 1, 1, back=False)
    return head, cut.shade(.3).turn("z", slot)


def rivet(r=.0042, h=.0018, n=10):
    return lathe([(r, -.0005), (r, h*.25), (r*.80, h*.72), (r*.42, h*.97), (0, h)], n, .0002, axis="z").kept(.25)


def knuckle(r, pitch, count=5, n=14):
    """Hinge barrel in one piece, with a hairline where each leaf meets the next."""
    half = pitch*count/2
    line = [(0, -half), (r, -half, .0009)]
    for j in range(1, count):
        y = -half+j*pitch
        line += [(r, y-.0011, 0), (r-.0012, y, 0), (r, y+.0011, 0)]
    return lathe(line+[(r, half, .0009), (0, half)], n, .0004)


def fix(fx, stock, spots, z, r=.0042, seed=1, slot="seal", tone=1.):
    rng = np.random.default_rng(seed)
    for x, y in spots:
        head, cut = screw(r, rng.uniform(0, 180))
        fx.add(stock, head.shade(tone).move(x, y, z)); fx.add(slot, cut.shade(tone).move(x, y, z))


def eased(p, a, b, r):
    """Turn the square corners of a pressing, a by b in half size, into round ones."""
    q = p.copy()
    u, v = np.maximum(0, abs(p[:, 0])-(a-r)), np.maximum(0, abs(p[:, 1])-(b-r))
    k = np.maximum(u, v)/np.maximum(np.hypot(u, v), 1e-9)
    q[:, 0] = np.where(u > 0, np.sign(p[:, 0])*(a-r+u*k), p[:, 0])
    q[:, 1] = np.where(v > 0, np.sign(p[:, 1])*(b-r+v*k), p[:, 1])
    return q


def shy(mesh, tone=.35, sides=False):
    """A ledge a few millimetres deep in a gap keeps its paint and its dirt, and
    takes its light from the front. No lamp reaches it from above."""
    up = smooth(.25, .70, mesh.n[:, 1])
    if sides: up = np.maximum(up, smooth(.80, .97, abs(mesh.n[:, 0])))
    n = mesh.n*(1-up)[:, None]+up[:, None]*np.array([0, -.35, 1.])
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return Mesh(mesh.p, n, mesh.t, np.maximum(mesh.e, up), mesh.uv, mesh.tone*(1-(1-tone)*up)[:, None])


def gleam(mesh, way=(0, 1, 0), low=.36, a=-.30, b=.42, tight=1.):
    """Bright metal mirrors a pale strip above and a dark hall below. The traced
    light is too coarse to draw that line, so the tone of the plating carries it."""
    way = np.asarray(way, float)
    return mesh.shade(low+(1-low)*smooth(a, b, mesh.n@(way/np.linalg.norm(way)))**tight)


def rubs(mesh, seed, scale):
    """A rolled edge loses its paint where hands and boxes pass, and keeps it between."""
    f = lumps(seed, scale)
    mesh.e = np.maximum(mesh.e, np.clip(.60+.42*f(mesh.p), .08, .95))
    return mesh


def void(mesh):
    """The dark behind an opening. Soot-black card, because rubber shows its dust."""
    return wrap(mesh, "kraft", base=0.).shade(.03)


def facing(mesh, front, side, top=None):
    """Tone of a block by the way its faces look: front along Z, side along X."""
    k = mesh.n**2
    return mesh.shade(k[:, 2]*front+k[:, 0]*side+k[:, 1]*((front+side)/2 if top is None else top))


def crush(p, at, reach, push):
    """Knock a corner in along flat folds, the way board gives way."""
    k = np.maximum(0, 1-(np.abs(p-np.asarray(at, float))/np.asarray(reach, float)).sum(1))
    return p+k[:, None]*np.asarray(push, float)


def lines(half, r, *more):
    """Cuts that follow a round corner, and any others the same distance in from both ends."""
    return [s*t for s in (-1, 1) for t in (half-r, half-r*.72, half-r*.42, *more)]


def louvres(fx, stock, half, y0, z, wide, count=6, pitch=.0140):
    """Pressed hoods down both sides of a case, with the dark slot under each."""
    line = [(0, .0085), (.0056, .0064), (.0072, .0036), (.0060, .0008, .0008), (.0048, .0006), (0, .0040)]
    for s in (-1, 1):
        for i in range(count):
            hood = run(line, -wide/2, wide/2, .0010, inner=.003)
            fx.add(stock, hood.turn("y", 90*s).move(s*(half-.0003), y0+pitch*i, z))
            fx.add("seal", box(.0010, .0040, wide-.004, .0003).move(s*(half+.0003), y0+.0008+pitch*i, z))


# --- Paper --------------------------------------------------------------

def slab(w, d, h, rng, name="sheet", curl=.004, fine=5, tone=1., top=True):
    """A sheaf lying flat, top face up, foot at the origin. Corners lift on their own."""
    lift = rng.uniform(-.35, 1., 4)*curl
    droop = rng.uniform(.2, 1.)*curl
    wave = lumps(int(rng.integers(1, 9999)), .16)

    def rise(x, z):
        a, b = x/w+.5, z/d+.5
        corner = sum(l*np.maximum(0, 1-np.hypot(a-i, (b-j))/.55)**2 for l, (i, j) in zip(lift, ((0, 0), (1, 0), (0, 1), (1, 1))))
        return corner-droop*(2*a-1)**2*.35+.0006*wave(np.stack([x, 0*x, z], -1))
    face = [sheet(lambda u, v: ((u-.5)*w, h+rise((u-.5)*w, (.5-v)*d), (.5-v)*d), fine, fine, cell(name), back=False, rim=.2)] if top else []
    x, y, cw, ch = CELLS["leaves"]
    share = min(1., h/.0084)
    start = rng.uniform(0, 1-share)
    parts = [m.shade(tone) for m in face]
    for side in range(4):
        long = w if side % 2 == 0 else d

        def edge(u, v, side=side, long=long):
            t = (u-.5)*long
            X, Z = ((t, 0*t+d/2), (0*t+w/2, -t), (-t, 0*t-d/2), (0*t-w/2, t))[side]
            return X, v*h+rise(X, Z)*(.35+.65*v), Z
        parts.append(sheet(edge, fine, 1, ((x+3)/SIZE, (y+start*ch)/SIZE, (cw-6)/SIZE*min(1, long/.30), ch*share/SIZE), back=False, rim=.5).shade(tone))
    return join(parts)


def folder(w, d, h, rng, tone=1., top=False, ear=.007):
    """Manila folder lying flat, fold to the left. The papers inside never reach the edge of the card."""
    wave = lumps(int(rng.integers(1, 9999)), .15)
    proud = rng.uniform(.004, .012, 3)
    ears = rng.uniform(-.25, 1., 2)*ear
    sag = min(.42*h, .46*ear)

    def cover(u, v):
        x, z = (u-.5)*w, (.5-v)*d
        near = np.clip(np.minimum(w/2-x, d/2-np.abs(z))/.024, 0, 1)
        y = h-sag*(1-near)**2+.0008*wave(np.stack([x, 0*x, z], -1))
        for ear, s in zip(ears, (-1, 1)): y = y+ear*np.maximum(0, 1-np.hypot(w/2-x, d/2-s*z)/.055)**2
        return x, y, z
    a = rng.uniform(0, .3, 2)
    parts = [sheet(cover, 6, 5, cell("folder"), thick=.0005, back=top, rim=.2, part=(a[0], a[1], .7, .7)),
             sheet(lambda u, v: ((u-.5)*w, 0*u+.0004, (.5-v)*d), 1, 1, cell("folder"), back=False, rim=.2),
             sheet(lambda u, v: (-w/2-.30*h*np.sin(pi*v), .0004+(h-.0004)*v+.0008*wave(np.stack([0*u-w/2, 0*u, (u-.5)*d], -1))*v, (u-.5)*d), 4, 3, cell("folder"), back=False, part=(0, .4, 1, .1))]
    card = join(parts).shade(tone)
    inside = slab(w-proud[2], d-proud[0]-proud[1], h-.0012, rng, "sheet", 0., 3, rng.uniform(.70, .98), top=False)
    return card+inside.move(-proud[2]/2, .0005, (proud[0]-proud[1])/2)


def heap(rng, w, d, height, thin=(.0022, .009), spread=.007, curl=.006, count=None, ear=.007, slump=0.):
    """Folders, stapled returns and loose sheets, dropped on one another over the years."""
    y, out = 0., []
    while y < height if count is None else len(out) < count:
        h = rng.uniform(*thin)
        k = rng.uniform(.90, 1.02, 2)
        tone = rng.uniform(.68, 1.)*np.array([1., rng.uniform(.95, 1.), rng.uniform(.88, 1.)])
        last = y+h >= height if count is None else len(out) == count-1
        pick = .3 if last else rng.random()
        if pick < .58:
            quarter = int(rng.integers(4))
            a, b = (w*k[0], d*k[1])[::1 if quarter % 2 == 0 else -1]
            piece, slip = folder(a, b, h, rng, tone, last, ear).turn("y", 90*quarter), 1.
        elif pick < .86:
            piece, slip = slab(w*k[0]*.97, d*k[1]*.97, h, rng, ("sheet", "page_a", "page_b")[int(rng.integers(3))], curl*rng.uniform(.3, 1.2), 4, tone), 1.
        else:
            # A few leaves have slid out and hang over the edge.
            h = .0007
            piece, slip = slab(w*.93, d*.95, h, rng, ("page_b", "sheet")[int(rng.integers(2))], curl*1.4, 5, tone), 1.9
        out.append(piece.turn("y", rng.normal(0, 2.9)).move(rng.normal(0, spread)*slip, y, rng.normal(0, spread)*slip))
        y += h*.96+.0004

    def tired(p):
        q = p.copy()
        q[:, 1] -= slump*np.clip(p[:, 1]/y, 0, 1)*(np.abs(2*p[:, 0]/w)**3+np.abs(2*p[:, 2]/d)**3)
        return q
    return join(out).warp(tired) if slump else join(out)


# --- Left side ----------------------------------------------------------

def cabinet():
    """Four-drawer letter file. The clerk's trolley has met it more than once."""
    fx = Fixture("file", (.711, 0, 4.892), -90)
    W, H, F = .384, 1.245, .150
    wave, fine = lumps(3, .46), lumps(4, .11)
    fx.add("seal", box(.352, .060, .262, .002).move(0, .030, -.008), box(.360, 1.150, .004, .001).move(0, .632, .116))
    rubbed = lumps(5, .17)
    for s in (-1, 1):
        def give(p, s=s):
            q = p.copy()
            inside = smooth(0, .10, .146-abs(p[:, 2]))*smooth(0, .14, .578-abs(p[:, 1]-.632))
            q[:, 0] += .0019*wave(p)*inside-s*.0034*bump(p, (s*.19, .305, .085), .055)-s*.0022*bump(p, (s*.19, .745, -.03), .075)
            return q
        side = box(.0125, 1.160, .297, .0022, cut=(0, 22, 9), skip="x" if s < 0 else "X").move(s*(W/2-.00625), .632, 0).warp(give)
        # Knees, trolleys and the office chair have worn the front third of it.
        worn = smooth(-.05, .125, side.p[:, 2]+.05*rubbed(side.p))*smooth(.16, .45, side.p[:, 1])*smooth(1.12, .72, side.p[:, 1])
        side.e = side.e*(1-.62*worn*smooth(-.35, .7, rubbed(side.p+7.)))
        fx.add("filing", side.shade(dirt(21+s, .40, .24, .34, .06)).shade(.38))
        post = box(.0145, 1.160, .013, .0014, cut=(0, 14, 0), skip="Z").move(s*(W/2-.0078), .632, F-.0065)
        fx.add("filing", facing(rubs(post, 41+s, .23), .80, .40))
    for k in range(5):
        y = .061+.285*k
        fx.add("filing", shy(box(W-.030, .0178, .012, .0012).move(0, y, F-.0072).shade(.80), .10))
        if 0 < k < 5: fx.add("filing", shy(box(.0125, .0060, .0040, .0009).move(.004*(-1)**k, y-.0085, F-.0008).kept(.4).shade(.7), .2, True))
    bow = curve([(-.0670, 0, .0005), (-.0670, 0, .0130), (-.0628, 0, .0222), (-.0490, 0, .0272), (0, 0, .0296),
                 (.0490, 0, .0272), (.0628, 0, .0222), (.0670, 0, .0130), (.0670, 0, .0005)], 3)
    across = .0036+.0029*np.cos(np.clip(bow[:, 0]/.067, -1, 1)*pi/2)**.5
    pull = tube(bow, .0033, across, 12, up=(0, 1, 0), power=.90, e=.7)
    # Fingers keep the middle of a pull bright. The plating has gone at the feet.
    pull.e = .10+.75*smooth(.040, .066, abs(pull.p[:, 0]))
    dents = {0: [(-.121, -.070, .024, .0042), (.09, .02, .05, .0015)], 1: [(.137, -.102, .020, .0050)],
             2: [(-.05, -.085, .035, .0022)], 3: [(.155, .110, .017, .0030)]}
    for k in range(4):
        y, out = .061+.285*k+.1425, (.0006, .0040, .0012, .0018)[k]
        w, h = .3495, .2622
        near = lambda half: [s*t for s in (-1, 1) for t in (half-.0150, half-.0205)]
        spots = dents[k]
        front = box(w, h, .018, .0023, inner=.005, skip="Z",
                    cut=(near(w/2)+list(np.linspace(-.13, .13, 9)), near(h/2)+list(np.linspace(-.085, .085, 6)), 0))

        def press(p, spots=spots, k=k):
            q = p.copy()
            face = smooth(.002, .009, p[:, 2])
            field = smooth(.0150, .0205, w/2-abs(p[:, 0]))*smooth(.0150, .0205, h/2-abs(p[:, 1]))
            q[:, 2] += face*(.0019*field+.0007*wave(p+k)*field)
            for a, b, r, depth in spots: q[:, 2] -= face*depth*bump(p*[1, 1, 0], (a, b, 0), r)
            return q
        front = front.warp(press)
        ridge = np.exp(-((np.minimum(w/2-abs(front.p[:, 0]), h/2-abs(front.p[:, 1]))-.0205)/.002)**2)*(front.p[:, 2] > .008)
        front.e = front.e*(1-.38*ridge)
        # Hands have left a dark patch under every pull.
        front = front.shade(dirt(24+k, .17, .17)).shade(lambda p: 1-.20*bump(p*[1, 1.15, 0], (.012, -.066, 0), .058)-.10*bump(p*[1, 1, 0], (0, -.036, 0), .09))
        front = front.turn("z", (.10, -.22, .05, -.04)[k]).move((.0004, -.0007, .0003, 0)[k], y, F-.0104+out)
        fx.add("filing", shy(front, .12, True))
        z = F+.0005+out
        # Pressed card frame, open at one end, with a card nobody has read since.
        holder = [(0, 0), (.0086, 0), (.0086, .0018), (.0076, .0036), (.0050, .0047), (.0022, .0043), (.0004, .0026)]
        a, b = .0400, .0265
        fx.add("nickel", shy(mitred(holder, [(-a, -b), (a, -b), (a, b), (-a, b)], r=.0011).handled(.30), .55).turn("z", (.5, -.8, .3, 0)[k]).move(0, y+.0560, z))
        bend = .0009*(-1)**k
        fx.add("papers", sheet(lambda u, v: ((u-.5)*2*a, (v-.5)*2*b, .0008+bend*(2*u-1)**2), 4, 1, cell(f"card_{k}"), back=False).shade(.8)
               .turn("z", (1.1, -.6, .4, -1.6)[k]).move((.0008, 0, -.001, 0)[k], y+.0560, z))
        fx.add("nickel", gleam(pull).move(0, y-.0360, z-.0006))
        for s in (-1, 1):
            fx.add("nickel", plate(rounded(.0190, .0215, .0035, 3), .0021, .0006).move(s*.0670, y-.0360, z-.0006).kept(.2))
            fix(fx, "tinned", [(s*.0725, y-.0360+.0068*t) for t in (-1, 1)], z+.0014, .0019, 7*k+s+2)
    y = .061+.285*3+.1425
    fx.add("nickel", lathe([(0, 0), (.0105, 0), (.0105, .0030), (.0085, .0052), (.0072, .0052), (.0068, .0036), (0, .0036)], 22, .0005, axis="z").kept(.3).move(.1420, y+.0830, F+.0021))
    fx.add("seal", box(.0017, .0088, .0006, .0002).turn("z", 9).move(.1420, y+.0830, F+.0059))

    def sag(p):
        q = p.copy()
        q[:, 1] -= .0021*np.cos(np.clip(p[:, 0]/.197, -1, 1)*pi/2)*np.cos(np.clip(p[:, 2]/.16, -1, 1)*pi/2)+.0008*fine(p)
        for at, r, depth in (((-.150, H, .162), .020, .0040), ((.045, H, .162), .014, .0030), ((-.196, H, -.06), .028, .0026)):
            hit = depth*bump(p, at, r)
            q[:, 1] -= hit; q[:, 2] -= hit*(at[2] > .1)*.8; q[:, 0] += hit*(at[0] < -.18)
        return q
    top = box(W+.007, .0370, .3180, .0072, seg=3, cut=([-.17, -.15, -.13, -.09, 0, .03, .045, .06, .12], (), [-.10, -.06, -.02, .05, .11]), inner=.006)
    fx.add("filing", facing(rubs(top.move(0, H-.0185, .0030).warp(sag), 43, .11).shade(dirt(29, .15, .20)), 1., .38, .70))
    fx.add("filing", shy(box(W-.004, .0040, .3060, .0012).move(0, H-.0385, .0010).shade(.40)))
    for s in (-1, 1): fx.add("nickel", rivet(.0043, .0021).move(s*.1660, H-.0200, F+.0119))
    fx.add("nickel", plate(rounded(.0330, .0165, .0030, 3), .0016, .0006).move(.002, H-.0205, F+.0118).kept(.3))
    fx.add("papers", sheet(lambda u, v: ((u-.5)*.029, (v-.5)*.0135, 0*u), 1, 1, cell("badge"), back=False).move(.002, H-.0205, F+.0136))
    badge = plate(rounded(.1130, .0530, .0060, 4), .0011, .0004)
    left = lambda m: m.turn("y", -90).move(-W/2-.0006, 1.048, .026)
    fx.add("iron", left(badge))
    fx.add("papers", left(sheet(lambda u, v: ((u-.5)*.1100, (v-.5)*.0500, 0*u+.0013+.0008*np.maximum(0, u-.8)), 5, 1, cell("plate"), back=False)))
    for a, b in ((-1, -1), (1, -1), (-1, 1)): fx.add("tinned", left(rivet(.0024, .0013, 8).move(a*.0505, b*.0205, .0013)))
    return fx


def tray():
    """Wire letter basket on top of the file."""
    fx = Fixture("tray", (.711, 1.243, 4.892), -90)
    rng = np.random.default_rng(12)
    cx, cz = -.0965, .002
    a, b = .0820, .1400

    def loop(half_x, half_z, y, r, gauge, e=.45):
        o = np.array(rounded(2*half_x, 2*half_z, r, 4))
        return tube(np.stack([o[:, 0], np.full(len(o), y), o[:, 1]], 1), gauge, n=6, closed=True, e=e)

    def bent(p):
        q = p.copy()
        q[:, 0] -= .0042*bump(p, (-a-.007, .070, .05), .05); q[:, 1] -= .0036*bump(p, (0, .070, .148), .06)
        return q
    wires = [loop(a+.0060, b+.0060, .0700, .0150, .0025), loop(a+.0032, b+.0032, .0380, .0140, .0014), loop(a, b, .0045, .0130, .0016)]
    for t in np.linspace(-1, 1, 12)[1:-1]:
        x = t*a
        wires.append(tube([(x*1.06, .0700, b+.0060), (x, .0045, b), (x, .0020, b-.004), (x, .0020, -b+.004), (x, .0045, -b), (x*1.06, .0700, -b-.0060)], .0012, n=4, e=.5))
    for t in np.linspace(-1, 1, 14)[1:-1]:
        z = t*b
        wires.append(tube([(a+.0060, .0700, z*1.03), (a, .0045, z), (a-.004, .0024, z), (-a+.004, .0024, z), (-a, .0045, z), (-a-.0060, .0700, z*1.03)], .0012, n=4, e=.5))
    fx.add("tinned", join(wires).warp(bent).shade(.86).move(cx, 0, cz))
    fx.add("papers", heap(rng, .146, .236, 1., (.0032, .0075), .0045, .0085, 8).move(cx, .0050, cz+.010))
    for k in range(3):
        tab = sheet(lambda u, v: ((u-.5)*.046, .002*np.sin(3*u)+.0006, (.5-v)*.017), 3, 1, cell(f"tab_{k}"), thick=.0006)
        fx.add("papers", tab.turn("y", 90+rng.normal(0, 3)).move(cx-.0755, .014+.012*k, cz+.055-.050*k))
    return fx


def pierced(w, h, hole, cuts=(8, 6), deep=.0045):
    """Upright board face with a hand hole. Returns the face and the dark behind it."""
    cx, cy, hw, hh = hole
    us = np.array(sorted(set(np.round([*np.linspace(-w/2, w/2, cuts[0]+1), cx-hw, cx+hw], 5))))
    vs = np.array(sorted(set(np.round([*np.linspace(0, h, cuts[1]+1), cy-hh, cy+hh], 5))))
    us = us[[True, *(np.diff(us) > .004)] | np.isclose(us, cx-hw, atol=1e-4) | np.isclose(us, cx+hw, atol=1e-4)]
    vs = vs[[True, *(np.diff(vs) > .004)] | np.isclose(vs, cy-hh, atol=1e-4) | np.isclose(vs, cy+hh, atol=1e-4)]
    U, V = np.meshgrid(us, vs, indexing="ij")
    i = np.arange(U.size).reshape(U.shape)
    t = []
    for a in range(len(us)-1):
        for b in range(len(vs)-1):
            mid = ((us[a]+us[a+1])/2-cx, (vs[b]+vs[b+1])/2-cy)
            if abs(mid[0]) < hw and abs(mid[1]) < hh: continue
            q = i[a, b], i[a+1, b], i[a+1, b+1], i[a, b+1]
            t += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    rim = (abs(abs(U-cx)-hw) < 2e-4) & (abs(V-cy) < hh+2e-4) | (abs(abs(V-cy)-hh) < 2e-4) & (abs(U-cx) < hw+2e-4)
    face = Mesh(np.stack([U, V, 0*U], -1), np.tile([0, 0, 1.], (U.size, 1)), t, np.where(rim, .1, 1.).reshape(-1))
    walls = []
    for sx, sy, half, other in ((1, 0, hw, hh), (-1, 0, hw, hh), (0, 1, hh, hw), (0, -1, hh, hw)):
        ends = [(cx+sx*hw+(0 if sx else s*hw), cy+sy*hh+(0 if sy else s*hh)) for s in (-1, 1)]
        p = [(*ends[0], 0), (*ends[1], 0), (*ends[1], -deep), (*ends[0], -deep)]
        walls.append(Mesh(p, np.tile([-sx, -sy, 0.], (4, 1)), [(0, 1, 2), (0, 2, 3)], .3))
    dark = box(2*hw+.02, 2*hh+.02, .002, .0005).move(cx, cy, -.014)
    return join([face]+walls), dark


def carton(fx, w, h, d, seed, lid=.040, front=None, side=None, place=lambda m: m, tape=True, hands=True, tone=(1., 1.)):
    """Lidded record carton. Flat board, a corner knocked in, and a lid whose skirt has come unglued."""
    rng = np.random.default_rng(seed)
    wave = lumps(seed, .21)
    s, gape = rng.choice([-1, 1], 2)
    bad = np.array([s*w/2, 0, d/2])
    high = np.array([-w/2, h, d/2*rng.choice([-1, 1])])
    near = lambda half: [t*(half-k) for t in (-1, 1) for k in (.010, .020, .034)]+[0]

    def body(p):
        q = p.copy()
        belly = .0024*np.sin(np.clip(p[:, 1]/h, 0, 1)*pi)
        q[:, 0] += np.sign(p[:, 0])*belly*np.cos(np.clip(2*p[:, 2]/d, -1, 1)*pi/2)*(abs(p[:, 0]) > w*.40)
        q[:, 2] += np.sign(p[:, 2])*belly*np.cos(np.clip(2*p[:, 0]/w, -1, 1)*pi/2)*(abs(p[:, 2]) > d*.40)
        return crush(q, bad, (.034, .040, .034), (-.013*s, .005, -.013))+np.stack([wave(p), 0*belly, wave(p+3.)], 1)*.0007
    walls = box(w, h-.004, d, .0013, cut=(near(w/2), near(h/2-.002), near(d/2)), inner=.004, skip="zZY" if hands else "ZY").move(0, (h-.004)/2, 0)
    pieces = [wrap(walls, "kraft", (rng.uniform(0, 500), 0), base=0.)]
    if hands:
        # The end wall is boxed again round its hand hole.
        face, dark = pierced(w-.0026, h-.0066, (0, h*.56, .0360, .0112), (10, 8))
        pieces.append(wrap(face.move(0, .0013, d/2), "kraft", (rng.uniform(0, 500), 0), base=0.))
        fx.add("papers", place(void(dark).move(0, .0013, d/2)))
    fx.add("papers", place(facing(join(pieces).warp(body), *tone)))

    a, b, thick = w/2+.0034, d/2+.0034, .0022
    tilt = lambda m, k=rng.uniform(.5, 1.3)*rng.choice([-1, 1]), r=rng.uniform(-.5, .5): m.turn("x", k, (0, h-lid, 0)).turn("z", r, (0, h-lid, 0)).move(0, .0012, 0)
    settled = lambda x, z: .0042*np.cos(np.clip(x/a, -1, 1)*pi/2)*np.cos(np.clip(z/b, -1, 1)*pi/2)
    ends = [0, .02, .07, .15, .30, .5, .70, .85, .93, .98, 1]

    def skirt(long, deep, gape):
        def f(u, v):
            x, down = (2*u-1)*long, 1-v
            out = (.0009+.0007*wave(np.stack([4*x, 0*x+deep, 0*x], -1)))*down
            if gape: out = out+.0052*down*smooth(.62, 1., gape*(2*u-1))**2
            return x, h-lid*down, deep+out
        return sheet(f, ends, [0, .10, .5, .90, 1], thick=thick, rim=.12)
    sides = [skirt(a, b, gape), skirt(b, a, 0).turn("y", 90), skirt(a, b, 0).turn("y", 180), skirt(b, a, 0).turn("y", -90)]
    top = sheet(lambda u, v: ((2*u-1)*a, h+.0002-settled((2*u-1)*a, (1-2*v)*b), (1-2*v)*b), ends, ends, back=False, rim=.12)
    dent = np.array([rng.uniform(-.25, .25)*w, h, b])

    def cover(p):
        q = crush(p, high*[1.03, 1, 1.03], (.040, .046, .040), (-.012*np.sign(high[0]), -.016, -.012*np.sign(high[2])))
        return crush(q, dent, (.030, .016, .020), (0, -.0030, -.0050))
    fx.add("papers", place(facing(tilt(wrap(join(sides+[top]).warp(cover), "lid", (rng.uniform(0, 600), 0), base=h-lid)), *tone)))
    if tape:
        x0 = -gape*(w/2-.0310)
        torn = rng.uniform(-.004, .004, 9)

        def strap(u, v):
            over = (1-v)*.128-.052
            jag = np.interp(u, np.linspace(0, 1, 9), torn)*(v < .02)
            z = np.where(over < 0, b+over, np.where(over < lid, b+.0016, b+.0016-.0020*smooth(lid, lid+.010, over)))+.0045*smooth(.050, .078, over)**2
            y = np.where(over < 0, h+.0008-settled(x0, b+over), h+.0004-over+jag)
            return (u-.5)*.046+x0, y, z
        fx.add("papers", place(tilt(sheet(strap, 3, 14, cell("tape"), thick=.0003, part=(.1, 0, .1, 1)))))
    if front is not None:
        skew = rng.uniform(-3, 3)
        note = sheet(lambda u, v: ((u-.5)*.0520, (v-.5)*.0315, 0*u+.0012*np.maximum(0, u+v-1.55)*4), 4, 3, cell(front), thick=.0003)
        fx.add("papers", place(note.turn("z", skew).move(w*.17, h*.27, d/2+.0030).shade(tone[0])))
    if side is not None:
        note = sheet(lambda u, v: ((u-.5)*.0640, (v-.5)*.0390, 0*u+.0016*np.maximum(0, 1.45-u-v-.9)*4), 4, 3, cell(side), thick=.0003)
        fx.add("papers", place(note.turn("z", rng.uniform(-3, 3)).turn("y", -90).move(-w/2-.0032, h*.40, d*.12).shade(tone[1])))


def cartons():
    """Record cartons on the file: the timesheets, and on them a smaller one of stubs."""
    fx = Fixture("cartons", (.711, 1.243, 4.892), -90)
    carton(fx, .1950, .1560, .2850, 31, front="label_1", place=lambda m: m.turn("y", -1.6).move(.0920, 0, -.0060), tone=(1., .33))
    carton(fx, .1620, .1180, .2350, 38, .034, front="label_0", place=lambda m: m.turn("y", 6.4).move(.0860, .1548, -.0180), tape=False, tone=(.95, .30))
    rng = np.random.default_rng(40)
    fx.add("papers", heap(rng, .150, .215, .030, (.003, .008)).turn("y", -4).move(.0830, .2732, -.018))
    return fx


def clipboard():
    """Facilities order on its board, hung from a cut nail in the closet's casing."""
    fx = Fixture("clipboard", (.8035, 1.348, 6.095), -90)
    fx.add("hardboard", plate(rounded(.2320, .3240, .0110, 4), .0036, .0010).move(0, 0, .0050).shade(.30))
    rng = np.random.default_rng(52)
    for k in range(3):
        curl = (.004, .007, .021)[k]

        def leaf(u, v, k=k, curl=curl):
            down = np.clip(.86-v, 0, 1)
            wide = (2*u-1)
            z = .0092+.0008*k+curl*down**2*(.55+.45*np.abs(wide+.25)**1.5)+.0011*np.sin(5*v+1.4*u+k)*down
            return (u-.5)*.2130+.001*k, (v-.5)*.2770-.0075-curl*.16*down**2, z
        fx.add("papers", sheet(leaf, 7, 11, cell(("sheet", "page_b", "order")[k]), thick=.0003).turn("z", (.7, -.9, .15)[k]))
    # Spring clip: pressed jaw in black japan, coil under it, and the loop that takes the nail.
    jaw = run([(.0085, -.0190), (.0165, -.0175), (.0185, -.0080), (.0175, .0060), (.0135, .0150), (.0122, .0148), (.0160, .0050), (.0168, -.0080), (.0152, -.0163), (.0085, -.0178)],
              -.0520, .0520, .0006, closed=True, ticks=(-.03, 0, .03))
    taper = lambda p: np.stack([p[:, 0]*(1-.40*smooth(-.012, .016, p[:, 1])), p[:, 1], p[:, 2]], 1)
    fx.add("iron", jaw.warp(taper).move(0, .1385, 0), box(.0560, .0300, .0014, .0005).move(0, .1460, .0094))
    loop = curve([(-.0150, .0100, .0130), (-.0165, .0230, .0118), (-.0070, .0330, .0092), (0, .0352, .0082), (.0070, .0330, .0092), (.0165, .0230, .0118), (.0150, .0100, .0130)], 4)
    fx.add("tinned", tube(loop, .0013, n=6, e=.5).move(0, .1385, 0))
    for s in (-1, 1): fx.add("tinned", rivet(.0032, .0013, 8).move(s*.0190, .1440, .0101))
    nail = lathe([(0, -.014), (.0017, -.014), (.0017, .0115), (.0040, .0118), (.0040, .0130), (0, .0136)], 9, .0002, axis="z").kept(.4)
    fx.add("tinned", nail.turn("x", -9).move(.0012, .1712, .0045))
    return fx


def recorder():
    """Time recorder: pressed case on a timber board, cast card mouth, and the lead to its outlet box."""
    fx = Fixture("recorder", (.890, 1.460, 6.880), -90)
    board = [(-.2120, -.2790), (.4240, -.2790), (.4240, .2790), (-.2120, .2790)]
    fx.add("varnish", plate(board, .0470, .0070, .012, base=.0040).shade(dirt(210, .2, .22)))
    fx.add("varnish", box(.6330, .0200, .0260, .0050, seg=2).move(.1060, -.2760, .0520), box(.3790, .0240, .0930, .0040, seg=2).move(-.0020, -.2465, .0880))
    fix(fx, "oxidized", [(x, y) for x in (-.1960, .4080) for y in (-.2440, .2440)], .0470, .0064, 211)
    wave = lumps(212, .19)
    # Drawn body, the dark line round the door, then the door with its raised field.
    a, b = .1785, .2315
    body = box(2*a, 2*b, .1120, .0090, seg=3, cut=(lines(a, .016, .09, .03), lines(b, .016, .15, .06), (-.02, .02)), inner=.003, skip="Z")
    fx.add("recorder", body.warp(lambda p: eased(p, a, b, .016)+np.stack([.0009*wave(p), 0*p[:, 0], 0*p[:, 0]], 1)).move(0, 0, .1090).shade(dirt(213, .2, .24)))
    fx.add("recorder", box(.3480, .4540, .0080, .0020).move(0, 0, .1670).shade(.34))
    c, d = .1760, .2290
    door = box(2*c, 2*d, .0250, .0092, seg=4, cut=(lines(c, .017, c-.0215, c-.0265)+list(np.linspace(-.12, .12, 8)), lines(d, .017, d-.0215, d-.0265)+list(np.linspace(-.175, .175, 11)), 0), inner=.003, skip="Z")

    def drawn(p):
        q = eased(p, c, d, .017)
        face = smooth(.004, .011, p[:, 2])
        q[:, 2] += face*.0019*smooth(.0205, .0265, c-abs(p[:, 0]))*smooth(.0205, .0265, d-abs(p[:, 1]))
        for at, r, deep in (((.132, -.206), .020, .0030), ((-.142, .118), .016, .0018), ((.158, .055), .022, .0026)):
            q[:, 2] -= face*deep*bump(p*[1, 1, 0], (*at, 0), r)
        return q+np.stack([0*p[:, 0], 0*p[:, 0], .0005*wave(p)*face], 1)
    door = door.warp(drawn)
    # Forty years of cards and thumbs round the mouth and the lever.
    worn = np.maximum(bump(door.p*[.7, 1.4, 0], (0, -.150, 0), .055), .9*bump(door.p*[1, 1, 0], (.150, -.150, 0), .050))
    door.e = door.e*(1-.72*worn*smooth(-.5, .6, wave(door.p*3.)))
    fx.add("recorder", door.shade(dirt(214, .17, .20)).shade(lambda p: 1-.16*bump(p*[.7, 1, 0], (.02, -.13, 0), .10)).move(0, 0, .1810))
    front = .1953
    fix(fx, "tinned", [(x, y) for x in (-.1420, .1420) for y in (-.1960, .1960)], front-.0002, .0050, 215)
    # Barrel hinges and pressed louvres down the sides.
    for y in (-.1560, .1530):
        fx.add("tinned", knuckle(.0066, .0225, 3, 12).move(-.1840, y, .1660).shade(.8))
        fx.add("recorder", box(.0030, .0600, .0340, .0010).move(-.1795, y, .1430))
    louvres(fx, "recorder", .1785, -.0560, .1060, .0540)
    # Rolled bezel of the dial.
    bezel = [(.1012, .0090), (.1012, .0150, .0010), (.1042, .0205, .0018), (.1100, .0240, .0030), (.1160, .0222, .0030), (.1202, .0150, .0020), (.1212, .0045, .001), (.1245, .0034, .001), (.1245, 0)]
    fx.add("nickel", lathe(bezel, 48, .0010, 2, "z", .003).handled(.32).move(0, .0370, .1938))
    # Maker's plate, stamped rule, and the cast mouth the cards go into.
    def label(key, w, h, x, y, stock, seed):
        fx.add(stock, plate(rounded(w+.0300, h+.0080, .0045, 3), .0022, .0008).move(x, y, front))
        fx.add("papers", sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, 0*u), 2, 1, cell(key), back=False).move(x, y, front+.0026))
        fix(fx, stock, [(x+s*(w/2+.0072), y) for s in (-1, 1)], front+.0021, .0026, seed)
    label("badge_0", .2020, .0337, 0, .1800, "brass", 216)
    label("badge_1", .1600, .0254, -.0290, -.1830, "tinned", 217)
    fx.add("papers", sheet(lambda u, v: ((u-.5)*.1500, (v-.5)*.0247, 0*u), 2, 1, cell("badge_2"), back=False).move(.2920, .1810, .0768))
    mouth = [(0, -.0100), (0, .0060, .0010), (.0034, .0140, .0020), (.0100, .0170, .0028), (.0165, .0125, .0022), (.0190, 0)]
    fx.add("tinned", mitred(mouth, [(-.1010, -.0105), (.1010, -.0105), (.1010, .0105), (-.1010, .0105)], r=.0012, seg=2, inner=.003).move(0, -.1080, front))
    fx.add("seal", box(.2030, .0220, .0010, .0002).shade(.25).move(0, -.1080, front+.0002))
    fx.add("tinned", run([(.0030, -.0290), (.0250, -.0345, .0016), (.0268, -.0315, .0012), (.0100, -.0200, .001)], -.1060, .1060, .0010, inner=.003).move(0, -.1080, front).shade(.9))
    lock = [(0, 0), (.0180, 0), (.0180, .0036, .001), (.0140, .0056, .001), (.0138, .0130, .0016), (.0070, .0142), (0, .0142)]
    fx.add("nickel", lathe(lock, 22, .0008, 1, "z", .003).handled(.3).move(.1090, -.1830, front))
    fx.add("seal", box(.0026, .0105, .0006, .0002).turn("z", 14).move(.1090, -.1830, front+.0144))
    # Rubber lead, stiff in its old bend, down to a cast box on the cap rail.
    x, y = -.0300, -.3740
    lead = curve([(-.1210, -.2560, .1080), (-.1225, -.2760, .1080), (-.1270, -.3080, .1060), (-.1230, -.3480, .1000), (-.0960, -.3710, .0880), (-.0640, -.3730, .0700)], 6)
    fx.add("hose", tube(lead, .0046, n=9, e=.9))
    fx.add("seal", lathe([(0, -.2640), (.0090, -.2640), (.0100, -.2600), (.0100, -.2580), (0, -.2580)], 14, .0010).move(-.1210, 0, .1080))
    fx.add("iron", box(.0640, .0980, .0440, .0075, seg=3, skip="Z").move(x, y, .0220))
    fx.add("tinned", plate(rounded(.0700, .1040, .0065, 4), .0024, .0009).move(x, y, .0440).shade(dirt(218, .06, .3)))
    fix(fx, "tinned", [(x, y+t*.0425) for t in (-1, 1)], .0462, .0036, 219)
    plug = [(0, 0), (.0185, 0), (.0190, .0040, .001), (.0180, .0140, .0020), (.0120, .0190, .0030), (0, .0200)]
    fx.add("hose", lathe(plug, 20, .0010, 2, "z", .003).move(x, y, .0462).kept(.6))
    fx.add("hose", tube([(x-.0100, y+.0005, .0585), (x-.0240, y+.0010, .0650), (x-.0350, y+.0010, .0702)], .0072, n=10, e=.6, caps=True))
    fx.add("tube_steel", lathe([(0, 0), (.0140, 0), (.0140, .0090, .001), (0, .0090)], 8, .0010).move(x, y-.0580, .0210))
    # Hammered enamel, dark from the works and darker since. A red lamp beside it must
    # not turn it into a red box.
    for stock, tone in (("recorder", .56), ("varnish", .70)): fx.parts[stock] = [m.shade(tone) for m in fx.parts[stock]]
    return fx


def survey():
    """Quadrangle sheet pinned under the lantern. Its lower corner has let go of the wall."""
    fx = Fixture("survey", (.872, 1.338, 6.522), -90)
    W, H = .2860, .3720
    wave = lumps(66, .22)

    def f(u, v):
        x, y = (u-.5)*W, (v-.5)*H
        low = np.maximum(0, 1-np.hypot((1-u)*1.05, v)/.50)
        side = np.maximum(0, 1-np.hypot(u, v*.9)/.26)
        belly = np.sin(u*pi)*np.sin(np.clip(v*1.15, 0, 1)*pi)
        fold = -.0016*(np.exp(-((v-.5)/.012)**2)+np.exp(-((u-.5)/.015)**2))
        z = .0016+.0026*belly+.021*low**2+.0030*side**2+.0008*wave(np.stack([x, y, 0*x], -1))*belly+.0014*np.abs(v-.5)+fold+.0011
        return x-.006*low**2, y+.008*low**2, z
    fx.add("papers", sheet(f, 12, 15, cell("map"), thick=.0004).turn("z", -1.1))
    for x, y in ((-.130, .172), (.004, .177), (.131, .171), (-.131, -.167), (.133, .010)):
        head = lathe([(0, .0005), (.0058, .0005), (.0062, .0016), (.0046, .0034), (.0018, .0042), (0, .0044)], 10, .0002, axis="z").kept(.3)
        fx.add("tack", head.turn("x", 6).move(x, y, .0028))
    return fx


# --- Right side ---------------------------------------------------------

def binder(fx, w, h, d, stock, label, seed, place, cover=None):
    """Lever-arch file, spine towards +Z. Cloth boards, steel shoes and a finger hole."""
    rng = np.random.default_rng(seed)
    bow = rng.uniform(.0006, .0022)

    def bend(p):
        q = p.copy()
        away = 1-np.clip((p[:, 2]+d/2)/d, 0, 1)
        q[:, 0] += np.sign(p[:, 0])*(bow*np.sin(np.clip(p[:, 1]/h, 0, 1)*pi)+.004*away**2)*(abs(p[:, 0]) > w*.3)
        for z in crease: q[:, 0] -= np.sign(p[:, 0])*.0011*np.exp(-((p[:, 2]-z)/.0014)**2)*(abs(p[:, 0]) > w*.4)
        return q
    y = h/2
    crease = (d/2-.0240, d/2-.0310)
    folds = [t+.0022 for z in crease for t in (z-.0016, z, z+.0016)]
    parts = [box(w, h, .0034, .0015, cut=(0, 3, 0), skip="Z").move(0, y, d/2-.0017)]
    for s in (-1, 1): parts.append(box(.0027, h-.001, d-.004, .0011, cut=(0, 4, [-.07, -.02, .03, *folds]), skip="x" if s < 0 else "X").move(s*(w/2-.0014), y, -.0022))
    fx.add(stock, place(join(parts).warp(bend).shade(dirt(int(seed)+300, .14, .20, .035, .0))))
    block = box(w-.0140, h-.030, d-.030, .001, skip="Yz")
    fx.add("papers", place(wrap(block.turn("y", 0).move(0, y-.008, -.004), "leaves", (rng.uniform(0, 300), 0), 1500)))
    for s in (-1, 1): fx.add("tinned", place(box(.0040, .0065, .020, .0009).move(s*(w/2-.0014), .0032, d/2-.012).kept(.2)))
    lw, lh = min(.0400, w-.016), .1080
    lift = rng.uniform(0, .004)
    note = sheet(lambda u, v: ((u-.5)*lw, (v-.5)*lh, .0004+lift*np.maximum(0, (1-v)-.80)*5*u), 2, 5, cell(f"spine_{label}"), thick=.0003, rim=.3).shade(rng.uniform(.62, .74))
    fx.add("papers", place(note.turn("z", rng.uniform(-1.2, 1.2)).move(rng.uniform(-.002, .002), h*.665, d/2)))
    if cover is not None:
        slip = sheet(lambda u, v: ((u-.5)*.0800, (v-.5)*.0480, .0009+.0030*np.maximum(0, u+v-1.62)*3), 4, 3, cell(f"label_{cover}"), thick=.0003, rim=.3)
        fx.add("papers", place(slip.turn("z", rng.uniform(-2, 2)).turn("y", -90).move(-w/2, h*.70, -.010).warp(bend)))
    hole = h*.225
    ring = lathe([(.0106, -.001), (.0106, .0010), (.0116, .0018), (.0130, .0014), (.0136, 0)], 20, .0002, axis="z").kept(.35)
    fx.add("rivets", place(ring.shade(.78).move(0, hole, d/2)))
    fx.add("papers", place(void(lathe([(0, .0003), (.0112, .0003), (.0112, .0001)], 20, .00005, axis="z")).move(0, hole, d/2)))


def angle_post(h, sx, sz, slots=True, pitch=.0420, lined=True):
    """Slotted angle, both flanges, corner at the origin and legs along sx and sz."""
    leg, thick = .0350, .0021
    parts = []
    for turn_it in (False, True):
        cells = []
        if slots:
            y = .020
            while y+.024 < h:
                cells.append((y, y+.0220)); y += pitch
        us = [0., .0022, .0128, .0212, leg-.0022, leg]
        vs = sorted({0., h, *[v for c in cells for v in c]})
        # Only the row of slots needs a cut at every slot. The strips beside it are stitched on.
        plain = list(np.linspace(0, h, 13)) if cells else vs
        rows = [vs if a in (2, 3) else plain for a in range(6)]
        first = np.cumsum([0]+[len(r) for r in rows])
        U, V = np.repeat(us, [len(r) for r in rows]), np.concatenate(rows)
        holes = {round(c[0], 5) for c in cells}
        t = []
        for a in range(5):
            i, k = first[a], first[a+1]
            for _, side in sorted([(v, 0) for v in rows[a][1:]]+[(v, 1) for v in rows[a+1][1:]]):
                if a != 2 or round(vs[k-first[3]], 5) not in holes: t.append((i, k, k+1) if side else (i, k, i+1))
                i, k = i+1-side, k+side
        rim = np.where((U > .01) & (U < .03) & np.isin(np.round(V, 5), np.round([v for c in cells for v in c], 5)), .70, 1.)
        rim = np.where((U < .001) | (U > leg-.001), .12, rim)
        # Outer faces look away from the unit, inner ones into it.
        for skin, out in ((0., -1), (thick, 1))[:2 if lined else 1]:
            p = np.stack([U*sx, V, 0*U+skin*sz], -1) if not turn_it else np.stack([0*U+skin*sx, V, U*sz], -1)
            n = [0, 0, out*sz] if not turn_it else [out*sx, 0, 0]
            parts.append(Mesh(p, np.tile(np.array(n, float), (U.size, 1)), t, rim.reshape(-1)))
        for c in cells if lined else ():
            for v, ny in ((c[0], 1), (c[1], -1)):
                p = [(us[2], v, 0), (us[3], v, 0), (us[3], v, thick), (us[2], v, thick)]
                p = [(a*sx, b, k*sz) if not turn_it else (k*sx, b, a*sz) for a, b, k in p]
                parts.append(Mesh(p, np.tile([0, ny, 0.], (4, 1)), [(0, 1, 2), (0, 2, 3)], .55))
            for a, na in ((us[2], 1), (us[3], -1)):
                p = [(a, c[0], 0), (a, c[1], 0), (a, c[1], thick), (a, c[0], thick)]
                p = [(q*sx, b, k*sz) if not turn_it else (k*sx, b, q*sz) for q, b, k in p]
                n = [na*sx, 0, 0] if not turn_it else [0, 0, na*sz]
                parts.append(Mesh(p, np.tile(np.array(n, float), (4, 1)), [(0, 1, 2), (0, 2, 3)], .55))
        edge = [(leg, 0, 0), (leg, h, 0), (leg, h, thick), (leg, 0, thick)]
        edge = [(a*sx, b, k*sz) if not turn_it else (k*sx, b, a*sz) for a, b, k in edge]
        n = [sx, 0, 0] if not turn_it else [0, 0, sz]
        parts.append(Mesh(edge, np.tile(np.array(n, float), (4, 1)), [(0, 1, 2), (0, 2, 3)], 0.))
    return join(parts)


LEVELS = (.100, .400, .690, .935, 1.085, 1.415, 1.822)


def shelving():
    """Shelves that a county carpenter built in: fir boards, housed planks and a narrow face frame, rubbed pale by coats and elbows."""
    fx = Fixture("shelving", (-.722, 0, 4.834), 180)
    W, D, H = .2900, .2960, 1.856
    w, d = W/2, D/2

    def knocks(long, count, seed):
        """Where things have hit an edge, and the lines that it needs to bend along."""
        r = np.random.default_rng(seed)
        at = np.sort(r.uniform(-long/2+.015, long/2-.015, count))
        wide, deep = r.uniform(.004, .013, count), r.uniform(.0012, .0036, count)
        return at, wide, deep, sorted({round(float(x+k*q), 5) for x, q in zip(at, wide) for k in (-1.4, -.5, .5, 1.4)})

    def knocked(m, along, across, hits, soft=.64):
        """Rounds and bares one corner at a time. Between knocks the varnish has held."""
        near, t = 1-m.e, m.p[:, along]
        half = abs(m.p[:, across]).max()
        q, e = m.p.copy(), np.maximum(m.e, soft)
        for k, (x, wide, deep) in enumerate(zip(*hits[:3])):
            f = np.exp(-((t-x)/wide)**2)*smooth(.15, .75, m.p[:, across]/half*(-1)**(k*k//2))
            q -= m.n*(near*deep*f)[:, None]
            e = e*(1-.85*f)
        return Mesh(q, m.n, m.t, e, m.uv, m.tone)

    # Two boards to a side. The joint has opened a little over the years.
    for sx in (-1, 1):
        for k, (z0, z1) in enumerate(((-d+.006, .0210), (.0216, d-.0170))):
            bow = lumps(73+k+sx, .9)
            m = box(.0210, H-.004, z1-z0, .0016, seg=1, cut=(0, 9, 0), inner=.004).move(sx*(w-.0115), H/2-.002, (z0+z1)/2)
            m = m.warp(lambda p, bow=bow: p+np.stack([.0011*bow(p*[0, 1, 1]), 0*p[:, 0], 0*p[:, 0]], 1))
            fx.add("varnish", m.shade(dirt(74+k, .34, .30, .30, .0)).shade((.93, 1.05)[k]))
        # The face frame stands a thumb proud of the side.
        hits = knocks(H, 13, 81+sx)
        stile = knocked(box(.0340, H, .0190, .0024, seg=2, cut=(2, hits[3], 0), inner=.005), 1, 0, hits).move(sx*(w-.0150), H/2, d-.0080)
        fx.add("varnish", stile.shade(dirt(83+sx, .26, .26, .26, .0)).shade(1.10))
        fix(fx, "tinned", [(sx*(w-.0150)+.0015*(-1)**k, y-.0125) for k, y in enumerate(LEVELS)], d+.0014, .0028, 86, "seal", .30)
        fx.add("seal", box(.030, .012, .110, .003).move(sx*(w-.018), .006, .020))
    # The back is boarded too. Its gaps are dark.
    for k in range(3):
        x0 = -w+.022+k*(W-.044)/3
        fx.add("varnish", box((W-.044)/3-.0012, H-.050, .0100, .0012, cut=(0, 3, 0)).move(x0+(W-.044)/6, H/2+.012, -d+.0070+.0006*k).shade(dirt(88+k, .4, .3)).shade((.82, .95, .74)[k]))
    for k, y in enumerate(LEVELS):
        sag = (.001, .002, .0035, .0045, .0030, .002, .001)[k]
        f = lumps(90+k, .16)
        hits = knocks(W-.0440, 5, 95+k)
        m = knocked(box(W-.0440, .0250, D-.0300, .0026, seg=2, cut=(hits[3], 2, 0), inner=.005), 0, 1, hits).move(0, y-.0125, .0010)
        m = m.warp(lambda p, sag=sag, f=f: p+np.stack([0*p[:, 0], -sag*np.cos(np.clip(p[:, 0]/w, -1, 1)*pi/2), .0008*f(p*[1, 0, 0])*(p[:, 2] > 0)], 1))
        fx.add("plank", m.shade(dirt(97+k, .16, .30)))
    # A cap board, set down slightly askew.
    hits = knocks(W+.018, 4, 105)
    fx.add("plank", knocked(box(W+.018, .0200, D+.016, .0030, seg=2, cut=(hits[3], 2, 0), inner=.005), 0, 1, hits).turn("y", .5).move(0, H+.0100, .002).shade(dirt(106, .2, .3)))
    # A card strip somebody screwed to one edge.
    front = (D-.0300)/2+.0010
    fx.add("tinned", box(.066, .0205, .0016, .0005).move(.012, LEVELS[4]-.0155, front+.0008))
    fx.add("papers", sheet(lambda u, v: ((u-.5)*.060, (v-.5)*.0160, 0*u+.0018), 2, 1, cell("tab_1"), back=False).move(.012, LEVELS[4]-.0155, front))
    return fx


def shelved():
    """What the unit carries, bottom to top."""
    fx = Fixture("shelved", (-.722, 0, 4.834), 180)
    rng = np.random.default_rng(80)
    on = lambda k, x=0., z=0., yaw=0.: (lambda m: m.turn("y", yaw).move(x, LEVELS[k]-.001, z))
    carton(fx, .2240, .2050, .2300, 81, front="label_3", place=on(0, .004, .004, -2.0), tone=(.40, .40))
    carton(fx, .2200, .1850, .2250, 86, front="label_2", place=on(1, .000, .002, 2.2), tape=False, tone=(.32, .32))
    lockbox(fx, on(2, .0020, .0080, -2.8))
    fx.add("papers", heap(rng, .204, .236, .092, (.0105, .0215), .0095, ear=.0150, slump=.0075).turn("y", 2.2).move(-.004, LEVELS[3]-.004, .004))
    x = -.1230
    for k, (w, h, stock, label, lean) in enumerate(((.0600, .2880, "binder_black", 2, -2.2), (.0620, .2860, "binder_black", 0, -.5),
                                                    (.0520, .2830, "binder_green", 4, .0), (.0560, .2870, "binder_brown", 1, .6))):
        binder(fx, w, h, .2280, stock, label, 90+k, lambda m, x=x, w=w, lean=lean, k=k: m.turn("z", lean, (w/2 if lean < 0 else -w/2, 0, 0)).turn("y", (1.6, -.8, 1.1, -2.)[k])
               .move(x+w/2, LEVELS[4]-.0022, (.0120, .0050, .0150, .0020)[k]))
        x += w+(.0060 if k == 0 else .0012)
    for k, (w, h, stock, label) in enumerate(((.0570, .2850, "binder_brown", 5), (.0700, .2880, "binder_green", 3), (.0520, .2820, "binder_black", 6))):
        binder(fx, w, h, .2250, stock, label, 97+k, lambda m, k=k, w=w: m.turn("z", (5.5, 5.8, 6.2)[k], (-w/2, 0, 0)).move((-.064, -.0010, .0720)[k], LEVELS[5]-.001, (.004, .012, -.002)[k]))
    fx.add("papers", heap(rng, .190, .235, .026, (.002, .008), .010).turn("y", -9).move(.012, LEVELS[6], .003))
    return fx


def lockbox(fx, place):
    """Steel deed box, dropped at least twice."""
    w, h, d = .2350, .1960, .2360
    wave = lumps(110, .16)
    hits = (((-w/2, .012, d/2), .030, .010), ((w*.22, .120, d/2), .030, .0045), ((-w*.3, .060, d/2), .022, .0028),
            ((w/2, h, d/2), .024, .009), ((-w/2, .10, 0.), .045, .0055), ((-.02, h, d/2), .020, .0050))

    def beaten(p):
        q = p+np.stack([wave(p), 0*p[:, 0], wave(p+2.)], 1)*.0009
        for at, r, deep in hits:
            q = q-(np.array(at)*[1, .0, 1])/np.linalg.norm(np.array(at)*[1, 0, 1])*deep*bump(p, at, r)[:, None]
        return q
    fx.add("lockbox", place(box(w, h-.004, d, .0042, seg=2, cut=(9, 7, 7), skip="ZYy").move(0, (h-.004)/2, 0).warp(beaten).shade(dirt(112, .10, .24, .07, .0))))
    lid = box(w+.0055, .0440, d+.0055, .0042, seg=2, cut=(9, 1, 7), skip="YZ").move(0, h-.0220, 0)
    fx.add("lockbox", place(lid.warp(beaten).shade(dirt(113, .10, .20))))
    fx.add("seal", place(box(w+.0030, .0030, d+.0030, .0008).move(0, h-.0452, 0).warp(beaten)))
    # Pull plate: a pressed lip over a dark finger well.
    z = d/2+.0012
    well = [(0, 0), (.0085, 0), (.0085, .0018), (.0060, .0036), (.0024, .0040), (.0004, .0024)]
    fx.add("tinned", place(mitred(well, [(-.0230, -.0180), (.0230, -.0180), (.0230, .0180), (-.0230, .0180)], r=.0007).shade(.86).move(.0060, .1010, z-.0006)))
    fx.add("papers", place(void(box(.0470, .0370, .0008, .0002)).move(.0060, .1010, z-.0002)))
    fx.add("tinned", place(tube(curve([(-.0215, 0, .001), (-.0190, 0, .0085), (0, -.001, .0105), (.0190, 0, .0085), (.0215, 0, .001)], 4), .0030, .0044, 8, up=(0, 1, 0), power=.8, e=.4).shade(.80).move(.0060, .0930, z)))
    for x, y in ((-.103, .177), (.103, .177), (-.104, .020), (.104, .020), (-.0245, .1250), (.0365, .1250), (-.0245, .0770), (.0365, .0770)):
        fx.add("tinned", place(rivet(.0036, .0017, 8).shade(.7).move(x, y, d/2+(.0030 if y > .15 else .0008 if abs(x) > .1 else .0028))))


def extinguisher():
    """Dry powder extinguisher in its strap bracket, hose clipped down one side."""
    fx = Fixture("extinguisher", (-.890, .618, 4.347), 90)
    c = .1440
    wave = lumps(190, .30)

    def handled(p):
        q = p.copy()
        out = (p-[0, 0, c])*[1, 0, 1]
        out = out/np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6)
        for at, r, deep in (((.060, .130, c+.060), .030, .0045), ((-.030, .425, c+.080), .022, .0028), ((.083, .300, c), .026, .0030)):
            q -= out*(deep*bump(p, at, r))[:, None]
        return q+out*(.0006*wave(p))[:, None]
    # Pressed skirt, drawn body and spun dome, with the weld beads between them.
    line = [(0, .0640), (.0795, .0640, .0015), (.0806, .0850, 0), (.0785, .0880, 0), (.0842, .0915, .002), *[(.0850, y, 0) for y in np.arange(.100, .475, .030)],
            (.0850, .4760, 0), (.0865, .4795, 0), (.0865, .4830, 0), (.0846, .4870, 0), (.0805, .5060, 0), (.0715, .5260, 0), (.0570, .5425, 0), (.0400, .5530, 0), (.0275, .5570, .002), (.0268, .5700, .0012), (0, .5700)]
    paint = lambda p: 1-.18*smooth(.16, .07, p[:, 1])
    fx.add("fire", lathe(line, 54, .0012, inner=.004).move(0, 0, c).warp(handled).shade(dirt(191, .16, .24)).shade(paint))
    # Bracket: back plate on the wall, two straps and the buckle of the upper one.
    fx.add("iron", box(.0560, .4300, .0050, .0015).move(0, .3050, .0040))
    for y, r in ((.1700, .0852), (.3990, .0852)):
        fx.add("iron", box(.0420, .0230, .0560, .0014).move(0, y, .0330))
        fx.add("iron", lathe([(r-.001, y-.0110), (r+.0017, y-.0110, .0006), (r+.0017, y+.0110, .0006), (r-.001, y+.0110)], 32, .0006).move(0, 0, c).kept(.12).shade(.9))
    turned = lambda m, a: m.turn("y", a, (0, 0, c))
    fx.add("tinned", turned(box(.0340, .0270, .0045, .0010).move(0, .3990, c+.0890), 38).shade(.7), turned(box(.0230, .0120, .0050, .0012).move(.0040, .3990, c+.0925), 38).shade(.8))
    fix(fx, "tinned", [(0, .4950), (0, .1250)], .0064, .0044, 192)
    # Cast valve, pinned levers and the small dial that nobody reads.
    fx.add("oxidized", lathe([(0, .5690), (.0225, .5690), (.0225, .5820), (.0165, .5860), (.0165, .6020), (.0205, .6050), (.0205, .6180), (0, .6180)], 8, .0012, inner=.004).move(0, 0, c))
    fx.add("oxidized", lathe([(0, 0), (.0105, 0), (.0105, .0140), (.0085, .0170), (0, .0170)], 12, .0010, axis="z").move(0, .5950, c+.0140))
    fx.add("tinned", lathe([(0, .0165), (.0190, .0165), (.0198, .0180), (.0198, .0270), (.0186, .0286), (.0172, .0286), (.0168, .0268), (0, .0268)], 26, .0006, axis="z", inner=.003).kept(.2).shade(.8).move(0, .5950, c+.0140))
    disc = lathe([(0, .0270), (.0168, .0270), (.0168, .0269)], 22, .00005, axis="z").move(0, .5950, c+.0140)
    a, b, w, h = cell("gauge")
    disc.uv = np.stack([a+w*(.5+disc.p[:, 0]/.0366), b+h*(.5-(disc.p[:, 1]-.5950)/.0366)], 1)
    disc.e[:] = 1.
    fx.add("papers", disc)
    strap = lambda path, half, thick: tube(curve(path, 4), half, thick, 12, up=(0, 1, 0), power=.34, e=.4, caps=True)
    fx.add("iron", strap([(-.0230, .6120, c), (.0200, .6110, c), (.0700, .6020, c), (.1080, .5860, c), (.1230, .5700, c)], .0135, .0036))
    fx.add("iron", strap([(-.0260, .6270, c), (.0100, .6330, c), (.0650, .6380, c), (.1200, .6440, c), (.1330, .6430, c)], .0120, .0034))
    for s in (-1, 1): fx.add("iron", box(.0300, .0260, .0018, .0006).move(-.0120, .6200, c+s*.0145).kept(.2))
    fx.add("tinned", lathe([(0, -.0185), (.0030, -.0185), (.0030, .0185), (0, .0185)], 8, .0006, axis="z").kept(.3).move(-.0140, .6240, c))
    pin = tube([(.0200, .6230, c-.0190), (.0200, .6230, c+.0230)], .0014, n=6, e=.5, caps=True)
    ring = tube([(.0200+.0105*sin(t), .6130+.0105*cos(t), c+.0230+.0030*sin(2*t)) for t in np.linspace(0, 2*pi, 18, endpoint=False)], .0011, n=5, closed=True, e=.5)
    fx.add("tinned", pin, ring)
    # One length of rubber hose with crimped ends, stiff in the bend it has kept for years.
    hose = curve([(-.0200, .5950, c), (-.0560, .6060, c+.0010), (-.0960, .5860, c+.0020), (-.1180, .5300, c+.0020), (-.1240, .4450, c), (-.1210, .3500, c-.0010), (-.1150, .2620, c)], 6)
    fx.add("hose", tube(hose, .0092, n=10, e=.9))
    fx.add("oxidized", tube([(-.0140, .5930, c), (-.0340, .6000, c)], .0125, n=12, e=.5, caps=True))
    fx.add("tinned", tube([(-.0320, .5995, c+.0002), (-.0440, .6033, c+.0006)], .0113, n=12, e=.6, caps=True).shade(.7))
    fx.add("tinned", lathe([(0, .2560), (.0110, .2560), (.0110, .2790), (0, .2790)], 12, .0012).move(-.1158, 0, c).shade(.7))
    fx.add("hose", lathe([(0, .1680), (.0135, .1680), (.0140, .1760), (.0112, .2320), (.0100, .2580), (0, .2580)], 14, .0014).move(-.1150, 0, c).kept(.4))
    fx.add("iron", tube([(-.0820, .2150, c-.0170), (-.1130, .2150, c-.0160), (-.1300, .2150, c-.0030), (-.1290, .2150, c+.0120), (-.1160, .2150, c+.0170)], .0010, .0075, 6, up=(0, 1, 0), power=.4, e=.4))
    # The instructions wrap a third of the way round.
    def wrapped(u, v):
        a = (u-.5)*1.702
        r = .0860+.0040*np.maximum(0, u+1-v-1.62)**2*6
        return r*np.sin(a), .2840+(v-.5)*.182, c+r*np.cos(a)
    fx.add("papers", sheet(wrapped, 16, 5, cell("powder"), back=False, rim=.4))
    # Inspection tag on a loop of wire.
    fx.add("tinned", tube(curve([(.0200, .6020, c+.0240), (.0290, .5900, c+.0330), (.0330, .5740, c+.0400), (.0250, .5880, c+.0370), (.0200, .6020, c+.0240)], 4), .0006, n=4, e=.6))
    tag = sheet(lambda u, v: ((u-.5)*.0390, (v-1)*.0780, .0030*np.sin(2.6*v)+.0050*(1-v)**2*(u-.2)), 4, 6, cell("check"), thick=.0004)
    fx.add("papers", tag.turn("x", 13).turn("y", 17).turn("z", -5).move(.0310, .5790, c+.0400))
    return fx


def vent():
    """Return-air grille let into the boards."""
    fx = Fixture("vent", (-.872, .272, 7.265), 90)
    a, b = .0990, .1320
    face = [(0, 0), (.0190, 0), (.0190, .0030), (.0150, .0052), (.0050, .0058), (.0008, .0044)]
    dent = lambda p: p-np.stack([0*p[:, 0], 0*p[:, 0], .003*bump(p, (.105, -.11, .005), .03)], 1)
    fx.add("register", mitred(face, [(-a, -b), (a, -b), (a, b), (-a, b)], r=.0009).warp(dent))
    fx.add("papers", void(box(2*a+.004, 2*b+.004, .0010, .0002)).move(0, 0, .0004))
    rng = np.random.default_rng(120)
    lint = lumps(121, .035)
    for k in range(13):
        y = -b+.0100+k*(2*b-.0200)/12
        tilt = 38+rng.normal(0, 2.2)+(14 if k == 4 else 0)
        blade = box(2*a-.002, .0195, .0011, .0004, cut=(3, 0, 0), inner=.02, skip="xX").turn("x", -tilt)
        # Lint fills the back of every blade. The lip stays clean where feet brush past.
        blade = blade.shade(lambda p: (.16+.84*smooth(-.0045, .0030, p[:, 2]))*(.88+.22*lint(p+k)))
        bent = rng.normal(0, .0009)-(.0050 if k == 4 else 0)
        fx.add("register", blade.warp(lambda p, bent=bent: p+np.stack([0*p[:, 0], bent*np.cos(np.clip(p[:, 0]/a, -1, 1)*pi/2), 0*p[:, 0]], 1)).move(0, y, .0085-.0040))
    fx.add("register", box(.0050, 2*b, .0030, .0008).move(0, 0, .0022))
    fix(fx, "tinned", [(s*(a+.0095), t*(b+.0095)) for s in (-1, 1) for t in (-1, 1)], .0050, .0036, 121)
    return fx


# --- South door ---------------------------------------------------------
JAMB, HEAD = .5090, 2.1490


def doorway():
    """Casing, stops, threshold and rivets. X follows the leaf as seen from inside."""
    fx = Fixture("doorway", (0, 0, 8), 180)
    # A broad flat board between the stop, which steps down to the leaf, and a
    # back band. Few members, and every arris rubbed round by sixty years of coats.
    casing = [(0, .0200), (0, .0530, .0030), (.0150, .0530, .0012), (.0150, .0655, .0046), (.0905, .0655, .0010), (.0905, .0735, .0044), (.1075, .0735, .0046), (.1075, 0)]
    line = [(JAMB, 0), (JAMB, HEAD), (-JAMB, HEAD), (-JAMB, 0)]
    # The hand that works the bolt has darkened the paint round it.
    grease = lambda p: 1-.22*bump(p*[1, .62, 0], (-.545, .62*1.08, 0), .17)
    fx.add("casing", mitred(casing, line, False, .0022, 4, .0070, joint=.0003, cuts=12).shade(dirt(134, .42, .20, .42, .02)).shade(grease))
    for s in (-1, 1): fx.add("casing", box(.0960, 2.2400, .0900, .002, cut=(0, 10, 0)).move(s*(JAMB+.0495), 1.1200, -.0040).shade(dirt(135, .42, .20, .42, .02)))
    fx.add("casing", box(1.2100, .0960, .0900, .002).move(0, HEAD+.0495, -.0040))
    for s in (-1, 1): fx.add("seal", box(.0170, 2.1450, .0200, .003).move(s*.5040, 1.0725, -.0650))
    fx.add("seal", box(1.0100, .0170, .0200, .003).move(0, 2.1420, -.0650))
    # Glazing bead round the wired pane, bedded in putty and painted over with it.
    bead = [(0, -.0220), (0, .0440, .0008), (.0028, .0500), (.0070, .0560), (.0118, .0584), (.0172, .0578), (.0205, .0545, .0012), (.0205, .0520), (.0345, .0508, .0010), (.0372, .0405, .0010)]
    fx.add("casing", mitred(bead, [(-.3800, 1.2230), (.3800, 1.2230), (.3800, 1.9850), (-.3800, 1.9850)], r=.0007, joint=.0002, cuts=7).shade(.86).shade(dirt(136, .16, .20)))
    fix(fx, "casing", [(s*x, 1.604+t*y) for s in (-1, 1) for x, y in ((.4075, .1900), (.2100, .4085)) for t in (-1, 1)], .0512, .0040, 133, "casing")
    # A low ribbed bar over the sill, worn almost flat where people step. The
    # light that gets under the door has to reach the tiles over it.
    ribs = [(.0120, 0), (.0120, .0046, .0006)]
    for k in range(6):
        z = .0255+.0158*k
        ribs += [(z-.0022, .0056, .0004), (z, .0044, .0004), (z+.0022, .0056, .0004)]
    ribs += [(.1180, .0054, .0014), (.1440, .0012, .0006), (.1440, 0)]
    wave = lumps(130, .21)

    def trod(p):
        q = p.copy()
        mid = np.exp(-((p[:, 0]-.06)/.21)**2)
        q[:, 1] -= smooth(.0014, .0046, p[:, 1])*(.0008*mid+.0003*(1+wave(p))+.0010*bump(p, (-.21, .005, .118), .022)+.0009*bump(p, (.33, .005, .10), .018))
        return q
    fx.add("sill", run(ribs, -JAMB+.0004, JAMB-.0004, .0004, ticks=[*np.linspace(-.44, .44, 9), -.225, -.21, -.195, .318, .33, .342], caps="", inner=.02).warp(trod))
    for x in (-.42, -.14, .15, .43):
        head, cut = screw(.0046, 40*x*9)
        for stock, m in (("tinned", head), ("seal", cut)): fx.add(stock, m.turn("x", -90).move(x, .0046, .0712))
    # Domed rivets round the kick plate. Three have been replaced by screws.
    rng = np.random.default_rng(131)
    spots = [(x+rng.normal(0, .0028), .2345+rng.normal(0, .0012)) for x in np.linspace(-.448, .448, 9)]
    spots += [(x+rng.normal(0, .0028), .0600) for x in (-.448, -.2260, .0010, .2270, .448)]
    spots += [(s*.4480, .1470) for s in (-1, 1)]
    for k, (x, y) in enumerate(spots):
        if k in (3, 7, 12): fix(fx, "rivets", [(x, y)], .0552, .0062, 140+k)
        else: fx.add("rivets", rivet(.0072*rng.uniform(.94, 1.05), .0031, 12).move(x, y, .0552))
    # Three butts on the right. Only the knuckles stand clear of the paint.
    for k, y in enumerate((.3610, 1.0650, 1.9270)):
        fx.add("satin", gleam(knuckle(.0077, .0242), (-.35, 0, .94), .40, .3, .98).move(.5072, y, .0590))
        for s in (-1, 1):
            tip = lathe([(0, 0), (.0066, 0), (.0072, .0020), (.0050, .0056), (.0022, .0074), (0, .0078)], 12, .0005)
            fx.add("satin", (tip if s > 0 else tip.turn("x", 180)).move(.5072, y+s*.0606, .0590).kept(.3).shade(.7))
        for x, stock in ((.4975, "casing"), (.5160, "casing")):
            fx.add(stock, box(.0110, .1130, .0030, .0010).move(x, y, .0425 if x < .5 else .0505).kept(.3))
    return fx


def bolt():
    """Brass barrel bolt on a painted packing block, and the knob under it.
    The sleeves are bored in threshold.gd. The rod and the turn move, see below."""
    fx = Fixture("bolt", (0, 0, 8), 180)
    block = plate([(-.4960, 1.1080), (-.2060, 1.1080), (-.2060, 1.2150), (-.3450, 1.2150), (-.3560, 1.2330), (-.4160, 1.2330), (-.4270, 1.2150), (-.4960, 1.2150)], .0880, .0040, base=.0400)
    fx.add("casing", block)
    ear = [(-.386+.0310*cos(a), 1.2060+.0310*sin(a)) for a in np.linspace(.35, pi-.35, 11)]
    outline = [(-.4920, 1.1290), (-.4890, 1.1260), (-.4500, 1.1260), (-.4470, 1.1120), (-.4440, 1.1095), (-.4050, 1.1095), (-.4020, 1.1120), (-.3990, 1.1260),
               (-.2160, 1.1260), (-.2130, 1.1290), (-.2130, 1.2080), (-.2160, 1.2110), *ear, (-.4890, 1.2110), (-.4920, 1.2080)]
    # The lacquer went long ago. What slides is still yellow, and the plates behind it are brown.
    old = lambda m, tone=.95: m.handled(.34).shade(dirt(154, .060, .40)).shade(tone)
    fx.add("satin", old(plate(outline, .0040, .0011).move(0, 0, .0882)))
    # Pressed saddles over the sleeves.
    for x, half in ((-.468, .0150), (-.4245, .0190), (-.275, .0135), (-.229, .0135)):
        r = .0238
        arc = [(.1105+r*sin(a), 1.168+r*cos(a)) for a in np.linspace(0, pi, 9)]
        path = [(.0922, 1.2050), (.0950, 1.2050), (.0950, 1.168+r+.0015), *[(max(.0950, z), y) for z, y in arc], (.0950, 1.168-r-.0015), (.0950, 1.1310), (.0922, 1.1310)]
        saddle = run(path[::-1], x-half, x+half, .0008, 1, ticks=(x,), inner=.004)
        if half < .018: fx.add("satin", old(saddle, 1.))
        fix(fx, "satin", [(x, y) for y in (1.1990, 1.1370)], .0950, .0036, int(-x*1000))
    fix(fx, "satin", [(-.4850, 1.2020), (-.4850, 1.1340), (-.3200, 1.1340), (-.3200, 1.2020), (-.4400, 1.1160), (-.4090, 1.1160)], .0922, .0036, 150)
    # Keeper on the casing, cut into its raised band.
    fx.add("casing", box(.0560, .1040, .0300, .0030).move(-.5610, 1.1690, .0750))
    fx.add("satin", old(plate(rounded(.0480, .0960, .0030, 2, -.5600, 1.1690), .0036, .0010).move(0, 0, .0900)))
    fx.add("satin", old(run([(.0936, 1.1960), (.0960, 1.1960), (.0960, 1.1930), *[(.1105+.0238*sin(a), 1.168+.0238*cos(a)) for a in np.linspace(.12, pi-.12, 9)], (.0960, 1.1430), (.0960, 1.1400), (.0936, 1.1400)][::-1],
                              -.5500, -.5230, .0008, ticks=(-.536,), inner=.004), 1.))
    fix(fx, "satin", [(-.5740, 1.2050), (-.5450, 1.2060), (-.5740, 1.1330), (-.5450, 1.1320)], .0936, .0036, 151)
    fx.add("satin", old(lathe([(0, .0915), (.0245, .0915), (.0245, .0950), (.0225, .0972), (.0130, .0978), (.0110, .1010), (0, .1010)], 28, .0008, 1, "z", .004).move(-.386, 1.206), 1.))
    # Round knob on a stepped rose, satin from hands.
    x, y = -.3810, .9940
    rose = [(0, .0405), (.0385, .0405), (.0385, .0435), (.0355, .0462), (.0300, .0470), (.0275, .0498), (.0190, .0510), (.0150, .0560), (0, .0560)]
    fx.add("satin", gleam(lathe(rose, 32, .0009, 1, "z", .004).handled(.45), (0, .5, .9), .34, .2, .98, 1.5).move(x, y))
    knob = [(0, .0540), (.0125, .0540), (.0122, .0640), (.0160, .0700, .0020), (.0240, .0755, .0030), (.0285, .0835, .0040), (.0295, .0910, .0040), (.0275, .0985, .0040), (.0222, .1030, .0040), (.0110, .1052, .0060), (0, .1056)]
    fx.add("satin", gleam(lathe(knob, 32, .0011, 1, "z", .004).handled(.2), (.1, .42, .9), .15, .40, 1., 2.).move(x, y))
    fix(fx, "tinned", [(x+.0322*cos(a), y+.0322*sin(a)) for a in (.6, .6+pi)], .0462, .0026, 152)
    fx.add("satin", plate(rounded(.0100, .0700, .0020, 2, -.5010, .9940), .0014, .0005).move(0, 0, .0412).shade(.34))
    tag = sheet(lambda u, v: ((u-.5)*.1180, (v-.5)*.0295, .0006+.0026*np.maximum(0, u-.72)**2*12*(1-v)), 6, 2, cell("tag"), thick=.0003)
    fx.add("papers", tag.turn("z", -1.9).move(-.2230, 1.0330, .0414))
    return fx


def contact():
    """Case of the entry contact and the conduit it hangs from. The face, the lamp
    and the plate that moves stay in entry_contact.gd. The wall is 29 mm in."""
    fx = Fixture("contact", (-.753, 1.373, 8.029), 180)
    a, b = .1185, .1945
    wave = lumps(220, .16)
    fx.add("iron", plate(rounded(.2580, .4160, .0120, 4), .0370, .0016, .004, base=.0280).shade(dirt(221, .12, .25)))
    case = box(2*a, 2*b, .0800, .0050, seg=2, cut=(lines(a, .013, .05), lines(b, .013, .11, .04), (0,)), inner=.003, skip="Z")
    fx.add("enamel", case.warp(lambda p: eased(p, a, b, .013)+np.stack([.0006*wave(p), 0*p[:, 0], 0*p[:, 0]], 1)).move(0, 0, .0750).shade(dirt(222, .13, .24)))
    # A rolled bead holds the printed face in.
    bead = [(0, 0), (0, .0050, .0012), (.0030, .0072, .0016), (.0062, .0060, .0018), (.0078, 0)]
    fx.add("enamel", mitred(bead, [(-.1088, -.1808), (.1088, -.1808), (.1088, .1808), (-.1088, .1808)], r=.0010, seg=2, inner=.003, cuts=5).move(0, 0, .1135).shade(dirt(223, .10, .30)))
    fix(fx, "nickel", [(x, y) for x in (-.0960, .0960) for y in (-.1660, .1660)], .1184, .0052, 224)
    louvres(fx, "enamel", a, .0230, .0780, .0360, 5, .0150)
    # Bars over the speaker cloth, the bezel of the lamp, and the rim the plate works in.
    for i in range(5):
        y = .0565+.0110*i
        fx.add("tinned", tube([(-.0245, y, .1180), (-.0225, y, .1222), (.0290, y, .1232), (.0805, y, .1222), (.0825, y, .1180)], .0018, n=6, e=.5).shade(.75))
    lamp = [(0, .0020), (.0150, .0020), (.0158, .0095, .001), (.0185, .0110, .0015), (.0225, .0092, .002), (.0244, .0030, .001), (.0244, 0)]
    fx.add("nickel", lathe(lamp, 28, .0008, 1, "z", .003).handled(.36).shade(.85).move(-.0630, .1020, .1180))
    rim = [(.0738, 0), (.0738, .0120, .001), (.0765, .0158, .0016), (.0805, .0150, .0020), (.0832, .0090, .002), (.0846, .0010, .0008), (.0846, 0)]
    fx.add("nickel", lathe(rim, 48, .0010, 1, "z", .003).handled(.36).shade(.85).move(0, -.0750, .1180))
    fx.add("seal", lathe([(0, .0004), (.0742, .0004), (.0742, 0)], 32, .0001, axis="z").shade(.3).move(0, -.0750, .1180))
    # Thin conduit climbs the wall clear of the hinges and turns into the pull box under the ceiling.
    path = curve([(.0340, .2100, .0660), (.0344, .4500, .0664), (.0332, .8000, .0660), (.0344, 1.0600, .0664), (.0370, 1.1400, .0690), (.0520, 1.1780, .0790), (.0820, 1.1880, .0960)], 4)
    fx.add("tube_steel", tube(path, .0082, n=9, e=.46))
    hub = [(0, .1900), (.0170, .1900), (.0170, .2060, .0015), (.0140, .2090), (.0140, .2250, .0015), (.0100, .2290, .001), (0, .2290)]
    fx.add("tube_steel", lathe(hub, 12, .0010).move(.0340, 0, .0660))
    for y in (.4110, .8080, 1.0830):
        r = .0096
        omega = [(.0290, .0270), (.0306, .0270), (.0306, r+.0012), (.0560, r), *[(.0660+r*sin(t), r*cos(t)) for t in np.linspace(.3, pi-.3, 6)], (.0560, -r), (.0306, -r-.0012), (.0306, -.0140), (.0290, -.0140)]
        fx.add("tube_steel", run(omega[::-1], -.0080, .0080, .0006, inner=.004).turn("z", 90).move(.0340, y, 0).kept(.2))
        fix(fx, "tinned", [(.0340-.0195, y)], .0306, .0034, int(y*100))
    # Its bead is as grey as the wall, or it would be an outline from across the hall.
    for stock, tone in (("enamel", .44), ("iron", .8)): fx.parts[stock] = [m.shade(tone) for m in fx.parts[stock]]
    return fx


def rod():
    """Sliding member of the bolt, bright where the sleeves run and turned to a grip at the end."""
    fx = Fixture("rod", (0, 0, 8), 180)
    line = [(0, -.5630), (.0112, -.5630, .0006), (.0140, -.5598, .0010), *[(.0140, y, 0) for y in (-.5200, -.4400, -.3600, -.2900)], (.0140, -.2125, .0010), (.0128, -.2110, .0004), (.0128, -.2085, .0004),
            (.0164, -.2072, .0008), (.0164, -.2036, .0008), (.0112, -.2020, .0010), (.0104, -.1975, .0010), (.0128, -.1932, .0014), (.0158, -.1880, .0020), (.0158, -.1826, .0022), (.0122, -.1782, .0016), (.0060, -.1768, .0010), (0, -.1766)]
    rub = lumps(153, .06)
    bar = lathe(line, 28, .0008, 1, axis="x", inner=.004)
    bar.e = np.minimum(bar.e, .12+.22*np.clip(rub(bar.p*[1, 3, 3]), 0, 1)+.45*smooth(.0140, .0112, np.hypot(bar.p[:, 1], bar.p[:, 2]))*(bar.p[:, 0] > -.215))
    fx.add("oxidized", bar.move(0, 1.168, .1160))
    return fx


def turn():
    """Thumb turn of the bolt. Its origin is the pivot, 133 mm off the wall."""
    fx = Fixture("turn", (.386, 1.206, 7.867), 180)
    grip = [(-.0275, -.0050), (-.0240, -.0085), (-.0140, -.0078), (0, -.0060), (.0140, -.0078), (.0240, -.0085), (.0275, -.0050),
            (.0275, .0050), (.0240, .0085), (.0140, .0078), (0, .0060), (-.0140, .0078), (-.0240, .0085), (-.0275, .0050)]
    fx.add("oxidized", plate(grip, .0170, .0022, .003).kept(.3).move(0, 0, -.0290))
    fx.add("oxidized", lathe([(0, -.0330), (.0092, -.0330), (.0088, -.0285), (0, -.0280)], 18, .0006, axis="z").kept(.3))
    return fx


# --- Walls and ceiling --------------------------------------------------

def joinery(name, at, yaw, spans, seed, rail=True, ends=False):
    """Skirting with its quarter round, and the cap rail over the boards."""
    fx = Fixture(name, at, yaw)
    rng = np.random.default_rng(seed)
    # A round member carries the light of the window as one line, a sharp one only in dots.
    bead = lambda x, y, r, a, b, n: [(x+r*cos(k), y+r*sin(k), 0) for k in np.linspace(a, b, n)]
    board = [(0, 0), (.0310, 0), (.0310, .1085, .0030), (.0262, .1105, .0008), *bead(.0196, .1245, .0108, -.95, 1.5, 9), (0, .1355)]
    shoe = [(.0325, 0), (.0470, 0), *bead(.0325, .0002, .0150, .06, 1.5, 7)]
    cap = [(0, .9360), (.0245, .9360, .0024), (.0245, .9820, .0024), (.0215, .9835, .0008), *bead(.0290, .9956, .0088, -1.45, 1.52, 9), (0, 1.0044)]
    for x0, x1 in spans:
        long = x1-x0
        for stock, outline, r, hits in (("skirting", board, .0015, 1.6), ("skirting", shoe, .0015, 0), ("varnish", cap, .0012, 1.4)):
            if stock == "varnish" and not rail: continue
            f = lumps(int(rng.integers(1, 9999)), .55)
            knocks = [(rng.uniform(x0+.03, x1-.03), rng.uniform(.004, .011), rng.uniform(.0010, .0026)) for _ in range(round(hits*long))]
            ticks = [*np.arange(x0, x1, .25)[1:], *[x+s*w for x, w, _ in knocks for s in (-1.5, 0, 1.5)]]
            lip = max(p[1] for p in outline)-(.006 if stock == "skirting" else .018)

            def used(p, f=f, knocks=knocks, lip=lip):
                q = p.copy()
                out = smooth(.010, .024, p[:, 2])
                q[:, 2] += out*.0011*f(p*[1, .2, .2])
                for x, w, deep in knocks:
                    near = np.exp(-((p[:, 0]-x)/w)**2)*np.exp(-((p[:, 1]-lip)/.011)**2)*smooth(.014, .021, p[:, 2])
                    q[:, 2] -= deep*near; q[:, 1] -= .5*deep*near
                return q
            m = run(outline, x0, x1, r, 1, ticks=ticks, inner=.006, caps="" if stock == "skirting" and not ends else "both").warp(used)
            for x, w, deep in knocks: m.e = m.e*(1-.7*np.exp(-((m.p[:, 0]-x)/(1.3*w))**2)*np.exp(-((m.p[:, 1]-lip)/.012)**2))
            if ends:  # Sawn off square and stained, end grain drinks more than the face.
                sawn = np.abs(m.n[:, 0]) > .9
                m.e = np.where(sawn, .88, m.e)
                m.tone = m.tone*np.where(sawn, .55, 1.)[:, None]
            fx.add(stock, m.shade(dirt(int(rng.integers(1, 9999)), .30, .26)))
    return fx


def chase():
    """Boxed riser on the west wall between the coats and the grille."""
    fx = Fixture("chase", (-.890, 0, 6.935), 90)
    wave = lumps(170, .8)
    wander = lambda p: p+np.stack([.0012*wave(p*[0, 1, 0]), 0*p[:, 0], .0010*wave(p*[0, 1, 0]+4.)], 1)*(p[:, 2:3] > .01)
    fx.add("casing", box(.0960, 2.7720, .0520, .0062, seg=4, cut=(0, 14, 0), skip="Z").move(0, 1.3860, .0260).warp(wander).shade(dirt(172, .36, .22, .46, .10)).shade(.92))
    fx.add("casing", box(.1080, .1600, .0600, .0055, seg=3, cut=(0, 4, 0)).move(0, .0800, .0300).shade(dirt(173, .1, .24, .16, .0)).shade(.84))
    fix(fx, "casing", [(.004*(-1)**k, .34+.46*k) for k in range(6)], .0520, .0050, 171, "casing", .92)
    return fx


def conduit(name, at, yaw, side, seed):
    """Two runs of thin-wall tube, strapped to the wall and tired between the straps."""
    fx = Fixture(name, at, yaw)
    straps = [-1.780, -.970, -.160, .650, 1.420] if side > 0 else [-1.420, -.650, .160, .970, 1.780]
    box_x = 1.874*side
    for i in range(2):
        y0 = 2.5300+.0610*i
        xs = np.linspace(-1.98, 1.98, 25)

        def hang(x):
            k = np.searchsorted(straps, x)
            if k in (0, len(straps)): return 0.
            a, b = straps[k-1], straps[k]
            t = (x-a)/(b-a)
            return -(.0062 if (k+i) % 2 else .0034)*(4*t*(1-t))**1.3
        path = [(x, y0+hang(x), .0290+.0010*sin(9*x+i)) for x in xs]
        fx.add("tube_steel", tube(path, .0118, n=9, e=.46))
        for x in straps:
            omega = [(.0130, y0+.0345), (.0148, y0+.0345), (.0148, y0+.0150), *[(.0290+.0135*sin(a), y0+.0135*cos(a)) for a in np.linspace(.25, pi-.25, 6)], (.0148, y0-.0150), (.0148, y0-.0200), (.0130, y0-.0200)]
            fx.add("tube_steel", run(omega[::-1], x-.0085, x+.0085, .0006, inner=.004).kept(.2))
            fix(fx, "tinned", [(x, y0+.0260)], .0148, .0036, int(seed+x*10))
        for x in (.29*(1 if i else -1),):
            fx.add("tube_steel", lathe([(.0118, -.0290), (.0142, -.0280), (.0142, .0280), (.0118, .0290)], 14, .0008, axis="x").move(x, y0+hang(x), .0290))
            for s in (-1, 1): fx.add("tinned", screw(.0030, 60)[0].move(x+s*.0150, y0+hang(x), .0290+.0140))
    fx.add("iron", box(.1660, .1620, .0560, .0030, seg=2).move(box_x, 2.5605, .0410))
    cover = box(.1740, .1700, .0030, .0010, cut=(4, 4, 0)).warp(lambda p, f=lumps(seed, .2): p+np.stack([0*p[:, 0], 0*p[:, 0], .0012*f(p)], 1))
    fx.add("iron", cover.move(box_x, 2.5605, .0705))
    fix(fx, "tinned", [(box_x+s*.0740, 2.5605+t*.0720) for s in (-1, 1) for t in (-1, 1)], .0718, .0040, seed)
    for i in range(2):
        nut = lathe([(.0118, 0), (.0185, 0), (.0185, .0060), (.0118, .0060)], 8, .0008, axis="x")
        fx.add("tube_steel", nut.move(box_x-side*.0830-(.006 if side > 0 else 0), 2.5300+.0610*i, .0290))
    return fx


def lantern():
    """Jelly-jar bulkhead beside the recorder: cast box, wire guard, and a jar that has seen every storm."""
    fx = Fixture("lantern", (.890, 1.700, 6.600), -90)
    oval = lambda a, b, n=32: [(a*np.sign(cos(t))*abs(cos(t))**.7, b*np.sign(sin(t))*abs(sin(t))**.7) for t in np.linspace(0, 2*pi, n, endpoint=False)]
    z = .0980
    worn = lumps(260, .05)
    old = lambda p: 1-.30*smooth(-.2, .9, worn(p))
    # Two castings: the flange the wall sees and the box the wires come out of.
    fx.add("cast", plate(oval(.0450, .1080), .0150, .0035, .005, base=.0020).shade(old))
    fx.add("cast", plate(oval(.0375, .0985), .0360, .0065, .006, base=.0140).shade(old))
    fix(fx, "tinned", [(0, s*.0870) for s in (-1, 1)], .0358, .0046, 261)
    # A short neck carries the cap. Its rim turns down over the gasket and the jar.
    neck = curve([(0, .0700, .0300), (0, .0740, .0480), (0, .0800, .0660), (0, .0830, .0860)], 3)
    fx.add("cast", tube(neck, [.0215]*9+[.0225]*(len(neck)-9), .0125, 14, up=(0, 1, 0), power=.8, e=.8).shade(old))
    cap = [(0, .1120), (.0070, .1120), (.0088, .1090), (.0200, .1062), (.0315, .1000), (.0400, .0905), (.0440, .0800), (.0448, .0735), (.0512, .0722, .0014), (.0512, .0640, .0014), (.0462, .0622), (.0430, .0622), (.0412, .0760), (0, .0800)]
    fx.add("cast", lathe(cap, 32, .0014, 1).move(0, 0, z).shade(old))
    fx.add("seal", lathe([(.0385, .0700), (.0436, .0700), (.0436, .0585), (.0405, .0578)], 28, .0010).move(0, 0, z))
    for k in range(3):
        a = k*2*pi/3-1.95
        turned = lambda m: m.turn("y", a*180/pi).move(0, 0, z)
        fx.add("tinned", turned(lathe([(0, .0480), (.0030, .0480), (.0030, .0590), (.0052, .0594), (.0056, .0628), (.0040, .0640), (0, .0642)], 10, .0006, axis="z").kept(.35).move(0, .0680, 0)))
        fx.add("tinned", turned(box(.0026, .0132, .0062, .0010).kept(.3).turn("z", (12, 70, -35)[k]).move(0, .0680, .0655)))
    jar = [(.0388, .0720), (.0388, .0640), (.0402, .0560), (.0414, .0400), (.0420, .0140), (.0419, -.0120), (.0408, -.0340), (.0380, -.0520), (.0328, -.0668), (.0245, -.0768), (.0130, -.0820), (0, -.0834)]
    fx.add("bulkhead", lathe(jar, 40, .002, 1).move(0, 0, z))

    # Guard of eight wires, dished under the jar and welded where they cross.
    def hoop(y, r, gauge):
        o = [(r*sin(t), y, z+r*cos(t)) for t in np.linspace(0, 2*pi, 32, endpoint=False)]
        return tube(o, gauge, n=6, closed=True, e=.45)
    fx.add("cast", hoop(.0590, .0492, .0030), hoop(-.0070, .0508, .0025), hoop(-.0735, .0365, .0024), hoop(-.0935, .0098, .0023))
    for k in range(8):
        a = k*pi/4+.645
        ribs = curve([(.0486, .0640), (.0496, .0420), (.0502, .0100), (.0500, -.0200), (.0482, -.0450), (.0432, -.0650), (.0330, -.0800), (.0200, -.0895), (.0095, -.0930)], 2)
        ribs = ribs+[(.0012*sin(5*k+i*.4), 0) for i in range(len(ribs))]
        fx.add("cast", tube([(r*sin(a), y, z+r*cos(a)) for r, y in ribs], .0024, n=6, e=.45))
    # The bail that lets the guard swing down has sprung off its stud.
    a = -2.05
    bail = curve([(.0530, .0660), (.0575, .0480), (.0560, .0180), (.0585, -.0100), (.0560, -.0400), (.0470, -.0680), (.0300, -.0900), (.0100, -.0985), (-.0040, -.0960)], 3)
    fx.add("tinned", tube([(r*sin(a+.10*sin(30*y)), y, z+r*cos(a+.10*sin(30*y))) for r, y in bail], .0011, n=5, e=.6))
    # Conduit up to a tee in the lower run under the ceiling, not quite plumb.
    fx.add("cast", lathe([(.0090, .0960), (.0168, .0980), (.0168, .1130), (.0140, .1170), (.0140, .1240, .001), (.0092, .1255)], 16, .0012).move(0, 0, .0255).shade(old))
    up = curve([(0, .1000, .0255), (0, .1500, .0250), (.0014, .2400, .0245), (.0036, .5000, .0258), (.0010, .8000, .0290)], 4)
    fx.add("tube_steel", tube(up, .0100, n=10, e=.8))
    for y in (.2900, .6100):
        omega = [(.0130, .0300), (.0146, .0300), (.0146, .0130), *[(.0250+.0116*sin(a), .0116*cos(a)) for a in np.linspace(.25, pi-.25, 6)], (.0146, -.0130), (.0146, -.0170), (.0130, -.0170)]
        fx.add("tube_steel", run(omega[::-1], -.0080, .0080, .0006, inner=.004).turn("z", 90).move(.0022, y, 0).kept(.2))
        fix(fx, "tinned", [(-.0205, y)], .0146, .0034, int(y*100))
    fx.add("cast", box(.1000, .0400, .0400, .0065, seg=2).move(0, .8300, .0290))
    fx.add("cast", lathe([(0, .7900), (.0155, .7900), (.0165, .7930), (.0165, .8120), (0, .8120)], 14, .0014).move(.0008, 0, .0290))
    for s in (-1, 1): fx.add("cast", lathe([(0, .0440), (.0165, .0440), (.0165, .0600), (.0140, .0630), (0, .0630)], 14, .0014, axis="x").turn("y", 0 if s > 0 else 180).move(0, .8300, .0290))
    fx.add("tinned", plate(rounded(.0860, .0330, .0070, 4), .0020, .0008).move(0, .8300, .0488).shade(dirt(262, .05, .3)))
    fix(fx, "tinned", [(s*.0370, .8300) for s in (-1, 1)], .0506, .0032, 263)
    return fx


def closet():
    """Leaf and casing of the line-room door: a flush steel leaf, a sign, a vent, a steel knob."""
    fx = Fixture("closet", (.890, 0, 5.630), -90)
    line = [(.4190, 0), (.4190, 2.1000), (-.4190, 2.1000), (-.4190, 0)]
    casing = [(0, .0300), (0, .0720, .0020), (.0090, .0720, .0010), (.0090, .0800, .0022), (.0170, .0862, .0020), (.0250, .0862, .0020), (.0300, .0820, .0010), (.0480, .0816, .0010), (.0500, .0850, .0020), (.0580, .0850, .0026), (.0580, 0)]
    fx.add("varnish", mitred(casing, line, False, .0020, 2, .0060, joint=.0003, cuts=10).shade(dirt(182, .40, .22, .40, .02)))
    fx.add("casing", box(.9500, 2.1520, .0300, .002).move(0, 1.0760, .0150))
    wave = lumps(180, .7)

    def pressed(p):
        # One sheet of steel over the whole leaf, dented by trolleys and boots, and cut out behind the vent.
        q = p.copy()
        face = smooth(.05, .06, p[:, 2])
        q[:, 2] += face*(.0014*wave(p)+.0006*wave(p*2.3+1.7))
        for at, r, deep in (((.21, .32), .050, .0046), ((-.17, .70), .036, .0032), ((.26, .74), .028, .0030), ((-.05, 1.33), .022, .0018), ((.31, 1.05), .030, .0026)):
            q[:, 2] -= face*deep*bump(p*[1, 1, 0], (*at, 0), r)
        q[:, 2] -= face*.0125*smooth(.2500, .2360, abs(p[:, 0]))*smooth(.1320, .1180, abs(p[:, 1]-.4250))
        return q
    across = [*np.linspace(-.36, .36, 19), -.2500, -.2360, .2360, .2500]
    upright = [t-1.049 for t in (*np.linspace(.06, 1.98, 36), .2930, .3070, .5430, .5570)]
    leaf = box(.8320, 2.0920, .0300, .0040, seg=2, cut=(across, upright, 0), skip="Z")
    leaf = leaf.move(0, 1.0490, .0520).warp(pressed)
    fx.add("register", leaf.shade(dirt(183, .33, .07, .42, .05)).shade(lambda p: 1-.20*bump(p*[1, .7, 0], (-.35, .70, 0), .15)))
    fx.add("seal", box(.8400, .0100, .0300, .001).move(0, .0040, .0460))
    frame = [(0, 0), (.0170, 0), (.0170, .0026), (.0130, .0046), (.0040, .0050), (.0006, .0036)]
    fx.add("register", mitred(frame, [(-.2350, .3080), (.2350, .3080), (.2350, .5420), (-.2350, .5420)], r=.0009).move(0, 0, .0662))
    fx.add("seal", box(.4740, .2380, .0008, .0002).move(0, .4250, .0598))
    for k in range(9):
        fx.add("register", box(.4680, .0250, .0012, .0004).turn("x", -36).move(0, .3200+k*.0263, .0640))
    x, y = -.3560, 1.0140
    rose = [(0, .0665), (.0340, .0665), (.0340, .0690), (.0310, .0712), (.0190, .0720), (.0140, .0760), (0, .0760)]
    knob = [(0, .0740), (.0110, .0740), (.0110, .0840), (.0150, .0890), (.0232, .0945), (.0265, .1020), (.0268, .1090), (.0238, .1155), (.0120, .1185), (0, .1190)]
    fx.add("satin", gleam(lathe(rose, 24, .0008, 1, "z", .004).handled(.45), (0, .5, .9), .30, .2, .98, 1.5).move(x, y),
           gleam(lathe(knob, 24, .0010, 1, "z", .004).handled(.3), (.1, .42, .9), .15, .40, 1., 2.).move(x, y))
    fx.add("satin", plate(rounded(.0260, .0480, .0100, 4, x, .9120), .0018, .0006).move(0, 0, .0668).kept(.3).shade(.45))
    fx.add("seal", box(.0036, .0130, .0006, .0002).move(x, .9110, .0688), lathe([(0, 0), (.0035, 0), (0, .0002)], 10, .0001, axis="z").move(x, .9185, .0688))
    # The sign has a turned edge that takes up the dents of the leaf.
    fx.add("iron", plate(rounded(.5200, .0890, .0060, 3), .0036, .0004).move(0, 1.6200, .0654))
    fx.add("papers", sheet(lambda u, v: ((u-.5)*.5150, (v-.5)*.0840, 0*u+.0014), 2, 1, cell("sign"), back=False).move(0, 1.6200, .0678))
    fix(fx, "tinned", [(s*.2480, 1.6200+t*.0330) for s in (-1, 1) for t in (-1, 1)], .0690, .0030, 181)
    for y in (.2900, 1.0600, 1.8300):
        fx.add("register", knuckle(.0062, .0206, 5, 10).kept(.2).move(.4180, y, .0740))
    return fx


# --- Shelter and export -------------------------------------------------

def shelter(rays=160, reach=.13, walls=None):
    """Share of the near surroundings each point can see, among everything it stands by."""
    import mitsuba as mi
    import drjit as dr
    mi.set_variant("llvm_ad_rgb")
    items = [(fx, stock, m) for fx in fixtures.values() for stock, parts in fx.parts.items() for m in parts]
    P, T, base = [], [], 0
    room = [box(.10, 2.9, 4.4, .001).move(.9220, 1.45, 6.), box(.10, 2.9, 4.4, .001).move(-.9220, 1.45, 6.), box(2., .1, 4.6, .001).move(0, -.05, 6.),
             box(2., .1, 4.6, .001).move(0, 2.90, 6.), box(1.01, 2.145, .10, .001).move(0, 1.0725, 8.009), box(2., .8, .1, .001).move(0, 2.61, 8.05)]
    room += [box(.28, 2.9, .1, .001).move(s*.75, 1.45, 8.032) for s in (-1, 1)]
    for m in [fx.world(m) for fx, _, m in items]+(walls or room):
        P.append(m.p); T.append(m.t+base); base += len(m.p)
    P, T = np.concatenate(P), np.concatenate(T)
    mesh = mi.Mesh("set", len(P), len(T))
    params = mi.traverse(mesh)
    params["vertex_positions"] = P.astype("f4").ravel()
    params["faces"] = T.astype("u4").ravel()
    params.update()
    scene = mi.load_dict({"type": "scene", "set": mesh})
    rng = np.random.default_rng(9)
    u, v = rng.random((2, rays))
    u = (np.arange(rays)+u)/rays
    v = (np.arange(rays)*.6180339887+v*.2) % 1
    local = np.stack([np.sqrt(u)*np.cos(2*pi*v), np.sqrt(u)*np.sin(2*pi*v), np.sqrt(1-u)], 1)
    points = np.concatenate([fx.world(m).p for fx, _, m in items])
    normals = np.concatenate([fx.world(m).n for fx, _, m in items])
    side = np.where(abs(normals[:, 1:2]) < .9, [[0., 1., 0.]], [[1., 0., 0.]])
    tx = np.cross(side, normals); tx /= np.linalg.norm(tx, axis=1, keepdims=True)
    ty = np.cross(normals, tx)
    seen = np.zeros(len(points))
    block = 20000
    for s in range(0, len(points), block):
        o = points[s:s+block]+normals[s:s+block]*.0009
        spin = rng.random(len(o))*2*pi
        c, k = np.cos(spin)[:, None], np.sin(spin)[:, None]
        lx, ly = local[None, :, 0]*c-local[None, :, 1]*k, local[None, :, 0]*k+local[None, :, 1]*c
        d = lx[..., None]*tx[s:s+block, None]+ly[..., None]*ty[s:s+block, None]+local[None, :, 2, None]*normals[s:s+block, None]
        o = np.repeat(o[:, None], rays, 1).reshape(-1, 3)
        d = d.reshape(-1, 3)
        ray = mi.Ray3f(mi.Point3f(o.T.astype("f4")), mi.Vector3f(d.T.astype("f4")))
        hit = scene.ray_intersect_preliminary(ray)
        t = np.array(dr.select(hit.is_valid(), hit.t, 1e6)).reshape(-1, rays)
        seen[s:s+block] = np.clip(t/reach, 0, 1).mean(1)
    start = 0
    for _, _, m in items:
        a = seen[start:start+len(m.p)]
        start += len(m.p)
        # Light also creeps round corners, so nothing goes fully dark.
        m.tone = m.tone*(np.clip(.10+.95*a, 0, 1)**(1/2.2))[:, None]


def export(out=OUT, maker="tools/station/hall_set.py"):
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, extra=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(extra or {})})
        return len(accessors)-1
    total = 0
    for name, fx in fixtures.items():
        for stock, parts in fx.parts.items():
            m = join(parts)
            total += len(m.t)
            p = m.p.astype("<f4")
            colour = np.clip(np.column_stack([m.tone, m.e])*255+.5, 0, 255).astype("u1")
            attributes = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}),
                          "NORMAL": put(m.n.astype("<f4"), "VEC3", 5126, 34962),
                          "COLOR_0": put(colour, "VEC4", 5121, 34962, {"normalized": True}),
                          "TEXCOORD_0": put(m.uv.astype("<f4"), "VEC2", 5126, 34962)}
            index = put(m.t.astype("<u4").ravel(), "SCALAR", 5125, 34963)
            meshes.append({"name": f"{name}__{stock}", "primitives": [{"attributes": attributes, "indices": index}]})
            nodes.append({"name": f"{name}__{stock}", "mesh": len(meshes)-1})
        print(f"{name:12s} {sum(len(m.t) for parts in fx.parts.values() for m in parts):6d} triangles  {', '.join(fx.parts)}")
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0", "generator": maker}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    out.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
    print(f"{out.relative_to(ROOT)}  {total} triangles  {out.stat().st_size} bytes")


def build():
    for make in (cabinet, tray, cartons, clipboard, survey, recorder, shelving, shelved, extinguisher, vent, doorway, bolt, rod, contact, turn, chase, lantern, closet): make()
    joinery("joinery_east", (.890, 0, 6.), -90, [(-2., -.8400), (.1000, 2.)], 190)
    joinery("joinery_west", (-.890, 0, 6.), 90, [(-2., 2.)], 191)
    joinery("joinery_south", (0, 0, 8.), 180, [(-.8900, -.6165), (.6165, .8900)], 192)
    joinery("joinery_shelf", (-.591, 0, 4.834), 90, [(-.1480, .1300)], 193, ends=True)
    conduit("conduit_east", (.890, 0, 6.), -90, 1, 200)
    conduit("conduit_west", (-.890, 0, 6.), 90, -1, 201)
    shelter()
    export()


if __name__ == "__main__":
    build()
