"""Room six of the Pine Rest Motor Court: python tools/town/motel/set.py

The origin is the middle of the threshold at floor level. The room lies north of it (-z).
States: "night" with Amos in the bed, "gone" with the bed made. Whoever lies or sits here
comes from game/town/people and is put there by room_six.gd.
"""
import sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1]/"kit")]
from shop import *
from cloth import *
from prints_of import sheet as papers
import relief

W0, W1, S = -.83, 2.87, -.08			# West and east wall, inner face of the front wall.
P0, P1, N, H = -3.90, -4.00, -5.54, 2.44	# Partition, back wall, ceiling.
DOOR, WINDOW = (-.45, 0, .90, 2.05), (1.12, .92, 1.45, 1.13)		# Left (as x), foot, width, height.
ALCOVE, BATH = (-.40, 0, 1.14, 2.03), (1.64, 0, .66, 2.00)
SPLIT = 1.30						# Alcove west of it, bathroom east.
VALVE = .700						# Outlet of a bottle over its foot.
OLD, NEW, STAND = (.95, .062, -3.52), (1.20, 0, -3.18), .062
AMOS, WOMAN = (.25, .55, -4.85), (.16, .455, -3.77)
STAND_AT = (-.595, -3.555)				# The night stand, on the side of his head.
shop = Shop("motel", density=72.)		# The shadows here are soft; finer light would only cost memory.

shop.stock("painted", laid("plaster", (2.4, 2.4), tint=(.90, .97, .88), worn="b9b1a0"))
shop.stock("bath_wall", laid("plaster", (2.4, 2.4), tint=(.95, 1.05, 1.02), worn="b9b1a0", rough=.7))
shop.stock("carpet", laid("carpet", (.90, .90), tint=(1.50, 1.58, 1.60), worn="94866a", sheen=.25))
shop.stock("panelling", laid("panelling", (1.22, 2.44), tint=(1.25, 1.50, 1.85), worn="8a6a45"))
shop.stock("trim", laid("woodpaint", (.60, 2.40), by="uv", tint=(.78, .74, .62), worn="8a6a45"))
shop.stock("drape", laid("curtain", (.60, .60), by="uv", tint=(.92, .86, .74), thin=.14, sheen=.2))
shop.stock("mattress", laid("bedlinen", (.60, .60), by="uv", tint=(.80, .78, .72), sheen=.15))
shop.stock("spread", laid("chenille", (.64, .64), by="uv", tint=(1.05, 1.02, .98), sheen=.35))
shop.stock("towel", laid("chenille", (.32, .32), by="uv", tint=(1.2, 1.25, 1.2), sheen=.3, relief=.5))
shop.stock("bottle_green", part("3a5a42", .36, 0., "paint"))
shop.stock("lantern_shell", part("2c3a31", .44, 0., "plastic"))
shop.stock("mantle", glow("ffc88c", 0, 7.5))
shop.stock("pilot", glow("ff8a3a", 0, .42))
shop.stock("tube_dark", part("0d100f", .09, 0., "plastic"))
shop.stock("silvered", part("8d9490", .09, 1., "metal"))
shop.stock("frosted", glass((.90, .88, .80), .35, .20))
shop.stock("tumbler", glass((.985, .99, .985), .03, .05))
shop.stock("film", glass((.72, .70, .66), .05, .0))


def bar(a, b, wide, deep, r=.003, skip=""):
    """A board between two points in the numbers of the room, along one axis."""
    a, b = np.array(a, float), np.array(b, float)
    size = np.abs(b-a)
    size[[k for k in range(3) if size[k] < 1e-6]] = wide, deep
    m = box(*size, r, 1)
    long = int(np.argmax(size)); other = [k for k in range(3) if k != long]
    m.uv = np.stack([m.p[:, other[0]]+m.p[:, other[1]]+size[long]*.37, m.p[:, long]], 1)
    return m.move(*((a+b)/2))


def board(x, y, z, r=.003):
    """A box with a place for wood grain along its longest side."""
    return bar((-x/2, 0, 0), (x/2, 0, 0), y, z, r) if x >= max(y, z) else bar((0, -y/2, 0), (0, y/2, 0), x, z, r) if y >= z else bar((0, 0, -z/2), (0, 0, z/2), x, y, r)


def side(fx, stock, yaw, at, length, y0, y1, holes=()):
    cut = [(l, max(f, y0)-y0, w, min(f+h, y1)-max(f, y0)) for l, f, w, h in holes if min(f+h, y1)-max(f, y0) > .01]
    fx.add(stock, wall((length, y1-y0), cut).move(0, y0, 0).turn("y", yaw).move(*at))


def shell():
    fx = shop.fixture("shell", corner=.8)
    south = lambda o: (W1-o[0]-o[2], o[1], o[2], o[3])		# As seen from inside.
    north = lambda o: (o[0]-W0, o[1], o[2], o[3])
    for stock, y0, y1 in (("panelling", 0, .93), ("painted", .93, H)):
        side(fx, stock, 180, (W1, 0, S), W1-W0, y0, y1, [south(DOOR), south(WINDOW)])
        side(fx, stock, 0, (W0, 0, P0), W1-W0, y0, y1, [north(ALCOVE), north(BATH)])
        side(fx, stock, 90, (W0, 0, S), S-P0, y0, y1)
        side(fx, stock, -90, (W1, 0, P0), S-P0, y0, y1)
    # The alcove keeps the wallpaper of 1954.
    side(fx, "wallpaper", 0, (W0, 0, N), SPLIT-W0, 0, H)
    side(fx, "wallpaper", 90, (W0, 0, P1), P1-N, 0, H)
    side(fx, "wallpaper", -90, (SPLIT, 0, N), P1-N, 0, H)
    side(fx, "wallpaper", 180, (SPLIT, 0, P1), SPLIT-W0, 0, H, [(SPLIT-ALCOVE[0]-ALCOVE[2], 0, ALCOVE[2], ALCOVE[3])])
    x = SPLIT+.10
    for stock, y0, y1 in (("tile", 0, 1.37), ("bath_wall", 1.37, H)):
        side(fx, stock, 0, (x, 0, N), W1-x, y0, y1)
        side(fx, stock, 90, (x, 0, P1), P1-N, y0, y1)
        side(fx, stock, -90, (W1, 0, N), P1-N, y0, y1)
        side(fx, stock, 180, (W1, 0, P1), W1-x, y0, y1, [(W1-BATH[0]-BATH[2], 0, BATH[2], BATH[3])])
    # Wet soles and the light from the alcove lie on the carpet: it gets twice the light pixels.
    shop.fixture("floor", density=144.).add("carpet", quad((W0, 0, .08), (W1-W0, 0, 0), (0, 0, P1-.0-.08)), quad((W0, 0, P1), (SPLIT-W0, 0, 0), (0, 0, N-P1)))
    # Black and white, seen through a door that is half shut: too little for a finish of its own.
    fx.add("seal", quad((x, .001, P1), (W1-x, 0, 0), (0, 0, N-P1)))
    a, b = (W1-x)/5, (N-P1)/5
    for i in range(5):
        for j in range(5): fx.add("tile_black" if (i+j) % 2 else "tile_white", quad((x+a*i+.0007, .002, P1+b*j-.0007), (a-.0014, 0, 0), (0, 0, b+.0014)))
    fx.add("ceiling", quad((W0, H, N), (W1-W0, 0, 0), (0, 0, S-N)))
    t = shop.fixture("trim", corner=.9)
    skirt = [(0, 0), (.014, 0), (.014, .078), (.009, .092), (0, .094)]
    cap = [(0, .905), (.020, .908), (.026, .922), (.026, .934), (.014, .946), (0, .950)]
    cove = [(0, H-.046), (.006, H-.046), (.034, H-.010), (.034, H), (0, H)]
    for line, stock in ((skirt, "trim"), (cap, "oak"), (cove, "trim")):
        low, high = min(p[1] for p in line), max(p[1] for p in line)
        for yaw, at, length, holes in ((180, (W1, 0, S), W1-W0, [south(DOOR), south(WINDOW)]), (0, (W0, 0, P0), W1-W0, [north(ALCOVE), north(BATH)]),
                                       (90, (W0, 0, S), S-P0, []), (-90, (W1, 0, P0), S-P0, [])):
            cuts = sorted((l-.068, l+w+.068) for l, f, w, h in holes if f < high and f+h > low)
            a = 0.
            for l, r in cuts+[(length, length)]:
                if l-a > .03:
                    m = run(line, a, l, .0015, inner=.004)
                    m.uv = np.stack([m.p[:, 1]+m.p[:, 2], m.p[:, 0]], 1)
                    t.add(stock, m.turn("y", yaw).move(*at))
                a = max(a, r)
    # Casings round every opening, and the depth of the wall inside them.
    for (l, f, w, h), z, turn, deep in ((DOOR, S, 1, .16), (WINDOW, S, 1, .16), (ALCOVE, P0, -1, .10), (BATH, P0, -1, .10), (BATH, P1, 1, 0), (ALCOVE, P1, 1, 0)):
        k = -.0075*turn
        for x in (l-.032, l+w+.032): t.add("trim", bar((x, max(f-.04, 0), z+k), (x, f+h+.064, z+k), .064, .015))
        t.add("trim", bar((l-.074, f+h+.032, z+k*1.2), (l+w+.074, f+h+.032, z+k*1.2), .068, .018))
        if f > 0: t.add("trim", bar((l-.09, f-.012, z+k*3.4), (l+w+.09, f-.012, z+k*3.4), .024, .070), bar((l-.05, f-.055, z+k), (l+w+.05, f-.055, z+k), .06, .014))
        if deep:
            m = z+turn*deep/2
            for x in (l+.0, l+w): t.add("trim", bar((x, f, m), (x, f+h, m), .020, deep+.004))
            t.add("trim", bar((l, f+h, m), (l+w, f+h, m), .020, deep+.004))
            if f > 0: t.add("trim", bar((l, f, m), (l+w, f, m), .022, deep+.004))
    t.add("aluminium", run([(-.07, 0), (-.05, .010), (.05, .010), (.07, 0)], -.44, .44, .002).move(0, .001, 0))
    t.add("brass", box(.66, .004, .05, .001).move(1.97, .003, -3.95))


