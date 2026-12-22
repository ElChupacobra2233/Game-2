"""Pattern of the slicker: flat panels in metres, seams, and one particle per sewn point."""
import numpy as np
from scipy.spatial import Delaunay, cKDTree


def bezier(*p, n=64):
    p = np.array(p, float)
    t = np.linspace(0, 1, n)[:, None]
    if len(p) == 3:
        return (1 - t) ** 2 * p[0] + 2 * t * (1 - t) * p[1] + t * t * p[2]
    return (1 - t) ** 3 * p[0] + 3 * t * (1 - t) ** 2 * p[1] + 3 * t * t * (1 - t) * p[2] + t ** 3 * p[3]


def line(a, b):
    return np.array([a, b], float)


def arc(c):
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    return d


def sample(c, n):
    """n segments, equally spaced along the curve"""
    d = arc(c)
    s = np.linspace(0, d[-1], n + 1)
    return np.stack([np.interp(s, d, c[:, i]) for i in range(2)], 1)


def flipx(c):
    return c * np.array([-1, 1.])

# ---- measurements ------------------------------------------------------------
NECK = .090
SHOULDER = .268
CHEST = .325
HEM = .362
LENGTH = .86
ARMPIT = .318
LAP = .040
SLEEVE = .69
BICEP = .238
WRIST = .158
CAP = .120
STAND = .034
LEAF = .104
POINT = .030
BOW = 1.6


def panels():
    P = {}
    N = (NECK, -.022)
    S = (SHOULDER, .030)
    U = (CHEST, ARMPIT)
    H = (HEM, LENGTH - .012)
    neck = bezier((0, 0), (.055, .0), N)
    shoulder = line(N, S)
    arm = bezier(S, (SHOULDER - .012, .16), (SHOULDER + .0, .26), U)
    side = bezier(U, (CHEST + .004, .48), H)
    hem = bezier((0, LENGTH), (.2, LENGTH + .002), H)
    P['back'] = [('neck_l', neck), ('shoulder_l', shoulder), ('arm_l', arm), ('side_l', side), ('hem_bl', hem[::-1]),
            ('hem_br', flipx(hem)), ('side_r', flipx(side)[::-1]), ('arm_r', flipx(arm)[::-1]),
            ('shoulder_r', flipx(shoulder)[::-1]), ('neck_r', flipx(neck)[::-1])]
    CF = (-LAP, .088)
    fneck = np.concatenate([bezier(N, (NECK - .004, .045), (.045, .086), (.0, .088)), [CF]])
    Hf = (HEM - .012, LENGTH - .012)
    farm = bezier(S, (SHOULDER - .022, .15), (SHOULDER - .008, .26), U)
    fside = bezier(U, (CHEST - .002, .48), Hf)
    fhem = bezier((-LAP, LENGTH + .012), (.15, LENGTH + .010), Hf)
    left = [('fneck_l', fneck), ('edge_l', line(CF, (-LAP, LENGTH + .012))), ('hem_fl', fhem),
            ('fside_l', fside[::-1]), ('farm_l', farm[::-1]), ('fshoulder_l', shoulder[::-1])]
    P['front_l'] = left
    P['front_r'] = [(k.replace('_l', '_r').replace('_fl', '_fr'), flipx(c)) for k, c in left]
    s = np.linspace(0, BICEP, 64)
    cap = np.stack([s, CAP * np.sin(np.pi * s / (2 * BICEP)) ** 2], 1)
    under = bezier((BICEP, CAP), (BICEP - .045, .34), (WRIST, SLEEVE))
    cuff = line((WRIST, SLEEVE), (0, SLEEVE))
    for k in 'lr':
        P['sleeve_' + k] = [('capf_' + k, cap), ('underf_' + k, under), ('cufff_' + k, cuff),
                ('cuffb_' + k, flipx(cuff)[::-1]), ('underb_' + k, flipx(under)[::-1]),
                ('capb_' + k, flipx(cap)[::-1])]
    ln = arc(neck)[-1]
    lf = arc(fneck)[-1]
    L = ln + lf
    # The collar: a stand sewn to the neckline, and a leaf that folds over it. The leaf is cut almost straight. Its
    # outer edge is hardly longer than the neckline, so on a hook it hangs close and does not spread like a cape.
    P['collar'] = [('cneckb_l', line((0, 0), (ln, 0))), ('cneckf_l', line((ln, 0), (L, 0))),
            ('cend_l', line((L, 0), (L, -STAND))), ('cfold', line((L, -STAND), (-L, -STAND))),
            ('cend_r', line((-L, -STAND), (-L, 0))), ('cneckf_r', line((-L, 0), (-ln, 0))),
            ('cneckb_r', line((-ln, 0), (0, 0)))]
    A = L / BOW
    r = lambda k, a: np.stack([k * np.sin(a), BOW - k * np.cos(a)], 1)
    # wider towards its points
    wide = lambda a: BOW + LEAF + POINT * np.clip((np.abs(a) / A - .35) / .65, 0, 1.05) ** 1.5
    tip = A - .05 * LEAF / (BOW + LEAF)
    a = np.linspace(tip, -tip, 161)
    P['leaf'] = [('lfold', r(BOW, np.linspace(-A, A, 121))),
            ('lend_l', np.concatenate([r(BOW, np.array([A])), r(wide(tip), np.array([tip]))])),
            ('lout', r(wide(a), a)),
            ('lend_r', np.concatenate([r(wide(tip), np.array([-tip])), r(BOW, np.array([-A]))]))]
    return P



