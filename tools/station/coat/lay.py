"""Start pose: the coat as if somebody still filled it a little, elbows bent, collar up."""
import numpy as np
from scipy.spatial import cKDTree
import cut


def dist(q, curve, n=20000):
    c = cut.sample(np.asarray(curve, float), n)
    d, i = cKDTree(c).query(q)
    return d, c[i]


def rot(p, o, ax, a):
    ax = np.asarray(ax, float) / np.linalg.norm(ax)
    q = p - o
    c, s = np.cos(a), np.sin(a)
    c = np.asarray(c)[..., None]
    s = np.asarray(s)[..., None]
    return o + q * c + np.cross(np.broadcast_to(ax, q.shape), q) * s + ax * (q @ ax)[:, None] * (1 - c)


def layout(c, r=.055, arm=20.5, forward=(0., 0.), elbow=(50., 50.), lean=40., side=0., rs=.045, collar=35.,
        slouch=0.):
    uv = c.uv
    pn = c.pn
    X = np.zeros((len(uv), 3))
    P = cut.panels()
    N = np.pi * r / 2
    for name, sg in (('back', -1), ('front_l', 1), ('front_r', 1)):
        m = pn == name
        q = uv[m]
        E = dict(P[name])
        pre = '' if name == 'back' else 'f'
        sides = 'lr' if name == 'back' else name[-1]
        D = np.full(len(q), 9.)
        near = np.zeros_like(q)
        for k in sides:
            for e in (pre + 'side_' + k, pre + 'shoulder_' + k):
                d, p = dist(q, E[e])
                g = d < D
                D[g] = d[g]
                near[g] = p[g]
        ph = np.clip((N - D) / r, 0, np.pi / 2)
        far = (q - near) / np.maximum(D, 1e-6)[:, None]
        flat = np.where((near[:, 1] < .0305)[:, None], np.array([0, 1.]), np.c_[-np.sign(q[:, 0]), np.zeros(len(q))])
        k = np.clip(D / .02, 0, 1)[:, None]
        inward = far * k + flat * (1 - k)
        inward /= np.maximum(np.linalg.norm(inward, axis=1), 1e-6)[:, None]
        q2 = q + inward * (r * ph - r * np.sin(ph))[:, None]
        lap = np.exp(-(q[:, 0] / .05) ** 4) * np.clip(q[:, 1] / .03, 0, 1)
        X[m] = np.c_[q2[:, 0], -q2[:, 1], sg * r * np.cos(ph)
                + (.0075 * lap if name == 'front_l' else -.0075 * lap if name == 'front_r' else 0)]
    S = np.array([cut.SHOULDER, -.030 - (N - r)])
    for i, (k, sg) in enumerate((('sleeve_l', 1), ('sleeve_r', -1))):
        m = pn == k
        s_, t_ = uv[m, 0], uv[m, 1]
        a = np.abs(s_)
        e = np.interp(t_, [0, cut.CAP, .34, cut.SLEEVE], [cut.BICEP, cut.BICEP, cut.BICEP - .045 + .012, cut.WRIST])
        rr = np.minimum(rs, e / np.pi * .92)
        n = np.pi * rr / 2
        b = e - a
        ph1 = np.clip((n - a) / rr, 0, np.pi / 2)
        ph2 = np.clip((n - b) / rr, 0, np.pi / 2)
        w = a + (rr * ph1 - rr * np.sin(ph1)) - (rr * ph2 - rr * np.sin(ph2))
        z = np.sign(s_) * rr * np.minimum(np.cos(ph1), np.cos(ph2))
        psi = np.radians(arm)
        et = np.array([np.cos(psi), -np.sin(psi)])
        es = np.array([-np.sin(psi), -np.cos(psi)])
        # in the sleeve's own axes: along, across, thickness
        L = np.stack([t_, w, z], 1)
        be = np.radians(elbow[i])
        eb = np.array([.33, .085, 0])
        k_ = np.clip((L[:, 0] - .25) / .16, 0, 1)
        k_ = k_ * k_ * (3 - 2 * k_)
        # the forearm swings forward: about the axis across the sleeve, and a little up
        L = rot(L, eb, [0, 1, 0], -be * k_)
        fw = np.radians(forward[i])
        k_ = np.clip(L[:, 0] / .12, 0, 1)
        L = rot(L, np.array([.02, .1, 0]), [0, 1, 0], -fw * k_)
        p = S + et * L[:,:1] + es * L[:, 1:2]
        X[m] = np.c_[sg * p[:, 0], p[:, 1], L[:, 2]]
        # neckline as a space curve by arc length from the centre back
    nb = cut.bezier((0, 0), (.055, .0), (cut.NECK, -.022))
    fn = dict(P['front_l'])['fneck_l']
    ln = cut.arc(nb)[-1]
    s0 = np.r_[cut.arc(nb), ln + cut.arc(fn)[1:]]
    lift = N - r
    xy = np.concatenate([nb, fn[1:]])
    zz = np.interp(s0, [0, ln * .55, ln, ln * 1.5, s0[-1]], [-r, -r * .75, 0, r * .8, r])
    curve = np.c_[xy[:, 0], -xy[:, 1] - lift * np.exp(-((s0 - ln) / .03) ** 2), zz]

    def neck(u):
        return np.stack([np.interp(np.abs(u), s0, curve[:, i]) for i in range(3)], 1) * np.c_[np.where(u < 0, -1, 1),
                np.ones(len(u)), np.ones(len(u))]

    def rise(u):
        o = np.c_[np.sign(u) * np.interp(np.abs(u), [0, .09, .28], [0, .22, .10]), np.full(len(u), .95),
                np.interp(np.abs(u), [0, .05, .12, .28], [-.10, -.08, .05, .18])]
        return o / np.linalg.norm(o, axis=1)[:, None]
    # level, away from the neck
    def away(u):
        a = np.interp(np.abs(u), [0, .05, .10, .17, .29], [180., 150., 95., 40., 12.])
        a = np.radians(a)
        return np.c_[np.sign(u) * np.sin(a), np.zeros(len(u)), np.cos(a)]
    m = pn == 'collar'
    u = uv[m, 0]
    v = -uv[m, 1]
    X[m] = neck(u) + rise(u) * v[:, None]
    m = pn == 'leaf'
    q = uv[m] - np.array([0, cut.BOW])
    rad = np.hypot(q[:, 0], q[:, 1]) - cut.BOW
    u = np.arctan2(q[:, 0], -q[:, 1]) * cut.BOW
    phi = np.radians(collar) * np.clip(rad / .02, 0, 1)
    base = neck(u) + rise(u) * cut.STAND
    X[m] = base + (rise(u) * np.cos(phi)[:, None] + away(u) * np.sin(phi)[:, None]) * rad[:, None]
    out = np.zeros((c.n, 3))
    np.add.at(out, c.part, X)
    return out / np.bincount(c.part, minlength=c.n)[:, None]
