#!/usr/bin/env python3
"""The ground in front of the school and the letters over its doors.

	/tmp/venv/bin/python tools/town/school/yard.py       4 s

yard_stuff, yard_lie, yard_light .png: see tools/town/air/README.md, "A ground of
your own". name.png: the letters over the doors.
truck.glb: game/storm/car_truck.glb with half of its triangles, on the same sheets.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]; OUT = ROOT/"game/town/school"
sys.path[:0] = [str(ROOT/"tools/town/school"), str(ROOT/"tools/kit")]
X0, X1, Z0, Z1 = -44., 64., -34., 50.		# as YARD in plan.gd
S = 12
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
    pool = .462+.034*cloud(2.8, 14)+.024*cloud(.8, 15)+.020*cloud(.3, 19)+.011*cloud(.12, 20)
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
        p = Image.fromarray((np.clip(a, 0, 1)*255+.5).astype("u1"), "RGBA")
        # Nothing in it is smaller than a metre. One channel at a time: with all four Pillow multiplies
        # by the alpha first, and that is 0 here.
        if name == "light": p = Image.merge("RGBA", [c.resize((W//4, H//4), Image.BOX) for c in p.split()])
        p.save(OUT/f"yard_{name}.png", optimize=True)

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

def truck(goal=13500):
    """The county truck for eyes that never come closer than an arm. Its seams are closed and it
    is collapsed. Each new corner then looks for its place on the sheet on the old skin, on the
    same patch of the sheet as the middle of its triangle."""
    import json, struct, fast_simplification as fs, bake, things
    from scipy import sparse, spatial
    raw = (ROOT/"game/storm/car_truck.glb").read_bytes(); long = struct.unpack("<I", raw[12:16])[0]; tree = json.loads(raw[20:20+long]); blob = raw[28+long:]
    kinds = {5121: ("u1", 255.), 5123: ("<u2", 65535.), 5125: ("<u4", 1.), 5126: ("<f4", 1.), 5120: ("i1", 127.), 5122: ("<i2", 32767.)}
    def read(i):
        a = tree["accessors"][i]; v = tree["bufferViews"][a["bufferView"]]; code, most = kinds[a["componentType"]]; wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; row = np.dtype(code).itemsize*wide
        step_ = v.get("byteStride", row); at = v.get("byteOffset", 0)+a.get("byteOffset", 0); q = np.lib.stride_tricks.as_strided(np.frombuffer(blob, "u1", step_*(a["count"]-1)+row, at), (a["count"], row), (step_, 1))
        return np.ascontiguousarray(q).view(code).reshape(-1, wide)/(most if a.get("normalized") else 1.)
    new = {}; r = np.random.default_rng(2)
    for prim in tree["meshes"][0]["primitives"]:
        label = tree["materials"][prim["material"]]["name"]; of = prim["attributes"]; p, n, uv, c = (read(of[k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0")); t = read(prim["indices"]).astype(int).reshape(-1, 3)
        e = np.r_[t[:, :2], t[:, 1:]]; _, patch_of = sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(e)), e.T), (len(p), len(p))))
        _, first, back = np.unique(p.round(4), axis=0, return_index=True, return_inverse=True); w = back.ravel()[t]; w = w[(w[:, 0] != w[:, 1]) & (w[:, 1] != w[:, 2]) & (w[:, 0] != w[:, 2])]
        q, s = fs.simplify(p[first].astype("f4"), w.astype("i4"), target_count=min(len(w), goal if label == "Enamel" else 500), agg=3)
        corner = q[s]; flat = np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0]); size = np.linalg.norm(flat, axis=1); keep = size > 1e-9; corner, flat = corner[keep], flat[keep]/size[keep, None]
        area = np.linalg.norm(np.cross(p[t[:, 1]]-p[t[:, 0]], p[t[:, 2]]-p[t[:, 0]]), axis=1); pick = r.choice(len(t), 260000, p=area/area.sum()); b = r.dirichlet((1, 1, 1), len(pick))
        mix = lambda a: (a[t[pick]]*b[..., None]).sum(1)
        P, N, U, C, K = mix(p), mix(n), mix(uv), mix(c), patch_of[t[pick, 0]]; near = spatial.cKDTree(P)
        d, i = near.query(corner.mean(1), 24); cost = d+.05*(1-(N[i]*flat[:, None]).sum(2)); home = K[i[np.arange(len(i)), cost.argmin(1)]]
        d, i = near.query(corner.reshape(-1, 3), 90); f = np.repeat(flat, 3, 0); cost = d+.05*(1-(N[i]*f[:, None]).sum(2))+1.*(K[i] != np.repeat(home, 3)[:, None]); at = i[np.arange(len(i)), cost.argmin(1)]
        turn = (N[at]*f).sum(1) > .5; m = things.Mesh(corner.reshape(-1, 3), np.where(turn[:, None], N[at], f), np.arange(len(at)).reshape(-1, 3), 1., U[at])
        new[label] = (m, C[at], np.zeros((len(at), 2)), np.zeros((len(at), 4))); print(label, len(t), "to", len(corner))
    bake.store(OUT/"truck.glb", new)

if __name__ == "__main__":
    for make in (ground, name, truck):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]: make()
