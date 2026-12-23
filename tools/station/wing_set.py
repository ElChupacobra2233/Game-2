"""Shell of the line room: walls, doorway, door, beams, conduits, cable ladder,
lamps and mats, in metres. The equipment in it comes from wing_gear.py.

With numpy and mitsuba installed:
python3 tools/station/wing_set.py

Every fixture is modelled where it stands, or in a frame of its own with +Z
towards the viewer, and ends up in station metres as one node per stock in
game/world/wing_set.glb, named fixture__stock. Stocks are finishes of
world/line_room.gd. COLOR_0 holds the shelter of a point in rgb and its exposure
in alpha, as in hall_set.py, where most of the tools come from.
"""
from math import pi, sin, cos, atan2, degrees, hypot
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import hall_set as shop
import wing_plan as plan
from hall_set import ROOT, Fixture, eased, fix, gleam, knuckle, rivet, rubs, screw, shy
from hall_shapes import (Mesh, box, bump, curve, dirt, join, lathe, lumps, mitred, plate, rounded, run, sheet, smooth, strip, tube)
from wing_prints import CELLS, SIZE

OUT = ROOT/"game/world/wing_set.glb"
W, E, N, S, H = plan.WEST, plan.EAST, plan.NORTH, plan.SOUTH, plan.HEIGHT
JAMB, LINTEL = .4515, 2.152			# Half width and height of the opening inside its frame.
MIDDLE = (plan.NEAR+plan.FAR)/2
BEAMS = (4.72, 5.98, 7.24)


def face(name, u=(0., 1.), v=(0., 1.)):
    """Cell of the sheet of prints as (left, top, width, height) in shares of it."""
    x, y, w, h = CELLS[name]
    x, y, w, h = x+w*u[0], y+h*v[0], w*(u[1]-u[0]), h*(v[1]-v[0])
    return ((x+1)/SIZE[0], (y+1)/SIZE[1], (w-2)/SIZE[0], (h-2)/SIZE[1])


def card(name, w, h, bend=0., back=False, fine=1, **kw):
    """A flat print facing +Z, or one that has bowed a little."""
    return sheet(lambda u, v: ((u-.5)*w, (v-.5)*h, bend*(2*u-1)**2), fine if bend else 1, 1, face(name, **kw), back=back, rim=1.)


def along(mesh, axis):
    """Turn a piece that was made along X or Y."""
    return {"x": mesh, "z": mesh.turn("y", 90), "y": mesh.turn("z", 90)}[axis]


def quad(corner, a, b, normal, cuts=(1, 1)):
    """A flat face from one corner along a and b."""
    u, v = np.meshgrid(np.linspace(0, 1, cuts[0]+1), np.linspace(0, 1, cuts[1]+1), indexing="ij")
    rows = np.asarray(corner, float)+u[..., None]*np.asarray(a, float)+v[..., None]*np.asarray(b, float)
    return strip(rows, np.broadcast_to(np.asarray(normal, float), rows.shape), 1.)


# --- Walls, floor and slab ----------------------------------------------

def shell():
    fx = Fixture("shell")
    outer = JAMB+.047
    a, b = MIDDLE-outer, MIDDLE+outer
    # Cut where the paint changes, so that the tracer can tell the two apart.
    for low, high in ((0, plan.DADO), (plan.DADO, H)):
        up = (0, high-low, 0)
        fx.add("blocks", quad((W, low, N), (E-W, 0, 0), up, (0, 0, 1)), quad((W, low, S), (E-W, 0, 0), up, (0, 0, -1)), quad((E, low, N), (0, 0, S-N), up, (-1, 0, 0)),
               quad((W, low, N), (0, 0, a-N), up, (1, 0, 0)), quad((W, low, b), (0, 0, S-b), up, (1, 0, 0)))
    fx.add("blocks", quad((W, LINTEL+.047, a), (0, 0, b-a), (0, H-LINTEL-.047, 0), (1, 0, 0)))
    fx.add("lino", quad((W, 0, N), (E-W, 0, 0), (0, 0, S-N), (0, 1, 0)), quad((plan.SILL-.03, 0, a), (W-plan.SILL+.03, 0, 0), (0, 0, b-a), (0, 1, 0)))
    fx.add("slab", quad((W, H, N), (E-W, 0, 0), (0, 0, S-N), (0, -1, 0)))


def skirting():
    """Black rubber cove, glued on in 1961. It has let go in two places."""
    fx = Fixture("skirting")
    # The last point is behind it at the foot. Without it the hollow outline counts as its own back.
    line = [(.0195, .0008), (.0190, .0035, .0010), (.0090, .0065), (.0050, .0130), (.0038, .0300), (.0034, .0985), (.0022, .1010), (0, .1012), (0, .0008)]
    wave = lumps(301, .55)

    def length(x0, x1, seed, loose=()):
        cuts = np.arange(x0, x1, .19)
        rows = sorted(set(np.round([*cuts, *[c+t for c, r, _ in loose for t in np.linspace(-r, r, 9)]], 4)))
        piece = run(line, x0, x1, .0010, ticks=rows, inner=.006)

        def give(p):
            q = p.copy()
            q[:, 2] += .0011*(1+wave(p+seed))*smooth(.02, .10, p[:, 1])
            for c, r, out in loose:
                k = np.clip(1-abs(p[:, 0]-c)/r, 0, 1)**1.6
                q[:, 2] += out*k*smooth(.004, .10, p[:, 1])
            return q
        return piece.warp(give).shade(dirt(302+seed, .30, .25))
    half = (E-W)/2, (S-N)/2
    fx.add("cove", length(-half[0], half[0], 1).move((E+W)/2, 0, N))
    fx.add("cove", length(-half[0], half[0], 2, [(half[0]-.02, .34, .030)]).turn("y", 180).move((E+W)/2, 0, S))
    fx.add("cove", length(-half[1], half[1], 3).turn("y", -90).move(E, 0, (N+S)/2))
    side = JAMB+.0505
    fx.add("cove", length(side, MIDDLE-N, 4, [(side+.01, .20, .021)]).turn("y", 90).move(W, 0, MIDDLE))
    fx.add("cove", length(-(S-MIDDLE), -side, 5).turn("y", 90).move(W, 0, MIDDLE))


# --- Doorway and door ---------------------------------------------------

def frame():
    """Pressed steel frame, painted with the walls and knocked by every trolley since."""
    fx = Fixture("frame", (W, 0, MIDDLE), 90)
    line = [(JAMB, 0), (JAMB, LINTEL), (-JAMB, LINTEL), (-JAMB, 0)]
    profile = [(-.0150, -.1500), (-.0150, -.0500, .0022), (0, -.0500, .0012), (0, .0130, .0024), (.0480, .0130, .0024), (.0480, -.0020)]
    body = mitred(profile, line, False, .0022, 2, .0065, cuts=22)
    dents = [((.468, .34, .013), .035, .0032), ((.462, .71, .013), .024, .0040), ((-.470, .43, .013), .030, .0028), ((.4515, .52, 0), .03, .0025)]

    def knock(p):
        q = p.copy()
        for at, r, depth in dents: q[:, 2] -= depth*bump(p, at, r)
        return q
    fx.add("frame", rubs(body.warp(knock), 311, .21).shade(dirt(312, .42, .26, .42, .02)))
    # Strike plate on the lock side, bright where the latch runs over its lip.
    x, y = JAMB-.0006, 1.0000
    strike = plate(rounded(.0320, .1240, .0030, 3), .0016, .0004)
    fx.add("steel", strike.turn("y", -90).move(x, y, -.0240).kept(.25).handled(.7))
    fx.add("seal", box(.0010, .0300, .0150, .0003).move(x-.0016, y+.0060, -.0240), box(.0010, .0290, .0120, .0003).move(x-.0016, y-.0330, -.0240))
    for t in (-.0520, .0520):
        head, cut = screw(.0040, 30+t*900)
        fx.add("steel", head.turn("y", -90).move(x-.0016, y+t, -.0240)); fx.add("seal", cut.turn("y", -90).move(x-.0016, y+t, -.0240))
    # Threshold: a worn brass bar where the hall's tiles end.
    bar = run([(.0350, .0002), (.0300, .0046, .0018), (0, .0060), (-.0300, .0046, .0018), (-.0350, .0002)], -JAMB+.001, JAMB-.001, .0010, ticks=np.linspace(-.42, .42, 9))
    fx.add("brass", bar.move(0, 0, -.1180).handled(.55).shade(lambda p: .55+.45*smooth(.42, .16, abs(p[:, 0]))))
    for k in range(4):
        head, cut = screw(.0042, 40*k)
        fx.add("brass", head.turn("x", -90).move(-.33+.22*k, .0056, -.1180)); fx.add("seal", cut.turn("x", -90).move(-.33+.22*k, .0056, -.1180))
    # The butts are let into the hinge side and carry a leaf that weighs fifty kilos.
    for y in HINGES:
        fx.add("steel", plate(rounded(.0340, .1140, .0050, 4), .0018, .0005).turn("y", 0).move(-JAMB-.0190, y, .0128).kept(.35))
        for a, b in ((-.0060, -.0420), (.0060, 0), (-.0060, .0420)):
            head, cut = screw(.0042, 70*b*30)
            fx.add("steel", head.move(-JAMB-.0190+a, y+b, .0146)); fx.add("seal", cut.move(-JAMB-.0190+a, y+b, .0146))


