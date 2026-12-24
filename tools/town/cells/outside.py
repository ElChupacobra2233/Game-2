"""The front of the sheriff's office: wall, door, lamp, step, fence, and the reel
of evidence on its counter.

With numpy, scipy and mitsuba installed, outside_prints.py first, then
build/venv/bin/python tools/town/cells/outside.py

What stands still is modelled where it stands,
`leaf` and `iron` round their own origins (MOVES). `reel` has its origin in the
middle of its underside, `cable` at its tag, which belongs at LOOSE from there.
Bricks are geometry, blocks with sloped arrises standing 8 mm in front of their
mortar: the finish `brick` must be plain clay without joints, and the mortar is
`concrete`. COLOR_0 holds tone and shelter in rgb, exposure in alpha.
"""
from math import atan2, cos, degrees, hypot, pi, sin
from pathlib import Path
import sys
import numpy as np

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
for folder in ("tools/station", "tools/town/cells"): sys.path.insert(0, str(ROOT/folder))
import hall_set as shop
import wing_set
from hall_set import Fixture, screw
import hall_shapes as shapes
from hall_shapes import (Mesh, bump, curve, dirt, fill, join, lumps, mitred, plate, rounded, run, section, sheet, smooth, strip, tube)
from wing_letters import FORMS
from outside_prints import CELLS, SIZE

OUT = ROOT/"game/town/cells/outside.glb"
HINGE = (1.95, 0., .26)
WEDGE = (1.76, .03, 1.1)
LOOSE = np.array([.040, .0115, .252])			# The tag, seen from the origin of the reel.
MOVES = {"leaf": HINGE, "iron": WEDGE}
COURSE, PITCH, JOINT, DEEP = .0677, .2032, .010, .008
FRONT, SIDE, BACK = .30, 3.3, -5.25
SCREEN = -.50						# Boards from the corner of the building to the east fence.
YARD = -.16							# The ground is not ours: the open-air kit lays it.
later = []						# Mortar: wide sheets behind the bricks, which shelter would only blacken.


def box(x, y, z, r=.0015, seg=1, cut=(0, 0, 0), inner=None, skip=""):
    """As in hall_shapes. A small part has no lines of its own for worn arrises,
    and an arris of three millimetres or less is not seen from where anybody stands."""
    if inner is None and r <= .003 and seg == 1 and not any(cut) and not skip and sorted((x, y, z))[1] < .12:
        faces = []
        for n, a, b in ((k, (k+1) % 3, (k+2) % 3) for k in range(3)):
            for way in (-1, 1):
                q = np.zeros((4, 3)); q[:, n] = way
                q[:, a], q[:, b] = (-1, 1, 1, -1), np.array((-1, -1, 1, 1))*way
                faces.append(Mesh(q*np.array([x, y, z])/2, np.tile(np.eye(3)[n]*way, (4, 1)), [(0, 1, 2), (0, 2, 3)], .5))
        return join(faces)
    if inner is None and sorted((x, y, z))[1] < .12: return shapes.box(x, y, z, r, seg, cut, 9., skip).kept(.5)
    return shapes.box(x, y, z, r, seg, cut, inner or .007, skip)


def lathe(points, n=20, r=.0008, seg=1, axis="y", inner=9., keep=.4):
    return shapes.lathe(points, n, r, seg, axis, inner, keep)


def rivet(r=.0042, h=.0018, n=6):
    """A head of a few faces. Hundreds of them are seen from an arm's length."""
    return shapes.lathe([(r, -.0004, 0), (r*.72, h*.8, 0), (0, h, 0)], n, .0002, axis="z", inner=9., keep=.3)


def fix(f, stock, spots, z, r=.0042, seed=1, slot="rubber"):
    rng = np.random.default_rng(seed)
    for x, y in spots:
        f.add(stock, rivet(r, r*.3, 7).move(x, y, z))
        f.add(slot, quad((-r*.85, -r*.14, 0), (r*1.7, 0, 0), (0, r*.28, 0)).turn("z", rng.uniform(0, 180)).move(x, y, z+r*.32).shade(.3))


def fx(name):
    return shop.fixtures.get(name) or Fixture(name)


def face(name, u=(0., 1.), v=(0., 1.)):
    x, y, w, h = CELLS[name]
    x, y, w, h = x+w*u[0], y+h*v[0], w*(u[1]-u[0]), h*(v[1]-v[0])
    return ((x+1)/SIZE[0], (y+1)/SIZE[1], (w-2)/SIZE[0], (h-2)/SIZE[1])


def card(name, w, h, fine=1, bend=0., **kw):
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, bend*(2*u-1)**2), fine, 1, face(name, **kw), back=False)


def upon(mesh, frame):
    """From a wall's own frame (along, up, out) into the lot. The frame is origin, along, out."""
    o, a, n = (np.asarray(v, float) for v in frame)
    m = np.stack([a, [0, 1, 0], n])
    return mesh.like(mesh.p@m+o, mesh.n@m)


NORTHWARD = lambda x, z: ((x, 0, z), (0, 0, -1), (1, 0, 0))		# A wall that looks east, along to the north.


# --- Masonry -------------------------------------------------------------

def layout(u0, u1, v0, v1, holes, common, rng):
    """Rectangles of all bricks of a wall as (left, right, foot, top)."""
    out = []
    first = int(np.floor((v0+.2)/COURSE+.01))
    for row in range(first, int(np.ceil((v1+.2)/COURSE))+1):
        y0, y1 = row*COURSE-.2, (row+1)*COURSE-.2-JOINT
        y0, y1 = max(y0, v0), min(y1, v1)
        if y1-y0 < .012: continue
        heads = common and row % 6 == 3
        step = PITCH/2 if heads else PITCH
        x = u0-(step/2 if (row % 2 and not heads) else (step/4 if heads else 0))
        while x < u1:
            a, b = max(x, u0), min(x+step-JOINT, u1)
            x += step
            if b-a < .012: continue
            spans = [(a, b)]
            for h0, h1, g0, g1 in holes:
                if y1 <= g0+.012 or y0 >= g1-.012: continue
                spans = [s for a, b in spans for s in ((a, min(b, h0)), (max(a, h1), b)) if s[1]-s[0] > .012]
            out += [(a, b, y0, y1) for a, b in spans]
    return np.array(out)


def bricks(name, frame, rects, seed, near=None, foot=True, tone=1.):
    """Blocks with four sloped arrises. Where nobody comes `near` they are only faces,
    standing as far in front of their mortar as the others."""
    rng = np.random.default_rng(seed)
    n = len(rects)
    a, b, c, d = rects.T
    corner = np.stack([np.stack([a, c], 1), np.stack([b, c], 1), np.stack([b, d], 1), np.stack([a, d], 1)], 1)
    corner = corner+rng.normal(0, .0009, corner.shape)
    out = rng.normal(0, .0011, (n, 1))+rng.normal(0, .0007, (n, 4))
    mid = corner.mean(1, keepdims=True)
    way = np.sign(corner-mid)
    ease = .0035
    front = np.concatenate([corner-way*ease, out[..., None]], 2)
    outer = np.concatenate([corner+way*.0012, np.full((n, 4, 1), -DEEP)], 2)
    slope = np.concatenate([way*.72, np.full((n, 4, 1), .55)], 2)
    slope /= np.linalg.norm(slope, axis=2, keepdims=True)
    tilt = np.concatenate([way*.10, np.ones((n, 4, 1))], 2); tilt /= np.linalg.norm(tilt, axis=2, keepdims=True)
    P = np.concatenate([front, front, outer], 1)
    N = np.concatenate([tilt, slope, slope], 1)
    E = np.tile(np.r_[np.full(4, .85), np.full(4, .1), np.full(4, 1.)], n)
    flat = np.array([[0, 1, 2], [0, 2, 3]])
    ring = np.array([t for k in range(4) for j in ((k+1) % 4,) for t in ((4+k, 8+k, 8+j), (4+k, 8+j, 4+j))])
    T = np.concatenate([flat, ring])
    many = T[None]+np.arange(n)[:, None, None]*12
    keep = np.ones((n, 10), bool)
    if near is not None:
        much = near((a+b)/2, (c+d)/2)
        keep[much < 1, 2:] = False
        keep[much == 1] &= np.array([1, 1, 1, 1, 0, 0, 1, 1, 0, 0], bool)
    # Clay from one kiln: most alike, some burnt dark, a few pale, never two the same.
    light = np.clip(rng.normal(.86, .10, n), .55, 1.1)
    light = np.where(rng.random(n) < .10, light*.62, light)
    hue = rng.normal(0, .035, (n, 1))*np.array([[.6, -.4, -1.]])+1
    colour = np.repeat((light[:, None]*hue*tone)[:, None], 12, 1).reshape(-1, 3)
    mesh = Mesh(P.reshape(-1, 3), N.reshape(-1, 3), many[keep], E, None, colour)
    slow = lumps(seed+3, 1.3)

    def damp(p):
        # Wet and dirty at the foot and under the cap, washed between.
        low = smooth(.55, -.15, p[:, 1]+.12*slow(p)) if foot else 0.
        return np.stack([1-.42*low-.13*smooth(.1, .9, slow(p*[1, .35, 1])), 1-.38*low-.13*smooth(.1, .9, slow(p*[1, .35, 1])), 1-.36*low-.12*smooth(.1, .9, slow(p*[1, .35, 1]))], 1)
    mesh = mesh.shade(damp)
    wave = lumps(seed+4, 2.6)
    mesh = mesh.like(mesh.p+np.stack([0*mesh.p[:, 0], .0025*wave(mesh.p*[1, .2, 1]), .004*wave(mesh.p+5)], 1), mesh.n)
    fx(name).add("brick", upon(mesh, frame))


