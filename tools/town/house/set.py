"""The rooms of Alice Dunn's house: python tools/town/house/set.py

Shell, trim and light of the rooms are made here, the furniture in things.py. Each room
is a node of its own, so that place.gd draws only what can be seen from where one stands.
"""
import sys
from math import cos, pi, sin
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1]/"kit")]
from shop import *
from prints_of import sheet as pages
import things

FLOOR, UPPER, RISE, TREAD, FOOT, STAIR_X = things.FLOOR, things.UPPER, things.RISE, things.TREAD, things.FOOT, things.STAIR_X
TOP, ROOF = 2.74, 5.345						# ceilings
KIT = (-1.80, 1.70, -7.80, -4.06)				# kitchen: west, east, north, south
PAR = (-1.80, 1.80, -3.94, 0.)					# parlor
SHAFT = (-2.92, -1.92, -5.62, 0.)				# stair and landing
SCREEN = (.48, FLOOR, 1.36, 2.42)				# openings as left, foot, right, top in the world
WAY = (-5.62, FLOOR, -4.72, 2.42)				# kitchen to stair
WIDE = (-1.1, FLOOR, 1.1, 2.45)					# kitchen to parlor
LOW = (-3.80, 1.30, -3.00, 1.83)					# from the parlor onto the stair
HERS = (-1.52, UPPER, -.68, UPPER+2.02)
SINK = (-7.22, 1.68, -6.50, 2.46)				# window over the sink
UPSTAIRS = (-3.32, 3.42, -2.88, 4.18)				# small window half way up
FRONT = [(x-.40, 1.0, x+.40, 2.35) for x in (-.85, .85)]

shop = Shop("house")
for name, what in {
    "bead": laid("res://town/house/bead", (.66, 1.32), worn="8a6a45"),
    "boards": laid("res://town/house/boards", (.83, 2.49), worn="8a7355"),
    "lino": laid("linoleum", (1.83, 1.83), tint=(1.12, 1.18, 1.06), worn="6a5a44"),
    # A trace of nap: without it the paper mirrors the lamps like varnish.
    "paper_kitchen": laid("wallpaper", (1.06, 1.06), worn="b7ab92", sheen=.002),
    "paper_parlor": laid("wallpaper", (1.06, 1.06), tint=(.70, .80, .74), worn="b7ab92", sheen=.002),
    "spread": laid("chenille", (.64, .64), tint=(.94, .95, .92), by="uv", sheen=.25),
    "chrome": part("b9bcbb", .24, 1.),
    "paint": laid("woodpaint", (.60, 2.40), tint=(.98, .98, .94), by="uv", worn="9a7a52"),
    # The sheets of the kit are red. Here only the line and the exit may be: faded olive and gray-brown.
    "drape": laid("curtain", (.60, .60), tint=(1.11, 1.31, 1.71), by="uv", thin=.05, sheen=.2, worn="5a4c3a"),
    "cafe": laid("bedlinen", (.60, .60), tint=(.92, .88, .76), by="uv", thin=.2, sheen=.15, worn="b9b1a0"),
    "rug": laid("carpet", (.90, .90), tint=(1.22, 1.63, 2.19), worn="6b5a40", sheen=.25),
    "brocade": laid("upholstery", (.40, .40), tint=(1.5, 1.6, 1.5), by="uv", sheen=.3, worn="6b5a40"),
    "plastic": glass((.93, .95, .92), .17, .085), "clear_glass": glass((.93, .97, .95), .05, .02), "green_glass": glass((.52, .72, .54), .08, .16),
    "amber": glass((.92, .55, .20), .10, .16), "dark_water": glass((.72, .74, .72), .03, .02), "net": glass((.30, .31, .30), .6, .30),
    "icebox_white": part("d6d2c2", .26, 0., "paint"), "iron_white": part("d8d5c8", .18, 0., "plastic"),
    "laminate": part("8f9a8c", .26, 0., "plastic"), "blue": part("4f7690", .35, 0., "plastic"), "pill_white": part("e4e1d8", .7), "pill_yellow": part("d3a52c", .6),
    "phone_ivory": part("cdc19c", .30, 0., "plastic"), "gown": part("bcc1c4", .95, 0., "cloth"), "slipper": part("6f5a63", .95, 0., "cloth"),
    "mud": part("4f4232", .85), "boot": part("1b1c1b", .27), "tread": part("64503c", .46, 0., "wood"), "rail": part("5b3f29", .34, 0., "wood"), "chintz": part("a9a78f", .92, 0., "cloth", .06),
    "coat": part("4a4238", .94, 0., "cloth"), "kettle": part("5e7f86", .30, 0., "paint"), "red_wax": part("7a5a44", .5, 0., "wax"),
    "flame": glow("ffb45a", 0, 7.), "gap": glow("ffb060", 1, 1.3), "night": glow("8b9aa3", 3, .035),
}.items(): shop.stock(name, what)

ROOMS = {n: shop.fixture(n, moves=True, corner=.36) for n in ("kitchen", "parlor", "stair")}
# Painted boards are long and thin. Their faces keep light on the sheet, the arrises need little.
TRIM = {n: shop.fixture(n+"_trim", moves=True, corner=1.1) for n in ROOMS}


def lay(mesh, axis=None):
    """Texture places in metres for boards and cloth: the grain runs along axis, or along
    the longest side of the piece."""
    size = np.ptp(mesh.p, axis=0)
    k = {"x": 0, "y": 1, "z": 2}.get(axis, int(np.argmax(size)))
    others = [i for i in range(3) if i != k]
    n = np.abs(mesh.n)
    side = np.where(n[:, others[0]] > n[:, others[1]], others[1], others[0])
    u = mesh.p[np.arange(len(mesh.p)), side]
    out = mesh.like(mesh.p, mesh.n)
    seed = abs(hash((round(float(mesh.p[:, 0].mean()), 3), round(float(mesh.p[:, 1].mean()), 3), round(float(mesh.p[:, 2].mean()), 3)))) % 997
    out.uv = np.stack([u+seed*.0131, mesh.p[:, k]+seed*.0717], 1)
    return out


