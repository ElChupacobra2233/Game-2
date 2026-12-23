"""Build the Pine Rest: the court with its gallery, keys, door six and neon fir.

    python tools/town/motel_out/court_build.py [--keep-sheet]

Writes court.glb, court_sheet.webp, court_relief.webp, court_grain.png and
court_neon.png into game/town/motel. Measures are those of place.gd, in metres of
the place. Light is baked with tools/kit/shade.py against the lamps LAMPS below,
the same places as in court.gd. About a minute and a half.
"""
import re
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import court_fir as F
import court_paint as P
from lot_kit import Mesh, turn, unit, upright, write
sys.path.insert(0, str(P.ROOT/"tools"/"kit"))
import shade

TO = P.ROOT/"game"/"town"/"motel"
FACE = -34.
WALL = FACE+.08                 # The block wall downstairs, as thick as the one of room_six.gd.
END = 16.6                      # Half as long as the house.
OPEN = (1.12, 2.57, .92, 2.05)  # Every window from the middle of its door, as in room six.
DOORS = (-13.8, -10.2, -6.6, -3., 3., 6.6, 10.2, 13.8)
UPPER = 2.85
FIR = [float(v) for v in re.search(r"const FIR := Vector3\(([^)]*)\)", (TO/"place.gd").read_text())[1].split(",")]
MID = FIR[2]-.12                # The middle of the pole.
BOARD = (1.86, 1.45, FACE+.03)
HOOKS = (3, 1, 8, 5, 9, 4, 2, 7)
POSTS = (-15.55, -12., -8.4, -4.8, -1.2, 1.2, 4.8, 8.4, 12., 15.55)
LAMP1 = (-9.52, 2.08, WALL+.13)
LAMP3 = (8.445, 1.48, WALL+.10)
LAMP4 = (8.445, 4.36, FACE+.12)        # The one warm window upstairs, over door six.
LAMPS = [dict(at=(FIR[0], y, MID+z), group=0, size=.15) for y in (1.9, 2.6, 3.2) for z in (-.5, .5)]+[
    dict(at=LAMP1, group=1, size=.06)]+[dict(at=(x, 2.6, FACE+.3), group=2, size=.05) for x in (-.1, .4, .9)]+[
    dict(at=(-.45, 1.43, FACE-.2), group=2, size=.1, power=.4), dict(at=LAMP3, group=3, size=.12), dict(at=LAMP4, group=3, size=.12)]
X, Y, Z = np.eye(3)
PAINT, WOOD, RAW, STONE = .125, .25, .375, .5     # The close grain of court_grain.png.
rng = np.random.default_rng(1958)


