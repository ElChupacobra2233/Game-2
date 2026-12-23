"""Equipment of the line room, in metres: the rack that holds the tie-line board,
the meter cabinet, the battery and the terminal frames, and what people left.

wing_set.py builds these fixtures together with the shell. Each one is modelled
in a frame of its own with +Z towards the room. The boxes that a hand or a shoe
can meet are set by world/line_room.gd and have not moved.
"""
from math import pi, sin, cos

import numpy as np

import wing_board as art
import wing_plan as plan
from hall_set import Fixture, fix, gleam, rubs
from hall_shapes import Mesh, box, bump, curve, dirt, join, lathe, lumps, mitred, plate, rounded, run, sheet, smooth, strip, tube
from wing_set import BED, RAILS, card, conduit, face, lace, slack

BENCH = .7885			# Top of the oak shelf.
FRONT = .4265			# Its front edge, from the east wall.
BOARD = (1.46, .284)	# Middle of the board, and where its frame of reference stands.


def post(outline, y0, y1, r=.0012, seg=1, ticks=(), caps="both", inner=.005):
    """Rolled section that stands upright. The outline is given as (x, z)."""
    return run([(z, -x) for x, z, *_ in outline], y0, y1, r, seg, True, ticks, caps, inner).turn("z", 90)


def outwards(m):
    """The kit reads the outer side of a turned piece off its outline. A waisted one
    fools it, and what faces inwards is not drawn. This turns such a piece round."""
    return Mesh(m.p, -m.n, m.t, m.e, m.uv, m.tone)


def disc(r, x, y, z, n=6):
    """A dark hole seen from the front."""
    a = np.arange(n)*2*pi/n
    p = np.stack([x+r*np.cos(a), y+r*np.sin(a), np.full(n, z)], 1)
    return Mesh(p, np.tile([0, 0, 1.], (n, 1)), [(0, k, k+1) for k in range(1, n-1)])


def slit(w, h, x, y, z):
    """The dark under a pressed hood."""
    return Mesh([[x-w/2, y-h/2, z], [x+w/2, y-h/2, z], [x+w/2, y+h/2, z], [x-w/2, y+h/2, z]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)])


def nut(r, h, n=6, turn=0.):
    """Bolt head or nut on its washer, facing +Z."""
    cap = lathe([(r, 0, 0), (r, h*.86, 0), (r*.84, h, 0), (0, h)], n, 0., axis="z").kept(.2).turn("z", turn)
    return lathe([(r*1.5, 0, 0), (r*1.5, .0010, 0), (r*.9, .0010)], 8, 0., axis="z").kept(.4)+cap.move(0, 0, .0010)


def stud(r, h, n=7):
    """Rivet, or the head of a small screw."""
    return lathe([(r, 0, 0), (r*.82, h*.7, 0), (0, h)], n, 0., axis="z").kept(.25)


def dome(r, h, n=8, rings=2):
    """Head of a screw or a nail as part of a ball, so that a lamp finds a place in it."""
    ball = (r*r+h*h)/(2*h)
    parts, rows, normals = [], [], []
    a = np.arange(n+1)*2*pi/n
    for k in range(rings, 0, -1):
        far = r*k/rings
        up = np.sqrt(ball**2-far**2)
        rows.append(np.stack([far*np.cos(a), far*np.sin(a), 0*a+up-ball+h], 1)); normals.append(np.stack([far*np.cos(a), far*np.sin(a), 0*a+up], 1)/ball)
    parts.append(strip(np.array(rows), np.array(normals), .5))
    top = np.vstack([rows[-1][:-1], [0, 0, h]])
    parts.append(Mesh(top, np.vstack([normals[-1][:-1], [0, 0, 1.]]), [(k, (k+1) % n, n) for k in range(n)], .5))
    return join(parts)


def slot(r, z, turn):
    """The cut of a screw head."""
    return slit(r*1.8, r*.34, 0, 0, 0).turn("z", turn).move(0, 0, z)


def hoop(c, r, wide=.0009, way="y", span=(0, 2*pi), n=8):
    """Twine or wire once round something, seen from outside."""
    a = np.linspace(*span, n+1)
    out = np.stack([np.cos(a), 0*a, np.sin(a)], 1)
    rows = np.stack([out*(r+wide)+[0, -wide, 0], out*(r+wide)+[0, wide, 0]])
    normal = np.stack([out-[0, .6, 0], out+[0, .6, 0]])
    m = strip(rows, normal/np.linalg.norm(normal, axis=2, keepdims=True), .8)
    if way == "x": m = m.turn("z", 90)
    return m.move(*c)


def decal(name, w, h, lean=0., **kw):
    return card(name, w, h, **kw).turn("z", lean)


def flat(mesh):
    """Lay a print that faces +Z on its back."""
    return mesh.turn("x", -90)


def wander(points, seed, much, count=4):
    """Smooth line through points, shaken a little."""
    f = lumps(seed, .30)
    p = curve(points, count)
    return p+much*np.stack([f(p), f(p+3.), f(p+7.)], 1)


# --- Rack and kick panels -----------------------------------------------

def rack():
    fx = Fixture("rack", (plan.EAST, 0, 6.010), -90)
    ticks = np.arange(.12, 2.38, .32)
    for s in (-1, 1):
        line = [(1.1240, .3450), (1.2170, .3450), (1.2170, .0220), (1.1500, .0220), (1.1500, .0100), (1.2290, .0100), (1.2290, .3560), (1.1240, .3560)]
        body = post([(s*x, z) for x, z in line], .0010, 2.3820, .0030, 1, ticks, inner=.006)
        fx.add("rack", rubs(body, 611+s, .17).shade(dirt(612+s, .30, .34, .42, .02)))
        # Tapped every inch and three quarters for whatever is hung in it next.
        for k in range(52): fx.add("void", disc(.0043, s*1.1760, .0560+.04445*k, .3563))
        for y in (.1560, .6900, .8420, 1.1600, 1.7600, 2.0800, 2.1980): fx.add("steel", nut(.0078, .0062, 6, 700*y).move(s*1.1760, .0560+.04445*round((y-.056)/.04445), .3560))
        fx.add("rack", box(.1500, .0140, .3700, .0020).move(s*1.1760, .0070, .1850).shade(.8))
        for x in (-.052, .052): fx.add("steel", nut(.0095, .0080).turn("x", -90).move(s*1.1760+x, .0140, .3420))
    # Head and foot between the uprights, and the dark inside.
    head = [(.0070, 2.1280), (.3180, 2.1280), (.3180, 2.2660), (.3080, 2.2660), (.3080, 2.1380), (.0070, 2.1380)]
    fx.add("rack", rubs(run(head, -1.1500, 1.1500, .0026, 1, True, np.linspace(-1., 1., 9)), 615, .20).shade(dirt(616, .3, .3)))
    fx.add("rack", run([(.2960, .0010), (.3120, .0010), (.3120, .1300), (.2960, .1300)], -1.1230, 1.1230, .0024, 1, True, np.linspace(-1., 1., 9)).shade(dirt(617, .2, .4, .16, .0)).shade(.72))
    fx.add("void", box(2.2400, .6000, .0040, .0010).move(0, .4300, .2920))
    fx.add("void", box(2.2400, 1.3800, .0040, .0010).move(0, 1.4500, .1500))
    kick(fx)
    shelf(fx)
    surround(fx)
    heads(fx)


def kick(fx):
    """Four doors on quarter-turn catches. Shoes have been against them for a third of a century."""
    hood = [(0, .0135), (.0066, .0112), (.0098, .0064), (.0086, .0012, .0010), (.0068, .0008), (0, .0060)]
    for i in range(4):
        w, h = .5480, .5480
        wave = lumps(630+i, .33)
        dents = [((-.17, -.19, 0), .045, .0040), ((.09, -.23, 0), .030, .0032)] if i in (0, 2) else [((.21, -.16, 0), .040, .0036)]

        def press(p, wave=wave, dents=dents):
            q = p.copy()
            q[:, 2] += (.0011*wave(p)-sum(d*bump(p*[1, 1, 0], at, r) for at, r, d in dents))*(p[:, 2] > 0)
            return q
        panel = box(w, h, .0160, .0040, 1, (7, 7, 0), .0060, "Z").warp(press)
        # The toe caps have polished the lower third down to the primer.
        worn = lumps(640+i, .13)
        panel.e = panel.e*(1-.50*smooth(-.10, -.25, panel.p[:, 1])*smooth(-.1, .8, worn(panel.p)))
        parts = [("kick", rubs(panel, 634+i, .2).shade(dirt(636+i, .33, .24, -.10, -.27)))]
        for col in (-1, 1):
            for k in range(9):
                y = -.2060+.0290*k
                parts.append(("kick", run(hood, -.0900, .0900, .0008, 1, inner=.003, caps="").move(col*.1130, y, .0074).shade(.86)))
                parts.append(("void", slit(.1780, .0062, col*.1130, y+.0002, .0086)))
        parts.append(("prints", card(f"kick_{i}", .2050, .0460).move(0, .1470, .0118)))
        parts.append(("bakelite", plate(rounded(.2070, .0480, .0016, 1), .0030, .0008).move(0, .1470, .0082)))
        for x in (-.0831, .0831): parts += [("steel", stud(.0040, .0014, 8).move(x, .1470, .0118)), ("seal", slot(.0038, .0014, 700*x+130*i).move(x, .1470, .0118))]
        for x, y in ((-.2350, .2350), (.2350, .2350), (-.2350, -.2350), (.2350, -.2350)):
            if (i, x > 0, y > 0) == (2, True, False): parts.append(("void", disc(.0085, x, y, .0084, 8))); continue
            parts += [("tin", lathe([(.0165, 0, 0), (.0160, .0016, 0), (.0118, .0020, 0), (.0106, .0062, 0), (0, .0066)], 9, 0., axis="z").kept(.35).move(x, y, .0078)), ("seal", slot(.0105, .0146, 90*(i*7 % 5)+40*x).move(x, y, 0))]
        lean, out, drop = ((.10, .0010, 0), (-.22, .0004, -.0015), (.16, .0052, -.0022), (0, 0, .0010))[i]
        for stock, m in parts:
            fx.add(stock, m.turn("z", lean).turn("x", .5 if i == 2 else 0, (0, .25, 0)).move(-.8370+i*.5580, .4120+drop, .3180+out))
    for name, x, y, w, lean in (("scuff_a", -.62, .215, .40, 2), ("scuff_b", -.20, .235, .42, -3), ("scuff_b", .30, .205, .38, 182), ("scuff_a", .86, .240, .36, -2)):
        fx.add("cobweb", decal(name, w, w*.45, lean).move(x, y, .3292))
    # Rubber where the hoods leave room for a shoe, and all along the foot.
    for x, y, z, w, lean in ((-1.075, .245, .3292, .13, 8), (-.560, .176, .3292, .10, -4), (-.310, .285, .3292, .11, 171), (.215, .172, .3292, .09, 186), (.525, .240, .3292, .13, -12), (1.075, .190, .3292, .12, 5),
                             (-.900, .070, .3148, .11, 176), (-.420, .062, .3148, .12, 4), (.120, .070, .3148, .11, -7), (.640, .064, .3148, .12, 183), (.980, .070, .3148, .10, 2)):
        fx.add("cobweb", decal("heels", w, w*1.077, lean).move(x, y, z))


