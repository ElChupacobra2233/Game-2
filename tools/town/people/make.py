"""Puts everybody together and writes game/town/people/*.glb.

    python tools/town/people/make.py [name ...]
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / 'storm/figure')]
import flesh
import bodies
import cast
import clothes
import hang
from bodies import PEOPLE, cones, joints, laid, unit
from finish import Part, join, rim, slab, thinned, write
from flesh import ball, blend, carve, chain, cone

NAVY, GRAY = (.62, .64, .70), (.98, .98, .98)


def shape(dist, lo, hi, step, share, tint=1., keep=None, uv=None, most=900):
    """a part that is a distance. share, most: of its triangles that are left"""
    v, f, _ = flesh.skin(dist, lo, hi, step)
    if keep is not None:
        f = f[keep(v[f].mean(1))]
        use, inv = np.unique(f, return_inverse=True)
        v, f = v[use], inv.reshape(-1, 3)
    if min(share, most / len(f)) < 1:
        v, f = flesh.fewer(v, f, min(share, most / len(f)))
    n = flesh.normal(dist, v, step * .4)
    return Part(v, f, n, round_uv(v, n) if uv is None else uv(v), tint)


def round_uv(v, n):
    """metres round and down a thing that has no pattern. Good for what is fuzzy"""
    c = v.mean(0)
    d = v - c
    a = np.arctan2(d[:, 0], d[:, 2])
    r = np.median(np.hypot(d[:, 0], d[:, 2]))
    return np.stack([a * r, -d[:, 1]], 1)


def rounded(d, corner):
    """a blanket whose four corners are cut round: what lay outside is drawn in to the arc"""
    from scipy.interpolate import LinearNDInterpolator
    u = d['uv']
    a = np.abs(u).max(0) - corner
    q = np.maximum(np.abs(u) - a, 0)
    r = np.linalg.norm(q, axis=1)
    out = (q > 0).all(1) & (r > corner)
    v = u.copy()
    v[out] = np.sign(u[out]) * (a + q[out] * (corner / r[out])[:, None])
    x = d['x'].copy()
    x[out] = LinearNDInterpolator(u, d['x'])(v[out])
    x = np.where(np.isfinite(x), x, d['x'])
    f = d['f'][~out[d['f']].all(1)]
    return dict(d, x=x, uv=v, f=f)


def cloth(d, target, tint=1., hem=.0025, pick=None, yarn=1.):
    """a hung piece with fewer faces and rolled hems. yarn: how light the hems are against the piece"""
    f = d['f']
    if pick is not None:
        f = f[pick(d['x'][f].mean(1))]
    x = d['x']
    g = np.cross(x[f[:, 1]] - x[f[:, 0]], x[f[:, 2]] - x[f[:, 0]])
    if (g * (x[f].mean(1) - x.mean(0) + [0, .25, 0])).sum() < 0:           # the side that lies outward is the front
        f = f[:, ::-1]
    q = thinned(x, d['uv'], f, target)
    q.edge = np.abs(d['uv']).max(0) - np.abs(q.uv)
    q.tint[:] = tint
    if not hem:
        return q
    round_ = rim(q, hem, 4)
    for r in round_:
        r.tint = r.tint * yarn
    return join(q, *round_)


def welded(d, target, tint=1., hem=.002, pick=None, seen=None):
    """a sewn garment. The seams share their points while it is thinned, so nothing opens.
    seen: which open edges get a rolled hem, asked with the middle of the edge"""
    import importlib
    from finish import storm
    from glb import normals
    from sew import d_, i_, pd, pi
    part, x, uv, f = d['part'], d['x'], d['uv'], d['f']
    if pick is not None:
        f = f[pick(x[f].mean(1))]
    k = part.max() + 1
    q = np.zeros((k, 3)); q[part] = x
    n = normals(q, part[f])
    names, panel = np.unique(d['panel'], return_inverse=True)
    out = np.zeros((len(f), 3), np.int32)
    a, b, p, m, c, t = d_(uv), i_(part), i_(panel), d_(n[part]), d_(q), i_(f)
    m_ = storm.thinner().thin(len(a), pd(a), pi(b), pi(p), pd(m), k, pd(c), len(t), pi(t), target, .012, 1e9, pi(out))
    f = out[:m_].astype(int)
    use, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 3)
    g = Part(x[use], f, n[part][use], uv[use], tint)
    if not hem:
        return g
    # open edges of the sewn thing, not of its panels
    same = part[use]
    to = {}
    first = np.array([to.setdefault(s, i) for i, s in enumerate(same)])
    from finish import borders
    rows = borders(first[f])
    if seen is not None:
        rows = [r for r in rows if seen(g.p[r].mean(0))]
    return join(g, *(rim(g, hem, 4, rows=rows) if rows else []))


# Ora -----------------------------------------------------------------------------

def curls(b, p, seed=4, full=.021, count=260, low=.55):
    """a head of set gray hair, as it stands off the skull. Seen from behind"""
    j, f = joints(b, p)
    m, at, h = f['head'], j['atlas'], b.head
    rng = np.random.default_rng(seed)
    from finish import around
    d = around(count * 2)
    d = unit(d + rng.normal(0, .035, d.shape))
    # bare where the face and the neck are
    d = d[(d[:, 1] > -.62) & ~((d[:, 2] > .50) & (d[:, 1] < .35)) & ~((d[:, 1] < -.25) & (d[:, 2] > .0))]
    skull = np.array([.074, .092, .092]) + full * .72
    mid = np.array([0, .082, .000])
    c = mid + d * skull * rng.uniform(.95, 1.06, (len(d), 1))
    r = rng.uniform(.0125, .0195, len(d))
    from scipy.spatial import cKDTree
    tree = cKDTree(c)

    def dist(q):
        q = (np.asarray(q) - at) @ m / h
        e = ball(q, mid, skull - .010)
        e = blend(e, ball(q, (0, .018, -.040), (.060, .055, .052)), .03)
        s = q.shape[:-1]
        w, i = tree.query(q.reshape(-1, 3), k=3)
        bump = (w - r[i]).min(1).reshape(s)
        return blend(e, bump, .006) * h
    R = .16 * h
    c0 = at + m @ mid * h
    return dist, c0 - R, c0 + R


def neck_and_face(b, p, more=.0):
    """what is between collar and hair, without a face"""
    j, f = joints(b, p)
    m, at, h, k = f['head'], j['atlas'], b.head, b.k

    def dist(q):
        g = (np.asarray(q) - at) @ m / h
        e = ball(g, (0, .078, .004), (.072 + more, .088 + more, .088 + more))
        e = blend(e, ball(g, (0, .010, .050), (.050, .058, .046)), .030)
        return blend(e * h, cone(q, j['nape'] - [0, .03, 0], at + m @ np.array([0, .02, .01]), .056 * k * b.neck, .050 * k * b.neck), .030)
    c = (at + j['nape']) * .5
    return dist, np.minimum(at, j['nape']) - [.13, .06, .15], np.maximum(at, j['nape']) + [.13, .20, .16]


def feet(b, p, shoe='slipper', legs=True):
    """legs in stockings and what is on the feet"""
    j, _ = joints(b, p)
    k, out = b.k, []
    for s, side in ((1, 'l'), (-1, 'r')):
        a, c = j['knee_' + side], j['ankle_' + side]
        way = unit(np.asarray(p['toe_' + side], float) * [1, 0, 1]); left = np.cross([0, 1., 0], way)
        r = k * b.limbs
        if legs:
            calf = a + (c - a) * .34 - way * .012
            leg = lambda q: blend(chain(q, [a, calf, a + (c - a) * .78, c, c - [0, .03, 0]], [.052 * r, .056 * r, .041 * r, .040 * r, .038 * r], .02), ball(q, c + way * .01 - [0, .02, 0], (.044 * r, .040, .050)), .02)
            v = shape(leg, np.minimum(a, c) - [.10, .07, .10], np.maximum(a, c) + [.10, .02, .10], .012, .55)
            out.append(('Legs', 'weave', v))
        g = c * [1, 0, 1]
        size = k * 1.0

        def slip(q, grow=0.):
            u = np.stack([(q - g) @ left, q[..., 1], (q - g) @ way], -1) / size
            sole = np.maximum(np.maximum(ball(u, (0, .012, .045), (.047, 9., .138)), u[..., 1] - .016), .000 - u[..., 1])
            e = blend(ball(u, (0, .030, .090), (.045 + grow, .038 + grow, .082 + grow)), ball(u, (0, .024, .020), (.041 + grow, .034 + grow, .100)), .02)
            e = blend(e, ball(u, (0, .030, -.050), (.037 + grow, .030 + grow, .040)), .02)
            return np.maximum(blend(e, sole, .010), -u[..., 1]) * size
        lo, hi = np.minimum(g - way * .13, g + way * .19) - [.08, .01, .08], np.maximum(g - way * .13, g + way * .19) + [.08, .11, .08]
        q = shape(slip, lo * [1, 0, 1] + [0, -.012, 0], hi, .0085, .5)
        out.append(('Slipper_' + side, 'felt', q))
    return out


def pocket(b, p, side, tint):
    """a fist in a knitted patch pocket: a flat bag on the belly that is cut off straight where the sleeve goes in"""
    j, f = joints(b, p)
    w = j['wrist_' + side]
    out = unit((w - j['loin']) * [1, 0, 1])
    up = unit(np.array([0, 1., 0]) - out * out[1]); across = np.cross(up, out)
    c = w - up * .062 - out * .012
    fist = c + up * .012 + out * .004

    def d(q):
        u = np.stack([(q - c) @ across, (q - c) @ up, (q - c) @ out], -1)
        h = np.abs(u) - [.066, .070, .020]
        slab_ = np.linalg.norm(np.maximum(h, 0), axis=-1) + np.minimum(h.max(-1), 0) - .012
        e = blend(slab_, ball(q, fist, (.046, .046, .046)), .045)
        return np.maximum(e, u[..., 1] - .072)
    return shape(d, c - .14, c + .14, .0095, .35, tint)


def bodice(b, p, tint, low=1.0):
    """the dress in the neck of a cardigan"""
    rows = cones(b, p, pad=.008, hands=False, shoes=False)[0]
    j, _ = joints(b, p)
    rows = [r for r in rows if min(r[1], r[4]) > low - .12 and abs((r[0] + r[3]) / 2) < .15 and max(r[1], r[4]) < j['atlas'][1] - .02]

    def d(q):
        e = None
        for r in rows:
            g = cone(q, r[:3], r[3:6], r[6], r[7])
            e = g if e is None else blend(e, g, .03)
        return e
    mid = j['nape']
    return shape(d, mid - [.26, .40, .28], mid + [.26, .10, .30], .016, .45, tint, keep=lambda c: (c[:, 2] > mid[2] - .02) & (c[:, 1] > low) & (np.abs(c[:, 0]) < .135))


def ora():
    b, p = cast.ora_stands()
    s = clothes.worn('ora', 'ora_stands', 'skirt', cut=(('hem', .33),), B=1.6e-5)
    c = clothes.worn('ora', 'ora_stands', 'knitted', pad=.020)
    # the dress stays inside the cardigan
    x = s['x'].copy()
    mid = joints(b, p)[0]['pelvis']
    k = 1 - .10 * np.clip((x[:, 1:2] - .56) / .20, 0, 1)
    x[:, [0, 2]] = mid[[0, 2]] + (x[:, [0, 2]] - mid[[0, 2]]) * k
    s['x'] = x
    d, lo, hi = curls(b, p)
    wool = (.80, .78, .84)
    things = [('Dress', 'weave', join(welded(s, 1000, (.42, .40, .46), pick=lambda q: q[:, 1] < .80), bodice(b, p, (.42, .40, .46)))),
              ('Cardigan', 'knit', join(welded(c, 3300, wool), pocket(b, p, 'l', wool), pocket(b, p, 'r', wool))),
              ('Hair', 'curl', shape(d, lo, hi, .0080, .5, (.74, .74, .73), most=2400))]
    d, lo, hi = neck_and_face(b, p)
    things.append(('Neck', 'skin', shape(d, lo, hi, .016, .5, (.52, .43, .38))))
    for n, stuff, q in feet(b, p):
        if n == 'Legs':
            q.tint[:] = (.50, .43, .38)
            things.append((n, stuff, q))
    j, _ = joints(b, p)
    for side, way in (('l', (.42, 0, 1.)), ('r', (-.34, 0, 1.))):
        things.append(('Slipper_' + side, 'felt', shoe(j['ankle_' + side] * [1, 0, 1], way, 1.02, (.46, .34, .40), wide=1.16, high=1.05)))
    things.append(('Contact', 'contact', contact([t[2] for t in things])))
    done('outline_ora', things)


def alice():
    """what comes down a stair: a nightgown to the middle of the shin, two thin ankles, a pair of slippers"""
    b, p = cast.alice_steps()
    s = clothes.worn('alice', 'alice_steps', 'skirt', cut=(('hem', .235), ('flare', 1.22), ('top', .10), ('density', .13), ('wide', 1.62), ('full', 1.5), ('waves', 11)), B=5e-6, sizes=(.022, .0105))
    q = welded(s, 5200, (.66, .65, .62), .0022)
    q.breath = np.clip((.62 - q.p[:, 1]) / .4, 0, 1)[:, None] * np.array([.0010, 0, .0016])
    things = [('Gown', 'cotton', q)]
    j, _ = joints(b, p)
    for n, stuff, q in feet(b, p):
        if n == 'Legs':
            # Old skin: veins, and red where the slipper rubs.
            a = np.sin(q.p[:, 0] * 160 + 3 * np.sin(q.p[:, 1] * 38)) * np.sin(q.p[:, 1] * 31 + q.p[:, 2] * 90)
            low = np.clip((.105 - q.p[:, 1]) / .05, 0, 1)
            q.tint = np.array([.53, .43, .385]) * (1 - .10 * np.clip(a, 0, 1)[:, None] * [1.4, 1., .5]) * (1 - low[:, None] * [.04, .22, .20])
            things.append((n + '_' + str(len(things)), 'skin', q))
    for side in 'lr':
        way = np.asarray(p['toe_' + side], float)
        things.append(('Slipper_' + side, 'felt', shoe(j['ankle_' + side] * [1, 0, 1], way, .90, (.42, .20, .22), wide=1.10, high=1.02, step=.0070, most=1100)))
    things.append(('Contact', 'contact', contact([t[2] for t in things])))
    done('hem_alice', things)


def done(name, things, ground=None):
    print({n[0]: len(n[2].f) for n in things}, sum(len(n[2].f) for n in things))
    write(name, things, ground=slab((0, -.05, 0), (.8, .05, .8)) if ground is None else ground)


# Heads from behind ----------------------------------------------------------------

def split_seam(q, period):
    """corners of faces that run over the place where u starts again get points of their own"""
    u = q.uv[q.f][..., 0]
    over = np.ptp(u, axis=1) > period / 2
    f, more, k = q.f.copy(), [], len(q.p)
    for i in np.flatnonzero(over):
        for c in range(3):
            if u[i, c] < 0:
                more.append(f[i, c]); f[i, c] = k + len(more) - 1
    if not more:
        return q
    more = np.array(more)
    uv = np.r_[q.uv, q.uv[more] + [period, 0]]
    return Part(np.r_[q.p, q.p[more]], f, np.r_[q.n, q.n[more]], uv, np.r_[q.tint, q.tint[more]])


def crop(b, p, tint, full=.012, shag=.0032, seed=3, low=0., step=.0056, share=.32, most=2200, bald=None):
    """short hair that falls from the crown, as a skin of locks. low: how much farther it grows down at the nape,
    bald: how high over the ears it still grows"""
    j, f = joints(b, p)
    m, at, h = f['head'], j['atlas'], b.head
    mid, skull = np.array([0, .080, .002]), np.array([.073, .087, .092])
    C = unit(np.array([.16, .88, -.46])); E1 = unit(np.cross(C, [0, 0, 1.])); E2 = np.cross(C, E1)
    ph = np.random.default_rng(seed).uniform(0, 6.28, (6, 3))

    def strands(q):
        d = unit(q - mid)
        return np.arctan2(d @ E1, d @ E2), np.arccos(np.clip(d @ C, -1, 1))

    def locks(way, along):
        w = way + .22 * along + .10 * np.sin(3.1 * along + 1.3 * np.sin(2 * way)) + .05 * np.sin(5 * along + 5 * way)
        return sum(a * np.sin(k * w + i[0] + 1.1 * np.sin(3 * w + i[1]) + .9 * np.sin(4.3 * along + i[2])) for (k, a), i in zip(((5, .34), (9, .42), (16, .46), (27, .40), (45, .26)), ph))

    def edge(q, wild):
        x, y, z = np.abs(q[..., 0]), q[..., 1], q[..., 2]
        back = np.minimum(y + .022 + low - .30 * np.maximum(x - .03, 0), .018 - z)
        side = np.minimum(y - .074 + low, .058 - z)
        e = np.maximum(np.maximum(back, side), np.minimum(y - .135, .086 - z)) + wild
        return e if bald is None else np.minimum(e, bald - y + .030 * np.clip(-z / .09, 0, 1) + 1.5 * wild)

    def dist(v):
        q = (np.asarray(v) - at) @ m / h
        way, along = strands(q)
        l = locks(way, along)
        e = edge(q, .005 * l)
        d = blend(ball(q, mid, skull), ball(q, (0, .012, -.034), (.054, .052, .044)), .03)
        lift = np.where(e > 0, full * (1 - np.exp(-np.maximum(e, 0) / .013)), 1.6 * np.maximum(e, -.02))
        near = np.clip(along / .5, .25, 1)
        return (d - lift - shag * l * np.clip(e / .016, 0, 1) * near) * h
    S = .16 / (2 * np.pi) * 3

    def uv(v):
        way, along = strands((v - at) @ m / h)
        return np.stack([way * S, along * .10], 1)
    c = at + m @ mid * h
    q = shape(dist, c - .15 * h, c + .15 * h, step, share, tint, uv=uv, most=most)
    return split_seam(q, .48)


def ears(b, p):
    j, f = joints(b, p)
    m, at, h = f['head'], j['atlas'], b.head

    def d(v):
        q = (np.asarray(v) - at) @ m / h
        e = None
        for s in (1, -1):
            g = carve(ball(q, (s * .080, .058, -.006), (.010, .031, .018)), ball(q, (s * .090, .060, .000), (.009, .020, .011)), .004)
            e = g if e is None else np.minimum(e, g)
        return e * h
    return d


def head_of(b, p, skin, hair, **kw):
    """[head, hair], without a face"""
    d, lo, hi = neck_and_face(b, p)
    e = ears(b, p)
    return [('Head', 'skin', shape(lambda q: blend(d(q), e(q), .006), lo, hi, .0085, .45, skin)), ('Hair', 'hair', crop(b, p, hair, **kw))]


def collar(b, p, tint, high=.040, out=.013):
    """the band and the flap of a shirt round the neck"""
    j, f = joints(b, p)
    a = j['nape'] - [0, .02, 0]; c = j['atlas'] + f['head'] @ np.array([0, .005, .008])
    d_ = unit(c - a)
    r = .054 * b.k * b.neck + out

    def d(q):
        t = (q - a) @ d_
        g = np.linalg.norm(q - a - t[..., None] * d_, axis=-1)
        R = r + .10 * np.maximum(0, .035 - t) + .006 * np.sin(6 * np.arctan2(q[..., 0] - a[0], q[..., 2] - a[2]))
        return np.maximum(np.abs(g - R) - .0035, np.abs(t - .5 * high - .012) - .5 * high)
    return shape(d, np.minimum(a, c) - .16, np.maximum(a, c) + .16, .008, .45, tint)


def upcollar(b, p, tint, high=.088, out=.030, open_=48., seed=2, sink=.030):
    """the collar of a coat, turned up: a strip round the neck that stands away from it"""
    j, f = joints(b, p)
    a = j['nape'] + f['neck'] @ np.array([0, -sink, .022]) * b.k
    m = f['neck']
    r = .060 * b.k * b.neck + out
    rows, cols = 5, 30
    t = np.linspace(0, 1, rows)[:, None]
    w = np.radians(np.linspace(-180 + open_, 180 - open_, cols))[None]
    rng = np.random.default_rng(seed)
    q = rng.uniform(0, 6.28, 4)
    R = r * (1.06 - .10 * np.sin(np.pi * t * .8)) + .016 * t ** 2 + t * (.007 * np.sin(3 * w + q[0]) + .005 * np.sin(7 * w + q[1])) + .012 * t * np.abs(w / np.pi) ** 3
    H = high * t * (1 - .16 * np.abs(w / np.pi) ** 2.5) + t * .006 * np.sin(4 * w + q[2])
    x = np.stack([R * 1.14 * np.sin(w), np.broadcast_to(H, R.shape), -R * np.cos(w)], -1) @ m.T + a
    from model import strip
    v, g = strip(x)
    uv = np.stack([(w * r + 0 * t).ravel(), (0 * w + t * high).ravel()], 1)
    n = unit(np.stack([np.sin(w) + 0 * t, 0 * w + 0 * t, -np.cos(w) + 0 * t], -1).reshape(-1, 3) @ m.T)
    from model import outward
    from glb import normals
    g = outward(v, g, n)
    outer = Part(v, g, normals(v, g), uv, tint)
    inner = Part(v - outer.n * .004, g[:, ::-1], -outer.n, uv, np.asarray(tint) * .8)
    return join(outer, inner, *rim(outer, .0032, 5))


def laid_on(v, d, gap):
    """points moved out of a garment until they are so far above it"""
    from glb import normals
    from scipy.spatial import cKDTree
    k = d['part'].max() + 1
    q = np.zeros((k, 3)); q[d['part']] = d['x']
    n = normals(q, d['part'][d['f']])
    t = cKDTree(q)
    for _ in range(3):
        far, i = t.query(v, 6)
        w = 1 / (far + 1e-4) ** 2; w /= w.sum(1, keepdims=True)
        c, m = (q[i] * w[..., None]).sum(1), unit((n[i] * w[..., None]).sum(1))
        up = ((v - c) * m).sum(1)
        v = v + m * (np.maximum(gap - up, 0) * np.clip((.045 - far[:, 0]) / .02, 0, 1))[:, None]
    return v


def fold_collar(top, m, r, tint, high=.044, flare=.026, open_=42., seed=1, over=None):
    """the fall of a shirt collar round a neck. top: its middle where it turns over, m: the frame of the neck, r: there.
    over: a garment it is turned out over"""
    from glb import normals
    from model import outward, strip
    rows, cols = 6, 28
    t = np.linspace(0, 1, rows)[:, None]
    w = np.radians(np.linspace(-180 + open_, 180 - open_, cols))[None]
    q = np.random.default_rng(seed).uniform(0, 6.28, 3)
    R = r + flare * t ** .8 + t * .0022 * np.sin(3 * w + q[0]) + .010 * t * np.abs(w / np.pi) ** 3
    H = -high * t * (1 + .55 * np.abs(w / np.pi) ** 4) + .0030 * np.sin(2 * w + q[1]) + .006 * np.cos(np.pi * t * .5) * 0
    x = np.stack([R * 1.10 * np.sin(w), H, -R * np.cos(w)], -1) @ m.T + top
    if over is not None:
        x = laid_on(x.reshape(-1, 3), over, np.repeat(.0045 + .0035 * np.sin(np.pi * t[:, 0]), cols)).reshape(x.shape)
    v, g = strip(x)
    out = np.stack([np.sin(w) + 0 * t, .4 + 0 * w + 0 * t, -np.cos(w) + 0 * t], -1).reshape(-1, 3) @ m.T
    g = outward(v, g, out)
    uv = np.stack([(w * r + 0 * t).ravel(), (0 * w + t * high).ravel()], 1)
    a = Part(v, g, normals(v, g), uv, tint)
    return join(a, Part(v - a.n * .003, g[:, ::-1], -a.n, uv, np.asarray(tint) * .8), *rim(a, .0026, 5))


def torso(b, p, tint, low=.12, pad=.010):
    """shirt or pyjamas as far as a blanket or a coat leaves them open"""
    rows = cones(b, p, pad=pad, hands=False, shoes=False)[0]
    j, f = joints(b, p)
    up = f['ribs'][:, 1]
    top = j['atlas']
    rows = [r for r in rows if min(np.linalg.norm(r[:3] - j['nape']), np.linalg.norm(r[3:6] - j['nape'])) < .24 * b.k and ((r[:3] + r[3:6]) / 2 - top) @ up < -.02]

    def d(q):
        e = None
        for r in rows:
            g = cone(q, r[:3], r[3:6], r[6], r[7])
            e = g if e is None else blend(e, g, .035)
        return e + .0022 * np.sin(q[..., 0] * 95 + 9 * np.sin(q[..., 1] * 23)) * np.sin(q[..., 1] * 41 + 3)
    c = j['nape']
    return shape(d, c - .30 * b.k, c + .30 * b.k, .0135, .4, tint, keep=lambda v: (v - c) @ up > -low)


def shoe(g, way, size=1., tint=(.2, .2, .2), wide=1., high=1., shaft=None, tread=0., step=.0085, share=.45, sole=None, most=560):
    """soft and shut. g: under the ankle on the ground, way: where the toes point, tread: how deep the sole is cut"""
    way = unit(np.asarray(way, float) * [1, 0, 1]); left = np.cross([0, 1., 0], way)
    g = np.asarray(g, float)

    def d(q):
        u = np.stack([(q - g) @ left, q[..., 1] - g[1], (q - g) @ way], -1) / size
        x = u / [wide, 1, 1]
        under = u[..., 1] - .0005
        if tread:
            bars = np.clip(np.sin(u[..., 2] * 2 * np.pi / .0155 + 2.2 * np.cos(u[..., 0] * 34)) * 2.5, -1, 1) * .5 + .5
            waist = np.exp(-((u[..., 2] - .018) / .016) ** 2)       # nothing is cut under the arch
            under = u[..., 1] - .0005 - tread * bars * (1 - waist) - .006 * waist
        flat = np.minimum(ball(x, (0, .012, .088), (.049, 9., .098)), ball(x, (0, .012, -.012), (.037, 9., .072)))
        base = np.maximum(np.maximum(flat, u[..., 1] - .017), -under)
        e = blend(ball(x, (0, .022, .100), (.045, .040 * high, .082)), ball(x, (0, .030, .020), (.038, .045 * high, .085)), .025)
        e = blend(e, ball(x, (0, .032, -.045), (.034, .040 * high, .037)), .02)
        if shaft:
            e = blend(e, cone(u, (0, .04, -.018), (0, shaft, -.022), .044, .050), .03)
        return np.maximum(blend(e, base, .006), -under) * size
    r = .20 * size + (shaft or 0) * .2
    lo, hi = g - [r, .012, r], g + [r, max(.12, (shaft or 0) + .06) * size, r]
    q = shape(d, lo, hi, step, share, tint, most=most)
    if sole is not None:
        k = np.clip((.020 * size - (q.p[:, 1] - g[1])) / (.006 * size), 0, 1)[:, None]
        q.tint = q.tint * (1 - k) + np.asarray(sole) * k
    return q


def contact(parts, y=0., grow=.24, cell=.06):
    """what a figure keeps from the ground under it: a net whose corners know how open they lie"""
    from scipy.spatial import cKDTree
    q = np.concatenate([s.p[s.p[:, 1] < y + .45] for s in parts])
    lo, hi = q[:, [0, 2]].min(0) - grow, q[:, [0, 2]].max(0) + grow
    cell = max(cell, np.sqrt(np.prod(hi - lo) / 420))
    nx, nz = (np.ceil((hi - lo) / cell).astype(int) + 1)
    X, Z = np.meshgrid(np.linspace(lo[0], hi[0], nx), np.linspace(lo[1], hi[1], nz), indexing='ij')
    p = np.stack([X.ravel(), np.full(X.size, y + .004), Z.ravel()], 1)
    far = cKDTree(q[:, [0, 2]]).query(p[:, [0, 2]])[0]
    fade = np.clip(1.15 - far / grow, 0, 1) ** 1.5
    g = np.arange(X.size).reshape(nx, nz)
    a, b, c, d = g[:-1, :-1].ravel(), g[1:, :-1].ravel(), g[1:, 1:].ravel(), g[:-1, 1:].ravel()
    f = np.r_[np.stack([a, c, b], 1), np.stack([a, d, c], 1)]
    f = f[fade[f].max(1) > .01]
    use, inv = np.unique(f, return_inverse=True)
    p, fade, f = p[use], fade[use], inv.reshape(-1, 3)
    return Part(p, f, np.tile([0, 1., 0], (len(p), 1)), p[:, [0, 2]], np.repeat(fade[:, None], 3, 1))


# Asleep ----------------------------------------------------------------------------

def beneath(q, d, gap=.008, most=.05):
    """a pillow stays under the blanket that lies on it: what comes through from below is pressed down"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, d['x'][d['f']].astype('f4'))
    o = q.p.copy(); o[:, 1] = 2.
    r = s.run(o.astype('f4'), np.tile([0, -1., 0], (len(o), 1)).astype('f4'), output=1)
    top = np.where(r['primID'] >= 0, 2. - r['tfar'], np.inf)
    low = (q.p[:, 1] > top - gap) & (q.p[:, 1] < top + most)
    print('pressed under the blanket', int(low.sum()), 'of', len(low))
    q.p = q.p.copy(); q.p[low, 1] = top[low] - gap
    return q