def block(a, b, r=.0025, seg=1):
    a, b = np.minimum(a, b), np.maximum(a, b)
    return box(*(b-a), r, seg).move(*((a+b)/2))


def trim(room, a, b, r=.0025, axis=None, tone=None):
    a, b = np.minimum(a, b), np.maximum(a, b)
    m = box(*(b-a), r, inner=0)			# 44 triangles. The chips are in the sheet of the paint.
    m.e[:] = .8
    m = lay(m.move(*((a+b)/2)), axis)
    TRIM[room].add("paint", m.shade(tone) if tone else m)


def face(room, stock, side, a0, a1, y0, y1, at, holes=()):
    """A wall seen from the side it is named after: "n" stands north and looks south.
    a0, a1 and the holes are world x for n and s, world z for w and e."""
    w, h = a1-a0, y1-y0
    if side in "ne": cut = [(l-a0, f-y0, r-l, t-f) for l, f, r, t in holes]
    else: cut = [(a1-r, f-y0, r-l, t-f) for l, f, r, t in holes]
    m = wall((w, h), cut)
    m = {"n": lambda: m.move(a0, y0, at), "s": lambda: m.turn("y", 180).move(a1, y0, at),
         "w": lambda: m.turn("y", 90).move(at, y0, a1), "e": lambda: m.turn("y", -90).move(at, y0, a0)}[side]()
    ROOMS[room].add(stock, m)


def free(a0, a1, y0, y1, holes, more=0.):
    """What is left of a wall line between the openings that it meets."""
    line = [(a0, a1)]
    for l, f, r, t in holes:
        if f < y1 and t > y0:
            line = [p for a, b in line for p in ((a, min(b, l-more)), (max(a, r+more), b)) if p[1]-p[0] > .02]
    return line


def strip_(room, side, line, y0, y1, at, deep, r=.003):
    """A board that lies on a wall: skirting, rail, moulding."""
    s = {"n": 1, "w": 1, "s": -1, "e": -1}[side]
    for a, b in line:
        if side in "ns": trim(room, (a, y0, at), (b, y1, at+s*deep), r, "x")
        else: trim(room, (at, y0, a), (at+s*deep, y1, b), r, "z")


def casing(room, side, hole, at, wide=.095, deep=.022, sill=False, foot=True):
    """Boards round an opening, the upper one a little longer, as a carpenter does it."""
    l, f, r, t = hole
    s = {"n": 1, "w": 1, "s": -1, "e": -1}[side]
    put = (lambda a, b, y0, y1, d, ax: trim(room, (a, y0, at), (b, y1, at+s*d), .003, ax)) if side in "ns" else (lambda a, b, y0, y1, d, ax: trim(room, (at, y0, a), (at+s*d, y1, b), .003, ax))
    flat = "x" if side in "ns" else "z"
    put(l-wide, l, f, t, deep, "y"); put(r, r+wide, f, t, deep, "y")
    put(l-wide-.012, r+wide+.012, t, t+wide+.012, deep+.004, flat)
    put(l-wide-.026, r+wide+.026, t+wide+.012, t+wide+.030, deep+.020, flat)
    if sill:
        put(l-wide-.03, r+wide+.03, f-.028, f, deep+.045, flat)
        put(l-wide, r+wide, f-.105, f-.028, deep, flat)


def lining(room, side, hole, a, b, sill=False):
    """The depth of an opening, boarded from one wall to the next."""
    l, f, r, t = hole
    if side == "z":		# the wall runs along x
        trim(room, (l-.012, f, a), (l+.004, t, b), .001, "y"); trim(room, (r-.004, f, a), (r+.012, t, b), .001, "y")
        trim(room, (l, t-.004, a), (r, t+.012, b), .001, "x")
        if sill: trim(room, (l, f-.012, a), (r, f+.004, b), .001, "x")
    else:
        trim(room, (a, f, l-.012), (b, t, l+.004), .001, "y"); trim(room, (a, f, r-.004), (b, t, r+.012), .001, "y")
        trim(room, (a, t-.004, l), (b, t+.012, r), .001, "z")
        if sill: trim(room, (a, f-.012, l), (b, f+.004, r), .001, "z")


def sash(room, hole, side, at):
    """Two over two seen from indoors, glass with the night behind it."""
    l, f, r, t = hole
    s = .040
    m = (f+t)/2
    P = (lambda a, y, d: (a, y, at+d)) if side in "ns" else (lambda a, y, d: (at+d, y, a))
    k = {"n": 1, "w": 1, "s": -1, "e": -1}[side]
    for y0, y1, d in ((f, m+.018, .012), (m-.018, t, -.016)):
        d *= k
        c = (l+r)/2
        for a, b, p, q in ((l, l+s, y0, y1), (r-s, r, y0, y1), (l, r, y0, y0+s), (l, r, y1-s, y1), (c-.010, c+.010, y0, y1)):
            trim(room, P(a, p, d-.012), P(b, q, d+.012), .002)
        a, b = P(l+s, y0+s, d), P(r-s, y1-s, d)
        u = np.array(P(r-s, y0+s, d))-a; v = np.array(P(l+s, y1-s, d))-a
        way = np.array([0, 0, k]) if side in "ns" else np.array([k, 0, 0])
        ROOMS[room].add("clear_glass", quad(a, u, v, way))
    # A lock on the meeting rail.
    ROOMS[room].add("brass", block(P((l+r)/2-.025, m+.018, .004*k), P((l+r)/2+.025, m+.030, .030*k), .003))


# --- The rooms ---------------------------------------------------------------------

