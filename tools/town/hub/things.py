"""Everything of the hub that is not a person. Metres, Y up, front towards +Z.

python3 tools/town/hub/things.py [NAME ...]   writes game/town/hub/things.glb and shades.png
"""
import sys
from math import cos, pi, sin

import numpy as np
from PIL import Image

from works import OUT, Mesh, Thing, export, ground, join  # first: it opens the way to the other tools
from hall_shapes import box, curve, lathe, lumps, plate, rounded, sheet, smooth, tube
from papers import CELLS, SIZE


def cell(name):
    x, y, w, h = CELLS[name]
    return (x+1)/SIZE, (y+1)/SIZE, (w-2)/SIZE, (h-2)/SIZE


def card(name, w, h, bend=None, fine=(1, 1), back=False, part=(0., 0., 1., 1.)):
    """A print facing +Z. bend takes (u, v) and says how far it stands off."""
    f = (lambda u, v: ((u-.5)*w, (v-.5)*h, 0*u)) if bend is None else (lambda u, v: ((u-.5)*w, (v-.5)*h, bend(u, v)))
    return sheet(f, *fine, cell(name), back=back, rim=1., part=part)


def flat(mesh):
    """What faced the viewer now lies on its back, head away."""
    return mesh.turn("x", -90)


def rod(a, b, r, n=10, caps=True):
    return tube([a, b], r, n=n, caps=caps)


def screw(r=.003, slot=20.):
    return lathe([(r, -.0004), (r, r*.3), (r*.6, r*.45), (0, r*.5)], 10, .0002, axis="z").kept(.3)+box(r*1.7, r*.3, .0003, .0001).turn("z", slot).move(0, 0, r*.5).shade(.25)


# --- On the desk ---------------------------------------------------------

def speaker():
    """The key, its bezel and its lamp, in the frame of the slope under the figures. +Z leaves the phone."""
    seat = Thing("speaker_seat", .012)
    seat.add("ivory_dark", plate(rounded(.0640, .0172, .0022, 4), .0010, .0004))
    seat.add("grille", plate(rounded(.0390, .0126, .0012, 3), .0013, .0002).move(-.0095, 0, 0))
    seat.add("steel", lathe([(.0040, 0), (.0040, .0016), (.0034, .0021), (.0029, .0021)], 18, .0002, axis="z").move(.0215, 0, .0008))
    key = Thing("speaker_key", .012)
    cap = box(.0368, .0106, .0060, .0012, seg=2, cut=(8, 3, 0))
    dish = cap.p.copy(); dish[:, 2] -= .0005*np.clip(1-(cap.p[:, 1]/.005)**2, 0, 1)*(cap.p[:, 2] > .002)
    key.add("ivory", cap.like(dish, cap.n))
    key.add("print", card("speaker", .0330, .0086, lambda u, v: .0036-.0005*np.clip(1-((v-.5)*.0086/.005)**2, 0, 1), (1, 4)))
    lens = lathe([(.0028, 0), (.0028, .0010), (.0021, .0024), (.0010, .0031), (0, .0033)], 14, .0002, axis="z")
    lamp = Thing("speaker_lamp", .012).add("amber_lens", lens)
    plate_ = Thing("speaker_plate", .012)
    plate_.add("worn", plate(rounded(.0640, .0172, .0022, 4), .0012, .0004))
    plate_.add("print", card("plate", .0560, .0150).move(0, 0, .0016))
    for s in (-1, 1): plate_.add("steel", screw(.0017, 30*s+10).move(s*.0296, 0, .0012))
    return [seat, key, lamp, plate_]


def paper(name, title, w, h, seed, lift=.004, wave=.0006, fine=(12, 14)):
    """One sheet lying on a desk. A corner or two have come up."""
    rng = np.random.default_rng(seed)
    k, slow = rng.uniform(.1, 1., 4)*lift, lumps(seed, .11)

    def rise(u, v):
        corner = sum(l*np.maximum(0, 1-np.hypot(u-i, v-j)/.42)**2 for l, (i, j) in zip(k, ((0, 0), (1, 0), (0, 1), (1, 1))))
        return .0007+corner+wave*(1+slow(np.stack([u*w, v*h, 0*u], -1)))
    t = Thing(name, .02, floor=0.)
    m = sheet(lambda u, v: ((u-.5)*w, rise(u, v), (.5-v)*h), *fine, cell(title), back=False, rim=1.)
    return t.add("print", m)