def mortar(name, frame, u0, u1, v0, v1, holes, tone=.74):
    """The bed behind the bricks, left out where there is an opening."""
    us, vs = sorted({u0, u1, *[h[0] for h in holes], *[h[1] for h in holes]}), sorted({v0, v1, *[h[2] for h in holes], *[h[3] for h in holes]})
    for a, b in zip(us, us[1:]):
        for c, d in zip(vs, vs[1:]):
            if any(h[0] <= (a+b)/2 <= h[1] and h[2] <= (c+d)/2 <= h[3] for h in holes): continue
            m = Mesh([[a, c, -DEEP], [b, c, -DEEP], [b, d, -DEEP], [a, d, -DEEP]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)], 1.)
            later.append((name, "concrete", upon(m.shade((tone, tone*.97, tone*.91)), frame)))


def wall(name, frame, u0, u1, v0, v1, holes=(), common=False, seed=1, near=lambda u, v: 0*u):
    rects = layout(u0, u1, v0, v1, holes, common, np.random.default_rng(seed))
    bricks(name, frame, rects, seed, near)
    mortar(name, frame, u0, u1, v0, v1, holes)


def soldiers(u0, u1, foot, tall=.194):
    n = round((u1-u0+JOINT)/COURSE)
    step = (u1-u0+JOINT)/n
    return np.array([(u0+k*step, u0+(k+1)*step-JOINT, foot, foot+tall) for k in range(n)])


def stone(x, y, z, seed, cut=(3, 0, 0), r=.006):
    """Cast sill or cap with knocked arrises."""
    f = lumps(seed, .10)
    m = box(x, y, z, r, cut=cut, inner=9.).warp(lambda p: p+np.stack([0*p[:, 0], .0016*f(p), .0018*f(p+3)], 1))
    return m.shade(dirt(seed+1, .3, .30))


def capping(name, frame, u0, u1, top, wide, seed, drip=.075):
    """Sheet-metal cap: a fold down the face, a drip, a standing seam every two metres."""
    wave = lumps(seed, .8)
    line = [(-wide, top-.03), (-wide, top+.012), (.026, top+.004, .004), (.028, top-drip, .002), (.040, top-drip-.012, .001), (.036, top-drip-.016)]
    m = run(line, u0, u1, .002, ticks=np.arange(u0+1., u1, 2.2), caps="both")
    m = m.warp(lambda p: p+np.stack([0*p[:, 0], .0045*wave(p*[1, .1, .1]), .0055*wave(p*[1, .1, .1]+4)*(p[:, 2] > 0)], 1))
    fx(name).add("zinc", upon(m.shade(dirt(seed+1, .7, .32)), frame))
    for x in np.arange(u0+1.1, u1-.3, 2.75):
        s = box(.012, drip+.02, .012, .003).move(x, top-drip/2+.002, .030)
        fx(name).add("zinc", upon(s.shade(.8), frame), upon(box(.012, .012, wide, .003).move(x, top+.014, -wide/2+.02).shade(.8), frame))


def stain(name, frame, cell, x, top, w, h, out=.0035, **kw):
    """Dirt lies on the faces of the bricks. The joints stay dark by themselves."""
    fx(name).add("prints", upon(card(cell, w, h, **kw).move(x, top-h/2, out), frame))


F = ((0, 0, FRONT), (1, 0, 0), (0, 0, 1))
DOOR = (.875, 2.025, -.35, 2.545)
PANE = (-1.95, -.85, 1.0, 2.05)


def front():
    f = fx("front")
    over = .194+JOINT
    holes = [(DOOR[0], DOOR[1], DOOR[2], DOOR[3]), (PANE[0], PANE[1], PANE[2]-.075, PANE[3])]
    clear = [holes[0][:3]+(DOOR[3]+.012+over,), holes[1][:3]+(PANE[3]+.012+over,)]
    clear = [(a-(0 if i else 0), b, c, d) for i, (a, b, c, d) in enumerate(clear)]
    rects = layout(-SIDE, SIDE, -.200, 3.27, clear, False, None)
    rects = np.concatenate([rects, soldiers(DOOR[0], DOOR[1], DOOR[3]+.012), soldiers(PANE[0], PANE[1], PANE[3]+.012)])
    bricks("front", F, rects, 11, lambda u, v: np.where((v > 1.05) & (v < 1.80) & (u > .10) & (u < .90), 1, 0))
    mortar("front", F, -SIDE, SIDE, -.35, 3.35, holes)
    for a, b, y in ((DOOR[0], DOOR[1], DOOR[3]), (PANE[0], PANE[1], PANE[3])):
        f.add("iron", box(b-a, .012, .13, .002, inner=9.).move((a+b)/2, y+.006, FRONT-.063).shade((.75, .55, .45)))
    capping("front", F, -SIDE-.03, SIDE+.03, 3.35, .30, 12)
    # Letters of cast metal on pins, one of them a little off its line.
    size, gap, weight = .165, .30, .027
    text = "BELLWETHER COUNTY SHERIFF"
    wide = sum(FORMS[c][0]+gap for c in text)-gap
    x, y = -1.13-wide*size/2, 2.62
    rng = np.random.default_rng(4)
    for i, c in enumerate(text):
        width, strokes = FORMS[c]
        if strokes:
            m = join([ribbon([(px*size, py*size) for px, py in line], weight, .014) for line in strokes])
            m = m.turn("z", 2.6 if i == 14 else rng.normal(0, .35)).move(x, y+(-.006 if i == 14 else rng.normal(0, .0012)), FRONT+.010+rng.uniform(0, .003))
            f.add("zinc", m.shade(dirt(300+i, .12, .30)).shade(rng.uniform(.82, 1.)))
        x += (width+gap)*size
    for u, cell, w, h in ((-2.72, "run_a", .30, .55), (-.35, "run_b", .34, .62), (.35, "rust", .16, .42), (-1.9, "rust", .13, .30)): stain("front", F, cell, u, 2.63, w, h)
    window(f); frame(f); lamp(f); plates(f); spout(f)
    stain("front", F, "drip", -3.02, 3.27, .5, 1.6); stain("front", F, "run_b", 2.95, 3.0, .5, 1.3)
    stain("front", F, "run_a", -1.92, .93, .26, .70); stain("front", F, "run_a", -.90, .93, .24, .55)
    for k, u in enumerate((-2.7, -1.5, -.3)): stain("front", F, "foot", u, .22, 1.2, .40, u=(0, 1) if k % 2 else (1, 0))
    stain("front", F, "foot", 2.83, .22, .9, .40, u=(0, .7))
    stain("front", F, "moss", -2.75, .10, .9, .24); stain("front", F, "moss", 2.75, .12, .8, .22)


