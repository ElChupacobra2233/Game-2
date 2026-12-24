"""The cell block of the sheriff's office: stair, corridor, three cells, gate and
release, in metres of the place. See README.md beside this file.

    build/venv/bin/python tools/town/cells/block.py [whole]

Writes game/town/cells/block.glb, one node per stock of each fixture. Parts that
move are modelled round their own origin. With `whole` nothing hidden is left out.
"""
from math import pi, sin, cos
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/station"))
import hall_set as shop
import wing_set as wing
from hall_set import Fixture, eased, fix, knuckle, rivet, rubs, screw
from hall_shapes import Mesh, box, bump, curve, dirt, join, lathe, lumps, plate, rounded, run, sheet, smooth, strip, tube
from wing_set import conduit, point, quad, ribbon, strap

OUT = ROOT/"game/town/cells/block.glb"
W, B, E, N, S = -2.1, -.7, 1.6, -14.55, -7.05	# Wall, bars, back of the cells, end wall, foot of the stair.
LOW, TOP = -.96, 1.65
CELLS = (-8.35, -10.8, -13.25)
EDGE = -5.65
SHIFT = .115		# From bar to bar.


def cylinder(a, b, r, n=10, e=.8, rings=3):
    a, b = np.array(a, float), np.array(b, float)
    return tube([a+(b-a)*k/rings for k in range(rings+1)], r, n=n, e=e)


# --- The room itself ----------------------------------------------------------

def shell():
    fx = Fixture("shell")
    H = TOP-LOW
    long = S-N
    cut = lambda size: max(1, int(round(size/.3)))
    wall = lambda corner, a, b, n: fx.add("block", quad(corner, a, b, n, (cut(np.linalg.norm(a)), cut(np.linalg.norm(b)))))
    wall((W, LOW, N), (0, 0, long), (0, H, 0), (1, 0, 0))
    wall((W, LOW, N), (E-W, 0, 0), (0, H, 0), (0, 0, 1))
    # The wall beside the stair, from the gate down.
    wall((W, LOW, S), (0, 0, -5.-S), (0, 2.4-LOW, 0), (1, 0, 0))
    wall((B, LOW, S), (0, 0, -5.-S), (0, 2.4-LOW, 0), (-1, 0, 0))
    # Behind the first bars there is a pier as thick as the walls between the cells.
    edges = [S]+[z+s*1.15 for z in CELLS for s in (1, -1)]+[N]
    for z in CELLS:
        wall((E, LOW, z-1.15), (0, 0, 2.30), (0, H, 0), (-1, 0, 0))
        wall((B, LOW, z+1.15), (E-B, 0, 0), (0, H, 0), (0, 0, -1))
        wall((B, LOW, z-1.15), (E-B, 0, 0), (0, H, 0), (0, 0, 1))
    for a, b in ((S, CELLS[0]+1.15), (CELLS[0]-1.15, CELLS[1]+1.15), (CELLS[1]-1.15, CELLS[2]+1.15), (CELLS[2]-1.15, N)):
        if a-b > .01: wall((B, LOW, b), (0, 0, a-b), (0, H, 0), (-1, 0, 0))
    # Drop of the ceiling at the foot of the stair, and the slab.
    fx.add("slab", quad((W, TOP, -6.5), (B-W, 0, 0), (0, 2.4-TOP, 0), (0, 0, 1), (5, 3)), quad((W, 2.4, -6.5), (B-W, 0, 0), (0, 0, 1.25), (0, -1, 0), (5, 4)))
    fx.add("slab", quad((W, TOP, N), (E-W, 0, 0), (0, 0, -6.5-N), (0, -1, 0), (12, 26)))
    low = lumps(31, 1.3)
    floor = quad((W, LOW, N), (E-W, 0, 0), (0, 0, S-N), (0, 1, 0), (24, 48))
    floor.p[:, 1] += .006*low(floor.p)
    fx.add("concrete", floor)


def office():
    """The room above, 6 by 5 m: plaster, tiles on the floor, a boarded ceiling."""
    fx = Fixture("office")
    def wall(corner, along, high, n, holes=(), stock="plaster"):
        """A wall with holes as (from, to, low, top) in metres of its own."""
        corner, along = np.array(corner, float), np.array(along, float)
        long = np.linalg.norm(along); w = along/long
        xs = sorted({0, long, *[v for h in holes for v in h[:2]], *np.arange(.5, long, .5)}); ys = sorted({0, high, 1.1, *[v for h in holes for v in h[2:]], .55, 1.6, 2.2})
        xs = [v for v in xs if 0 <= v <= long]; ys = [v for v in ys if 0 <= v <= high]
        for x0, x1 in zip(xs, xs[1:]):
            for y0, y1 in zip(ys, ys[1:]):
                m = ((x0+x1)/2, (y0+y1)/2)
                if any(h[0] < m[0] < h[1] and h[2] < m[1] < h[3] for h in holes): continue
                fx.add(stock, quad(corner+w*x0+[0, y0, 0], w*(x1-x0), (0, y1-y0, 0), n))
        for a, b, c, d in holes:
            back = -np.array(n, float)*.25
            for q, u, m in (((a, c), (0, d-c, 0), w), ((b, c), (0, d-c, 0), -w)): fx.add(stock, quad(corner+w*q[0]+[0, q[1], 0], back, u, m))
            fx.add(stock, quad(corner+w*a+[0, d, 0], w*(b-a), back, (0, -1, 0)))
            if c > 0: fx.add("oak", quad(corner+w*a+[0, c, 0], w*(b-a), back, (0, 1, 0)))
    wall((-3, 0, 0), (6, 0, 0), 2.8, (0, 0, -1), [(1.05, 2.15, 1.0, 2.05), (3.95, 4.95, 0, 2.14)])
    wall((-3, 0, -5), (6, 0, 0), 2.8, (0, 0, 1), [(1.07, 2.08, 0, 2.15)])
    wall((-3, 0, -5), (0, 0, 5), 2.8, (1, 0, 0))
    wall((3, 0, -5), (0, 0, 5), 2.8, (-1, 0, 0))
    fx.add("lino", quad((-3, 0, -5.02), (6, 0, 0), (0, 0, 5.3), (0, 1, 0), (24, 20)))
    fx.add("slab", quad((-3, 2.8, -5), (6, 0, 0), (0, 0, 5), (0, -1, 0), (12, 10)))
    fx.add("lino", quad((-2.1, 0, -5.3), (1.4, 0, 0), (0, 0, .3), (0, 1, 0), (4, 1)))