def kitchen():
    n = "kitchen"
    w, e, no, so = KIT
    RAIL = FLOOR+1.02
    for side, a0, a1, at, holes in (("n", w, e, no, [SCREEN]), ("e", no, so, e, [SINK]), ("w", no, so, w, [WAY]), ("s", w, e, so, [WIDE])):
        face(n, "bead", side, a0, a1, FLOOR, RAIL, at, holes)
        face(n, "paper_kitchen", side, a0, a1, RAIL, TOP, at, holes)
        strip_(n, side, free(a0, a1, RAIL, RAIL+.05, holes, .095), RAIL-.012, RAIL+.012, at, .034, .005)
        strip_(n, side, free(a0, a1, RAIL, RAIL+.05, holes, .095), RAIL-.050, RAIL-.012, at, .016)
        strip_(n, side, free(a0, a1, FLOOR, FLOOR+.1, holes, .095), FLOOR, FLOOR+.115, at, .018, .005)
        strip_(n, side, free(a0, a1, TOP-.05, TOP, holes), TOP-.048, TOP, at, .040, .010)
    ROOMS[n].add("lino", quad((w, FLOOR, so+.12), (e-w, 0, 0), (0, 0, no-so-.24), (0, 1, 0)))
    ROOMS[n].add("ceiling", quad((w, TOP, no), (e-w, 0, 0), (0, 0, so-no), (0, -1, 0)))
    casing(n, "n", SCREEN, no); lining(n, "z", SCREEN, -7.92, no)
    casing(n, "w", WAY, w); lining(n, "x", WAY, -1.92, w)
    ROOMS[n].add("lino", quad((-1.92, FLOOR, WAY[2]), (.12, 0, 0), (0, 0, WAY[0]-WAY[2]), (0, 1, 0)))
    casing(n, "s", WIDE, so); lining(n, "z", WIDE, so, PAR[2])
    casing(n, "e", SINK, e, .08, sill=True); lining(n, "x", SINK, e, e+.12, True)
    sash(n, SINK, "e", e+.06)
    ROOMS[n].add("night", quad((e+.13, SINK[1], SINK[0]), (0, 0, SINK[2]-SINK[0]), (0, SINK[3]-SINK[1], 0), (-1, 0, 0)))
    # A short curtain on a wire in the lower half of it.
    def cloth(u, v):
        z = SINK[0]-.03+(SINK[2]-SINK[0]+.06)*u
        fold = .013*np.sin(z*78+1.3*np.sin(z*11))*(.6+.4*v)
        return e-.045+fold, SINK[1]+.02+.36*v, z
    m = sheet(cloth, 60, 4, thick=.0006)
    m.uv = np.stack([m.p[:, 2]*1.4, m.p[:, 1]], 1)
    ROOMS[n].add("cafe", m)
    ROOMS[n].add("brass", tube([(e-.045, SINK[1]+.385, SINK[0]-.06), (e-.045, SINK[1]+.385, SINK[2]+.06)], .004, n=8, caps=True))
    # The door of the house stands open against the wall, day and night.
    k = ROOMS[n]
    leaf(n, (-.405, FLOOR+.012, no+.006), .86, 2.03)
    # Schoolhouse globe. No current since the lights went.
    k.add("brass", lathe([(0, TOP), (.065, TOP), (.060, TOP-.018), (.016, TOP-.034), (.010, TOP-.060), (.010, TOP-.22), (.048, TOP-.235), (.052, TOP-.262), (0, TOP-.262)][::-1], 24).move(.15, 0, -5.95))
    k.add("porcelain", lathe([(.0, TOP-.44), (.06, TOP-.432), (.118, TOP-.385), (.135, TOP-.335), (.105, TOP-.285), (.052, TOP-.258), (.05, TOP-.25)], 30, .001).move(.15, 0, -5.95))
    put(k, {s: [m.turn("y", 0) for m in ms] for s, ms in switchplate(1).items()}, (1.525, FLOOR+1.26, no+.001))
    put(k, {s: [m for m in ms] for s, ms in outlet().items()}, (e-.001, FLOOR+1.20, -5.62), -90)
    stove(); shelf(); hooks(); wall_things()


def leaf(room, at, w, h):
    """An outside door of the twenties: a light over a panel. Faces +Z."""
    k, t = ROOMS[room], .040
    s, lock = .115, .86
    x, y, z = at
    for a, b in (((0, 0), (s, h)), ((w-s, 0), (w, h)), ((s, 0), (w-s, .22)), ((s, lock), (w-s, lock+.15)), ((s, h-s), (w-s, h))):
        trim(room, (x+a[0], y+a[1], z), (x+b[0], y+b[1], z+t), .0015)
    trim(room, (x+s, y+.22, z+.010), (x+w-s, y+lock, z+t-.012), .001, "y")
    for y0, y1 in ((.22, lock), (lock+.15, h-s)):
        m = mitred([(0, 0), (-.004, .009), (-.013, .008), (-.018, 0)], [(s, y0), (w-s, y0), (w-s, y1), (s, y1)], True, .001)
        k.add("paint", lay(m.move(x, y, z+t-.012)))
    k.add("clear_glass", quad((x+s, y+lock+.15, z+.022), (w-2*s, 0, 0), (0, h-s-lock-.15, 0), (0, 0, 1)))
    k.add("seal", quad((x+s, y+lock+.15, z+.004), (w-2*s, 0, 0), (0, h-s-lock-.15, 0), (0, 0, 1)))
    knob = lathe([(0, .052), (.014, .051), (.025, .044), (.0275, .034), (.022, .022), (.010, .015), (.009, 0)][::-1], 24, .003, 1, axis="z")
    k.add("porcelain", knob.move(x+.06, y+.95, z+t)); k.add("iron", plate(rounded(.055, .17, .012, 3), .003).move(x+.06, y+.93, z+t))


