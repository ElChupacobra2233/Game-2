"""A coat lets go: laid out as worn, held at the loop in its neck, and left to fall under its own weight."""
import ctypes
import time
import numpy as np
import cut, lay, wear
from hang import Coat, body_frame, halved, d_, i_, pd, pi
from solver import load
lib = load('fall')
lib.fall.restype = ctypes.c_int
# the middle of the loop's wire where it rests in the hook
HOOK = np.array((-.806, 1.6436, 5.78))
INTS = 'substeps frames every led'.split()
REALS = ('gravity drag damp visc vmax thick friction push stretch press shear yield_ creep wall wall_friction cap_x cap_y0 '
         'cap_y1 board_x rail_x rail_y limit reach margin').split()


class Params(ctypes.Structure):
    _fields_ = [('dt', ctypes.c_double)] + [(k, ctypes.c_int32) for k in INTS] + [(k, ctypes.c_double) for k in REALS]
BASE = dict(dt=1 / 60, substeps=17, frames=60, every=2, led=0, gravity=9.81, drag=1.2, damp=1., visc=.01, vmax=.9,
        thick=.0034, friction=.35, push=.0006, stretch=3000., press=160., shear=70., yield_=9., creep=0., wall=-.876,
        wall_friction=.35, cap_x=-.849, cap_y0=.939, cap_y1=1.0, board_x=-.872, rail_x=-.848, rail_y=1.598, limit=-.605,
        reach=.0002, margin=.007)