def stair():
    """Poured in one go, trodden hollow in the middle, an iron nosing let into each edge."""
    fx = Fixture("stair")
    worn = lumps(41, .4)
    def trod(p):
        across = np.exp(-((p[:, 0]+1.42)/.30)**2)
        return p-np.stack([0*across, across*.007*(p[:, 1] > p[:, 1].max()-.02), 0*across], 1)
    landing = box(1.4, .20, .65, .012, 2, (8, 0, 2), .02).move(-1.4, -.10, -5.325)
    fx.add("concrete", landing.warp(trod))
    for i in range(5):
        top = -.16*(i+1)
        step = box(1.4, .20, .30, .012, 2, (8, 0, 2), .02).move(-1.4, top-.10, EDGE-.13-.28*i)
        step = step.warp(trod).shade(dirt(50+i, .5, .25))
        fx.add("concrete", step)
    for i in range(6):
        y, z = -.16*i, EDGE-.28*i
        nose = plate(rounded(1.30, .042, .006, 2), .004, .001).turn("x", -90).move(-1.4, y-.0018, z+.026)
        fx.add("steel", nose.warp(trod).handled(.7))
        for x in (-1.95, -1.4, -.85):
            h, c = screw(.0055, 30*i+x*50)
            for stock, m in (("steel", h), ("seal", c)): fx.add(stock, m.turn("x", -90).move(x, y+.0018-(.006 if x == -1.4 else 0), z+.026))
    # A rail on the outer wall, bright from hands.
    line = [(B-.012, .93, -5.42), (B-.075, .93, -5.46), (B-.075, .90, -5.62), (B-.075, .10, -7.02), (B-.075, .06, -7.10), (B-.012, .06, -7.13)]
    fx.add("pipe", tube(curve(line, 5), .017, n=12, e=.75).handled(.55))
    for t in (.12, .5, .88):
        y, z = .90-.80*t, -5.62-1.40*t
        fx.add("bars", tube([(B, y-.05, z), (B-.045, y-.05, z), (B-.072, y-.018, z)], .006, n=6, caps=True), lathe([(0, 0), (.028, 0), (.028, .004), (0, .005)], 14, .001).turn("z", 90).move(B, y-.05, z))


# --- Steel --------------------------------------------------------------------

def grating(fx, x, z0, z1, y0, y1, seed, rails=(.09, .98, 2.44), frame=True):
    """Round bars through flat ones, as such fronts were welded up in 1958. Four coats of paint."""
    count = max(2, int(round((z1-z0)/SHIFT)))
    rng = np.random.default_rng(seed)
    for k in range(count+1):
        z = z0+(z1-z0)*k/count
        if frame and k in (0, count): continue
        lean = rng.normal(0, .0012, 2)
        bar = cylinder((x, y0, z+lean[0]), (x+lean[1], y1, z), .0112, 8, .9, 3)
        # Bright at the height where hands have closed round it.
        hold = np.exp(-((bar.p[:, 1]-(y0+1.25+rng.normal(0, .06)))/.16)**2)*rng.uniform(.2, .75)
        bar.e = np.clip(bar.e-hold, 0, 1)
        fx.add("bars", bar.shade(dirt(seed+k, .4, .18)))
        for y in rails:
            # The weld: a bead round the bar above and below the flat.
            for s in (-1, 1):
                fx.add("bars", lathe([(.0168, 0), (.0106, .0075)], 5, .0).turn("x", 0 if s > 0 else 180).move(x, y0+y+s*.0255, z))
    for y in rails: fx.add("bars", box(.0095, .050, z1-z0, .0018, 1, (0, 0, 8)).move(x, y0+y, (z0+z1)/2).shade(dirt(seed+90, .5, .2)))
    if frame:
        for z in (z0, z1): fx.add("bars", box(.050, y1-y0, .0100, .0018, 1, (0, 8, 0)).move(x, (y0+y1)/2, z).shade(dirt(seed+91, .4, .2)))
        for y in (y0+.005, y1-.005): fx.add("bars", box(.050, .010, z1-z0, .0018).move(x, y, (z0+z1)/2))


