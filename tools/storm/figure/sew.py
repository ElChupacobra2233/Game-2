"""Flat panels in metres, sewn into one sheet of particles that can be worn.

A panel is a closed outline made of named edges, x to the side and y down as on
the cutting table. A seam names two edges and whether the second runs the other
way. Points on a seam are shared, everything else is filled with triangles of
about the asked size.
"""
import ctypes
import subprocess
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.spatial import Delaunay, cKDTree

HERE = Path(__file__).resolve().parent
KEEP = HERE.parents[2] / 'build/figures'
D = np.float64
PD, PI = ctypes.POINTER(ctypes.c_double), ctypes.POINTER(ctypes.c_int32)
d_ = lambda a: np.ascontiguousarray(a, D)
i_ = lambda a: np.ascontiguousarray(a, np.int32)
pd = lambda a: a.ctypes.data_as(PD)
pi = lambda a: a.ctypes.data_as(PI)


def library():
    """The inner loops are C++, built once and without fused multiplies so that cloth falls alike on every machine."""
    source, made = HERE / 'cloth.cpp', KEEP / 'cloth.so'
    if not made.exists() or made.stat().st_mtime < source.stat().st_mtime:
        KEEP.mkdir(parents=True, exist_ok=True)
        subprocess.run(['g++', '-O3', '-march=x86-64-v3', '-ffp-contract=off', '-shared', '-fPIC', '-o', str(made), str(source)], check=True)
    return ctypes.CDLL(str(made))


LIB = library()


class Params(ctypes.Structure):
    _fields_ = [('dt', ctypes.c_double), ('substeps', ctypes.c_int32), ('frames', ctypes.c_int32)] + \
        [(k, ctypes.c_double) for k in ('gravity drag damp visc thick layer rub slip cling reach yield_ creep vmax '
                                        'wind_x wind_y wind_z floor_ shrink').split()] + \
        [('regrid', ctypes.c_int32), ('spare', ctypes.c_int32)]


# Curves

def bezier(*p, n=64):
    p = np.array(p, float)
    t = np.linspace(0, 1, n)[:, None]
    if len(p) == 3:
        return (1 - t) ** 2 * p[0] + 2 * t * (1 - t) * p[1] + t * t * p[2]
    return (1 - t) ** 3 * p[0] + 3 * t * (1 - t) ** 2 * p[1] + 3 * t * t * (1 - t) * p[2] + t ** 3 * p[3]


def line(*p):
    return np.array(p, float)


def arc(c):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]


def sample(c, n):
    s = arc(c)
    q = np.linspace(0, s[-1], n + 1)
    return np.stack([np.interp(q, s, c[:, i]) for i in range(2)], 1)


def flip(c):
    return np.asarray(c, float) * [-1, 1]


def inside(ring, q):
    x, y = q.T
    c = np.zeros(len(q), bool)
    for (x0, y0), (x1, y1) in zip(ring, np.roll(ring, -1, 0)):
        c ^= ((y0 > y) != (y1 > y)) & (x < (x1 - x0) * (y - y0) / (y1 - y0 if y1 != y0 else 1) + x0)
    return c