def stove():
    """An apartment range, nineteen inches wide, between the sink and the table."""
    k = ROOMS["kitchen"]
    x0, x1, z0, z1, top = 1.06, 1.69, -5.735, -5.268, FLOOR+.905
    zc = (z0+z1)/2
    k.add("icebox_white", box(x1-x0, top-FLOOR-.09, z1-z0, .014, 3).move((x0+x1)/2, (top+FLOOR+.09)/2, zc).shade(dirt(31, .3, .14, FLOOR+.3, FLOOR+.1)))
    k.add("icebox_white", box(.040, .30, z1-z0, .010, 2).move(x1-.02, top+.15, zc))
    k.add("iron", block((x0+.03, FLOOR, z0+.02), (x1-.02, FLOOR+.09, z1-.02)))
    # Oven door, its handle, four taps and a slotted warming drawer.
    k.add("icebox_white", box(.022, .40, z1-z0-.05, .010, 3).move(x0-.008, FLOOR+.47, zc))
    k.add("chrome", tube(curve([(x0-.018, FLOOR+.645, z0+.09), (x0-.050, FLOOR+.645, z0+.11), (x0-.050, FLOOR+.645, z1-.11), (x0-.018, FLOOR+.645, z1-.09)], 5), .008, n=10, caps=True))
    k.add("icebox_white", box(.018, .15, z1-z0-.05, .008, 2).move(x0-.006, FLOOR+.175, zc))
    for i in range(5):
        z = z0+.075+i*(z1-z0-.15)/4
        k.add("enamel_black", lathe([(0, .030), (.013, .030), (.017, .022), (.019, 0)][::-1], 18, .002, axis="x").turn("y", 180).move(x0, top-.075, z))
        k.add("steel", box(.004, .024, .003, .0005).move(x0-.031, top-.075, z))
    # Burners sunk in the top and their grates.
    for cx in (x0+.17, x0+.43):
        for cz in (z0+.125, z1-.125):
            k.add("iron", lathe([(0, top+.004), (.030, top+.006), (.034, top+.002), (.034, top-.004)][::-1], 14).move(cx, 0, cz), lathe([(.070, top+.0005), (.090, top+.003), (.094, top)][::-1], 18).move(cx, 0, cz))
            for a in range(4):
                d = np.array([cos(a*pi/2+pi/4), 0, sin(a*pi/2+pi/4)])
                c = np.array([cx, 0, cz])
                k.add("iron", tube([c+d*.028+[0, top+.020, 0], c+d*.085+[0, top+.020, 0], c+d*.096+[0, top+.002, 0]], .0042, n=5, caps=True))
    kettle(x0+.17, top+.025, z0+.125)


def kettle(x, y, z):
    k = ROOMS["kitchen"]
    k.add("kettle", lathe([(0, 0), (.085, 0), (.092, .008), (.090, .050), (.070, .098), (.036, .112), (.034, .118), (.010, .124), (0, .125)], 36, .003, 2).move(x, y, z))
    k.add("kettle", tube(curve([(-.082, .040, 0), (-.118, .062, 0), (-.138, .098, 0)], 6), [.017]*3+[.012]*10 if False else .014, n=12).turn("y", 35).move(x, y, z))
    k.add("enamel_black", lathe([(0, .124), (.012, .128), (.012, .140), (0, .144)], 14).move(x, y, z))
    k.add("steel", tube(curve([(-.062, .096, 0), (-.060, .180, 0), (0, .212, 0), (.060, .180, 0), (.062, .096, 0)], 7), .0032, n=8).turn("y", 35).move(x, y, z))
    k.add("rail", tube(curve([(-.040, .200, 0), (0, .213, 0), (.040, .200, 0)], 5), .0095, n=12, caps=True).turn("y", 35).move(x, y, z))


def shelf():
    """Over the table: two boards, what she uses every day, and a cup for each of them."""
    k = ROOMS["kitchen"]
    e = KIT[1]
    z0, z1 = -5.18, -4.34
    for y in (1.86, 2.16):
        k.add("paint", lay(block((e-.19, y, z0), (e, y+.022, z1), .004), "z"))
        for z in (z0+.08, z1-.08):
            k.add("iron", tube(curve([(e-.16, y-.004, z), (e-.09, y-.03, z), (e-.012, y-.12, z)], 3), .0045, n=5, caps=True), block((e-.006, y-.15, z-.010), (e, y, z+.010), .001))
    can = lambda r, h: lathe([(0, 0), (r, 0), (r, h), (0, h)], 18, .003)
    for x, z, r, h in ((e-.10, z0+.12, .062, .165), (e-.10, z0+.27, .052, .135)):
        k.add("enamel_green", can(r, h).move(x, 1.882, z)); k.add("steel", lathe([(0, h), (r+.002, h), (r+.002, h+.016), (r-.01, h+.021), (0, h+.021)], 18).move(x, 1.882, z))
        side = lathe([(r+.0006, h*.12), (r+.0006, h*.88)], 18, .0001)
        k.add("print", pages.wrap(side, "tin", 180-90).move(x, 1.882, z))
    rng = np.random.default_rng(3)
    for i in range(4):				# jars
        z = z0+.45+i*.095
        r, h = rng.uniform(.030, .037), rng.uniform(.085, .12)
        k.add("clear_glass", lathe([(0, .002), (r, .002), (r, h*.82), (r*.78, h*.92), (r*.78, h)], 14).move(e-.085, 1.882, z))
        k.add(("red_wax", "linen", "walnut", "card")[i], lathe([(0, .004), (r-.003, .004), (r-.003, h*rng.uniform(.3, .75)), (0, h*.6)], 10).move(e-.085, 1.882, z))
        k.add("zinc", lathe([(0, h+.012), (r*.82, h+.012), (r*.82, h-.004)][::-1], 14).move(e-.085, 1.882, z))
    for i in range(6):				# plates on edge, cups on hooks
        k.add("porcelain", lathe([(0, 0), (.055, .001), (.062, .006), (.108, .017), (.110, .019), (.060, .009), (0, .004)], 18).turn("z", 80).move(e-.055-.012*(i % 2), 2.182+.112, z0+.13+i*.125) if i < 4 else lathe([(0, 0), (.028, 0), (.040, .045), (.043, .072), (.040, .070), (.034, .01), (0, .006)], 14).move(e-.09, 2.182, z0+.13+i*.125))
    for i in range(5):
        z = z0+.13+i*.15
        if i == 3: continue			# One hook is empty.
        cup = lathe([(0, 0), (.026, 0), (.038, .040), (.041, .068), (.038, .066), (.032, .008), (0, .005)], 12).turn("x", 62).move(e-.10, 1.770, z)
        k.add("porcelain", cup, tube(curve([(e-.10, 1.785, z+.062), (e-.10, 1.822, z+.056), (e-.10, 1.812, z+.020)], 4), .0035, n=5))
        k.add("brass", tube(curve([(e-.10, 1.860, z+.045), (e-.10, 1.815, z+.045), (e-.10, 1.812, z+.060), (e-.10, 1.826, z+.066)], 2), .0014, n=4))
    k.add("brass", tube(curve([(e-.10, 1.860, z0+.625), (e-.10, 1.815, z0+.625), (e-.10, 1.812, z0+.640), (e-.10, 1.826, z0+.646)], 2), .0014, n=4))


