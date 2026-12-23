"""Furniture and equipment along the walls of the dispatch room, in metres.

Run room_papers.py first, then, with numpy and mitsuba installed:
python3 tools/station/room_set.py

The tools and many of the shapes are those of the south hall (hall_shapes.py,
hall_set.py): the same county bought and wore out both. Each fixture keeps its
own origin with +Z towards the room and Y up, and becomes two nodes in
game/world/room_set.glb: fixture__works for everything hard and fixture__prints
for board, paper and cloth, which take their picture from room_set.png.

    COLOR_0     rgb  shelter of the point, traced among its neighbours, and dirt
                a    1 on an open face, 0 where the coat goes first
    TEXCOORD_0  works: metres along and down the sheet of its finish
                prints: place in room_set.png
    TEXCOORD_1  works: x is the stock, by its number in STOCK below and in
                room_set.gdshader, y the grease of hands from 0 to 1, or how far
                rust and knocks have got from 0 to -1
                prints: y is the dust that lies on faces turned up
"""
from math import cos, degrees, pi, sin
from pathlib import Path
import json
import struct
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import hall_set as shop
from room_papers import CELLS, SIZE
from hall_shapes import (Mesh, box, bump, curve, dirt, join, lathe, lumps, mitred, plate, rounded, run, sheet, smooth, tube)
from thin import packed, thin
from hall_set import (cell, crush, eased, facing, fix, folder, gleam, heap, knuckle, lines, louvres, pierced, rubs, shy, slab)

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"game/world/room_set.glb"
shop.CELLS = CELLS

# Hard stock and its number. The shader keeps colour, gloss and damage by number.
STOCK = {name: k for k, name in enumerate((
    "grey", "green", "brown", "iron", "nickel", "brass", "seal", "bakelite", "ivory", "varnish", "fir", "cream",
    "oxblood", "alloy", "chrome", "zinc", "stove", "hammer", "glass", "felt", "lens", "panel", "counter", "signal", "brushed"))}
ALIAS = {"tinned": "nickel", "rivets": "nickel", "tack": "nickel", "tube_steel": "zinc", "satin": "nickel", "oxidized": "brass",
         "rubber": "seal", "hose": "seal", "lockbox": "iron", "filing": "grey", "plank": "fir"}
CLOTH = {"binder_black": (.25, .25, .24), "binder_brown": (.46, .33, .235), "binder_green": (.28, .38, .315), "binder_wine": (.50, .215, .18),
         "binder_blue": (.25, .32, .375)}
# How much coarser a piece may be, because nobody gets close to it.
FAR = {"sign": 2., "troffer": 2., "troffer_dead": 1.8, "troffer_open": 1.8, "exit": 1.5, "map_board": 1.4,
       "file_brown": 1.35, "file_green": 1.35, "file_grey": 1.35, "rack": 1.35, "trolley": 1.35, "breaker": 1.2, "convector": 1.35, "counter": 1.35}
# Flat fronts, with a fine net of lines round whatever stands off them.
FLAT = ("file", "drawer", "counter")
# Glows of the station's own, the water in the pail, and prints that keep a texture to themselves.
OTHERS = ("ruby", "safety", "rainwater", "sheet")
fixtures = {}


def _keeping(method):
    """Marks set on a part stay with it when it is moved or toned."""
    def kept(self, *a, **k):
        out = method(self, *a, **k)
        for key in ("grease", "least", "dust", "grain", "whole"):
            if hasattr(self, key) and not hasattr(out, key): setattr(out, key, getattr(self, key))
        return out
    return kept


for _name in ("like", "shade", "kept", "handled"): setattr(Mesh, _name, _keeping(getattr(Mesh, _name)))


class Fixture:
    def __init__(self, name, at=(0, 0, 0), yaw=0., open=0.):
        """Open is how far a drawer stands out while its shelter is traced."""
        self.name, self.at, self.yaw, self.open, self.parts = name, at, yaw, open, {}
        if name: fixtures[name] = self

    def take(self, other, at=(0, 0, 0), about=None, turn=0.):
        """Set a finished assembly into this one, a little askew if need be."""
        for stock, meshes in other.parts.items():
            for m in meshes:
                self.parts.setdefault(stock, []).append((m.turn("z", turn, about or (0, 0, 0)) if turn else m).move(*at))
        return self

    def add(self, stock, *meshes):
        if stock in CLOTH: stock, meshes = "papers", [wrap(m, "cloth", (13*len(self.parts), 0), 1900.).shade(CLOTH[stock]) for m in meshes]
        self.parts.setdefault(ALIAS.get(stock, stock), []).extend(meshes)

    def world(self, mesh, out=True):
        return mesh.move(0, 0, self.open if out else 0).turn("y", self.yaw).move(*self.at)


def wrap(mesh, name, at=(0., 0.), scale=1350., base=None):
    """As in the hall, at the finer grain of a smaller sheet."""
    return hall_wrap(mesh, name, at, scale, base)


hall_wrap, shop.wrap = shop.wrap, wrap


def screw(r=.0042, slot=0., dome=.0012):
    """Slotted head. There are some hundreds of them in the room, so it is a plain one."""
    head = lathe([(r, -.0004), (r*.93, dome*.7), (0, dome*1.12)], 7, .0001, axis="z").kept(.35)
    cut = sheet(lambda u, v: ((u-.5)*r*1.72, (v-.5)*r*.30, 0*u+dome*1.16), 1, 1, back=False)
    return head, cut.shade(.3).turn("z", slot)


def rivet(r=.0042, h=.0018, n=7):
    return lathe([(r, -.0005), (r*.86, h*.66), (0, h)], n, .0001, axis="z").kept(.25)


shop.screw, shop.rivet = screw, rivet


def hole(r, n=12, tone=.3):
    """The dark of a round hole, seen from the front."""
    a = np.arange(n)*2*pi/n
    p = np.stack([r*np.cos(a), r*np.sin(a), 0*a], 1)
    return Mesh(p, np.tile([0, 0, 1.], (n, 1)), [(0, i, i+1) for i in range(1, n-1)], .9).shade(tone)


def paste(mesh, name, box=None):
    """Lay one whole print over a face that looks along +Z."""
    x, y, w, h = CELLS[name]
    p = mesh.p
    a, b, c, d = box or (p[:, 0].min(), p[:, 1].min(), p[:, 0].max(), p[:, 1].max())
    out = Mesh(mesh.p, mesh.n, mesh.t, mesh.e, None, mesh.tone)
    out.uv = np.stack([(x+2+(w-4)*np.clip((p[:, 0]-a)/(c-a), 0, 1))/SIZE, (y+2+(h-4)*(1-np.clip((p[:, 1]-b)/(d-b), 0, 1)))/SIZE], 1)
    return out


def lay(mesh, at=(0., 0.), along=None):
    """Metres along and down a sheet, from the side each face looks to. Along
    names the axis the grain follows. Faces that look different ways part company."""
    a, b, c = (mesh.p[mesh.t[:, k]] for k in range(3))
    side = np.abs(np.cross(b-a, c-a)).argmax(1)
    parts = []
    for k in range(3):
        t = mesh.t[side == k]
        if not len(t): continue
        used, index = np.unique(t, return_inverse=True)
        p = mesh.p[used]
        u, v = {0: (p[:, 2], -p[:, 1]), 1: (p[:, 0], p[:, 2]), 2: (p[:, 0], -p[:, 1])}[k]
        if along and "xyz".index(along) != k:
            g = p[:, "xyz".index(along)]
            o = p[:, 3-k-"xyz".index(along)]
            u, v = g, o
        m = Mesh(p, mesh.n[used], np.zeros((0, 3), int), mesh.e[used], np.stack([u+at[0]+.137*k, v+at[1]+.071*k], 1), mesh.tone[used])
        m.t, m.used = index.reshape(-1, 3), used
        parts.append(m)
    start = np.cumsum([0]+[len(m.p) for m in parts])
    out = Mesh(np.concatenate([m.p for m in parts]), np.concatenate([m.n for m in parts]), np.zeros((0, 3), int), np.concatenate([m.e for m in parts]),
               np.concatenate([m.uv for m in parts]), np.concatenate([m.tone for m in parts]))
    out.t = np.concatenate([m.t+s for m, s in zip(parts, start)])
    for key in ("least", "dust", "whole"):
        if hasattr(mesh, key): setattr(out, key, getattr(mesh, key))
    if hasattr(mesh, "grease"): out.grease = np.concatenate([np.broadcast_to(mesh.grease, len(mesh.p))[m.used] for m in parts])
    return out


# --- The three files ----------------------------------------------------

W, D, TALL = .631, .594, 1.548
FACE, HIGH, PITCH, FIRST = .589, .339, .361, .263
FRONT = .612	# The plane of the posts. Closed drawers stand 21 mm proud of it.


PULL = {"bow": (.0820, .0110), "bin": (.0680, .0260), "bail": (.0860, .0110)}	# Half its length, and half its height.


def front(w, h, look, spots, seed, pull="bow"):
    """Pressed drawer front about its own middle, face towards +Z."""
    wave = lumps(seed, .42)
    border = {"field": (.0170, .0235), "flat": (.0090, .0150), "step": (.0210, .0265)}[look]
    near = lambda half: [s*t for s in (-1, 1) for t in ((half-border[0], half-border[1])+((half-.044, half-.049) if look == "step" else ()))]
    # A net of close lines carries the shadows of the pull, the card and the latch. Where
    # nothing falls on it, thin() takes it out again.
    long, tall = PULL[pull]
    round_ = lambda at, half, *more: [at+s*(half+t) for s in (-1, 1) for t in (-.0060, 0, .0060, *more)]
    xs = near(w/2)+list(np.linspace(-.252, .252, 57))+round_(0, long, .0140, .0240)+[s*(.1160+t) for s in (-1, 1) for t in (.0030, .0110, .0230)]
    ys = near(h/2)+list(np.linspace(-.135, .135, 31))+[-.042+tall-.0040, -.042]+[-.042-tall-t for t in (-.0040, .0040, .0100, .0165, .0240, .0340)]+[.053+s*(.0268+t) for s in (-1, 1) for t in (.0030, .0090, .0170)]
    for a, b, r, deep in spots:
        xs += [a+t*r for t in (-1.05, -.6, -.25, .1, .45, .85, 1.25)]; ys += [b+t*r for t in (-1.05, -.6, -.25, .1, .45, .85, 1.25)]
    apart = lambda v, half: [k for i, k in enumerate(sorted(v)) if abs(k) < half-.006 and (i == 0 or k-sorted(v)[i-1] > .0022)]
    m = box(w, h, .023, .0036 if look == "flat" else .0026, seg=2 if look == "flat" else 1, inner=.005, skip="Z", cut=(apart(xs, w/2), apart(ys, h/2), 0))

    def press(p):
        q = p.copy()
        face = smooth(.003, .010, p[:, 2])
        inside = np.minimum(w/2-abs(p[:, 0]), h/2-abs(p[:, 1]))
        field = smooth(*border, inside)
        if look == "field": q[:, 2] += face*.0024*field
        if look == "flat": q[:, 2] -= face*.0008*field
        if look == "step": q[:, 2] += face*(-.0030*field+.0034*smooth(.044, .049, inside))
        q[:, 2] += face*.0005*wave(p)*field
        for a, b, r, deep in spots: q[:, 2] -= face*deep*bump(p*[1, 1, 0], (a, b, 0), r)
        return q
    m = m.warp(press)
    inside = np.minimum(w/2-abs(m.p[:, 0]), h/2-abs(m.p[:, 1]))
    ridge = np.exp(-((inside-border[1])/.0022)**2)*(m.p[:, 2] > .008)
    m.e = m.e*(1-(.42 if look == "field" else .25)*ridge)
    # Nails and rings have gone through the coat round the pull.
    rough = lumps(seed+7, .055)
    worn = .55*bump(m.p*[.62, 1.5, 0], (0, -.066, 0), .045)*smooth(-.9, .8, rough(m.p))
    m.e = m.e*(1-worn)
    return m


def eaten(p, *spots, foot=0., line=0.):
    """How far rust and knocks have got, 0 to 1. A spot is a place, its reach along each
    axis and its depth. Foot is how high the mop and the river have reached."""
    out = np.zeros(len(p))
    for at, reach, much in spots: out = np.maximum(out, much*np.exp(-(((p-np.asarray(at, float))/np.asarray(reach, float))**2).sum(1)))
    if foot: out = np.maximum(out, line*smooth(foot, .15*foot, p[:, 1]))
    return out


def frame(fx, stock, y, z, card, turn=0., slip=0.):
    """Pressed card holder with its window. One end is open, so the card has crept."""
    a, b = .1075, .0268
    # One round bead, wide enough to be seen as a line from the desk.
    edge = [(.0092, 0, 0), (.0091, .0020, 0), (.0078, .0038, 0), (.0050, .0047, 0), (.0024, .0040, 0), (.0008, .0024, 0), (.0004, .0006, 0)]
    place = lambda m: m.turn("z", turn).move(0, y, z)
    bead = mitred(edge, [(-a, -b), (a, -b), (a, b), (-a, b)], r=.0009, cuts=2)
    bead.e = np.full(len(bead.p), .30)
    fx.add(stock, place(bead))
    bow = .0011
    slip = place(sheet(lambda u, v: ((u-.5)*2*a+slip, (v-.5)*2*b, .0021+bow*np.sin(u*pi)*(1-.4*v)), 6, 2, cell(f"card_{card}"), back=False).turn("z", -turn*.6))
    slip.least = .72
    fx.add("papers", slip)
    for s in (-1, 1): fx.add(stock, place(rivet(.0030, .0016, 8).move(s*(a+.0058), 0, .0046)))


def bow_pull(fx, stock, y, z, half=.0820, out=.0330):
    """Bent strap pull. Fingers keep the middle bright, the plating has gone at the feet."""
    k = half/.067
    path = curve([(-half, 0, .0005), (-half, 0, .0140), (-.0628*k, 0, .0245), (-.0490*k, 0, out-.0025), (0, 0, out),
                  (.0490*k, 0, out-.0025), (.0628*k, 0, .0245), (half, 0, .0140), (half, 0, .0005)], 2)
    across = .0048+.0036*np.cos(np.clip(path[:, 0]/half, -1, 1)*pi/2)**.5
    pull = tube(path, .0037, across, 9, up=(0, 1, 0), power=.90, e=.7)
    pull.e = .10+.70*smooth(.62*half, 1.02*half, abs(pull.p[:, 0]))
    fx.add(stock, pull.move(0, y, z))
    for s in (-1, 1):
        fx.add(stock, plate(rounded(.0240, .0280, .0045, 3), .0023, .0007).move(s*half, y, z).kept(.2))
        fix(fx, "nickel", [(s*(half+.0068), y+.0088*t) for t in (-1, 1)], z+.0016, .0024, 5000+int(1000*y)+s)


def bin_pull(fx, stock, y, z, half=.0560):
    """Cast cup that the fingers go under. Its crown is polished and its hollow is black."""
    n, rows = 14, 8
    P, N, E = [], [], []
    for j in range(rows+1):
        a = j/rows*pi*.56
        r = np.array([cos(a), sin(a)])
        line, normal, bare = [], [], []
        for i in range(n+1):
            t = -1+2*i/n
            wide = (1-abs(t)**3.2)**.5
            depth, tall = .0245*wide**.8+.0008, .0290*wide**.55+.0010
            line.append((t*half, .0120+tall*r[0]-.0170*(1-cos(a)), max(.0004, depth*sin(a)**.8)))
            normal.append((t**5*.9, r[0]+.05, r[1]*1.1+.05))
            bare.append(.18+.55*abs(t)**2)
        P.append(line); N.append(normal); E.append(bare)
    P, N, E = np.array(P), np.array(N), np.array(E)
    N /= np.linalg.norm(N, axis=2, keepdims=True)
    from hall_shapes import strip
    cup = strip(P, N, E)
    inner = strip(P*[.97, 1, .93]-[0, .0012, 0], -N, np.full(E.shape, .8)).shade(.30)
    fx.add(stock, cup.move(0, y, z), inner.move(0, y, z))
    back = plate(rounded(2*half+.0230, .0520, .0100, 4), .0022, .0007).kept(.25)
    fx.add(stock, back.move(0, y+.0080, z))
    fx.add("seal", box(2*half-.0060, .0230, .0008, .0003).shade(.35).move(0, y-.0030, z+.0024))
    fix(fx, stock, [(s*(half+.0062), y+.0080) for s in (-1, 1)], z+.0016, .0034, 5000+int(1000*y))


def bail_pull(fx, stock, y, z, half=.0760):
    """Cast bracket at each end and a bar between them, made to outlive the county."""
    for s in (-1, 1):
        fx.add(stock, plate(rounded(.0300, .0460, .0060, 4), .0040, .0014).kept(.2).move(s*half, y, z))
        arm = curve([(0, .0030, .0010), (0, .0030, .0150), (0, .0012, .0262), (0, -.0030, .0322)], 3)
        fx.add(stock, tube(arm, .0062, [.0110]*4+[.0095]*3+[.0075]*3, 10, up=(0, 1, 0), power=.85, e=.55).move(s*half, y, z))
        fix(fx, stock, [(s*half, y+.0160*t) for t in (-1, 1)], z+.0032, .0032, 5000+int(1000*y)+3*s)
    bar = [(0, -half-.0085), (.0052, -half-.0080, .001), (.0064, -half-.0040), (.0056, -half*.86), (.0068, -half*.4), (.0072, 0), (.0068, half*.4), (.0056, half*.86), (.0064, half+.0040), (.0052, half+.0080, .001), (0, half+.0085)]
    m = lathe(bar, 14, .0010, axis="x")
    m.e = .08+.66*smooth(.55*half, 1.05*half, abs(m.p[:, 0]))
    fx.add(stock, m.move(0, y-.0030, z+.0322))


# The steel sheet has one bad patch of rust. It comes through on three fronts, each time in another corner.
RUSTED = {("brown", 1): (-.20, .18), ("green", 0): (.19, -.16), ("grey", 0): (-.25, .03)}


def sheet_place(tint, n, seed):
    """Corner of the steel sheet for one front. All others keep clear of the rust and of the mop lines at its foot."""
    if (tint, n) in RUSTED:
        x, y = RUSTED[tint, n]
        return .526-x, .338+y
    rng = np.random.default_rng(seed+280)
    return rng.uniform(0, .76), rng.uniform(.62, .97) if n % 2 else rng.uniform(1.365, 1.475)


# Where the coat of each front has gone: place, reach and depth. The two lowest stood in the river.
BITTEN = {
    ("grey", 0): (((-.292, -.150), (.050, .050), .66), ((.250, -.166), (.090, .014), .52), ((-.10, -.168), (.10, .009), .50)),
    ("grey", 1): (((.292, -.160), (.034, .040), .60), ((-.293, .06), (.012, .070), .46)),
    ("grey", 2): (((-.290, .164), (.040, .016), .50),), ("grey", 3): (((.291, .162), (.030, .022), .56),),
    ("green", 0): (((.286, -.158), (.070, .034), .70), ((-.284, -.166), (.034, .020), .55)),
    ("green", 1): (((-.292, -.120), (.016, .080), .54),), ("green", 2): (((.293, .150), (.022, .030), .50),),
    ("green", 3): (((-.05, .168), (.070, .010), .50),),
    ("brown", 0): (((-.288, -.156), (.060, .048), .72), ((.12, -.167), (.150, .013), .60), ((.292, .02), (.012, .060), .48)),
    ("brown", 1): (((.288, -.158), (.052, .030), .62), ((-.20, .166), (.050, .010), .52)),
    ("brown", 2): (((-.291, -.160), (.030, .030), .54),), ("brown", 3): (((.290, .160), (.046, .030), .62), ((-.291, .163), (.022, .026), .50)),
}


def drawer(fx, look, tint, metal, pull, n, seed, card, spots=(), lean=0., lock=False, shade=1.):
    """One front with its ironmongery, about the middle of the drawer."""
    z = FRONT+.0215
    m = front(FACE, HIGH, look, spots, seed, pull).shade(shade)
    m = lay(shy(m, .12, True).turn("z", lean).move(0, 0, FRONT+.0100), sheet_place(tint, n, seed))
    # Fingers go under the pull and leave their skin there. Nothing else on a front is dark.
    m.grease = np.clip(.62*bump(m.p*[.5, 1.3, 0], (.010, -.090, 0), .042), 0, 1)-eaten(m.p*[1, 1, 0], *[((*at, 0), (*reach, 1), much) for at, reach, much in BITTEN.get((tint, n), ())])
    fx.add(tint, m)
    fx.add("seal", box(FACE-.020, HIGH-.020, .012, .001).move(0, 0, FRONT-.004))
    ledge = {"field": .0024, "flat": -.0008, "step": .0004}[look]
    frame(fx, metal, .053, z+ledge, card, (.5, -.7, .3, .9)[seed % 4], (.0012, -.0020, .0006, .0030)[(seed+n) % 4])
    {"bow": bow_pull, "bin": bin_pull, "bail": bail_pull}[pull](fx, metal, -.042, z+ledge)
    # Thumb latch beside the pull, a tongue in a slot.
    if pull != "bail":
        x = .1330 if pull == "bow" else .1120
        fx.add(metal, plate(rounded(.0200, .0420, .0040, 3), .0020, .0006).kept(.25).move(x, -.042, z+ledge))
        fx.add("seal", box(.0080, .0270, .0010, .0003).move(x, -.042, z+ledge+.0018))
        fx.add(metal, box(.0065, .0120, .0085, .0016).handled(.35).move(x, -.0375, z+ledge+.0050))
    if lock:
        ring = [(0, 0), (.0135, 0), (.0135, .0032), (.0112, .0058), (.0092, .0060), (.0088, .0040), (0, .0040)]
        fx.add("nickel", lathe(ring, 22, .0006, axis="z").kept(.3).move(.221, .113, z+ledge-.0006))
        fx.add("seal", box(.0020, .0098, .0006, .0002).turn("z", 11).move(.221, .113, z+ledge+.0040))