def window():
    fx = shop.fixture("window", corner=.6)
    x0, y0, w, h = WINDOW
    z = .015
    for y in (y0+.030, y0+h-.030): fx.add("aluminium", box(w-.02, .034, .050, .002).move(x0+w/2, y, z))
    for x in (x0+.028, x0+w-.028, x0+w/2-.012, x0+w/2+.014): fx.add("aluminium", box(.030, h-.07, .036, .002).move(x, y0+h/2, z+(.012 if x > x0+w/2 else -.012)))
    fx.add("glass", quad((x0+.03, y0+.03, z), (w-.06, 0, 0), (0, h-.06, 0)), quad((x0+w-.03, y0+.03, z-.001), (-w+.06, 0, 0), (0, h-.06, 0)))
    c = shop.fixture("drapes", corner=.07)
    c.add("enamel_white", tube([(.98, 2.165, -.165), (2.71, 2.165, -.165)], .011, .011, 10), *[box(.018, .03, .10, .002).move(x, 2.165, -.125) for x in (1.0, 2.69)])
    left = curtain(.90, 1.36, full=2.0, pleats_=7, step=.045, seed=11, frames=60, uneven=.45)
    right = curtain(.80, 1.36, full=2.2, pleats_=6, step=.045, seed=23, frames=60, uneven=.45, at=(.31, .2))
    c.add("drape", left.move(1.45, 2.16, -.165), right.move(2.285, 2.16, -.165))


def alcove():
    """The curtains of the alcove, the bed, the shelf with the lantern."""
    fx = shop.fixture("alcove_curtains", corner=.07)
    fx.add("brass", tube([(-.62, 2.12, -3.83), (.95, 2.12, -3.83)], .009, .009, 12), *[lathe([(0, -.012), (.015, -.010, .002), (.017, 0, .003), (.008, .014), (0, .016)], 12, axis="x").move(x, 2.12, -3.83) for x in (-.625, .955)])
    for x, seed, held in ((-.42, 5, None), (.74, 9, None)):
        fx.add("drape", curtain(.29, 2.07, full=2.5, pleats_=4, step=.046, seed=seed, frames=60, uneven=.4, at=(seed*.07, 0), held=held).move(x, 2.105, -3.83))
        for k in range(5): fx.add("brass", tube([(cos(a)*.016, sin(a)*.016, 0) for a in np.linspace(0, 2*pi, 13)[:-1]], .0016, .0016, 5, closed=True).turn("y", 90).move(x-.13+k*.065, 2.113, -3.83))
    bed = shop.fixture("bed", corner=.5)
    x0, x1, z0, z1 = -.78, 1.15, -5.50, -4.28
    cx, cz = (x0+x1)/2, (z0+z1)/2
    for x in (x0+.06, x1-.06):
        for z in (z0+.06, z1-.06): bed.add("enamel_brown", lathe([(0, 0), (.020, 0, .003), (.018, .15), (0, .15)], 12).move(x, 0, z))
    bed.add("enamel_brown", box(1.93, .035, .035, .003).move(cx, .155, z1-.03), box(1.93, .035, .035, .003).move(cx, .155, z0+.03), box(.035, .035, 1.18, .003).move(x1-.03, .155, cz))
    def cushion(low, high, r):
        m = box(1.93, high-low, 1.22, r, 4, cut=(8, 0, 5))
        f = lumps(int(high*100), .4)
        m.uv = np.stack([m.p[:, 0], m.p[:, 2]+m.p[:, 1]], 1)
        return m.warp(lambda p: p+np.stack([0*p[:, 0], .006*f(p*[1, 0, 1])*(p[:, 1] > 0), .004*f(p*[1, 3, 0]+3)], 1)).move(cx, (low+high)/2, cz)
    bed.add("mattress", cushion(.175, .345, .02), cushion(.352, .550, .045))
    bed.add("varnish", board(.030, .62, 1.24, .006).move(-.808, .62, cz), board(.045, .05, 1.28, .010).move(-.806, .945, cz))
    # The shelf over his head, and the lantern on it. It is the one warm light here.
    s = shop.fixture("shelf")
    s.add("varnish", board(.20, .022, .52, .004).move(-.73, 1.005, -4.72))
    for z in (-4.90, -4.54): s.add("iron", plate([(0, 0), (.13, 0), (.13, -.012), (.014, -.11), (0, -.11)], .004).move(-.83, .993, z))
    s.add("oak", board(.115, .030, .165, .003).turn("y", 8).move(-.74, 1.031, -4.88))		# The Bible of the county.
    s.add("paper", box(.108, .024, .158, .002).turn("y", 8).move(-.737, 1.031, -4.878))
    l = shop.fixture("lantern", at=(-.71, 1.016, -4.69), moves=False)
    l.add("lantern_shell", lathe([(0, 0), (.062, 0, .004), (.066, .012, .003), (.062, .058, .006), (.044, .070, .003), (0, .070)], 40),
          lathe([(0, .200), (.048, .200, .003), (.052, .214, .004), (.034, .232, .006), (0, .238)], 40), *[box(.006, .134, .006, .001).move(.050*cos(a), .134, .050*sin(a)) for a in (.8, 2.9, 5.0)])
    l.add("glass", lathe([(.040, .070), (.044, .10), (.044, .17), (.040, .200)], 36, .001))
    y = np.linspace(0, 1, 21)
    thick = .0098*np.sqrt(np.clip(1-(2*y-1)**8, 0, 1))*(1+.05*np.sin(9*y+1)+.03*np.sin(23*y))
    l.add("mantle", lathe([(max(float(r), .0004), .086+.090*float(h), .004) for r, h in zip(thick, y)], 26, .004))
    l.add("steel", tube(curve([(-.050, .206, 0), (-.066, .25, 0), (-.030, .300, 0), (.030, .300, 0), (.066, .25, 0), (.050, .206, 0)], 5), .0020, .0020, 7).turn("x", 24, (0, .206, 0)))
    # What is left of the lamp on the wall. The mains are out.
    w = shop.fixture("sconce", at=(.55, 1.52, N))
    w.add("brass", lathe([(0, 0), (.045, 0, .003), (.040, .014, .004), (0, .018)], 24, axis="z"), tube(curve([(0, 0, .015), (0, -.02, .07), (0, .03, .10)], 5), .006, .006, 10))
    w.add("linen", lathe([(.075, .02), (.050, .15)], 32, .001).move(0, .03, .10), lathe([(.074, .022), (.049, .15)], 32, .001).like(*(lambda m: (m.p, -m.n))(lathe([(.074, .022), (.049, .15)], 32, .001))).move(0, .03, .10))