def fronts():
    for i, middle in enumerate(CELLS):
        fx = Fixture(f"front_{i+1}")
        grating(fx, B, middle-.32, middle+1.145, LOW+.002, TOP-.02, 100+20*i)
        fx.add("bars", box(.060, TOP-LOW-.02, .060, .003, 1, (0, 8, 0)).move(B, (LOW+TOP)/2, middle-1.115).shade(dirt(170+i, .4, .2)))
        # The number, cut from plate and welded on.
        fx.add("prints_block", sheet(lambda u, v: ((u-.5)*.16, (v-.5)*.16, 0*u), 1, 1, (.25*i, 0., .25, .25), back=False).turn("y", -90).move(B-.030, .98, middle+.40))
        fx.add("bars", box(.004, .20, .20, .001).move(B-.0265, .98, middle+.40))
        # What takes the lock: a box as wide as a hand, on the standing part.
        lock(fx, middle-.32, i)


def lock(fx, z, i):
    body = box(.085, .26, .15, .004, 2, (0, 3, 2)).move(B-.022, .10, z+.085)
    if i == 1:
        # The one that was bent when they put Dell in: the cover has buckled and jams the bolt.
        body = body.warp(lambda p: p+np.stack([.018*bump(p, (B-.06, .06, z+.04), .07)-.010*bump(p, (B-.06, .16, z+.10), .05), 0*p[:, 0], -.012*bump(p, (B-.06, .06, z+.01), .06)], 1))
    fx.add("bars", rubs(body, 200+i, .12))
    face = B-.022-.0425
    for dy, dz in ((-.11, .03), (-.11, .14), (.11, .03), (.11, .14)):
        h, c = screw(.0062, 17+80*dy+i*30)
        for stock, m in (("bars", h), ("seal", c)): fx.add(stock, m.turn("y", -90).move(face+(.0 if i != 1 else .001), .10+dy, z+dz))
    fx.add("steel", lathe([(.0165, 0), (.0165, .003), (.0130, .0042), (.0052, .0042), (.0052, .001), (0, .001)], 18, .0008, axis="x").turn("y", 180).move(face, .10, z+.085).handled(.35))
    fx.add("seal", box(.001, .017, .0042, .0002).move(face-.0046, .093, z+.085))


def cell_door():
    """Hangs from two rollers and runs behind the standing bars. Origin in the plane of the bars, in the middle."""
    fx = Fixture("celldoor")
    half = .43
    grating(fx, 0., -half, half, -1.17, 1.33, 300)
    for z in (-.30, .30):
        fx.add("bars", box(.012, .17, .070, .002).move(.0, 1.385, z))
        fx.add("steel", lathe([(0, -.012), (.012, -.012), (.030, -.012), (.030, -.004), (.024, -.004), (.024, .004), (.030, .004), (.030, .012), (0, .012)], 18, .001, axis="x").move(.022, 1.435, z))
    # Keeper of the bolt, and a flap for the tray.
    fx.add("bars", box(.050, .20, .040, .003).move(-.012, -.145, half+.012))
    y = -.02
    fx.add("bars", box(.010, .16, .46, .003).move(-.008, y, 0.), box(.030, .012, .46, .002).move(-.020, y-.085, 0.))
    for z in (-.16, .16): fx.add("bars", knuckle(.006, .010, 5, 10).turn("x", 90).move(-.018, y-.080, z))


def track():
    """The housing in which the doors run, with the shaft of the release in it, and
    the rod that goes from there to the wheel on the end wall."""
    fx = Fixture("track")
    z0, z1 = N+.002, S-.05
    front = box(.004, .150, z1-z0, .0015, 1, (0, 2, 24)).move(B-.075, 1.570, (z0+z1)/2)
    under = box(.050, .004, z1-z0, .0015, 1, (0, 0, 24)).move(B-.050, 1.496, (z0+z1)/2)
    dent = lambda p: p+np.stack([.006*bump(p, (B-.075, 1.54, -9.2), .12)+.004*bump(p, (B-.075, 1.56, -12.4), .09), 0*p[:, 0], 0*p[:, 0]], 1)
    fx.add("bars", rubs(front.warp(dent), 401, .3).shade(dirt(402, .8, .22)), under)
    for z in np.arange(z0+.25, z1, .72):
        for y in (1.525, 1.615):
            h = rivet(.0065, .003).turn("y", -90).move(B-.077, y, z)
            fx.add("bars", h)
    for z in (-9.62, -12.05):
        fx.add("bars", box(.006, .158, .060, .0015).move(B-.077, 1.570, z))
    # Rail inside, seen from the cells.
    fx.add("steel", box(.010, .036, z1-z0, .001, 1, (0, 0, 10)).move(B+.045, 1.62, (z0+z1)/2))