def ribbon(points, wide, deep):
    """A stroke of a cast letter: flat face, square flanks, mitred at its bends."""
    p = np.array(points, float)
    keep = [0]
    for k in range(1, len(p)-1):
        a, b = p[k]-p[keep[-1]], p[k+1]-p[k]
        if abs(np.arctan2(a[0]*b[1]-a[1]*b[0], a@b)) > .78: keep.append(k)
    p = p[keep+[len(p)-1]]
    d = np.diff(p, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    ring = np.linalg.norm(p[0]-p[-1]) < 1e-3
    before, after = np.concatenate([d[-1:] if ring else d[:1], d]), np.concatenate([d, d[:1] if ring else d[-1:]])
    n = lambda v: np.stack([-v[:, 1], v[:, 0]], 1)
    side = (n(before)+n(after))/np.maximum(1+(before*after).sum(1, keepdims=True), .45)*wide/2
    if not ring: p[0] -= d[0]*wide*.5; p[-1] += d[-1]*wide*.5
    a, b = p+side, p-side
    ease = .0022
    row = lambda q, z: np.column_stack([q, np.full(len(q), z)])
    ia, ib = p+side*(1-2*ease/wide), p-side*(1-2*ease/wide)
    up, na, nb = np.tile([0, 0, 1.], (len(p), 1)), np.column_stack([n(after), 0*p[:, 0]]), np.column_stack([-n(after), 0*p[:, 0]])
    parts = [strip(np.stack([row(ia, deep), row(ib, deep)], 1), np.stack([up, up], 1), .9)]
    for q, i, m in ((a, ia, na), (b, ib, nb)): parts.append(strip(np.stack([row(q, 0), row(i, deep)], 1), np.stack([m, (m*2+up)/5**.5], 1), np.array([1., .1])))
    if not ring:
        for k, s in ((0, -1), (len(p)-1, 1)): parts.append(Mesh([[*a[k], 0], [*b[k], 0], [*b[k], deep], [*a[k], deep]], np.tile([*(d[k and -1]*s), 0], (4, 1)), [(0, 1, 2), (0, 2, 3)], .4))
    return join(parts)


def window(f):
    a, b, c, d = PANE
    x, w = (a+b)/2, b-a
    f.add("concrete", stone(w+.20, .075, .17, 21, (6, 0, 0)).turn("x", 4).move(x, c-.036, FRONT-.025))
    # Reveals, a header to each course.
    for s, u in ((1, a), (-1, b)):
        way = ((u, 0, FRONT-(.125 if s > 0 else 0)), (0, 0, s), (s, 0, 0))
        rects = layout(0, .125, c, d, (), False, None)
        rects[:, 0], rects[:, 1] = .004, .117
        bricks("front", way, rects, 23+s, lambda u, v: 0*u, foot=False, tone=.86); mortar("front", way, 0, .125, c, d, ())
    # Two sashes, painted often and long ago.
    z = FRONT-.125
    old = lambda m, k: m.shade(dirt(40+k, .2, .35)).shade((.80, .80, .74))
    for k, (u0, u1, v0, v1, back) in enumerate(((a, b, c, c+.55, 0.), (a, b, c+.52, d, .03))):
        line = [(0, .0), (0, .034, .002), (-.045, .034, .002), (-.056, .020, .001), (-.058, .012)]
        f.add("pine", old(mitred(line, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], cuts=1), k).move(0, 0, z-back))
        f.add("glass", sheet(lambda u, v: (u0+(u1-u0)*u, v0+(v1-v0)*v, 0*u+z-back+.013), 1, 1, back=False))
    # The blind hangs down behind them, two slats bent by somebody who looked out.
    rng = np.random.default_rng(8)
    for i in range(27):
        y = d-.05-.036*i
        if y < c+.05: break
        bad = {9: 26, 10: -16}.get(i, 0)

        def slat(u, v, y=y, bad=bad, lean=rng.normal(0, .0018), tip=rng.normal(.95, .05)):
            t = tip+radians_(bad)*np.exp(-((u-.68)/.16)**2)
            r = (v-.5)*.046
            return a+.05+(w-.10)*u, y+lean*(2*u-1)+r*np.sin(t)-.003*np.sin(pi*u), z-.075+r*np.cos(t)
        f.add("enamel", sheet(slat, 8 if bad else 1, 1, back=False).shade(np.array([.90, .88, .78])*rng.uniform(.75, .95)))
    for u in (a+.2, b-.2): f.add("canvas", tube([(u, d-.03, z-.05), (u, c+.02, z-.05)], .0012, n=3))
    f.add("rubber", quad((a-.05, c-.05, z-.14), (w+.1, 0, 0), (0, d-c+.1, 0)).shade(.10))
    # Bars through two straps, let into the brick.
    for k in range(8):
        u = a+.075+k*(w-.15)/7
        f.add("iron", tube([(u, c-.01, FRONT-.055), (u+.002*(k % 3), d+.01, FRONT-.055)], .0095, n=6).shade(dirt(60+k, .10, .45)))
    for y in (c+.25, d-.25): f.add("iron", box(w+.02, .040, .010, .0015).move(x, y, FRONT-.044).shade(dirt(70, .16, .45)))
    for u in (a+.04, b-.04): f.add("prints", card("rust", .06, .22).move(u, c-.17, FRONT+.0045))


radians_ = lambda d: d*pi/180
hypot_ = np.hypot


def quad(corner, a, b, cuts=(1, 1)):
    n = np.cross(a, b); n = n/np.linalg.norm(n)
    return wing_set.quad(corner, a, b, n, cuts)


def frame(f):
    """Oak frame with a light over the door. It stands almost flush, as the hinge asks."""
    x0, x1, head = .95, 1.95, 2.12
    tone = lambda k: (lambda p: np.outer(dirt(80+k, .22, .42, .35, -.02)(p), [.80, .74, .66]))
    face_z = FRONT-.006
    line = [(-.075, 0), (-.075, .292), (-.012, .292, .004), (0, .284, .003), (0, .0)]			# Jamb: distance from the opening, depth.
    for s, x in ((-1, x0), (1, x1)):
        q, n, e = section([(-q[0], *q[1:]) for q in line], .003)
        ys = [-.012, .3, 1.2, 2.47]
        rows = np.stack([np.stack([x+s*q[:, 0], np.full(len(q), y), q[:, 1]], 1) for y in ys])
        nn = np.broadcast_to(np.stack([s*n[:, 0], 0*n[:, 0], n[:, 1]], 1), rows.shape)
        # The section runs the other way round on the other side; Mesh sorts the faces by their normals.
        mesh = strip(rows, nn, e)
        if (mesh.n[:, 2]*(mesh.p[:, 2] > .29)).sum() < 0: mesh = Mesh(mesh.p, -mesh.n, mesh.t, mesh.e)
        f.add("oak", mesh.shade(tone(1+s)))
        f.add("oak", box(.014, 2.12, .042, .003, cut=(0, 8, 0)).move(x-s*.006, 1.06, .212).shade(tone(4+s)))
    for y0, y1 in ((head, head+.05), (2.47, 2.545)):
        f.add("oak", box(1.15, y1-y0, .285, .004, cut=(2, 0, 0), inner=9.).move(1.45, (y0+y1)/2, .149).shade(tone(7)))
    f.add("oak", box(1., .014, .042, .003).move(1.45, head-.006, .212).shade(tone(8)))
    f.add("oak", mitred([(0, 0), (0, .022), (-.022, .022, .002), (-.032, .006)], [(x0, head+.05), (x1, head+.05), (x1, 2.47), (x0, 2.47)], cuts=2).move(0, 0, .175).shade(tone(9)))
    f.add("glass", sheet(lambda u, v: (x0+u, head+.05+.30*v, 0*u+.180), 1, 1, back=False))
    f.add("prints", card("wire", 1., .30, u=(0, 1), v=(0, .9)).move(1.45, 2.32, .1815))
    f.add("rubber", quad((x0, head+.05, .15), (1, 0, 0), (0, .30, 0)).shade(.10))
    f.add("lead", run([(.045, -.01), (.045, .004), (.075, .013, .003), (.255, .013, .003), (.325, .001)], x0, x1, .002, ticks=(1.1, 1.3, 1.5, 1.7)).shade(dirt(90, .25, .45)))
    # Mastic along the brick, and what has crept out of it.
    wob = lumps(91, .2)
    for x in (.877, 2.023): f.add("concrete", tube([(x+.002*wob(np.array([[0, y, 0]]))[0], y, FRONT-.006) for y in np.linspace(-.1, 2.54, 9)], .008, n=4).shade((.6, .57, .5)))


def bend_tube(points, r, n=7, count=4, **kw):
    return tube(curve(points, count), r, n=n, **kw)


def lamp(f):
    """The blue lamp under its gooseneck, a wire guard round it, a battery box beside it."""
    x, y, z = 1.45, 2.62, .50
    b = fx("bluelamp")
    pivot = 2.855
    b.add("iron", lathe([(0, .016), (.030, .016), (.036, .010, .003), (.062, .006, .003), (.062, -.002)], 8, .001, axis="z").move(x, pivot, FRONT+.001))
    for k in range(3): b.add("steel", rivet(.006, .004, 6).move(x+.048*sin(k*2.09+.4), pivot+.048*cos(k*2.09+.4), FRONT+.006))
    b.add("iron", bend_tube([(x, pivot, FRONT+.01), (x, pivot+.004, FRONT+.07), (x, pivot+.035, FRONT+.14), (x, pivot+.020, z-.02), (x, 2.80, z), (x, 2.765, z)], .0105, 7, 2).shade(dirt(120, .1, .35)))
    hood = [(.020, 2.775), (.026, 2.758, .004), (.050, 2.742, .006), (.118, 2.712, .004), (.126, 2.700, .001), (.122, 2.699), (.112, 2.709), (.046, 2.728)]
    b.add("enamel", lathe(hood, 12, .002).move(x, 0, z).shade((.42, .47, .55)).shade(dirt(121, .08, .35)))
    b.add("iron", lathe([(.046, 2.735), (.046, 2.700, .002), (.040, 2.698)], 12).move(x, 0, z))
    b.add("glow", lathe([(.040, 2.702), (.066, 2.690, .010), (.074, 2.655, .010), (.074, 2.575, .014), (.062, 2.540, .014), (.030, 2.522, .010), (0, 2.519)], 12, .004).move(x, 0, z))
    for k in range(6):
        a = k*pi/3+.3
        ring = lambda r, h: (x+r*sin(a), h, z+r*cos(a))
        b.add("iron", bend_tube([ring(.052, 2.706), ring(.084, 2.680), ring(.086, 2.57), ring(.066, 2.515), ring(.012, 2.497)], .0024, 3, 1))
    for r, h in ((.087, 2.655), (.087, 2.585)): b.add("iron", tube([(x+r*sin(t), h, z+r*cos(t)) for t in np.arange(9)*2*pi/9], .0024, n=3, closed=True))
    # Box: folded sheet, lid with a hasp, a cable that somebody clipped up in a hurry.
    bx, by, d = 2.42, 2.13, .150
    grey = lambda k: dirt(130+k, .15, .35)
    b.add("enamel", box(.25, .29, d, .006, inner=9.).move(bx, by, FRONT+d/2+.004).shade(grey(0)))
    b.add("enamel", box(.262, .070, d+.012, .006, inner=9.).move(bx, by+.125, FRONT+d/2+.008).shade(grey(1)))
    b.add("zinc", box(.026, .060, .006, .001).move(bx, by+.075, FRONT+d+.016), lathe([(.010, 0), (.012, .010, .002), (0, .012)], 10, axis="z").move(bx, by+.062, FRONT+d+.018))
    b.add("brass", box(.030, .032, .012, .003).move(bx, by+.036, FRONT+d+.018), tube(curve([(bx-.009, by+.050, FRONT+d+.018), (bx-.009, by+.068, FRONT+d+.018), (bx+.009, by+.068, FRONT+d+.018), (bx+.009, by+.050, FRONT+d+.018)], 3), .0026, n=5))
    b.add("prints", card("battery", .15, .089).turn("z", .8).move(bx, by-.055, FRONT+d+.0052))
    for s in (-1, 1): b.add("iron", box(.030, .36, .004, .001).move(bx+s*.09, by-.005, FRONT+.003).shade(.8))
    wire = [(bx-.08, by+.155, FRONT+.05), (bx-.085, by+.23, FRONT+.03), (bx-.10, by+.36, FRONT+.012), (bx-.14, 2.60, FRONT+.010), (bx-.19, 2.800, FRONT+.012), (bx-.30, 2.862, FRONT+.012), (2.02, 2.850, FRONT+.016), (1.78, 2.862, FRONT+.012), (1.60, 2.853, FRONT+.012), (1.50, 2.853, FRONT+.013)]
    b.add("rubber", bend_tube(wire, .0050, 4, 2))
    for u, v in ((2.303, 2.50), (2.12, 2.857), (1.78, 2.862), (1.60, 2.853)): b.add("zinc", box(.018, .012, .013, .002).turn("z", 90 if v < 2.6 else 4).move(u, v, FRONT+.008).shade(.8))
    stain("bluelamp", F, "rust", 1.45, 2.80, .10, .10); stain("bluelamp", F, "run_b", bx, by-.145, .26, .55)


