"""The cord board of the old exchange and what stands round it.

	python tools/town/exchange/board_set.py		# game/town/exchange/board.glb, about a minute

Everything of a position is local to it: x from its middle, z from its face
towards whoever sits there, y from the floor. jacks.json lists where the jacks
of the lit position are, for board.gd.
"""
import json
import shop
from shop import *

WEST, POSITION, FACE, SHELF, TOP, DEEP, BACK = 2.6, .56, -4.95, .78, 1.32, .47, -.30
LIT = 6
ROWS = [.950+.052*r for r in range(5)]
LINE = [s*.125+(k-4.5)*.0215 for s in (-1, 1) for k in range(10)]
# Six men and a child, as (place in the row, row). Same order as CALLERS in place.gd.
CALLS = [(1, 2), (5, 1), (8, 3), (11, 1), (14, 3), (18, 2), (10, 4)]


def at(k):
    return WEST+POSITION*(k+.5), 0, FACE


def turned(points, n, axis="z", keep=.45):
    """Small turned piece without eased edges: two triangles a step and side."""
    m = lathe([(*p[:2], 0) for p in points], n, 0, axis=axis)
    return m.like(m.p, m.n).handled(keep)


def slat(w, h, d):
    """Front and the four narrow sides of a strip. Its back is against the wood."""
    out = quad((-w/2, -h/2, d/2), (w, 0, 0), (0, h, 0), (0, 0, 1.))
    for s in (-1, 1):
        out += quad((-w/2, s*h/2, -d/2), (w, 0, 0), (0, 0, d), (0, s, 0.))+quad((s*w/2, -h/2, -d/2), (0, h, 0), (0, 0, d), (s, 0, 0.))
    return out


def quad(corner, a, b, normal):
    c, a, b = (np.array(v, float) for v in (corner, a, b))
    return Mesh([c, c+a, c+a+b, c+b], np.tile(normal, (4, 1)), [(0, 1, 2), (0, 2, 3)], 1., [(0, 1), (1, 1), (1, 0), (0, 0)])


def jack(x, y, n=8):
    """Brass sleeve in black hard rubber, with the dark of the hole in it."""
    ring = turned([(.0056, 0), (.0053, .0016), (.0036, .0017)] if n > 6 else [(.0056, .0002), (.0036, .0017)], n)
    a = np.arange(n)*2*pi/n
    hole = Mesh(np.column_stack([.0036*np.cos(a), .0036*np.sin(a), np.full(n, .0002)]), np.tile([0, 0, 1.], (n, 1)), [(0, j, j+1) for j in range(1, n-1)])
    return gleam(ring).move(x, y, .0004), hole.shade(.12).move(x, y, .0006)


def lamp_cap(x, y, n=7):
    return turned([(.0043, 0), (.0036, .0028), (0, .0040)] if n > 5 else [(.0043, 0), (0, .0042)], n, keep=1.).move(x, y, .0004)


def plug(n=8):
    """Stands tip up in its hole. Origin at the shelf."""
    if n < 9:
        return turned([(.0060, .0), (.0054, .038), (.0030, .0412)], n, "y", 1.), gleam(turned([(.0033, .040), (.0033, .060), (0, .0684)], n, "y"), (0, .3, 1), .45)
    shell = turned([(.0062, 0), (.0062, .003), (.0053, .006), (.0053, .037), (.0046, .041), (.003, .0412)], n, "y", 1.)
    tip = turned([(.0033, .040), (.0033, .058), (.0024, .0586), (.0024, .0602), (.0033, .0612), (.0022, .0668), (0, .0684)], n, "y")
    return shell, gleam(tip, (0, .3, 1), .45)