def release():
    """The handle's stub on the end wall: a cast case with a square, a plate, and a guard for the shaft."""
    x, y, z = -1.4, .36, N
    fx = Fixture("release", (x, y, z))
    case = box(.30, .36, .075, .012, 3, (4, 5, 1), .02).move(0, .02, .0375)
    case = case.warp(lambda p: p+.0012*np.stack([lumps(410, .06)(p)]*3, 1)).shade(dirt(411, .25, .2))
    fx.add("enamel", case)
    fix(fx, "steel", [(-.125, -.135), (.125, -.135), (-.125, .175), (.125, .175)], .075, .0085, 412)
    # Collar and square. The square has bright corners and a dimple from the lathe.
    fx.add("steel", lathe([(.046, .070), (.046, .082), (.038, .090, .002), (.022, .092), (.022, .086), (0, .086)], 28, .0015, 2, "z"))
    fx.add("steel", box(.018, .018, .070, .0014, 2).move(0, 0, .118).handled(.45))
    # An arrow cast in the case: which way it turns.
    a = np.linspace(-.3, 2.2, 14)
    arc = np.stack([.080*np.cos(a), .080*np.sin(a), 0*a+.0755], 1)
    fx.add("enamel", tube(arc, .0045, .0022, n=6, up=(0, 0, 1), e=.35))
    tip = arc[-1]; d = np.array([-sin(2.2), cos(2.2)])*.026; q = np.array([d[1], -d[0]])*.6
    fx.add("enamel", plate([tip[:2]+d, tip[:2]+q, tip[:2]-q], .003, .001, base=0.).move(0, 0, .0745).kept(.35))
    # The plate above: enamelled steel on four screws.
    fx.add("prints_block", sheet(lambda u, v: ((u-.5)*.52, (v-.5)*.16, 0*u), 1, 1, (0., .25, 1., .3077), back=False).move(0, .30, .0076))
    fx.add("steel", box(.526, .166, .007, .002).move(0, .30, .0036))
    fix(fx, "steel", [(-.245, .30), (.245, .30)], .0078, .006, 413)
    # Guard of the shaft: up to the ceiling and over to the housing of the doors.
    up = TOP-y
    fx.add("bars", box(.235, .075, .060, .004, 1, (3, 0, 0)).move(.150+.1175, .02, .032))
    fx.add("bars", box(.075, up+.0175, .060, .004, 1, (0, 8, 0)).move(.3475, (up-.0175)/2, .034).shade(dirt(414, .4, .2)))
    fx.add("bars", box(.33, .075, .060, .004, 1, (3, 0, 0)).move(.385+.165, up-.0800, .034))
    for yy in (.48, .84): fx.add("bars", box(.115, .030, .068, .002).move(.3475, yy, .034))


def iron_box():
    """Talking box of 1971 on the corridor wall."""
    fx = Fixture("box", (W, .32, -8.2), 90)
    fx.add("enamel", rubs(box(.22, .30, .055, .008, 3, (3, 3, 0)).move(0, 0, .0275), 420, .1))
    holes = [(x*.0125, .055+y*.0125) for x in range(-5, 6) for y in range(-4, 5) if x*x+y*y*1.2 < 27]
    for x, y in holes:
        fx.add("seal", lathe([(.0036, 0), (0, .0002)], 7, .0001, axis="z").move(x, y, .0553))
    fx.add("steel", lathe([(.020, 0), (.020, .004), (.0145, .005), (.0145, .011), (.012, .013), (0, .0135)], 22, .001, 2, "z").move(0, -.075, .055).handled(.4))
    fx.add("prints_block", sheet(lambda u, v: ((u-.5)*.13, (v-.5)*.024, 0*u), 1, 1, (0., .56, .4, .074), back=False).move(0, -.118, .0554))
    fix(fx, "steel", [(-.095, .135), (.095, .135), (-.095, -.135), (.095, -.135)], .055, .0045, 421)
    conduit(fx, [(0, .15, .016), (0, TOP-.32-.03, .016)], .0085, "zinc", (), 422)
    for y in (.45, .85):
        for stock, m in strap(fx, None, .0085, "y"): fx.add(stock, m.turn("x", 90).move(0, y, .0090))


def pipe():
    """Heating main of the building above, dry since the summer. It carries every knock."""
    x, y = -2.03, .72
    fx = Fixture("pipe")
    line = [(x, y, z) for z in np.arange(S+.02, N-.001, -.5)]+[(x, y, N+.002)]
    main = tube(line, .0305, n=16, e=1.).shade(dirt(430, .5, .25))
    # Paint has gone where somebody has struck it for years.
    for z in (-10.75, -10.62, -13.6): main.e = np.minimum(main.e, 1-.7*np.exp(-((main.p[:, 2]-z)/.05)**2))
    fx.add("pipe", main)
    for z in (-7.9, -9.7, -11.5, -13.3):
        fx.add("pipe", lathe([(.031, -.030), (.040, -.028, .002), (.040, .028, .002), (.031, .030)], 16, .001).turn("x", 90).move(x, y, z))
    for z in (-7.45, -8.9, -10.4, -11.9, -13.9):
        a = np.linspace(.5*pi, -1.5*pi+.8, 12)
        ring = [(x+.033*cos(t), y+.033*sin(t), z) for t in a]
        fx.add("pipe", ribbon_z(ring, .024, .004), box(.045, .008, .024, .001).move(W+.022, y+.033, z))
    fx.add("pipe", lathe([(.0305, 0), (.052, 0), (.052, .006), (.0305, .008)], 20, .001).turn("x", 90).move(x, y, N+.001))
    # A bleed valve with a wheel, wet underneath.
    v = Fixture("valve", (x, y, -9.05))
    v.add("brass", lathe([(.012, .028), (.012, .060), (.017, .062), (.017, .084), (.010, .086), (.006, .110), (0, .110)], 14, .001))
    wheel = np.linspace(0, 2*pi, 23)[:-1]
    v.add("iron", tube(np.stack([.028*np.cos(wheel), 0*wheel+.106, .028*np.sin(wheel)], 1), .0042, n=7, closed=True, e=.5), box(.052, .005, .007, .001).move(0, .106, 0), box(.007, .005, .052, .001).move(0, .106, 0))


