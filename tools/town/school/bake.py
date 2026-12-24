#!/usr/bin/env python3
"""The building and everything in it that never moves, with the light in it.

	/tmp/venv/bin/python tools/town/school/bake.py       after prints.py. 40 s on four cores.

Reads the boxes and the list STILL of game/town/school/plan.gd, takes the
fixtures from things.py and writes game/town/school/still.glb: one node for each
finish. Every corner carries

	COLOR_0      paint, and in alpha how open the place is (corners are dark)
	TEXCOORD_0   place on prints.png
	TEXCOORD_1   light that comes round one or more corners, per unit of the lamp:
	             x of the red sign, y of the flashlight in the open cupboard
	TEXCOORD_2,3 share of the direct light of four groups of lamps, CUSTOM0 in Godot:
	             0 cupboard shut, 1 cupboard open, 2 red sign, 3 street lamp
"""
import json, sys, time
from pathlib import Path
from struct import pack
import numpy as np

HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]
sys.path[:0] = [str(HERE), str(ROOT/"tools/kit")]
import things
from things import Mesh, box, join
from shade import Shadow, cut, spread, unit

PLAN = {k: things.plan(k) for k in ("FLOORS", "WALLS", "CEILINGS", "STILL")}
BOY = np.array([-14.90, .055, 12.03])		# It lies on the floor of the cupboard. Same numbers in place.gd.
LAMPS = [dict(at=BOY, aim=(1, 0, 0), shade=(-3, -2), size=.03), dict(at=BOY, aim=(.105, .19, -.976), shade=(.50, .97), size=.03, spill=.10),
         dict(at=(-12.88, 1.95, 0), aim=(1, 0, 0), shade=(-.2, .3), size=.09), dict(at=(3, 6.85, 15.6), aim=(0, -1, 0), shade=(-.03, .4), size=.2)]
# Where somebody can be: x, y, z of two corners.
ROOMS = [(-13, -.54, -1.3, 16.1, 2.36, 1.3), (14.5, 0, -2.9, 16.1, 2.36, -1.3), (-13, -.54, 1.3, -10.6, 2.36, 7.4), (-15.2, -.18, 7.4, -8.2, 2.36, 13.4),
         (-2, -.54, 1.3, 1, 2.36, 5.3), (4, -.54, 1.3, 9, 2.36, 5.3)]
HOLES = [(6, .45, 1.3, 8.4, 1.6, 1.5), (4.3, -.54, 1.3, 5.2, 1.51, 1.5), (14.8, 0, -1.5, 15.7, 2.05, -1.3), (16.1, 0, -.5, 16.3, 2.1, .5), (-12.4, -.54, 7.4, -11.2, 1.72, 7.6), (-8.2, .65, 9, -8, 1.95, 11.8)]
FACE = {"wall": (.50, .50, .42), "floor": (.05, .04, .025), "top": (.36, .33, .26), "brick": (.2, .09, .06)}

def within(p, boxes, more=0.):
    out = np.zeros(len(p), bool)
    for b in boxes: out |= ((p > np.array(b[:3])-more) & (p < np.array(b[3:])+more)).all(1)
    return out

