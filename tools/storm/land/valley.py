"""Bake the valley beyond the lot into land_valley.webp.

The country is laid out in metres round the station window, with the river flat
under water, timber along its edge, a spur with the ridge road at 385 m, a bench
to the west and one more ridge behind them. Some 27000 trees out of two dozen
grown in conifers.py and brush.py stand on it, and none is drawn that a camera
at the window could not see. Four strips come out, one above the other:

  shore   the far edge of the flood, 80 to 330 m, bearing -1 to 1 rad
  hills   spur, bench and ridge, 290 to 950 m, the same bearings
  wall    dense timber on the flat to the west, south and east. It repeats every
          2.2 rad
  rags    scraps of cloud seen from the side, for the treetops. Repeats

Red is what the timber returns of an even sky, green of a light from the side
where the strokes are (left in shore and hills, right in the wall), blue the
distance, alpha the share of the pixel that is covered. night_valley.gdshaderinc
reads them with the same mapping. The rags hold three different fields in red,
green and alpha, and how much light reaches them in blue.

  python valley.py [--draft] [--only=shore,hills,wall,rags] [--out DIR]
"""
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
OUT = HERE.parents[2]/"game"/"storm"
KEEP = Path(tempfile.gettempdir())/"bellwether-valley"

EYE = 1.45				# height of the window over the station floor
WIDE, PINCH = 1., 1.6	# shore and hills: bearing = WIDE*sinh(PINCH*t)/sinh(PINCH)
TURN = 2.2				# the wall repeats after this
SIZE = 2048
# First row, rows, tangent of the elevation at the foot and at the top, distance at blue 0 and 1.
STRIPS = {"shore": (8, 576, -.022, .362, 60., 340.), "hills": (600, 416, -.010, .262, 260., 1000.),
          "wall": (1032, 560, -.034, .560, 40., 180.), "rags": (1608, 432, 0., 1., 1., 1.)}


def bearing(u):
    return WIDE*np.sinh(PINCH*(2.*u-1.))/np.sinh(PINCH)


def wander(rng, x, waves):
    return sum(a*np.sin(x*f+rng.uniform(0., 6.28)) for f, a in waves)


def curve(points):
    """Smooth line through bearings in degrees and values."""
    from scipy.interpolate import PchipInterpolator
    p = np.array(points, float)
    return PchipInterpolator(np.radians(p[:, 0]), p[:, 1])


# Where the timber starts, and how tall it may stand there.
EDGE = curve([(-70, 74), (-57, 76), (-46, 82), (-37, 88), (-29, 104), (-22, 142), (-15, 212), (-8, 262), (0, 252),
              (7, 226), (13, 204), (17, 172), (21, 136), (26, 108), (33, 92), (43, 84), (57, 76), (70, 74)])
# The road on the spur, as storm.gd places Bus 7 and Medic 3 on it: x at 99.8 m.
ROAD_AT, ROAD_X = 385., (-3.5, 25.)


def road(a):
    """Tangent of its elevation at a bearing."""
    x = 99.8*np.sin(a)
    return (15.84+.044*x+.067*np.sin(.91*x)-EYE)/99.8


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


