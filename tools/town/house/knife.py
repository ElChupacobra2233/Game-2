"""What the kitchen of Alice Dunn's house has only for whoever can hold a knife: python tools/town/house/knife.py

A breadboard with its crumbs in the place of the tablet cutter, and a drawer under the
drainboard with what lies in it. All of it is a model of its own, game/town/house/knife.glb,
and stands in no trace: the rooms, their light and every picture of them stay what they are
while nobody is to see the knife. It takes its light from the volume of the place. What a
trace would have known, how open a corner lies and the shade of the board on the table, is
worked out here with rays.

    python tools/town/house/knife.py [--sheet] [--settle]     # --sheet paints the board again, --settle fills the drawer anew:
                                                             # then IN_DRAWER in place.gd wants the last line. Wants embreex, scipy and, for --settle, bpy
"""
import json
import sys
from math import cos, pi, sin
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1]/"kit")]
import sheets
from sheets import Sheet, cover, fade, grain, lerp, rgb
from shop import *

ROOT = Path(__file__).resolve().parents[3]		# the kit has a HERE of its own
BOARD = (1.150, 1.10, -4.662)
TURN = 3.
WIDE, LONG, THICK = .235, .420, .019
LAMP, FLAME = np.array([1.30, 1.305, -5.05]), .012
APRON = 1.140								# the lower edge of the drainboard's front
Z0, Z1 = -6.500, -5.960						# the case under it
FACE = 1.116								# where the front of the drawer stands
FRONT = (1.0105, 1.1155, -6.4700, -5.9900)	# bottom, top, north, south
DEEP = .43
OPEN = .285									# how far it is pulled out. place.gd has the same number


def paint_board():
    """Maple, scrubbed for forty years, cut on every day."""
    s = Sheet(.26, .46, 832, 1472, 19310307, wrap=(False, False))
    tone, pore = grain(s, .25, ring=.0062, knots=0)
    c = lerp(rgb("806345"), rgb("ad9371"), (.25+.75*tone)[..., None])
    c = cover(c, rgb("4c2f17"), .45*pore)
    broad = s.noise(.12, .012, 1.5)
    c = c*(1.+.07*broad)[..., None]
    x, y = np.broadcast_to(s.x, s.shape), np.broadcast_to(s.y, s.shape)
    middle = np.exp(-(((x-.13)/.075)**2+((y-.21)/.12)**2))
    # Paler and dry where the knife has been and the brush, brown grease towards the edges.
    c = cover(c, rgb("c0ab8a"), .55*middle*np.clip(.7+.3*broad, 0, 1))
    c = cover(c, rgb("47331f"), .68*np.clip(fade(.5, 1.6, 1.35-1.5*middle+.35*broad)*.8, 0, 1))
    cuts, fresh, h = np.zeros(s.shape), np.zeros(s.shape), np.zeros(s.shape)
    rng = np.random.default_rng(7)
    for k in range(560):
        cx, cy = rng.normal(.13, .043), rng.normal(.21, .072)
        a = rng.normal(.09, .13)+(pi/2 if rng.random() < .10 else 0)
        half = rng.uniform(.016, .070)*(.6 if k % 3 else 1.)
        wide = rng.uniform(.00016, .00042)
        i0, i1 = np.clip(np.array([cx-half-.002, cx+half+.002])/s.dx, 0, s.shape[1]).astype(int)
        j0, j1 = np.clip(np.array([cy-half-.002, cy+half+.002])/s.dy, 0, s.shape[0]).astype(int)
        if i1 <= i0 or j1 <= j0: continue
        u = (x[j0:j1, i0:i1]-cx)*cos(a)+(y[j0:j1, i0:i1]-cy)*sin(a)
        v = -(x[j0:j1, i0:i1]-cx)*sin(a)+(y[j0:j1, i0:i1]-cy)*cos(a)+rng.normal(0, .25)*u*u
        m = np.exp(-(v/wide)**2)*np.clip((half-np.abs(u))/.004, 0, 1)*rng.uniform(.35, 1.)
        (fresh if k % 7 == 0 else cuts)[j0:j1, i0:i1] = np.maximum((fresh if k % 7 == 0 else cuts)[j0:j1, i0:i1], m)
    c = cover(c, rgb("3a2412"), .78*cuts*np.clip(.75+.25*s.noise(.02, .002, 1.), 0, 1))
    c = cover(c, rgb("d6c6a6"), .55*fresh)
    ring = np.hypot(x-.182, y-.345)
    wet = np.exp(-((ring-.0335)/.0011)**2)*np.clip(.6+.5*s.noise(.03, .004, 1.), 0, 1)
    c = cover(c, rgb("3f2713"), .5*wet)
    crack = np.exp(-((x-.206-.0012*s.line(.1, .004, 1)[0][:, None])/.00035)**2)*fade(.30, .45, y)
    c = cover(c, rgb("1c110a"), .9*crack)
    h = tone*.00003-pore*.00004-.00026*(cuts+fresh)-.0009*crack+s.noise(.05, .006, 1.4)*.00004
    sheets.note = lambda *_: None			# in no trace, so nobody asks for its mean colour
    sheets.save(ROOT/"game/town/house/breadboard", s, c.astype(sheets.F), np.clip(.62+.12*middle+.10*unit_(broad)-.12*wet, .3, .9), h.astype(sheets.F), s.open(h.astype(sheets.F), .0012, .004))