def plates(f):
    x, z = .42, FRONT+.004
    for cell, w, h, y, tilt in (("hours", .32, .32, 1.70, -.5), ("bell", .125, .0625, 1.415, .9)):
        put = lambda m: m.turn("z", tilt).move(x, y, z)
        f.add("iron", put(plate(rounded(w, h, .008, 1), .0022, .0008)))
        f.add("prints", put(card(cell, w-.002, h-.002, 3, .0012).move(0, 0, .0027)))
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)) if cell == "hours" else ((-1, 0), (1, 0)):
            head, cut = screw(.0050, 37*sx+11*sy)
            at = (sx*w*.445, sy*h*.445, .0035)
            f.add("iron", put(head.move(*at))); f.add("rubber", put(cut.move(*at)))
    # Night bell: brass rose, worn button, a pipe for its wire.
    f.add("brass", lathe([(0, .014), (.012, .014), (.014, .010, .001), (.030, .010, .004), (.036, 0)], 14, .001, axis="z").move(x, 1.325, FRONT+.001).shade(dirt(140, .03, .4)))
    f.add("porcelain", lathe([(.0108, .008), (.0108, .015, .002), (.006, .0185), (0, .019)], 10, axis="z").move(x, 1.325, FRONT+.001).shade((.82, .77, .62)))
    f.add("zinc", bend_tube([(x+.034, 1.325, FRONT+.008), (x+.055, 1.325, FRONT+.009), (x+.215, 1.332, FRONT+.009), (x+.232, 1.36, FRONT+.009), (x+.232, 2.44, FRONT+.009), (x+.232, 2.47, FRONT-.01)], .0080, 5, 2).shade(dirt(141, .3, .35)))
    for y in (1.6, 2.1): f.add("zinc", box(.045, .016, .005, .001).move(x+.232, y, FRONT+.015))
    # Mail slot: cast frame, hung flap, bright where the fingers push.
    y = .98
    f.add("brass", mitred([(0, 0), (0, .006, 0), (-.017, .008, 0), (-.020, .002)], [(x-.155, y-.048), (x+.155, y-.048), (x+.155, y+.048), (x-.155, y+.048)], cuts=1).move(0, 0, FRONT).shade(dirt(142, .06, .45)))
    flap = box(.270, .056, .005, .002, cut=(4, 2, 0)).move(0, -.028, 0).turn("x", -5).move(x, y+.028, FRONT+.005)
    f.add("brass", flap.shade(dirt(143, .05, .35)))
    f.add("prints", card("mail", .115, .043).turn("x", -5).move(x, y, FRONT+.0104))
    f.add("rubber", quad((x-.137, y-.030, FRONT+.0012), (.274, 0, 0), (0, .06, 0)).shade(.1))
    for s in (-1, 1): fix(f, "brass", [(x+s*.145, y)], FRONT+.007, .0040, 6+s, "rubber")
    stain("front", F, "run_a", x, y-.05, .26, .42)


def spout(f):
    """Scupper through the parapet, head and downpipe, which has been hit by a bumper."""
    x, z = 2.98, FRONT
    dull = lambda k: dirt(150+k, .5, .35)
    f.add("zinc", box(.20, .13, .07, .003, inner=9.).move(x, 3.18, z+.02).shade(dull(0)))
    f.add("zinc", lathe([(.115, 3.12), (.118, 3.10), (.105, 3.09, .002), (.100, 2.98, .01), (.046, 2.90, .01), (.043, 2.86)], 4, .001).turn("y", 45).move(x, 0, z+.075).shade(dull(1)))
    pipe = [(x, y, z+.062+.004*sin(y*5)-.012*np.exp(-((y-.55)/.12)**2)) for y in (2.90, 2.3, 1.95, 1.4, 1.0, .72, .55, .4, .22)]+[(x, .12, z+.085), (x, .04, z+.16), (x+.01, -.01, z+.215)]
    wide = np.array([.038]*9+[.038, .040, .042]); wide[6] = .047
    f.add("zinc", tube(pipe, wide, wide*np.array([1.]*6+[.55]+[1.]*5), 7, up=(1, 0, 0)).shade(dull(2)))
    f.add("rubber", lathe([(0, 0), (.036, 0)], 10, axis="z").turn("x", 40).move(x+.01, -.008, z+.212).shade(.15))
    for y in (2.45, 1.40, .30):
        f.add("zinc", tube([(x+.046*sin(t), y, z+.062+.046*cos(t)) for t in np.linspace(-2.3, 2.3, 6)], .0015, .014, 4, up=(0, 1, 0)).shade(.7))
        for s in (-1, 1): f.add("zinc", box(.024, .026, .004, .001).move(x+s*.050, y, z+.004).shade(.7), rivet(.004, .003, 6).move(x+s*.053, y, z+.006))
    f.add("concrete", stone(.30, .06, .46, 155).move(x+.01, -.135, z+.30))




def side():
    """What of the flanks can be seen from the lot: a corner beside the boards, the rest above them."""
    e, east = fx("side"), NORTHWARD(SIDE, 0)
    wall("side", east, -FRONT, -SCREEN, -.200, 1.9, (), True, 31)
    # Beyond the corner only courses, no bricks: it is seen along its length, over the boards.
    courses = lambda foot, long: np.array([(0, long, k*COURSE-.2, (k+1)*COURSE-.2-JOINT) for k in range(foot, 52)])
    bricks("side", east, courses(31, FRONT-BACK)+[-FRONT, -FRONT, 0, 0], 35, lambda u, v: 0*u); mortar("side", east, -FRONT, -BACK, 1.9, 3.34, ())
    capping("side", east, -FRONT-.03, -BACK+.03, 3.35, .30, 32)
    west = ((-SIDE, 0, BACK), (0, 0, 1), (-1, 0, 0))
    rects = courses(33, FRONT-BACK)
    bricks("side", west, rects, 33, lambda u, v: 0*u); mortar("side", west, 0, FRONT-BACK, 2.0, 3.34, ())
    capping("side", west, -.03, FRONT-BACK+.03, 3.35, .30, 34)
    for u, h in ((1.2, 1.3), (2.9, 1.1), (4.7, 1.3)): stain("side", east, "drip", u, 3.28, .55, h)
    stain("side", east, "foot", .10, .24, .8, .42, u=(0, .65))


# --- Door, slab, iron ----------------------------------------------------

