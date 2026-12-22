"""From a drape to a finished garment: fewer faces, hems with thickness, flaps, snaps, cords, loop, drops."""
import ctypes
import numpy as np
from scipy.spatial import cKDTree
import atlas
import roll
from hang import d_, i_, pd, pi
from solver import load
tlib = load('thin')
tlib.thin.restype = ctypes.c_int
GROUP = lambda n: dict(collar=1, leaf=2).get(n, 0)
# folded over, so its other face is the one outside
TURNED = ("leaf",)
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


def thin(uv, part, panel, nrm, pos, face, target, lam=.006, limit=1.):
    out = np.zeros((len(face), 3), np.int32)
    uv = d_(uv)
    part = i_(part)
    panel = i_(panel)
    nrm = d_(nrm)
    pos = d_(pos)
    face = i_(face)
    n = tlib.thin(len(uv), pd(uv), pi(part), pi(panel), pd(nrm), len(pos), pd(pos), len(face), pi(face), int(target),
            ctypes.c_double(lam), ctypes.c_double(limit), pi(out))
    return out[:n]


class Surface:
    """the drape as a function of the flat pattern"""
    def __init__(s, c, x, smooth=2):
        s.c = c
        e = c.edge
        d = np.bincount(e.ravel(), minlength=c.n)
        # take the solver's own noise out, keep the folds
        for k in range(smooth):
            for f in (.45, -.47):
                q = np.zeros_like(x)
                np.add.at(q, e[:, 0], x[e[:, 1]])
                np.add.at(q, e[:, 1], x[e[:, 0]])
                x = x + f * (q / d[:, None] - x)
        s.x = x
        T = c.tri
        F = c.face
        fn = np.cross(x[F[:, 1]] - x[F[:, 0]], x[F[:, 2]] - x[F[:, 0]])
        g = np.array([GROUP(n) for n in c.names])[c.panel[T[:, 0]]]
        s.n = np.zeros((len(c.uv), 3))
        # weight by angle so that slivers do not count
        P = x[F]
        ang = np.stack([np.arccos(np.clip((unit(P[:, (i + 1) % 3] - P[:, i]) * unit(P[:, (i + 2) % 3] - P[:, i])).sum(
                1), -1, 1)) for i in range(3)], 1)
        un = unit(fn)
        for k in range(3):
            acc = np.zeros((c.n, 3))
            m = g == k
            for i in range(3):
                np.add.at(acc, F[m, i], un[m] * ang[m, i:i + 1])
            v = np.array([GROUP(n) for n in c.names])[c.panel] == k
            s.n[v] = unit(acc[c.part[v]]) * (-1 if k == 2 else 1)
            # direction of the sheet's u and v across the cloth
        s.st = np.zeros((len(c.uv), 2))
        for i, n in enumerate(c.names):
            m = c.panel == i
            s.st[m] = atlas.sheet(n, c.uv[m]) * atlas.SIDE
        a = s.st[T]
        e1, e2 = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]
        q1, q2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]
        det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        tu = (q1 * e2[:, 1:2] - q2 * e1[:, 1:2]) / det[:, None]
        tv = (q2 * e1[:, 0:1] - q1 * e2[:, 0:1]) / det[:, None]
        s.tu = np.zeros((len(c.uv), 3))
        s.tv = np.zeros((len(c.uv), 3))
        for i in range(3):
            np.add.at(s.tu, T[:, i], tu * ang[:, i:i + 1])
            np.add.at(s.tv, T[:, i], tv * ang[:, i:i + 1])
        w = np.zeros(len(c.uv))
        [np.add.at(w, T[:, i], ang[:, i]) for i in range(3)]
        w = np.maximum(w, 1e-12)
        s.tu /= w[:, None]
        s.tv /= w[:, None]
        s.hand = np.sign((np.cross(s.n, s.tu) * s.tv).sum(1))
        s.trees = {}

    def find(s, name, uv):
        c = s.c
        k = c.names.index(name)
        uv = np.atleast_2d(uv)
        if name not in s.trees:
            t = np.flatnonzero(c.panel[c.tri[:, 0]] == k)
            s.trees[name] = (t, cKDTree(c.uv[c.tri[t]].mean(1)))
        t, tree = s.trees[name]
        _, cand = tree.query(uv, k=20)
        best = np.full(len(uv), -1e9)
        W = np.zeros((len(uv), 3))
        idx = np.zeros(len(uv), int)
        for j in cand.T:
            q = c.uv[c.tri[t[j]]]
            v0, v1, v2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0], uv - q[:, 0]
            den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
            a = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den
            b = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den
            w = np.stack([1 - a - b, a, b], 1)
            m = w.min(1)
            g = m > best
            best[g] = m[g]
            W[g] = w[g]
            idx[g] = t[j][g]
        W = np.clip(W, -.5, 1.5)
        W /= W.sum(1, keepdims=True)
        return c.tri[idx], W, best

    def at(s, name, uv):
        t, W, _ = s.find(name, uv)
        f = lambda a: (a[t] * W[..., None]).sum(1)
        return f(s.x[s.c.part]), unit(f(s.n)), f(s.tu), f(s.tv)


