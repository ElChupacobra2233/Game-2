#!/usr/bin/env python3
"""The ground in front of the school and what the county truck looks like from there.

	/tmp/venv/bin/python tools/town/school/yard.py       12 s

yard_stuff, yard_lie, yard_light .png: see tools/town/air/README.md, "A ground of
your own". name.png: the letters over the doors. truck.glb: game/storm/car_truck.glb
with a quarter of its triangles, on the same sheets.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd, spatial

ROOT = Path(__file__).resolve().parents[3]; OUT = ROOT/"game/town/school"
sys.path[:0] = [str(ROOT/"tools/town/school"), str(ROOT/"tools/kit")]
X0, X1, Z0, Z1 = -44., 64., -34., 50.		# as YARD in plan.gd
S = 8
W, H = int((X1-X0)*S), int((Z1-Z0)*S)
x, z = np.meshgrid(X0+(np.arange(W)+.5)/S, Z0+(np.arange(H)+.5)/S)

def cloud(metres, seed):
    a = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((H, W)), metres*S, mode="wrap"); return (a-a.mean())/a.std()
def step(a, b, v): t = np.clip((v-a)/(b-a), 0, 1); return t*t*(3-2*t)
def patch(x0, x1, z0, z1, soft=.25, torn=.10):
    """1 inside of a rectangle, with an edge that has crumbled."""
    e = np.minimum(np.minimum(x-x0, x1-x), np.minimum(z-z0, z1-z))+torn*(cloud(.3, 5)+cloud(1.1, 6)); return step(-soft, soft, e)

def ground():
    road = patch(-99, 99, 24.1, 30.9); lot = patch(1., 27., 9.6, 24.6, .3); lane = patch(17.6, 21.6, -5, 12, .3); drive = np.maximum(np.maximum(road, lot), lane)
    path = np.maximum.reduce([patch(-1.9, .9, 5.4, 10.2, .06, .012), patch(-7.9, 18.2, 7.9, 9.5, .06, .012), patch(16.3, 18.1, -1.2, 9.5, .06, .012)])
    shoulder = np.maximum(patch(-99, 99, 22.6, 32.4, .5), patch(16.3, 23., -7, 13, .5))
    beds = np.maximum(patch(-8, 16.3, 5.4, 7.9, .1), patch(-8, -6.6, 5.4, 14, .2))
    gravel = shoulder*(1-drive)*(1-path); grass = (1-drive)*(1-path)*(1-.85*shoulder)
    worn = np.clip(.16*cloud(1.6, 11)+.12, 0, 1)*grass
    mud = np.clip(beds*(1-path)*.75+worn+.9*step(.8, 1.6, cloud(2.4, 12))*grass, 0, 1); grass = grass*(1-.8*mud)
    cracks = np.clip(.45+.22*cloud(1.2, 13), 0, 1)*drive*(1-.6*road)
    stuff = np.dstack([cracks, gravel, mud, grass])
    # Water stands in the lot where it has sunk, in the wheel tracks and along the walk.
    pool = .43+.030*cloud(2.8, 14)+.018*cloud(.8, 15)
    track = np.exp(-((np.abs(z-19.2)-.8)/.28)**2)*patch(2, 26, 15, 23)+np.exp(-((np.abs(np.abs(z-27.5)-1.7)-.75)/.3)**2)*road
    pool += .045*track+.05*patch(6, 14, 11, 16, 2.2)+.045*patch(-4, 3, 10, 14, 1.6)+.05*beds
    pool = np.where(path > .5, np.minimum(pool, .40), pool)
    leaves = np.clip(.30+.22*cloud(1.4, 17)+.35*np.exp(-((z-24.)/.7)**2)+.3*beds, 0, 1)*(1-.7*road)
    lie = np.dstack([pool, np.clip(track, 0, 1), leaves, path])
    # Open sky, less of it under the wall. No lamp of the rooms lands out here, the street lamp always does.
    wall = np.hypot(np.maximum(np.maximum(-15.4-x, x-16.3), 0), np.maximum(np.maximum(-3.1-z, z-5.5), 0)); wing = np.hypot(np.maximum(np.maximum(-15.4-x, x+8), 0), np.maximum(np.maximum(5.5-z, z-13.6), 0))
    sky = 1-.5*np.exp(-np.minimum(wall, wing)/1.3)
    light = np.dstack([sky, 0*sky, 0*sky, 0*sky])
    for name, a in (("stuff", stuff), ("lie", lie), ("light", light)):
        Image.fromarray((np.clip(a, 0, 1)*255+.5).astype("u1"), "RGBA").save(OUT/f"yard_{name}.png", optimize=True)

def name():
    f = ImageFont.truetype(str(ROOT/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf"), 128); m = Image.new("L", (2048, 192)); d = ImageDraw.Draw(m)
    words = "BELLWETHER  ELEMENTARY  SCHOOL"; wide = sum(d.textlength(c, f)+10 for c in words); at = 1024-wide/2
    for c in words: d.text((at, 96), c, 255, f, anchor="lm"); at += d.textlength(c, f)+10
    a = np.asarray(m.resize((1024, 96), Image.LANCZOS))/255.; r = np.random.default_rng(3)
    # Bronze that has run green down the stone.
    run = nd.gaussian_filter1d(a, 1.2, axis=1); down = np.zeros_like(a)
    for y in range(1, 96): down[y] = np.maximum(run[y], down[y-1]*.972)
    grain = nd.gaussian_filter(r.standard_normal((96, 1024)), 1.); shade = nd.shift(a, (3, 2), order=1)*(1-a)
    stone = np.array([.47, .45, .40])*(1+.05*grain[..., None])*(1-.45*shade[..., None]); stone = stone*(1-.30*down[..., None]*np.array([1., .55, .7]))
    lit = np.clip(a-nd.shift(a, (2, 1.5), order=1), 0, 1); bronze = np.array([.155, .125, .080])+lit[..., None]*.20
    Image.fromarray((np.clip(stone*(1-a[..., None])+bronze*a[..., None], 0, 1)*255).astype("u1")).save(OUT/"name.png", optimize=True)

def truck():
    """Collapse it with its seams closed, then read place on the sheet and normal off the old one."""
    import fast_simplification as fs, trimesh, bake, things
    old = trimesh.load(ROOT/"game/storm/car_truck.glb", process=False); new = {}
    raw = (ROOT/"game/storm/car_truck.glb").read_bytes(); long = struct.unpack("<I", raw[12:16])[0]; tree = json.loads(raw[20:20+long]); blob = raw[28+long:]
    def read(i, wide, kind):
        a = tree["accessors"][i]; v = tree["bufferViews"][a["bufferView"]]; return np.frombuffer(blob, kind, a["count"]*wide, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, wide)
    for (label, g), prim in zip(old.geometry.items(), tree["meshes"][0]["primitives"]):
        uv = read(prim["attributes"]["TEXCOORD_0"], 2, "<u2")/65535.; paint = read(prim["attributes"]["COLOR_0"], 4, "u1")/255.
        assert len(uv) == len(g.vertices); whole = trimesh.Trimesh(g.vertices, g.faces, process=False); welded = whole.copy(); welded.merge_vertices(merge_tex=True, merge_norm=True)
        goal = min(len(g.faces), 23500 if len(g.faces) > 9000 else 700); p, t = fs.simplify(welded.vertices.astype("f4"), welded.faces.astype("i4"), target_count=goal, agg=4)
        corner = p[t]; mid = corner.mean(1); flat = np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0]); keep = np.linalg.norm(flat, axis=1) > 1e-9; corner, mid, flat = corner[keep], mid[keep], flat[keep]
        flat /= np.linalg.norm(flat, axis=1, keepdims=True)
        # The old triangle under the middle of each new one says which part of the sheet it lies on.
        spots, face = trimesh.sample.sample_surface(whole, 160000, seed=4); hit = face[spatial.cKDTree(np.c_[spots, .02*whole.face_normals[face]]).query(np.c_[mid, .02*flat])[1]]; tri = g.vertices[g.faces[hit]]; at = uv[g.faces[hit]]
        a, b = tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]; aa, ab, bb = (a*a).sum(1), (a*b).sum(1), (b*b).sum(1); det = np.maximum(aa*bb-ab*ab, 1e-14)
        UV = np.zeros(corner.shape[:2]+(2,)); N = np.zeros_like(corner); C = np.zeros(corner.shape[:2]+(4,))
        lo, hi = at.min(1)-.004, at.max(1)+.004
        for k in range(3):
            q = corner[:, k]-tri[:, 0]; qa, qb = (q*a).sum(1), (q*b).sum(1); u, v = (bb*qa-ab*qb)/det, (aa*qb-ab*qa)/det
            UV[:, k] = at[:, 0]+u[:, None]*(at[:, 1]-at[:, 0])+v[:, None]*(at[:, 2]-at[:, 0]); reach = np.abs(UV[:, k]-at.mean(1)).max(1); far = reach > .06; UV[far, k] = np.clip(UV[far, k], lo[far], hi[far])
            near_ = np.argsort(np.linalg.norm(tri-corner[:, k][:, None], axis=2), 1)[:, 0]; C[:, k] = paint[g.faces[hit][np.arange(len(hit)), near_]]; near = np.argsort(np.linalg.norm(tri-corner[:, k][:, None], axis=2), 1)[:, 0]; n = g.vertex_normals[g.faces[hit][np.arange(len(hit)), near]]; N[:, k] = np.where(((n*flat).sum(1) > .5)[:, None], n, flat)
        m = things.Mesh(corner.reshape(-1, 3), N.reshape(-1, 3), np.arange(len(corner)*3).reshape(-1, 3), 1., UV.reshape(-1, 2))
        new[["Enamel", "Glass", "Lens", "Amber"][len(new)]] = (m, C.reshape(-1, 4), np.zeros((len(m.p), 2)), np.zeros((len(m.p), 4))); print(label, len(g.faces), "to", len(corner))
    bake.store(OUT/"truck.glb", new)

if __name__ == "__main__":
    for make in (ground, name, truck):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]: make()
