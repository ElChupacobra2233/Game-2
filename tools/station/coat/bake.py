"""What every point of a garment can see: the room, the desk lamp, the glass in the door, the lantern."""
import mitsuba as mi
import numpy as np
mi.set_variant('llvm_ad_rgb')
from scipy import ndimage
import clay
DESK = np.array([.1, 1.34, -.4])
PANE = np.array([0., 1.604, 7.976])
LAMP = np.array([.792, 1.700, 6.600])


def box(at, size):
    s = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * np.asarray(size) / 2 + np.asarray(
            at)
    f = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6],
            [0, 6, 4], [1, 5, 7], [1, 7, 3]])
    return s, f


def world(coats, extra=()):
    d = {'type': 'scene'}
    for i, (V, F) in enumerate(list(coats) + list(extra) + [box((-.955, 1.45, 6.), (.16, 2.95, 5.)),
            box((-.93, .47, 6.), (.12, .94, 5.))]):
        d[f'm{i}'] = clay.mesh(f'm{i}', V, F)
    return mi.load_dict(d)


def hidden(sc, o, d, t):
    r = mi.Ray3f(mi.Point3f(*np.asarray(o, 'f4').T), mi.Vector3f(*np.asarray(d, 'f4').T))
    r.maxt = mi.Float(np.broadcast_to(np.asarray(t, 'f4'), len(o)).copy())
    return np.array(sc.ray_test(r))


def frame(n):
    a = np.where(np.abs(n[:,:1]) < .8, [[1., 0, 0]], [[0, 1., 0]])
    u = np.cross(n, a)
    u /= np.linalg.norm(u, axis=1)[:, None]
    return u, np.cross(n, u)


def look(sc, p, n, sky=48, area=16, off=.0022, reach=.6, seed=1):
    """openness (cosine weighted), then the visible share of desk, glass and lantern"""
    rng = np.random.default_rng(seed)
    k = len(p)
    o = p + n * off
    u, v = frame(n)
    out = np.zeros((k, 4))
    m = int(np.sqrt(sky))
    for i in range(m):
        for j in range(m):
            a = (i + rng.random(k)) / m
            b = 2 * np.pi * (j + rng.random(k)) / m
            r = np.sqrt(a)
            d = u * (r * np.cos(b))[:, None] + v * (r * np.sin(b))[:, None] + n * np.sqrt(1 - a)[:, None]
            out[:, 0] += ~hidden(sc, o, d, reach)
    out[:, 0] /= m * m
    m = int(np.sqrt(area))
    for c, (at, s) in enumerate(((DESK, (.8, .46)), (PANE, (.39, .39)), (LAMP, (.05, .09)))):
        for i in range(m):
            for j in range(m):
                q = at + np.stack([((i + rng.random(k)) / m * 2 - 1) * s[0], ((j + rng.random(k)) / m * 2 - 1) * s[1],
                        np.zeros(k)], 1)
                d = q - o
                l = np.linalg.norm(d, axis=1)
                out[:, 1 + c] += ~hidden(sc, o, d / l[:, None], np.minimum(l, 2.5))
        out[:, 1 + c] /= m * m
    return out


def spread(im, hit):
    """carry the nearest value into the gutters"""
    i = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    return im[i[0], i[1]]


def vertices(sc, G):
    a = look(sc, G['p'], G['n'], 64, 16)
    b = look(sc, G['p'] - G['n'] * .0026, -G['n'], 64, 16, seed=9)
    return a, b