def carcase(fx, tint, seed, crown, sides, tall=TALL, dents=(), knocks=(), gone={}):
    """Folded case: two sides, posts, rails, a top that has carried boxes for years, and the back in the dark."""
    wave, fine, rubbed = lumps(seed, .60), lumps(seed+1, .13), lumps(seed+2, .17)
    deep, h = FRONT-.010, tall
    mid = .010+deep/2
    # The dark behind the rails. It reaches past the posts, so no gap between two drawers looks right through.
    fx.add("seal", box(W-.022, h-.030, .004, .001).move(0, h/2-.010, FRONT-.0190))
    for s in (-1, 1):
        shown = s in sides
        def give(p, s=s):
            q = p.copy()
            inside = smooth(0, .14, deep/2-.004-abs(p[:, 2]-mid))*smooth(0, .18, h/2-.03-abs(p[:, 1]-h/2))
            q[:, 0] += .0034*wave(p)*inside+.0007*fine(p)*inside
            for y, z, r, d in dents: q[:, 0] -= s*d*bump(p, (s*W/2, y, z), r)
            return q
        # Its front edge ends under the post. In one plane with it the two would flicker.
        side = box(.0125, h-.030, deep-.0016, .0024, cut=(0, 30 if shown else 3, 13 if shown else 2), skip="x" if s < 0 else "X").move(s*(W/2-.00625), h/2-.014, mid-.0008).warp(give)
        # Knees, trolleys and the mop have worn the front third and the foot of it.
        worn = smooth(-.02, .30, side.p[:, 2]-.30+.10*rubbed(side.p))*smooth(.16, .45, side.p[:, 1])*smooth(1.30, .80, side.p[:, 1])
        worn = np.maximum(worn, .9*smooth(.13, .02, side.p[:, 1]+.03*rubbed(side.p)))
        side.e = side.e*(1-.56*worn*smooth(-.25, .8, rubbed(side.p+7.)))
        side.grease = -eaten(side.p, *[((s*W/2, y, z), (1, ry, rz), much) for y, z, ry, rz, much in gone.get(s, ())], foot=.15, line=.66)
        fx.add(tint, lay(side, (.02, .11*seed)))
        post = rubs(box(.0205, h-.040, .016, .0016, cut=(0, 26 if shown else 9, 0), skip="Z").move(s*(W/2-.0106), h/2-.018, FRONT-.008), seed+41+s, .23)
        post.grease = -eaten(post.p, *[((s*W/2, y, FRONT), (1, ry, 1), much-.06) for y, z, ry, rz, much in gone.get(s, ()) if z > .5], foot=.13, line=.70)
        fx.add(tint, lay(facing(post, .96, .60), (.41, .05*seed)))
    for k in range(5):
        y = FIRST-PITCH/2+PITCH*k
        if k < 4: fx.add(tint, lay(shy(box(W-.040, .0215, .014, .0012, cut=(6, 0, 0)).move(0, y, FRONT-.0085).shade(.80), .10), (.40, .2*k)))
    # Toe board, kicked for thirty-six years.
    toe = box(W-.040, .066, .004, .0010, cut=(9, 2, 0)).move(0, .036, FRONT-.024)
    toe.e = toe.e*(1-.75*smooth(-.4, .7, rubbed(toe.p*2.))*smooth(.065, .02, toe.p[:, 1]))
    toe.grease = -.62*smooth(.075, .0, toe.p[:, 1])
    fx.add(tint, lay(toe.shade(.62), (.40, .9)))
    fx.add("seal", box(W-.030, .010, deep-.03, .002).move(0, .006, mid-.01))
    def sag(p):
        q = p.copy()
        q[:, 1] -= .0038*np.cos(np.clip(p[:, 0]/(W/2), -1, 1)*pi/2)*np.cos(np.clip((p[:, 2]-mid)/(D/2), -1, 1)*pi/2)+.0009*fine(p)
        for at, r, d in knocks:
            hit = d*bump(p, at, r)
            q[:, 1] -= hit; q[:, 2] -= hit*(at[2] > .5)*.8; q[:, 0] -= hit*(abs(at[0]) > .3)*np.sign(at[0])
        return q
    ends = sorted({round(v, 4) for v in np.linspace(-.28, .28, 9)} | {round(a[0]+t*r, 4) for a, r, _ in knocks for t in (-.5, .5) if abs(a[0]+t*r) < .30})
    top = box(W+.006, .0380, deep+.018, crown, seg=4 if crown > .010 else 3, inner=.006, cut=(ends, (), list(np.linspace(-.26, .26, 7))))
    top = top.move(0, h-.0190, mid+.003).warp(sag)
    top = rubs(top, seed+43, .11)
    top.grease = -eaten(top.p, *[(at, (r*1.6, r*.8, r*1.2), .74) for at, r, _ in knocks])
    fx.add(tint, lay(facing(top, 1., .80, .84), (.44, .3)))
    fx.add(tint, lay(shy(box(W-.006, .0040, deep+.006, .0012).move(0, h-.0400, mid+.001).shade(.40)), (.44, .3)))


def behind(fx, tint, n, out):
    """What shows round a drawer that does not shut: its folded side and the dark."""
    for s in (-1, 1): fx.add(tint, lay(box(.0016, .235, out+.030, .0006).move(s*(FACE/2-.018), FIRST+PITCH*n-.020, FRONT+out/2-.010).shade(.55), (.5, .2)))
    fx.add(tint, lay(box(FACE-.036, .0016, out+.030, .0006).move(0, FIRST+PITCH*n-.137, FRONT+out/2-.010).shade(.40), (.5, .2)))


STACKS = {"grey": ((1.566, 0, 3.965), 180.8), "green": ((2.213, 0, 3.972), 179.65), "brown": ((2.857, 0, 3.951), 179.1)}
MOVES = 2	# The drawer that can be opened, third from the floor.


def files():
    """Three makes of cabinet from three budgets. None of them stands square to the wall."""
    front_edge = FRONT+.012
    grey = Fixture("file_grey", *STACKS["grey"])
    carcase(grey, "grey", 301, .0085, (1,), TALL, ((.62, .47, .070, .0060), (1.02, .20, .10, .0042), (.31, .52, .045, .0050)),
            (((-.240, TALL, front_edge), .024, .0050), ((.085, TALL, front_edge), .016, .0036), ((W/2, TALL, .18), .030, .0034)),
            {1: ((1.02, .60, .185, .070, .78), (.83, .53, .060, .045, .66), (.42, .60, .100, .024, .62), (.30, .10, .040, .050, .55), (1.48, .60, .040, .060, .60), (.95, .05, .11, .05, .58))})
    dents = {0: [(-.190, -.090, .034, .0052), (.12, .04, .06, .0018)], 1: [(.225, -.120, .026, .0058)], 2: [(-.09, -.115, .045, .0026)], 3: [(.250, .130, .020, .0036)]}
    for n in range(4):
        one = Fixture(None)
        drawer(one, "field", "grey", "nickel", "bow", n, 310+n, n, dents[n], lock=n == 3)
        grey.take(one, (0, FIRST+PITCH*n, (.0006, .0020, .0010, .0040)[n]), turn=(.10, -.28, .06, -.05)[n])
    note(grey, "topcopy", (.204, FIRST+PITCH*3-.026, FRONT+.0290), (.122, .089), 6.1, .012, 41)
    stuck(grey, (.206, FIRST+PITCH*3+.016, FRONT+.0310), (.069, .017), 9., 42)

    tall = TALL-.007
    green = Fixture("file_green", *STACKS["green"])
    carcase(green, "green", 331, .0130, (), tall, (), (((.18, tall, front_edge), .034, .0044), ((-.29, tall, front_edge), .022, .0052)))
    moving = Fixture("drawer_green", (STACKS["green"][0][0], FIRST+PITCH*MOVES, STACKS["green"][0][2]), STACKS["green"][1])
    dents = {0: [(.150, -.105, .050, .0050)], 1: [(-.235, .02, .030, .0030)], 2: [], 3: [(.05, -.130, .022, .0032)]}
    for n in range(4):
        one = Fixture(None)
        drawer(one, "flat", "green", "brass", "bin", n, 340+n, 4+n, dents[n], lock=n == 3)
        (moving if n == MOVES else green).take(one, (0, 0 if n == MOVES else FIRST+PITCH*n, (.0010, .0050, .0014, .0008)[n]), turn=(-.12, .20, 0., .09)[n])

    tall = TALL+.006
    brown = Fixture("file_brown", *STACKS["brown"])
    carcase(brown, "brown", 361, .0180, (-1,), tall, ((.44, .40, .09, .0055), (.92, .55, .05, .0040)),
            (((-.12, tall, front_edge), .028, .0040), ((.27, tall, front_edge), .030, .0066), ((-W/2, tall, .30), .040, .0040)),
            {-1: ((.62, .60, .120, .050, .76), (1.30, .60, .060, .030, .64), (.90, .30, .035, .060, .58), (.34, .02, .080, .060, .62), (1.50, .10, .030, .090, .60))})
    moving = Fixture("drawer_brown", (STACKS["brown"][0][0], FIRST+PITCH*MOVES, STACKS["brown"][0][2]), STACKS["brown"][1])
    dents = {0: [(-.11, -.10, .075, .0075), (.21, .09, .030, .0040)], 1: [(.245, -.05, .040, .0034)], 2: [(.19, -.125, .026, .0030)], 3: []}
    for n in range(4):
        one = Fixture(None)
        drawer(one, "step", "brown", "brass", "bail", n, 370+n, 8+n, dents[n], lock=n == 3)
        # The runners of the lowest drawer gave out under it. It has not shut since.
        out = (.0330, .0012, .0008, .0024)[n]
        (moving if n == MOVES else brown).take(one, (0, 0 if n == MOVES else FIRST+PITCH*n-(.0045 if not n else 0.), out), turn=(.85, .10, 0., -.16)[n])
    behind(brown, "brown", 0, .0330)
    note(moving, "exchange", (.007, .122, FRONT+.0262), (.215, .049), -1.1, .0006, 43, pinned=False)
    note(brown, "hold", (-.209, FIRST+PITCH+.041, FRONT+.0268), (.115, .052), -5.8, .003, 44, pinned=False)


def note(fx, name, at, wide, turn=0., curl=.01, seed=1, pinned=True):
    """A slip of paper on a face. Its free edges have come away."""
    f = lumps(seed, .09)
    w, h = wide

    def shape(u, v):
        x, y = (u-.5)*w, (v-.5)*h
        lift = curl*np.maximum(0, 1-v*1.25)**2.2+curl*.35*(2*abs(u-.5))**3*(1-.6*v)
        return x, y-.12*lift, .0008+np.maximum(lift+.0006*f(np.stack([x*2, y*2, 0*x], -1).reshape(-1, 3)).reshape(x.shape), 0)
    fx.add("papers", sheet(shape, 8, 8, cell(name), thick=.0004, back=False).turn("z", turn).move(*at))


def stuck(fx, at, wide, turn=0., seed=1):
    """A strip of tape gone yellow, or a slip pasted down for good."""
    m = box(*wide, .0005, .0002, seg=1, skip="Z")
    fx.add("papers", wrap(m, "tape", (seed*17 % 200, 4)).turn("z", turn).move(*at))


# --- Board, cloth and paper ---------------------------------------------

def record_box(fx, seed, end, label, place=lambda m: m, lean=(0., 0.), load=.004, hold=False, tape=True):
    """County record carton, .413 by .288 by .496 under its lid. The board has given way
    where it was carried, where it was kicked and where the floor was wet."""
    w, h, d, lid = .413, .288, .496, .063
    a, b = w/2, d/2
    rng = np.random.default_rng(seed)
    wave, fine = lumps(seed, .26), lumps(seed+1, .075)
    kicked = rng.choice([-1, 1])
    other = np.array([-kicked*a, 0, b])

    def give(p):
        q = p.copy()
        k = np.clip(p[:, 1]/h, 0, 1)
        x, z = np.clip(p[:, 0]/a, -1, 1), np.clip(p[:, 2]/b, -1, 1)
        side, face = abs(p[:, 0]) > a*.965, abs(p[:, 2]) > b*.965
        belly = np.sin(k*pi)**.8
        q[:, 0] += np.sign(p[:, 0])*side*(.0085*belly*np.cos(z*pi/2)**.7+.0040*smooth(.18, .0, k))
        q[:, 2] += np.sign(p[:, 2])*face*(.0060*belly*np.cos(x*pi/2)**.7+.0030*smooth(.16, .0, k)*(1-x*x))
        q += np.stack([wave(p)*side, 0*k, wave(p+5.)*face], 1)*.0024+np.stack([fine(p)*side, 0*k, fine(p+5.)*face], 1)*.0007
        # Every carton that was ever carried by its hole is creased above it.
        q[:, 2] -= face*(p[:, 2] > 0)*.0030*np.exp(-((p[:, 1]-.226+.10*abs(x)*.12)/.006)**2)*smooth(.55, .2, abs(x))
        q[:, 1] -= load*k*(1+.6*np.cos(x*pi/2)*face)
        q[:, 0] += lean[0]*k; q[:, 2] += lean[1]*k
        q = crush(q, np.array([kicked*a, 0, b]), (.070, .085, .070), (-.026*kicked, .010, -.022))
        return crush(q, other, (.030, .038, .030), (-.007*np.sign(other[0]), .003, -.008))
    face, dark = pierced(w, h, (0, .204, .0480, .0120), (14, 14))
    front = paste(face, end, (-a, 0, a, .2625)).move(0, 0, b)
    ends = [0, .03, .08, .16, .27, .4, .5, .6, .73, .84, .92, .97, 1]
    wall = lambda long, deep, name: sheet(lambda u, v: ((u-.5)*long, v*h, 0*u+deep), ends, [0, .04, .10, .18, .32, .5, .68, .84, 1], cell(name), back=False, rim=.2)
    sides = [wall(d, a, "side").turn("y", 90*s) for s in (-1, 1)]
    back = wrap(wall(w, b, "side").turn("y", 180), "kraft", (rng.uniform(0, 300), 0), base=0.)
    soil = dirt(seed+3, .20, .20, .10, .0)
    fx.add("papers", *[place(m.warp(give).shade(soil)) for m in (front, *sides, back)])
    fx.add("papers", place(wrap(dark, "kraft").shade(.05).move(0, 0, b).warp(give)))
    slip = sheet(lambda u, v: ((u-.5)*.240, .109+(v-.5)*.050, b+.0009+.0060*np.maximum(0, kicked*(u-.5)*2-.72)*(1-v)), 10, 4, cell(f"box_{label}"), thick=.0005, back=False, rim=.4)
    fx.add("papers", place(slip.turn("z", 1.1, (0, .109, 0)).warp(give)))
    if hold:
        slip = sheet(lambda u, v: ((u-.5)*.104, (v-.5)*.048, .0010+.0070*np.maximum(0, .5-v)**1.5), 6, 4, cell("hold"), thick=.0004, rim=.4)
        fx.add("papers", place(slip.turn("z", 6.8).move(.134, .181, b).warp(give)))

    # Lid: four skirts and a top that has carried its neighbour. One corner has come unglued.
    A, B, top = a+.0075, b+.0075, .3225
    gape = -kicked
    tilt = lambda m, k=rng.uniform(.3, .8)*rng.choice([-1, 1]), r=rng.uniform(-.5, .5): m.turn("x", k, (0, top-lid, 0)).turn("z", r, (0, top-lid, 0)).move(lean[0], -load, lean[1])
    sag = lambda x, z: (.0045+1.1*load)*np.cos(np.clip(x/A, -1, 1)*pi/2)**.8*np.cos(np.clip(z/B, -1, 1)*pi/2)**.8

    def skirt(long, deep, gape):
        def f(u, v):
            x, down = (2*u-1)*long, 1-v
            out = (.0022+.0030*wave(np.stack([4*x, 0*x+deep, 0*x], -1)))*down
            if gape: out = out+.0130*down*smooth(.50, 1., gape*(2*u-1))**2
            return x, top-lid*down+.0022*fine(np.stack([x, 0*x+deep, 0*x], -1))*down, deep+out
        return sheet(f, ends, [0, .10, .5, .90, 1], thick=.0026, rim=.12)
    board = [skirt(A, B, gape), skirt(B, A, 0).turn("y", 90), skirt(A, B, 0).turn("y", 180), skirt(B, A, 0).turn("y", -90)]
    cover = sheet(lambda u, v: ((2*u-1)*A, top+.0002-sag((2*u-1)*A, (1-2*v)*B)+.0012*fine(np.stack([(2*u-1)*A, 0*u, (1-2*v)*B], -1)), (1-2*v)*B), ends, ends, back=False, rim=.12)
    high = np.array([-kicked*A, top, B])

    def knocked(p):
        q = crush(p, high*[1.02, 1, 1.02], (.075, .075, .075), (.020*kicked, -.026, -.020))
        q = crush(q, np.array([kicked*A, top, -B]), (.05, .05, .05), (-.012*kicked, -.016, .012))
        return crush(q, np.array([rng_dent*A, top, B]), (.045, .024, .030), (0, -.0050, -.0080))
    rng_dent = rng.uniform(-.5, .5)
    whole = wrap(join(board+[cover]).warp(knocked), "lid", (rng.uniform(0, 400), 0), base=top-lid)
    whole.dust = 1.
    fx.add("papers", place(tilt(whole.shade(dirt(seed+4, .12, .22)))))
    if tape:
        x0 = .0125
        torn = rng.uniform(-.007, .007, 11)

        def strap(u, v):
            over = (1-v)*(2*B+.075)-2*B+.012
            jag = np.interp(u, np.linspace(0, 1, 11), torn)*(v < .02)
            z = np.where(over < 0, B+over, B+.0030+.0020*smooth(.0, lid, over))
            x = (u-.5)*.066+x0
            y = np.where(over < 0, top+.0011-sag(x, z)+.0012*fine(np.stack([x, 0*x, z], -1)), top-over+jag)
            return x, y, z
        m = sheet(strap, 4, [0, .08, .125, .143, .1545, .25, .4, .55, .7, .85, .97, 1], cell("tape"), thick=.0003, back=False, part=(.1, 0, .17, 1))
        m.whole = True
        fx.add("papers", place(tilt(m.warp(knocked))))
    # What is left of a carrier's label on the skirt.
    slip = sheet(lambda u, v: ((u-.5)*.108-.114, top-.031+(v-.5)*.036, B+.0040+0*u), 3, 2, cell("front_0"), thick=.0003, back=False, part=(.70, .0276, .233, .1424))
    fx.add("papers", place(tilt(slip.turn("z", rng.uniform(-3, 3), (-.114, top-.031, 0)).shade(.86).warp(knocked))))


def lever_file(fx, w, h, d, stock, label, seed, place):
    """Lever-arch file, spine towards +Z: cloth on board that has let go at the corners,
    steel shoes, a finger ring, and papers that stand short of the boards."""
    rng = np.random.default_rng(seed)
    bow = rng.uniform(.0008, .0028)

    def bend(p):
        q = p.copy()
        away = 1-np.clip((p[:, 2]+d/2)/d, 0, 1)
        q[:, 0] += np.sign(p[:, 0])*(bow*np.sin(np.clip(p[:, 1]/h, 0, 1)*pi)+.0040*away**2)*(abs(p[:, 0]) > w*.3)
        q[:, 0] -= np.sign(p[:, 0])*.0012*np.exp(-((p[:, 2]-d/2+.0270)/.0030)**2)*(abs(p[:, 0]) > w*.4)
        q[:, 2] += .0016*np.sin(np.clip(p[:, 1]/h, 0, 1)*pi)*(p[:, 2] > d*.4)
        return q
    parts = [box(w, h, .0036, .0015, cut=(0, 3, 0), skip="Z").move(0, h/2, d/2-.0018)]
    for s in (-1, 1): parts.append(box(.0028, h-.001, d-.004, .0011, cut=(0, 2, [-.05, d/2-.031, d/2-.027, d/2-.023]), skip="x" if s < 0 else "X").move(s*(w/2-.0014), h/2, -.0022))
    fx.add(stock, place(join(parts).warp(bend).shade(dirt(int(seed)+300, .14, .20, .035, .0))))
    # The boards are lined with grey paper, which shows above the leaves.
    u0, v0, uw, vh = cell("sheet")
    for s, p in [(s, [[s*(w/2-.0031), y, z] for y, z in ((h-.040, -d/2+.004), (h-.040, d/2-.004), (h-.0020, d/2-.004), (h-.0020, -d/2+.004))]) for s in (-1, 1)]+[(0, [[x, y, d/2-.0042] for x, y in ((-w/2+.003, h-.040), (w/2-.003, h-.040), (w/2-.003, h-.0020), (-w/2+.003, h-.0020))])]:
        lining = Mesh(p, np.tile([-s, 0, 0] if s else [0, 0, -1.], (4, 1)), [(0, 1, 2), (0, 2, 3)], 1., [(u0+uw*.1, v0+vh*.2), (u0+uw*.9, v0+vh*.2), (u0+uw*.9, v0+vh*.3), (u0+uw*.1, v0+vh*.3)])
        fx.add("papers", place(lining.warp(bend).shade((.60, .59, .55))))
    block = box(w-.0120, h-.034, d-.030, .001, skip="Yz")
    fx.add("papers", place(wrap(block.move(0, h/2-.010, -.004), "leaves", (rng.uniform(0, 200), 0), 1500)))
    for s in (-1, 1): fx.add("tinned", place(plate([(-.0100, 0), (.0100, 0), (.0100, .0052), (-.0100, .0052)], .0012, .0003).turn("y", 90*s).move(s*(w/2+.0002), .0006, d/2-.013).kept(.2)))
    lw, lh = min(.0480, w-.010), .1300
    lift = rng.uniform(0, .008)
    slip = sheet(lambda u, v: ((u-.5)*lw, (v-.5)*lh, .0005+lift*np.maximum(0, (1-v)-.80)*5*u), 2, 4, cell(f"spine_{label}"), thick=.0003, back=False, rim=.3).shade(rng.uniform(.82, .98))
    fx.add("papers", place(slip.turn("z", rng.uniform(-1.6, 1.6)).move(rng.uniform(-.002, .002), h*.640, d/2).warp(bend)))
    ring = lathe([(.0102, -.001), (.0112, .0016), (.0128, .0014), (.0136, 0)], 14, .0002, axis="z").kept(.35)
    fx.add("rivets", place(ring.shade(.85).move(0, h*.235, d/2+.0008)))
    fx.add("seal", place(hole(.0106).move(0, h*.235, d/2+.0012)))