class Hills:
    """Height of the ground from the river flat to the last ridge."""

    def __init__(self, seed=61):
        rng = np.random.default_rng(seed)
        self.w = [[(f, a, rng.uniform(0., 6.28)) for f, a in waves] for waves in (
            ((9., .5), (17., .30), (31., .22), (57., .10)), ((7., .5), (13., .35), (29., .2)), ((6., .45), (11., .3), (23., .22), (41., .12)))]
        self.grit = rng.uniform(0., 6.28, 8)

    def _wave(self, k, a):
        return sum(m*np.sin(a*f+p) for f, m, p in self.w[k])

    def __call__(self, a, d):
        flat = .8+.6*np.sin(a*23.+self.grit[0])
        # The spur. Under the road it is steep, above it a round shoulder.
        t = road(a)
        reach = smooth(-.46, .02, a)**.8*(1.-smooth(.44, .92, a))
        shelf = EYE+ROAD_AT*t
        under = shelf-(ROAD_AT-7.-d)*np.tan(np.radians(31.))
        over = shelf+(d-ROAD_AT-7.)*.26-np.maximum(0., d-ROAD_AT-52.-14.*self._wave(1, a+.4))*.42
        spur = np.where(d < ROAD_AT-7., under, np.where(d < ROAD_AT+7., shelf, over))
        spur = spur*reach-60.*(1.-reach)+2.2*self._wave(0, a+d*.0007)*smooth(20., 70., np.abs(d-ROAD_AT))
        # The bench to the west and the shoulder that closes the view on the right.
        crest = 560.+45.*self._wave(1, a)
        tall = 1.45+crest*(.112+.020*self._wave(1, a*1.4+1.)-.050*np.exp(-((a+.12)/.13)**2)-.030*smooth(.1, .5, a))
        rise = np.clip((d-330.)/(crest-330.), 0., None)
        bench = tall*np.sin(np.minimum(rise, 1.)*np.pi*.5)**1.25-np.maximum(0., d-crest)*.25
        # One more ridge, mostly in the cloud.
        far = 880.+60.*self._wave(2, a)
        top = 1.45+far*(.150+.022*self._wave(2, a+2.))
        ridge = top*smooth(.62, 1., d/far)-np.maximum(0., d-far)*.3
        rough = 1.4*np.sin(a*71.+self.grit[1])*np.sin(d*.09+self.grit[2])+.9*np.sin(a*143.+self.grit[3])*np.sin(d*.21)
        return np.maximum(np.maximum(np.maximum(flat, spur), bench), ridge)+rough*smooth(300., 420., d)


def polar(height, a, d, name="earth"):
    """A height field as a mesh, on a grid of bearings and distances."""
    A, D = np.meshgrid(a, d, indexing="ij")
    p = np.stack([np.sin(A)*D, height(A, D), -np.cos(A)*D], -1).reshape(-1, 3)
    i = np.arange(len(a)*len(d)).reshape(len(a), len(d))
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    return {name: (p, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))}


def stock(world, detail, seed):
    """Grow the trees. name -> (model, height it was grown at)."""
    import brush
    import conifers
    plan = [("fir", 31.), ("fir", 28.), ("fir", 34.), ("fir", 30.), ("hemlock", 27.), ("hemlock", 24.), ("hemlock", 29.), ("cedar", 27.),
            ("cedar", 23.), ("veteran", 38.), ("veteran", 35.), ("pole", 27.), ("pole", 24.), ("snag", 21.), ("snag", 17.), ("sapling", 7.), ("sapling", 10.)]
    held = {}
    for i, (kind, h) in enumerate(plan):
        more = detail*(1.6 if kind == "sapling" else 1.)
        held.setdefault(kind, []).append((world.model(conifers.grow(kind, seed+i, h, more)), h))
    for i, h in enumerate((15., 12.)):
        held.setdefault("alder", []).append((world.model(brush.alder(seed+40+i, h, 1+2*i)), h))
    for i, h in enumerate((3.4, 4.4)):
        held.setdefault("willow", []).append((world.model(brush.willow(seed+50+i, h, 15)), h))
    return held


def under(rng, tall, room):
    """A tree that fits under a line of sight. Not all of them end right at it."""
    return tall if tall < room else room*(1.-.45*rng.random()**1.6)


def plant(world, held, rng, kind, place, tall, lean=.02):
    model, h = held[kind][rng.integers(len(held[kind]))]
    world.put(model, place, rng.uniform(0., 6.28), tall/h, rng.normal(0., lean, 2))


MIX = (("fir", .44), ("hemlock", .25), ("cedar", .10), ("pole", .13), ("veteran", .04), ("snag", .04))
SCALE = {"fir": 1., "hemlock": .90, "cedar": .88, "pole": .88, "veteran": 1.16, "snag": .62, "alder": .46, "willow": .13}