def shelf(fx):
    """The oak shelf, and what has been put down on it."""
    line = [(.0060, .7315), (FRONT-.004, .7315, .0050), (FRONT, .7400, .0050), (FRONT, BENCH-.0070, .0070), (FRONT-.0070, BENCH, .0070), (.0060, BENCH)]
    fine = lumps(651, .21)
    top = run(line, -1.2060, 1.2060, .0040, 1, True, np.linspace(-1.1, 1.1, 15), inner=.010)
    # A groove down the front edge, worn round where forearms lie.
    fx.add("oak", top.warp(lambda p: p-np.stack([0*p[:, 0], .0014*smooth(.36, FRONT, p[:, 2])*(1+fine(p))*(p[:, 1] > .77), 0*p[:, 0]], 1)).shade(dirt(652, .3, .16)))
    up = BENCH+.0006
    for name, x, z, w, h, lean in (("ring_a", .742, .366, .092, .092, 20), ("ring_b", -.236, .372, .094, .094, 140), ("ring_a", -.170, .358, .090, .090, 250),
                                   ("burn_a", .905, .4020, .058, .0255, 68), ("burn_b", .180, .4060, .052, .0230, -80), ("burn_a", -.560, .3990, .050, .0220, 97)):
        fx.add("cobweb", flat(decal(name, w, h, lean)).move(x, up, z))
    # A carpenter's pencil, sharpened with a knife.
    a = np.arange(9)*2*pi/8
    pencil = tube([(-.0760, 0, 0), (.0560, 0, 0)], .0046, .0034, 6, up=(0, 1, 0), e=.45).shade([.62, .42, .13])
    tip = lathe([(.0040, 0), (.0030, .0080), (.0013, .0170), (0, .0205)], 8, 0., axis="x")
    lay = lambda m: m.turn("y", 17).move(.505, BENCH+.0036, .377)
    fx.add("stick", lay(pencil), lay(tip.move(.0560, 0, 0).shade([.66, .52, .34])))
    fx.add("void", lay(lathe([(.0015, 0), (0, .0042)], 6, 0., axis="x").move(.0726, 0, 0)))
    rng = np.random.default_rng(655)
    for _ in range(26):
        x, z = rng.normal(.62, .085), rng.uniform(.330, .418)
        r = rng.uniform(.0008, .0021)
        fx.add("salt", lathe([(0, 0), (r, r*.5, 0), (0, r*rng.uniform(.8, 1.4))], 5, 0.).turn("y", rng.uniform(0, 90)).move(x, BENCH, z).shade(np.array([.86, .70, .48])*rng.uniform(.55, .95)))
    # The wiring sheet, rolled up again after the last look at it.
    roll(fx, lambda m: m.turn("y", -2.5).move(-.800, BENCH+.0215, .372), .5600, .0205)


def roll(fx, lay, long, r):
    """A print rolled loosely, its outer leaf standing off, held by a band."""
    turns, n = 2.3, 30
    end = 4.32*pi		# The edge of the sheet lies on top, a little to the front.
    a = np.linspace(end-2*turns*pi, end, n)
    far = r*(.66+.34*np.linspace(0, 1, n))
    far[-6:] += np.array([.0001, .0003, .0007, .0013, .0021, .0031])
    rows = []
    for x, flat_, slack in ((-.5, .05, .06), (-.42, .03, .03), (-.22, .0, .0), (.0, .05, -.02), (.09, .10, -.05), (.2, .02, .0), (.43, .03, .04), (.5, .07, .09)):
        q = far*(1+slack)
        rows.append(np.column_stack([np.full(n, x*long), q*np.cos(a)*(1-flat_), q*np.sin(a)*(1+.6*flat_)]))
    normal = np.broadcast_to(np.column_stack([0*a, np.cos(a), np.sin(a)]), (len(rows), n, 3))
    outer = strip(np.array(rows), normal, .9)
    x0, y0, w, h = face("drawing")
    round_ = np.clip((end-np.tile(a, len(rows)))/(2*pi), 0, 1)
    outer.uv = np.stack([x0+w*(outer.p[:, 0]/long+.5), y0+h*(.01+.98*round_)], 1)
    fx.add("prints", lay(outer), lay(Mesh(outer.p*[1, .985, .985], -outer.n, outer.t, .9, outer.uv, outer.tone*.5)))
    for s in (-1, 1): fx.add("void", lay(disc(r*.70, 0, 0, 0, 10).turn("y", 90*s).move(s*(long/2-.0140), 0, 0)))
    band = np.linspace(0, 2*pi, 15)[:-1]
    fx.add("rubber", lay(tube(np.stack([.06+.004*np.sin(band), (r+.0020)*np.cos(band), (r+.0020)*np.sin(band)], 1), .0009, .0014, 4, True)).shade([1.9, 1.3, .9]))


def surround(fx):
    """Oak round the board, mitred, glued and pinned in the county shop."""
    y, z = BOARD
    profile = [(0, -.0200), (0, .0140, .0020), (.0070, .0190, .0020), (.0090, .0310, .0030), (.0160, .0400, .0060), (.0290, .0450, .0060), (.0500, .0480, .0050), (.0590, .0400, .0050), (.0590, -.0900)]
    corners = [(-1.0605, -.6025), (1.0605, -.6025), (1.0605, .6025), (-1.0605, .6025)]
    fx.add("oak", mitred(profile, corners, True, .0026, 1, .008, joint=.0002, cuts=6).move(0, y, z).shade(dirt(661, .35, .22)))
    # A card on a string from the bolt beside it. The last man wrote it up in November.
    tie = [(1.1880, 1.5020, .3650), (1.1860, 1.4700, .3625), (1.1845, 1.4400, .3605)]
    fx.add("twine", tube(tie, .0009, n=4, e=.8), tube([(1.1920, 1.5020, .3650), (1.1890, 1.4700, .3620), (1.1850, 1.4400, .3605)], .0009, n=4, e=.8))
    fx.add("prints", card("check", .0760, .1436, .0026, True, 5).turn("z", 2.2).turn("y", -4).move(1.1850, 1.3730, .3622))


def heads(fx):
    """Cables come down over the head of the rack, are clamped there and go in behind."""
    rng = np.random.default_rng(671)
    fx.add("steel", run([(.3180, 2.2350), (.3230, 2.2350), (.3230, 2.2600), (.3180, 2.2600)], -1.1000, 1.1000, .0012, 1, True).kept(.3).shade(dirt(672, .1, .4)))
    x0 = RAILS[0]
    for k, (z, stock, r) in enumerate(((5.05, "lead", .0088), (5.32, "cloth", .0074), (5.71, "lead", .0088), (6.02, "pvc", .0060), (6.33, "cloth", .0074), (6.71, "lead", .0100), (6.96, "ivory", .0052))):
        n = 3 if stock in ("lead", "cloth") else 2
        for j in range(n):
            o = (j-1)*2.1*r
            top = BED-slack(z)+.030+.004*j-.170
            x = z-6.010
            way = [(x+o*.8, float(top), plan.EAST-x0-.340), (x+o*.8, float(top)-.040, .3270), (x+o, 2.2800, .2960), (x+o, 2.2100, .2500), (x+o*.9+rng.uniform(-.01, .01), 2.0800, .2300)]
            fx.add(stock, tube(curve(way, 2), r, n=6, e=1.).shade(rng.uniform(.75, 1.)))
        lace(fx, np.array([z-6.010-.2*r, 2.3180, .3290]), 2.6*r, rng, (0, 1, 0))
    for x in (-1.04, -.78, -.42, .15, .50, .84, 1.04): fx.add("steel", nut(.0062, .0050, 6, 300*x).move(x, 2.2475, .3230))


# --- Meter cabinet ------------------------------------------------------