def row_of_binders(name, at, yaw, y, z, start, plan):
    """Lever-arch files on a shelf without ends: each one stands on its own edge and leans on
    the last. Plan lists width, height, lean in degrees, cloth, label and how far it was pushed in."""
    fx = Fixture(name, at, yaw)
    x, last = start, None
    for k, (w, h, lean, cloth, label, back) in enumerate(plan):
        t = np.radians(lean)
        if last is not None:
            lx, lw, lh, l = last
            touch = min(h*cos(t), lh*cos(l))
            x = lx+lw*cos(l)-(touch-lw*sin(l))*np.tan(l)+touch*np.tan(t)+.0012
        def place(m, x=x, w=w, lean=lean, back=back, k=k):
            return m.turn("y", (-1.4, .8, 2.1, -.6, 1.2, -2.2, .5)[k % 7]).move(w/2, 0, 0).turn("z", lean).move(x, y, z+back)
        lever_file(fx, w, h, .259, cloth, label, 700+13*k+len(name), place)
        last = (x, w, h, t)
    return fx


def cartons():
    """On the files: cartons and closed years, put down in passing and never taken away."""
    top = lambda key, tall, at, yaw: (lambda m: m.turn("y", yaw).move(at[0], tall-.0010, at[1]))
    fx = Fixture("on_grey", *STACKS["grey"])
    record_box(fx, 811, "front_0", 14, top("grey", TALL, (.009, .325), -5.), (.004, -.003), .003)
    fx = Fixture("on_rack", (-3.66, 0, 2.446), 90)
    record_box(fx, 853, "front_0", 19, lambda m: m.turn("y", 8.).move(.107, 1.2470, .332), (.003, .005), .003)
    fx = Fixture("on_brown", *STACKS["brown"])
    record_box(fx, 823, "front_1", 12, top("brown", TALL+.006, (.020, .351), 5.), (-.005, .004), .0095, hold=True)
    record_box(fx, 837, "front_0", 13, lambda m: m.turn("x", 1.3).turn("z", -.7).turn("y", -8.).move(-.032, TALL+.3135, .311), (.007, .0), .002, tape=False)
    cloths = ("binder_black", "binder_wine", "binder_green")
    sizes = (.061, .072, .057, .069, .067, .056, .071)
    row_of_binders("on_green", *STACKS["green"], TALL-.0095, .401, -.252, [
        (sizes[i], .322+cos(i*4.51)*.019, (.4, -.2, 2.2, 3.9, 4.3, 6.8, 7.4)[i], cloths[i % 3], i, (.0, .012, -.022, .006, -.010, .024, -.016)[i]) for i in range(7)])


COUNTER = ((-2.553, 0, 3.976), 180)


def counter_files():
    """Six closed months on the counter, the last of them pulled and pushed back in a hurry."""
    cloths = ("binder_black", "binder_wine", "binder_green")
    sizes = (.061, .072, .057, .069, .067, .056)
    return row_of_binders("on_counter", *COUNTER, .9180, .213, -.318, [
        (sizes[i], .322+cos(i*4.51)*.019, (.2, .5, -.3, 1.6, 5.2, 5.9)[i], cloths[i % 3], i, (.0, -.014, .010, .026, -.006, .017)[i]) for i in range(6)])


def signboard():
    """County enamel over the files, bowed between its four screws."""
    fx = Fixture("sign", (2.201, 2.438, 3.981), 180)
    w, h = 1.829, .278
    wave = lumps(881, .5)
    f = lambda m: m.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], (.004*np.cos(p[:, 0]/w*pi*3)+.0016*wave(p))*smooth(-.012, .012, p[:, 2])], 1)).turn("z", -.35)
    rim = [(0, -.014), (0, .0105, .002), (.0045, .0150, .003), (.0215, .0136, .002), (.0235, .0096)]
    fx.add("iron", f(mitred(rim, [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.0016, cuts=12).shade(dirt(882, .2, .3))))
    fx.add("papers", f(sheet(lambda u, v: ((u-.5)*1.800, (v-.5)*.249, .0100+0*u), 16, 3, cell("district"), back=False)))
    fix(fx, "nickel", [(x, y) for x in (-.880, .880) for y in (-.104, .104)], .0146, .0062, 883)
    return fx


# --- In the drawers -----------------------------------------------------

def folders(name, stack, archived, open=.36):
    """What stands in the two drawers that open: manila folders packed against the back,
    their tabs in three positions, thumbed soft along the top."""
    (x0, _, z0), yaw = STACKS[stack]
    fx = Fixture(name, (x0, FIRST+PITCH*MOVES, z0), yaw, open)
    rng = np.random.default_rng(901+archived)
    fx.add(stack, lay(box(.5630, .0030, .4900, .0010).move(0, -.1500, .381).shade(.6), (.4, .2)))
    for s in (-1, 1):
        fx.add(stack, lay(box(.0024, .2150, .4900, .0010).move(s*.2810, -.0440, .365), (.4, .2)))
        fx.add("nickel", box(.0050, .0100, .4320, .0014).move(s*.2720, .0640, .381), box(.0100, .0300, .4580, .0020).move(s*.2850, -.0970, .318))
    for j in range(15):
        z = .571-j*.018-(.225 if archived and j >= 3 else 0)
        y = .010*sin(4.1*j)-.010
        wide, tall = .500, .232
        lean = -6.5+3.2*cos(j*3.205)+(-9 if archived and 3 <= j < 6 else 0)
        bow, slack = rng.uniform(-.004, .004), rng.uniform(.0, .006)
        tone = rng.uniform(.74, 1.)*np.array([1., rng.uniform(.95, 1.), rng.uniform(.86, 1.)])
        place = lambda m: m.turn("x", lean, (0, -.125, 0)).turn("y", .52*sin(j*4.1)).move(rng_x, y, z)
        rng_x = rng.uniform(-.006, .006)
        leaf = lambda tall, front, name, k=1.: sheet(lambda u, v: ((u-.5)*wide*k, -.125+v*tall, front+bow*np.sin(u*pi)*v+slack*v*v*(front > 0)), 5, 3, cell(name), back=True, thick=.0006, rim=.2, part=(.02, .02, .96, .9)).shade(tone)
        fx.add("papers", place(leaf(tall, -.0035, "folder")), place(leaf(tall-.013, .0035, "folder")))
        for k in range(int(rng.integers(1, 4))):
            fx.add("papers", place(leaf(tall-.004+rng.uniform(-.006, .007), -.0020+.0014*k, ("sheet", "page_a", "page_b")[(j+k) % 3], .955).shade((1.08, 1.06, 1.0))))
        # The tab stands on the rear flap. Its insert is what the old drawers' cards say.
        at = .068*(j % 6-3)
        fx.add("papers", place(sheet(lambda u, v: (at+(u-.5)*(.112-.012*v), -.125+tall-.002+v*.026, -.0032+bow*np.sin((at/wide+.5)*pi)+0*u), 2, 1, cell(f"tab_{8+j % 4 if archived else j % 8}"), thick=.0006, rim=.3).shade(tone)))
    if archived:
        # The relief register lies on the first folders, where it was put down in a hurry.
        f = lumps(955, .12)
        page = sheet(lambda u, v: ((u-.5)*.445, (v-.5)*.171, .0040+.0050*(2*abs(u-.5))**3*(1-v)+.0009*f(np.stack([(u-.5)*.445, (v-.5)*.171, 0*u], -1))), 10, 6, cell("register"), thick=.0006)
        under = sheet(lambda u, v: ((u-.5)*.452, (v-.5)*.176, .0015+0*u), 2, 2, cell("folder"), thick=.0010)
        for m in (page, under):
            m.least = .8
            fx.add("papers", m.turn("x", -70.3).turn("y", -2.).move(.006, .133, .409))
    return fx


# --- Power, alarm and light switches ------------------------------------

def pipe(fx, stock, x, y0, y1, z, r, seed, n=11):
    """Thin-wall conduit, bent by hand, so it is never quite straight."""
    f = lumps(seed, .55)
    ys = np.linspace(y0, y1, max(2, int(abs(y1-y0)/.22)+1))
    w = f(np.stack([ys, 0*ys+seed, 0*ys], 1))*.0035
    path = np.stack([x+w, ys, z+.6*w], 1)
    fx.add(stock, tube(path, r, n=n, e=.92).shade(dirt(seed+1, .2, .22, .2, y0)))


def collar(fx, stock, x, y, z, r, tall, seed=0, hexed=False):
    line = [(r*.78, -tall/2), (r, -tall/2), (r, tall/2), (r*.78, tall/2)]
    m = lathe(line, 6 if hexed else 12, .0012, seg=1).kept(.3)
    fx.add(stock, m.turn("y", seed*23.).move(x, y, z))


def breakers():
    """Panelboard of 1961: folded box, stoved door, a bakelite deck with the knife switch, and
    the conduits that were added whenever somebody needed another line."""
    fx = Fixture("breaker", (3.7, 1.4, 2.64), -90)
    for i in range(3):
        x = -.124+.111*i
        top = "iron" if i == 1 else "zinc"
        pipe(fx, top, x, .350, 1.452, .058, .0205, 1010+i)
        collar(fx, "zinc", x, .362, .058, .0300, .0090, i, True)
        collar(fx, "zinc", x, (.917, .985, .860)[i], .058, .0262, .0520, i)
        fix(fx, "nickel", [(x, (.917, .985, .860)[i]+.0120*t) for t in (-1, 1)], .0838, .0036, 1020+i)
        pipe(fx, ("zinc", "zinc", "iron")[i], x, -.352, -.834, .060, .0165, 1030+i, 10)
        collar(fx, "zinc", x, -.362, .060, .0250, .0085, i+3, True)
        collar(fx, "zinc", x, -.826, .060, .0250, .0085, i+4, True)
    # One-hole straps, no two at the same height.
    for x, y, r, z in ((-.124, .572, .0205, .058), (-.013, .604, .0205, .058), (.098, .551, .0205, .058), (-.124, 1.214, .0205, .058), (.098, 1.236, .0205, .058), (-.013, -.602, .0165, .060), (.098, -.571, .0165, .060)):
        a = np.linspace(-.1, pi+.1, 9)
        band = [(x+(r+.0016)*cos(t), y, z+(r+.0016)*sin(t)) for t in a]+[(x-r-.0030, y, .0040), (x-r-.0290, y, .0040)]
        fx.add("zinc", tube(band, .0011, .0085, 6, up=(0, 1, 0), power=.6, e=.6))
        fix(fx, "nickel", [(x-r-.0180, y)], .0052, .0052, int(1100+900*x+90*y))

    a, b = .2465, .3515
    wave = lumps(1041, .30)
    bent = lambda p: p+np.stack([.0010*wave(p), 0*p[:, 0], 0*p[:, 0]], 1)
    fx.add("panel", lay(box(2*a, 2*b, .1440, .0030, seg=2, cut=(0, (-.2, .1), 0), skip="Z").warp(bent).move(0, 0, .0745).shade(dirt(1042, .25, .20)), (.45, .5)))
    # Door: a pan with a rolled rim, hung on the left, sprung at its lower free corner.
    c, d = .2380, .3390
    door = box(2*c, 2*d, .0190, .0050, seg=2, inner=.003, skip="Z", cut=(lines(c, .010, .030, .036)+[-.12, -.04, .04, .12], lines(d, .010, .030, .036)+[-.24, -.12, 0, .12, .24], 0))

    def pressed(p):
        q = p.copy()
        face = smooth(.002, .009, p[:, 2])
        inside = np.minimum(c-abs(p[:, 0]), d-abs(p[:, 1]))
        q[:, 2] += face*(.0024*smooth(.030, .036, inside)+.0006*wave(p*2.))
        for at, r, deep in (((.150, -.292), .034, .0044), ((-.196, .200), .022, .0026)): q[:, 2] -= face*deep*bump(p*[1, 1, 0], (*at, 0), r)
        q[:, 2] += .0060*smooth(.02, c, p[:, 0])*smooth(-.05, -d, p[:, 1])
        return q
    door = door.warp(pressed)
    rough = lumps(1043, .06)
    hands = np.maximum(bump(door.p*[1, .8, 0], (.214, -.010, 0), .085), .8*bump(door.p*[.8, 1, 0], (-.06, -.196, 0), .080))
    door.e = door.e*(1-.66*hands*smooth(-.7, .6, rough(door.p)))
    door = lay(door.shade(dirt(1044, .20, .17)).move(0, 0, .1620), (.299, .80))
    door.grease = np.clip(1.1*bump(door.p*[1, .7, 0], (.212, -.012, 0), .100)+.7*bump(door.p*[.7, 1, 0], (-.06, -.20, 0), .10), 0, 1)
    door.least, door.whole = .62, True
    fx.add("panel", door)
    fx.add("seal", box(2*c-.006, 2*d-.006, .010, .001).move(0, 0, .1470))
    for y in (-.2300, .2360): fx.add("zinc", knuckle(.0058, .0250, 3, 9).move(-c-.0040, y, .1580))
    # Budget latch: a plate, a lifted ring, and the scratches of keys round it.
    fx.add("nickel", plate(rounded(.0300, .0560, .0050, 3), .0026, .0008).kept(.2).move(.2140, .0060, .1735))
    ring = [(.0098*cos(t), .0125*sin(t)-.0110, .0050+.0020*sin(t)) for t in np.linspace(0, 2*pi, 13)[:-1]]
    fx.add("nickel", tube(ring, .0016, n=6, closed=True, e=.3).move(.2140, .0060, .1755))
    fix(fx, "nickel", [(x, y) for x in (-.2020, .2020) for y in (-.2970, .2970)], .1722, .0052, 1045)

    # The deck. Its edges have gone brown where hands slide past the switch.
    deck = box(.3670, .3540, .0170, .0030, seg=2, skip="Z", cut=(lines(.1835, .006, .02), lines(.177, .006, .02), 0)).move(0, .0140, .1790)
    deck.grease = .8*bump(deck.p*[1, 1, 0], (-.06, -.01, 0), .10)
    fx.add("bakelite", deck)
    fix(fx, "brass", [(x, .0140+y) for x in (-.1700, .1700) for y in (-.1630, .1630)], .1875, .0046, 1046)
    for k in (-1, 1):
        x = -.0590+.0640*k
        fx.add("seal", box(.0150, .1180, .0010, .0002).shade(.2).move(x, 0, .1878))
        for s in (-1, 1):
            # Copper jaws that the blades spring into.
            fx.add("brass", box(.0024, .0420, .0170, .0007).move(x+s*.0098, .0480, .1950), box(.0024, .0300, .0140, .0007).move(x+s*.0098, -.0420, .1935))
        fx.add("brass", box(.0300, .0180, .0040, .0010).move(x, .0770, .1890), box(.0300, .0180, .0040, .0010).move(x, -.0650, .1890))
        fix(fx, "brass", [(x, .0770), (x, -.0650)], .1908, .0044, 1050+k)
    for j in range(4):
        y = .114-.071*j
        bezel = [(.0125, .0010), (.0142, .0090), (.0175, .0100, .001), (.0205, .0060, .001), (.0225, 0)]
        fx.add("nickel", lathe(bezel, 16, .0006, axis="z").kept(.35).move(.1260, y, .1874))
        fx.add("seal", hole(.0140, 14, .4).move(.1260, y, .1882))
    # The lowest strip is riveted to the sprung corner, so its right end stands out.
    tilted = lambda m, name: m.turn("y", -.72, (-.1475, 0, .1742)) if name == "panel_card" else m
    flat = lambda name, w, h, x, y, z, turn=0.: fx.add("papers", tilted(paste(sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, 0*u), 1, 1, back=False), name).turn("z", turn).move(x, y, z), name))
    for name, w, h, x, y, z, turn, thick in (("breaker", .329, .093, 0, .267, .1742, .4, .0016), ("panel_card", .295, .061, 0, -.241, .1742, -.7, .0012),
                                              ("feed_1", .178, .041, -.058, -.120, .1876, .8, .0020), ("feed_0", .178, .035, -.058, .125, .1876, -.5, .0020)):
        fx.add("iron" if name == "breaker" else "bakelite" if name.startswith("feed") else "zinc", tilted(plate(rounded(w, h, .003, 2), thick, .0005).turn("z", turn).move(x, y, z), name))
        flat(name, w-.002, h-.002, x, y, z+thick+.0003, turn)
    fix(fx, "nickel", [(x, .267) for x in (-.1560, .1560)], .1760, .0036, 1060)

    # Junction box beside it, and the sign that somebody screwed to its cover.
    fx.add("zinc", lathe([(.0165, -.0330), (.0165, .0330)], 10, .0005, axis="x").move(.2790, .0900, .0700))
    for x in (.2530, .3050): fx.add("zinc", lathe([(.0170, -.0040), (.0250, -.0040), (.0250, .0040), (.0170, .0040)], 6, .0010, axis="x").kept(.3).move(x, .0900, .0700))
    fx.add("iron", lay(box(.2360, .3080, .1140, .0040, seg=2, skip="Z", cut=(0, (-.08, .06), 0)).move(.4290, .0930, .0580).shade(dirt(1061, .25, .26)), (.5, .1)))
    # A corner of the plate has been levered up and pushed back.
    lifted = lambda x, y: .0050*smooth(.05, .14, y)*smooth(.02, .11, x)
    m = box(.2220, .2930, .0024, .0008, skip="Z", cut=(7, 7, 0)).warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], lifted(p[:, 0], p[:, 1])], 1))
    fx.add("zinc", m.turn("z", -.8).move(.4290, .0930, .1163))
    face = sheet(lambda u, v: ((u-.5)*.2150, (v-.5)*.2860, .0016+lifted((u-.5)*.2150, (v-.5)*.2860)), 7, 7, cell("supply"), back=False)
    face.least = .85
    fx.add("papers", face.turn("z", -.8).move(.4290, .0930, .1163))
    fix(fx, "nickel", [(.4290+x, .0930+y) for x in (-.1000, .1000) for y in (-.1350, .1350)], .1178, .0044, 1062)

    # Pull box near the floor, its cover on three screws out of four.
    fx.add("zinc", lay(box(.3920, .2230, .1240, .0030, seg=1, skip="Z").move(0, -.9450, .0640).shade(dirt(1063, .3, .26)), (.4, .8)))
    cover = plate(rounded(.3860, .2170, .0040, 2), .0030, .0010).turn("z", .5).turn("x", -.8).move(0, -.9460, .1275)
    cover.e = cover.e*(1-.5*bump(cover.p*[1, 1, 0], (.13, -1.02, 0), .07))
    fx.add("panel", lay(cover.shade(dirt(1064, .25, .18)), (.273, 1.0)))
    fix(fx, "nickel", [(x, y) for x, y in ((-.1470, -.9420), (.1470, -.9420), (-.1470, -1.0280))], .1322, .0058, 1065)
    fx.add("seal", hole(.0040, 8).move(.1470, -1.0280, .1318))
    fx.add("bakelite", plate(rounded(.1300, .0370, .0030, 2), .0020, .0006).turn("z", 1.6).move(0, -.8860, .1312))
    flat("feed_2", .128, .035, 0, -.8860, .1335, 1.6)

    beacon(fx)

    # The knife switch itself: two blades and a turned bar, black at the ends and bright in the middle.
    trip = Fixture("trip", (3.7-.192, 1.4, 2.64-.059), -90)
    for k in (-1, 1):
        blade = box(.0060, .0230, .1290, .0016, cut=(0, 0, (-.02, .03))).move(.0640*k, 0, .0560)
        blade.e = blade.e*(1-.5*smooth(.02, .10, blade.p[:, 2]))
        trip.add("brass", blade)
        trip.add("nickel", lathe([(.0045, -.0110), (.0100, -.0110), (.0100, .0110), (.0045, .0110)], 9, .0010, axis="x").kept(.3).move(.0640*k, 0, .1180))
    bar = [(0, -.0905), (.0215, -.0905, .004), (.0270, -.0780, .008), (.0285, -.0400, .02), (.0292, 0, .02), (.0285, .0400, .02), (.0270, .0780, .008), (.0215, .0905, .004), (0, .0905)]
    m = lathe(bar, 18, .0030, seg=2, axis="x")
    grip = lumps(1070, .045)
    m.e = np.minimum(m.e, 1-.62*bump(m.p*[.55, 0, 0], (.004, 0, 0), .040)*smooth(-.8, .5, grip(m.p)))
    m.grease = .35*smooth(.010, .070, abs(m.p[:, 0]))
    trip.add("signal", m.move(0, 0, .1270))
    return fx