def asleep(who, bed, name=None, skin=(.52, .40, .34), hair=(.62, .61, .58), shirt=(.46, .50, .58), blanket=7600, drape={}, **kw):
    b, p = cast.lies(who)
    d = hang.asleep(who, bed, **drape)
    lift = float(d['lift'])
    case = d['case'].item() if isinstance(d['case'], np.ndarray) else d['case']
    lay = lambda q: q.turned(bodies.LAID, (0, lift, 0))
    wool = cloth(d, blanket, .98, .0032)
    # the breath goes in over the ribs
    j, f = joints(b, p)
    r = (j['ribs'] + f['ribs'] @ np.array([-.10, .04, 0]) * b.k) @ bodies.LAID.T + [0, lift, 0]
    w = np.exp(-(((wool.p - r) / [.26, .40, .24]) ** 2).sum(1))[:, None]
    wool.breath = w * np.array([0, .0075, -.0035]) * b.k
    case = beneath(cloth(case, 1000, (.60, .585, .55), .002), d)
    things = [('Blanket', 'wool', wool), ('Pillow', 'weave', case)]
    for n, stuff, q in head_of(b, p, skin, hair, **kw):
        things.append((n, stuff, lay(q)))
    e = lay(Part(np.array([j['atlas'] + f['head'] @ np.array([-.078, .050, -.030]) * b.head] * 3), [[0, 1, 2]], np.eye(3)))
    print('behind the upper ear', e.p[0].round(3))
    things += [('Collar', 'weave', lay(collar(b, p, shirt))), ('Shirt', 'weave', lay(torso(b, p, shirt)))]
    E = hang.BEDS[bed]
    m = lambda a: (a[0] + a[1]) / 2
    done(name or 'lying_' + who, things, slab((m(E['x']), -.15, m(E['z'])), ((E['x'][1] - E['x'][0]) / 2, .15, (E['z'][1] - E['z'][0]) / 2)))


