"""Take out the triangles nobody can tell from the chair.

Runs inside Blender for reduce() below. Each part is welded, collapsed by
quadric error as far as its outline stays within a fraction of a pixel, and
given back the normals, contact and texture places of the dense model it came
from, so creases stay creases and the gloss stays round.
"""
import subprocess
import sys
from hashlib import blake2b
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

# The nearest places an eye gets to: bent over the front edge, and at the dial
# of the grey telephone, the radio and the player for the tapes.
EYES = np.array([[x, 1.0, .66] for x in np.linspace(-1.1, 1.1, 12)]
                + [[-.52, 1.02, .16], [-.03, .92, .16], [.35, 1.0, .12]])
SHARP = .0008           # Outline error for every metre of distance.
SMALL = .06             # At most this share of the part's own width.
UNSEEN = .0012          # Under the desk top and behind it.
TURN, TONE = 21., .16   # Error of normals in degrees, and of vertex colours.
STEPS = [.6, .42, .3, .21, .15, .105, .073, .05, .035]


def slack(points):
    low, high = points.min(0), points.max(0)
    if high[1] < .735 or high[2] < -.47: return UNSEEN
    near = np.clip(EYES, low, high)
    return SHARP * max(.25, np.linalg.norm(near - EYES, axis=1).min())


def reduce(objects, origins, root, keep=(), tight={}):
    """Replace the heavy parts of model.objects in place. keep names nodes,
    finishes or single parts that stay whole, tight what may lose less than the
    rest or more."""
    here = Path(__file__)
    work = root / 'build' / 'desk' / 'slim'
    work.mkdir(exist_ok=True, parents=True)
    jobs, data = [], {}
    digest = blake2b(here.read_bytes(), digest_size=16)
    for node, materials in objects.items():
        for mat, items in materials.items():
            for i, item in enumerate(items):
                if len(item[4]) < 24 or not {node, (node, mat), (node, mat, i)}.isdisjoint(keep): continue
                share = tight.get((node, mat), tight.get(node, 1.))
                loose = min(slack(item[0] + origins[node]) * share, SMALL * np.sort(np.ptp(item[0], axis=0))[1])
                for name, values in zip('vncuf', item):
                    values = np.ascontiguousarray(values)
                    data[f'{len(jobs)}{name}'] = values
                    digest.update(f'{values.shape} {values.dtype} {loose:.7f} {share:.2f}'.encode())
                    digest.update(values)
                data[f'{len(jobs)}s'] = np.array([loose, TURN * share, TONE * share])
                jobs.append((node, mat, i))
    if not jobs: return
    target = work / (digest.hexdigest() + '.npz')
    if not target.exists():
        with TemporaryDirectory(dir=work) as temporary:
            source, result = Path(temporary) / 'dense.npz', Path(temporary) / 'light.npz'
            np.savez(source, count=len(jobs), **data)
            subprocess.run(['blender', '--factory-startup', '--background', '-t', '1', '--python-exit-code', '1', '--python', str(here), '--', str(source), str(result)], check=True)
            result.replace(target)
    light = np.load(target, allow_pickle=False)
    for k, (node, mat, i) in enumerate(jobs):
        if f'{k}v' in light: objects[node][mat][i] = tuple(light[f'{k}{name}'] for name in 'vncuf')


def off(points, xyz, faces):
    """How far the points lie from a surface, in the units of both."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons(xyz.tolist(), faces.tolist())
    return np.array([tree.find_nearest(Vector(p))[3] for p in points.tolist()])


def shares(points, corners):
    """Barycentric place of points in their triangles."""
    a, b, d = corners.transpose(1, 0, 2)
    e, g, h = b - a, d - a, points - a
    ee, eg, gg = np.sum(e * e, 1), np.sum(e * g, 1), np.sum(g * g, 1)
    he, hg = np.sum(h * e, 1), np.sum(h * g, 1)
    area = np.maximum(ee * gg - eg * eg, 1e-24)
    y, z = (gg * he - eg * hg) / area, (ee * hg - eg * he) / area
    t = np.clip(np.stack((1. - y - z, y, z), -1), 0., 1.)
    return t / t.sum(1, keepdims=True)


def drift(dense, light):
    """What the shading of a part loses: degrees of the normal, share of tone."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    v, n, c, _, f = dense
    xyz, normal, colour, _, faces = light
    size = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    pick = np.random.default_rng(5).choice(len(f), 700, p=size / size.sum())
    points = v[f[pick]].mean(1)
    want = n[f[pick]].sum(1)
    want /= np.maximum(np.linalg.norm(want, axis=1, keepdims=True), 1e-9)
    tree = BVHTree.FromPolygons((xyz * 1000.).tolist(), faces.tolist())
    hits = [tree.find_nearest(Vector(p)) for p in (points * 1000.).tolist()]
    at = np.array([h[2] for h in hits])
    t = shares(np.array([h[0][:] for h in hits]) / 1000., xyz[faces[at]])[:, :, None]
    got = np.sum(normal[faces[at]] * t, 1)
    got /= np.maximum(np.linalg.norm(got, axis=1, keepdims=True), 1e-9)
    tone = np.abs(np.sum(colour[faces[at]] * t, 1) - c[f[pick]].mean(1)).max(1)
    return np.degrees(np.quantile(np.arccos(np.clip(np.sum(got * want, 1), -1., 1.)), .9)), np.quantile(tone, .9)