def cable():
    """The end of Dell's cable: lead sheath, paper, six pairs, and the tag wired to it."""
    t = Thing("cable", .03, floor=0.)
    path = curve([(-.150, .0125, .062), (-.095, .0115, .034), (-.030, .0110, .008), (.040, .0112, .000), (.088, .0120, .004)], 7)
    r = .0108+.0004*np.sin(np.arange(len(path))*1.7)
    t.add("lead", tube(path, r, n=14, caps=True, e=.8))
    end, way = path[-1], (path[-1]-path[-2])/np.linalg.norm(path[-1]-path[-2])
    t.add("tan", tube([end-way*.002, end+way*.010, end+way*.017], [.0088, .0086, .0074], n=12, caps=True))
    rng = np.random.default_rng(6)
    for i in range(12):
        a = i*2*pi/12+rng.normal(0, .15)
        o = np.array([0, cos(a), sin(a)])*rng.uniform(.0035, .0066)
        p0 = end+way*.012+o
        out = np.array([rng.uniform(.025, .052), max(-.006, o[1]*rng.uniform(1, 4)), o[2]*rng.uniform(2.5, 6.5)])
        p2 = p0+out; p2[1] = max(p2[1], .0016)
        p1 = p0+out*[.45, 1.0, .40]+[0, .003, 0]
        t.add(f"wire_{i % 6}", tube(curve([p0, p1, p2], 4), .00085, n=5, caps=True))
        tip = p2-p1; tip /= np.linalg.norm(tip)
        t.add("copper", tube([p2, p2+tip*.006], .0004, n=4, caps=True))
    # Its other end was cut clean, long ago.
    t.add("copper", lathe([(.0072, 0), (.0072, .0005), (0, .0006)], 12, .0001, axis="x").turn("y", 150).move(*(path[0]+[-.0004, 0, .0002])))
    loop = [(.0+.013*cos(a)*0+.004*sin(3*a), .0112+.0135*cos(a), .006+.0135*sin(a)) for a in np.linspace(0, 2*pi, 17)[:-1]]
    t.add("zinc", tube(loop, .0007, n=5, closed=True))
    t.add("zinc", tube(curve([(.002, .004, .019), (.004, .003, .030), (.006, .003, .037)], 3), .0007, n=5))
    tag = plate(rounded(.046, .023, .003, 3), .0016, .0004)+Mesh(np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3), int))
    put = lambda m: flat(m).turn("y", -14).move(.012, .0006, .0475)
    t.add("lead", put(tag)); t.add("print", put(card("tag", .0445, .0220).move(0, 0, .0021)))
    return t


def mug(name, up, full=False):
    """County relief cup: white enamel, blue rim, chipped. Upside down unless somebody drinks from it."""
    t = Thing(name, .05, floor=0. if up else 0.)
    R, H, w = .0405, .078, .0016
    body = lathe([(0, .0016), (R-.010, .0016), (R-.004, .004), (R-.001, .012), (R, H-.002), (R+.0012, H), (R-.0004, H+.0006), (R-w, H-.002), (R-w-.001, .012), (R-w-.005, .0052), (0, .0045)], 28, .0010, seg=2)
    rim = lathe([(R+.0006, H-.0040), (R+.0018, H-.0004), (R+.0002, H+.0012), (R-w-.0006, H-.0006), (R-w-.0003, H-.0040)], 28, .0005)
    grip = tube(curve([(R-.001, H*.80, 0), (R+.015, H*.84, 0), (R+.0265, H*.62, 0), (R+.021, H*.36, 0), (R-.001, H*.27, 0)], 5), .0052, .0024, n=8, up=(0, 0, 1))
    parts = [("enamel", body), ("enamel_edge", rim), ("enamel", grip)]
    if full: parts.append(("coffee", lathe([(R-w-.0008, H*.80), (0, H*.80)], 24, .0002)))
    turn = (lambda m: m) if up else (lambda m: m.turn("x", 180).move(0, H+.0006, 0))
    for s, m in parts: t.add(s, turn(m))
    return t


def recorder():
    """Pocket dictation machine, 1986. It keeps the last call of the red line."""
    t = Thing("recorder", .02, floor=0.)
    W, D, H = .062, .118, .021
    t.add("case", box(W, H, D, .0032, seg=2).move(0, H/2+.0006, 0))
    top = H+.0006
    t.add("steel", box(W-.006, .0010, .040, .0004).move(0, top, -.032))
    for i in range(7): t.add("grille", box(W-.018, .0004, .0016, .0002).move(0, top+.0006, -.046+.0046*i))
    t.add("charcoal", box(W-.014, .0014, .040, .0006).move(0, top+.0001, .016))
    t.add("grille", box(.034, .0006, .017, .0003).move(0, top+.0008, .018))
    for s in (-1, 1):
        t.add("ivory", lathe([(.0046, 0), (.0046, .0007), (.0022, .0008)], 12, .0002).move(s*.0085, top+.0010, .018))
        t.add("dark", lathe([(.0021, 0), (.0021, .0004), (0, .0004)], 6, .0001).move(s*.0085, top+.0016, .018))
    t.add("print", flat(card("recorder", .0300, .0110, part=(0, .1, 1, .8))).move(-.008, top+.0010, .0300))
    t.add("print", flat(card("tape", .0180, .0070)).move(.0, top+.0014, .0065))
    for i, s in enumerate(("ivory_dark", "ivory_dark", "yellow")): t.add(s, box(.0125, .0040, .0090, .0010, seg=2).move(-.0165+.0165*i, top+.0012, .0465))
    t.add("steel", box(.0030, .0060, .018, .0008).move(W/2, H*.6, -.010))
    t.add("red_lens", lathe([(.0016, 0), (.0014, .0010), (0, .0014)], 10, .0002).move(W/2-.006, top, -.0085))
    t.add("black", tube(curve([(-W/2+.002, .013, -.054), (-W/2-.014, .006, -.064), (-W/2-.030, .0022, -.040), (-W/2-.026, .0018, .006), (-W/2-.012, .0018, .010), (-W/2-.018, .0020, -.030), (-W/2+.001, .011, -.055)], 5), .0013, n=5))
    return t


