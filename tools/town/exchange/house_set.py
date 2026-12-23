"""The two rooms of the exchange for the light of tools/kit: shell, joinery, windows,
doors from inside, clock, what lies about. Every function takes a Shop.

	shop = Shop("exchange")
	house_set.everything(shop)		# or the single functions named in ALL
	wardrobe.coats(shop); wardrobe.raincoat(shop)

Metres of PLAN.md. What moves is a fixture with moves=True and its pivot at its
place: leaf, hand_hour, hand_minute, pendulum (and raincoat in wardrobe.py). The
hands point to twelve. What stands outdoors is made by front_set.py.
"""
from math import pi, sin, cos
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
for where in (HERE, HERE.parents[1]/"kit"):
    if str(where) not in sys.path: sys.path.append(str(where))
import numpy as np
from shapes import (Mesh, box, bump, curve, dirt, fill, join, lathe, lumps, mitred, plate, quad, rounded, run, sheet, smooth, strip, tube)

WEST, EAST, SOUTH, NORTH = -1.03, 10.2, -.2, -6.2
FRONT = [(2.35+1.45*k, 3.35+1.45*k) for k in range(4)]		# Windows to the lot.
BACK = [(2.79+2.4*k, 4.89+2.4*k) for k in range(3)]			# Windows to the valley.
SILL, HEAD = .92, 1.97
DOOR = (-.805, .805, 2.095)		# The hole in the wall. The frame fills the last inch.
LEAF = (.773, 2.055, .045)
GLASS, WAY = (-2.7, -.9, 1.0, 2.1), (-4.25, -3.3, 0, 2.07)	# Openings in the partition: z, z, y, y.
SHADE = [(.0320, .0000), (.0340, -.0220), (.0560, -.0420), (.1050, -.0640), (.1480, -.0980), (.1650, -.1320), (.1690, -.1360), (.1660, -.1390), (.1580, -.1300), (.1400, -.0980), (.0980, -.0690), (.0450, -.0480)]


def stocks(shop):
    from stock import laid, part
    for name, what in {
        "wall_paint": laid("plaster", (2.4, 2.4), tint=(.86, .88, .78), worn="b9b1a0"),
        "wainscot": laid("woodpaint", (1.10, 2.40), tint=(.62, .70, .62), worn="8a6a45"),
        "fibreboard": laid("ceiling", (2.4, 2.4), tint=(.90, .86, .76), worn="7c6a50"),
        "door_oak": laid("varnish", (.60, 2.40), tint=(.92, .86, .84), by="uv", worn="7d6a52", rough=1.15),
        "trim_oak": laid("varnish", (.60, 2.40), tint=(1., .96, .90), by="uv", worn="8a6a45"),
        "trim": part("4b2e1a", .50, 0., "wood"), "joist": part("5a4836", .9, 0., "wood"),
        "sash": part("55604f", .62, .1, "paint"), "japanned": part("191614", .38, .2, "paint"), "blued": part("1a2030", .28, .8, "metal"),
        "dead_bulb": part("a7a08c", .18, 0., "plastic"), "bin_green": part("3c493c", .55, .1, "paint"),
        "reeded": {"kind": "glass", "tint": [.80, .86, .80], "rough": .32, "haze": .22, "cast": False},
    }.items():
        shop.stocks.setdefault(name, what)


# --- Shapes that are cheap ------------------------------------------------------

def lean(x, y, z, r=.002, skip=""):
    """A block with one small bevel, some forty triangles."""
    return box(x, y, z, r, inner=9., skip=skip).kept(.8)


def between(low, high, r=.002, skip=""):
    low, high = np.array(low, float), np.array(high, float)
    return lean(*(high-low), r, skip).move(*(low+high)/2)


def brick(low, high, skip=""):
    """Plain faces, for what is only an edge in the dark."""
    P, N, T = [], [], []
    for a in range(3):
        for s in (0, 1):
            if "XYZxyz"[a+3*s] in skip: continue
            u, v = (a+1) % 3, (a+2) % 3
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                p = np.zeros(3); p[a] = (low, high)[s][a]; p[u] = (low, high)[i][u]; p[v] = (low, high)[j][v]
                P.append(p); N.append(np.eye(3)[a]*(1 if s else -1))
            k = len(P)-4
            T += [(k, k+1, k+2), (k, k+2, k+3)]
    return Mesh(P, N, T, 1.)


def wood(m, axis, seed=0):
    """Grain along an axis: places on the sheet of varnish in metres."""
    a = "xyz".index(axis)
    b, c = [k for k in range(3) if k != a]
    at = np.random.default_rng(seed+77).uniform(0, 3, 2)
    n = abs(m.n)
    across = np.where(n[:, b] > n[:, c], m.p[:, c], m.p[:, b])
    m.uv = np.stack([across+at[0], m.p[:, a]+at[1]], 1)
    return m


def oriented(m):
    """Every face turned to the side its corners look to."""
    a, b, c = (m.p[m.t[:, k]] for k in range(3))
    wrong = (np.cross(b-a, c-a)*m.n[m.t].sum(1)).sum(1) < 0
    t = m.t.copy(); t[wrong] = t[wrong][:, ::-1]
    return Mesh(m.p, m.n, t, m.e, m.uv, m.tone)


def flipped(m, axis=2):
    s = np.ones(3); s[axis] = -1
    return oriented(Mesh(m.p*s, m.n*s, m.t, m.e, m.uv, m.tone))


def squares(us, vs, place, normal, holes=()):
    """A flat wall cut into squares at its openings. Texture places in metres."""
    us, vs = np.array(sorted(set(np.round(us, 5)))), np.array(sorted(set(np.round(vs, 5))))
    U, V = np.meshgrid(us, vs, indexing="ij")
    P = place(U.ravel(), V.ravel())
    i = np.arange(U.size).reshape(U.shape)
    t = []
    for a in range(len(us)-1):
        for b in range(len(vs)-1):
            x, y = (us[a]+us[a+1])/2, (vs[b]+vs[b+1])/2
            if any(h[0] < x < h[1] and h[2] < y < h[3] for h in holes): continue
            t += [(i[a, b], i[a+1, b], i[a+1, b+1]), (i[a, b], i[a+1, b+1], i[a, b+1])]
    used, t = np.unique(np.array(t), return_inverse=True)
    n = np.broadcast_to(np.asarray(normal, float), P.shape)
    return Mesh(P[used], n[used], t.reshape(-1, 3), 1., np.stack([U.ravel(), V.ravel()], 1)[used])


