"""Quick look at a model without the game: python3 tools/town/hub/preview.py FILE.glb OUT.png NAME[@yaw] ..."""
import sys
import numpy as np
import trimesh
from PIL import Image
from works import grains, Mesh

scene = trimesh.load(sys.argv[1], process=False)
tiles = []
for arg in sys.argv[3:]:
    name, _, yaw = arg.partition("@")
    a = np.radians(float(yaw or 0))
    pts, cols, nor = [], [], []
    for n in scene.graph.nodes_geometry:
        if n.split("__")[0] != name: continue
        g = scene.geometry[scene.graph.get(n)[1]]
        p, f, v = np.array(g.vertices), np.array(g.faces), np.array(g.vertex_normals)
        c = np.array(g.visual.vertex_attributes["color"] if hasattr(g.visual, "vertex_attributes") and "color" in g.visual.vertex_attributes else g.visual.vertex_colors if g.visual.kind == "vertex" else np.full((len(p), 4), 160))[:, :3]/255.
        n_ = 7
        w = np.array([(i/n_, j/n_) for i in range(n_+1) for j in range(n_+1-i)])
        w = np.column_stack([1-w.sum(1), w])
        pts.append(np.einsum("kj,tjd->tkd", w, p[f]).reshape(-1, 3)); nor.append(np.einsum("kj,tjd->tkd", w, v[f]).reshape(-1, 3)); cols.append(np.einsum("kj,tjd->tkd", w, c[f]).reshape(-1, 3))
    p, v, c = np.concatenate(pts), np.concatenate(nor), np.concatenate(cols)
    v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)
    r = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    t = np.radians(14)
    r = np.array([[1, 0, 0], [0, np.cos(t), -np.sin(t)], [0, np.sin(t), np.cos(t)]])@r
    q, v = p@r.T, v@r.T
    lo, hi = q.min(0), q.max(0)
    S = 560
    k = (S-20)/max(hi[:2]-lo[:2])
    x = ((q[:, 0]-(lo[0]+hi[0])/2)*k+S/2).astype(int); y = (S/2-(q[:, 1]-(lo[1]+hi[1])/2)*k).astype(int)
    order = np.argsort(q[:, 2])
    im = np.full((S, S, 3), .10)
    light = np.clip(v@np.array([-.5, .6, .62]), 0, 1)*.9+.18
    shown = (c**1.2*light[:, None]*1.7)[order]
    big = np.concatenate([np.stack([np.clip(y[order]+dy, 0, S-1), np.clip(x[order]+dx, 0, S-1)], 1)[:, None] for dy in (0, 1) for dx in (0, 1)], 1).reshape(-1, 2)
    im[big[:, 0], big[:, 1]] = np.repeat(shown, 4, 0)
    tiles.append(im)
Image.fromarray((np.clip(np.concatenate(tiles, 1), 0, 1)*255).astype("u1")).save(sys.argv[2])