def frame(fx, rng, lit=False):
    half = POSITION/2
    fine = dirt(int(rng.integers(1000)), .5, .22)
    old = lambda m: m.shade(fine)
    slim = dict(inner=1.) if not lit else {}	# No lines for wear on what stands in the dark.
    # Case: two stiles, a middle one, rails, the head with its moulding.
    for x, w in ((-half+.016, .030), (half-.016, .030), (0, .020)):
        fx.add("oak", old(box(w, .325, .020, .0016, **slim).move(x, 1.0775, .002)))
    fx.add("oak", old(box(POSITION-.004, .020, .020, .0016, **slim).move(0, .925, .003)))
    head = [(-.30, 1.206), (.012, 1.206, .002), (.014, 1.292, .002), (.026, 1.300, .003), (.026, 1.313, .004), (.018, 1.320, .003), (-.30, 1.320)]
    fx.add("oak", old(run(head, -half+.001, half-.001, .002)))
    # Hard rubber strips that carry the jacks.
    for s in (-1, 1):
        for y in ROWS:
            fx.add("phenol", slat(.2300, .0135, .0050).move(s*.125, y, -.0021))
            fx.add("phenol", slat(.2300, .0125, .0040).move(s*.125, y+.0165, -.0021))
            fx.add("holder", slat(.2300, .0118, .0036).move(s*.125, y+.0318, -.0021))
        fx.add("phenol", quad((-.118, -.135, 0), (.236, 0, 0), (0, .27, 0), (0, 0, 1.)).move(s*.125, 1.072, -.0050).shade(.4))
    n = 8 if lit else 5
    for i, x in enumerate(LINE):
        for r, y in enumerate(ROWS):
            ring, hole = jack(x, y, n)
            fx.add("brass", ring.shade(rng.uniform(.62, 1.))); fx.add("seal", hole)
            if lit and (i, r) in CALLS: continue	# These have a lamp that burns.
            if lit or rng.random() < .62: fx.add("lampcap", lamp_cap(x, y+.0165, 7 if lit else 4).shade(rng.uniform(.6, 1.)))
    # Shelf: plugs behind, keys before them, room to write in front.
    board = [(-.02, SHELF-.030), (DEEP-.004, SHELF-.030, .003), (DEEP, SHELF-.024, .003), (DEEP, SHELF-.006, .005), (DEEP-.010, SHELF, .005), (-.02, SHELF)]
    top = run(board, -half+.0008, half-.0008, .002, ticks=tuple(np.linspace(-.26, .26, 14)) if lit else ())
    if lit:	# Two arms have lain here for as long as the building was in use.
        top.e = np.minimum(top.e, 1-.55*np.exp(-((abs(top.p[:, 0])-.17)/.07)**2-((top.p[:, 2]-.42)/.06)**2))
    fx.add("oak", old(top))
    fx.add("plugbed", box(POSITION-.05, .003, .096, .0008).move(0, SHELF+.0012, .058))
    fx.add("oak", old(run([(.0, SHELF), (.012, SHELF, .001), (.012, .905, .002), (.0, .916, .002)], -half+.001, half-.001, .001)))
    # Knee space: a set-back front, a gable at each side, a rail for the feet.
    fx.add("oak", old(box(POSITION-.040, .62, .016, .0015, **slim).move(0, .43, .060)))
    fx.add("oak", old(run([(.060, .02), (.086, .02, .002), (.086, .110, .004), (.060, .120, .002)], -half+.020, half-.020, .002)))
    g = plate([(-.10, .0), (.10, .0), (.10, .10), (.13, .14), (.16, .52), (.24, .66), (.40, SHELF-.031), (-.10, SHELF-.031)], .010, .0015)
    for s in (-1, 1):
        fx.add("oak", old(g.turn("y", -90).move(s*(half-.0005)+(.005 if s > 0 else .0055), 0, 0)))
    # Back: a panel with a knob.
    fx.add("oak", old(box(POSITION-.004, .030, .20, .0015, **slim).move(0, .035, BACK+.12)))
    if not lit:
        fx.add("oak", old(box(POSITION-.006, 1.155, .014, .0015, **slim).move(0, .628, BACK+.004)))
        fx.add("oak", old(box(POSITION-.090, 1.03, .006, .003, **slim).move(0, .628, BACK-.004)))
        fx.add("brass", lathe([(.004, 0), (.004, .012), (.011, .017), (.011, .022), (0, .026)], 9, .001, axis="z", inner=1.).turn("y", 180).move(half-.07, .74, BACK-.006))


