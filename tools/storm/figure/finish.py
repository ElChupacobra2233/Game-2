"""From a drape to something the game can draw: fewer triangles, all panels on
one square sheet, and the folds that were lost written on it.

A figure is a list of parts. Every vertex carries

	UV		its place on the sheet
	COLOR	a tint as displayed, and in alpha how much of the sky it sees
	UV2		what it is made of plus the share it sees of the lamp behind it,
			and the share it sees of the lamp in front

The sheet holds two slopes (right and up, .5 is flat), cavity and wear.
"""
import ctypes
import subprocess
from pathlib import Path

import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from scipy import ndimage
from scipy.spatial.transform import Rotation

import sew
from body import unit
from sew import KEEP, LIB, d_, i_, pd, pi

THIN = Path(__file__).resolve().parents[2] / 'station/coat/thin.cpp'
STEEP = 1.25            # the slope at either end of a channel


def thinner():
    made = KEEP / 'thin.so'
    if not made.exists() or made.stat().st_mtime < THIN.stat().st_mtime:
        subprocess.run(['g++', '-O2', '-shared', '-fPIC', '-o', str(made), str(THIN)], check=True)
    lib = ctypes.CDLL(str(made))
    lib.thin.argtypes = [ctypes.c_int, sew.PD, sew.PI, sew.PI, sew.PD, ctypes.c_int, sew.PD, ctypes.c_int, sew.PI, ctypes.c_int, ctypes.c_double, ctypes.c_double, sew.PI]
    return lib


def normals(x, face):
    n = np.cross(x[face[:, 1]] - x[face[:, 0]], x[face[:, 2]] - x[face[:, 0]])
    out = np.zeros_like(x)
    for i in range(3):
        for k in range(3):
            out[:, k] += np.bincount(face[:, i], n[:, k], len(x))
    return unit(out)


def thin(c, x, target, tri=None, lam=.012):
    """faces of a cloth that keep its shape and its pattern"""
    tri = c.tri if tri is None else tri
    n = normals(x, c.face)[c.part]
    out = np.zeros((len(tri), 3), np.int32)
    a, b, p, m, q, t = d_(c.uv), i_(c.part), i_(c.panel), d_(n), d_(x), i_(tri)
    k = thinner().thin(len(a), pd(a), pi(b), pi(p), pd(m), c.n, pd(q), len(t), pi(t), target, lam, 1e9, pi(out))
    return out[:k].astype(int)


class Atlas:
    """panels laid side by side on a square, in metres"""

    def __init__(s, side, pixels=1024, gap=6):
        s.side, s.pixels, s.gap = side, pixels, gap / pixels * side
        s.at, s.top = {}, np.zeros(pixels)

    def lay(s, boxes):
        """boxes: name -> (low corner, high corner), the tallest first and each as high up as it goes"""
        for name, (lo, hi) in sorted(boxes.items(), key=lambda b: -(b[1][1] - b[1][0])[1]):
            w, h = hi - lo + 2 * s.gap
            n = int(np.ceil(w / s.side * s.pixels))
            assert n <= s.pixels, name
            free = np.array([s.top[i:i + n].max() for i in range(0, s.pixels - n + 1, 4)])
            i = int(free.argmin()) * 4
            y = free.min()
            assert y + h <= s.side + 1e-9, 'the sheet is full at ' + str(name)
            s.top[i:i + n] = y + h
            s.at[name] = np.array([i / s.pixels * s.side, y]) + s.gap - lo

    def uv(s, names, uv):
        off = np.zeros((len(uv), 2))
        for k, v in s.at.items():
            off[names == k] = v
        return (uv + off) / s.side


def paint(uv, tri, values, pixels):
    k = values.shape[-1]
    xy, val = d_(uv[tri].reshape(-1, 6) * pixels), d_(values[tri].reshape(len(tri), -1))
    out, hit = np.zeros((pixels, pixels, k)), np.zeros((pixels, pixels), np.uint8)
    LIB.paint(len(tri), pd(xy), pd(val), k, pixels, pixels, pd(out), hit.ctypes.data_as(ctypes.POINTER(ctypes.c_uint8)))
    return out, hit > 0


def runs(uv, p, tri, n):
    """the direction in which the sheet runs to the right, at every pattern point"""
    a, b = uv[tri[:, 1]] - uv[tri[:, 0]], uv[tri[:, 2]] - uv[tri[:, 0]]
    d = a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]
    P, Q = p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]]
    t = (P * b[:, 1:2] - Q * a[:, 1:2]) / np.where(np.abs(d) < 1e-12, 1e-12, d)[:, None]
    w = np.abs(d)[:, None]
    out = np.zeros_like(p)
    for i in range(3):
        np.add.at(out, tri[:, i], t * w)
    side = np.sign(d)[0]
    out = unit(out - n * (out * n).sum(1, keepdims=True))
    return out, side


def slopes(fine, coarse_n, coarse_t, side):
    """a direction as slopes in the frame of the thinned mesh. The sheet's v runs down, so up is the other way"""
    b = np.cross(coarse_n, coarse_t) * side
    up = np.maximum((fine * coarse_n).sum(-1), .15)
    return np.stack([(fine * coarse_t).sum(-1) / up, (fine * b).sum(-1) / up], -1)


def spread(img, hit):
    """carry the rim of every panel out over the gaps"""
    i = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    return img[tuple(i)]