def pick(rng, mix=MIX):
    names, share = zip(*mix)
    return names[rng.choice(len(names), p=np.array(share)/sum(share))]


def shore(detail):
    """The far edge of the flood."""
    from bench import World
    rng = np.random.default_rng(4417)
    world = World()
    held = stock(world, .62*detail, 300)
    ragged = [(f, m, rng.uniform(0., 6.28)) for f, m in ((11., .055), (23., .04), (47., .03), (90., .018))]

    def edge(a):
        return EDGE(a)*(1.+sum(m*np.sin(a*f+p) for f, m, p in ragged))

    def height(a, d):
        in_ = d-edge(a)
        return np.where(in_ < 0., -.55+.02*np.maximum(in_, -20.), -.55+1.5*smooth(0., 9., in_)+2.2*smooth(10., 90., in_))+.18*np.sin(a*211.+d*.5)

    world.lay(polar(height, np.linspace(-1.08, 1.08, 700), np.concatenate([np.linspace(50., 330., 220), [380.]])))
    stand = [(f, rng.uniform(0., 6.28)) for f in (14., 29., 53.)]
    count = 0
    while count < 1250:
        a = rng.uniform(-1.07, 1.07)
        e = float(edge(a))
        # The first few metres are open, with trees that have the water round their feet.
        in_ = rng.exponential(30.)-7. if rng.random() < .6 else rng.uniform(4., 95.)
        if in_ > 95. or (in_ < 1. and rng.random() < .72):
            continue
        d = e+in_
        if rng.random() > (d/200.)**.5*.9+.35:
            continue
        old = 1.+.22*sum(np.sin(a*f+p) for f, p in stand)/1.6
        tall = rng.normal(28.5, 4.)*old
        kind = pick(rng)
        if in_ < 5.:
            kind = pick(rng, (("fir", .25), ("cedar", .20), ("hemlock", .18), ("alder", .20), ("snag", .12), ("pole", .05)))
        tall *= SCALE[kind]
        y = float(height(a, d))
        # Keep the ridge road and what stands behind it open. A few tops may cross.
        limit = np.interp(np.degrees(a), [-30., -21., -9., -2., 13.4, 17., 24.], [.345, .24, .140, .120, .122, .165, .345])
        tall = under(rng, tall, limit*d+EYE-y)
        if tall < 5.:
            continue
        plant(world, held, rng, kind, (np.sin(a)*d, y-.2, -np.cos(a)*d), tall, .016 if in_ > 3. else .05)
        count += 1
    # Young growth and brush, down into the water.
    for _ in range(1500):
        a = rng.uniform(-1.07, 1.07)
        in_ = rng.normal(1.5, 4.5) if rng.random() < .75 else rng.uniform(0., 50.)
        d = float(edge(a))+in_
        kind = pick(rng, (("willow", .68), ("sapling", .26), ("alder", .06)))
        tall = {"willow": rng.uniform(1.4, 4.6), "sapling": rng.uniform(2., 9.), "alder": rng.uniform(5., 12.)}[kind]
        plant(world, held, rng, kind, (np.sin(a)*d, float(height(a, d))-.1, -np.cos(a)*d), tall, .06)
    return world.build()


