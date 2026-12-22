"""Models that game/world/relief.gd and game/world/task_chair.gd move: rigid parts by name, and cloth on bones.

One finish to a triangle. A vertex carries

	UV			the finish in the whole part, .125 plus half its metal behind the point, and its roughness
	COLOR		the pigment as displayed
	UV2			cloth: its place on the sheet. Hair: across and along the strands, in metres
	UV3			how open it lies, 0 to 1, and how thin it is (ears, noses, fingers let light through)
	UV4			fingers: which one, and how far down it from the knuckle. Everything else -1
	TANGENT		where the sheet runs to the right, or the way hair is combed
"""
import json
import struct
from pathlib import Path

import numpy as np

import finish
import flesh
from body import unit

CLOTH, HAIR, FACE, SKIN, BLACK, LIPS, METAL, EYE, VINYL = range(9)
f4 = lambda a: np.ascontiguousarray(a, '<f4')


def shown(hex_):
    return np.array([int(hex_[i:i + 2], 16) for i in (0, 2, 4)]) / 255


def across(n):
    """some direction along a face"""
    return unit(np.cross(n, np.where(np.abs(n[:, 1:2]) < .8, [[0, 1., 0]], [[1., 0, 0]])))


class Node:
    """everything that one node of the model carries"""

    def __init__(s, name):
        s.name, s.parts = name, []

    def add(s, p, f, finish_, tint, rough, metal=0., n=None, t=None, side=1., uv2=None, thin=0., finger=None, bone=None, material='Relief', shade=True, open_=None):
        p, f = np.asarray(p, float), np.asarray(f, int)
        n = finish.normals(p, f) if n is None else np.asarray(n, float)
        k = len(p)
        t = across(n) if t is None else unit(t - n * (t * n).sum(1, keepdims=True))
        s.parts.append(dict(p=p, f=f, n=n, t=np.c_[t, np.full(k, side)], uv=np.tile([finish_ + .125 + metal * .5, rough], (k, 1)), col=np.tile(shown(tint) if isinstance(tint, str) else tint, (k, 1)),
                            uv2=np.zeros((k, 2)) if uv2 is None else np.asarray(uv2, float), thin=np.broadcast_to(np.asarray(thin, float), (k,)).copy(),
                            finger=np.tile([-1., 0.], (k, 1)) if finger is None else finger, bone=bone, material=material, shade=shade, open=open_))
        return s.parts[-1]

    def shape(s, dist, lo, hi, step, share, *a, keep=None, thin=None, **kw):
        """a part that is a distance"""
        v, f, _ = flesh.skin(dist, lo, hi, step)
        if share < 1:
            v, f = flesh.fewer(v, f, share)
        if keep is not None:
            v, f = only(v, f[keep(v[f].mean(1))])
        n = flesh.normal(dist, v, step * .4)
        return s.add(v, f, *a, n=n, thin=0. if thin is None else thin(v), **kw)


def only(v, f, *more):
    use = np.unique(f)
    to = np.zeros(len(v), int)
    to[use] = np.arange(len(use))
    return (v[use], to[f], *(m[use] for m in more))


def strip(rows, close=False, cap=False):
    """faces between rows of points; close: a row bites its tail"""
    rows = np.asarray(rows, float)
    m, k, _ = rows.shape
    g = np.arange(m * k).reshape(m, k)
    if close:
        g = np.c_[g, g[:, 0]]
    a, b, c, d = g[:-1, :-1], g[:-1, 1:], g[1:, 1:], g[1:, :-1]
    f = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
    p = rows.reshape(-1, 3)
    if cap:
        p = np.concatenate([p, rows[0].mean(0, keepdims=True), rows[-1].mean(0, keepdims=True)])
        n = m * k
        f = np.concatenate([f, np.stack([np.full(k, n), g[0, 1:k + 1] if close else np.roll(g[0], -1), g[0, :k]], 1), np.stack([np.full(k, n + 1), g[-1, :k], g[-1, 1:k + 1] if close else np.roll(g[-1], -1)], 1)])
    return p, f


def outward(p, f, n):
    """wind faces so that they look where their normals point"""
    g = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    turn = (g * n[f].sum(1)).sum(1) < 0
    f = f.copy()
    f[turn] = f[turn][:, ::-1]
    return f