def meters():
    """Three-door cabinet of welded sheet. Two meters look out of the top door."""
    fx = Fixture("meters", (3.803, 0, 4.170))
    w, h, d = .8420, 1.9540, .3000
    wave, rubbed = lumps(701, .52), lumps(702, .16)

    def beaten(p):
        q = p.copy()
        side = smooth(0, .08, d/2-abs(p[:, 2]))*smooth(0, .12, h/2-abs(p[:, 1]))
        q[:, 0] += np.sign(p[:, 0])*(.0016*wave(p)*side-.0046*bump(p, (-w/2, -.52, .06), .07)-.0030*bump(p, (-w/2, .10, -.04), .10)-.0034*bump(p, (w/2, -.30, .05), .06))
        return q
    body = box(w, h, d, .0060, 1, ([-.36, .36], 11, 3), .0070, "Z").warp(beaten)
    # Trolleys and hips have worn its corners.
    knees = smooth(.02, .14, body.p[:, 2]+.05*rubbed(body.p))*smooth(-.80, -.45, body.p[:, 1])*smooth(.35, .05, body.p[:, 1])
    body.e = body.e*(1-.55*knees*smooth(-.2, .8, rubbed(body.p+5.)))
    fx.add("cabinet", body.move(0, .0150+h/2, .1500).shade(dirt(703, .36, .30, .40, .02)))
    fx.add("rack", box(w-.05, .0200, d-.04, .0020).move(0, .0100, .1500).shade(.5))
    hood = [(0, .0150), (.0060, .0126), (.0092, .0070), (.0080, .0014, .0010), (.0064, .0010), (0, .0066)]
    for i in range(3):
        a, b, y = .7900, .5300, .4330+i*.5590
        ripple = lumps(710+i, .35)
        ding = [((.24, -.12, 0), .05, .0038), ((-.30, .18, 0), .03, .0026), ((.05, -.20, 0), .045, .0030)][i]

        def press(p, ripple=ripple, ding=ding):
            q = p.copy()
            q[:, 2] += (.0012*ripple(p)-ding[2]*bump(p*[1, 1, 0], ding[0], ding[1]))*(p[:, 2] > 0)
            return q
        leaf = box(a, b, .0190, .0046, 1, (8, 6, 0), .0060, "Z").warp(press)
        grip = .30*bump(leaf.p*[1, 1, 0], (-.30, -.03, 0), .12)
        leaf = Mesh(leaf.p, leaf.n, leaf.t, leaf.e*(1-1.4*grip), leaf.uv, leaf.tone)
        parts = [("cabinet", rubs(leaf, 713+i, .19).shade(dirt(716+i, .34, .24, -.12, -.27)))]
        at = .0098
        if i < 2:
            for k in range(8):
                v = -.1950+.0300*k
                parts += [("cabinet", run(hood, -.1500, .1500, .0008, 1, inner=.003, caps="").move(.1450, v, at-.0008).shade(.86)), ("void", slit(.2980, .0068, .1450, v+.0002, at+.0006))]
        else:
            # Window with a felt edge, and behind the glass the two meters.
            u0, v0, hw, hh = .1300, -.0620, .1560, .0860
            parts.append(("cabinet", mitred([(0, 0), (0, .0050, .0010), (.0040, .0066, .0012), (.0130, .0066, .0012), (.0170, 0)], [(u0-hw, v0-hh), (u0+hw, v0-hh), (u0+hw, v0+hh), (u0-hw, v0+hh)], r=.0010, cuts=2).move(0, 0, at-.0010).shade(.8)))
            parts.append(("enamel_black", plate(rounded(2*hw, 2*hh, .002, 1, u0, v0), .0008, .0002).move(0, 0, at-.0004)))
            for s, name in ((-1, "volts"), (1, "amps")):
                c = (u0+s*.0760, v0+.0060)
                parts.append(("bakelite", lathe([(.0610, 0, 0), (.0610, .0040, 0), (.0585, .0056, 0), (.0560, .0062, 0), (.0500, .0062, 0), (.0470, .0030, 0)], 22, 0., axis="z").move(*c, at)))
                parts.append(("prints", card(name, .0960, .0960).move(*c, at+.0032)))
        parts.append(("prints", card(f"door_{i}", .2100, .0500).turn("z", (.6, -.4, .2)[i]).move(.1270, .1360, at+.0014)))
        for x in (-.0838, .0838): parts += [("steel", stud(.0043, .0014, 8).move(.1270+x, .1360+x*sin((.6, -.4, .2)[i]*pi/180), at+.0016)), ("seal", slot(.0041, .0014, 800*x+170*i).move(.1270+x, .1360+x*sin((.6, -.4, .2)[i]*pi/180), at+.0016))]
        # T handle on a worn plate, and the keyhole that nobody has a key for.
        hx, hy = -.2850, -.0380
        parts.append(("steel", plate(rounded(.0520, .1240, .0060, 2), .0022, 0.).move(hx, hy, at).kept(.35).handled(.72)))
        parts.append(("tin", lathe([(.0110, 0, 0), (.0100, .0190, 0), (0, .0200)], 10, 0., axis="z").kept(.2).move(hx, hy+.0120, at+.0020)))
        lever = tube(curve([(-.0060, .0130, .0230), (0, 0, .0250), (.0010, -.0300, .0262), (.0040, -.0640, .0240)], 2), [.0074]*2+[.0078]*2+[.0070, .0062, .0050], .0052, 8, up=(0, 0, 1), power=.8, e=.45, caps=True)
        parts.append(("tin", gleam(lever.handled(.35), (0, .5, 1)).turn("z", (4, 0, -7)[i]).move(hx, hy+.0120, at)))
        parts.append(("void", disc(.0030, hx, hy-.0400, at+.0024, 8)))
        for q in (-.0480, .0520): parts += [("steel", stud(.0044, .0016).move(hx, hy+q, at+.0020)), ("seal", slot(.0040, .0014, 60*i+900*q).move(hx, hy+q, at+.0020))]
        parts.append(("cobweb", card("keyed", .1351, .2805).move(hx, hy-.0143, at+.0024)))
        if i == 1: parts.append(("cobweb", decal("knock", .4700, .1256, -1.2).move(-.1500, -.2020, at+.0026)))
        if i == 0: parts += [("cobweb", decal("heels", .1300, .1400, -6).move(-.3100, -.1900, at+.0026)), ("cobweb", decal("knock", .3000, .0802, 182).move(-.2100, .2050, at+.0024))]
        lean, out = ((.12, .0010), (-.20, .0040), (.05, 0))[i]
        for stock, m in parts: fx.add(stock, m.turn("z", lean).move(0, y, .3110+out))
        for v in (-.1900, .1900): fx.add("steel", lathe([(0, -.0316, 0), (.0056, -.0306, 0), (.0056, .0306, 0), (0, .0316, 0)], 8, 0.).kept(.35).move(.4010, y+v, .3140))
    # Its three pipes. Two go on through the slab.
    for i in range(3):
        x = -.3110+i*.2850
        fx.add("grille", tube([(x, 1.9660, .1280), (x, 2.2000, .1280), (x, 2.4400, .1280), (x, 2.6660, .1280)], .0380, n=16, e=.9).shade(dirt(721+i, .14, .34)))
        fx.add("zinc", lathe([(.0560, 0, 0), (.0560, .0080, 0), (.0480, .0100, 0), (.0480, .0260, 0), (.0380, .0300, 0)], 12, 0.).kept(.3).move(x, 1.9680, .1280).shade(.8))
        fx.add("grille", lathe([(.0380, -.0290, 0), (.0428, -.0282, 0), (.0432, -.0270, 0), (.0432, .0270, 0), (.0428, .0282, 0), (.0380, .0290, 0)], 16, 0.).kept(.25).move(x, 2.3300, .1280).shade(dirt(724+i, .06, .3)))
    lamp(fx)


def lamp(fx):
    """Hand lamp on a hook at the side of the cabinet, its flex wound round it."""
    side = lambda m: m.turn("y", -90).move(-.4210, 1.4700, .1500)
    add = lambda stock, *parts: fx.add(stock, *[side(m) for m in parts])
    hook = curve([(0, .0300, .0010), (0, .0260, .0140), (0, .0040, .0200), (0, -.0060, .0330), (0, .0040, .0440), (0, .0170, .0450)], 3)
    add("steel", tube(hook, .0030, n=6, e=.5, caps=True), plate(rounded(.0220, .0480, .003, 1), .0018, 0.).move(0, .0220, 0).kept(.4))
    # Handle down, cage up, hung by the ring of the cage.
    z = .0560
    grip = [(0, -.3560), (.0120, -.3560, .003), (.0165, -.3420, .004), (.0150, -.3000), (.0172, -.2600), (.0150, -.2300), (.0178, -.2080, .004), (.0178, -.1960, .002), (0, -.1960)]
    add("stick", lathe([(a, b, 0) for a, b, *_ in grip], 12, 0.).kept(.4).move(0, 0, z).shade([.34, .20, .10]).shade(dirt(731, .05, .4)))
    add("steel", lathe([(.0190, -.1980, 0), (.0215, -.1960, 0), (.0215, -.1760, 0), (.0150, -.1720, 0)], 12, 0.).kept(.3).move(0, 0, z))
    glass = [(.0110, -.1720), (.0130, -.1620, .008), (.0285, -.1300, .022), (.0300, -.1060, .022), (.0200, -.0800, .012), (0, -.0740)]
    add("bulb", lathe(glass, 20, .0060, 3).move(0, 0, z))
    for k in range(6):
        a = k*pi/3+.2
        wire = [(.0205*cos(a), -.1780, .0205*sin(a)), (.0400*cos(a), -.1500, .0400*sin(a)), (.0425*cos(a), -.1050, .0425*sin(a)), (.0330*cos(a), -.0560, .0330*sin(a)), (0, -.0330, 0)]
        add("steel", tube(curve(wire, 4), .0012, n=4, e=.5).move(0, 0, z))
    for y, r in ((-.1450, .0410), (-.1050, .0436), (-.0700, .0372)):
        a = np.linspace(0, 2*pi, 21)[:-1]
        add("steel", tube(np.stack([r*np.cos(a), 0*a+y, r*np.sin(a)], 1), .0012, n=4, closed=True, e=.5).move(0, 0, z))
    a = np.linspace(-.5*pi, 1.5*pi, 15)[:-1]
    add("steel", tube(np.stack([.0130*np.cos(a), -.0200+.0130*np.sin(a), 0*a], 1), .0016, n=5, closed=True, e=.5).move(0, 0, z-.0120))
    # Seven metres of rubber flex, thrown over the same hook by somebody on his way
    # out. No turn has the size of the last one, and they lie across each other.
    rng = np.random.default_rng(733)
    path = [(.0100, -.3580, z), (.0170, -.3850, z-.004), (.0400, -.3300, .046), (.0420, -.1700, .044)]
    order = (2, 0, 4, 1, 3)
    for k in range(5):
        wide, drop, lean, off = rng.uniform(.066, .112), rng.uniform(.330, .500), rng.normal(0, .034), .0120+.0078*order[k]
        for a in np.linspace(0, 2*pi, 13)[:-1]+.25:
            down = (1-cos(a))/2
            path.append((wide*sin(a)*(.42+.58*down)*(-1)**k+lean*down**1.5, -.0120+.003*k*(a < 1)-drop*down, off+.0050*sin(a+k)+.004*down))
    path += [(.0700, -.1900, .050), (.1060, -.3300, .046), (.1240, -.4700, .040), (.1200, -.5600, .034)]
    add("flex", tube(curve(path, 2), .0037, n=6, e=.9))
    plug_ = lathe([(.0110, 0, 0), (.0180, .0080, 0), (.0190, .0140, 0), (.0190, .0300, 0), (0, .0300, 0)], 12, 0.)
    add("flex", plug_.turn("x", 180).move(.1200, -.5600, .0340))
    for s in (-1, 1): add("brass", box(.0016, .0180, .0062, .0004).move(.1200+s*.0065, -.5980, .0340).kept(.3))


# --- Battery ------------------------------------------------------------

JAR = (.4130, .2560, .2930)


def battery():
    """Eight cells on two boards. Whoever built the stand gave it a third for bottles."""
    fx = Fixture("battery", (2.773, 0, 7.858), 180)
    rng = np.random.default_rng(801)
    for j in range(3):
        deep = .5760 if j < 2 else .2100
        y = .1270+.4070*j
        for k in range(4 if j < 2 else 2):
            # Boards, painted black against acid and eaten all the same.
            wide = deep/(4 if j < 2 else 2)
            z = .0020+(k+.5)*wide
            sag = lumps(810+5*j+k, .9)
            m = box(2.0790, .0300, wide-.0050, .0030, 1, (5, 0, 0), 1., "Y" if j == 0 else "").move(0, y, z)
            fx.add("shelf", rubs(m.warp(lambda p, sag=sag: p-np.stack([0*p[:, 0], .0040*np.cos(p[:, 0]*pi/2.08)+.0012*sag(p), 0*p[:, 0]], 1)), 820+5*j+k, .14).shade(dirt(830+5*j+k, .3, .40)))
        # Angle iron under the front and the back.
        for z, s in ((deep-.0030, -1), (.0050, 1)):
            iron = [(z, y-.0460), (z+s*.0050, y-.0460), (z+s*.0050, y-.0210), (z+s*.0400, y-.0210), (z+s*.0400, y-.0160), (z, y-.0160)]
            fx.add("rack", run([(*q[:2], 0) for q in iron], -1.0230, 1.0230, 0., 1, True, np.linspace(-.9, .9, 7)).shade(dirt(840+2*j+(s > 0), .2, .40)))
    for s in (-1, 1):
        for z, t, high in ((.5700, -1, .6050), (.0100, 1, 1.0560)):
            line = [(s*1.0390, z), (s*.9940, z), (s*.9940, z+t*.0050), (s*1.0340, z+t*.0050), (s*1.0340, z+t*.0450), (s*1.0390, z+t*.0450)]
            fx.add("rack", rubs(post([(*q, 0) for q in line], 0, high, 0., 1, np.arange(.12, high, .24)), 850+s+t, .12).shade(dirt(852+s, .25, .36, .30, .0)))
            for y in (.0930, .5000)+((.9070,) if t > 0 else ()): fx.add("steel", nut(.0070, .0055, 6, 40*y).turn("y", 0 if t < 0 else 180).move(s*1.0150, y, z+(.0006 if t < 0 else -.0006)).kept(.6))
    lid = lumps(861, .12)
    post_ = {}
    for j in range(2):
        for i in range(4):
            n = 4*j+i
            at = np.array([-.7240+i*.4840+rng.normal(0, .004), .1420+j*.4070, .3850+rng.normal(0, .004)])
            put = lambda stock, *ms, at=at, lean=rng.normal(0, .5): fx.add(stock, *[m.turn("y", lean).move(*at) for m in ms])
            jar(put, n, rng)
            for s in (-1, 1): post_[n, s] = at+[s*.1380, JAR[1]+.0590, -.0300]
    # Lead bars from plus to minus, and the two tiers joined at their ends.
    for j in range(2):
        for i in range(3):
            a, b = post_[4*j+i, 1], post_[4*j+i+1, -1]
            m = (a+b)/2
            path = curve([a+[-.0140, 0, 0], a+[.0180, .0010, 0], m+[0, .0070, 0], b+[-.0180, .0010, 0], b+[.0140, 0, 0]], 3)
            fx.add("strap_lead", ribbon_flat(path, .0300, .0052).shade(rng.uniform(.8, 1.05)))
    ends = curve([post_[3, 1], post_[3, 1]+[.0750, .0120, .0100], (.9550, .5800, .4600), (.9620, .7600, .4500), post_[7, 1]+[.0850, .0080, .0200], post_[7, 1]], 3)
    fx.add("cloth", tube(ends, .0092, n=6, e=1.).shade(.8))
    # Out to the wall: plus and minus, in cloth over lead, up behind the frames.
    for k, (n, s, x) in enumerate(((0, -1, -.9300), (4, -1, -.8800))):
        way = curve([post_[n, s], post_[n, s]+[-.0550, .0220, -.0200], (x, post_[n, s][1]+.0500, .2600), (x+.004, post_[n, s][1]+.0600, .1100), (x, .9500, -.0300), (x, 1.1300, -.0420)], 3)
        fx.add("cloth", tube(way, .0092, n=6, e=1.).shade((.95, .7)[k]))
    spill(fx, post_, rng)
    bottles(fx)
    pipes(fx)


