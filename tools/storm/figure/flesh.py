"""Skin over rounded shapes: hands, a head, boots, a receiver.

Every part is a distance in metres, parts are blended where flesh is one piece
and only touch where it is not. The skin is taken off a grid, so the grid
decides how many triangles there are and the shapes decide the normals.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

from body import unit


def cone(p, a, b, ra, rb, flat=None):
    """distance to a rounded cone; flat: a direction and how much thinner it is that way"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    if flat is not None:
        way, k = unit(flat[0]), flat[1]
        s = lambda q: q + np.multiply.outer((q - a) @ way, way) * (1 / k - 1)
        return cone(s(p), a, s(b[None])[0], ra, rb) * min(k ** .5, 1.)
    d = b - a
    l2 = d @ d
    if l2 < 1e-14:
        return np.linalg.norm(p - a, axis=-1) - ra
    l = np.sqrt(l2)
    t = (p - a) @ d / l2
    q = p - a - t[..., None] * d
    away = np.linalg.norm(q, axis=-1)
    k = np.clip((ra - rb) / l, -.95, .95)
    t = np.clip(t - away * k / np.sqrt(1 - k * k) / l, 0, 1)
    return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)


def ball(p, c, r, turn=None):
    """a stretched ball, exact enough near its skin"""
    q = p - np.asarray(c, float)
    if turn is not None:
        q = q @ np.asarray(turn, float)
    r = np.asarray(r, float)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / r ** 2, axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def blend(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def carve(a, b, k):
    """a without b"""
    h = np.maximum(k - np.abs(a + b), 0) / k
    return np.maximum(a, -b) + h * h * h * k / 6


def chain(p, points, radii, k=.004):
    d = None
    for i in range(len(points) - 1):
        e = cone(p, points[i], points[i + 1], radii[i], radii[i + 1])
        d = e if d is None else blend(d, e, k)
    return d


def noise(p, scale, seed):
    """smooth noise, about -1 to 1"""
    g = gaussian_filter(np.random.default_rng(seed).standard_normal((24, 24, 24)), .8, mode='wrap')
    return map_coordinates(g / g.std(), np.moveaxis((np.asarray(p) / scale + 100.) % 24, -1, 0), order=3, mode='grid-wrap')


def skin(shape, lo, hi, step, relax=2, chunk=60):
    """surface net: one point in every cell the surface passes through. shape: points -> distance"""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    d = np.empty(n, 'f4')
    for i in range(0, n[0], chunk):
        q = np.stack(np.meshgrid(ax[0][i:i + chunk], ax[1], ax[2], indexing='ij'), -1)
        d[i:i + chunk] = shape(q)
    s = d < 0
    m = n - 1
    corner = np.stack(np.meshgrid([0, 1], [0, 1], [0, 1], indexing='ij'), -1).reshape(-1, 3)
    count = sum(s[c[0]:c[0] + m[0], c[1]:c[1] + m[1], c[2]:c[2] + m[2]].astype(np.int8) for c in corner)
    cells = np.argwhere((count > 0) & (count < 8))
    index = np.full(m, -1, int)
    index[tuple(cells.T)] = np.arange(len(cells))
    acc, k = np.zeros((len(cells), 3)), np.zeros(len(cells))
    for a in corner:
        for i in range(3):
            if a[i]:
                continue
            b = a.copy(); b[i] = 1
            da, db = d[tuple((cells + a).T)], d[tuple((cells + b).T)]
            hit = (da < 0) != (db < 0)
            t = da / np.where(hit, da - db, 1)
            q = a + np.eye(3)[i] * t[:, None]
            acc[hit] += q[hit]
            k += hit
    v = lo + (cells + acc / k[:, None]) * step
    faces = []
    for i in range(3):
        j, l = (i + 1) % 3, (i + 2) % 3
        e = [slice(None)] * 3; e[i] = slice(0, -1)
        g = [slice(None)] * 3; g[i] = slice(1, None)
        edge = np.argwhere(s[tuple(e)] != s[tuple(g)])
        edge = edge[(edge[:, j] > 0) & (edge[:, l] > 0) & (edge[:, j] < m[j]) & (edge[:, l] < m[l])]
        way = s[tuple(edge.T)]
        q = []
        for a, b in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = edge.copy(); c[:, j] += a; c[:, l] += b
            q.append(index[tuple(c.T)])
        q = np.stack(q, 1)
        q[~way] = q[~way][:, ::-1]
        # the shorter diagonal
        a, b = np.linalg.norm(v[q[:, 0]] - v[q[:, 2]], axis=1), np.linalg.norm(v[q[:, 1]] - v[q[:, 3]], axis=1)
        q[a > b] = np.roll(q[a > b], 1, 1)
        faces += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    f = np.concatenate(faces)
    for _ in range(relax):          # even the points out along the skin, then back onto it
        e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
        w = np.bincount(e.ravel(), minlength=len(v))
        c = np.stack([np.bincount(e[:, 0], v[e[:, 1], i], len(v)) + np.bincount(e[:, 1], v[e[:, 0], i], len(v)) for i in range(3)], 1) / w[:, None]
        v = v + .6 * (c - v)
        v = v - normal(shape, v, step * .5) * shape(v)[:, None]
    return v, f, normal(shape, v, step * .35)


def normal(shape, v, h=.0006):
    g = np.stack([shape(v + np.eye(3)[i] * h) - shape(v - np.eye(3)[i] * h) for i in range(3)], 1)
    return unit(g)


# A right hand. The wrist is at the origin, fingers along +y, the back of the
# hand to +z and the thumb to -x. A left one is the same with x turned round.

ROOT = dict(index=(-.0255, .0905, .0020), middle=(-.0045, .0945, .0045), ring=(.0150, .0885, .0025), little=(.0320, .0780, -.0030))
BONES = dict(index=(.0450, .0265, .0225), middle=(.0500, .0305, .0230), ring=(.0460, .0285, .0230), little=(.0360, .0215, .0205))
GIRTH = dict(index=(.0108, .0098, .0086, .0070), middle=(.0110, .0100, .0088, .0072), ring=(.0104, .0094, .0083, .0068), little=(.0092, .0083, .0074, .0061))
THUMB = dict(root=(-.0210, .0200, -.0085), bones=(.0465, .0345, .0290), girth=(.0135, .0125, .0112, .0088))


def spin(axis, deg):
    a = np.radians(deg)
    x, y, z = unit(axis)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def fingers(grip):
    """joints of every finger; grip: name -> three bends in degrees and how far it is spread"""
    out = {}
    for n, root in ROOT.items():
        bend = grip.get(n, (15, 25, 15, 0))
        m = spin([0, 0, 1], -bend[3] if len(bend) > 3 else 0)
        at, pts = np.array(root, float), [np.array(root, float)]
        for l, b in zip(BONES[n], bend[:3]):
            m = m @ spin([1, 0, 0], -b)
            at = at + m @ [0, l, 0]
            pts.append(at)
        out[n] = np.array(pts)
    t = grip.get('thumb', dict(out=38, down=28, bend=(12, 14), roll=0))
    m = spin([0, 0, 1], t['out']) @ spin([1, 0, 0], -t['down'])
    side = spin([0, 1, 0], t.get('roll', 0) + 55)
    at, pts = np.array(THUMB['root']), [np.array(THUMB['root'])]
    for l, b in zip(THUMB['bones'], (0,) + tuple(t['bend'])):
        m = m @ side @ spin([1, 0, 0], -b) @ side.T
        at = at + m @ [0, l, 0]
        pts.append(at)
    out['thumb'] = np.array(pts)
    return out


def hand(grip, slim=1., cuff=.045):
    """distance to the hand and a stretch of forearm"""
    J = fingers(grip)

    def shape(p):
        palm = None
        for n, (x, r) in dict(index=(-.0120, .0118), middle=(-.0030, .0122), ring=(.0060, .0116), little=(.0145, .0108)).items():
            e = cone(p, (x, .012, -.001), J[n][0] * [1, 1, 1] - [0, .002, .0015], .0140 * slim, r * slim)
            palm = e if palm is None else blend(palm, e, .012)
        palm = blend(palm, ball(p, (-.0140, .040, -.0125), (.0150 * slim, .0300, .0125), spin([0, 0, 1], 22)), .012)      # the ball of the thumb
        palm = blend(palm, ball(p, (.0190, .038, -.0110), (.0115 * slim, .0330, .0110)), .012)
        palm = blend(palm, ball(p, (.0020, .078, -.0085), (.0290 * slim, .0110, .0085)), .010)
        palm = blend(palm, cone(p, (0, -cuff, 0), (0, .012, 0), .0255 * slim, .0245 * slim, ((0, 0, 1), .72)), .016)
        for n in ROOT:              # knuckles stand up under the skin
            palm = blend(palm, ball(p, J[n][0] + [0, -.002, .0042], (.0072, .0085, .0060)), .007)
        d = palm
        for n in ROOT:
            g = np.array(GIRTH[n]) * slim
            q = J[n]
            f = cone(p, q[0], q[1], g[0], g[1] * .97)
            f = blend(f, cone(p, q[1], q[2], g[1], g[2] * .97), .003)
            f = blend(f, cone(p, q[2], q[3] - unit(q[3] - q[2]) * g[3], g[2], g[3]), .003)
            for i, w in ((1, 1.06), (2, 1.05)):
                f = blend(f, ball(p, q[i], (g[i] * w,) * 3), .002)
            d = np.minimum(d, blend(palm, f, .008))
        q, g = J['thumb'], np.array(THUMB['girth']) * slim
        f = blend(cone(p, q[0], q[1], g[0], g[1]), cone(p, q[1], q[2], g[1] * .96, g[2]), .005)
        f = blend(f, cone(p, q[2], q[3] - unit(q[3] - q[2]) * g[3], g[2], g[3]), .004)
        return np.minimum(d, blend(palm, f, .014))
    shape.joints = J
    lo = np.min([v.min(0) for v in J.values()], 0) - .02
    hi = np.max([v.max(0) for v in J.values()], 0) + .02
    shape.box = np.minimum(lo, [-.045, -cuff + .004, -.035]), np.maximum(hi, [.045, .10, .03])
    return shape


# A telephone receiver of the seventies: two caps a hand apart on a handle that
# bows away from the face. Ear and mouth are the middles of the caps, face the
# way they look.

def receiver(ear, mouth, face, girth=1.):
    ear, mouth, face = (np.asarray(a, float) for a in (ear, mouth, face))
    a = unit(ear - mouth)
    out = -unit(face - a * (face @ a))
    side = np.cross(a, out)
    l = np.linalg.norm(ear - mouth)
    frame = np.stack([side, out, a], 1)

    def drum(p, c, tip, r, h):
        """a cap: round, flat in front, tipped a little to the other one"""
        n = unit(-out + a * tip)
        q = p - c
        t = q @ n
        rad = np.linalg.norm(q - t[..., None] * n, axis=-1)
        d = np.stack([rad - r + .004, np.abs(t) - h + .004], -1)
        return np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - .004

    def shape(p):
        q = (p - (ear + mouth) * .5) @ frame
        t = np.clip(q[..., 2] / (l * .5), -1.15, 1.15)
        c = .030 - .010 * t * t                 # the bow of the handle
        w, h = .0165 + .0035 * t * t, .0135 + .0030 * t * t
        d = np.stack([np.abs(q[..., 0]) - w * girth + .008, np.abs(q[..., 1] - c) - h * girth + .008, np.abs(q[..., 2]) - l * .5 - .010], -1)
        bar = np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - .008
        caps = np.minimum(drum(p, ear + out * .010, -.10, .0245, .0175), drum(p, mouth + out * .010, .16, .0255, .0165))
        return blend(bar, caps, .016)
    shape.out, shape.side, shape.along = out, side, a
    r = .062
    shape.box = np.minimum(ear, mouth) - r, np.maximum(ear, mouth) + r
    shape.tail = mouth + out * .024 - a * .024      # where the cord goes in
    return shape


def fewer(v, f, share):
    """a mesh with this share of its triangles"""
    import bpy
    m = bpy.data.meshes.new('part'); m.from_pydata(v.tolist(), [], f.tolist())
    o = bpy.data.objects.new('part', m); bpy.context.collection.objects.link(o)
    d = o.modifiers.new('fewer', 'DECIMATE'); d.ratio = share
    g = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); g.calc_loop_triangles()
    V, F = np.empty(len(g.vertices) * 3), np.empty(len(g.loop_triangles) * 3, int)
    g.vertices.foreach_get('co', V); g.loop_triangles.foreach_get('vertices', F)
    bpy.data.objects.remove(o); bpy.data.meshes.remove(m)
    return V.reshape(-1, 3), F.reshape(-1, 3)
