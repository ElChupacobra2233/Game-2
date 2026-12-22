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


def ridge(d, w=.006):
    return -np.sqrt(d * d + w * w)


def relief(c, crumple=1., seed=5):
    """height above the flat pattern, outwards positive, for every pattern point"""
    uv, pn = c.uv, c.pn
    z = np.zeros(len(uv))
    for i, name in enumerate(c.names):
        m = pn == name
        q = uv[m]
        h = np.zeros(m.sum())
        k = seed * 100 + i * 7
        # crushed cloth: broad dents and a few sharp ridges
        a = noise(q, .11, k)
        b = noise(q, .052, k + 1)
        s = noise(q, .075, k + 2)
        r = (1 - np.abs(s) * 2.6).clip(0, 1) ** 2
        amp = .55 + .45 * np.clip(noise(q, .25, k + 3) * 2 + .3, 0, 1)
        c3 = noise(q, .030, k + 4)
        h += crumple * amp * (.0040 * a + .0016 * b + .0016 * r + .0005 * c3)
        x, y = q[:, 0], q[:, 1]
        if name.startswith('sleeve'):
            # pressed edge along the top of the arm
            h += .52 * ridge(x, .004)
            e = np.interp(y, [0, cut.CAP, .36, cut.SLEEVE], [cut.BICEP, cut.BICEP, cut.BICEP - .03, cut.WRIST])
            # elbow: creases that run round the inside of the arm and die out behind
            for j, (t, sl, am) in enumerate(((.30, .20, 1.), (.335, -.12, 1.25), (.365, .08, 1.), (.41, -.25, .7))):
                d = y - (t + sl * (np.abs(x) - .10) + .008 * noise(q, .05, k + 9 + j))
                f = np.exp(-((x - .12) / .085) ** 2)
                h += crumple * am * .55 * f * np.where(j % 2, 1, -1) * ridge(d, .005) * np.exp(-(d / .05) ** 2)
            # gathers above the cuff
            h += .0025 * crumple * np.exp(-((y - cut.SLEEVE + .05) / .018) ** 2) * np.sin(
                    x * 150 + noise(q, .05, k + 5) * 3)
        # kept folded over a rail
        if name == 'back':
            h += .10 * ridge(y - .36 - .05 * x, .005) - .08 * ridge(x - .004, .005)
        if name.startswith('front'):
            h += .08 * ridge(y - .40 + .03 * x, .005)
        z[m] = h
    return z


def gather(c):
    """the stitching above the cuffs draws the cloth together"""
    k = np.ones(len(c.edge))
    P = np.full((c.n, 2), np.nan)
    tag = np.zeros(c.n, int)
    for i, name in enumerate(c.names):
        m = c.panel == i
        u = c.uv[m]
        if name.startswith('sleeve'):
            g = np.exp(-((u[:, 1] - (cut.SLEEVE - .05)) / .007) ** 2)
            P[c.part[m]] = np.c_[g, u[:, 0]]
    a, b = c.edge.T
    g = np.minimum(P[a, 0], P[b, 0])
    along = np.abs(P[a, 1] - P[b, 1]) / c.rest
    q = np.nan_to_num(g * np.clip(along, 0, 1), nan=0.)
    return 1 - .13 * q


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
