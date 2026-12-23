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


def cloth(d, target, tint=1., hem=.0025, pick=None):
    """a hung piece with fewer faces and rolled hems"""
    f = d['f']
    if pick is not None:
        f = f[pick(d['x'][f].mean(1))]
    x = d['x']
    g = np.cross(x[f[:, 1]] - x[f[:, 0]], x[f[:, 2]] - x[f[:, 0]])
    if (g * (x[f].mean(1) - x.mean(0) + [0, .25, 0])).sum() < 0:           # the side that lies outward is the front
        f = f[:, ::-1]
    q = thinned(x, d['uv'], f, target)
    q.tint[:] = tint
    return join(q, *rim(q, hem, 4)) if hem else q


def welded(d, target, tint=1., hem=.002, pick=None):
    """a sewn garment. The seams share their points while it is thinned, so nothing opens"""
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
    return join(g, *rim(g, hem, 4, rows=borders(first[f])))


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


def crop(b, p, tint, full=.012, shag=.0032, seed=3, low=0., step=.0056, share=.32, most=2200):
    """short hair that falls from the crown, as a skin of locks. low: how much farther it grows down at the nape"""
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
        return np.maximum(np.maximum(back, side), np.minimum(y - .135, .086 - z)) + wild

    def dist(v):
        q = (np.asarray(v) - at) @ m / h
        way, along = strands(q)
        l = locks(way, along)
        e = edge(q, .005 * l)
        d = blend(ball(q, mid, skull), ball(q, (0, .012, -.034), (.054, .052, .044)), .03)
        lift = np.where(e > 0, full * (1 - np.exp(-np.maximum(e, 0) / .013)), 1.6 * e)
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


def fold_collar(top, m, r, tint, high=.044, flare=.026, open_=42., seed=1):
    """the fall of a shirt collar round a neck. top: its middle where it turns over, m: the frame of the neck, r: there"""
    from glb import normals
    from model import outward, strip
    rows, cols = 5, 34
    t = np.linspace(0, 1, rows)[:, None]
    w = np.radians(np.linspace(-180 + open_, 180 - open_, cols))[None]
    q = np.random.default_rng(seed).uniform(0, 6.28, 3)
    R = r + flare * t ** .8 + t * .0022 * np.sin(3 * w + q[0]) + .010 * t * np.abs(w / np.pi) ** 3
    H = -high * t * (1 + .55 * np.abs(w / np.pi) ** 4) + .0030 * np.sin(2 * w + q[1]) + .006 * np.cos(np.pi * t * .5) * 0
    x = np.stack([R * 1.10 * np.sin(w), H, -R * np.cos(w)], -1) @ m.T + top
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


def contact(parts, y=0., grow=.26, cell=.055):
    """what a figure keeps from the ground under it: a net whose corners know how open they lie"""
    q = np.concatenate([s.p[s.p[:, 1] < y + .5] for s in parts])
    lo, hi = q[:, [0, 2]].min(0) - grow, q[:, [0, 2]].max(0) + grow
    nx, nz = (np.ceil((hi - lo) / cell).astype(int) + 1)
    X, Z = np.meshgrid(np.linspace(lo[0], hi[0], nx), np.linspace(lo[1], hi[1], nz), indexing='ij')
    p = np.stack([X.ravel(), np.full(X.size, y + .004), Z.ravel()], 1)
    g = np.arange(X.size).reshape(nx, nz)
    a, b, c, d = g[:-1, :-1].ravel(), g[1:, :-1].ravel(), g[1:, 1:].ravel(), g[:-1, 1:].ravel()
    f = np.r_[np.stack([a, c, b], 1), np.stack([a, d, c], 1)]
    e = np.minimum(np.minimum(X - lo[0], hi[0] - X), np.minimum(Z - lo[1], hi[1] - Z)).ravel() / (grow * .8)
    fade = np.clip(e, 0, 1) ** 1.5
    return Part(p, f, np.tile([0, 1., 0], (len(p), 1)), p[:, [0, 2]], np.repeat(fade[:, None], 3, 1))


# Asleep ----------------------------------------------------------------------------

def asleep(who, bed, name=None, skin=(.52, .40, .34), hair=(.62, .61, .58), shirt=(.46, .50, .58), blanket=9800, drape={}, **kw):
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
    case = cloth(case, 1300, (.60, .585, .55), .002)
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


def owen():
    asleep('owen', 'cot', hair=(.40, .32, .25), shirt=(.55, .42, .36), skin=(.56, .43, .37), full=.019, shag=.0062, low=.010, seed=8, drape=dict(long=1.57))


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