class Build:
    def __init__(s):
        s.p = []
        s.n = []
        s.t = []
        s.w = []
        s.uv = []
        s.f = []
        s.kind = []
        s.count = 0

    def add(s, p, n, uv, f, t=None, kind=0, w=1.):
        """uv on the sheet in metres; kind 0 cloth, 1 other parts"""
        p = np.asarray(p, float)
        n = unit(np.asarray(n, float))
        k = len(p)
        t = np.zeros((k, 3)) + [0, 1, 0] if t is None else np.asarray(t, float)
        t = t - n * (t * n).sum(1, keepdims=True)
        bad = np.linalg.norm(t, axis=1) < 1e-6
        t[bad] = np.cross(n[bad], [.3, .5, .8])
        s.p.append(p)
        s.n.append(n)
        s.t.append(unit(t))
        s.w.append(np.broadcast_to(np.asarray(w, float), k).copy())
        s.uv.append(np.asarray(uv, float))
        s.f.append(np.asarray(f, int).reshape(-1, 3) + s.count)
        s.kind.append(np.full(k, kind))
        s.count += k
        return s.count - k

    def done(s):
        return dict(p=np.concatenate(s.p), n=np.concatenate(s.n), t=np.c_[np.concatenate(s.t), np.concatenate(s.w)],
                uv=np.concatenate(s.uv) / atlas.SIDE, f=np.concatenate(s.f), kind=np.concatenate(s.kind))


def rim(B, P, N, out, uv, inner, innern, inuv, closed, th, kind=0, T=None, w=1.):
    """edge of a hem: round lip and the turned-in strip behind it"""
    k = len(P)
    lip = unit(N * .55 + out)
    lo = unit(-N * .55 + out)
    q = P - N * th
    r = inner - innern * th * .9
    a = B.add(np.concatenate([P + out * .0002, q + out * .0002, q, r]), np.concatenate([lip, lo, -N, -innern]),
            np.concatenate([uv, uv, uv, inuv]), np.zeros((0, 3), int), None if T is None else np.concatenate([T] * 4),
            kind, np.concatenate([np.broadcast_to(w, k)] * 4))
    m = k if closed else k - 1
    i = np.arange(m)
    j = (i + 1) % k
    f = []
    for u, v in ((0, k), (2 * k, 3 * k)):
        f += [np.stack([i + u, i + v, j + u], 1), np.stack([j + u, i + v, j + v], 1)]
    f = np.concatenate(f)
    q = np.concatenate([P + out * .0002, q + out * .0002, q, r])
    nn = np.concatenate([lip, lo, -N, -innern])
    g = (np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]]) * nn[f].sum(1)).sum(1)
    f[g < 0] = f[g < 0][:,::-1]
    B.f.append(f + a)
FREE = atlas.PLACES['_free']
# spots on the free part of the sheet (metres): x, y, w, h
SPOT = dict(flap=(FREE[0] + .01, FREE[1] + .01, .19, .08), tab=(FREE[0] + .22, FREE[1] + .01, .12, .04),
        tape=(FREE[0] + .36, FREE[1] + .01, .05, .04),
        steel=(FREE[0] + .22, FREE[1] + .07, .03, .03), brass=(FREE[0] + .27, FREE[1] + .07, .03, .03),
        cord=(FREE[0] + .32, FREE[1] + .07, .03, .03), water=(FREE[0] + .37, FREE[1] + .07, .03, .03),
        dark=(FREE[0] + .42, FREE[1] + .07, .03, .03), patch=(FREE[0] + .01, FREE[1] + .11, .12, .10))