def shell():
    """The faces of all boxes that somebody could see, in pieces a foot wide."""
    kinds = {"wall": [], "floor": [], "top": [], "brick": []}
    solid = {k: {n: (b[0], b[2], b[4], b[1], b[3], b[5]) for n, b in PLAN[k].items() if n not in ("yard", "side")} for k in ("FLOORS", "WALLS", "CEILINGS")}
    every = [b for t in solid.values() for b in t.values()]
    for table, base in (("FLOORS", "floor"), ("WALLS", "wall"), ("CEILINGS", "top")):
        for title, b in solid[table].items():
            near = title.startswith(("nursery", "sun", "over_nursery")); fine = (.24 if near else .44) if base == "wall" else (.24 if near else .50)
            ticks = []
            for k in range(3):
                cuts = sorted({round(v, 4) for q in every for v in (q[k], q[k+3]) if b[k]-1e-6 < v < b[k+3]+1e-6})
                row = [cuts[0]]
                for v in cuts[1:]:
                    m = max(1, int(np.ceil((v-row[-1])/fine))); row += list(np.linspace(row[-1], v, m+1)[1:])
                ticks.append(np.array(row))
            coarse = [np.array(t[:1].tolist()+[v for v in t[1:-1] if any(abs(v-q[a]) < 1e-3 or abs(v-q[a+3]) < 1e-3 for q in every)]+t[-1:].tolist()) for a, t in enumerate(ticks)]
            for axis in range(3):
                i, j = (axis+1) % 3, (axis+2) % 3
                for side in (0, 1):
                  n = np.zeros(3); n[axis] = 2*side-1
                  for grid, outside in ((ticks, False), (coarse, True)):
                    A, B = np.meshgrid(grid[i], grid[j], indexing="ij"); p = np.zeros(A.shape+(3,)); p[..., i] = A; p[..., j] = B; p[..., axis] = b[axis+3*side]
                    mid = (p[:-1, :-1]+p[1:, 1:]).reshape(-1, 3)/2; at = mid+n*.02
                    free = ~within(at, every, -1e-4); seen = within(at, ROOMS+HOLES)
                    out = within(at, [(-15.5, 0., -3.2, 16.4, 3.3, 5.6), (-15.5, 0., 5.3, -7.9, 3.3, 13.7)], .1) & ~within(at, [(-15.4, -.6, -3.1, 16.3, 2.5, 5.5), (-15.4, -.6, 5.4, -8, 2.5, 13.6)])
                    k = np.arange(A.size).reshape(A.shape); quad = np.stack([k[:-1, :-1], k[1:, :-1], k[1:, 1:], k[:-1, 1:]], -1).reshape(-1, 4)
                    for want, kind in ((out, "brick"),) if outside else ((seen, base),):
                        q = quad[free & want & (mid[:, 1] > -.56)]
                        if not len(q): continue
                        used, back = np.unique(q, return_inverse=True); q = back.reshape(-1, 4)
                        kinds[kind].append(Mesh(p.reshape(-1, 3)[used], np.tile(n, (len(used), 1)), np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])))
    return {k: join(v) for k, v in kinds.items() if v}

def furnish():
    things.make_all(); parts = {}
    for name, x, y, z, turn in PLAN["STILL"]:
        for stock, meshes in things.shop.fixtures[name].parts.items():
            if stock == "wood" and name.split("_")[0] in ("rail", "speaker", "counter", "stand", "cork", "board"): stock = "wood_level"
            if stock == "wood" and name in ("cupboards", "shelf"): stock = "wood_cross" if name == "cupboards" else "wood_level"
            whole = join(meshes)
            if name in ("cupboards", "stand"): whole = finer(whole, .14 if stock == "coat" else .30)
            parts.setdefault(stock, []).append(whole.turn("y", turn).move(x, y, z))
    return {k: join(v) for k, v in parts.items()}

def finer(m, longest):
    """Large faces need points in their middle, or there is no light on them."""
    c, t = cut({"POSITION": m.p, "NORMAL": m.n, "e": m.e[:, None], "uv": m.uv, "tone": m.tone}, m.t, longest)
    return Mesh(c["POSITION"], c["NORMAL"], t, c["e"][:, 0], c["uv"], c["tone"])

def inwards(m, far=.014):
    """Where the light of each corner is measured: a finger's breadth into its faces."""
    mid = m.p[m.t].mean(1); s = np.zeros_like(m.p); n = np.zeros(len(m.p))
    for k in range(3): np.add.at(s, m.t[:, k], mid); np.add.at(n, m.t[:, k], 1)
    way = s/np.maximum(n, 1)[:, None]-m.p; long = np.linalg.norm(way, axis=1, keepdims=True); way[n == 0] = 0
    return m.p+way*np.minimum(1, far/np.maximum(long, 1e-9))*.98