def reveal(a, b, lo, hi, z0, z1, foot=True, head=True):
    """The sides of an opening in a wall along X, as one sees them looking in."""
    out = []
    for p, n, k in (([[a, lo, z0], [a, hi, z0], [a, hi, z1], [a, lo, z1]], (1, 0, 0), 1), ([[b, lo, z0], [b, hi, z0], [b, hi, z1], [b, lo, z1]], (-1, 0, 0), 1),
                    ([[a, hi, z0], [b, hi, z0], [b, hi, z1], [a, hi, z1]], (0, -1, 0), 0), ([[a, lo, z0], [b, lo, z0], [b, lo, z1], [a, lo, z1]], (0, 1, 0), 0)):
        if n[1] == 1 and not foot or n[1] == -1 and not head: continue
        p = np.array(p, float)
        out.append(Mesh(p, [n]*4, [(0, 1, 2), (0, 2, 3)], 1., p[:, [2, 1]] if k else p[:, [0, 2]]))
    return join(out)


def ceiling(z):
    return 2.55+.15*(SOUTH-np.asarray(z, float))


def slotted(add, stock, spots, z, r=.0038, seed=1):
    """Screws that look along +Z, with a dark slot."""
    rng = np.random.default_rng(seed)
    for x, y in spots:
        head = lathe([(r, -.0004), (r*.9, .0010), (0, .0014)], 6, 0, axis="z").kept(.6)
        cut = sheet(lambda u, v: ((u-.5)*r*1.6, (v-.5)*r*.32, 0*u+.0016), 1, 1, back=False).shade(.25)
        add(stock, head.move(x, y, z)); add("seal", cut.turn("z", rng.uniform(0, 180)).move(x, y, z))


def turned(points, n=16, axis="y", **k):
    """lathe() with soft corners, whichever way the outline was written down: its right side is outside."""
    pts = [(p[0], p[1], 0) if len(p) == 2 else p for p in points]
    return lathe(pts, n, 0, axis=axis, **k)


def print_quad(p, n, cell=(0, 0, 1, 1)):
    """Four corners, counter-clockwise from the lower left, with a cell of an atlas."""
    x, y, w, h = cell
    return Mesh(p, [n]*4, [(0, 1, 2), (0, 2, 3)], 1., [(x, y+h), (x+w, y+h), (x+w, y), (x, y)])


# --- Shell ----------------------------------------------------------------------