HINGES = (.2600, 1.0700, 1.8900)
LEAF = np.array([.8950, 2.1180, .0440])
SWING = 173.
PIN = np.array([W+.020, 0, MIDDLE+JAMB+.0300])


def hang(mesh):
    """From the frame of the leaf, hall side towards +Z, to where it stands open."""
    a = SWING*pi/180
    x, z = LEAF[0]/2+.0035, -LEAF[2]/2-.0200
    return mesh.turn("y", SWING).move(PIN[0]-(cos(a)*x+sin(a)*z), 0, PIN[2]-(-sin(a)*x+cos(a)*z))


def door():
    """Heavy flush door from the hospital wing's leftovers, veneered in birch."""
    fx = Fixture("door")
    w, h, t = LEAF
    foot = .0110
    add = lambda stock, *parts: fx.add(stock, *[hang(m) for m in parts])
    # The sheet holds the hall side on its left half and the room side on its right.
    leaf = box(w, h, t, .0022, cut=([-.38, -.30, -.15, 0, .15, .30, .38], 14, 0), inner=.006).move(0, foot+h/2)
    n = leaf.n
    u, v = leaf.p[:, 0]/w+.5, 1-(leaf.p[:, 1]-foot)/h
    front, rear = n[:, 2] > .5, n[:, 2] < -.5
    uv = np.stack([np.where(front, u*.484, np.where(rear, .5+(1-u)*.484, .9880+(leaf.p[:, 2]/t+.5)*.009)), v], 1)
    top = abs(n[:, 1]) > .5
    uv[top] = np.stack([.9880+(leaf.p[top, 2]/t+.5)*.009, u[top]*.4], 1)
    leaf.uv = uv
    leaf = leaf.shade(dirt(321, .5, .12))
    add("leaf", leaf)
    for side in (1, -1):
        turned = (lambda m: m) if side > 0 else (lambda m: m.turn("y", 180))
        z = t/2
        # Louvre, pressed steel, painted long after the door was hung.
        y, a, b = .4180, .2850, .1560
        rim = [(0, 0), (.0200, 0), (.0200, .0030), (.0165, .0052), (.0040, .0056), (.0006, .0040)]
        dents = lumps(330+side, .16)
        bent = lambda p, side=side: p+np.stack([0*p[:, 0], .0022*dents(p), -.0045*bump(p*[1, 1, 0], (.11*side, .352, 0), .045)-.0030*bump(p*[1, 1, 0], (-.19, .47, 0), .03)], 1)
        add("iron", *[turned(m.warp(bent)) for m in [mitred(rim, [(-a, y-b), (a, y-b), (a, y+b), (-a, y+b)], r=.0010, cuts=4).move(0, 0, z)]])
        add("void", turned(box(2*a, 2*b, .0008, .0002).move(0, y, z+.0002)))
        for k in range(11):
            blade = run([(0, .0125), (.0016, .0131), (.0115, .0012, .0010), (.0112, -.0010), (.0098, -.0008)], -a, a, .0006, ticks=(-.19, -.11, .11), caps="", inner=.004)
            add("iron", turned(blade.move(0, y-b+.0150+k*.0276, z-.0012).warp(bent).shade(.72)))
        for sx in (-1, 1):
            for sy in (-1, 1):
                head, cut = screw(.0036, 50*sx+20*sy)
                add("steel", turned(head.move(sx*(a+.0100), y+sy*(b+.0100), z+.0050))); add("seal", turned(cut.move(sx*(a+.0100), y+sy*(b+.0100), z+.0050)))
        # Knob, rose and keyhole. Everybody who came in here turned it with a full hand.
        x, k = (-w/2+.0700)*side, 1.0000
        rose = [(0, 0), (.0325, 0), (.0325, .0018), (.0300, .0040), (.0200, .0052), (.0135, .0092), (.0105, .0098), (0, .0098)]
        neck = [(0, .0080), (.0092, .0080), (.0088, .0200), (.0098, .0252), (0, .0262)]
        knob = [(0, .0238), (.0130, .0242), (.0205, .0290), (.0262, .0370), (.0278, .0450), (.0262, .0535), (.0200, .0600), (.0110, .0622), (.0060, .0612), (0, .0608)]
        add("brass", turned(lathe(rose, 24, .0008, 1, "z", .004).kept(.45).move(x, k, z)))
        add("brass", turned(lathe(neck, 12, .0008, 1, "z", .004).kept(.2).move(x, k, z)))
        add("grip", turned(lathe(knob, 26, .0040, 1, "z", .004).move(x, k, z)))
        key = plate(rounded(.0240, .0460, .0110, 3), .0020, .0006)
        add("brass", turned(key.kept(.5).move(x, k-.0920, z)))
        add("void", turned(lathe([(0, 0), (.0033, 0), (0, .0002)], 12, .0001, axis="z").move(x, k-.0880, z+.0021)), turned(box(.0030, .0120, .0004, .0001).move(x, k-.0960, z+.0021)))
        for t_ in (-.0185, .0185):
            head, cut = screw(.0022, 15)
            add("brass", turned(head.move(x, k-.0920+t_, z+.0019))); add("seal", turned(cut.move(x, k-.0920+t_, z+.0019)))
        for ang in (35, 155, 275):
            head, cut = screw(.0026, ang)
            add("brass", turned(head.move(x+.0255*cos(ang*pi/180), k+.0255*sin(ang*pi/180), z+.0040))); add("seal", turned(cut.move(x+.0255*cos(ang*pi/180), k+.0255*sin(ang*pi/180), z+.0040)))
        if side > 0:
            # Kick plate, and the name of the room behind it.
            kick = sheet(lambda u, v: ((u-.5)*.8500, .0400+v*.1750, .0016+.0012*dents(np.stack([u*.9, v*.2, 0*u], -1))+.0030*np.exp(-((u-.31)/.05)**2-((v-.45)/.22)**2)), 18, 6, back=False, rim=.1)
            kick.n = -kick.n if kick.n[:, 2].mean() < 0 else kick.n
            add("steel", kick.move(0, 0, z).handled(.75).shade(dirt(323, .22, .35)))
            for sx in (-.41, -.14, .14, .41):
                for sy in (.0520, .2030):
                    head, cut = screw(.0034, 700*sx+sy*90)
                    add("steel", head.move(sx, sy, z+.0020)); add("seal", cut.move(sx, sy, z+.0020))
            add("prints", sheet(lambda u, v: ((u-.5)*.5490, 1.6270+(v-.5)*.0890, 0*u+z+.0034), 1, 1, face("store"), back=False))
            rim = [(0, .0006), (0, .0034, .0008), (.0010, .0034), (.0010, .0006)]
            add("bakelite", mitred([(-.0010, .0001), (-.0010, .0034, .0006), (0, .0034, .0006), (0, .0001)], [(-.2745, 1.5825), (.2745, 1.5825), (.2745, 1.6715), (-.2745, 1.6715)], r=.0004).move(0, 0, z))
            fix_at(add, "steel", [(s_*.2580, 1.6270) for s_ in (-1, 1)], z+.0034, .0034, 324)
    # Lock plate on the edge, latch half out.
    edge = lambda m: m.turn("y", -90).move(-w/2, 1.0000, 0)
    add("brass", edge(plate(rounded(.0250, .2000, .0020, 2), .0012, .0004).kept(.3)))
    latch = box(.0160, .0280, .0140, .0022)
    latch.p[:, 2] *= 1-.5*np.clip(latch.p[:, 0]/.008, 0, 1)
    add("brass", edge(latch.move(0, .0100, .0060).handled(.5)))
    add("void", edge(box(.0120, .0300, .0006, .0001).move(0, -.0350, .0011)))
    for y in HINGES:
        barrel = knuckle(.0068, .0226, 5, 8).kept(.35)
        tips = lathe([(0, -.0625, 0), (.0056, -.0620, 0), (.0062, -.0570, 0), (.0062, .0570, 0), (.0056, .0620, 0), (0, .0625)], 8, 0.).kept(.35)
        for m in (barrel, tips): fx.add("steel", m.move(PIN[0], y, PIN[2]))
        flap = plate(rounded(.0400, .1140, .0050, 4), .0022, .0006).turn("y", 90).move(w/2, y, -.0030)
        add("steel", flap.kept(.35))
        link = box(.0050, .1130, .0220, .0010).move(w/2+.0022, y, -t/2-.0100)
        add("steel", link.kept(.4))


def fix_at(add, stock, spots, z, r, seed):
    rng = np.random.default_rng(seed)
    for x, y in spots:
        head, cut = screw(r, rng.uniform(0, 180))
        add(stock, head.move(x, y, z)); add("seal", cut.move(x, y, z))