def tube(line, radius, sides=10, up=(0, 1., 0), cap=True, close=False):
    """a rod along a line. radius: a number, a list with one for each point, (width, height), or that for each point. returns p, f, n, along"""
    line = np.asarray(line, float)
    m = len(line)
    r = np.asarray(radius, float)
    r = np.broadcast_to(r if r.ndim != 1 or isinstance(radius, tuple) else r[:, None], (m, 2))
    d = unit(np.gradient(line, axis=0)) if not close else unit(np.roll(line, -1, 0) - np.roll(line, 1, 0))
    x = np.empty_like(line)
    last = np.cross(np.asarray(up, float), d[0])
    if np.linalg.norm(last) < 1e-3:
        last = np.cross([1., 0, .1], d[0])
    for i in range(m):
        last = unit(last - d[i] * (last @ d[i]))
        x[i] = last
    y = np.cross(d, x)
    a = np.arange(sides) / sides * 2 * np.pi
    c, s = np.cos(a)[None, :, None], np.sin(a)[None, :, None]
    rows = line[:, None] + x[:, None] * c * r[:, None, :1] + y[:, None] * s * r[:, None, 1:]
    n = unit(x[:, None] * c / np.maximum(r[:, None, :1], 1e-6) + y[:, None] * s / np.maximum(r[:, None, 1:], 1e-6)).reshape(-1, 3)
    t = np.repeat(d, sides, 0)
    if close:
        rows = np.concatenate([rows, rows[:1]])
        p, f = strip(rows, True)
        k = m * sides
        f = np.where(f >= k, f - k, f)
        p = p[:k]
    else:
        p, f = strip(rows, True)
    f = outward(p, f, n)
    if cap and not close:
        k = len(p)
        for i, w in ((0, -1), (m - 1, 1)):
            ring = np.arange(sides) + i * sides
            p, n, t = np.concatenate([p, p[ring], line[i:i + 1]]), np.concatenate([n, np.tile(d[i] * w, (sides + 1, 1))]), np.concatenate([t, np.tile(x[i], (sides + 1, 1))])
            g = np.stack([np.full(sides, k + sides), k + np.arange(sides), k + (np.arange(sides) + 1) % sides], 1)
            f = np.concatenate([f, outward(p, g, n)])
            k += sides + 1
    return p, f, n, t


def lathe(profile, at, way, sides=24, sharp=.75):
    """a turned part: (how far along, radius) from one end to the other. Corners sharper than that stay corners"""
    way = unit(np.asarray(way, float))
    x = unit(np.cross(way, [0, 1., .01] if abs(way[1]) < .8 else [1., 0, 0]))
    y = np.cross(way, x)
    q = np.asarray(profile, float)
    seg = np.diff(q, axis=0)
    out = np.stack([-seg[:, 1], seg[:, 0]], 1)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)          # normals of the pieces: (along, away)
    a = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.cos(a)[:, None] * x + np.sin(a)[:, None] * y
    P, N, F, k = [], [], [], 0
    for i in range(len(seg)):
        n0 = out[i] if i == 0 or out[i] @ out[i - 1] < sharp else out[i] + out[i - 1]
        n1 = out[i] if i == len(seg) - 1 or out[i] @ out[i + 1] < sharp else out[i] + out[i + 1]
        for j, m in ((i, n0), (i + 1, n1)):
            P.append(np.asarray(at) + way * q[j, 0] + ring * q[j, 1])
            N.append(unit(way * m[0] + ring * m[1]))
        g = np.arange(2 * (sides + 1)).reshape(2, -1) + k
        F += [np.stack([g[0, :-1], g[0, 1:], g[1, 1:]], 1), np.stack([g[0, :-1], g[1, 1:], g[1, :-1]], 1)]
        k += 2 * (sides + 1)
    P, N, F = np.concatenate(P), np.concatenate(N), np.concatenate(F)
    size = np.linalg.norm(np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]), axis=1)
    return P, outward(P, F[size > 1e-12], N), N