def amos():
    """his blanket lies over the arm of the woman beside him"""
    asleep('amos', 'motel', drape=dict(beside=clothes.her_arm_at()))


# Beside the cots of the station there is a hand's width, so that a pillowcase can hang down there
hang.BEDS['cot'] = dict(hang.BEDS['cot'], wall=.52)

# his is laid double: 1.08 by 1.50, tucked in along his back
OWENS = dict(wide=1.12, long=1.42, up=.15, B=1.5e-4, slack=.03, tuck=.055, soft=.010, layer=.010, seed=3)


def owen():
    asleep('owen', 'cot', hair=(.52, .41, .31), shirt=(.62, .40, .33), skin=(.56, .43, .37), full=.021, shag=.0068, low=.010, seed=8, drape=OWENS)


def old_two(who):
    """Sol and Ora on a cot of the station, where the light is better than on the bench of the truck"""
    if who == 'sol':
        asleep('sol', 'cot', hair=(.74, .73, .70), shirt=(.40, .42, .44), skin=(.50, .39, .33), full=.0085, shag=.0024, low=.004, seed=5, bald=.118, drape=dict(up=.23, seed=6))
    else:
        asleep('ora', 'cot', hair=(.74, .74, .73), shirt=(.42, .40, .46), skin=(.50, .38, .32), full=.026, shag=.0070, low=.012, seed=4, drape=dict(up=.24, seed=9))


