"""Folds that have set in the rubber, in millimetres above the flat sheet. A few long ones fan out from the collar, one is
pressed along the top of each sleeve, short ones cross where the elbow has been bent the same way for years."""
import numpy as np
from scipy.spatial import cKDTree
import cut


def curve(a, b, bow, n=90, wave=0., ph=0.):
    """from a to b, bowed sideways, with a slow waver"""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    t = np.linspace(0, 1, n)[:, None]
    d = b - a
    s = np.array([-d[1], d[0]])
    return a + d * t + s * (bow * 4 * t * (1 - t) + wave * np.sin(t * 9 + ph))


def plan(name, r):
    """[(points, height, width of the crest, width of the skirt)]"""
    o = []
    U = r.uniform
    S = cut.SLEEVE
    B = cut.LENGTH
    if name in ('back', 'front_l', 'front_r'):
        sides = (-1, 1) if name == 'back' else ((1,) if name == 'front_l' else (-1,))
        for sg in sides:
            for k, u1 in enumerate((.055, .125, .195, .262)):
                v0 = U(.07, .20) + .03 * k
                u0 = .045 + .40 * u1 + U(-.01, .01)
                v1 = U(.70, .86) * B / .86
                o.append((curve((sg * u0, v0), (sg * (u1 + U(-.016, .016)), v1), U(-.035, .035), wave=.006,
                        ph=U(0, 6)), U(1.9, 3.0), U(.0042, .0060), U(.016, .024)))
                if U(0, 1) < .7:
                    v2 = U(.34, .52)
                    o.append((curve((sg * (u1 + U(.020, .036)), v2), (sg * (u1 + U(.018, .05)), v2 + U(.14, .26)),
                            U(-.05, .05)), U(1.0, 1.8), U(.0036, .0050), U(.011, .017)))
            # drawn from the arm down to the front
            for k in range(3):
                v0 = .20 + .035 * k + U(-.01, .01)
                o.append((curve((sg * (.262 - .012 * k), v0), (sg * (.15 - .02 * k + U(-.01, .01)), v0 + U(.07, .13)),
                        sg * U(.05, .14)), U(1.3, 2.1), U(.0036, .0048), U(.011, .016)))
    elif name.startswith('sleeve'):
        o.append((curve((.004, .055), (-.004, S - .140), U(-.012, .012), wave=.004, ph=U(0, 6)), 3.4, .0046, .020))
        for sg in (-1, 1):
            u = sg * U(.060, .082)
            o.append((curve((u, U(.13, .17)), (u * .86, S - U(.15, .21)), U(-.03, .03), wave=.005, ph=U(0, 6)),
                    U(1.6, 2.3), U(.0040, .0052), .017))
            # bent at the elbow
            for k in range(4):
                v = .268 + .040 * k + U(-.008, .008)
                w = .115 - .012 * abs(k - 1.5)
                o.append((curve((sg * w, v + U(-.012, .012)),
                        (sg * U(.006, .024), v + (.034 if k < 2 else -.030) + U(-.01, .01)), sg * U(-.16, .16)),
                        U(3.3, 4.8), U(.0056, .0074), U(.014, .021)))
            v = U(.44, .49)
            o.append((curve((sg * .085, v), (sg * .020, v + U(.07, .10)), sg * U(-.1, .1)), U(1.8, 2.7), .0050, .015))
            v = U(.10, .16)
            o.append((curve((sg * U(.09, .12), v), (sg * .03, v + U(.05, .09)), sg * U(-.1, .1)), U(1.9, 2.9), .0052,
                    .016))
    elif name == 'leaf':
        q = cut.panels()['leaf']
        p = np.concatenate([np.asarray(c) for _, c in q])
        lo, hi = p.min(0), p.max(0)
        c = (lo + hi) / 2
        for k in range(11):
            a = lo + (hi - lo) * np.array([(k + .5) / 11 + U(-.03, .03), U(.10, .4)])
            o.append((curve(a, a + np.array([U(-.06, .06), U(.04, .085)]), U(-.14, .14)), U(1.5, 2.6),
                    U(.0042, .0060), U(.013, .022)))
    return o


def folds(id, u, v, names, PX, noise, seed=71):
    H = np.zeros(u.shape, 'f4')
    near, far = noise
    for i, name in enumerate(names):
        r = np.random.default_rng([seed, i])
        m = id == i
        y, x = np.nonzero(m)
        q = np.stack([u[m], v[m]], 1).astype(float)
        jog = np.stack([near[m], far[m]], 1)
        h = np.zeros(len(q))
        for pts, hh, w, sk in plan(name, r):
            lo, hi = pts.min(0) - 3 * sk, pts.max(0) + 3 * sk
            g = np.flatnonzero((q > lo).all(1) & (q < hi).all(1))
            if not len(g):
                continue
            k = cut.sample(pts, 400)
            L = np.linalg.norm(np.diff(pts, axis=0), axis=1).sum()
            d, j = cKDTree(k).query(q[g] + jog[g] * np.array([[.0010, .0]]) + jog[g][:,::-1]
                    * np.array([[.0014, 0.]]))
            t = j / (len(k) - 1)
            d = np.where((j == 0) | (j == len(k) - 1), d * 1.0, d)
            taper = np.clip(t / .22, 0, 1) ** .8 * np.clip((1 - t) / .26, 0, 1) ** .8
            hs = hh * taper * (1 + .13 * jog[g, 0] + .10 * jog[g, 1])
            # one flank falls away faster than the other
            near_ = k[np.clip(j, 1, len(k) - 2)]
            tan = k[np.clip(j, 1, len(k) - 2) + 1] - near_
            side = np.sign(tan[:, 0] * (q[g, 1] - near_[:, 1]) - tan[:, 1] * (q[g, 0] - near_[:, 0]))
            s2 = np.where(side > 0, sk * 1.25, sk * .8)
            f = hs * (.52 * np.exp(-(d / w) ** 2) + .48 * np.exp(-(d / s2) ** 2))
            h[g] = np.maximum(h[g], f) + .35 * np.minimum(h[g], f)
        H[y, x] = h
    return H