def spot(k, a=.5, b=.5):
    x, y, w, h = SPOT[k]
    return np.stack(np.broadcast_arrays(x + w * (.15 + .7 * np.asarray(a, float)),
            y + h * (.15 + .7 * np.asarray(b, float))), -1)


def dome(B, c, n, t, r, h, key, ring=1.25, sides=12):
    """pressed cap of a snap: skirt, shoulder, dimple"""
    n = unit(n)
    t = unit(t - n * (t @ n))
    b = np.cross(n, t)
    a = np.arange(sides) * 2 * np.pi / sides
    d = np.cos(a)[:, None] * t + np.sin(a)[:, None] * b
    prof = [(ring * r, .0, (1., .15)), (ring * r * .97, .35 * h, (.6, .8)), (r * .86, .92 * h, (.35, .94)),
            (r * .55, h, (-.1, 1.)), (r * .30, .72 * h, (-.35, .94))]
    P = []
    N = []
    U = []
    for i, (rr, hh, (x, y)) in enumerate(prof):
        P.append(c + d * rr + n * hh)
        N.append(unit(d * x + n * y))
        U.append(spot(key, .5 + .5 * np.cos(a) * rr / (ring * r), .5 + .5 * np.sin(a) * rr / (ring * r)))
    P.append((c + n * .66 * h)[None])
    N.append(n[None])
    U.append(spot(key)[None])
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for k in range(len(prof) - 1):
        u, v = k * sides, (k + 1) * sides
        f += [np.stack([i + u, j + u, i + v], 1), np.stack([j + u, j + v, i + v], 1)]
    u = (len(prof) - 1) * sides
    f.append(np.stack([i + u, j + u, np.full(sides, len(prof) * sides)], 1))
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(f),
            np.concatenate([np.repeat(t[None], sides, 0)] * len(prof) + [t[None]]), 1)


def tube(B, path, r, key, sides=6, scale=.1, cap=True, uvs=None):
    path = np.asarray(path, float)
    k = len(path)
    d = unit(np.gradient(path, axis=0))
    u = np.cross(d[0], [.31, .2, .93])
    u = unit(u)
    P = []
    N = []
    U = []
    T = []
    a = np.arange(sides) * 2 * np.pi / sides
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    r = np.broadcast_to(r, k)
    for i in range(k):
        u = unit(u - d[i] * (u @ d[i]))
        w = np.cross(d[i], u)
        q = np.cos(a)[:, None] * u + np.sin(a)[:, None] * w
        P.append(path[i] + q * r[i])
        N.append(q)
        T.append(np.repeat(d[i][None], sides, 0))
        U.append(spot(key, np.abs((a / np.pi) % 2 - 1), np.full(sides, abs((s[i] / scale) % 2 - 1))))
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for q in range(k - 1):
        m, n = q * sides, (q + 1) * sides
        f += [np.stack([i + m, j + m, i + n], 1), np.stack([j + m, j + n, i + n], 1)]
    if cap:
        for q, sg in ((0, -1), (k - 1, 1)):
            P.append(path[q][None] + d[q] * sg * r[q] * .5)
            N.append(d[q][None] * sg)
            T.append(u[None])
            U.append(spot(key)[None])
            c = k * sides + (q > 0)
            m = q * sides
            f.append(np.stack([i + m, np.full(sides, c), j + m] if sg < 0 else [i + m, j + m, np.full(sides, c)], 1))
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(f), np.concatenate(T), 1)


def ball(B, c, r, key, squash=1., tip=0., sides=8, rings=5, kind=1):
    P = []
    N = []
    U = []
    for i in range(rings + 1):
        th = np.pi * i / rings
        a = np.arange(sides) * 2 * np.pi / sides
        q = np.c_[np.sin(th) * np.cos(a), np.full(sides, np.cos(th)), np.sin(th) * np.sin(a)]
        y = q[:, 1].copy()
        w = np.where(y > 0, 1 - tip * y * y, 1.)
        P.append(c + np.c_[q[:, 0] * r * w, y * r * squash * np.where(y > 0, 1 + tip, 1.), q[:, 2] * r * w])
        N.append(unit(q * np.array([1, 1 / squash, 1])))
        U.append(spot(key, .5 + .5 * q[:, 0], .5 + .5 * q[:, 2]))
    f = []
    i = np.arange(sides)
    j = (i + 1) % sides
    for k in range(rings):
        m, n = k * sides, (k + 1) * sides
        f += [np.stack([i + m, j + m, i + n], 1), np.stack([j + m, j + n, i + n], 1)]
    B.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), np.concatenate(f), None, kind)