def poured(w, d, y, seed):
    """Pitch in the joint between a case and its lid. It was poured hot from a ladle,
    so it stands up round and shining, wanders in width and lies over the rim where
    the ladle was tipped too far."""
    line = np.array(rounded(w-.0250, d-.0250, .0120, 2)+[(w/2-.0125, 0)])
    line = np.roll(line, 1, 0)
    ends = np.roll(line, -1, 0)
    path = np.concatenate([p+(q-p)*np.arange(m)[:, None]/m for p, q in zip(line, ends) for m in [max(1, int(np.linalg.norm(q-p)/.0150))]])
    way = np.roll(path, -1, 0)-np.roll(path, 1, 0)
    out = np.stack([way[:, 1], -way[:, 0]], 1)/np.linalg.norm(way, axis=1, keepdims=True)
    f, g, k = lumps(seed, .060), lumps(seed+1, .045), lumps(seed+2, .150)
    at = np.column_stack([path, 0*path[:, 0]])
    inner = .0062*(1+.30*f(at))
    outer = .0060*(1+.30*g(at))+.0062*smooth(.35, .95, k(at))
    high = .0034*(1+.35*f(at+5.))
    rows, normals = [], []
    for t in (1., .74, .30, -.25, -.74, -1.):
        half, base = (outer, .0224) if t > 0 else (inner, .0212)
        rise = np.sqrt(1-t*t)
        p = path+out*(t*half)[:, None]
        rows.append(np.column_stack([p[:, 0], y+(.0224+.0212)/2*(1-abs(t))+base*abs(t)+high*rise, -p[:, 1]]))
        n = np.column_stack([out[:, 0]*t/half, rise/high, -out[:, 1]*t/half])
        normals.append(n/np.linalg.norm(n, axis=1, keepdims=True))
    return strip(np.array(rows), np.array(normals), 1., closed=True)


def jar(put, n, rng):
    """One cell: a case of hard rubber with an open rim, the lid let into it, pitch in
    the joint, two posts and a vent."""
    w, h, d = JAR
    r, outline = .0120, []
    ribs, swell = 11, (0, .34, .86, 1., .86, .34)
    for side in range(4):
        long, half = (w, d) if side % 2 == 0 else (d, w)
        count = (ribs*6, 4, 3, 4)[side]
        for k in range(count):
            x, z = (k/count-.5)*(long-2*r), half/2+(.0038*swell[k % 6] if side == 0 else 0.)
            outline.append([(x, z), (z, -x), (-x, -z), (-z, x)][side])
    # Ribs only on the face that shows. They stop short of the rim and the foot.
    p = np.array(outline)
    plain = np.array([(np.clip(x, -w/2, w/2), min(z, d/2)) for x, z in p])
    levels = [(0, 0.), (.0160, 0.), (.0260, 1.), (h-.0620, 1.), (h-.0500, 0.), (h-.0300, 0.)]
    rows = np.array([np.column_stack([(plain+(p-plain)*k)[:, 0], np.full(len(p), y), (plain+(p-plain)*k)[:, 1]]) for y, k in levels])
    d0 = np.roll(rows, -1, 1)-np.roll(rows, 1, 1)
    normal = np.stack([-d0[..., 2], 0*d0[..., 0], d0[..., 0]], -1)
    normal *= np.sign((normal*rows).sum(-1, keepdims=True))+1e-9
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    edge = np.where((p[:, 1] > d/2+.0030)[None, :], .55, 1.)*np.ones((len(levels), 1))
    shell = strip(rows, normal, edge, closed=True)
    put("ebonite", shell.shade(dirt(870+n, .10, .30)))
    # The rim is thick and round. It is what a hand gets hold of, and what shines.
    rim = [(-.0010, h-.0350), (.0042, h-.0300, .0020), (.0042, h+.0225, .0046), (-.0080, h+.0225, .0022), (-.0080, h+.0100)]
    put("ebonite", mitred(rim, rounded(w, d, r, 3), r=.0020, seg=3).turn("x", -90).kept(.45))
    lid = box(w-.0340, .0240, d-.0340, .0050, 2, (4, 0, 2), .008, "Y").move(0, h+.0110, 0)
    put("ebonite", lid.kept(.6).shade(rng.uniform(.85, 1.25)))
    put("pitch", poured(w, d, h, 1330+3*n))
    if n in (4, 6, 7):
        # It has run down the front here before it set.
        for x, deep, wide in (((-.092, .030, .0085),), ((.104, .022, .0070),), ((-.128, .038, .0075), (-.108, .016, .0060)))[n-5 if n > 4 else 0]:
            drip = [(x, h+.0232, d/2-.0080), (x, h+.0240, d/2+.0005), (x+.001, h+.0196, d/2+.0056), (x+.001, h+.0110, d/2+.0056), (x, h+.0225-deep*.8, d/2+.0056), (x, h+.0225-deep, d/2+.0052)]
            put("pitch", tube(curve(drip, 2), np.interp(np.linspace(0, 1, 11), (0, .3, .8, 1), (.0010, .0018, .0030, .0004)), np.interp(np.linspace(0, 1, 11), (0, .3, .8, 1), (wide*1.3, wide, wide*.62, .0010)), 8, up=(1, 0, 0), e=1.))
    # Bloom, dust and spray, turned about so that no two lids are the same.
    put("cobweb", flat(card("lid_"+"ab"[n % 2], .2590, .3790).turn("z", -90 if n % 4 < 2 else 90)).move(0, h+.0234, 0))
    top = h+.0230
    for s in (-1, 1):
        x, z = s*.1380, -.0300
        put("strap_lead", outwards(lathe([(.0240, 0, 0), (.0235, .0040, 0), (.0160, .0085, 0), (.0132, .0360, 0)], 12, 0.)).kept(.3).move(x, top, z))
        put("steel", nut(.0100, .0080, 6, 30*n+20*s).turn("x", -90).move(x, top+.0390, z))
    # Vent cap: a fluted collar to turn it by, a flat crown with its holes, and on
    # two cells the porcelain thimble that came with the last lot.
    late = n in (2, 5)
    a = np.arange(24)*pi/12
    collar = np.column_stack([a*0, a*0]) + np.stack([(.0270-.0016*(np.arange(24) % 2))*np.cos(a), (.0270-.0016*(np.arange(24) % 2))*np.sin(a)], 1)
    put("ebonite", plate(collar[::-1]*[1, -1], .0150, .0022).turn("x", -90).kept(.3).move(0, top, .0100).shade(dirt(890+n, .03, .30)))
    if late: put("porcelain", lathe([(.0190, .0150, 0), (.0186, .0330, 0), (.0150, .0410, 0), (.0085, .0445, 0), (0, .0450)], 14, 0.).kept(.4).move(0, top, .0100).shade(.72).shade(dirt(895+n, .03, .45)))
    else:
        put("ebonite", lathe([(.0115, .0150, 0), (.0105, .0190, 0), (0, .0200)], 10, 0.).kept(.3).move(0, top, .0100))
        for k in range(4): put("void", disc(.0020, .0175*cos(k*pi/2+.3+n), .0175*sin(k*pi/2+.3+n), 0, 5).turn("x", -90).move(0, top+.0153, .0100))
    if n != 5: put("bakelite", lathe([(.0125, 0, 0), (.0120, .0095, 0), (0, .0110)], 8, 0.).kept(.3).move(.0640, top, .0800))
    else: put("void", lathe([(.0095, .0006, 0), (0, .0008)], 8, 0.).move(.0640, top, .0800))
    # No two plates in a column have the same places eaten.
    put("prints", card(f"cell_{(n+2*(n > 3)) % 4}", .2320, .0512).turn("z", rng.normal(0, .5)).move(-.0400, .1010, d/2+.0048).shade(rng.uniform(.80, 1.)))
    put("cobweb", card(f"digit_{n+1}", .0480, .0580).move(.1420, .1010, d/2+.0052))
    for x in (-.1500, .0700): put("steel", dome(.0034, .0013, 7, 1).move(x, .1010, d/2+.0048))


def ribbon_flat(path, wide, thick):
    """Cast strap that lies flat and bends the thin way."""
    p = np.array(path, float)
    rows, normals = [], []
    t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.cross(t, [0, 1., 0]); side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(side, t)
    parts = []
    corners = [(-wide/2, -thick/2), (wide/2, -thick/2), (wide/2, thick/2), (-wide/2, thick/2)]
    for (a, b), (c, e) in zip(corners, corners[1:]+corners[:1]):
        lines = np.stack([p+side*a+up*b, p+side*c+up*e], 0)
        out = side*np.sign(a+c)*(abs(b-e) > 0)+up*np.sign(b+e)*(abs(a-c) > 0)
        parts.append(strip(lines, np.broadcast_to(out, lines.shape), .5))
    for k, s in ((0, -1), (-1, 1)):
        ring = [p[k]+side[k]*a+up[k]*b for a, b in corners]
        parts.append(Mesh(ring, np.tile(t[k]*s, (4, 1)), [(0, 1, 2), (0, 2, 3)], .5))
    return join(parts)