# Sitting under a blanket -----------------------------------------------------------------

LEGS = dict(owen=((.17, .19, .24), (.30, .12, .10)), alice=((.36, .35, .37), (.42, .22, .22)), ora=((.33, .29, .27), (.24, .21, .24)),
            sol=((.17, .18, .21), (.13, .11, .10)), dell=((.19, .21, .27), (.17, .13, .10)), lyle=((.25, .24, .21), (.16, .13, .11)))
LEANT = ('sol', 'dell', 'lyle')         # wrapped first, then against the back of the bench


def trouser_leg(k, e, r0, r1, tint, seed, most=460, big=1.):
    """what one sees of a trouser leg under a blanket: knee to ankle, wide, with the folds that lie on a shoe"""
    k, e = np.asarray(k, float), np.asarray(e, float)
    ax = unit(e - k); l = np.linalg.norm(e - k)
    q0 = np.random.default_rng(seed).uniform(0, 6.28, 4)

    def dist(q):
        v = q - k
        s = np.clip(v @ ax / l, 0, 1)
        d = cone(q, k, e + ax * .012, r0, r1)
        a = np.arctan2(v[..., 0], v[..., 2])
        fold = big * .0050 * s ** 3 * np.sin(s * 26 + q0[0] + 1.6 * np.sin(a + q0[1])) + big * .0045 * np.sin(2 * a + s * 5 + q0[2]) + big * .0030 * np.sin(3 * a - s * 9 + q0[3])
        return d + fold
    return shape(dist, np.minimum(k, e) - .13, np.maximum(k, e) + .13, .012, .6, tint, keep=lambda v: (v - e) @ ax < .010, most=most)


# round the shoulders: how each of them has it
ROUND = dict(sol={}, ora=dict(shift=.10, loose=.065, seed=2), alice=dict(wide=1.95, long=1.40, fold=.08, loose=.03, seed=3), dell=dict(tight=1.06, fold=.12, seed=4),
             owen=dict(fold=.16, loose=.03, wide=2.0, long=1.40, seed=5), lyle=dict(fold=0., shift=-.08, seed=6))


def bare_head(who, b, p):
    """hair, cap, neck and collar of somebody who sits with a blanket round the shoulders, from behind"""
    j, f = joints(b, p)
    d, lo, hi = neck_and_face(b, p)
    skin = dict(owen=(.56, .43, .37), alice=(.58, .47, .42), ora=(.50, .38, .32), sol=(.50, .39, .33), dell=(.42, .31, .26), lyle=(.46, .35, .29))[who]
    neck = lambda most=560: ('Neck', 'skin', shape(d, lo, hi, .012, .5, skin, most=most))
    if who == 'owen':
        shirt = (.55, .42, .36)
        out = head_of(b, p, skin, (.40, .32, .25), full=.021, shag=.0066, low=.012, seed=8, most=1700)
    elif who == 'alice':
        shirt = (.70, .68, .64)
        m = f['head'] @ np.diag([-1., 1., -1.]); h = b.head
        at = j['atlas'] - f['head'] @ np.array([0, .090, -.015]) * h
        inside = lambda q: ((q - at) @ m) / h
        base = inside(j['nape'] - f['ribs'][:, 1] * .030)
        wide = [inside(j['nape'] + (j['shoulder_' + e] - j['nape']) * .42 - f['ribs'][:, 1] * .012) for e in 'lr']
        out = pinned(m, at, base, wide, (.78, .78, .76), skin, h=h, size=.80, much=.66, seed=9, count=44, kinds=(0, 2, 2, 3, 2), rope=2.1)
    elif who == 'ora':
        shirt = (.42, .40, .46)
        q, a, z = curls(b, p)
        out = [('Hair', 'curl', shape(q, a, z, .0080, .5, (.74, .74, .73), most=2100)), neck()]
    elif who == 'sol':
        shirt = (.40, .42, .44)
        out = head_of(b, p, skin, (.74, .73, .70), full=.0085, shag=.0024, low=.004, seed=5, most=1500, bald=.118)
    elif who == 'dell':
        shirt = (.34, .26, .24)
        out = [('Cap', 'knit', thin_(cap(b, p, (.34, .36, .42)), 800)), ('Hair', 'hair', crop(b, p, (.30, .24, .20), full=.013, low=.020, step=.0075, share=.4, most=800)), neck()]
    else:
        shirt = (.30, .29, .27)
        out = [('Cap', 'canvas', thin_(cap(b, p, (.27, .25, .22), brim=False, bill=.078, low=.050, high=.94), 900)), ('Hair', 'hair', crop(b, p, (.56, .55, .52), full=.010, low=.012, step=.0075, share=.4, most=800)), neck()]
    stuff = 'canvas' if who == 'lyle' else 'weave'
    out.append(('Collar', stuff, thin_(upcollar(b, p, shirt, high=.062, out=.018) if who == 'lyle' else collar(b, p, shirt), 480)))
    out.append(('Shirt', stuff, thin_(torso(b, p, shirt, low=.16), 460)))
    return out


def only(q, faces):
    """these faces of a part and what they need"""
    use, inv = np.unique(q.f[faces], return_inverse=True)
    k = len(q.p)
    g = Part.__new__(Part); g.__dict__.update({a: (v[use] if isinstance(v, np.ndarray) and len(v) == k and a != 'f' else v) for a, v in q.__dict__.items()})
    g.f = inv.reshape(-1, 3)
    return g