def stop():
    """Rubber buffer that keeps the knob off the south wall's shelf brackets."""
    fx = Fixture("stop", (1.842, 0, 6.212))
    fx.add("iron", lathe([(0, 0), (.0290, 0), (.0290, .0050), (.0200, .0085), (.0135, .0120), (.0125, .0420), (0, .0420)], 22, .0010, 1).kept(.25))
    fx.add("rubber", lathe([(0, .0380), (.0185, .0380), (.0205, .0420), (.0205, .0640), (.0170, .0700), (0, .0712)], 22, .0025, 2).shade(dirt(331, .03, .3)))


def casing():
    """Trim round the doorway on the side of the hall, in the finish of the hall."""
    fx = Fixture("casing", (.890, 0, MIDDLE), -90)
    line = [(JAMB-.015, 0), (JAMB-.015, LINTEL-.015), (-JAMB+.015, LINTEL-.015), (-JAMB+.015, 0)]
    section = [(0, -.0180), (0, .0720, .0020), (.0090, .0720, .0010), (.0090, .0800, .0022), (.0170, .0862, .0020), (.0250, .0862, .0020), (.0300, .0820, .0010),
               (.0480, .0816, .0010), (.0500, .0850, .0020), (.0580, .0850, .0026), (.0580, 0)]
    fx.add("varnish", mitred(section, line, False, .0020, 2, .0060, joint=.0003, cuts=10).shade(dirt(182, .40, .22, .40, .02)))
    for name, x, y, w, h, z in (("telemetry", 0, 2.2950, .8640, .1210, .0040), ("line_room", -.6740, 1.5090, .3050, .0660, .0040)):
        out = .0220 if y < 2. else .0030
        fx.add("casing", plate(rounded(w+.008, h+.008, .004, 2, x, y), .0036, .0008).move(0, 0, out).kept(.3))
        fx.add("wing_plate", sheet(lambda u, v: (x+(u-.5)*w, y+(v-.5)*h, 0*u+out+.0040), 1, 1, face(name), back=False))
        fix(fx, "tinned", [(x+s*(w/2-.0120), y) for s in (-1, 1)], out+.0040, .0032, 341)


# --- Overhead -----------------------------------------------------------

def rolled(z, seed):
    """One I-beam, 150 mm high, two coats of grey over red lead."""
    top, low, flange, web, deep = H, H-.1500, .0500, .0036, .0088
    line = [(-flange, low), (flange, low), (flange, low+deep*.75), (web+.008, low+deep*1.25), (web, low+deep*2.2), (web, top-deep*2.2), (web+.008, top-deep*1.25),
            (flange, top-deep*.75), (flange, top-.0002), (-flange, top-.0002), (-flange, top-deep*.75), (-web-.008, top-deep*1.25), (-web, top-deep*2.2),
            (-web, low+deep*2.2), (-web-.008, low+deep*1.25), (-flange, low+deep*.75)]
    beam = run([(a, b, .0024 if abs(a) > .04 else 0) for a, b in line], W, E, .0024, 1, True, np.arange(W+.12, E, .30), "", .008)
    rough = lumps(seed, .9)
    mesh = rubs(beam.move(0, 0, z), seed+1, .34).shade(dirt(seed+2, .7, .22))
    mesh.e = np.where(mesh.e < .4, np.maximum(mesh.e, .34+.30*rough(mesh.p)), mesh.e)
    return mesh


def beams():
    fx = Fixture("beams")
    for k, z in enumerate(BEAMS):
        fx.add("beam", rolled(z, 350+10*k))
        for x, s in ((W, 1), (E, -1)):
            # Mortar where the beam goes into the wall.
            pad = box(.0060, .1720, .1380, .0020, cut=(0, 2, 2), skip="X" if s > 0 else "x").move(x+s*.0020, H-.0760, z)
            ragged = lumps(360+k, .05)
            fx.add("mortar", pad.warp(lambda p: p+np.stack([0*p[:, 0], .006*ragged(p), .006*ragged(p+3)], 1)).shade(.8))


def strap(fx, at, r, axis, stock="zinc", up=.0):
    """One-hole pipe strap of galvanised sheet, round a conduit that runs along an axis against a wall or a slab."""
    n = 6
    a = np.linspace(-.5*pi, .5*pi, n)
    path = [(-r-.0010, -r*.98-up)]+[((r+.0012)*sin(t), (r+.0012)*cos(t)) for t in a]+[(r+.0010, -r*.98-up), (r+.0200, -r*.98-up)]
    rows = np.array([[(x, y, z) for x, y in path] for z in (-.0085, .0085)])
    d = np.gradient(np.array(path), axis=0)
    normal = np.stack([-d[:, 1], d[:, 0]], 1)*-1
    normal /= np.linalg.norm(normal, axis=1, keepdims=True)
    normal = np.where((normal*np.array(path)).sum(1, keepdims=True) < 0, -normal, normal)
    normal[-2:] = [0, 1]
    normals = np.broadcast_to(np.column_stack([normal, 0*normal[:, :1]]), rows.shape)
    band = strip(rows, normals, .55)
    head, cut = screw(.0045, 25)
    lift = lambda m: m.turn("x", -90).move(r+.0125, -r*.98-up, 0)
    return [(stock, band), (stock, lift(head)), ("seal", lift(cut))]


def conduit(fx, path, r, stock="zinc", couplings=(), seed=1, n=9):
    """Rigid conduit through the given points, bent round a shoe, with threaded couplings."""
    p = np.array(path, float)
    pts = [p[0]]
    for i in range(1, len(p)-1):
        a, b = p[i-1]-p[i], p[i+1]-p[i]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        a, b = a/la, b/lb
        back = min(r*6.5, .45*la, .45*lb)
        for t in np.linspace(0, 1, 6): pts.append((1-t)**2*(p[i]+a*back)+2*t*(1-t)*p[i]+t*t*(p[i]+b*back))
    pts.append(p[-1])
    # Straight runs get a few rings so that dirt can change on the way.
    full = [pts[0]]
    for a, b in zip(pts[:-1], pts[1:]):
        m = max(1, int(np.linalg.norm(b-a)/.42))
        full += [a+(b-a)*k/m for k in range(1, m+1)]
    fx.add(stock, tube(full, r, n=n, e=1.).shade(dirt(seed, .25, .25)))
    for at, way in couplings:
        way = np.asarray(way, float)
        sleeve = lathe([(r+.0004, -.0220, 0), (r+.0034, -.0208, 0), (r+.0034, .0208, 0), (r+.0004, .0220, 0)], n, 0.).kept(.2)
        fx.add(stock, point(sleeve, way).move(*at))


def point(mesh, way):
    """Turn a piece that stands along Y to stand along another direction."""
    y = np.asarray(way, float)/np.linalg.norm(way)
    x = np.cross(y, [0, 0, 1.] if abs(y[2]) < .9 else [1., 0, 0]); x /= np.linalg.norm(x)
    m = np.stack([x, y, np.cross(x, y)], 1)
    return mesh.like(mesh.p@m.T, mesh.n@m.T)


PIPES = ((1.128, .0240), (1.196, .0168), (1.250, .0134))
RAIL = 2.6120