class Cloth:
    """the coat as woven triangles, hinges and tethers"""
    def __init__(s, h, B=4e-5, density=.5, seed=7, loop=.058, half=.012, crumple=1., wseed=5, fold=2.6, collar=2.2,
            cling=0., hug=0., tape=.24, M=None):
        s.made = dict(B=B, density=density, seed=seed, loop=loop, half=half, crumple=crumple, wseed=wseed, fold=fold, collar=collar, cling=cling, hug=hug,
                tape=tape)
        c = s.c = Coat(h, seed, density, M)
        c.crease = 10.
        s.h = h
        uv, T = c.uv, c.tri
        e1, e2 = uv[T[:, 1]] - uv[T[:, 0]], uv[T[:, 2]] - uv[T[:, 0]]
        D = np.stack([e1, e2], 2)
        s.weave = np.linalg.inv(D).reshape(-1, 4)
        name = np.array(c.names)[c.panel[T[:, 0]]]
        # tape runs in the hem above each cuff and draws it together
        v = uv[T].mean(1)[:, 1] - (cut.SLEEVE - .062)
        draw = 1 - tape * np.char.startswith(name.astype(str), 'sleeve') * np.exp(-(v / max(.008, .5 * h)) ** 2) * min(1., .012 / h)
        s.weave[:, [0, 2]] /= draw[:, None]
        s.firm = np.where(np.isin(name, ['collar', 'leaf']), 1.8, 1.)
        s.pad = np.ones(c.n)
        # the two sides of a wet sleeve cling together
        s.draw = np.where(np.char.startswith(name.astype(str), 'sleeve'), cling, np.where(np.isin(name, ['collar', 'leaf']), 0., hug))
        H, k = c.hinges(B)
        lay_ = np.isin(c.pn, ['collar', 'leaf'])
        m = np.zeros(c.n, bool)
        m[c.part[lay_]] = True
        k = k * np.where(m[H].all(1), collar, 1.)
        s.H, s.k, s.k0 = H, k, k
        s.rest = wear.rest(c, H, crumple, wseed, fold=fold) if crumple else np.zeros(len(H))
        s.w = 1 / c.mass
        s.half, s.loop = half, loop
        e, er = c.edges[('back', 'neck_l')], c.edges[('back', 'neck_r')]
        s.a = c.part[e[np.argmin(np.abs(c.uv[e][:, 0] - half))]]
        s.b = c.part[er[np.argmin(np.abs(c.uv[er][:, 0] + half))]]
        s.geo = c.geodesic([s.a, s.b]) + loop
        s.near = (np.zeros((0, 3)), np.zeros((0, 3), int), np.zeros((0, 2), int))
        s.tacks = (np.zeros((0, 2), int), np.zeros(0), np.zeros(0))

    def points(s, name, at):
        """particles nearest to points of the pattern"""
        g = np.flatnonzero(s.c.pn == name)
        at = np.atleast_2d(at)
        return s.c.part[g[np.array([np.argmin(((s.c.uv[g] - q) ** 2).sum(1)) for q in at])]]

    def stick(s, runs, comply=2e-6):
        """wet rubber that has caught on itself: [(panel, one line, the other, how far apart)]"""
        P, L = [], []
        for name, a, b, gap in runs:
            t = np.linspace(0, 1, len(a))
            n = max(2, int(np.linalg.norm(np.diff(a, axis=0), axis=1).sum() / s.h * 1.5))
            k = np.linspace(0, 1, n)
            line = lambda q: np.stack([np.interp(k, t, q[:, 0]), np.interp(k, t, q[:, 1])], 1)
            q = np.stack([s.points(name, line(a)), s.points(name, line(b))], 1)
            q, i = np.unique(q, axis=0, return_index=True)
            g = np.interp(k, t, gap)[i]
            m = q[:, 0] != q[:, 1]
            P.append(q[m])
            L.append(g[m])
        s.tacks = (np.concatenate(P), np.concatenate(L), np.full(sum(map(len, P)), comply))

    def tuck(s, side, deep, at=.335, mid=.11, half=.105, gap=.003):
        """an elbow that was dried bent keeps a fold across its inside, deepest in the middle and never straight"""
        r = np.random.default_rng(s.made['wseed'] * 10 + ord(side))
        p = r.uniform(0, 2 * np.pi, 4)
        t = np.linspace(-1, 1, 25)
        d = deep * (1 - np.abs(t) ** 1.6) * (1 + .18 * np.sin(4.3 * t + p[0]))
        v = at + .012 * t + .009 * np.sin(2.4 * t + p[1]) + .004 * np.sin(6.1 * t + p[2])
        u = mid + half * t
        return [('sleeve_' + side, np.stack([u, v - .45 * d], 1), np.stack([u, v + .55 * d], 1),
                gap + .008 * np.abs(t) * (.6 + .4 * np.sin(5.2 * t + p[3])))]

    def finer(s, x, **new):
        """half the grain, in the same place"""
        M, p = halved(s.c.M)
        return Cloth(s.h / 2, M=M, **{**s.made, **new}), np.concatenate([x, .5 * (x[p[:, 0]] + x[p[:, 1]])])

    def neighbours(s, parts):
        """[(points, faces)] of what hangs beside it"""
        P, F, E, k = [], [], [], 0
        for p, f in parts:
            e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
            e = np.unique(e[:, 0].astype(np.int64) * len(p) + e[:, 1])
            P.append(p)
            F.append(f + k)
            E.append(np.stack([e // len(p), e % len(p)], 1) + k)
            k += len(p)
        s.near = (np.concatenate(P), np.concatenate(F), np.concatenate(E))

    def fall(s, x, v=None, ang=None, hook=HOOK, quiet=False, slack=1.004, led=(), **kw):
        c = s.c
        q = dict(BASE, **kw)
        q['led'] = sum(len(p) for p, _, _ in led)
        P = Params(**q)
        n = int(c.n)
        X = np.concatenate([x, s.near[0]]).astype(float).copy()
        V = d_(np.zeros((n, 3)) if v is None else v).copy()
        N = len(X)
        w = d_(np.r_[s.w, np.zeros(N - n)])
        F = i_(np.concatenate([c.face, s.near[1] + n]))
        E = i_(np.concatenate([c.edge, s.near[2] + n]))
        ang = d_(s.rest if ang is None else ang).copy()
        o = i_(np.argsort(s.geo, kind='stable'))
        an = d_(np.repeat(np.asarray(hook, float)[None], n, 0))
        tl = d_(s.geo[o] * slack)
        # a hand that leads a few points: [(particles, where to, how far off they may stay)]
        for p, to, r in led:
            o = i_(np.r_[o, p])
            an = d_(np.concatenate([an, np.repeat(np.asarray(to, float)[None], len(p), 0)]))
            tl = d_(np.r_[tl, np.full(len(p), r)])
        pad = d_(np.r_[s.pad, np.ones(N - n)])
        X = d_(X)
        # threads are worked through from the hook down, so that weight is carried in one pass
        fo = np.argsort(s.geo[c.face].min(1), kind='stable')
        F[:len(c.face)] = c.face[fo]
        weave, area, firm, draw = d_(s.weave[fo]), d_(c.area[fo]), d_(s.firm[fo]), d_(s.draw[fo])
        H, k = i_(s.H), d_(s.k)
        tk, tl2, tc = i_(s.tacks[0]), d_(s.tacks[1]), d_(s.tacks[2])
        t = time.time()
        m = lib.fall(N, n, pd(X), pd(V), pd(w), len(F), len(c.face), pi(F), pd(weave), pd(area), pd(firm), pd(draw), len(H), pi(H),
                pd(k), pd(ang), len(o), pi(o), pd(an), pd(tl), len(tk), pi(tk), pd(tl2), pd(tc), len(E), len(c.edge), pi(E),
                pd(pad), ctypes.byref(P))
        X = X[:n]
        if not quiet:
            e = c.edge
            d = np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1) / c.flat
            print(f'  {n} points {q["frames"]} frames {time.time()-t:.0f} s, {m} pairs, moving '
                    f'{np.linalg.norm(V,axis=1).mean():.4f} m/s, threads', np.quantile(d, [.01, .5, .99]).round(3),
                    X.min(0).round(3), X.max(0).round(3), flush=True)
        return X, V, ang


def opened(c, X, angle, hinge=.215, bow=.10):
    """the fronts swing out like doors, the ends of the collar with them"""
    pn, uv = c.pn, c.uv
    sg = np.where(pn == 'front_l', 1., np.where(pn == 'front_r', -1., 0.))
    m = np.isin(pn, ['collar', 'leaf'])
    sg[m] = np.sign(uv[m, 0])
    out = X.copy()
    for side, a in ((1., angle[0]), (-1., angle[1])):
        g = sg == side
        x, z = X[g, 0] * side, X[g, 2]
        s = np.maximum(hinge - x, 0.)
        q = np.linspace(0, .5, 400)
        turn = np.radians(a) * (1 - np.exp(-(q / bow) ** 2))
        cx = np.r_[0, np.cumsum(np.cos(turn[:-1]) * np.diff(q))]
        cz = np.r_[0, np.cumsum(np.sin(turn[:-1]) * np.diff(q))]
        t = np.interp(s, q, turn)
        # only what lies in front of the shoulders turns with them
        k = np.clip(z / .03, 0, 1)
        nx, nz = hinge - np.interp(s, q, cx) + z * np.sin(t), np.interp(s, q, cz) + z * np.cos(t)
        far = s <= 0
        nx[far], nz[far] = x[far], z[far]
        out[g, 0] = side * (x + (nx - x) * k)
        out[g, 2] = z + (nz - z) * k
    return out


def start(C, theta=55., out=.10, roll=0., down=0., hook=HOOK, open_=(55., 55.), **pose):
    c = C.c
    plain = c.part
    # laid out panel by panel, so that the doors can be told from the back
    n = c.n
    c.part, c.n = np.arange(len(c.uv)), len(c.uv)
    X = lay.layout(c, **pose)
    c.part, c.n = plain, n
    X = opened(c, X, open_)
    x = np.zeros((n, 3))
    np.add.at(x, plain, X)
    x /= np.bincount(plain, minlength=n)[:, None]
    L, U, F = body_frame(np.radians(theta))
    q = x - .5 * (x[C.a] + x[C.b])
    a = np.radians(roll)
    q = np.c_[q[:, 0] * np.cos(a) - q[:, 1] * np.sin(a), q[:, 0] * np.sin(a) + q[:, 1] * np.cos(a), q[:, 2]]
    return q[:, :1] * L + q[:, 1:2] * U + q[:, 2:] * F + np.asarray(hook) + [out, -C.loop * .97 - down, 0]


def crossings(c, x):
    x, F, e = d_(x), i_(c.face), i_(c.edge)
    h = np.zeros(len(e), np.uint8)
    lib.crossing(len(x), pd(x), len(e), pi(e), len(F), pi(F), h.ctypes.data_as(ctypes.POINTER(ctypes.c_uint8)))
    return h.astype(bool)


FAR = dict(wall=-9., cap_x=-9., board_x=-9., rail_x=-9., limit=9.)
WALLS = {k: BASE[k] for k in ('wall', 'cap_x', 'board_x', 'rail_x')}


def bent(C, x, ang, much, firm=5., at=.335, wide=.085):
    """the rubber of an elbow keeps the bend that it was dried in"""
    c = C.c
    w = np.zeros(c.n)
    for side, m in zip('lr', much):
        g = c.pn == 'sleeve_' + side
        np.maximum.at(w, c.part[g], m * np.exp(-((c.uv[g, 1] - at) / wide) ** 4))
    q = w[C.H].min(1)
    now = np.clip(wear.angles(x, C.H), -2.4, 2.4)
    C.k = C.k0 * (1 + (firm - 1) * np.minimum(q, 1))
    return ang * (1 - np.minimum(q, 1)) + now * np.minimum(q, 1)


def hang(C, pose, frames=(16, 46, 48, 90, 24), hook=HOOK, quiet=False, damp=1.6, limit=-.605, led=(), kept=(0., 0.), firm=5., **kw):
    """laid out, let go, the wall reached, at rest"""
    pose = dict(pose)
    x = start(C, hook=hook, **pose)
    x, v, a = C.fall(x, frames=frames[0], hook=hook, gravity=0., damp=20., visc=.1, quiet=True, **{**kw, **FAR})
    a = bent(C, x, a, kept, firm)
    x, v, a = C.fall(x, v, a, frames=frames[1], hook=hook, damp=damp * 1.4, quiet=quiet, **{**kw, **FAR})
    n = 8
    lo, hi = min(float(x[:, 0].min()), -.88) - .004, max(float(x[:, 0].max()), limit) + .002
    for i in range(n):
        t = (i + 1) / n
        w = {k: b + (lo + .8762) * (1 - t) for k, b in WALLS.items()}
        x, v, a = C.fall(x, v, a, frames=frames[2] // n, hook=hook, damp=damp * 1.6, quiet=quiet or i < n - 1,
                limit=hi + (limit - hi) * t, led=[(p, to, r + .30 * (1 - t)) for p, to, r in led], **{**kw, **w})
    x, v, a = C.fall(x, v, a, frames=frames[3], hook=hook, damp=damp, limit=limit, quiet=quiet, **kw)
    x, v, a = C.fall(x, v, a, frames=frames[4], hook=hook, damp=8., visc=.05, limit=limit, quiet=quiet, **kw)
    return x, v, a


def held(C, side, to, off):
    """a cuff that is led to one place while the coat falls"""
    return C.points('sleeve_' + side, [(u, cut.SLEEVE - .03) for u in (-.1, -.05, 0., .05, .1)]), to, off


def along(C, x, away=.40, steps=44):
    """hung a hand further along the rail, then pushed up against its neighbour"""
    x, v, a = x + [0, 0, away], None, None
    for i in range(steps):
        t = (i + 1) / steps
        x, v, a = C.fall(x, v, a, frames=2, hook=HOOK + [0, 0, away * (1 - t * t * (3 - 2 * t))], damp=2.2, quiet=i % 11 > 0)
    x, v, a = C.fall(x, v, a, frames=80, damp=1.6)
    return C.fall(x, v, a, frames=24, damp=8., visc=.05)[0]


# thickness, how far ahead layers are looked for, steps in a frame, frames
FINER = (dict(thick=.0029, margin=.0025, substeps=26, vmax=.60, every=2), 64), (dict(thick=.0024, margin=.0011,
        substeps=34, vmax=.35, every=4), 24)


def finer(C, x, level, tucks=(), near=(), **new):
    """the same drape in cloth of half the grain, which can crease where the coarse one could only bend"""
    C, x = C.finer(x, **new)
    if near:
        C.neighbours(near)
    if tucks:
        # by now it only clings
        C.stick(sum([C.tuck(side, deep) for side, deep in zip('lr', tucks)], []), .03)
    q, frames = FINER[level]
    x, v, a = C.fall(x, frames=6, damp=20., visc=.2, **q)
    x, v, a = C.fall(x, v, a, frames=frames, damp=2., **q)
    x, v, a = C.fall(x, v, a, frames=8, damp=25., visc=.1, **q)
    return C, x