def hooks():
    """Beside the open door, over the mat: her coat, and an empty hook."""
    k = ROOMS["kitchen"]
    no = KIT[2]
    x0, x1, y = -1.0, -.46, FLOOR+1.60
    trim("kitchen", (x0, y-.045, no), (x1, y+.045, no+.020), .004)
    for x in (x0+.09, x0+.27, x0+.45):
        k.add("iron", tube(curve([(x, y+.010, no+.020), (x, y+.022, no+.050), (x, y+.050, no+.062)], 5), .0045, n=8, caps=True), tube(curve([(x, y-.010, no+.020), (x, y-.030, no+.034), (x, y-.020, no+.052)], 5), .0040, n=8, caps=True), box(.020, .062, .005, .002).move(x, y, no+.021))
    # A raincoat hung by its loop: shoulders fall from one point, the rest is weight.
    cx, top = x0+.27, y-.012
    f, g = lumps(41, .20, 7), lumps(42, .07, 7)
    a = np.linspace(-pi/2, pi/2, 31)
    t = np.linspace(0, 1, 15)
    A, T = np.meshgrid(a, t, indexing="ij")
    half = np.interp(T, [0, .05, .16, .4, 1], [.022, .075, .150, .165, .205])
    deep = np.interp(T, [0, .05, .16, .4, 1], [.030, .055, .080, .085, .100])
    fold = 1+.16*smooth(.08, .5, T)*np.sin(A*9+.8*np.sin(T*5))+.05*np.sin(A*17+3*T)
    p = np.stack([cx+half*np.sin(A)*fold, top-1.02*T, no+.022+deep*np.cos(A)*fold], -1)
    q = p.reshape(-1, 3)
    p[..., 2] += .012*f(q).reshape(A.shape)+.004*g(q).reshape(A.shape)
    p[..., 2] = np.maximum(p[..., 2], no+.004)
    coat = soft_normals(grid(p))
    k.add("coat", coat.shade(dirt(12, .2, .2)))
    for s in (-1, 1):				# sleeves hang in front, empty
        path = curve([(cx+s*.105, top-.13, no+.075), (cx+s*.165, top-.30, no+.105), (cx+s*.170, top-.52, no+.112), (cx+s*.160, top-.70, no+.108)], 7)
        w = np.linspace(.056, .046, len(path))*(1+.08*np.sin(np.linspace(0, 19, len(path))+s))
        k.add("coat", tube(path, w, w*.55, 14, caps=True).shade(.94))
    k.add("coat", tube(curve([(cx-.062, top-.075, no+.066), (cx-.03, top-.012, no+.058), (cx+.03, top-.012, no+.058), (cx+.062, top-.075, no+.066)], 6), .030, .010, 10, up=(0, 0, 1), caps=True).shade(.86))


def wall_things():
    k = ROOMS["kitchen"]
    w, e, no, so = KIT
    # The clock stopped with the lights, over the wide opening.
    y, x = 2.60, -1.42
    y = 2.18
    face_ = pages.card("clock").turn("y", 180).move(x, y, so-.024)
    k.add("print", face_)
    k.add("chrome", tube([(x+.108*cos(a), y+.108*sin(a), so-.022) for a in np.linspace(0, 2*pi, 37)[:-1]], .010, .016, 8, closed=True, up=(0, 0, 1)))
    k.add("enamel_cream", lathe([(0, 0), (.112, 0), (.112, .020), (0, .020)], 36, .004, axis="z").turn("y", 180).move(x, y, so))
    for a, r, wide in ((330.+1, .050, .0065), (12., .074, .0045)):		# two past eleven
        hand = box(wide, r, .0012, .0004).move(0, r*.42, 0).turn("z", -a).turn("y", 180).move(x, y, so-.030)
        k.add("enamel_black", hand)
    cord = curve([(x, y-.115, so-.010), (x+.01, y-.5, so-.012), (x-.004, FLOOR+.45, so-.026)], 8)
    k.add("cord", tube(cord, .0028, n=6)); put(k, outlet(), (x, FLOOR+.36, so-.020), 180)
    # Calendar and what is pinned under it, between phone and icebox.
    card = pages.card("calendar", curl=.018)
    k.add("print", card.turn("z", 1.4).turn("y", 90).move(w+.006, 1.80, -6.68))
    k.add("steel", lathe([(0, .006), (.004, .005), (.005, 0)][::-1], 10, axis="x").move(w+.006, 1.965, -6.675))
    # On the icebox: the chart, under two magnets, and the grange supper.
    k.add("print", pages.card("chart", bend=.002, cuts=(6, 6)).move(-1.415, 1.56, -7.020))
    for a, b in ((-1.500, 1.690), (-1.330, 1.692)): k.add("blue", lathe([(0, .008), (.011, .007), (.013, 0)][::-1], 16, axis="z").move(a, b, -7.019))
    k.add("print", pages.card("bulletin", curl=.01).turn("z", -4).move(-1.235, 1.27, -7.022))
    k.add("enamel_green", lathe([(0, .008), (.010, .007), (.012, 0)][::-1], 14, axis="z").move(-1.238, 1.365, -7.020))
    # A rag rug before the sink.
    k.add("rug", block((.52, FLOOR+.001, -7.10), (1.04, FLOOR+.010, -6.28), .003))


