#!/usr/bin/env python3
"""The things of the school: everything in it that is not wall, floor or water.

	python tools/town/school/things.py [--no-shelter]     after prints.py

Needs numpy, scipy, scikit-image, trimesh and embreex. About half a minute.
Writes game/town/school/things.glb, one node `fixture__stock` for each finish of a
fixture. COLOR_0.rgb is paint times near shelter, alpha says how far a point lies
from a worn edge. Every fixture stands at its own origin, place.gd puts it up.
"""
from math import pi, sin, cos
from pathlib import Path
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT/"tools/station"), str(ROOT/"tools/town/school")]
import hall_set as shop
from hall_set import Fixture, rivet, screw
from hall_shapes import Mesh, box as whole_box, curve, join, lathe, mitred, plate, rounded, sheet, tube
import classroom, prints


def box(x, y, z, r=.0015, seg=1, *more):
    """The arris is worn on so few pixels here that the lines beside it can go."""
    return whole_box(x, y, z, r, seg, inner=9.)

shop.fixtures.clear()
OAK, PLY, STEEL, BRASS = (.43, .325, .23), (.57, .465, .335), (.50, .50, .48), (.52, .40, .20)
CREAM, GREEN, GRAY, BLACK = (.68, .63, .50), (.24, .36, .29), (.38, .39, .39), (.035, .034, .032)

def plan(title):
    """A table out of plan.gd."""
    import ast, re
    text = re.sub(r"#.*", "", (ROOT/"game/town/school/plan.gd").read_text())
    at = text.index("const "+title+" :="); at = text.index("=", at)+1
    opened, depth = text[at:].lstrip(), 0
    for i, c in enumerate(opened):
        depth += (c in "[{")-(c in "]}")
        if depth == 0: return ast.literal_eval(opened[:i+1])

def cell(name, inset=2):
    x, y, w, h = prints.CELLS[name]; s = prints.SIZE
    return ((x+inset)/s, (y+inset)/s, (w-2*inset)/s, (h-2*inset)/s)

def page(name, w, h, curl=0., nu=6, nv=4, back=True):
    """A sheet that looks towards +Z, its middle at the origin."""
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, curl*((2*u-1)**2*.6+(2*v-1)**2*.4*(2*u-.6))), nu, nv, cell(name), back=back)

def fish():
    r = np.random.default_rng(6)
    for i in range(14):
        long, bend = r.uniform(.42, .86), r.uniform(-.02, .02)
        body = page(f"fish_{i}", .27, .194, bend, 8, 2).move(.02, -long-.055, 0)
        cord = tube([(0, 0, 0), (.002, -long*.5, .001), (0, -long, 0)], .0006, n=3)
        Fixture(f"fish_{i}").add("print", body)
        shop.fixtures[f"fish_{i}"].add("cloth", cord.shade((.62, .60, .54)))

def hooks():
    """One rail with a hook and a name for each of four children, 1.2 m long."""
    for k in range(12):
        f = Fixture(f"rail_{k}")
        f.add("wood", box(1.196, .13, .019, .003).move(0, 0, .0095).shade(OAK), box(1.196, .022, .03, .004).move(0, .075, .015).shade(OAK))
        for j in range(4):
            x = -.45+.3*j
            for turn in (0, 1):
                arm = curve([(0, .012, .02), (0, .006, .056), (0, .042, .072)] if not turn else [(0, -.012, .02), (0, -.036, .042), (0, -.022, .058)], 1)
                f.add("metal", tube(arm, .0042, .0034, 4, caps=True).move(x, -.02, 0).shade(BRASS))
            f.add("metal", block(.024, .060, .0035).move(x, -.022, .0205).shade(BRASS), *[block(.007, .007, .002).turn("z", 45).move(x, -.022+s*.022, .0228).shade((.30, .24, .13)) for s in (-1, 1)])
            f.add("metal", *[block(.120, .005, .003).move(x, .042+s*.024, .0205).shade(BRASS) for s in (-1, 1)], *[block(.005, .043, .003).move(x+s*.0575, .042, .0205).shade(BRASS) for s in (-1, 1)])
            f.add("print", page(f"name_{k*4+j}", .112, .046, .0006, 2, 1, False).move(x, .042, .0205))

def cage():
    f = Fixture("cage"); w, d, h = .74, .48, .40
    f.add("metal", box(w, .008, d, .003).move(0, .004, 0).shade(GRAY), *[box(w if s else .008, .05, .008 if s else d, .003).move(0 if s else a*(w/2-.004), .025, a*(d/2-.004) if s else 0).shade(GRAY) for s in (0, 1) for a in (-1, 1)])
    f.add("print", sheet(lambda u, v: ((u-.5)*(w-.02), .012+.004*np.sin(u*17)*np.sin(v*13), (.5-v)*(d-.02)), 14, 10, cell("tray"), back=False))
    wire = lambda a, b, r=.0011: tube([a, b], r, n=4).shade((.60, .60, .57))
    parts = []
    for i in range(31):
        x = -w/2+.004+i*(w-.008)/30
        for z in (-d/2+.004, d/2-.004):
            if z > 0 and 9 < i < 21: parts += [wire((x, .05, z), (x, .10, z)), wire((x, .32, z), (x, h, z))]
            else: parts.append(wire((x, .05, z), (x, h, z)))
        parts.append(wire((x, h, -d/2+.004), (x, h, d/2-.004)))
    for i in range(1, 20):
        z = -d/2+.004+i*(d-.008)/20
        for x in (-w/2+.004, w/2-.004): parts.append(wire((x, .05, z), (x, h, z)))
    for y in (.10, .21, .32, h):
        for z in (-d/2+.004, d/2-.004):
            if z > 0 and y == .21: parts += [wire((-w/2, y, z), (-.13, y, z), .0016), wire((.13, y, z), (w/2, y, z), .0016)]
            else: parts.append(wire((-w/2, y, z), (w/2, y, z), .0016))
        for x in (-w/2+.004, w/2-.004): parts.append(wire((x, y, -d/2), (x, y, d/2), .0016))
    f.add("metal", *parts)
    # The door of the cage stands open.
    leaf = [wire((-.125+i*.025, 0, 0), (-.125+i*.025, .22, 0)) for i in range(11)]+[wire((-.125, y, 0), (.125, y, 0), .0018) for y in (0, .11, .22)]
    f.add("metal", *[m.move(.125, 0, 0).turn("y", -118).move(-.125, .10, d/2) for m in leaf])
    f.add("glass", lathe([(.0, .0), (.024, .004), (.026, .13), (.012, .15), (0, .15)], 14).move(.27, .16, d/2+.03).shade((.5, .56, .56)))
    f.add("metal", tube(curve([(.27, .165, d/2+.03), (.27, .12, d/2+.02), (.265, .10, d/2-.05)], 5), .004, n=6, caps=True).shade(STEEL))
    f.add("paint", lathe([(.045, 0), (.055, .035), (.050, .036), (.040, .008), (0, .008)], 20).move(-.2, .014, -.02).shade((.42, .20, .12)))
    f.add("metal", mitred([(0, 0), (.005, 0), (.005, .003), (0, .003)], [(-.072, -.03), (.072, -.03), (.072, .03), (-.072, .03)], r=.0005).move(-.24, .21, d/2).shade(BRASS))
    Fixture("card").add("print", page("biscuit", .14, .054, .001, 4, 2))