def made_bed():
    """The bed in the other state: the spread drawn tight, with sharp corners."""
    fx = shop.fixture("made_bed", states="gone", corner=.07)
    x0, x1, z0, z1 = -.780, 1.165, -5.52, -4.262
    f, g = lumps(41, .5), lumps(42, .13)
    u = np.concatenate([np.linspace(x0, -.36, 12), np.linspace(-.30, x1-.05, 14), x1-.05+.05*np.sin(np.linspace(0, pi/2, 6)[1:])])
    over = np.concatenate([np.zeros(25), .05*(1-np.cos(np.linspace(0, pi/2, 6)[1:]))])
    v = np.linspace(0, 1, 15)
    rows = []
    for x, o in zip(u, over):
        pillow = .105*np.exp(-(np.maximum(0, x-(-.58))/.13)**4)*np.clip((x-x0)/.06+.35, 0, 1)
        z = np.r_[z0+(z1-.045-z0)*v, z1-.045+.045*np.sin(np.linspace(0, pi/2, 6)[1:]), np.full(5, z1), z1-.010, z1-.06]
        y = np.r_[np.full(15, .563), .563-.045*(1-np.cos(np.linspace(0, pi/2, 6)[1:])), .563-.045-np.array([.03, .06, .095, .13, .165]), .335, .333]
        across = np.clip((z-z0)/(z1-z0), 0, 1)
        lift = pillow*np.clip(np.sin(pi*np.clip(across*.97+.02, 0, 1)), 0, 1)**.35*(y > .5)
        p = np.stack([np.full(len(z), x), y+lift, z], 1)
        top = (y > .55)
        p[:, 1] += top*(.0022*f(p*[1, 0, 1])+.0010*g(p*[1, 0, 1]))-o*(y > .40)
        p[:, 2] += (~top)*.0020*g(p*[1.5, 3, 0])
        rows.append(p)
    # The foot end goes down and under in the same way.
    for d in (.04, .08, .12, .16, .19):
        p = rows[30 if len(rows) > 30 else -1].copy(); p[:, 1] = np.minimum(p[:, 1], .563-.05-d); rows.append(np.maximum(p, [-9, .333, -9]))
    p = np.array(rows)
    fx.add("spread", outwards(grid(p, np.stack([p[..., 0], np.cumsum(np.r_[0, np.hypot(np.diff(p[12, :, 1]), np.diff(p[12, :, 2]))])[None].repeat(len(p), 0)], -1)), (0, 1, .2)))
    # The corner that is laid like an envelope.
    a, b, c = np.array([x1-.30, .520, z1+.004]), np.array([x1+.003, .520, z1+.004]), np.array([x1+.003, .335, z1+.005])
    s, t = np.meshgrid(np.linspace(0, 1, 8), np.linspace(0, 1, 6), indexing="ij")
    flap = a+(b-a)*s[..., None]+(c-b)*(s*t)[..., None]
    flap[..., 2] += .005*np.sin(s*pi)*t+.003
    fx.add("spread", outwards(grid(flap, np.stack([flap[..., 0], flap[..., 1]], -1)), (0, 0, 1)), tube([tuple(flap[i, -1]) for i in range(8)], .004, .003, 7))
    relief.put(shop, at=(.20, .567, -4.86), yaw=172, states="gone", turn=30)


def people():
    """Whoever is here shades the traced light. Their models hang in room_six.gd."""
    folder = ROOT/"game/town/people"
    shop.fixture("amos", at=AMOS, yaw=180, states="night", seen=False, corner=.12).add("ghost", other(folder/"lying_amos.glb"))
    shop.fixture("woman", at=WOMAN, yaw=180, states="night", seen=False, corner=.10).add("ghost", other(folder/"cardigan_bed.glb"))


