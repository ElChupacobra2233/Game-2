"""Last step for a piece that was modelled on the bench: trace how much of its
surroundings each point can see, take out the vertices nobody would miss and
write the file back. The shelter goes into the alpha of the vertex colour, 1 on
an open face and towards 0 in a seam.
"""
from math import pi
from pathlib import Path
import json
import struct
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from thin import packed, thin

KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(path):
    raw = Path(path).read_bytes()
    n = struct.unpack("<I", raw[12:16])[0]
    head, blob = json.loads(raw[20:20+n]), raw[28+n:]

    def column(i):
        a = head["accessors"][i]
        v = head["bufferViews"][a["bufferView"]]
        kind, wide = KIND[a["componentType"]], WIDE[a["type"]]
        start = v.get("byteOffset", 0)+a.get("byteOffset", 0)
        out = np.frombuffer(blob, kind, a["count"]*wide, start).reshape(-1, wide)
        return out/np.iinfo(kind).max if a.get("normalized") else out
    pieces = {}
    for node in head["nodes"]:
        if "mesh" not in node: continue
        assert not any(k in node for k in ("rotation", "scale", "matrix")), node["name"]
        part, = head["meshes"][node["mesh"]]["primitives"]
        at = part["attributes"]
        pieces[node["name"]] = {"move": np.array(node.get("translation", [0, 0, 0]), float), "t": column(part["indices"]).reshape(-1, 3).astype(np.int64),
                                **{k: column(i).astype(float) for k, i in at.items()}}
    return pieces


def shelter(scene, points, normals, reach, rays=192):
    import mitsuba as mi
    import drjit as dr
    rng = np.random.default_rng(9)
    u, v = rng.random((2, rays))
    u = (np.arange(rays)+u)/rays
    v = (np.arange(rays)*.6180339887+v*.2) % 1
    local = np.stack([np.sqrt(u)*np.cos(2*pi*v), np.sqrt(u)*np.sin(2*pi*v), np.sqrt(1-u)], 1)
    side = np.where(abs(normals[:, 1:2]) < .9, [[0., 1., 0.]], [[1., 0., 0.]])
    tx = np.cross(side, normals); tx /= np.maximum(np.linalg.norm(tx, axis=1, keepdims=True), 1e-9)
    ty = np.cross(normals, tx)
    d = (local[None, :, :1]*tx[:, None]+local[None, :, 1:2]*ty[:, None]+local[None, :, 2:]*normals[:, None]).reshape(-1, 3)
    o = np.repeat((points+normals*.0009)[:, None], rays, 1).reshape(-1, 3)
    hit = scene.ray_intersect_preliminary(mi.Ray3f(mi.Point3f(o.T.astype("f4")), mi.Vector3f(d.T.astype("f4"))))
    t = np.array(dr.select(hit.is_valid(), hit.t, 1e6)).reshape(-1, rays)
    return np.clip(t/reach, 0, 1).mean(1)


def settle(path, reach=.16, near=.0011, turn=.36, stands={}, clear=()):
    """Stands names the places of a part that is not where it was modelled, or
    is there more than once. Clear names the parts that light goes through."""
    import mitsuba as mi
    mi.set_variant("llvm_ad_rgb")
    pieces = read(path)
    shapes = {}
    places = {name: np.array(stands.get(name, [(0, 0, 0)]), float) for name in pieces}
    for k, (name, off) in enumerate((n, off) for n in pieces for off in places[n]):
        q = pieces[name]
        if name in clear: continue
        m = mi.Mesh(f"{name}{k}", len(q["POSITION"]), len(q["t"]))
        params = mi.traverse(m)
        params["vertex_positions"] = (q["POSITION"]+q["move"]+off).astype("f4").ravel()
        params["faces"] = q["t"].astype("u4").ravel()
        params.update()
        shapes[f"s{k}"] = m
    floor = mi.ScalarTransform4f().rotate([1, 0, 0], -90).scale(3)
    scene = mi.load_dict({"type": "scene", "floor": {"type": "rectangle", "to_world": floor}, **shapes})
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, more=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(more or {})})
        return len(accessors)-1
    for name, q in pieces.items():
        p, n, t = q["POSITION"], q["NORMAL"], q["t"]
        n = n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        uv = [q[k] for k in sorted(k for k in q if k.startswith("TEXCOORD"))]
        seen = np.concatenate([shelter(scene, (p+q["move"]+places[name][0])[s:s+20000], n[s:s+20000], reach) for s in range(0, len(p), 20000)])
        seen = np.clip(.08+.97*seen, 0, 1) if name not in clear else np.ones(len(p))
        colour = np.column_stack([q["COLOR_0"][:, :3], seen])
        limits = [(n, turn), (colour[:, :3], .02), (colour[:, 3], .09), (uv[0][:, 0], .001), (uv[0][:, 1], .03)]+[(k, .004) for k in uv[1:]]
        kept = thin(p, t, limits, near) if name not in clear else t
        t, p, n, colour, *uv = packed(kept, p, n, colour, *uv)
        p = p.astype("<f4")
        at = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}), "NORMAL": put(n.astype("<f4"), "VEC3", 5126, 34962),
              "COLOR_0": put((np.clip(colour, 0, 1)*255+.5).astype("u1"), "VEC4", 5121, 34962, {"normalized": True}),
              **{f"TEXCOORD_{k}": put(v.astype("<f4"), "VEC2", 5126, 34962) for k, v in enumerate(uv)}}
        meshes.append({"name": name, "primitives": [{"attributes": at, "indices": put(t.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]})
        nodes.append({"name": name, "mesh": len(meshes)-1, **({"translation": q["move"].tolist()} if q["move"].any() else {})})
        print(f"{name:10s} {len(q['t'])} -> {len(t)} triangles")
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0", "generator": "tools/station/settle.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes,
                       "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    Path(path).write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