# --- Where the room turns into the hall ---------------------------------

def hooks():
    """A painted board on the wall with two brass hooks, the charger under it."""
    t = Thing("hook_board", .05)
    W, H = .215, .455
    t.add("olive", box(W, H, .016, .003, cut=(0, 6, 0)).move(0, 0, .008).shade(lambda p: 1-.16*lumps(4, .13)(p)))
    for x in (-.092, .092):
        for y in (-.21, .21): t.add("steel", screw(.0042, 40*x*9+y*70).move(x, y, .016))
    # Hook for the flashlight's ring.
    x, y = -.055, .150
    t.add("brass", plate(rounded(.020, .034, .004, 4, x, y), .0024, .0006, base=0.).move(0, 0, .016))
    t.add("brass", tube(curve([(x, y+.004, .018), (x, y-.001, .032), (x, y-.013, .041), (x, y-.012, .052), (x, y+.002, .056)], 6), .0026, n=8, caps=True))
    for dy in (-.012, .012): t.add("steel", screw(.0022, 15).move(x, y+dy, .0184))
    t.add("print", card("flash", .070, .0155).move(x, y+.040, .0163)); t.add("print", card("note", .058, .0230, lambda u, v: .0003+.004*np.maximum(0, .25-v)**1.5, (1, 5)).turn("z", 1.5).move(x, y-.300, .0163))
    # Charger: a drop-in cup of black plastic on a shelf bracket, cord to the skirting.
    c, cy = .052, -.118
    t.add("charcoal", box(.074, .058, .056, .005, seg=2, skip="y").move(c, cy, .016+.028))
    t.add("grille", box(.054, .003, .034, .0010).move(c, cy+.0285, .016+.028).shade(.5))
    for s in (-1, 1): t.add("charcoal", box(.0085, .010, .050, .002).move(c+s*.0325, cy+.032, .044))
    t.add("charcoal", box(.066, .010, .0085, .002).move(c, cy+.032, .0665))
    t.add("print", card("charger", .062, .0145).move(c, cy-.013, .0723))
    t.add("green_lens", lathe([(.0022, 0), (.0020, .0012), (0, .0018)], 10, .0002, axis="z").move(c+.027, cy+.012, .0722))
    t.add("black", tube(curve([(c+.030, cy-.022, .030), (c+.048, cy-.050, .026), (c+.055, cy-.16, .014), (c+.053, cy-.42, .008), (c+.057, cy-.72, .008), (c+.055, cy-1.02, .010)], 6), .0026, n=6))
    return t


def flashlight():
    """Two-cell steel flashlight hanging lens down from the ring in its tail."""
    t = Thing("flashlight", .03)
    k = 11
    ribs = []
    for i in range(k): ribs += [(.0190, -.050-.008*i, .0005), (.0202, -.0520-.008*i, .0005), (.0202, -.0555-.008*i, .0005), (.0190, -.0575-.008*i, .0005)]
    t.add("worn", lathe([(0, -.010), (.0120, -.011), (.0185, -.016), (.0200, -.022), (.0200, -.034), (.0190, -.038), *ribs, (.0190, -.146), (.0205, -.150), (.0215, -.158), (.0275, -.172), (.0300, -.180), (.0300, -.202), (.0285, -.205), (.0255, -.205)], 26, .0009))
    t.add("grille", lathe([(.0258, -.2035), (0, -.2035)], 20, .0002).shade(.7))
    t.add("red_lens", box(.0090, .020, .0050, .0018, seg=2).move(0, -.105, .0205).shade(1.1)); t.add("steel", box(.0130, .032, .0030, .0010).move(0, -.105, .0192))
    t.add("worn", tube([(.0095*cos(a), .0010+.0095*sin(a), 0) for a in np.linspace(0, 2*pi, 21)[:-1]], .0014, n=6, closed=True))
    t.add("print", sheet(lambda u, v: (.0212*np.sin((u-.5)*1.7), -.072+(v-.5)*.0165, .0212*np.cos((u-.5)*1.7)), 6, 1, cell("county"), back=False))
    return t