def beacon(fx):
    """Emergency lens over the panel: cast base, ribbed glass, and a cage that lost one bar's paint."""
    Y, Z = .773, .103
    fx.add("iron", lay(box(.2850, .1720, .0980, .0120, seg=3, cut=((-.08, .08), 0, 0)).move(0, Y, Z-.050).shade(dirt(1080, .25, .3)), (.4, .1)))
    collar(fx, "zinc", -.0900, Y-.092, .058, .0260, .0120, 1, True)
    flange = [(.0700, .0030), (.0760, .0090, .002), (.0860, .0080, .002), (.0905, 0)]
    fx.add("nickel", lathe(flange, 26, .0012, axis="z").kept(.4).move(0, Y, Z-.002))
    fix(fx, "nickel", [(x, Y+y) for x in (-.1200, .1200) for y in (-.0620, .0620)], Z-.001, .0062, 1081)
    glass = [(.0690, 0)]
    for k in range(6): glass += [(.0705-.0012*k, .0090+.0160*k, .001), (.0665-.0014*k, .0170+.0160*k, .001)]
    glass += [(.0540, .1120, .008), (.0300, .1230, .010), (0, .1255)]
    fx.add("ruby", lathe(glass, 24, .0015, axis="z").move(0, Y, Z+.004))
    for x in (-.0580, -.0290, 0, .0290, .0580):
        up = (.0830**2-x*x)**.5
        wire = [(x, Y-up, Z+.004), (x*1.02, Y-up*.99, Z+.060), (x*.90, Y-up*.70, Z+.1180), (x*.80, Y, Z+.1360), (x*.90, Y+up*.70, Z+.1180), (x*1.02, Y+up*.99, Z+.060), (x, Y+up, Z+.004)]
        fx.add("nickel", tube(curve(wire, 2), .0024, n=6, e=.55))
    for z, r in ((.0420, .0855), (.0880, .0790)):
        fx.add("nickel", tube([(r*cos(t), Y+r*sin(t), Z+z) for t in np.linspace(0, 2*pi, 25)[:-1]], .0022, n=5, closed=True, e=.55))


def exit_unit():
    """Self-contained emergency unit of the seventies over the inner doorway: battery box, lit
    legend, and a sealed beam on a swivel at each end. The legend and the lamps are the station's."""
    fx = Fixture("exit", (0, 2.56, 3.885), 180)
    fx.add("iron", lay(box(.8570, .1190, .0430, .0030, seg=1, skip="z").move(0, .0100, -.0910).shade(dirt(1101, .2, .3)), (.4, .3)))
    a, b = .2925, .1255
    wave = lumps(1102, .2)
    body = box(2*a, 2*b, .0920, .0080, seg=2, skip="Z", cut=(lines(a, .012)+[-.15, 0, .15], lines(b, .012), 0))
    fx.add("cream", lay(body.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0008*wave(p)], 1)).move(0, 0, -.0010).shade(dirt(1103, .24, .26)), (.42, .55)))
    rim = [(-.0130, .0000), (-.0118, .0052, .0014), (-.0040, .0072, .0018), (.0016, .0044, .0012), (.0020, 0)]
    fx.add("nickel", mitred(rim, [(-.2760, -.1060), (.2760, -.1060), (.2760, .1060), (-.2760, .1060)], r=.0009, cuts=5).kept(.2).move(0, 0, .0450))
    fix(fx, "nickel", [(s*.2800, t*.1130) for s in (-1, 1) for t in (-1, 1)], .0466, .0040, 1104)
    for s in (-1, 1):
        for i in range(5): fx.add("seal", box(.0010, .0030, .0500, .0003).shade(.4).move(s*(a+.0002), -.034+.013*i, -.004))
        # Swivel, bracket and lamp housing. The left one has slipped and looks lower.
        droop = 13.5 if s > 0 else 19.
        at = (s*.369, .021, -.021)
        aim = lambda m, s=s, droop=droop, at=at: m.turn("x", droop).turn("y", s*13.+(2. if s < 0 else 0)).move(*at)
        fx.add("zinc", lathe([(.0100, -.0300), (.0100, .0300)], 9, .0010, axis="x").kept(.4).move(s*.3180, .0210, -.0300))
        shell = [(0, -.0560), (.0360, -.0540, .010), (.0600, -.0380, .014), (.0725, -.0060, .010), (.0745, .0420, .002), (.0790, .0440, .001), (.0800, .0560, .002), (.0755, .0600, .0014), (.0660, .0560)]
        fx.add("cream", aim(lathe(shell, 22, .0010, axis="z").shade(dirt(1105+s, .2, .3))))
        fx.add("nickel", aim(lathe([(.0600, .0560), (.0655, .0612, .001), (.0720, .0600, .001)], 22, .0006, axis="z").kept(.35)))
        fx.add("ruby", aim(lathe([(.0430, .0668), (.0540, .0630, 0), (.0610, .0580, 0)], 26, 0, axis="z")))
        fx.add("safety", aim(lathe([(0, .0705), (.0200, .0698, 0), (.0350, .0682, 0), (.0430, .0668)], 26, 0, axis="z")))
        for k in range(3):
            t = 2*pi*k/3+.5
            fx.add("nickel", aim(rivet(.0040, .0030).move(.0715*cos(t), .0715*sin(t), .0600)))
    # Its lead goes up through the ceiling in a short bent conduit.
    lead = curve([(.2050, .1200, -.0600), (.2060, .1700, -.0600), (.2100, .2300, -.0640), (.2100, .2920, -.0640)], 3)
    fx.add("zinc", tube(lead, .0098, n=9, e=.9))
    collar(fx, "zinc", .2050, .1310, -.0600, .0160, .0100, 2, True)
    return fx


def switch():
    """Light switch by the doorway. Thirty-six years of hands that felt for it in the dark."""
    fx = Fixture("switch", (-1.20, 1.30, 3.976), 180)
    w, h = .1140, .1540
    m = box(w, h, .0090, .0042, seg=3, skip="Z", cut=(18, 24, 0)).move(0, 0, .0165)
    m = m.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0012*np.cos(np.clip(p[:, 0]/w*2, -1, 1)*pi/2)*np.cos(np.clip(p[:, 1]/h*2, -1, 1)*pi/2)], 1))
    # Fingers land above and beside the lever and slide on to it. Each print is an oval, most of them
    # towards the doorway, because that is where the hand comes from.
    rng = np.random.default_rng(1203)
    held = np.zeros(len(m.p))
    for k in range(26):
        a, r = rng.normal(pi-.5, 1.1), .018+abs(rng.normal(0, .017))
        x, y, t = r*np.cos(a), r*np.sin(a)*.9-.004, a+rng.normal(0, .5)
        u, v = (m.p[:, 0]-x)*np.cos(t)+(m.p[:, 1]-y)*np.sin(t), (m.p[:, 1]-y)*np.cos(t)-(m.p[:, 0]-x)*np.sin(t)
        held += rng.uniform(.10, .30)*np.exp(-(u/.0105)**2-(v/.0070)**2)
    about = np.exp(-((m.p[:, 0]+.010)/.040)**2-((m.p[:, 1]+.006)/.050)**2)
    m.grease = np.clip(3.4*held*(.7+.4*lumps(1201, .03)(m.p))+.44*about, 0, 1)
    m.least = .72
    fx.add("ivory", m)
    fx.add("ivory", box(w-.012, h-.012, .0350, .001, skip="Z").move(0, 0, -.0060).shade(.5))
    fix(fx, "brass", [(0, -.0550), (0, .0550)], .0218, .0052, 1202)
    boss = [(.0125, .0070), (.0165, .0076, .001), (.0205, .0040, .0012), (.0225, 0)]
    fx.add("brass", lathe(boss, 24, .0006, axis="z").kept(.3).move(0, 0, .0216))
    fx.add("seal", hole(.0135, 16).move(0, 0, .0230))
    # A box on the plaster is fed by a pipe on the plaster. Two straps hold it.
    pipe(fx, "zinc", 0, .0740, 1.5520, -.0100, .0092, 1204, 9)
    collar(fx, "zinc", 0, .0835, -.0100, .0150, .0100, 1, True)
    for y in (.4700, 1.2100):
        fx.add("zinc", plate(rounded(.0520, .0140, .0050), .0012, .0004).kept(.4).move(0, y, -.0204))
        collar(fx, "zinc", 0, y, -.0100, .0106, .0140, 2)
        fix(fx, "nickel", [(-.0190, y), (.0190, y)], -.0190, .0036, 1205+int(10*y))
    lever = Fixture("toggle", (-1.20, 1.30, 3.976-.024), 180)
    stem = [(.0052, -.0040), (.0050, .0080), (.0070, .0260, .004), (.0080, .0330, .003), (.0050, .0385, .003), (0, .0395)]
    m = lathe(stem, 14, .0012, seg=2, axis="z")
    m.grease = .8*smooth(.010, .034, m.p[:, 2])
    lever.add("ivory", m)
    return fx


# --- Boards and papers on the walls -------------------------------------

def tack(fx, x, y, z, stock="brass", seed=1):
    """Brass drawing pin, or one of the coloured push pins with a waist."""
    if stock == "brass":
        fx.add("brass", lathe([(.0056, -.0002), (.0058, .0008), (.0036, .0022), (0, .0028)], 10, .0002, axis="z").kept(.3).turn("x", (seed*37) % 13-6).move(x, y, z))
        return
    lean = ((seed*53) % 17-8, (seed*29) % 17-8)
    aim = lambda m: m.turn("x", lean[0]-6).turn("y", lean[1]).move(x, y, z)
    fx.add(stock, aim(lathe([(.0050, .0050), (.0054, .0062, .0006), (.0032, .0082, .001), (.0028, .0120, .001), (.0046, .0148, .001), (.0042, .0164, .0008), (0, .0168)], 9, .0005, axis="z")))
    fx.add("nickel", aim(tube([(0, 0, -.002), (0, 0, .0054)], .0006, n=4, e=.5)))


def curled(w, h, name, seed, foot=.030, left=.0, right=.4, belly=.004, lift=.0012, nu=9, nv=11, part=(0, 0, 1, 1), low=.55):
    """Paper that has hung by its top edge through damp winters. The foot rolls away from
    the wall, one corner more than the other, and the sheet never lies quite flat."""
    f, g = lumps(seed, max(w, h)*.8), lumps(seed+1, max(w, h)*.33)

    def shape(u, v):
        x, y = (u-.5)*w, (v-.5)*h
        down = np.clip((low-v)/low, 0, 1)
        across = .55+left*np.clip(1-2.2*u, 0, 1)**1.5+right*np.clip(2.2*u-1.2, 0, 1)**1.5
        roll = foot*down**2.1*across
        q = np.stack([x, y, 0*x], -1)
        wave = belly*np.sin(np.clip(1-v, 0, 1)*pi)*(.7+.5*f(q*1.3))+.0011*g(q)*(.3+down)
        ears = .22*foot*(np.clip(1-u/.16, 0, 1)**2+np.clip((u-.84)/.16, 0, 1)**2)*np.clip((v-.80)/.2, 0, 1)
        return x, y+.30*roll*down, lift+np.maximum(roll+wave+ears, 0)
    if isinstance(name, str): return sheet(shape, nu, nv, cell(name), thick=.0004, rim=.6)
    # A print kept on a sheet of its own: name gives its cell as shares of that sheet.
    return sheet(shape, nu, nv, name, thick=.0004, rim=.6)


def corked(w, h, seed, side=.26, fine=5):
    """Cork laid edge to edge from one seamless sheet, about the middle of the board."""
    rng = np.random.default_rng(seed)
    x0, y0 = -rng.uniform(.1, .9, 2)*side
    spans = lambda start, long: [(max(a, 0), min(a+side, long), a) for a in np.arange(start, long, side) if min(a+side, long)-max(a, 0) > .0004]
    parts = []
    for a0, a1, a in spans(x0, w):
        for b0, b1, b in spans(y0, h):
            n = [max(1, int(np.ceil(fine*k/side))) for k in (a1-a0, b1-b0)]
            parts.append(sheet(lambda u, v: (a0+u*(a1-a0)-w/2, b0+v*(b1-b0)-h/2, 0*u), *n, cell("cork"), back=False, part=((a0-a)/side, (b0-b)/side, (a1-a0)/side, (b1-b0)/side)))
    return join(parts)


def frame_of(fx, stock, w, h, section, seed, tone=1., cuts=9):
    """Mitred moulding round an opening w by h. The joints have opened a hair."""
    m = mitred(section, [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.0016, seg=2, inner=.004, joint=.0004, cuts=cuts)
    f = lumps(seed, .10)
    m.e = np.maximum(m.e, np.clip(.45+.5*f(m.p), .05, .95))
    # Grain follows each rail: lay the two pairs of sides apart.
    fx.add(stock, *[grained(part, k, seed).shade(tone) for part, k in apart(m)])


def apart(mesh):
    """Split a frame into its lying and its standing rails."""
    n = len(mesh.p)//4
    out = []
    for k in range(4):
        keep = (mesh.t >= k*n).all(1) & (mesh.t < (k+1)*n).all(1)
        m = Mesh(mesh.p[k*n:(k+1)*n], mesh.n[k*n:(k+1)*n], np.zeros((0, 3), int), mesh.e[k*n:(k+1)*n], None, mesh.tone[k*n:(k+1)*n])
        m.t = mesh.t[keep]-k*n
        out.append((m, "x" if k % 2 == 0 else "y"))
    return out


def grained(mesh, axis, seed):
    return lay(mesh, ((seed*.317) % 1.6, (seed*.173) % .4), axis)


def map_board():
    """Route board: fir frame gone dark, cork showing round the sheet, a salvaged picture lamp,
    and the ledge where the grease pencils end up."""
    fx = Fixture("map_board", (3.7, 1.6, .40), -90)
    w, h = 2.436, 1.648
    section_ = [(-.0060, .0600), (-.0060, .0980, .002), (.0020, .1090, .004), (.0200, .1150, .008), (.0360, .1090, .008), (.0440, .0930, .003), (.0440, .0360)]
    frame_of(fx, "varnish", w, h, section_, 1301, cuts=14)
    fx.add("seal", box(w+.05, h+.05, .040, .001, skip="Z").move(0, 0, .0560))
    # Only a hand's breadth of cork shows round the sheet.
    for s in (-1, 1):
        fx.add("papers", corked(w, .12, 1303+s, fine=2).move(0, s*(h/2-.06), .0880), corked(.12, h-.24, 1306+s, fine=2).move(s*(w/2-.06), 0, .0880))
    for s in (-1, 1):
        for t in (-1, 1): fix(fx, "brass", [(s*1.2370, t*.6900)], .1144, .0062, 1310+3*s+t)
    # Title plate, screwed to the wall over the frame long before the lamp came.
    rim = plate(rounded(1.2200, .1120, .006, 3), .0030, .0012).warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0024*np.cos(p[:, 0]*5.2)], 1)).turn("z", .25).move(0, .9320, .0330)
    fx.add("iron", rim)
    face = sheet(lambda u, v: ((u-.5)*1.206, (v-.5)*.1010, .0034+.0024*np.cos((u-.5)*1.206*5.2)), 12, 1, cell("map_title"), back=False).turn("z", .25).move(0, .9320, .0330)
    fx.add("papers", face)
    fix(fx, "brass", [(x, .9320) for x in (-.5930, .5930)], .0370, .0050, 1320)
    # Picture lamp: a rolled trough on two bent arms, its enamel cooked brown over the tube.
    trough = [(.0540, -.0020), (.0560, .0180, .003), (.0440, .0390, .012), (.0180, .0520, .014), (-.0160, .0520, .014), (-.0430, .0390, .012), (-.0560, .0170, .003), (-.0560, -.0030)]
    shell = run(trough, -.674, .674, .0014, seg=2, ticks=(-.60, -.45, -.25, 0, .25, .45, .60), inner=.004).move(0, .9900, .3530)
    cooked = lumps(1331, .4)
    fx.add("green", lay(shell.shade(lambda p: 1-.30*smooth(.2, .9, cooked(p))*smooth(1.01, 1.04, p[:, 1])).shade(dirt(1332, .2, .3)), (.3, .6), "x"))
    inner = [(q[0]*.95, q[1]*.93) for q in reversed(trough)]
    fx.add("cream", run(inner, -.671, .671, .0010, seg=1, ticks=(-.4, 0, .4)).move(0, .9890, .3530).shade((.80, .72, .56)))
    ends = [(z, y) for z, y in ((.0540, -.0020), (.0550, .0180), (.0440, .0390), (.0180, .0520), (-.0160, .0520), (-.0430, .0390), (-.0550, .0170), (-.0560, -.0030))]
    for s in (-1, 1): fx.add("green", plate(ends, .0022, .0006).turn("y", 90*s).move(s*.6735, .9900, .3530) if s > 0 else plate([(-a, b) for a, b in ends], .0022, .0006).turn("y", -90).move(-.6735, .9900, .3530))
    for k in (-1, 1):
        arm = curve([(k*.5760, 1.0060, .0040), (k*.5760, 1.0100, .0600), (k*.5760, 1.0420, .1700), (k*.5760, 1.0560, .2700), (k*.5760, 1.0420, .3450)], 4)
        fx.add("brass", tube(arm, .0062, n=9, e=.8))
        fx.add("brass", lathe([(.0070, .0010), (.0230, .0010), (.0240, .0050, .001), (.0120, .0110, .002), (.0066, .0130)], 14, .0008, axis="z").kept(.4).move(k*.5760, 1.0060, .0010))
        fx.add("brass", lathe([(.0060, -.0060), (.0110, -.0040, .001), (.0110, .0060, .001), (.0050, .0110, .001), (0, .0115)], 10, .0008).kept(.35).move(k*.5760, 1.0430, .3450))
    # Flex from the lamp along the frame and down to the skirting.
    lead = curve([(.6300, 1.0300, .3300), (.6700, 1.0600, .2400), (.7600, 1.0300, .1200), (.9000, .9800, .0300), (1.1500, .9300, .0100), (1.3040, .8700, .0100), (1.3120, .4000, .0100), (1.3060, -.2000, .0100), (1.3140, -.7600, .0100), (1.3100, -1.2000, .0250)], 5)
    fx.add("seal", tube(lead, .0034, n=6, e=.9))
    for x, y in ((1.3118, .5200), (1.3066, -.1200), (1.3122, -.6600)): fx.add("nickel", box(.0110, .0052, .0040, .0010).move(x, y, .0140))
    # Ledge: a folded channel with a lip, dust and pencil ends in it.
    channel = [(.0000, .0600), (.0000, .1980, .002), (.0160, .2020, .002), (.0165, .1995), (.0030, .1965, .001), (.0026, .0620)]
    shelf = run(channel, -.970, .970, .0008, seg=1, ticks=(-.7, -.35, 0, .35, .7), inner=.003).move(0, -.8620, .0)
    fx.add("iron", lay(shelf.shade(dirt(1341, .2, .3)), (.2, .3), "x"))
    for n, (x, turn, wax) in enumerate(((.650, 4., "oxblood"), (.466, -7., "green"), (.300, 11., "seal"))):
        line = [(0, -.0740), (.0040, -.0740), (.0048, -.0730), (.0048, .0480), (.0052, .0490), (.0052, .0560)]
        aim = lambda m, x=x, turn=turn: m.turn("y", turn).move(x, -.8530, .1560)
        fx.add("fir", aim(lathe([(0, -.0740), (.0046, -.0735), (.0046, .0560), (0, .0560)], 6, .0004, axis="x")))
        fx.add(wax, aim(lathe([(.0047, .0300), (.0050, .0560), (.0034, .0680), (.0012, .0740), (0, .0742)], 7, .0004, axis="x")))
    rub = box(.1300, .0300, .0460, .0050, seg=2)
    fx.add("varnish", rub.turn("y", 6).move(-.540, -.8300, .1350))
    fx.add("felt", box(.1280, .0160, .0440, .0030, seg=1).turn("y", 6).move(-.540, -.8510, .1350))
    # Corners of the sheet are held by brass pins, one of them lost: the corner droops.
    for i, (x, y) in enumerate(((-1.158, .764), (1.160, .768), (1.156, -.762), (0, .772), (-1.160, .02), (1.162, -.03), (-.02, -.770))): tack(fx, x, y, .0935, "brass", i)

    f, g = lumps(1351, .9), lumps(1352, .30)

    def chart(u, v):
        x, y = (u-.5)*2.37, (v-.5)*1.58
        q = np.stack([x, y, 0*x], -1)
        inside = np.sin(u*pi)*np.sin(v*pi)
        fold = -.0016*np.exp(-(((u*4+.5) % 1-.5)/.02)**2)-.0014*np.exp(-(((v*3+.5) % 1-.5)/.02)**2)
        corner = .040*np.clip(1-np.hypot(u, v*.72)/.115, 0, 1)**1.7
        return x+.10*corner, y+.12*corner, .0922+np.maximum(.0042*inside*(1+f(q))+.0010*g(q)+fold*(1-corner*20).clip(0, 1), 0)+corner
    chart_ = Fixture("map_sheet", (3.7, 1.6, .40), -90)
    m = sheet(chart, [0, .03, .06, .10, .15, .23, .25, .27, .36, .48, .5, .52, .62, .73, .75, .77, .87, 1], [0, .04, .08, .13, .20, .31, .333, .355, .45, .55, .645, .667, .69, .80, .9, 1], (0, 0, 1, 1), back=False)
    chart_.add("sheet", m)
    return fx