def keys(fx, rng, count, lit=False):
    """Listening keys: a slotted plate, and a lever with a worn black grip."""
    for i in range(count):
        x = (i-(count-1)/2)*.048
        fx.add("nickel", gleam((box(.020, .002, .040, .0006, skip="Y") if lit else quad((-.01, .001, .02), (.02, 0, 0), (0, 0, -.04), (0, 1., 0))).move(x, SHELF+.0008, .128), (0, 1, .4), .5))
        fx.add("seal", quad((-.0028, .0003, .015), (.0056, 0, 0), (0, 0, -.030), (0, 1., 0)).move(x, SHELF+.0021, .128))
        lean = rng.choice([-14, 0, 0, 0, 12])
        grip = turned([(.0022, 0), (.0024, .012), (.0044, .016), (.0050, .030), (.0040, .036), (0, .0372)] if lit else [(.0022, 0), (.0050, .030), (0, .0372)], 9 if lit else 5, "y", 1.)
        fx.add("phenol", grip.turn("x", lean).move(x, SHELF+.001, .128))
        for z in (.094, .1035):
            fx.add("lampcap" if z < .1 else "phenol", turned([(.0042, 0), (.0038, .0022), (0, .0034)] if lit else [(.0042, 0), (0, .0034)], 8 if lit else 4, "y", 1.).move(x+(0 if z < .1 else .0001), SHELF+.0016, z))


def plugs(fx, rng, count, gone=(), lit=False):
    for i in range(count):
        x = (i-(count-1)/2)*.048
        for z, back in ((.030, 1), (.068, 0)):
            fx.add("seal", quad((-.007, .0, .007), (.014, 0, 0), (0, 0, -.014), (0, 1., 0)).move(x, SHELF+.0031, z))
            if (i, back) in gone: continue
            shell, tip = plug(9 if lit else 4)
            lean, spin = rng.uniform(-2.5, 2.5, 2)
            fx.add(["jacketed", "wine"][back], shell.turn("x", lean).turn("z", spin).move(x, SHELF+.004, z))
            fx.add("brass", tip.turn("x", lean).turn("z", spin).move(x, SHELF+.004, z).shade(rng.uniform(.55, 1.)))