def unit_(x): return np.clip(.5+.22*x, 0, 1)


shop = Shop("house")
for name, what in {
    "wood": laid("res://town/house/breadboard", (.26, .46), by="uv", wear=0.), "paint": laid("woodpaint", (.60, 2.40), tint=(.98, .98, .94), by="uv", wear=0.),
    "crumb": part("c9a878", .9), "crust": part("8a6138", .85), "flat": part("c0beb6", .24, 1., "metal"), "plated": part("a89a7c", .29, 1., "metal"), "tin": part("7c7a74", .48, 1., "metal"),
    "bone": part("b7a67f", .42, 0., "plastic"), "beech": part("8f6a3f", .66, 0., "wood"), "inside": part("76603f", .78, 0., "wood"), "liner": part("6b5d43", .82, 0., "paper"),
    "dark": part("0a0806", .95), "tallow": part("cfc4a0", .5, 0., "wax"), "cork": part("8d6b45", .9), "pull": part("a8a498", .30, 1., "metal"), "white": part("ffffff", .9), "stain": part("3c2f20", .95, 0., "paper"),
}.items(): shop.stock(name, what)


def block(a, b, r=.0025, seg=1):
    a, b = np.minimum(a, b), np.maximum(a, b)
    return box(*(b-a), r, seg, inner=9.).move(*((a+b)/2))


def lay(mesh, seed=0.):
    """Texture places in metres, the grain along the longest side."""
    k = int(np.argmax(np.ptp(mesh.p, axis=0)))
    others = [i for i in range(3) if i != k]
    n = np.abs(mesh.n)
    side = np.where(n[:, others[0]] > n[:, others[1]], others[1], others[0])
    out = mesh.like(mesh.p, mesh.n)
    out.uv = np.stack([mesh.p[np.arange(len(mesh.p)), side]+seed*.131, mesh.p[:, k]+seed*.717], 1)
    return out


# The board ----------------------------------------------------------------------

