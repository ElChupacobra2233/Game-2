"""Bench for things.py and people.py: stocks, shelter and the file they end in.

A thing is a set of meshes from tools/station/hall_shapes.py. Every vertex of a
solid carries its colour times the shelter it stands in (COLOR.rgb), how open
its edge lies (COLOR.a), what it is made of (UV.x, see KINDS) and its roughness
and metal (UV2). So everything solid of the hub is one finish,
game/town/hub/hub.gdshader, and everything with writing on it a second one.
"""
import json
import struct
import sys
from math import pi
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT/"tools/station"), str(ROOT/"tools/storm/figure")]
from hall_shapes import Mesh, join  # noqa: E402

OUT = ROOT/"game/town/hub"
KINDS = {"paint": 0, "metal": 1, "wool": 2, "canvas": 3, "glaze": 4, "wood": 5, "hair": 6, "skin": 7, "lamp": 8, "resin": 9, "cloth": 10, "wet": 11}
# Colour as the eye sees it, kind, roughness, metal.
STOCKS = {
    "ivory": ("c4b590", "resin", .40, 0.), "ivory_dark": ("8f8163", "resin", .5, 0.), "black": ("1b1a18", "resin", .46, 0.), "rubber": ("191817", "resin", .82, 0.),
    "red_lens": ("5a120c", "resin", .22, 0.), "amber_lens": ("7a4c12", "lamp", .22, 0.), "green_lens": ("27401f", "lamp", .22, 0.),
    "steel": ("9a9a94", "metal", .42, .9), "worn": ("a7a59b", "metal", .33, .95), "lead": ("5c5f60", "metal", .62, .45), "copper": ("9a5a38", "metal", .36, .9),
    "zinc": ("8d918d", "metal", .5, .75), "brass": ("8d7340", "metal", .40, .85), "iron": ("3b3c39", "paint", .55, .1),
    "grey": ("6a6d68", "paint", .48, 0.), "olive": ("4b5040", "paint", .55, 0.), "wall_green": ("5b6a58", "paint", .5, 0.), "yellow": ("b98a24", "resin", .46, 0.),
    "charcoal": ("2a2b2b", "resin", .5, 0.), "case": ("30322f", "resin", .56, 0.), "grille": ("0d0d0c", "resin", .8, 0.),
    "wool": ("66686a", "wool", .97, 0.), "wool_edge": ("3d4042", "wool", .97, 0.), "canvas": ("77715a", "canvas", .93, 0.), "pillow": ("9d988a", "cloth", .95, 0.),
    "enamel": ("d2cebf", "glaze", .22, 0.), "enamel_edge": ("23314a", "glaze", .24, 0.), "coffee": ("1b0f08", "glaze", .08, 0.), "pine": ("8a6a45", "wood", .7, 0.),
    "hair_brown": ("2f2118", "hair", .62, 0.), "hair_white": ("a7a39a", "hair", .62, 0.), "hair_grey": ("5e5a55", "hair", .62, 0.), "hair_black": ("151312", "hair", .55, 0.),
    "skin": ("9c7258", "skin", .55, 0.), "skin_old": ("a07e68", "skin", .6, 0.), "denim": ("2d3a4a", "cloth", .92, 0.), "tan": ("6d5f47", "cloth", .92, 0.), "drab": ("45443a", "cloth", .93, 0.),
    "dress": ("5a5560", "cloth", .92, 0.), "boot": ("231d18", "resin", .6, 0.), "slipper": ("6f5a58", "cloth", .95, 0.), "felt": ("5b4c39", "cloth", .95, 0.), "cap": ("2f3a33", "cloth", .93, 0.),
    "coat": ("4e4a40", "cloth", .9, 0.), "slicker": ("a27a1c", "resin", .38, 0.), "element": ("7a2a10", "lamp", .5, 0.), "shade": ("b89f6d", "lamp", .8, 0.), "dark": ("050505", "resin", .95, 0.),
}
for i, tint in enumerate(("7d2a20", "2c4668", "b8b2a0", "3f5a36", "9a7a2c", "4c3a5a")): STOCKS[f"wire_{i}"] = (tint, "resin", .5, 0.)


def rgb(text):
    return np.array([int(text[i:i+2], 16) for i in (0, 2, 4)])/255.


class Thing:
    """Meshes by stock. Prints lie on "print" and carry their own uv."""
    def __init__(self, name, reach=.10, floor=None, rays=128):
        self.name, self.reach, self.floor, self.rays, self.parts = name, reach, floor, rays, []

    def add(self, stock, *meshes):
        self.parts += [(stock, m) for m in meshes]
        return self

    def fit(self, other, f=lambda m: m):
        self.parts += [(s, f(m)) for s, m in other.parts]
        return self


def directions(n):
    k = np.arange(n)+.5
    y, a = 1-2*k/n, pi*(1+5**.5)*k
    r = np.sqrt(1-y*y)
    return np.stack([r*np.cos(a), y, r*np.sin(a)], 1)


def grains(meshes, step):
    """Points all over the faces, closer to each other than a cell of the depth grid."""
    out = []
    for m in meshes:
        a, b, c = (m.p[m.t[:, k]] for k in range(3))
        long = np.maximum.reduce([np.linalg.norm(b-a, axis=1), np.linalg.norm(c-b, axis=1), np.linalg.norm(a-c, axis=1)])
        n = np.clip(np.ceil(long/step), 1, 90).astype(int)
        for k in np.unique(n):
            w = [(i/k, j/k) for i in range(k+1) for j in range(k+1-i)]
            u = np.array(w)
            s = n == k
            out.append((a[s][:, None]*(1-u.sum(1))[None, :, None]+b[s][:, None]*u[None, :, :1]+c[s][:, None]*u[None, :, 1:]).reshape(-1, 3))
    return np.concatenate(out)