class Cloth:
    """uv, panel and tri belong to the flat pattern, part maps its points to particles."""

    def __init__(s, panels, seams, h, density=.62, seed=7, heavy=()):
        s.h, s.names, s.panels, s.seams = h, list(panels), panels, seams
        rng = np.random.default_rng(seed)
        count = {(n, k): max(2, round(arc(np.asarray(c))[-1] / h)) for n, edges in panels.items() for k, c in edges}
        for _ in range(4):                          # both sides of a seam get as many points
            for a, b, _r in seams:
                count[a] = count[b] = max(count[a], count[b])
        uv, pid, tri, s.edges, base = [], [], [], {}, 0
        for k, (name, edges) in enumerate(panels.items()):
            ring, spans = [], {}
            for key, c in edges:
                q = sample(np.asarray(c, float), count[name, key])
                spans[key] = len(ring), len(q)
                ring += list(q[:-1])
            m, ring = len(ring), np.array(ring)
            p = s.fill(ring, h, rng)
            t = Delaunay(p).simplices
            t = t[inside(ring, p[t].mean(1))]
            a = np.cross(np.c_[p[t[:, 1]] - p[t[:, 0]], np.zeros(len(t))], np.c_[p[t[:, 2]] - p[t[:, 0]], np.zeros(len(t))])[:, 2]
            t[a < 0] = t[a < 0][:, ::-1]
            t = t[np.abs(a) > h * h * 1e-3]
            for key, (first, n) in spans.items():
                s.edges[name, key] = (first + np.arange(n)) % m + base
            uv.append(p); pid.append(np.full(len(p), k)); tri.append(t + base)
            base += len(p)
        s.uv, s.panel, s.tri = np.concatenate(uv), np.concatenate(pid), np.concatenate(tri)
        s.name = np.array(s.names)[s.panel]
        x = np.concatenate([s.edges[a] for a, b, r in seams])
        y = np.concatenate([s.edges[b][::-1] if r else s.edges[b] for a, b, r in seams])
        s.n, s.part = connected_components(coo_matrix((np.ones(len(x)), (x, y)), (base, base)), directed=False)
        s.face = s.part[s.tri]
        keep = (s.face[:, 0] != s.face[:, 1]) & (s.face[:, 1] != s.face[:, 2]) & (s.face[:, 0] != s.face[:, 2])
        s.tri, s.face = s.tri[keep], s.face[keep]
        s.first = np.zeros(s.n, int)
        s.first[s.part[::-1]] = np.arange(base)[::-1]
        s.measure(density, dict(heavy))

    @staticmethod
    def fill(ring, h, rng):
        lo, hi = ring.min(0) - h, ring.max(0) + h
        X, Y = np.meshgrid(np.arange(lo[0], hi[0], h), np.arange(lo[1], hi[1], h * .866))
        X = X + (np.arange(X.shape[0]) % 2)[:, None] * h * .5
        q = np.stack([X.ravel(), Y.ravel()], 1) + rng.uniform(-.33, .33, (X.size, 2)) * h
        q = q[inside(ring, q)]
        q = q[cKDTree(ring).query(q)[0] > .6 * h]
        for _ in range(5):
            p = np.concatenate([ring, q])
            t = Delaunay(p).simplices
            t = t[inside(ring, p[t].mean(1))]
            e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]], t[:, [1, 0]], t[:, [2, 1]], t[:, [0, 2]]])
            k = np.bincount(e[:, 0], minlength=len(p))
            m = np.stack([np.bincount(e[:, 0], p[e[:, 1], i], len(p)) for i in (0, 1)], 1) / np.maximum(k, 1)[:, None]
            q = q * .4 + m[len(ring):] * .6
        return np.concatenate([ring, q])

    def measure(s, density, heavy):
        t = s.tri
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        l = np.linalg.norm(s.uv[e[:, 0]] - s.uv[e[:, 1]], axis=1)
        a = np.sort(s.part[e], 1)
        key = a[:, 0].astype(np.int64) * s.n + a[:, 1]
        uq, inv = np.unique(key, return_inverse=True)
        s.edge = np.stack([uq // s.n, uq % s.n], 1).astype(np.int32)
        s.rest = np.bincount(inv, l) / np.bincount(inv)
        p, q = s.uv[t[:, 1]] - s.uv[t[:, 0]], s.uv[t[:, 2]] - s.uv[t[:, 0]]
        s.area = .5 * np.abs(p[:, 0] * q[:, 1] - p[:, 1] * q[:, 0])
        w = np.array([heavy.get(n, 1.) for n in s.names])[s.panel[t[:, 0]]]
        s.mass = sum(np.bincount(s.face[:, i], s.area * w * density / 3, s.n) for i in range(3))
        A = coo_matrix((np.ones(2 * len(s.edge)), (np.r_[s.edge[:, 0], s.edge[:, 1]], np.r_[s.edge[:, 1], s.edge[:, 0]])), (s.n, s.n)).tocsr()
        s.link = A
        s.ply = np.ones(s.n)
        # pairs of faces across an edge
        f = s.face
        rec = np.concatenate([np.c_[f[:, i], f[:, (i + 1) % 3], f[:, (i + 2) % 3], np.arange(len(f))] for i in range(3)])
        key = np.minimum(rec[:, 0], rec[:, 1]).astype(np.int64) * s.n + np.maximum(rec[:, 0], rec[:, 1])
        o = np.argsort(key, kind='stable')
        key, rec = key[o], rec[o]
        i = np.flatnonzero(key[1:] == key[:-1])
        s.hinge = np.c_[rec[i, 0], rec[i, 1], rec[i, 2], rec[i + 1, 2]].astype(np.int32)
        s.hinge_edge = np.searchsorted(uq, key[i])
        s.hinge_area = s.area[rec[i, 3]] + s.area[rec[i + 1, 3]]

    def doubled(s, panel, edge, wide, times):
        """a hem, a placket or a facing: stiffer cloth within this distance of an edge"""
        i = np.flatnonzero(s.name == panel)
        c = sample(np.asarray(dict(s.panels[panel])[edge], float), 200)
        j = i[cKDTree(c).query(s.uv[i])[0] < wide]
        np.maximum.at(s.ply, s.part[j], times)

    def gather(s, panels, top, foot, share):
        """a belt or elastic: between these heights of a panel the cloth is drawn in sideways"""
        i = np.isin(s.name, panels) & (s.uv[:, 1] > top) & (s.uv[:, 1] < foot)
        band = np.zeros(s.n, bool); band[s.part[i]] = True
        at = np.full((s.n, 2), np.nan); at[s.part[i]] = s.uv[i]
        a, b = s.edge.T
        m = band[a] & band[b]
        d = np.abs(at[a[m]] - at[b[m]])
        flat = np.clip(d[:, 0] / np.maximum(np.hypot(*d.T), 1e-9), 0, 1)
        s.rest[np.flatnonzero(m)] *= 1 - (1 - share) * np.where(d[:, 0] > .1, 1, flat) ** 2

    def bend(s, B):
        ply = np.minimum(s.ply[s.hinge[:, 0]], s.ply[s.hinge[:, 1]])
        return B * ply * 3 * s.rest[s.hinge_edge] ** 2 / s.hinge_area

    def near(s, rings=2):
        B = s.link
        for _ in range(rings - 1):
            B = B + B @ s.link
        B = B.tocsr()
        B.sort_indices()
        return i_(B.indptr), i_(B.indices)

    def at(s, panel, uv):
        """the particles nearest to points of a panel"""
        i = np.flatnonzero(s.name == panel)
        return s.part[i[cKDTree(s.uv[i]).query(np.atleast_2d(uv))[1]]]

    def along(s, source):
        """distance over the cloth"""
        A = coo_matrix((np.r_[s.rest, s.rest], (np.r_[s.edge[:, 0], s.edge[:, 1]], np.r_[s.edge[:, 1], s.edge[:, 0]])), (s.n, s.n)).tocsr()
        return dijkstra(A, indices=source).min(0)

    def place(s, where):
        """lay every panel round the body; where: panel -> function from its points to space and to the way out"""
        x, k = np.zeros((s.n, 3)), np.zeros(s.n)
        for i, name in enumerate(s.names):
            j = np.flatnonzero(s.panel == i)
            q, out = where[name](s.uv[j])
            full = np.zeros((len(s.uv), 3)); full[j] = q
            way = np.zeros((len(s.uv), 3)); way[j] = out
            t = np.flatnonzero(s.panel[s.tri[:, 0]] == i)
            f = s.tri[t]
            n = np.cross(full[f[:, 1]] - full[f[:, 0]], full[f[:, 2]] - full[f[:, 0]])
            if (n * way[f].mean(1)).sum() < 0:
                s.tri[t] = s.tri[t][:, ::-1]
            np.add.at(x, s.part[j], q)
            np.add.at(k, s.part[j], 1)
        s.face = s.part[s.tri]
        s.measure_hinges()
        return x / k[:, None]

    def measure_hinges(s):
        f = s.face
        rec = np.concatenate([np.c_[f[:, i], f[:, (i + 1) % 3], f[:, (i + 2) % 3], np.arange(len(f))] for i in range(3)])
        key = np.minimum(rec[:, 0], rec[:, 1]).astype(np.int64) * s.n + np.maximum(rec[:, 0], rec[:, 1])
        o = np.argsort(key, kind='stable')
        key, rec = key[o], rec[o]
        i = np.flatnonzero(key[1:] == key[:-1])
        s.hinge = np.c_[rec[i, 0], rec[i, 1], rec[i, 2], rec[i + 1, 2]].astype(np.int32)
        uq = s.edge[:, 0].astype(np.int64) * s.n + s.edge[:, 1]
        s.hinge_edge = np.searchsorted(uq, key[i])
        s.hinge_area = s.area[rec[i, 3]] + s.area[rec[i + 1, 3]]

    def carry(s, other, x):
        """the shape of the same pattern in another resolution, at this one's particles"""
        out, k = np.zeros((s.n, 3)), np.zeros(s.n)
        for i in range(len(s.names)):
            t = other.tri[other.panel[other.tri[:, 0]] == i]
            b = np.flatnonzero(s.panel == i)
            p, X, q = other.uv[t], x[other.part[t]], s.uv[b]
            cand = cKDTree(p.mean(1)).query(q, k=min(20, len(t)))[1]
            best, res = np.full(len(b), -1e9), np.zeros((len(b), 3))
            for c in cand.T:
                A, v0, v1, v2 = p[c, 0], p[c, 1] - p[c, 0], p[c, 2] - p[c, 0], q - p[c, 0]
                den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
                w1 = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den
                w2 = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den
                w = np.stack([1 - w1 - w2, w1, w2], 1)
                m = w.min(1)
                g = m > best
                best[g] = m[g]
                res[g] = (X[c] * np.clip(w, -.6, 1.6)[..., None]).sum(1)[g]
            np.add.at(out, s.part[b], res)
            np.add.at(k, s.part[b], 1)
        return out / k[:, None]

    def smooth(s, x, n=4):
        d = np.asarray(s.link.sum(1)).ravel()[:, None]
        for _ in range(n):
            for f in (.5, -.52):
                x = x + f * (s.link @ x / d - x)
        return x


def angles(c, x):
    """how far every fold stands open now"""
    i1, i2, i3, i4 = x[c.hinge].transpose(1, 0, 2)
    e = i2 - i1
    n1, n2 = np.cross(i1 - i3, i2 - i3), np.cross(i2 - i4, i1 - i4)
    return np.arctan2((np.cross(n1, n2) * e).sum(1) / np.maximum(np.linalg.norm(e, axis=1), 1e-9), (n1 * n2).sum(1))


def pressed(c, high):
    """rest angles of cloth that has kept folds. high: panel, points on it -> how far they stand out of the flat pattern"""
    fold = np.zeros(len(c.hinge))
    done = np.zeros(len(c.hinge), bool)
    for i, name in enumerate(c.names):
        j = np.flatnonzero(c.panel == i)
        t = c.tri[c.panel[c.tri[:, 0]] == i]
        e, g = c.uv[t[:, 1]] - c.uv[t[:, 0]], c.uv[t[:, 2]] - c.uv[t[:, 0]]
        way = np.sign((e[:, 0] * g[:, 1] - e[:, 1] * g[:, 0]).sum())        # which side of the pattern is the outside
        flat = np.full((c.n, 3), np.nan)
        flat[c.part[j]] = np.c_[c.uv[j], way * high(name, c.uv[j])]
        a = angles(c, np.nan_to_num(flat))
        ok = ~np.isnan(flat[c.hinge].sum((1, 2))) & ~done & (np.abs(a) < 1.2)
        fold[ok] = a[ok]
        done |= ok
    return fold


def pushed(c, x, high):
    """folds stood up out of the cloth where it lies now. high as in pressed()"""
    d, k = np.zeros(c.n), np.zeros(c.n)
    for i, name in enumerate(c.names):
        j = np.flatnonzero(c.panel == i)
        np.add.at(d, c.part[j], high(name, c.uv[j]))
        np.add.at(k, c.part[j], 1)
    q, n = x[c.face], np.zeros_like(x)
    for i in range(3):
        np.add.at(n, c.face[:, i], np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]))
    return x + n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None] * (d / np.maximum(k, 1))[:, None]