def board():
    m = plate(rounded(WIDE, LONG, .020, 6), THICK, .0035).turn("x", -90)
    # The middle is a millimetre lower than the rim, from the knife and the brush.
    top, end = np.abs(m.n[:, 1]) > .7, np.abs(m.n[:, 2]) > np.abs(m.n[:, 0])
    uv = np.where(top[:, None], m.p[:, [0, 2]], np.where(end[:, None], m.p[:, [0, 1]], m.p[:, [1, 2]]))
    m.uv = uv*[1, 1]+[WIDE/2+.0125, LONG/2+.020]
    fx = shop.fixture("board", BOARD, TURN, moves=True)
    fx.add("wood", m)
    crumbs = shop.fixture("crumbs", BOARD, TURN, moves=True)
    rng = np.random.default_rng(11)
    corner = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    faces = [(a, b, c) for a in (0, 1) for b in (2, 3) for c in (4, 5)]
    for k in range(74):
        size = rng.uniform(.0007, .0017) if k > 9 else rng.uniform(.0018, .0034)
        far = k % 6 == 5						# some have been swept off it
        x, z = (rng.normal(.02, .040), rng.normal(.03, .065)) if not far else (rng.choice([-1, 1])*rng.uniform(.124, .150), rng.uniform(-.10, .19))
        if not far and (abs(x) > WIDE/2-.006 or abs(z) > LONG/2-.006): continue
        p = corner*size*rng.uniform(.55, 1.25, (6, 3))
        n = corner+rng.normal(0, .25, (6, 3)); n /= np.linalg.norm(n, axis=1, keepdims=True)
        m = Mesh(p, n, faces, 1.).turn("y", rng.uniform(0, 360))
        if size > .002: m = finer(m, size*.9).warp(lambda q: q*(1+.22*np.sin(q[:, :1]*1900+q[:, 1:2]*2300+q[:, 2:]*1700)))
        crumbs.add("crust" if rng.random() < .3 else "crumb", m.move(x, (0 if far else THICK)+size*.42, z).shade(rng.uniform(.75, 1.15)))


# The drawer -----------------------------------------------------------------------

def case():
    """Somebody has hung a box under the iron. Its rails are painted like the trim, as often."""
    fx = shop.fixture("case", moves=True)
    b, t, n, s = FRONT
    x0, x1 = FACE+.004, FACE+.028
    g = .0035
    for k, (p, q) in enumerate((((x0, t+g, Z0), (x1, APRON+.002, Z1)), ((x0, .986, Z0), (x1, b-g, Z1)), ((x0, b-g, Z0), (x1, t+g, n-g)), ((x0, b-g, s+g), (x1, t+g, Z1)))):
        fx.add("paint", lay(block(p, q, .0022), k+1.))
    # What the gap round the drawer shows is nothing.
    for p, q in (((n-g, s+g), (t-.004, t+g)), ((n-g, s+g), (b-g, b+.004)), ((n-g, n+.004), (b-g, t+g)), ((s-.004, s+g), (b-g, t+g))):
        fx.add("dark", quad((x0+.012, q[0], p[0]), (0, 0, p[1]-p[0]), (0, q[1]-q[0], 0), (-1, 0, 0)))
    for z in (Z0+.012, Z1-.012):				# seen from the side in front of the curtain
        fx.add("paint", lay(block((x1, .986, z-.010), (x1+.030, APRON, z+.010), .0015), 9.))
    into = shop.fixture("case_in", moves=True)
    x2 = FACE+DEEP+.03
    into.add("inside", quad((x1, b-g, n-g), (0, 0, s-n+2*g), (x2-x1, 0, 0), (0, 1, 0), (6, 6)), quad((x1, t+g, n-g), (0, 0, s-n+2*g), (x2-x1, 0, 0), (0, -1, 0), (6, 6)),
             quad((x1, b-g, n-g), (x2-x1, 0, 0), (0, t-b+2*g, 0), (0, 0, 1), (6, 2)), quad((x1, b-g, s+g), (x2-x1, 0, 0), (0, t-b+2*g, 0), (0, 0, -1), (6, 2)))
    into.add("dark", quad((x2, b-g, n-g), (0, 0, s-n+2*g), (0, t-b+2*g, 0), (-1, 0, 0)))


WALL, LOW, HIGH = .011, .010, .074			# sides of the tray; its bottom and its rim over the foot of the front


