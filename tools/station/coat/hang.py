"""A sewn coat as particles, and the solver that lets it hang."""
import ctypes
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
import cut
from solver import load
FIELDS = ('gravity drag damp thick friction wall_friction yield_ creep wall cap_x0 cap_y0 cap_y1 board_x rail_x rail_y0 '
        'stretch_limit push_x wind_x wind_y wind_z visc contact_soft regrid spare_ card_x card_y0 card_y1 card_z0 card_z1 '
        'card_slope')


class Params(ctypes.Structure):
    _fields_ = [('dt', ctypes.c_double), ('substeps', ctypes.c_int32),
            ('frames', ctypes.c_int32)] + [(k, ctypes.c_int32 if k in ('regrid', 'spare_') else ctypes.c_double)
            for k in FIELDS.split()]
lib = load('drape')
lib.drape.restype = ctypes.c_int
PD = ctypes.POINTER(ctypes.c_double)
PI = ctypes.POINTER(ctypes.c_int32)
d_ = lambda a: np.ascontiguousarray(a, np.float64)
i_ = lambda a: np.ascontiguousarray(a, np.int32)
pd = lambda a: a.ctypes.data_as(PD)
pi = lambda a: a.ctypes.data_as(PI)


class Coat:
    def __init__(s, h, seed=7, density=.62):
        M = cut.mesh(h, seed)
        s.h = h
        s.M = M
        s.uv, s.panel, s.part, s.names, s.edges = M['uv'], M['panel'], M['part'], M['names'], M['edges']
        s.tri = M['tri']
        s.n = M['n']
        s.crease = 14.
        s.face = s.part[s.tri]
        s.pn = np.array([s.names[i] for i in s.panel])
        uv = s.uv
        T = s.tri
        e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
        L = np.linalg.norm(uv[e[:, 0]] - uv[e[:, 1]], axis=1)
        a = np.sort(s.part[e], 1)
        key = a[:, 0].astype(np.int64) * s.n + a[:, 1]
        uq, inv = np.unique(key, return_inverse=True)
        rest = np.bincount(inv, L) / np.bincount(inv)
        s.edge = np.stack([uq // s.n, uq % s.n], 1).astype(np.int32)
        s.rest = rest
        s.flat = rest
        area = .5 * np.abs(np.cross(np.c_[uv[T[:, 1]] - uv[T[:, 0]], np.zeros(len(T))],
                np.c_[uv[T[:, 2]] - uv[T[:, 0]], np.zeros(len(T))])[:, 2])
        s.area = area
        s.mass = np.zeros(s.n)
        double = np.array([1.7 if n in ('collar', 'leaf') else 1. for n in s.names])[s.panel[T[:, 0]]]
        for i in range(3):
            np.add.at(s.mass, s.face[:, i], area * double * density / 3)

    def layer(s):
        """extra stiffness and weight where the cloth is doubled"""
        uv, pn = s.uv, s.pn
        k = np.zeros(len(uv))
        x, y = uv[:, 0], uv[:, 1]
        fl = pn == 'front_l'
        fr = pn == 'front_r'
        # placket
        k[fl & (x < .045)] = 1
        k[fr & (x > -.045)] = 1
        k[(pn == 'collar')] = 1.2
        k[pn == 'leaf'] = .9
        body = np.isin(pn, ['back', 'front_l', 'front_r'])
        k[body & (y > cut.LENGTH - .035)] = np.maximum(k[body & (y > cut.LENGTH - .035)], .8)
        sl = np.char.startswith(pn.astype(str), 'sleeve')
        k[sl & (y > cut.SLEEVE - .045)] = 1
        out = np.zeros(s.n)
        np.maximum.at(out, s.part, k)
        return out

    def hinges(s, B):
        F = s.face
        m = len(F)
        uv = s.uv
        T = s.tri
        rec = np.concatenate([np.c_[F[:, i], F[:, (i + 1) % 3], F[:, (i + 2) % 3], np.arange(m)] for i in range(3)])
        lo = np.minimum(rec[:, 0], rec[:, 1])
        hi = np.maximum(rec[:, 0], rec[:, 1])
        key = lo.astype(np.int64) * s.n + hi
        o = np.argsort(key, kind='stable')
        key = key[o]
        rec = rec[o]
        H = []
        tr = []
        st = np.flatnonzero(np.r_[True, key[1:] != key[:-1]])
        en = np.r_[st[1:], len(key)]
        for a, b in zip(st, en):
            if b - a == 2:
                prs = [(a, a + 1)]
            elif b - a == 3:
                prs = [(a, a + 1), (a, a + 2)]
            elif b - a > 3:
                prs = [(a, a + 1), (a + 1, a + 2)]
            else:
                continue
            for p, q in prs:
                r0, r1 = rec[p], rec[q]
                H.append((r0[0], r0[1], r0[2], r1[2]))
                tr.append((r0[3], r1[3]))
        H = np.array(H, np.int32)
        tr = np.array(tr)
        k = np.minimum(H[:, 0], H[:, 1]).astype(np.int64) * s.n + np.maximum(H[:, 0], H[:, 1])
        ek = s.edge[:, 0].astype(np.int64) * s.n + s.edge[:, 1]
        L = s.flat[np.searchsorted(ek, k)]
        A = s.area[tr].sum(1)
        lay = s.layer()
        f = 1 + 2.2 * np.minimum(lay[H[:, 0]], lay[H[:, 1]])
        # pressed and stitched
        p = s.part[s.edges[('collar', 'cfold')]]
        c = np.sort(np.stack([p[:-1], p[1:]], 1), 1)
        f[np.isin(k, c[:, 0].astype(np.int64) * s.n + c[:, 1])] *= s.crease
        return H, B * f * 3 * L ** 2 / A

    def near(s, rings=2):
        A = coo_matrix((np.ones(len(s.edge) * 2),
                (np.r_[s.edge[:, 0], s.edge[:, 1]], np.r_[s.edge[:, 1], s.edge[:, 0]])), (s.n, s.n)).tocsr()
        B = A.copy()
        for _ in range(rings - 1):
            B = B + B @ A
        B.sort_indices()
        return i_(B.indptr), i_(B.indices)

    def geodesic(s, src, offset=0.):
        uv = s.uv
        A = coo_matrix((np.r_[s.flat, s.flat], (np.r_[s.edge[:, 0], s.edge[:, 1]],
                np.r_[s.edge[:, 1], s.edge[:, 0]])), (s.n, s.n)).tocsr()
        return dijkstra(A, indices=src).min(0) + offset

    def transfer(s, other, x):
        """positions of another resolution of the same pattern at this one's particles"""
        out = np.zeros((s.n, 3))
        cnt = np.zeros(s.n)
        for k, name in enumerate(s.names):
            a = other.panel == k
            b = np.flatnonzero(s.panel == k)
            ia = np.flatnonzero(a)
            q = other.uv[ia]
            T = other.tri[other.panel[other.tri[:, 0]] == k]
            loc = np.full(len(other.uv), -1)
            loc[ia] = np.arange(len(ia))
            T = loc[T]
            p = q[T]
            X = x[other.part[ia]][T]
            cen = p.mean(1)
            tree = cKDTree(cen)
            _, cand = tree.query(s.uv[b], k=min(24, len(T)))
            best = np.full(len(b), -1e9)
            res = np.zeros((len(b), 3))
            for c in cand.T:
                A, Bp, C = p[c, 0], p[c, 1], p[c, 2]
                v0 = Bp - A
                v1 = C - A
                v2 = s.uv[b] - A
                den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
                w1 = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den
                w2 = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den
                w0 = 1 - w1 - w2
                m = np.minimum(np.minimum(w0, w1), w2)
                g = m > best
                best[g] = m[g]
                W = np.stack([w0, w1, w2], 1)
                W = np.clip(W, -.6, 1.6)
                res[g] = (X[c] * W[..., None]).sum(1)[g]
            np.add.at(out, s.part[b], res)
            np.add.at(cnt, s.part[b], 1)
        return out / cnt[:, None]


def run(c, x, v, H, k, ang, *, frames, substeps=20, thick, anchor, tv, tl, solid=None, solid_r=None, comply=2e-7,
        gravity=9.81, drag=1.2, damp=1.5, friction=.25, wall_friction=.3, yield_=9., creep=0., scale=None, push=9.,
        vmax=2.5, regrid=5, visc=.12, soft=.5, card=(0, 0, 0, 0, 0, 0), winv=None, wall=-.876, back=0.,
        wind=(0, 0, 0)):
    P = Params(1 / 60, substeps, frames, gravity, drag, damp, thick, friction, wall_friction, yield_, creep,
            wall - back, -.849 - back, .939, 1.0, -.872 - back, -.846 - back, 1.600, vmax, push, *wind, visc, soft,
            regrid, 0, *card)
    x = d_(x).copy()
    v = d_(v).copy()
    ang = d_(ang).copy()
    winv = d_(1 / c.mass if winv is None else winv)
    ns, nl = c.near()
    ge = c.order
    e = i_(c.edge[ge])
    r = d_(c.rest[ge])
    cp = d_(np.broadcast_to(comply, len(e)))
    s = d_(solid if solid is not None else np.zeros((0, 3)))
    sr = d_(solid_r if solid_r is not None else np.zeros(0))
    F = i_(c.face)
    scale = d_(np.ones(c.n) if scale is None else scale)
    H = i_(H)
    k = d_(k)
    tv = i_(tv)
    an = d_(anchor)
    tl = d_(tl)
    q = lib.drape(int(c.n), pd(x), pd(v), pd(winv), len(e), pi(e), pd(r), pd(cp), len(H), pi(H), pd(k), pd(ang),
            len(tv), pi(tv), pd(an), pd(tl), pi(ns), pi(nl), len(s), pd(s), pd(sr), len(F), pi(F), pd(scale),
            ctypes.byref(P))
    return x, v, ang, q


def body_frame(theta):
    # X (wearer's left), up, front
    f = np.array([np.cos(theta), 0, -np.sin(theta)])
    left = -np.array([np.sin(theta), 0, np.cos(theta)])
    return left, np.array([0, 1., 0]), f