def wall_papers():
    """Watch card and memo by the desk, and the calendar that nobody has turned."""
    fx = Fixture("notes", (3.645, 1.53, -1.216), -90)
    for name, y, turn, seed, foot, left, right, pin in (("storm_card", .23, -.8, 1401, .034, .1, .7, "brass"), ("notice", -.21, 3., 1411, .046, .8, .0, "ivory")):
        w, h = .258, .3364
        fx.add("papers", curled(w, h, name, seed, foot, left, right).turn("z", turn).move(0, y, -.042))
        tack(fx, .003, y+h*.462, -.0405, pin, seed)
    fx = Fixture("calendar", (3.653, 1.418, 1.986), -90)
    w, h = .337, .445
    fx.add("papers", *[sheet(lambda u, v, k=k: ((u-.5)*(w-.002*k), (v-.5)*h, -.036+.0022*k+(.010+.012*k)*np.clip(.35-v, 0, 1)**1.6*(.3+1.1*(1-u))), 6, 7, cell("sheet"), thick=.0004, back=k == 2) for k in range(3)])
    fx.add("papers", sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, -.0275+.0030*np.sin(np.clip(1-v, 0, 1)*pi)+.115*np.clip(.42-v, 0, 1)**2.0*(.25+1.2*np.clip(1-1.15*u, 0, 1)**1.4)+.018*np.clip(.18-v, 0, 1)*np.clip(u-.8, 0, 1)), 9, 12, cell("calendar"), thick=.0004))
    fx.add("seal", box(w, .0120, .0040, .0010).move(0, .2260, -.0320))
    for n in range(17):
        x = -.152+.019*n
        ring = [(x, .2230+.0088*cos(t), -.0290+.0082*sin(t)) for t in np.linspace(.2, 2*pi-.2, 8)]
        fx.add("nickel", tube(ring, .0009, n=4, e=.5))
    hook = curve([(-.0180, .2250, -.028), (-.0130, .2440, -.030), (0, .2520, -.031), (.0130, .2440, -.030), (.0180, .2250, -.028)], 3)
    fx.add("nickel", tube(hook, .0011, n=5, e=.5))
    fx.add("iron", lathe([(0, -.0200), (.0014, -.0200), (.0014, .0060), (.0036, .0062), (.0036, .0074), (0, .0078)], 8, .0002, axis="z").turn("x", -12).move(0, .2530, -.030))
    return fx


WATCH = lambda i: ((i % 3+.016)/3, (i//3+.016)/2, .968/3, .968/2)	# Cells of finishes/watch.png.


def call_board():
    """Board of the day watch on the cable chase, with the sheets they left for the night."""
    at, yaw = (1.809, 1.377, .341-1.7), -90
    fx = Fixture("call_board", at, yaw)
    w, h = .5120, .8780
    # Thin battens on the plaster, which begins 32 mm behind the middle of the board.
    back = -.0320
    frame_of(fx, "varnish", w, h, [(-.0050, back+.0060), (-.0050, back+.0130, .001), (.0020, back+.0170, .002), (.0150, back+.0185, .003), (.0240, back+.0160, .002), (.0270, back+.0110, .002), (.0270, back)], 1501, .94, cuts=6)
    fx.add("seal", box(w+.03, h+.03, .0060, .001, skip="Z").move(0, 0, back+.0040))
    fx.add("papers", corked(w, h, 1503).move(0, 0, back+.0090))
    fix(fx, "brass", [(s*.2700, t*.3600) for s in (-1, 1) for t in (-1, 1)], back+.0184, .0040, 1502)
    prints = Fixture("call_sheets", at, yaw)
    for (x, y, z, wide, index, turn, pin), (foot, left, right) in zip((
            (-.128, .218, .0355, .205, 0, -2.1, "brass"), (.108, .202, .0355, .212, 1, 3.2, "oxblood"), (-.186, -.156, .0380, .246, 2, 2.7, "oxblood"),
            (.072, -.124, .0365, .207, 3, -.5, "ivory"), (.139, -.278, .0480, .121, 4, -5.1, "green")),
            ((.024, .8, .1), (.020, .0, .7), (.030, .2, .6), (.018, .9, .0), (.026, .1, .6))):
        tall = wide*1.295
        m = curled(wide, tall, WATCH(index), 1510+7*index, foot, left, right, belly=.0030, nu=9 if index == 2 else 7, nv=9).turn("z", turn).move(x, y, z-.0250+back)
        # The list of contacts is wider than the cork left for it and climbs over the frame.
        if index == 2: m = m.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .19*.006*np.log1p(np.exp(np.clip((-.2060-p[:, 0])/.006, -30, 30)))], 1))
        prints.add("sheet", m)
        a = np.radians(turn)
        px, py = -wide*.071, tall*.445
        tack(fx, x+px*cos(a)-py*sin(a), y+px*sin(a)+py*cos(a), z-.0250+back+.0022, pin, 1520+index)
    return fx


# --- The staff corner ---------------------------------------------------

def counter():
    """Counter the maintenance crew built in 1961: painted doors on a fir frame, a top of
    varnished boards that is bare where people lean on it, and the kick board everyone kicks."""
    fx = Fixture("counter", *COUNTER)
    x1, z1 = .928, .5600
    slow, worn = lumps(1601, .5), lumps(1602, .13)
    # Top: four boards with an eased nose. Cups, elbows and a wet cloth have been at it.
    top, y1 = .9175, .8560
    edge = lines(.9785, .010)+list(np.linspace(-.84, .84, 13))
    for k, (za, zb) in enumerate(((-.0060, .1520), (.1524, .3140), (.3144, .4700), (.4704, .6250))):
        last = k == 3
        deep = zb-za
        m = box(1.957, top-y1, deep, .0060 if last else .0016, seg=3 if last else 1, inner=.004, cut=(edge, 0, (-.04, .02) if deep > .1 else 0), skip="Y").move(0, (top+y1)/2, (za+zb)/2)
        dip = .0010*np.array([.2, -.4, .5, 0])[k]
        m = m.warp(lambda p, dip=dip: p+np.stack([0*p[:, 0], dip+.0008*slow(p), 0*p[:, 0]], 1))
        lean = smooth(.55, .625, m.p[:, 2])*(.55+.45*np.cos((m.p[:, 0]+.10)*4.2))
        cups = .8*bump(m.p*[1, 0, 1], (.40, 0, .43), .20)+.5*bump(m.p*[1, 0, 1], (-.12, 0, .47), .16)
        m.e = np.clip(m.e*(1-np.clip(.80*lean+.62*cups, 0, .86)*smooth(-.75, .7, worn(m.p))), 0, 1)
        fx.add("counter", lay(m.shade(1-.10*np.array([.3, 1.2, 0, .7])[k]).shade(dirt(1603+k, .14, .3)), (.37*k, .11+.153*k), "x"))
    fx.add("counter", lay(box(1.938, .0860, .0200, .0030, seg=1, cut=(9, 0, 0)).move(0, .9600, .0200).shade(dirt(1611, .2, .3)), (.2, .02), "x"))
    # Frame and end panels.
    for s in (-1, 1):
        end = box(.0190, y1-.012, z1-.010, .0014, cut=(0, 7, 5), skip="x" if s < 0 else "X").move(s*(x1-.0095), y1/2+.006, z1/2)
        end.grease = -eaten(end.p, ((s*x1, .30, z1), (1, .09, .030), .62), ((s*x1, .70, z1-.01), (1, .04, .018), .60), ((s*x1, .02, .30), (1, .05, .16), .60), foot=.10, line=.55)
        fx.add("brushed", lay(end, (.1, .2), "y"))
    rails = [box(1.840, .0360, .0190, .0012, cut=(8, 0, 0)).move(0, y1-.020, z1-.0100), box(1.840, .0320, .0190, .0012, cut=(8, 0, 0)).move(0, .0940, z1-.0100)]
    fx.add("brushed", *[lay(m.shade(.80), (.3, .4), "x") for m in rails])
    for x in (-.9080, -.4540, 0, .4540, .9080): fx.add("brushed", lay(box(.0340, y1-.120, .0190, .0012, cut=(0, 5, 0)).move(x, (y1+.100)/2-.010, z1-.0107).shade(.80), (.3+x, .4), "y"))
    toe = box(1.840, .0790, .0120, .0010, cut=(12, 2, 0)).move(0, .0400, z1-.0620)
    toe.e = toe.e*(1-.8*smooth(-.5, .6, worn(toe.p))*smooth(.08, .02, toe.p[:, 1]))
    fx.add("seal", toe.shade(.7), box(1.830, y1-.05, .004, .001).move(0, y1/2+.02, z1-.0300).shade(.3))
    # Doors: overlaid, with a routed edge. The third has dropped on its hinge and stands open a finger.
    for i in range(4):
        x, hand = -.681+i*.454, 1 if i % 2 == 0 else -1
        w, h = .4400, .7360
        f = lumps(1620+i, 1.1)
        knob = np.array([.168*hand, .2830, 0])
        xs = lines(w/2, .009, .03)+[-.08, .08]+[knob[0]+t for t in (-.030, -.020, -.012, .012, .020, .030)]
        ys = lines(h/2, .009, .03)+list(np.linspace(-.26, .20, 6))+[knob[1]+t for t in (-.070, -.052, -.038, -.026, -.014, .014, .028)]
        m = box(w, h, .0180, .0045, seg=2, inner=.004, skip="Z", cut=(xs, ys, 0))
        # Flat boards. They have only wound a little out of true.
        m = m.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0010*f(p)+.0040*(p[:, 0]/w)*(p[:, 1]/h)*(-1)**i], 1))
        rub = np.maximum(bump(m.p*[1, .8, 0], knob*[1, .8, 0], .050), .8*smooth(-.30, -.37, m.p[:, 1])*smooth(-.4, .5, worn(m.p)))
        m.e = m.e*(1-.30*rub*smooth(-.8, .6, worn(m.p*1.7)))
        # Shoes along the foot, nails at the corner that is pulled, and the river.
        gone = (((-.10*hand, -h/2, 0), (.12, .022, 1), .66), ((hand*w/2, -h/2, 0), (.030, .060, 1), .74), ((hand*w/2, h/2-.05, 0), (.014, .050, 1), .66), ((-hand*w/2, .12-.2*(i % 2), 0), (.010, .050, 1), .62))
        m.grease = np.clip(1.10*bump(m.p*[1, .7, 0], (knob+[0, -.012, 0])*[1, .7, 0], .055), 0, 1)-eaten(m.p*[1, 1, 0], *gone[i % 2:])
        m = lay(m, (.13*i, .37*i), "y")
        hinge = (-hand*(w/2), 0, 0)
        ajar, drop = ((0, 0), (0, .35), (hand*5.5, -.9), (0, -.2))[i]
        aim = lambda m, x=x, hinge=hinge, ajar=ajar, drop=drop: m.turn("z", drop, hinge).turn("y", -ajar, hinge).move(x, .4660, .5735)
        fx.add("brushed", aim(m))
        turned = [(0, .0370), (.0085, .0366, .003), (.0150, .0320, .004), (.0162, .0270, .003), (.0110, .0200, .004), (.0068, .0120, .003), (.0100, .0085, .001), (0, .0080)]
        fx.add("brass", aim(lathe(turned[::-1], 16, .0010, axis="z").handled(.42).move(*knob)))
        for y in (-.270, .270):
            leaf = plate(rounded(.0170, .0520, .0030, 2), .0016, .0005).kept(.3).move(-hand*(w/2-.0030), y, -.0070)
            fx.add("brass", leaf.move(x, .4660, .5700), knuckle(.0032, .0170, 3, 7).move(x-hand*(w/2+.0005), .4660+y, .5700-.0020))
    return fx


def cork_board():
    """Staff board: a batten frame, cork faded round what used to hang there, and what does now."""
    X, Y = -.352, 1.734
    fx = Fixture("cork_board", *COUNTER)
    w, h = 1.040, .727
    tmp = Fixture(None)
    frame_of(tmp, "fir", w, h, [(-.0050, .0060), (-.0050, .0270, .001), (.0020, .0300, .002), (.0250, .0300, .002), (.0270, .0260, .001), (.0270, .0020)], 1701, cuts=7)
    tmp.add("seal", box(w+.03, h+.03, .016, .001, skip="Z").move(0, 0, .0110))
    tmp.add("papers", corked(w, h, 1703).move(0, 0, .0200).shade(dirt(1702, .25, .2)))
    # Pale fields where a notice hung for years, and its corners under their pins.
    for a, b, c, d, t in ((-.470, -.250, .215, .280, 2.), (.030, -.210, .200, .260, -1.5)):
        tmp.add("papers", sheet(lambda u, v: (a+u*c, b+v*d-.06, .0204+0*u), 1, 1, cell("cork"), back=False, part=(.1, .1, .7, .85)).shade((1.17, 1.15, 1.10)).turn("z", t, (a, b, 0)))
    for k, (x, y) in enumerate(((-.462, -.040), (-.262, -.046), (.216, -.012), (.470, -.280))):
        s = .030
        tri = sheet(lambda u, v: ((u-.5)*s, (v-.8)*s*(1-.55*abs(np.sin(5*u+k))), .0212+.004*(1-v)), 4, 2, cell(("sheet", "page_a")[k % 2]), thick=.0004, rim=.3, part=(.1*k, .75, .2, .2))
        tmp.add("papers", tri.turn("z", 40*k-30).move(x, y, 0))
        tack(tmp, x, y, .0225, "brass", 1710+k)
    for i, (name, x, y, wide, tall, turn, foot, left, right, pin, px) in enumerate((
            ("notice", -.32, .066, .258, .3364, -4., .042, .1, .9, "brass", -.01), ("fax", -.038, .13, .258, .3364, 6.1, .054, .9, .2, "oxblood", .02),
            ("pie", .278, -.044, .286, .365, -2.4, .030, .3, .4, "ivory", .0), ("burner", -.144, -.174, .203, .191, -7.4, .036, .0, .8, "green", .0), ("topcopy", .33, .228, .166, .122, 4.6, .022, .5, .1, "brass", .01))):
        z = .0225+(.0080 if name in ("fax",) else .0120 if name == "burner" else 0)
        m = curled(wide, tall, name, 1720+9*i, foot, left, right, belly=.0045 if tall > .2 else .002, nu=8, nv=10)
        tmp.add("papers", m.turn("z", turn).move(x, y, z))
        a = np.radians(turn)
        qx, qy = px, tall*.455
        tack(tmp, x+qx*cos(a)-qy*sin(a), y+qx*sin(a)+qy*cos(a), z+.0020, pin, 1730+i)
        if name == "pie": tack(tmp, x-.128*cos(a)-qy*sin(a), y-.128*sin(a)+qy*cos(a), z+.0016, "brass", 1745)
    for x, y in ((.505, .330), (.492, .318), (.483, .336), (-.486, .310)): tack(tmp, x, y, .0215, ("brass", "ivory", "oxblood", "brass")[int(1000*x) % 4], int(900*(x+1)))
    return fx.take(tmp, (X, Y, -.0215), turn=-.45)


def wire_trays():
    """Two letter trays on wire legs, filled to the lip and past it."""
    fx = Fixture("trays", *COUNTER)
    rng = np.random.default_rng(1801)
    a, b = .1820, .1600

    def loop(half_x, half_z, y, r, gauge, e=.45):
        o = np.array(rounded(2*half_x, 2*half_z, r, 3))
        return tube(np.stack([o[:, 0], np.full(len(o), y), o[:, 1]], 1), gauge, n=5, closed=True, e=e)
    for i in range(2):
        wires = [loop(a+.0060, b+.0060, .0560, .0180, .0027), loop(a, b, .0045, .0150, .0018)]
        for t in np.linspace(-1, 1, 12)[1:-1]:
            wires.append(tube([(t*a, .0560, -b-.0060), (t*a, .0045, -b), (t*a, .0024, -b+.006), (t*a, .0024, b), (t*a, .0045, b+.001)], .0013, n=4, e=.5))
        for t in np.linspace(-1, 1, 7)[1:-1]:
            wires.append(tube([(a+.0060, .0560, t*b), (a, .0045, t*b), (a-.006, .0022, t*b), (-a+.006, .0022, t*b), (-a, .0045, t*b), (-a-.0060, .0560, t*b)], .0013, n=4, e=.5))
        for s in (-1, 1):
            for t in (-1, 1): wires.append(tube([(s*(a+.0075), -.0060 if i else .0, t*(b-.02)), (s*(a+.0080), .0740, t*(b-.02))], .0026, n=5, e=.5))
        turn, at = ((1.6, (-.584, .9185, .3030)), (-2.8, (-.580, .9925, .2990)))[i]
        aim = lambda m, turn=turn, at=at: m.turn("y", turn).move(*at)
        fx.add("nickel", aim(join(wires).shade(.80)))
        fx.add("papers", aim(heap(rng, .230, .292, .044+.008*i, (.0030, .0090), .008, .010, None, .010, .004).turn("y", (4, -6)[i]).move(.012, .0050, .012)))
        # The day's form on top, still warm from somebody's hand by the look of it.
        name = ("call", "overtime")[i]
        f = lumps(1810+i, .15)
        def lie(u, v):
            x, z = (u-.5)*.219, (.5-v)*.296
            corner = .016*np.clip(1-np.hypot((1-u)*1.1, v)/.45, 0, 1)**1.8+.008*np.clip(1-np.hypot(u, 1-v)/.35, 0, 1)**1.8
            return x, .0025+corner+.0012*f(np.stack([x, 0*x, z], -1)), z
        m = sheet(lie, 7, 8, cell(name), thick=.0004)
        fx.add("papers", aim(m.turn("y", (-7.1, 5.)[i]).move(.012, .0545+.0085*i, .022)))
    # A bent black clip holds the top forms of the upper tray.
    clip = lambda m: m.turn("y", -9).move(-.553, 1.0580, .4360)
    fx.add("seal", clip(run([(.0100, -.0010), (.0100, .0030), (-.0110, .0100, .002), (-.0110, -.0060, .002), (.0100, -.0040)], -.0210, .0210, .0006).move(0, 0, 0)))
    for s in (-1, 1): fx.add("nickel", clip(tube(curve([(s*.0120, .0090, -.010), (s*.0110, .0170, .006), (s*.0030, .0200, .020), (-s*.0010, .0200, .021)], 3), .0009, n=4, e=.4)))
    return fx


def stationery():
    """Receipt, pens, the outlet with its rubber flex, and what is left of a pencil."""
    fx = Fixture("stationery", *COUNTER)
    f = lumps(1901, .05)

    def till(u, v):
        x, z = (u-.5)*.085, (.5-v)*.172
        curl = .017*np.clip(.38-v, 0, 1)**1.6*2.2+.010*np.clip(v-.72, 0, 1)**1.5*3
        return x, .0010+curl+.0009*f(np.stack([x, 0*x, z], -1))+.0014*np.sin(9*v), z
    fx.add("papers", sheet(till, 4, 12, cell("receipt"), thick=.0003).turn("y", -27).move(.017, .9185, .471))
    for i, (body, cap, turn) in enumerate((("oxblood", "seal", 8.), ("green", "nickel", -5.6), ("fir", "nickel", -19.3))):
        aim = lambda m, turn=turn, i=i: m.turn("y", turn).move(-.239+.006*i, .9222+.0004*i, .408+.034*i)
        if body == "fir":
            fx.add("fir", aim(lathe([(0, -.0720), (.0012, -.0715), (.0036, -.0600), (.0037, .0560), (0, .0560)], 6, .0004, axis="x")))
            fx.add("nickel", aim(lathe([(.0036, .0540), (.0040, .0545), (.0040, .0680), (.0036, .0690)], 8, .0004, axis="x").kept(.3)))
            fx.add("oxblood", aim(lathe([(.0036, .0680), (.0036, .0750, .001), (0, .0760)], 8, .0004, axis="x")))
        else:
            fx.add(body, aim(lathe([(0, -.0660), (.0030, -.0640), (.0046, -.0480, .003), (.0046, .0120)], 9, .0006, axis="x")))
            fx.add(cap, aim(lathe([(.0050, .0100), (.0056, .0110), (.0056, .0660, .002), (.0030, .0700, .001), (0, .0704)], 9, .0006, axis="x")))
            fx.add("nickel", aim(tube([(.0640, .0056, 0), (.0560, .0078, 0), (.0280, .0068, 0), (.0240, .0060, 0)], .0007, .0018, 4, up=(0, 0, 1), e=.4)))
            fx.add("nickel", aim(lathe([(0, -.0740), (.0008, -.0730), (.0024, -.0650)], 6, .0002, axis="x")))
    # Outlet: ivory plate, one receptacle empty with its slots dark, a black plug in the other.
    X, Y = .331, 1.183
    m = box(.0850, .1270, .0070, .0030, seg=2, skip="Z", cut=((-.02, .02), (-.03, 0, .03), 0)).move(X, Y, .0360)
    m.grease = .7*bump(m.p*[1, 1, 0], (X+.01, Y-.03, 0), .06)
    fx.add("ivory", m.shade(dirt(1911, .2, .1)))
    fix(fx, "brass", [(X, Y)], .0394, .0036, 1912)
    for s in (-1, 1):
        face = plate(rounded(.0330, .0270, .0100, 4), .0030, .0010).move(X, Y+.0280*s, .0390)
        fx.add("ivory", face.shade(.92))
        if s > 0:
            for k in (-1, 1): fx.add("seal", box(.0022, .0085, .0004, .0001).shade(.2).move(X+k*.0062, Y+.0315, .0422))
            fx.add("seal", hole(.0026, 8, .2).move(X, Y+.0205, .0422))
    plug = [(.0060, .0), (.0165, .0, .002), (.0175, .0080, .003), (.0150, .0210, .005), (.0086, .0290, .004), (.0066, .0400, .001), (0, .0410)]
    fx.add("seal", lathe(plug, 14, .0010, seg=1, axis="z").move(X, Y-.0270, .0410))
    lead = curve([(X, Y-.0270, .0800), (X+.004, Y-.0420, .1020), (X+.016, Y-.1200, .1120), (X+.030, Y-.2120, .1080), (X+.052, .9290, .1140), (X+.090, .9222, .1420), (X+.150, .9218, .1560), (X+.190, .9218, .1280),
                  (X+.180, .9220, .0940), (X+.230, .9226, .0800), (X+.300, .9300, .0860), (.6721, .9820, .0984)], 5)
    fx.add("seal", tube(lead, .0034, n=7, e=.9))
    return fx


