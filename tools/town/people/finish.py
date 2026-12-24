"""From what has been hung to something the game can draw: fewer triangles, a rim, and for
every corner how open it lies and which way light can reach it past the rest of the figure."""
import ctypes
import sys
from pathlib import Path

import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / 'storm/figure')]
import importlib.util

import sew
from glb import Model, ROOT, normals, unit
from sew import d_, i_, pd, pi

_spec = importlib.util.spec_from_file_location('storm_finish', HERE.parents[1] / 'storm/figure/finish.py')
storm = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(storm)
OUT = ROOT / 'game/town/people'


class Part:
    """points, normals, faces, the way the cloth runs to the right, metres of cloth, tint"""

    def __init__(s, p, f, n=None, uv=None, tint=1., t=None):
        s.p, s.f = np.asarray(p, float), np.asarray(f, int)
        s.n = normals(s.p, s.f) if n is None else unit(np.asarray(n, float))
        s.uv = np.zeros((len(s.p), 2)) if uv is None else np.asarray(uv, float)
        s.tint = np.array(np.broadcast_to(np.asarray(tint, float), (len(s.p), 3)))
        s.t = grain(s) if t is None else t
        s.breath = np.zeros((len(s.p), 3))
        s.edge = np.zeros((len(s.p), 2))        # see glb.py

    def turned(s, m, at=(0, 0, 0), about=(0, 0, 0)):
        q = Part.__new__(Part); q.__dict__.update(s.__dict__)
        q.p, q.n = (s.p - about) @ np.asarray(m).T + about + at, s.n @ np.asarray(m).T
        q.t = np.c_[s.t[:, :3] @ np.asarray(m).T, s.t[:, 3]]
        return q


def join(*parts):
    parts = [q for q in parts if q is not None]
    k = np.cumsum([0] + [len(q.p) for q in parts])
    o = Part.__new__(Part)
    for a in ('p', 'n', 'uv', 'tint', 't', 'breath', 'edge'):
        setattr(o, a, np.concatenate([getattr(q, a) for q in parts]))
    o.f = np.concatenate([q.f + i for q, i in zip(parts, k)])
    return o


def grain(s):
    """the way u runs, and the hand of the frame"""
    if not np.ptp(s.uv, axis=0).any():
        a = np.where(np.abs(s.n[:, 1:2]) < .8, [[0, 1., 0]], [[1., 0, 0]])
        return np.c_[unit(np.cross(a, s.n)), np.ones(len(s.p))]
    a, b = s.uv[s.f[:, 1]] - s.uv[s.f[:, 0]], s.uv[s.f[:, 2]] - s.uv[s.f[:, 0]]
    d = a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]
    P, Q = s.p[s.f[:, 1]] - s.p[s.f[:, 0]], s.p[s.f[:, 2]] - s.p[s.f[:, 0]]
    t = (P * b[:, 1:2] - Q * a[:, 1:2]) * np.sign(d)[:, None]
    u = (Q * a[:, :1] - P * b[:, :1]) * np.sign(d)[:, None]
    T, U = np.zeros_like(s.p), np.zeros_like(s.p)
    for i in range(3):
        np.add.at(T, s.f[:, i], t); np.add.at(U, s.f[:, i], u)
    T = unit(T - s.n * (T * s.n).sum(1, keepdims=True))
    # glTF: the second way is n x t times w, and the sheet's v runs down
    w = np.where((np.cross(s.n, T) * U).sum(1) > 0, 1., -1.)
    return np.c_[T, w]


def thinned(x, uv, f, target, lam=.012, n=None):
    """fewer faces of one sheet. Points stay where they are"""
    n = normals(x, f) if n is None else n
    out = np.zeros((len(f), 3), np.int32)
    k = len(x)
    a, b, p, m, q, t = d_(uv), i_(np.arange(k)), i_(np.zeros(k)), d_(n), d_(x), i_(f)
    m_ = storm.thinner().thin(k, pd(a), pi(b), pi(p), pd(m), k, pd(q), len(t), pi(t), target, lam, 1e9, pi(out))
    f = out[:m_].astype(int)
    use, inv = np.unique(f, return_inverse=True)
    return Part(x[use], inv.reshape(-1, 3), n[use], uv[use])