def ribbon_z(path, wide, thick):
    """Flat bar bent in the XY plane, as wide as its hand along Z."""
    p = np.array(path, float)
    d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    up = np.stack([d[:, 1], -d[:, 0], 0*d[:, 0]], 1)
    parts = []
    corners = [(-wide/2, -thick/2), (wide/2, -thick/2), (wide/2, thick/2), (-wide/2, thick/2)]
    for (a, b), (c, e) in zip(corners, corners[1:]+corners[:1]):
        rows = np.stack([p+[0, 0, a]+up*b, p+[0, 0, c]+up*e], 0)
        out = np.array([0, 0, (a+c)/wide])*(b != e)+up*((b+e)/thick)*(a != c)
        parts.append(strip(rows, np.broadcast_to(out, rows.shape), [[.4], [.4]]))
    return join(parts)


def lamp():
    """Bulkhead lamp in a cage, the only one that the battery still feeds."""
    x, z = -1.4, -9.6
    fx = Fixture("lamp", (x, TOP, z))
    cast = lathe([(0, 0), (.085, 0), (.085, .014, .003), (.074, .030, .003), (.066, .034), (0, .034)], 28, .002, 2).turn("x", 180)
    fx.add("enamel", cast.kept(.3))
    glass = lathe([(.060, .032), (.060, .070, .01), (.052, .105, .02), (.030, .128, .02), (0, .135)], 26, .008, 3).turn("x", 180)
    fx.add("glow", glass)
    for k in range(5):
        a = k*pi/5
        c, s = cos(a), sin(a)
        path = curve([(.072*c, -.030, .072*s), (.071*c, -.085, .071*s), (.050*c, -.134, .050*s), (0, -.150, 0), (-.050*c, -.134, -.050*s), (-.071*c, -.085, -.071*s), (-.072*c, -.030, -.072*s)], 4)
        fx.add("cage", tube(path, .0021, n=6, e=.6))
    for y, r in ((-.060, .0718), (-.105, .0655)):
        a = np.linspace(0, 2*pi, 27)[:-1]
        fx.add("cage", tube(np.stack([r*np.cos(a), 0*a+y, r*np.sin(a)], 1), .0021, n=6, closed=True, e=.6))
    wires = Fixture("wires")
    conduit(wires, [(x-.08, TOP-.014, z), (W+.016, TOP-.014, z), (W+.016, TOP-.014, S+.9), (W+.016, 2.0, S+.9+.25), (W+.016, 2.0, -5.30)], .0105, "zinc", (((W+.016, TOP-.014, -8.8), (0, 0, 1)),), 440)
    # Two others whose bulbs are dead.
    for k, zz in enumerate((-7.55, -12.6)):
        d = Fixture(f"dead_{k}", (x, TOP, zz))
        d.add("enamel", cast.kept(.3)); d.add("deadglass", Mesh(glass.p, glass.n, glass.t, glass.e))
        for j in range(5):
            a = j*pi/5; c, s = cos(a), sin(a)
            d.add("cage", tube(curve([(.072*c, -.030, .072*s), (.071*c, -.085, .071*s), (.050*c, -.134, .050*s), (0, -.150, 0), (-.050*c, -.134, -.050*s), (-.071*c, -.085, -.071*s), (-.072*c, -.030, -.072*s)], 3), .0021, n=5, e=.6))
    # The far one burns, but only in the river: "untrue" is thrown away above the water.
    fx = Fixture("untrue", (x, TOP, -12.6))
    fx.add("untrue", Mesh(glass.p*1.004, glass.n, glass.t, glass.e))
    conduit(wires, [(x, TOP-.012, S-.41), (x, TOP-.012, z+.09)], .0085, "zinc", (), 441)
    conduit(wires, [(x, TOP-.012, z-.09), (x, TOP-.012, -12.51)], .0085, "zinc", (), 442)


# --- In the cells ---------------------------------------------------------------

def bunk(i):
    z = CELLS[i]
    fx = Fixture(f"bunk_{i+1}", (E, LOW, z), -90)
    # Seen from the bars: x along the wall, y up, z towards the corridor.
    half, deep, y = .975, .74, .45
    tray = box(2*half, .004, deep-.03, .001, 1, (10, 0, 5)).move(0, y-.004, deep/2+.012)
    fx.add("bars", tray.warp(lambda p: p-np.stack([0*p[:, 0], .010*np.exp(-(p[:, 0]/.5)**2), 0*p[:, 0]], 1)))
    fx.add("bars", box(2*half, .050, .006, .002, 1, (8, 0, 0)).move(0, y-.008, deep), box(2*half, .050, .006, .002).move(0, y-.008, .015))
    for s in (-1, 1):
        fx.add("bars", box(.006, .050, deep, .002).move(s*half, y-.008, deep/2+.01))
        n = 12
        a, b = np.array([s*(half-.04), y+.006, deep-.03]), np.array([s*(half-.02), y+.66, .012])
        for k in range(n):
            c = a+(b-a)*(k+.5)/n
            t = np.linspace(0, 2*pi, 9)[:-1]
            long = (b-a)/np.linalg.norm(b-a)
            side = np.array([1., 0, 0]) if k % 2 else np.cross(long, [1., 0, 0])
            ring = c+np.outer(np.cos(t)*.036, long)+np.outer(np.sin(t)*.0105, side)
            fx.add("zinc", tube(ring, .0031, n=3, closed=True, e=.55))
        fx.add("zinc", lathe([(0, 0), (.022, 0), (.022, .005), (0, .006)], 12, .001, axis="z").move(b[0], b[1], .0))
    # Mattress: ticking over tired foam, thinner in the middle.
    soft = lumps(500+i, .35)
    def lie(p):
        q = p.copy()
        up = p[:, 1] > .03
        q[:, 1] += np.where(up, .010*soft(p)-.026*np.exp(-((p[:, 2]-.40)/.18)**2-(p[:, 0]/.62)**2), 0)
        q[:, 1] -= .012*np.exp(-(p[:, 0]/.5)**2)
        return q
    mattress = box(1.86, .085, .66, .024, 3, (12, 1, 7), .03).move(0, .045, 0).warp(lie)
    if i == 2: return
    fx.add("ticking", mattress.move(0, y-.002, .37))
    if i == 0: return
    if i == 1:
        # Dell has slept here since Tuesday. His blanket lies as he left it.
        fx = Fixture("slept", (E, LOW, z), -90)
        folds = lumps(520, .22); fine = lumps(521, .07)
        def left(u, v):
            x = -.80+1.02*u; zz = .12+.78*v
            p = np.stack([x, 0*x, zz], -1)
            drop = np.maximum(0, zz-.72)
            h = .072+.022*folds(p)+.009*fine(p)+.030*np.exp(-((x+.2-.3*v)/.07)**2)+.024*np.exp(-((x-.02+.2*v)/.05)**2)
            return x+.05*np.sin(5*v), y+h-drop*1.9, np.minimum(zz, .72)+.02*np.minimum(drop*8, 1)+.004*fine(p*1.3)
        fx.add("wool", sheet(left, 44, 26, back=False, rim=.6))


