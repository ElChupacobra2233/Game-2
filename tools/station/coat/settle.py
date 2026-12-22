"""A coat goes on the hook: laid out as worn, hung clear of the wall, let back against it, then sewn again in finer
cloth."""
import time
import numpy as np
import lay, wear, tidy
from hang import Coat, run, body_frame
HOOK = (-.80, 1.645, 5.78)


def tether(c, Hk, loop=.045, half=.028):
    e = c.edges[('back', 'neck_l')]
    er = c.edges[('back', 'neck_r')]
    a = c.part[e[np.argmin(np.abs(c.uv[e][:, 0] - half))]]
    b = c.part[er[np.argmin(np.abs(c.uv[er][:, 0] + half))]]
    g = c.geodesic([a, b]) + loop
    return np.arange(c.n), np.repeat(np.array(Hk)[None], c.n, 0), g * 1.002


def stage(c, x, v, ang, Hk, B, frames, thick, quiet=False, **kw):
    H, k = c.hinges(B)
    tv, an, tl = tether(c, Hk)
    kw.setdefault('friction', .5)
    c.order = np.argsort(np.minimum(tl[c.edge[:, 0]], tl[c.edge[:, 1]]), kind='stable')
    if ang is None:
        ang = np.zeros(len(H))
    t = time.time()
    x, v, ang, q = run(c, x, v, H, k, ang, frames=frames, thick=thick, anchor=an, tv=tv, tl=tl, **kw)
    d = np.linalg.norm(x[c.edge[:, 0]] - x[c.edge[:, 1]], axis=1) / c.rest
    if not quiet:
        print(f'  {c.n} points, {frames} frames, {time.time()-t:.0f} s,',
                f'still moving {np.linalg.norm(v,axis=1).mean():.4f} m/s', np.quantile(d, [.01, .99]).round(3),
                x.min(0).round(3), x.max(0).round(3), flush=True)
    return x, v, ang


def dress(h=.022, B=5e-5, creep=.5, yield_=None, frames=25, seed=7, crumple=1., wseed=5, fold=2.5, **pose):
    """the coat as worn: relaxed, with the creases of the elbows kept"""
    if yield_ is None:
        yield_ = 20. * h
    c = Coat(h, seed)
    H, k = c.hinges(B)
    c.rest = c.rest * wear.gather(c)
    x = lay.layout(c, **pose)
    c.order = np.arange(len(c.edge))
    none = np.zeros((0, 3))
    x, v, ang, q = run(c, x, np.zeros_like(x), H, k, wear.rest(c, H, crumple, wseed, fold=fold), frames=frames,
            thick=min(.013, .62 * h), anchor=none, tv=np.zeros(0), tl=np.zeros(0), gravity=0., damp=12., visc=.3,
            wall=-9., push=9., creep=creep, yield_=yield_)
    return c, x, ang


def hang_up(P, h=.0135, thick=.0098, frames=(50, 40, 100, 56, 16), Hk=HOOK, card=None, limit=None, quiet=False, **kw):
    P = dict(P)
    th = P.pop('theta')
    out = P.pop('out', .09)
    roll = P.pop('roll', 0.)
    B = P.setdefault('B', 1.2e-4)
    c, x, ang = dress(h=h, **P)
    w = onhook(c, x, th, Hk, out=out, roll=roll)
    v = np.zeros_like(w)
    # hung clear of the wall first, so that the collar can fall over, then let back against it
    w, v, ang = stage(c, w, v, ang, Hk, B, frames[0], thick, gravity=6., damp=2.5, back=.5, quiet=quiet, **kw)
    n = 8
    far = max(.0, -.868 - float(w[:, 0].min()) + .004)
    for i in range(n):
        w, v, ang = stage(c, w, v, ang, Hk, B, frames[1] // n, thick, damp=2., back=far * (1 - (i + 1) / n),
                quiet=quiet or i < n - 1, **kw)
    w, v, ang = stage(c, w, v, ang, Hk, B, frames[2], thick, damp=1., quiet=quiet, **kw)
    if card is not None or limit is not None:
        n = 8
        top = w[:, 0].max()
        for i in range(n):
            t = (i + 1) / n
            q = {}
            if limit is not None:
                q['push'] = min(9., top + (limit - top) * t)
            if card is not None:
                q['card'] = (top + .05 + (card[0] - top - .05) * t,) + tuple(card[1:])
            w, v, ang = stage(c, w, v, ang, Hk, B, frames[3] // n, thick, damp=3., quiet=quiet or i < n - 1, **q,
                    **kw)
        w, v, ang = stage(c, w, v, ang, Hk, B, frames[4], thick, damp=2., quiet=quiet, **q, **kw)
    return c, w, v, ang


