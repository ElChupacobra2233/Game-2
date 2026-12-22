"""Elbows bent the same way for years fold in a zigzag, and a coat that hangs from its collar keeps long folds below it.
The solver pulls both nearly flat, so they are pressed into the finished drape as deep as the layers around them allow."""
import mitsuba as mi
import numpy as np
from scipy.spatial import cKDTree
mi.set_variant('llvm_ad_rgb')
import clay
from folds import curve
GAP = .0035
# from, to, bow, height, rise, fall, hollow; the zigzag of an elbow, seen on the flat sleeve
ELBOW = (((-.120, .262), (.112, .352), .07, .0165, .088, .0120, .55),
        ((.118, .366), (-.108, .436), .06, .0085, .050, .0105, .45),
        ((.105, .190), (-.112, .256), .05, .0065, .046, .0110, .35),
        ((-.100, .452), (.088, .515), .05, .0050, .036, .0100, .35))
# long folds of a front, mirrored for the other one
FRONT = (((.050, .150), (.092, .790), .035, .0085, .030, .0130, .30),
        ((.120, .200), (.176, .800), -.03, .0100, .034, .0140, .30),
        ((.200, .300), (.246, .770), .03, .0070, .028, .0130, .25))


def step(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def fold(q, a, b, bow, high, rise, fall, hollow, r):
    """a slow rise, a crest, a quick fall and a hollow; falls toward the cuff, or away from the opening"""
    P = curve(a, b, bow + r.uniform(-.03, .03), n=400, wave=r.uniform(.002, .005), ph=r.uniform(0, 6))
    d, j = cKDTree(P).query(q)
    j = np.clip(j, 1, len(P) - 2)
    t = P[j + 1] - P[j - 1]
    o = q - P[j]
    s = d * np.sign(t[:, 0] * o[:, 1] - t[:, 1] * o[:, 0]) * (1 if b[0] > a[0] else -1)
    g = j / len(P)
    up = np.exp(-(np.abs(s) / rise) ** 1.6)
    down = (1 + hollow) * np.exp(-(s / fall) ** 2) - hollow * np.exp(-(s / (fall * 3.2)) ** 2)
    return high * step(g / .24) * step((1 - g) / .24) * np.where(s < 0, up, down)


def room(scene, x, n, far=.08):
    """free way along the normal"""
    ray = mi.Ray3f(mi.Point3f(*(x + n * .0012).astype('f4').T), mi.Vector3f(*n.astype('f4').T))
    t = np.array(scene.ray_intersect_preliminary(ray).t)
    return np.where(np.isfinite(t), t, far).clip(0, far)


def press(c, x, deep, seed=0, near=(), card=None, verbose=True):
    """deep: how strongly, for each panel; near: points and faces of the coats beside this one"""
    n = clay.normals(x, c.face)
    scene = {'type': 'scene', 'cloth': clay.mesh('cloth', x, c.face)}
    for i, (p, f) in enumerate(near):
        scene[f'near{i}'] = clay.mesh(f'near{i}', p, f)
    scene = mi.load_dict(scene)
    most = (room(scene, x, n) - GAP).clip(0)
    least = -(room(scene, x, -n) - GAP).clip(0) * .5
    h, lift = np.zeros(c.n), np.zeros(c.n)
    line = np.stack([np.zeros(1401), np.linspace(0, .7, 1401)], 1)
    for i, (name, k) in enumerate(deep.items()):
        m = c.pn == name
        p = c.part[m]
        q = c.uv[m].copy()
        arm = name.startswith('sleeve')
        if not arm:
            q[:, 0] = np.abs(q[:, 0])
        made, mid = np.zeros(len(q)), np.zeros(len(line))
        for j, (a, b, *shape) in enumerate(ELBOW if arm else FRONT):
            r = np.random.default_rng([seed, i, j])
            a = np.array(a) + r.uniform(-.008, .008, 2)
            b = np.array(b) + r.uniform(-.008, .008, 2)
            shape[1] *= k * r.uniform(.85, 1.15)
            s = r.bit_generator.state
            made += fold(q, a, b, *shape, r)
            r.bit_generator.state = s
            mid += fold(line, a, b, *shape, r)
        if arm:
            # the side against the wall stays flat
            made *= step((n[p] @ np.array([.75, .0, -.66]) + .55) / .6)
            # the cloth that stands up in the folds is missing below them
            taken = np.concatenate([[0], np.cumsum(np.hypot(np.diff(line[:, 1]), np.diff(mid)) - np.diff(line[:, 1]))])
            lift[p] = .7 * np.interp(q[:, 1], line[:, 1], taken)
        h[p] = made
        if verbose:
            print(name, 'raised', h[p].max().round(4), 'sunk', h[p].min().round(4))
    if card is not None:
        at, y0, y1, z0, z1, _ = card
        held = (x[:, 1] > y0 - .012) & (x[:, 1] < y1 + .012) & (x[:, 2] > z0 - .012) & (x[:, 2] < z1 + .012)
        held &= n[:, 0] > .1
        most[held] = np.minimum(most[held], ((at - x[held, 0]) / n[held, 0]).clip(0))
    e = c.edge
    d = np.bincount(e.ravel(), minlength=c.n)
    for _ in range(6):
        h = np.clip(h, least, most)
        q = np.bincount(e[:, 0], h[e[:, 1]], c.n) + np.bincount(e[:, 1], h[e[:, 0]], c.n)
        h = h + .25 * (q / d - h)
    x = x + n * np.clip(h, least, most)[:, None]
    x[:, 1] += lift
    return x