def leaf():
    """Oak door round its hinge line, shut towards -x. Outside is +z."""
    f = fx("leaf")
    x0, x1, y0, y1, t = -.994, -.004, .018, 2.110, .0225
    wood = lambda k, dark=1.: (lambda p: np.outer(dirt(200+k, .16, .34, .42, .02)(p), np.array([.86, .78, .68])*dark))
    grain = lumps(199, .5)
    bow = lambda m: m.warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], .0016*grain(p*[1, .5, 0])], 1))
    side, top, lock, foot = .118, .120, (.865, 1.070), .262
    a, b = x0+side, x1-side
    for k, (u0, u1, v0, v1) in enumerate(((x0, a, y0, y1), (b, x1, y0, y1), (a, b, y1-top, y1), (a, b, *lock), (a, b, y0, foot))):
        f.add("oak", bow(box(u1-u0, v1-v0, 2*t-(.0006 if k > 1 else 0), .0024, cut=(0, 2 if k < 2 else 0, 0), inner=9.).move((u0+u1)/2, (v0+v1)/2, 0).shade(wood(k))))
    mid = (a+b)/2
    f.add("oak", bow(box(.085, lock[0]-foot, 2*t-.001, .002).move(mid, (lock[0]+foot)/2, 0).shade(wood(5))))
    for s in (1, -1):
        turn = lambda m: m if s > 0 else m.turn("y", 180).move(a+b, 0, 0)
        for k, (u0, u1) in enumerate(((a, mid-.0425), (mid+.0425, b))):
            c = [(u0, foot), (u1, foot), (u1, lock[0]), (u0, lock[0])]
            f.add("oak", bow(turn(mitred([(0, 0), (0, t-.002, .002), (-.010, t-.004, .003), (-.020, .008, .002), (-.060, .012, .002)], c, r=.002).shade(wood(6+k)))))
            w, h = u1-u0-.116, lock[0]-foot-.116
            f.add("oak", bow(turn(quad(((u0+u1-w)/2, foot+.058, .012), (w, 0, 0), (0, h, 0), (1, 3)).shade(wood(8+k)))))
        c = [(a, lock[1]), (b, lock[1]), (b, y1-top), (a, y1-top)]
        f.add("oak", bow(turn(mitred([(0, 0), (0, t-.002, .002), (-.012, t-.005, .003), (-.019, .004)], c, r=.002, cuts=2).shade(wood(10)))))
        g = quad((a, lock[1], .004), (b-a, 0, 0), (0, y1-top-lock[1], 0))
        f.add("glass", turn(g))
        w, h = b-a, y1-top-lock[1]
        for i in range(2):
            for j in range(3): f.add("prints", turn(card("wire", w/2, h/3).move(a+w*(i+.5)/2, lock[1]+h*(j+.5)/3, .0048)))
        kick = box(.86, .200, .0016, .0006, inner=9.).handled(.5).move(mid, .135, t+.0012)
        f.add("steel", turn(kick.shade(dirt(212+s, .10, .55, .22, .03))))
        spots = [(mid+p*.415, .135+q*.085) for p in (-1, 0, 1) for q in (-1, 1)]
        for p, q in spots: f.add("steel", turn(rivet(.0040, .0014, 6).move(p, q, t+.0020).shade(.8)))
    # Outside: a forged pull on two roses, its plate, and the lock.
    x = x0+.060
    pull = curve([(x, .94, t), (x, .942, t+.030), (x, .965, t+.048), (x, 1.07, t+.053), (x, 1.175, t+.048), (x, 1.198, t+.030), (x, 1.20, t)], 2)
    m = tube(pull, .0082, .0095, 8)
    m.e = .15+.6*smooth(.05, .12, abs(m.p[:, 1]-1.07))
    f.add("brass", box(.070, .345, .003, .0012).move(x, 1.07, t+.0015).shade(dirt(220, .05, .5)), m)
    f.add("prints", card("pull", .058, .027).move(x+.0005, 1.215, t+.0034))
    f.add("brass", lathe([(.0165, 0), (.0165, .006, .002), (.011, .009), (0, .009)], 11, axis="z").move(x, 1.335, t+.0005))
    f.add("rubber", box(.0022, .0085, .001, .0003).move(x, 1.334, t+.0098).shade(.2))
    for s in (-1, 1): fix(f, "brass", [(x+.022*s, .915), (x+.022*s, 1.225+.008)], t+.003, .0036, 220+s, "rubber")
    # Inside: the bar everybody has leant on since 1961.
    y, z = 1.005, -t
    bar = tube([(x0+.085, y, z-.072), (x0+.3, y-.001, z-.073), (-.5, y-.004, z-.074), (-.25, y-.001, z-.073), (x1-.075, y, z-.072)], .0145, n=9, caps=True)
    bar.e = .1+.8*smooth(.15, .42, abs(bar.p[:, 0]+.5))
    f.add("steel", bar.shade(dirt(222, .1, .25)))
    for u in (x0+.060, x1-.060):
        f.add("iron", box(.052, .170, .016, .003).move(u, y+.01, z-.008).shade(dirt(223, .05, .4)))
        f.add("iron", tube([(u, y+.055, z-.010), (u, y+.045, z-.050), (u, y+.005, z-.076), (u, y-.02, z-.076)], .012, .008, 6, caps=True).shade(.85))
        for q in (-.055, .075): f.add("steel", rivet(.005, .002, 6).turn("y", 180).move(u, y+q, z-.016))
    f.add("steel", box(.010, .06, .026, .002).move(x0-.002, y, 0))
    # Three butts on the outside edge, and a felt strip that has come loose at the foot.
    for y in (.24, 1.06, 1.88):
        f.add("steel", lathe([(0, -.05), (.0085, -.05, 0), (.0085, -.018, 0), (.0078, -.017, 0), (.0085, -.016, 0), (.0085, .05, 0), (0, .05)], 6).move(.004, y, t+.0050).shade(dirt(224, .05, .4)), box(.0035, .098, .042, .0008).move(-.0035, y, .001).shade(.7))
    f.add("rubber", tube([(x0+.01, y0-.002, -t+.004), (-.5, y0-.003, -t+.004), (-.12, y0-.004, -t+.002), (-.02, y0-.010, -t-.012)], .0035, .006, 5).shade(.4))
    f.add("prints", card("run_b", .6, .22, v=(0, .6)).move(-.5, .74, t+.0008))


def slab():
    f = fx("slab")
    fine = lumps(230, .35)
    chips = [((.50, 0, 1.6), .055, .028), ((1.12, 0, 1.6), .030, .012), ((2.4, 0, 1.6), .035, .016), ((2.05, 0, 1.6), .025, .010)]

    def worn(p):
        q = p.copy()
        # The middle has been walked hollow, the outer corner has settled.
        q[:, 1] += (p[:, 1] > -.05)*(-.004*np.exp(-((p[:, 0]-1.45)/.35)**2)+.0016*fine(p)-.004*(p[:, 0] < .9)*(p[:, 2]-.3))
        for at, r, d in chips:
            k = d*bump(p, at, r)
            q[:, 1] -= k; q[:, 2] -= k*.9
        return q
    cut = ([-.8, -.33, 0, .35, .6], [], [.1, .5])
    f.add("concrete", box(1.9, .34, 1.32, .014, 1, cut, inner=.03).move(1.45, -.17, .94).warp(worn).shade(dirt(231, .5, .30, -.02, -.16)))
    f.add("iron", box(1.36, .034, .005, .001, cut=(8, 0, 0)).move(1.54, -.021, 1.6015).shade((.75, .55, .42)))
    # A crack that has been filled once.
    for w, tone in ((.006, .16),): f.add("rubber", ribbon_flat([(1.02, .32), (1.06, .55), (.98, .78), (1.04, 1.02), (1.00, 1.28), (1.07, 1.592)], w, .0012).shade(tone))
    # Scraper: a blade between two posts let into the concrete.
    for s in (-1, 1): f.add("iron", tube([(.70+.115*s, -.01, 1.43), (.70+.115*s, .13, 1.43), (.70+.127*s, .148, 1.43), (.70+.137*s, .140, 1.43)], .0085, n=7, caps=True).shade((.8, .66, .56)))
    blade = box(.235, .046, .005, .0012, cut=(7, 0, 0)).move(.70, .098, 1.43).warp(lambda p: p-np.stack([0*p[:, 0], .010*np.exp(-((p[:, 0]-.70)/.07)**2)*(p[:, 1] > .1), 0*p[:, 0]], 1))
    blade.e = np.minimum(blade.e, .3)
    f.add("iron", blade)
    f.add("prints", card("oil", .5, .5, u=(.1, .9)).turn("x", -90).move(1.75, .0022, 1.2), card("moss", .85, .20).turn("x", -90).move(2.0, .0010, .42), card("foot", 1.8, .15, u=(0, .9)).move(1.45, -.095, 1.6022))


def ribbon_flat(points, wide, y):
    """A line on the ground."""
    p = curve(points, 3)
    d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    n = np.stack([-d[:, 1], d[:, 0]], 1)*wide/2*np.linspace(1.3, .5, len(p))[:, None]
    row = lambda q: np.stack([q[:, 0], np.full(len(q), y), q[:, 1]], 1)
    return strip(np.stack([row(p+n), row(p-n)], 1), np.broadcast_to([0, 1., 0], (len(p), 2, 3)), 1.)


def iron():
    """What holds the door: a crank off some old machine. Square to fit a stub."""
    f = fx("iron")
    r, sq = .011, .009
    path = curve([(0, 0, .098), (0, .0006, .02), (0, 0, -.118), (0, .006, -.140), (0, .026, -.150), (0, .094, -.152), (0, .113, -.158), (0, .120, -.176)], 3)
    shaft = tube(path, r*(1+.02*np.sin(np.arange(len(path))*1.7)), n=8)
    black = dirt(240, .05, .40)
    shaft.e = np.clip(.75-.55*np.exp(-((shaft.p[:, 2]+.02)/.05)**2)-.4*(shaft.p[:, 1] > .10), .05, 1)
    f.add("iron", shaft.shade(black))
    # Forged square: hammer marks, corners drawn out, the end dressed with a file.
    ang = (np.arange(17)-.5)*2*pi/16
    square = np.stack([np.sign(np.cos(ang))*np.minimum(1, 1.32*abs(np.cos(ang))), np.sign(np.sin(ang))*np.minimum(1, 1.32*abs(np.sin(ang)))], 1)*sq
    circle = np.stack([np.cos(ang), np.sin(ang)], 1)*r
    rows, zs, hit = [], [.094, .100, .106, .117, .128, .139, .1475, .150], lumps(241, .02)
    for z in zs:
        k = smooth(.094, .106, z)
        q = circle*(1-k)+square*k*(1. if z < .149 else .88)
        q = np.column_stack([q, np.full(17, z)])
        rows.append(q*(1+.028*hit(q)[:, None]*[1, 1, 0])); rows[-1][-1] = rows[-1][0]
    rows = np.array(rows)
    du, dv = np.gradient(rows, axis=1), np.gradient(rows, axis=0)
    du[:, 0] = du[:, -1] = rows[:, 1]-rows[:, -2]
    n = np.cross(du, dv); n /= np.linalg.norm(n, axis=2, keepdims=True)
    n = np.where((n[..., :2]*rows[..., :2]).sum(-1, keepdims=True) < 0, -n, n)
    corner = np.abs(np.abs(np.cos(ang))-np.abs(np.sin(ang))) < .4
    m = strip(rows, n, np.where(corner, .0, .35)[None].repeat(len(zs), 0))
    f.add("iron", m.shade(lambda p: .85+.15*smooth(.10, .12, p[:, 2])))
    f.add("iron", Mesh(rows[-1, :-1], np.tile([0, 0, 1.], (16, 1)), fill(rows[-1, :-1, :2]), .15))
    # Ash handle turned on a pin, dark and smooth from hands.
    z = -.178
    f.add("steel", lathe([(.013, 0), (.013, .0025, .0008), (0, .0025)], 12, axis="z").turn("y", 180).move(0, .12, z), tube([(0, .12, z+.004), (0, .12, z-.098)], .0062, n=8),
          lathe([(.012, 0), (.012, .0025, .0008), (.0085, .004), (.007, .0065, .002), (0, .0075)], 12, axis="z").turn("y", 180).move(0, .12, z-.092))
    grip = lathe([(.0070, .003), (.0118, .003, .003), (.0138, .016, .004), (.0126, .030, .01), (.0146, .055, .02), (.0140, .074, .008), (.0115, .0905, .004), (.0068, .0905)], 10, .002, 1, axis="z").turn("y", 180).move(0, .12, z)
    grip.e = np.full(len(grip.p), .8)
    crack = lumps(243, .012)
    f.add("oak", grip.shade(lambda p: np.outer(.62-.10*smooth(0, .9, crack(p*[1, 1, .12])), [1., .82, .62])))


