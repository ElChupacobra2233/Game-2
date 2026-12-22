"""Cast double coat hooks of dark bronze: x stands out from the wall, y is up, the trough of the lower prong carries the
coat. Five of them stand on the rail and one above it. No two were screwed on quite the same way, and the ones by the door
have been used most. UV2 says how bare the metal is, rubbed by loops, straps and hands since 1961, and how much of the light
of the hall reaches into its corners by the plate."""
import numpy as np
import glb
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
FACE = .038		# the front of the rail
# middle line of either prong and its half height; the lower one is lowest where the loops hang
UPPER = [(.002, .0120, .0116), (.020, .0045, .0102), (.041, .0045, .0091), (.061, .0170, .0081), (.0745, .0390, .0071),
         (.0800, .0620, .0063)]
LOWER = [(.002, -.0080, .0100), (.019, -.0165, .0085), (.040, -.0195, .0072), (.058, -.0150, .0066),
         (.0705, -.0030, .0060)]
TROUGH = (FACE + .040, -.0195 + .0072)
KNOBS = (.0089, .0078)
# Height and place along the rail, seen from its middle, and how much each one has been used.
PLACES = [(0, -.655), (0, -.265), (0, .045), (0, .335), (0, .615), (.3, .017)]
USED = [.75, 1.15, .95, 1.1, 1.2, .55]


class Part:
    def __init__(s):
        s.p, s.n, s.f, s.w, s.k = [], [], [], [], 0

    def add(s, p, n, f, worn=0.):
        s.p.append(p)
        s.n.append(unit(n))
        s.w.append(np.broadcast_to(worn, len(p)).astype(float))
        s.f.append(np.asarray(f).reshape(-1, 3) + s.k)
        s.k += len(p)


def bands(rings, sides, closed=True):
    """faces between neighbouring rings of points"""
    i = np.arange(sides if closed else sides - 1)
    j = (i + 1) % sides
    f = []
    for k in range(rings - 1):
        a, b = k * sides, (k + 1) * sides
        f += [np.stack([i + a, i + b, j + a], 1), np.stack([j + a, i + b, j + b], 1)]
    return np.concatenate(f)


def curve(pts, n):
    """through all points, evenly spaced"""
    from scipy.interpolate import CubicSpline
    p = np.asarray(pts, float)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[:,:2], axis=0), axis=1) ** .5)]
    q = CubicSpline(t, p)(np.linspace(0, t[-1], 400))
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q[:,:2], axis=0), axis=1))]
    u = np.linspace(0, 1, n) ** 1.15 * s[-1]
    return np.stack([np.interp(u, s, q[:, i]) for i in range(q.shape[1])], 1), u


def prong(B, pts, knob, rub, n=20, sides=12):
    """a cast arm: tall where it leaves the plate, with a fillet round its root, and a round knob on its end"""
    q, s = curve(pts, n)
    c = np.c_[q[:, 0] + FACE, q[:, 1], np.zeros(n)]
    d = unit(np.gradient(c, axis=0))
    z = np.array([0, 0, 1.])
    a = np.arange(sides) * 2 * np.pi / sides
    root = np.exp(-s / .0052)
    tall = q[:, 2] + .0065 * root
    wide = q[:, 2] * np.interp(s, [0, .05], [.80, 1.]) + .0045 * root
    # it swells a little before the knob
    neck = np.exp(-(s[-1] - s) / .0035)
    tall, wide = tall + .0014 * neck, wide + .0014 * neck
    slope = np.gradient(tall, s)
    P, N, W = [], [], []
    for i in range(n):
        b = np.cross(z, d[i])
        o = np.cos(a)[:, None] * b * tall[i] + np.sin(a)[:, None] * z * wide[i]
        m = unit(np.cos(a)[:, None] * b / tall[i] + np.sin(a)[:, None] * z / wide[i])
        P.append(c[i] + o)
        N.append(m - d[i] * slope[i])
        W.append(rub(s[i] / s[-1], m, c[i] + o))
    B.add(np.concatenate(P), np.concatenate(N), bands(n, sides), np.concatenate(W))
    ball(B, c[-1] + d[-1] * knob * .80, knob, d[-1])


def ball(B, c, r, axis, sides=14, rings=9):
    axis = unit(axis)
    u = unit(np.cross(axis, [0, 0, 1.]))
    w = np.cross(axis, u)
    a = np.arange(sides) * 2 * np.pi / sides
    turn = np.cos(a)[:, None] * u + np.sin(a)[:, None] * w
    q = np.concatenate([np.cos(t) * axis + np.sin(t) * turn for t in np.linspace(1e-3, np.pi - 1e-3, rings)])
    # palms and caps polish the top of a knob and the side that looks into the hall
    worn = np.clip(.22 + .70 * q[:, 1] + .35 * q[:, 0], 0, 1)
    B.add(c + q * r, q, bands(rings, sides), worn)