def bays():
    # Three kinds of dead position take turns, so that none has the same gaps as its neighbour.
    for kind, gone in enumerate([{(1, 0), (6, 1)}, {(3, 1), (4, 1), (4, 0)}, {(0, 0), (8, 0), (9, 1), (2, 1)}]):
        rng = np.random.default_rng(700+kind)
        fx = Fixture(f"bay{kind}", at(1+kind))
        frame(fx, rng)
        keys(fx, rng, 10)
        plugs(fx, rng, 10, gone)
    rng = np.random.default_rng(65)
    fx = Fixture("lit", at(LIT))
    frame(fx, rng, True)
    keys(fx, rng, 10, True)
    plugs(fx, rng, 10, {(5, 0)}, True)	# Its cord is the one in use.
    # The seventh line had its own little frame long before there was a station.
    x, y = LINE[CALLS[6][0]], ROWS[CALLS[6][1]]
    fx.add("brass", mitred([(0, .0010), (.0014, .0030), (.0030, .0010)], rounded(.030, .048, .004, 2, x, y+.0115), r=.0004).kept(.4))
    # Open at the back: forms of cable, laced every hand's breadth.
    def cable(path, r, stock, seed):
        p = curve(path, 3)
        wander = lumps(seed, .4)
        p = p+np.column_stack([wander(p), wander(p+3), wander(p+7)])*.004
        fx.add(stock, tube(p, r, n=3).shade(dirt(seed, .2, .4)))
        for q, w in zip(p[1:-1:3], p[2::3]):
            t = w-q; t = t/np.linalg.norm(t)
            fx.add("lace", tube(np.array([q-t*.0015, q+t*.0015]), r*1.12, n=4))
    for k, y in enumerate(ROWS):
        cable([(-.25, y, -.045), (-.05, y-.01, -.06), (.12, y-.004, -.055), (.235, y-.05, -.10), (.245, .70, -.16), (.235-.018*k, .30, -.19), (.23-.02*k, .03, -.17)], .009, "loom", 40+k)
        cable([(.25, y+.012, -.045), (.05, y+.004, -.065), (-.14, y-.01, -.07), (-.235, y-.06, -.11), (-.24, .66, -.17), (-.235+.02*k, .28, -.20), (-.23+.02*k, .03, -.18)], .0075, "loom", 60+k)
    fx.add("oak", box(.50, .58, .010, .001).move(0, .44, .045).shade(.5))
    # One door of the back stands on the floor, against its neighbour.
    door = Fixture("backdoor", (WEST+POSITION*(LIT+1)+.02, 0, FACE+BACK-.035))
    door.add("oak", box(POSITION-.006, 1.155, .014, .0015).move(POSITION/2, .58, 0).turn("x", 4))
    end = Fixture("ends", (0, 0, FACE))
    for x in (WEST-.012, WEST+POSITION*12+.012):
        side = plate([(BACK, 0), (.10, 0), (.10, .10), (.13, .14), (.16, .52), (.24, .66), (DEEP+.004, SHELF-.034), (DEEP+.004, SHELF+.004), (.030, SHELF+.03), (.030, TOP+.004), (BACK, TOP+.004)], .022, .003)
        end.add("oak", side.turn("y", -90).move(x+.011, 0, 0).shade(dirt(5, .4, .25)))


def fittings():
    x0, _, z0 = at(LIT)
    # Key switch: a brass rose with a big flat bow, worn bright.
    rose = Fixture("rose", (x0+.215, 1.262, FACE+.0145))
    rose.add("brass", lathe([(.021, 0), (.021, .003), (.017, .0055), (.010, .0060), (.010, .0100), (.0072, .0105), (.0072, .004)], 22, .0006, axis="z"))
    for a in (0, 120, 240):
        head, cut = screw(.0022, a)
        rose.add("brass", head.move(.0145*cos(a/57.3+.5), .0145*sin(a/57.3+.5), .0052)); rose.add("seal", cut.move(.0145*cos(a/57.3+.5), .0145*sin(a/57.3+.5), .0052))
    key = Fixture("key", (x0+.215, 1.262, FACE+.0145))
    key.add("brass", lathe([(.0066, .004), (.0066, .016), (.0056, .020), (.0044, .021)], 14, .0005, axis="z").kept(.3))
    outline = [(-.0036, .0), (.0036, .0), (.0040, .008), (.0125, .015), (.0150, .024), (.0110, .033), (.0, .036), (-.0110, .033), (-.0150, .024), (-.0125, .015), (-.0040, .008)]
    key.add("brass", plate(outline, .0034, .0009).move(0, 0, -.0017).turn("x", 90).move(0, 0, .017).handled(.55))
    # Pendant: enamel shade over the seventh position.
    lamp = Fixture("lamp", (x0, 2.05, -4.45))
    shade = [(.018, .118), (.040, .112, .004), (.060, .086, .010), (.150, .012, .010), (.172, -.018, .002), (.169, -.019, .001), (.147, .006, .010), (.056, .080, .010), (.036, .104, .004), (.018, .108)]
    out = lathe(shade, 40, .001)
    outer = (out.n*np.column_stack([out.p[:, 0], np.full(len(out.p), .05), out.p[:, 2]])).sum(1) > 0
    lamp.add("shade", out.shade(np.where(outer, .9, .05)))	# So near the bulb white enamel is only a flat disc.
    lamp.add("brass", lathe([(.0, .190), (.012, .186), (.016, .168), (.016, .118), (.019, .110)], 16, .001))
    lamp.add("phenol", lathe([(.017, .100), (.017, .060), (.014, .052), (.0, .052)], 14, .001))
    lamp.add("jacketed", tube(np.array([[0, .186, 0], [.001, .5, 0], [0, 1.18, 0]]), .0036, n=7))
    bulb = Fixture("bulb", (x0, 2.05, -4.45))
    bulb.add("glow", lathe([(.012, .056), (.014, .044, .004), (.029, .012, .012), (.029, -.010, .014), (.014, -.026, .010), (0, -.029)], 18, .002, 2))