def drawer():
    b, t, n, s = FRONT
    w, h, mid = s-n, t-b, (n+s)/2
    fx = shop.fixture("drawer", (FACE, b, mid), moves=True)
    front = box(.019, h, w, .0026, 1, cut=(0, (-.012, .012), (-.13, -.06, -.02, .02, .06, .13)), skip="x").move(.0095, h/2, 0)
    # Where fingers have gone behind the pull for forty years the paint is thin and brown.
    grey = lambda p: 1-.42*np.exp(-((p[:, 2]/.050)**2+((p[:, 1]-h*.40)/.020)**2))[:, None]*np.array([[.75, .95, 1.25]])
    fx.add("paint", lay(front.shade(grey), 4.))

    def cup(u, v):
        a = (np.clip(u, 0, 1)-.5)*pi*.985; v = np.clip(v, 0, 1)
        k = np.sin(v*pi/2)
        return -.0008-.0215*np.sin(v*pi*.56)**.9*np.cos(a)**.55, h*.68-.031*(1-np.cos(v*pi/2))**.9*(.35+.65*np.cos(a)**.6), .040*np.sin(a)*(.50+.50*k)
    shell = sheet(cup, 14, 7, thick=.0011)
    fx.add("pull", shell)
    flange = plate([(x, y) for x, y in rounded(.094, .0125, .006, 2)], .0012, .0004).turn("y", -90).move(0, h*.70, 0)
    fx.add("pull", flange)
    for z in (-.040, .040): fx.add("tin", lathe([(.0040, 0), (.0036, .0012), (0, .0019)], 6, .0002, axis="z").turn("y", -90).move(-.0012, h*.70, z))
    tray = shop.fixture("tray", (0, 0, 0), moves=True, parent="drawer")
    half = w/2-.012
    for z in (-half, half): tray.add("inside", box(DEEP-.018, HIGH, WALL, .0016, cut=(9, 2, 0), skip="Y").move((DEEP+.018)/2, .004+HIGH/2, z))
    tray.add("inside", block((DEEP-WALL, .004, -half), (DEEP, HIGH-.006, half), .0016))
    tray.add("liner", quad((.019, LOW, -half), (0, 0, 2*half), (DEEP-.02, 0, 0), (0, 1, 0), (14, 13)))
    return half


# In the drawer. Every piece lies along x, its face up. --------------------------------

def fork():
    line = curve([(-.095, .0035, 0), (-.060, .0018, 0), (0, .0010, 0), (.030, .0052, 0), (.046, .0064, 0)], 4)
    k = np.linspace(0, 1, len(line))
    wide = np.interp(k, [0, .04, .16, .45, .70, .84, .93, 1], [.0040, .0078, .0086, .0040, .0028, .0046, .0104, .0116])
    out = [tube(line, wide, np.interp(k, [0, .5, .72, 1], [.0011, .0013, .0019, .0009]), 6, up=(0, 1, 0), power=.8, caps=True)]
    for z in (-.0099, -.0033, .0033, .0099):
        tine = curve([(.0455, .0064, z), (.062, .0046, z*.99), (.080, .0038, z*.97), (.096, .0076, z*.95)], 2)
        out.append(tube(tine, np.linspace(.0018, .0008, len(tine)), np.linspace(.0010, .0006, len(tine)), 4, up=(0, 1, 0), caps=True))
    return join(out)


def spoon(scale=1.):
    line = curve([(-.100, .0045, 0), (-.060, .0020, 0), (0, .0015, 0), (.030, .0060, 0), (.041, .0078, 0)], 4)
    k = np.linspace(0, 1, len(line))
    handle = tube(line, np.interp(k, [0, .04, .16, .45, .75, .92, 1], [.0040, .0078, .0088, .0040, .0028, .0042, .0060]), np.interp(k, [0, .5, .75, 1], [.0011, .0013, .0020, .0010]), 6, up=(0, 1, 0), power=.8, caps=True)

    def bowl(u, v):
        a, r = v*2*pi, u
        egg = 1+.16*np.cos(a)
        return .066+.0275*r*np.cos(a), .0086-.0076*(1-r**2.2), .0172*r*np.sin(a)*egg**-.8
    m = join([handle, sheet(bowl, [.02, .4, .72, .92, 1.], 14, thick=.0010)])
    return m.like(m.p*scale, m.n)