def crumpled(r, name, seed, squash=(1., .9, 1.1)):
    """A sheet balled in one hand: hard creases between facets, most of them pushed in."""
    from scipy.spatial import HalfspaceIntersection
    rng = np.random.default_rng(seed)
    k = np.arange(21)+.5
    way = np.stack([np.sqrt(1-(1-2*k/21)**2)*np.cos(k*2.39996), 1-2*k/21, np.sqrt(1-(1-2*k/21)**2)*np.sin(k*2.39996)], 1)+rng.normal(0, .22, (21, 3))
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    far = rng.uniform(.66, .96, 21)
    solid = HalfspaceIntersection(np.column_stack([way, -far]), np.zeros(3))
    corner, name_of = np.unique(solid.intersections.round(6), axis=0, return_inverse=True)
    out = 1+rng.normal(0, .05, len(corner))
    out *= np.minimum(1, 1.22/np.linalg.norm(corner, axis=1))
    ridge = {}
    x, y, w, h = cell(name)
    P, N, U, T = [], [], [], []
    for n, d in zip(way, far):
        ring = np.where(abs(corner@n-d) < 1e-4)[0]
        if len(ring) < 3: continue
        u = np.cross(n, [.3, .9, .2]); u /= np.linalg.norm(u)
        v = np.cross(n, u)
        ring = ring[np.argsort(np.arctan2((corner[ring]-n*d)@v, (corner[ring]-n*d)@u))]
        rim = []
        for a, b in zip(ring, np.roll(ring, -1)):
            key = (min(a, b), max(a, b))
            if key not in ridge: ridge[key] = (corner[a]*out[a]+corner[b]*out[b])/2*(1+rng.normal(0, .045))
            rim += [corner[a]*out[a], ridge[key]]
        rim = np.array(rim)
        mid = rim.mean(0)*(1-max(0, rng.normal(.10, .09)))
        spin, at = rng.uniform(0, 2*pi), rng.uniform(.25, .75, 2)
        page = lambda q: np.clip(at+np.array([(q@u)*cos(spin)+(q@v)*sin(spin), (q@v)*cos(spin)-(q@u)*sin(spin)])*r/np.array([.216, .279]), .01, .99)
        for a, b in zip(rim, np.roll(rim, -1, 0)):
            tri = np.array([mid, a, b])*r*np.asarray(squash)
            flat = np.cross(tri[1]-tri[0], tri[2]-tri[0])
            if np.linalg.norm(flat) < 1e-9: continue
            flat = flat/np.linalg.norm(flat)*(1 if flat@tri.mean(0) > 0 else -1)
            T.append((len(P), len(P)+1, len(P)+2))
            P.extend(tri); N.extend([flat]*3)
            U.extend([(x+w*q[0], y+h*q[1]) for q in (page(mid-n*d), page(a-n*d), page(b-n*d))])
    return Mesh(np.array(P), np.array(N), np.array(T), np.ones(len(P)), np.array(U))


def inward(mesh):
    """The inner side of a turned wall."""
    out = (mesh.n[:, 0]*mesh.p[:, 0]+mesh.n[:, 2]*mesh.p[:, 2]).sum() > 0
    return Mesh(mesh.p, -mesh.n if out else mesh.n, mesh.t, mesh.e, mesh.uv, mesh.tone)


def bin_and_bucket():
    """Steel wastebasket with the night's wads in it, and the pail under the leak."""
    fx = Fixture("bin", (-1.43, 0, 3.367), 24)
    wave = lumps(2001, .16)

    def dented(p):
        q = p.copy()
        r = np.hypot(p[:, 0], p[:, 2])
        for a, y, wide, deep in ((.5, .24, .075, .016), (2.7, .33, .055, .012), (4.4, .10, .06, .009)):
            hit = deep*bump(p, (.135*sin(a), y, .135*cos(a)), wide)
            q[:, 0] -= hit*sin(a); q[:, 2] -= hit*cos(a)
        return q+np.stack([.0016*wave(p), 0*r, .0016*wave(p+3.)], 1)*(r > .05)[:, None]
    shell = [(0, .0060), (.1120, .0060, .002), (.1160, .0, .002), (.1180, .0100, .002), (.1255, .0900, .02), (.1330, .1800, .02), (.1405, .2700, .02), (.1480, .3640, .002), (.1530, .3690, .003), (.1540, .3780, .003), (.1490, .3810, .003), (.1460, .3740, .002)]
    side = lathe(shell, 34, .0016)
    side.e = side.e*(1-.6*smooth(.05, .0, side.p[:, 1])*smooth(-.6, .6, wave(side.p*2.)))
    fx.add("iron", lay(side.warp(dented).shade(dirt(2002, .3, .22, .2, .02)), (.2, .2)))
    back = [(.1440, .3740), (.1360, .2700), (.1290, .1800), (.1210, .0900), (.1130, .0120), (0, .0100)]
    fx.add("iron", lay(inward(lathe(back, 24, .001)).warp(dented).shade(dirt(2004, .2, .35)).shade(.86), (.5, .3)))
    rng = np.random.default_rng(2003)
    for i in range(7):
        a, r = i*2.4+.3, (.030, .082, .078, .086, .070, .040, .088)[i]
        m = crumpled(rng.uniform(.046, .062), ("sheet", "page_a", "page_b", "sheet", "overtime", "call", "page_a")[i], 2010+i)
        fx.add("papers", m.turn("x", 40*i).turn("z", 70*i).move(r*sin(a), (.300, .312, .322, .305, .318, .372, .368)[i], r*cos(a)).shade(rng.uniform(.82, 1.)))
    fx = Fixture("wad", (-1.6300, 0, 3.0900), 0)
    fx.add("papers", crumpled(.036, "page_b", 2031).turn("z", 63).move(0, .0290, 0))

    fx = Fixture("bucket", (-2.738, 0, 2.657), -31)
    pail = [(0, .0080), (.1160, .0080, .003), (.1210, .0, .002), (.1235, .0060, .002), (.1260, .0320, .004), (.1300, .0600, .006), (.1340, .0900, .02), (.1440, .1800, .02), (.1545, .2700, .003), (.1600, .2745, .003), (.1610, .2835, .003), (.1555, .2860, .003), (.1525, .2800, .002)]
    side = lathe(pail, 40, .0018)
    ribs = side.warp(lambda p: p*np.stack([1+.012*(np.exp(-((p[:, 1]-.215)/.005)**2)+np.exp(-((p[:, 1]-.196)/.005)**2)), 0*p[:, 0]+1, 1+.012*(np.exp(-((p[:, 1]-.215)/.005)**2)+np.exp(-((p[:, 1]-.196)/.005)**2))], 1))
    fx.add("zinc", lay(ribs.warp(lambda p: dented_pail(p)).shade(dirt(2032, .3, .2, .16, .0)), (.1, .1)))
    # Inside it has a tide mark for every storm since it was last scoured.
    well = inward(lathe([(.1545, .2860), (.1520, .2740), (.1505, .2660), (.1490, .2560), (.1470, .2300), (.1400, .1700)], 40, .001))
    fx.add("zinc", lay(well.warp(dented_pail).shade(lambda p: (.80-.34*np.exp(-((p[:, 1]-.2705)/.0022)**2)-.20*np.exp(-((p[:, 1]-.2790)/.0014)**2))[:, None]*np.array([1., .93, .80])).shade(dirt(2035, .1, .25)), (.4, .2)))
    pool = lathe([(0, .2710), (.1512, .2710)], 40, .0001)
    fx.add("rainwater", Mesh(pool.p, np.tile([0, 1., 0], (len(pool.p), 1)), pool.t))
    for s in (-1, 1):
        ear = plate([(-.0170, -.0260), (.0170, -.0260), (.0170, .0060), (.0080, .0220), (-.0080, .0220), (-.0170, .0060)], .0024, .0007).kept(.3)
        fx.add("zinc", ear.turn("x", -6).turn("y", 90*s).move(s*.1530, .2240, 0))
        for t in (-1, 1): fx.add("nickel", rivet(.0040, .0022).turn("y", 90*s).move(s*.1545, .2110, t*.0100))
    # The bail has dropped to one side, its wooden grip against the rim.
    path = [(.1610*cos(t), .2330-.0980*sin(t)*sin(.86)+.0, .1720*sin(t)) for t in np.linspace(0, pi, 19)]
    fx.add("nickel", tube(path, .0024, n=5, e=.5))
    fx.add("fir", lathe([(.0040, -.0460), (.0085, -.0450, .002), (.0105, 0, .02), (.0085, .0450, .002), (.0040, .0460)], 10, .0010, axis="x").turn("x", 40).move(0, .1590, .1720))
    return fx


def dented_pail(p):
    q = p.copy()
    hit = .012*bump(p, (.10, .21, .115), .060)
    q[:, 0] -= hit*.65; q[:, 2] -= hit*.76
    return q


def wall_clock():
    """Slave clock of 1961: spun case, its enamel yellowed, and a brass ring that holds the glass."""
    fx = Fixture("clock", (1.528, 1.703, -1.60), 0)
    shell = [(.1980, -.0960), (.2080, -.0950, .002), (.2090, -.0560, .004), (.2140, -.0500, .003), (.2160, -.0340, .008), (.2110, -.0160, .008), (.2040, -.0070, .004), (.1990, -.0040, .001)]
    m = lathe(shell, 72, .0030, seg=2, axis="z")
    f = lumps(2101, .09)
    m.e = np.maximum(m.e, np.clip(.62+.42*f(m.p), .10, .96))
    m = lay(m.shade(dirt(2102, .22, .16)), (.45, .25))
    m.grease = .5*bump(m.p*[1, 1, 0], (.02, -.205, 0), .08)
    fx.add("cream", m)
    ring = [(.1995, -.0060), (.1990, .0010, .001), (.1955, .0036, .0014), (.1915, .0010, .001), (.1905, -.0040)]
    fx.add("brass", lathe(ring, 72, .0008, axis="z").kept(.45))
    fx.add("nickel", lathe([(0, .0), (.0046, 0), (.0046, .0040, .001), (0, .0050)], 10, .0005, axis="z").turn("x", 90).move(0, -.2130, -.0300))
    return fx


# --- The west cabinet, the heater and the lights ------------------------

PANEL, HIGH_PANEL = .00052, 1.155	# One pixel of the printed panel, and its upper edge. See equipment.gd.


def block(x, y, z, r=.0010):
    """Small part with an eased arris, in forty-four faces."""
    h = np.array([x, y, z])/2
    r = min(r, h.min()*.6)
    P, N, T, E = [], [], [], []

    def add(p, n, e=0.):
        s = len(P)
        P.extend(p); N.extend(n); E.extend([e]*len(p))
        T.extend([(s, s+k, s+k+1) for k in range(1, len(p)-1)])
    for a in range(3):
        u, v = (a+1) % 3, (a+2) % 3
        for s in (-1, 1):
            ring = []
            for cu, cv in ((-1, -1), (1, -1), (1, 1), (-1, 1))[::s]:
                q = np.zeros(3); q[a] = s*h[a]; q[u] = cu*(h[u]-r); q[v] = cv*(h[v]-r)
                ring.append(q)
            n = np.zeros(3); n[a] = s
            add(ring, [n]*4, .75)
            for k in (-1, 1):
                # The arris between faces u and v, along a.
                p, m = [], []
                for (cu, cv), t in (((s*h[u], k*(h[v]-r)), -1), ((s*h[u], k*(h[v]-r)), 1), ((s*(h[u]-r), k*h[v]), 1), ((s*(h[u]-r), k*h[v]), -1)):
                    q = np.zeros(3); q[u], q[v], q[a] = cu, cv, t*(h[a]-r)
                    d = np.zeros(3); d[u if abs(cu) == h[u] else v] = s if abs(cu) == h[u] else k
                    p.append(q); m.append(d)
                if np.cross(p[1]-p[0], p[2]-p[1])@(m[0]+m[2]) < 0: p, m = p[::-1], m[::-1]
                add(p, m)
    for s in np.stack(np.meshgrid(*[(-1, 1)]*3), -1).reshape(-1, 3):
        p = [s*(h-r)+s*np.eye(3)[k]*r for k in range(3)]
        n = [s*np.eye(3)[k] for k in range(3)]
        if np.cross(p[1]-p[0], p[2]-p[1])@s < 0: p, n = p[::-1], n[::-1]
        add(p, n)
    return Mesh(np.array(P), np.array(N), np.array(T), np.array(E))


def hoods(fx, stock, line, x0, x1, ys, place):
    """Row of pressed louvres. Each is a bent strip that throws its own shadow."""
    for y in ys: fx.add(stock, place(run(line, x0, x1, .0006, inner=.002, caps="none").move(0, y, 0)))


def fluted(points, count, deep, reach, n=44, r=.0006):
    """Turned knob with a grip cut into its skirt between two heights."""
    m = lathe(points, n, r, axis="z")
    a = np.arctan2(m.p[:, 0], m.p[:, 1])
    held = (m.p[:, 2] > reach[0]) & (m.p[:, 2] < reach[1])
    k = 1-deep*held*(.5-.5*np.cos(a*count))
    m.p = m.p*np.stack([k, k, np.ones(len(k))], 1)
    return m


def rack():
    """Equipment cabinet that lost its door years ago. The hinges are still there, the chassis in
    it are of four makes, and one jumper on the supply has never been taken off."""
    fx = Fixture("rack", (-3.66, 0, 2.446), 90)
    at = lambda x, y: ((x-512)*PANEL, HIGH_PANEL-y*PANEL)
    wave = lumps(2201, .4)
    a, top = .4305, 1.2275
    dents = ((a, .52, .55, .10, .006), (a, .93, .60, .06, .004), (-a, .35, .52, .09, .005))

    def beaten(p):
        q = p+np.stack([.0012*wave(p), 0*p[:, 0], 0*p[:, 0]], 1)
        for x, y, z, r, d in dents: q[:, 0] -= np.sign(x)*d*bump(p, (x, y, z), r)
        return q
    for s in (-1, 1):
        side = box(.0160, 1.1660, .6060, .0050, seg=2, cut=(0, 8, 5), skip="x" if s < 0 else "X").move(s*(a-.0080), .6430, .3440)
        foot = smooth(.18, .07, side.p[:, 1])*smooth(-.5, .6, wave(side.p*4))
        side.e = side.e*(1-.7*foot)
        fx.add("hammer", lay(side.warp(beaten).shade(dirt(2202+s, .28, .24, .30, .06)), (.2, .3)))
        # Two banks of louvres over a dark slot, pressed out of the sheet.
        for y0 in (-.4160, .2880):
            aim = lambda m: m.turn("y", 90*s).move(s*a, .6030, .3420).warp(beaten)
            fx.add("seal", aim(sheet(lambda u, v: ((u-.5)*.3440, y0-.004+.152*v, .0012+0*u), 5, 2, back=False)).shade(.25))
            hoods(fx, "hammer", [(.0004, .0128), (.0085, .0068, .002), (.0090, .0030, .0006), (.0070, .0028)], -.1750, .1750, [y0+.017*i for i in range(9)], aim)
        for y in (-.471, .465):
            for z in (-.211, .211): fx.add("nickel", *[m.move(z, y, .0002).turn("y", 90*s).move(s*a, .6030, .3420).warp(beaten) for m in screw(.0065, 40*z*100+y*70)])
    m = box(.8760, .0210, .6450, .0070, seg=2, inner=.005, cut=((-.3, -.18, -.06, .06, .18, .3), 0, 6)).move(0, 1.2350, .3430)
    m = m.warp(lambda p: p-np.stack([0*p[:, 0], .0050*bump(p, (.18, 1.24, .40), .14)+.0030*bump(p, (-.25, 1.24, .22), .10), 0*p[:, 0]], 1))
    rag = lumps(2210, .12)
    m.e = m.e*(1-.6*bump(m.p*[1, 0, 1], (-.12, 0, .64), .17)*smooth(-.5, .6, rag(m.p)))
    fx.add("hammer", lay(m.shade(dirt(2211, .3, .2)), (.3, .2)))
    fx.add("seal", box(2*a-.03, 1.18, .02, .001).move(0, .64, .6300).shade(.3))
    # Front frame, proud of the chassis. Hands have been round its right edge for thirty years.
    c = 512*PANEL+.0006
    for s in (-1, 1):
        w = a-c
        m = box(w, 1.1900, .0320, .0040, seg=2, inner=.004, cut=(0, 12, 0), skip="Z").move(s*(c+w/2), .6320, .6790)
        hand = bump(m.p*[1, .6, 0], (s*c, .64*.6, 0), .13) if s > 0 else .5*bump(m.p*[1, .8, 0], (s*c, .80, 0), .10)
        m.e = m.e*(1-.7*hand*smooth(-.6, .6, rag(m.p*1.8)))
        m.grease = hand
        fx.add("hammer", lay(m.warp(beaten).shade(dirt(2212+s, .24, .26, .3, .04)), (.5+.2*s, .1)))
        # Plated rail with its row of square holes, half of them never used.
        rail = block(.0180, 1.0650, .0030, .0008).move(s*(c+.0120), .6220, .6965)
        rail.grain = "y"
        fx.add("zinc", rail.shade(.9))
        for i in range(24): fx.add("seal", sheet(lambda u, v: ((u-.5)*.0078, (v-.5)*.0078, 0*u), 1, 1, back=False).shade(.2).move(s*(c+.0120), .1130+.0444*i, .6982))
        for y in (.108, .465, .743, 1.115): fx.add("nickel", *[q.move(s*.3760, y, .6950) for q in screw(.0085, y*900)])
        for y in (.161, 1.020):
            path = curve([(0, 0, 0), (0, .002, .026), (0, .018, .0400), (0, .0615, .0430), (0, .105, .0400), (0, .121, .026), (0, .123, 0)], 2)
            grip = tube(path, .0058, n=8, e=.8)
            fx.add("chrome", grip.move(s*.3380, y, .6950))
            for oy in (0, .123): fx.add("nickel", lathe([(.0125, 0), (.0120, .0030, .001), (.0075, .0060, .001), (.0060, .0100)], 10, .0006, axis="z").move(s*.3380, y+oy, .6950))
    for y, h in ((1.1910, .0720), (.0635, .0530)):
        m = box(2*c, h, .0300, .0030, seg=1, cut=((-.18, -.06, .06, .18), 0, 0), skip="ZxX").move(0, y, .6780)
        fx.add("hammer", lay(m.shade(dirt(2215, .25, .25)), (.1, .6)))
    # Hinges of the door that went, one leaf still holding a sliver of it.
    for y in (.250, .640, 1.050):
        fx.add("nickel", knuckle(.0052, .0300, 3, 8).move(-a-.0030, y, .6860), block(.0240, .0560, .0024, .0006).move(-a+.0150, y, .6965))
        fx.add("seal", *[sheet(lambda u, v: ((u-.5)*.0050, (v-.5)*.0050, 0*u), 1, 1, back=False).shade(.2).move(-a+.0170, y+t, .6980) for t in (-.017, .017)])
    for s in (-1, 1):
        for z in (.117, .588):
            fx.add("seal", lathe([(.0300, 0), (.0380, .0020, .002), (.0340, .0400, .004), (.0200, .0440)], 14, .001).move(s*.3410, 0, z))
            fx.add("zinc", block(.0900, .0060, .0940, .0010).move(s*.3410, .0470, z))
    face_fittings(fx, at)
    return fx


