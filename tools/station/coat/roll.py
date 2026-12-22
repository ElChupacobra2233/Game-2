"""One leaf of a collar that has rolled up under itself. What lies beyond a line is out of sight; the line is a round edge."""
import copy
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
import atlas
import cut


def places(uv):
    """on a leaf: how far along the fold from the middle of the neck, and how far from the fold"""
    return np.arctan2(uv[:, 0], cut.BOW - uv[:, 1]) * cut.BOW, np.hypot(uv[:, 0], cut.BOW - uv[:, 1]) - cut.BOW


def way(P):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]


def soft(s, v, wide=.011):
    """values along a border without what is shorter than a finger's breadth; the ends stay where they are"""
    out = np.empty_like(v)
    for i, a in enumerate(s):
        w = np.exp(-((s - a) / wide) ** 2 / 2) * np.gradient(s)
        A = np.c_[np.ones(len(s)), s - a]
        out[i] = np.linalg.solve((A * w[:, None]).T @ A, (A * w[:, None]).T @ v)[0]
    return out


def border(c):
    """points of the sheet along the line, from behind the hook to the front"""
    m = np.flatnonzero(c.roll & np.isin(np.arange(len(c.uv)), c.tri))
    return m[np.argsort(places(c.uv[m])[0])]


def up(c, x, line):
    """The coat without the cloth beyond a line of such places. Points beside the line move onto it, so that no triangle
    crosses it; roll tells which points lie on it."""
    c, x = copy.copy(c), x.copy()
    c.uv = c.uv.copy()
    reach = PchipInterpolator(*np.array(line).T, extrapolate=True)
    leaf = c.pn == 'leaf'
    u, d = places(c.uv)
    over = np.where(leaf & (u > line[0][0]), d - reach(u), -1.)
    e = np.concatenate([c.tri[:, [0, 1]], c.tri[:, [1, 2]], c.tri[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    e = e[leaf[e[:, 0]] & (over[e[:, 0]] * over[e[:, 1]] < 0)]
    # the nearer end of every edge that crosses, and for each point the nearest crossing
    t = over[e[:, 0]] / (over[e[:, 0]] - over[e[:, 1]])
    e, t = e[t <= .5], t[t <= .5]
    o = np.argsort(t)[::-1]
    to, by = np.arange(len(c.uv)), np.zeros(len(c.uv))
    to[e[o, 0]], by[e[o, 0]] = e[o, 1], t[o]
    m = np.unique(e[:, 0])
    c.uv[m] += (c.uv[to[m]] - c.uv[m]) * by[m, None]
    x[c.part[m]] += (x[c.part[to[m]]] - x[c.part[m]]) * by[m, None]
    over[m] = 0.
    c.tri = c.tri[over[c.tri].max(1) <= 0.]
    c.face = c.part[c.tri]
    c.roll = over == 0.
    # a roll bridges the small waves of the cloth it is made of
    run = border(c)
    P = x[c.part[run]]
    by = soft(way(P), P) - P
    near = np.flatnonzero(leaf & (over > -.03) & (over <= 0.))
    far, i = cKDTree(c.uv[run]).query(c.uv[near], k=4)
    w = 1 / (far + 1e-4)
    x[c.part[near]] += (by[i] * w[..., None]).sum(1) / w.sum(1)[:, None] * np.exp(-(far[:, :1] / .012) ** 2)
    return c, x


def pieces(c, run, closed):
    """a border cut where it goes over into the roll and back"""
    on = getattr(c, 'roll', np.zeros(len(c.uv), bool))[run]
    if not on.any():
        return [(run, closed, False)]
    a, b = np.flatnonzero(on)[[0, -1]]
    return [(r, False, k) for r, k in ((run[:a + 1], False), (run[a:b + 1], True), (run[b:], False)) if len(r) > 1]


def edge(B, S, turn=205., rings=9):
    """The roll itself: as thin as a hem behind the hook and where the front hem holds it, twice that between them."""
    c = S.c
    run = border(c)
    P = S.x[c.part[run]]
    s = way(P)
    # an even walk along the line
    a = np.linspace(0, s[-1], int(s[-1] / .0065) + 1)
    lay = lambda v: np.stack([np.interp(a, s, k) for k in soft(s, v).T], 1)
    unit = lambda v: v / np.linalg.norm(v, axis=1, keepdims=True)
    uv = np.stack([np.interp(a, s, k) for k in c.uv[run].T], 1)
    du = unit(np.gradient(uv, axis=0))
    inward = np.c_[-du[:, 1], du[:, 0]]
    inward *= np.sign((inward * ([0, cut.BOW] - uv)).sum(1).mean())
    P, N, T = lay(P), unit(lay(S.n[run])), lay(S.tu[run])
    out = P - S.at('leaf', uv + inward * .008)[0]
    out = soft(a, out)
    out = unit(out - N * (out * N).sum(1, keepdims=True))
    across = np.cross(N, out)
    r = .0021 + .0028 * np.clip(a / .07, 0, 1) * np.clip((a[-1] - a) / .03, 0, 1) ** .5
    k = len(a)
    p, n, t, st = [], [], [], []
    # it begins a little inside the edge of the cloth and a hair above it
    for g in np.radians(np.r_[-14., np.linspace(0, turn, rings)]):
        q = N * np.cos(g) + out * np.sin(g)
        f = out * np.cos(g) - N * np.sin(g)
        p.append(P + (q - N) * r[:, None] + (N * .0004 - out * .0006 if g < 0 else N * .0002))
        n.append(q)
        t.append(q * (T * N).sum(1, keepdims=True) + f * (T * out).sum(1, keepdims=True)
                + across * (T * across).sum(1, keepdims=True))
        st.append(atlas.sheet('leaf', uv - inward * (r * g)[:, None]) * atlas.SIDE)
    p, n = np.concatenate(p), np.concatenate(n)
    i = (np.arange(rings)[:, None] * k + np.arange(k - 1)).ravel()
    f = np.concatenate([np.stack([i, i + k, i + 1], 1), np.stack([i + 1, i + k, i + k + 1], 1)])
    g = (np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]) * n[f].sum(1)).sum(1)
    f[g < 0] = f[g < 0][:, ::-1]
    B.add(p, n, np.concatenate(st), f, np.concatenate(t), 0, np.median(S.hand[run]))