def borders(f):
    """rows of points along open edges"""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    key = {}
    for a, b in e:
        key[(a, b)] = 1
    follow = {a: b for a, b in e if (b, a) not in key}
    rows = []
    while follow:
        a, b = follow.popitem()
        row = [a, b]
        while row[-1] in follow:
            row.append(follow.pop(row[-1]))
        # what was popped from the middle of a row
        rows.append(row)
    joined = True
    while joined:
        joined = False
        for i in range(len(rows)):
            for j in range(len(rows)):
                if i != j and rows[i][-1] == rows[j][0]:
                    rows[i] += rows[j][1:]; rows.pop(j); joined = True
                    break
            if joined:
                break
    return rows


def rim(part, r=.0032, sides=5, tint=1., rows=None):
    """a rolled hem along every open edge"""
    out = []
    for row in rows or borders(part.f):
        closed = row[0] == row[-1]
        i = np.array(row[:-1] if closed else row)
        if len(i) < 6:
            continue
        p = part.p[i]
        d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0)) if closed else unit(np.gradient(p, axis=0))
        n = part.n[i]
        o = unit(np.cross(d, n)); n = np.cross(o, d)
        a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
        q = p[:, None] + r * (np.cos(a)[None, :, None] * o[:, None] + np.sin(a)[None, :, None] * n[:, None])
        m = np.cos(a)[None, :, None] * o[:, None] + np.sin(a)[None, :, None] * n[:, None]
        g = np.arange(q.shape[0] * sides).reshape(-1, sides)
        g = np.c_[g, g[:, :1]]
        if closed:
            g = np.r_[g, g[:1]]
        F = np.concatenate([np.stack([g[:-1, :-1], g[1:, :-1], g[1:, 1:]], -1).reshape(-1, 3), np.stack([g[:-1, :-1], g[1:, 1:], g[:-1, 1:]], -1).reshape(-1, 3)])
        Q, M = q.reshape(-1, 3), m.reshape(-1, 3)
        t = Q[F]
        flip = (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * M[F].mean(1)).sum(1) < 0
        F[flip] = F[flip][:, ::-1]
        s = Part(Q, F, M, (part.uv[i][:, None] + a[None, :, None] * r * [[[.3, .3]]]).reshape(-1, 2), np.asarray(tint) * np.repeat(part.tint[i], sides, 0))
        s.breath = np.repeat(part.breath[i], sides, 0)
        out.append(s)
    return out


# Which way the light comes ------------------------------------------------------

def around(count=196):
    i = np.arange(count) + .5
    y, a = 1 - 2 * i / count, np.pi * (1 + 5 ** .5) * i
    r = np.sqrt(1 - y * y)
    return np.stack([r * np.cos(a), y, r * np.sin(a)], 1)


def basis(d):
    x, y, z = d.T
    return np.stack([0 * x + 1, x, y, z, x * y, y * z, z * x, x * x - y * y, 3 * z * z - 1], 1)


def lifted(P, ground, deep=.035):
    """cloth sinks a few millimetres into whatever it lies on. From in there it would see nothing at all and be
    black: such a point looks from just outside of the box it is in. ground: boxes, twelve triangles each"""
    P = np.array(P, float)
    for box in np.asarray(ground, float).reshape(-1, 36, 3):
        lo, hi = box.min(0), box.max(0)
        if len(np.unique(box.round(6), axis=0)) != 8 or not np.isin(box.round(6), np.stack([lo, hi]).round(6)).all():
            continue                        # not a box that stands straight
        to = np.concatenate([P - lo, hi - P], 1)
        i = np.flatnonzero((to > -.002).all(1))
        side = to[i].argmin(1)
        near = to[i, side] < deep
        i, side = i[near], side[near]
        P[i, side % 3] = np.where(side < 3, lo[side % 3] - .002, hi[side % 3] + .002)
    return P


