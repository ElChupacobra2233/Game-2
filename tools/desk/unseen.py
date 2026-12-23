"""Take out the faces that no eye can get to: undersides, buried ends and the
inside of housings.

Runs inside Blender for strip() below. The eye stands anywhere round the desk,
bends over it, looks down from the camera on the wall and in from the windows.
The lamp counts as an eye, because what it does not find casts no shadow. Parts
that move can be turned any way up and are hidden by themselves alone. A lead
at rest is gone as soon as its receiver is lifted, so it hides nothing else.
"""
import subprocess
import sys
from hashlib import blake2b
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

EYES = np.array([[x, y, z] for y in (.95, 1.25, 1.65) for x in np.linspace(-2.6, 2.6, 9) for z in (.75, 1.4, 2.8)]
                + [[x, y, .45] for x in np.linspace(-1.1, 1.1, 8) for y in (.98, 1.25, 1.5)]
                + [[x, y, z] for x in np.linspace(-2.6, 2.6, 9) for z in (-1.05, -1.65) for y in (1., 1.6, 2.2)]
                + [[x, y, z] for x in (-1.75, 1.75) for z in (-.6, -.1, .4) for y in (.95, 1.5)]
                + [[x, 2.6, z] for x in (-1.2, 0., 1.2) for z in (-.5, .6)]
                + [[.479, 1.079, -.148], [-.811, 2.66, 3.314]])
# Low eyes only count close by for a lead. From across the room it is a thread.
NEAR = EYES[(EYES[:, 1] > 1.2) | (np.hypot(EYES[:, 0], EYES[:, 2] - .3) < 1.5)]
DESK = np.array([[-1.32, .7602, -.525], [1.32, .7602, -.525], [1.32, .7602, .535], [-1.32, .7602, .535]])
BOTH_SIDES = ('Sheet',)
PANES = ('KitDoor',)     # Hides nothing, see model.panes.
CLEAR = .00012          # A face this near to another still counts as open.


def around(middle, reach=1.2, count=48):
    k = np.arange(count) + .5
    y = 1. - 2. * k / count
    a = k * np.pi * (3. - np.sqrt(5.))
    r = np.sqrt(1. - y * y)
    return middle + reach * np.stack((r * np.cos(a), y, r * np.sin(a)), -1)


def strip(objects, root, still, place, on_desk=False, rest=()):
    """Drop unseen faces of model.objects in place. place(node, points) gives
    the place in the room; still names the nodes that hide each other, rest the
    leads on the wood. Those keep every ring for the lifted ones to match."""
    here = Path(__file__)
    work = root / 'build' / 'desk' / 'unseen'
    work.mkdir(exist_ok=True, parents=True)
    groups = [[n for n in objects if n in still]] + [[n] for n in rest] + [[n] for n in objects if n not in still and n not in rest]
    data, parts = {}, []
    for g, nodes in enumerate(groups):
        v, f, way, offset = [], [], [], 0
        for node in nodes:
            for mat, items in objects[node].items():
                if mat in PANES: continue
                for i, (pos, normal, _, _, faces) in enumerate(items):
                    if not len(faces): continue
                    xyz = place(node, pos)
                    flat = np.cross(xyz[faces[:, 1]] - xyz[faces[:, 0]], xyz[faces[:, 2]] - xyz[faces[:, 0]])
                    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-20)
                    flat *= np.where(np.sum(flat * normal[faces].sum(1), 1) < 0., -1., 1.)[:, None]
                    parts.append((g, node, mat, i, offset, len(faces)))
                    if mat in BOTH_SIDES: flat = flat * 0.
                    v.append(xyz); f.append(faces + sum(map(len, v[:-1]))); way.append(flat)
                    offset += len(faces)
        v, f, way = np.vstack(v), np.vstack(f), np.vstack(way)
        data[f'{g}v'], data[f'{g}f'], data[f'{g}w'] = v, f.astype(np.int64), way
        lies = nodes[0] in rest
        data[f'{g}e'] = NEAR if lies else EYES if g == 0 else around((v.min(0) + v.max(0)) * .5)
        data[f'{g}d'] = np.array(on_desk and g == 0 or lies)
    digest = blake2b(here.read_bytes(), digest_size=16)
    for name in sorted(data):
        values = np.ascontiguousarray(data[name])
        digest.update(f'{name} {values.shape} {values.dtype}'.encode())
        digest.update(values)
    target = work / (digest.hexdigest() + '.npz')
    if not target.exists():
        with TemporaryDirectory(dir=work) as temporary:
            source, result = Path(temporary) / 'whole.npz', Path(temporary) / 'seen.npz'
            np.savez(source, count=len(groups), **data)
            subprocess.run(['blender', '--factory-startup', '--background', '-t', '1', '--python-exit-code', '1', '--python', str(here), '--', str(source), str(result)], check=True)
            result.replace(target)
    seen = np.load(target, allow_pickle=False)
    empty = set()
    for g, node, mat, i, first, count in parts:
        pos, normal, colour, uv, faces = objects[node][mat][i]
        keep = seen[f'{g}'][first:first + count]
        if node in rest:
            # The importer drops a point that no face uses, and with it a ring.
            used = np.zeros(len(pos), bool)
            used[faces[keep]] = True
            for f in np.nonzero(~keep)[0]:
                if not used[faces[f]].all():
                    keep[f] = used[faces[f]] = True
            objects[node][mat][i] = pos, normal, colour, uv, faces[keep]
            continue
        faces = faces[keep]
        used, compact = np.unique(faces, return_inverse=True)
        objects[node][mat][i] = pos[used], normal[used], colour[used], uv[used], compact.reshape(-1, 3).astype(np.int32)
        if not len(faces): empty.add((node, mat))
    for node, mat in empty:
        objects[node][mat][:] = [item for item in objects[node][mat] if len(item[4])]
        # A lamp that sank into its panel is a fault, not a saving.
        if not objects[node][mat]: raise ValueError(f'Nothing is left of {node} {mat}')