def hills(detail):
    """Spur, bench and ridge."""
    from bench import World
    rng = np.random.default_rng(9126)
    world = World()
    held = stock(world, .36*detail, 700)
    ground = Hills()
    a = np.linspace(-1.08, 1.08, 1300)
    d = np.unique(np.concatenate([np.linspace(262., 340., 24), np.linspace(340., 440., 90), np.linspace(440., 700., 110), np.linspace(700., 1020., 70)]))
    world.lay(polar(ground, a, d))
    # The cut of the road: a scar of rock over a strip of wet gravel.
    x = np.linspace(*ROAD_X, 300)
    s = np.arcsin(x/99.8)
    lines = []
    for r, up in ((ROAD_AT-6.2, -1.1), (ROAD_AT-5.6, .12), (ROAD_AT+5., .12), (ROAD_AT+6.3, 2.6)):
        jag = .5*np.sin(s*900.+r)+.4*np.sin(s*431.)
        lines.append(np.stack([np.sin(s)*r, EYE+ROAD_AT*road(s)+up+jag*(.25 if up < 1. else 1.), -np.cos(s)*r], 1))
    p = np.concatenate(lines)
    i = np.arange(len(p)).reshape(4, -1)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    world.lay({"stone": (p, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))})
    # What the ground hides from the window, on a fine grid of bearings.
    A, D = np.meshgrid(np.linspace(-1.08, 1.08, 700), np.linspace(262., 1020., 380), indexing="ij")
    see = np.maximum.accumulate((ground(A, D)-EYE)/D, axis=1)
    from scipy.interpolate import RegularGridInterpolator
    see = RegularGridInterpolator((A[:, 0], D[0]), see, bounds_error=False, fill_value=None)
    age = [(rng.uniform(5., 26.), rng.uniform(.004, .013), rng.uniform(0., 6.28)) for _ in range(7)]
    n = 0
    for _ in range(60000):
        a = rng.uniform(-1.07, 1.07)
        d = np.sqrt(rng.uniform(266.**2, 1000.**2))
        if rng.random() > (.95 if d < 480. else .60 if d < 700. else .42):
            continue
        y = float(ground(a, d))
        kind = pick(rng)
        old = 1.+.30*sum(np.sin(a*f+d*g+p) for f, g, p in age)/3.
        tall = np.clip(rng.normal(27., 4.)*old, 7., 44.)*SCALE[kind]
        if d > 700.:
            tall *= 1.15
        x = 99.8*np.sin(a)
        near = d-ROAD_AT
        if abs(near) < 9. and ROAD_X[0] < x < ROAD_X[1]:
            continue
        # Below the road most tops stay under it. Some do not.
        if -120. < near < 0. and ROAD_X[0] < x < ROAD_X[1]:
            room = float(road(a))*d+EYE-y-1.5
            if tall > room and rng.random() < (.86 if -.5 < x < 19. else .5):
                tall = room*rng.uniform(.6, 1.)
            if tall < 5.:
                continue
        # The county keeps the hilltop clear round the relay. The mast stands
        # closer than the hill, so it moves along it as one walks past the window.
        clear = np.exp(-((a-.219)/.060)**2)
        if near > 0. and d < 560.:
            tall *= 1.-.80*clear
        if d < 560.:
            tall = under(rng, tall, np.interp(abs(a-.219), [.036, .062, .10], [.176, .190, .240])*d+EYE-y)
        tall = under(rng, tall, .248*d+EYE-y)
        if tall < 2.:
            continue
        if (y+tall-EYE)/d < float(see((a, d)))-.002:
            continue
        plant(world, held, rng, kind, (np.sin(a)*d, y-.3, -np.cos(a)*d), tall, .02)
        n += 1
    print("hills", n, "trees", flush=True)
    return world.build()