def parlor():
    n = "parlor"
    w, e, no, so = PAR
    k = ROOMS[n]
    for side, a0, a1, at, holes in (("n", w, e, no, [WIDE]), ("s", w, e, so, FRONT), ("w", no, so, w, [LOW]), ("e", no, so, e, [])):
        face(n, "paper_parlor", side, a0, a1, FLOOR, TOP, at, holes)
        strip_(n, side, free(a0, a1, FLOOR, FLOOR+.1, holes, .095), FLOOR, FLOOR+.165, at, .018, .006)
        strip_(n, side, free(a0, a1, TOP-.30, TOP-.2, holes), TOP-.245, TOP-.215, at, .020, .007)
        strip_(n, side, free(a0, a1, TOP-.05, TOP, holes), TOP-.060, TOP, at, .048, .014)
    k.add("boards", quad((w, FLOOR, so), (e-w, 0, 0), (0, 0, no-so-.0), (0, 1, 0)))
    k.add("oak", lay(block((WIDE[0], FLOOR-.01, KIT[3]+.0), (WIDE[2], FLOOR+.007, PAR[2]+.02), .004), "x"))
    k.add("ceiling", quad((w, TOP, no), (e-w, 0, 0), (0, 0, so-no), (0, -1, 0)))
    casing(n, "n", WIDE, no)
    for h in FRONT:
        casing(n, "s", h, so, .08, sill=True); lining(n, "z", h, 0, .12, True); sash(n, h, "s", .06)
    # The low opening onto the stair: a rail, five turned spindles, and the wall goes on above.
    casing(n, "w", LOW, w, .07, .020); lining(n, "x", LOW, -1.92, w, True)
    trim(n, (-1.90, LOW[1]-.02, LOW[0]), (-1.775, LOW[1]+.030, LOW[2]), .006, "z")
    span = LOW[2]-LOW[0]
    for i in range(5):
        z = LOW[0]+span*(i+.5)/5
        high = LOW[3]-LOW[1]-.03
        shape = [(.013, 0), (.013, .10), (.017, .115), (.010, .135), (.015, .24), (.0165, .30), (.010, high-.17), (.016, high-.13), (.012, high-.11), (.013, high-.10), (.013, high)]
        if i == 2:			# One is broken out, long ago. Its foot is still there.
            stump = lathe(shape[:3]+[(.013, .126), (.006, .139), (0, .131)], 10, .002)
            k.add("enamel_cream", stump.move(-1.86, LOW[1]+.03, z))
            continue
        k.add("enamel_cream", lathe(shape, 10, .002).move(-1.86, LOW[1]+.03, z))
    k.add("rug", block((-.82, FLOOR+.001, -3.30), (1.02, FLOOR+.012, -.85), .004))
    heater(); lamp_()
    # A clock and a dish on the sill of the right window would be behind the drape. Here is the radio.
    put(k, outlet(), (e-.001, FLOOR+.32, -1.5), -90)


def heater():
    """The oil heater that keeps the downstairs, by the east wall. It is out."""
    k = ROOMS["parlor"]
    x0, x1, z0, z1 = 1.24, 1.72, -3.72, -3.00
    k.add("enamel_brown", box(x1-x0, .74, z1-z0, .040, 4).move((x0+x1)/2, FLOOR+.47, (z0+z1)/2).shade(dirt(61, .3, .16, FLOOR+.3, FLOOR+.1)))
    for z in (z0+.08, z1-.08):
        for x in (x0+.07, x1-.07): k.add("iron", lathe([(0, 0), (.018, 0), (.022, .10), (0, .10)], 10).move(x, FLOOR, z))
    for i in range(9):
        y = FLOOR+.24+i*.046
        k.add("seal", block((x0-.0015, y, z0+.10), (x0+.004, y+.018, z1-.10), .0005))
        k.add("enamel_brown", block((x0-.010, y+.016, z0+.095), (x0+.002, y+.024, z1-.095), .002))
    k.add("chrome", block((x0-.006, FLOOR+.735, z0+.10), (x0, FLOOR+.750, z1-.10), .002))
    k.add("enamel_black", lathe([(0, .02), (.018, .018), (.020, 0)][::-1], 18, axis="x").turn("y", 180).move(x0, FLOOR+.79, z1-.10))
    k.add("steel", tube(curve([(x1-.10, FLOOR+.60, z0+.12), (x1+.02, FLOOR+.60, z0+.12), (x1+.08, FLOOR+.60, z0+.12)], 4), .065, n=20))
    k.add("linen", block((x0+.05, FLOOR+.8405, z0+.18), (x1-.05, FLOOR+.8425, z1-.18), .0006))


def lamp_():
    """A floor lamp in the corner by the right window. Its shade has faded on one side."""
    k = ROOMS["parlor"]
    x, z = -1.48, -.58
    k.add("brass", lathe([(0, 0), (.13, 0), (.13, .012), (.05, .030), (.014, .055), (.011, .30), (.016, .32), (.011, .34), (.011, 1.30), (.022, 1.33), (.011, 1.36), (.009, 1.52), (0, 1.52)], 24).move(x, FLOOR, z))
    r = [(.105, 1.66), (.150, 1.56), (.215, 1.36)]
    k.add("linen", lathe(r[::-1], 36, .001).move(x, FLOOR, z)); inner = lathe(r[::-1], 36, .001)
    k.add("linen", Mesh(inner.p*[.992, 1, .992], -inner.n, inner.t, inner.e).move(x, FLOOR, z))
    for rr, y in ((.105, 1.66), (.215, 1.36)): k.add("brass", tube([(x+rr*cos(a), FLOOR+y, z+rr*sin(a)) for a in np.linspace(0, 2*pi, 33)[:-1]], .003, n=5, closed=True))


