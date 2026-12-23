"""A model file with several nodes, several finishes and room for what the finishes of people read.

    m = Model()
    m.add("Blanket", "wool", p, n, f, uv=..., tint=..., open_=..., see=..., breath=...)
    m.write(path)

uv      metres of cloth, as the piece was cut
tint    colour of the cloth here as on a screen, 1 is as dyed
open_   share of the half space over the face that nothing of the figure hides
see     nine numbers: which way the light can come from (cloth_sees() in cloth.gdshaderinc)
breath  how far it goes with a breath, metres
edge    metres to the two nearest borders of a whole piece, for a stripe woven into it. 0: none
"""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]

SCENE = '''[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="{res}"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
mesh_library/use_node_names_as_mesh_names=false
array_mesh/deduplicate_surfaces=true
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=false
nodes/use_node_type_suffixes=false
meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=false
meshes/light_baking=0
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=true
skins/use_named_skins=true
animation/import=true
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
import_script/path=""
materials/extract=0
materials/extract_format=0
materials/extract_path=""
_subresources={{}}
gltf/naming_version=2
gltf/embedded_image_handling=1
gltf/texture_map_mode=1
'''


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def normals(p, f):
    n = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    out = np.zeros_like(p)
    for i in range(3):
        for k in range(3):
            out[:, k] += np.bincount(f[:, i], n[:, k], len(p))
    return unit(out)


class Model:
    def __init__(s, made_by='tools/town/people'):
        s.nodes, s.by = [], made_by

    def add(s, node, stuff, p, n, f, t=None, uv=None, tint=1., open_=1., see=None, breath=None, at=(0, 0, 0), edge=None):
        """at: the pivot of the node, for what moves"""
        k = len(p)
        n = normals(p, f) if n is None else n
        if t is None:
            t = np.c_[unit(np.cross(n, np.where(np.abs(n[:, 1:2]) < .8, [[0, 1., 0]], [[1., 0, 0]]))), np.ones(k)]
        full = lambda v, w: np.array(np.broadcast_to(np.asarray(v, float), (k, w)))
        see = np.tile([1.] + [0.] * 8, (k, 1)) if see is None else see
        see = np.c_[see, np.zeros((k, 3)) if breath is None else breath]
        if uv is None:                      # good enough for what has no weave to show
            uv = np.stack([p[:, 0] - .7 * p[:, 2], p[:, 1]], 1)
        s.nodes.append(dict(name=node, stuff=stuff, p=np.asarray(p, float) - at, n=n, f=np.asarray(f, int), t=t, uv=uv, edge=np.zeros((k, 2)) if edge is None else edge, tint=np.c_[full(tint, 3), np.broadcast_to(open_, k)], see=see, at=at))
        return s

    def count(s):
        return sum(len(n['f']) for n in s.nodes)

    def write(s, path):
        views, acc, blobs, off = [], [], [], 0

        def put(a, comp, kind, target=34962, mm=False, norm=False):
            nonlocal off
            b = a.tobytes(); b += b'\0' * (-len(b) % 4)
            views.append(dict(buffer=0, byteOffset=off, byteLength=len(b), target=target))
            q = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
            if mm:
                q.update(min=[float(x) for x in a.min(0)], max=[float(x) for x in a.max(0)])
            if norm:
                q['normalized'] = True
            acc.append(q); blobs.append(b); off += len(b)
            return len(acc) - 1
        f4 = lambda a: np.ascontiguousarray(a, '<f4')
        stuffs = []
        nodes, meshes, order = [], [], {}
        for n in s.nodes:
            order.setdefault(n['name'], []).append(n)
            if n['stuff'] not in stuffs:
                stuffs.append(n['stuff'])
        for name, parts in order.items():
            prims = []
            for n in parts:
                at = dict(POSITION=put(f4(n['p']), 5126, 'VEC3', mm=True), NORMAL=put(f4(n['n']), 5126, 'VEC3'), TANGENT=put(f4(n['t']), 5126, 'VEC4'),
                          TEXCOORD_0=put(f4(n['uv']), 5126, 'VEC2'), TEXCOORD_1=put(f4(n['edge']), 5126, 'VEC2'),
                          COLOR_0=put((n['tint'].clip(0, 1) * 65535 + .5).astype('<u2'), 5123, 'VEC4', norm=True))
                for i in range(6):
                    at['TEXCOORD_%d' % (i + 2)] = put(f4(n['see'][:, 2 * i:2 * i + 2]), 5126, 'VEC2')
                prims.append(dict(attributes=at, indices=put(n['f'].astype('<u4').reshape(-1, 1), 5125, 'SCALAR', 34963), material=stuffs.index(n['stuff'])))
            meshes.append(dict(name=name, primitives=prims))
            node = dict(name=name, mesh=len(meshes) - 1)
            if any(parts[0]['at']):
                node['translation'] = [float(v) for v in parts[0]['at']]
            nodes.append(node)
        d = dict(asset=dict(version='2.0', generator=s.by), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes,
                 materials=[dict(name=m) for m in stuffs], accessors=acc, bufferViews=views, buffers=[dict(byteLength=off)])
        j = json.dumps(d, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
        b = b''.join(blobs)
        path = Path(path)
        path.write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b)
        side = Path(str(path) + '.import')
        if not side.exists():
            side.write_text(SCENE.format(res='res://' + str(path.resolve().relative_to(ROOT / 'game'))))
        print(path.name, s.count(), 'triangles', len(b) // 1024, 'kB', flush=True)