def services():
    """Three conduits under the slab along the west wall, and what branches off them."""
    fx = Fixture("services")
    for k, (x, r) in enumerate(PIPES):
        y = RAIL+.0215+r
        ends = [(x, y, N), (x, y, S)]
        conduit(fx, ends, r, "zinc", [((x, y, z), (0, 0, 1)) for z in ((5.02, 6.93), (4.66,), (6.41,))[k]], 370+k)
    # Trapezes of slotted channel on two rods each.
    for j, z in enumerate((4.52, 5.36, 6.62, 7.62)):
        bar = [(-.0205, 0), (.0205, 0), (.0205, .0200), (.0110, .0200), (.0110, .0180), (.0185, .0180), (.0185, .0020), (-.0185, .0020), (-.0185, .0180), (-.0110, .0180), (-.0110, .0200), (-.0205, .0200)]
        piece = run(bar, 1.070, 1.300, .0008, 1, True, (), "both", .004)
        fx.add("zinc", piece.move(0, RAIL, z).shade(dirt(380+j, .1, .3)))
        for x in (1.088, 1.283):
            fx.add("zinc", tube([(x, RAIL-.0220, z), (x, H, z)], .0045, n=6, e=.6, caps=True).shade(.8))
            for y, h in ((RAIL-.0060, .0070), (RAIL+.0240, .0070)):
                fx.add("zinc", lathe([(0, -h/2, 0), (.0092, -h/2, 0), (.0092, h/2, 0), (0, h/2)], 6, 0.).kept(.3).move(x, y, z))
        for k, (x, r) in enumerate(PIPES):
            for stock, m in strap(fx, None, r, "z"):
                fx.add(stock, m.move(x, RAIL+.0215+r, z))
    # Down to the switch beside the door.
    z, r, x = 4.930, .0105, W+.0190
    conduit(fx, [(PIPES[1][0], RAIL+.0383, z+.09), (PIPES[1][0], RAIL-.0700, z+.09), (x+.03, RAIL-.1300, z+.02), (x, RAIL-.2300, z), (x, 1.2850, z)], r, "zinc", [((x, 1.96, z), (0, 1, 0))], 391)
    for y in (1.42, 1.86, 2.27):
        for stock, m in strap(fx, None, r, "z", up=.002): fx.add(stock, upright(m, y, z, x))
    # Across the slab to the strip light, then down one of its stems.
    y = H-.0150
    conduit(fx, [(PIPES[2][0], RAIL+.0349, 5.2230), (PIPES[2][0]+.055, RAIL+.0349, 5.2230), (PIPES[2][0]+.12, y, 5.2230), (2.1700, y, 5.2230)], .0100, "zinc", [((1.71, y, 5.2230), (1, 0, 0))], 392, 8)
    for sx in (1.49, 1.94):
        for stock, m in strap(fx, None, .0100, "x", up=.0040): fx.add(stock, m.turn("z", 180).turn("y", 90).move(sx, y, 5.2230))
    # Two pipes of the meter cabinet go on through the slab. The third ends in
    # the ladder, where its wires come down.
    for k, (x, z) in enumerate(plan.RISERS):
        r = .0380
        fx.add("grille", tube([(x, 2.6460, z), (x, 2.7500, z), (x, H, z)], r, n=16, e=.8).shade(dirt(394+k, .12, .3)))
        fx.add("grille", lathe([(r, -.0290, 0), (r+.0052, -.0276, 0), (r+.0052, .0276, 0), (r, .0290, 0)], 16, 0.).kept(.25).shade(dirt(396+k, .06, .3)).move(x, 2.6640, z))
        ragged = lumps(398+k, .030)
        ring = lathe([(r-.001, -.0100), (r+.0150, -.0085), (r+.0330, -.0016), (r+.0350, .0010)], 26, .0008)
        fx.add("mortar", ring.warp(lambda p: p+np.stack([.004*ragged(p), 0*p[:, 0], .004*ragged(p+3)], 1)).shade(.75).move(x, H, z))


def upright(m, y, z, x):
    """A strap round an upright conduit on the west wall."""
    # Its own axis is Z and it stands on -Y. Lay the axis up and the foot against the wall.
    p, n = m.p, m.n
    swap = lambda v: np.stack([v[:, 1], v[:, 2], v[:, 0]], 1)
    return Mesh(swap(p)+[x, y, z], swap(n), m.t, m.e, m.uv, m.tone)


def switch():
    fx = Fixture("switch", (W, 1.2200, 4.930), 90)
    fx.add("iron", rubs(box(.0720, .1180, .0460, .0060, 2).move(0, 0, .0230), 401, .05).shade(dirt(402, .08, .3)))
    fx.add("iron", lathe([(0, .0560), (.0150, .0560), (.0150, .0700), (.0118, .0740), (0, .0740)], 14, .0010).kept(.2).move(0, 0, .0190))
    fx.add("steel", plate(rounded(.0700, .1140, .0030, 3), .0012, .0004).move(0, 0, .0462).kept(.45).shade(dirt(403, .03, .45)))
    fx.add("seal", box(.0120, .0260, .0010, .0002).move(0, 0, .0476))
    fx.add("bakelite", box(.0082, .0130, .0230, .0024, 2).turn("x", 24).move(0, .0040, .0540))
    fix(fx, "steel", [(0, .0300), (0, -.0300)], .0474, .0034, 404)


# --- Cable ladder -------------------------------------------------------

RAILS = (4.077, .2020)
BED = 2.4980			# Top of the rungs at the hangers.
HANG = (*BEAMS, 7.90)


def slack(z):
    """How far the ladder has gone down between its hangers since it was loaded."""
    z = np.asarray(z, float)
    ends = [N, *BEAMS, S]
    out = np.zeros_like(z)
    for a, b, deep in zip(ends[:-1], ends[1:], (.0030, .0125, .0165, .0050)):
        t = np.clip((z-a)/(b-a), 0, 1)
        out = out+np.where((z >= a) & (z <= b), deep*4*t*(1-t), 0)
    return out


def ladder():
    fx = Fixture("ladder")
    sag = lambda p: p-np.stack([0*p[:, 0], slack(p[:, 2]), 0*p[:, 0]], 1)
    x, half = RAILS
    for s in (-1, 1):
        rail = [(0, -.0120), (.0220, -.0120), (.0220, -.0096), (.0025, -.0096), (.0025, .0716), (.0220, .0716), (.0220, .0740), (0, .0740)]
        piece = run([(-s*d, h) for d, h in rail], N, S, .0008, 1, True, np.arange(N+.09, S, .222), "both", .004)
        # Moulded along X, and it has to run along Z.
        m = Mesh(piece.p[:, [2, 1, 0]], piece.n[:, [2, 1, 0]], piece.t, piece.e, piece.uv, piece.tone)
        fx.add("zinc", m.move(x+s*half, BED, 0).warp(sag).shade(dirt(410+s, .4, .22)))
        for z in (5.02, 6.75):
            # Splice plates with four bolts.
            splice = plate(rounded(.1500, .0560, .0040, 2), .0030, .0008).turn("y", 90*s).move(x+s*(half+.0002), BED+.0310-slack(z), z)
            fx.add("zinc", splice.kept(.4))
            for a in (-.0550, -.0200, .0200, .0550):
                fx.add("zinc", lathe([(.0068, 0, 0), (.0068, .0050, 0), (0, .0056)], 6, 0., axis="z").kept(.3).turn("y", 90*s).move(x+s*(half+.0030), BED+.0310-slack(z), z+a))
    for k in range(17):
        z = 4.246+.222*k
        rung = tube([(x-half+.002, BED-.0110, z), (x+half-.002, BED-.0110, z)], .0140, .0105, 10, up=(0, 1, 0), power=.72, e=.8)
        fx.add("zinc", rung.warp(sag).shade(dirt(420+k, .2, .25)))
    for z in BEAMS:
        for s in (-1, 1):
            at = x+s*(half+.0290)
            fx.add("zinc", tube([(at, BED-.0420, z+.036), (at, H-.1440, z+.036)], .0048, n=8, e=.6, caps=True))
            for y in (BED-.0330, BED-.0120, H-.1620): fx.add("zinc", lathe([(0, -.0036, 0), (.0095, -.0036, 0), (.0095, .0036, 0), (0, .0036)], 6, 0.).kept(.3).move(at, y, z+.036))
            # Clamp on the flange of the beam.
            clamp = [(-.0240, -.0040), (.0200, -.0040), (.0200, .0240), (.0140, .0240), (.0140, .0100), (-.0240, .0100)]
            fx.add("iron", run([(a, b) for a, b in clamp], -.0140, .0140, .0014, 1, True, (), "both", .005).move(at, H-.1540, z+.036))
        bar = run([(-.0200, 0), (.0200, 0), (.0200, .0200), (-.0200, .0200)], x-half-.050, x+half+.050, .0010, 1, True, (), "both", .005)
        fx.add("zinc", bar.move(0, BED-.0325, z+.036))
    cables(fx)