def handset():
    """The hand radio, foot in the charger. Its aerial leans a little."""
    t = Thing("handset", .03)
    W, H, D = .058, .168, .036
    body = box(W, H, D, .0060, seg=3, cut=(0, 5, 0)).move(0, H/2, 0)
    body.p[:, 2] -= .004*smooth(.05, .16, body.p[:, 1])
    t.add("charcoal", body)
    f = D/2+.0003
    for i in range(8): t.add("grille", box(.034, .0016, .0008, .0003).move(0, .068+.0048*i, f-.0015))
    t.add("print", card("county", .036, .0100).move(0, .1130, f-.0022)); t.add("black", box(.0085, .054, .020, .003, seg=2).move(-W/2-.001, .100, -.002))
    t.add("yellow", box(.0088, .018, .0125, .003, seg=2).move(-W/2-.002, .114, -.002))
    for x, r, h in ((-.017, .0068, .012), (.000, .0062, .010)):
        t.add("black", lathe([(r, 0), (r, h-.001), (r-.001, h), (0, h)], 14, .0005).move(x, H-.001, -.003)); t.add("ivory", box(.0010, .0005, .0040, .0002).move(x, H+h-.0009, .001))
    t.add("black", tube(curve([(.019, H-.004, -.003), (.0192, H+.03, -.0035), (.0205, H+.10, -.0065), (.0212, H+.158, -.0085)], 5), [.0062]*3+[.0050]*9+[.0042]*4, n=10, caps=True))
    t.add("steel", lathe([(.0078, 0), (.0078, .005), (.006, .006)], 14, .0005).move(.019, H-.001, -.003))
    # Curly cord to a lapel microphone clipped on the side.
    n = 9*22
    a = np.linspace(0, 2*pi*22, n)
    s = np.linspace(0, 1, n)
    base = np.stack([W/2+.010+.018*np.sin(s*pi), .150-.115*np.sin(s*pi)**.8-.012*s, .006+0*s], 1)
    t.add("black", tube(base+np.stack([.0038*np.cos(a), 0*a, .0038*np.sin(a)], 1)*np.minimum(1, np.minimum(s, 1-s)*14)[:, None], .0011, n=4))
    return t


# --- Next door -----------------------------------------------------------

BED = (1.70, .56)


def canvas(name, y, w=BED[0], d=BED[1], sag=.028, legs=True):
    """A folding relief cot: two rails, cross legs, canvas laced over them."""
    t = Thing(name, .22, floor=0.)
    slow = lumps(7+len(name), .4)

    def bed(u, v):
        x, z = (u-.5)*w, (v-.5)*d
        return x, y-sag*np.clip(1-(z/(d/2-.02))**2, 0, 1)*(1-.35*(2*u-1)**6)+.0035*slow(np.stack([x, 0*x, z], -1)), z
    t.add("canvas", sheet(bed, 26, 12, None, thick=.0015, back=True, rim=.6))
    for s in (-1, 1):
        z = s*(d/2-.004)
        t.add("canvas", tube([(x, y-.006, z) for x in np.linspace(-w/2+.05, w/2-.05, 7)], .0165, .0175, n=10, e=.8))
        t.add("pine", rod((-w/2-.015, y-.006, z), (w/2+.015, y-.006, z), .0135, 10))
        for x in np.linspace(-w/2+.11, w/2-.11, 9): t.add("pillow", tube([(x-.004, y+.011, z-s*.004), (x, y+.013, z), (x+.004, y+.011, z+s*.004)], .0013, n=4))
    t.add("print", flat(card("stencil", .62, .080)).move(0, y-.0245, d*.22).warp(lambda p: p+np.stack([0*p[:, 0], .0135*np.abs(p[:, 2]/(d/2))**2, 0*p[:, 0]], 1)))
    if legs:
        for x in (-w/2+.10, 0, w/2-.10):
            for s in (-1, 1): t.add("pine", box(.030, np.hypot(y-.01, d-.05), .015, .003).turn("x", s*np.degrees(np.arctan2(d-.05, y-.01))).move(x+s*.010, (y-.006)/2, 0))
            t.add("steel", rod((x-.026, (y-.006)/2, 0), (x+.026, (y-.006)/2, 0), .0055, 8))
    return t


def bunk():
    """Civil defence bunk for three, steel tube, stencilled in 1962. The canvases come by themselves."""
    t = Thing("bunk", .20, floor=0.)
    w, d, top = BED[0]+.06, BED[1]+.05, 1.70
    for x in (-w/2, w/2):
        for z in (-d/2, d/2):
            t.add("grey", tube([(x, .004, z), (x, top, z)], .0135, n=10, caps=True)); t.add("rubber", lathe([(0, 0), (.0185, 0), (.0185, .022), (.0145, .024)], 12, .002).move(x, 0, z))
        for y in (.16, 1.02, 1.62): t.add("grey", rod((x, y, -d/2), (x, y, d/2), .0095, 8))
        t.add("grey", rod((x, .18, -d/2), (x, 1.0, d/2), .0060, 6))
    for z in (-d/2, d/2): t.add("grey", rod((-w/2, 1.66, z), (w/2, 1.66, z), .0095, 8))
    return t