def cupboards():
    """A low bench of three doors, 3.7 m long, 98 cm high and 48 deep. Looks towards +X. Origin: middle of the foot."""
    f = Fixture("cupboards"); high, deep = .96, .46
    at = lambda x, y, z, a, b, c, tone=PLY: box(x, y, z, .003).move(a, b, c).shade(tone)
    f.add("coat", at(deep, .024, 3.7, 0, .012, 0, GREEN), at(.014, high, 3.7, -deep/2+.007, high/2, 0, GREEN))
    for z in (-1.838, -.6, .6, 1.838): f.add("coat", at(deep-.004, high, .024, 0, high/2, z, GREEN))
    f.add("wood", box(deep+.05, .03, 3.76, .006).move(.012, high+.015, 0).shade(PLY))
    for i, z in enumerate((-1.2, 0., 1.2)):
        d = Fixture(f"door_{i+1}")		# Hinged at its left edge, seen from the room.
        wide = 1.16
        d.add("coat", box(.019, .90, wide, .003).move(.0095, .485, -wide/2).shade(GREEN))
        d.add("paint", lathe([(.0, .03), (.014, .028), (.017, .018), (.009, .006), (.012, 0)], 16, axis="x").move(.019, .56, -wide+.06).shade(CREAM))
        for y in (.14, .80): d.add("metal", lathe([(0, -.03), (.005, -.03), (.005, .03), (0, .03)], 10).move(.021, y, .002).shade(STEEL), box(.002, .058, .03, .0006).move(.020, y, -.016).shade(STEEL))
    lamp = Fixture("night_light")		# A plastic flashlight set on its end.
    lamp.add("paint", lathe([(.0, .0), (.019, 0), (.019, .10), (.030, .125), (.030, .145)], 20).shade((.12, .22, .42)))
    lamp.add("glow", lathe([(.029, .143), (.016, .147), (0, .148)], 20))

def blanket():
    """What is left where he sat: gray wool, pushed back in folds round a hollow. 40 deep, 62 wide. Origin: middle of the foot."""
    r = np.random.default_rng(77); waves = [(r.uniform(5, 17), r.uniform(-9, 9), r.uniform(0, 6.3), r.uniform(.4, 1.)) for _ in range(9)]
    def at(u, v):
        x, z = 2*u-1, 2*v-1; edge = np.maximum(np.abs(x), np.abs(z))
        fold = sum(a*np.sin(p*x+q*z+f+1.3*np.sin(2.1*z+f)) for p, q, f, a in waves)/3.2
        ring = np.exp(-((np.hypot(x*1.05-.08, z)-.62)/.24)**2)		# Highest round the place he sat in.
        high = (.006+.075*ring+.030*ring*fold+.010*fold)*(1-np.clip((edge-.80)/.20, 0, 1)**1.6)
        out = 1+.10*np.sin(4.*np.arctan2(z, x)+.7)+.05*np.sin(9.*np.arctan2(z, x))
        return x*.20*out, np.maximum(high, .001)+.004, z*.31*out
    f = Fixture("blanket"); f.add("denim", sheet(at, 26, 36, back=False).shade((.62, .60, .56)))

def mop():
    """Forgotten in the corner by the main switch: a mop in its wringer bucket. Origin: middle of the bucket's foot."""
    f = Fixture("mop"); f.add("iron", lathe([(0, .01), (.125, .01), (.13, 0), (.165, .25), (.173, .256), (.173, .268), (.160, .268), (.122, .03), (0, .03)], 22).shade((.40, .42, .40)))
    f.add("metal", tube([(.168*cos(t), .25+.17*sin(t), .03*sin(t)) for t in np.linspace(.25, pi-.25, 11)], .003, n=5).shade(STEEL))
    top = np.array((-.10, 1.36, -.155)); foot = np.array((.03, .20, .02)); f.add("wood", tube([tuple(foot), tuple(top)], .0125, n=9, caps=True).shade((.50, .39, .25)))
    f.add("metal", tube([tuple(foot-.02*(top-foot)), tuple(foot+.07*(top-foot))], .022, n=9, caps=True).shade(STEEL))
    r = np.random.default_rng(12)		# Strings, stiff with old water, some over the rim.
    for i in range(34):
        a = 2.4*i; out = r.uniform(.06, .135); over = i % 6 == 0
        end = [(.185*cos(a), .262, .185*sin(a)), (.20*cos(a), r.uniform(.10, .17), .20*sin(a))] if over else [(out*cos(a), r.uniform(.10, .16), out*sin(a)), ((out+.01)*cos(a+.3), .06, (out+.01)*sin(a+.3))]
        f.add("cloth", tube(curve([tuple(foot), (.45*out*cos(a), .285 if over else .22, .45*out*sin(a)), *end], 3), .0062, n=4).shade(np.array((.40, .37, .31))*r.uniform(.7, 1.05)))