def cables(fx):
    """Thirty-six years of pairs, in three laced bundles and a few that came later."""
    x0, _ = RAILS
    rng = np.random.default_rng(43)
    step = np.arange(N, S+.05, .111)
    dip = lambda z: .0026*(.5-.5*np.cos(2*pi*(z-4.246)/.222))
    drops = {}

    def lay(x, y, r, stock, seed, wander=.004, z0=N, z1=S, end=None, tone=1., n=5):
        f, g = lumps(seed, 1.3), lumps(seed+50, .5)
        z = step[(step >= z0-.001) & (step <= z1+.001)]
        p = np.stack([z*0, z*0, z], 1)
        # Several bundles change places on their way.
        px = (np.interp(z, *zip(*x)) if hasattr(x, "__len__") else x)+wander*f(p)+wander*.35*g(p)
        py = (np.interp(z, *zip(*y)) if hasattr(y, "__len__") else y)+wander*.45*f(p+5.)
        path = np.stack([px, BED+r+py-slack(z)-dip(z)*(1 if np.ndim(y) == 0 and y < .02 else .4), z], 1)
        if end is not None: path = np.concatenate([path, end(path[-1])])
        fx.add(stock, tube(path, r, n=n, e=1.).shade(np.asarray(tone, float)*np.ones(3)).shade(dirt(seed, .30, .30)))
        return path
    # Bundles: centre line, then the cables around it.
    bundles = (((x0-.118, .0000), 7, .0088, "lead", .16, 501), ((x0-.030, 0.), 7, .0074, "cloth", .19, 521), ((x0+.074, 0.), 6, .0100, "lead", .21, 541))
    for (cx, cy), count, r, stock, pitch, seed in bundles:
        f = lumps(seed, 1.6)
        around = [(0., 0.)]+[(2.02*r*cos(t), 2.02*r*sin(t)) for t in np.arange(6)*pi/3+pi/6]
        around = around[:count]
        twist = rng.uniform(-.5, .5)
        z = step
        core = np.stack([cx+.010*f(np.stack([0*z, 0*z, z], 1)), BED+3.02*r-slack(z)-dip(z), z], 1)
        for k, (a, b) in enumerate(around):
            if k in (0, 2): continue			# Nobody will ever see the middle one and the top one.
            turn = twist*(z-6.)
            path = core+np.stack([a*np.cos(turn)-b*np.sin(turn), a*np.sin(turn)+b*np.cos(turn), 0*z], 1)
            path += .0007*np.random.default_rng(seed+k).normal(0, 1, path.shape)*[1, 1, 0]
            path[:, 1] = np.maximum(path[:, 1], BED+r-slack(z)-dip(z))
            shade = rng.uniform(.70, 1.05)
            fx.add(stock, tube(path, r, n=5, e=1.).shade(np.array([1., rng.uniform(.94, 1.), rng.uniform(.86, 1.)])*shade).shade(dirt(seed+k, .35, .32)))
        for zk in np.arange(N+.07, S-.03, pitch):
            zk += rng.normal(0, .006)
            c = np.array([np.interp(zk, z, core[:, i]) for i in range(3)])
            lace(fx, c, 3.03*r, rng)
    # Later runs lie on top and beside, not laced to anything.
    lay([(N, x0+.150), (5.4, x0+.160), (6.6, x0+.128), (S, x0+.150)], 0., .0060, "pvc", 561)
    lay([(N, x0+.020), (5.1, x0+.024), (6.0, x0+.134), (S, x0+.010)], [(N, .034), (5.2, .040), (6.1, .013), (7., .040), (S, .034)], .0052, "ivory", 562)
    lay([(N, x0-.070), (5.6, x0-.074), (6.9, x0+.030), (S, x0+.052)], [(N, .046), (6.2, .043), (6.9, .046), (S, .050)], .0066, "pvc", 563, tone=.9)
    lay(x0-.176, 0., .0050, "wine", 564, .005)
    # Where bundles leave over the rail for the rack below.
    for k, (z, stock, r) in enumerate(((5.05, "lead", .0088), (5.32, "cloth", .0074), (5.71, "lead", .0088), (6.02, "pvc", .0060), (6.33, "cloth", .0074), (6.71, "lead", .0100), (6.96, "ivory", .0052))):
        for j in range(3 if stock in ("lead", "cloth") else 2):
            o = (j-1)*2.1*r
            way = rng.uniform(-.02, .02)
            y = BED-slack(z)+.030+.004*j
            pts = curve([(x0+.02, y+.004, z-.34+way), (x0+.105, y+.010, z-.16), (x0+.180, y+.040, z-.035+o*.6), (x0+.236, y+.052, z+o), (x0+.300, y+.018, z+o), (x0+.333, y-.075, z+o), (x0+.340, y-.170, z+o*.8)], 2)
            fx.add(stock, tube(pts, r, n=5, e=1.).shade(rng.uniform(.75, 1.)))
        lace(fx, np.array([x0+.327, BED-slack(z)-.012, z]), 2.6*r, rng, (0, 1, 0))
    # Fibre tags on twine, written by whoever pulled the pair.
    for k, (z, dx, name) in enumerate(((4.63, -.128, "tag_a"), (5.27, -.030, "tag_b"), (5.93, .078, "tag_c"), (6.61, -.120, "tag_d"), (7.22, .070, "tag_a"), (7.55, -.030, "tag_c"))):
        y = BED-slack(z)
        swing = rng.normal(0, 14)
        hang_ = join([card(name, .0360, .0580, .0022, True, 4).move(0, -.0350, 0)]).turn("y", 90+rng.normal(0, 25)).turn("z", swing*.3)
        fx.add("prints", hang_.move(x0+dx, y-.0300, z))
        fx.add("twine", tube([(x0+dx, y-.0330, z), (x0+dx+.002, y-.0160, z+.001), (x0+dx, y+.004, z)], .0008, n=4, e=.8))


def lace(fx, c, r, rng, way=(0, 0, 1)):
    """The side of a turn of waxed twine that can be seen from the floor, with its knot."""
    front = -pi/2 if way == (0, 0, 1) else pi
    a = front+np.linspace(-1.75, 1.75, 7)
    ring = np.stack([(r+.0009)*np.cos(a), (r+.0009)*np.sin(a), .0030*np.sin(a+rng.uniform(0, 6))], 1)
    knot = front+rng.uniform(-1.2, 1.2)
    parts = tube(ring, .0011, n=3, e=.8)+lathe([(0, -.0030), (.0026, 0, 0), (0, .0030)], 5, 0., axis="x").move((r+.0018)*cos(knot), (r+.0018)*sin(knot), 0)
    if way != (0, 0, 1): parts = parts.turn("x", 90)
    fx.add("twine", parts.move(*c).shade(rng.uniform(.7, 1.)))


# --- Lamps --------------------------------------------------------------

def striplight():
    """Two tubes on a channel with a stoved reflector, hung from the slab on two stems."""
    cx, cy, cz = plan.FIXTURE
    fx = Fixture("striplight", (cx, 0, cz))
    x0, x1 = plan.NEW[0][0]-cx-.040, plan.NEW[1][0]-cx+.040
    ty, tz = plan.NEW[0][1], abs(plan.NEW[0][2]-cz)
    top = [(-.0530, 2.5130), (-.0530, 2.5700), (.0530, 2.5700), (.0530, 2.5130)]
    fx.add("stoved", run([(a, b) for a, b in top], x0, x1, .0030, 2, False, np.linspace(x0+.1, x1-.1, 9), "both", .006).shade(dirt(440, .3, .25)))
    lower = [(.0520, 2.5130), (.0420, 2.4960, .0040), (-.0420, 2.4960, .0040), (-.0520, 2.5130)]
    fx.add("stoved", run(lower, x0, x1, .0016, 2, False, np.linspace(x0+.1, x1-.1, 9), "", .006))
    for s in (-1, 1):
        wing = [(s*.0525, 2.5120), (s*.1560, 2.4930, .0030), (s*.1640, 2.4850, .0020), (s*.1630, 2.4840), (s*.1555, 2.4918), (s*.0525, 2.5106)]
        fx.add("stoved", run(wing, x0+.012, x1-.012, .0010, 1, True, np.linspace(x0+.1, x1-.1, 11), "both", .005).shade(dirt(442+s, .24, .28)))
    for s, ends in ((-1, plan.NEW), (1, plan.OLD)):
        z = s*tz
        for x, way in ((x0+.012, 1), (x1-.012, -1)):
            holder = box(.0190, .0640, .0300, .0040, 1).move(x, 2.4800, z)
            fx.add("urea", holder.shade(.9))
            fx.add("urea", lathe([(.0150, 0, 0), (.0150, .0060, 0), (.0120, .0085, 0), (0, .0085)], 16, 0., axis="x").move(x+way*.0090, ty, z) if way > 0 else
                   lathe([(0, -.0085), (.0120, -.0085, 0), (.0150, -.0060, 0), (.0150, 0, 0)], 16, 0., axis="x").move(x+way*.0090, ty, z))
        a, b = ends[0][0]-cx, ends[1][0]-cx
        for x, way in ((a, -1), (b, 1)):
            cap = [(0, 0), (.0186, 0, 0), (.0186, .0130, 0), (.0172, .0142, 0), (0, .0145)] if way < 0 else [(0, 0), (.0172, .0003, 0), (.0186, .0015, 0), (.0186, .0145, 0), (0, .0145)]
            fx.add("tin", lathe(cap, 16, 0., axis="x").kept(.4).move(x-.0005 if way < 0 else x-.0140, ty, z))
        glass = tube([(a+t*(b-a), ty, z) for t in (0, .03, .08, .16, .5, .84, .92, .97, 1)], plan.TUBE, n=16, e=1.)
        # UV runs along the tube, and v says which lamp it is.
        glass.uv = np.stack([(glass.p[:, 0]-a)/(b-a), np.full(len(glass.p), 0. if s < 0 else 1.)], 1)
        glass.tone[:] = [1, 0, 0]
        fx.add("glow", glass)
    for x in (-.31, .44):
        can = lathe([(.0100, 0, 0), (.0104, .0290, 0), (.0092, .0310, 0), (0, .0314)], 12, 0.).kept(.4)
        fx.add("tin", can.turn("x", 180).move(x, 2.4965, 0))
        fx.add("urea", lathe([(.0135, 0, 0), (.0135, .0050, 0), (0, .0050)], 12, 0.).turn("x", 180).move(x, 2.4965, 0))
    for x in (2.170-cx, 3.130-cx):
        fx.add("zinc", tube([(x, 2.5690, 0), (x, H, 0)], .0080, n=10, e=.8))
        fx.add("iron", lathe([(0, 0), (.0420, 0), (.0420, .0060), (.0180, .0200), (.0110, .0230), (0, .0230)], 20, .0016).turn("x", 180).kept(.4).move(x, H, 0))
        fx.add("zinc", lathe([(0, -.0040), (.0130, -.0040), (.0130, .0040), (0, .0040)], 6, .0010).kept(.3).move(x, 2.5740, 0))