def table_knife():
    grip = tube(curve([(-.105, .0052, 0), (-.060, .0052, 0), (-.015, .0052, 0)], 5), [.0070]*2+[.0084]*3+[.0078]*3+[.0066]*3, .0046, 10, up=(0, 1, 0), power=.7, caps=True)
    edge = [(-.017, -.0050), (.030, -.0082), (.080, -.0088), (.100, -.0062), (.106, .0010), (.098, .0072), (.070, .0082), (-.017, .0052)]
    return grip, plate(edge, .0016, .0005).turn("x", -90).move(0, .0044, 0)


def ladle_spoon():
    line = curve([(-.14, .008, 0), (0, .0075, 0), (.10, .008, 0)], 6)
    stick = tube(line, .0056, .0052, 9, caps=True)
    head = lathe([(0, 0), (.014, .0012), (.0225, .006), (.0245, .0125), (.0215, .0125), (.012, .0072), (0, .0062)], 16, .001)
    return stick+head.like(head.p*[1.35, 1, 1], head.n).move(.126, .0005, 0)


def corkscrew():
    grip = lathe([(0, -.047), (.0062, -.046), (.0100, -.030), (.0078, 0), (.0100, .030), (.0062, .046), (0, .047)], 12, .0015, axis="z").move(-.045, .010, 0)
    a = np.linspace(0, 9.5*pi, 54)
    worm = np.stack([-.004+a*.0016, .010+.0040*np.sin(a), .0040*np.cos(a)], 1)
    return grip, tube([(-.052, .010, 0), (-.030, .010, 0), (-.004, .010, .0040)], .0022, n=7, caps=True)+tube(worm, np.linspace(.0016, .0007, len(worm)), n=5, caps=True)


def peeler():
    grip = tube(curve([(-.085, .007, 0), (-.040, .007, 0), (.005, .007, 0)], 5), [.0062]*2+[.0086]*5+[.0070]*4, .0068, 9, up=(0, 1, 0), caps=True)
    blade = sheet(lambda u, v: (.004+.074*u, .0072-.0050*np.cos((v-.5)*2.5)+.003, .0082*np.sin((v-.5)*2.5)*np.interp(u, [0, .1, .85, 1], [.6, 1, 1, .2])), 9, 6, thick=.0007)
    return grip, blade


def opener():
    """The kind that is worked like a saw: a tin handle, a claw, a cut lip."""
    body = plate([(-.075, -.009), (.010, -.0075), (.034, -.013), (.049, -.008), (.043, .000), (.052, .010), (.036, .0125), (.010, .0075), (-.075, .009), (-.080, 0)], .0021, .0006).turn("x", -90)
    claw = tube(curve([(.044, .001, -.008), (.054, .0060, -.010), (.050, .014, -.009)], 4), .0022, .0011, 6, caps=True)
    return body+claw


PIECES = [("flat", [fork()]), ("plated", [fork()]), ("flat", [fork()]), ("plated", [fork()]), ("flat", [spoon()]), ("plated", [spoon()]), ("flat", [spoon(.76)]), ("flat", [spoon(.76)]), ("plated", [spoon()]),
          ("knife", table_knife()), ("knife", table_knife()), ("knife", table_knife()), ("beech", [ladle_spoon()]), ("corkscrew", corkscrew()), ("peeler", peeler()), ("tin", [opener()]),
          ("tallow", [lathe([(0, 0), (.0105, 0), (.0110, .004), (.0106, .052), (.0085, .058), (.0020, .060), (0, .060)], 14, .001, axis="x").move(-.03, .0110, 0)]),
          ("cork", [lathe([(0, 0), (.0105, 0), (.0118, .040), (0, .040)], 12, .0012, axis="x").move(-.02, .0118, 0)])]