def headset():
    """Steel band, one receiver, a horn on a breastplate. Lies on the shelf."""
    fx = Fixture("headset", (at(LIT)[0]-.185, SHELF, FACE+.33))
    t = np.linspace(-.18*pi, 1.02*pi, 26)
    band = np.column_stack([.082*np.cos(t), .006+.004*np.sin(t*2), -.094*np.sin(t)])
    fx.add("nickel", gleam(tube(band, .0010, .0052, n=8, up=(0, 1, 0)), low=.45))
    ear = band[0]
    cup = lathe([(.0, -.003), (.024, -.003), (.030, .002), (.031, .012), (.026, .019), (.010, .023), (0, .0235)], 24, .0012, 2).kept(.3)
    fx.add("phenol", cup.turn("x", 6).move(ear[0]+.004, .004, ear[2]+.026))
    fx.add("nickel", gleam(lathe([(.012, .021), (.012, .0246), (0, .025)], 14, .0005).move(ear[0]+.004, .004, ear[2]+.026)))
    pad = band[-1]
    fx.add("strap", box(.012, .010, .034, .004, 2).move(pad[0], .006, pad[2]))
    plate_ = lathe([(.0, 0), (.030, .0), (.033, .004), (.026, .010), (.010, .013), (0, .0135)], 20, .001, 2).kept(.3)
    fx.add("phenol", plate_.turn("z", -5).move(.030, .001, .052))
    horn = np.array([[.030, .012, .052], [.029, .026, .046], [.022, .038, .030], [.012, .044, .012]])
    path = curve(horn, 5)
    fx.add("phenol", tube(path, np.linspace(.0052, .0145, len(path)), n=14))
    fx.add("seal", lathe([(.0142, 0), (0, -.006)], 14, .0005, axis="z").turn("y", 208).turn("x", 18).move(*path[-1]))
    # The cloth cord: from the receiver to the plate, and away over the edge of the keys.
    for pts, seed in (([(ear[0], .006, ear[2]+.05), (.10, .004, .09), (.07, .004, .11), (.045, .006, .08)], 1), ([(.030, .004, .082), (-.02, .004, .115), (-.085, .004, .10), (-.115, .004, .04), (-.10, .004, -.05), (-.085, .006, -.16), (-.08, .012, -.215)], 2)):
        fx.add("wine", tube(curve(pts, 9), .0026, n=7).shade(dirt(seed, .05, .3)))