def folded(name="blanket", w=.340, d=.290, seed=3):
    """Gray wool folded square, nine layers, the last fold towards the foot of the bed."""
    t = Thing(name, .05, floor=0.)
    rng = np.random.default_rng(seed)
    y = .001
    for i in range(6):
        h = rng.uniform(.0125, .0155)
        k = 1-.010*i+rng.normal(0, .004)
        slow = lumps(20+i+seed, .16)
        m = box(w*k, h, d*k, h*.47, seg=2, cut=(5, 0, 4), inner=.02).move(rng.normal(0, .0025), y+h/2, rng.normal(0, .0025))
        m = m.warp(lambda p: p+np.stack([.0012*slow(p+1), .0016*slow(p), .0012*slow(p+2)], 1)*np.array([1, min(1, i*.4+.2), 1]))
        t.add("wool", m.shade(1-.03*(i % 2)).kept(.8)); y += h*.90
        if i in (1, 3): t.add("wool_edge", box(w*k*.985, .0035, .004, .001).move(0, y-h*.35, d*k/2-.001))
    t.top = y+.002
    return t


def spread(name):
    """The blanket of the free cot, turned down for somebody, or thrown back by somebody. Head at -X, canvas at 0."""
    t = Thing(name, .06, floor=-.02)
    n, m, half, drop = 80, 64, BED[1]/2+.004, .15
    gx, arc = np.linspace(-.42 if name.endswith("down") else -.30, BED[0]/2-.01, n), np.linspace(-(half+drop), half+drop, m)
    X, A = np.meshgrid(gx, arc, indexing="ij")
    Z, over = np.clip(A, -half, half), np.maximum(abs(A)-half, 0)
    slow, fine = lumps(61, .36), lumps(62, .11)
    P = np.stack([X, 0*X, Z], -1)
    if name.endswith("down"):
        P[..., 1] = .012+.0030*slow(P)+.0018*fine(P)
    else:
        # Somebody has got up on the near side and pushed it to the foot and the wall.
        bare = np.clip((.30-X-(Z*.9+.10))/.30, 0, 1)
        P[..., 0] += bare*.30
        ridge = np.exp(-((X-.02+Z*.8)/.14)**2)
        P[..., 1] = .014+.075*ridge*(.6+.4*slow(P))+.020*np.abs(np.sin(X*13+Z*17+1.6*slow(P)))**1.6*np.exp(-((X-.15)/.32)**2)+.006*fine(P)
        P[..., 2] += .035*np.sin(X*7)*(1-over/drop)
    P[..., 1] -= over*(1 if name.endswith("down") else .9)
    P[..., 2] += np.sign(A)*(np.clip(over/.03, 0, 1)*(.014+.012*np.sin(X*19+61)*np.clip(over/.1, 0, 1)))
    dx, dz = np.gradient(P, axis=0), np.gradient(P, axis=1)
    N = np.cross(dz, dx); N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)
    i = np.arange(n*m).reshape(n, m)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    t.add("wool", Mesh(P, N, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), 1.))
    if name.endswith("down"):
        # The corner folded back: a triangle lying on the rest, its underside up.
        def corner(u, v):
            a, b = u, v*(1-u)
            return -.425+.40*b, .026+.010*np.sin(pi*np.clip(1-(a+b), 0, 1))+.004*np.sin(9*a+5*b), half-.42*a
        t.add("wool_edge", sheet(corner, 18, 18, None, thick=.006, back=True))
    return t


def pillow():
    t = Thing("pillow", .06, floor=0.)
    m = box(.40, .085, .26, .040, seg=4, cut=(12, 0, 8), inner=.03)
    slow = lumps(9, .14)

    def soft(p):
        q = p.copy()
        e = np.clip(1-np.maximum(abs(p[:, 0])/.20, abs(p[:, 2])/.13)**4, 0, 1)
        q[:, 1] *= .35+.65*e; q[:, 1] += .005*slow(p)*e+.043-.020*np.exp(-((p[:, 0]/.09)**2+(p[:, 2]/.07)**2))
        return q
    return t.add("pillow", m.warp(soft))


def chair():
    """Steel folding chair of the county, seat towards +Z. Its back is low and narrow
    enough to stand inside the blankets of game/town/people."""
    t = Thing("chair", .15, floor=0.)
    for s in (-1, 1):
        x = s*.205
        t.add("grey", tube(curve([(x, .012, .235), (x, .26, .115), (s*.190, .47, -.020), (s*.160, .62, -.155), (s*.150, .722, -.188)], 5), .0105, n=8, caps=True))
        t.add("grey", tube(curve([(x-s*.022, .012, -.215), (x-s*.022, .24, -.060), (x-s*.022, .445, .110)], 5), .0100, n=8, caps=True))
        for z, dx in ((.238, 0), (-.219, -s*.022)): t.add("rubber", lathe([(0, 0), (.015, 0), (.0145, .022)], 10, .002).move(x+dx, 0, z))
    t.add("grey", rod((-.183, .13, -.135), (.183, .13, -.135), .008, 8)); t.add("grey", tube(curve([(-.150, .722, -.188), (-.08, .737, -.194), (.08, .737, -.194), (.150, .722, -.188)], 5), .0105, n=8))
    seat = lambda u, v: ((u-.5)*.375, .458-.010*np.sin(pi*u)*np.sin(pi*v)-.012*np.maximum(0, v-.8)**2*20*.05, .175-v*.345)
    t.add("grey", sheet(seat, 8, 8, None, thick=.008, back=True, rim=.2))
    back = lambda u, v: ((u-.5)*.300, .590+v*.130, -.150-.036*v-.012*np.sin(pi*u))
    t.add("grey", sheet(back, 8, 4, None, thick=.004, back=True, rim=.2))
    return t


