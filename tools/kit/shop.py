"""The workshop: things of a room, what holds them together, and the model file.

    from shop import *
    shop = Shop("motel")
    bed = shop.fixture("bed")                       # stands still
    bed.add("oak", box(1.4, .04, .02, .003).move(0, .5, 0))
    door = shop.fixture("door", at=(1.2, 0, 2.8), moves=True)   # a part of its own
    door.add("woodpaint", ...)                      # measured from its hinge
    shop.export()

Everything that stands still becomes one mesh with one surface for each finish. Every
thing that moves is a node of its own, with its pivot at `at`. export() also cuts the
light sheet (charts.py) and writes what light.py needs to build/town/<place>/model.npz.
"""
import hashlib
import json
import struct
import sys
import time
from math import pi, sin, cos, tan, sqrt, atan2, radians, degrees
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path: sys.path.insert(0, str(HERE))
import charts as light_charts
from shapes import *
from stock import STOCKS, GRAIN, laid, part, printed, glass, glow, albedo, means, linear, colour

ROOT = HERE.parents[1]
WORK = ROOT/"build/town"
CORNER = .16			# Metres between two corners that keep light.


class Fixture:
    def __init__(self, shop, name, at, yaw, moves, casts, states, parent, corner, density, seen=True):
        self.shop, self.name, self.at, self.yaw, self.moves, self.casts = shop, name, tuple(map(float, at)), yaw, moves, casts
        self.states, self.parent, self.corner, self.density, self.parts, self.seen = states, parent, corner, density, {}, seen

    def add(self, stock, *meshes):
        """Put shapes in, all of one stock. Gives the fixture back, so calls can follow."""
        if stock not in self.shop.stocks: raise KeyError(f"{self.name}: nobody knows the stock {stock}")
        self.parts.setdefault(stock, []).extend(meshes)
        return self

    def world(self, mesh):
        mesh = mesh.turn("y", self.yaw).move(*self.at)
        return self.shop.fixtures[self.parent].world(mesh) if self.parent else mesh