def hood():
    """The board's own light, bent from sheet in the county shop and never out since."""
    cx, cy, cz = plan.HOOD
    fx = Fixture("hood", (cx, 0, cz), -90)
    # The viewer stands on the west side: +Z is towards the room.
    x0, x1 = -.9550, .9550
    back, front = -.0930, .0730
    outer = [(front, 2.1660), (front+.0016, 2.1760, .0010), (.0290, 2.2850, .0060), (-.0510, 2.2850, .0060), (back-.0016, 2.1760, .0010), (back, 2.1660)]
    cuts = np.linspace(x0+.1, x1-.1, 15)
    bow = lumps(451, .7)
    knock = lambda p: p+np.stack([0*p[:, 0], .0014*bow(p)*smooth(2.28, 2.18, p[:, 1]), .0016*bow(p+3.)-.0060*bump(p, (.42, 2.176, front), .05)], 1)
    fx.add("hood", rubs(run(outer[::-1], x0, x1, .0030, 2, False, cuts, "", .006).warp(knock), 452, .16).shade(dirt(453, .3, .3)))
    inner = [(front-.0012, 2.1670), (.0275, 2.2830, .0060), (-.0495, 2.2830, .0060), (back+.0012, 2.1670)]
    lining = run(inner, x0, x1, .0030, 2, False, cuts, "", .006).warp(knock)
    lining.n = -lining.n; lining.t = lining.t[:, ::-1]
    fx.add("stoved", lining.shade([1., .95, .82]).shade(dirt(454, .2, .3)))
    for x, s in ((x0, -1), (x1, 1)):
        end = [(front, 2.1650), (front+.0010, 2.1760), (.0290, 2.2860), (-.0510, 2.2860), (back-.0010, 2.1760), (back, 2.1650)]
        cap = plate([(-z, y) for z, y in end] if s > 0 else [(z, y) for z, y in end], .0014, .0006)
        fx.add("hood", cap.turn("y", 90*s).move(x, 0, 0).kept(.3))
        fx.add("stoved", plate([(z, y) for z, y in end] if s > 0 else [(-z, y) for z, y in end], .0008, .0003).turn("y", -90*s).move(x, 0, 0).shade(.85))
    # The lower edges are rolled over a wire. The room sees that roll as a line
    # between the black of the back and the white inside.
    for z in (front+.0012, back-.0012): fx.add("hood", tube(np.array([(x, 2.1662, z) for x in cuts.tolist()+[x1]][::-1]+[(x0, 2.1662, z)]), .0036, n=10, e=.55).warp(knock).shade(1.15))
    lx, ly = plan.LAMP_AT
    out = cx-lx
    fx.add("stoved", box(x1-x0-.02, .0140, .0300, .0020).move(0, 2.2750, -.0110))
    for k, z in enumerate(plan.ROW):
        x = z-cz
        r, half = plan.LAMP
        # Porcelain holder on the north side of each lamp, on a bent foot.
        fx.add("porcelain", lathe([(0, -.0420), (.0170, -.0420), (.0170, -.0060), (.0135, 0), (0, 0)], 14, .0020, axis="x").move(x-half-.0010, ly, out))
        fx.add("steel", box(.0160, .0560, .0014, .0004).move(x-half-.0240, ly+.0330, out-.0160))
        fx.add("tin", lathe([(0, 0), (.0125, 0), (.0125, .0120), (0, .0120)], 16, .0010, axis="x").move(x-half-.0040, ly, out))
        a = np.array([0, .06, .16, .40, .70, .88, .93, .97, .99, 1.])
        shape = np.minimum(1, np.sqrt(np.clip(1-((a-.88)/.12).clip(0)**2, 0, 1)))*np.minimum(1, .72+a*3.)
        glass = tube([(x-half+t*2*half, ly, out) for t in a], np.maximum(r*shape, .0006), n=12, e=1.)
        glass.uv = np.stack([(glass.p[:, 0]-x+half)/(2*half), np.full(len(glass.p), k/3.)], 1)
        glass.tone[:] = [0, 1, 0]
        fx.add("glow", glass)
    wire = curve([(x1-.02, 2.262, -.03), (x1+.03, 2.292, -.06), (x1+.05, 2.33, -.14), (x1+.04, 2.44, -.17)], 6)
    fx.add("cloth", tube(wire, .0044, n=8, e=1.))
    for z in (5.52, 6.51):
        # Flat bar brackets from the head of the rack.
        arm = [(z-cz, 2.2320, -.3300), (z-cz, 2.2900, -.3300), (z-cz, 2.3020, -.3000), (z-cz, 2.2980, -.0500), (z-cz, 2.2900, .0250)]
        fx.add("iron", ribbon(arm, .0320, .0040))
        fx.add("steel", lathe([(0, 0), (.0072, 0), (.0072, .0050), (0, .0058)], 6, .0010).kept(.3).move(z-cz, 2.3005, -.0110))


def ribbon(path, wide, thick):
    """Flat bar bent the thin way. The path lies in a plane across X."""
    p = np.array(path, float)
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    up = np.stack([0*d[:, 0], d[:, 2], -d[:, 1]], 1)
    up = np.where(up[:, 1:2] < 0, -up, up)
    parts = []
    corners = [(-wide/2, -thick/2), (wide/2, -thick/2), (wide/2, thick/2), (-wide/2, thick/2)]
    for (a, b), (c, e) in zip(corners, corners[1:]+corners[:1]):
        rows = np.stack([p+np.array([a, 0, 0])+up*b, p+np.array([c, 0, 0])+up*e], 0)
        out = np.array([(a+c)/2/(wide/2), 0, 0])*(abs(b-e) > 0)+up*((b+e)/2/(thick/2))*(abs(a-c) > 0)
        parts.append(strip(rows, np.broadcast_to(out, rows.shape), [[.3], [.3]]))
    return join(parts)


def emergency():
    """Red glass over the way out, on the battery like the board."""
    x, y, z = plan.LENS
    fx = Fixture("emergency", (W, y, z), 90)
    fx.add("iron", lathe([(0, 0), (.0680, 0), (.0680, .0080), (.0610, .0150), (.0480, .0190), (.0480, .0260), (.0400, .0290), (0, .0290)], 28, .0016, 1, "z").kept(.2).shade(dirt(461, .08, .3)))
    out = x-W
    dome = [(.0375, .0270), (.0375, out+.006), (.0352, out+.0180), (.0270, out+.0280), (.0140, out+.0338), (0, out+.0350)]
    glass = lathe([(r, h, .006) for r, h in dome], 26, .0050, 2, "z")
    ribs = np.arctan2(glass.p[:, 1], glass.p[:, 0])
    glass.uv = np.stack([ribs/(2*pi)*24, glass.p[:, 2]/.1], 1)
    glass.tone[:] = [0, 0, 1]
    fx.add("glow", glass)
    for k in range(4):
        a = k*pi/4
        wire = curve([(.0520*cos(a), .0520*sin(a), .0210), (.0510*cos(a), .0510*sin(a), out+.010), (.0330*cos(a), .0330*sin(a), out+.0380), (0, 0, out+.0460),
                      (-.0330*cos(a), -.0330*sin(a), out+.0380), (-.0510*cos(a), -.0510*sin(a), out+.010), (-.0520*cos(a), -.0520*sin(a), .0210)], 3)
        fx.add("zinc", tube(wire, .0016, n=4, e=.5))
    for d, r in ((out+.004, .0515), (.0230, .0524)):
        a = np.linspace(0, 2*pi, 23)[:-1]
        fx.add("zinc", tube(np.stack([r*np.cos(a), r*np.sin(a), 0*a+d], 1), .0016, n=5, closed=True, e=.5))
    conduit(fx, [(0, .0600, .0130), (0, .2480, .0130), (0, .2600, .0700)], .0085, "zinc", (), 462, 9)


# --- Floor --------------------------------------------------------------

def mats():
    """Ribbed rubber before the board and before the console."""
    fx = Fixture("mats")

    def mat(cx, cz, w, d, seed, curl=None, thick=.0100):
        nx, nz = 16, 18
        lines = lambda long, n: np.concatenate([[0, .0045/long, .0110/long, .0170/long], np.linspace(.05, .95, n), [1-.0170/long, 1-.0110/long, 1-.0045/long, 1]])
        a, b = lines(w, nx), lines(d, nz)
        wave = lumps(seed, .6)

        def f(u, v):
            x, z = (u-.5)*w, (.5-v)*d
            rim = np.minimum(np.minimum(u, 1-u)*w, np.minimum(v, 1-v)*d)
            y = thick*(1-(1-np.clip(rim/.014, 0, 1))**1.7)+.0012*(1+wave(np.stack([x, 0*x, z], -1)))*smooth(0, .05, rim)
            if curl:
                sx, sz, r, up = curl
                k = np.maximum(0, 1-np.hypot(x-sx*w/2, z-sz*d/2)/r)
                y = y+up*k**1.8
                x, z = x-sx*.030*k**2.2, z-sz*.034*k**2.2
            return x+cx, y, z+cz
        m = sheet(f, a, b, None, back=False)
        m.n = np.where(m.n[:, 1:2] < 0, -m.n, m.n)
        flat = (m.p[:, 0]-cx)/w+.5, (m.p[:, 2]-cz)/d+.5
        m.uv = np.stack([np.minimum(flat[0], 1-flat[0])*w, np.minimum(flat[1], 1-flat[1])*d], 1)
        fx.add("matting", m)
    mat(3.652, 6.046, .957, 2.390, 471, (-1, -1, .34, .040))
    mat(2.180, 5.188, 1.391, .840, 472)