def seat():
    """A slatted crate stood on end, for somebody under a blanket: it shows below the hem."""
    t = Thing("seat", .15, floor=0.)
    w, h, d = .36, .440, .32
    for sx in (-1, 1):
        for sz in (-1, 1): t.add("pine", box(.030, h-.012, .030, .003).move(sx*(w/2-.027), h/2, sz*(d/2-.027)))
    for y in (.050, .160, .270, .380):
        for s in (-1, 1):
            t.add("pine", box(w, .078, .011, .002).move(0, y, s*(d/2-.006)))
            t.add("pine", box(.011, .078, d-.024, .002).move(s*(w/2-.006), y, 0))
    for k in range(4): t.add("pine", box(w, .011, .072, .002).move(0, h, -d/2+.040+k*.080))
    return t


def table():
    """Small folding table, sheet-iron top."""
    t = Thing("table", .16, floor=0.)
    w, d, y = .350, .460, .71
    t.add("olive", box(w, .018, d, .005, seg=2).move(0, y-.009, 0)); t.add("olive", box(w-.05, .030, d-.05, .002).move(0, y-.030, 0))
    for x in (-w/2+.045, w/2-.045):
        for s in (-1, 1): t.add("grey", rod((x, .010, s*(d/2-.02)), (x, y-.03, -s*(d/2-.07)), .0095, 8))
        for s in (-1, 1): t.add("rubber", lathe([(0, 0), (.014, 0), (.0135, .020)], 10, .002).move(x, 0, s*(d/2-.02)))
    return t


def heater():
    """Electric radiant heater, 1950s, two bars, one of them still works."""
    t = Thing("heater", .10, floor=0.)
    w, h, d = .46, .40, .17
    t.add("iron", box(w, .020, d, .005).move(0, h-.01+.03, 0)); t.add("iron", box(w, .035, d, .005).move(0, .0475, 0))
    for s in (-1, 1): t.add("iron", box(.018, h-.03, d, .004).move(s*(w/2-.009), .03+h/2, 0)); t.add("rubber", box(.03, .03, d+.02, .004).move(s*.17, .015, 0))
    a = np.linspace(-.5, .5, 9)
    t.add("worn", sheet(lambda u, v: ((u-.5)*(w-.036), .065+v*(h-.055), -.066+.050*(2*v-1)**2), 4, 10, None, back=True))
    for k, y in enumerate((.165, .305)):
        t.add("pillow", rod((-w/2+.03, y, -.022), (w/2-.03, y, -.022), .0062, 10))
    for x in np.linspace(-w/2+.035, w/2-.035, 13): t.add("steel", tube(curve([(x, .062, .078), (x, .10, .090), (x, h-.02, .090), (x, h+.018, .078)], 4), .0013, n=5))
    for y in (.16, .31): t.add("steel", rod((-w/2+.02, y, .091), (w/2-.02, y, .091), .0016, 5))
    glow = Thing("heater_bar", .02)
    n = 240
    a = np.linspace(0, 2*pi*34, n)
    glow.add("element", tube(np.stack([np.linspace(-w/2+.04, w/2-.04, n), .165+.0072*np.cos(a), -.022+.0072*np.sin(a)], 1), .0013, n=4, e=1.))
    t.add("black", tube(curve([(w/2-.02, .05, -.08), (w/2+.10, .008, -.10), (w/2+.22, .005, -.02), (w/2+.42, .005, .05)], 6), .0035, n=6))
    return [t, glow]


def lamp():
    """The little lamp on the table: brass foot, parchment shade."""
    t = Thing("lamp", .06, floor=0.)
    t.add("brass", lathe([(0, 0), (.058, 0), (.058, .006), (.050, .012), (.016, .020), (.010, .034), (.008, .070), (.014, .084), (.009, .100), (.0065, .190), (.0065, .205), (0, .206)], 24, .0015, seg=2))
    t.add("black", lathe([(.012, .196), (.012, .222), (0, .223)], 14, .001))
    shade = Thing("lamp_shade", .03)
    prof = lambda v: .105-.045*v
    a = lambda u: u*2*pi
    shade.add("shade", sheet(lambda u, v: (prof(v)*np.cos(-a(u)), .205+.125*v, prof(v)*np.sin(-a(u))), 28, 3, None, thick=.0008, back=True, rim=1.))
    t.add("black", tube(curve([(-.05, .006, .0), (-.11, .003, .03), (-.17, .003, .06)], 5), .0025, n=5))
    return [t, shade]


# --- From the clock to the cord -----------------------------------------