def plate(B, sides=40):
    """a waisted back plate, held by a screw at either end, with the boss that both prongs grow from"""
    a = np.arange(sides) * 2 * np.pi / sides
    y = .047 * np.sin(a)
    half = np.interp(np.abs(y), [0, .012, .024, .034, .042, .047], [.0165, .0158, .0112, .0126, .0095, 0])
    ring = np.stack([y, np.where(np.cos(a) < 0, -half, half)], 1)
    ring[np.abs(np.cos(a)) < 1e-6, 1] = 0
    t = np.roll(ring, -1, 0) - np.roll(ring, 1, 0)
    out = unit(np.stack([-t[:, 1], t[:, 0]], 1))
    out *= np.sign((out * ring).sum(1))[:, None]
    P, N = [], []
    for x, inset, nx, no in ((0, 0, 0, 1), (.0028, 0, .25, 1), (.0042, .0014, 1, .45), (.0042, .0032, 1, 0)):
        q = ring - out * inset
        P.append(np.c_[np.full(sides, FACE + x), q])
        N.append(np.c_[np.full(sides, nx), out * no])
    P.append(np.array([[FACE + .0042, 0, 0]]))
    N.append(np.array([[1., 0, 0]]))
    i = np.arange(sides)
    f = np.concatenate([bands(4, sides), np.stack([i + 3 * sides, np.full(sides, 4 * sides), (i + 1) % sides + 3 * sides], 1)])
    B.add(np.concatenate(P), np.concatenate(N), f, np.repeat([.10, .22, .30, .02, 0.], [sides] * 4 + [1]))
    b = np.arange(18) * 2 * np.pi / 18
    P, N = [], []
    for x, k, nx in ((.0036, 1., .4), (.0074, .90, .55), (.0094, .70, 1.6)):
        P.append(np.stack([np.full(18, FACE + x), .0025 + .0245 * k * np.sin(b), .0118 * k * np.cos(b)], 1))
        N.append(np.stack([np.full(18, nx), np.sin(b) * .6, np.cos(b)], 1))
    P.append(np.array([[FACE + .0096, .0025, 0]]))
    N.append(np.array([[1., 0, 0]]))
    i = np.arange(18)
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate([bands(3, 18), np.stack([i + 36, np.full(18, 54), (i + 1) % 18 + 36], 1)]), .05)


def screw(B, y, turn, r=.0054, sides=12):
    """a slotted head, sunk into the plate"""
    x = FACE + .0040
    a = np.arange(sides) * 2 * np.pi / sides
    d = np.stack([np.zeros(sides), np.sin(a), np.cos(a)], 1)
    c = np.array([x, y, 0])
    P = np.concatenate([c + d * r, c + d * r * .62 + [.0016, 0, 0], (c + [.0020, 0, 0])[None]])
    N = np.concatenate([unit(d + [1., 0, 0]), unit(d * .35 + [1, 0, 0]), np.array([[1., 0, 0]])])
    i = np.arange(sides)
    B.add(P, N, np.concatenate([bands(2, sides), np.stack([i + sides, np.full(sides, 2 * sides), (i + 1) % sides + sides], 1)]), .12)
    s, w = np.array([0, np.sin(turn), np.cos(turn)]), np.array([0, np.cos(turn), -np.sin(turn)])
    q = np.array([s * r * .86 * i + w * .0006 * j + [.00215, 0, 0] for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) + c
    B.add(q, np.repeat([[1., 0, 0]], 4, 0), [[0, 1, 2], [0, 2, 3]], -1.)


def hook(r):
    B = Part()
    plate(B)
    screw(B, .0385, r.uniform(0, np.pi))
    screw(B, -.0385, r.uniform(0, np.pi))
    # coats lifted over the end have polished the top of the upper prong, loops the trough of the lower one
    prong(B, UPPER, KNOBS[0], lambda t, n, p: np.clip(.9 * (n[:, 1] - n[:, 0] * .25) * np.clip((t - .45) / .5, 0, 1), 0, .6))
    prong(B, LOWER, KNOBS[1], lambda t, n, p: np.clip(1.5 * n[:, 1] - .15, 0, 1) * np.exp(-((p[:, 0] - TROUGH[0]) / .017) ** 2),
          n=17)
    p, n, w, F = (np.concatenate(a) for a in (B.p, B.n, B.w, B.f))
    fn = np.cross(p[F[:, 1]] - p[F[:, 0]], p[F[:, 2]] - p[F[:, 0]])
    bad = (fn * n[F].sum(1)).sum(1) < 0
    F[bad] = F[bad][:, ::-1]
    return p, n, w, F[np.linalg.norm(fn, axis=1) > 1e-12]


def write(path, see):
    """all six as one mesh around the middle of the rail; see(p, n, faces) says what every point can see of the hall"""
    r = np.random.default_rng(1961)
    P, N, W, F = [], [], [], []
    k = 0
    for (y, z), used in zip(PLACES, USED):
        p, n, w, f = hook(r)
        # a little out of the plumb line, about the screws
        a = np.radians(r.uniform(-1.5, 1.5))
        turn = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
        P.append(p @ turn.T + [0, y, z])
        N.append(n @ turn.T)
        # tarnish comes back in blots
        blot = np.sin(p @ r.normal(0, 210, (3, 3)) + r.uniform(0, 6.3, 3)).sum(1) / 3
        W.append(np.where(w < 0, w, np.clip(w * used + .24 * blot * np.clip(w * 3 + .3, 0, 1), 0, 1)))
        F.append(f + k)
        k += len(p)
    p, n, w, F = (np.concatenate(a) for a in (P, N, W, F))
    t = np.cross(n, [0, 0, 1.])
    t = np.where(np.linalg.norm(t, axis=1)[:, None] < 1e-3, [1., 0, 0], t)
    bare = np.where(w < 0, 0, np.clip(w, 0, 1) ** 1.2)
    # dust and old polish sit where the casting meets the plate and in the slots
    deep = np.where(w < 0, .1, np.clip((p[:, 0] - FACE - .0035) / .013, .35, 1))
    size = glb.write(path, 'Hooks', p, n, np.c_[unit(t), np.ones(len(t))], np.c_[p[:, 2], p[:, 1]], see(p, n, F), F,
                     np.c_[bare, deep])
    print(path, size, 'bytes', len(F), 'triangles')