def skin(field, low, high, step):
    """The surface where a field is nought, with one point to every cell it crosses."""
    axes = [np.arange(a, b+step, step) for a, b in zip(low, high)]
    value = field(np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)).reshape([len(a) for a in axes])
    ends = [np.array(c) for c in np.ndindex(2, 2, 2)]
    size = np.array(value.shape)-1
    v = np.stack([value[tuple(slice(c, c+n) for c, n in zip(e, size))] for e in ends], -1)
    held = (v < 0).any(-1) & (v >= 0).any(-1)
    v = v[held]
    mean, count = np.zeros((len(v), 3)), np.zeros((len(v), 1))
    for a in range(8):
        for b in range(a+1, 8):
            if abs(ends[a]-ends[b]).sum() != 1: continue
            over = ((v[:, a] < 0) != (v[:, b] < 0))[:, None]
            t = v[:, a, None]/np.where(over, v[:, a, None]-v[:, b, None], 1.)
            mean += np.where(over, ends[a]+(ends[b]-ends[a])*t, 0); count += over
    p = np.array(low)+(np.argwhere(held)+mean/count)*step
    number = np.full(held.shape, -1); number[held] = np.arange(len(p))
    faces = []
    for k in range(3):
        u, w = np.eye(3, dtype=int)[(k+1) % 3], np.eye(3, dtype=int)[(k+2) % 3]
        near = value[tuple(slice(0, n) for n in size)] < 0
        cut = np.argwhere(near != (value[tuple(slice(int(i == k), n+int(i == k)) for i, n in enumerate(size))] < 0))
        cut = cut[(cut[:, (k+1) % 3] > 0) & (cut[:, (k+2) % 3] > 0)]
        q = np.stack([number[tuple((cut-o).T)] for o in (0*u, u, u+w, w)], 1)
        faces += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    h = step*.2
    n = np.stack([field(p+d)-field(p-d) for d in np.eye(3)*h], 1)
    return Mesh(p, n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), np.concatenate(faces))


def crust(rng, r, green, on=None, step=.0028):
    """Sulphate that has bloomed on a post. It creeps up the lead and out over the
    lid in lumps that have grown into one another: powder outside, blue where the
    copper of the lug has got into the folds. The stain round it is a decal."""
    foot = on or .0235
    lead = lambda y: np.interp(y, (0, .0040, .0085, .0360), (.0240, .0235, .0160, .0132)) if on is None else foot
    lump = []
    for k in range(int(9+r*900)):
        # It favours the side that faces the room, where it was never wiped.
        a, up = pi/2+rng.normal(0, .95), k % 3 == 0
        far = r*rng.beta(1, 2.3)
        y = rng.uniform(.1, .8)*r if up else r*.10*(1-far/r)
        reach = lead(y)-.0004 if up else foot+far-.0030
        size = r*(rng.uniform(.07, .12) if up else rng.uniform(.11, .22)*(1.1-.6*far/r))
        heart = np.array([reach*cos(a), y, reach*sin(a)])
        lump.append((*heart, size))
        # Every lump carries smaller ones, like the head of a cauliflower.
        for d in rng.normal(0, 1, (7, 3)):
            d[1] = abs(d[1])
            lump.append((*heart+d/np.linalg.norm(d)*size*.92, size*rng.uniform(.34, .58)))
    return grown(lump, int(r*1e5)+901, green, step)


def heap(rng, spots, size, green, seed, step=.0024):
    """The same, wherever it was let grow: spots are the hearts of the lumps."""
    lump = []
    for heart in np.asarray(spots, float):
        much = size*rng.uniform(.55, 1.15)
        lump.append((*heart, much))
        for d in rng.normal(0, 1, (5, 3)): lump.append((*heart+d/np.linalg.norm(d)*much*.92, much*rng.uniform(.34, .58)))
    return grown(lump, seed, green, step, True)


def grown(lump, seed, green, step, hung=False):
    """Balls that have grown into one another, coloured from their folds outwards."""
    lump = np.array(lump)
    coarse, fine = lumps(seed, .0100), lumps(seed+1, .0042)

    def field(p):
        d = np.linalg.norm(p[:, None]-lump[:, :3], axis=2)-lump[:, 3]
        return -.0005*np.log(np.exp(-np.clip(d, -.02, .05)/.0005).sum(1)+1e-300)-.0006*coarse(p)-.0006*fine(p)
    edge = lump[:, 3].max()+.0030
    m = skin(field, lump[:, :3].min(0)-[edge, edge*hung, edge], lump[:, :3].max(0)+edge, step)
    # Four millimetres out from a fold there is another lump, from a tip there is
    # none. The tips have dried white, the folds hold the colour, and dust lies on
    # what faces up. The copper has got into it in patches.
    tip = smooth(-.0026, -.0003, field(m.p+m.n*.0040)-.0040+.0005*coarse(m.p*.8))[:, None]
    blue = np.clip(green*(.62+.75*coarse(m.p*.6+3.)), 0, 1)[:, None]
    fold = np.array([.56, .53, .44])*(1-blue)+np.array([.15, .33, .29])*blue
    crest = np.array([.90, .89, .82])*(1-blue)+np.array([.60, .75, .66])*blue
    dust = .30*np.clip(m.n[:, 1:2], 0, 1)*smooth(-.3, .9, coarse(m.p*.5))[:, None]
    return m.shade((fold*(1-tip)+crest*tip)*(1-dust)+np.array([.44, .37, .26])*dust)


def spill(fx, post_, rng):
    """What thirty-six years of charging leave. Only the sixth cell has really leaked:
    out from under its lid, down over the figure and across the shelf. The others
    have a little salt on a post, and the wall has lost its paint to all of them."""
    for (n, s), (r, green) in {(5, 1): (.031, .9), (6, -1): (.0135, .4), (4, 1): (.0120, .7), (1, 1): (.0140, .2), (3, -1): (.0120, .5)}.items():
        p = post_[n, s]
        # The lower cells stand under a shelf, where only their front shows.
        step = (.0028 if r > .02 else .0023)*(1.45 if n < 4 else 1.)
        fx.add("salt", crust(rng, r, green, step=step).move(p[0], p[1]-.0360, p[2]))
        if r > .02: fx.add("salt", crust(rng, r*.42, green, .0120, step*.8).move(p[0], p[1]+.0036, p[2]))
    w, h, d = JAR
    x, y, z = post_[5, 1]-[0, h+.0590, -.0300]
    front = z+d/2
    fx.add("cobweb", card("leak", .2640, .0960).turn("z", -90).move(x-.0060, y+h+.0160-.1320, front+.0068))
    way = lambda count, wide: np.clip(rng.normal(0, wide*.45, count), -wide, wide)
    lip = np.column_stack([x-.004+way(17, .046), y+h+.0170+rng.normal(0, .0045, 17), front+.0030+rng.uniform(-.004, .004, 17)])
    joint = np.column_stack([x+way(11, .050), y+h+.0236+rng.uniform(-.001, .001, 11), front-.0120+rng.normal(0, .005, 11)])
    fx.add("salt", heap(rng, lip, .0062, .75, 1341), heap(rng, joint, .0050, .85, 1343))
    foot = np.column_stack([x+.006+way(26, .062), y+.0010+rng.uniform(-.002, .001, 26), front+.0080+abs(rng.normal(0, .016, 26))])
    fx.add("salt", heap(rng, foot, .0066, .25, 1345, .0028))
    for name, x, y, z, w, h, lean in (("acid_a", x+.010, .5512, .515, .40, .17, 3), ("acid_b", .52, .1442, .470, .50, .20, -4),
                                      ("acid_a", .18, .0012, .720, .86, .46, 184), ("acid_b", -.66, .0012, .660, .50, .30, 12)):
        fx.add("cobweb", flat(decal(name, w, h, lean)).move(x, y, z))
    # The wall behind it, from the paint line down.
    fx.add("cobweb", card("blister", 1.5400, .2500).move(.0400, .8150, -.0862), card("blister", 1.0000, .1700, v=(.1, .9)).turn("z", 180).move(-.3200, .4300, -.0862))


def tide(r, seed):
    """Salt that has dried round the foot of something wet: a low, ragged ring."""
    f, g = lumps(seed, .030), lumps(seed+1, .012)
    ring = lathe([(r-.0030, .0004, 0), (r+.0012, .0020, 0), (r+.0050, .0013, 0), (r+.0100, -.0006, 0)], 52, 0.)

    def ragged(p):
        far = np.hypot(p[:, 0], p[:, 2])[:, None]
        push = (.0040*f(p)+.0014*g(p))[:, None]*np.clip((far-r)/.006, 0, 1)
        return p*[1, 0, 1]*(1+push/far)+np.stack([0*p[:, 0], p[:, 1]*(1+.7*g(p*1.3))-.0011*(1+f(p+2.))*(p[:, 1] > 0), 0*p[:, 0]], 1)
    return ring.warp(ragged)