def pipe(name, path, r=.0085, every=.62, seed=1):
    """Half-inch conduit along a wall, with straps, elbows and joints. The path is given in the station."""
    t = Thing(name, .05)
    p = [np.array(q, float) for q in path]
    line = [p[0]]
    for i in range(1, len(p)-1):
        a, b = p[i-1]-p[i], p[i+1]-p[i]
        a, b = a/np.linalg.norm(a), b/np.linalg.norm(b)
        k = .055
        for u in np.linspace(0, 1, 7): line.append(p[i]+a*k*(1-u)**2+b*k*u**2)
        for q in (p[i]+a*k, p[i]+b*k):
            way = a if q is not None and np.allclose(q, p[i]+a*k) else b
            t.add("zinc", tube([q-way*.004, q+way*.020], r+.0026, n=10, caps=True, e=.4))
    line.append(p[-1])
    t.add("zinc", tube(line, r, n=10, e=.8))
    return t


def strap(p, along, out):
    """Two-hole strap over the pipe."""
    a, o = np.array(along, float), np.array(out, float)
    s = np.cross(a, o)
    pts = [p+s*x+o*y for x, y in ((-.026, .001), (-.012, .001), (-.0105, .011), (0, .0190), (.0105, .011), (.012, .001), (.026, .001))]
    return tube(pts, .0009, .0075, n=6, up=o, e=.5)


CLOCK = (1.528, 1.703, -1.600)
RUN = dict(y=2.600, north=-1.688, hall=.905, gap=5.215, lintel=2.375)


def conduit():
    """Up from the clock, round three walls of the dispatch room, into the hall and to the lintel of the door next door."""
    q, off = RUN, .0105
    east, south = 3.700-off, 3.988-off
    room = pipe("pipe_room", [(CLOCK[0]+.085, CLOCK[1]+.13, q["north"]+off), (CLOCK[0]+.085, q["y"], q["north"]+off), (east, q["y"], q["north"]+off), (east, q["y"], south), (q["hall"]-off, q["y"], south), (q["hall"]-off, q["y"], 4.20)])
    for x in np.arange(1.95, 3.6, .55): room.add("zinc", strap(np.array([x, q["y"], q["north"]]), (1, 0, 0), (0, 0, 1)))
    for y in (2.0, 2.36): room.add("zinc", strap(np.array([CLOCK[0]+.085, y, q["north"]]), (0, 1, 0), (0, 0, 1)))
    for z in np.arange(-1.3, 3.9, .62): room.add("zinc", strap(np.array([3.700, q["y"], z]), (0, 0, 1), (-1, 0, 0)))
    for x in np.arange(1.25, 3.6, .58): room.add("zinc", strap(np.array([x, q["y"], 3.988]), (1, 0, 0), (0, 0, -1)))
    w = q["hall"]-off
    hall = pipe("pipe_hall", [(w, q["y"], 4.10), (w, q["y"], 4.24), (w, 2.455, 4.24), (w, 2.455, q["gap"]), (w, 2.36, q["gap"])])
    for z in np.arange(4.42, 5.1, .33): hall.add("zinc", strap(np.array([q["hall"], 2.455, z]), (0, 0, 1), (-1, 0, 0)))
    hall.add("iron", lathe([(.0165, 0), (.0165, .016), (.0125, .021), (.0105, .021)], 16, .001).move(w, q["lintel"]-.004, q["gap"]))
    # It hangs out of the gap, over the edge of what fills it.
    cord = Thing("cord", .03)
    cord.add("tan", tube(curve([(.004, .030, -.050), (.002, .026, .020), (0, .004, .060), (0, -.030, .069), (.002, -.120, .069), (0, -.232, .068)], 7), .0030, n=8, e=.9))
    cord.add("pine", lathe([(0, -.300), (.009, -.298), (.0125, -.284), (.0115, -.262), (.0070, -.240), (.0040, -.231), (0, -.230)], 18, .002).move(0, 0, .068))
    cord.add("zinc", tube([(.0055*cos(a), -.175+.001*sin(a), .0685+.0055*sin(a)) for a in np.linspace(0, 2*pi, 13)[:-1]], .0006, n=4, closed=True))
    tilt = lambda m: m.turn("z", -78).turn("y", 9).move(.004, -.2030, .0775)
    cord.add("lead", tilt(plate(rounded(.046, .023, .003, 3), .0016, .0004))); cord.add("print", tilt(card("tag", .0445, .0220).move(0, 0, .0021)))
    return [room, hall, cord]


# --- The corkboard -------------------------------------------------------

def pinned(name, title, w, h, seed, curl=.010, tape=False):
    """A paper with a pin through its head. It hangs, and its foot has come forward."""
    t = Thing(name, .04)
    k = np.random.default_rng(seed).uniform(.4, 1., 2)
    f = lambda u, v: .0012+curl*(1-v)**2*(.35+.65*(k[0]*(1-u)+k[1]*u))+.0012*np.sin(7*u+seed)*(1-v)
    t.add("print", card(title, w, h, f, (8, 10), back=True))
    for x in ((-.38, .38) if tape else (.02,)):
        at = np.array([x*w, h*.5-.014, .0016])
        if tape: t.add("print", card("tapebit", .034, .013).turn("z", 38*np.sign(x)+4).move(*at))
        else: t.add(("red_lens", "brass", "yellow")[seed % 3], lathe([(.0050, .0048), (.0052, .0062), (.0030, .0074), (.0026, .0105), (.0042, .0122), (.0040, .0134), (0, .0142)], 12, .0004, axis="z").move(*at))
    return t