def cloth(B, S, target, lam=.006):
    c = S.c
    F = thin(c.uv, c.part, c.panel, S.n, S.x, c.tri, target, lam)
    used = np.unique(F)
    m = np.full(len(c.uv), -1)
    m[used] = np.arange(len(used))
    G = F.copy()
    t = np.isin(np.array(c.names)[c.panel[F[:, 0]]], TURNED)
    G[t] = G[t][:,::-1]
    B.add(S.x[c.part[used]], S.n[used], S.st[used], m[G], S.tu[used], 0, S.hand[used])
    return F


def loops(c, F):
    """open borders of the thinned cloth as runs of points with the cloth on their left"""
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    key = np.sort(e, 1)
    K = key[:, 0].astype(np.int64) * len(c.uv) + key[:, 1]
    _, inv, cnt = np.unique(K, return_inverse=True, return_counts=True)
    b = e[cnt[inv] == 1]
    q = np.sort(c.part[b], 1)
    K = q[:, 0].astype(np.int64) * c.n + q[:, 1]
    _, inv, cnt = np.unique(K, return_inverse=True, return_counts=True)
    b = b[cnt[inv] == 1]
    nxt = {int(a): int(z) for a, z in b}
    prev = {v: k for k, v in nxt.items()}
    out = []
    seen = set()
    for s in sorted(nxt):
        if s in seen:
            continue
        a = s
        while a in prev and prev[a] != s:
            a = prev[a]
        closed = a in prev and prev[a] == s and s != a or (a in prev)
        if a in prev:
            a = s
            closed = True
        else:
            closed = False
        run = [a]
        seen.add(a)
        while run[-1] in nxt and nxt[run[-1]] not in seen:
            run.append(nxt[run[-1]])
            seen.add(run[-1])
        if len(run) > 2:
            out.append((np.array(run), closed))
    return out