# --- The lot -------------------------------------------------------------



HOLLOWS = ((-.9, 3.4, .95, .040), (1.9, 5.2, .70, .036), (.2, 6.9, 1.2, .034), (-3.6, 5.6, 1.3, .040), (3.05, .95, .42, .036), (6.9, 3.7, 1.1, .040), (7.3, -2.2, 1.0, .038),
           (6.6, -6.0, .7, .034), (2.75, -6.4, .60, .038), (2.55, -9.6, .55, .036), (3.2, -12.4, 1.1, .040), (7.2, -11.6, 1.0, .036), (4.6, -4.7, .8, .036), (-4.9, 2.6, .6, .034))








def fence():
    """Boards round the lot, cut by hand and never painted. The south side opens to the road."""
    f = fx("fence")
    runs = (((-6., 0, 9.2), (0, 0, -1), (1, 0, 0), 8.9, True), ((-6., 0, .30), (1, 0, 0), (0, 0, 1), 2.7, True), ((8.7, 0, SCREEN-.05), (0, 0, 1), (-1, 0, 0), 9.75, False),
            ((3.3, 0, SCREEN), (1, 0, 0), (0, 0, 1), 5.4, True), ((-1.25, 0, 9.2), (-1, 0, 0), (0, 0, -1), 4.75, False), ((8.7, 0, 9.2), (-1, 0, 0), (0, 0, -1), 4.75, False))
    rng = np.random.default_rng(260)
    lean = lumps(261, 5.)
    for k, (o, a, n, long, rails) in enumerate(runs):
        way = (o, a, n)
        # What leans leans together, boards, rails and posts.
        def tip(m):
            return m.warp(lambda p: p+np.stack([0*p[:, 0], .012*lean(p*[1, 0, 0]+k*7), (p[:, 1]+.2)*.022*lean(p*[1, 0, 0]+k*11)], 1))
        x, parts = 0., []
        while x < long-.02:
            w = min(rng.uniform(.225, .310), long-x)
            top = 2.06+rng.normal(0, .012)-(rng.uniform(.10, .5) if rng.random() < .035 else 0)
            z = rng.normal(0, .0025)
            grey = rng.uniform(.62, 1.05)*np.array([.52, .50, .46])*(1+rng.normal(0, .02, 3))
            y = [-.26, .30, top]
            gap = rng.uniform(.002, .009) if rng.random() > .05 else .020
            l, r = x+gap/2, x+w-gap/2
            cup = rng.normal(0, .003)
            rows = np.array([[[l, q, z+cup*q], [r, q, z-cup*q+rng.normal(0, .002)]] for q in y])
            rows[-1, :, 1] += rng.normal(0, .006, 2)
            m = strip(rows, np.broadcast_to([0, 0, 1.], rows.shape), .3)
            t = np.concatenate([rows[-1], rows[-1][::-1]-[0, 0, .022]])
            m = m+Mesh(t, np.tile([0, 1., 0], (4, 1)), [(0, 1, 2), (0, 2, 3)], .3)
            parts.append(m.shade(grey).shade(lambda p: 1-.45*smooth(.35, -.12, p[:, 1])-.15*smooth(1.6, 2.1, p[:, 1])))
            x += w
        f.add("pine", upon(tip(join(parts)), way))
        f.add("pine", upon(tip(sheet(lambda u, v: (long*u, -.26+2.2*v, 0*u-.026), max(2, int(long/1.5)), 1, back=False).shade(.10)), way))
        if rails:
            for y in (.28, 1.72): f.add("pine", upon(tip(box(long, .088, .038, .003, cut=(int(long/1.5), 0, 0), inner=9.).move(long/2, y, .022).shade((.40, .38, .34)).shade(dirt(262+k, .5, .4))), way))
            for u in np.arange(.5, long, 2.4): f.add("pine", upon(tip(box(.090, 2.35, .088, .004, cut=(0, 1, 0), inner=9.).move(u, .90, .082).shade((.38, .36, .33)).shade(dirt(263+k, .4, .4, .3, -.1))), way))
        else:
            nails = [quad((-.004, -.004, 0), (.008, 0, 0), (0, .008, 0)).move(u+rng.normal(0, .02), y+rng.normal(0, .010), .0045).shade((.5, .36, .28)) for u in np.arange(.07, long, .148) for y in (.28, 1.72)]
            f.add("iron", upon(tip(join(nails[::5])), way))
    for x in (-1.25, 3.95):
        f.add("pine", box(.15, 2.4, .15, .008, cut=(0, 2, 0), inner=9.).turn("z", .9 if x < 0 else -1.4).move(x, .92, 9.2).shade((.42, .40, .36)).shade(dirt(270, .4, .4, .3, -.1)))
        for y in (.35, 1.75): f.add("iron", tube([(x+(.05 if x < 0 else -.05), y, 9.10), (x+(.05 if x < 0 else -.05), y, 9.06), (x+(.05 if x < 0 else -.05), y+.07, 9.06)], .011, n=7, caps=True))