def webs():
    """Old webs in the corners nobody reaches, grey with dust."""
    fx = Fixture("webs")

    def web(a, b, c, cell_, seed):
        """Triangle-ish sheet between three points, sagging in the middle."""
        a, b, c = (np.array(v, float) for v in (a, b, c))
        f = lumps(seed, .12)

        def at(u, v):
            p = a+(b-a)*(u*(1-v))[..., None]+(c-a)*((1-u)*(1-v))[..., None]
            low = (u*(1-u)*4*(1-v)+.3*v*(1-v))[..., None]
            return tuple(np.moveaxis(p+np.array([0, -.035, 0])*low+.004*f(p)[..., None], -1, 0))
        m = sheet(at, 6, 6, face(cell_), back=False)
        fx.add("cobweb", m)
    web((E, H, N), (E-.46, H-.01, N+.01), (E-.01, H-.40, N+.06), "web_a", 481)
    web((W, H, S), (W+.40, H-.01, S-.01), (W+.02, H-.34, S-.02), "web_b", 482)
    web((E, H, S), (E-.02, H-.01, S-.52), (E-.30, H-.24, S-.01), "web_a", 483)
    web((W+.01, H-.01, BEAMS[1]+.05), (W+.36, H-.01, BEAMS[1]+.06), (W+.02, H-.25, BEAMS[1]+.17), "web_b", 484)
    web((2.17, H-.005, 5.23), (2.38, H-.008, 5.19), (2.171, 2.62, 5.235), "web_b", 485)
    # From the ladder up to the slab and across to the wall, over the board.
    x, half = RAILS
    web((x-half, H-.004, 6.93), (x-half+.004, H-.006, 6.42), (x-half-.012, BED+.070, 6.80), "web_a", 486)
    web((x-half, H-.004, 5.26), (x-half, BED+.072, 5.20), (x-half-.004, H-.005, 5.60), "web_b", 487)
    web((E-.004, H-.004, 6.15), (E-.006, 2.52, 6.09), (x+half, BED+.072, 6.22), "web_a", 488)
    web((E-.004, H-.004, 4.90), (E-.005, 2.56, 4.94), (x+half, BED+.072, 5.05), "web_b", 489)
    # Between the beam and the slab, and behind the conduits.
    web((3.02, H-.004, BEAMS[1]-.052), (3.40, H-.006, BEAMS[1]-.058), (3.05, H-.150, BEAMS[1]-.052), "web_b", 490)
    web((W+.004, H-.004, 5.44), (W+.006, 2.60, 5.40), (1.10, RAIL+.03, 5.70), "web_a", 491)
    web((W+.004, H-.004, 7.24+.054), (W+.005, 2.58, 7.32), (1.40, H-.12, 7.295), "web_a", 492)
    # Where the rack stands off the wall, and at the end of the hood.
    web((3.62, 1.02, S-.004), (3.60, .73, S-.006), (3.80, 1.10, S-.004), "web_b", 493)
    web((4.050, 2.284, 6.965), (E-.40, 2.52, 7.02), (4.070, 2.170, 6.975), "web_a", 494)


def pencils():
    """Whoever pulled a cable wrote its pairs on the wall beside it."""
    fx = Fixture("pencils")
    for name, side, at, y, w, lean in (("pencil_a", "west", 4.990, 1.7100, .150, 3), ("pencil_c", "west", 4.7600, 2.4900, .150, -4), ("pencil_e", "west", 4.5450, 1.4800, .120, 2),
                                       ("pencil_b", "north", 2.1500, 1.6900, .150, -3), ("pencil_d", "south", 3.9800, 1.8200, .190, 5), ("pencil_f", "east", 4.8100, 1.7400, .180, -2)):
        h = w*CELLS[name][3]/CELLS[name][2]
        m = card(name, w, h).turn("z", lean).move(0, y, .0012)
        yaw, x, z = {"west": (90, W, at), "north": (0, at, N), "south": (180, at, S), "east": (-90, E, at)}[side]
        fx.add("cobweb", m.turn("y", yaw).move(x, 0, z))


def traces():
    """What hung here before, and what was pushed along the walls since."""
    fx = Fixture("traces")
    yaws = {"west": (90, W, None), "north": (0, None, N), "south": (180, None, S), "east": (-90, E, None)}

    def put(name, side, at, y, w, lean=0., off=.0011):
        h = w*CELLS[name][3]/CELLS[name][2]
        yaw, x, z = yaws[side]
        # A hole hangs by its bore, which is a little way down its cell.
        drop = h*(.5-27/CELLS[name][3]) if name.startswith("hole") else 0.
        m = card(name, w, h).move(0, -drop, 0).turn("z", lean).move(0, y, off)
        fx.add("cobweb", m.turn("y", yaw).move(at if x is None else x, 0, at if z is None else z))
    # A clock and a cabinet on the wall behind the door, a notice beside them.
    put("hole_a", "west", 7.012, 1.9320, .040); put("plug_a", "west", 7.418, 1.9270, .025)
    put("hole_b", "west", 7.020, 1.3410, .036, -4); put("plug_b", "west", 7.424, 1.3360, .024, 40)
    put("tape", "west", 6.700, 1.6180, .127, 0)
    # An older board over the console, taken down in one piece.
    put("hole_b", "north", 1.3420, 2.0830, .038); put("hole_a", "north", 2.6600, 2.0790, .040, 2); put("plug_a", "north", 2.6620, 1.5250, .025, 70); put("plug_b", "north", 1.3400, 1.5330, .024)
    put("tape", "north", 2.4100, 1.7700, .127, 184)
    # Left of the terminal frames and in the corner beside the board.
    put("hole_a", "south", 1.6900, 1.7450, .038, -2); put("hole_b", "south", 2.1500, 1.7420, .040); put("plug_b", "south", 1.9200, 2.2130, .025, 20)
    put("hole_b", "east", 7.3300, 1.8800, .038); put("plug_a", "east", 7.6700, 1.8760, .025, 130)
    put("hole_a", "west", 4.3300, 1.8240, .038, 3)
    # Trolleys, batteries and boots along the gloss.
    put("scuff_a", "west", 6.5700, .6700, .46, 0); put("scuff_b", "west", 7.2100, .5600, .52, 3); put("scuff_b", "west", 4.8700, .6300, .40, 182)
    put("scuff_a", "south", 1.5200, .6100, .50, -3); put("scuff_b", "south", 2.0600, .7100, .44, 181); put("scuff_a", "north", 3.0200, .6200, .34, 2)
    put("scuff_a", "south", 2.2600, 1.0900, .36, 178); put("scuff_b", "west", 7.6000, 1.0200, .34, 176)
    # Shoes against the doors of the spillway console, and a trolley along the side of the meter cabinet.
    for x, y, w, lean in ((1.6200, .1820, .11, 3), (1.8660, .1690, .10, 184), (2.1240, .2400, .12, -9), (2.4940, .1700, .10, 172), (2.7530, .2300, .11, 6)):
        fx.add("cobweb", card("heels", w, w*1.077).turn("z", lean).move(x, y, 4.8118))
    fx.add("cobweb", card("knock", .2700, .0722).turn("z", 1.5).turn("y", -90).move(3.3790, .8300, 4.3150))


def flies():
    """They come to the lamps and stay."""
    fx = Fixture("flies")
    rng = np.random.default_rng(491)

    def fly(x, y, z, size=.0032):
        body = lathe([(0, -1.), (.42, -.35, 0), (.34, .5, 0), (0, 1.)], 5, 0., axis="x")
        body = Mesh(body.p*size, body.n, body.t, 1.)
        fx.add("seal", body.turn("y", rng.uniform(0, 360)).move(x, y+.0011, z).shade(.8))
    for _ in range(9): fly(rng.uniform(1.9, 3.4), .0005, rng.uniform(4.95, 5.5) if rng.random() < .4 else rng.uniform(5.62, 6.3))
    for _ in range(7): fly(W+.03+abs(rng.normal(0, .05)), .001, rng.uniform(4.25, 4.9))
    for _ in range(6): fly(rng.uniform(3.4, 4.0), .0082, rng.uniform(5.2, 6.9))