KINDS = {"knife": ("bone", "flat"), "corkscrew": ("beech", "tin"), "peeler": ("beech", "tin")}
KNIFE = (.315, .015, .037)						# hers, the last to go in: long, thick at the handle, high


def settle(half, seed=6):
    """Let everything fall into the drawer, pull it open with a jerk, and wait until it lies still.
    Ten times as large, or the solver takes a fork for dust."""
    import bpy
    from mathutils import Matrix
    S = 10.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.ops.rigidbody.world_add()
    world = scene.rigidbody_world
    world.substeps_per_frame, world.solver_iterations = 30, 60
    world.point_cache.frame_end = 420
    scene.gravity = (0, 0, -9.81*S*.5)
    up = lambda p: np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)*S		# Blender has z for up

    def body(name, p, t, kind, shape, at=(0, 0, 0), turn=None, mass=1.):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(v) for v in up(p)], [], [tuple(map(int, f)) for f in t])
        ob = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(ob)
        ob.location = (at[0]*S, -at[2]*S, at[1]*S)
        if turn is not None: ob.rotation_euler = turn
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.rigidbody.object_add(type=kind)
        ob.rigid_body.collision_shape = shape
        ob.rigid_body.use_margin, ob.rigid_body.collision_margin = True, .003
        ob.rigid_body.friction, ob.rigid_body.restitution, ob.rigid_body.mass = .34, .05, mass
        ob.rigid_body.linear_damping, ob.rigid_body.angular_damping = .12, .25
        ob.select_set(False)
        return ob
    y = LOW
    for a, b in (((.0, y-.05, -half-.05), (DEEP, y, half+.05)), ((-.03, y, -half-.05), (.019, y+.4, half+.05)), ((DEEP-WALL, y, -half-.05), (DEEP+.03, y+.4, half+.05)),
                 ((0, y, -half-.05), (DEEP, y+.4, -half+WALL/2)), ((0, y, half-WALL/2), (DEEP, y+.4, half+.05))):
        m = block(a, b, .0001)
        body("wall", m.p-m.p.mean(0), m.t, "PASSIVE", "BOX", m.p.mean(0))
    rng = np.random.default_rng(seed)
    out = []
    for i, (_, parts) in enumerate(PIECES):
        m = join(parts)
        long_ = np.ptp(m.p[:, 0])
        across = i % 4 == 3 or long_ > .24
        a = (0 if across else pi/2)+rng.normal(0, .30)+(pi if rng.random() < .3 else 0)
        # Along x of the tray is its depth. Most of it was laid in lengthwise once.
        turn = (0, 0, a+pi/2)
        at = (.11+.075*rng.random() if i % 3 else .20, .05+.030*i, rng.uniform(-.10, .10)*(0 if long_ > .24 else 1))
        ob = body(f"p{i}", m.p, m.t, "ACTIVE", "CONVEX_HULL", at, turn, .3)
        out.append(ob)
    long_, thick, high = KNIFE
    m = block((-.255, -thick/2, -.024), (.060, thick/2, .013), .001)
    hers = body("hers", m.p, m.t, "ACTIVE", "CONVEX_HULL", (.130, .05+.030*(len(PIECES)+5), .045), (0, 0, pi/2+.42), .5)
    for f in range(1, 421):
        # The jerk: for a moment down is towards the front.
        scene.gravity = (-9.81*S*.55, 0, -9.81*S*.5) if 230 < f < 262 else (0, 0, -9.81*S*.5)
        scene.frame_set(f)
    deps = bpy.context.evaluated_depsgraph_get()
    back = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    pose = []
    for ob in out+[hers]:
        w = ob.evaluated_get(deps).matrix_world
        r = np.array(back@w.to_3x3()@back.transposed())
        pose.append((r, np.array(back@w.translation)/S))
    return pose