def boots():
    """Rubber boots of a boy of seven, one of them a little turned. Origin between them, the toes along +z."""
    t = Thing("boots", .07, floor=0.)
    for side, turn, step in ((-1, 7, 0.), (1, -16, .022)):
        put = lambda m: m.turn("y", turn).move(side*.052, 0, step)
        shaft = lathe([(.030, .050), (.034, .080), (.037, .130), (.040, .172), (.0425, .176), (.0425, .183), (.0385, .184), (.0350, .150), (.030, .095)], 26, .001)
        foot = tube(curve([(0, .036, -.026), (0, .037, .010), (0, .034, .055), (0, .031, .096)], 6), .0325, n=20, e=.8)
        t.add("yellow", put(shaft), put(foot))
        t.add("rubber", put(plate(rounded(.066, .150, .031, 8), .011, .002).turn("x", -90).move(0, .0005, .032)))
    return t


def pencil():
    """A red county pencil lying along x, sharpened, with its point at +x."""
    t = Thing("pencil", .012, floor=0.)
    lie = lambda m: m.turn("z", -90).move(0, .0036, 0)
    t.add("red_lens", lie(lathe([(0, -.080), (.0034, -.080), (.0036, -.078), (.0036, .062), (0, .062)], 6, .0003)))
    t.add("pine", lie(lathe([(.0035, .062), (.0011, .078), (0, .078)], 12, .0002)))
    t.add("black", lie(lathe([(.0011, .078), (.0002, .083), (0, .083)], 10, .0001)))
    return t


def everything():
    made = [*speaker(), paper("sheet", "sheet", .216, .2795, 5), cable(), mug("cup", True), mug("cup_full", True, True), mug("cup_down", False), recorder(), hooks(), flashlight(), handset(),
            canvas("cot", .36), folded(), folded("blanket_b", .350, .280, 8), spread("blanket_down"), spread("blanket_slept"), pillow(), chair(), table(), *heater(), *lamp(), *conduit(), boots(), pencil(), seat()]
    made += [pinned("drawing", "drawing", .230, .176, 2, .014, True)]
    made += [pinned("chart", "chart", .150, .197, 4), pinned("pad", "pad", .105, .163, 7), pinned("order", "order", .140, .186, 3, .012)]
    return made


# What darkens the floor or the desk: thing, half width and depth of the card, pixels, reach.
SHADES = {"cot": (("cot",), (1.00, .44), (256, 112), .30), "chair": (("chair",), (.34, .36), (120, 127), .16), "table": (("table",), (.30, .35), (102, 120), .22),
          "heater": (("heater",), (.34, .20), (120, 70), .10), "sheet": (("sheet",), (.125, .157), (100, 126), .007), "cable": (("cable",), (.19, .10), (190, 100), .018), "cup": (("cup",), (.085, .075), (96, 85), .030),
          "recorder": (("recorder",), (.066, .088), (96, 128), .020), "blanket": (("blanket",), (.22, .195), (110, 98), .040), "person": (None, (.36, .36), (120, 120), .20), "lamp": (("lamp",), (.10, .10), (64, 64), .03)}


def shades(made):
    """All of them on one picture, and where they lie on it."""
    by = {t.name: [m for _, m in t.parts] for t in made}
    big, x, y, row = np.zeros((512, 1024)), 2, 2, 0
    places = {}
    for name, (of, half, px, reach) in SHADES.items():
        if of is None:
            u, v = np.meshgrid(np.linspace(-1, 1, px[0]), np.linspace(-1, 1, px[1]))
            pic = .85*np.exp(-((u/.42)**2+(v/.36)**2)**1.2)
        else:
            parts = [q for k in of if not k.endswith("*") for q in by[k]]
            pic = ground(parts, half, px, reach)
        if x+px[0]+4 > 1024: x, y, row = 2, y+row+4, 0
        big[y:y+px[1], x:x+px[0]] = pic
        places[name] = [x/1024, y/512, px[0]/1024, px[1]/512, half[0], half[1]]
        x += px[0]+4; row = max(row, px[1])
    Image.fromarray((np.clip(big, 0, 1)*255+.5).astype("u1")).save(OUT/"shades.png", optimize=True)
    lines = ["extends RefCounted", "## Written by tools/town/hub/things.py: where each contact shade lies on", "## shades.png (left, top, width, height) and half its size in metres.", "const CARDS := {"]
    lines += [f'\t"{k}":[Rect2({v[0]:.6f},{v[1]:.6f},{v[2]:.6f},{v[3]:.6f}),Vector2({v[4]},{v[5]})],' for k, v in places.items()]
    (OUT/"shades.gd").write_text("\n".join(lines)+"\n}\n")


if __name__ == "__main__":
    made = everything()
    export(made, OUT/"things.glb", "tools/town/hub/things.py")
    shades(made)