def places(long):
    """Where a triangle is looked at, closer together on a large one."""
    if long < .02: return np.array([[1/3, 1/3, 1/3], [.8, .1, .1], [.1, .8, .1], [.1, .1, .8]])
    n = 5 if long < .1 else 8
    t = np.array([(i, j, n - i - j) for i in range(n + 1) for j in range(n + 1 - i)], float) / n
    return t * .94 + .02


def main(source, result):
    from mathutils.bvhtree import BVHTree
    data = np.load(source, allow_pickle=False)
    out = {}
    order = np.random.default_rng(7)
    for g in range(int(data['count'])):
        v, f, way, eyes = (data[f'{g}{k}'] for k in 'vfwe')
        eyes = eyes[order.permutation(len(eyes))]
        solid, shapes = v.tolist(), f.tolist()
        if data[f'{g}d']:
            shapes += [[len(solid), len(solid) + 1, len(solid) + 2], [len(solid), len(solid) + 2, len(solid) + 3]]
            solid += DESK.tolist()
        cast = BVHTree.FromPolygons(solid, shapes, all_triangles=True).ray_cast
        corners = v[f]
        long = np.linalg.norm(corners - np.roll(corners, 1, 1), axis=2).max(1)
        seen = np.zeros(len(f), bool)
        for k in range(len(f)):
            sides = [way[k]] if way[k].any() else [s * np.cross(corners[k, 1] - corners[k, 0], corners[k, 2] - corners[k, 0]) for s in (1., -1.)]
            for side in sides:
                side = side / max(np.linalg.norm(side), 1e-20)
                start = places(long[k]) @ corners[k] + side * CLEAR
                to = eyes[None] - start[:, None]
                far = np.linalg.norm(to, axis=2)
                front = to @ side > 1e-4
                to /= far[:, :, None]
                # Go through the eyes first and the places on the face second.
                for e, s in np.argwhere(front.T).tolist():
                    if cast(start[s], to[s, e], far[s, e] - .001)[0] is None:
                        seen[k] = True
                        break
                if seen[k]: break
        out[str(g)] = seen
        print(f'group {g}: {len(f)} faces, {int((~seen).sum())} unseen', flush=True)
    np.savez(result, **out)


if __name__ == '__main__':
    main(*sys.argv[sys.argv.index('--') + 1:])
