"""The telephone on the wall: a black rotary set of the seventies. Writes game/town/people/wall_phone.glb.

    python tools/town/people/phone.py

Metres. x to the right, y up, z out of the wall; the middle of the back is the origin.
Body, Dial, Hook    as they hang on the wall
Receiver            round its own middle: ear cap at +y, mouth cap and cord at -y, caps look at -z.
                    wall_phone.gd lays it across the hook or lets it dangle
Cord                as it sags from a receiver on its hook
CordLong            pulled out by a receiver that dangles, round SOCKET. Only one of the two is drawn
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / 'storm/figure')]
from scipy.spatial import Delaunay

import flesh
from finish import OUT, Part, join, slab, visible
from glb import Model, unit

HOOK, SOCKET, DROP = np.array([0., 0., .108]), np.array([-.035, -.135, .045]), .95      # as in wall_phone.gd
FRONT, DIAL = .088, (0., -.074)         # how far the face stands out, the middle of the dial on it
TAIL = np.array([0., -.147, .006])      # where the cord leaves the sleeve of the receiver
STUB = .020                             # the sleeve under the body
TURNS, WIRE, COIL = 50, .0018, .0048    # of the cord, radii
BLACK, DARK, CREAM, CHROME = (.066, .066, .070), (.050, .050, .053), (.74, .71, .62), (.36, .36, .365)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def faces(rows, n, closed=True):
    g = np.arange(rows * n).reshape(rows, n)
    if closed:
        g = np.c_[g, g[:, :1]]
    a, b, c, d = g[:-1, :-1], g[:-1, 1:], g[1:, 1:], g[1:, :-1]
    return np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])


def tidy(p, f, n):
    """no empty faces, and all of them the way their normals look"""
    c = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    keep = np.linalg.norm(c, axis=1) > 1e-12
    f, c = f[keep], c[keep]
    back = (c * n[f].mean(1)).sum(1) < 0
    f[back] = f[back][:, ::-1]
    return f


def lathe(profile, sides, tint, at=(0, 0, 0), axis=(0, 0, 1), sharp=38.):
    """profile: (radius, height) up the outside and in over the top. Corners over sharp degrees stay corners"""
    q = np.asarray(profile, float)
    d = np.diff(q, axis=0)
    m = unit(np.stack([d[:, 1], -d[:, 0]], 1))
    rows, norm = [q[0]], [m[0]]
    for i in range(1, len(d)):
        if m[i - 1] @ m[i] > np.cos(np.radians(sharp)):
            rows.append(q[i]); norm.append(unit(m[i - 1] + m[i]))
        else:
            rows += [q[i], q[i]]; norm += [m[i - 1], m[i]]
    rows, norm = np.array(rows + [q[-1]]), np.array(norm + [m[-1]])
    a = np.arange(sides) * 2 * np.pi / sides
    z = unit(np.asarray(axis, float)); x = unit(np.cross([0, 1., 0] if abs(z[1]) < .9 else [1., 0, 0], z)); y = np.cross(z, x)
    ring = np.cos(a)[:, None] * x + np.sin(a)[:, None] * y
    p = (rows[:, None, :1] * ring + rows[:, None, 1:] * z).reshape(-1, 3) + at
    n = (norm[:, None, :1] * ring + norm[:, None, 1:] * z).reshape(-1, 3)
    return Part(p, tidy(p, faces(len(rows), sides), n), n, tint=tint)


def circle(c, r, n, turn=0.):
    a = np.arange(n) * 2 * np.pi / n + turn
    return np.stack([c[0] + r * np.cos(a), c[1] + r * np.sin(a)], 1)


def plate(outer, holes, z, tint, at=(0, 0, 0), axis=(0, 0, 1), inner=None):
    """a flat sheet with round holes. outer: (radius, corners), holes: (middle, radius, corners)"""
    rings = [circle((0, 0), *outer)] + [circle(c, r, k) for c, r, k in holes] + ([circle((0, 0), *inner)] if inner else [])
    q = np.concatenate(rings)
    f = Delaunay(q).simplices
    m = q[f].mean(1)
    for c, r, k in list(holes) + ([((0, 0), *inner)] if inner else []):
        keep = np.linalg.norm(m - c, axis=1) > r * np.cos(np.pi / k) * .98
        f, m = f[keep], m[keep]
    w = unit(np.asarray(axis, float)); x = unit(np.cross([0, 1., 0], w)); y = np.cross(w, x)
    p = q[:, :1] * x + q[:, 1:] * y + z * w + at
    n = np.tile(w, (len(p), 1))
    return Part(p, tidy(p, f, n), n, tint=tint)


def swept(p, r, sides, tint, ref=None, flat=1.):
    """a rod along points. ref: which way its first side looks at every point. r may change"""
    p = np.asarray(p, float); k = len(p)
    t = unit(np.gradient(p, axis=0))
    if ref is None:
        ref = [np.cross(t[0], [1., 0, 0] if abs(t[0][0]) < .8 else [0, 1., 0])]
        for i in range(1, k):
            ref.append(ref[-1] - t[i] * (ref[-1] @ t[i]))
        ref = np.array(ref)
    u = unit(ref - t * (ref * t).sum(1, keepdims=True)); v = np.cross(t, u)
    a = (np.arange(sides) + .5) * 2 * np.pi / sides
    n = np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * v[:, None]
    r = np.broadcast_to(r, k)[:, None, None]
    q = (p[:, None] + r * (np.cos(a)[None, :, None] * u[:, None] + flat * np.sin(a)[None, :, None] * v[:, None])).reshape(-1, 3)
    n = n.reshape(-1, 3)
    return Part(q, tidy(q, faces(k, sides), n), n, tint=tint)


def curve(points, n):
    from scipy.interpolate import CubicSpline
    q = np.asarray(points, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    return CubicSpline(s, q)(np.linspace(0, s[-1], n))


def boxy(d, r):
    """rounded edge where several distances meet"""
    d = np.stack(d, -1) + r
    return np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - r


def molded(dist, lo, hi, cell, most, tint, floor=None):
    v, f, _ = flesh.skin(dist, lo, hi, cell)
    if floor is not None:
        f = f[v[f].mean(1)[:, 2] > floor]
        use, inv = np.unique(f, return_inverse=True)
        v, f = v[use], inv.reshape(-1, 3)
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), axis=1)
        e, k = np.unique(e, axis=0, return_counts=True)
        v[np.unique(e[k == 1]), 2] = floor          # a straight edge where it was cut
    v, f = flesh.fewer(v, f, min(1., most / len(f)))
    return Part(v, f, flesh.normal(dist, v, .0004), tint=tint)


# The body ------------------------------------------------------------------------

def face(y):
    """how far the front stands out: the dial below, a hollow for the receiver, a brow that falls back to the wall"""
    return FRONT - .020 * step(-.033, -.004, y) - .040 * step(.022, .150, y) + .0015 * np.exp(-((y - .040) / .012) ** 2)


def housing(p):
    x, y, z = np.moveaxis(p, -1, 0)
    out = np.clip(z / .09, 0, 1.1)
    w = .105 - .011 * out - .015 * step(-.02, .150, y)
    d = boxy([np.abs(x) - w, y - .135 + .014 * out, -.135 + .007 * out - y], .021)
    d = boxy([d, z - face(y) - .0012 * (1 - (x / .1) ** 2)], .0135)
    well = np.maximum(np.hypot(x - DIAL[0], y - DIAL[1]) - .0446, FRONT - .008 - z)
    return np.maximum(d, -well)


def sleeve(at, way, long, tint=DARK, r=.0044, tip=.0029, ribs=3):
    """what keeps a cord from breaking where it goes in"""
    h = np.linspace(.004, long - .002, ribs * 2 + 1)
    prof = [(r + .0014, 0), (r + .0008, .0028)]
    for i, a in enumerate(h[1:], 1):
        prof.append((r + (tip - r) * a / long + (.0006 if i % 2 == 0 else -.0003), a))
    return lathe(prof + [(.0008, long)], 8, tint, at, way, 60.)


def body():
    q = molded(housing, (-.112, -.142, -.012), (.112, .142, .098), .0034, 1240, BLACK, floor=.0045)
    # A dark gap between the shell and the plate on the wall
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    ray = np.stack([np.cos(a), np.sin(a), 0 * a], 1)
    r = np.linspace(.08, .18, 400)
    d = housing(ray[:, None] * r[None, :, None] + [0, 0, .005])
    o = ray[:, :2] * r[np.argmax(d > -.0022, 1)][:, None]
    n = unit(np.c_[np.roll(o, -1, 0) - np.roll(o, 1, 0), 0 * a][:, [1, 0, 2]] * [1, -1, 1])
    p = np.concatenate([np.c_[o, 0 * a], np.c_[o, 0 * a + .0075]]); n = np.concatenate([n, n])
    back = Part(p, tidy(p, faces(2, len(a)), n), n, tint=(.035, .035, .037))
    F = FRONT
    bezel = lathe([(.0488, F - .009), (.0484, F + .0012), (.0466, F + .0027), (.0450, F + .0024), (.0440, F + .0004)], 48, BLACK, (*DIAL, 0), sharp=70)
    lips = [lathe([(.0062, 0.), (.0060, .0024), (.0048, .0031), (.0032, .0020)], 10, DARK, (x, -.0186, .0775), sharp=50) for x in (-.027, .027)]
    grommet = sleeve(SOCKET + [0, .001, 0], (0, -1, 0), STUB)
    return join(q, back, bezel, grommet, *lips)


# The dial ------------------------------------------------------------------------

STROKES = {
    1: [[(.18, .80), (.38, 1), (.38, 0)]],
    2: [[(.02, .78), (.14, .96), (.34, 1), (.54, .92), (.58, .72), (.46, .50), (0, 0), (.62, 0)]],
    3: [[(.03, .88), (.26, 1), (.54, .90), (.54, .64), (.26, .54), (.56, .42), (.60, .16), (.30, 0), (0, .12)]],
    4: [[(.46, 0), (.46, 1), (0, .28), (.64, .28)]],
    5: [[(.56, 1), (.12, 1), (.07, .56), (.34, .63), (.60, .46), (.56, .12), (.28, 0), (0, .10)]],
    6: [[(.52, .94), (.24, .90), (.04, .54), (.04, .20), (.28, 0), (.56, .12), (.58, .44), (.32, .58), (.05, .40)]],
    7: [[(0, 1), (.60, 1), (.22, 0)]],
    8: [[(.30, .53), (.06, .72), (.12, .95), (.48, .95), (.54, .72), (.30, .53), (.02, .30), (.10, .04), (.50, .04), (.58, .30), (.30, .53)]],
    9: [[(.08, .06), (.36, .10), (.56, .46), (.56, .80), (.32, 1), (.04, .88), (.02, .56), (.28, .42), (.55, .60)]],
    0: [[(.30, 1), (.06, .84), (0, .50), (.06, .16), (.30, 0), (.54, .16), (.60, .50), (.54, .84), (.30, 1)]]}


def digit(k, at, z, high=.0058, thick=.00085):
    P, T = [], []
    for line in STROKES[k]:
        q = (np.array(line, float) - (.31, .5)) * high + at
        d = unit(np.gradient(q, axis=0))
        s = np.stack([-d[:, 1], d[:, 0]], 1) * thick * .5
        q[0] -= d[0] * thick * .4; q[-1] += d[-1] * thick * .4
        r = len(q)
        P.append(np.stack([q + s, q - s], 1).reshape(-1, 2)); T.append(faces(r, 2, False))
    p = np.c_[P[0], np.full(len(P[0]), z)]
    n = np.tile([0, 0, 1.], (len(p), 1))
    return Part(p, tidy(p, T[0], n), n, tint=CREAM)


def dial():
    F, at = FRONT, (*DIAL, 0)
    way = np.radians(35 + 30 * np.arange(10))           # 1 at the upper right, 0 below the stop
    spot = lambda r, a: np.array([r * np.cos(a), r * np.sin(a)])
    dark = [lathe([(.0441, F + .0006), (.0354, F - .0008), (.0350, F - .0055), (.0010, F - .0055)], 40, DARK, at)]
    pale = [digit((i + 1) % 10, spot(.0397, a) + DIAL, F + .00045) for i, a in enumerate(way)]
    for a in way:                                       # a white dot under every hole
        c = spot(.0251, a) + DIAL
        pale.append(plate((.0011, 6), [], F - .0053, CREAM, (*c, 0)))
    top, r = F + .0022, .0056
    black = [plate((.0336, 48), [(spot(.0251, a), r + .0008, 14) for a in way], top, BLACK, at, inner=(.0160, 28)),
             lathe([(.0345, top - .0030), (.0345, top - .0006), (.0336, top)], 48, BLACK, at)]
    for a in way:
        c = spot(.0251, a) + DIAL
        black.append(lathe([(r + .0008, top), (r, top - .0008), (r, top - .0030)], 14, BLACK, (*c, 0), sharp=60))
    ring = lathe([(.0168, top - .0004), (.0166, top + .0010), (.0156, top + .0018), (.0145, top + .0004)], 28, CHROME, at, sharp=60)
    card = lathe([(.0146, top + .0004), (.0080, top + .0007), (.0006, top + .0008)], 28, (.69, .66, .56), at)
    band = lathe([(.0121, top + .00075), (.0114, top + .00080)], 28, (.20, .20, .21), at)
    a = np.radians(-26)
    o, s = np.array([np.cos(a), np.sin(a), 0]), np.array([-np.sin(a), np.cos(a), 0])
    line = [o * .0462 + [0, 0, F + .0012], o * .0446 + [0, 0, F + .0046], o * .0400 + [0, 0, F + .0056], o * .0310 + [0, 0, F + .0056], o * .0245 + s * .0010 + [0, 0, F + .0053], o * .0212 + s * .0034 + [0, 0, F + .0044]]
    stop = swept(curve(np.array(line) + at, 13), np.r_[np.full(11, .0019), .0015, .0006], 6, CHROME, np.tile(s, (13, 1)), .42)
    return join(*dark, *pale, *black, card, band), join(ring, stop)


# The hook -------------------------------------------------------------------------

def hook():
    out = []
    for x in (-.027, .027):
        s = np.sign(x)
        line = [(x, -.0186, .070), (x, -.0189, .090), (x, -.0192, .118), (x + s * .0004, -.0186, .136), (x + s * .0010, -.0135, .1465), (x + s * .0014, -.0050, .1500), (x + s * .0015, .0025, .1495)]
        c = curve(line, 14)
        end = unit(c[-1] - c[-2])
        c = np.r_[c, [c[-1] + end * .0015, c[-1] + end * .0024]]
        out.append(swept(c, np.r_[np.full(13, .0027), .0030, .0028, .0004], 6, CHROME))
    return join(*out)


# The receiver ---------------------------------------------------------------------

ENDS = {'ear': (np.array([0., .098, 0.]), unit(np.array([0., -.13, -1.]))), 'mouth': (np.array([0., -.098, 0.]), unit(np.array([0., .20, -1.])))}


def handle(p):
    x, y, z = np.moveaxis(p, -1, 0)
    t = np.clip(y / .098, -1.2, 1.2)
    c, w, h = .0215 - .0150 * t * t, .0150 + .0040 * t ** 4, .0112 + .0015 * t * t
    d = boxy([np.abs(x) - w - .0012 * np.clip((z - c) / h, -1, 1), np.abs(z - c) - h, np.abs(y) - .100], .0085)
    for at, way in ENDS.values():
        q = p - at
        s = q @ way
        r = np.linalg.norm(q - s[..., None] * way, axis=-1)
        cup = boxy([r - .0246 - .05 * s, np.abs(s) - .0118], .0075)
        # Its rim is hidden by the cap
        d = flesh.blend(d, cup, .024)
    return d


def receiver():
    parts = [molded(handle, (-.034, -.132, -.022), (.034, .132, .042), .0026, 720, BLACK)]
    for (at, way), holes in zip(ENDS.values(), ([(0, 1), (.0068, 6)], [(0, 1), (.0056, 6), (.0112, 12)])):
        parts.append(lathe([(.0240, .0040), (.0258, .0052), (.0262, .0150), (.0250, .0186), (.0222, .0203), (.0196, .0202), (.0172, .0186)], 26, BLACK, at, way, 60.))
        rows = [((r * np.cos(a), r * np.sin(a)), 0.00135, 6) for r, k in holes for a in np.arange(k) * 2 * np.pi / k + (np.pi / k if k > 1 else 0)]
        parts.append(plate((.0172, 26), rows, .0186, BLACK, at, way))
        x = unit(np.cross([0, 1., 0], way)); y = np.cross(way, x)
        for c, r, k in rows:            # each goes in and ends in the dark
            parts.append(lathe([(r, .0186), (r * .96, .0160)], k, (.012, .012, .013), at + c[0] * x + c[1] * y, way))
        parts.append(plate((.0140, 12), [], .0161, (.012, .012, .013), at, way))
    parts.append(sleeve(TAIL + [0, .0265, 0], (0, -1, 0), .0265))
    return join(*parts)


# The cord -------------------------------------------------------------------------

def rope(a, da, b, db, long, n=72, stiff=.6):
    """how a heavy, somewhat stiff rope hangs between two ends that hold its direction"""
    s = np.linspace(0, 1, n)[:, None]
    x = a + (b - a) * s + np.array([0, -1., 0]) * long * .35 * 4 * s * (1 - s)
    seg = long / (n - 1)
    x0 = x.copy()
    hold = lambda: np.concatenate([[a, a + da * seg, a + da * seg * 2]]), lambda: np.array([b + db * seg * 2, b + db * seg, b])
    for it in range(9000):
        v = (x - x0) * .985; x0 = x.copy()
        x = x + v + np.array([0, -1.6e-6, 0])
        m = (x[2:] + x[:-2]) * .5 - x[1:-1]
        x[1:-1] += m * stiff * .5; x[:-2] -= m * stiff * .25; x[2:] -= m * stiff * .25
        for _ in range(4):
            for k in (0, 1):
                d = x[k + 1::2] - x[k:-1:2]
                l = np.linalg.norm(d, axis=1, keepdims=True)
                e = d * (1 - seg / l) * .5
                x[k:-1:2] += e; x[k + 1::2] -= e
        x[:3], x[-3:] = hold[0](), hold[1]()
    return x


def coiled(path, seed, slim=0., tight=.0041, segs=7, tint=(.075, .075, .079)):
    """the wire round a path. Turns lie close at both ends and are pulled apart between them, no two alike"""
    rng = np.random.default_rng(seed)
    way = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    L = way[-1]
    u = (np.arange(TURNS) + .5) / TURNS
    rise = step(.0, .30, u) * step(.0, .26, 1 - u)
    odd = np.exp(.20 * rng.normal(size=TURNS) + .22 * np.sin(u * 17 + seed) * np.sin(u * 7.3))
    extra = rise * odd
    pitch = tight * (1 + .05 * rng.normal(size=TURNS)) + extra * (L - tight * TURNS) / extra.sum()
    pitch *= L / pitch.sum()
    full = np.hypot(2 * np.pi * COIL, tight)
    wide = np.sqrt(np.maximum(full ** 2 - pitch ** 2, (2 * np.pi * .0022) ** 2)) / 2 / np.pi     # the wire does not get longer
    wide = np.maximum(wide, slim)
    wide *= 1 + .035 * rng.normal(size=TURNS)
    s = np.r_[0, np.cumsum(pitch)]
    t = np.linspace(0, TURNS, TURNS * segs + 1)
    at = np.interp(t, np.arange(TURNS + 1), s)
    r = np.interp(t, np.arange(TURNS) + .5, wide)
    r = r * np.minimum(1, .06 + .94 * step(0, .9, t)) * np.minimum(1, .06 + .94 * step(0, .9, TURNS - t))
    from scipy.interpolate import CubicSpline
    c = CubicSpline(way, path)
    m, d = c(at), unit(c(at, 1))
    # a frame that does not turn about the path
    x = np.zeros_like(m); x[0] = unit(np.cross(d[0], [.3, .1, 1.]))
    for i in range(1, len(m)):
        x[i] = unit(x[i - 1] - d[i] * (x[i - 1] @ d[i]))
    y = np.cross(d, x)
    a = t * 2 * np.pi
    out = np.cos(a)[:, None] * x + np.sin(a)[:, None] * y
    # The turns do not lie quite square to the path
    lean = np.interp(t, np.arange(TURNS + 1), .0007 * rng.normal(size=TURNS + 1))
    return swept(m + out * r[:, None] + d * (lean * np.cos(a))[:, None], WIRE, 4, tint, out)


def cord_short():
    a, b = HOOK + [TAIL[1], -TAIL[0], TAIL[2]], SOCKET - [0, STUB - .001, 0]
    p = rope(a, np.array([-1., 0, 0]), b, np.array([0, -1., 0]), .355)
    print('cord sags to y %.3f, z %.3f..%.3f' % (p[:, 1].min(), p[:, 2].min(), p[:, 2].max()))
    return coiled(p, 3)


def cord_long():
    """round SOCKET. Its lower end is where the sleeve of the receiver is when that hangs still, see wall_phone.gd"""
    a, b = np.array([0, -STUB + .001, 0]), np.array([0, -DROP, .03]) + TAIL * [1, -1, -1]
    s = np.linspace(0, 1, 60)
    e = np.sin(np.pi * s) ** 2
    p = a + (b - a) * s[:, None] + np.stack([.0050 * np.sin(s * 11 + .6) * e, 0 * s, .0040 * np.sin(s * 8.3 + 2) * e], 1)
    return coiled(p, 8, slim=.0042)


# All of it ------------------------------------------------------------------------

def aged(q, seed, much=.10):
    """hands and a kitchen: a little paler where dust lies, not the same everywhere"""
    k = 1 + much * .5 * flesh.noise(q.p, .035, seed)
    k = k * (1 + much * 2.2 * np.clip(q.n[:, 1], 0, 1) ** 3)
    q.tint = q.tint * k[:, None]
    return q


def main():
    lay = np.array([[0, 1., 0], [-1., 0, 0], [0, 0, 1.]])       # the receiver across its hook
    b, (d, chrome), h, r, short, long = body(), dial(), hook(), receiver(), cord_short(), cord_long()
    for i, q in enumerate((b, d, r)):
        aged(q, i + 2)
    wall = slab((0, 0, -.05), (.8, 1.4, .05))
    on = r.turned(lay, HOOK)
    with_, bare = visible([b, d, chrome, h, on, short], wall), visible([b, d, chrome, h], wall)
    mean = [tuple((u + v) * .5 for u, v in zip(p, q)) for p, q in zip(with_, bare)]
    alone = visible([r])[0]
    far = visible([long.turned(np.eye(3), SOCKET), b], wall)[0]
    m = Model()
    for node, stuff, q, (open_, see), at in (('Body', 'plastic', b, mean[0], 0), ('Dial', 'plastic', d, mean[1], 0), ('Dial', 'steel', chrome, mean[2], 0), ('Hook', 'steel', h, mean[3], 0),
                                             ('Receiver', 'plastic', r, alone, 0), ('Cord', 'plastic', short, with_[5], 0), ('CordLong', 'plastic', long, far, 1)):
        p = q.p + SOCKET if at else q.p
        m.add(node, stuff, p, q.n, q.f, t=q.t, uv=q.uv, tint=q.tint, open_=open_, see=see, at=tuple(SOCKET) if at else (0, 0, 0))
        print('%-9s %-8s %5d' % (node, stuff, len(q.f)))
    m.write(OUT / 'wall_phone.glb')
    print('drawn at once', m.count() - len(long.f))
    return b, d, chrome, h, on, short, long, r


if __name__ == '__main__':
    main()