def bottles(fx):
    """Top shelf: the hydrometer in its bottle, the water jug, a rag and the card."""
    y = .9560
    glass = [(0, .0020), (.0310, 0, .004), (.0330, .0060, .003), (.0330, .1000, .010), (.0260, .1230, .010), (.0150, .1360, .006), (.0140, .1600), (.0165, .1620, .001), (.0165, .1700, .002), (.0125, .1710)]
    b = (.6900, y, .1150)
    fx.add("bottle", lathe(glass, 24, .0030, 2).move(*b))
    lean = lambda m: m.turn("z", -7).turn("x", 4).move(b[0]+.0060, y+.0100, b[2])
    fx.add("clear", lean(lathe([(0, .0200), (.0085, .0300, .004), (.0085, .2100, .004), (.0040, .2250, .002), (.0036, .2500), (0, .2500)], 10, .0010)))
    fx.add("rubber", lean(lathe([(.0048, .2380), (.0100, .2480, .004), (.0190, .2720, .010), (.0190, .2920, .010), (.0100, .3120, .006), (0, .3140)], 12, .0040, 1)).shade([1.7, 1.1, .8]))
    fx.add("prints", lean(card("strip_1", .0100, .0900, u=(0, .3)).move(0, .1500, .0092)))
    # Enamelled jug with a chipped lip.
    jug = lathe([(0, .0010), (.0520, 0, .004), (.0570, .0070, .004), (.0560, .1080, .030), (.0400, .1500, .018), (.0452, .1860, .002), (.0425, .1850), (.0370, .1500)], 28, .0020, 3)
    j = (.2100, y, .1080)

    def lip(p):
        q = p.copy()
        k = smooth(.158, .186, p[:, 1])*bump(p*[1, 0, 1], (.045, 0, 0), .030)
        q[:, 0] += .022*k; q[:, 1] += .006*k
        return q
    fx.add("enamel", jug.warp(lip).turn("y", 35).move(*j).shade(dirt(901, .12, .22)))
    fx.add("enamel_black", lathe([(.0444, .1840, 0), (.0464, .1864, 0), (.0456, .1888, 0), (.0432, .1880, 0)], 28, 0.).warp(lip).turn("y", 35).move(*j))
    grip = curve([(-.0400, .1560, 0), (-.0720, .1640, 0), (-.0900, .1250, 0), (-.0780, .0640, 0), (-.0530, .0420, 0)], 5)
    fx.add("enamel", tube(grip, .0085, .0034, 10, up=(0, 0, 1), e=.6).turn("y", 35).move(*j))
    fx.add("void", lathe([(.0395, .1700), (0, .1700)], 12, 0.).move(*j))
    fx.add("salt", tide(.0560, 1351).move(*j).shade([.70, .69, .62]))
    # A cloth for wiping up, thrown down with one end over the edge. It has dried in
    # the folds it was dropped in, and the corner that was in the acid stands off.
    f, g = lumps(903, .110), lumps(904, .034)
    edge, bend, lies = .2140, .0100, .1180

    def rag(u, v):
        # It lies askew, so one corner hangs lower than the other.
        s_ = u*.2540+.034*(v-.5)
        a = np.clip((s_-lies)/bend, 0, pi/2)
        hung = np.maximum(s_-lies-bend*pi/2, 0)
        x = (v-.5)*(.150+.022*np.sin(4.2*u+.6))-.030*(u-.5)-.12*np.maximum(lies-s_, 0)
        z = np.where(s_ < lies, edge-bend-lies+s_, edge-bend+bend*np.sin(a))
        high = y+.0008-bend*(1-np.cos(a))-hung
        q = np.stack([x, 0*x, u*.25], -1)
        fold = np.sin(2*pi*(2.3*v+.34*np.sin(2.6*u+.4)+.12*f(q)))
        # The weight of the end pulls it flat over the edge. Below, the folds open.
        much = (.0095+.0060*np.exp(-((u-.24)/.16)**2))*smooth(-.02, .16, u)*(1-.45*np.exp(-((s_-lies)/.022)**2))
        off = much*(.5+.5*fold)**1.4+.0022*(1+.8*g(q))+.0200*np.exp(-((u-1.)/.17)**2-((v-.12)/.24)**2)
        return x+.0019*g(q+3.), high+off*np.cos(a), z+off*np.sin(a)
    # Close steps where it goes round the edge, so that it does not cut the corner.
    steps = np.concatenate([np.linspace(0, .37, 13)[:-1], np.linspace(.37, .62, 22)[:-1], np.linspace(.62, 1, 14)])
    cloth = sheet(rag, steps, 26, face("rag"), back=False)
    cloth.e[:] = .5			# Tells the finish that it is cloth.
    fx.add("prints", cloth.move(-.1950, 0, 0))
    # Two tins from somebody's kitchen, their labels soaked off.
    for k, (x, r, h) in enumerate(((-.6600, .0440, .1160), (-.7560, .0370, .0920))):
        beads = [(r-.0012*(j % 2), h*(.30+.060*j), 0) for j in range(7)]
        tin = lathe([(r+.0012, .0002, 0), (r+.0012, .0014, 0), (r, .0044, 0), *beads, (r, h-.0050, 0), (r+.0014, h-.0030, 0), (r+.0010, h, 0), (r-.0014, h, 0), (r-.0018, h*.45, 0), (0, h*.45)], 14, 0.).kept(.3)
        rust = dirt(906+k, .035, .75)
        fx.add("tin", tin.shade(lambda p: np.array([.60, .56, .48])*(1-.55*smooth(h*.98, h*.80, p[:, 1])*(np.hypot(p[:, 0], p[:, 2]) < r-.0012))[:, None]).shade(rust).turn("y", 50*k).move(x, y, .1040))
        fx.add("salt", tide(r, 1361+2*k).move(x, y, .1040).shade([.62, .60, .52]))
    # A brush that went hard in one of them.
    brush = join([sheet(lambda u, v: ((u-.5)*(.0110+.0100*np.sin(pi*np.clip(v*1.15, 0, 1))**2), .040+.150*v, s*(.0030+.0010*np.sin(pi*v))), 3, 8, back=False).kept(.4) for s in (-1, 1)])
    fx.add("stick", brush.shade([.46, .33, .19]).shade(dirt(908, .03, .5)).turn("z", 13).turn("x", -8).turn("y", 25).move(-.7520, y, .1040))
    # The record of the cells, on a wire from the post of the stand.
    fx.add("steel", tube([(-1.0080, .5800, .5790), (-1.0060, .5520, .5800)], .0009, n=4, e=.5))
    fx.add("prints", card("check", .0900, .1700, .0030, True, 5).turn("z", -3).move(-.9880, .4740, .5810))
    # Enamel tray pushed under the lower board to catch what drips.
    tray = mitred([(0, .0030), (.0040, .0050, .003), (.0160, .0400, .004), (.0260, .0430, .002), (.0270, .0400), (.0190, .0370), (.0070, .0030)], rounded(.430, .270, .035, 2), r=0., cuts=1).turn("x", -90)
    fx.add("enamel", tray.move(.3150, .0010, .4900).shade(.70).shade(dirt(907, .08, .40)))
    fx.add("cobweb", flat(card("acid_b", .3600, .2100)).move(.3150, .0060, .4900))


def pipes(fx):
    """Two conduits along the wall behind the stand, older than the stand."""
    for i, y in enumerate((.6210, .7310)):
        line = [(-1.9770, y, -.0140), (1.7110, y, -.0140)]
        conduit(fx, line, .0380, "zinc", [((x, y, -.0140), (1, 0, 0)) for x in ((-1.32,), (1.36,))[i]], 911+i, 12)
        # Holes were knocked through the blocks for them and closed by hand. The mortar
        # has shrunk away from the steel.
        for k, x in enumerate((-1.9770, 1.7110)):
            wall = lambda m, x=x: m.turn("z", 90 if x < 0 else -90).move(x, y, -.0140)
            ragged = lumps(917+2*i+k, .036)
            ring = lathe([(.0415, -.0040, 0), (.0440, -.0085, 0), (.0560, -.0060, 0), (.0690, -.0012, 0), (.0720, .0010, 0)], 26, 0.)
            fx.add("mortar", wall(ring.warp(lambda p, f=ragged: p+np.stack([.0055*f(p), .0012*f(p*2.), .0055*f(p+3.)], 1)).shade(.62)))
            fx.add("void", wall(outwards(lathe([(.0450, -.0015, 0), (.0370, -.0015, 0)], 20, 0.))))
        for x in (-1.4600, 1.2600):
            band = [((.0405)*sin(t), .0405*cos(t)) for t in np.linspace(-.5*pi, .5*pi, 7)]
            rows = np.array([[(x+e, y+a, -.0140+b) for a, b in band] for e in (-.0110, .0110)])
            normal = np.broadcast_to(np.array([[0, a, b] for a, b in band])/.0405, rows.shape)
            fx.add("zinc", strip(rows, normal, .5))
            for s in (-1, 1): fx.add("zinc", box(.0220, .0240, .0030, 0.).move(x, y+s*.0520, -.0835), nut(.0050, .0040).move(x, y+s*.0540, -.0820))


# --- Terminal frames ----------------------------------------------------

def terminals():
    """Where the pairs of the valley end: four bays, five blocks to a bay, two rows
    of tags to a block, and every wire soldered by somebody on a stool."""
    fx = Fixture("terminals", (2.813, 1.678, 7.945), 180)
    rng = np.random.default_rng(1001)
    w, h = 1.8940, 1.1210
    fx.add("rack", rubs(mitred([(-.0022, .0220), (-.0022, .0986), (-.0320, .0986), (-.0320, .1010), (0, .1010, .0024), (0, -.0250)], [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], r=.0024, seg=1, cuts=6), 1002, .2).shade(dirt(1003, .4, .3)))
    # Tray of sheet iron behind, painted once.
    fx.add("tray", box(w-.0040, h-.0040, .0040, .0010, 1, (8, 6, 0)).move(0, 0, .0200).shade(dirt(1004, .3, .3)))
    for i in range(3): fx.add("rack", box(.0260, h-.0500, .0560, .0016, 1, (0, 5, 0), 1., "ZyY").move(-.4610+.4560*i, 0, .0500).shade(dirt(1005+i, .3, .3)))
    colours = [(.62, .55, .40), (.66, .60, .47), (.40, .22, .17), (.36, .42, .32), (.30, .36, .44), (.70, .64, .52), (.44, .30, .18), (.24, .22, .20)]
    for i in range(4):
        x = -.6890+.4560*i
        # Card holder and its card.
        fx.add("tin", mitred([(0, 0), (0, .0024), (.0050, .0030, .0006), (.0056, .0004)], [(x-.0780, .4000), (x+.0780, .4000), (x+.0780, .4400), (x-.0780, .4400)], r=.0004).move(0, 0, .0230).kept(.4))
        fx.add("prints", card(f"bay_{i}", .1560, .0400, .0004).turn("z", rng.normal(0, .5)).move(x, .4200, .0242))
        # The form comes down the left side of the bay, laced, and thins out as it goes.
        trunk = []
        for y in np.linspace(.4700, -.4050, 15):
            trunk.append((x-.1840+.0025*sin(9*y+i), y, .0400))
        size = np.linspace(.0150, .0062, 15)
        fx.add("form", tube(trunk, size, n=9, e=1.).shade(np.array([.60, .54, .42])*(.95, .8, 1., .7)[i]).shade(dirt(1010+i, .05, .4)))
        for y in np.arange(.4450, -.3900, -.0370):
            r = np.interp(-y, -np.linspace(.4700, -.4050, 15), size)
            fx.add("twine", hoop((x-.1840+.0025*sin(9*y+i), y, .0400), r+.0004, .0010, span=(-.15*pi, 1.15*pi), n=6))
        for j in range(5):
            y = .2790-.1470*j
            block(fx, x, y, i, j, rng, colours)
        # The tray is screwed to the frame and punched for more blocks than ever came.
        for k in range(54): fx.add("void", disc(.0027, x+.1960, -.5060+.0186*k, .0223, 5))
        for u, v in ((-.2060, .5310), (.2060, .5360), (-.2050, .0480), (.2075, -.0120), (-.2060, -.5330), (.2060, -.5300)):
            if (i, u, v) == (2, .2060, -.5300): fx.add("void", disc(.0030, x+u, v, .0223, 6)); continue
            fx.add("steel", lathe([(.0066, 0, 0), (.0060, .0016, 0), (.0030, .0026)], 9, 0., axis="z").kept(.35).move(x+u, v, .0222)); fx.add("seal", slot(.0054, .0252, 510*u+190*v+77*i).move(x+u, v, 0))
    jumpers(fx, rng, colours)


def block(fx, x, y, i, j, rng, colours):
    """One terminal block: two rows of twelve tags on ebonite or glazed porcelain."""
    pale = (i+2*j) % 7 in (1, 4)
    stock = "porcelain" if pale else "bakelite"
    lean = rng.normal(0, .35)
    at = lambda m: m.turn("z", lean).move(x+.0140, y, 0)
    fx.add(stock, at(box(.3140, .0500, .0300, .0030, 1, (0, 0, 0), 1., "Z").move(0, 0, .0370).shade(.92 if pale else 1.9)))
    fx.add("steel", at(stud(.0050, .0024).move(-.1480, 0, .0520)), at(stud(.0050, .0024).move(.1480, 0, .0520)))
    fx.add("prints", at(card(f"strip_{(i+j) % 4}", .2760, .0170).turn("z", rng.normal(0, .3)).move(.0020, .0350, .0226)))
    tags, wires, solder = [], [], []
    empty = {(3, 3): 7, (3, 4): 0, (2, 4): 5, (1, 2): 20}.get((i, j), 24)
    for row in (0, 1):
        # Every row is fed by a skinner that runs along the block and drops one wire to a tag.
        ylane = (.0420, -.0420)[row]
        n = min(12, max(0, empty-12*row))
        if n:
            far = -.1270+.0232*(n-1)
            lane = curve([(-.1980, ylane*.6, .0400), (-.1720, ylane*.94, .0420), (-.1300, ylane, .0400), ((far-.13)/2, ylane+.0010, .0390), (far, ylane, .0370)], 2)
            tone = np.array([.62, .56, .43])*rng.uniform(.75, 1.05)
            fx.add("form", at(tube(lane, np.linspace(.0052, .0016, len(lane)), n=5, e=1.)).shade(tone))
            for u in np.arange(-.1500, far-.02, .0460):
                fx.add("twine", at(hoop((u, ylane, .0400), .0052, .0008, "x", (0, pi), 4)))
        for k in range(12):
            u = -.1270+.0232*k
            v = (.0120, -.0120)[row]
            z0 = .0520
            bend = rng.normal(0, .0006)
            tags.append(tag(.0032, .0130, .0110).move(u+bend, v, z0-.0005))
            if k < n:
                # Down, round the eye of the tag, with a bead of solder.
                p = [(u-.0040, ylane, .0410), (u-.0014+rng.normal(0, .0012), (ylane*.72+v*.28), .0500+rng.normal(0, .0020)), (u+bend, v+(.0040 if row == 0 else -.0040), z0+.0092)]
                wires.append(thread(p, .00085, np.array(colours[int(rng.integers(8))])*rng.uniform(.75, 1.1)))
                solder.append(lathe([(.0027, 0, 0), (0, .0036)], 4, 0., axis="z").move(u+bend, v+(.0040 if row == 0 else -.0040), z0+.0095))
    fx.add("tin", *[at(m).kept(.4) for m in tags])
    if wires: fx.add("strand", *[at(m) for m in wires])
    if solder: fx.add("tin", *[at(m).kept(.5) for m in solder])