def chair():
    """Swivel chair of an operator: iron foot, screw, bentwood back, worn leather."""
    fx = Fixture("chair", (at(4)[0], 0, -4.10))
    for k in range(4):
        a = k*90+45
        leg = curve([(0, .115, .030), (0, .105, .110), (0, .045, .185), (0, .012, .215)], 2)
        fx.add("iron", tube(leg, .013, .009, n=5, caps=True).turn("y", a))
        fx.add("iron", turned([(.017, 0), (.015, .010), (0, .013)], 6, "y", 1.).turn("y", a).move(.215*sin(a*pi/180), 0, .215*cos(a*pi/180)))
    fx.add("iron", turned([(.045, .090), (.045, .130), (.026, .150), (.022, .400), (.030, .420), (.10, .432), (.10, .440)], 9, "y", 1.))
    ring = np.array([[.165*cos(t), .235, .165*sin(t)] for t in np.linspace(0, 2*pi, 17)[:-1]])
    fx.add("iron", tube(ring, .007, n=4, closed=True))
    for k in range(4): fx.add("iron", slat(.150, .010, .006).move(.09, .235, 0).turn("y", 90*k))
    def dished(p):
        r = np.hypot(p[:, 0], p[:, 2])/.19
        return p+np.column_stack([0*r, -.010*np.exp(-r*r*2.2)*(p[:, 1] > .45), 0*r])
    seat = turned([(.175, .440), (.188, .450), (.188, .466), (.178, .478), (.160, .483), (.090, .485), (0, .485)], 16, "y", 1.)
    seat.p[:, 2] *= .95
    fx.add("strap", seat.warp(dished).shade(dirt(9, .12, .3)))
    for s in (-1, 1):
        post = curve([(s*.12, .444, .16), (s*.145, .455, .195), (s*.150, .60, .215), (s*.140, .80, .235)], 2)
        fx.add("oak", tube(post, .010, .008, n=5, caps=True))
    def back(y, h, half):
        def f(u, v):
            x = (u-.5)*2*half
            return x, y+(v-.5)*h+.008*np.cos(x/half*1.4), .205+(y-.6)*.10+.030*(1-(x/half)**2)
        return sheet(f, 6, 1, thick=.009)
    fx.add("oak", back(.735, .115, .165), back(.585, .045, .155))


def leavings():
    """A pencil, a block of toll tickets, an ash tray. Somebody meant to come back."""
    fx = Fixture("leavings", (at(LIT)[0], SHELF, FACE))
    pencil = lathe([(0, 0), (.0008, .0004), (.0034, .016, .0002), (.0036, .150), (.0036, .163), (0, .1634)], 6, .0002, axis="x").kept(.6)
    fx.add("pencil", pencil.turn("y", 78).move(-.052, .0146, .43))
    rng = np.random.default_rng(3)
    fx.add("paper", slab(.128, .070, .011, rng, curl=.002, fine=4).turn("y", 86).move(-.050, 0, .35))
    fx.add("glass_ash", lathe([(0, .004), (.034, .004, .004), (.040, .020, .003), (.050, .020, .003), (.054, .0), (0, 0)], 18, .002, 2).move(.375, 0, .26))


def cut_cord():
    """The tenth pair. Cut, and painted over with the rest of the frame in 1966."""
    fx = Fixture("cut", (at(LIT)[0]-.262, 1.262, FACE+.016))
    line = curve([(0, .0, .001), (0, .004, .016), (.001, -.018, .026), (-.001, -.10, .020), (.002, -.172, .018)], 8)
    fx.add("painted", tube(line, .0046, n=9).shade(dirt(31, .03, .22)))
    fx.add("painted", lathe([(.0095, 0), (.0095, .003), (.006, .006), (0, .006)], 12, .0006, axis="z"))
    end = line[-1]
    fx.add("copper", *[tube(np.array([end+[.0012*cos(a), .001, .0012*sin(a)], end+[.0030*cos(a), -.006, .0030*sin(a)]]), .0004, n=4, caps=True) for a in np.arange(5)*1.26])


if __name__ == "__main__":
    bays(); fittings(); headset(); chair(); leavings(); cut_cord()
    x, _, z = at(LIT)
    (shop.FOLDER/"jacks.json").write_text(json.dumps({"jacks": [[round(x+LINE[i], 5), round(ROWS[r], 5), round(z+.0015, 5)] for i, r in CALLS]})+"\n")
    shop.ship("board")
