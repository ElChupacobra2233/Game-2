"""The set that years of wear leave in rubbered cotton: rest angles for the hinges."""
import numpy as np
import cut
FLIP = ('front_l', 'front_r', 'sleeve_r')


def noise(p, scale, seed):
    """smooth gradient noise in the plane"""
    r = np.random.default_rng(seed)
    n = 64
    a = r.uniform(0, 2 * np.pi, (n, n))
    g = np.stack([np.cos(a), np.sin(a)], -1)
    q = p / scale + r.uniform(0, 30, 2)
    i = np.floor(q).astype(int)
    f = q - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    o = 0
    for dx in (0, 1):
        for dy in (0, 1):
            G = g[(i[:, 0] + dx) % n, (i[:, 1] + dy) % n]
            w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1])
            o = o + w * (G * (f - np.array([dx, dy]))).sum(1)
    return o * 1.5


def angles(P, H):
    x1, x2, x3, x4 = (P[H[:, i]] for i in range(4))
    e = x2 - x1
    n1 = np.cross(x1 - x3, x2 - x3)
    n2 = np.cross(x2 - x4, x1 - x4)
    l = np.linalg.norm(e, axis=1)
    return np.arctan2((np.cross(n1, n2) * e).sum(1) / l, (n1 * n2).sum(1))