def uncovered(q, d, at, up, rim_=.024):
    """without what lies deeper than this under a blanket. at, up: a point and the way of the spine"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    from scipy.spatial import cKDTree
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, d['x'][d['f']].astype('f4'))
    o = q.p - at
    o = unit(o - np.outer(o @ up, up))
    r = s.run((q.p - o * .03).astype('f4'), o.astype('f4'), output=1)
    deep = (r['primID'] >= 0) & (r['tfar'] < .10)
    if deep.all() or not deep.any():
        return q
    deep &= cKDTree(q.p[~deep]).query(q.p)[0] > rim_
    return only(q, ~deep[q.f].all(1))


def under(q, d, middle, gap=.007):
    """whatever comes through a blanket is pushed back under it. middle: a point inside of whoever wears it"""
    from scipy.spatial import cKDTree
    from glb import normals
    n = normals(d['x'], d['f'])
    out = d['x'] - middle
    n = n * np.sign((n * out).sum(1, keepdims=True) + 1e-9)          # what is turned over shows its other side
    far, near = cKDTree(d['x']).query(q.p, 4)
    push = np.zeros(len(q.p))
    way = n[near[:, 0]]
    for k in range(4):
        off = q.p - d['x'][near[:, k]]
        high = (off * way).sum(1)
        aside = np.linalg.norm(off - way * high[:, None], axis=1)
        push = np.maximum(push, np.where((aside < .016) & (high < .035), high + gap, 0))
    q.p = q.p - way * np.minimum(push, .040)[:, None]
    return q


def sitting(who, on):
    """somebody with a blanket round the shoulders (wall) or from the crown down (hood, bench), on a chair, the floor or
    the bench of the truck"""
    kind, on = on, 'wall' if on == 'hood' else on
    if kind == 'hood' and who in cast.BOWED:
        cast.SITS[who] = cast.SITS[who][0], cast.BOWED[who]
    b, p, seat = cast.seated(who, on)
    d = hang.shouldered(who, on, **ROUND[who]) if kind == 'wall' else hang.benched(who) if on == 'bench' and who in LEANT else hang.hooded(who, on)
    j, f = joints(b, p)
    down = np.array([0, -seat, 0])
    wool = cloth(rounded(d, .11), 5200, .98, .0062) if kind == 'wall' else cloth(d, 7600, .98, .0032)
    if on == 'wall':                        # fewer threads must not sink into the floor
        wool.p[:, 1] = np.maximum(wool.p[:, 1], -seat + .0085)
    r = j['ribs'] + f['ribs'] @ np.array([0, .02, -.06]) * b.k + down
    w = np.exp(-(((wool.p - r) / [.24, .26, .24]) ** 2).sum(1))[:, None]
    wool.breath = w * (np.array([0, .0050, 0]) - (f['ribs'] @ [0, 0, 1.]) * .0040) * b.k
    # inside it is dark: what one could see between the hems is a shape without a face
    c, _ = cones(b, p)
    near = lambda q, k_, r_: np.linalg.norm(q - j[k_], axis=1) < r_ * b.k
    hands = near(c[:, 3:6], 'wrist_l', .14) | near(c[:, 3:6], 'wrist_r', .14) | near(c[:, :3], 'wrist_l', .14) | near(c[:, :3], 'wrist_r', .14)
    c = c[~hands & (np.minimum(c[:, 1], c[:, 4]) > (.16 if on == 'wall' and seat == 0 else j['knee_l'][1] - .12))]

    if kind == 'wall':
        c = c[np.maximum(c[:, 1], c[:, 4]) < j['nape'][1] - .02]

    def inner(q):
        e = None
        for r_ in c:
            v = cone(q, r_[:3], r_[3:6], max(.018, r_[6] - .030), max(.018, r_[7] - .030))
            e = v if e is None else np.minimum(e, v)
        return e
    ends = np.r_[c[:, :3], c[:, 3:6]]
    dark = shape(inner, ends.min(0) - .2, ends.max(0) + .2, .026, .5, (.05, .045, .04), most=600)
    things = [('Blanket', 'wool', wool), ('Inside', 'cotton', dark.turned(np.eye(3), down))]
    if kind == 'wall':
        for n, s_, q in bare_head(who, b, p):
            q = q.turned(np.eye(3), down)
            q = uncovered(q, d, j['ribs'] + down + f['ribs'] @ np.array([0, 0, .05]) * b.k, unit(j['nape'] - j['ribs']))
            things.append((n, s_, under(q, d, j['ribs'] + down) if n in ('Collar', 'Shirt', 'Neck') else q))
    cloth_, leather = LEGS[who]
    for side in 'lr':
        k, e = j['knee_' + side], j['ankle_' + side]
        leg = trouser_leg(k + (e - k) * .10, e, .070 * b.k, .062 * b.k, cloth_, 3 if side == 'l' else 8, big=min(1., (b.k / .95) ** 3))
        things.append(('Leg_' + side, 'weave', thin_(leg, 300).turned(np.eye(3), down)))
        size = dict(owen=.68, alice=.88, ora=.92, sol=1.10, dell=1.16, lyle=1.03)[who]
        s_ = shoe(e, p['toe_' + side], size, leather, wide=1.05, high=1.2, sole=(.26, .24, .21), most=300)
        things.append(('Shoe_' + side, 'boot', s_.turned(np.eye(3), down)))
    seen = [q for n, _, q in things if n[:3] in ('Bla', 'Leg', 'Sho')]
    if on == 'wall':
        things.append(('Contact', 'contact', contact(seen, -seat)))
    half = (.24, .03, .22)
    done('seated_%s_%s' % (who, kind), things, slab((0, -.03, 0), half))


# Owen in the cupboard ------------------------------------------------------------------

def welts(d, names, r, tint, sides=4):
    """the taped seams round these panels, as they stand out of a coat"""
    from finish import borders
    from glb import normals
    n = normals(d['x'], d['f'])
    out = []
    for name in names:
        g = d['f'][(d['panel'][d['f']] == name).all(1)]
        q = Part(d['x'] + n * r * .35, g, n, d['uv'], tint)
        out += list(rim(q, r, sides))
    k = join(*out)
    k.tint[:] = tint
    return k


def patch(d, at, across, up, size, tint, thick=.0045, flap=0., cell=.026, seam=.0016):
    """something sewn on a garment: a sheet that lies on its folds. at: the middle, before it. size: wide, high.
    flap: so much of it at the top is a flap that stands off"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    from glb import normals
    from model import outward, strip
    across, up = unit(np.asarray(across, float)), unit(np.asarray(up, float))
    out = np.cross(across, up)
    k = d['part'].max() + 1
    q = np.zeros((k, 3)); q[d['part']] = d['x']
    f = d['part'][d['f']]
    n = normals(q, f)
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, q[f].astype('f4'))
    rows, cols = max(4, int(size[1] / cell) + 1), max(4, int(size[0] / cell) + 1)
    v_, u_ = np.meshgrid(np.linspace(.5, -.5, rows), np.linspace(-.5, .5, cols), indexing='ij')
    o = np.asarray(at, float) + across * (u_ * size[0])[..., None] + up * (v_ * size[1])[..., None]
    o = o.reshape(-1, 3) + out * .30
    r = s.run(o.astype('f4'), np.tile(-out, (len(o), 1)).astype('f4'), output=1)
    hit = r['primID'] >= 0
    if not hit.all():
        print('  a patch reaches over the edge', (~hit).sum(), 'of', len(hit))
    i = np.where(hit, r['primID'], 0)
    far = np.where(hit, r['tfar'], np.median(r['tfar'][hit]))
    m = unit(n[f[i]].mean(1)); m = unit(np.where((m @ out)[:, None] > 0, m, -m) + out)
    edge = np.minimum(np.minimum(u_ + .5, .5 - u_) * size[0], np.minimum(v_ + .5, .5 - v_) * size[1]).ravel()
    lift = thick * (.45 + .55 * np.clip(edge / .012, 0, 1))
    x = (o - out * far[:, None] + m * lift[:, None]).reshape(rows, cols, 3)
    x[1:-1, 1:-1] = .6 * x[1:-1, 1:-1] + .1 * (x[:-2, 1:-1] + x[2:, 1:-1] + x[1:-1, :-2] + x[1:-1, 2:])
    v, g = strip(x)
    g = outward(v, g, np.tile(out, (len(v), 1)))
    uv = np.stack([(u_ * size[0]).ravel(), (v_ * size[1]).ravel()], 1) + .31
    a = Part(v, g, normals(v, g), uv, tint)
    parts = [a, *rim(a, seam * 1.6, 4)]
    if flap:
        parts.append(patch(d, np.asarray(at, float) + up * (size[1] / 2 - flap / 2 + .012), across, up, (size[0] + .014, flap), np.asarray(tint) * .94, thick * 2.6, 0., cell, seam * 1.4))
    return join(*parts)