def shelter(points, normals, meshes, reach, rays=128, floor=None, cells=220):
    """Share of the sky over each point that nothing closes within reach."""
    span = max(np.ptp(np.concatenate([m.p for m in meshes]), axis=0).max(), .01)*1.75
    step = max(span/cells, .0012)
    grain = grains(meshes, step*.8)
    mid = (grain.min(0)+grain.max(0))/2
    n = int(span/step)+3
    seen, all_ = np.zeros(len(points)), np.zeros(len(points))
    for d in directions(rays):
        w = normals@d
        up = w > .02
        if not up.any(): continue
        x = np.cross(d, [0, 1., 0] if abs(d[1]) < .9 else [1., 0, 0]); x /= np.linalg.norm(x)
        y = np.cross(d, x)
        at = lambda q: (np.clip(((q-mid)@x/step+n/2).astype(int), 0, n-1), np.clip(((q-mid)@y/step+n/2).astype(int), 0, n-1))
        depth = np.full((n, n), -1e9)
        np.maximum.at(depth, at(grain), grain@d)
        q = points[up]+normals[up]*step*.9
        gap = depth[at(q)]-q@d-step*1.3
        block = np.where(gap > 0, np.exp(-(gap/reach)**2), 0.)
        if floor is not None and d[1] < -.02:
            block = np.maximum(block, np.exp(-((points[up, 1]-floor)/(-d[1])/reach)**2))
        seen[up] += w[up]*(1-block); all_[up] += w[up]
    return np.clip(seen/np.maximum(all_, 1e-6), 0, 1)


def ground(meshes, half, pixels, reach, at=(0., 0.), y=0., rays=160):
    """How dark the floor gets under a thing. A picture seen from above, x to the right, z down."""
    u = (np.arange(pixels[0])+.5)/pixels[0]*2-1
    v = (np.arange(pixels[1])+.5)/pixels[1]*2-1
    X, Z = np.meshgrid(u*half[0]+at[0], v*half[1]+at[1])
    p = np.stack([X, np.full_like(X, y), Z], -1).reshape(-1, 3)
    s = shelter(p, np.tile([0, 1., 0], (len(p), 1)), meshes, reach, rays).reshape(pixels[1], pixels[0])
    edge = np.minimum(np.clip((1-abs(u))/.12, 0, 1)[None, :], np.clip((1-abs(v))/.12, 0, 1)[:, None])
    return (1-s)*edge*edge*(3-2*edge)


def finished(thing):
    """One mesh for the solids and one for the prints of a thing."""
    solid = [m for s, m in thing.parts if s != "print"]
    every = [m for _, m in thing.parts]
    out = {}
    for group in ("solid", "print"):
        mine = [(s, m) for s, m in thing.parts if (s == "print") == (group == "print")]
        if not mine: continue
        whole = join([m for _, m in mine])
        open_ = shelter(whole.p, whole.n, solid or every, thing.reach, thing.rays, thing.floor)
        light = np.clip(.10+.95*open_, 0, 1)**(1/2.2)
        tint, kind, rm = [], [], []
        for s, m in mine:
            c, k, r, metal = STOCKS[s] if s != "print" else ("ffffff", "paint", .85, 0.)
            tint.append(np.tile(rgb(c), (len(m.p), 1))); kind.append(np.full(len(m.p), KINDS[k])); rm.append(np.tile([r, metal], (len(m.p), 1)))
        whole.tone = np.clip(whole.tone*np.concatenate(tint)*light[:, None], 0, 1)
        if group == "solid": whole.uv = np.stack([np.concatenate(kind)+.0, np.zeros(len(whole.p))], 1)
        whole.uv2 = np.concatenate(rm)
        out[group] = whole
    return out


def export(things, path, generator):
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, extra=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(extra or {})})
        return len(accessors)-1
    total = 0
    for thing in things:
        count = 0
        for group, m in finished(thing).items():
            count += len(m.t)
            p = m.p.astype("<f4")
            colour = np.clip(np.column_stack([m.tone, m.e])*255+.5, 0, 255).astype("u1")
            at = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}),
                  "NORMAL": put(m.n.astype("<f4"), "VEC3", 5126, 34962), "COLOR_0": put(colour, "VEC4", 5121, 34962, {"normalized": True}),
                  "TEXCOORD_0": put(m.uv.astype("<f4"), "VEC2", 5126, 34962), "TEXCOORD_1": put(m.uv2.astype("<f4"), "VEC2", 5126, 34962)}
            meshes.append({"name": f"{thing.name}__{group}", "primitives": [{"attributes": at, "indices": put(m.t.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]})
            nodes.append({"name": f"{thing.name}__{group}", "mesh": len(meshes)-1})
        total += count
        print(f"{thing.name:16s}{count:7d} triangles")
    while len(blob) % 4: blob.append(0)
    head = json.dumps({"asset": {"version": "2.0", "generator": generator}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    head += b" "*(-len(head) % 4)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
    print(f"{path.relative_to(ROOT)}  {total} triangles  {path.stat().st_size} bytes")