def linear(c): return ((np.clip(c, 0, 1)+.055)/1.055)**2.4

class Room:
    """All triangles, and what each of them sends back."""
    def __init__(self, meshes, extra=()):
        self.p, self.t, self.c, at = [], [], [], 0
        for m, colour in list(meshes)+list(extra):
            self.p.append(m.p); self.t.append(m.t+at); self.c.append(np.broadcast_to(colour, m.p.shape)); at += len(m.p)
        self.p, self.t, self.c = map(np.concatenate, (self.p, self.t, self.c))
        self.shadow = Shadow(); self.shadow.add(self.p, self.t)
    def meet(self, o, d):
        got = self.shadow.scene.run(o.astype("f4"), d.astype("f4"), query="INTERSECT", output=1)
        return got["primID"].astype(np.int64), got["u"], got["v"], got["tfar"]

def direct(shadow, p, n, lamp):
    at = np.array(lamp["at"], float); see = shadow.lamp(p, n, at, lamp["size"], 24)
    way = at-p; d2 = (way**2).sum(1); l = way/np.sqrt(d2)[:, None]
    t = np.clip((-(l@np.array(lamp["aim"], float))-lamp["shade"][0])/(lamp["shade"][1]-lamp["shade"][0]), 0, 1)
    return see, see*np.maximum(0, (n*l).sum(1))*(t*t*(3-2*t)+lamp.get("spill", 0))/(d2+lamp["size"]**2)

def hemi(rays):
    k = np.arange(rays)+.5; r = np.sqrt(k/rays); a = k*np.pi*(1+5**.5); return np.c_[r*np.cos(a), r*np.sin(a), np.sqrt(1-r*r)]

def gather(room, p, n, fields, rays=160, open_=True):
    """Mean of what the half space over each point sends, and how open it is."""
    s = np.where(np.abs(n[:, :1]) > .9, [[0, 1., 0]], [[1., 0, 0]]); u = unit(np.cross(n, s)); v = np.cross(n, u)
    spin = np.random.default_rng(1).random(len(p))*2*np.pi; c, s = np.cos(spin)[:, None], np.sin(spin)[:, None]; u, v = u*c+v*s, v*c-u*s
    out = np.zeros((len(p), fields.shape[1])); free = np.zeros(len(p)); start = p+n*.006
    for w in hemi(rays):
        d = u*w[0]+v*w[1]+n*w[2]; f, a, b, far = room.meet(start, d); on = f >= 0
        t = room.t[f[on]]; a, b = a[on][:, None], b[on][:, None]
        out[on] += fields[t[:, 0]]*(1-a-b)+fields[t[:, 1]]*a+fields[t[:, 2]]*b
        free += np.where(on, np.minimum(1., far/1.3), 1.)
    return out/rays, free/rays

