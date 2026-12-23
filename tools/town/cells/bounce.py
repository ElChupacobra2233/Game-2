"""Traces what walls, water and ceiling give back of the two lamps of this place and
writes it into the models as TEXCOORD_1: x from the bulb over the corridor, y from the
blue lamp outside. The lamps themselves shine live, with live shadows.

    build/venv/bin/python tools/town/cells/bounce.py [rays]

Run after block.py, office.py and outside.py: each of them writes its model anew.
"""
import json, struct, sys
from pathlib import Path

import numpy as np
from embreex import rtcore_scene as rtc
from embreex.mesh_construction import TriangleMesh

ROOT = Path(__file__).resolve().parents[3]
HERE = ROOT/"game/town/cells"
RAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 96
WATER = -.785
# Where, how strong, how far: as in place.gd _bulb(), so that both agree.
LAMPS = [((-1.4, 1.52, -9.6), 1.5, 8.5), ((1.45, 2.62, .85), 2.2, 9.)]
# Parts that carry their own pose: where they usually stand.
POSE = {"gate": [(-1.87, 0, -5.12)], "celldoor": [(-.62, .245, z-.75) for z in (-8.35, -10.8, -13.25)]}
ASIDE = {"blanket_aside", "lamp"}			# Get light but throw none back.
GIVES = {"block": .40, "slab": .42, "concrete": .20, "bars": .16, "ticking": .4, "wool": .12, "plaster": .45, "lino": .22, "oak": .18, "pine": .3, "brick": .16}


def read(path):
    raw = path.read_bytes(); n = struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[20:20+n]), bytearray(raw[28+n:])


def take(head, blob, i):
    a = head["accessors"][i]; v = head["bufferViews"][a["bufferView"]]
    kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(bytes(blob), kind, a["count"]*wide, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, wide)