def block(at, size, turn=None, round_=.0):
    """a box, its edges broken"""
    turn = np.eye(3) if turn is None else np.asarray(turn, float)
    h = np.asarray(size, float) * .5
    b = min(round_, h.min() * .95)
    if b <= 0:
        P, N, F = [], [], []
        for i in range(3):
            for w in (-1, 1):
                j, l = (i + 1) % 3, (i + 2) % 3
                q = np.zeros((4, 3)); q[:, i] = w * h[i]
                q[:, j], q[:, l] = np.array([-1, 1, 1, -1]) * h[j], np.array([-1, -1, 1, 1]) * h[l]
                n = np.zeros(3); n[i] = w
                F += [[len(P) * 4 + a for a in g] for g in ((0, 1, 2), (0, 2, 3))]
                P.append(q); N.append(np.tile(n, (4, 1)))
        P, N, F = np.concatenate(P), np.concatenate(N), np.array(F)
    else:
        P, N, F, k = [], [], [], 0
        g = np.array([-1, -1, 1, 1.])
        for i in range(3):          # each side with a rim that leans over
            for w in (-1, 1):
                j, l = (i + 1) % 3, (i + 2) % 3
                inn, off = np.array([-1, -1, 1, 1.]), np.array([-1, 1, 1, -1.])
                a = np.array([-h[j], -h[j] + b, h[j] - b, h[j]]); c = np.array([-h[l], -h[l] + b, h[l] - b, h[l]])
                A, C = np.meshgrid(a, c, indexing='ij')
                q = np.zeros((16, 3)); q[:, j], q[:, l] = A.ravel(), C.ravel()
                rim = (np.abs(A.ravel()) > h[j] - b * .5) | (np.abs(C.ravel()) > h[l] - b * .5)
                q[:, i] = w * np.where(rim, h[i] - b * .42, h[i])
                n = np.zeros((16, 3)); n[:, i] = w
                n[:, j] = np.where(np.abs(A.ravel()) > h[j] - b * .5, np.sign(A.ravel()) * .75, 0)
                n[:, l] = np.where(np.abs(C.ravel()) > h[l] - b * .5, np.sign(C.ravel()) * .75, 0)
                m = np.arange(16).reshape(4, 4) + k
                for u in range(3):
                    for v in range(3):
                        F += [[m[u, v], m[u + 1, v], m[u + 1, v + 1]], [m[u, v], m[u + 1, v + 1], m[u, v + 1]]]
                P.append(q); N.append(unit(n)); k += 16
        P, N, F = np.concatenate(P), np.concatenate(N), np.array(F)
        P[:] = np.where(np.abs(P) > h - b * .5, np.sign(P) * np.minimum(np.abs(P), h - b * .16), P)
    F = outward(P, F, N)
    return P @ turn.T + at, F, N @ turn.T


def seam_free(way, f, *data):
    """split triangles where an angle jumps from pi to -pi. returns the angle, the faces and the other columns"""
    q = way[f]
    bad = q.max(1) - q.min(1) > np.pi
    low = np.unique(f[bad][q[bad] < 0])
    to = np.arange(len(way)); to[low] = len(way) + np.arange(len(low))
    f = f.copy()
    g = f[bad]
    f[bad] = np.where(way[g] < 0, to[g], g)
    return (np.r_[way, way[low] + 2 * np.pi], f, *(np.concatenate([d, d[low]]) for d in data))


# How open everything lies

def openness(nodes, places, rays=96, far=.45, near=.0008):
    """nodes: Node -> its place in the pose that decides, as (turn, origin). A part keeps an openness it already has"""
    solid, todo = [], []
    for s, (m, o) in zip(nodes, places):
        for q in s.parts:
            p, n = q['p'] @ m.T + o, q['n'] @ m.T
            if q['shade']:
                solid.append((p, q['f']))
            if q['open'] is None:
                todo.append((q, p, n))
    shade = finish.Shade(solid)
    for q, p, n in todo:
        a = shade.open(p + n * .0016, n, rays, off=near, far=far)
        f = q['f']
        for _ in range(2):
            sum_, k = np.zeros(len(p)), np.zeros(len(p))
            for i, j in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
                np.add.at(sum_, f[:, i], a[f[:, j]]); np.add.at(k, f[:, i], 1)
            a = .5 * a + .5 * sum_ / np.maximum(k, 1)
        q['open'] = a


# The file

