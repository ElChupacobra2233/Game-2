"""Clay pictures of a model, to judge a shape before it goes into the game.

    python tools/town/people/look.py game/town/people/seated_sol_wall.glb out.png [angle ...]

Angles in degrees round the figure, 180 is from behind. A lamp stands to the side.
"""
import json
import struct
import sys

import numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from PIL import Image


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def read(path):
    """points, normals, faces and colour of everything in a file"""
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    d = json.loads(b[20:20 + n]); body = b[28 + n:]
    kind = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; wide = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)

    def get(i):
        a = d['accessors'][i]; v = d['bufferViews'][a['bufferView']]
        return np.frombuffer(body, kind[a['componentType']], a['count'] * wide[a['type']], v['byteOffset'] + a.get('byteOffset', 0)).reshape(a['count'], -1)
    P, N, F, C, k = [], [], [], [], 0
    for node in d['nodes']:
        if 'mesh' not in node:
            continue
        for q in d['meshes'][node['mesh']]['primitives']:
            p = get(q['attributes']['POSITION']).astype(float) + node.get('translation', [0, 0, 0])
            P.append(p); N.append(get(q['attributes']['NORMAL']).astype(float)); F.append(get(q['indices']).reshape(-1, 3).astype(int) + k)
            c = get(q['attributes']['COLOR_0'])
            C.append(c / (65535. if c.dtype == np.uint16 else 255.)); k += len(p)
    return np.concatenate(P), np.concatenate(N), np.concatenate(F), np.concatenate(C)


def picture(p, f, n=None, eye=(0, 1.4, 3), at=(0, .6, 0), fov=34, size=(420, 520), lamp=(-2.2, 2.2, 1.5), rays=12, floor=None, tone=None, light=1.1, around=.45, seed=1):
    """one clay picture. floor: height of level ground"""
    p, f = np.asarray(p, float), np.asarray(f, int)
    n = None if n is None else np.asarray(n, float)
    if floor is not None:
        k = len(p)
        p = np.r_[p, [[-6, floor, -6], [6, floor, -6], [6, floor, 6], [-6, floor, 6]]]
        f = np.r_[f, [[k, k + 2, k + 1], [k, k + 3, k + 2]]]
        if n is not None:
            n = np.r_[n, np.tile([0, 1., 0], (4, 1))]
    s = rtcore_scene.EmbreeScene(); TriangleMesh(s, p[f].astype('f4'))
    w, h = size
    eye, at = np.array(eye, float), np.array(at, float)
    z = unit(at - eye); x = unit(np.cross(z, [0, 1., 0])); y = np.cross(x, z)
    t = np.tan(np.radians(fov) / 2)
    u, v = np.meshgrid((np.arange(w) + .5) / w * 2 - 1, 1 - (np.arange(h) + .5) / h * 2)
    d = unit(z + u[..., None] * t * w / h * x + v[..., None] * t * y).reshape(-1, 3)
    o = np.tile(eye, (len(d), 1))
    r = s.run(o.astype('f4'), d.astype('f4'), output=1)
    hit = r['primID'] >= 0
    img = np.zeros((len(d), 3)) + [.03, .035, .045]
    i = r['primID'][hit]
    q = o[hit] + d[hit] * r['tfar'][hit][:, None]
    a, b, c = p[f[i, 0]], p[f[i, 1]], p[f[i, 2]]
    m = unit(np.cross(b - a, c - a))
    if n is not None:
        e1, e2, g = b - a, c - a, q - a
        d11, d12, d22, d31, d32 = (e1 * e1).sum(1), (e1 * e2).sum(1), (e2 * e2).sum(1), (g * e1).sum(1), (g * e2).sum(1)
        den = np.maximum(d11 * d22 - d12 * d12, 1e-20)
        l1, l2 = (d22 * d31 - d12 * d32) / den, (d11 * d32 - d12 * d31) / den
        k = unit(n[f[i, 0]] * (1 - l1 - l2)[:, None] + n[f[i, 1]] * l1[:, None] + n[f[i, 2]] * l2[:, None])
        m = np.where((k * m).sum(1, keepdims=True) < 0, -k, k)
    face = unit(np.cross(b - a, c - a)); face *= np.sign(-(face * d[hit]).sum(1, keepdims=True))
    m = np.where((m * d[hit]).sum(1, keepdims=True) > 0, -m, m)
    start = q + face * .002
    rng = np.random.default_rng(seed)
    L = np.array(lamp, float)
    sun = np.zeros(len(q))
    for _ in range(max(2, rays // 3)):
        way = L + rng.normal(0, .07, (len(q), 3)) - q
        far = np.linalg.norm(way, axis=1); way /= far[:, None]
        g = s.run(start.astype('f4'), way.astype('f4'), output=1)
        sun += ((g['primID'] < 0) | (g['tfar'] > far)) * np.maximum(0, (way * m).sum(1)) * 6. / (far ** 2 + .5)
    sun /= max(2, rays // 3)
    sky = np.zeros(len(q))
    for _ in range(rays):
        way = unit(rng.normal(size=(len(q), 3))); way = unit(way + m)
        g = s.run(start.astype('f4'), way.astype('f4'), output=1)
        sky += (g['primID'] < 0) | (g['tfar'] > 1.2)
    sky /= rays
    base = np.ones((len(q), 3)) * [.40, .41, .41] if tone is None else tone(i, q)
    img[hit] = base * (light * sun[:, None] * [1., .86, .66] + around * sky[:, None] * [.75, .88, 1.])
    img = np.clip(img / (img + .55) * 1.5, 0, 1) ** (1 / 2.2)
    return Image.fromarray((img.reshape(h, w, 3) * 255 + .5).astype('uint8'))


def row(p, f, n=None, angles=(180, 215, 145, 90, 0), far=None, high=1.45, **kw):
    lo, hi = p.min(0), p.max(0)
    mid = (lo + hi) * .5
    far = far or max(1.9, 1.55 * np.linalg.norm(hi - lo))
    all_ = []
    for a in angles:
        r = np.radians(a)
        eye = [mid[0] + np.sin(r) * far, lo[1] + high, mid[2] + np.cos(r) * far]
        side = [mid[0] + np.sin(r - .9) * 2.3, lo[1] + 1.9, mid[2] + np.cos(r - .9) * 2.3]
        all_.append(picture(p, f, n, eye, mid, lamp=side, **kw))
    out = Image.new('RGB', (sum(i.width for i in all_), all_[0].height))
    x = 0
    for i in all_:
        out.paste(i, (x, 0)); x += i.width
    return out


if __name__ == '__main__':
    p, n, f, c = read(sys.argv[1])
    kw = dict(angles=[float(a) for a in sys.argv[3:]]) if len(sys.argv) > 3 else {}
    row(p, f, n, floor=min(0., p[:, 1].min()), **kw).save(sys.argv[2])