def snaps(d, points, out, r, tint):
    """buttons on a garment, where a ray from each point finds it"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    from model import lathe
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, d['x'][d['f']].astype('f4'))
    o = np.asarray(points, float) + np.asarray(out) * .3
    t = s.run(o.astype('f4'), np.tile(-np.asarray(out, float), (len(o), 1)).astype('f4'), output=1)
    parts = []
    for a, far, i in zip(o, t['tfar'], t['primID']):
        if i >= 0:
            p, f, n = lathe([(0., 0.), (.0005, r), (.0045, r * .92), (.0052, r * .55), (.0036, 0.)], a - np.asarray(out) * (far - .002), out, 9)
            parts.append(Part(p, f, n, tint=tint))
    return join(*parts)


def crouched():
    b, p, _ = cast.owen_crouches()
    c = clothes.worn(*clothes.JACKET[0], **clothes.JACKET[1])
    j, f = joints(b, p)
    red = (.215, .062, .056)
    coat = welded(c, 4600, red, .0030)
    r = j['ribs'] + f['ribs'] @ np.array([0, .02, -.10]) * b.k
    out = f['ribs'] @ np.array([0, .25, -1.])
    coat.breath = np.exp(-(((coat.p - r) / .15) ** 2).sum(1))[:, None] * out * .0065
    things = [('Jacket', 'oilskin', join(coat, welts(c, ('hood_m', 'sleeve_l', 'sleeve_r'), .0030, np.array(red) * 1.25)))]
    size = b.k * 1.16
    for side in 'lr':
        toe, down = unit(np.asarray(p['toe_' + side], float)), unit(np.asarray(p['sole_' + side], float))
        toe = unit(toe - down * (toe @ down))
        m = np.stack([np.cross(-down, toe), -down, toe], 1)
        q = shoe(np.zeros(3), (0, 0, 1), size, (.10, .13, .115), wide=1.10, high=1.12, shaft=.17, tread=.0042, step=.0046, share=.5, sole=(.50, .46, .36), most=1300)
        q = q.turned(m, j['ankle_' + side] + down * .062 * size)
        q.p[:, 1] -= q.p[:, 1].min()
        things.append(('Boot_' + side, 'boot', q))
    rows = [r for r in cones(b, p, pad=.014, hands=False, shoes=False)[0]]
    legs = []
    for side in 'lr':
        a, k, e = j['hip_' + side], j['knee_' + side], j['ankle_' + side]
        r_ = b.k * b.limbs
        legs.append(shape(lambda q: blend(cone(q, a, k, .094 * r_, .070 * r_), cone(q, k, e + (k - e) * .25, .070 * r_, .062 * r_), .02) + .002 * np.sin(q[..., 2] * 120 + 4 * np.sin(q[..., 0] * 60)), np.minimum(np.minimum(a, k), e) - .10, np.maximum(np.maximum(a, k), e) + .10, .012, .4, (.20, .22, .30), most=420))
    things.append(('Trousers', 'weave', join(*legs)))
    d, lo, hi = neck_and_face(b, p)
    things.append(('Dark', 'skin', shape(lambda q: d(q) + .012, lo, hi, .016, .5, (.05, .04, .04))))
    q = np.concatenate([t[2].p for t in things])
    lo, hi = q.min(0), q.max(0)
    flat = min(1., .418 / (hi[2] - lo[2]))              # the cupboard is no deeper
    for _, _, q in things:
        q.p = (q.p - [(lo[0] + hi[0]) / 2, min(lo[1], 0), (lo[2] + hi[2]) / 2]) * [1, 1, flat]
        q.n = unit(q.n / [1, 1, flat])
        q.breath = q.breath * [1, 1, flat]
    print('size', (hi - lo).round(3), 'low', lo[1].round(3), 'made flatter', round(flat, 3))
    things.append(('Contact', 'contact', contact([t[2] for t in things], grow=.14, cell=.04)))
    done('crouched_owen', things, slab((0, -.05, 0), (.31, .05, .30)))


# Dell --------------------------------------------------------------------------------

def beard(b, p, tint):
    j, f = joints(b, p)
    m, at, h = f['head'], j['atlas'], b.head
    rng = np.random.default_rng(12)
    c = np.stack([rng.normal(0, .034, 90), rng.uniform(-.050, .030, 90), rng.uniform(.052, .098, 90)], 1)
    from scipy.spatial import cKDTree
    tree = cKDTree(c)

    def d(v):
        q = (np.asarray(v) - at) @ m / h
        e = blend(ball(q, (0, .000, .060), (.058, .048, .044)), ball(q, (0, -.030, .070), (.040, .036, .032)), .03)
        w = (tree.query(q.reshape(-1, 3))[0] - .013).reshape(q.shape[:-1])
        return blend(e, w, .012) * h
    k = at + m @ np.array([0, -.005, .065]) * h
    return shape(d, k - .12, k + .12, .0075, .35, tint)


def cap(b, p, tint, brim=True, bill=0., thick=.008, low=.052, high=1.):
    """a knitted cap with its brim turned up, or a worker's one with a bill. low: how far down it comes over the ears"""
    j, f = joints(b, p)
    m, at, h = f['head'], j['atlas'], b.head
    mid, R = np.array([0, .088, .002]), np.array([.081, .096 * high, .098]) + thick

    def d(v):
        q = (np.asarray(v) - at) @ m / h
        s = ball(q, mid, R)
        base = q[..., 1] - low - .16 * np.maximum(q[..., 2], -.03) - (.022 if bill else 0)      # it sits higher over the brow
        a = np.arctan2(q[..., 0], q[..., 2])
        if brim:
            fold = np.maximum(ball(q, mid, R + .010) - .0012 * np.sin(46 * a), np.abs(base - .026) - .026)
            s = blend(s - .0008 * np.sin(46 * a), fold, .006)
        if bill:                    # a flat crown that has gone soft, over a band
            top = np.maximum(ball(q, mid + [0, .030, -.006], R * [1.10, .74, 1.12]), .118 - q[..., 1])
            s = blend(np.maximum(s, q[..., 1] - .150), top - .0025 * np.sin(5 * a + 1) - .002 * np.sin(11 * a), .012)
        return np.maximum(s, -base) * h
    k = at + m @ np.array([0, .10, .02]) * h
    q = shape(d, k - .19, k + .19, .0074, .5, tint)
    if not bill:
        return q
    from glb import normals
    from model import outward, strip
    w = np.radians(np.linspace(-72, 72, 17))[None]; t = np.linspace(0, 1, 5)[:, None]
    y0 = low + .16 * .085 + .026
    reach = bill * np.cos(w) ** .55 * t
    x = np.stack([(R[0] - .002) * np.sin(w) * (1 + .10 * t), y0 - .34 * reach - .028 * np.sin(w) ** 2 * (1 + .4 * t), mid[2] + (R[2] - .004) * np.cos(w) + reach], -1)
    v, g = strip(x)
    g = outward(v, g, np.tile([0, 1., .3], (len(v), 1)))
    n = normals(v, g)
    uv = v[:, [0, 2]]
    v_, n_ = at + (v * h) @ m.T, n @ m.T
    upper = Part(v_, g, n_, uv, tint); under = Part(v_ - n_ * .0035, g[:, ::-1], -n_, uv, np.asarray(tint) * .8)
    return join(q, upper, under, *rim(upper, .0032, 4))


def thin_(q, most):
    """fewer triangles for what is only half seen"""
    from finish import thinned
    if len(q.f) <= most:
        return q
    g = thinned(q.p, q.uv, q.f, most, n=q.n)
    from scipy.spatial import cKDTree
    g.tint = q.tint[cKDTree(q.p).query(g.p)[1]]
    return g


def dell():
    b, p = cast.dell_stands()
    t = clothes.worn('dell', 'dell_stands', 'slacks', steps=8, pad=.012)
    c = clothes.worn(*clothes.DELL_COAT[0], **clothes.DELL_COAT[1])
    coat, slacks, shirt = (.36, .34, .30), (.17, .18, .20), (.36, .30, .30)
    # the ends of his sleeves are in his fists
    j, f = joints(b, p)
    fist = {k: j['wrist_' + k] + unit(np.asarray(p.get('hand_' + k, j['wrist_' + k] - j['elbow_' + k]), float)) * .094 * b.k for k in 'lr'}
    v = c['uv'][:, 1]
    late = np.zeros(len(v), bool)
    for k in 'lr':
        q = c['panel'] == 'sleeve_' + k
        late |= q & (v > v[q].max() - .031)
    c = dict(c, f=c['f'][~late[c['f']].any(1)])
    away = lambda m: min(np.linalg.norm(m - q) for q in fist.values()) > .10
    plugs = [shape(lambda q, a=a: ball(q, a, (.027, .027, .027)) + .001 * np.sin(q[..., 0] * 210) * np.sin(q[..., 1] * 190), a - .04, a + .04, .008, .7, np.array(coat) * .9, most=80) for a in fist.values()]
    things = [('Coat', 'canvas', join(welded(c, 4300, coat, .0035, seen=away), *plugs)), ('Collar', 'canvas', upcollar(b, p, coat, high=.075, out=.022)),
              ('Trousers', 'weave', welded(t, 1500, slacks, .0025, pick=lambda q: q[:, 1] < .95, seen=lambda c: c[1] < .4)),
              ('Cap', 'knit', thin_(cap(b, p, (.34, .36, .42)), 620)), ('Beard', 'curl', thin_(beard(b, p, (.34, .27, .22)), 480))]
    # pockets with flaps, the strip over the zip and its snaps
    x, y = f['ribs'][:, 0], f['ribs'][:, 1]
    front = lambda u, v: j['ribs'] + x * u + y * v + [0, 0, .10]
    dark = np.array(coat) * .84
    sewn = [patch(c, front(.155, -.02), x, y, (.135, .150), dark, flap=.055), patch(c, front(-.145, -.02), x, y, (.135, .150), dark, flap=.055),
            patch(c, front(.160, -.345), x, y, (.170, .175), dark, flap=.065), patch(c, front(-.128, -.285), x, y, (.150, .150), dark, flap=.060),
            patch(c, front(.004, -.17), x, y, (.050, .62), dark * 1.05, thick=.006, cell=.02),
            snaps(c, [front(.004, v) for v in np.linspace(.09, -.44, 6)], np.cross(x, y), .0085, (.10, .10, .10))]
    things[0][2].dirt = .75; things[2][2].dirt = .6
    things.append(('Sewn', 'canvas', join(*sewn)))
    d, lo, hi = neck_and_face(b, p)
    things.append(('Neck', 'skin', shape(d, lo, hi, .014, .5, (.22, .16, .13), most=560)))
    things.append(('Shirt', 'weave', collar(b, p, shirt)))
    boots(b, p, things, 1.16)
    done('bars_dell', things)


def boots(b, p, things, size, tint=(.20, .175, .155)):
    j, _ = joints(b, p)
    for side in 'lr':
        things.append(('Boot_' + side, 'boot', shoe(j['ankle_' + side] * [1, 0, 1], p['toe_' + side], size, tint, wide=1.06, high=1.30, sole=(.36, .32, .27))))
    things.append(('Contact', 'contact', contact([q[2] for q in things])))


# Lyle ----------------------------------------------------------------------------------