def furniture():
    c = Fixture("chair")			# Seat at 28 cm.
    seat = sheet(lambda u, v: ((u-.5)*.30, .280+.010*(2*u-1)**2-.012*np.exp(-((v-.95)/.12)**2)+.008*v, (v-.5)*.29), 10, 8, thick=.008).shade(PLY)
    rest = sheet(lambda u, v: ((u-.5)*.30, .405+v*.135, -.150-.022*v+.026*(2*u-1)**2), 10, 5, thick=.008).shade(PLY)
    c.add("wood", seat, rest)
    for s in (-1, 1):
        c.add("metal", tube(curve([(s*.158, .006, .15), (s*.140, .268, .115), (s*.138, .270, -.10), (s*.140, .33, -.155), (s*.128, .52, -.176)], 3), .0085, n=6).shade(STEEL),
              tube([(s*.158, .006, -.165), (s*.139, .268, -.10)], .0085, n=8).shade(STEEL))
        for z in (.15, -.165): c.add("rubber", lathe([(0, 0), (.013, 0), (.013, .022), (.009, .024)], 6).move(s*.158, 0, z).shade(BLACK))
    c.add("metal", tube([(-.139, .262, -.09), (.139, .262, -.09)], .007, n=6).shade(STEEL), tube([(-.139, .262, .10), (.139, .262, .10)], .007, n=6).shade(STEEL))
    t = Fixture("table")
    t.add("wood_cross", lathe([(0, .462), (.52, .462), (.52, .486), (0, .486)], 40, .004).shade(PLY))
    for k in range(4):
        a = pi/4+k*pi/2; t.add("metal", tube([(.44*cos(a), .004, .44*sin(a)), (.36*cos(a), .462, .36*sin(a))], .012, n=8).shade(STEEL))

    c = Fixture("counter")			# Of the office, under its window. Paneled front to the corridor side.
    c.add("wood", box(2.6, .035, .55, .006).move(0, 1.0475, 0).shade(OAK), box(2.56, 1.03, .50, .004).move(0, .515, 0).shade(OAK))
    s = Fixture("stand"); s.add("wood_cross", box(.62, .03, .95, .004).move(0, .705, 0).shade(PLY), box(.56, .022, .88, .003).move(0, .22, 0).shade(PLY)); s.add("wood", *[box(.05, .69, .05, .004).move(a*.27, .345, b*.43).shade(PLY) for a in (-1, 1) for b in (-1, 1)])
    s.add("paint", box(.34, .24, .26, .01).move(.02, .352, -.22).shade((.34, .28, .19)), box(.30, .16, .30, .01).move(-.03, .312, .20).shade((.25, .30, .34)))
    Fixture("plinth").add("paint", box(.44, .14, 3.68, .003).move(0, .07, 0).shade((.16, .17, .15)))

def block(x, y, z):
    """Six plain faces, for what stands in a row."""
    P, N, T = [], [], []
    for k in range(3):
        for s in (-1, 1):
            n = np.zeros(3); n[k] = s; q = np.array([[a if j == (k+1) % 3 else b if j == (k+2) % 3 else s for j in range(3)] for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])*np.array([x, y, z])/2
            T += [[len(P)*4, len(P)*4+1, len(P)*4+2], [len(P)*4, len(P)*4+2, len(P)*4+3]]; P.append(q); N.append(np.tile(n, (4, 1)))
    return Mesh(np.concatenate(P), np.concatenate(N), T)

def scrap(name, w, h, curl=0., nu=1, nv=1):
    """Like page(), out of classroom.py."""
    x, y, a, b = classroom.CELLS[name]; s = classroom.SIZE
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, curl*((2*u-1)**2*.6+(2*v-1)**2*.4*(2*u-.6))), nu, nv, ((x+2)/s[0], (y+2)/s[1], (a-4)/s[0], (b-4)/s[1]), back=False)