def tag(w, h, d):
    """Tinned lug standing out of the block."""
    x, y = w/2, h/2
    p, n, t = [], [], []
    for a, b, out in (((-x, y), (x, y), (0, 1, 0)), ((x, -y), (-x, -y), (0, -1, 0)), ((x, y), (x, -y), (1, 0, 0)), ((-x, -y), (-x, y), (-1, 0, 0))):
        k = len(p)
        p += [(*a, 0), (*b, 0), (*b, d), (*a, d)]; n += [out]*4; t += [(k, k+2, k+1), (k, k+3, k+2)]
    k = len(p)
    p += [(-x, -y, d), (x, -y, d), (x, y, d), (-x, y, d)]; n += [(0, 0, 1)]*4; t += [(k, k+1, k+2), (k, k+2, k+3)]
    return Mesh(p, n, t, .4)


def thread(path, r, tone, n=1):
    """A single wire: a ribbon that faces the room and is shaded as if round."""
    p = np.array(path, float) if n == 1 else curve(path, n)
    t = np.gradient(p, axis=0)
    side = np.cross(t, [0, 0, 1.]); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    rows = np.stack([p-side*r, p+[0, 0, r*.9], p+side*r], 0)
    normal = np.stack([-side*.8+[0, 0, .6], 0*side+[0, 0, 1.], side*.8+[0, 0, .6]], 0)
    m = strip(rows, normal, 1.)
    return m.shade(tone)


def jumpers(fx, rng, colours):
    """Cross-connections from bay to bay, each put in for a reason long forgotten."""
    spots = lambda i, j, k, row: np.array([-.6890+.4560*i+.0140-.1270+.0232*k, .2790-.1470*j+(.0120, -.0120)[row], .0640])
    runs = [((0, 0, 3, 1), (1, 1, 5, 0)), ((0, 1, 9, 1), (2, 0, 2, 0)), ((1, 0, 7, 1), (2, 2, 8, 0)), ((0, 2, 5, 0), (3, 1, 4, 0)), ((1, 3, 10, 1), (3, 2, 1, 0)), ((2, 1, 11, 1), (3, 0, 6, 1)),
            ((0, 4, 2, 0), (1, 2, 9, 1)), ((2, 3, 4, 1), (1, 4, 6, 0)), ((0, 3, 8, 1), (2, 2, 3, 1)), ((1, 1, 2, 0), (2, 4, 1, 0)), ((3, 2, 9, 1), (2, 0, 10, 0)), ((0, 0, 10, 0), (3, 0, 9, 0))]
    for k, (a, b) in enumerate(runs):
        p, q = spots(*a), spots(*b)
        low = min(p[1], q[1])-rng.uniform(.03, .09)
        out = rng.uniform(.078, .104)
        path = [p, p+[rng.uniform(-.006, .006), -.018, .012], ((2*p[0]+q[0])/3, (p[1]+low)/2, out), ((p[0]+q[0])/2, low, out+.004), ((p[0]+2*q[0])/3, (q[1]+low)/2, out), q+[rng.uniform(-.006, .006), -.016, .012], q]
        tone = np.array([(.74, .68, .54), (.39, .20, .155), (.70, .62, .44), (.32, .40, .30)][k % 4])*rng.uniform(.8, 1.05)
        fx.add("strand", tube(curve(path, 5), .00125, n=3, e=1.).shade(tone))
        # Twisted pair: the second wire keeps to the first.
        twin = curve(path, 5)
        s = np.linspace(0, 1, len(twin))
        if k % 2 == 0: fx.add("strand", tube(twin+np.stack([.0021*np.sin(40*s), .0021*np.cos(40*s), .0010*np.sin(40*s+1.)], 1), .00125, n=3, e=1.).shade(np.array([.70, .66, .56])*rng.uniform(.7, 1.)))
    # Ends that were cut off and left, some taped.
    for i, (x, y, tone) in enumerate(((.6350, -.2700, 2), (.7060, -.3050, 0), (.2280, -.4100, 3), (.8420, -.1780, 5), (-.0900, -.4300, 6), (.5200, -.4250, 1))):
        f = rng.uniform(-1, 1, 3)
        path = [(x-.10, y+.13, .040), (x-.04, y+.07, .056+.01*f[0]), (x+.012*f[1], y+.01, .078+.014*f[2]), (x+.03*f[2], y-.045, .070+.02*f[1])]
        c = curve(path, 3)
        fx.add("strand", tube(c, .0014, n=3, e=1.).shade(np.array(colours[tone])))
        fx.add("tin" if i % 2 else "coil", tube([c[-1], c[-1]+(c[-1]-c[-2])*1.6], .0010 if i % 2 else .0026, n=5, e=.5, caps=True))
    # Tags of fibre on the forms.
    for k, (i, y, name) in enumerate(((0, .352, "tag_a"), (1, .336, "tag_b"), (2, .358, "tag_c"), (3, .340, "tag_d"), (1, -.300, "tag_d"))):
        x = -.6890+.4560*i-.1780
        fx.add("prints", card(name, .0300, .0490, .0014, True, 3).turn("z", rng.normal(0, 9)).move(x, y-.0300, .0600))
        fx.add("twine", tube([(x, y-.0100, .0600), (x-.002, y+.0040, .0580), (x-.006, y+.0080, .0500)], .0008, n=3, e=.8))
    # The plate that nobody has ever obeyed.
    fx.add("prints", card("keep_clear", .4650, .0890).turn("z", -.4).move(0, 1.0060-1.678, -.0205))
    for s in (-1, 1): fx.add("steel", stud(.0050, .0022, 8).move(s*.2170, 1.0060-1.678, -.0205))


# --- What hangs and stands about ----------------------------------------

def spares():
    """Patch cords on a row of hooks beside the board, and one that fell off."""
    fx = Fixture("spares", (plan.EAST, 0, 7.6100), -90)
    fx.add("oak", box(.5400, .0700, .0190, .0030, 1, (3, 0, 0)).move(0, 1.6900, .0100).shade(dirt(1101, .2, .3)))
    fix(fx, "steel", [(-.2350, 1.6900), (.2350, 1.6900)], .0196, .0046, 1103)
    fx.add("prints", card("tape_b", .1300, .0312).turn("z", 1.5).move(-.0300, 1.7300, .0012))
    rng = np.random.default_rng(1102)
    tones = [(.38, .20, .15), (.54, .40, .18), (.27, .40, .29), (.25, .38, .46), (.58, .54, .43), (.34, .23, .27)]
    for k in range(5):
        x = -.2000+.1000*k
        hook = curve([(x, 1.7000, .0190), (x, 1.6960, .0380), (x, 1.6760, .0500), (x, 1.6700, .0640), (x, 1.6860, .0720)], 3)
        fx.add("brass", tube(hook[::2] if len(hook) % 2 else hook, .0034, n=5, e=.45, caps=True))
        for q in range((2, 1, 3, 0, 2)[k]):
            tone = np.array(tones[(2*k+q) % 6])*rng.uniform(.7, .95)
            o = rng.normal(0, .006)
            z = .0440+.0095*q
            la, lb = rng.uniform(.42, .58), rng.uniform(.36, .52)
            swing = rng.normal(0, .012)
            p = [(x-.0130+o+swing, 1.6780-la, z+.004), (x-.0140+o+.6*swing, 1.6780-.55*la, z), (x-.0110+o, 1.6400, z), (x-.0050, 1.6780, z), (x+.0050, 1.6780, z), (x+.0120+o, 1.6380, z), (x+.0150+o-.6*swing, 1.6780-.5*lb, z+.002), (x+.0140+o-swing, 1.6780-lb, z+.005)]
            path = curve(p, 3)
            fx.add("cord", tube(path, .0047, n=5, e=1.).shade(tone).shade(dirt(1110+3*k+q, .1, .3)))
            for end in (path[0], path[-1]):
                for stock, part in jack_plug().items(): fx.add(stock, part.turn("x", 180).move(*(end+[0, .004, 0])))
    for stock, part in jack_plug().items(): fx.add(stock, part.turn("z", 96).turn("y", 40).move(-.0700, .0130, .2600))
    path = curve([(-.0700, .0060, .2600), (-.0100, .0052, .2900), (.0900, .0052, .2500), (.1200, .0052, .1600), (.0200, .0052, .1100), (-.1200, .0052, .1400), (-.1600, .0052, .2100)], 3)
    fx.add("cord", tube(path, .0047, n=6, e=1.).shade([.52, .40, .18]))


def jack_plug():
    """Quarter-inch plug, tip up along Y from its cord."""
    return {"bakelite": lathe([(.0048, 0, 0), (.0076, .0030, 0), (.0088, .0140, 0), (.0088, .0420, 0), (.0070, .0450, 0), (.0034, .0450)], 8, 0.).kept(.5),
            "brass": lathe([(.0032, .0450, 0), (.0032, .0655, 0), (.0021, .0680, 0), (.0031, .0712, 0), (.0014, .0755, 0), (0, .0760)], 6, 0.).kept(.4)}


def stool():
    """Four legs and a round of oak, pushed where nobody can sit on it."""
    fx = Fixture("stool", (4.4880, 0, 4.4820), 24)
    seat = lathe([(0, .6200), (.1580, .6200, .006), (.1640, .6300, .006), (.1620, .6460, .008), (.1450, .6520, .010), (0, .6460)], 24, .0050, 1, inner=.012)
    fx.add("stick", seat.shade([.42, .27, .15]).shade(dirt(1201, .08, .35)).handled(.9))
    for k in range(4):
        a = pi/4+k*pi/2
        c, s = cos(a), sin(a)
        fx.add("rack", tube([(.1080*c, .6200, .1080*s), (.1320*c, .3200, .1320*s), (.1580*c, .0060, .1580*s)], .0098, n=9, e=.9, caps=True).shade(dirt(1202+k, .08, .4, .25, .0)))
        fx.add("rubber", lathe([(.0135, 0, 0), (.0130, .0180, 0), (.0090, .0190, 0)], 9, 0.).move(.1580*c, 0, .1580*s))
    a = np.linspace(0, 2*pi, 21)[:-1]
    ring = tube(np.stack([.1395*np.cos(a), 0*a+.2050, .1395*np.sin(a)], 1), .0070, n=6, closed=True, e=.4)
    fx.add("rack", ring.handled(.35))
    # Its cushion is a folded newspaper from some other night.
    lay = lambda m: m.turn("y", 12).move(.0100, .6520, .0050)
    puff = lambda u, v: .0085*np.clip(np.sin(pi*u), 0, 1)**.45*np.clip(1-((v-.5)/.5)**6, 0, 1)
    fx.add("prints", lay(sheet(lambda u, v: ((u-.5)*.2130, .0035+puff(u, v)*(.8+.2*u), (.5-v)*.1500), 7, 7, face("news"), back=False)).shade(.92))
    for k in range(4): fx.add("paper", lay(sheet(lambda u, v, k=k: ((u-.5)*(.2170-.0016*(k % 2)), .0004+.0010*k+0*u, (.5-v)*(.1530-.0014*(k % 3))), 1, 1, back=False)).shade(np.array([.62, .57, .46])*(.62+.10*k)))