def wear(c, x, v=None, fold=None, *, body, then=None, frames=30, substeps=20, B=6e-5, comply=1e-7, ties=None, pins=None,
         gravity=9.81, drag=.8, damp=1.5, visc=.08, thick=None, layer=.004, rub=.25, slip=.45, cling=0., reach=0., yield_=9.,
         creep=0., vmax=3., wind=(0, 0, 0), floor=-99., shrink=0., grip=None, regrid=5, order=None):
    """let the cloth fall for a while; body and then: the cones at the start and at the end"""
    x, v = d_(x).copy(), d_(np.zeros_like(x) if v is None else v).copy()
    k = d_(c.bend(B))
    fold = d_(np.zeros(len(k)) if fold is None else fold).copy()
    body, then = d_(body), d_(body if then is None else then)
    w = 1 / c.mass
    pin, pa, pb = (np.zeros(0), np.zeros((0, 3)), np.zeros((0, 3))) if pins is None else pins
    pin, pa, pb = i_(pin), d_(pa), d_(pb)
    w[pin] = 0
    w = d_(w)
    order = np.argsort(-x[c.edge].min(1)[:, 1], kind='stable') if order is None else order
    e, r, m = i_(c.edge[order]), d_(c.rest[order]), d_(np.full(len(c.edge), comply))
    tie, far = (np.zeros((0, 2)), np.zeros(0)) if ties is None else ties
    tie, far = i_(tie), d_(far)
    a, b = c.near()
    f = i_(c.face)
    g = d_(np.ones(len(body)) if grip is None else grip)
    P = Params(1 / 60, substeps, frames, gravity, drag, damp, visc, .7 * c.h if thick is None else thick, layer, rub, slip, cling, reach,
               yield_, creep, vmax, *wind, floor, shrink, regrid, 0)
    H = i_(c.hinge)
    LIB.dress(c.n, pd(x), pd(v), pd(w), len(e), pi(e), pd(r), pd(m), len(H), pi(H), pd(k), pd(fold), len(tie), pi(tie), pd(far), len(body),
              pd(body), pd(then), pd(g), len(pin), pi(pin), pd(pa), pd(pb), pi(a), pi(b), len(f), pi(f), ctypes.byref(P))
    return x, v, fold