def wall(detail):
    """Timber on the flat, the same again every 2.2 rad."""
    from bench import World
    rng = np.random.default_rng(1212)
    world = World()
    held = stock(world, .62*detail, 1100)
    k = 2.*np.pi/TURN
    p = rng.uniform(0., 6.28, 8)

    def edge(a):
        return 66.+4.5*np.sin(k*a+p[0])+3.5*np.sin(3.*k*a+p[1])+2.5*np.sin(7.*k*a+p[2])+1.5*np.sin(13.*k*a+p[3])

    def height(a, d):
        return -.55+1.5*smooth(0., 6., d-edge(a))+1.4*smooth(8., 60., d-edge(a))

    world.lay(polar(height, np.linspace(-1.4, 1.4, 500), np.linspace(40., 180., 100)))

    def put(kind, a, d, tall, lean):
        state = rng.bit_generator.state
        for turn in (-TURN, 0., TURN):
            if abs(a+turn) < 1.38:
                rng.bit_generator.state = state
                model, h = held[kind][rng.integers(len(held[kind]))]
                world.put(model, (np.sin(a+turn)*d, float(height(a, d))-.2, -np.cos(a+turn)*d), rng.uniform(0., 6.28)-turn, tall/h, (0., 0.))
        rng.bit_generator.state = state
        rng.random(8)

    n = 0
    while n < 760:
        a = rng.uniform(-1.1, 1.1)
        in_ = rng.exponential(26.)-4.
        if in_ > 95. or (in_ < 1.5 and rng.random() < .7):
            continue
        kind = pick(rng) if in_ > 4. else pick(rng, (("fir", .28), ("cedar", .22), ("hemlock", .22), ("alder", .14), ("snag", .08), ("pole", .06)))
        old = 1.+.17*np.sin(2.*k*a+p[4])+.11*np.sin(5.*k*a+p[5])
        d = float(edge(a))+in_
        put(kind, a, d, under(rng, rng.normal(28., 4.)*old*SCALE[kind], .530*d), .02)
        n += 1
    for _ in range(620):
        a = rng.uniform(-1.1, 1.1)
        kind = pick(rng, (("willow", .60), ("sapling", .34), ("alder", .06)))
        tall = {"willow": rng.uniform(1.2, 4.2), "sapling": rng.uniform(1.6, 9.), "alder": rng.uniform(5., 11.)}[kind]
        put(kind, a, float(edge(a))+(rng.normal(1., 3.5) if rng.random() < .7 else rng.uniform(0., 40.)), tall, .05)
    return world.build()


def bake(name, spp, scale, detail):
    import drjit as dr
    import mitsuba as mi
    import bench
    t = time.time()
    world = {"shore": shore, "hills": hills, "wall": wall}[name](detail)
    print(name, "stands", len(world.copies), round(time.time()-t), "s", flush=True)
    _, rows, t0, t1, d0, d1 = STRIPS[name]
    w, h = int(SIZE*scale), int(rows*scale)

    def lines(x, y):
        a = (x-.5)*TURN if name == "wall" else float(WIDE/np.sinh(PINCH))*dr.sinh(PINCH*(2.*x-1.))
        up = t1+(t0-t1)*y
        return mi.Ray3f(mi.Point3f(0., EYE, 0.), dr.normalize(mi.Vector3f(dr.sin(a), up, -dr.cos(a))))

    side = "right" if name == "wall" else "left"
    c, L = bench.render(world, lines, (w, h), spp, 5, sides={side: bench.SIDES[side]}, sky=1, reach=30., lift=.02)
    # far is along the ray. The shader wants it on the level.
    up = np.linspace(t1, t0, h)[:, None]
    far = L["far"]/np.sqrt(1.+up*up)
    KEEP.mkdir(exist_ok=True)
    np.savez_compressed(KEEP/f"{name}.npz", cover=c.astype(np.float16), dome=(L["dome"]*L["tone"]).astype(np.float16),
                        side=(L[side]*L["tone"]).astype(np.float16), far=far.astype(np.float32))
    print(name, "baked", round(time.time()-t), "s", flush=True)