def crease(q, a, b, bow, high, w=.0045, wide=.020):
    """a fold line from a to b: steep on both sides, gone two centimetres further on and towards its ends"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    l = np.hypot(*d)
    d /= l
    p = q - a
    t = p @ d / l
    o = p @ np.array([-d[1], d[0]]) - bow * l * 4 * t * (1 - t)
    end = np.clip(np.minimum(t, 1 - t) / .22 + .15, 0, 1)
    return high * wide * np.exp(-np.sqrt(o * o + w * w) / wide) * end * end * (3 - 2 * end)


def marks(name, seed):
    """[(from, to, bow, steepness)]: where this panel has been folded for years. Positive ones stand out."""
    r = np.random.default_rng(seed)
    U = r.uniform
    o = []

    def about(at, turn, long, high, bow=.12):
        d = np.array([np.cos(turn), np.sin(turn)]) * long / 2
        o.append((np.asarray(at) - d, np.asarray(at) + d, U(-bow, bow), high))
    if name.startswith('sleeve'):
        E = .335
        # inside of the elbow: creases that run round the arm and die out behind
        for k in range(6):
            t = (k - 2.5) / 2.5
            about((.115 + U(-.02, .02), E + .040 * t + U(-.006, .006)), .55 * t + U(-.15, .15), U(.11, .18),
                    (-1 if k % 2 else 1) * U(.35, .62), .06)
        for k in range(3):
            about((-.12 + U(-.03, .03), E + U(-.05, .05)), U(-.6, .6), U(.06, .11), (-1) ** k * U(.22, .40))
        # drawn from the armpit, wrung on the forearm
        for k in range(4):
            about((U(.05, .19) * (-1) ** k, U(.13, .24)), (-1) ** k * U(.5, 1.2), U(.08, .15), U(-1, 1) * .20 + .2 * (-1) ** k)
        for k in range(6):
            about((U(-.13, .13), U(.42, cut.SLEEVE - .09)), U(-1.1, 1.1), U(.05, .13), U(.16, .40) * (1 if U(0, 1) < .6 else -1))
        o.append(((.004, .05), (-.006, cut.SLEEVE - .10), .004, .26))
    elif name == 'back':
        for v, h in ((.37, -.24), (.585, .22), (.70, -.16)):
            for k in range(3):
                u = -.24 + .24 * k + U(-.03, .03)
                about((u, v + U(-.012, .012)), U(-.10, .10), U(.15, .24), h * U(.6, 1.3), .03)
        o.append(((.003, .10), (-.004, .80), .004, -.20))
        for sg in (-1, 1):
            for k in range(3):
                about((sg * U(.14, .25), .30 + .06 * k + U(-.02, .02)), sg * U(.5, 1.1), U(.10, .20), (-1) ** k * U(.18, .36))
        for k in range(9):
            about((U(-.30, .30), U(.12, .82)), U(0, np.pi), U(.05, .13), U(.14, .34) * (1 if U(0, 1) < .5 else -1))
    elif name.startswith('front'):
        sg = 1 if name[-1] == 'l' else -1
        # the lap, from years at the wheel
        for k in range(4):
            about((sg * U(.12, .24), .46 + .055 * k + U(-.012, .012)), sg * U(-.55, .15), U(.12, .22), (-1) ** k * U(.22, .42))
        for k in range(3):
            about((sg * U(.16, .26), .20 + .05 * k + U(-.01, .01)), sg * U(.6, 1.2), U(.09, .17), (-1) ** k * U(.18, .36))
        for k in range(6):
            about((sg * U(.05, .30), U(.14, .82)), U(0, np.pi), U(.05, .12), U(.14, .32) * (1 if U(0, 1) < .5 else -1))
    elif name == 'leaf':
        for k in range(5):
            a = U(-.30, .30) / cut.BOW
            t = cut.BOW + U(.03, .09)
            about((t * np.sin(a), cut.BOW - t * np.cos(a)), a + np.pi / 2 + U(-.7, .7), U(.04, .08), U(-.22, .22))
    return o


def relief(c, crumple=1., seed=5):
    """height above the flat pattern, outwards positive, for every pattern point"""
    uv, pn = c.uv, c.pn
    z = np.zeros(len(uv))
    for i, name in enumerate(c.names):
        m = pn == name
        q = uv[m]
        k = seed * 100 + i * 7
        # crushed cloth: broad dents, then the lines where it was folded hard
        amp = .55 + .45 * np.clip(noise(q, .25, k + 3) * 2 + .3, 0, 1)
        h = amp * (.0040 * noise(q, .11, k) + .0016 * noise(q, .052, k + 1) + .0006 * noise(q, .030, k + 4))
        if name in ('collar', 'leaf'):
            h *= .5
        for a, b, bow, high in marks(name, k + 5):
            h += crease(q + .004 * np.stack([noise(q, .05, k + 8), noise(q, .05, k + 9)], 1), a, b, bow, high)
        z[m] = crumple * h
    return z


def rest(c, H, crumple=1., seed=5, fold=2.5, side=.5, under=.6, shoulder=.5):
    """rest angle for every hinge"""
    z = relief(c, crumple, seed)
    key = {}
    ang = np.zeros(len(H))
    # inside a panel: angles of the lifted pattern
    for i, name in enumerate(c.names):
        m = c.panel == i
        P = np.full((c.n, 3), np.nan)
        u = c.uv[m]
        P[c.part[m]] = np.c_[u[:, 0], u[:, 1] * (-1 if name in FLIP else 1), z[m]]
        # the two undersides share particles: keep them apart
        if name.startswith('sleeve'):
            e = c.edges[(name, 'underb_' + name[-1])]
            bad = c.part[e]
            ok = ~np.isin(H, bad).any(1)
        else:
            ok = np.ones(len(H), bool)
        a = angles(np.nan_to_num(P, nan=0.), H)
        g = ok & ~np.isnan(P[H].sum((1, 2)))
        ang[g] = a[g]

    def seam(name, edge, phi):
        p = c.part[c.edges[(name, edge)]]
        s = {(min(a, b), max(a, b)) for a, b in zip(p[:-1], p[1:])}
        g = np.array([(min(a, b), max(a, b)) in s for a, b in H[:,:2]])
        ang[g] = phi
    sg = SIGN
    for k in 'lr':
        seam('back', 'side_' + k, sg * side)
        seam('sleeve_' + k, 'underf_' + k, sg * under)
        seam('back', 'shoulder_' + k, sg * shoulder)
        seam('back', 'arm_' + k, 0.)
        seam('front_' + k, 'farm_' + k, 0.)
    # the leaf lies over the stand
    seam('collar', 'cfold', -sg * fold)
    return ang
# a roof seen from outside has this sign
_P = np.array([[0, 0, 0], [0, 1, 0], [-1, .5, -.5], [1, .5, -.5]], float)
SIGN = np.sign(angles(_P, np.array([[0, 1, 2, 3]]))[0])