# Light that reaches a place past the rest of the figure

class Shade:
    def __init__(s, parts):
        s.scene = rtcore_scene.EmbreeScene()
        TriangleMesh(s.scene, np.concatenate([v[f] for v, f in parts]).astype('f4'))

    def free(s, p, d, far=1e30):
        r = s.scene.run(p.astype('f4'), d.astype('f4'), output=1)
        return (r['primID'] < 0) | (r['tfar'] > far)

    def open(s, p, n, rays=96, off=.002, far=1.2, seed=3):
        """the share of what lies before a face that nothing of the figure hides"""
        rng = np.random.default_rng(seed)
        t1 = unit(np.cross(n, np.where(np.abs(n[:, :1]) < .8, [[1., 0, 0]], [[0, 1., 0]])))
        t2 = np.cross(n, t1)
        sum_ = np.zeros(len(p))
        for k in range(rays):
            u, a = (k + rng.random(len(p))) / rays, 2 * np.pi * rng.random(len(p))
            r = np.sqrt(u)
            d = t1 * (r * np.cos(a))[:, None] + t2 * (r * np.sin(a))[:, None] + n * np.sqrt(1 - u)[:, None]
            sum_ += s.free(p + n * off, d, far)
        return sum_ / rays

    def lamp(s, p, n, way, wide=5., rays=24, off=.003, seed=5):
        """the share of a lamp that far off, so many degrees wide, that a place can see"""
        rng = np.random.default_rng(seed)
        way = unit(np.asarray(way, float))
        sum_ = np.zeros(len(p))
        for k in range(rays):
            sum_ += s.free(p + n * off, unit(way + rng.normal(0, np.radians(wide) * .6, (len(p), 3))))
        return sum_ / rays


# Cloth that is not smooth

def cloud(shape, metres, size, seed, power=1.8):
    """noise of which nothing is larger than size, 0 on average and 1 in spread"""
    rng = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(shape[0], metres / shape[0])[:, None], np.fft.rfftfreq(shape[1], metres / shape[1])[None])
    band = np.where(f > 0, np.maximum(f, 1 / size) ** -power, 0) * (1 - np.exp(-(f * size) ** 4))
    a = np.fft.irfft2(np.fft.rfft2(rng.normal(size=shape)) * band, shape)
    return a / a.std()


def ridges(shape, metres, size, seed):
    """a net of creases, 1 along a crease"""
    a = cloud(shape, metres, size, seed) + .35 * cloud(shape, metres, size * .4, seed + 1)
    return np.exp(-(a / .10) ** 2)


# The file

def save(path, name, p, n, t, uv, tint, open_, uv2, f):
    import importlib.util
    spec = importlib.util.spec_from_file_location('glb', THIN.parent / 'glb.py')
    glb = importlib.util.module_from_spec(spec); spec.loader.exec_module(glb)
    return glb.write(path, name, p, n, t, uv, np.c_[tint, open_], f, uv2)


def save_boned(path, name, p, n, t, uv, tint, open_, uv2, f, bones, joint, weight):
    """the same with bones: name -> its place and turn while the cloth was hung. None hangs on another"""
    import json
    import struct
    blobs, views, acc = [], [], []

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
    f4 = lambda a: np.ascontiguousarray(a, '<f4')
    at = dict(POSITION=put(f4(p), 5126, 'VEC3', mm=True), NORMAL=put(f4(n), 5126, 'VEC3'), TANGENT=put(f4(t), 5126, 'VEC4'),
              TEXCOORD_0=put(f4(uv), 5126, 'VEC2'), TEXCOORD_1=put(f4(uv2), 5126, 'VEC2'),
              COLOR_0=put((np.c_[tint, open_].clip(0, 1) * 65535 + .5).astype('<u2'), 5123, 'VEC4', norm=True), WEIGHTS_0=put(f4(weight), 5126, 'VEC4'))
    index = put(f.astype('<u4').reshape(-1, 1), 5125, 'SCALAR', 34963)
    k = len(bones)
    back = np.tile(np.eye(4), (k + 1, 1, 1))
    nodes = [dict(name='bones', children=list(range(1, k + 1)))]
    for i, (b, (o, m)) in enumerate(bones.items()):
        back[i + 1, :3, :3], back[i + 1, :3, 3] = m.T, -m.T @ o
        x, y, z, w = Rotation.from_matrix(m).as_quat()
        nodes.append(dict(name=b, translation=[float(v) for v in o], rotation=[float(x), float(y), float(z), float(w)]))
    nodes.append(dict(name=name, mesh=0, skin=0))
    joint = joint + 1
    at['JOINTS_0'] = put(joint.astype('u1'), 5121, 'VEC4')
    bind = put(f4(back.transpose(0, 2, 1).reshape(-1, 16)), 5126, 'MAT4', None)
    d = dict(asset=dict(version='2.0', generator='figures.py'), scene=0, scenes=[dict(nodes=[0, k + 1])], nodes=nodes,
             meshes=[dict(name=name, primitives=[dict(attributes=at, indices=index)])], skins=[dict(joints=list(range(k + 1)), skeleton=0, inverseBindMatrices=bind)],
             accessors=acc, bufferViews=views, buffers=[dict(byteLength=sum(map(len, blobs)))])
    j = json.dumps(d, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    b = b''.join(blobs)
    out = struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b
    Path(path).write_bytes(out)
    return len(out)