def rags(scale):
    """Three fields of torn cloud, marched from the side by the kernel of the sky."""
    import ctypes as ct
    from stratus import Sky, kernel
    lib = kernel()
    w, h = int(SIZE*scale), int(STRIPS["rags"][1]*scale)
    lib.scraps.argtypes = [ct.c_void_p, ct.c_int, ct.c_int]+[ct.c_float]*5+[ct.c_int, ct.c_void_p]
    out = []
    for seed, cover, grain, wide, tall in ((71, .10, 120., 1300., 150.), (72, .02, 80., 1000., 130.), (73, .16, 160., 1500., 170.)):
        sky = Sky(9000., 0., 60., 80., 44., .045, 0., tall, cover, .034, .9, grain, seed)
        a = np.zeros((h, w, 2), np.float32)
        lib.scraps(ct.byref(sky), w, h, 0., wide*1.15, 0., tall, 130., 48, a.ctypes.data_as(ct.c_void_p))
        # Lay the overlap over the start, so the strip closes.
        n = int(w*.13)
        f = np.linspace(0., 1., n)[None, :, None]
        body = a[:, :w-n].copy()
        body[:, :n] = body[:, :n]*np.sqrt(f)+a[:, w-n:]*np.sqrt(1.-f)
        x = np.linspace(0., w-n, w, endpoint=False)
        y = np.arange(h)
        out.append(np.stack([map_coordinates(body[..., k], np.meshgrid(y, x, indexing="ij"), order=1, mode="grid-wrap") for k in range(2)], -1))
    KEEP.mkdir(exist_ok=True)
    np.savez_compressed(KEEP/"rags.npz", a=np.stack(out).astype(np.float16))


def pack(out, scale):
    import bench
    size = int(SIZE*scale)
    sheet = np.zeros((size, size, 4), np.uint8)
    for name, (row, rows, t0, t1, d0, d1) in STRIPS.items():
        if not (KEEP/f"{name}.npz").exists():
            continue
        z = np.load(KEEP/f"{name}.npz")
        y, h = int(row*scale), int(rows*scale)
        if name == "rags":
            a = z["a"].astype(np.float32)
            o = 1.-np.exp(-a[..., 0])
            light = np.clip(a[0, ..., 1]/np.maximum(a[0, ..., 0], .02), 0., 1.)
            light = gaussian_filter(np.where(a[0, ..., 0] > .02, light, np.nan_to_num(light).mean()), 1.5)
            s = np.stack([o[0], o[1], light, o[2]], -1)
            s = np.rint(s*63.)*4.
            s[..., 3] = np.maximum(s[..., 3], 1.)
        else:
            c = z["cover"].astype(np.float32)
            layers = []
            for k, top in (("dome", 1.6), ("side", 1.6)):
                v = bench.fill(z[k].astype(np.float32), c)
                # Take the sparkle out of the few rays, not the needles.
                v = .55*v+.45*gaussian_filter(v, .8)
                layers.append(np.rint(np.sqrt(np.clip(v/top, 0., 1.))*63.)*4.)
            far = bench.fill(z["far"], c)
            depth = np.rint(np.clip(np.log(np.maximum(far, 1.)/d0)/np.log(d1/d0), 0., 1.)*127.)*2.
            a = np.maximum(np.rint(c*63.)*255./63., 0.)
            s = np.stack([layers[0], layers[1], depth, a], -1)
            s[c < .008] = s[c < .008]*[1., 1., 1., 0.]
            s[..., 3] = np.maximum(s[..., 3], 1.)
        sheet[y:y+h] = np.clip(s, 0., 255.).astype(np.uint8)
        # Gutters, so the small mip levels do not mix two strips.
        g = int(8*scale)
        sheet[max(0, y-g):y] = sheet[y]*(np.array([1, 1, 1, 0], np.uint8) if name != "rags" else 1)
        sheet[y+h:y+h+g] = sheet[y+h-1]
    sheet[..., 3] = np.maximum(sheet[..., 3], 1)
    Image.fromarray(sheet).save(out/"land_valley.webp", lossless=True, exact=True, quality=90, method=4)
    print("land_valley.webp", (out/"land_valley.webp").stat().st_size//1024, "KB", flush=True)


def main():
    args = sys.argv[1:]
    draft = "--draft" in args
    scale = .5 if draft else 1.
    only = next((a[7:].split(",") for a in args if a.startswith("--only=")), list(STRIPS))
    out = Path(args[args.index("--out")+1]) if "--out" in args else OUT
    for name in only:
        if name == "rags":
            rags(scale)
        elif name in STRIPS:
            bake(name, 6 if draft else 20, scale, .6 if draft else 1.)
    pack(out, scale)


if __name__ == "__main__":
    main()