def visible(parts, ground=(), far=.9, off=.004, sunk=True):
    """for every corner of the parts: how open it lies (with the ground), and nine numbers of what
    cloth_sees() finds in every direction. ground: boxes it stands on, as triangles"""
    D = around()
    s = rtcore_scene.EmbreeScene()
    TriangleMesh(s, np.concatenate([q.p[q.f] for q in parts]).astype('f4'))
    g = None
    if len(ground):
        g = rtcore_scene.EmbreeScene(); TriangleMesh(g, np.asarray(ground, 'f4'))
    res = []
    M = basis(D)
    for q in parts:
        P = q.p + q.n * off
        Z = lifted(P, ground) if g is not None and sunk else P
        k = len(P)
        cos = q.n @ D.T
        V = np.zeros((k, len(D)), bool); G = np.ones((k, len(D)), bool)
        for j, d in enumerate(D):
            i = np.flatnonzero(cos[:, j] > .02)
            way = np.tile(d, (len(i), 1)).astype('f4')
            r = s.run(P[i].astype('f4'), way, output=1)
            V[i, j] = (r['primID'] < 0) | (r['tfar'] > far)
            if g is not None:
                r = g.run(Z[i].astype('f4'), way, output=1)
                G[i, j] = (r['primID'] < 0) | (r['tfar'] > .5)
        w = np.maximum(cos, 0)
        open_ = (w * (V & G)).sum(1) / w.sum(1)
        own = (w * V).sum(1) / w.sum(1)
        # below the horizon nobody asks. There it runs on as it was
        W = np.where(cos > .02, np.maximum(cos, .12), .012)
        T = np.where(cos > .02, V, own[:, None])
        A = np.einsum('kj,ja,jb->kab', W, M, M) + np.eye(9) * .05
        A[:, 0, 0] -= .05
        b = np.einsum('kj,ja->ka', W * T, M)
        res.append((open_, np.linalg.solve(A, b[..., None])[..., 0]))
    return res


def slab(at, half):
    """twelve triangles of a box, as ground"""
    s = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float) * half + at
    f = [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]
    return s[np.array(f)]


def soiled(q, much):
    """darkens a part where its own folds shut it in"""
    o = np.asarray(visible([q], (), .30)[0][0], float).reshape(len(q.p), -1).mean(1)
    _, same = np.unique((q.p / 1e-4).round().astype(np.int64), axis=0, return_inverse=True)
    same = same.ravel(); k = same.max() + 1
    o = np.bincount(same, o, k) / np.bincount(same, minlength=k)
    e = np.concatenate([same[q.f[:, [0, 1]]], same[q.f[:, [1, 2]]], same[q.f[:, [2, 0]]]])
    for _ in range(2):
        w = np.bincount(e[:, 0], minlength=k) + np.bincount(e[:, 1], minlength=k)
        o = .5 * o + .5 * (np.bincount(e[:, 0], o[e[:, 1]], k) + np.bincount(e[:, 1], o[e[:, 0]], k)) / np.maximum(w, 1)
    o = np.clip(o / np.percentile(o, 85), 0, 1)[same]
    q.tint = q.tint * (1 - much * (1 - o))[:, None]


def write(name, things, ground=(), far=.9, hide=()):
    """things: (node, stuff, part). hide: parts that only keep light away"""
    parts = [t[2] for t in things]
    light = visible(parts + list(hide), ground, far)
    m = Model()
    for q in parts:
        if getattr(q, 'dirt', 0.):  # what lies deep in a garment's own folds is darker for good
            soiled(q, q.dirt)
    for (node, stuff, q, *at), (open_, see) in zip(things, light):
        m.add(node, stuff, q.p, q.n, q.f, t=q.t, uv=q.uv, tint=q.tint, open_=open_, see=see, breath=q.breath, at=at[0] if at else (0, 0, 0), edge=q.edge)
    m.write(OUT / (name + '.glb'))
    return m
