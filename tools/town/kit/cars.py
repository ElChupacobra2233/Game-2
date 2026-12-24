"""Lighter copies of the two cars, which other scenes show from closer by.

    python tools/town/kit/cars.py

Writes game/town/kit/sedan.glb and truck.glb. The points are taken out by
kitchen_thin.py, so small parts stay, and what each corner carries is kept.
"""
import json
from pathlib import Path
from struct import pack, unpack
from types import SimpleNamespace

import numpy as np

import kitchen_thin

GAME = Path(__file__).resolve().parents[3]/"game"
KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
WANT = {"storm/sedan/sedan.glb": ("sedan", 14000), "storm/car_truck.glb": ("truck", 13500)}


def lighten(source, name, want):
    raw = (GAME/source).read_bytes()
    k = unpack("<I", raw[12:16])[0]
    doc, body = json.loads(raw[20:20+k]), raw[28+k:]

    def read(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        kind, wide = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
        step = v.get("byteStride", kind.itemsize*wide)
        start = v.get("byteOffset", 0)+a.get("byteOffset", 0)
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(body, "u1", offset=start), (a["count"], kind.itemsize*wide), (step, 1))
        return rows.copy().view(kind).reshape(a["count"], wide)

    parts = {}
    prims = doc["meshes"][0]["primitives"]
    for n, prim in enumerate(prims):
        a = {key: read(i) for key, i in prim["attributes"].items()}
        count = len(a["POSITION"])
        uv = a["TEXCOORD_0"]/65535. if "TEXCOORD_0" in a else np.zeros((count, 2))
        other = np.zeros((count, 4))
        cols = [a["POSITION"].astype(float), a["NORMAL"]/32767., np.arange(count)[:, None].astype(float), uv, other, np.zeros((count, 2))]
        f = read(prim["indices"]).reshape(-1, 3).astype(np.int64)
        # Nobody lies down under them.
        f = f[~((cols[0][f][..., 1].max(1) < .62) & (cols[1][f][..., 1].mean(1) < -.45))]
        parts[str(n)] = SimpleNamespace(cols=[[c] for c in cols], faces=[f], raw=a)
    kitchen_thin.thin(SimpleNamespace(nodes={"car": parts}), want)

    blobs, views, accs = [], [], []

    def put(rows, like, target):
        a = {key: like[key] for key in ("componentType", "type", "normalized") if key in like}
        rows = np.ascontiguousarray(rows)
        pad = -rows.shape[1]*rows.itemsize % 4 if target == 34962 else 0
        data = np.pad(rows.view("u1").reshape(len(rows), -1), ((0, 0), (0, pad))).tobytes()
        a.update(bufferView=len(views), count=len(rows))
        views.append(dict(buffer=0, byteOffset=sum(map(len, blobs)), byteLength=len(data), target=target))
        if pad:
            views[-1]["byteStride"] = rows.shape[1]*rows.itemsize+pad
        blobs.append(data+b"\0"*(-len(data) % 4))
        accs.append(a)
        return len(accs)-1

    for n, prim in enumerate(prims):
        m = parts[str(n)]
        keep = m.cols[2][0][:, 0].round().astype(int)
        for key, i in list(prim["attributes"].items()):
            prim["attributes"][key] = put(m.raw[key][keep], doc["accessors"][i], 34962)
            if key == "POSITION":
                accs[-1].update(min=m.raw[key][keep].min(0).tolist(), max=m.raw[key][keep].max(0).tolist())
        prim["indices"] = put(m.faces[0].astype("<u4").reshape(-1, 1), {"componentType": 5125, "type": "SCALAR"}, 34963)
    data = b"".join(blobs)
    doc.update(accessors=accs, bufferViews=views, buffers=[dict(byteLength=len(data))])
    head = json.dumps(doc, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    (GAME/f"town/kit/{name}.glb").write_bytes(pack("<4sIIII", b"glTF", 2, 28+len(head)+len(data), len(head), 0x4E4F534A)+head+pack("<II", len(data), 0x004E4942)+data)


if __name__ == "__main__":
    for source_, (name_, want_) in WANT.items():
        lighten(source_, name_, want_)