def save(path, nodes, bones=None, empty=()):
    """nodes with parts, empty: names of nodes without any. bones: name -> (place, turn); parts of a node on bones carry their shares"""
    blobs, views, acc, mats = [], [], [], []

    def put(a, comp, kind, target=34962, mm=False, norm=False):
        b = a.tobytes(); b += b'\0' * (-len(b) % 4)
        view = dict(buffer=0, byteOffset=sum(map(len, blobs)), byteLength=len(b))
        if target:
            view['target'] = target
        views.append(view)
        q = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
        if mm:
            q.update(min=[float(x) for x in a.min(0)], max=[float(x) for x in a.max(0)])
        if norm:
            q['normalized'] = True
        acc.append(q); blobs.append(b)
        return len(acc) - 1
    tree, meshes, top, count = [], [], [], {}
    k = len(bones) if bones else 0
    if bones:
        from scipy.spatial.transform import Rotation
        tree.append(dict(name='bones', children=list(range(1, k + 1)))); top.append(0)
        for b, (o, m) in bones.items():
            q = [float(v) for v in Rotation.from_matrix(m).as_quat()]
            tree.append(dict(name=b, translation=[float(v) for v in o], rotation=q))
    skins = []
    for s in nodes:
        prims = []
        for mat in dict.fromkeys(q['material'] for q in s.parts):
            if mat not in mats:
                mats.append(mat)
            parts = [q for q in s.parts if q['material'] == mat]
            col = lambda key: np.concatenate([q[key] for q in parts])
            off = np.cumsum([0] + [len(q['p']) for q in parts])
            f = np.concatenate([q['f'] + o for q, o in zip(parts, off)])
            at = dict(POSITION=put(f4(col('p')), 5126, 'VEC3', mm=True), NORMAL=put(f4(col('n')), 5126, 'VEC3'), TANGENT=put(f4(col('t')), 5126, 'VEC4'),
                      TEXCOORD_0=put(f4(col('uv')), 5126, 'VEC2'), TEXCOORD_1=put(f4(col('uv2')), 5126, 'VEC2'),
                      TEXCOORD_2=put(f4(np.c_[col('open'), col('thin')]), 5126, 'VEC2'), TEXCOORD_3=put(f4(col('finger')), 5126, 'VEC2'),
                      COLOR_0=put((np.c_[col('col'), np.ones(off[-1])].clip(0, 1) * 65535 + .5).astype('<u2'), 5123, 'VEC4', norm=True))
            if parts[0]['bone'] is not None:
                w = col('bone')
                joint = np.argsort(-w, 1, kind='stable')[:, :4]
                w = np.take_along_axis(w, joint, 1)
                w = np.where(w < .02, 0, w); joint = np.where(w > 0, joint, 0)
                w = w / w.sum(1, keepdims=True)
                if w.shape[1] < 4:
                    w, joint = np.pad(w, ((0, 0), (0, 4 - w.shape[1]))), np.pad(joint, ((0, 0), (0, 4 - joint.shape[1])))
                at['WEIGHTS_0'] = put(f4(w), 5126, 'VEC4')
                at['JOINTS_0'] = put(np.where(w > 0, joint + 1, 0).astype('u1'), 5121, 'VEC4')
            index = put(f.astype('<u4').reshape(-1, 1), 5125, 'SCALAR', 34963)
            prims.append(dict(attributes=at, indices=index, material=mats.index(mat)))
            count[s.name] = count.get(s.name, 0) + len(f)
        meshes.append(dict(name=s.name, primitives=prims))
        node = dict(name=s.name, mesh=len(meshes) - 1)
        if s.parts[0]['bone'] is not None:
            node['skin'] = 0
        top.append(len(tree)); tree.append(node)
    for name in empty:
        top.append(len(tree)); tree.append(dict(name=name))
    if bones:
        back = np.tile(np.eye(4), (k + 1, 1, 1))
        for i, (o, m) in enumerate(bones.values()):
            back[i + 1, :3, :3], back[i + 1, :3, 3] = m.T, -m.T @ o
        skins = [dict(joints=list(range(k + 1)), skeleton=0, inverseBindMatrices=put(f4(back.transpose(0, 2, 1).reshape(-1, 16)), 5126, 'MAT4', None))]
    d = dict(asset=dict(version='2.0', generator=Path(path).stem), scene=0, scenes=[dict(nodes=top)], nodes=tree, meshes=meshes, materials=[dict(name=m, pbrMetallicRoughness={}) for m in mats],
             accessors=acc, bufferViews=views, buffers=[dict(byteLength=sum(map(len, blobs)))])
    if skins:
        d['skins'] = skins
    j = json.dumps(d, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    b = b''.join(blobs)
    out = struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b
    Path(path).write_bytes(out)
    print(Path(path).name, sum(count.values()), 'triangles', count, len(out) // 1024, 'kB', flush=True)