def collapse(v, n, c, u, f, loose, turns, tones):
    import bpy
    _, first, back = np.unique(np.round(v * 2e6).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    whole = back.reshape(-1)[f]
    whole = whole[(whole[:, 0] != whole[:, 1]) & (whole[:, 1] != whole[:, 2]) & (whole[:, 2] != whole[:, 0])]
    _, once = np.unique(np.sort(whole, 1), axis=0, return_index=True)
    whole = whole[np.sort(once)]
    if len(whole) < 12: return None
    points = v[first] * 1000.
    fine = loose * 1000.
    # Vertices alone would let a long face sag between them.
    probe = np.vstack([points, points[whole].mean(1)])
    probe = probe[::len(probe) // 1600 + 1]
    mesh = bpy.data.meshes.new('part')
    mesh.from_pydata(points.tolist(), [], whole.tolist())
    thing = bpy.data.objects.new('part', mesh)
    bpy.context.scene.collection.objects.link(thing)
    less = thing.modifiers.new('less', 'DECIMATE')
    less.use_collapse_triangulate = True
    best = None
    for part in STEPS:
        less.ratio = part
        done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        xyz = np.empty(len(done.vertices) * 3, np.float64)
        done.vertices.foreach_get('co', xyz)
        xyz = xyz.reshape(-1, 3)
        faces = np.array([p.vertices[:] for p in done.polygons], np.int64).reshape(-1, 3)
        if len(faces) < 8: break
        gap = off(probe, xyz, faces)
        if np.quantile(gap, .985) > fine or gap.max() > 2.2 * fine or off(xyz, points, whole).max() > 2.2 * fine: break
        made = dress(v, n, c, u, f, xyz / 1000., faces)
        if loose < UNSEEN * .9:
            turn, tone = drift((v, n, c, u, f), made)
            if turn > turns or tone > tones: break
        best = made
    bpy.data.objects.remove(thing)
    bpy.data.meshes.remove(mesh)
    return best


def dress(v, n, c, u, f, xyz, faces):
    """Look each corner up on the dense part, on the side its face looks to."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    mm = v * 1000.
    tree = BVHTree.FromPolygons(mm.tolist(), f.tolist())
    flat = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-30)
    # The dense parts wind either way. Their normals say which side is out.
    flat *= np.sign(np.sum(flat * n[f].sum(1), 1))[:, None] + (np.sum(flat * n[f].sum(1), 1) == 0)[:, None]
    side = np.cross(xyz[faces[:, 1]] - xyz[faces[:, 0]], xyz[faces[:, 2]] - xyz[faces[:, 0]])
    keep = np.linalg.norm(side, axis=1) > 1e-14
    faces, side = faces[keep], side[keep]
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    out_v, out_n, out_c, out_u, out_f, known = [], [], [], [], [], {}
    for corners, way in zip(faces, side):
        middle = xyz[corners].mean(0)
        hit = tree.find_nearest(Vector((middle * 1000.).tolist()))
        if np.dot(flat[hit[2]], way) < 0:
            corners, way = corners[::-1], -way
        face = []
        for k in corners:
            p = xyz[k] * 1000.
            near = tree.find_nearest(Vector(p.tolist()))
            best, score = near[2], -9.
            for _, _, index, away in tree.find_nearest_range(Vector(p.tolist()), near[3] + .03):
                s = float(np.dot(flat[index], way)) - away * .5
                if s > score: best, score = index, s
            a, b, d = mm[f[best]]
            e, g, h = b - a, d - a, p - a
            ee, eg, gg, he, hg = e @ e, e @ g, g @ g, h @ e, h @ g
            area = ee * gg - eg * eg
            t = np.array([1., 0., 0.])
            if area > 1e-18:
                y, z = (gg * he - eg * hg) / area, (ee * hg - eg * he) / area
                t = np.clip([1. - y - z, y, z], 0., 1.)
                t /= t.sum()
            tri = f[best]
            normal = t @ n[tri]
            normal /= max(np.linalg.norm(normal), 1e-9)
            colour, place = t @ c[tri], t @ u[tri]
            for j in known.setdefault(int(k), []):
                if out_n[j] @ normal > .975 and np.abs(out_u[j] - place).max() < .004 and np.abs(out_c[j] - colour).max() < .06:
                    face.append(j)
                    break
            else:
                known[int(k)].append(len(out_v))
                face.append(len(out_v))
                out_v.append(xyz[k]); out_n.append(normal); out_c.append(colour); out_u.append(place)
        out_f.append(face)
    return (np.array(out_v), np.array(out_n), np.array(out_c), np.array(out_u), np.array(out_f, np.int32))


def main(source, result):
    data = np.load(source, allow_pickle=False)
    light = {}
    for k in range(int(data['count'])):
        v, n, c, u, f = (data[f'{k}{name}'].astype(np.float64 if name != 'f' else np.int64) for name in 'vncuf')
        made = collapse(v, n, c, u, f, *data[f'{k}s'].tolist())
        if made is None: continue
        for name, values in zip('vncuf', made): light[f'{k}{name}'] = values
    np.savez(result, **light)


if __name__ == '__main__':
    main(*sys.argv[sys.argv.index('--') + 1:])