def nobody():
    """What is on Dell's bunk once he is lost: the blanket, folded, and his boots out of the water."""
    fx = Fixture("nobody", (E, LOW, CELLS[1]), -90)
    top, wave = .515, lumps(540, .11)
    for k in range(5):
        # One long piece, laid over and over: every edge a little beside the last.
        w, d = .44-.006*k, .31-.008*(k % 2)
        m = box(w, .021, d, .0095, 2, (6, 1, 5)).warp(lambda p: p+np.stack([0*p[:, 0], .005*wave(p+k), .004*wave(p+7+k)], 1))
        fx.add("folded", m.turn("y", (-2., 1.5, -.5, 2., .5)[k]).move(-.42+.004*(k % 3), top+.012+.0205*k, .40))
    for s in (-1, 1):
        # Work boots, ankle high, worn down at the toe.
        a = np.array([[0, .040, -.105], [0, .046, -.085], [0, .050, -.03], [0, .048, .03], [0, .040, .09], [0, .036, .135], [0, .030, .160], [0, .026, .168]])
        foot = tube(a, np.array([.020, .034, .037, .040, .046, .045, .032, .008]), np.array([.020, .036, .044, .042, .036, .030, .021, .006]), n=12, up=(0, 1., 0))
        b = np.array([[0, .050, -.052], [0, .090, -.058], [0, .140, -.060], [0, .188, -.066], [0, .190, -.066], [0, .150, -.062]])
        shaft = tube(b, np.array([.036, .037, .040, .044, .039, .034]), np.array([.046, .047, .049, .054, .049, .044]), n=12, up=(0, 0, 1.))
        sole = box(.082, .016, .272, .006, 2).warp(lambda p: p*np.where((abs(p[:, 2]) > .10)[:, None], [.74, 1, 1], 1)).move(0, .008, .030)
        laces = [tube([(-.026, .090+.022*n, -.004-.004*n), (0, .096+.022*n, .004-.006*n), (.026, .092+.022*n, -.004-.004*n)], .0022, n=3) for n in range(4)]
        put = lambda m: m.turn("y", 6*s).move(.16+.062*s, top, .41+.012*s)
        fx.add("boot", put(foot), put(shaft))
        fx.add("rubber", put(sole), put(box(.066, .014, .066, .004).move(0, .006, -.074)))
        fx.add("canvas", *[put(m) for m in laces])