def lantern(at):
    """a barn lantern that hangs from at. returns the parts and the place of its flame"""
    from model import lathe, tube
    at = np.asarray(at, float)
    base = at - [0, .335, 0]
    out = []
    iron = (.33, .32, .30)
    p, f, n = lathe([(0, .0), (0, .066), (.010, .072), (.040, .070), (.052, .050), (.060, .034), (.075, .032), (.080, .044), (.088, .044)], base, (0, 1, 0), 20)
    out.append(Part(p, f, n, tint=iron))
    p, f, n = lathe([(.200, .040), (.206, .047), (.215, .046), (.232, .030), (.250, .030), (.258, .038), (.266, .022), (.268, .0)], base, (0, 1, 0), 20)
    out.append(Part(p, f, n, tint=iron))
    for s in (1, -1):               # the two tubes that hold the hood, and the bail
        p, f, n, t = tube([base + [s * .058, .035, 0], base + [s * .083, .070, 0], base + [s * .086, .150, 0], base + [s * .080, .215, 0], base + [s * .040, .245, 0]], .0062, 8)
        out.append(Part(p, f, n, tint=iron))
    w = np.linspace(-1, 1, 13) * np.pi / 2
    p, f, n, t = tube(np.stack([base[0] + .086 * np.sin(w), base[1] + .200 + .135 * np.cos(w) ** .7, np.full(13, base[2])], 1), .0022, 6)
    out.append(Part(p, f, n, tint=iron))
    p, f, n = lathe([(.086, .030), (.105, .043), (.130, .048), (.160, .044), (.190, .034), (.202, .032)], base, (0, 1, 0), 20)
    globe = Part(p, f, n, tint=(1., .62, .26))
    flame = base + [0, .125, 0]
    p, f, n = lathe([(.090, .0), (.092, .009), (.110, .0125), (.130, .008), (.152, .0)], base, (0, 1, 0), 10)
    return join(*out), globe, Part(p, f, n, tint=(1., .74, .36)), flame


def lyle():
    b, p = cast.lyle_stands()
    j, f = joints(b, p)
    t = clothes.worn('lyle', 'lyle_stands', 'slacks', steps=8, pad=.012)
    c = clothes.worn(*clothes.LYLE_COAT[0], **clothes.LYLE_COAT[1])
    coat, slacks, shirt = (.40, .37, .31), (.24, .24, .26), (.40, .38, .36)
    things = [('Coat', 'canvas', welded(c, 4600, coat, .0035)), ('Collar', 'canvas', upcollar(b, p, coat, high=.100, out=.028)),
              ('Trousers', 'weave', welded(t, 1100, slacks, .0025, pick=lambda q: q[:, 1] < .62, seen=lambda c: c[1] < .4)),
              ('Cap', 'canvas', cap(b, p, (.27, .25, .22), brim=False, bill=.078, low=.050, high=.94))]
    d, lo, hi = neck_and_face(b, p)
    things.append(('Neck', 'skin', shape(d, lo, hi, .014, .5, (.13, .10, .085))))
    things.append(('Hair', 'hair', crop(b, p, (.50, .49, .47), full=.010, low=.012, step=.008, share=.4, most=900)))
    things.append(('Shirt', 'weave', torso(b, p, shirt, low=.14)))
    w = j['wrist_l'] + unit(j['wrist_l'] - j['elbow_l']) * .085 - [0, .018, 0]
    iron, globe, flame, at = lantern(w)
    things += [('Lantern', 'steel', iron), ('Globe', 'globe', globe), ('Flame', 'flame', flame, tuple(at))]
    boots(b, p, things, 1.04)
    done('standing_lyle', things)


