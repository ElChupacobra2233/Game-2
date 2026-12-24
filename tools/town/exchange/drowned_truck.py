"""The radio truck as it stands in the lot of the exchange: only what somebody can see over
the water from the lot, the steps or the door, and in fewer triangles.

    python tools/town/exchange/drowned_truck.py        writes game/town/exchange/truck.glb

Every corner keeps what storm/car_truck.glb gives it, so the truck's own sheets fit."""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT/"tools/station")]
from thin import thin

AT = np.array((3.488, -1.03, 11.31))		# The ground under its middle. The nose looks north, at the door.
WATER = -.44				# Lower than the pond ever stands.
TARGET = 3300
SMALL = .15				# Loose things below this length are left out.
KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def main():
    raw = (ROOT/"game/storm/car_truck.glb").read_bytes()
    size = struct.unpack("<I", raw[12:16])[0]
    tree, data = json.loads(raw[20:20+size]), raw[28+size:]

    def read(i):
        a = tree["accessors"][i]; v = tree["bufferViews"][a["bufferView"]]
        t, w = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
        step = v.get("byteStride", t.itemsize*w)
        at = v.get("byteOffset", 0)+a.get("byteOffset", 0)
        flat = np.frombuffer(data, "u1", step*(a["count"]-1)+t.itemsize*w, at)
        rows = np.lib.stride_tricks.as_strided(flat, (a["count"], t.itemsize*w), (step, 1))
        return np.ascontiguousarray(rows).view(t).reshape(a["count"], w)
    prims = tree["meshes"][0]["primitives"]
    P = [read(p["attributes"]["POSITION"]).astype(float) for p in prims]
    F = [read(p["indices"]).reshape(-1, 3).astype(int) for p in prims]
    world = [p*(-1, 1, -1)+AT for p in P]		# Turned half round.
    corner = np.cumsum([0]+[len(p) for p in P])
    everything = np.concatenate([w[f] for w, f in zip(world, F)])
    scene = rtcore_scene.EmbreeScene(); TriangleMesh(scene, everything.astype("f4"))
    eyes = np.array([(x, y, z) for x in (-6.5, -3., .4, 1.4, 6., 10.) for z in (.4, 3., 6., 9., 12., 13.4) for y in (.9, 1.35)]+[(.4, 1.5, -1.), (1., 1.5, 12.4), (5.2, .9, 12.), (5.2, .9, 9.)])
    keep = np.zeros(len(everything), bool)
    n = np.cross(everything[:, 1]-everything[:, 0], everything[:, 2]-everything[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    for w in ((1/3, 1/3, 1/3), (.8, .1, .1), (.1, .8, .1), (.1, .1, .8)):
        spot = np.einsum("k,nkc->nc", np.array(w), everything)
        for e in eyes:
            d = e-spot; far = np.linalg.norm(d, axis=1, keepdims=True); d = d/far
            hit = scene.run((spot+d*.003).astype("f4"), d.astype("f4"), query="OCCLUDED")
            keep |= (np.asarray(hit) < 0) & ((n*d).sum(1) > 0)
    keep &= everything[:, :, 1].max(1) > WATER
    owner = np.repeat(np.arange(len(F)), [len(f) for f in F])
    print("seen over the water:", int(keep.sum()), "of", len(keep))
    out = bytearray(); views, accessors = [], []

    def write(a, like, target):
        while len(out) % 4: out.append(0)
        new = {k: v for k, v in like.items() if k not in ("bufferView", "byteOffset", "count", "min", "max", "sparse")}
        t = a.dtype.itemsize*a.shape[1]
        pad = -t % 4 if target == 34962 else 0
        rows = np.pad(np.ascontiguousarray(a).view("u1").reshape(len(a), t), ((0, 0), (0, pad)))
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": rows.size, "target": target} | ({"byteStride": t+pad} if target == 34962 else {}))
        out.extend(rows.tobytes())
        new |= {"bufferView": len(views)-1, "count": len(a)}
        if "min" in like and target == 34962: new |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
        accessors.append(new)
        return len(accessors)-1
    left, total = [], 0
    for i, (p, f) in enumerate(zip(P, F)):
        f = f[keep[owner == i]]
        if not len(f): continue
        normal = read(prims[i]["attributes"]["NORMAL"]).astype(float); normal /= np.linalg.norm(normal, axis=1, keepdims=True)
        uv = read(prims[i]["attributes"]["TEXCOORD_0"]).astype(float)/65535
        # An edge is not worth two corners here, only a cut of the sheet is.
        _, one, to = np.unique(np.c_[np.round(p*1e5), np.round(uv*2000)].astype(np.int64), axis=0, return_index=True, return_inverse=True)
        to = to.reshape(-1)
        mean = np.zeros((len(one), 3)); np.add.at(mean, to, normal)
        normal = (mean/np.maximum(np.linalg.norm(mean, axis=1, keepdims=True), 1e-9))[to]
        f = one[to][f]
        # Bolts and wipers are nothing at three metres in the rain.
        _, spot = np.unique(np.round(p*1e5).astype(np.int64), axis=0, return_inverse=True)
        spot = spot.reshape(-1)[f]
        links = coo_matrix((np.ones(2*len(f)), (np.r_[spot[:, 0], spot[:, 1]], np.r_[spot[:, 1], spot[:, 2]])), shape=(len(p),)*2)
        shell = connected_components(links, False)[1][spot[:, 0]]
        size = np.array([np.linalg.norm(np.ptp(p[f[shell == k]].reshape(-1, 3), axis=0)) if (shell == k).any() else 0 for k in range(shell.max()+1)])
        f = f[size[shell] > SMALL]
        if not len(f): continue
        want, low, high, best = int(TARGET*len(f)/keep.sum()), .0005, .10, f
        for _ in range(9):
            reach = (low*high)**.5
            got = thin(p, f, [(normal, .9), (uv, .03)], reach=reach, turn=1.3)
            if len(got) > want: low = reach
            else: high = reach
            if len(got) < len(best): best = got
        f = np.asarray(best)
        use, f = np.unique(f, return_inverse=True)
        f = f.reshape(-1, 3); total += len(f)
        old = prims[i]
        new = {"attributes": {k: write((np.round(normal*32767).astype("<i2") if k == "NORMAL" else read(v))[use], tree["accessors"][v], 34962) for k, v in old["attributes"].items()}, "material": old["material"]}
        new["indices"] = write(f.astype("<u2").reshape(-1, 1), {"componentType": 5123, "type": "SCALAR"}, 34963)
        left.append(new)
        print(" ", tree["materials"][old["material"]]["name"], len(f))
    while len(out) % 4: out.append(0)
    tree["meshes"][0]["primitives"] = left
    tree |= {"bufferViews": views, "accessors": accessors, "buffers": [{"byteLength": len(out)}]}
    text = json.dumps(tree, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
    path = ROOT/"game/town/exchange/truck.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(text)+len(out))+struct.pack("<I4s", len(text), b"JSON")+text+struct.pack("<I4s", len(out), b"BIN\0")+out)
    print("truck.glb:", total, "triangles,", path.stat().st_size//1024, "kB")


main()