def nearness(x, body):
    x, body = d_(x), d_(body)
    out = np.zeros(len(x))
    LIB.nearness(len(x), pd(x), len(body), pd(body), pd(out))
    return out


def crossings(c, x):
    x, e, f = d_(x), i_(c.edge), i_(c.face)
    hit = np.zeros(len(e), np.uint8)
    LIB.crossing(pd(x), len(e), pi(e), len(f), pi(f), ctypes.c_double(max(.012, c.h)), hit.ctypes.data_as(ctypes.POINTER(ctypes.c_uint8)))
    return hit.astype(bool)


def untangle(c, x, rounds=10, grow=2, hold=None):
    """pull layers apart that have poked through one another"""
    d = np.asarray(c.link.sum(1)).ravel()[:, None]
    for r in range(rounds):
        h = crossings(c, x)
        if h.sum() < 4:
            break
        m = np.zeros((c.n, 1))
        m[c.edge[h].ravel()] = 1
        for _ in range(grow + (r > 4)):
            m = np.maximum(m, (c.link @ m > 0) * 1.)
        soft = np.maximum(m, c.link @ m / d)
        if hold is not None:
            soft = soft * hold[:, None]
        for _ in range(5):
            x = x + (c.link @ x / d - x) * (.6 * soft)
    return x


def stretch(c, x):
    return np.linalg.norm(x[c.edge[:, 0]] - x[c.edge[:, 1]], axis=1) / c.rest