def face_fittings(fx, at):
    """What stands out from the four chassis."""
    z = .690
    put = lambda m, x, y, out=0.: m.move(*at(x, y), z+out)
    # Speaker ring, three jewels, and the monitor level with its worn pointer.
    fx.add("nickel", put(lathe([(.0610, .0006), (.0620, .0040, .001), (.0670, .0040, .001), (.0700, .0002)], 30, .0006, axis="z").kept(.5), 245, 235))
    for k in range(3): fx.add("nickel", *[put(q, 245, 235, .0036).move(.0660*sin(k*2.094+.5), .0660*cos(k*2.094+.5), 0) for q in screw(.0030, 50*k)])
    skirt = [(.0400, .0012), (.0410, .0040, .001), (.0385, .0090, .002), (.0325, .0110, .002), (.0305, .0330, .003), (.0270, .0350, .001), (.0265, .0345), (0, .0345)]
    knob = fluted(skirt, 18, .055, (.0112, .0335), 54)
    knob.grease = .9*smooth(.008, .014, knob.p[:, 2])*smooth(.036, .028, knob.p[:, 2])
    fx.add("bakelite", put(knob, 826, 215))
    fx.add("alloy", put(lathe([(.0240, .0348), (.0236, .0356, .0004), (0, .0358)], 20, .0003, axis="z").kept(.4), 826, 215))
    fx.add("ivory", put(block(.0026, .0150, .0010, .0003).move(0, .0170, .0354).turn("z", -28), 826, 215), put(block(.0022, .0110, .0010, .0003).move(0, .0350, .0090).turn("z", -28), 826, 215))
    for x in (449, 543, 642): fx.add("nickel", put(lathe([(.0072, .0008), (.0078, .0034, .0006), (.0100, .0034, .0008), (.0112, .0002)], 14, .0004, axis="z").kept(.3), x, 346))
    # Two moulded meter cases. One has been dropped and lost a corner of its shine.
    for k, x in enumerate((275, 718)):
        w, h = .1560, .1180
        m = mitred([(-.0010, .0030), (.0010, .0075, .001), (.0070, .0098, .002), (.0120, .0080, .002), (.0135, .0002)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.001, seg=1, inner=.002)
        fx.add("bakelite", put(m, x, 731))
        for sx in (-1, 1): fx.add("nickel", *[put(q, x, 731, .0092).move(sx*(w/2+.0068), -h/2-.0050, 0) for q in screw(.0026, 70*sx+30*k)])
        # Zero adjuster under the needle, and the hub that covers its pivot.
        fx.add("bakelite", put(lathe([(.0125, .0010), (.0120, .0120, .002), (.0090, .0148, .002), (0, .0152)], 16, .0008, axis="z"), x, 819))
        fx.add("nickel", *[put(q, x, 819, .0148) for q in screw(.0042, 35+60*k)])
    # Fuses, then the two posts and the jumper that bridges them.
    for x in (167, 289, 411, 533):
        fx.add("bakelite", put(fluted([(.0155, .0008), (.0150, .0040, .001), (.0118, .0050, .0008), (.0112, .0180, .001), (.0090, .0196, .0008), (0, .0198)], 12, .05, (.0055, .0175), 24), x, 1081))
        fx.add("seal", put(block(.0130, .0020, .0004, .0001).turn("z", x*1.64).shade(.3), x, 1081, .0198))
    for x, stock in ((732, "oxblood"), (860, "seal")):
        fx.add("nickel", put(lathe([(.0150, .0006), (.0146, .0030, .0006), (.0060, .0036), (.0056, .0120)], 14, .0004, axis="z").kept(.3), x, 1081))
        fx.add(stock, put(fluted([(.0060, .0110), (.0118, .0116, .001), (.0112, .0290, .001), (.0070, .0310, .0008), (0, .0312)], 10, .07, (.0118, .0285), 20), x, 1081))
        fx.add("seal", put(lathe([(.0062, .0300), (.0066, .0330, .0008), (.0058, .0500, .001), (.0036, .0560), (0, .0565)], 9, .0006, axis="z"), x, 1081))
    (x0, y0), (x1, y1) = at(732, 1081), at(860, 1081)
    hang = [(x0+(x1-x0)*t-.009*sin(2*pi*t), y0-.171*sin(pi*t)**.72, z+.0480+.016*sin(pi*t)+.004*sin(3*pi*t)) for t in np.linspace(0, 1, 17)]
    fx.add("seal", tube(hang, .0033, n=6, e=.9))
    for x in (312, 705):
        hoods(fx, "stove", [(.0004, .0042), (.0050, .0012, .0006), (.0004, -.0004)], -.0830, .0830, [HIGH_PANEL-(1303+j*16)*PANEL for j in range(27)], lambda m, x=x: m.move((x-512)*PANEL, 0, z))
    # Chassis edges: the four panels never sat in one plane.
    for y, out in ((455, .0030), (920, .0036), (1216, .0026)): fx.add("seal", put(block(.5300, .0052, out*2, .0006), 512, y).shade(.4))
    for x in (72, 952):
        for y in (37, 418, 491, 884, 957, 1180, 1253, 2010): fx.add("nickel", *[put(q, x, y, .0006) for q in screw(.0060, y*1.52)])


CELL_OF, SKIN = .000805, .119	# The printed front of the heater: one pixel, and its distance from the wall.


def convector():
    """Hot-water cabinet heater. Its enamel has browned above the louvres, and the bottom edge
    rusts where mops have hit it for thirty-six years."""
    fx = Fixture("convector", (-3.63, 0, -.4), 90)
    port = lambda x, y: ((x-768)*CELL_OF, .4+(288-y)*CELL_OF)
    warp = lumps(2301, .4)
    a, y0, y1 = .6330, .1640, .6360
    bent = lambda p: p+np.stack([0*p[:, 0], .0010*warp(p), .0012*warp(p+7.)], 1)
    tone = np.array([1.16, 1.12, 1.02])
    # Ends and the rolled top, folded from one sheet round the printed front.
    for s in (-1, 1):
        m = box(.0200, y1-y0, .1200, .0060, seg=2, cut=(0, 5, 0), skip="Z").move(s*(a-.0100), (y0+y1)/2, .0610)
        m.e = m.e*(1-.7*smooth(y0+.05, y0, m.p[:, 1])*smooth(-.6, .5, warp(m.p*5)))
        m.grease = -eaten(m.p, ((s*a, y1, .12), (.05, .030, .030), .60), ((s*a, .40, .12), (.02, .09, .012), .55), foot=.24, line=.72)
        fx.add("cream", lay(m.warp(bent).shade(tone), (.3*s, .2)))
    bar = [(.0990, -.0060), (.1210, -.0060, .001), (.1215, .0040, .006), (.1130, .0100, .004), (.0920, .0100, .0015), (.0920, .0020)]
    lip = run(bar, -a, a, .002, seg=2, ticks=np.linspace(-.62, .62, 27)).move(0, y1-.0100, 0)
    lip.grease = -eaten(lip.p, ((.47, y1, .118), (.070, .012, .016), .66), ((.05, y1, .121), (.150, .008, .012), .58), ((-.42, y1, .121), (.028, .010, .014), .64))
    fx.add("cream", lay(lip.warp(bent).shade(tone), (.1, 1.05), "x"))
    # The top is one flat sheet folded over the front. What was put there to dry has left
    # its rust, and the front edge is bare where people have warmed themselves against it.
    top = box(2*a, .0100, .1000, .0012, cut=(26, 0, 5), skip="YZ").move(0, y1-.0050, .0500)
    top.grease = -eaten(top.p, ((-.20, y1, .058), (.030, .020, .022), .52), ((.47, y1, .10), (.060, .020, .012), .60), ((.05, y1, .10), (.110, .020, .007), .54))
    fx.add("cream", lay(top.warp(bent).shade(tone), (.5, 1.30), "x"))
    # Louvres in the front, over the dark slots of the print.
    for x0, x1 in ((69., 233.), (260., 747.), (775., 1262.), (1290., 1466.)):
        ys = [port(0, 58+j*25)[1] for j in range(8)]
        hoods(fx, "cream", [(-.0006, .0086), (.0052, .0068, .0014), (.0094, .0004, .0010), (.0078, -.0006), (.0030, .0030)], *(port(x, 0)[0] for x in (x0, x1)), ys, lambda q: q.move(0, 0, SKIN).shade(tone*.94))
    # Printed plate and dial belong to the sheet. The knob on the dial has been turned with wet hands.
    x, y = port(1322, 410)
    fx.add("nickel", lathe([(.0760, .0004), (.0775, .0030, .001), (.0815, .0028, .001), (.0830, .0002)], 36, .0006, axis="z").kept(.5).move(x, y, SKIN))
    knob = fluted([(.0360, .0012), (.0372, .0050, .001), (.0350, .0130, .002), (.0310, .0150, .002), (.0290, .0360, .003), (.0250, .0385, .0012), (0, .0390)], 16, .055, (.0152, .0350), 48)
    knob.grease = .9*smooth(.013, .018, knob.p[:, 2])*smooth(.039, .032, knob.p[:, 2])
    fx.add("bakelite", knob.move(x, y, SKIN))
    fx.add("ivory", block(.0030, .0200, .0010, .0003).move(0, .0170, .0390).turn("z", 43.3).move(x, y, SKIN))
    for u in (79, 1455):
        for v in (27, 548): fx.add("nickel", *[q.move(*port(u, v), SKIN+.0008) for q in screw(.0052, v*.4+u)])
    for k in (-1, 1):
        X, Z = k*.517, .089
        aim = lambda m: m.move(X, 0, Z)
        fx.add("brass", aim(lathe([(.0420, 0), (.0430, .0030, .001), (.0330, .0110, .004), (.0150, .0130)], 20, .001)))
        fx.add("zinc", aim(lathe([(.0125, .010), (.0125, .185)], 10, .0005).shade(dirt(2310+k, .3, .3))))
        fx.add("brass", aim(lathe([(.0125, .0400), (.0190, .0410, .001), (.0190, .0570, .001), (.0125, .0580)], 6, .001)), aim(lathe([(.0125, .1400), (.0200, .1410, .001), (.0200, .1590, .001), (.0125, .1600)], 6, .001)))
        if k > 0:
            fx.add("brass", aim(lathe([(.0150, .0720), (.0215, .0760, .004), (.0235, .0980, .008), (.0215, .1200, .004), (.0150, .1240)], 14, .001)))
            fx.add("brass", aim(lathe([(.0100, .0180), (.0100, .0340, .001), (.0060, .0360), (.0050, .0660)], 10, .0008, axis="z").move(0, .0980, 0)))
            wheel = [(.0300*(1+.07*np.cos(5*t))*np.cos(t), .0300*(1+.07*np.cos(5*t))*np.sin(t), .0640) for t in np.linspace(0, 2*pi, 26)[:-1]]
            fx.add("iron", aim(tube(wheel, .0042, n=6, closed=True, e=.4).move(0, .0980, 0)), *[aim(block(.0560, .0046, .0040, .001).turn("z", 60*j+8).move(0, .0980, .0640)) for j in range(3)])
            fx.add("brass", *[aim(q.move(0, .0980, .0670)) for q in screw(.0050, 12)])
    return fx


def lights():
    """Ceiling boxes of 1961 with acrylic lenses from the seventies: brown over the tubes, sagging in
    their doors, with what crawled in and never came out. One has lost its door."""
    w, d = 1.212, .557
    for name, at, seed in (("troffer", (-1.85, 2.829, 2.575), 2401), ("troffer_dead", (2.466, 2.829, 2.575), 2431), ("troffer_open", (-1.85, 2.829, -.845), 2461)):
        fx = Fixture(name, at, 0)
        rng, f = np.random.default_rng(seed), lumps(seed, .5)
        bare = name == "troffer_open"
        # The body: four sides up to the tiles, the return under them, scratches where ladders leaned.
        side = [(0, .0210), (0, -.0560, .002), (-.0060, -.0600, .002), (-.0220, -.0600), (-.0220, -.0100)]
        corners = [(-w/2, -d/2), (w/2, -d/2), (w/2, d/2), (-w/2, d/2)]
        m = mitred([(u, -v, *r) for u, v, *r in side], corners, r=.001, seg=1, cuts=5, joint=.0002)
        m = m.turn("x", 90)
        m.e = np.maximum(m.e, np.clip(.55+.4*f(m.p), 0, 1))
        fx.add("cream", lay(m.shade(dirt(seed+1, .24, .2)).shade(.92), (.2, .1)))
        if bare:
            fx.add("cream", lay(box(w-.04, .004, d-.04, .001, skip="y", cut=(5, 0, 3)).move(0, .0100, 0).shade(dirt(seed+2, .3, .3)).shade(1.1), (.4, .3)))
            # Cover of the ballast, and tubes that somebody meant to change.
            fx.add("cream", lay(run([(-.052, -.0060), (-.040, -.0360, .003), (.040, -.0360, .003), (.052, -.0060)], -w/2+.03, w/2-.03, .003, seg=1, ticks=(-.3, 0, .3)).shade(dirt(seed+3, .25, .2)), (.3, .5), "x"))
            for i, z in enumerate((-.1905, -.0635, .0635, .1905)):
                for s in (-1, 1):
                    fx.add("ivory", block(.0160, .0500, .0340, .002).move(s*.5480, -.0240, z).shade(.9))
                    if i != 1: fx.add("nickel", lathe([(.0060, -.0120), (.0188, -.0110, .001), (.0190, .0110, .001), (.0182, .0118)], 12, .0006, axis="x").kept(.3).move(s*.5280, -.0400, z))
            for s in (-1, 1): fx.add("nickel", tube(curve([(s*.30, -.0600, -d/2+.012), (s*.302, -.0800, -d/2+.014), (s*.306, -.0980, -d/2+.006)], 3), .0012, n=4, e=.6))
        else:
            tilt = .35 if "dead" in name else -.12
            frame = [(.0020, -.0690), (.0020, -.0860, .003), (-.0040, -.0890, .002), (-.0200, -.0890, .002), (-.0260, -.0850, .002), (-.0270, -.0760)]
            m = mitred([(u, -v, *r) for u, v, *r in frame], corners, r=.001, seg=2, cuts=5, joint=.0003).turn("x", 90)
            m.e = np.maximum(m.e, np.clip(.6+.4*f(m.p*1.6), 0, 1))
            door = [("cream", lay(m.shade(dirt(seed+4, .22, .2)), (.6, .4)))]
            for s in (-1, 1):
                door.append(("nickel", block(.0340, .0050, .0200, .001).move(s*.4160, -.0905, d/2-.0100)))
                door.append(("nickel", knuckle(.0036, .0260, 3, 7).turn("z", 90).move(s*.3800, -.0760, -d/2-.0030)))
            # The lens hangs in a shallow belly between the rails.
            sag = lambda x, z: -.0800-.0095*np.clip(1-(x/.575)**2, 0, 1)*np.clip(1-(z/.255)**2, 0, 1)-.0015*f(np.stack([x*1.4, 0*x, z*1.4], -1))
            lens = sheet(lambda u, v: ((u-.5)*1.158, sag((u-.5)*1.158, (v-.5)*.505), (v-.5)*.505), 16 if "dead" in name else 12, 8 if "dead" in name else 6, (0, 0, 1, 1), back=False, rim=1.)
            if "dead" in name:
                lens.uv, lens.whole = lens.uv*0, True
                low = smooth(-.0830, -.0905, lens.p[:, 1])
                door.append(("lens", lay(lens.shade(1-low[:, None]*np.array([.30, .34, .42])), (.2, .2))))
                for i in range(26):
                    x, z = rng.normal(0, .17), rng.normal(0, .075)
                    if i > 20: x, z = rng.uniform(-.55, .55), .2400*np.sign(rng.normal())
                    if abs(z) > .245: continue
                    b = rng.uniform(.0022, .0042)
                    body = sheet(lambda u, v: ((u-.5)*b*2.3*(1.2-abs(2*v-1)), 0*u, (v-.5)*b), 2, 2, back=False).turn("y", rng.uniform(0, 360))
                    door.append(("felt", body.move(x, float(sag(np.array(x), np.array(z)))-.0006, z).shade((.34, .29, .22))))
            else:
                door.append(("sheet", lens))
            for stock, m in door: fx.add(stock, m.turn("x", tilt, (0, -.07, -d/2)))
    return fx


def speaker():
    """Alert speaker on the pier, with the rule for it behind celluloid. Its cord was stapled up
    the corner in a hurry and has been painted over since."""
    fx = Fixture("speaker", (1.956, 1.58, -1.058), 0)
    w, h = .1690, .2900
    f = lumps(2601, .10)
    m = box(w, h, .0300, .0060, seg=2, skip="Z", cut=(3, 5, 0)).move(0, 0, .0150)
    fx.add("iron", lay(m.shade(dirt(2602, .12, .25)), (.2, .5)))
    face = plate(rounded(.1510, .2700, .0070, 3), .0040, .0012, inner=.0060)
    face = face.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0007*f(p)], 1))
    face.e = np.minimum(1, face.e*(1-.7*smooth(.10, .134, abs(face.p[:, 1]))*smooth(-.5, .6, f(face.p*2.))))
    fx.add("grey", lay(face.move(0, 0, .0290).shade(dirt(2603, .09, .30)).shade(.86), (.3, .3)))
    # Lint in the slots, and under them the dark cone behind.
    fx.add("seal", *[block(.0880, .0062, .0010, .0003).move(0, -.0340-j*.0130, .0330).shade(.18) for j in range(7)])
    hoods(fx, "grey", [(-.0006, .0050), (.0030, .0040, .0010), (.0056, -.0004, .0008), (.0044, -.0012), (.0012, .0022)], -.0450, .0450, [-.0340-j*.0130 for j in range(7)], lambda q: q.move(0, 0, .0330).shade(.80))
    rim = mitred([(.0050, 0), (.0048, .0022, .0008), (.0008, .0026, .0008), (0, .0012)], [(-.0420, -.0535), (.0420, -.0535), (.0420, .0535), (-.0420, .0535)], r=.0006, seg=1, cuts=2)
    fx.add("nickel", rim.move(0, .0520, .0328))
    fix(fx, "nickel", [(-.0590, .1200), (.0590, .1200), (.0590, -.1200)], .0335, .0050, 2604)
    fx.add("seal", hole(.0026, 8, .2).move(-.0590, -.1200, .0332))
    # The cord: out of the top, over to the corner of the pier and up into the ceiling.
    way = curve([(.0480, .1430, .0140), (.0490, .1650, .0100), (.0620, .1960, .0050), (.0930, .2350, .0042), (.1000, .3100, .0040), (.0985, .6000, .0042), (.1010, .9000, .0040), (.0990, 1.2700, .0042)], 3)
    fx.add("ivory", tube(way, .0026, n=6, e=.9).shade((.60, .57, .46)))
    for y in (.215, .345, .520, .735, .960, 1.150):
        k = np.argmin(abs(way[:, 1]-y))
        fx.add("nickel", tube([(way[k, 0]-.0036, y, -.001), (way[k, 0]-.0034, y, .0062), (way[k, 0]+.0034, y, .0062), (way[k, 0]+.0036, y, -.001)], .0007, n=4, e=.4))
    return fx


# --- The video cart -----------------------------------------------------