def stair():
    n = "stair"
    w, e, no, so = SHAFT
    k = ROOMS[n]
    CAP = UPPER+.0
    for side, a0, a1, at, holes in (("n", w, e, no, []), ("s", w, e, so, []), ("w", no, so, w, [UPSTAIRS]), ("e", no, so, e, [WAY, LOW, HERS])):
        face(n, "paper_parlor", side, a0, a1, FLOOR, ROOF, at, holes)
        strip_(n, side, free(a0, a1, ROOF-.05, ROOF, holes), ROOF-.050, ROOF, at, .040, .010)
    strip_(n, "s", [(w, e)], UPPER, UPPER+.15, so, .018, .005)
    strip_(n, "w", [(FOOT+12*TREAD, so)], UPPER, UPPER+.15, w, .018, .005)
    strip_(n, "e", [(FOOT+12*TREAD, HERS[0]-.085), (HERS[2]+.085, so)], UPPER, UPPER+.15, e, .018, .005)
    k.add("lino", quad((w, FLOOR, FOOT+.02), (e-w, 0, 0), (0, 0, no-FOOT-.02), (0, 1, 0)))
    edge = FOOT+11*TREAD+.05
    k.add("boards", quad((w, UPPER, so), (e-w, 0, 0), (0, 0, edge-so), (0, 1, 0)))
    k.add("boards", quad((e, UPPER, HERS[2]), (.20, 0, 0), (0, 0, HERS[0]-HERS[2]), (0, 1, 0)))
    k.add("ceiling", quad((w, ROOF, no), (e-w, 0, 0), (0, 0, so-no), (0, -1, 0)))
    casing(n, "e", WAY, e)
    casing(n, "e", LOW, e, .055, .014)		# where one looks through to the parlor, going up
    casing(n, "w", UPSTAIRS, w, .07, sill=True); lining(n, "x", UPSTAIRS, w-.12, w, True); sash(n, UPSTAIRS, "w", w-.06)
    k.add("night", quad((w-.115, UPSTAIRS[1], UPSTAIRS[2]), (0, 0, UPSTAIRS[0]-UPSTAIRS[2]), (0, UPSTAIRS[3]-UPSTAIRS[1], 0), (1, 0, 0)))
    # Behind her door there is nothing that gives light back, but a strip of it on the floor.
    # It is taken away in the ninth minute, and then her room is there.
    k = shop.fixture("dark", moves=True, corner=.5)
    k.add("seal", quad((-1.72, UPPER-.1, -1.75), (0, 0, 1.3), (0, 2.3, 0), (-1, 0, 0)), quad((-1.92, UPPER+2.04, -1.75), (.2, 0, 0), (0, 0, 1.3), (0, -1, 0)))
    for z, way in ((-1.53, 1), (-.67, -1)): k.add("seal", quad((-1.80, UPPER-.1, z), (.08, 0, 0), (0, 2.2, 0), (0, 0, way)))
    k.add("gap", quad((-1.735, UPPER+.001, -1.50), (0, 0, .80), (0, .030, 0), (-1, 0, 0)))


def her_room():
    """A made bed, seen from the landing. Nobody has slept in it tonight."""
    k = shop.fixture("room", moves=True, corner=.30)
    x0, x1, z0, z1, y, top = -1.80, .62, -2.80, -.06, UPPER, UPPER+2.36
    k.add("boards", quad((x0, y, z1), (x1-x0, 0, 0), (0, 0, z0-z1), (0, 1, 0)))
    k.add("paint", lay(quad((x0, top, z1), (x1-x0, 0, 0), (0, 0, z0-z1), (0, -1, 0))))
    k.add("paper_parlor", quad((x1, y, z0), (0, 0, z1-z0), (0, top-y, 0), (-1, 0, 0)), quad((x0, y, z0), (x1-x0, 0, 0), (0, top-y, 0), (0, 0, 1)),
          quad((x0, y, z1), (x1-x0, 0, 0), (0, top-y, 0), (0, 0, -1)))
    k.add("paint", lay(block((x1-.018, y, z0), (x1, y+.15, z1), .003)), lay(block((x0, y, z0), (x1, y+.15, z0+.018), .003)), lay(block((x0, y, z1-.018), (x1, y+.15, z1), .003)))
    # An iron bed with its side to the door. The spread is pulled tight over the pillow.
    a, b, foot, head = -.44, .50, -2.14, -.20
    for z, high in ((foot, .82), (head, 1.12)):
        bow = curve([(a, y, z), (a, y+high-.12, z), (a+.10, y+high, z), (b-.10, y+high, z), (b, y+high-.12, z), (b, y, z)], 7)
        k.add("rail", tube(bow, .015, n=10))
        for i in range(1, 6): k.add("rail", things.rod((a+(b-a)*i/6, y+.34, z), (a+(b-a)*i/6, y+high-.01, z), .006, 8))
        k.add("rail", things.rod((a, y+.34, z), (b, y+.34, z), .010, 8))
    def smooth(p):
        up = np.clip((p[:, 1]+.10)/.20, 0, 1)
        pillow = np.exp(-((p[:, 2]-.72)/.20)**4)*(1-(np.abs(p[:, 0])/.47)**4).clip(0, 1)
        return p+np.stack([0*up, up*(.105*pillow-.012*np.exp(-((p[:, 2]+.1)/.5)**2)), 0*up], 1)
    k.add("spread", lay(box(.94, .24, 1.86, .035, 4, cut=(18, 3, 40)).warp(smooth).move((a+b)/2, y+.47, (foot+head)/2)))
    for x, way in ((a+.004, -1), (b-.004, 1)): k.add("spread", lay(quad((x, y+.16, foot+.05), (0, 0, head-foot-.10), (0, .25, 0), (way, 0, 0))))
    # Her slippers, side by side, the toes to the door.
    for z, lean in ((-1.215, .03), (-1.105, -.02)):
        wide = lambda t: .043*np.sqrt(np.clip(1-((t-.5)/.5)**4, 0, 1))*(1.06-.22*t)		# t from the toe to the heel
        sole = box(.245, .016, .084, .007, 3, cut=(24, 0, 6)).warp(lambda p: np.stack([p[:, 0], p[:, 1], p[:, 2]/.042*(wide(np.clip(p[:, 0]/.245+.5, .004, .996))), ], 1))
        upper = sheet(lambda u, v: (-.121+.002+.150*v-.022*np.sin(pi*u)*v, .006+(.012+.050*np.sqrt(np.clip(v, 0, 1)))*np.clip(np.sin(pi*u), 0, 1)**.7, -np.cos(pi*u)*1.02*wide(.012+.61*v)), 18, 12, thick=.005)
        for m in (sole, upper): k.add("slipper", m.turn("y", np.degrees(lean)).move(-.93, y+.0085, z))


# --- What things.py makes ------------------------------------------------------------

STOCK = {"enamel": "iron_white", "rubber": "rubber", "chrome": "chrome", "steel": "steel", "china": "porcelain", "laminate": "laminate", "bluebox": "blue", "void": "seal",
         "amber": "amber", "ivory": "phone_ivory", "white": "pill_white", "yolk": "pill_yellow", "glass": "clear_glass", "glass_green": "green_glass", "brass": "brass",
         "chimney": "clear_glass", "flame": "flame", "water": "dark_water", "tread": "tread", "riser": "paint", "string": "rail", "rail": "rail", "iron": "iron", "paint": "paint",
         "porcelain": "porcelain", "oak": "oak", "velvet": "drape", "rubber_wet": "boot", "mud": "mud", "brocade": "brocade", "plastic": "plastic", "cotton": "chintz", "gown": "gown",
         "slipper": "slipper"}