def store(path, nodes):
    meta = dict(asset=dict(version="2.0", generator="tools/town/school/bake.py"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=[], meshes=[], accessors=[], bufferViews=[]); blob = bytearray()
    def put(a, kind, code, target=34962, **more):
        a = np.ascontiguousarray(a); blob.extend(b"\0"*(-len(blob) % 4))
        meta["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target)); blob.extend(a.tobytes())
        meta["accessors"].append(dict(bufferView=len(meta["bufferViews"])-1, componentType=code, count=len(a), type=kind, **more)); return len(meta["accessors"])-1
    share = lambda a: np.round(np.clip(a, 0, 1)*65535).astype("<u2")
    for name, (m, tone, uv2, seen) in nodes.items():
        p = m.p.astype("<f4"); a = dict(POSITION=put(p, "VEC3", 5126, min=p.min(0).tolist(), max=p.max(0).tolist()), NORMAL=put(m.n.astype("<f4"), "VEC3", 5126), COLOR_0=put(share(tone), "VEC4", 5123, normalized=True),
            TEXCOORD_0=put(m.uv.astype("<f4"), "VEC2", 5126), TEXCOORD_1=put(uv2.astype("<f4"), "VEC2", 5126), TEXCOORD_2=put(share(seen[:, :2]), "VEC2", 5123, normalized=True), TEXCOORD_3=put(share(seen[:, 2:]), "VEC2", 5123, normalized=True))
        meta["meshes"].append(dict(name=name, primitives=[dict(attributes=a, indices=put(m.t.astype("<u4").ravel(), "SCALAR", 5125, 34963))])); meta["nodes"].append(dict(name=name, mesh=len(meta["meshes"])-1))
    blob.extend(b"\0"*(-len(blob) % 4)); meta["buffers"] = [dict(byteLength=len(blob))]; head = json.dumps(meta, separators=(",", ":")).encode(); head += b" "*(-len(head) % 4)
    path.write_bytes(pack("<4sIIII", b"glTF", 2, 28+len(head)+len(blob), len(head), 0x4E4F534A)+head+pack("<II", len(blob), 0x004E4942)+blob)

def main():
    began = time.time(); say = lambda *a: print(f"{time.time()-began:5.1f} s ", *a, flush=True)
    nodes = {f"shell_{k}": m for k, m in shell().items()}; nodes |= furnish()
    colour = {k: np.array(FACE[k[6:]]) if k.startswith("shell_") else linear(m.tone) for k, m in nodes.items()}
    say({k: len(m.t) for k, m in nodes.items()}, sum(len(m.t) for m in nodes.values()), "triangles")
    # His door throws shadows too, but it moves: two rooms, one with it shut, one with it open.
    door = [join(q) for q in things.shop.fixtures["door_1"].parts.values()]
    others = [(m.move(-14.719, -.04, 9.88+1.2*i), linear(m.tone)) for i in range(2) for m in door]
    shut = [(m.move(-14.719, -.04, 12.28), linear(m.tone)) for m in door]; wide = [(m.turn("y", -104).move(-14.719, -.04, 12.28), linear(m.tone)) for m in door]
    body = [(nodes[k], colour[k]) for k in nodes]
    closed, opened = Room(body, others+shut), Room(body, others+wide)
    p = np.concatenate([m.p for m in nodes.values()]); look = np.concatenate([inwards(m) for m in nodes.values()]); n = np.concatenate([m.n for m in nodes.values()]); paint = np.concatenate([np.broadcast_to(colour[k], m.p.shape) for k, m in nodes.items()])
    seen = np.stack([direct(closed.shadow if i == 0 else opened.shadow, look, n, lamp)[0] for i, lamp in enumerate(LAMPS)], 1); say("direct light")
    # Round the corners: red sign and open cupboard, three times back and forth.
    first = np.zeros((len(opened.p), 2)); first[:len(p)] = np.stack([direct(opened.shadow, look, n, LAMPS[i])[1] for i in (2, 1)], 1)
    grey = opened.c.mean(1, keepdims=True); sent = first*grey/np.pi; near = np.zeros_like(first)
    for turn in range(3):
        got, free = gather(opened, look, n, sent, 160 if turn == 2 else 64); near[:len(p)] = got; sent = (first/np.pi+near)*grey; say("round", turn+1, got.max(0).round(4), got.mean(0).round(6))
    at, out = 0, {}
    for k, m in nodes.items():
        q = slice(at, at+len(m.p)); at += len(m.p)
        out[k] = (m, np.c_[m.tone, free[q]], got[q], seen[q])
    path = ROOT/"game/town/school/still.glb"; store(path, out); say(path.relative_to(ROOT), round(path.stat().st_size/1e6, 2), "MB")

if __name__ == "__main__": main()