# matching edges, listed with the direction in which their points agree
def seams():
    s = []
    for k in 'lr':
        fwd = k == 'l'
        s += [((('back', 'shoulder_' + k), fwd), (('front_' + k, 'fshoulder_' + k), False)),
                ((('back', 'side_' + k), fwd), (('front_' + k, 'fside_' + k), False)),
                ((('back', 'arm_' + k), fwd), (('sleeve_' + k, 'capb_' + k), False)),
                ((('front_' + k, 'farm_' + k), False), (('sleeve_' + k, 'capf_' + k), True)),
                ((('sleeve_' + k, 'underf_' + k), True), (('sleeve_' + k, 'underb_' + k), False))]
        s += [((('back', 'neck_' + k), fwd), (('collar', 'cneckb_' + k), fwd)),
                ((('front_' + k, 'fneck_' + k), True), (('collar', 'cneckf_' + k), fwd))]
    s += [((('collar', 'cfold'), False), (('leaf', 'lfold'), True))]
    return s


def inside(poly, q):
    x, y = q[:, 0], q[:, 1]
    c = np.zeros(len(q), bool)
    a = poly
    b = np.roll(poly, -1, 0)
    for (x0, y0), (x1, y1) in zip(a, b):
        hit = ((y0 > y) != (y1 > y))
        t = (x1 - x0) * (y - y0) / np.where(y1 != y0, y1 - y0, 1) + x0
        c ^= hit & (x < t)
    return c


def mesh(h, seed=7):
    """Triangulate every panel with matching points along its seams."""
    P = panels()
    r = np.random.default_rng(seed)
    count = {}

    def segs(pan, edge):
        return max(2, int(round(arc(dict(P[pan])[edge])[-1] / h)))
    for a, b in seams():
        n = max(segs(*a[0]), segs(*b[0]))
        for k in (a[0], b[0]):
            count[k] = max(n, count.get(k, 0))
    # edges used twice (neckline)
    for a, b in seams():
        n = max(count[a[0]], count[b[0]])
        count[a[0]] = count[b[0]] = n
    for a, b in seams():
        n = max(count[a[0]], count[b[0]])
        count[a[0]] = count[b[0]] = n
    uv = []
    pid = []
    tris = []
    edge_ids = {}
    names = list(P)
    base = 0
    for pi, (name, edges) in enumerate(P.items()):
        pts = []
        ids = {}
        for key, c in edges:
            n = count.get((name, key), max(2, int(round(arc(np.asarray(c))[-1] / h))))
            q = sample(np.asarray(c, float), n)
            start = len(pts)
            pts += list(q[:-1])
            ids[key] = list(range(start, start + n)) + [start + n]
        m = len(pts)
        for key in ids:
            ids[key] = [i % m for i in ids[key]]
        ring = np.array(pts)
        lo, hi = ring.min(0), ring.max(0)
        # jittered hexagonal filling, relaxed a little
        gx = np.arange(lo[0] - h, hi[0] + h, h)
        gy = np.arange(lo[1] - h, hi[1] + h, h * .866)
        X, Y = np.meshgrid(gx, gy)
        X = X + (np.arange(len(gy)) % 2)[:, None] * h * .5
        q = np.stack([X.ravel(), Y.ravel()], 1) + r.uniform(-.34, .34, (X.size, 2)) * h
        q = q[inside(ring, q)]
        d, _ = cKDTree(ring).query(q)
        q = q[d > .62 * h]
        for it in range(5):
            allp = np.concatenate([ring, q])
            T = Delaunay(allp).simplices
            cen = allp[T].mean(1)
            T = T[inside(ring, cen)]
            s = np.zeros_like(allp)
            k = np.zeros(len(allp))
            for i in range(3):
                for j in range(3):
                    if i != j:
                        np.add.at(s, T[:, i], allp[T[:, j]])
                        np.add.at(k, T[:, i], 1)
            new = s / np.maximum(k, 1)[:, None]
            q = q * .4 + new[len(ring):] * .6
        allp = np.concatenate([ring, q])
        T = Delaunay(allp).simplices
        T = T[inside(ring, allp[T].mean(1))]
        e1 = allp[T[:, 1]] - allp[T[:, 0]]
        e2 = allp[T[:, 2]] - allp[T[:, 0]]
        cr = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        T = T[np.abs(cr) > 1e-9]
        cr = cr[np.abs(cr) > 1e-9]
        T[cr < 0] = T[cr < 0][:,::-1]
        # every face looks outwards
        if name in ('front_l', 'front_r', 'sleeve_r'):
            T = T[:,::-1]
        uv.append(allp)
        pid.append(np.full(len(allp), pi))
        tris.append(T + base)
        for key in ids:
            edge_ids[(name, key)] = np.array(ids[key]) + base
        base += len(allp)
    uv = np.concatenate(uv)
    pid = np.concatenate(pid)
    tris = np.concatenate(tris)
    # weld the seams
    parent = np.arange(len(uv))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def join(a, b):
        for i, j in zip(a, b):
            i, j = find(i), find(j)
            if i != j:
                parent[max(i, j)] = min(i, j)
    for (a, fa), (b, fb) in seams():
        x, y = edge_ids[a], edge_ids[b]
        join(x if fa else x[::-1], y if fb else y[::-1])
    root = np.array([find(i) for i in range(len(uv))])
    _, part = np.unique(root, return_inverse=True)
    return dict(uv=uv, panel=pid, tri=tris, part=part, names=names, edges=edge_ids, n=part.max() + 1)