def other(path):
    """The shapes in a model file of somebody else, as one mesh."""
    data = Path(path).read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    told, rest = json.loads(data[20:20+size]), data[28+size:]
    kinds = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}
    def read(i):
        a = told["accessors"][i]; v = told["bufferViews"][a["bufferView"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(rest, kinds[a["componentType"]], a["count"]*wide, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, wide)
    parts = []
    for node in told["nodes"]:
        if "mesh" not in node: continue
        for p in told["meshes"][node["mesh"]]["primitives"]:
            parts.append(Mesh(read(p["attributes"]["POSITION"])+np.array(node.get("translation", [0, 0, 0])), read(p["attributes"]["NORMAL"]), read(p["indices"]).reshape(-1, 3)))
    return join(parts)


class Shop:
    def __init__(self, place, density=128.):
        self.place, self.density = place, density
        self.fixtures, self.stocks = {}, dict(STOCKS)
        self.out = ROOT/"game/town"/place

    def stock(self, name, what):
        self.stocks[name] = what
        return name

    def fixture(self, name, at=(0, 0, 0), yaw=0., moves=False, casts=True, states=None, parent=None, corner=CORNER, density=None, seen=True):
        """states: names of the states of the place in which it is there, None for all.
        casts=False: throws no traced shade, for things that are carried away. corner: metres
        between two corners that keep light. density: pixels of light for each metre.
        seen=False: only shades the traced light, like a person whose model comes later."""
        if name in self.fixtures: return self.fixtures[name]
        fx = Fixture(self, name, at, yaw, moves, casts, (states,) if isinstance(states, str) else states, parent, corner, density or self.density, seen)
        self.fixtures[name] = fx
        return fx

    # --- The model ---------------------------------------------------------

    def _surfaces(self):
        """Node, finish and mesh of everything in the numbers of the place, with its light places."""
        groups = {}
        # Whoever is not seen comes last, so that the numbers of the rest stay when they change.
        for fx in sorted(self.fixtures.values(), key=lambda fx: not fx.seen):
            node = fx.name if fx.moves else "still" if not fx.states else "still_"+"_".join(fx.states)
            for stock, parts in fx.parts.items():
                if not parts: continue
                kind = self.stocks[stock]["kind"]
                surface = "parts" if kind == "part" else "print" if kind == "print" and not self.stocks[stock].get("atlas") else stock
                groups.setdefault((node, surface), []).append((fx, stock, join([fx.world(m) for m in parts])))
        return groups

    def export(self, name="set", quiet=False):
        start = time.time()
        known = means()
        pieces, all_charts, points, count = [], [], [], 0
        ids = list(self.stocks)
        for (node, surface), items in self._surfaces().items():
            for fx, stock, mesh in items:
                what = self.stocks[stock]
                far = np.abs(mesh.p).max() if len(mesh.p) else 0
                if not far < 500: raise SystemExit(f"{fx.name}: a piece of {stock} reaches {far:.0f} m far, some sum in it has gone wrong")
                size = .5*np.linalg.norm(np.cross(mesh.p[mesh.t[:, 1]]-mesh.p[mesh.t[:, 0]], mesh.p[mesh.t[:, 2]]-mesh.p[mesh.t[:, 0]]), axis=1)
                mesh = Mesh(mesh.p, mesh.n, mesh.t[size > 1e-10], mesh.e, mesh.uv, mesh.tone)
                flat, own = light_charts.divide(mesh.p, mesh.t, mesh.n, fx.density) if fx.seen and what["kind"] in ("laid", "part", "print") else ([], np.full(len(mesh.t), -1))
                split = []
                for number, chart in enumerate(flat):
                    split.append((_some(mesh, own == number), len(all_charts)+number))
                rest = _some(mesh, own < 0)
                if len(rest.t): split.append((finer(rest, fx.corner), -1))
                all_charts += flat
                for m, chart in split:
                    pieces.append({"node": node, "surface": surface, "stock": stock, "mesh": m, "chart": chart, "fx": fx})
        sheet = light_charts.lay_out(all_charts)
        where, base = {}, 0
        for piece in pieces:
            m = piece["mesh"]
            if piece["chart"] >= 0:
                piece["uv2"] = light_charts.spots(all_charts[piece["chart"]], m.p, sheet)
                piece["first"] = np.full(len(m.p), -1)
                continue
            key = np.concatenate([np.round(m.p*2e4), np.round(m.n*60)], 1).astype(np.int64)
            _, pick, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
            piece["first"] = count+back.reshape(-1)
            points.append(np.concatenate([m.p[pick], m.n[pick]], 1))
            piece["owner"] = np.full(len(pick), ids.index(piece["stock"]))
            count += len(pick)
            piece["uv2"] = np.stack([-(piece["first"]+1.), np.zeros(len(m.p))], 1)
        self._write(name, [p for p in pieces if p["fx"].seen], known)
        points = np.concatenate(points) if points else np.zeros((0, 6))
        # For the tracer.
        P, N, T, S, UV, F, C, M, base = [], [], [], [], [], [], [], [], 0
        states = sorted({s for fx in self.fixtures.values() for s in (fx.states or ())})
        mask = lambda fx: sum(1 << i for i, s in enumerate(states) if not fx.states or s in fx.states) if states else 1
        for piece in pieces:
            m, fx = piece["mesh"], piece["fx"]
            P.append(m.p); N.append(m.n); T.append(m.t+base); base += len(m.p)
            S.append(np.full(len(m.t), ids.index(piece["stock"])))
            UV.append(piece["uv2"]); F.append(piece["first"]); C.append(np.full(len(m.t), piece["chart"]))
            M.append(np.full(len(m.t), mask(fx) if fx.casts and self.stocks[piece["stock"]].get("cast", True) else 0))
        owner = np.concatenate([p["owner"] for p in pieces if "owner" in p]) if count else np.zeros(0, int)
        chart_stock = np.zeros(len(all_charts), int)
        for piece in pieces:
            if piece["chart"] >= 0: chart_stock[piece["chart"]] = ids.index(piece["stock"])
        work = WORK/self.place
        work.mkdir(parents=True, exist_ok=True)
        table = np.array([[*albedo(self.stocks[s], known), self.stocks[s].get("thin", 0.)] for s in ids])
        chart_mask = np.zeros(len(all_charts), int)
        point_mask = np.zeros(count, int)
        for piece in pieces:
            if piece["chart"] >= 0: chart_mask[piece["chart"]] |= mask(piece["fx"])
            else: np.bitwise_or.at(point_mask, piece["first"], mask(piece["fx"]))
        there = [p for p in pieces if p["fx"].seen]
        digest = hashlib.sha1(np.concatenate([np.round(np.concatenate([p["uv2"] for p in there]), 5).ravel(), np.round(np.concatenate([p["mesh"].p for p in there]), 4).ravel()]).tobytes()).hexdigest()[:10]
        np.savez(work/"model.npz", p=np.concatenate(P), n=np.concatenate(N), t=np.concatenate(T), stock=np.concatenate(S), uv2=np.concatenate(UV), first=np.concatenate(F),
                 chart=np.concatenate(C), mask=np.concatenate(M), table=table, points=points, owner=owner, sheet=np.array(sheet), states=np.array(states or [""]),
                 corner=np.array([c.corner for c in all_charts]).reshape(-1, 3), right=np.array([c.right for c in all_charts]).reshape(-1, 3),
                 down=np.array([c.down for c in all_charts]).reshape(-1, 3), out=np.array([c.out for c in all_charts]).reshape(-1, 3),
                 size=np.array([c.size for c in all_charts]).reshape(-1, 2), shape=np.array([c.shape for c in all_charts]).reshape(-1, 2),
                 at=np.array([c.at for c in all_charts]).reshape(-1, 2), chart_stock=chart_stock, chart_mask=chart_mask, point_mask=point_mask, digest=digest)
        # The sign of this model. place_light.gd compares it with that of the light.
        with open(self.out/f"{name}.gd", "a") as told: told.write(f'const MODEL := "{digest}"\n')
        total = sum(len(p["mesh"].t) for p in pieces if p["fx"].seen)
        self.total = total
        if not quiet:
            worst = {}
            for p in pieces: worst[p["fx"].name] = worst.get(p["fx"].name, 0)+len(p["mesh"].t)
            print("  ".join(f"{k} {v}" for k, v in sorted(worst.items(), key=lambda kv: -kv[1])[:16]))
        print(f"{self.place}: {total} triangles, {len(all_charts)} flat faces on a light sheet of {sheet[0]} x {sheet[1]}, {count} corners with light, {time.time()-start:.1f} s")
        return total

    def _write(self, name, pieces, known):
        """The GLB: still things joined, moving ones as nodes, and plan.gd with their finishes."""
        nodes, meshes, accessors, views, blob, materials = [], [], [], [], bytearray(), []

        def put(data, kind, component, target, extra=None):
            while len(blob) % 4: blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
            blob.extend(data.tobytes())
            accessors.append({"bufferView": len(views)-1, "componentType": component, "count": len(data), "type": kind, **(extra or {})})
            return len(accessors)-1

        order, used = {}, {}
        for piece in pieces: order.setdefault(piece["node"], {}).setdefault(piece["surface"], []).append(piece)
        children = {}
        for node, surfaces in order.items():
            fx = self.fixtures.get(node) if node in self.fixtures and self.fixtures[node].moves else None
            origin = fx.world(Mesh([[0, 0, 0]], [[0, 1, 0]], [])).p[0] if fx else np.zeros(3)
            yaw = 0.
            f = fx
            while f: yaw, f = yaw+f.yaw, self.fixtures[f.parent] if f.parent else None
            c, s = cos(-yaw*pi/180), sin(-yaw*pi/180)
            back = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
            primitives = []
            for surface, some in surfaces.items():
                used[surface] = self.stocks.get(surface, {"kind": {"parts": "part"}.get(surface, surface)})
                m = join([p["mesh"] for p in some])
                uv2 = np.concatenate([p["uv2"] for p in some])
                rgb, uv = m.tone.copy(), m.uv.copy()
                if surface == "parts":
                    i = 0
                    for p in some:
                        n, what = len(p["mesh"].p), self.stocks[p["stock"]]
                        rgb[i:i+n] *= colour(what["colour"])
                        uv[i:i+n] = [what["rough"], GRAIN[what["grain"]]+.5*what["metal"]]
                        i += n
                p = ((m.p-origin)@back.T).astype("<f4")
                n = (m.n@back.T).astype("<f4")
                tint = np.clip(np.column_stack([rgb, m.e])*255+.5, 0, 255).astype("u1")
                attributes = {"POSITION": put(p, "VEC3", 5126, 34962, {"min": p.min(0).tolist(), "max": p.max(0).tolist()}), "NORMAL": put(n, "VEC3", 5126, 34962),
                              "COLOR_0": put(tint, "VEC4", 5121, 34962, {"normalized": True}), "TEXCOORD_0": put(uv.astype("<f4"), "VEC2", 5126, 34962),
                              "TEXCOORD_1": put(uv2.astype("<f4"), "VEC2", 5126, 34962)}
                names = [x["name"] for x in materials]
                if surface not in names:
                    materials.append({"name": surface})
                    names.append(surface)
                primitives.append({"attributes": attributes, "indices": put(m.t.astype("<u4").ravel(), "SCALAR", 5125, 34963), "material": names.index(surface)})
            meshes.append({"name": node, "primitives": primitives})
            entry = {"name": node, "mesh": len(meshes)-1}
            if fx:
                entry["translation"] = [float(v) for v in origin]
                if yaw: entry["rotation"] = [0, float(sin(yaw*pi/360)), 0, float(cos(yaw*pi/360))]
            nodes.append(entry)
        # Parts that hang on other parts move with them.
        index = {n["name"]: i for i, n in enumerate(nodes)}
        top = list(range(len(nodes)))
        for n in nodes:
            fx = self.fixtures.get(n["name"])
            if fx and fx.parent and fx.parent in index:
                n["translation"] = [float(v) for v in fx.at]
                n.pop("rotation", None)
                if fx.yaw: n["rotation"] = [0, float(sin(fx.yaw*pi/360)), 0, float(cos(fx.yaw*pi/360))]
                nodes[index[fx.parent]].setdefault("children", []).append(index[n["name"]])
                top.remove(index[n["name"]])
        while len(blob) % 4: blob.append(0)
        head = json.dumps({"asset": {"version": "2.0", "generator": f"tools/town/{self.place}"}, "scene": 0, "scenes": [{"nodes": top}], "nodes": nodes, "meshes": meshes, "materials": materials,
                           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
        head += b" "*(-len(head) % 4)
        self.out.mkdir(parents=True, exist_ok=True)
        out = self.out/f"{name}.glb"
        out.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(head)+len(blob))+struct.pack("<II", len(head), 0x4E4F534A)+head+struct.pack("<II", len(blob), 0x004E4942)+bytes(blob))
        sidecar(out)
        lines = [f"## Written by tools/kit/shop.py from tools/town/{self.place}. What the surfaces of {name}.glb are made of.", "const FINISH := {"]
        for surface, what in used.items(): lines.append(f'\t"{surface}": {_gd(what)},')
        (self.out/f"{name}.gd").write_text("\n".join(lines+["}"])+"\n")


def _some(mesh, keep):
    """The part of a mesh made of the triangles in keep."""
    t = mesh.t[keep]
    use, t = np.unique(t, return_inverse=True)
    return Mesh(mesh.p[use], mesh.n[use], t.reshape(-1, 3), mesh.e[use], mesh.uv[use], mesh.tone[use])


def _gd(v):
    if isinstance(v, dict): return "{"+",".join(f'"{k}":{_gd(x)}' for k, x in v.items())+"}"
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, (list, tuple, np.ndarray)):
        v = [float(x) for x in v]
        if len(v) in (2, 3, 4): return f"Vector{len(v)}({','.join(f'{x:.5g}' for x in v)})"
        return "["+",".join(f"{x:.5g}" for x in v)+"]"
    return f"{float(v):.5g}"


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


def sidecar(path):
    """Tell the importer how to take a file, before it sees it for the first time. A
    sidecar that is there already stays, for it holds the number of the resource."""
    side = Path(str(path)+".import")
    if side.exists(): return
    res = "res://"+str(Path(path).resolve().relative_to(ROOT/"game"))
    side.write_text(SCENE.format(res=res))


# --- What holds things together ------------------------------------------------

def screw(r=.0042, slot=0., dome=.0012):
    """Slotted head seen from +Z, with its slot cut dark: (head, cut)."""
    head = lathe([(r, -.0004), (r, dome*.45), (r*.62, dome), (0, dome*1.12)], 9, .0002, axis="z").kept(.35)
    cut = sheet(lambda u, v: ((u-.5)*r*1.72, (v-.5)*r*.30, 0*u+dome*1.16), 1, 1, back=False)
    return head, cut.shade(.3).turn("z", slot)


def cross_screw(r=.0040, turn=0., dome=.0012):
    """Phillips head: (head, cut)."""
    head, cut = screw(r, turn, dome)
    return head, cut+cut.turn("z", 90)


def bolt(r=.0055, h=.0040, turn=0.):
    """Hexagon head seen from +Z."""
    return lathe([(r, 0), (r, h*.82), (r*.80, h), (0, h)], 6, .0002, axis="z").turn("z", turn).kept(.3)


def rivet(r=.0042, h=.0018, n=10):
    return lathe([(r, -.0005), (r, h*.25), (r*.80, h*.72), (r*.42, h*.97), (0, h)], n, .0002, axis="z").kept(.25)


def nail(r=.0022, h=.0006):
    return lathe([(r, -.0002), (r, h*.6), (0, h)], 7, .0001, axis="z")


def knuckle(r, pitch, count=5, n=14):
    """Hinge barrel in one piece, with a hairline where each leaf meets the next."""
    half = pitch*count/2
    line = [(0, -half), (r, -half, .0009)]
    for j in range(1, count):
        y = -half+j*pitch
        line += [(r, y-.0011, 0), (r-.0012, y, 0), (r, y+.0011, 0)]
    return lathe(line+[(r, half, .0009), (0, half)], n, .0004)


def fix(fx, stock, spots, way=(0, 0, 1), r=.0042, seed=1, slot="seal", tone=1., head=screw):
    """Screws at points (x, y, z), their heads looking along way."""
    rng = np.random.default_rng(seed)
    for at in spots:
        parts = head(r, rng.uniform(0, 180))
        for name, m in zip((stock, slot), parts if isinstance(parts, tuple) else (parts,)):
            fx.add(name, point(m.turn("x", -90), way).shade(tone).move(*at))


def eased(p, a, b, r):
    """Turn the square corners of a pressing, a by b in half size, into round ones."""
    q = p.copy()
    u, v = np.maximum(0, abs(p[:, 0])-(a-r)), np.maximum(0, abs(p[:, 1])-(b-r))
    k = np.maximum(u, v)/np.maximum(np.hypot(u, v), 1e-9)
    q[:, 0] = np.where(u > 0, np.sign(p[:, 0])*(a-r+u*k), p[:, 0])
    q[:, 1] = np.where(v > 0, np.sign(p[:, 1])*(b-r+v*k), p[:, 1])
    return q


def rubs(mesh, seed, scale):
    """A rolled edge loses its paint where hands and boxes pass, and keeps it between."""
    f = lumps(seed, scale)
    mesh.e = np.maximum(mesh.e, np.clip(.60+.42*f(mesh.p), .08, .95))
    return mesh


def crush(p, at, reach, push):
    """Knock a corner in along flat folds, the way board gives way."""
    k = np.maximum(0, 1-(np.abs(p-np.asarray(at, float))/np.asarray(reach, float)).sum(1))
    return p+k[:, None]*np.asarray(push, float)


def louvres(half, y0, z, wide, count=6, pitch=.0140):
    """Pressed hoods down both sides of a case, and the dark slot under each: (hoods, slots)."""
    line = [(0, .0085), (.0056, .0064), (.0072, .0036), (.0060, .0008, .0008), (.0048, .0006), (0, .0040)]
    hoods, slots = [], []
    for s in (-1, 1):
        for i in range(count):
            hoods.append(run(line, -wide/2, wide/2, .0010, inner=.003).turn("y", 90*s).move(s*(half-.0003), y0+pitch*i, z))
            slots.append(box(.0010, .0040, wide-.004, .0003).move(s*(half+.0003), y0+.0008+pitch*i, z))
    return join(hoods), join(slots)


def switchplate(gangs=1, ivory="ivory", toggles=True):
    """A US wall plate, 70 by 114 mm, seen from +Z: a dict of stock and mesh."""
    w = .0699+(gangs-1)*.046
    out = {ivory: [plate(rounded(w, .1143, .004, 3), .0052, .0018)], "seal": [], "steel": []}
    for k in range(gangs):
        x = (k-(gangs-1)/2)*.046
        if toggles:
            out["seal"].append(box(.0104, .0240, .0006, .0002).move(x, 0, .0053))
            out[ivory].append(box(.0088, .0125, .0160, .0014).turn("x", 28).move(x, .0035, .0085))
        for y in (-.0302, .0302):
            head, cut = screw(.0032, 20+50*k+y*900)
            out["steel"].append(head.move(x, y, .0050)); out["seal"].append(cut.move(x, y, .0050))
    return out


def outlet(ivory="ivory"):
    """A US double receptacle with its plate, seen from +Z."""
    out = {ivory: [plate(rounded(.0699, .1143, .004, 3), .0052, .0018)], "seal": [], "steel": []}
    for y in (-.0195, .0195):
        out[ivory].append(plate(rounded(.0345, .0290, .0120, 5, 0, y), .0072, .0010))
        for x, h in ((-.0063, .0079), (.0063, .0066)):
            out["seal"].append(box(.0016, h, .0004, .0001).move(x, y+.003, .0073))
        out["seal"].append(lathe([(0, 0), (.0024, 0), (0, .0002)], 8, .0001, axis="z").move(0, y-.0072, .0073))
    head, cut = screw(.0032, 35)
    out["steel"].append(head.move(0, 0, .0050)); out["seal"].append(cut.move(0, 0, .0050))
    return out


def put(fx, parts, at=(0, 0, 0), yaw=0., tone=1.):
    """Add a dict of stock and meshes to a fixture."""
    for stock, meshes in parts.items():
        for m in (meshes if isinstance(meshes, (list, tuple)) else [meshes]): fx.add(stock, m.shade(tone).turn("y", yaw).move(*at))


def strap(at, r, axis="y", way=(0, 0, 1)):
    """One-hole pipe strap round a pipe of radius r that runs along axis: a mesh of zinc."""
    w = .016
    bow = [(cos(a)*(r+.0012), sin(a)*(r+.0012)) for a in np.linspace(0, pi, 11)]
    line = [(-r-.0012, -r), *[(-x, y) for x, y in bow], (r+.0012, -r+.001), (r+.0200, -r+.001)]
    m = run([(x, y) for x, y in line], -w/2, w/2, .0004, inner=.002)
    # run() lays its section in YZ and goes along X.
    m = m.like(np.stack([m.p[:, 1]*-1, m.p[:, 0], m.p[:, 2]], 1), np.stack([m.n[:, 1]*-1, m.n[:, 0], m.n[:, 2]], 1))
    x = np.cross(np.array({"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis], float), way)
    y = np.array({"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis], float)
    f = np.stack([x, y, np.asarray(way, float)], 1)
    return m.like(m.p@f.T+np.asarray(at, float), m.n@f.T)


def conduit(path, r=.0092, bend=.09, couplings=(), n=10):
    """Thin-wall conduit through the corners of path, bent round at each. couplings: shares
    of its length where two pieces meet."""
    path = [np.asarray(p, float) for p in path]
    line = [path[0]]
    for a, b, c in zip(path[:-2], path[1:-1], path[2:]):
        u, v = (a-b)/np.linalg.norm(a-b), (c-b)/np.linalg.norm(c-b)
        reach = min(bend, .45*np.linalg.norm(a-b), .45*np.linalg.norm(c-b))
        for t in np.linspace(0, 1, 7): line.append((1-t)**2*(b+u*reach)+2*t*(1-t)*b+t**2*(b+v*reach))
    line.append(path[-1])
    line = np.array(line)
    parts = [tube(line, r, r, n)]
    length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    for share in couplings:
        d = share*length[-1]
        i = int(np.clip(np.searchsorted(length, d)-1, 0, len(line)-2))
        t = (d-length[i])/max(length[i+1]-length[i], 1e-9)
        way = line[i+1]-line[i]
        sleeve = lathe([(r, -.021), (r+.0022, -.021), (r+.0022, -.002), (r+.0014, 0), (r+.0022, .002), (r+.0022, .021), (r, .021)], n+4, .0006)
        parts.append(point(sleeve, way).move(*(line[i]+(line[i+1]-line[i])*t)))
    return join(parts)


def cable(a, b, slack=.1, r=.0035, n=7, cuts=18, wander=.0, seed=1, floor=None):
    """A cable that hangs between two points. floor: height that it comes to lie on."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.linspace(0, 1, cuts)[:, None]
    line = a+(b-a)*t
    line[:, 1] -= slack*4*(t*(1-t))[:, 0]
    if wander:
        f, g = lumps(seed, .18), lumps(seed+1, .18)
        ease = (np.sin(pi*t[:, 0]))**.5
        line[:, 0] += wander*ease*f(line); line[:, 2] += wander*ease*g(line)
    if floor is not None: line[:, 1] = np.maximum(line[:, 1], floor+r)
    return tube(line, r, r, n)


def coil(at, radius, turns, r, spread=.02, seed=3, n=6):
    """Loose coil of cable or hose, lying on y = 0 round the point at."""
    rng = np.random.default_rng(seed)
    a = np.linspace(0, turns*2*pi, int(turns*22))
    k = a/a[-1]
    wob = lambda f: sum(rng.uniform(-1, 1)*np.sin(a*q+rng.uniform(0, 6)) for q in (.31, .53, 1.17))*f/2
    line = np.stack([np.cos(a)*(radius+wob(spread)), r+np.abs(wob(r*1.2))+k*r*1.1*np.minimum(turns, 4), np.sin(a)*(radius+wob(spread))], 1)
    return tube(line+np.asarray(at, float), r, r, n)