def chair():
    fx = shop.fixture("chair", at=(.16, 0, -3.77), corner=.22)
    h = .455
    fx.add("varnish", board(.42, .024, .41, .008).move(0, h-.012, 0))
    for x in (-.18, .18):
        fx.add("varnish", board(.034, .44, .034, .006).turn("x", 3).move(x, .218, -.175))
        fx.add("varnish", board(.032, .92, .034, .006).turn("x", -5).move(x, .43, .200))
        fx.add("varnish", board(.022, .030, .36, .005).move(x, .19, .01))
    fx.add("varnish", board(.36, .055, .020, .004).move(0, h-.052, -.178), board(.36, .055, .020, .004).move(0, h-.052, .178))
    def bend(p): return p+np.stack([0*p[:, 0], 0*p[:, 0], .10*(1-(p[:, 0]/.19)**2)*.30], 1)
    for y, tall in ((.795, .105), (.625, .045)):
        m = run([(-.007, -tall/2), (.007, -tall/2), (.007, tall/2), (-.007, tall/2)], -.185, .185, .004, closed=True, ticks=np.linspace(-.15, .15, 7))
        m.uv = np.stack([m.p[:, 1], m.p[:, 0]], 1)
        fx.add("varnish", m.warp(bend).move(0, y, .200+(y-.43)*.087))
    # Wet, once nobody sits there any more.
    w = shop.fixture("chair_wet", states="gone")
    def pool(cx, cz, rx, rz, y, low, high, dome=.0022, rim=.0045):
        """Water on a board: a round edge as it keeps by itself, and never quite level, so that a
        lamp breaks in it wherever one stands. low, high: the edges of the board in x and z."""
        a = np.linspace(0, 2*pi, 73)[:-1]
        r = 1+.17*np.sin(3*a+1)+.10*np.sin(5*a+2)+.06*np.sin(9*a)+.03*np.sin(14*a+1)
        for k, (c, s_) in enumerate(((cx, rx*np.cos(a)), (cz, rz*np.sin(a)))):
            r = np.minimum(r, np.where(s_ > 0, high[k]-c, c-low[k])/np.maximum(np.abs(s_), 1e-6))
        thin = rim/((rx+rz)/2)
        q = np.r_[0, .14, .28, .42, .56, .70, .84, 1-thin*np.array([1, .70, .42, .20, .05, 0])]
        tall = dome*np.sqrt(1-np.clip((q-1+thin)/thin, 0, 1)**2)
        p = np.stack([np.stack([cx+rx*r*k*np.cos(a), np.full(len(a), y+t), cz+rz*r*k*np.sin(a)], 1) for k, t in zip(q, tall)])
        m = grid(p, closed=(False, True)); m.n[:len(a)] = [0, 1, 0]
        n = np.where(m.n[:, 1:2] < 0, -m.n, m.n)
        x, z = m.p[:, 0], m.p[:, 2]
        n = n+.075*np.stack([np.sin(x*118+2*np.sin(z*61))+.7*np.sin(z*83+1), 0*x, np.sin(z*131+2*np.sin(x*57)+2)+.7*np.sin(x*77)], 1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        return Mesh(m.p, n, m.t, m.e, m.uv, m.tone), lambda x, z: np.hypot((x-cx)/rx, (z-cz)/rz)/np.interp(np.arctan2((z-cz)/rz, (x-cx)/rx) % (2*pi), a, r)
    seat, inside = pool(.125, -3.800, .170, .150, h+.0004, (-.044, -3.969), (.364, -3.570))
    w.add("film", seat)
    # Drops beside it, on the upper rail of the back and at the front edge, about to fall.
    rng = np.random.default_rng(1052)
    def drop(x, y, z, r):
        a = np.linspace(0, 2*pi, 11)[:-1]+rng.random()
        long = 1+.35*rng.random()*np.cos(a-rng.random()*6)
        q = np.array([0, .45, .78, .95, 1.])
        p = np.stack([np.stack([x+r*long*k*np.cos(a), np.full(len(a), y+.42*r*np.sqrt(1-k*k)), z+r*long*k*np.sin(a)], 1) for k in q])
        m = grid(p, closed=(False, True)); m.n[:len(a)] = [0, 1, 0]
        return Mesh(m.p, np.where(m.n[:, 1:2] < 0, -m.n, m.n), m.t, m.e, m.uv, m.tone)
    for x, z, r in zip(rng.uniform(-.036, .356, 110), rng.uniform(-3.962, -3.585, 110), .0016+.0062*rng.random(110)**2.5):
        if inside(x, z) > 1.03+r/.14: w.add("water", drop(x, h+.0003, z, r))
    for x in (.045, .118, .131, .205, .262): w.add("water", drop(x, .795+.0525+.0002, -3.77+.200+(.795-.43)*.087+.030*(1-((x-.16)/.19)**2), rng.uniform(.0022, .0042)))
    for x, z in ((.02, -3.60), (.31, -3.93)): w.add("water", tube([(x, h-.028, z), (x+.001, h-.036, z), (x, h-.044, z)], [.0016, .0030, .0004], [.0016, .0030, .0004], 8))


def cylinder(fx):
    """An oxygen cylinder, 184 mm across, its foot at the origin, its outlet towards +Z."""
    fx.add("bottle_green", lathe([(0, .012), (.060, .008), (.086, 0, .006), (.092, .010, .004), (.092, .26), (.092, .515, .02), (.080, .565, .03), (.040, .600, .01), (.024, .606, .002), (0, .606)], 36, .003, 1).kept(.82).shade(lambda p: 1+.05*lumps(3, .2)(p)))
    fx.add("steel", lathe([(.030, .598), (.034, .600, .002), (.034, .622, .002), (.024, .626), (0, .626)], 28))
    fx.add("brass", lathe([(.020, .622), (.021, .640, .002), (.017, .648), (.017, .738, .002), (.012, .744), (0, .744)], 22))
    fx.add("brass", lathe([(.0145, 0), (.0145, .022), (.0125, .023), (.0125, .046, .001), (0, .046)], 20, axis="z").move(0, VALVE, .008))
    fx.add("brass", lathe([(.008, 0), (.008, .022, .001), (0, .022)], 12, axis="z").turn("y", 180).move(0, VALVE, -.008))
    fx.add("print", papers.wrap(lathe([(.0924, .30), (.0924, .40)], 40, .0001), "label", start=-47, turn=94)) if False else None
    label = sheet(lambda u, v: (.0925*np.sin((u-.5)*1.62), .29+.100*v, .0925*np.cos((u-.5)*1.62)), 12, 1, papers.cell("label"), back=False)
    fx.add("print", label)


def handwheel(fx):
    fx.add("enamel_black", tube([(.031*cos(a), .012, .031*sin(a)) for a in np.linspace(0, 2*pi, 33)[:-1]], [.0062+.0012*(i % 4 < 2) for i in range(32)], .0058, 9, closed=True), lathe([(0, 0), (.011, 0, .001), (.011, .016, .002), (0, .017)], 16),
           *[tube([(.009*cos(a), .009, .009*sin(a)), (.030*cos(a), .012, .030*sin(a))], .0046, .0030, 7) for a in np.linspace(0, 2*pi, 6)[:-1]])
    fx.add("steel", lathe([(0, .015), (.0052, .015), (.0052, .021, .001), (0, .021)], 6))


def oxygen():
    st = shop.fixture("stand", at=(OLD[0], 0, OLD[2]))
    ring = lambda y, r: tube([(r*cos(a), y, r*sin(a)) for a in np.linspace(0, 2*pi, 33)[:-1]], .006, .006, 8, closed=True)
    st.add("enamel_grey", lathe([(0, .050), (.100, .050), (.104, .060, .002), (0, .061)], 32), ring(.42, .100), ring(.062, .106))
    for a in (.5, 2.6, 4.7): st.add("enamel_grey", tube([(.150*cos(a), .034, .150*sin(a)), (.104*cos(a), .060, .104*sin(a)), (.104*cos(a), .425, .104*sin(a))], .0058, .0058, 8))
    for a in (.5, 2.6, 4.7): st.add("rubber", lathe([(0, -.008), (.022, -.008, .003), (.022, .008, .003), (0, .008)], 16, axis="x").turn("y", 40).move(.152*cos(a), .022, .152*sin(a)))
    for name, at in (("old", OLD), ("new", NEW)):
        b = shop.fixture(f"{name}_bottle", at=at, yaw=(6 if name == "old" else -14), moves=True, casts=name == "old", states="night")
        cylinder(b)
        handwheel(shop.fixture(f"{name}_wheel", at=(0, .744, 0), moves=True, casts=False, parent=f"{name}_bottle", states="night"))
    # Regulator: its origin is the end of the outlet, it goes on towards +Z.
    r = shop.fixture("regulator", at=(OLD[0], OLD[1]+VALVE, OLD[2]+.030), yaw=6, moves=True, casts=False, states="night", corner=.03)
    r.add("brass", lathe([(.0060, -.004), (.0060, .036), (.011, .038), (.011, .052, .002), (0, .052)], 18, axis="z"))
    r.add("chrome", lathe([(.0, .044), (.026, .046, .004), (.029, .060, .003), (.029, .088, .003), (.020, .100, .004), (0, .102)], 34, axis="z"), lathe([(.008, 0), (.008, .050)], 16).move(0, .024, .070), lathe([(.0075, 0), (.0075, .034)], 14).point(( -1, 0, 0)).move(-.026, 0, .070) if hasattr(Mesh, "point") else point(lathe([(.0075, 0), (.0075, .034)], 14), (-1, 0, 0)).move(-.026, 0, .070))
    r.add("enamel_black", lathe([(.0165, .098), (.0185, .101, .002), (.0185, .124, .003), (0, .126)], 12, axis="z").kept(.2))
    # The gauge looks up at whoever bends over it.
    dial = [lathe([(0, -.014), (.024, -.013, .003), (.0275, -.006, .002), (.0275, .006, .0015), (.0250, .0075, .001), (.0248, .0040)], 40, axis="z")]
    tip = lambda m: m.turn("x", -38).move(0, .092, .078)
    r.add("brass", *[tip(m) for m in dial])
    r.add("print", tip(papers.card("dial").move(0, 0, .0030)))
    r.add("glass", tip(lathe([(.0248, .0066), (.012, .0082), (0, .0086)], 32, axis="z")))
    # Flow meter and the cup where the gas goes through water.
    r.add("clear", lathe([(.009, -.034), (.0115, -.030), (.0115, .052, .002), (.008, .058)], 20).move(-.066, .010, .070))
    r.add("chrome", lathe([(0, .056), (.013, .057, .002), (.013, .068, .002), (0, .070)], 18).move(-.066, .010, .070), lathe([(0, -.046), (.013, -.045, .002), (.013, -.030, .002), (0, -.029)], 18).move(-.066, .010, .070),
          point(lathe([(0, 0), (.008, 0), (.010, .004, .001), (.010, .016, .002), (0, .017)], 12), (0, 0, 1)).move(-.066, -.020, .080))
    r.add("bakelite", lathe([(0, -.052), (.030, -.053, .003), (.031, -.068, .003), (0, -.069)], 30).move(-.066, 0, .070))
    r.add("frosted", lathe([(.029, -.068), (.032, -.076), (.032, -.150, .006), (0, -.156)], 32).move(-.066, 0, .070))
    r.add("ivory", lathe([(0, -.062), (.005, -.062), (.004, -.085), (0, -.086)], 10).move(-.026, .003, .070))
    nut = shop.fixture("collar", at=(0, 0, .018), moves=True, casts=False, parent="regulator", states="night")
    nut.add("brass", lathe([(.0110, -.014), (.0195, -.013), (.0195, .012), (.0170, .015), (.0075, .015)], 6, .0010, axis="z").kept(.4))
    n = shop.fixture("needle", at=(0, .092, .078), moves=True, casts=False, parent="regulator", states="night")
    n.add("enamel_black", plate([(-.0006, .0195), (.0006, .0195), (.0017, -.007), (-.0017, -.007)], .0005).move(0, 0, .0046).turn("x", -38), lathe([(0, 0), (.0024, 0), (.0024, .0016), (0, .002)], 10, axis="z").move(0, 0, .0042).turn("x", -38))
    w = shop.fixture("wrench", at=(OLD[0]+.098, .560, OLD[2]+.030), yaw=68, moves=True, casts=False, states="night")
    shape = [(-.115, -.0085), (.060, -.0100), (.082, -.026), (.112, -.026), (.114, -.0170), (.092, -.0150), (.092, .0150), (.114, .0170), (.112, .026), (.082, .026), (.060, .0100), (-.115, .0085), (-.122, 0)]
    w.add("nickel", plate(shape, .0075, .0018).turn("z", -90))
    w.add("nickel", tube([(.006*cos(a), .118+.010*sin(a), 0) for a in np.linspace(0, 2*pi, 15)[:-1]], .0010, .0010, 5, closed=True), tube([(0, .127, 0), (-.012, .160, .004), (-.030, .185, .006)], .0015, .0015, 5))


def night_stand():
    fx = shop.fixture("night_stand", at=(STAND_AT[0], 0, STAND_AT[1]), corner=.4)
    fx.add("varnish", board(.44, .022, .36, .005).move(0, .629, .0))
    for x in (-.200, .200): fx.add("varnish", board(.018, .52, .33, .002).move(x, .36, 0))
    fx.add("varnish", board(.40, .018, .33, .002).move(0, .11, 0), board(.40, .50, .012, .001).move(0, .36, -.155), board(.375, .135, .018, .004).move(0, .545, .160), board(.40, .018, .33, .002).move(0, .465, 0))
    fx.add("brass", lathe([(0, 0), (.006, 0), (.006, .012), (.014, .018, .003), (.012, .026, .003), (0, .028)], 18, axis="z").move(0, .545, .168))
    for x in (-.19, .19):
        for z in (-.14, .14): fx.add("varnish", lathe([(0, 0), (.011, 0, .002), (.017, .10), (0, .10)], 12).move(x, 0, z))
    fx.add("card", box(.13, .035, .19, .003).turn("y", 12).move(-.05, .137, .03))
    top = .6405
    t = shop.fixture("bedside", at=(STAND_AT[0], top, STAND_AT[1]), corner=.05)
    t.add("print", papers.card("pad", curl=.006).turn("x", -90).turn("y", -10).move(-.122, .0065, .085))
    t.add("paper", box(.100, .0058, .150, .0006).turn("y", -10).move(-.122, .0030, .085))
    # A tumbler, half full, and what he takes at night.
    t.add("tumbler", lathe([(0, .002), (.028, .002, .002), (.034, .100)], 28, .001).move(.155, 0, -.095))
    t.add("clear", tube([(.0332*cos(a)+.155, .1004, .0332*sin(a)-.095) for a in np.linspace(0, 2*pi, 29)[:-1]], .0008, .0008, 5, closed=True), tube([(.0272*cos(a)+.155, .0016, .0272*sin(a)-.095) for a in np.linspace(0, 2*pi, 29)[:-1]], .0007, .0011, 5, closed=True))
    t.add("tumbler", lathe([(0, .0062), (.0270, .0062)], 28, .0004).move(.155, 0, -.095))
    t.add("water", lathe([(0, .058), (.0290, .058)], 28, .0004).move(.155, 0, -.095))
    for x, z, s in ((.070, -.120, 1.), (.105, -.060, .86)):
        t.add("bakelite", lathe([(0, 0), (.0165*s, 0, .002), (.0165*s, .050*s, .001), (0, .050*s)], 24).move(x, 0, z))
        t.add("ivory", lathe([(0, .049*s), (.0185*s, .049*s, .001), (.0185*s, .064*s, .002), (0, .065*s)], 24).move(x, 0, z))
        t.add("print", sheet(lambda u, v, s=s: (.0168*s*np.sin((u-.5)*3.6), .006+.036*s*v, .0168*s*np.cos((u-.5)*3.6)), 10, 1, papers.cell("pills"), back=False).turn("y", 20).move(x, 0, z))
    # Spectacles of thin dark wire, folded: the temples lie crossed underneath, the lenses look up.
    lay = lambda m: m.turn("x", -5).turn("y", 11).move(.022, .0002, .134)
    glass_at = lambda k, f=1.: [(k*.0350+.0262*f*cos(a)*(1+.06*sin(a)*k*cos(a)), .0112, -.0212*f*sin(a)-.0030*f*max(0., -sin(a))**2*abs(cos(a))) for a in np.linspace(0, 2*pi, 31)[:-1]]
    for k in (-1, 1):
        t.add("wire", lay(tube(glass_at(k), .00062, .00062, 6, closed=True)), lay(box(.0050, .0030, .0052, .0006).move(k*.0635, .0104, -.0100)))
        rim = np.array(glass_at(k, .985)); mid = np.array([[k*.0350, .0122, 0.]])
        n = len(rim); disc = Mesh(np.concatenate([mid, rim]), np.tile([0., 1., 0.], (n+1, 1)), [(0, i+1, (i+1) % n+1) for i in range(n)])
        t.add("glass", lay(disc))
        t.add("ivory", lay(box(.0022, .0048, .0082, .0010).move(k*.0092, .0076, .0030)))
    t.add("wire", lay(tube([(-.0094, .0112, -.0030), (0, .0126, -.0058), (.0094, .0112, -.0030)], .00062, .00062, 6)), lay(tube([(-.0230, .0112, -.0196), (0, .0121, -.0222), (.0230, .0112, -.0196)], .00062, .00062, 6)))
    for k, low in ((-1, .0036), (1, .0014)):
        t.add("wire", lay(tube([(k*.0640, .0100, -.0104), (k*.0600, low+.0034, -.0122), (k*.0400, low+.0008, -.0128), (-k*.0300, low, -.0112), (-k*.0400, low, -.0090)], .00062, .00080, 6)))
        t.add("bakelite", lay(tube([(-k*.0290, low, -.0113), (-k*.0400, low, -.0090), (-k*.0510, low, -.0020), (-k*.0590, low, .0085), (-k*.0630, low, .0190)], [.0011, .0014, .0015, .0016, .0012], [.0011, .0013, .0014, .0014, .0011], 6, caps=True)))


def telephone():
    """A black desk set. The receiver is a part of its own."""
    at, yaw = (STAND_AT[0]+.015, .6405, STAND_AT[1]-.035), 14
    fx = shop.fixture("telephone", at=at, yaw=yaw, corner=.04)
    def skin(p):
        t = np.clip((p[:, 2]+.105)/.21, 0, 1); q = p.copy()
        up = np.clip(p[:, 1]/.095, 0, 1)
        q[:, 1] = p[:, 1]*(1-.62*t**1.15)
        q[:, 0] = p[:, 0]*(1-.18*up); q[:, 2] = p[:, 2]*(1-.10*up)
        return q
    fx.add("bakelite", box(.190, .095, .215, .012, 3, cut=(4, 3, 6)).move(0, .0525, 0).warp(skin), *[box(.022, .030, .034, .005, 2).move(x, .102, -.062) for x in (-.052, .052)])
    fx.add("chrome", *[lathe([(0, 0), (.005, 0), (.005, .008, .001), (0, .009)], 10).move(x, .098, -.040) for x in (-.040, .040)])
    lean = lambda m: m.turn("x", -72).move(0, .066, .030)
    fx.add("bakelite", lean(lathe([(0, .002), (.050, .002, .001), (.052, 0, .001)], 40, axis="z")))
    fx.add("enamel_white", lean(lathe([(.030, .0030), (.048, .0030)], 40, .0002, axis="z")))
    holes = [lathe([(0, .0034), (.0070, .0034)], 14, .0001, axis="z").move(.0365*cos(a), .0365*sin(a), 0) for a in np.radians(np.arange(10)*30-20)]
    fx.add("seal", *[lean(h) for h in holes])
    fx.add("steel", lean(lathe([(.0225, .0062), (.0275, .0060, .001), (.0475, .0060, .001), (.0480, .0045)], 40, axis="z")).shade(.8) if False else lean(tube([(.0475*cos(a), .0475*sin(a), .0048) for a in np.linspace(0, 2*pi, 41)[:-1]], .0012, .0012, 6, closed=True)))
    fx.add("print", lean(papers.card("number", size=(.034, .034)).move(0, 0, .0045)))
    fx.add("rubber", *[lathe([(0, 0), (.010, 0), (.010, .006), (0, .006)], 10).move(x, 0, z) for x in (-.075, .075) for z in (-.085, .085)])
    r = shop.fixture("receiver", at=(at[0]+.0605*sin(radians(yaw))*-1, at[1]+.128, at[2]-.0605*cos(radians(yaw))), yaw=yaw, moves=True, corner=.03)
    grip = curve([(-.088, -.010, 0), (-.066, .012, 0), (0, .020, 0), (.066, .012, 0), (.088, -.010, 0)], 6)
    r.add("bakelite", tube(grip, .0135, .0115, 14, up=(0, 0, 1), caps=True), *[lathe([(0, .012), (.022, .010, .006), (.030, -.004, .004), (.0305, -.018, .002), (.026, -.022, .002), (0, -.0225)], 28).turn("z", s*14).move(s*.092, -.006, 0) for s in (-1, 1)])
    # The cord: from the left side of the set over the table to the mouth piece.
    way = curve([(-.094, .076-.128, .040), (-.118, .009-.128, .052), (-.140, .0085-.128, .010), (-.138, .0085-.128, -.050), (-.122, .030-.128, -.078), (-.104, -.034, -.010+.004)], 60)
    way = way[np.linspace(0, len(way)-1, 330).astype(int)]
    turn = np.linspace(0, 58*2*pi, len(way))
    ahead = np.gradient(way, axis=0); ahead /= np.maximum(np.linalg.norm(ahead, axis=1, keepdims=True), 1e-9)
    u = np.cross(ahead, [0, 1., 0]); u /= np.maximum(np.linalg.norm(u, axis=1, keepdims=True), 1e-9)
    w = np.cross(ahead, u)
    swing = .0050*np.minimum(1, np.minimum(turn, turn[-1]-turn)/6)[:, None]
    r.add("cord", tube(way+swing*(np.cos(turn)[:, None]*u+np.sin(turn)[:, None]*w), .0015, .0015, 5))


def heater():
    fx = shop.fixture("heater", at=(1.82, 0, -.275), corner=.5)
    fx.add("enamel_brown", box(.90, .56, .30, .018, 2).move(0, .40, 0), box(.84, .10, .24, .004).move(0, .07, 0))
    fx.add("enamel_brown", *[run([(0, 0), (.018, .004), (.020, .010), (.002, .016)], -.40, .40, .001).turn("y", 180).move(0, .20+i*.034, -.150) for i in range(6)])
    fx.add("seal", *[box(.80, .010, .002, .0005).move(0, .196+i*.034, -.1505) for i in range(6)])
    fx.add("chrome", mitred([(0, 0), (.012, 0), (.012, .008), (0, .010)], [(-.10, -.055), (.10, -.055), (.10, .055), (-.10, .055)]).turn("y", 180).move(-.18, .545, -.150))
    fx.add("pilot", quad((-.08, .490, -.1512), (0, .110, 0), (-.20, 0, 0)).shade(lambda p: np.clip(.15+1.3*np.exp(-((p[:, 1]-.50)/.05)**2), 0, 1)))
    fx.add("enamel_black", *[lathe([(0, 0), (.022, 0, .002), (.020, .020, .003), (0, .022)], 18, axis="z").turn("y", 180).move(x, .56, -.150) for x in (.20, .30)])
    fx.add("steel", *[box(.30, .004, .012, .001).move(-.18, .684, z) for z in (-.08, -.04, 0, .04, .08)])


def dresser():
    fx = shop.fixture("dresser", at=(2.635, 0, -1.95), corner=.5)
    fx.add("varnish", board(.46, .024, 1.02, .005).move(0, .738, 0), board(.42, .60, .98, .003).move(.01, .42, 0), board(.40, .10, .94, .002).move(.02, .06, 0))
    for i in range(3):
        for z in (-.245, .245):
            fx.add("varnish", board(.018, .172, .465, .005).move(-.205, .235+i*.190, z))
            fx.add("brass", tube(curve([(0, 0, -.045), (-.022, -.008, -.036), (-.022, -.008, .036), (0, 0, .045)], 4), .0030, .0030, 7).move(-.214, .240+i*.190, z))
    tv = shop.fixture("television", at=(2.62, .751, -1.78), yaw=-82, corner=.2)
    def tube_face(u, v): return (u-.5)*.375, .235+(v-.5)*.285, .212+.018*np.clip((1-(2*u-1)**2)*(1-(2*v-1)**2), 0, 1)**.7
    tv.add("walnut", box(.52, .40, .34, .010, 2).move(0, .215, 0))
    tv.add("black", mitred([(-.024, 0), (.0, .002), (.018, .016), (.052, .016), (.054, 0)], [(-.188, .093), (.188, .093), (.188, .378), (-.188, .378)]).move(-.030, 0, .170).like(*(lambda m: (m.p, m.n))(mitred([(-.024, 0), (.0, .002), (.018, .016), (.052, .016), (.054, 0)], [(-.188, .093), (.188, .093), (.188, .378), (-.188, .378)]).move(-.030, 0, .170))))
    tv.add("tube_dark", sheet(tube_face, 14, 12, back=False).move(-.030, 0, -.030))
    for y, r in ((.33, .021), (.26, .021)): tv.add("enamel_black", lathe([(0, 0), (r, 0, .002), (r*.9, .018, .002), (0, .019)], 18, axis="z").move(.222, y, .172))
    tv.add("seal", *[box(.040, .0035, .001, .0003).move(.222, .10+i*.0085, .1705) for i in range(12)])
    tv.add("chrome", lathe([(0, 0), (.030, 0, .003), (.022, .018, .006), (0, .022)], 24).move(0, .415, -.05), *[tube([(0, .43, -.05), (x, .43+.44, -.05-.02*x)], .0018, .0009, 6) for x in (-.26, .20)])
    o = shop.fixture("on_dresser", at=(2.60, .751, -1.95), corner=.06)
    o.add("print", papers.card("guide", curl=.010).turn("x", -90).turn("y", -70).move(-.10, .0012, -.375))
    o.add("chrome", lathe([(.052, 0, .003), (.060, .10), (.058, .165, .003), (.054, .166)], 32).move(.06, 0, .36), lathe([(0, .004), (.050, .004), (.056, .165)], 32).like(*(lambda m: (m.p, -m.n))(lathe([(0, .004), (.050, .004), (.056, .165)], 32))).move(.06, 0, .36))
    o.add("glass", lathe([(.030, .012, .003), (.052, .010, .003), (.056, .030, .003), (.046, .030, .002), (.040, .014)], 28).move(-.09, 0, .30))
    p = shop.fixture("on_walls", corner=.4)
    p.add("walnut", mitred([(0, 0), (0, .016), (.022, .022), (.030, .014), (.030, 0)], [(-.25, -.18), (.25, -.18), (.25, .18), (-.25, .18)]).turn("y", -90).move(W1-.002, 1.56, -1.95))
    p.add("print", papers.card("picture").shade((.24, .23, .19)).turn("y", -90).move(W1-.008, 1.56, -1.95))
    p.add("glass", quad((0, -.18, -.25), (0, 0, .50), (0, .36, 0)).turn("y", 0).move(W1-.016, 1.56, -1.95))
    p.add("print", papers.card("calendar", bend=.006).move(1.345, 1.50, P0+.004), papers.card("oxygen").move(.945, 1.62, P0+.018) if False else papers.card("oxygen").turn("y", 90).move(W0+.004, 1.62, -3.30))
    p.add("walnut", mitred([(0, 0), (0, .012), (.014, .014), (.018, .008), (.018, 0)], [(-.1015, -.1395), (.1015, -.1395), (.1015, .1395), (-.1015, .1395)]).turn("y", 180).move(.80, 1.50, S-.001))
    p.add("print", papers.card("rules").turn("y", 180).move(.80, 1.50, S-.006))
    put(p, switchplate(1), (-.665, 1.20, S), 180); put(p, outlet(), (2.55, .30, P0+.001)); put(p, outlet(), (W1, .30, -.80), -90)
    # Four hooks, his coat and his cap.
    h = shop.fixture("coat_rack", at=(W0, 1.68, -2.05))
    h.add("varnish", board(.022, .085, .74, .005).move(.011, 0, 0))
    for z in (-.27, -.09, .09, .27): h.add("brass", tube(curve([(.022, .012, z), (.055, .020, z), (.080, .040, z), (.084, .058, z)], 4), .0045, .0040, 8, caps=True), tube(curve([(.022, -.008, z), (.045, -.030, z), (.060, -.022, z)], 4), .0042, .0036, 8, caps=True), lathe([(0, 0), (.013, 0, .001), (.011, .004, .001), (0, .005)], 14, axis="x").move(.021, 0, z))
    peg = [tube([(.02, 0, 0), (.085, .012, 0)], .012, .012, 10).move(W0, 1.68, -2.14)]
    coat()
    h.add("brass", tube([(.084, .058, -.09), (.083, .066, -.09)], .0046, .0046, 8, caps=True))


shop.stock("lining", part("0b0a09", .95, 0., "cloth"))
shop.stock("ghost", part("6a6a66", .95, 0., "cloth", thin=.01))
shop.stock("wool_coat", laid("blanket", (.50, .50), by="uv", tint=(1.05, .88, .70), sheen=.35))
shop.stock("tile_black", part("1d1c1b", .40))
shop.stock("wire", part("15110d", .50, 0., "plastic"))		# Enamel chips along its edges, and wire is all edge.
shop.stock("tile_white", part("b4ae9b", .44))


def coat():
    """His overcoat, hung up by its loop: sloping shoulders, two empty sleeves, the front ajar.
    Worked out in (out from the wall, down from the hook, along the wall), all in metres."""
    from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
    g = shop.fixture("coat", corner=.06)
    x0, y0, z0 = W0+.004, 1.742, -2.14
    here = lambda q: np.stack([x0+q[..., 0], y0-q[..., 1], z0+q[..., 2]+.012*np.sin(q[..., 1]*2.6)+.018*q[..., 1]], -1)
    f, k = lumps(31, .20), lumps(32, .075)
    long = 1.06
    fold_u = lambda h: np.interp(h, [0, .06, .43], [.050, .043, .012])		# Where the lapels turn over.
    t, c = np.meshgrid(np.r_[0, .015, .035, .06, .09, .125, .165, .21, .26, np.linspace(.32, 1, 13)], np.linspace(-.17, 2*pi+.17, 62), indexing="ij")
    a = pi/2-c											# From one front edge round the back to the other.
    wide = np.interp(t, [0, .03, .07, .11, .17, .30, .60, 1], [.050, .060, .092, .135, .172, .184, .196, .232])
    deep = np.interp(t, [0, .10, .25, .60, 1], [.036, .044, .056, .066, .086])
    co, si = np.cos(a), np.sin(a)
    skirt = np.clip((t-.36)/.64, 0, 1)
    folds = 1+skirt*(.20*np.sin(5*a+.9)+.13*np.sin(9*a+2.)+.07*np.sin(15*a+.4))
    lap = .010*np.clip((c-5.2)/1., 0, 1)
    u, w = np.sign(co)*np.abs(co)**.86*wide*(1+.35*(folds-1)), .008+deep+np.sign(si)*np.abs(si)**.72*deep*folds+lap
    h = t*long+np.interp(t, [0, .05, .16, .5, 1], [0, .02, .085, .070, .040])*np.abs(co)**1.6
    # It hangs from one point: folds run from there over the chest.
    ray = np.arctan2(u, h+.03)
    w += (si > 0)*.0085*np.sin(ray*17+1.3)*np.exp(-((h-.24)/.17)**2)
    q = np.stack([w, h, u], -1).reshape(-1, 3)
    w += (.0080*f(q)+.0030*k(q)).reshape(t.shape)*np.clip(t/.1, 0, 1)
    # Between the lapels one looks in at its back.
    vee = (si > 0)*(h < .43)*np.clip((fold_u(h)-np.abs(u))/.012, 0, 1)
    w = np.maximum(w-.050*vee, .003)
    w += .034*np.clip((c-5.55)/.9, 0, 1)**2*t**1.5							# The upper edge stands off at the hem.
    body = np.stack([w, h, u], -1)
    m = Cloth(here(body)[:, ::-1], np.stack([c/(2*pi)*1.36, -t*long], -1)[:, ::-1]).mesh()
    dark = 1-.80*vee[:, ::-1].reshape(-1)
    g.add("wool_coat", outwards(m, None).shade(dark) if len(m.p) == dark.size else outwards(m, None))
    face = si.reshape(-1) > .02
    flat = body.reshape(-1, 3)[face]
    near, far = LinearNDInterpolator(flat[:, [1, 2]], flat[:, 0]), NearestNDInterpolator(flat[:, [1, 2]], flat[:, 0])
    def front(h, u):
        v = near(h, u)
        return np.where(np.isnan(v), far(h, u), v)
    def leaf(h, u, off, uv):
        """A piece that lies on the chest, off metres above it."""
        return Cloth(here(np.stack([np.maximum(front(h, u), front(h, u*1.06))+off, h, u], -1)), uv).mesh()
    lay = lambda m: outwards(m, (1, 0, 0))
    pressed = lambda m, tone: m.shade(tone.reshape(-1)) if len(m.p) == tone.size else m		# Edges that an iron has gone over are darker.
    for way in (-1, 1):
        # The lapel: rolled over along its fold, broad at the notch, gone at the first button.
        d, r = np.meshgrid(np.linspace(0, 1, 15), np.linspace(0, 1, 7), indexing="ij")
        hh = .075+.355*d
        broad = np.interp(d, [0, .07, .16, 1], [.058, .078, .080, .004])
        uu = fold_u(hh)+broad*r
        hh = hh-.020*r*np.clip(1-d*6, 0, 1)+.010*r
        roll = .005+.014*np.sin(np.clip(r*1.25+.12, 0, 1)*pi)*np.clip(1.15-d, 0, 1)
        g.add("wool_coat", pressed(lay(leaf(hh, way*uu, roll, np.stack([r*.09+way*.3+.6, -hh], -1))), np.interp(r, [0, .17, .8, 1], [.70, 1, 1, .50])))
        # A flap over the pocket.
        d, r = np.meshgrid(np.r_[-.5, -.47, np.linspace(-.37, .37, 7), .47, .5], [0, .07, .2, .45, .7, .92, 1], indexing="ij")
        flap = lambda r: (.700+.056*r+way*.010*d-.03*d*way, way*.112+d*.150)
        g.add("wool_coat", pressed(lay(leaf(*flap(r), .0045+.004*r, np.stack([d*.15+way*.2, -r*.056], -1))), np.interp(r, [0, .07, .92, 1], [.40, 1, 1, .50])*np.interp(np.abs(d), [.47, .5], [1, .55])))
        g.add("lining", lay(leaf(*flap(.90+.155*r), .0016, np.stack([d, r], -1))))		# The dark under its edge.
    # The collar goes round behind the hook in one piece and ends in the notch over each lapel.
    side = [(.096, .070, .046), (.083, .022, .061), (.046, -.008, .063), (.015, -.018, .032)]
    rim = [(.074, .104, .121), (.058, .082, .119), (.030, .060, .104), (.007, .046, .054)]
    around = lambda half, back: curve(half+[back]+[(x, y, -z) for x, y, z in half[::-1]], 5)
    fold, edge = around(side, (.011, -.020, 0)), around(rim, (.005, .043, 0))
    r = np.linspace(0, 1, 7)[None, :, None]
    lift = np.sin(np.clip(r*1.05+.10, 0, 1)*pi)*np.array([.011, -.013, 0])
    ring = fold[:, None]*(1-r)+edge[:, None]*r+lift
    along = np.linspace(0, .42, len(fold))[:, None]+0*r[..., 0]
    m = Cloth(here(ring), np.stack([along, .8-.075*r[..., 0]+0*along], -1)).mesh()
    g.add("wool_coat", pressed(outwards(m, (0, 1, 0)), np.interp(r[..., 0]+0*along, [0, .17, .83, 1], [.75, 1, 1, .55])))
    # Two sleeves, set in below the slope of the shoulder.
    for way, seed in ((1, 3), (-1, 8)):
        l, fine = lumps(seed, .13), lumps(seed+20, .045)
        path = curve([(.060, .118, way*.128), (.082, .185, way*.186), (.092, .32, way*.222), (.092, .50, way*.232), (.104, .67, way*(.224+.006*seed/8)), (.120, .800, way*.208)], 6)
        n = len(path); v = np.linspace(0, 1, n)
        bent = np.exp(-((v-.56)/.13)**2)
        ra = np.interp(v, [0, .05, .13, .5, 1], [.022, .046, .058, .054, .050])
        rb = np.interp(v, [0, .05, .13, .5, 1], [.022, .038, .047, .042, .040])
        sleeve = tube(here(path), ra*(1-.05*bent), rb, 18, up=(1, 0, 0))
        # Cloth that has kept the bend of an elbow lies in rings there.
        ringed = np.sin(sleeve.p[:, 1]*88+3*l(sleeve.p*[3, .4, 3]))
        along = np.interp(y0-sleeve.p[:, 1], path[:, 1], bent)
        r = sleeve.p+sleeve.n*(.0050*l(sleeve.p)+.0045*ringed*along+.0016*fine(sleeve.p))[:, None]
        sleeve = sleeve.like(r, sleeve.n)
        sleeve.uv = np.stack([np.arctan2(sleeve.n[:, 0], sleeve.n[:, 2])*.055, sleeve.p[:, 1]], 1)
        g.add("wool_coat", soft_normals(outwards(sleeve), crease=75))
        end, ahead = here(path[-1:])[0], here(path[-1:])[0]-here(path[-2:-1])[0]
        ahead /= np.linalg.norm(ahead)
        g.add("lining", point(lathe([(.043, .0), (.028, -.012), (0, -.016)], 18), -ahead).move(*(end-ahead*.004)))
        for i in range(3): g.add("bakelite", point(lathe([(0, 0), (.0075, 0), (.0075, .0025, .0008), (0, .003)], 10), (.62, 0, way*.78)).move(end[0]+.026, end[1]+.030+i*.020, end[2]+way*.036))
    # Buttons along the edge that lies on top. Under it lies the other one, which must not count.
    over = body.reshape(-1, 3)[(si.reshape(-1) > .02) & (c.reshape(-1) > pi)]
    front = NearestNDInterpolator(over[:, [1, 2]], over[:, 0])
    for hh in (.455, .610, .765):
        uu = -.030
        round_ = np.array([(hh+i*.012, uu+j*.012) for i in (-1, 0, 1) for j in (-1, 0, 1)])
        at = here(np.array([front(round_[:, 0], round_[:, 1]).max()+.0015, hh, uu]))
        g.add("bakelite", lathe([(0, 0), (.0135, 0), (.0135, .003, .001), (.009, .0045, .001), (0, .0035)], 16, axis="x").move(*at))


def mirrored(mesh):
    return Mesh(mesh.p*[-1, 1, 1], mesh.n*[-1, 1, 1], mesh.t, mesh.e, mesh.uv, mesh.tone)


def door():
    """The leaf, modelled with its hinge at the left and hung at the right as one comes in."""
    d = shop.fixture("door", at=(DOOR[0]+DOOR[2]-.004, 0, S+.020), moves=True, casts=False, corner=.6)
    w, h, t = .892, 2.040, .040
    d.add("trim", board(w, h, t, .002).move(w/2, h/2+.006, 0))
    for x0, x1, y0, y1 in ((.11, w-.11, .20, .86), (.11, w-.11, 1.02, 1.90)):
        for face in (0, 180):
            m = mitred([(-.020, .0), (-.016, .006), (0, .009), (.010, .004), (.012, 0)], [(-(x1-x0)/2, -(y1-y0)/2), ((x1-x0)/2, -(y1-y0)/2), ((x1-x0)/2, (y1-y0)/2), (-(x1-x0)/2, (y1-y0)/2)])
            m.uv = np.stack([m.p[:, 0], m.p[:, 1]], 1)
            d.add("trim", m.turn("y", face).move((x0+x1)/2, (y0+y1)/2, t/2 if face == 0 else -t/2))
    for s in (1, -1):
        for y, line in ((.96, [(0, 0), (.028, 0, .002), (.026, .006, .002), (.012, .010), (.011, .030), (.024, .040, .006), (.026, .054, .006), (0, .062)]), (1.14, [(0, 0), (.022, 0, .002), (.020, .012, .003), (0, .014)])):
            d.add("brass", lathe(line, 26, axis="z").turn("y", 0 if s > 0 else 180).move(w-.065, y, s*t/2))
    d.add("brass", box(.030, .0085, .012, .002).move(w-.065, 1.14, -t/2-.020))
    d.add("brass", *[knuckle(.0065, .020).move(-.004, y, -t/2-.002) for y in (.24, 1.03, 1.82)])
    # The chain hangs where she took it off.
    d.add("brass", box(.030, .115, .004, .001).turn("z", 90).move(w-.115, 1.36, -t/2-.002), box(.110, .010, .003, .0006).move(w-.115, 1.366, -t/2-.005))
    d.add("brass", lathe([(0, 0), (.009, 0), (.009, .003), (0, .003)], 14, axis="z").turn("y", 180).move(w/2, 1.52, -t/2), lathe([(0, 0), (.009, 0), (.009, .003), (0, .003)], 14, axis="z").move(w/2, 1.52, t/2))
    for stock in d.parts: d.parts[stock] = [mirrored(m) for m in d.parts[stock]]
    c = shop.fixture("door_chain")
    c.add("brass", box(.028, .060, .004, .001).move(-.52, 1.37, S-.017), cable((-.52, 1.352, S-.020), (-.522, 1.12, S-.020), slack=0, r=.0028, n=6, cuts=30))


def bathroom():
    d = shop.fixture("bath_door", at=(BATH[0]+.004, 0, P1+.020), yaw=38, corner=.6)
    d.add("trim", board(.650, 1.985, .034, .002).move(.325, .998, 0))
    d.add("brass", *[lathe([(0, 0), (.024, 0, .002), (.011, .008), (.011, .026), (.024, .040, .006), (0, .052)], 22, axis="z").turn("y", f).move(.595, .96, .017 if f == 0 else -.017) for f in (0, 180)])
    b = shop.fixture("basin", at=(2.10, 0, N))
    b.add("porcelain", box(.50, .055, .40, .022, 3).move(0, .80, .215), box(.50, .13, .035, .012, 2).move(0, .87, .022), lathe([(.085, 0), (.075, .10), (.070, .60), (.110, .775)], 24).move(0, 0, .16), box(.36, .10, .28, .045, 3).move(0, .755, .215))
    b.add("seal", quad((-.17, .8282, .35), (.34, 0, 0), (0, 0, -.24)).shade(3.4))
    b.add("chrome", *[lathe([(0, 0), (.018, 0, .002), (.014, .030, .002), (.024, .040, .003), (0, .046)], 16).move(x, .828, .070) for x in (-.09, .09)], tube(curve([(0, .828, .065), (0, .90, .075), (0, .905, .15), (0, .885, .165)], 4), .009, .009, 10))
    b.add("enamel_white", box(.42, .56, .10, .006).move(0, 1.52, .050)); b.add("silvered", quad((-.19, 1.26, .1012), (.38, 0, 0), (0, .52, 0)))
    t = shop.fixture("toilet", at=(2.60, 0, -4.86), yaw=-90)
    t.add("porcelain", box(.46, .36, .19, .02, 3).move(0, .60, -.16), box(.48, .035, .21, .012, 2).move(0, .797, -.16), lathe([(.13, 0), (.10, .12), (.13, .26), (.19, .37, .01), (.19, .392, .008), (0, .392)], 28).move(0, 0, .13))
    t.add("ivory", lathe([(0, .396), (.200, .396, .004), (.198, .414, .006), (0, .418)], 32).move(0, 0, .13))
    r = shop.fixture("towel", corner=.07)
    r.add("chrome", tube([(1.405, 1.25, -5.30), (1.455, 1.25, -5.30), (1.455, 1.25, -4.72), (1.405, 1.25, -4.72)], .007, .007, 10))
    p = np.linspace(0, 1, 26)
    y = np.where(p < .5, 1.25-.50*(1-p*2), 1.25-.42*(p*2-1)); x = np.where(p < .5, 1.445, 1.466)
    s = np.linspace(-.21, .21, 9)
    f = lumps(9, .16)
    rows = np.array([[(a+.006*f(np.array([[0, b, c]]))[0], b, -5.02+c) for c in s] for a, b in zip(x, np.minimum(y, 1.258))])
    r.add("towel", grid(rows, np.stack([np.broadcast_to(s, rows.shape[:2]), np.broadcast_to(p[:, None]*.92, rows.shape[:2])], -1)))
    c = shop.fixture("ceiling_lamp", at=(1.02, H, -2.0))
    c.add("brass", lathe([(0, 0), (.110, 0, .002), (.105, -.022, .004), (0, -.024)], 32)); c.add("porcelain", lathe([(.100, -.020), (.125, -.050), (.105, -.095), (.050, -.122), (0, -.128)], 36, .003))
    c.add("brass", lathe([(0, -.126), (.012, -.128, .002), (.008, -.144, .003), (0, -.148)], 14))


if __name__ == "__main__":
    for f in (shell, window, alcove, made_bed, people, chair, oxygen, night_stand, telephone, heater, dresser, door, bathroom): f()
    shop.export()