def left_behind():
    """What any cell keeps that nobody uses: the mattress, rolled up. And on the wall
    toward cell two, as high as a forehead, one damp spot."""
    z, y = CELLS[2], LOW+.45
    fx = Fixture("rolled", (E-.37, y+.002, z-.52), 0)
    # A spiral, seen from its ends: .66 long, tied with a strip of its own cloth.
    turns, thick = 2.35, .058
    a = np.linspace(0, turns*2*pi, 64)
    rad = .052+thick*1.04*a/(2*pi)
    mid = np.stack([rad*np.sin(a), -rad*np.cos(a), 0*a], 1)
    d = np.gradient(mid, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    out = np.stack([d[:, 1], -d[:, 0], 0*d[:, 0]], 1)
    lump = lumps(570, .16)
    half = np.array([-.33, -.322, 0, .322, .33]); swell = np.array([.62, 1, 1, 1, .62])
    for s in (1, -1):
        rows = np.stack([mid+out*s*(thick/2*k)+[0, 0, h] for h, k in zip(half, swell)], 0)
        rows += .005*lump(rows.reshape(-1, 3)).reshape(rows.shape[:2])[..., None]*out[None]
        fx.add("ticking", strip(rows, np.broadcast_to(out*s, rows.shape), 1.))
    for h in (-1, 1):
        rows = np.stack([mid-out*thick*.31+[0, 0, h*.33], mid+out*thick*.31+[0, 0, h*.33]], 0)
        fx.add("ticking", strip(rows, np.broadcast_to(np.array([0, 0, float(h)]), rows.shape), .8))
    top = float(rad[-1]+thick/2)
    ring = np.linspace(0, 2*pi, 33)[:-1]
    for h in (-.16, .15):
        fx.add("wool", tube(np.stack([(top+.001)*np.cos(ring), (top-.012)*np.sin(ring), 0*ring+h], 1), .012, .002, n=6, closed=True, up=(0, 0, 1), e=.7))
    low = min(m.p[:, 1].min() for m in fx.parts["ticking"])
    fx.parts = {k: [m.move(0, -low, 0) for m in v] for k, v in fx.parts.items()}
    spot = Fixture("damp", (.42, LOW+1.64, CELLS[2]+1.148), 180)
    spot.add("damp", sheet(lambda u, v: ((u-.5)*.34, (v-.5)*.62-.14, 0*u), 1, 1, (0., 0., 1., 1.), back=False))


def toilet(i):
    """Steel bowl and basin in one, as every county bought them."""
    z = CELLS[i]-.86
    fx = Fixture(f"basin_{i+1}", (E, LOW, z), -90)
    fx.add("steel", box(.38, .92, .30, .02, 3, (4, 6, 3), .03).move(0, .46, .15).shade(dirt(540+i, .4, .3)))
    bowl = lathe([(0, .10), (.10, .10), (.16, .25, .02), (.185, .40, .01), (.185, .42, .004), (.150, .42, .004), (.130, .36, .01), (.07, .24), (0, .23)], 18, .006, 1)
    fx.add("steel", bowl.move(0, 0, .44).warp(lambda p: p*[.95, 1, 1]))
    basin = lathe([(.150, .925), (.150, .932, .003), (.118, .932, .004), (.100, .870, .02), (.03, .845), (0, .845)], 18, .004, 1)
    fx.add("steel", basin.warp(lambda p: p*[1.05, 1, .8]).move(0, 0, .155))
    fx.add("steel", tube(curve([(0, .92, .035), (0, .985, .040), (0, .995, .075), (0, .972, .095)], 5), .008, n=10, e=.6, caps=True))
    for s in (-1, 1): fx.add("steel", lathe([(.012, 0), (.012, .010), (0, .012)], 12, .001, axis="z").move(s*.07, .80, .30))


def cells():
    for i in range(3): bunk(i); toilet(i)
    # High windows: a grating in a deep hole. Boards outside.
    for i, z in enumerate(CELLS):
        fx = Fixture(f"window_{i+1}")
        z += .25
        fx.add("bars", box(.05, .025, .62, .003).move(E-.022, 1.49, z), box(.05, .025, .62, .003).move(E-.022, 1.13, z))
        for s in (-1, 1): fx.add("bars", box(.05, .385, .025, .003).move(E-.022, 1.31, z+s*.30))
        for k in range(5): fx.add("bars", cylinder((E-.028, 1.14, z-.2+.1*k), (E-.028, 1.48, z-.2+.1*k), .009, 8, .8, 2))
        fx.add("seal", quad((E-.003, 1.14, z-.29), (0, 0, .58), (0, .34, 0), (-1, 0, 0)))


def blanket():
    """Hung over the middle flat bar of cell three and tucked behind, so that it covers
    the front from knee to chest. Gray wool, wet at the hem. Two states."""
    middle = CELLS[2]
    fold = lumps(560, .30); fine = lumps(561, .09); wide = 1.98
    for name, squeeze in (("blanket", 1.), ("blanket_aside", .30)):
        fx = Fixture(name)
        deep = .19
        count = 8.5 if squeeze == 1. else 9.
        def hang(u, v):
            s = u*wide
            z = middle+1.04-s*squeeze
            down = 1-v
            # It is stretched where it hangs and falls into folds below.
            loose = (.22+.78*smooth(0, .6, down))*(.55+.45*np.sin(u*13.+2.*down))
            wander = u*count*2*pi+2.1*np.sin(u*7.+down*1.1)+.8*down
            x = deep*loose*(1-np.abs(np.sin(wander*.5))**.8)+.010*fold(np.stack([z, down, 0*z], -1))+.003*fine(np.stack([z, down*1.4, 0*z], -1))
            # Somebody has leaned on it from inside, once, and it has kept the shape: a shoulder, and an elbow below.
            leans = lambda a, b, wide_, tall: np.exp(-((s-a)/wide_)**2-((down-b)/tall)**2)
            x = x*(1-.9*leans(.62, .38, .20, .24))-.078*leans(.62, .36, .15, .17)-.055*leans(.80, .62, .07, .08)
            sag = .085*np.sin(u*pi*3.)**2*(1-squeeze*.35)
            y = 1.03-sag*np.exp(-down*3.)-down*(1.62+.03*np.sin(u*12))
            # Behind the door, which rolls between the bars and the wool.
            return B+.040+.092*smooth(.0, .05, down)+x, y, z+.012*np.sin(wander*1.02)*loose
        fx.add("wool", sheet(hang, 96, 13, back=False, rim=.5))
        # The part that goes over the bar and hangs down in front.
        def over(u, v):
            s = u*wide; z = middle+1.04-s*squeeze
            down = 1-v
            y = 1.03-.085*np.sin(u*pi*3.)**2*(1-squeeze*.35)*np.exp(-down)-down*(.27+.05*fold(np.stack([z*.7, 0*z, 0*z], -1)))
            # Thick wool does not lie flat on a bar: it rolls over it and stands off below in its own folds.
            roll = .022*np.sin(np.clip(down*3.2, 0, 1)*pi*.5)
            wave = .017*np.sin(u*count*2*pi+1.9*np.sin(u*9.))*smooth(.1, .9, down)+.006*fine(np.stack([z, down, 0*z], -1))
            return B-.016-roll-np.abs(wave)-.008*smooth(.80, 1., down), y+.006*np.sin(np.clip(down*4, 0, 1)*pi), z
        fx.add("wool", sheet(lambda u, v: over(1-u, v), 72, 7, back=False, rim=.5))


def gate():
    """Barred gate at the head of the stair. Origin at its hinge, closed it reaches to +x."""
    fx = Fixture("gate")
    a = Fixture("scratch")
    grating(a, 0., .02, .90, .02, 2.06, 600, (.10, 1.0, 1.95))
    fx.parts = {k: [m.turn("y", 90) for m in v] for k, v in a.parts.items()}
    del shop.fixtures["scratch"]
    # The lock: a case of brass-faced iron with a round keyhole, worn like a doorstep.
    fx.add("bars", rubs(box(.17, .24, .070, .005, 2, (2, 3, 0)).move(.80, 1.05, .0), 610, .1))
    for s in (1, -1):
        fx.add("brass", plate(rounded(.105, .165, .012, 3), .004, .001).turn("y", 0 if s > 0 else 180).move(.80, 1.05, s*.035).handled(.5))
        fx.add("brass", lathe([(.0165, 0), (.0165, .004), (.0145, .0055), (.0105, .0055), (.0098, .001)], 22, .0008, axis="z").turn("y", 0 if s > 0 else 180).move(.80, 1.045, s*.039).handled(.3))
        fx.add("seal", lathe([(.0100, .0006), (0, .0002)], 18, .0001, axis="z").turn("y", 0 if s > 0 else 180).move(.80, 1.045, s*.039))
        # The pin on which a hollow key turns.
        fx.add("steel", lathe([(.0030, 0), (.0030, .0040), (0, .0046)], 10, .0004, axis="z").turn("y", 0 if s > 0 else 180).move(.80, 1.045, s*.039).handled(.3))
        fix(fx, "brass", [(.755, 1.125), (.845, 1.125), (.755, .975), (.845, .975)], .039, .004, 611) if s > 0 else None
    fx.add("steel", box(.050, .045, .016, .002).move(.895, 1.05, 0))
    # Pull.
    fx.add("bars", tube(curve([(.70, 1.25, .012), (.70, 1.25, .055), (.70, 1.18, .062), (.70, 1.02, .062), (.70, .95, .055), (.70, .95, .012)], 5), .008, n=10, e=.6).handled(.5))
    for y in (.25, 1.85): fx.add("iron", knuckle(.013, .022, 5, 14).move(-.002, y, .0))
    frame = Fixture("gateframe")
    for x in (-1.905, -.945): frame.add("bars", box(.050, 2.12, .060, .003, 1, (0, 6, 0)).move(x, 1.06, -5.12).shade(dirt(620, .5, .2)))
    frame.add("bars", box(1.01, .050, .060, .003).move(-1.425, 2.125, -5.12))
    frame.add("bars", box(.012, .16, .05, .002).move(-.968, 1.05, -5.12))


def small():
    """Drain, bucket, a mop, a tray that was never fetched."""
    fx = Fixture("drain", (-1.40, LOW, -10.2))
    ring = np.linspace(0, 2*pi, 33)[:-1]
    fx.add("iron", tube(np.stack([.095*np.cos(ring), 0*ring+.004, .095*np.sin(ring)], 1), .008, .004, n=6, closed=True, e=.6, up=None))
    for k in range(-3, 4):
        w = (.09**2-(k*.024)**2)**.5
        fx.add("iron", box(2*w, .006, .009, .001).move(0, .003, k*.024))
    tray = Fixture("tray", (E-.42, LOW+.004, CELLS[0]+.55), 14)
    tray.add("steel", eased_tray())


def eased_tray():
    line = [(0, .003), (.150, .003, .01), (.170, .022, .004), (.182, .022, .001)]
    m = lathe(line, 28, .003, 2)
    return m.warp(lambda p: np.stack([p[:, 0]*1.18, p[:, 1], p[:, 2]*.82], 1))


# --- Build --------------------------------------------------------------------

def build():
    for make in (shell, office, stair, fronts, cell_door, track, release, iron_box, pipe, lamp, cells, blanket, gate, small, left_behind, nobody): make()
    # Moving parts are baked where they usually stand.
    poses = {"gate": (-1.87, 0, -5.12), "celldoor": (-.62, .245, CELLS[1]-.75)}
    for name, at in poses.items(): shop.fixtures[name].at = at
    flat = {"glow", "untrue", "deadglass", "prints_block", "damp"}
    keep = {n: {k: fx.parts.pop(k) for k in list(fx.parts) if k in flat} for n, fx in shop.fixtures.items()}
    aside = shop.fixtures.pop("blanket_aside")
    shell_ = shop.fixtures.pop("shell")
    above = shop.fixtures.pop("office")
    walls = [m for f in (shell_, above) for v in f.parts.values() for m in v]
    wing.sheltered(walls, .16)
    shop.fixtures["blanket_aside"] = aside
    shop.fixtures["shell"] = shell_
    shop.fixtures["office"] = above
    for name, parts in keep.items():
        if name in shop.fixtures: shop.fixtures[name].parts.update(parts)
    for name, fx in shop.fixtures.items():
        if name in poses: fx.at = (0, 0, 0); continue
        fx.parts = {k: [fx.world(m) for m in v] for k, v in fx.parts.items()}
        fx.at, fx.yaw = (0, 0, 0), 0.
    shop.export(OUT, "tools/town/cells/block.py")


if __name__ == "__main__":
    build()