def ears(q):
    """Triangles of a simple polygon."""
    q = np.asarray(q, float)
    cross = lambda a, b, c: (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    k = list(range(len(q)))
    if sum(cross((0, 0), q[i], q[i-1]) for i in k) > 0: k.reverse()
    out = []
    while len(k) > 3:
        for i in range(len(k)):
            a, b, c = k[i-1], k[i], k[(i+1) % len(k)]
            if cross(q[a], q[b], q[c]) <= 1e-12: continue
            if any(cross(q[a], q[b], q[p]) >= 0 and cross(q[b], q[c], q[p]) >= 0 and cross(q[c], q[a], q[p]) >= 0 for p in k if p not in (a, b, c)): continue
            out.append((a, b, c))
            k.pop(i)
            break
        else: break
    return out+[tuple(k)] if len(k) == 3 else out


class Works(Mesh):
    walls = None

    def flat(self, o, ax, ay, w, h, name, u0=0., v0=0., flip=False, open_=1.):
        """A plain rectangle with its patch laid on in metres, again and again."""
        o, ax, ay = (np.asarray(a, float) for a in (o, ax, ay))
        if name in ("milk", "black"):
            self.put([o, o+ax*w, o+ax*w+ay*h, o+ay*h], [np.cross(ax, ay)]*4, [ax]*4, self.sheet.at(name, [.05, .95, .95, .05], [.05, .05, .95, .95]), [(0, 1, 2), (0, 2, 3)], open_)
            return
        if self.walls:      # Large faces are divided more finely for the light.
            self.walls.data, self.walls.tone = self.data, self.tone
            self.walls.flat(o, ax, ay, w, h, name, u0, v0, flip, open_)
            return
        W, H = self.sheet.metres[name]
        def cuts(a, long, size):
            k = np.arange(np.floor(a/size)+1, np.ceil((a+long)/size))*size-a
            return np.r_[0., k[(k > 1e-6) & (k < long-1e-6)], long]
        n = np.cross(ax, ay)
        us, vs = cuts(u0, w, W), cuts(v0, h, H)
        for a, b in zip(us[:-1], us[1:]):
            for c, d in zip(vs[:-1], vs[1:]):
                i, j = np.floor((u0+(a+b)*.5)/W)*W, np.floor((v0+(c+d)*.5)/H)*H
                pts, uv = [], []
                for s, t in ((a, c), (b, c), (b, d), (a, d)):
                    pts.append(o+ax*s+ay*t)
                    u = (u0+s-i)/W
                    uv.append(self.sheet.at(name, 1.-u if flip else u, (v0+t-j)/H))
                self.put(pts, [n]*4, [ax]*4, uv, [(0, 1, 2), (0, 2, 3)], open_)

    def bar(self, a, b, wide, tall, name, up=Y, round_=.004, caps=True, u0=None):
        """Sawn or rolled stock between two points, its edges broken."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        l = np.linalg.norm(b-a)
        x = (b-a)/l
        z = np.cross(x, up)
        z = unit(z) if np.linalg.norm(z) > 1e-6 else Z
        y = np.cross(z, x)
        W, H = self.sheet.metres[name]
        u0 = rng.random()*W if u0 is None else u0
        r = min(round_, wide*.3, tall*.3)
        w, t = wide*.5, tall*.5
        # Corners of the outline, each with the normals of its two sides.
        ring = [(w, -t+r, 1, 0), (w, t-r, 1, 0), (w-r, t, 0, 1), (-w+r, t, 0, 1), (-w, t-r, -1, 0), (-w, -t+r, -1, 0), (-w+r, -t, 0, -1), (w-r, -t, 0, -1)]
        k = np.arange(np.floor(u0/W)+1, np.ceil((u0+l)/W))*W-u0
        cuts = np.r_[0., k[(k > 1e-6) & (k < l-1e-6)], l]
        v = rng.random()*max(0., H-2.*(wide+tall))
        for i in range(8):
            p, q = ring[i], ring[(i+1) % 8]
            if r < .0012 and i % 2: continue
            s = np.hypot(q[0]-p[0], q[1]-p[1])
            if v+s > H: v = 0.
            for c, d in zip(cuts[:-1], cuts[1:]):
                j = np.floor((u0+(c+d)*.5)/W)*W
                pts, nn, uv = [], [], []
                for m, e, vv in ((c, p, v), (d, p, v), (d, q, v+s), (c, q, v+s)):
                    pts.append(a+x*m+z*e[0]+y*e[1])
                    nn.append(z*e[2]+y*e[3])
                    uv.append(self.sheet.at(name, (u0+m-j)/W, min(1., vv/H)))
                self.put(pts, nn, [x]*4, uv, [(0, 1, 2), (0, 2, 3)])
            v += s
        if caps:
            for at, n in ((a, -x), (b, x)):
                pts = [at+z*e[0]+y*e[1] for e in ring]
                uv = [self.sheet.at(name, min(.98, .02+(e[0]+w)/W), min(.98, .02+(e[1]+t)/H)) for e in ring]
                self.put(pts, [n]*8, [z]*8, uv, [(0, i, i+1) for i in range(1, 7)])

    def plate(self, q, z0, z1, name, uv, back=None, edge=None):
        """A flat shape with a thickness. uv turns x and y into shares of the patch."""
        q = np.asarray(q, float)
        f = ears(q)
        for z, n, patch in ((z1, Z, name), (z0, -Z, back or name)):
            s = uv(q[:, 0], q[:, 1])
            self.put(np.c_[q, np.full(len(q), z)], np.tile(n, (len(q), 1)), np.tile(X, (len(q), 1)), self.sheet.at(patch, *s), f)
        for a, b in zip(q, np.roll(q, -1, 0)):
            d = b-a
            if np.hypot(*d) < 1e-9: continue
            n = np.r_[d[1], -d[0], 0.]
            c = q.mean(0)
            mid = (a+b)*.5+np.r_[n[0], n[1]]/np.hypot(*d)*1e-4
            if F_inside(q, mid): n = -n
            sa, sb = uv(a[0], a[1]), uv(b[0], b[1])
            t = edge or name
            uvs = [self.sheet.at(t, *sa), self.sheet.at(t, *sb), self.sheet.at(t, sb[0]*.98+.01, sb[1]*.98+.01), self.sheet.at(t, sa[0]*.98+.01, sa[1]*.98+.01)]
            self.put([(*a, z0), (*b, z0), (*b, z1), (*a, z1)], [n]*4, [np.r_[d, 0.]]*4, uvs, [(0, 1, 2), (0, 2, 3)])


def F_inside(q, p):
    odd = False
    for a, b in zip(q, np.roll(q, -1, 0)):
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0]+(p[1]-a[1])*(b[0]-a[0])/(b[1]-a[1]): odd = not odd
    return odd


def side(d): return -1. if d < 0. else 1.


def lower_wall(m):
    m.data = (PAINT, 0.)
    holes = []
    for i, d in enumerate(DOORS):
        c, w = d+side(d)*(OPEN[0]+OPEN[1])*.5, (OPEN[1]-OPEN[0])*.5
        # Room six brings its own frames, a centimetre wide.
        holes += [(d-.462, d+.462, 0., 2.062), (c-w-.012, c+w+.012, OPEN[2]-.012, OPEN[3]+.012)] if i == 5 else [(d-.5, d+.5, 0., 2.10), (c-w, c+w, *OPEN[2:])]
    # Beside the niche the wall stands back by the depth of a hand.
    for from_, to, z in ((-END, -2.44, WALL), (-2.44, -1.2, FACE), (1.2, 2.44, FACE), (2.44, END, WALL)):
        flip = from_ < 0.
        for row in range(14):
            y0, y1 = row*P.COURSE, min(UPPER, (row+1)*P.COURSE)
            ys = sorted({y0, y1}|{y for h in holes for y in h[2:] if y0 < y < y1})
            # Another stretch of the patch begins above each door, at a joint.
            seams = [from_]+[round((d-from_)/.4)*.4+from_+(row % 2)*.2 for d in DOORS if from_+1. < d < to]+[to]
            for i, (a, b) in enumerate(zip(seams[:-1], seams[1:])):
                shift = .4*((i*7+(3 if flip else 0)+int(abs(from_) < 2.)*4) % 9)
                for lo, hi in zip(ys[:-1], ys[1:]):
                    xs = sorted({a, b}|{x for h in holes for x in h[:2] if a < x < b and h[2] < (lo+hi)*.5 < h[3]})
                    for x0, x1 in zip(xs[:-1], xs[1:]):
                        if x1-x0 < 1e-6 or any(h[0] < (x0+x1)*.5 < h[1] and h[2] < (lo+hi)*.5 < h[3] for h in holes): continue
                        m.flat((x0, lo, z), X, Y, x1-x0, hi-lo, "blocks", x0-from_+shift, lo, flip)
    m.flat((2.44, 0., FACE), Z, Y, .08, UPPER, "blocks", .7)
    m.flat((-2.44, 0., WALL), -Z, Y, .08, UPPER, "blocks", 1.5)


def upper_wall(m):
    m.data = (WOOD, 0.)
    H = 1.45/7
    for row in range(15):
        y = UPPER+row*H
        cut = [-END, END]
        gone = []
        for d in DOORS:
            c = d+side(d)*(OPEN[0]+OPEN[1])*.5
            if row < 10: gone.append((d-.5, d+.5))
            if 4 <= row < 10: gone.append((c-.725, c+.725))
        xs = sorted(set(cut+[x for g in gone for x in g]+[d+1.8 for d in DOORS[:-1]]))
        for a, b in zip(xs[:-1], xs[1:]):
            if any(g[0] < (a+b)*.5 < g[1] for g in gone): continue
            u = a+END+(row*1.1) % 3.6+int((a+END+.01)/3.6)*.83
            up = np.array([0., H, -.016])
            m.flat((a, y, FACE+.018), X, unit(up), b-a, np.linalg.norm(up), "siding", u, (row % 7)*H)
            m.flat((a, y, FACE), X, Z, b-a, .018, "siding", u, .02)


def window(m, glass, cloth, c, y0, y1, upper, warm=None):
    w, f = OPEN[1]-OPEN[0], FACE if upper else WALL
    m.data = (PAINT, 0.)
    x0, x1 = c-w*.5, c+w*.5
    for x, s in ((x0, 1.), (x1, -1.)): m.flat((x, y0, f), -Z*s if s > 0 else -Z, Y, .2, y1-y0, "blocks", .1, y0) if s < 0 else m.flat((x, y0, f-.2), Z, Y, .2, y1-y0, "blocks", .5, y0)
    m.flat((x0, y1, f-.2), X, Z, w, .2, "blocks", .2, 1.7)
    m.data = (STONE, 0.)
    m.bar((x0-.05, y0-.022, f-.045), (x1+.05, y0-.022, f-.045), .19, .05, "zinc" if upper else "walk", round_=.008)
    m.data = (0., .55)
    z = f-.075
    for a, b in (((x0+.018, y0, z), (x0+.018, y1, z)), ((x1-.018, y0, z), (x1-.018, y1, z)), ((x0, y0+.02, z), (x1, y0+.02, z)), ((x0, y1-.018, z), (x1, y1-.018, z)), ((c+.012, y0, z+.008), (c+.012, y1, z+.008)), ((c-.02, y0, z-.012), (c-.02, y1, z-.012))):
        m.bar(a, b, .036, .05 if a[0] == b[0] else .036, "alu", round_=.002, up=Z if a[0] == b[0] else Y)
    for a, b, dz in ((x0+.03, c-.01, -.014), (c+.02, x1-.03, .006)):
        glass.flat((a, y0+.035, z+dz), X, Y, b-a, y1-y0-.07, "milk")
    # The curtain, in two halves that do not quite meet.
    n = 32 if upper and warm is None else 64
    gap = .006 if warm is None else .012
    for a, b, k in ((x0, c-gap+.01, 0), (c+gap+.01, x1, 1)):
        s = np.linspace(a, b, n//2)
        ph = rng.random()*6.
        t = np.array([y0, y0+.12, (y0+y1)*.5, y1-.05, y1])
        wave = np.sin((s-a)*78.+ph+.8*np.sin((s-a)*17.+ph))*.016+.006*np.sin((s-a)*31.+ph)
        amp = np.array([1.3, 1.2, 1., .8, .5])
        p = np.stack([np.repeat(s[None], 5, 0)+np.outer(amp-1., np.sin(s*23.+ph))*.02, np.repeat(t[:, None], len(s), 1), f-.145+np.outer(amp, wave)], -1)
        nn = cloth._normals(p)
        nn *= np.sign(nn[..., 2:]+1e-9)
        uv = cloth.sheet.at("curtain", np.clip((s-x0)/1.5+.01, 0., 1.)[None].repeat(5, 0), np.clip((t-y0)/1.24, 0., 1.)[:, None].repeat(len(s), 1))
        if warm is None: cloth._quads(p, nn, np.broadcast_to(X, p.shape), uv)
        else:
            # Folds that turn to the lamp behind them let more of it through.
            at = cloth.count
            cloth._quads(p, nn, np.broadcast_to(X, p.shape), uv)
            d = np.hypot((p[..., 0]-warm[0])/.80, (p[..., 1]-warm[1])/.60)
            light = (.10+.90*np.exp(-d**2))*(.62+.38*np.tanh((wave/.016))[None])
            light = light*np.array([.35, .85, 1., .8, .25])[:, None]
            cloth.cols[4][-1][:, :3] = np.clip(light, 0., 1.).reshape(-1)[:, None]
    m.data = (0., 0.)
    m.flat((x0, y0, f-.19), X, Y, w, y1-y0, "black")


def knob(m, at, s, fine=True, z=1.):
    """A brass knob over its plate, with a keyhole in it."""
    m.data = (0., .8)
    x, y, zz = at
    old = m.within((x, y, zz), [X, -Z*z, Y*z])
    m.lathe([(.034, 0.), (.034, .003), (.030, .006), (.013, .008), (.012, .030), (.022, .038), (.029, .050), (.027, .062), (.016, .068), (.001, .069)], "brass", 18 if fine else 8)
    m.frame = old
    m.data = (0., 0.)
    if fine and z > 0: m.slab((x, y, zz+.0695), (.002, .009, .001), "black", bevel=.0002)


def door(m, d, y0, n, own=True):
    s = side(d)
    upper = y0 > 1.
    f = FACE if upper else WALL
    plate(m, (d-s*.66, y0+1.58, f), n)
    if not own: return
    m.data = (PAINT, 0.)
    for a in (-.475, .475): m.bar((d+a, y0, f-.092), (d+a, y0+2.052, f-.092), .216, .05, "cream", up=X, round_=.005)
    m.bar((d-.5, y0+2.075, f-.0915), (d+.5, y0+2.075, f-.0915), .216, .05, "cream", round_=.005)
    for a in (-.444, .444): m.bar((d+a, y0, f-.095), (d+a, y0+2.05, f-.095), .022, .012, "cream", up=X, round_=.002)
    m.bar((d-.45, y0+2.044, f-.095), (d+.45, y0+2.044, f-.095), .022, .012, "cream", round_=.002)
    m.data = (0., .6)
    m.bar((d-.45, y0+.008, f-.085), (d+.45, y0+.008, f-.085), .19, .016, "alu", round_=.004)
    leaf_(m, (d, y0, f-.1325), s, "door_a" if (n*7) % 3 else "door_b", upper)


def plate(m, at, n):
    """The number of a room, on the wall beside its lock."""
    x, y, z = at
    tilt = rng.normal()*.02
    m.data = (0., 0.)
    m.slab((x, y, z+.004 if y < 2.8 else z+.020), (.095, .125, .005), "no%d" % n, "black", axes=turn(0., 0., tilt), bevel=.0012)
    m.data = (0., .7)
    for k in (.0565, -.0545): m.bolt((x-tilt*k, y+k, z+(.0065 if y < 2.8 else .0225)), Z, .0034, .0016, "brass")


def leaf_(m, at, s, patch, upper=False):
    d, y0, z = at
    m.data = (WOOD, 0.)
    k = .84+.24*rng.random()
    m.tone = (k, k, k*.97)
    m.slab((d, y0+1.024, z), (.88, 2.012, .045), patch if s > 0 else (patch, (1., 0.), (0., 1.)), bevel=.003)
    m.tone = (1., 1., 1.)
    f = z+.0225
    m.data = (0., .7)
    old = m.within((d, y0+1.50, f), [X, -Z, Y])
    m.lathe([(.009, 0.), (.0085, .003), (.0055, .0035)], "brass", 12)
    m.lathe([(.0055, .0030), (.001, .0040)], "black", 10)
    m.frame = old
    knob(m, (d-s*.372, y0+1.0, f), s, not upper)


def wall_lamp(m, lit, d, y0, on=False):
    x, y = d-side(d)*.68, y0+2.08
    f = FACE if y0 > 1. else WALL
    m.data = (0., .3)
    old = m.within((x, y+.03, f), [X, -Z, Y])
    m.lathe([(.050, 0.), (.050, .012), (.040, .022), (.038, .075), (.001, .078)], "zinc", 14)
    m.frame = old
    m.data = (0., 0.)
    jar = [(.026, .035), (.036, .020), (.040, -.02), (.038, -.075), (.024, -.098), (.001, -.104)]
    old = (lit if on else m).within((x, y+.0, f+.085))
    (lit if on else m).lathe(jar, "milk", 14)
    (lit if on else m).frame = old
    m.data = (RAW, .4)
    old = m.within((x, y, f+.085))
    m.lathe([(.048, .040), (.050, .030), (.044, .026)], "zinc", 14)
    if y0 < 1.:
        for k in range(4):
            a = k*np.pi*.5+.6
            m.pipe([(.049*np.cos(a), .03, .049*np.sin(a)), (.053*np.cos(a), -.04, .053*np.sin(a)), (.040*np.cos(a), -.10, .040*np.sin(a)), (.004*np.cos(a), -.118, .004*np.sin(a))], .0018, "zinc", 4, caps=False)
        t = np.linspace(0., 2*np.pi, 13)
        m.pipe(np.c_[.0535*np.cos(t), np.full(13, -.035), .0535*np.sin(t)], .0018, "zinc", 4, caps=False)
    m.frame = old
    m.data = (0., .5)
    if y0 < 1.: m.pipe([(x, y+.075, f+.012), (x, 2.60, f+.012)], .0095, "zinc", 7, caps=False)


def building(dry, wet, glass, curtain16, lit1):
    lower_wall(dry)
    upper_wall(dry)
    for i, d in enumerate(DOORS):
        c = d+side(d)*(OPEN[0]+OPEN[1])*.5
        six = i == 5
        if not six: window(dry, glass, dry, c, *OPEN[2:], False)
        else:       # The sill is of the house, the window of the room.
            dry.data = (STONE, 0.)
            dry.bar((c-.775, .880, WALL-.010), (c+.775, .880, WALL-.010), .12, .05, "walk", round_=.008)
        window(dry, glass, curtain16 if six else dry, c, UPPER+4*1.45/7, UPPER+10*1.45/7, True, (c-.25, UPPER+1.25) if six else None)
        door(dry, d, 0., i+1, not six)
        door(dry, d, UPPER, i+11)
        wall_lamp(dry, lit1, d, 0., i == 1)
        wall_lamp(dry, lit1, d, UPPER)
    dry.data = (0., .5)
    for a, b in ((-16.2, -2.46), (2.46, 16.2)): dry.pipe([(a, 2.60, WALL+.012), (b, 2.60, WALL+.012)], .0095, "zinc", 7)
    for x in np.arange(-15.9, 16.2, 1.3):
        if abs(x) > 2.6: dry.slab((x, 2.60, WALL+.012), (.022, .040, .026), "zinc", bevel=.004)
    # Both ends of the house, the gables, the roof.
    for s in (-1., 1.):
        o = (s*END, 0., FACE if s > 0 else -40.4)
        ax = -Z if s > 0 else Z
        wet.data = (PAINT, 0.)
        wet.flat(o, ax, Y, 6.4, UPPER, "blocks", .8)
        wet.data = (WOOD, 0.)
        wet.flat((o[0], UPPER, o[2]), ax, Y, 6.4, 3.05, "siding", .4)
        g = np.array([(s*END, 5.86, -32.1), (s*END, 5.86, -40.5), (s*END, 6.98, -36.3)])
        wet.put(g, [X*s]*3, [Z]*3, wet.sheet.at("siding", [.02, .98, .5], [.02, .02, .8]), [(0, 1, 2)])
    x0, x1 = -17.8, 17.8
    wet.data = (0., 0.)
    rise = unit(np.array([0., 1.10, -4.35]))
    wet.flat((x0, 6.06, -31.95), X, rise, x1-x0, 4.487, "shingles")
    wet.flat((x1, 6.06, -40.65), -X, rise*[1., 1., -1.], x1-x0, 4.487, "shingles", .7)
    dry.data = (WOOD, 0.)
    dry.flat((x0, 5.86, -34.), X, Z, x1-x0, 2.0, "deck", .3)
    wet.data = (WOOD, 0.)
    wet.tone = (.62, .72, .62)
    wet.bar((x0, 5.95, -32.), (x1, 5.95, -32.), .03, .20, "plank")
    for x in (x0, x1):
        wet.bar((x, 5.95, -32.), (x, 7.05, -36.3), .03, .20, "plank")
        wet.bar((x, 5.95, -40.6), (x, 7.05, -36.3), .03, .20, "plank")
    wet.tone = (1., 1., 1.)
    # The gutter hangs a little where a strap has gone, and its two spouts.
    wet.data = (0., .5)
    line = [(x, 5.985-.022*np.exp(-((x+5.)/2.6)**2)-.030*np.exp(-((x-12.4)/1.8)**2), -31.945) for x in np.linspace(x0-.03, x1+.03, 24)]
    for a, b in zip(line[:-1], line[1:]): wet.bar(a, b, .11, .10, "zinc", round_=.03, caps=False)
    for x in (-15.68, 15.68):
        wet.pipe([(x, 5.95, -31.95), (x, 5.70, -31.96), (x, 5.38, -32.36), (x, 5.2, -32.40), (x, .22, -32.40), (x, .10, -32.36), (x, .06, -32.24)], .040, "zinc", 10, oval=(1.15, .8))
        for y in (.9, 2.2, 3.3, 4.9): wet.slab((x, y, -32.43), (.12, .025, .075), "zinc", bevel=.003)
    wet.data = (RAW, .3)
    for x, z, h in ((-9.4, -34.9, .5), (4.1, -35.3, .45), (11.9, -34.6, .6)): wet.pipe([(x, 6.4, z), (x, 7.05+h, z)], .045, "zinc", 10)
    wet.pipe([(1.7, 6.9, -36.3), (1.72, 9.3, -36.3)], .018, "zinc", 6)
    wet.pipe([(1.05, 9.15, -36.2), (2.5, 9.05, -36.4)], .010, "zinc", 5)
    for k in range(8): wet.pipe([(1.12+k*.19, 9.14-k*.013, -36.2-.02*k-.5+.03*k), (1.12+k*.19, 9.14-k*.013, -36.2-.02*k+.5-.03*k)], .005, "zinc", 4)


def gallery(dry, wet):
    x0, x1 = -16.6, 16.82
    dry.data = (WOOD, 0.)
    dry.flat((x0, 2.81, -34.), X, Z, x1-x0, 1.47, "deck")
    wet.data = (WOOD, 0.)
    wet.flat((x0, UPPER, -32.5), X, -Z, x1-x0, 1.5, "deck", .9)
    dry.tone = (.86, .84, .74)
    for i, x in enumerate(np.arange(x0+.03, x1, .608)):
        dry.bar((x, 2.75+rng.normal()*.0015, -34.), (x+rng.normal()*.004, 2.75, -32.53), .045, .12, "plank", caps=False)
    dry.bar((x0, 2.74, FACE+.022), (x1, 2.74, FACE+.022), .044, .14, "plank")
    dry.tone = wet.tone = (1., 1., 1.)
    wet.data = (RAW, .1)
    # A channel of steel, its web and two flanges.
    wet.bar((x0, 2.745, -32.515), (x1, 2.745, -32.515), .012, .20, "iron", round_=.002)
    for y in (2.648, 2.842): wet.bar((x0, y, -32.49), (x1, y, -32.49), .055, .010, "iron", round_=.003)
    wet.bar((x0, 2.745, -34.), (x0, 2.745, -32.5), .012, .20, "iron", round_=.002)
    for x in POSTS+(16.80,):
        wet.bar((x, 0., -32.58), (x, 2.645, -32.58), .089, .089, "iron", up=X, round_=.009)
        wet.slab((x, .013, -32.58), (.19, .19, .012), "iron", axes=[X, -Z, Y], bevel=.003)
        for a in (-1, 1):
            for b in (-1, 1): wet.bolt((x+a*.073, .019, -32.58+b*.073), Y, .010, .012, "scale", .014)
        wet.slab((x, 2.638, -32.58), (.15, .13, .010), "iron", axes=[X, -Z, Y], bevel=.002)
        for a in (-1, 1): wet.bolt((x+a*.055, 2.745, -32.508), Z, .011, .009, "scale", .015)
        wet.bar((x, UPPER, -32.58), (x, 5.85, -32.58), .070, .070, "iron", up=X, round_=.007)
    # The rail. One picket is bent and two are gone.
    wet.bar((x0, UPPER+.95, -32.55), (x1, UPPER+.95, -32.55), .045, .032, "iron", round_=.007)
    wet.bar((x0, UPPER+.09, -32.55), (x1, UPPER+.09, -32.55), .030, .018, "iron", round_=.003)
    for i, x in enumerate(np.arange(x0+.06, x1, .118)):
        if i in (71, 72, 203): continue
        lean = .05 if i in (74, 150) else rng.normal()*.002
        wet.bar((x, UPPER+.09, -32.55), (x+lean, UPPER+.94, -32.55), .013, .013, "iron", up=X, round_=0., caps=False)
    for y in (.95, .09): wet.bar((x0+.02, UPPER+y, -34.), (x0+.02, UPPER+y, -32.55), .035, .03, "iron")
    for z in np.arange(-33.9, -32.6, .118): wet.bar((x0+.02, UPPER+.09, z), (x0+.02, UPPER+.94, z), .013, .013, "iron", up=X, round_=0., caps=False)


def strip(dry):
    dry.data = (STONE, 0.)
    dry.flat((-16.6, .008, -32.47), X, -Z, 34.5, 1.53, "walk", .3, .02)
    dry.flat((-16.6, -.05, -32.462), X, unit(np.array([0., .058, -.008])), 34.5, .0586, "walk", .3, .0)
    dry.flat((-1.2, .008, FACE), X, -Z, 2.4, 1.2, "walk", 1.1, .3)
    for d, yaw, off in ((-13.8, .02, 0.), (-6.6, -.05, .02), (6.6, .16, -.05), (10.2, .01, .03)):
        dry.data = (0., 0.)
        axes = turn(yaw) @ np.eye(3)
        dry.slab((d+off, .014, WALL+.31+abs(yaw)*.3), (.72, .44, .012), "mat", axes=np.array([X, -Z, Y]) @ axes, bevel=.003)


def stair(wet):
    x0, x1 = 16.88, 17.84
    wet.data = (RAW, .1)
    for x in (x0, x1): wet.bar((x, -.02, -29.98), (x, 2.80, -33.38), .040, .23, "iron", round_=.005)
    for k in range(14):
        y, z = P.COURSE*(k+1)-.0, -30.2-.24*k
        wet.data = (RAW, .35)
        wet.slab((17.36, y-.004, z), (.94, .268, .008), "tread", axes=[X, -Z, Y], bevel=.002)
        wet.slab((17.36, y-.022, z+.130), (.94, .038, .006), ("tread", (0., 1.), (.02, .12)), bevel=.002)
        wet.data = (RAW, .1)
        for x in (x0+.03, x1-.03): wet.slab((x, y-.028, z), (.03, .04, .22), "iron", bevel=.003)
    wet.slab((17.36, UPPER-.005, -33.72), (1.06, .56, .010), "tread", axes=[X, -Z, Y])
    wet.bar((17.88, 0., -33.42), (17.88, 3.80, -33.42), .06, .06, "iron", up=X)
    wet.bar((17.88, 3.80, -33.42), (17.88, 3.80, -34.), .04, .032, "iron")
    wet.bar((17.88, 3.32, -33.42), (17.88, 3.32, -34.), .02, .02, "iron")
    lift = lambda t, h: (.0+2.82*t+h, -30.06-3.32*t)
    for x in (x0, x1):
        a, b = lift(0., .92), lift(1., .95)
        wet.pipe([(x, a[0]-.20, a[1]+.07), (x, a[0]-.03, a[1]+.06), (x, a[0]+.02, a[1]), (x, b[0], b[1])], .021, "iron", 10)
        m = lift(0., .48), lift(1., .50)
        wet.pipe([(x, m[0][0], m[0][1]), (x, m[1][0], m[1][1])], .012, "iron", 7)
        for t in (0.02, .34, .67, 1.):
            c, e = lift(t, 0.), lift(t, .93)
            wet.pipe([(x, c[0], c[1]), (x, e[0], e[1])], .017, "iron", 8)
    # The chain before it, and what hangs on the chain.
    wet.data = (RAW, .5)
    n = 27
    s = np.linspace(0., 1., n)
    q = np.c_[x0+.02+(x1-x0-.04)*s, .90-.13*(1.-(2.*s-1.)**2), np.full(n, -29.985)]
    for i in range(n-1):
        c, d = (q[i]+q[i+1])*.5, unit(q[i+1]-q[i])
        w = unit(np.cross(d, Z)) if i % 2 else Z
        t = np.linspace(0., 2*np.pi, 9)
        wet.pipe(c+np.outer(np.cos(t), d)*.025+np.outer(np.sin(t), w)*.0105, .0035, "zinc", 5, caps=False)
    for dx in (-.17, .17): wet.pipe([(17.36+dx, .775+.02, -29.985), (17.36+dx, .735, -29.980)], .0028, "zinc", 4)
    wet.data = (0., 0.)
    wet.slab((17.36, .640, -29.978), (.40, .22, .003), "guests", "zinc", axes=turn(0., .05, .018), bevel=.001)


def niche(dry, lit2):
    dry.data = (PAINT, 0.)
    dry.flat((-1.2, 0., FACE-1.2), X, Y, 2.4, 2.75, "blocks", .6)
    dry.flat((-1.2, 0., FACE), -Z, Y, 1.2, 2.75, "blocks", 1.9)
    dry.flat((1.2, 0., FACE-1.2), Z, Y, 1.2, 2.75, "blocks", 2.6)
    dry.data = (WOOD, 0.)
    dry.flat((-1.2, 2.72, FACE-1.2), X, Z, 2.4, 1.22, "deck", .5)
    f = FACE-.35
    c = -.45
    dry.data = (0., 0.)
    dry.slab((c, .87, f-.4), (1.1, 1.66, .8), "ice", "cream", bevel=.014)
    # Its sides are plain: the lettering of the front begins at .6 of the patch.
    for q, along, x0 in ((1., -Z, f-.014), (-1., Z, f-.786)):
        dry.flat((c+q*.551, .054, x0), along, Y, .772, 1.632, "black")
        dry.cols[3][-1][:] = dry.sheet.at("ice", [.02, .54, .54, .02], [.01, .01, .99, .99])
    for x in (-.93, .03):
        dry.slab((x, .02, f-.08), (.05, .05, .05), "black")
        dry.slab((x, .02, f-.70), (.05, .05, .05), "black")
    # The lit front in its frame.
    lit2.flat((c-.49, 1.245, f+.012), X, Y, .98, .385, "milk")
    lit2.cols[3][-1][:] = lit2.sheet.at("ice_lit", [.01, .99, .99, .01], [.02, .02, .98, .98])
    dry.data = (0., .6)
    for y in (1.236, 1.638): dry.bar((c-.51, y, f+.010), (c+.51, y, f+.010), .030, .022, "alu", round_=.003)
    for x in (-.50, .50): dry.bar((c+x, 1.236, f+.010), (c+x, 1.638, f+.010), .022, .030, "alu", up=X, round_=.003)
    # The hatch stands a hand open, and under it the place for the bucket.
    x = -.64
    dry.data = (0., 0.)
    dry.slab((x, .845, f+.004), (.46, .32, .006), "black", bevel=.001)
    dry.slab((x, .470, f+.004), (.46, .40, .006), "black", bevel=.001)
    dry.data = (0., .6)
    for y in (.262, .678): dry.bar((x-.24, y, f+.012), (x+.24, y, f+.012), .026, .020, "alu", round_=.003)
    for a in (-.235, .235): dry.bar((x+a, .262, f+.012), (x+a, 1.02, f+.012), .020, .026, "alu", up=X, round_=.003)
    axes = turn(0., -.36, 0.)
    dry.slab(np.array((x, 1.012, f+.020))-axes[1]*.165, (.45, .325, .014), ("alu", (.1, .6), (0., 1.)), axes=axes, bevel=.004)
    dry.pipe([np.array((x-.10, 1.012, f+.022))-axes[1]*.27, np.array((x-.09, 1.012, f+.022))-axes[1]*.275+axes[2]*.035, np.array((x+.09, 1.012, f+.022))-axes[1]*.275+axes[2]*.035, np.array((x+.10, 1.012, f+.022))-axes[1]*.27], .008, "alu", 7)
    for a in np.linspace(-.20, .20, 12): dry.pipe([(x+a, .285, f), (x+a, .285, f+.25), (x+a, .300, f+.262)], .0035, "zinc", 5, caps=False)
    dry.pipe([(x-.21, .280, f), (x-.21, .280, f+.255), (x+.21, .280, f+.255), (x+.21, .280, f)], .006, "zinc", 6)
    old = dry.within((x+.02, .290, f+.130), turn(.5))
    R = [(.001, .004), (.082, .004), (.086, 0.), (.090, .006), (.112, .215), (.117, .222), (.114, .226), (.108, .219), (.086, .010)]
    dry.data = (RAW, .5)
    dry.lathe(R, "zinc", 26)
    t = np.linspace(.0, np.pi, 11)
    dry.pipe(np.c_[.115*np.cos(t), .205-.060*np.sin(t), .118*np.sin(t)], .0028, "zinc", 5)
    dry.data = (0., 0.)
    for k in range(70):
        r, a = .093*rng.random()**.5, rng.random()*6.283
        old2 = dry.within((r*np.cos(a), .178+.045*(1.-(r/.1)**2)*rng.random()+.012, r*np.sin(a)), turn(*rng.random(3)*6.))
        dry.slab((0., 0., 0.), (.027, .024, .021), "milk", bevel=.005)
        dry.frame = old2
    dry.frame = old
    for q in ((-.42, .02, f+.36), (-.20, .02, f+.22), (-.86, .02, f+.31)):
        old = dry.within(q, turn(*rng.random(3)*.6))
        dry.slab((0., 0., 0.), (.024, .018, .021), "milk", bevel=.005)
        dry.frame = old
    # Water comes and goes.
    dry.data = (RAW, .4)
    dry.pipe([(.62, 0., FACE-1.16), (.62, .92, FACE-1.16), (.60, .98, FACE-1.16), (.10, 1.0, FACE-1.12)], .011, "zinc", 8)
    dry.data = (0., 0.)
    dry.pipe([(.12, .12, FACE-1.05), (.30, .03, FACE-1.), (.52, .022, FACE-.86), (.72, .022, FACE-.96), (.86, .02, FACE-1.1)], .012, "black", 8)
    dry.pipe([(.10, .5, FACE-1.1), (.34, .30, FACE-1.13), (.62, .75, FACE-1.17), (.9, 1.16, FACE-1.18)], .005, "black", 6)
    dry.slab((.9, 1.20, FACE-1.185), (.08, .12, .03), "cream")
    # The fixture under the gallery.
    dry.slab((.4, 2.665, FACE+.30), (1.28, .11, .055), "cream", axes=[X, -Z, Y], bevel=.006)
    for x in (-.215, 1.015): dry.slab((x, 2.618, FACE+.30), (.018, .05, .055), "milk", bevel=.004)
    lit2.pipe([(-.205, 2.612, FACE+.30), (1.005, 2.612, FACE+.30)], .0165, "milk", 12)


def key_board(dry):
    dry.data = (WOOD, 0.)
    dry.slab(BOARD, (.62, .50, .03), "board", "plank", bevel=.004)
    dry.data = (0., .8)
    for x in (-.285, .285):
        for y in (-.225, .225): dry.bolt((BOARD[0]+x, BOARD[1]+y, FACE+.0445), Z, .0055, .002, "brass")
    for i in range(8):
        x, y = BOARD[0]-.225+(i % 4)*.15, BOARD[1]+.06-.22*(i//4)+.0475
        t = np.linspace(-np.pi*.5, np.pi*.62, 9)
        hook = [(x, y+.0085, FACE+.043), (x, y+.0085, FACE+.049)]+[(x, y+.0085-.0095*0+.009*np.sin(s)-.0005+.0005, FACE+.052+.009*np.cos(s)) for s in t[1:]]
        hook = [(x, y+.006, FACE+.043), (x, y+.006, FACE+.052), (x, y+.007, FACE+.060), (x, y+.012, FACE+.066), (x, y+.019, FACE+.067), (x, y+.023, FACE+.064)]
        dry.pipe(hook, .0016, "brass", 6)
        dry.pipe([(x, y+.006, FACE+.0445), (x, y+.006, FACE+.0465)], .005, "brass", 10)


def key(m, swing, down=1.):
    """A brass key that hangs from its ring."""
    old = m.within((0., .0475, -.0062), turn(0., 0., swing+(0. if down > 0 else np.pi)))
    m.data = (0., .85)
    t = np.linspace(.35, 2*np.pi-.35, 14)
    bow = [(.0112*np.sin(s), -.0165+.0112*np.cos(s)) for s in np.linspace(-2.72, 2.72, 15)]
    blade = [(.0032, -.030), (.0032, -.047)]
    for k in range(5): blade += [(.0032-.0014*(k % 2)-.0004*k, -.049-.0072*k), (.0032-.0014*((k+1) % 2), -.0525-.0072*k)]
    blade += [(.0006, -.0905), (-.0030, -.0870), (-.0030, -.030)]
    q = bow+blade
    m.plate(q, -.001, .001, "brass", lambda x, y: (np.clip(.5+np.asarray(x)*4., .02, .98), np.clip(1.+np.asarray(y)*9., .02, .98)))
    m.data = (0., 0.)
    old2 = m.within((0., -.0085, 0.), [X, Z, -Y])
    for z in (-.0012, .0012): m.lathe([(.0032, z), (.0002, z)], "black", 10)
    m.frame = old2
    m.frame = old


def ring(m):
    m.data = (0., .85)
    t = np.linspace(0., 2*np.pi, 19)
    m.pipe(np.c_[.0030*np.sin(t*1.)*0+.0045*np.cos(t), .0475+.0105*np.sin(t), .0095*np.cos(t)], .0009, "zinc", 5, caps=False)


def fob(m, patch, over=False, tilt=0.):
    W, H = P.TAG
    r = .006
    q = []
    for cx, cy, a in ((W*.5-r, H*.5-r, 0.), (-W*.5+r, H*.5-r, 90.), (-W*.5+r, -H*.5+r, 180.), (W*.5-r, -H*.5+r, 270.)):
        q += [(cx+r*np.cos(np.radians(a+t)), cy+r*np.sin(np.radians(a+t))) for t in (0., 30., 60., 90.)]
    if over:        # The old hole has torn out through the rim, above the PINE REST.
        i = 4
        q[i:i] = [(.0042, H*.5), (.0030, H*.5-.0022), (.0036, H*.5-.0058), (.0022, H*.5-.0092), (-.0012, H*.5-.0099), (-.0035, H*.5-.0070), (-.0031, H*.5-.0038), (-.0014, H*.5-.0016), (-.0021, H*.5)]
    old = m.within((0., 0., 0.), turn(0., 0., np.pi if over else tilt))
    m.data = (0., 0.)
    m.plate(q, -.0019, .0019, patch, lambda x, y: (np.asarray(x)/W+.5, np.asarray(y)/H+.5))
    m.frame = old
    old = m.within((0., H*.5-.0065, 0.), [X, Z, -Y])
    for z in (-.00200, .00200): m.lathe([(.0027, z), (.0002, z)], "black", 10)
    m.frame = old


def chair(m, x, z, yaw, tone):
    """A shell-back lawn chair of pressed steel, on a spring of bent tube."""
    old = m.within((x, .008, z), turn(yaw))
    m.data = (RAW, .1)
    m.tone = tone
    s = np.linspace(-1., 1., 29)
    def shell(rows, at):
        p = np.array([[at(u, v) for u in s] for v in np.linspace(0., 1., rows)])
        n = m._normals(p)
        uv = m.sheet.at("iron", np.clip(.04+(s+1.)*.24, 0, 1)[None].repeat(rows, 0), np.linspace(.03, .97, rows)[:, None].repeat(len(s), 1))
        t = np.broadcast_to(X, p.shape)
        m._quads(p, n, t, uv)
        m._quads(p-n*.0016, -n, t, uv)
        edge = np.vstack([p[0], p[1:, -1], p[-1, ::-1][1:], p[::-1, 0][1:]])
        m.pipe(edge, .0055, "iron", 5, caps=False)
    flute = lambda u: .0055*abs(np.sin(u*np.pi*3.5))
    def back(u, v):
        w = .245*(.86+.20*np.sin(v*2.2))
        top = .40+.055*np.cos(u*np.pi*.5)+.012*abs(np.cos(u*np.pi*2.5))
        return (u*w, .415+v*top, -.175-.17*v-.05*v*v+.045*u*u-flute(u)*min(1., v*3.))
    def seat(u, v): return (u*(.235+.015*v), .375+.030*v+.028*u*u+.018*(2.*v-1.)**4-flute(u)*.5, -.200+.43*v)
    shell(12, back)
    shell(10, seat)
    m.tone = tuple(.55+.4*c for c in tone)
    line = lambda k: [(k*.255, .60, -.27), (k*.275, .615, -.20), (k*.285, .625, .0), (k*.285, .620, .20), (k*.283, .585, .262), (k*.278, .50, .275), (k*.27, .10, .235), (k*.268, .035, .205), (k*.265, .014, .14), (k*.262, .013, -.22), (k*.20, .013, -.262), (0., .013, -.268)]
    m.pipe(line(-1)+line(1)[::-1][1:], .0125, "iron", 9)
    for y, zz in ((.372, -.12), (.392, .13)): m.pipe([(-.275, y-.012, zz+.0), (.275, y-.012, zz)], .010, "iron", 7)
    for k in (-1., 1.):
        for zz in (-.12, .13): m.pipe([(k*.272, .36, zz), (k*.284, .615, zz)], .008, "iron", 6)
        m.bolt((k*.20, .60, -.262), Z, .008, .006, "scale", .011)
    m.tone = (1., 1., 1.)
    m.frame = old


def small(dry, lit1):
    chair(dry, 4.72, WALL+.42, .22, (1.25, 1.35, 1.25))
    chair(dry, -4.85, WALL+.40, -.42, (1.5, 1.35, .95))
    # A tin ash tray on the sill beside the first chair. The cigarette is still long.
    y = OPEN[2]+.004
    old = dry.within((5.22, y, WALL+.010))
    dry.data = (RAW, .5)
    dry.lathe([(.001, .002), (.036, .002), (.046, .016), (.049, .016), (.040, 0.)], "zinc", 18)
    dry.data = (0., 0.)
    for a in (.4, 2.1, 4.4): dry.pipe([(.012*np.cos(a), .006, .012*np.sin(a)), (.028*np.cos(a+.3), .007, .028*np.sin(a+.3))], .0038, "milk", 7)
    dry.pipe([(.010, .012, .006), (.060, .020, .018)], .0038, "milk", 8)
    dry.frame = old


def sign(m, tube):
    m.pose((FIR[0], 0., MID))
    tube.pose((FIR[0], 0., MID))
    q = F.outline()
    here = lambda x, y: (np.asarray(x)/F.WIDE+.5, (np.asarray(y)-F.LOW)/F.TALL)
    m.data = (RAW, 0.)
    f = ears(q)
    # Both faces with a point every few centimetres, for the dents of forty years.
    for s in (1., -1.):
        p = np.c_[q, np.full(len(q), s*F.FACE)]
        m.put(p, np.tile(Z*s, (len(q), 1)), np.tile(X*s, (len(q), 1)), m.sheet.at("fir", np.asarray(q[:, 0])*s/F.WIDE+.5, (q[:, 1]-F.LOW)/F.TALL), f)
    for a, b in zip(q, np.roll(q, -1, 0)): 
        d = b-a
        if np.hypot(*d) < 1e-6: continue
        n = np.r_[d[1], -d[0], 0.]/np.hypot(*d)
        if F.inside((a[0]+b[0])*.5+n[0]*.002, (a[1]+b[1])*.5+n[1]*.002) > 0: n = -n
        k = (a[0]+a[1])*.7 % .8
        m.put([(*a, -F.FACE-.003), (*b, -F.FACE-.003), (*b, F.FACE+.003), (*a, F.FACE+.003)], [n]*4, [Z]*4, m.sheet.at("iron", [k*.8, k*.8+np.hypot(*d)/1.2, k*.8+np.hypot(*d)/1.2, k*.8], [.1, .1, .62, .62]), [(0, 1, 2), (0, 2, 3)])
    x0, y0, x1, y1 = F.PANEL
    m.slab((0., (y0+y1)*.5, 0.), (x1-x0, y1-y0, F.BOARD*2), "panel", bevel=.006)
    x0, y0, x1, y1 = F.SMALL
    m.slab((0., (y0+y1)*.5, 0.), (x1-x0, y1-y0, .20), "vacancy", bevel=.005)
    m.data = (RAW, .1)
    m.bar((0., -.03, 0.), (0., 1.0, 0.), .12, .12, "iron", up=X, round_=.012)
    m.slab((0., .014, 0.), (.32, .32, .016), "iron", axes=[X, -Z, Y])
    for a in (-1, 1):
        for b in (-1, 1): m.bolt((a*.125, .022, b*.125), Y, .014, .018, "scale", .020)
        m.slab((a*.10, .09, 0.), (.10, .14, .010), "iron", bevel=.003)
    # The transformer at the end of the panel, its cable and its pipe.
    m.data = (RAW, .3)
    m.slab((1.06, 1.02, 0.), (.20, .34, .21), "zinc", bevel=.007)
    m.slab((1.06, 1.02, .108), (.17, .30, .006), ("zinc", (.4, .7), (.1, .7)), bevel=.002)
    m.bolt((1.12, 1.02, .111), Z, .007, .005, "scale")
    m.pipe([(1.06, .86, 0.), (1.06, .30, 0.), (1.05, .12, .0), (1.02, -.04, .0)], .014, "zinc", 9)
    m.slab((1.06, .85, 0.), (.05, .03, .05), "zinc", bevel=.006)
    m.data = (0., 0.)
    m.pipe([(1.0, .87, .05), (.96, .66, .05), (.70, .60, .03), (.44, .605, .02)], .006, "black", 6)
    for s in (1., -1.): m.pipe([(1.0, 1.14, s*.10), (.99, 1.24, s*.15), (.90, 1.33, s*.15), (.62, 1.44, s*.13), (.55, 1.50, s*.105)], .0055, "black", 6)
    # The glass.
    for group, lines in enumerate(F.tubes()):
        for q in lines:
            q = q[np.r_[True, np.linalg.norm(np.diff(q, axis=0), axis=1) > 1e-4]]
            low = q[:, 1].mean() < F.PANEL[3]
            face = .10 if group else (F.BOARD if low else F.FACE)
            for s in (1., -1.):
                z = face+F.STAND
                way = np.r_[0., np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
                a, b = q[0], q[-1]
                r = F.RADIUS*(.8 if group else 1.)
                line = np.vstack([[(a[0], a[1], s*(face+.012)), (a[0], a[1], s*(z-.012))], np.c_[q, np.full(len(q), s*z)], [(b[0], b[1], s*(z-.012)), (b[0], b[1], s*(face+.012))]])
                line = line*[s, 1., 1.]        # Both faces read from left to right.
                tube.tone = (float(group), 0., 0.)
                tube.pipe(line, r, "milk", 6, caps=False)
                for e in (a, b): m.pipe([(s*e[0], e[1], s*(face-.002)), (s*e[0], e[1], s*(face+.022))], .0115, "black", 7)
                for t in np.arange(.22, way[-1]-.1, .42):
                    c = np.array([np.interp(t, way, q[:, 0]), np.interp(t, way, q[:, 1])])
                    m.pipe([(s*c[0], c[1], s*(face-.001)), (s*c[0], c[1], s*(z-r))], .0035, "milk", 5, caps=False)


def tone(p):
    """Slow changes of colour over the whole house, so that no bay is like the next."""
    a = np.sin(p[:, 0]*.83+1.3*np.sin(p[:, 1]*.9+.4))+np.sin(p[:, 0]*2.17+p[:, 1]*1.4+p[:, 2])*.7+np.sin(p[:, 0]*.31+2.)*.9
    return np.clip(.90+.075*a, .6, 1.1)


def slim(glb):
    """Forget what the corners were before they were divided and lit."""
    used, meta = {}, glb.meta
    fresh = shade.Glb.__new__(shade.Glb)
    fresh.meta, fresh.blob = dict(accessors=[], bufferViews=[]), bytearray()
    def keep(i, target=34962):
        a = meta["accessors"][i]
        view = meta["bufferViews"][a["bufferView"]]
        kind = np.dtype(shade.KINDS[a["componentType"]])
        wide = shade.WIDE[a["type"]]
        start, step = view.get("byteOffset", 0)+a.get("byteOffset", 0), view.get("byteStride", kind.itemsize*wide)
        rows = np.ndarray((a["count"], wide), kind, bytes(glb.blob[start:start+step*(a["count"]-1)+kind.itemsize*wide]), 0, (step, kind.itemsize)).copy()
        return fresh.store(rows if wide > 1 else rows.reshape(-1), a["type"], a.get("normalized", False), target, "min" in a)
    for mesh in meta["meshes"]:
        for prim in mesh["primitives"]:
            prim["attributes"] = {k: keep(i) for k, i in prim["attributes"].items()}
            prim["indices"] = keep(prim["indices"], 34963)
    meta.update(fresh.meta)
    glb.blob = fresh.blob


def bake(path, things):
    glb = shade.Glb(path)
    parts, shadow = [], shade.Shadow()
    longest = dict(Walls=.6, Dry=2.2, Wet=4., Sign=.6)
    for name, prim, m in glb.parts():
        columns = {k: glb.read(i) for k, i in prim["attributes"].items()}
        faces = glb.read(prim["indices"]).reshape(-1, 3).astype(int)
        was = len(faces)
        if name in longest: columns, faces = shade.cut(columns, faces, longest[name])
        world = np.eye(4)
        world[:3, 3] = things.get(name, (0., 0., 0.))
        parts.append(dict(name=name, prim=prim, columns=columns, faces=faces, world=world, fresh=len(faces) != was))
        if name not in ("Glass", "Tubes", "Lit1", "Lit2", "Key9b"): shadow.add(shade.place(columns, world)[0], faces)
    shadow.ground(-.012)
    for q in parts:
        if q["name"] in ("Walls", "Dry", "Wet"):
            c = q["columns"]["COLOR_0"]
            q["columns"]["COLOR_0"] = np.c_[np.clip(c[:, :3]*tone(q["columns"]["POSITION"])[:, None], 0., 1.), c[:, 3:]]
    # Behind door six there will be a room, and no night.
    x, z = 6.6, FACE
    box = np.array([(x+a, y, z+c) for a in (-1.75, 1.75) for y in (0., 2.45) for c in (-.21, -5.4)])
    shadow.add(box, np.array([(0, 1, 2), (1, 3, 2), (4, 6, 5), (5, 6, 7), (2, 3, 6), (3, 7, 6), (1, 5, 3), (3, 5, 7), (0, 2, 4), (2, 6, 4)]))
    shade.bake_corners(glb, parts, shadow, LAMPS, 160, 10)
    # The bake knows one bounce of nothing. Under the gallery the wet yard and the
    # boards overhead give back a good part of the night.
    for q in parts:
        if q["name"] not in ("Walls", "Dry"): continue
        i = q["prim"]["attributes"]["COLOR_0"]
        c = glb.read(i)
        c[:, 3] = 1.-(1.-c[:, 3])**1.9
        q["prim"]["attributes"]["COLOR_0"] = glb.store(shade.share(c), "VEC4", True)
    slim(glb)
    glb.write(path)
    print(path.name, sum(len(q["faces"]) for q in parts), "triangles,", round(path.stat().st_size/1e6, 2), "MB")


def main():
    s = P.sheet()
    if "--keep-sheet" not in sys.argv:
        s.save(TO/"court")
        P.grain(TO/"court_grain.png")
        Image.fromarray(np.round(F.light()*255.).astype(np.uint8), "RGBA").save(TO/"court_neon.png")
    names = ("Walls", "Dry", "Wet", "Sign", "Tubes", "Glass", "Curtain16", "Lit1", "Lit2")
    m = {n: Works(s) for n in names}
    m["Dry"].walls = m["Walls"]
    building(m["Dry"], m["Wet"], m["Glass"], m["Curtain16"], m["Lit1"])
    gallery(m["Dry"], m["Wet"])
    strip(m["Dry"])
    stair(m["Wet"])
    niche(m["Dry"], m["Lit2"])
    key_board(m["Dry"])
    small(m["Dry"], m["Lit1"])
    sign(m["Sign"], m["Tubes"])
    things = {}
    for i, n in enumerate(HOOKS):
        t = m["Key%d" % n] = Works(s)
        ring(t)
        fob(t, "tag6" if n == 9 else "tag%d" % n, n == 9, rng.normal()*.03)
        at = (BOARD[0]-.225+(i % 4)*.15, BOARD[1]+.06-.22*(i//4), BOARD[2]+.03)
        things["Key%d" % n] = at
        if n == 9:
            for k, down in (("Key9a", 1.), ("Key9b", -1.)):
                m[k] = Works(s)
                key(m[k], .16, down)
                things[k] = at
        else: key(t, rng.choice([-1., 1.])*rng.uniform(.08, .22))
    write(TO/"court.glb", list(m.items()))
    bake(TO/"court.glb", things)


if __name__ == "__main__": main()