def trolley():
    """Slotted angle, four trays and hard rubber castors: a stand the shop bolted together for
    the first recorder, and nobody has replaced since. Its cables hang the way they were left."""
    fx = Fixture("trolley", (-1.256, 0, 2.716), degrees(.68))
    rng = np.random.default_rng(2501)
    f = lumps(2502, .35)
    X, Z = .3030, .2550
    tops = (1.7280, 1.7050, 1.7340, 1.7180)
    for k, (sx, sz) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        high = tops[k]
        # An angle, its corner outwards, twelve to the foot of slots down each leg.
        line = [(0, 0, .0030), (-.0400, 0, .0006), (-.0400, -.0024, .0006), (-.0024, -.0024), (-.0024, -.0400, .0006), (0, -.0400, .0006)]
        m = run(line, .1050, high, .0008, seg=1, closed=True, ticks=np.linspace(.3, 1.5, 7), inner=.004)
        m = mirrored(m.turn("z", 90), sx > 0, sz < 0).move(sx*X, 0, sz*Z)
        m.e = m.e*(1-.75*smooth(-.1, .7, f(m.p*3.))*smooth(.45, .15, m.p[:, 1]))
        m = lay(m.shade(dirt(2503+k, .24, .22, .3, .1)), (.2*k, .3), "y")
        fx.add("hammer", m)
        slot = [(.0046*cos(t), .0046*sin(t)+(.0058 if t < pi else -.0058)) for t in np.concatenate([np.linspace(.0, pi-.001, 5), np.linspace(pi, 2*pi, 5)])]
        for i in range(24):
            y = .170+.0660*i
            if y > high-.03: break
            for face in (0, 1):
                hole = Mesh(np.array([[u, v, 0] for u, v in slot]), np.tile([0, 0, 1.], (10, 1)), [(0, i, i+1) for i in range(1, 9)], .9)
                if face == 0: hole = hole.turn("y", 0 if sz > 0 else 180).move(sx*(X-.0220), y, sz*(Z+.0004))
                else: hole = hole.turn("y", 90*sx).move(sx*(X+.0004), y+.0110, sz*(Z-.0220))
                fx.add("seal", hole.shade(.25))
        # Castor: a fork, a wheel that has gone flat on one side, and fluff round the axle.
        lean = rng.uniform(0, 360)
        aim = lambda m, lean=lean: m.turn("y", lean).move(sx*(X-.021), 0, sz*(Z-.021))
        fx.add("zinc", aim(block(.0440, .0040, .0440, .001).move(0, .1040, 0)), aim(lathe([(.0110, .0840), (.0170, .0880, .002), (.0170, .1020)], 12, .001)))
        for s in (-1, 1): fx.add("zinc", aim(plate([(-.0160, 0), (.0160, 0), (.0090, -.0420), (-.0090, -.0420)], .0022, .0005).turn("y", 90).move(s*.0180-.0011, .0860, .008)))
        fx.add("seal", aim(lathe([(.0120, -.0140), (.0390, -.0135, .003), (.0420, -.0080, .004), (.0420, .0080, .004), (.0390, .0135, .003), (.0120, .0140)], 18, .0014, axis="x").move(0, .0420, .0080)))
        fx.add("nickel", aim(lathe([(0, -.0215), (.0050, -.0210), (.0050, .0210), (0, .0215)], 7, .0006, axis="x").move(0, .0420, .0080)))
    for i, (y, drop) in enumerate(((.176, .5), (.666, -.7), (1.059, .3), (1.193, -.2))):
        lip = [(-.0040, .0165), (0, .0165, .002), (.0010, .0140, .002), (.0010, -.0165, .002), (-.0120, -.0165, .001)]
        m = mitred([(u-.0030, v) for u, v, *_ in lip], [(-X, -Z), (X, -Z), (X, Z), (-X, Z)], r=.0016, seg=1, cuts=5, joint=.0002).turn("x", -90)
        m.e = np.maximum(m.e*1., np.clip(.45+.5*f(m.p*2.+i), 0, 1))
        tray = [("grey", lay(m.move(0, y, 0).shade(dirt(2510+i, .22, .2)), (.3*i, .1), "x"))]
        dip = lambda p: p-np.stack([0*p[:, 0], .0040*bump(p*[1, 0, 1], (.02, 0, 0), .22), 0*p[:, 0]], 1)
        tray.append(("stove", lay(sheet(lambda u, v: ((u-.5)*(2*X-.010), y+.0125+0*u, (.5-v)*(2*Z-.010)), 6, 5, back=False).warp(dip).shade(dirt(2515+i, .25, .3)), (.2, .5))))
        tray.append(("grey", lay(sheet(lambda u, v: ((u-.5)*(2*X-.010), y-.0120+0*u, (v-.5)*(2*Z-.010)), 1, 1, back=False).shade(.6), (.2, .5))))
        for stock, q in tray: fx.add(stock, q.turn("z", drop*.3, (0, y, 0)))
        for sx in (-1, 1):
            for sz in (-1, 1):
                for t in (.0140, .0310):
                    fx.add("nickel", rivet(.0058, .0052, 6).turn("y", 0 if sz > 0 else 180).move(sx*(X-t), y-.001, sz*(Z+.0004)))
    recorder(fx)
    tapes(fx, rng)
    # Coil of coaxial on the lowest tray, thrown there with its plug still on, and an outlet strip.
    ring = []
    for t in np.linspace(0, 2*pi*4.6, 92):
        r = .108+.012*sin(t*1.31)+.006*sin(t*2.7+1)
        ring.append((-.125+r*cos(t)*1.12, .1990+.0052*(t/(2*pi))+.003*sin(t*1.9), .030+r*sin(t)*.96))
    ring += [tuple(p) for p in curve([ring[-1], (-.02, .2160, .150), (.05, .1960, .185), (.115, .1940, .165)], 4)]
    fx.add("seal", tube(ring, .0040, n=5, e=.9))
    fx.add("nickel", lathe([(.0045, 0), (.0062, .001), (.0062, .0200), (.0040, .0210), (.0010, .0290)], 9, .0005, axis="x").turn("y", 25).move(.117, .1950, .1645))
    strip_ = lambda m: m.turn("y", -14).move(.165, .1920, -.080)
    fx.add("cream", strip_(block(.0560, .0400, .2700, .0040).move(0, .0200, 0)))
    for i in range(5):
        fx.add("seal", strip_(sheet(lambda u, v: ((u-.5)*.0300, .0403+0*u, (.5-v)*.0300), 1, 1, back=False).move(0, 0, -.108+.050*i)).shade(.5))
    for i in (0, 1, 3): fx.add("seal", strip_(lathe([(.0150, .0400), (.0155, .0560, .003), (.0080, .0680, .003), (.0050, .0800)], 10, .001).move(0, 0, -.108+.050*i)))
    # Three leads from the back of the receiver. They sag from one tray to the next and
    # leave across the carpet.
    for j in range(3):
        x = .140-.093*j
        fx.add("nickel", lathe([(.0110, 0), (.0115, .0040, .001), (.0080, .0060, .001), (.0070, .0170)], 10, .0006, axis="z").turn("y", 180).move(x, 1.3660, -.2560))
        path = [(x, 1.366, -.267), (x+.004, 1.352, -.292), (x+.050, 1.275-.018*j, -.306), (.200-.020*j, 1.120-.05*j, -.300-.006*j), (.262, .940-.03*j, -.292-.008*j), (.290-.010*j, .790, -.2800-.006*j),
                (.250-.03*j, .640-.02*j, -.274), (.170+.012*j, .520-.03*j, -.286-.012*j), (.120+.010*j, .330, -.300-.012*j), (.118, .120, -.312-.01*j), (.128, .016, -.352), (.130+.004*j, .0050, -.420), (.118-.006*j, .0050, -.496)]
        fx.add("seal", tube(curve(path, 3), .0036 if j < 2 else .0052, n=6, e=.9))
    fx.add("papers", wrap(tube([(.206, 1.085, -.302), (.216, 1.066, -.303)], .0150, .0110, 8, e=.5), "tape", (0, 0)).shade(.55))
    return fx


def mirrored(m, x, z):
    """Reflect a mesh in x, in z or in both, keeping its faces outwards."""
    s = np.array([-1 if x else 1, 1, -1 if z else 1])
    t = m.t if x == z else m.t[:, ::-1]
    return Mesh(m.p*s, m.n*s, t, m.e, m.uv if m.uv.any() else None, m.tone)


def recorder(fx):
    """Time-lapse deck of the first installation: brushed front, a tape lift, seven piano keys."""
    y, z = 1.0750, .2150
    m = box(.5100, .0900, .4200, .0050, seg=1, inner=.005, cut=(3, 0, 3), skip="Y").move(0, y+.0530, 0)
    fx.add("stove", lay(m.shade(dirt(2530, .2, .2)), (.1, .1)))
    front_ = box(.5140, .0860, .0120, .0024, seg=1, inner=.004, cut=(6, 0, 0)).move(0, y+.0520, z)
    front_.grain = "x"
    front_.grease = .7*bump(front_.p*[1, 1, 0], (.09, y+.035, 0), .08)
    fx.add("alloy", front_)
    fx.add("seal", block(.2120, .0480, .0060, .0016).move(-.1130, y+.0540, z+.0070).shade(.6))
    fx.add("bakelite", block(.2040, .0400, .0060, .0020).move(-.1130, y+.0540, z+.0110))
    fx.add("glass", block(.0720, .0180, .0020, .0008).move(.0600, y+.0740, z+.0070))
    for j in range(7):
        w = .0150
        key = block(w, .0190, .0160, .0018).turn("x", -9 if j != 2 else -20).move(.0270+j*.0168, y+.0370, z+.0110-(.003 if j == 2 else 0))
        key.grease = .8
        fx.add("oxblood" if j == 6 else "ivory", key.shade(.9-.06*(j % 3)))
    for j in range(2):
        fx.add("nickel", fluted([(.0135, .0004), (.0138, .0020, .0006), (.0108, .0032, .0006), (.0104, .0150, .001), (0, .0158)], 14, .05, (.0036, .0140), 28).move(.1800+j*.0310, y+.0540, z+.0060))
    for sx in (-1, 1): fix(fx, "nickel", [(sx*.2480, y+.0540+t) for t in (-.030, .030)], z+.0060, .0036, 2540+sx)
    fx.add("papers", paste(sheet(lambda u, v: ((u-.5)*.066, (v-.5)*.0140, 0*u), 1, 1, back=False), "asset_1").turn("z", -1.5).move(-.2090, y+.0160, z+.0066).shade(.9))


def tapes(fx, rng):
    """Cassettes in their sleeves on the second tray, half of them on their feet."""
    x = -.2500
    for j in range(10):
        w, h, d = .0310, .2030, .1250
        if j in (4,): x += .034
        lean = (0, 0, .8, 0, 0, -9., -10.5, -11., 0, 0)[j]
        if j == 8:
            continue
        m = box(w-.0015, h, d, .0016, seg=1, inner=.004).move(0, h/2, 0)
        stock = ("binder_black", "binder_brown", "binder_black", "binder_blue")[j % 4]
        aim = lambda q, x=x, lean=lean: q.turn("z", lean, (w/2, 0, 0)).turn("y", rng_turn[j]).move(x+w/2, .6800, .1050)
        rng_turn = [1., -2.2, .4, 1.8, -.6, 2., .5, -1.4, 0, 0]
        if j == 9:
            # One lies on its side against the others.
            flat = m.turn("z", 90).turn("y", 24).move(.215, .6955, .060)
            fx.add(stock, flat)
            continue
        fx.add(stock, aim(m))
        spine = sheet(lambda u, v: ((u-.5)*.0250, .040+v*.135, d/2+.0004+0*u), 1, 3, cell(f"spine_{j % 7}"), back=False)
        fx.add("papers", aim(spine).shade(rng.uniform(.8, 1.)))
        x += w


# --- Shelter and export -------------------------------------------------

# Where the light in the room comes from, for the near shadows: middle, half sizes and
# strength of the two ceiling lights that work, the windows and the exit sign.
SOURCES = (((.617, 2.829, .865), (.579, 0, .2525), 9.4), ((-1.850, 2.829, 2.575), (.579, 0, .2525), 9.4),
           ((0, 1.70, -1.70), (1.90, .55, 0), .10), ((0, 2.42, 3.94), (.20, .10, 0), 1.6))


def shelter(rays=128, reach=.12):
    """Share of the light each point gets past everything it stands by. The traced light is
    read some centimetres off a face, so it knows nothing of what a pull or a lip shades."""
    import mitsuba as mi
    import drjit as dr
    mi.set_variant("llvm_ad_rgb")
    items = [(fx, m) for fx in fixtures.values() for parts in fx.parts.values() for m in parts]
    walls = [box(7.6, .1, 5.9, .001).move(0, -.05, 1.15), box(7.6, .1, 5.9, .001).move(0, 2.90, 1.15), box(.1, 2.9, 5.9, .001).move(3.75, 1.45, 1.15),
             box(.1, 2.9, 5.9, .001).move(-3.75, 1.45, 1.15), box(2.8, 2.9, .1, .001).move(2.29, 1.45, 4.05), box(2.8, 2.9, .1, .001).move(-2.29, 1.45, 4.05),
             box(7.6, .83, .1, .001).move(0, .415, -1.75)]
    placed = [fx.world(m) for fx, m in items]

    def standing(meshes):
        P, T, base = [], [], 0
        for m in meshes:
            P.append(m.p); T.append(m.t+base); base += len(m.p)
        P, T = np.concatenate(P), np.concatenate(T)
        mesh = mi.Mesh("set", len(P), len(T))
        params = mi.traverse(mesh)
        params["vertex_positions"] = P.astype("f4").ravel()
        params["faces"] = T.astype("u4").ravel()
        params.update()
        return mi.load_dict({"type": "scene", "set": mesh})
    # What stands in an open drawer is not there while it is shut, and shades nothing but itself.
    drawn = [fx.name.startswith("folders") for fx, _ in items]
    inside = np.concatenate([np.full(len(m.p), d) for m, d in zip(placed, drawn)])
    room = {False: standing([m for m, d in zip(placed, drawn) if not d]+walls), True: standing(placed+walls)}
    rng = np.random.default_rng(9)
    u, v = rng.random((2, rays))
    u = (np.arange(rays)+u)/rays
    v = (np.arange(rays)*.6180339887+v*.2) % 1
    local = np.stack([np.sqrt(u)*np.cos(2*pi*v), np.sqrt(u)*np.sin(2*pi*v), np.sqrt(1-u)], 1)
    points, normals = np.concatenate([m.p for m in placed]), np.concatenate([m.n for m in placed])
    side = np.where(abs(normals[:, 1:2]) < .9, [[0., 1., 0.]], [[1., 0., 0.]])
    tx = np.cross(side, normals); tx /= np.maximum(np.linalg.norm(tx, axis=1, keepdims=True), 1e-9)
    ty = np.cross(normals, tx)
    seen, block = np.zeros(len(points)), 8000
    for s in [k[i:i+block] for k in (np.flatnonzero(~inside), np.flatnonzero(inside)) for i in range(0, len(k), block)]:
        o = points[s]+normals[s]*.0009
        spin = rng.random(len(o))*2*pi
        c, k = np.cos(spin)[:, None], np.sin(spin)[:, None]
        lx, ly = local[None, :, 0]*c-local[None, :, 1]*k, local[None, :, 0]*k+local[None, :, 1]*c
        d = lx[..., None]*tx[s, None]+ly[..., None]*ty[s, None]+local[None, :, 2, None]*normals[s, None]
        o = np.repeat(o[:, None], rays, 1).reshape(-1, 3)
        ray = mi.Ray3f(mi.Point3f(o.T.astype("f4")), mi.Vector3f(d.reshape(-1, 3).T.astype("f4")))
        hit = room[bool(inside[s[0]])].ray_intersect_preliminary(ray)
        t = np.array(dr.select(hit.is_valid(), hit.t, 1e6)).reshape(-1, rays)
        seen[s] = np.clip(t/reach, 0, 1).mean(1)
        # Most of it comes straight from the lamps. That part casts a shadow with a direction.
        came, past = np.zeros(len(s)), np.zeros(len(s))
        for middle, half, power in SOURCES:
            face = np.array([0, 0, 1.]) if half[2] == 0 else np.array([0, 1., 0])
            for n in range(24):
                spot = middle+np.array(half)*(2*rng.random((len(s), 3))-1)
                way = spot-points[s]
                far = np.linalg.norm(way, axis=1, keepdims=True)
                way /= far
                much = power*half[0]*max(half[1], half[2])*np.clip((way*normals[s]).sum(1), 0, None)*np.abs(way@face)/far[:, 0]**2
                ray = mi.Ray3f(mi.Point3f((points[s]+normals[s]*.0009).T.astype("f4")), mi.Vector3f(way.T.astype("f4")))
                hit = room[bool(inside[s[0]])].ray_intersect_preliminary(ray)
                t = np.array(dr.select(hit.is_valid(), hit.t, 1e6))
                came += much; past += much*np.clip((t-.10)/.08, 0, 1)
        straight = .72*np.clip(came/.012, 0, 1)
        seen[s] = (1-straight)*seen[s]+straight*past/np.maximum(came, 1e-9)
    start = 0
    for fx, m in items:
        a = seen[start:start+len(m.p)]
        start += len(m.p)
        # A single point buried under a screw would draw a dark star over the whole panel.
        i, j = m.t.ravel(), np.roll(m.t, -1, 1).ravel()
        near = (np.bincount(i, a[j], len(a))+np.bincount(j, a[i], len(a)))/np.maximum(np.bincount(i, None, len(a))+np.bincount(j, None, len(a)), 1)
        flat = fx.name.startswith(FLAT)
        a = np.maximum(np.maximum(a, (.48 if flat else .66)*near), getattr(m, "least", 0.))
        if flat: a = np.minimum(a/.93, 1)
        # Light also creeps round corners, so nothing goes fully dark.
        m.tone = m.tone*(np.clip(.10+.95*a, 0, 1)**(1/2.2))[:, None]


# Parts that move, and what they uncover, are looked at with those parts away.
MOVING = ("drawer_green", "drawer_brown", "folders_green", "folders_brown", "trip", "toggle")


def unseen(made, eyes=640):
    """Faces that nobody can see from anywhere in the room or the hall: backs against a wall, undersides,
    the far half of a pipe. Eyes stand everywhere from the height of a crouch to that of the ceiling."""
    import mitsuba as mi
    mi.set_variant("llvm_ad_rgb")
    P, T, owner, base = [], [], [], 0
    for key, m in made.items():
        if key[0] in MOVING: continue
        q = fixtures[key[0]].world(Mesh(m.p, m.n, np.zeros((0, 3), int)))
        P.append(q.p); T.append(m.t+base); owner.append(key); base += len(q.p)
    P, T, sizes = np.concatenate(P), np.concatenate(T), [len(t) for t in T]
    mesh = mi.Mesh("set", len(P), len(T))
    params = mi.traverse(mesh)
    params["vertex_positions"] = P.astype("f4").ravel()
    params["faces"] = T.astype("u4").ravel()
    params.update()
    scene = mi.load_dict({"type": "scene", "set": mesh})
    rng = np.random.default_rng(41)
    stand = rng.uniform([-3.45, .50, -1.45], [3.45, 2.70, 3.85], (3*eyes, 3))
    hall = rng.uniform([-.60, .90, 4.00], [.60, 1.80, 7.50], (eyes//8, 3))
    low, high, start = [], [], 0
    for size in sizes:
        q = P[T[start:start+size]].reshape(-1, 3); start += size
        low.append(q.min(0)); high.append(q.max(0))
    inside = ((stand[:, None] > np.array(low)-.05) & (stand[:, None] < np.array(high)+.05)).all(2).any(1)
    stand = np.concatenate([stand[~inside][:eyes], hall])
    rng.shuffle(stand)
    A, B, C = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    face = np.cross(B-A, C-A)
    seen = np.zeros(len(T), bool)
    for s in range(0, len(stand), 16):
        left = np.flatnonzero(~seen)
        eye = np.repeat(stand[None, s:s+16], len(left), 0).reshape(-1, 3)
        k = np.repeat(left, len(stand[s:s+16]))
        u, v = rng.random((2, len(k)))
        over = u+v > 1
        u[over], v[over] = 1-u[over], 1-v[over]
        at = A[k]+(B[k]-A[k])*u[:, None]+(C[k]-A[k])*v[:, None]
        way = at-eye
        far = np.linalg.norm(way, axis=1)
        ahead = (way*face[k]).sum(1) < 0
        k, eye, way, far = k[ahead], eye[ahead], (way/far[:, None])[ahead], far[ahead]
        ray = mi.Ray3f(mi.Point3f(eye.T.astype("f4")), mi.Vector3f(way.T.astype("f4")))
        t = np.array(scene.ray_intersect_preliminary(ray).t)
        seen[k[t > far*(1-1e-4)-3e-4]] = True
    out, start = {}, 0
    for key, size in zip(owner, sizes):
        out[key] = seen[start:start+size]
        start += size
    return out


def export():
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, extra=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(extra or {})})
        return len(accessors)-1
    ready, before = {}, {}
    for name, fx in fixtures.items():
        made = {"works": [], "prints": []}
        for stock, parts in fx.parts.items():
            if stock in OTHERS:
                for m in parts: m.second = np.zeros((len(m.p), 2))
                made[stock] = parts
                continue
            for k, m in enumerate(parts):
                if stock == "papers":
                    m.second = np.column_stack([np.zeros(len(m.p)), np.full(len(m.p), getattr(m, "dust", 0.))])
                    made["prints"].append(m)
                    continue
                if not m.uv.any():
                    shift = np.random.default_rng(len(name)*977+k*31+STOCK[stock]).uniform(0, 1, 2)
                    m = lay(m, shift, getattr(m, "grain", None))
                m.second = np.column_stack([np.full(len(m.p), float(STOCK[stock])), np.broadcast_to(getattr(m, "grease", 0.), len(m.p))])
                made["works"].append(m)
        for kind, parts in made.items():
            if not parts: continue
            m = join(parts)
            m.second = np.concatenate([q.second for q in parts if len(q.p)])
            # Glossy tape and the unlit lens show every triangle where they bend, so none is taken out.
            stay = np.concatenate([np.random.default_rng(1).uniform(0, 1, len(q.p)) if hasattr(q, "whole") else np.zeros(len(q.p)) for q in parts if len(q.p)])
            hard = kind == "works"
            before[name, kind], far = len(m.t), FAR.get(name, 1.)
            # The near shadow of a pull is all that models a flat front, so it is kept with care.
            flat = name.startswith(FLAT)
            m.t = thin(m.p, m.t, [(m.n, min(.5, .30*far)), (m.tone, .050 if flat else .10*min(far, 1.4)), (m.e, .22*min(far, 1.6) if hard else .5), (m.uv, .008*far if hard else .0007),
                                  (m.second[:, 0], .001), (m.second[:, 1], .07 if flat or name == "switch" else .2), (stay, .001)], (.0006 if hard else .0003)*far)
            ready[name, kind] = m
    seen, total = unseen(ready), 0
    for (name, kind), m in ready.items():
        thinned = len(m.t)
        if (name, kind) in seen: m.t = m.t[seen[name, kind]]
        t, m.p, m.n, m.tone, m.e, m.uv, second = packed(m.t, m.p, m.n, m.tone, m.e, m.uv, m.second)
        total += len(t)
        p = m.p.astype("<f4")
        colour = np.clip(np.column_stack([m.tone, m.e])*255+.5, 0, 255).astype("u1")
        attributes = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}),
                      "NORMAL": put(m.n.astype("<f4"), "VEC3", 5126, 34962),
                      "COLOR_0": put(colour, "VEC4", 5121, 34962, {"normalized": True}),
                      "TEXCOORD_0": put(m.uv.astype("<f4"), "VEC2", 5126, 34962),
                      "TEXCOORD_1": put(second.astype("<f4"), "VEC2", 5126, 34962)}
        index = put(t.astype("<u4").ravel(), "SCALAR", 5125, 34963)
        meshes.append({"name": f"{name}__{kind}", "primitives": [{"attributes": attributes, "indices": index}]})
        nodes.append({"name": f"{name}__{kind}", "mesh": len(meshes)-1})
        print(f"{name+'__'+kind:22s} {before[name, kind]:6d} modelled {thinned:6d} thinned {len(t):6d} seen")
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0", "generator": "tools/station/room_set.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    OUT.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
    print(f"{OUT.relative_to(ROOT)}  {total} triangles  {OUT.stat().st_size} bytes")


def build():
    files()
    cartons()
    counter_files()
    signboard()
    folders("folders_green", "green", False)
    folders("folders_brown", "brown", True)
    breakers()
    exit_unit()
    switch()
    map_board()
    wall_papers()
    call_board()
    counter()
    cork_board()
    wire_trays()
    stationery()
    bin_and_bucket()
    wall_clock()
    rack()
    convector()
    lights()
    speaker()
    trolley()
    shelter()
    export()


if __name__ == "__main__":
    build()