WHERE = {"kitchen": ["icebox", "drainboard", "table", "pillbox", "white", "yellow", "cutter", "glasses", "glass", "oil", "phone", "pan", "mat"],
         "parlor": ["photographs", "rods"], "stair": ["stairs", "casing"]}


def printed_(mesh, name):
    x, y, w, h = pages.cell(name)
    out = mesh.like(mesh.p, mesh.n)
    out.uv = np.stack([x+mesh.uv[:, 0]*w, y+mesh.uv[:, 1]*h], 1)
    return out


def bring(title, fx, change=lambda m: m, only=None, but=()):
    for kind, meshes in things.fixtures[title].items():
        if kind in but or only and kind not in only: continue
        for m in meshes:
            m = change(m)
            if kind == "rubber_wet": m = Mesh(m.p, m.n, m.t, 0., m.uv, m.tone)		# at 0 no dust settles on them
            if kind in ("platter", "label_white", "label_yellow"): fx.add("print", printed_(m, kind))
            elif kind == "photo": fx.add("print", printed_(m, "photographs"))
            else:
                stock = STOCK[kind]
                if kind == "enamel" and title == "icebox": stock = "icebox_white"
                what = shop.stocks[stock]
                if what["kind"] == "laid" and what["by"] == "uv":
                    if kind == "velvet":		# As much cloth as was bought, whatever width it hangs in.
                        u = (m.p[:, 0]-m.p[:, 0].min())/max(np.ptp(m.p[:, 0]), 1e-6)
                        m = m.like(m.p, m.n); m.uv = np.stack([1.62*u, m.p[:, 1]], 1)
                    else: m = lay(m)
                fx.add(stock, m)


def furniture():
    for make in (things.icebox, things.drainboard, things.platter, things.table, things.phone, things.pan, things.stairs, things.her_door, things.chair, things.curtains,
                 things.boots, things.mat, things.sofa, things.photographs, things.alice): make()
    for room, titles in WHERE.items():
        for title in titles: bring(title, TRIM[room] if title in ("stairs", "casing") else ROOMS[room], (lambda m: m.move(.10, FLOOR, -7.54)) if title == "mat" else lambda m: m,
                                 but=("brass", "flame") if title == "oil" else ())
    # Burner and flame stand millimetres from the light itself. Would they give light back in the trace,
    # one ray that finds them by chance burns an orange spot into a wall across the room.
    bring("oil", shop.fixture("burner", casts=False), only=("brass", "flame"))
    bring("chair", shop.fixture("chair", (-2.67, UPPER, -.24), moves=True, casts=False))
    bring("sofa", shop.fixture("sofa", (-1.38, FLOOR, -2.15), moves=True), lambda m: m.move(1.38, -FLOOR, 2.15))
    bring("drape_right", ROOMS["parlor"], lambda m: m.move(-.85, FLOOR, -.36))
    bring("drape_left", shop.fixture("drape", (.85, FLOOR, -.36), moves=True, states="a"))
    bring("drape_drawn", shop.fixture("drawn", (.85, FLOOR, -.36), moves=True, states="b"))
    bring("boots", shop.fixture("boots", (1.0, FLOOR, -.24), moves=True))
    bring("wet_marks", shop.fixture("wet", (1.0, FLOOR+.001, -.24), moves=True))
    bring("wet_marks", shop.fixture("wet_mat", (.10, FLOOR+.0095, -7.54), 180, moves=True, casts=False))
    bring("platter", shop.fixture("platter", (1.58, 1.45, -6.1), moves=True, casts=False), lambda m: m.turn("x", -90))
    bring("shards", shop.fixture("shards", (.86, FLOOR, -6.1), moves=True, casts=False))
    bring("her_door", shop.fixture("door", (-1.86, UPPER, -1.51), moves=True, corner=.5))
    bring("knob", shop.fixture("knob", (-.022, .97, .75), moves=True, parent="door"))
    hang = shop.fixture("receiver", (-1.745, 1.505, -6.15), moves=True, casts=False)		# or its shade stays on the wall
    bring("cord_down", hang)
    bring("receiver", hang, lambda m: m.turn("x", 180).turn("y", 40).move(*things.DANGLE))
    hung = shop.fixture("hung", (-1.695, 1.625, -6.15), moves=True, casts=False)		# after the ninth minute
    bring("receiver_up", hung, lambda m: m.move(1.695, -1.625, 6.15))
    bring("cord_up", hung, lambda m: m.move(1.695, -1.625, 6.15))
    shop.fixture("given", (-2.02, UPPER+.0005, -1.1), moves=True, casts=False).add("pill_white", plate([(.0045*cos(a), .0045*sin(a)) for a in np.linspace(0, pi, 12)], .0036, .0006).turn("x", -90))


def screen():
    """The screen door: a light frame that has been slammed for seventy years."""
    fx = shop.fixture("screen", (1.34, FLOOR, -7.9), moves=True, casts=False, corner=1.1)
    for x0, x1, y0, y1 in ((-.84, -.775, 0, 2.04), (-.065, 0, 0, 2.04), (-.775, -.065, 0, .16), (-.775, -.065, 1.96, 2.04), (-.775, -.065, .92, .99)):
        fx.add("paint", lay(block((x0, y0+.008, -.014), (x1, y1, .014), .003)))
    for y0, y1 in ((.16, .92), (.99, 1.96)):
        fx.add("net", quad((-.775, y0, 0), (.71, 0, 0), (0, y1-y0, 0), (0, 0, 1)))
    fx.add("iron", tube(curve([(-.80, 1.00, .014), (-.80, 1.02, .045), (-.80, 1.12, .045), (-.80, 1.14, .014)], 4), .005, n=8, caps=True))
    fx.add("steel", tube([(-.05, 1.55+.004*k, .020+.0045*(-1)**k) for k in range(44)], .0011, n=4))


if __name__ == "__main__":
    kitchen(); parlor(); stair(); her_room(); furniture(); screen()
    shop.export()