def folded(d, target, tint, thick=.011):
    """a blanket folded lengthwise: its long sides are folds, and under the top layer the next one shows"""
    from glb import normals
    top = cloth(d, target, tint, .0062, yarn=.5)
    n = normals(d['x'], d['f'])
    if (n[:, 1] * (d['x'][:, 1] > np.percentile(d['x'][:, 1], 90))).sum() < 0:
        n = -n
    u = d['uv']
    e = dict(d, x=d['x'] - n * thick, uv=u)
    within = cloth(e, target // 2, np.asarray(tint) * .93, .0062, yarn=.5)
    for q in (top, within):
        q.edge[:, 0] = 0                    # a stripe runs only across its ends
    return join(top, within)


def sol():
    """in the rain, seen from behind: a long dark coat, a bare head, a folded blanket over his right arm"""
    b, p = cast.sol_stands()
    j, f = joints(b, p)
    t = clothes.worn('sol', 'sol_stands', 'slacks', steps=8, pad=.012)
    c = clothes.worn(*clothes.SOL_COAT[0], **clothes.SOL_COAT[1])
    coat, slacks, shirt = (.070, .070, .080), (.040, .038, .042), (.34, .34, .34)
    # the two halves of the blanket come together under the arm
    q = rounded(hang.over_arm('sol', 'sol_stands'), .06)
    a, e = j['elbow_r'], j['wrist_r']
    way = unit((e - a) * [1, 0, 1]); side = np.cross([0, 1., 0], way)
    r = q['x'] - a
    top = (e - a)[1] / np.linalg.norm((e - a) * [1, 0, 1]) * (r @ way)
    w = np.clip((top - .02 - r[:, 1]) / .34, 0, 1); w = w * w * (3 - 2 * w)
    q = dict(q, x=q['x'] - np.outer((r @ side) * .66 * w, side))
    up = uncovered(upcollar(b, p, coat, high=.092, out=.026), c, j['ribs'], unit(j['nape'] - j['ribs']), .010)
    things = [('Coat', 'weave', welded(c, 4300, coat, .0032)), ('Collar', 'weave', thin_(under(up, c, j['ribs'], .004), 700)),
              ('Trousers', 'weave', welded(t, 900, slacks, .0025, pick=lambda q: q[:, 1] < .55, seen=lambda c: c[1] < .4)),
              ('Blanket', 'wool', folded(q, 900, .90))]
    things += head_of(b, p, (.47, .37, .32), (.60, .59, .57), full=.0062, shag=.0022, low=.004, seed=5, most=1500, bald=.118)
    things.append(('Shirt', 'weave', thin_(torso(b, p, shirt, low=.14), 400)))
    boots(b, p, things, 1.12, tint=(.058, .054, .050))
    done('standing_sol', things)


# Behind the door ---------------------------------------------------------------------------

def gap():
    """what shows in a door that stands open by a hand: three people under blankets, close behind it. Each one is a part
    of its own, so that they do not breathe together"""
    things = []
    for k, row in enumerate(hang.CROWD):
        d = hang.crowd(k)
        q = cloth(d, 6400, (.98, .93, .96)[k], .0055)
        c = q.p[q.f].mean(1)
        q = only(q, (np.abs(c[:, 0]) < .175) & (c[:, 2] > -.24))
        free = np.clip((.052 - np.abs(q.p[:, 0])) / .030, 0, 1)         # nothing comes round the edge of the door
        q.p[:, 2] = np.minimum(q.p[:, 2], -.0465 + .050 * free * free * (3 - 2 * free) - .002 * (2 - k))
        top = q.p[:, 1].max()
        at = np.array([row[1], top - .46, -.03])
        w = np.exp(-(((q.p - at) / [.16, .26, .16]) ** 2).sum(1))[:, None]
        q.breath = w * np.array([0, .0035, .0125])
        things.append(('Wool_%s' % 'abc'[k], 'wool', q))
    door = [slab((s_ * (.055 + .45), 1.02, -.02), (.45, 1.04, .02)) for s_ in (-1, 1)]
    done('gap', things, np.concatenate(door))


# The woman in the cardigan ---------------------------------------------------------------

def pinned(m, neck, base, wide, brown, skin, h=1., size=1., much=1., seed=5, count=30, kinds=(0, 1, 2, 3), rope=1.):
    """[hair, neck] of a woman whose hair is pinned up in a low knot. From tools/storm/figure/head.py, which looks along -z:
    m, neck, h: its axes, its pivot and its size in the world. base: where the neck starts, wide: where its two slopes end on
    the shoulders, both in the axes of the head. size: of the knot, much: hair,
    kinds: where hairs got loose, from the nape (0, 1), over the crown (2) or out of the knot (3), rope: how deep the strands lie"""
    import head as hers
    from glb import normals
    from model import tube
    brown = np.array(brown)

    def bare(q):
        """skin: the skull, the neck and the two slopes from it to the shoulders"""
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        nk = cone(q, base, (0, .075, .012), .060, .0520)
        for e in wide:
            nk = blend(nk, cone(q, e, (0, .060, .016), .030, .040), .045)
        d = blend(hers.skull(q), nk, .034)
        back = np.clip((z - .01) / .03, 0, 1) * np.clip((.085 - y) / .03, 0, 1)
        return d + back * (.0040 * np.exp(-(x / .0075) ** 2) - .0022 * np.exp(-((np.abs(x) - .021) / .010) ** 2))

    def edge(q):
        """how far inside the edge of her hair: low in the nape, up behind the ears"""
        x, y, z = np.abs(q[..., 0]), q[..., 1], q[..., 2]
        front = y - (.2040 - .26 * np.maximum(x - .018, 0) - 6.5 * np.maximum(x - .046, 0) ** 1.6)
        side = z + .0200 + .10 * (y - .13)
        nape = y - .0230 - .42 * np.maximum(x - .014, 0) + .007 * np.exp(-(x / .012) ** 2)
        d = np.maximum(np.minimum(front, side + .05), np.minimum(side, y - .1150))
        return np.maximum(d, np.minimum(z - .0140, nape))

    def cap_(q, fine=1.):
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        e = edge(q)
        way, along = hers.combed(q)
        low = np.clip((.088 - y) / .060, 0, 1); low = low * low * (3 - 2 * low)
        full = (.0150 + .0050 * np.exp(-((y - .235) / .035) ** 2) + .0070 * np.exp(-((y - .135) / .045) ** 2) * np.clip((np.abs(x) - .03) / .03, 0, 1)) * (1 - .62 * low) * much
        full = full - .0060 * np.exp(-((y - .185) / .035) ** 2) * np.clip((z - .04) / .04, 0, 1)            # flat behind
        lift = np.where(e > 0, full * (1 - np.exp(-np.maximum(e, 0) / (.010 + .016 * low))), 1.6 * np.maximum(e, -.02))
        # it lies in soft strands that all go to the knot
        v = way + .10 * np.sin(1.9 * along + 1.7 * np.sin(way))
        soft = .5 * np.sin(5 * v + .7) + .7 * np.sin(9 * v + 2.1 + .6 * np.sin(2 * along)) + .55 * np.sin(14 * v + .3 + .8 * np.sin(3 * v))
        return bare(q) - lift - .00085 * rope * fine * soft * np.clip(e / .02, 0, 1) * (1 - .5 * np.exp(-(along / .45) ** 2))
    hers.OUT = unit(np.array([.02, -.20, 1.])); hers.RIGHT = unit(np.cross([0, 1., 0], hers.OUT)); hers.UP = np.cross(hers.OUT, hers.RIGHT)
    hers.BUN = np.array([.005, .104, .0915])
    hers.AXIS = unit(hers.BUN - hers.OUT * .010 - hers.HEART)
    hers.OVER = unit(np.array([0, 1., 0]) - hers.AXIS * hers.AXIS[1]); hers.ASIDE = np.cross(hers.AXIS, hers.OVER)
    hers.KNOT = [(hers.BUN - hers.OUT * .016 * (1 - size) + (c_ - hers.BUN) * size, r_ * size) for c_, r_ in hers.ropes()]
    hers.hair, hers.hairline = cap_, edge
    p, f, n, way, along = hers.mane(72, 13) if h == 1. else hers.mane(60, 11)

    def grown(q):
        """nobody's head is a ball or the same on both sides"""
        x, y, z = np.moveaxis(np.asarray(q, float), -1, 0)
        top = np.clip((y - .19) / .07, 0, 1)
        return np.stack([x + .005 * top, y - .007 * top ** 2 + .003 * np.sin(x * 40 + 1) * top, z], -1)
    p = grown(p)
    g = normals(p, f)
    n = unit(np.where((g * n).sum(1, keepdims=True) > 0, g, n))
    soft = 1 + .05 * np.sin(3 * way + 1) + .04 * np.sin(5 * way + 2)
    thin = np.exp(-np.maximum(edge(p), 0) / .009)[:, None]             # the skin shows where it starts
    mane = Part(p, f, n, np.stack([way * .16 / (2 * np.pi) * 5, along * .10], 1), brown * soft[:, None] * (1 - .16 * thin))
    k = hers.BUN

    def knot_uv(v):                 # the threads run round the knot
        d = v - k
        a_ = np.arctan2(d @ hers.UP, d @ hers.RIGHT)
        return np.stack([np.linalg.norm(d, axis=1) + .3 * (d @ hers.OUT), a_ * .16 / (2 * np.pi)], 1)
    knot = shape(hers.knot, k - .062, k + .062, .0040, .6, brown * .96, most=1300 if h == 1. else 760, uv=knot_uv)
    # hairs that got loose: from the nape, the knot and over the crown, none thicker than a millimetre
    rng = np.random.default_rng(seed)
    loose = []
    for i in range(count):
        kind = kinds[i % len(kinds)]
        if kind < 2:                # out of the nape, down along the neck
            x_ = rng.normal(0, .030)
            at = np.array([x_, rng.uniform(.030, .062) + .3 * abs(x_), .02]); go_ = np.array([.25 * np.sign(x_) + rng.normal(0, .3), -1., .30]); long = rng.uniform(.030, .070); fall = .22
        elif kind == 2:             # over the crown and the sides
            at = p[rng.integers(len(p))]; go_ = unit(at - hers.HEART) * .55 + unit(k - at) * .8 + rng.normal(0, .35, 3); long = rng.uniform(.020, .045); fall = .10
        else:                       # out of the knot
            at = k + hers.OUT * .012 + hers.RIGHT * rng.normal(0, .020) + hers.UP * rng.normal(0, .018); go_ = hers.OUT + rng.normal(0, .8, 3) + [0, -.5, 0]; long = rng.uniform(.022, .050); fall = .25
        for _ in range(30):         # its root is on the surface
            at = at - np.array([0, 0, 1.]) * cap_(at) if kind < 2 else at - unit(at - hers.HEART) * cap_(at) if kind == 2 else at
        bend = rng.normal(0, .55, 3)
        if np.linalg.norm(at - hers.HEART) > .19 or abs(float(cap_(at))) > .003:
            continue                # her neck bends away from there
        q, d = [at], unit(go_)
        for _ in range(6):
            d = unit(d + np.cross(bend, d) * .20 + [0, -fall, 0])
            e = q[-1] + d * long / 6
            e = e + unit(e - [0, e[1], .0]) * max(0., .0014 - float(np.minimum(cap_(e), bare(e))))              # never through the skin
            q.append(e)
        t_ = tube(np.array(q), list(np.linspace(.00055, .0003, 7)), 3, cap=False)
        loose.append(Part(t_[0], t_[1], t_[2], tint=brown * 1.3))
    lo, hi = np.minimum(base, 0) - [.12, .02, .09], np.array([.12, .20, .12])
    face = shape(bare, lo, hi, .009, .5, skin, keep=lambda v: edge(v) < .012, most=760)
    near = np.clip(1 + edge(face.p) / .022, 0, 1)[:, None]            # short hairs under the edge
    face.tint = face.tint * (1 - near * (1 - np.array([.62, .66, .66])))
    hair = join(mane, knot, *loose)
    hair.p, face.p = hair.p * h, face.p * h
    return [('Hair', 'hair', hair.turned(m, neck)), ('Neck', 'skin', face.turned(m, neck))]


def her_head(how):
    """the head of the woman in the cardigan, bent over somebody or over a desk"""
    import seated as chair
    pitch, roll, yaw = dict(bed=(33., 5., 4.), desk=(10., 0., -4.))[how]
    a, r, w = np.radians([pitch, roll, yaw])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    rz = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    ry = np.array([[np.cos(w), 0, np.sin(w)], [0, 1, 0], [-np.sin(w), 0, np.cos(w)]])
    m = ry @ rx @ rz @ np.diag([-1., 1., -1.])
    neck = clothes.tipped(chair.NECK, how) + dict(bed=[0, -.045, .038], desk=[0, -.028, .012])[how]
    base = (clothes.tipped(np.array([0, 1.075, .020]), how) - neck) @ m       # where the neck starts, in the axes of the head
    wide = [(clothes.tipped(np.array([e * .088, 1.082, .020]), how) - neck) @ m for e in (-1, 1)]
    return pinned(m, neck, base, wide, (.47, .40, .34), (.46, .35, .30))


def woman(how):
    import seated as chair
    d, t = clothes.woman(how), clothes.womans_trousers()
    down = np.array([0, -chair.CUSHION, 0])
    wool, slacks = (.86, .82, .80), (.25, .26, .30)
    # what the cardigan covers is not there, and stays inside it
    q = t['x'].copy()
    k = 1 - .09 * np.clip((q[:, 1:2] - .50) / .10, 0, 1)
    q[:, [0, 2]] = q[:, [0, 2]] * k
    t['x'] = q
    things = [('Cardigan', 'knit', welded(d, 4400, wool, .0030)), ('Trousers', 'weave', welded(t, 1300, slacks, .0022, pick=lambda v: v[:, 1] < np.where(v[:, 2] < .03, .565, .640), seen=lambda c: c[1] < .3))]
    things += her_head(how)
    # the shirt under it: its collar is turned out over the cardigan
    a0 = clothes.tipped(np.array([0, 1.110, .030]), how); a1 = clothes.tipped(np.array([0, 1.235, .054]), how)
    ax = unit(a1 - a0)
    side = np.array([1., 0, 0]); fr = np.stack([side, ax, unit(np.cross(side, ax))], 1)
    things.append(('Shirt', 'weave', fold_collar(a0 + ax * .062, fr, .0605, (.40, .385, .36), high=.062, flare=.036, over=d)))
    # shoes, as far as they show under the chair
    for side, e in (('r', chair.ANKLE['r']), ('l', chair.ANKLE['l'])):
        things.append(('Shoe_' + side, 'boot', shoe(e * [1, 0, 1] + [0, .004, 0], (.10 if side == 'l' else -.12, 0, 1.), 1.02, (.27, .225, .19), wide=1.0, high=1.18, sole=(.20, .18, .16))))
    things = [(n_, s_, q.turned(np.eye(3), down)) for n_, s_, q in things]
    if how == 'bed':
        # breath in the back
        c = things[0][2]
        b0 = clothes.tipped(np.array([0, .97, -.06]), how) + down
        c.breath = np.exp(-(((c.p - b0) / [.17, .16, .16]) ** 2).sum(1))[:, None] * np.array([0, .0012, -.0045])
    done('cardigan_' + how, things, slab((0, -.03, .02), (.21, .03, .21)))


ALL = dict(gap=gap, crouched_owen=crouched, standing_lyle=lyle, standing_sol=sol, bars_dell=dell, outline_ora=ora, hem_alice=alice, lying_owen=owen, lying_amos=amos, lying_sol=lambda: old_two('sol'), lying_ora=lambda: old_two('ora'), cardigan_bed=lambda: woman('bed'), cardigan_desk=lambda: woman('desk'))
ALL.update({'seated_%s_%s' % (w, o): (lambda w=w, o=o: sitting(w, o)) for w in LEGS for o in ('wall', 'hood', 'bench')})

if __name__ == '__main__':
    for n in sys.argv[1:] or ALL:
        ALL[n]()