def things():
    """What stands about: stops, a post, the pole, a drum, a tyre."""
    f = fx("lot")
    rng = np.random.default_rng(280)
    for k, (x, z, yaw) in enumerate(((-4.65, 1.28, 1.5), (-2.05, 1.22, -2.), (6.9, 1.05, 12.))):
        line = [(-.11, -.03), (-.075, .118, .012), (.075, .118, .012), (.11, -.03)]
        wear = lumps(281+k, .16)
        m = run(line, -.90, .90, .008, 1, ticks=(-.82, -.4, 0, .4, .82), inner=9.)
        m = m.warp(lambda p, wear=wear, k=k: p-np.stack([0*p[:, 0], np.maximum(0, .010*wear(p)-.002)+(.055*np.exp(-((p[:, 0]-(.86, -.88, .87)[k])/.07)**2))*(p[:, 1] > .05), 0*p[:, 0]], 1))
        band = lambda p: np.where((smooth(-.1, .5, lumps(285, .10)(p)) > .42)[:, None] & (p[:, 1:2] > .02), [[.95, .80, .36]], [[.62, .60, .56]])
        f.add("concrete", m.shade(band).shade(dirt(284+k, .3, .35, .10, -.02)).turn("y", yaw).move(x, YARD, z))
        for u in (-.62, .62): f.add("iron", lathe([(.012, 0), (.012, .012, .004), (0, .014)], 7).move(u, .115, 0).turn("y", yaw).move(x, YARD, z).shade((.7, .45, .3)))
    # The post: four by four, white, struck once, letters down its face.
    split = lumps(288, .25)
    m = box(.092, 1.44, .092, .005, cut=(0, 4, 0), inner=9.).move(0, .52, 0).warp(lambda p: p+np.stack([.003*split(p), 0*p[:, 0], .003*split(p+3)], 1))
    put = lambda m: m.turn("x", 2.2).turn("z", -3.1).turn("y", 4).move(-3.37, -.16, 1.02)
    f.add("pine", put(m.shade((.92, .91, .86)).shade(dirt(289, .18, .35, .30, -.05))))
    f.add("pine", put(lathe([(.066, 1.240), (.066, 1.252, .003), (0, 1.300)], 4).turn("y", 45).shade((.8, .8, .75))))
    f.add("prints", put(card("deputies", .96, .078, u=(.08, .92)).turn("z", -90).move(0, .70, .0505)), put(card("bare", .5, .085).turn("z", 90).move(0, .16, .0500)), put(card("bare", .5, .085, u=(.3, 1)).turn("z", 90).turn("y", 90).move(.0500, .5, 0)), put(card("bare", .4, .085).turn("z", 90).turn("y", -90).move(-.0500, .3, 0)))
    # Flagpole, no flag. The rope slaps when there is wind.
    x, z = -3.95, 1.9
    f.add("concrete", lathe([(.24, -.05), (.235, .045, .012), (.10, .062, .01), (.05, .062)], 14, .01).move(x, -.16, z).shade(dirt(290, .2, .4)))
    f.add("steel", tube([(x, -.12, z), (x+.004, 1.6, z), (x, 3.6, z+.006), (x-.01, 6.6, z+.02)], [.044, .042, .036, .026], n=10).shade((.80, .80, .78)).shade(dirt(291, .5, .3)))
    f.add("brass", lathe([(.012, 0), (.02, .008), (.055, .05, .03), (.02, .098, .02), (0, .104)], 8, .01).move(x-.01, 6.6, z+.02))
    f.add("iron", tube([(x, 1.13, z+.044), (x, 1.13, z+.070)], .008, n=6), tube([(x, 1.045, z+.068), (x, 1.09, z+.078), (x, 1.17, z+.078), (x, 1.215, z+.068)], [.004, .008, .008, .004], n=6), lathe([(.03, 0), (.03, .02, .004), (0, .022)], 9, axis="z").turn("y", 0).move(x-.008, 6.52, z+.045))
    for s, sway in ((-1, .035), (1, .075)):
        line = [(x+.010*s, 1.13, z+.078), (x+.022*s, 2.2, z+.075+sway*.7), (x+.030*s, 3.8, z+.07+sway), (x+.020*s, 5.4, z+.07+sway*.6), (x-.008+.012*s, 6.52, z+.066)]
        f.add("canvas", tube(curve(line, 3), .0042, n=3).shade((.75, .72, .62)))
    wrap = [(x+.016*sin(t*2.), 1.13+.040*cos(t)*(1 if int(t/pi) % 2 else 1), z+.082+.004*sin(t*.6)) for t in np.linspace(0, 4*pi, 20)]
    f.add("canvas", tube(wrap, .0042, n=3).shade((.72, .69, .60)), tube(curve([(x+.012, 1.12, z+.085), (x+.018, 1.0, z+.09), (x+.010, .84, z+.082), (x+.016, .80, z+.080)], 3), .0040, n=3).shade((.7, .67, .58)))
    # Oil drum by the east fence, with rain on its lid.
    r, h = .286, .875
    prof = [(.0, .012), (r-.02, .012), (r-.012, .012), (r+.004, 0), (r+.004, .014), (r, .03), (r, .27), (r+.009, .285), (r, .30), (r, .575), (r+.009, .59), (r, .605), (r, h-.03), (r+.004, h-.014), (r+.004, h), (r-.012, h-.002), (r-.016, h-.020), (0, h-.018)]
    rust = lumps(295, .22)
    skin = lambda p: np.where((rust(p)+.5*rust(p*3.1)+.5*smooth(.18, .0, p[:, 1]) > .42)[:, None], [[.36, .19, .11]], [[.20, .25, .29]])*np.where(smooth(.6, .7, rust(p*.6+4)) > .5, .8, 1.)[:, None]
    m = lathe(prof, 10, .002).warp(lambda p: p-p*[1, 0, 1]*(.10*bump(p, (.10, .42, .27), .11))[:, None])
    f.add("enamel", m.shade(skin).turn("y", 200).move(8.24, YARD, .55))
    f.add("glass", lathe([(r-.018, h-.012), (0, h-.012)], 20).move(8.24, YARD, .55))
    f.add("iron", lathe([(.03, 0), (.03, .012, .003), (0, .012)], 8).move(8.10, h+YARD-.018, .63))
    for k, (a, b) in enumerate((((8.60, -.15, 2.5), (8.63, 1.2, 2.0)), ((8.56, -.15, 2.3), (8.64, 1.02, 2.4)))):
        a, b = np.array(a), np.array(b)
        d = b-a
        m = box(.14, np.linalg.norm(d), .03, .003, inner=9.).turn("y", 90).turn("x", degrees(atan2(d[2], d[1])))
        f.add("pine", m.move(*((a+b)/2)).shade((.45, .43, .39)).shade(dirt(297+k, .3, .4)))


def weeds():
    """Dry grass and dock along the feet of everything nobody drives over."""
    f = fx("weeds")
    rng = np.random.default_rng(300)
    spots = []
    def along(a, b, n, off):
        for _ in range(n):
            t = rng.random()**.9
            spots.append((np.array(a)*(1-t)+np.array(b)*t+rng.normal(0, .02, 2)+np.array(off)*rng.uniform(.3, 1.6), rng.uniform(.5, 1.2)))
    along((-3.2, .3), (.3, .3), 9, (0, .045)); along((2.45, .3), (3.3, .3), 5, (0, .045)); along((3.3, .3), (3.3, -.45), 3, (.045, 0)); along((3.4, SCREEN), (8.6, SCREEN), 6, (0, .12))
    along((8.65, -.4), (8.65, 9.), 7, (-.06, 0)); along((-5.95, .5), (-5.95, 9.), 6, (.12, 0)); along((-5.9, .35), (-3.4, .35), 6, (0, .1))
    along((-5.9, 9.1), (-1.4, 9.1), 5, (0, -.07)); along((4.1, 9.1), (8.6, 9.1), 5, (0, -.07)); along((-3.5, 1.08), (-3.25, .95), 3, (0, .05)); along((.48, .4), (.48, 1.5), 4, (-.03, 0)); along((-4.1, 1.75), (-3.8, 2.05), 4, (0, 0)); along((8., .5), (8.4, 1.6), 4, (0, 0))
    rows = {"blade_a": [], "blade_b": [], "blade_c": []}
    out = []
    for (x, z), size in spots:
        y = YARD-.008
        for _ in range(int(rng.integers(2, 4))):
            a, tall, wide = rng.uniform(0, 2*pi), size*rng.uniform(.08, .27), rng.uniform(.0022, .0045)
            way, out_ = np.array([sin(a), 0, cos(a)]), rng.uniform(.15, .95)
            side = np.array([cos(a), 0, -sin(a)])
            root = np.array([x, y, z])+way*rng.uniform(0, .022)
            q1 = root+way*tall*out_*.35+[0, tall*.62, 0]
            q2 = root+way*tall*out_+[0, tall*(1-.45*out_), 0]
            P = np.array([root-side*wide, root+side*wide, q1+side*wide*.8, q1-side*wide*.8, q2])
            n = np.cross(side, q1-root); n = n/np.linalg.norm(n); n = n if n[1] > 0 else -n
            n = n*.6+np.array([0, .8, 0]); n /= np.linalg.norm(n)
            c = face(("blade_a", "blade_b", "blade_b", "blade_c")[rng.integers(4)])
            uv = [[c[0], c[1]+c[3]], [c[0]+c[2], c[1]+c[3]], [c[0]+c[2]*.9, c[1]+c[3]*.4], [c[0]+c[2]*.1, c[1]+c[3]*.4], [c[0]+c[2]*.5, c[1]]]
            out.append(Mesh(P, np.tile(n, (5, 1)), [(0, 1, 2), (0, 2, 3), (3, 2, 4)], 1., uv).shade(np.array([.45, .45, .75, .75, 1.])*rng.uniform(.55, 1.)))
        if rng.random() < .15:
            for _ in range(4):
                a, long = rng.uniform(0, 360), size*rng.uniform(.10, .17)
                leaf = sheet(lambda u, v: ((u-.5)*long*.34*np.sin(pi*np.clip(v*.92+.08, 0, 1))**.7, .012+long*.55*np.sin(v*1.9), v*long*.95), 1, 2, face("leaf"), back=False)
                out.append(leaf.turn("y", a).move(x, y, z).shade(rng.uniform(.5, .9)))
    f.add("prints", *out)


# --- Evidence on the counter ---------------------------------------------

def reel():
    """Small wooden reel flat on its flange. Origin in the middle of its underside, +z to whoever looks."""
    f = fx("reel")
    R, tall, thick, r = .16, .250, .018, .009
    rng = np.random.default_rng(500)
    for y, way in ((thick/2, 1), (tall-thick/2, -1)):
        edge = np.linspace(-R, R, 5)
        for i in range(4):
            a, b = edge[i]+.0006, edge[i+1]-.0006
            c1 = R*np.sin(np.linspace(np.arcsin(max(-1., a/R)), np.arcsin(min(1., b/R)), 9))
            c0 = np.sqrt(np.maximum(0, R*R-c1**2))
            pts = [(-c, u) for c, u in zip(c0, c1)][::-1]+[(c, u) for c, u in zip(c0, c1)]
            pts = [q for k, q in enumerate(pts) if hypot(q[0]-pts[k-1][0], q[1]-pts[k-1][1]) > .003]
            m = plate(pts, thick/2, .0012, .006).shade(np.array([.62, .54, .42])*rng.uniform(.74, 1.05)).shade(dirt(501+i, .06, .45))
            lift = rng.normal(0, .0003)
            for flip in (-90, 90):
                if flip > 0: continue		# Nobody sees either from below.
                f.add("pine", m.turn("x", flip).turn("y", 8 if way > 0 else -5).move(0, y+lift, 0))
    top = lambda m: m.turn("x", -90).turn("y", -5).move(0, tall, 0)
    f.add("prints", top(card("reel", .300, .300)).move(0, .0008, 0))
    f.add("iron", top(lathe([(.036, 0), (.036, .002, .0005), (.016, .002, .0005), (.016, -.010)], 18, axis="z")).shade((.75, .52, .40)))
    f.add("rubber", top(lathe([(.0165, 0), (0, 0)], 12, axis="z")).move(0, .0004, 0).shade(.06))
    for k in range(4):
        a = k*pi/2+.4
        f.add("steel", top(lathe([(.0072, 0), (.0066, .0040, .0008), (0, .005)], 6, axis="z").move(.078*cos(a), .078*sin(a), .0003)).shade((.75, .6, .5)))
    # Turns of cable, never quite side by side. The last ones have slipped.
    n, pts, line = 11, np.tile([-1.25, 0, 1.25], 11), []
    for k in range(n):
        c = thick+.0015+r+k*(tall-2*thick-.003-2*r)/(n-1)
        out = .112+rng.normal(0, .0010)-(.007 if k in (8, 9) else 0)
        line += [(out+r*cos(t), c+r*sin(t)) for t in pts[:3]]
    q, ang, wob = np.array(line), np.arange(25)*2*pi/24, lumps(507, .16)
    rows = np.stack([np.stack([q[:, 0]*sin(a), q[:, 1]+.0010*wob(np.stack([q[:, 1], 0*q[:, 0]+cos(a)*.1, 0*q[:, 0]+sin(a)*.1], 1)), q[:, 0]*cos(a)], 1) for a in ang])
    rows[-1] = rows[0]
    normal = np.stack([np.stack([np.cos(pts)*sin(a), np.sin(pts), np.cos(pts)*cos(a)], 1) for a in ang])
    f.add("rubber", strip(rows, normal, .8).shade(dirt(508, .1, .4)))