def dell():
    b, p = cast.dell_stands()
    t = clothes.worn('dell', 'dell_stands', 'slacks', steps=8, pad=.012)
    c = clothes.worn(*clothes.DELL_COAT[0], **clothes.DELL_COAT[1])
    coat, slacks, shirt = (.36, .34, .30), (.24, .25, .29), (.36, .30, .30)
    things = [('Coat', 'canvas', welded(c, 5600, coat, .0035)), ('Collar', 'canvas', upcollar(b, p, coat, high=.075, out=.022)),
              ('Trousers', 'weave', welded(t, 2200, slacks, .0025, pick=lambda q: q[:, 1] < 1.02)),
              ('Cap', 'knit', cap(b, p, (.34, .36, .42))), ('Beard', 'curl', beard(b, p, (.34, .27, .22)))]
    d, lo, hi = neck_and_face(b, p)
    things.append(('Neck', 'skin', shape(d, lo, hi, .014, .5, (.22, .16, .13))))
    things.append(('Shirt', 'weave', join(torso(b, p, shirt, low=.16), collar(b, p, shirt))))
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
    things = [('Coat', 'canvas', welded(c, 5600, coat, .0035)), ('Collar', 'canvas', upcollar(b, p, coat, high=.100, out=.028)),
              ('Trousers', 'weave', welded(t, 1500, slacks, .0025, pick=lambda q: q[:, 1] < .62)),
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


# The woman in the cardigan ---------------------------------------------------------------

def woman(how):
    import head as hers
    import seated as chair
    d, t = clothes.woman(how), clothes.womans_trousers()
    down = np.array([0, -chair.CUSHION, 0])
    wool, slacks = (.86, .82, .80), (.25, .26, .30)
    # what the cardigan covers is not there, and stays inside it
    q = t['x'].copy()
    k = 1 - .09 * np.clip((q[:, 1:2] - .50) / .10, 0, 1)
    q[:, [0, 2]] = q[:, [0, 2]] * k
    t['x'] = q
    things = [('Cardigan', 'knit', welded(d, 5200, wool, .0030)), ('Trousers', 'weave', welded(t, 2000, slacks, .0022, pick=lambda v: v[:, 1] < np.where(v[:, 2] < .03, .565, .640)))]
    # her head: tools/storm/figure/head.py looks along -z
    pitch, roll, yaw = dict(bed=(24., 5., 4.), desk=(9., 0., -4.))[how]
    a, r, w = np.radians([pitch, roll, yaw])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    rz = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    ry = np.array([[np.cos(w), 0, np.sin(w)], [0, 1, 0], [-np.sin(w), 0, np.cos(w)]])
    about = np.diag([-1., 1., -1.])
    m = ry @ rx @ rz @ about
    neck = clothes.tipped(chair.NECK, how) - [0, .016, .004]
    p, f, n, way, along = hers.mane(72, 11)
    brown = np.array([.47, .40, .34])
    streak = 1 + .10 * np.sin(17 * way + 2 * np.sin(5 * way)) + .06 * np.sin(41 * way)
    mane = Part(p, f, n, np.stack([way * .16 / (2 * np.pi) * 3, along * .10], 1), brown * streak[:, None])
    k = hers.BUN
    knot = shape(hers.knot, k - .062, k + .062, .0042, .5, brown * .94, most=1300)
    rng = np.random.default_rng(5)
    from model import tube
    loose = []
    for line_, wide, flat in hers.wisps(rng)[:11]:
        q, g, m_, _ = tube(line_, [float(v) * .9 for v in wide], 4)
        loose.append(Part(q, g, m_, tint=brown * 1.1))
    hair = join(mane, knot, *loose).turned(m, neck)
    skin = (.46, .35, .30)

    def bare(q):
        return blend(ball(q, (0, .150, -.002), (.066, .100, .086)), cone(q, (0, -.075, .012), (0, .060, .010), .052, .049), .03)
    face = shape(bare, np.array([-.11, -.10, -.12]), np.array([.11, .27, .11]), .012, .6, skin, most=520).turned(m, neck)
    things += [('Hair', 'hair', hair), ('Neck', 'skin', face)]
    # the shirt under it: its collar stands out of the cardigan
    a0 = clothes.tipped(np.array([0, 1.110, .030]), how); a1 = clothes.tipped(np.array([0, 1.235, .054]), how)
    ax = unit(a1 - a0)
    side = np.array([1., 0, 0]); fr = np.stack([side, ax, unit(np.cross(side, ax))], 1)
    things.append(('Shirt', 'weave', fold_collar(a0 + ax * .051, fr, .0610, (.40, .385, .36), high=.040, flare=.020)))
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


ALL = dict(crouched_owen=crouched, standing_lyle=lyle, bars_dell=dell, outline_ora=ora, lying_owen=owen, lying_amos=amos, cardigan_bed=lambda: woman('bed'), cardigan_desk=lambda: woman('desk'))

if __name__ == '__main__':
    for n in sys.argv[1:] or ALL:
        ALL[n]()