def sheltered(walls, reach=.11):
    """Shelter of everything, as in hall_set.py. A corner of a wide sheet that lies
    behind a handle or a hood sees nothing else, and its dark would run over the
    whole of the mesh cell. It takes the tone of the corners round it."""
    parts = [m for fx in shop.fixtures.values() for some in fx.parts.values() for m in some]
    before = [np.maximum(np.asarray(m.tone, float).mean(1), 1e-6) for m in parts]
    shop.shelter(reach=reach, walls=walls)
    for m, own in zip(parts, before):
        share = m.tone.mean(1)/own
        ends = np.concatenate([m.t[:, [0, 1]], m.t[:, [1, 2]], m.t[:, [2, 0]]])
        ends = np.concatenate([ends, ends[:, ::-1]])
        long = np.linalg.norm(m.p[ends[:, 0]]-m.p[ends[:, 1]], axis=1)
        count = np.maximum(np.bincount(ends[:, 0], minlength=len(m.p)), 1)
        behind = (share < .54) & (np.bincount(ends[:, 0], long, len(m.p))/count > .020)
        if not behind.any(): continue
        fair, known = share.copy(), ~behind
        for _ in range(12):
            near = known[ends[:, 1]]/np.maximum(long, 1e-4)
            much = np.bincount(ends[:, 0], near, len(m.p))
            mean = np.bincount(ends[:, 0], near*fair[ends[:, 1]], len(m.p))/np.maximum(much, 1e-9)
            new = ~known & (much > 0)
            if not new.any(): break
            fair[new] = mean[new]
            known = known | new
        m.tone = m.tone*(fair/np.maximum(share, 1e-6))[:, None]


# Where a head, the flashlight or the camera in the hall can be: x, y and z.
STANDS = ((1.08, 4.42), (.72, 1.86), (4.12, 7.92)), ((-.89, 1.08), (.72, 2.76), (4.00, 7.96))
# The part of the floor that is free, away from the door leaf.
FREE = (1.30, 4.20), (4.95, 7.30)
# Keys, counters and plugs move, and the light is traced from the lamps: they stay whole.
WHOLE = {"board", "plug", "jewel", "striplight", "hood", "emergency", "door"}
# Paper and dirt are drawn from both sides, and what lies behind them shows through.
SHEER = {"prints", "cobweb"}


def in_sight(walls, rounds=5000):
    """Leave out what nobody ever sees and no lamp falls on: backs against the wall,
    undersides, whatever is shut in. From every triangle lines go out at random to
    where an eye or a lamp can be, until one of them gets through.
    A face that is only ever seen from behind is a hole in the picture and is named."""
    import mitsuba as mi
    import drjit as dr
    mi.set_variant("llvm_ad_rgb")
    rng = np.random.default_rng(1400)
    items = [(name, stock, m) for name, fx in shop.fixtures.items() for stock, parts in fx.parts.items() for m in parts]
    P, T, base = [], [], 0
    for m in [m for _, stock, m in items if stock not in SHEER | {"glow"}]+walls:
        P.append(m.p); T.append(m.t+base); base += len(m.p)
    P, T = np.concatenate(P), np.concatenate(T)
    mesh = mi.Mesh("room", len(P), len(T))
    params = mi.traverse(mesh)
    params["vertex_positions"] = P.astype("f4").ravel()
    params["faces"] = T.astype("u4").ravel()
    params.update()
    scene = mi.load_dict({"type": "scene", "room": mesh})
    lamps = np.concatenate([m.p for _, stock, m in items if stock == "glow"])
    corner = np.concatenate([m.p[m.t] for _, _, m in items])
    way = np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0])
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-12)
    both = np.concatenate([np.full(len(m.t), stock in SHEER) for _, stock, m in items])
    seen = np.concatenate([np.full(len(m.t), name in WHOLE) for name, _, m in items])
    behind = np.zeros((2, len(seen)))
    done = 0
    while done < rounds and not seen.all():
        left = np.flatnonzero(~seen)
        lines = min(max(1, 1500000//len(left)), rounds-done); done += lines
        who = np.repeat(left, lines)
        u, v = np.sqrt(rng.random(len(who)))[:, None], rng.random(len(who))[:, None]
        at = corner[who, 0]*(1-u)+corner[who, 1]*u*(1-v)+corner[who, 2]*u*v
        low, high = np.array(STANDS)[rng.integers(0, 2, len(who))].transpose(2, 0, 1)
        to = low+(high-low)*rng.random((len(who), 3))
        lit = rng.random(len(who)) < .25
        to[lit] = lamps[rng.integers(0, len(lamps), lit.sum())]
        ray = to-at
        far = np.linalg.norm(ray, axis=1)
        ray /= far[:, None]
        side = np.einsum("ij,ij->i", ray, way[who])
        side = np.where(both[who], 1., np.where(abs(side) > .002, np.sign(side), 0.))
        inside = ~lit & (to[:, 0] > FREE[0][0]) & (to[:, 0] < FREE[0][1]) & (to[:, 2] > FREE[1][0]) & (to[:, 2] < FREE[1][1])
        fair = (side > 0) | (side < 0) & inside
        who, at, ray, far, side = who[fair], at[fair]+np.where(both[who, None], ray, side[:, None]*way[who])[fair]*.0004, ray[fair], far[fair], side[fair]
        clear = ~np.array(scene.ray_test(mi.Ray3f(mi.Point3f(at.T.astype("f4")), mi.Vector3f(ray.T.astype("f4")), mi.Float(far.astype("f4")*.999), 0., mi.Color0f())))
        seen[who[clear & (side > 0)]] = True
        for k, some in enumerate((side < 0, clear & (side < 0))): behind[k] += np.bincount(who[some], minlength=len(seen))
    size = np.linalg.norm(np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0]), axis=1)/2
    shown = size*behind[1]/np.maximum(behind[0], 1)*~seen*1e4
    start = 0
    for name, stock, m in items:
        span = slice(start, start+len(m.t)); start = span.stop
        keep, turned = seen[span], way[span]
        if shown[span].sum() > 5.: print(f"{name}: {shown[span].sum():.0f} cm2 of {stock} round {m.p.mean(0).round(2).tolist()} show their back")
        if keep.all(): continue
        # A gap in a smooth surface is one the lines have missed.
        _, weld = np.unique(np.round(m.p, 5), axis=0, return_inverse=True)
        edge = np.sort(weld.reshape(-1)[m.t][:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2), 1)
        _, key = np.unique(edge, axis=0, return_inverse=True)
        owner = np.repeat(np.arange(len(m.t)), 3)
        order = np.argsort(key.reshape(-1), kind="stable")
        a, b = order[:-1], order[1:]
        same = key.reshape(-1)[a] == key.reshape(-1)[b]
        a, b = owner[a[same]], owner[b[same]]
        level = np.einsum("ij,ij->i", turned[a], turned[b]) > .77
        round_ = np.bincount(a[level], keep[b[level]], len(m.t))+np.bincount(b[level], keep[a[level]], len(m.t))
        keep = keep | (round_ >= 2)
        used, m.t = np.unique(m.t[keep], return_inverse=True)[0], m.t[keep]
        new = np.zeros(len(m.p), int); new[used] = np.arange(len(used))
        m.t = new[m.t]
        m.p, m.n, m.e, m.uv, m.tone = m.p[used], m.n[used], m.e[used], m.uv[used], m.tone[used]
    for fx in shop.fixtures.values():
        fx.parts = {k: some for k, v in fx.parts.items() if (some := [m for m in v if len(m.t)])}


def build():
    from wing_gear import GEAR
    for make in (shell, skirting, frame, door, stop, casing, beams, services, switch, ladder, striplight, hood, emergency, mats, webs, pencils, traces, flies, *GEAR): make()
    flat = {"blocks", "lino", "slab", "cobweb", "glow", "board", "drums", "jewel"}
    keep = {name: {k: fx.parts.pop(k) for k in list(fx.parts) if k in flat} for name, fx in shop.fixtures.items()}
    walls = [box(.10, 3., 3.9, .001).move(E+.05, 1.45, 6.06), box(3.8, 3., .10, .001).move(2.9, 1.45, N-.05), box(3.8, 3., .10, .001).move(2.9, 1.45, S+.05),
             box(3.9, .10, 3.9, .001).move(2.88, -.05, 6.06), box(3.9, .10, 3.9, .001).move(2.88, H+.05, 6.06),
             box(.10, 3., .9, .001).move(W-.05, 1.45, 4.7), box(.10, 3., 1.8, .001).move(W-.05, 1.45, 7.03), box(.10, .65, 1., .001).move(W-.05, 2.53, MIDDLE)]
    sheltered(walls)
    for name, parts in keep.items(): shop.fixtures[name].parts.update(parts)
    # Everything stands where it was built, so the scene has no poses in it.
    for fx in shop.fixtures.values():
        fx.parts = {k: [fx.world(m) for m in v] for k, v in fx.parts.items()}
        fx.at, fx.yaw = (0, 0, 0), 0.
    if "whole" not in sys.argv: in_sight(walls)
    shop.export(OUT, "tools/station/wing_set.py")


if __name__ == "__main__":
    build()