def cable():
    """The loose end beside it, cut with one bite of a good cutter, and its tag."""
    f = fx("cable")
    r = .009
    path = curve([(-.111, .118, -.035), (-.119, .108, .035), (-.127, .068, .105), (-.112, .024, .172), (-.066, .0098, .212), (0, .0092, .226), (.075, .0092, .236), (.150, .0100, .272)], 3)
    # The black sheath of the reel has been stripped off here. Out of it come four pairs in
    # cotton, laid round each other.
    way = np.gradient(path, axis=0)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    at = lambda d: np.stack([np.interp(d, far, path[:, k]) for k in range(3)], -1)
    sheath, whole = .115, far[-1]
    f.add("rubber", tube(at(np.linspace(0, sheath, 9)), r, n=12).shade(dirt(510, .06, .35)))
    f.add("rubber", tube(at(np.array([sheath-.002, sheath+.0002, sheath+.0003])), np.array([r, r, .0062]), n=12).shade(.5))
    rng = np.random.default_rng(511)
    d = np.linspace(sheath-.012, whole, 48)
    line = at(d)
    fore = np.gradient(line, axis=0); fore /= np.linalg.norm(fore, axis=1)[:, None]
    side_ = np.cross([0, 1., 0], fore); side_ /= np.linalg.norm(side_, axis=1)[:, None]
    up = np.cross(fore, side_)
    # Brown, green, bone, blue: what forty years in a ditch leave of them.
    for k, colour in enumerate(((.30, .20, .15), (.22, .25, .19), (.56, .51, .41), (.19, .22, .26))):
        t = d*2*pi/.075+k*pi/2+.2*np.sin(d*60+k)
        # Behind the tag they lie close. At the cut they spring apart.
        loose = np.clip((d-whole+.035)/.035, 0, 1)**1.6
        wide = .0043+.0058*loose
        turn = lambda a, q: np.cos(a)[:, None]*side_+np.sin(a)[:, None]*q
        mid = line+wide[:, None]*turn(t, up)
        stop = 48-(0, 2, 1, 3)[k]
        f.add("cotton", tube(mid[:stop], .0032*(1+.05*np.sin(d[:stop]*900+k)), n=8).shade(np.array(colour)).shade(dirt(515+k, .012, .25)))
        ahead = mid[stop-1]-mid[stop-2]; ahead /= np.linalg.norm(ahead)
        across = np.cross(up[stop-1], ahead); across /= np.linalg.norm(across)
        for s in (-1, 1):
            root = mid[stop-1]+s*.0016*across
            f.add("copper", tube([root-.002*ahead, root+.0065*ahead+.0006*s*across, root+.0068*ahead+.0006*s*across], np.array([.0007, .0007, .0001]), n=4).shade((.45, .36, .30)))
        # Threads that have come loose from the braid.
        for _ in range(7):
            a = rng.uniform(0, 2*pi)
            out = cos(a)*across+sin(a)*np.cross(ahead, across)
            root = mid[stop-1]+.0026*out-ahead*rng.uniform(0, .003)
            tip = root+ahead*rng.uniform(.002, .006)+out*rng.uniform(.0005, .0032)
            f.add("cotton", tube([root, (root+tip)/2+.0006*out, tip], np.array([.00026, .0002, .00008]), n=3).shade(np.array(colour)*1.25))
    # The tag leans on the cable, wired to it the way linemen do it: two turns and a twist.
    lump = lumps(512, .03)
    bent = lambda x, y, z: .0007*lump(np.stack([x, y, z], -1))-1.1*x**2
    tag = plate(rounded(.050, .030, .0035, 3), .0020, .0006, .003).warp(lambda p: p+np.stack([0*p[:, 0], 0*p[:, 0], bent(p[:, 0], p[:, 1], 0*p[:, 2])], 1))
    figures = sheet(lambda u, v: ((u-.5)*.0485, (v-.5)*.0285, .00275+bent((u-.5)*.0485, (v-.5)*.0285, 0*u)), 8, 4, face("tag"), back=False)
    pose = lambda m: m.turn("z", 3.).turn("x", -52).turn("y", 6).move(*LOOSE)
    back = plate(rounded(.050, .030, .0035, 3), .0004, .0002, .003).turn("y", 180)
    f.add("lead", pose(tag.shade(dirt(513, .02, .25))), pose(back).shade(.8), pose(lathe([(.0030, 0, 0), (.0026, .0006, 0), (.0016, .0004, 0)], 10, axis="z").move(0, .0118, .0021)).shade(.7))
    f.add("prints", pose(figures))
    hole = pose(Mesh([[0, .0118, .003], [0, .0118, -.002], [0, .0165, .001]], np.tile([0, 0, 1.], (3, 1)), [(0, 1, 2)])).p
    c = path[np.abs(path[:, 0]-hole[0, 0]).argmin()]
    for k in range(2): f.add("copper", tube([(hole[0, 0]+.0030*(k-.5)+.001*sin(t), c[1]+.0098*sin(t), c[2]+.0098*cos(t)) for t in np.arange(8)*2*pi/8], .0007, n=3, closed=True).shade((.55, .42, .33)))
    f.add("copper", tube(curve([c+[0, .0098, .001], hole[2]+[0, .0014, 0], hole[0], hole[1], hole[2]+[.001, .0004, -.001], c+[.003, .0105, .002], c+[.010, .0125, .004]], 3), .0007, n=4).shade((.55, .42, .33)))


# --- Shelter, sight, export ----------------------------------------------

# Between the truck and the slab, and in the doorway. Nobody stands anywhere else.
EYES = ((.20, 2.70), (1.00, 1.75), (1.6, 8.6)), ((1.00, 1.90), (1.10, 1.70), (-1.6, 1.6))


def finish(names, thin=True):
    """Shelter for some fixtures by themselves, and only those faces anybody can see."""
    whole = dict(shop.fixtures)
    for name in [n for n in whole if n not in names]: del shop.fixtures[name]
    shift = lambda way: [setattr(f, "parts", {k: [m.move(*[way*q for q in MOVES[n]]) for m in v] for k, v in f.parts.items()}) for n, f in shop.fixtures.items() if n in MOVES]
    shift(1)
    solid = [m for _, _, m in later]
    # The room behind the wall, which somebody else models.
    solid += [shapes.box(b-a, d-c, .02, .001).move((a+b)/2, (c+d)/2, -.012) for a, b, c, d in ((-3.3, .94, -.3, 3.3), (1.96, 3.3, -.3, 3.3), (.94, 1.96, 2.13, 3.3))] if thin else []
    flat = {n: {k: f.parts.pop(k) for k in ("prints", "glow") if k in f.parts} for n, f in shop.fixtures.items()}
    wing_set.sheltered(solid)
    for n, parts in flat.items(): shop.fixtures[n].parts.update(parts)
    if thin:
        wing_set.STANDS, wing_set.FREE, wing_set.WHOLE, wing_set.SHEER = EYES, ((-6, 8.7), (-14, 9.2)), {"side"}, {"prints", "glass"}
        wing_set.in_sight(solid, 1600)
    shift(-1)
    done = dict(shop.fixtures)
    shop.fixtures.clear(); shop.fixtures.update({n: done.get(n, f) for n, f in whole.items()})


def build():
    shop.fixtures.clear()
    for make in (front, side, leaf, slab, iron, fence, things, weeds, reel, cable): make()
    finish(["front", "bluelamp", "side", "slab", "fence", "lot", "weeds"])
    for name in ("leaf", "iron"): finish([name], thin=False)
    finish(["reel", "cable"], thin=False)
    for name, stock, m in later: fx(name).add(stock, m)
    # The loose end is modelled where it lies beside the reel. It goes round its tag.
    f = shop.fixtures["cable"]
    f.parts = {k: [m.move(*-LOOSE) for m in v] for k, v in f.parts.items()}
    shop.export(OUT, "tools/town/cells/outside.py")


if __name__ == "__main__":
    build()