def lessons():
    """What hangs in the kindergarten, over the hooks and in the office. All of it looks towards +Z."""
    r = np.random.default_rng(33)
    f = Fixture("alphabet"); f.add("scrap", *[scrap(f"letter_{i}", .186, .219, .003, 3, 2).turn("z", r.normal(0, .7)).move((i-12.5)*.196, r.normal(0, .0015), .001) for i in range(26)])
    f = Fixture("line")				# Eight paintings on a string, with clothespins.
    at = lambda x: -.05*(1-(x/1.3)**2)
    f.add("cloth", tube([(x, at(x), .02) for x in np.linspace(-1.3, 1.3, 14)], .0013, n=3).shade((.6, .58, .5)))
    for i in range(8):
        x = (i-3.5)*.318; f.add("scrap", scrap(f"paint_{i}", .29, .213, .010*(1 if i % 2 else -.7), 6, 4).turn("z", r.normal(0, 2.2)).move(x, at(x)-.107, .021))
        f.add("wood", *[block(.010, .06, .013).move(x+s*.10, at(x)-.008, .021).shade(PLY) for s in (-1, 1)])
    f = Fixture("cork"); f.add("scrap", scrap("cork", 1.7, .80).move(0, 0, .010), scrap("map", .26, .254, .004, 4, 4).move(.67, .20, .014), scrap("helpers", .27, .253, .004, 4, 4).move(.68, -.17, .013))
    f.add("wood", mitred([(0, 0), (.022, 0), (.022, .016), (0, .020)], [(-.87, -.42), (.87, -.42), (.87, .42), (-.87, .42)], r=.002).shade(OAK))
    for i in range(8): f.add("scrap", scrap(f"paint_{i+8}", .29, .213, .007*(1 if i % 3 else -1), 5, 3).turn("z", r.normal(0, 2.6)).move(-.68+.322*(i % 4)+r.normal(0, .008), .20-.36*(i//4)+r.normal(0, .010), .016))
    f = Fixture("board"); f.add("scrap", scrap("board", 2.36, .688).move(0, 0, .012))
    f.add("wood", mitred([(0, 0), (.045, 0), (.045, .012), (0, .022)], [(-1.21, -.375), (1.21, -.375), (1.21, .375), (-1.21, .375)], r=.002).shade(OAK), box(2.42, .014, .075, .003).move(0, -.385, .04).shade(OAK))
    for i, x in enumerate((-.62, -.55, .31)): f.add("porcelain", lathe([(0, 0), (.0048, 0), (.0048, .05-.012*i), (0, .05-.012*i)], 7, axis="x").move(x, -.373, .045+.006*i).shade((.8, .8, .76)))
    f.add("cloth", box(.13, .035, .05, .008).move(.62, -.36, .045).shade((.24, .23, .22)))
    f = Fixture("clock"); f.add("scrap", scrap("clock", .33, .33).move(0, 0, .036)); f.add("iron", lathe([(.168, 0), (.176, .02), (.170, .044), (.158, .046), (.158, .036)], 20, axis="z").shade(BLACK))
    f = Fixture("files")			# Four drawers, of steel.
    f.add("paint", box(.46, 1.34, .62, .005).move(0, .67, .31).shade(GRAY), *[box(.42, .30, .014, .004).move(0, .19+.325*i, .627).shade((.41, .42, .41)) for i in range(4)])
    f.add("metal", *[tube([(-.05, .20+.325*i, .636), (-.05, .20+.325*i, .66), (.05, .20+.325*i, .66), (.05, .20+.325*i, .636)], .005, n=5).shade(STEEL) for i in range(4)])
    f.add("paint", box(.33, .10, .24, .006).move(-.02, 1.39, .33).shade((.30, .25, .17)))
    f = Fixture("boxes")			# Where the teachers find their mail.
    f.add("wood", *[block(.014, .80, .27).move(-.6+.24*i, 0, .135).shade(OAK) for i in range(6)], *[block(1.214, .014, .27).move(0, -.4+.16*i, .135).shade(OAK) for i in range(6)], box(1.21, .80, .006, .001).move(0, 0, .004).shade(PLY))
    for i in range(11): f.add("cloth", block(.20, r.uniform(.006, .05), .22).move(-.48+.24*(i*7 % 5), -.372+.16*(i*3 % 5), .13+r.uniform(-.01, .02)).shade((.66, .64, .56)))
    f = Fixture("mic")				# The one that speaks to all rooms.
    f.add("iron", box(.15, .045, .13, .010).move(0, .0225, 0).shade((.20, .21, .20)), tube(curve([(0, .04, -.03), (0, .16, -.035), (0, .245, .0), (0, .262, .045)], 5), .0055, n=7).shade(STEEL))
    f.add("metal", lathe([(0, -.03), (.017, -.03), (.021, -.01), (.023, .03), (.019, .04), (0, .042)], 16, axis="z").move(0, .262, .06).shade(STEEL)); f.add("plastic", box(.045, .012, .022, .003).move(.03, .05, .035).shade((.55, .10, .07)))
    f = Fixture("shelf")			# Low, with picture books and a tray of crayons.
    f.add("wood", *[box(.018, .70, .28, .003).move(s*.6, .35, .14).shade(PLY) for s in (-1, 0, 1)], *[box(1.2, .018, .28, .003).move(0, y, .14).shade(PLY) for y in (.02, .36, .70)], box(1.2, .70, .006, .001).move(0, .35, .004).shade(PLY))
    for row in (0, 1):
        x = -.575
        while x < .55:
            t, h = r.uniform(.006, .022), r.uniform(.19, .29)
            if abs(x) > .03 and r.random() < .9: f.add("paint", block(t, h, .20).turn("z", r.normal(0, 1.4)).move(x+t/2, .03+.34*row+h/2, .14+r.uniform(-.02, .02)).shade(np.array(classroom.FISH[r.integers(7)])*r.uniform(.6, 1.)))
            x += t+.0015
    f.add("paint", box(.24, .05, .16, .004).move(-.3, .734, .14).shade((.26, .34, .42)))
    # A paper chain from corner to corner.
    f = Fixture("chain"); n = 74
    for i in range(n):
        u = (i+.5)/n; x = (u-.5)*7.3; y = -.42*(1-(2*u-1)**2); a = np.linspace(0, 2*pi, 7)
        ring = tube(np.column_stack([.062*np.cos(a), .044*np.sin(a), 0*a]), .0004, .013, 4, up=(0, 0, 1)) if i % 2 else tube(np.column_stack([.062*np.cos(a), 0*a, .044*np.sin(a)]), .0004, .013, 4, up=(0, 1, 0))
        f.add("cloth", ring.turn("z", np.degrees(np.arctan(.42*8*(u-.5)/7.3*1.0))).move(x, y, 0).shade(np.array(classroom.FISH[(i*3) % 7])*.95))
    for i in range(4):				# Letter blocks. They float.
        Fixture(f"block_{i}").add("wood", box(.045, .045, .045, .004).shade(np.array(classroom.FISH[i])*1.1))

STONE = (.52, .49, .42)
def outside():
    """The front of 1951: stone, steel sash, oak doors with a chain on them. Looks towards +Z."""
    f = Fixture("front")				# Foot at 0, 2.0 wide, 2.3 high, with the name over it.
    f.add("stone", *[box(.30, 2.62, .20, .012).move(s*1.16, 1.31, .06).shade(STONE) for s in (-1, 1)], box(3.5, .50, .24, .012).move(0, 2.86, .07).shade(STONE), box(2.1, .36, .10, .004).move(0, 2.46, .03).shade(STONE), box(3.7, .09, .34, .01).move(0, 3.15, .10).shade(STONE), box(2.6, .10, .5, .01).move(0, .02, .2).shade(STONE))
    f.add("name", sheet(lambda u, v: ((u-.5)*3.3, (v-.5)*.31, 0), 8, 1, (0, 0, 1, 1), back=False).move(0, 2.86, .1925))
    f.add("wood", box(2.04, .10, .10, .004).move(0, 2.24, .03).shade(OAK))
    for s in (-1, 1):
        x = s*.505
        f.add("wood", *[box(.12, 2.12, .05, .004).move(x+a*.435, 1.12, .04).shade(OAK) for a in (-1, 1)], *[box(.75, h, .05, .004).move(x, y, .04).shade(OAK) for y, h in ((.20, .28), (.98, .16), (2.12, .12))], block(.75, .60, .02).move(x, .62, .03).shade(OAK), box(.02, 1.0, .03, .002).move(x, 1.56, .04).shade(OAK), box(.75, .02, .03, .002).move(x, 1.56, .04).shade(OAK))
        f.add("pane", block(.75, 1.0, .006).move(x, 1.56, .03).shade((.03, .035, .04)))
        f.add("metal", tube(curve([(s*.10, 1.02, .065), (s*.10, 1.04, .125), (s*.10, 1.28, .125), (s*.10, 1.30, .065)], 3), .011, n=8).shade(BRASS), box(.05, .40, .006, .001).move(s*.10, 1.16, .068).shade(BRASS))
    link = lambda: tube([(.016*cos(a), .027*sin(a)+(.012 if sin(a) > 0 else -.012), 0) for a in np.linspace(0, 2*pi, 11)], .0046, n=5)
    way = np.array(curve([(-.10, 1.20, .150), (-.02, 1.09, .165), (.06, 1.10, .165), (.10, 1.21, .150), (.03, 1.24, .160), (-.05, 1.17, .172), (.0, 1.03, .175), (.02, .93, .170)], 5)); run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))]
    for i, d in enumerate(np.arange(0, run[-1], .044)):
        p = [np.interp(d, run, way[:, k]) for k in range(3)]; q = [np.interp(min(d+.02, run[-1]), run, way[:, k])-np.interp(max(0, d-.02), run, way[:, k]) for k in range(3)]
        f.add("metal", link().turn("y", 80*(i % 2)).turn("z", np.degrees(np.arctan2(q[1], q[0]))-90).move(*p).shade(STEEL))
    f.add("metal", box(.055, .05, .024, .005).move(.02, .885, .172).shade(BRASS), tube(curve([(-.0, .905, .172), (.0, .945, .172), (.04, .945, .172), (.04, .905, .172)], 3), .0045, n=6).shade(STEEL))
    def sash(f, w, h, cols, z=.0):
        f.add("paint", mitred([(0, 0), (.045, 0), (.045, .05), (0, .05)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.003).move(0, 0, z).shade((.27, .33, .28)))
        f.add("paint", *[block(.028, h, .04).move(-w/2+w*i/cols, 0, z+.02).shade((.27, .33, .28)) for i in range(1, cols)], *[block(w, .028, .04).move(0, y*h, z+.02).shade((.27, .33, .28)) for y in (-.17, .17)])
    for k in range(2):					# Dark rooms behind, shades let down unevenly.
        f = Fixture(f"window_{k}"); sash(f, 2.9, 1.42, 4)
        f.add("stone", box(3.2, .11, .22, .008).move(0, -.765, .08).shade(STONE), box(3.2, .20, .06, .004).move(0, .81, .01).shade(STONE))
        f.add("pane", block(2.88, 1.40, .004).move(0, 0, .012).shade((.02, .026, .032)))
        for i in range(4):
            d = [(.42, .40, .75, .38), (.40, .95, .42, .30)][k][i]; f.add("cloth", block(.66, d, .002).move(-1.0875+.725*i, .69-d/2, .0145).shade((.25+.03*i, .22+.025*i, .15+.015*i)))
    sash(Fixture("sash"), 2.8, 1.3, 4, -.02)		# In the hole of the kindergarten. The river has the glass.
    f = Fixture("coping"); f.add("stone", box(24.5, .10, .36, .01).move(0, .05, 0).shade(STONE)); f = Fixture("coping_side"); f.add("stone", box(8.7, .09, .34, .01).move(0, .045, 0).shade(STONE))
    f = Fixture("spout"); f.add("metal", tube([(0, 0, .06), (0, 3.0, .06)], .045, n=8).shade((.30, .31, .30)), box(.16, .16, .13, .01).move(0, 2.95, .065).shade((.30, .31, .30)), *[box(.13, .03, .012, .002).move(0, y, .01).shade((.25, .26, .25)) for y in (.6, 1.9)])
    f = Fixture("bin")					# Ash can with its lid.
    f.add("metal", lathe([(0, .02), (.20, .02), (.205, .0), (.235, .62), (.243, .63), (.243, .66), (.232, .66)], 22).shade((.36, .37, .36)), lathe([(.25, .655), (.25, .69), (.18, .735), (0, .75)], 22).shade((.36, .37, .36)), *[lathe([(.212+.03*y, y*.62-.012), (.222+.03*y, y*.62), (.212+.03*y, y*.62+.012)], 22).shade((.33, .34, .33)) for y in (.3, .65)])
    f = Fixture("crate"); f.add("wood", *[box(.42, .05, .012, .002).move(0, y, s*.15).shade(PLY) for y in (.05, .13, .21) for s in (-1, 1)], *[box(.012, .05, .30, .002).move(s*.204, y, 0).shade(PLY) for y in (.05, .13, .21) for s in (-1, 1)], block(.41, .01, .29).move(0, .02, 0).shade(PLY))
    f.add("glass", *[lathe([(0, 0), (.036, 0), (.038, .12), (.018, .18), (.021, .215)], 6).move(-.13+.087*(i % 4), .026, -.09+.09*(i//4)).shade((.45, .50, .48)) for i in (0, 1, 3, 5, 6, 8, 10)])
    f = Fixture("flag"); f.add("metal", lathe([(0, 0), (.11, 0), (.10, .05), (.055, .10), (.045, 3.), (.032, 7.2), (0, 7.2)], 12).shade((.55, .56, .54)), lathe([(0, 7.18), (.05, 7.21), (.07, 7.27), (.05, 7.33), (0, 7.35)], 12).shade(BRASS), box(.09, .02, .02, .003).move(0, 1.1, .055).shade(STEEL))
    f.add("cloth", *[tube([(s*.012, 1.08, .068), (s*.03, 4., .085), (s*.012, 7.16, .05)], .004, n=4).shade((.55, .53, .46)) for s in (-1, 1)])
    f = Fixture("bag")					# Canvas, a child's. It keeps the door open.
    f.add("cloth", box(.32, .23, .11, .03, 3).move(0, .115, 0).shade((.20, .23, .15)), box(.325, .13, .012, .005, 2).move(0, .165, .058).shade((.23, .26, .17)), tube(curve([(-.15, .20, 0), (-.20, .06, .12), (0, .012, .20), (.17, .05, .13), (.15, .20, 0)], 5), .003, .016, 5, up=(0, 1, 0)).shade((.25, .20, .12)))
    f.add("metal", *[box(.026, .034, .004, .001).move(s*.09, .115, .068).shade(BRASS) for s in (-1, 1)]); f.add("scrap", scrap("letter_14", .05, .058).move(0, .17, .0665))
    f = Fixture("leaf")					# Of the kitchen: .9 by 2.05, its middle at the origin. Along X.
    f.add("paint", *[box(.13, 2.05, .045, .004).move(s*.385, 0, 0).shade((.20, .29, .24)) for s in (-1, 1)], *[box(.64, h, .045, .004).move(0, y, 0).shade((.20, .29, .24)) for y, h in ((-.92, .21), (-.02, .16), (.96, .13))], block(.64, .72, .02).move(0, -.45, 0).shade((.18, .26, .22)))
    f.add("pane", block(.64, .84, .006).move(0, .48, 0).shade((.05, .06, .06))); f.add("metal", *[lathe([(0, 0), (.012, .0), (.010, .03), (.027, .042), (.024, .062), (0, .066)], 12, axis="z").turn("y", 90-90*s).move(-.385, -.02, s*.022).shade(BRASS) for s in (-1, 1)], *[box(.60, .20, .002, .0005).move(0, -.92, s*.0235).shade((.42, .40, .34)) for s in (-1, 1)])

def wall_gear():
    f = Fixture("speaker")			# Oak box with a cloth front, it leans down. Looks towards +Z.
    side = [(0, -.13), (.085, -.13), (.125, .13), (0, .13)]
    for s in (-1, 1): f.add("wood", plate([(a, b) for a, b in side], .012).turn("y", -90).move(s*.15+(.006), 0, 0).shade(OAK))
    f.add("wood", box(.30, .012, .125, .002).move(0, .124, .0625).shade(OAK), box(.30, .012, .085, .002).move(0, -.124, .0425).shade(OAK))
    cloth = sheet(lambda u, v: ((u-.5)*.288, (v-.5)*.24, .079+.040*v+.0012*np.sin(u*150)*np.sin(v*120)), 10, 8, back=False).shade((.30, .25, .17))
    f.add("cloth", cloth); f.add("metal", box(.05, .012, .002, .0005).move(0, -.10, .088).shade(BRASS))
    e = Fixture("exit")				# On battery. Looks towards +X.
    e.add("paint", box(.075, .20, .36, .006).shade(GRAY)); e.add("exit", page("exit", .32, .123, 0, 1, 1, False).turn("y", 90).move(.0385, 0, 0))
    s = Fixture("switch")			# Gray iron box with a knife handle on its right. Looks towards +Z.
    s.add("iron", box(.28, .42, .11, .006).move(0, 0, .055).shade(GRAY), box(.262, .39, .008, .003).move(0, 0, .114).shade(GRAY), box(.02, .05, .03, .003).move(-.12, .0, .122).shade(GRAY))
    s.add("print", page("switch", .13, .105, 0, 1, 1, False).move(0, .07, .1185)); s.add("metal", *[m.move(a*.115, b*.18, .118).shade(STEEL) for a in (-1, 1) for b in (-1, 1) for m in screw(.005, a*31+b*70)])
    l = Fixture("lever"); l.add("iron", lathe([(0, -.012), (.024, -.012), (.024, .012), (0, .012)], 18, axis="x").shade(GRAY), box(.012, .15, .022, .004).move(.012, .075, 0).shade(GRAY))
    l.add("rubber", lathe([(0, .13), (.013, .13), (.016, .17), (.014, .215), (0, .222)], 14).move(.012, 0, 0).shade((.05, .05, .05)))

def pipe():
    """Out of the water, along the corridor, through the wall and down into the gray box. In metres of the place."""
    f = Fixture("pipe"); r = .024; z = -1.262
    corners = [(1., -.56, z), (1., 1.75, z), (14.72, 1.75, z), (14.72, 1.75, -2.855), (15.3, 1.75, -2.855), (15.3, 1.50, -2.855)]
    path = [corners[0]]
    for a, b, c in zip(corners, corners[1:], corners[2:]):
        a, b, c = map(np.array, (a, b, c)); u, v = (a-b)/np.linalg.norm(a-b), (c-b)/np.linalg.norm(c-b)
        path += [tuple(b+u*.11*(1-t)**2+v*.11*t*t) for t in np.linspace(0, 1, 7)]
    f.add("iron", tube(path+[corners[-1]], r, n=14).shade(GRAY))
    for x in (2.4, 4.8, 7.2, 9.6, 12.): 
        f.add("iron", tube([(x-.03, 1.75, z), (x+.03, 1.75, z)], r+.007, n=14, caps=True).shade(GRAY))	# Couplings.
        f.add("metal", tube([(x+.6, 1.75+(r+.002)*sin(t), z+(r+.002)*cos(t)) for t in np.linspace(-pi/2, pi/2, 9)], .002, .011, 4).shade(STEEL), *[m.move(x+.6, 1.75+s*.036, -1.298).shade(STEEL) for s in (-1, 1) for m in screw(.005, 40*s)], *[box(.022, .026, .003, .001).move(x+.6, 1.75+s*.034, -1.2985).shade(STEEL) for s in (-1, 1)])
    for y in (.35, 1.2): f.add("metal", tube([(1.+(r+.002)*cos(t), y, z+(r+.002)*sin(t)) for t in np.linspace(0, pi, 9)], .002, .011, 4, up=(0, 1, 0)).shade(STEEL))

def corridor():
    """What the corridor is made of besides plaster. Walls look towards +Z, the floor is y 0."""
    d = Fixture("classroom")			# Oak door of 1951 with a wired pane, in a steel frame. .92 by 2.06.
    w, h = .92, 2.06
    d.add("paint", *[box(*q, .003).move(*m).shade((.30, .33, .30)) for q, m in (((.06, h+.06, .05), (-w/2-.03, h/2+.03, .015)), ((.06, h+.06, .05), (w/2+.03, h/2+.03, .015)), ((w, .06, .05), (0, h+.03, .015)))])
    y0, y1, x0, x1 = 1.14, 1.86, -.27, .27
    for q, m in (((w-.008, y0-.01, .036), (0, y0/2+.005, -.004)), ((w-.008, h-y1-.006, .036), (0, (h+y1)/2-.001, -.004)), ((w/2+x0-.004, y1-y0, .036), ((x0-w/2)/2, (y0+y1)/2, -.004)), ((w/2-x1-.004, y1-y0, .036), ((x1+w/2)/2, (y0+y1)/2, -.004))): d.add("wood", box(*q, .002).move(*m).shade(OAK))
    d.add("wood", mitred([(0, 0), (.018, 0), (.014, .010), (0, .012)], [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]).move(0, 0, .014).shade(OAK))
    d.add("pane", box(x1-x0, y1-y0, .006, .0005).move(0, (y0+y1)/2, 0).shade((.05, .06, .06)))
    d.add("metal", *[sheet(lambda u, v: ((u-.5)*.001, v*(y1-y0), 0), 1, 1, back=False).move(x, y0, .0038).shade(STEEL) for x in np.arange(x0+.02, x1, .036)], *[sheet(lambda u, v: (u*(x1-x0), (v-.5)*.001, 0), 1, 1, back=False).move(x0, y, .0038).shade(STEEL) for y in np.arange(y0+.02, y1, .036)])
    d.add("metal", box(w-.06, .24, .0015, .0005).move(0, .15, .0145).shade(BRASS), box(.055, .20, .003, .001).move(.385, 1.02, .0155).shade(BRASS), lathe([(0, .062), (.022, .058), (.028, .044), (.024, .028), (.010, .022), (.010, 0), (.019, 0), (.019, -.004), (0, -.004)], 12, axis="z").move(.385, 1.05, .018).shade(BRASS))
    for y in (.22, 1.03, 1.86): d.add("metal", lathe([(0, -.05), (.007, -.05), (.007, .05), (0, .05)], 6).move(-w/2, y, .018).shade(BRASS))
    d.add("wood", box(.18, .035, .012, .002).move(0, 1.98, .018).shade((.12, .13, .12)))
    b = Fixture("fountain")				# Porcelain, at the height of a child.
    bowl = lathe([(.03, -.17), (.09, -.15), (.155, -.06), (.175, .0), (.176, .014), (.166, .018), (.150, .002), (.120, -.055), (.04, -.085), (0, -.087)], 26, .004)
    b.add("porcelain", bowl.warp(lambda p: p*[1.12, 1, .94]).move(0, .70, .20).shade((.76, .75, .70)), box(.36, .30, .035, .012).move(0, .74, .0175).shade((.76, .75, .70)), box(.16, .18, .12, .02).move(0, .60, .07).shade((.76, .75, .70)))
    b.add("metal", tube(curve([(-.11, .705, .10), (-.11, .745, .10), (-.09, .765, .12), (-.06, .765, .145)], 5), .008, n=10, caps=True).shade(STEEL), lathe([(0, .02), (.020, .018), (.022, .004), (.010, 0), (0, 0)], 16, axis="z").move(.13, .70, .37).shade(STEEL), tube(curve([(0, .53, .16), (0, .40, .16), (0, .34, .10), (0, .34, 0)], 6), .017, n=12).shade(STEEL), lathe([(0, 0), (.020, 0), (.020, .003), (0, .003)], 16).move(0, .612, .20).shade(STEEL))
    g = Fixture("globe")				# Schoolhouse lamp, dark. Hangs from the ceiling at y 0.
    g.add("metal", lathe([(0, 0), (.062, 0), (.060, -.022), (.02, -.034), (.008, -.036), (.008, -.21), (.052, -.225), (.056, -.262), (0, -.262)], 10).shade(BRASS))
    g.add("opal", lathe([(.050, -.255), (.058, -.268), (.108, -.300), (.150, -.355), (.148, -.400), (.105, -.450), (.040, -.476), (0, -.480)], 14).shade((.70, .68, .60)))
    k = Fixture("alarm")	# Ten-inch bell, gray like the switch.
    k.add("iron", lathe([(0, .062), (.03, .062), (.085, .050), (.118, .022), (.127, .004), (.127, 0), (0, 0)], 24, .002, axis="z").move(0, 0, .022).shade(GRAY), box(.10, .13, .024, .004).move(0, 0, .012).shade(GRAY))
    k.add("metal", *[m.move(0, 0, .0855).shade(STEEL) for m in screw(.008, 35)])
    for i, (a, tone) in enumerate((((.28, .20, .11), (.13, .20, .33)), ((.24, .17, .10), (.30, .27, .20)))):
        l = Fixture(f"lunch_{i}")		# Tin lunch boxes, afloat.
        l.add("paint", box(*a, .014, 3).shade(tone)); l.add("metal", box(a[0]+.003, .006, a[2]+.003, .002).move(0, .035, 0).shade(STEEL), tube(curve([(-.05, a[1]/2, 0), (-.045, a[1]/2+.03, 0), (.045, a[1]/2+.03, 0), (.05, a[1]/2, 0)], 5), .006, .004, 8).shade(STEEL))
    Fixture("ball").add("rubber", lathe([(0, -.105), *[(.105*cos(a), .105*sin(a)) for a in np.linspace(-1.45, 1.45, 17)], (0, .105)], 36, 0.).shade((.30, .27, .13)))
    r = np.random.default_rng(12)
    for i in range(6):					# Sheets of paper, soaked, lying on the water.
        ph = r.uniform(0, 6, 3); Fixture(f"sheet_{i}").add("print", sheet(lambda u, v: ((u-.5)*.216+.004*np.sin(v*5+ph[0]), .0012+.0022*np.sin(u*6+ph[1])*np.sin(v*5+ph[2]), (.5-v)*.279), 8, 10, cell(("notice", "menu", "bell")[i % 3]), back=False))

def phone():
    f = Fixture("phone")			# Beige desk set of the eighties with its hooks empty. Front towards +Z.
    f.add("plastic", sheet(lambda u, v: ((u-.5)*.20, .035+.075*v-.018*(2*u-1)**6-.012*(2*v-1)**8, (.5-v)*.21), 18, 14, thick=.004).shade(CREAM))
    f.add("plastic", box(.196, .036, .206, .008).move(0, .020, 0).shade(CREAM))
    for i in range(12): f.add("plastic", box(.015, .008, .012, .002).turn("x", 20).move(-.024+.024*(i % 3), .083-.008*(i//3), .012+.021*(i//3)).shade((.75, .73, .66)))
    for x in (-.075, .075): f.add("plastic", box(.045, .022, .05, .008).move(x, .112, -.070).shade(CREAM))
    r = Fixture("receiver")			# Hangs by its cord from the edge of the counter. Origin where the cord goes over.
    r.add("plastic", tube(curve([(0, -.40, .004), (0, -.45, .022), (0, -.53, .026), (0, -.60, .004)], 6), .017, .012, 12, caps=True).shade(CREAM))
    for y, turn in ((-.395, 24), (-.605, -24)): r.add("plastic", lathe([(0, -.020), (.027, -.020), (.030, -.004), (.024, .012), (0, .014)], 22, axis="z").turn("x", turn).move(0, y, -.002).shade(CREAM))
    k = np.linspace(0, 1, 240); a = k*2*pi*34
    r.add("rubber", tube(np.column_stack([.006*np.cos(a), .0-.39*k**1.0+.0, .012+.006*np.sin(a)]), .0017, n=3).shade(CREAM))
    d = Fixture("drawing"); d.add("print", sheet(lambda u, v: ((u-.5)*.30, .0015+.010*np.maximum(0, u-.75)**2*16*.12, (.5-v)*.22), 10, 4, cell("drawing"), back=False))
    b = Fixture("drawing_back"); b.add("print", sheet(lambda u, v: ((u-.5)*.30, .0015+.010*np.maximum(0, .25-u)**2*16*.12, (.5-v)*.22), 10, 4, cell("back"), back=False))
    for name in ("notice", "bell", "menu"): Fixture(name).add("print", page(name, .216, .288, .004, 6, 6, False))
    Fixture("sun").add("print", page("sun", .60, .60, 0, 1, 1, False)); Fixture("plate_k").add("print", page("room", .15, .12, 0, 1, 1, False))

def owen():
    """Seven years old, asleep on his own knees. Hood, back, sleeves, boots. Sits
    on the origin and looks towards +X. Nothing of him that has a face or fingers."""
    from scipy.ndimage import gaussian_filter
    from skimage.measure import marching_cubes
    step = .0045; low = np.array([-.24, -.01, -.25]); n = np.array([130, 138, 112])
    g = np.stack(np.meshgrid(*[low[k]+np.arange(n[k])*step for k in range(3)], indexing="ij"), -1)
    def limb(a, b, ra, rb):
        a, b = np.array(a, float), np.array(b, float); ab = b-a
        t = np.clip(((g-a)@ab)/(ab@ab), 0, 1); return np.linalg.norm(g-a-t[..., None]*ab, axis=-1)-(ra+(rb-ra)*t)
    def ball(c, r): return (np.linalg.norm((g-np.array(c))/np.array(r), axis=-1)-1)*min(r)
    def melt(ds, k=.03):
        out = ds[0]
        for d in ds[1:]:
            h = np.clip(.5+.5*(d-out)/k, 0, 1); out = d*(1-h)+out*h-k*h*(1-h)
        return out
    rng = np.random.default_rng(7); fold = gaussian_filter(rng.standard_normal(tuple(n)), (5.5, 10, 5.5)); fold /= fold.std()
    fine = gaussian_filter(rng.standard_normal(tuple(n)), (1.5, 5, 1.5)); fine /= fine.std()
    coat = [ball((-.085, .125, 0), (.125, .125, .135)), limb((-.085, .17, 0), (.0, .375, 0), .118, .105), limb((-.0, .375, -.085), (.0, .375, .085), .066, .066)]
    for s in (-1, 1): coat += [limb((-.005, .37, s*.125), (.095, .215, s*.165), .054, .047), limb((.095, .215, s*.165), (.225, .175, s*.045), .047, .037)]
    coat = melt(coat, .035); hood = melt([ball((.088, .432, 0), (.118, .106, .100)), ball((.02, .425, 0), (.10, .10, .105))], .05)
    coat = melt([coat, hood], .022)-.0024*fold-.0006*fine
    legs = melt([limb((-.03, .10, s*.075), (.165, .345, s*.068), .070, .055) for s in (-1, 1)]+[limb((.165, .345, s*.068), (.195, .13, s*.075), .055, .046) for s in (-1, 1)], .02)-.0016*fold
    boots = np.minimum.reduce([melt([limb((.196, .15, s*.075), (.200, .045, s*.075), .050, .044), limb((.200, .034, s*.075), (.268, .030, s*.082), .040, .036)], .02) for s in (-1, 1)])
    boots = np.maximum(boots, -(g[..., 1]-.002)); legs = np.maximum(legs, -(coat+.004))
    f = Fixture("owen")
    for d, stock, tone in ((coat, "fleece", (.150, .030, .028)), (legs, "denim", (.045, .055, .085)), (boots, "rubber", (.03, .035, .025))):
        p, t, normal, _ = marching_cubes(np.pad(d, 1, constant_values=1.), 0., spacing=(step,)*3); p = p+low-step
        f.add(stock, Mesh(p, normal/np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9), t).shade(tone))

def slim():
    """Marching cubes leaves far too many triangles: collapse them."""
    import fast_simplification as fs
    for parts in shop.fixtures["owen"].parts.values():
        for i, m in enumerate(parts):
            p, t = fs.simplify(m.p.astype("f4"), m.t.astype("i4"), target_count=5000 if len(m.t) > 90000 else 2600 if len(m.t) > 40000 else 1100)
            face = np.cross(p[t[:, 1]]-p[t[:, 0]], p[t[:, 2]]-p[t[:, 0]]); n = np.zeros(p.shape)
            for k in range(3): np.add.at(n, t[:, k], face)
            if np.sum((n*(p-p.mean(0))).sum(1) > 0) < len(p)/2: n = -n
            parts[i] = Mesh(p, n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12), t, 1., None, m.tone[0])

def shelter(rays=72, reach=.35):
    """What a point sees of its own fixture within an arm's length."""
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    r = np.random.default_rng(3); z = r.random(rays)**.5; a = r.random(rays)*2*pi
    way = np.column_stack([np.sqrt(1-z*z)*np.cos(a), np.sqrt(1-z*z)*np.sin(a), z])
    for name, f in shop.fixtures.items():
        if name.startswith(("fish", "card", "sun", "plate", "notice", "bell", "menu", "drawing", "sheet")): continue
        meshes = [m for parts in f.parts.values() for m in parts]; whole = join(meshes)
        hit = RayMeshIntersector(trimesh.Trimesh(whole.p, whole.t, process=False))
        n = whole.n; s = np.where(np.abs(n[:, :1]) > .9, [[0, 1., 0]], [[1., 0, 0]]); u = np.cross(n, s); u /= np.maximum(np.linalg.norm(u, axis=1, keepdims=True), 1e-9); v = np.cross(n, u)
        seen = np.zeros(len(n))
        for w in way:
            d = u*w[0]+v*w[1]+n*w[2]; o = whole.p+n*.0012+d*.0006
            at, ray, _ = hit.intersects_location(o, d, multiple_hits=False); far = np.full(len(n), reach); far[ray] = np.minimum(reach, np.linalg.norm(at-o[ray], axis=1)); seen += far/reach
        seen = np.clip(.10+.95*seen/rays, 0, 1); start = 0
        for m in meshes: m.tone = m.tone*seen[start:start+len(m.p)][:, None]; start += len(m.p)

def make_all():
    for make in (fish, hooks, cage, cupboards, blanket, mop, furniture, lessons, outside, wall_gear, pipe, corridor, phone): make()

def main():
    make_all()
    owen(); slim()
    still = {row[0] for row in plan("STILL")}
    for name in still: shop.fixtures.pop(name)	# bake.py has those.
    if "--no-shelter" not in sys.argv: shelter()
    shop.export(ROOT/"game/town/school/things.glb", "tools/town/school/things.py")

if __name__ == "__main__": main()
