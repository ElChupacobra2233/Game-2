"""Cast double coat hook: x stands out from the wall, y is up, the trough of the lower prong carries the coat."""
import numpy as np
import glb
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


class Part:
    def __init__(s):
        s.p = []
        s.n = []
        s.f = []
        s.k = 0

    def add(s, p, n, f):
        s.p.append(p)
        s.n.append(unit(n))
        s.f.append(np.asarray(f).reshape(-1, 3) + s.k)
        s.k += len(p)


def curve(pts, n):
    """through all points, evenly spaced"""
    from scipy.interpolate import CubicSpline
    p = np.asarray(pts, float)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1) ** .5)]
    q = CubicSpline(t, p)(np.linspace(0, t[-1], 400))
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, q[:, i]) for i in range(q.shape[1])], 1), u / s[-1]


def rod(B, pts, r0, r1, n=22, sides=12, tip=.0085, wide=1.):
    c, t = curve(pts, n)
    c = np.c_[c, np.zeros(n)]
    d = unit(np.gradient(c, axis=0))
    z = np.array([0, 0, 1.])
    a = np.arange(sides) * 2 * np.pi / sides
    P = []
    N = []
    # the prong swells into its ball
    L = np.linalg.norm(np.diff(c, axis=0), axis=1).sum()
    s = t * L
    r = r0 + (r1 - r0) * t
    for i in range(n):
        b = np.cross(d[i], z)
        q = np.cos(a)[:, None] * b + np.sin(a)[:, None] * z * wide
        P.append(c[i] + q * r[i])
        N.append(np.cos(a)[:, None] * b + np.sin(a)[:, None] * z / wide)
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for k in range(n - 1):
        m, o = k * sides, (k + 1) * sides
        f += [np.stack([i + m, i + o, j + m], 1), np.stack([j + m, i + o, j + o], 1)]
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate(f))
    e = c[-1] + d[-1] * tip * .72
    ball(B, e, tip, d[-1])


def ball(B, c, r, axis, sides=14, rings=8, flat=1.):
    axis = unit(axis)
    u = unit(np.cross(axis, [0, 0, 1.]))
    w = np.cross(axis, u)
    P = []
    N = []
    for i in range(rings + 1):
        th = np.pi * i / rings
        a = np.arange(sides) * 2 * np.pi / sides
        q = np.cos(th) * axis * flat + np.sin(th) * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w)
        P.append(c + q * r)
        N.append(np.cos(th) * axis / flat + np.sin(th) * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w))
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for k in range(rings):
        m, o = k * sides, (k + 1) * sides
        f += [np.stack([i + m, i + o, j + m], 1), np.stack([j + m, i + o, j + o], 1)]
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate(f))


def plate(B, x, y, h, w, t, sides=36):
    a = np.arange(sides) * 2 * np.pi / sides
    k = .72
    oz = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** k
    oy = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** k
    out = unit(np.stack([np.zeros(sides), oy / h, oz / w], 1))
    ring = lambda s, xx: np.stack([np.full(sides, xx), y + oy * h / 2 * s, oz * w / 2 * s], 1)
    P = [ring(1., x), ring(1., x + t * .6), ring(.93, x + t), np.array([[x + t * 1.15, y, 0]])]
    N = [out, unit(out + np.array([.35, 0, 0])), unit(out * .35 + np.array([1, 0, 0])), np.array([[1., 0, 0]])]
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for m in range(2):
        f += [np.stack([i + m * sides, j + m * sides, i + (m + 1) * sides], 1),
                np.stack([j + m * sides, j + (m + 1) * sides, i + (m + 1) * sides], 1)]
    f.append(np.stack([i + 2 * sides, j + 2 * sides, np.full(sides, 3 * sides)], 1))
    f = np.concatenate(f)
    P = np.concatenate(P)
    N = np.concatenate(N)
    B.add(P, N, f)


def screw(B, x, y, r, turn, sides=14):
    a = np.arange(sides) * 2 * np.pi / sides
    c = np.array([x, y, 0])
    d = np.stack([np.zeros(sides), np.sin(a), np.cos(a)], 1)
    P = np.concatenate([c + d * r, c + d * r * .7 + [r * .42, 0, 0], (c + [r * .55, 0, 0])[None]])
    N = np.concatenate([unit(d + [.5, 0, 0]), unit(d * .6 + [1, 0, 0]), np.array([[1., 0, 0]])])
    i = np.arange(sides)
    j = (i + 1) % sides
    B.add(P, N, np.concatenate([np.stack([i, j, i + sides], 1), np.stack([j, j + sides, i + sides], 1),
            np.stack([i + sides, j + sides, np.full(sides, 2 * sides)], 1)]))


def hook(face=.038):
    B = Part()
    f = face
    plate(B, f, .002, .074, .026, .0045)
    screw(B, f + .005, .030, .0046, .3)
    screw(B, f + .005, -.027, .0046, 1.1)
    rod(B, [(f + .002, .016), (f + .020, .011), (f + .046, .0125), (f + .071, .026), (f + .087, .052),
            (f + .092, .078)], .0060, .0042, 26, 12, .0088)
    rod(B, [(f + .002, -.001), (f + .018, -.0070), (.075, -.0088), (.092, -.0082), (.111, -.0032), (.123, .0110)],
            .0052, .0040, 22, 12, .0068)
    p = np.concatenate(B.p)
    n = np.concatenate(B.n)
    F = np.concatenate(B.f)
    fn = np.cross(p[F[:, 1]] - p[F[:, 0]], p[F[:, 2]] - p[F[:, 0]])
    bad = (fn * n[F].sum(1)).sum(1) < 0
    F[bad] = F[bad][:,::-1]
    F = F[np.linalg.norm(fn, axis=1) > 1e-12]
    return p, n, F


def write(path):
    p, n, F = hook()
    t = np.cross(n, [0, 0, 1.])
    t = np.where(np.linalg.norm(t, axis=1)[:, None] < 1e-3, [1., 0, 0], t)
    t = t / np.linalg.norm(t, axis=1)[:, None]
    print(path, glb.write(path, 'Hook', p, n, np.c_[t, np.ones(len(t))], np.c_[p[:, 2], p[:, 1]] * 6,
            np.ones((len(p), 4)), F), 'bytes', len(F), 'triangles')