def hems(B, S, F, th=.0026, turn=.0105):
    c = S.c
    for run, closed, rolled in sum((roll.pieces(c, *q) for q in loops(c, F)), []):
        if rolled:
            roll.edge(B, S)
            continue
        k = c.panel[run[0]]
        name = c.names[k]
        P = S.x[c.part[run]]
        N = S.n[run]
        d = (np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else np.gradient(P, axis=0)
        out = unit(np.cross(unit(d), N))
        uv = c.uv[run]
        du = (np.roll(uv, -1, 0) - np.roll(uv, 1, 0)) if closed else np.gradient(uv, axis=0)
        du /= np.linalg.norm(du, axis=1)[:, None]
        iu = np.c_[-du[:, 1], du[:, 0]]
        # the side on which there is cloth
        t, W, q = S.find(name, uv + iu * turn)
        t, W, q2 = S.find(name, uv - iu * turn)
        iu = np.where((q >= q2)[:, None], iu, -iu)
        g = uv + iu * turn
        p, n, _, _ = S.at(name, g)
        out = unit(P - p - N * ((P - p) * N).sum(1, keepdims=True))
        st = atlas.sheet(name, uv + iu * .0015) * atlas.SIDE
        rim(B, P, N, out, st, p, n, atlas.sheet(name, g) * atlas.SIDE, closed, th * (1.6 if name == 'leaf' else 1.),
                0, S.tu[run], S.hand[run])


def flap(B, S, name, at, w, h, key, nu=12, nv=5, lift=(.0016, .0062), th=.0022, r=.016, turn=0.):
    """a separate piece lying on the cloth: held at its upper edge, a little proud below"""
    a = np.linspace(-1, 1, nu + 1)
    b = np.linspace(0, 1, nv + 1)
    A, Bv = np.meshgrid(a, b)
    hh = Bv * h
    inset = np.where(hh > h - r, r - np.sqrt(np.maximum(r * r - (hh - (h - r)) ** 2, 0)), 0.)
    X = A * (w / 2 - inset)
    Y = hh
    co, si = np.cos(turn), np.sin(turn)
    q = np.stack([at[0] + X * co - Y * si, at[1] + X * si + Y * co], -1).reshape(-1, 2)
    p, n, tu, tv = S.at(name, q)
    o = (lift[0] + (lift[1] - lift[0]) * Bv ** 1.6).ravel()
    P = p + n * o[:, None]
    g = P.reshape(nv + 1, nu + 1, 3)
    gu = np.gradient(g, axis=1)
    gv = np.gradient(g, axis=0)
    N = np.cross(gv, gu).reshape(-1, 3)
    N *= np.sign((N * n).sum(1))[:, None]
    N = unit(N)
    x, y, W, H = SPOT[key]
    mx = -1. if atlas.PLACES[name][1] else 1.
    st = np.stack([x + W / 2 + mx * X.ravel() * W / w * .96, y + Y.ravel() * H / h * .96 + H * .02], -1)
    idx = np.arange((nu + 1) * (nv + 1)).reshape(nv + 1, nu + 1)
    f = np.concatenate([np.stack([idx[:-1,:-1], idx[1:,:-1], idx[:-1, 1:]], -1).reshape(-1, 3),
            np.stack([idx[:-1, 1:], idx[1:,:-1], idx[1:, 1:]], -1).reshape(-1, 3)])
    fn = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
    if ((fn * N[f[:, 0]]).sum(1)).mean() < 0:
        f = f[:,::-1]
    hand = np.sign((np.cross(N, tu) * tv).sum(1))
    B.add(P, N, st, f, tu, 0, hand)
    run = np.r_[idx[:, 0], idx[-1, 1:], idx[::-1, -1][1:]]
    c0 = P.mean(0)
    d = np.gradient(P[run], axis=0)
    out = unit(np.cross(unit(d), N[run]))
    s = np.sign(((P[run] - c0) * out).sum(1).mean())
    out *= s
    inn = P[run] - out * .012
    rim(B, P[run], N[run], out, st[run], inn, N[run], st[run], False, th, 0, tu[run], hand[run])
    return lambda u, v: (np.array([at[0], at[1]]) + np.array([[co, -si], [si, co]]) @ np.array([u, v]),
            lift[0] + (lift[1] - lift[0]) * max(0., min(1., v / h)) ** 1.6)


def snap(B, S, name, uv, r=.0068, h=.0026, key='steel', off=0.):
    p, n, tu, _ = S.at(name, [uv])
    dome(B, p[0] + n[0] * off, n[0], tu[0], r, h, key)


def hanger(B, S, Hk, r=.0019, half=.012, arm=.0078):
    """a loop of plastic-coated wire: over the arm of the hook, down inside the collar to the neck seam"""
    c = S.c
    e = c.edges[('back', 'neck_l')]
    er = c.edges[('back', 'neck_r')]
    a = S.x[c.part[e[np.argmin(np.abs(c.uv[e][:, 0] - half))]]]
    b = S.x[c.part[er[np.argmin(np.abs(c.uv[er][:, 0] + half))]]]
    top = np.asarray(Hk, float)
    s = np.array([0, 0, 1.]) * (1 if b[2] > a[2] else -1)
    low = top - [0, .0081, 0]
    q = [a + (low - s * arm - a) * t for t in np.linspace(0, 1, 6)[:-1]]
    q += [low + [0, .0081 * np.sin(t), 0] - s * arm * np.cos(t) for t in np.linspace(0, np.pi, 11)]
    q += [b + (low + s * arm - b) * t for t in np.linspace(1, 0, 6)[1:]]
    q = np.array(q)
    q[0] -= np.array([0, .006, 0])
    q[-1] -= np.array([0, .006, 0])
    tube(B, q, r, 'steel', 6)


def drops(B, S, F, count=9, seed=3, loose=3):
    """what hangs at the lowest points of the hems. The first few let go now and then: kind 2 and up"""
    c = S.c
    r = np.random.default_rng(seed)
    P = []
    for run, closed in loops(c, F):
        y = S.x[c.part[run]][:, 1]
        low = (y <= np.roll(y, 1)) & (y <= np.roll(y, -1))
        P += [S.x[c.part[i]] for i in run[low]]
    P = np.array(P)
    P = P[np.argsort(P[:, 1])]
    kept = []
    for p in P:
        if all(np.linalg.norm(p - k) > .035 for k in kept):
            kept.append(p)
        if len(kept) >= count:
            break
    for i, p in enumerate(kept):
        s = .0024 if i < loose else r.uniform(.0016, .0028)
        ball(B, p - np.array([0, .0016 + s * .6, 0]), s, 'water', 1.25, .55, 7, 5, kind=2 + i if i < loose else 1)