# --- Tie-line board -----------------------------------------------------

def laid(m):
    """Take the picture of the board from the place where a point lies on it."""
    m.uv = np.stack([m.p[:, 0]/art.WIDE+.5, .5-m.p[:, 1]/art.HIGH], 1)
    return m


def cap(x, y, w, h, z0, z1, r=.0075, rolled=False):
    """Moulded key: drafted sides, a soft edge and a top that is a little hollow. A
    rolled one has the wide shoulder of the first years, which holds the lamp."""
    rings, normals = [], []
    form = ((0, z0, 1., .05), (.0016, z1-.0070, 1., .08), (.0026, z1-.0024, .80, .55), (.0052, z1-.0002, .25, 1.), (.0120, z1-.0008, -.06, 1.))
    if rolled: form = ((0, z0, 1., .05), (.0014, z1-.0092, 1., .10), (.0024, z1-.0054, .84, .55), (.0050, z1-.0024, .52, .85), (.0090, z1-.0008, .20, .98), (.0165, z1-.0006, -.05, 1.))
    for inset, z, out, up in form:
        ring = np.array(rounded(w-2*inset, h-2*inset, max(r-.5*inset, .002), 2))
        way = np.roll(ring, -1, 0)-np.roll(ring, 1, 0)
        side = np.stack([way[:, 1], -way[:, 0]], 1)/np.linalg.norm(way, axis=1, keepdims=True)
        n = np.column_stack([side*out, np.full(len(ring), up)])
        rings.append(np.column_stack([ring, np.full(len(ring), z)])); normals.append(n/np.linalg.norm(n, axis=1, keepdims=True))
    m = strip(np.array(rings), np.array(normals), np.array([[1.], [.8], [0.], [.2], [1.], [1.]][:len(form)]), True)
    k = len(rings[-1])
    top = np.vstack([rings[-1], [0, 0, z1-.0016]])
    m += Mesh(top, np.vstack([normals[-1], [0, 0, 1.]]), [(j, (j+1) % k, k) for j in range(k)])
    return m.move(x, y, 0)


def surround_(x0, y0, x1, y1, section):
    """Frame round an opening, its section given from the opening outwards."""
    return mitred(section, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], r=0.)


def shell(tone=None):
    """Plug of the sixties, from its seat towards the viewer: collar, bakelite, spring."""
    body = lathe([(.0118, .0215, 0), (.0150, .0240, 0), (.0156, .0290, 0), (.0156, .0600, .002), (.0136, .0790, .002), (.0104, .0880, 0), (.0092, .0900, 0)], 14, .0012, axis="z").kept(.35)
    spring = lathe([(.0092, .0890, 0)]+[(.0086-.0016*k/6+(.0011 if k % 2 else 0), .0905+.0029*k, 0) for k in range(7)]+[(.0060, .1095, 0)], 10, 0., axis="z").kept(.35)
    grip = lathe([(.0159, .0410, 0), (.0161, .0418, 0), (.0161, .0502, 0), (.0159, .0510, 0)], 14, 0., axis="z").kept(.6)
    return body, spring, grip if tone is None else grip.shade(tone)


def board():
    """The board itself, on the layout of wing_board.py."""
    fx = Fixture("board", (4.466, 1.460, 6.010), -90)
    face_ = lambda *ms: fx.add("board", *[laid(m) for m in ms])
    x, y = art.WIDE/2, art.HIGH/2
    face_(Mesh([[-x, -y, 0], [x, -y, 0], [x, y, 0], [-x, y, 0]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)]))
    slab_ = lambda x0, y0, x1, y1, t: plate([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], t, .0011)
    for x0, y0, x1, y1, _ in art.PLATES.values():
        face_(slab_(x0, y0, x1, y1, .0030))
        for a in (x0+.0085, x1-.0085):
            for b in ((y0+.0085, y1-.0085) if y1-y0 > .06 else ((y0+y1)/2,)):
                fx.add("nickel", dome(.0036, .0014, 8, 1).move(a, b, .0030)); fx.add("seal", slot(.0032, .0046, 700*a+300*b).move(a, b, 0))
    face_(slab_(*art.FIELD, .0022))
    for a in (art.FIELD[0]+.012, art.FIELD[2]-.012):
        for b in (art.FIELD[1]+.012, art.FIELD[3]-.012): fx.add("nickel", dome(.0046, .0019, 9, 1).move(a, b, .0022)); fx.add("seal", slot(.0042, .0043, 900*a+500*b).move(a, b, 0))
    rim = lambda t, high: [(0, .0004), (0, high*.80), (t*.18, high), (t*.82, high), (t, high*.72), (t, 0)]
    face_(surround_(*art.WINDOW, rim(.016, .0120)), surround_(*art.CHECK, rim(.012, .0100)))
    # Dark glass in the header. The figures of the counters lie behind the other one.
    x0, y0, x1, y1 = art.CHECK
    face_(Mesh([[x0, y0, .0012], [x1, y0, .0012], [x1, y1, .0012], [x0, y1, .0012]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)]))
    kw, kh = art.KEY
    for i, v in enumerate(art.ROWS):
        for u in (art.TEST, art.CUT):
            face_(surround_(u-kw/2-.0015, v-kh/2-.0015, u+kw/2+.0015, v+kh/2+.0015, rim(.0085, .0170)), cap(u, v, kw, kh, .0060, .0450, rolled=True))
        c, wide, high = art.COUNTER
        face_(surround_(c-wide/2, v-high/2, c+wide/2, v+high/2, rim(.0085, .0150)))
        for k in (0, 1):
            # Two drums side by side. Only the front of each comes near the window.
            a = np.linspace(-1, 1, 7)*.0320
            left = c-wide/2+.0015+k*(wide/2+.0003)
            z = .0022+.0075*(1-(a/.0320)**2)
            rows = np.stack([np.column_stack([np.full(7, left+e*(wide/2-.0033)), v+a, z]) for e in (0, 1)])
            n = np.column_stack([0*a, a/.0720, np.sqrt(1-(a/.0720)**2)])
            m = strip(rows, np.stack([n, n]), 1.)
            m.uv = np.stack([np.repeat([0., 1.], 7), np.tile(a, 2)/.0600+.5], 1)
            fx.add("drums", m)
        # Cards in folded holders.
        for x0, x1 in art.CARDS:
            fx.add("nickel", mitred([(-.0008, .0030), (.0006, .0050), (.0034, .0062), (.0062, .0050), (.0078, .0020), (.0080, 0)], [(x0, v-.0400), (x1, v-.0400), (x1, v+.0400), (x0, v+.0400)], r=0.).handled(.8).shade(dirt(1301+i, .05, .30)))
            face_(Mesh([[x0-.001, v-.041, .0030], [x1+.001, v-.041, .0030], [x1+.001, v+.041, .0034], [x0-.001, v+.041, .0034]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)]))
        fx.add("nickel", jewel_seat().move(art.LAMP, v, 0))
        socket(fx, art.SOCKET, v, i)
        # On the left the cords never leave their sockets.
        socket(fx, -art.SOCKET, v, 6+i)
        body, spring, grip = shell(np.array([int(art.COLORS[i][k:k+2], 16) for k in (0, 2, 4)])/255*.80)
        fx.add("bakelite", body.turn("z", 40*i).move(-art.SOCKET, v, 0)); fx.add("tin", spring.move(-art.SOCKET, v, 0)); fx.add("cord", grip.move(-art.SOCKET, v, 0))
    fx.add("nickel", jewel_seat(1.5).move(*art.PILOT, .0030))
    (u, v), (bw, bh) = art.BACK, art.BACK_KEY
    face_(surround_(u-bw/2-.0015, v-bh/2-.0015, u+bw/2+.0015, v+bh/2+.0015, rim(.0100, .0170)), cap(u, v, bw, bh, .0060, .0450, .009, True))
    for k, (u, v) in enumerate(art.SCREWS):
        # A raised head in a pressed cup.
        fx.add("nickel", lathe([(.0126, .0002, 0), (.0120, .0020, 0), (.0104, .0030, 0), (.0088, .0024, 0)], 14, 0., axis="z").kept(.3).move(u, v, 0), dome(.0088, .0032, 14).move(u, v, .0024))
        fx.add("seal", slot(.0080, .0058, 47*k+k*k*13).move(u, v, 0))


def jewel_seat(k=1.):
    return lathe([(.0175*k, .0002, 0), (.0172*k, .0040, 0), (.0150*k, .0062, 0), (.0122*k, .0062, 0), (.0118*k, .0010, 0)], 14, 0., axis="z").kept(.3).handled(.7)


def socket(fx, x, y, seed):
    """Quarter-inch jack: washer, nut and a sleeve that a thousand plugs have polished."""
    fx.add("nickel", lathe([(.0290, .0002, 0), (.0284, .0022, 0), (.0258, .0034, 0), (.0170, .0036, 0)], 20, 0., axis="z").kept(.45).shade(dirt(1320+seed, .02, .35)).move(x, y, 0))
    fx.add("nickel", lathe([(.0205, .0030, 0), (.0205, .0104, 0), (.0186, .0126, 0), (.0135, .0130, 0)], 6, 0., axis="z").kept(.12).turn("z", 23*seed).move(x, y, 0))
    fx.add("brass", lathe([(.0136, .0120, 0), (.0136, .0192, 0), (.0126, .0206, 0), (.0094, .0206, 0), (.0084, .0194, 0), (.0082, .0060, 0)], 16, 0., axis="z").kept(.1).handled(.25).move(x, y, 0))
    fx.add("void", disc(.0084, x, y, .0062, 10))


def plug():
    """The end of a cord that is carried about. It stands at the origin of its own node."""
    fx = Fixture("plug")
    body, spring, _ = shell()
    fx.add("bakelite", body); fx.add("tin", spring)
    fx.add("brass", outwards(lathe([(.0118, .0215, 0), (.0118, .0190, 0), (.0070, .0186, 0), (.0070, -.0060, 0)], 12, 0., axis="z")).kept(.1).handled(.3))
    fx.add("rubber", outwards(lathe([(.0073, -.0060, 0), (.0073, -.0085, 0)], 12, 0., axis="z")))
    fx.add("brass", lathe([(.0070, -.0085, 0), (.0070, -.0150, 0), (.0050, -.0185, 0), (.0070, -.0225, 0), (.0062, -.0280, 0), (0, -.0320, 0)], 12, 0., axis="z").kept(.1).handled(.3))


def jewel():
    """Coloured glass over a lamp, ground in eight faces."""
    fx = Fixture("jewel")
    fx.add("jewel", lathe([(.0118, .0010, 0), (.0118, .0085, 0), (.0092, .0142, 0), (.0046, .0172, 0), (0, .0176)], 16, 0., axis="z"))


GEAR = (rack, meters, battery, terminals, spares, stool, board, plug, jewel)