def heap(half):
    # Every change to a shape makes it all fall another way, and hers with it. drawer.json keeps
    # the fall that was looked at and found good.
    kept = Path(__file__).with_name("drawer.json")
    if "--settle" in sys.argv or not kept.exists():
        kept.write_text("[\n"+",\n".join(json.dumps([[round(float(v), 5) for v in q] for q in (r.ravel(), o)]) for r, o in settle(half))+"\n]\n")
    pose = [(np.array(r).reshape(3, 3), np.array(o)) for r, o in json.loads(kept.read_text())]
    fx = shop.fixture("heap", (0, 0, 0), moves=True, parent="drawer")
    for (kind, parts), (r, o) in zip(PIECES, pose):
        for stock, m in zip(KINDS.get(kind, (kind,)*len(parts)), parts):
            m = m.like(m.p@r.T+o, m.n@r.T)
            fx.add(stock, m)
        print(f"  {kind:10} {np.round(o, 3)}  lowest {min((p.p@r.T+o)[:, 1].min() for p in parts)-LOW:+.4f}")
    r, o = pose[-1]
    print("  hers: Transform3D(Basis("+",".join("Vector3("+",".join(f"{v:.4f}" for v in r[:, k])+")" for k in range(3))+"),Vector3("+",".join(f"{v:.4f}" for v in o)+"))")


# Light ----------------------------------------------------------------------------

class Rays:
    def __init__(self, meshes):
        import trimesh
        m = join(meshes)
        self.mesh = trimesh.Trimesh(m.p, m.t, process=False)
        from trimesh.ray.ray_pyembree import RayMeshIntersector
        self.ray = RayMeshIntersector(self.mesh, scale_to_box=False)

    def open(self, p, n, far=.35, count=160):
        """The share of the sky over a point that nothing nearer than far takes, weighted as light falls."""
        rng = np.random.default_rng(3)
        a, r = rng.uniform(0, 2*pi, count), np.sqrt((np.arange(count)+.5)/count)
        local = np.stack([r*np.cos(a), r*np.sin(a), np.sqrt(1-r*r)], 1)
        side = np.cross(n, np.where(np.abs(n[:, :1]) < .7, [[1., 0, 0]], [[0, 1., 0]])); side /= np.linalg.norm(side, axis=1, keepdims=True)
        other = np.cross(n, side)
        free = np.zeros(len(p))
        for u, v, w in local:
            d = side*u+other*v+n*w
            free += 1-self.near(p+n*.0006, d, far)
        return free/count

    def near(self, p, d, far):
        at, ray, _ = self.ray.intersects_location(p, d, multiple_hits=False)
        out = np.zeros(len(p))
        out[ray] = np.linalg.norm(at-p[ray], axis=1) < far
        return out


def shelter():
    """Every corner of these parts gets darker by what stands round it, drawer pulled out."""
    pulled = np.array([-OPEN, 0, 0])
    moves = ("drawer", "tray", "heap")
    fixed = [block((1.108, APRON, -7.5), (1.7, 1.27, -5.75)), block((1.158, .40, -7.4), (1.17, 1.13, -5.8)), block((.72, 1.07, -5.25), (1.66, 1.10, -4.25))]
    world = [m.move(*(pulled if name in moves else (0, 0, 0))) for name, fx in shop.fixtures.items() for ms in fx.parts.values() for m in (fx.world(x) for x in ms)]
    rays = Rays(fixed+world)
    for name, fx in shop.fixtures.items():
        for stock, meshes in fx.parts.items():
            if shop.stocks[stock]["kind"] != "part" or stock in ("dark", "white"): continue
            for i, m in enumerate(meshes):
                w = fx.world(m)
                free = rays.open(w.p+(pulled if name in moves else 0), w.n)
                meshes[i] = m.shade((.05+.95*free**(.6 if shop.stocks[stock].get("metal") else 1.15))[:, None]*np.ones((1, 3)))