def rooms(shop):
    """Walls, floor and ceiling of both rooms, all looking in. The last ceiling board has come down."""
    stocks(shop)
    fx = shop.fixture("rooms")
    DADO = 0.
    def room(x0, x1, z0, z1, south=(), north=(), west=(), east=(), partition=None):
        for z, n, hs in ((z0, (0, 0, -1), south), (z1, (0, 0, 1), north)):
            top = float(ceiling(z))+.03
            fx.add("wall_paint", squares([x0, x1, *[k for h in hs for k in h[:2]]], [DADO, top, *[k for h in hs for k in h[2:] if 0 < k < top]], lambda u, v, z=z: np.stack([u, v, 0*u+z], 1), n, hs))
        for x, n, hs, side in ((x0, (1, 0, 0), west, "west"), (x1, (-1, 0, 0), east, "east")):
            flat = 2.50
            fx.add("wainscot" if side == partition else "wall_paint",
                   squares([z0, z1, *[k for h in hs for k in h[:2]]], [0, flat, *[k for h in hs for k in h[2:]]], lambda u, v, x=x: np.stack([0*u+x, v, u], 1), n, hs),
                   Mesh([(x, flat, z0), (x, flat, z1), (x, ceiling(z1)+.03, z1), (x, ceiling(z0)+.03, z0)], [n]*4, [(0, 1, 2), (0, 2, 3)], 1., [(z0, flat), (z1, flat), (z1, ceiling(z1)), (z0, ceiling(z0))]))
    room(WEST, 2.0, SOUTH, -5.2, south=[(DOOR[0], DOOR[1], 0, DOOR[2])], east=[GLASS, WAY], partition="east")
    room(2.2, EAST, SOUTH, NORTH, south=[(a, b, SILL, HEAD) for a, b in FRONT], north=[(a, b, 1.25, 2.9) for a, b in BACK], west=[GLASS, WAY], partition="west")
    for a, b in FRONT: fx.add("wall_paint", reveal(a, b, SILL, HEAD, -.2, -.105, foot=False))
    for a, b in BACK: fx.add("wall_paint", reveal(a, b, 1.25, 2.90, -6.2, -6.285, foot=False))
    fx.add("wall_paint", reveal(DOOR[0], DOOR[1], 0, DOOR[2], -.2, -.165, foot=False))
    flat = lambda x0, x1, z0, z1: Mesh([(x0, 0, z0), (x1, 0, z0), (x1, 0, z1), (x0, 0, z1)], [(0, 1, 0)]*4, [(0, 1, 2), (0, 2, 3)], 1., [(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
    fx.add("linoleum", flat(WEST, 2., -5.2, SOUTH), flat(2.2, EAST, NORTH, SOUTH))
    fx.add("trim_oak", wood(brick((1.985, -.02, -4.25), (2.215, .010, -3.30), "YZz"), "z", 1))
    # Ceiling of fibre boards under battens. It rises to the north with the roof.
    xs, zs = np.linspace(2.2, EAST, 7), [SOUTH, -2.2, -4.2, NORTH]
    up = np.array([0, -1, -.15])/np.hypot(1, .15)
    def board(x0, x1, za, zb):
        p = [(x0, ceiling(za), za), (x1, ceiling(za), za), (x1, ceiling(zb), zb), (x0, ceiling(zb), zb)]
        fx.add("fibreboard", Mesh(p, [up]*4, [(0, 1, 2), (0, 2, 3)], 1., [(q[0], q[2]) for q in p]))
    board(WEST, 2., SOUTH, -5.2)
    for i in range(6):
        for j in range(3):
            if (i, j) != (4, 0): board(xs[i], xs[i+1], zs[j], zs[j+1])
    # The board that let go: it hangs by the nails along two edges, and it has gone soft.
    x0, x1, za, zb = xs[4], xs[5], zs[0], zs[1]
    def hanging(u, v):
        x, z = x0+(x1-x0)*u, za+(zb-za)*v
        drop = .34*np.maximum(0, (u-.12)/.88)**2.2*np.maximum(0, (v-.08)/.92)**1.8+.02*np.sin(pi*u)*np.sin(pi*v)
        return x-.05*drop, ceiling(z)-drop, z
    m = sheet(hanging, 7, 7, thick=.012, rim=.7)
    m = m if m.n[0, 1] < 0 else m
    m.uv = m.p[:, [0, 2]]
    loose = shop.fixture("loose_board", corner=.4)
    loose.add("fibreboard", m)
    p = np.array([[x0, 0, za], [x1, 0, za], [x1, 0, zb], [x0, 0, zb]]); p[:, 1] = ceiling(p[:, 2])+.12
    loose.add("seal", Mesh(p, [(0, -1, 0)]*4, [(0, 1, 2), (0, 2, 3)], 1.))
    for x in np.linspace(x0+.22, x1-.22, 3):
        m = brick((x-.02, 0, zb), (x+.02, .12, za), "yZz"); m.p[:, 1] += ceiling(m.p[:, 2]); loose.add("joist", m.shade(.7))
    for a, b in (((x1, ceiling(za), za), (x1, ceiling(zb), zb)), ((x1, ceiling(zb), zb), (x0, ceiling(zb), zb))):
        q = np.array([a, b, b, a], float); q[2:, 1] += .12
        n = (-1, 0, 0) if a[0] == b[0] else (0, 0, 1)
        loose.add("seal", Mesh(q, [n]*4, [(0, 1, 2), (0, 2, 3)], 1.))
    lath = [(0, -.024), (.007, -.022, 0), (.009, .018, 0), (0, .024)]
    beads = shop.fixture("battens", corner=2.1)
    def batten(a, b):
        a, b = np.array(a, float), np.array(b, float)
        way = b-a; long = np.linalg.norm(way); way /= long
        down = up-way*(up@way); down /= np.linalg.norm(down)
        m = run(lath, 0, long, 0, caps="").kept(.7)
        M = np.stack([way, np.cross(down, way), down], 1)
        beads.add("trim", m.like(m.p@M.T+a, m.n@M.T))
    C = lambda x, z: (x, float(ceiling(z)), z)
    for x in xs[1:-1]: batten(C(x, SOUTH), C(x, NORTH))
    batten(C(2.2, -2.2), C(xs[4], -2.2)); batten(C(xs[5], -2.2), C(EAST, -2.2)); batten(C(2.2, -4.2), C(EAST, -4.2))
    for z in (-2.2, -4.2): batten(C(WEST, z), C(2., z))
    batten(C(.485, SOUTH), C(.485, -5.2))


def trim(shop):
    """Skirting, picture rail and the casings of the doorway in the partition."""
    stocks(shop)
    fx = shop.fixture("trim", corner=1.7)
    base = [(0, .148), (.0060, .1480, 0), (.0150, .1240, 0), (.0150, .0140, 0), (.0230, 0, 0)][::-1]
    rail = [(0, .0480), (.0220, .0450, 0), (.0240, .0310, 0), (.0110, .0120, 0), (0, 0)][::-1]

    def lay(profile, y, a, b, at, face, caps=""):
        """Along the wall that looks to face."""
        long = b-a
        m = run(profile, 0, long, 0, caps=caps).kept(.6)
        yaw, where = {"s": (0, (a, y, at)), "n": (180, (b, y, at)), "e": (90, (at, y, b)), "w": (-90, (at, y, a))}[face]
        fx.add("trim", m.turn("y", yaw).move(*where))
    lay(base, 0, -5.2, SOUTH, WEST, "e"); lay(base, 0, WEST, 2., -5.2, "s")
    lay(base, 0, -5.2, -4.33, 2.0, "w"); lay(base, 0, -3.22, SOUTH, 2.0, "w"); lay(base, 0, .89, 2., SOUTH, "n")
    lay(base, 0, 2.2, EAST, SOUTH, "n"); lay(base, 0, 2.2, EAST, NORTH, "s")
    lay(base, 0, NORTH, SOUTH, EAST, "w"); lay(base, 0, NORTH, -4.33, 2.2, "e"); lay(base, 0, -3.22, SOUTH, 2.2, "e")
    for a, b, at, f in ((-5.2, SOUTH, WEST, "e"), (WEST, 2., -5.2, "s"), (-5.2, SOUTH, 2., "w"), (WEST, 2., SOUTH, "n"), (2.2, EAST, SOUTH, "n"), (NORTH, SOUTH, EAST, "w"), (NORTH, SOUTH, 2.2, "e")):
        lay(rail, 2.235, a, b, at, f)
    # Plain boards with a back band. The door that hung here went to the school in 1971.
    door = shop.fixture("doorway", corner=1.05)
    band = [(0, 0), (0, .0180, 0), (.0560, .0180, 0), (.0600, .0260, 0), (.0740, .0260, 0), (.0780, 0, 0)]
    a, b = WAY[:2]
    for x, yaw, s in ((2.0, -90, 1), (2.2, 90, -1)):
        lo, hi = sorted((s*a, s*b))
        for k, m in enumerate(mitred_parts(band, [(hi, 0), (hi, 2.07), (lo, 2.07), (lo, 0)], False)):
            door.add("trim_oak", wood(m, "x" if k == 1 else "y", 10+k).turn("y", yaw).move(x, 0, 0))
    door.add("trim_oak", wood(between((1.995, 0, a), (2.205, 2.045, a+.025), .003, "YyZ"), "y", 20), wood(between((1.995, 0, b-.025), (2.205, 2.045, b), .003, "Yyz"), "y", 21), wood(between((1.995, 2.045, a), (2.205, 2.07, b), .003, "yZz"), "z", 22))
    door.add("trim_oak", wood(between((2.08, 0, a+.025), (2.12, 2.045, a+.037), .002, "YyZ"), "y", 23), wood(between((2.08, 0, b-.037), (2.12, 2.045, b-.025), .002, "Yyz"), "y", 24), wood(between((2.08, 2.033, a+.025), (2.12, 2.045, b-.025), .002, "yZz"), "z", 25))
    for y in (.32, 1.72): door.add("iron", brick((2.128, y-.045, b-.0262), (2.198, y+.045, b-.0250), "z"))


def mitred_parts(points, corners, closed=True, joint=.0003, cuts=1):
    """mitred(), one mesh for each length."""
    m = mitred(points, corners, closed, 0, joint=joint, cuts=cuts)
    k = len(corners) if closed else len(corners)-1
    n, t = len(m.p)//k, len(m.t)//k
    out = []
    owner = m.t[:, 0]//n
    for i in range(k):
        out.append(Mesh(m.p[i*n:(i+1)*n], m.n[i*n:(i+1)*n], m.t[owner == i]-i*n, m.e[i*n:(i+1)*n], None, m.tone[i*n:(i+1)*n]))
    return out


def borrowed(shop):
    """The light between coat hall and switch room: reeded glass in a varnished frame."""
    stocks(shop)
    fx = shop.fixture("borrowed", corner=1.0)
    z0, z1, y0, y1 = GLASS
    rim = [(0, 0), (0, .0140, 0), (.0050, .0190, 0), (.0560, .0190, 0), (.0640, .0110, 0), (.0640, 0, 0)]
    for x, yaw, s in ((2.0, -90, 1), (2.2, 90, -1)):
        a, b = sorted((s*z0, s*z1))
        for k, m in enumerate(mitred_parts(rim, [(a, y0), (b, y0), (b, y1), (a, y1)])):
            fx.add("trim_oak", wood(m, "xy"[k % 2], 30+k).turn("y", yaw).move(x, 0, 0))
    for i, (lo, hi, skip, ax) in enumerate((((2., y0, z0), (2.2, y0+.030, z1), "YZz", "z"), ((2., y1-.030, z0), (2.2, y1, z1), "yZz", "z"), ((2., y0, z0), (2.2, y1, z0+.030), "ZYy", "y"), ((2., y0, z1-.030), (2.2, y1, z1), "zYy", "y"))):
        fx.add("trim_oak", wood(between(lo, hi, .003, skip), ax, 35+i))
    for i, z in enumerate((-2.1, -1.5)): fx.add("trim_oak", wood(between((2.072, y0+.03, z-.017), (2.128, y1-.03, z+.017), .006, "Yy"), "y", 40+i))
    for za, zb in ((z0+.03, -2.117), (-2.083, -1.517), (-1.483, z1-.03)):
        for s in (-1, 1):
            a, b = sorted((-s*za, -s*zb))
            fx.add("trim", mitred([(-.0100, 0), (0, .0110)], [(a, y0+.03), (b, y0+.03), (b, y1-.03), (a, y1-.03)], r=0).turn("y", 90*s).move(2.1+s*.004, 0, 0))
        p = np.array([[2.1, y0+.03, zb], [2.1, y0+.03, za], [2.1, y1-.03, za], [2.1, y1-.03, zb]])
        uv = np.stack([-p[:, 2], p[:, 1]], 1)
        fx.add("reeded", Mesh(p+[.002, 0, 0], [(1, 0, 0)]*4, [(0, 1, 2), (0, 2, 3)], 1., uv), Mesh(p-[.002, 0, 0], [(-1, 0, 0)]*4, [(0, 2, 1), (0, 3, 2)], 1., uv))


def half(m, z, outside):
    """The half of a thing in the front wall that belongs to the lot, or the one that belongs to the room."""
    c = m.p[m.t][:, :, 2].mean(1)
    n = m.n[m.t][:, :, 2].mean(1)
    out = np.where(abs(n) > .30, n > 0, c > z)
    keep = out if outside else ~out
    use, t = np.unique(m.t[keep], return_inverse=True)
    return Mesh(m.p[use], m.n[use], t.reshape(-1, 3), m.e[use], m.uv[use], m.tone[use])


def sash(x0, x1, y0, y1, z, cols, rows, bar=.022):
    """Rolled steel: an angle round the opening and tees between the panes, seen from both sides."""
    f = .030
    angle = [(0, -.016), (-.0080, -.015, 0), (-f, -.003, 0), (-f, .003, 0), (-.0080, .015, 0), (0, .016)]
    parts = [mitred(angle, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], r=0).kept(.6)]
    tee = [(-.004, -bar/2), (-.004, bar/2), (.012, .0030), (.012, -.0030)]
    long = lambda a, b: run([(d, h) for d, h in tee], a, b, 0, closed=True, caps="").kept(.75)
    for x in np.linspace(x0, x1, cols+1)[1:-1]: parts.append(long(y0+.02, y1-.02).turn("z", 90).move(x, 0, 0))
    for y in np.linspace(y0, y1, rows+1)[1:-1]: parts.append(long(x0+.02, x1-.02).move(0, y, 0))
    return join(parts).move(0, 0, z)


def front_sash(k):
    a, b = FRONT[k]
    return sash(a-.002, b+.002, SILL-.002, HEAD+.002, -.090, 2, 3)


def windows(shop):
    """Sashes from inside, sills, casings. The openings to the valley are free: no glass, nothing behind."""
    stocks(shop)
    fx = shop.fixture("windows", corner=1.1)
    for k, (a, b) in enumerate(FRONT):
        fx.add("sash", half(front_sash(k), -.090, False).shade(dirt(630, .22, .30)))
        fx.add("trim_oak", wood(between((a-.03, SILL-.024, -.262), (b+.03, SILL+.004, -.100), .004, "z"), "x", 50+k), wood(between((a-.01, SILL-.080, -.214), (b+.01, SILL-.024, -.200), .003, "zy"), "x", 55+k))
        fx.add("sash", lean(.150, .012, .010, .002).move(a+.5, SILL+.056, -.113))
        fx.add("glass", quad((b-.02, SILL+.02, -.092), (a-b+.04, 0, 0), (0, HEAD-SILL-.03, 0), (0, 0, -1)))
    lo, hi = 1.25, 2.90
    for k, (a, b) in enumerate(BACK):
        fx.add("sash", sash(a-.002, b+.002, lo-.002, hi+.002, -6.300, 3, 2, bar=.024).shade(dirt(640+k, .22, .30)))
        # Hopper in the lower middle: a frame of its own. The west one was left on its first notch.
        w, h = (b-a)/3, (hi-lo)/2
        xa, xb = a+w+.012, a+2*w-.012
        put = lambda m, tip=(6., 0., 0.)[k]: m.move(0, 0, -6.290).turn("x", tip, (0, lo+.026, -6.29))
        fx.add("sash", put(mitred([(-.026, 0), (-.022, .010), (0, .012), (0, 0)], [(xa, lo+.026), (xb, lo+.026), (xb, lo+h-.010), (xa, lo+h-.010)], r=0).kept(.6)))
        fx.add("brass", put(lean(.030, .055, .012, .003).move((xa+xb)/2, lo+h-.030, .018)), put(lean(.012, .070, .008, .002).turn("z", 25).move((xa+xb)/2, lo+h-.055, .028)))
        for x in (xa+.10, xb-.10): fx.add("sash", brick((x-.03, lo+.018, -6.287), (x+.03, lo+.040, -6.279), "Z"))
        fx.add("trim_oak", wood(between((a-.05, lo-.026, -6.285), (b+.05, lo+.004, -6.120), .004, "Z"), "x", 60+k), wood(between((a-.03, lo-.090, -6.200), (b+.03, lo-.026, -6.184), .003, "Zy"), "x", 63+k))
        band = [(0, 0), (0, .012, 0), (.050, .016, 0), (.056, .016, 0), (.056, 0, 0)]
        for i, m in enumerate(mitred_parts(band, [(b, lo), (b, hi), (a, hi), (a, lo)], False)): fx.add("trim_oak", wood(m, "yxy"[i], 66+3*k+i).move(0, 0, -6.2))


# --- Doors ------------------------------------------------------------------------

def leaf_parts(side, seed, press=None):
    """One leaf from its hinge at x 0 towards side: [(stock, mesh)]. Lower half boards, upper half glass."""
    W, H, T = LEAF
    foot, stile, top, lock, bottom = .012, .160, .165, .125, .235
    y1, y2, y3 = foot+bottom, 1.000, 2.055+foot-top
    y2b = y2+lock
    out = []
    give = press or (lambda p: p)
    X = lambda a, b: (min(side*a, side*b), max(side*a, side*b))
    def add(stock, m): out.append((stock, m.warp(give) if press else m))
    def member(a, b, lo, hi, axis, cut=(0, 0, 0)):
        x0, x1 = X(a, b)
        m = box(x1-x0, hi-lo, T, .0030, inner=9. if cut == (0, 0, 0) else .02, cut=cut)
        add("door_oak", wood(m, axis, seed+int(lo*90+a*50)).move((x0+x1)/2, (lo+hi)/2, 0))
    bends = (0, 9, 0) if press else (0, 0, 0)
    level = (4, 0, 0) if press else (0, 0, 0)
    member(.003, stile, foot, foot+H, "y", bends); member(W-stile, W, foot, foot+H, "y", bends)
    member(stile, W-stile, foot, y1, "x"); member(stile, W-stile, y2, y2b, "x", level); member(stile, W-stile, y3, foot+H, "x")
    # Six upright boards with a bead between them, let in a finger deep. One line for each.
    a, b, n = stile, W-stile, 6
    w = (b-a)/n
    rng = np.random.default_rng(seed)
    ys = np.array([y1-.01, .40, .60, .80, .92, y2+.01]) if press else np.array([y1-.01, y1+.03, y2-.03, y2+.01])
    for face in (1, -1):
        for k in range(n):
            x, z = a+k*w, .0085+rng.uniform(-.0010, .0010)
            q = np.array([(z-.0050, x), (z, x+.0045), (z, x+w-.0110), (z-.0050, x+w-.0085), (z+.0005, x+w-.0045), (z-.0050, x+w)])
            nn = np.array([(.5, -.85), (1, -.25), (1, .25), (.9, .0), (1, 0), (.5, .85)])
            q[:, 1] *= side; nn[:, 1] *= side
            rows = np.stack([np.stack([q[:, 1], np.full(6, y), q[:, 0]], 1) for y in ys])
            m = strip(rows, np.broadcast_to(np.stack([nn[:, 1], 0*nn[:, 0], nn[:, 0]], 1), rows.shape), np.array([.2, 1, 1, .1, .6, .2]))
            m = oriented(m)
            add("door_oak", wood(m if face > 0 else flipped(m), "y", seed+31*k+face))
        for lo, hi, deep in ((y1, y2, .0095), (y2b, y3, .004)):
            x0, x1 = X(a, b)
            mould = [(-.0150, deep), (-.0150, deep+.003), (-.0110, T/2-.0080), (-.0035, T/2-.001), (0, T/2-.001)]
            for i, m in enumerate(mitred_parts(mould, [(x0, lo), (x1, lo), (x1, hi), (x0, hi)], cuts=3 if press else 1)):
                add("door_oak", wood(m if face > 0 else flipped(m), "xy"[i % 2], seed+i))
    x0, x1 = X(a+.008, b-.008)
    for z in (.0015, -.0015):
        m = quad((x0, y2b+.008, z), (x1-x0, 0, 0), (0, y3-y2b-.016, 0))
        add("glass", m if z > 0 else Mesh(m.p, -m.n, m.t, m.e, m.uv))
    for y in (.24, 1.04, 1.84):
        out.append(("iron", lathe([(0, -.050), (.0062, -.050, 0), (.0062, .050, 0), (0, .050)], 8, 0).move(-side*.001, y, -T/2-.002).kept(.6)))
        out.append(("iron", brick((X(.002, .032)[0], y-.048, -T/2-.0015), (X(.002, .032)[1], y+.048, -T/2+.001), "z")))
    return out


def pressed(p):
    """What the limb of the apple tree has done to the west leaf in thirty years."""
    q = p.copy()
    push = np.exp(-((p[:, 1]-(1.33+.36*(p[:, 0]-.30)))/.11)**2)*smooth(.80, .55, p[:, 0])
    q[:, 2] -= .016*push+.012*smooth(0, .77, p[:, 0])*np.exp(-((p[:, 1]-1.3)/.7)**2)
    return q


def doors(shop):
    """The room's half of both leaves, the frame, and the threshold. leaf turns about its hinge."""
    stocks(shop)
    T = LEAF[2]/2
    x = -LEAF[0]+.062
    fx = shop.fixture("leaf", (.78, 0, -.11), moves=True, corner=.4)
    for stock, m in leaf_parts(-1, 700): fx.add(stock, half(m, 0, False))
    back = lambda m: m.turn("y", 180, (x, 0, 0))
    fx.add("brass", back(plate(rounded(.090, .300, .004, 1, x, 1.24), .0016, .0006).move(0, 0, T).handled(.8)))
    slotted(lambda st, m: fx.add(st, back(m)), "brass", [(x+a*.036, 1.24+b*.138) for a in (-1, 1) for b in (-1, 1)], T+.0016, .003, 703)
    fx.add("iron", back(lean(.105, .078, .026, .003).move(x-.004, 1.052, T+.013)))
    fx.add("brass", back(turned([(0, .026), (.009, .026), (.008, .036), (.019, .044), (.021, .053), (.016, .061), (0, .063)], 12, "z").kept(.4).move(x+.018, 1.052, T)))
    slotted(lambda st, m: fx.add(st, back(m)), "iron", [(x-.048, 1.082), (x-.048, 1.022), (x+.040, 1.082), (x+.040, 1.022)], T+.026, .003, 705)
    west = shop.fixture("leaf_west", (-.78, 0, -.11), corner=.4)
    for stock, m in leaf_parts(1, 720, pressed): west.add(stock, half(m, 0, False))
    k = LEAF[0]-.062
    west.add("brass", plate(rounded(.090, .300, .004, 1, k, 1.24), .0016, .0006).turn("y", 180, (k, 0, 0)).move(0, 0, -T-.004).handled(.8))
    west.add("door_oak", wood(between((LEAF[0]-.018, .016, -T-.013), (LEAF[0]+.024, 2.06, -T-.001), .002, "z"), "y", 706))
    # Bolts above and below, shot since 1965. The upper one has bent with the leaf.
    for lo, hi in ((.03, .30), (1.76, 2.05)):
        west.add("iron", between((k+.015, lo, -T-.016), (k+.037, hi, -T-.012), .001), tube([(k+.026, lo-.02, -T-.022), (k+.026, hi, -T-.022)], .0055, n=7, e=.7, caps=True), turned([(0, .0), (.007, .0), (.007, .016), (0, .018)], 8, "z").turn("y", 180).move(k+.026, (lo+hi)/2, -T-.026))
    fr = shop.fixture("door_frame", corner=1.05)
    a, b, top = -.78, .78, 2.070
    for i, (lo, hi, sk, ax) in enumerate((((DOOR[0], 0, -.200), (a, DOOR[2], -.110), "XyYz", "y"), ((b, 0, -.200), (DOOR[1], DOOR[2], -.110), "xyYz", "y"), ((a, top, -.200), (b, DOOR[2], -.110), "yXxz", "x"))):
        fr.add("door_oak", wood(between(lo, hi, .002, sk), ax, 740+i))
    for i, (lo, hi, ax) in enumerate((((a, .012, -.168), (a+.014, top, -.140), "y"), ((b-.014, .012, -.168), (b, top, -.140), "y"), ((a, top-.014, -.168), (b, top, -.140), "x"))):
        fr.add("door_oak", wood(between(lo, hi, .002), ax, 745+i))
    wide = [(0, 0), (0, .018, 0), (.062, .018, 0), (.066, .026, 0), (.082, .026, 0), (.086, 0, 0)]
    for i, m in enumerate(mitred_parts(wide, [(b, 0), (b, top), (a, top), (a, 0)], False)): fr.add("trim_oak", wood(m, "yxy"[i], 750+i).turn("y", 180).move(0, 0, SOUTH))
    fr.add("trim_oak", wood(threshold(), "x", 760))


def threshold(outside=False, ticks=13):
    """A hardwood board, hollow where two leaves of feet went over it. The lot sees its nose."""
    sill = [(.036, -.022), (.036, -.004), (.030, .004), (-.040, .018), (-.100, .017)] if outside else [(-.100, .017), (-.185, .016), (-.20, .000)]
    m = run([(z, y) for z, y in sill], -.78, .78, 0, ticks=np.linspace(-.78, .78, ticks), caps="").kept(.4)
    q = m.p.copy(); q[:, 1] -= .008*np.exp(-((m.p[:, 0]-.34)/.24)**2)*(m.p[:, 1] > .001)
    return Mesh(q, m.n, m.t, m.e, m.uv, m.tone)


# --- Clock ------------------------------------------------------------------------

def clock(shop, dial=(0, 0, 1, 1), brand=(0, 0, 1, 1)):
    """Regulator on the east wall. dial and brand are cells of the atlas (stock print).
    Local: x along the wall to the south, z into the room."""
    stocks(shop)
    at = (EAST, 0, -2.6)
    fx = shop.fixture("clock", at, -90, corner=.4)
    W, lo, hi, D = .46, .80, 2.28, .165
    oak = lambda m, axis="y", seed=0: fx.add("trim_oak", wood(m, axis, 800+seed))
    for s in (-1, 1): oak(between((min(s*W/2, s*(W/2-.018)), lo, 0), (max(s*W/2, s*(W/2-.018)), hi, D), .003, "Z"), "y", s)
    oak(brick((-W/2+.01, lo, .002), (W/2-.01, hi, .012), "ZXxYy"), "y", 3); oak(brick((-W/2+.01, lo, 0), (W/2-.01, lo+.018, D), "ZXxz"), "x", 4); oak(brick((-W/2+.01, hi-.018, 0), (W/2-.01, hi, D), "ZXxz"), "x", 5)

    def around(profile, y, seed):
        """A moulding round three sides of the case, mitred at the corners."""
        for i, m in enumerate(mitred_parts(profile, [(-W/2, 0), (-W/2, -D-.022), (W/2, -D-.022), (W/2, 0)], False)):
            oak(wood(m.turn("x", -90).move(0, y, 0), "zxz"[i], seed+i), "zxz"[i], seed+i)
    around([(0, 0), (.006, 0, 0), (.010, .012, 0), (.026, .030, 0), (.030, .044, 0), (.040, .048, 0), (.040, .064, 0), (-.05, .064)], hi-.004, 10)
    around([(-.05, -.030), (.024, -.030, 0), (.030, -.020, 0), (.030, .010, 0), (.018, .022, 0), (.010, .040, 0), (0, .044)], lo, 20)
    oak(brick((-W/2-.01, lo-.0300, 0), (W/2+.01, lo-.0299, D+.03), "XxyZz"), "x", 25)
    oak(run([(0, -.052), (.052, -.040), (.11, -.018), (D-.01, 0), (0, 0)], -.14, .14, 0).move(0, lo-.029, 0).kept(.6), "x", 26)
    f = .042
    face = [(-f, D+.004), (-f, D+.014, 0), (-f+.008, D+.022, 0), (-.004, D+.022, 0), (0, D+.020, 0), (0, D)]
    for i, m in enumerate(mitred_parts(face, [(-W/2+.004, lo+.045), (W/2-.004, lo+.045), (W/2-.004, hi-.008), (-W/2+.004, hi-.008)])): oak(m, "xy"[i % 2], 30+i)
    for y in (1.02, 2.06): fx.add("brass", lathe([(0, -.028), (.0045, -.028, 0), (.0045, .028, 0), (0, .028)], 7, 0).move(W/2-.001, y, D+.012))
    fx.add("brass", turned([(0, 0), (.0100, 0), (.0100, .0030), (.0060, .0050), (.0060, .0100), (.0090, .0140), (.0080, .0190), (0, .0200)], 12, "z").kept(.5).move(-W/2+.026, 1.46, D+.022))
    # Movement board and dial. The dial is one closed disc, so nothing shines through at the hands.
    dy = 1.990
    oak(between((-W/2+.018, 1.785, .080), (W/2-.018, hi-.018, .092), .002, "Zy"), "x", 40)
    r, n = .1700, 40
    a = np.arange(n)*2*pi/n
    ring = np.stack([r*np.cos(a), r*np.sin(a), 0*a+.1060], 1)
    x, y, w, h = dial
    fx.add("print", Mesh(np.concatenate([ring, [[0, 0, .1060]]]), [(0, 0, 1)]*(n+1), [(n, k, (k+1) % n) for k in range(n)], 1.,
                         np.concatenate([np.stack([x+w*(.5+.5*np.cos(a)), y+h*(.5-.5*np.sin(a))], 1), [[x+w/2, y+h/2]]])).move(0, dy, 0))
    fx.add("brass", turned([(.1900, .0920), (.1910, .0990), (.1860, .1100), (.1760, .1130), (.1685, .1070)], 40, "z").kept(.5).move(0, dy, 0))
    fx.add("iron", turned([(.0100, .1055), (.0100, .1078), (0, .1078)], 12, "z").move(0, dy, 0))
    fx.add("brass", lean(.128, .036, .010, .001).move(0, 1.767, .0880))
    fx.add("print", print_quad([(-.060, 1.752, .0935), (.060, 1.752, .0935), (.060, 1.782, .0935), (-.060, 1.782, .0935)], (0, 0, 1), brand))
    # The contacts that once drove every clock in town.
    fx.add("bakelite", lean(.120, .050, .016, .002).move(0, .905, .020))
    for x in (-.042, -.014, .014, .042):
        fx.add("brass", turned([(.0070, 0), (.0070, .0060), (.0030, .0080), (.0030, .0140), (0, .0140)], 8, "z").kept(.5).move(x, .905, .028))
        fx.add("cord", tube(curve([(x, .905, .036), (x*1.5, .86, .040), (x*1.2, .83, .026)], 2), .0017, n=4))
    fx.add("glass", quad((-W/2+.04, lo+.075, D+.010), (W-.08, 0, 0), (0, hi-lo-.12, 0)))

    spot = lambda x, y, z: (EAST-z, y, -2.6+x)
    pend = shop.fixture("pendulum", spot(0, 1.775, .050), -90, moves=True, corner=.4)
    pend.add("steel", brick((-.0035, -.012, -.0010), (.0035, .006, .0010)))
    pend.add("trim", lean(.016, .600, .007, .002).move(0, -.310, 0))
    pend.add("brass", turned([(0, -.0130), (.030, -.0110), (.062, 0), (.030, .0110), (0, .0130)], 28, "z").kept(.6).move(0, -.640, 0))
    pend.add("brass", turned([(0, -.735), (.0035, -.735), (.0035, -.712), (.0100, -.710), (.0100, -.700), (0, -.698)], 8).kept(.4))
    for name, long, wide, z in (("hand_hour", .092, .0125, .1100), ("hand_minute", .142, .0090, .1140)):
        h = shop.fixture(name, spot(0, dy, z), -90, moves=True)
        outline = [(wide*.35, -.026), (wide*.42, 0), (wide*.50, long*.60), (0, long), (-wide*.50, long*.60), (-wide*.42, 0), (-wide*.35, -.026)]
        h.add("blued", plate(outline, .0014, .0004), turned([(.0105, 0), (.0105, .0016), (.0070, .0026), (0, .0026)], 14, "z"))
    # Clock wires: up out of the case, along the wall under the ceiling, across to the board and down.
    pipe = shop.fixture("clock_pipe", corner=.9)
    y, x = 2.700, EAST-.030
    path = [(x, hi+.05, -2.6), (x, y-.06, -2.6), *[(x, y-.06+.06*sin(a), -2.66+.06*cos(a)) for a in np.linspace(.3, pi/2, 4)], (x, y, -4.86), *[(x-.06+.06*cos(a), y, -4.86-.06*sin(a)) for a in np.linspace(.4, pi/2, 4)],
            (9.33, y, -4.92), *[(9.33-.06*sin(a), y-.06+.06*cos(a), -4.92) for a in np.linspace(.4, pi/2, 4)], (9.27, 1.325, -4.92)]
    pipe.add("zinc", tube(path, .0095, n=8, e=.85))
    for p, ax in (((x, hi+.065, -2.6), "y"), ((x, y, -3.75), "z"), ((9.27, 1.338, -4.92), "y")):
        c = lathe([(0, -.016), (.0135, -.016, 0), (.0135, .016, 0), (0, .016)], 10, 0).kept(.4)
        pipe.add("zinc", (c if ax == "y" else c.turn("x", 90)).move(*p))
    for z in (-3.1, -4.4): pipe.add("zinc", brick((EAST-.042, y-.012, z-.009), (EAST, y+.012, z+.009), "x"))
    pipe.add("zinc", tube([(9.75, y+.01, -4.92), (9.75, float(ceiling(-4.92)), -4.92)], .003, n=5))


# --- What hangs and lies about -------------------------------------------------------

def shade_parts(k=1., n=20):
    line = [(r*k, h*k) for r, h in SHADE]
    return turned(line[:7][::-1], n).kept(.8), turned(line[6:][::-1], n).kept(.8)


def dead_lamps(shop):
    """Two pendants that stay dark, at x 3.60 and 8.88 over the board. The third, lit one is not mine."""
    stocks(shop)
    fx = shop.fixture("dead_lamps", corner=.7)
    for x, tilt in ((3.60, 3.), (8.88, -4.)):
        pendant(fx, x, 2.19, -4.45, tilt)


def pendant(fx, x, y, z, tilt=0., bulb="dead_bulb"):
    """The lamp of the photograph on its cord. y is where the shade is held."""
    top = float(ceiling(z))
    put = lambda m: m.turn("z", tilt).turn("x", tilt*.6).move(x, y, z)
    out, inn = shade_parts()
    fx.add("enamel_green", put(out)); fx.add("enamel_white", put(inn))
    fx.add("bakelite", put(turned([(.030, -.049), (.034, -.030), (.034, .002), (.020, .040), (.012, .052), (0, .052)], 14).kept(.7)))
    fx.add(bulb, put(turned([(0, -.127), (.016, -.124), (.030, -.108), (.031, -.088), (.016, -.058), (.012, -.040)], 14)))
    fx.add("cord", tube(curve([(x, y+.050, z), (x+.004, (y+top)/2, z), (x, top, z)], 2), .0036, n=5))
    fx.add("bakelite", turned([(0, -.030), (.030, -.026), (.050, -.008), (.050, 0)], 16).kept(.6).move(x, top, z))


def small(shop):
    """Wastepaper basket, and the nail of a calendar."""
    stocks(shop)
    fx = shop.fixture("basket", (2.46, 0, -.52), corner=.4)
    r0, r1, h = .112, .142, .300
    def dent(p):
        flat = p*[1, 0, 1]
        return p-flat/np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-6)*(.016*bump(p, (.10, .19, .09), .055))[:, None]
    middle = (r0+r1)/2
    outer = turned([(r0+.003, 0), (r0+.004, .010), (r0+.001, .030), (middle, .16), (r1-.003, h-.008), (r1+.0035, h), (r1-.003, h+.004)], 26).kept(.8)
    inner = turned([(r1-.003, h+.004), (middle-.003, .16), (r0-.002, .012), (0, .012)], 26).kept(.9)
    fx.add("bin_green", outer.warp(dent).shade(dirt(850, .12, .3)), inner.warp(dent).shade(lambda p: .35+.65*smooth(0, h, p[:, 1])))
    for k, (x, z, r) in enumerate(((.03, .02, .046), (-.05, -.02, .040), (.02, -.06, .038))):
        a, b = np.meshgrid(np.linspace(0, 2*pi, 9), np.linspace(-pi/2, pi/2, 6), indexing="ij")
        d = np.stack([np.cos(b)*np.cos(a), np.sin(b), np.cos(b)*np.sin(a)], -1)
        g = np.random.default_rng(850+k).uniform(.78, 1.12, d.shape[:2]); g[-1] = g[0]; g[:, 0] = g[0, 0]; g[:, -1] = g[0, -1]
        fx.add("paper", strip(d*(r*g)[..., None], d, 1.).move(x, .055+r*.3, z).shade(.8))
    nail = shop.fixture("calendar_nail", (EAST, 1.62, -1.35), -90)
    nail.add("steel", tube([(0, 0, -.004), (0, .003, .014)], .0013, n=6, e=.6), turned([(.0034, .0140), (.0030, .0154), (0, .0156)], 8, "z").move(0, .003, 0))


def hook_rail(shop):
    """Oak rail with twelve double cast hooks and a brass holder for a name over each."""
    stocks(shop)
    fx = shop.fixture("hook_rail", (WEST, 0, -2.73), 90, corner=.6)
    end = 2.17
    board = [(0, 1.625), (.018, 1.625, 0), (.022, 1.631, 0), (.022, 1.789, 0), (.018, 1.795, 0), (0, 1.795)]
    top = [(0, 1.828), (.012, 1.828, 0), (.015, 1.832, 0), (.015, 1.904, 0), (.012, 1.908, 0), (0, 1.908)]
    fx.add("trim_oak", wood(run(board, -end, end, 0).kept(.5), "x", 940), wood(run(top, -end, end, 0).kept(.5), "x", 941))
    for i in range(12):
        x = .36*i-1.98
        half_ = [(0, 1.640), (.010, 1.648), (.014, 1.668), (.010, 1.690), (.013, 1.715), (.009, 1.745), (0, 1.757)]
        fx.add("japanned", plate(half_+[(-a, b) for a, b in half_[-2:0:-1]], .0045, .0012, inner=.05).move(x, 0, .022).kept(.4))
        up = curve([(x, 1.722, .024), (x, 1.712, .046), (x, 1.714, .068), (x, 1.725, .088), (x, 1.745, .098)], 1)
        fx.add("japanned", tube(up, np.linspace(.0060, .0042, len(up)), n=5, e=.6), turned([(0, -.0085), (.0060, -.006), (.0085, 0), (.0060, .006), (0, .0085)], 8).move(x, 1.751, .099).handled(.35))
        low = curve([(x, 1.672, .024), (x, 1.652, .038), (x, 1.651, .052), (x, 1.668, .062)], 1)
        fx.add("japanned", tube(low, .0045, n=5, e=.5), turned([(0, -.0065), (.0065, 0), (0, .0065)], 7).move(x, 1.672, .063).handled(.4))
        slotted(fx.add, "japanned", [(x, 1.649), (x, 1.736)], .0265, .0028, 950+i)
        a, b, yc = .047, .018, 1.868
        fx.add("brass", mitred([(-.0040, .0030), (.0010, .0030), (.0010, 0)], [(x-a, yc+b), (x-a, yc-b), (x+a, yc-b), (x+a, yc+b)], False, 0).move(0, 0, .015).kept(.4))


def cards(shop, cell=None):
    """Twelve names, 90 x 32 mm. cell(i) gives left, top, width, height in the atlas; without it card i takes u from i/12."""
    fx = shop.fixture("cards", (WEST, 0, -2.73), 90)
    rng = np.random.default_rng(941)
    for i in range(12):
        m = sheet(lambda u, v: ((u-.5)*.090, (v-.5)*.032, .0008+.0010*np.sin(pi*v)), 1, 2, cell(i) if cell else (i/12, 0, 1/12, 1), back=False)
        fx.add("print", m.turn("z", rng.uniform(-1.4, 1.4)).move(.36*i-1.98, 1.868, .0160).shade(rng.uniform(.82, 1.)))


ALL = (rooms, trim, borrowed, windows, doors, clock, dead_lamps, small, hook_rail, cards)


def everything(shop):
    for make in ALL: make(shop)