def onhook(c, x, theta, Hk, out=.09, down=.0, roll=0.):
    L, U, F = body_frame(np.radians(theta))
    nb = c.part[c.edges[('back', 'neck_l')][0]]
    q = x - x[nb]
    a = np.radians(roll)
    q = np.c_[q[:, 0] * np.cos(a) - q[:, 1] * np.sin(a), q[:, 0] * np.sin(a) + q[:, 1] * np.cos(a), q[:, 2]]
    w = q[:,:1] * L + q[:, 1:2] * U + q[:, 2:] * F + np.array(Hk) + np.array([out, -.045 - down, 0])
    return w


def smooth(c, x, n=4):
    e = c.edge
    d = np.bincount(e.ravel(), minlength=c.n)
    for k in range(n):
        for f in (.5, -.52):
            q = np.zeros_like(x)
            np.add.at(q, e[:, 0], x[e[:, 1]])
            np.add.at(q, e[:, 1], x[e[:, 0]])
            x = x + f * (q / d[:, None] - x)
    return x


def refine(c0, x0, P, h, thick, frames=(20, 60, 12), Hk=HOOK, keep=(0., 0.), **kw):
    """the same hanging coat with finer cloth; keep: how far sleeves and body stay set in the shape they have"""
    P = dict(P)
    [P.pop(k, None) for k in ('theta', 'out', 'roll')]
    B = P.setdefault('B', 1.2e-4)
    c, _, ang = dress(h=h, frames=20, **P)
    x = c.transfer(c0, x0)
    v = np.zeros_like(x)
    if max(keep) > 0:
        H, _ = c.hinges(B)
        now = wear.angles(smooth(c, x, 3), H)
        first = np.zeros(c.n, int)
        first[c.part] = np.arange(len(c.part))
        arm = np.char.startswith(c.pn.astype(str), 'sleeve')[first][H].any(1)
        k = np.where(arm, keep[0], keep[1])
        ang = ang * (1 - k) + np.clip(now, -1.2, 1.2) * k
    x, v, ang = stage(c, x, v, ang, Hk, B, frames[0], thick * .75, damp=8., visc=.3, **kw)
    x, v, ang = stage(c, x, v, ang, Hk, B, frames[1], thick, damp=2., **kw)
    x, v, ang = stage(c, x, v, ang, Hk, B, frames[2], thick, damp=30., visc=.4, **kw)
    return (c, x, v, ang) if max(keep) > 0 else (c, x, v)

# the receipt that gets pinned to the amber coat keeps the cloth behind it
CARD = (-.724, 1.131, 1.273, 5.668, 5.884, .8)


def finer(P, c, x, levels=((.0125, 40), (.0088, 40)), Hk=HOOK, card=CARD, keep=(.8, .35), limit=-.605, quiet=False,
        **kw):
    """the same drape in finer cloth, step by step, mended where layers have crossed"""
    x = tidy.untangle(c, x, quiet=quiet)
    B = P.get('B', 1.2e-4)
    q = {'card': card} if card else {}
    for h, fr in levels:
        lim = max(float(x[:, 0].max()) + .001, limit)
        c, x, v, ang = refine(c, x, P, h, .72 * h, frames=(15, fr, 8), Hk=Hk, push=lim, keep=keep, quiet=quiet, **q,
                **kw)
        x = tidy.untangle(c, x, quiet=quiet)
    # let the mended places settle
    for r in range(5):
        x, v, ang = stage(c, x, np.zeros_like(x), ang, Hk, B, 4, .72 * c.h, damp=30., visc=.4, quiet=True, push=lim,
                **q, **kw)
        x = tidy.untangle(c, x, quiet=quiet)
    return c, x


def lean(c, x, v, ang, B, H0, H1, solid, frames=(90, 30), limit=-.605, r=.011, quiet=False):
    """slid along the rail from H0 to H1 until it rests against the points in `solid`"""
    r = np.full(len(solid), r)
    n = 15
    H0 = np.asarray(H0, float)
    H1 = np.asarray(H1, float)
    near = solid[(solid[:, 2] > x[:, 2].min() - abs(H1 - H0)[2] - .05)]
    r = r[:len(near)]
    for i in range(n):
        t = (i + 1) / n
        t = t * t * (3 - 2 * t)
        x, v, ang = stage(c, x, v, ang, H0 + (H1 - H0) * t, B, frames[0] // n, .72 * c.h, damp=3.,
                quiet=quiet or i < n - 1, push=limit, solid=near, solid_r=r)
    x, v, ang = stage(c, x, v, ang, H1, B, frames[1], .72 * c.h, damp=2., quiet=quiet, push=limit, solid=near,
            solid_r=r)
    return x, v, ang