def main():
    files = {n: read(HERE/f"{n}.glb") for n in ("block", "office", "outside") if (HERE/f"{n}.glb").exists()}
    P, N, T, G, own, at = [], [], [], [], [], 0
    hidden = []
    for name, (head, blob) in files.items():
        for node in head["nodes"]:
            if "mesh" not in node: continue
            fixture, stock = node["name"].split("__")
            for prim in head["meshes"][node["mesh"]]["primitives"]:
                p = take(head, blob, prim["attributes"]["POSITION"]); n = take(head, blob, prim["attributes"]["NORMAL"]); t = take(head, blob, prim["indices"]).reshape(-1, 3)
                if name != "block" and "translation" in node: p = p+np.array(node["translation"], "f4")
                for k, pose in enumerate(POSE.get(fixture, [(0, 0, 0)])):
                    P.append(p+np.array(pose, "f4")); N.append(n); T.append(t.astype(int)+at)
                    G.append(np.full(len(p), GIVES.get(stock, .15)))
                    hidden.append(np.full(len(t), fixture in ASIDE or stock in ("glow", "glass")))
                    if k == 0: own.append((name, prim, at, len(p)))
                    at += len(p)
    P, N, T, G, hidden = map(np.concatenate, (P, N, T, G, hidden))
    N = np.where(np.linalg.norm(np.nan_to_num(N), axis=1, keepdims=True) < .1, [[0, 1., 0]], np.nan_to_num(N))
    N = N/np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    solid = T[~hidden]
    # The river lies over floor and stair and is nearly black.
    k = len(P)
    P = np.concatenate([P, [[-2.1, WATER, -14.55], [1.6, WATER, -14.55], [1.6, WATER, -5.65], [-2.1, WATER, -5.65]]]).astype("f4")
    N = np.concatenate([N, np.tile([[0, 1., 0]], (4, 1))]); G = np.concatenate([G, np.full(4, .04)])
    solid = np.concatenate([solid, [[k, k+2, k+1], [k, k+3, k+2]]]).astype("i4")
    scene = rtc.EmbreeScene(); TriangleMesh(scene, P[solid])
    start = (P+N*.006).astype("f4")
    first = np.zeros((len(P), 2))
    for j, (lamp, energy, reach) in enumerate(LAMPS):
        for off in ((.05, 0, 0), (-.05, 0, 0), (0, 0, .05), (0, 0, -.05)):
            way = np.array(lamp)+off-start; d = np.linalg.norm(way, axis=1); way /= d[:, None]
            c = np.maximum((way*N).sum(1), 0)
            free = scene.run(start, way.astype("f4"), dists=(d-.14).astype("f4"), query="OCCLUDED") == -1
            first[:, j] += .25*energy*np.maximum(1-(d/reach)**4, 0)**2*np.maximum(d, .1)**-1.38*c*free
    # The cosine-weighted half sphere over each corner, the same rays for all rounds.
    rng = np.random.default_rng(9)
    a = np.where(np.abs(N[:, :1]) > .9, [[0, 1., 0]], [[1., 0, 0]]); a = np.cross(N, a); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(N, a)
    hits = []
    for r in range(RAYS):
        u = (r+rng.random(len(P)))/RAYS; f = 2*np.pi*((r*.618034+rng.random(len(P))) % 1)
        d = a*(np.sqrt(u)*np.cos(f))[:, None]+b*(np.sqrt(u)*np.sin(f))[:, None]+N*np.sqrt(1-u)[:, None]
        out = scene.run(start, d.astype("f4"), output=1)
        hit = out["primID"]; ok = hit >= 0
        tri = solid[np.where(ok, hit, 0)]
        w = np.stack([1-out["u"]-out["v"], out["u"], out["v"]], 1)*ok[:, None]
        # A back shows nothing: whoever looks at one is inside a thing.
        w *= ((N[tri[:, 0]]*d).sum(1) < .2)[:, None]
        hits.append((tri.astype("i4"), w.astype("f4")))
    more = np.zeros_like(first)
    for _ in range(4):
        gives = (first+more)*G[:, None]
        more = sum((gives[tri]*w[..., None]).sum(1) for tri, w in hits)/RAYS
    # Small things have few rays: let corners that share a place agree.
    key = np.unique(np.round(np.c_[P, N*2]/.02).astype(int), axis=0, return_inverse=True)[1].ravel()
    count = np.bincount(key)
    more = np.stack([np.bincount(key, more[:, j])/count for j in (0, 1)], 1)[key]
    for name, prim, at, size in own:
        head, blob = files[name]
        while len(blob) % 4: blob.append(0)
        data = more[at:at+size].astype("<f4").tobytes()
        if "TEXCOORD_1" in prim["attributes"]:
            v = head["bufferViews"][head["accessors"][prim["attributes"]["TEXCOORD_1"]]["bufferView"]]
            blob[v["byteOffset"]:v["byteOffset"]+len(data)] = data; continue
        if "TEXCOORD_0" not in prim["attributes"]:
            head["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": size*8}); blob += bytes(size*8)
            head["accessors"].append({"bufferView": len(head["bufferViews"])-1, "componentType": 5126, "count": size, "type": "VEC2"})
            prim["attributes"]["TEXCOORD_0"] = len(head["accessors"])-1
        head["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}); blob += data
        head["accessors"].append({"bufferView": len(head["bufferViews"])-1, "componentType": 5126, "count": size, "type": "VEC2"})
        prim["attributes"]["TEXCOORD_1"] = len(head["accessors"])-1
    for name, (head, blob) in files.items():
        head["buffers"][0]["byteLength"] = len(blob)
        text = json.dumps(head, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4); blob += bytes(-len(blob) % 4)
        (HERE/f"{name}.glb").write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(text)+len(blob))+struct.pack("<II", len(text), 0x4E4F534A)+text+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
    print(f"{len(P)} corners, bulb {more[:, 0].mean():.4f} blue {more[:, 1].mean():.4f} brightest {more.max(0)}")


main()