def shade_under():
    """The shade that the board throws on the table by the light of the oil lamp, and how close it lies."""
    fx = shop.fixture("board_shade", BOARD, TURN, moves=True)
    solid = [shop.fixtures["board"].world(m) for m in shop.fixtures["board"].parts["wood"]]
    rays = Rays(solid)
    nx, nz = 26, 38
    u, v = np.meshgrid(np.linspace(-.172, .172, nx+1), np.linspace(-.252, .292, nz+1), indexing="ij")
    local = Mesh(np.stack([u, 0*u+.0006, v], -1).reshape(-1, 3), np.tile([0, 1., 0], (u.size, 1)), [])
    p = fx.world(local).p
    n = np.tile([0, 1., 0], (len(p), 1))
    rng = np.random.default_rng(5)
    lit = np.zeros(len(p))
    for _ in range(64):
        q = rng.normal(size=3); q *= FLAME/np.linalg.norm(q)
        d = LAMP+q-p
        far = np.linalg.norm(d, axis=1, keepdims=True)
        lit += 1-rays.near(p, d/far, .6)
    lit /= 64
    seen = lit*.86+.14*rays.open(p, n, .2)
    # What it takes away from the encoded picture; contact.gdshader makes (1-a*1.06)*.85 of it.
    dark = np.clip(1-np.maximum(seen, 1e-3)**.45, 0, .84)
    inside = (np.abs(u) < WIDE/2-.012) & (np.abs(v) < LONG/2-.012)
    i = np.arange(u.size).reshape(u.shape)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    use = (dark[q].max(1) > .012) & ~inside.reshape(-1)[q].all(1)
    q = q[use]
    m = Mesh(local.p, n, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), np.clip((1-dark/.85)/1.06, 0, 1))
    use, t = np.unique(m.t, return_inverse=True)
    fx.add("white", Mesh(m.p[use], m.n[use], t.reshape(-1, 3), m.e[use]))


def shade_knife():
    """The same for hers where she lays it down, by what the measures say of it. x along the knife."""
    fx = shop.fixture("knife_shade", moves=True)
    x = np.linspace(-.275, .080, 30)
    z = np.linspace(-.046, .036, 13)
    u, v = np.meshgrid(x, z, indexing="ij")
    low = np.where(u < -.02, -.024*np.clip((u+.262)/.07, 0, 1)**.5, -.013)
    high = np.where(u < -.02, .013, .013)
    away = np.maximum(np.maximum(low-v, v-high), np.maximum(-.258-u, u-.062))
    height = np.interp(u, [-.255, -.02, .06], [.0015, .0065, .005])
    dark = .62*np.clip(1-np.maximum(away, 0)/(.004+1.9*height), 0, 1)**2
    m = strip(np.stack([u, 0*u, v], -1), np.broadcast_to([0, 1., 0], u.shape+(3,)), np.clip((1-dark/.85)/1.06, 0, 1))
    fx.add("white", m)


def write():
    """Shop.export() without its sheet of light: nothing here has a place on one."""
    pieces = []
    for (node, surface), items in shop._surfaces().items():
        for fx, stock, mesh in items:
            size = np.linalg.norm(np.cross(mesh.p[mesh.t[:, 1]]-mesh.p[mesh.t[:, 0]], mesh.p[mesh.t[:, 2]]-mesh.p[mesh.t[:, 0]]), axis=1)
            mesh = Mesh(mesh.p, mesh.n, mesh.t[size > 1e-10], mesh.e, mesh.uv, mesh.tone)
            pieces.append({"node": node, "surface": surface, "stock": stock, "mesh": mesh, "chart": -1, "fx": fx, "uv2": np.zeros((len(mesh.p), 2))})
    shop._write("knife", pieces, {})
    count = {}
    for p in pieces: count[p["node"]] = count.get(p["node"], 0)+len(p["mesh"].t)
    print("  ".join(f"{k} {v}" for k, v in count.items()), " triangles")


if __name__ == "__main__":
    if "--sheet" in sys.argv or not (ROOT/"game/town/house/breadboard.webp").exists(): paint_board()
    board(); case(); half = drawer(); heap(half); shelter(); shade_under(); shade_knife(); write()
