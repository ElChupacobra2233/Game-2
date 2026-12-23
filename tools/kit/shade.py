"""What each corner of a model sees of the sky and of the lamps, out of doors.

The finishes in game/town/air work out how bright a lamp is by themselves. What
they cannot know is what stands in its way. That is traced here once, with
Embree, and written into the model:

    COLOR_0 alpha       share of the sky, or of the half space over an indoor face
    TEXCOORD_2 and 3    share of each of four groups of lamps (CUSTOM0 in Godot)

    python shade.py porch.glb --lamps=lamps.json
    python shade.py house.glb@0,0,-6,90 tree.glb@4,0,-2 --lamps=lamps.json --cut=.6 --to=baked/
    python shade.py yard.glb --lamps=lamps.json --sheet=yard_light.png --size=512x768

Everything named stands in everybody's light. A model that is used twice at two
places needs two copies. --cut=.6 divides faces with edges longer than 60 cm, or
a wall of two triangles could not hold a shadow. --with=other.glb throws shadows
and is not written, --ground=0 adds level ground. --sheet writes a picture over
the first UVs instead: red the sky, green to alpha the first three groups, which
is the _light sheet of air.ground().

lamps.json: [{"at":[4.2,5.8,-3],"group":0,"size":0.2,"power":40}, ...]. Lamps of
one group share a layer. power only matters for their share within a group.

150,000 triangles take about 20 s on two cores.
"""
import json
import sys
import time
from pathlib import Path
from struct import pack, unpack

import numpy as np

KINDS = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
OFF = .006          # Rays start so far in front of a face.
BATCH = 4_000_000   # Rays at a time.


def unit(v):
    return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def spread(n):
    """n directions, evenly over the whole sphere."""
    k = np.arange(n)+.5
    y = 1.-2.*k/n
    a = k*np.pi*(1.+5.**.5)
    r = np.sqrt(1.-y*y)
    return np.c_[r*np.cos(a), y, r*np.sin(a)]


class Shadow:
    """Everything that can take light away. Rays meet both sides of a face."""

    def __init__(self):
        from embreex import rtcore_scene
        self.scene = rtcore_scene.EmbreeScene()
        self.count = 0

    def add(self, p, faces):
        from embreex.mesh_construction import TriangleMesh
        if not len(faces): return
        TriangleMesh(self.scene, np.ascontiguousarray(p, np.float32), np.ascontiguousarray(faces, np.int32))
        self.count += len(faces)

    def ground(self, y, reach=400.):
        self.add(np.array([[-reach, y, -reach], [reach, y, -reach], [reach, y, reach], [-reach, y, reach]]), np.array([[0, 2, 1], [0, 3, 2]]))

    def far(self, p, d):
        """How far a ray goes before it meets something."""
        out = np.empty(len(p), np.float32)
        for i in range(0, len(p), BATCH):
            out[i:i+BATCH] = self.scene.run(np.ascontiguousarray(p[i:i+BATCH], np.float32), np.ascontiguousarray(d[i:i+BATCH], np.float32), query="DISTANCE")
        return out

    def sky(self, p, n, rays=220):
        """Share of the deck that a face sees. The same directions for every
        point, so neighbours differ by what they see and not by luck."""
        start = p+n*OFF
        total, most = np.zeros(len(p)), np.zeros(len(p))
        for d in spread(rays):
            face = np.maximum(0., n@d)
            # The deck is brighter low down (storm/night.gdshaderinc), and what lies
            # below the horizon gives back a fifth of it.
            bright = .35+.65*np.exp(-4.2*abs(d[1])) if d[1] > 0. else .16
            on = np.flatnonzero(face > .002)
            if not len(on): continue
            got = self.far(start[on], np.broadcast_to(d, (len(on), 3)))
            seen = (got > 60.) if d[1] > 0. else np.clip(got/3., 0., 1.)
            total[on] += face[on]*bright*seen
            most += face*bright
        return total/np.maximum(most, 1e-6)

    def lamp(self, p, n, at, size=.2, rays=14):
        """Share of a round lamp that a point sees. A face that looks away from it
        gets the share of the point, so that a rounded edge does not go black."""
        start = p+n*OFF
        total = np.zeros(len(p))
        for q in np.asarray(at, float)+spread(rays)*size*.8:
            d = q-start
            far = np.linalg.norm(d, axis=1)
            d = d/np.maximum(far, 1e-6)[:, None]
            total += self.far(start+d*.002, d) >= far-size-.03
        return total/rays


def trace(p, n, shadow, lamps, sky_rays=220, lamp_rays=14, say=print):
    """Sky and four groups for points with their normals."""
    began = time.time()
    open_ = shadow.sky(p, n, sky_rays)
    say(f"  sky for {len(p)} points, {time.time()-began:.0f} s")
    began = time.time()
    seen, power = np.zeros((len(p), 4)), np.zeros((len(p), 4))
    for each in lamps:
        g = int(each.get("group", 0))
        at = np.asarray(each["at"], float)
        # Two lamps of one group: the nearer one counts for more.
        w = float(each.get("power", 1.))/np.maximum(.04, ((p-at)**2).sum(1))
        seen[:, g] += w*shadow.lamp(p, n, at, float(each.get("size", .2)), lamp_rays)
        power[:, g] += w
    seen = np.where(power > 0., seen/np.maximum(power, 1e-12), 1.)
    if lamps: say(f"  {len(lamps)} lamps, {time.time()-began:.0f} s")
    return open_, seen


# Models. ---------------------------------------------------------------------

class Glb:
    """A binary glTF file, opened far enough to read triangles and to add to them."""

    def __init__(self, path):
        raw = Path(path).read_bytes()
        if raw[:4] != b"glTF": raise SystemExit(f"{path} is no GLB")
        size, _ = unpack("<II", raw[12:20])
        self.meta = json.loads(raw[20:20+size])
        rest = raw[20+size:]
        self.blob = bytearray(rest[8:8+unpack("<I", rest[:4])[0]]) if rest else bytearray()
        self.path = Path(path)

    def read(self, index):
        a = self.meta["accessors"][index]
        kind, wide = np.dtype(KINDS[a["componentType"]]), WIDE[a["type"]]
        view = self.meta["bufferViews"][a["bufferView"]]
        start = view.get("byteOffset", 0)+a.get("byteOffset", 0)
        step = view.get("byteStride", kind.itemsize*wide)
        rows = np.ndarray((a["count"], wide), kind, bytes(self.blob[start:start+step*(a["count"]-1)+kind.itemsize*wide]), 0, (step, kind.itemsize)).copy()
        if a.get("normalized"): rows = np.maximum(rows.astype(float)/np.iinfo(kind).max, -1.)
        return rows

    def store(self, a, kind, normalized=False, target=34962, box=False):
        a = np.ascontiguousarray(a)
        self.blob.extend(b"\0"*(-len(self.blob) % 4))
        self.meta["bufferViews"].append(dict(buffer=0, byteOffset=len(self.blob), byteLength=a.nbytes, target=target))
        entry = dict(bufferView=len(self.meta["bufferViews"])-1, componentType={"f": 5126, "u": {1: 5121, 2: 5123, 4: 5125}.get(a.itemsize), "i": {1: 5120, 2: 5122}.get(a.itemsize)}[a.dtype.kind],
            count=len(a), type=kind)
        if normalized: entry["normalized"] = True
        if box: entry.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        self.meta["accessors"].append(entry)
        self.blob.extend(a.tobytes())
        return len(self.meta["accessors"])-1

    def parts(self):
        """Every surface with the pose of its node: mesh, primitive, matrix."""
        nodes = self.meta.get("nodes", [])
        def pose(node):
            if "matrix" in node: return np.array(node["matrix"], float).reshape(4, 4).T
            m = np.eye(4)
            x, y, z, w = node.get("rotation", (0., 0., 0., 1.))
            m[:3, :3] = [[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]
            m[:3, :3] *= np.array(node.get("scale", (1., 1., 1.)))
            m[:3, 3] = node.get("translation", (0., 0., 0.))
            return m
        found, used = [], {}
        def walk(i, above):
            node = nodes[i]
            m = above@pose(node)
            if "mesh" in node:
                used[node["mesh"]] = used.get(node["mesh"], 0)+1
                for prim in self.meta["meshes"][node["mesh"]]["primitives"]:
                    if prim.get("mode", 4) == 4 and used[node["mesh"]] == 1: found.append((node.get("name", ""), prim, m))
            for k in node.get("children", []): walk(k, m)
        scene = self.meta["scenes"][self.meta.get("scene", 0)] if self.meta.get("scenes") else dict(nodes=range(len(nodes)))
        for i in scene["nodes"]: walk(i, np.eye(4))
        for mesh, times in used.items():
            if times > 1: print(f"  {self.path.name}: mesh {self.meta['meshes'][mesh].get('name', mesh)} stands at {times} places and gets the light of the first")
        return found

    def write(self, path):
        self.blob.extend(b"\0"*(-len(self.blob) % 4))
        self.meta["buffers"] = [dict(byteLength=len(self.blob))]
        meta = json.dumps(self.meta, separators=(",", ":")).encode()
        meta += b" "*(-len(meta) % 4)
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        Path(path).write_bytes(pack("<4sIIII", b"glTF", 2, 28+len(meta)+len(self.blob), len(meta), 0x4E4F534A)+meta+pack("<II", len(self.blob), 0x004E4942)+self.blob)


def cut(columns, faces, longest):
    """Divide every edge longer than that in the middle, until none is. Edges that
    two faces share are divided at the same point, so nothing opens."""
    p = columns["POSITION"]
    for _ in range(12):
        edges = np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), axis=1)
        one, back = np.unique(edges, axis=0, return_inverse=True)
        back = back.reshape(-1)
        long_ = np.linalg.norm(p[one[:, 0]]-p[one[:, 1]], axis=1) > longest
        if not long_.any(): break
        fresh = np.full(len(one), -1)
        fresh[long_] = len(p)+np.arange(long_.sum())
        for key in columns:
            a = columns[key].astype(float)
            mid = (a[one[long_, 0]]+a[one[long_, 1]])*.5
            if key in ("NORMAL", "TANGENT"): mid[:, :3] = unit(mid[:, :3])
            columns[key] = np.concatenate([a, mid])
        p = columns["POSITION"]
        m = fresh[back].reshape(3, -1).T
        a, b, c = faces.T
        ab, bc, ca = m.T
        n = (m >= 0).sum(1)
        out = [faces[n == 0]]
        for turn in range(3):
            # Turn each face so that its divided edges come first.
            A, B, C = np.roll(faces, -turn, 1).T
            AB, BC, CA = np.roll(m, -turn, 1).T
            w = (n == 1) & (AB >= 0)
            out += [np.c_[A, AB, C][w], np.c_[AB, B, C][w]]
            w = (n == 2) & (AB >= 0) & (BC >= 0)
            out += [np.c_[AB, B, BC][w], np.c_[A, AB, BC][w], np.c_[A, BC, C][w]]
        w = n == 3
        out += [np.c_[a, ab, ca][w], np.c_[ab, b, bc][w], np.c_[ca, bc, c][w], np.c_[ab, bc, ca][w]]
        faces = np.concatenate(out)
    return columns, faces


def stand(text):
    """house.glb@x,y,z,turn: a path and where it stands, turn in degrees."""
    path, _, at = text.partition("@")
    n = [float(v) for v in at.split(",")] if at else []
    n += [0.]*(4-len(n))
    a = np.radians(n[3])
    m = np.eye(4)
    m[:3, :3] = [[np.cos(a), 0., np.sin(a)], [0., 1., 0.], [-np.sin(a), 0., np.cos(a)]]
    m[:3, 3] = n[:3]
    return path, m


def place(columns, m):
    p = columns["POSITION"].astype(float)@m[:3, :3].T+m[:3, 3]
    turn = np.linalg.inv(m[:3, :3]).T
    n = unit(columns["NORMAL"].astype(float)@turn.T)
    return p, n


def open_model(text, longest=0.):
    path, pose = stand(text)
    glb = Glb(path)
    parts = []
    for name, prim, m in glb.parts():
        columns = {k: glb.read(i) for k, i in prim["attributes"].items()}
        faces = glb.read(prim["indices"]).reshape(-1, 3).astype(int) if "indices" in prim else np.arange(len(columns["POSITION"])).reshape(-1, 3)
        world = pose@m
        if "NORMAL" not in columns:
            p = columns["POSITION"].astype(float)
            n = np.zeros_like(p)
            f = np.cross(p[faces[:, 1]]-p[faces[:, 0]], p[faces[:, 2]]-p[faces[:, 0]])
            for k in range(3): np.add.at(n, faces[:, k], f)
            columns["NORMAL"] = unit(n)
        was = len(faces)
        if longest > 0.: columns, faces = cut(columns, faces, longest/max(1e-6, np.cbrt(abs(np.linalg.det(world[:3, :3])))))
        parts.append(dict(name=name, prim=prim, columns=columns, faces=faces, world=world, fresh=len(faces) != was))
    return glb, parts


def share(a): return np.round(np.clip(a, 0., 1.)*65535.).astype("<u2")


def bake_corners(glb, parts, shadow, lamps, sky_rays, lamp_rays):
    whole = [place(q["columns"], q["world"]) for q in parts]
    open_, seen = trace(np.concatenate([p for p, _ in whole]), np.concatenate([n for _, n in whole]), shadow, lamps, sky_rays, lamp_rays)
    at = 0
    for q, (p, _) in zip(parts, whole):
        o, s = open_[at:at+len(p)], seen[at:at+len(p)]
        at += len(p)
        a = q["prim"]["attributes"]
        if q["fresh"]:
            for key, rows in q["columns"].items():
                if key == "COLOR_0": continue
                a[key] = glb.store(rows.astype("<f4"), "VEC%d" % rows.shape[1], box=key == "POSITION")
            q["prim"]["indices"] = glb.store(q["faces"].astype("<u4").reshape(-1), "SCALAR", target=34963)
        elif "NORMAL" not in a: a["NORMAL"] = glb.store(q["columns"]["NORMAL"].astype("<f4"), "VEC3")
        tint = q["columns"]["COLOR_0"][:, :3].astype(float) if "COLOR_0" in q["columns"] else np.ones((len(p), 3))
        a["COLOR_0"] = glb.store(share(np.c_[tint, o]), "VEC4", True)
        if "TEXCOORD_0" not in a: a["TEXCOORD_0"] = glb.store(np.zeros((len(p), 2), "<f4"), "VEC2")
        if "TEXCOORD_1" not in a: a["TEXCOORD_1"] = glb.store(np.zeros((len(p), 2), "<f4"), "VEC2")
        a["TEXCOORD_2"] = glb.store(share(s[:, :2]), "VEC2", True)
        a["TEXCOORD_3"] = glb.store(share(s[:, 2:]), "VEC2", True)


def bake_sheet(parts, shadow, lamps, size, path, sky_rays, lamp_rays):
    """The same as a picture over the first UVs."""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    from PIL import Image
    from scipy import ndimage
    wide, tall = size
    whole = [place(q["columns"], q["world"]) for q in parts]
    p, n = np.concatenate([a for a, _ in whole]), np.concatenate([a for _, a in whole])
    uv = np.concatenate([q["columns"]["TEXCOORD_0"].astype(float) for q in parts])
    off = np.cumsum([0]+[len(a) for a, _ in whole])
    faces = np.concatenate([q["faces"]+o for q, o in zip(parts, off)])
    # Which face lies under each pixel: look down on the UVs.
    flat = rtcore_scene.EmbreeScene()
    TriangleMesh(flat, np.c_[uv, np.zeros(len(uv))].astype(np.float32), faces.astype(np.int32))
    x, y = np.meshgrid((np.arange(wide)+.5)/wide, (np.arange(tall)+.5)/tall)
    rays = np.c_[x.ravel(), y.ravel(), np.ones(wide*tall)].astype(np.float32)
    got = flat.run(rays, np.broadcast_to(np.float32([0., 0., -1.]), rays.shape).copy(), query="INTERSECT", output=1)
    face = got["primID"]
    on = np.flatnonzero(face >= 0)
    f = faces[face[on]]
    b = np.c_[1.-got["u"][on]-got["v"][on], got["u"][on], got["v"][on]]
    at = (p[f]*b[..., None]).sum(1)
    way = unit((n[f]*b[..., None]).sum(1))
    open_, seen = trace(at, way, shadow, lamps, sky_rays, lamp_rays)
    out = np.ones((wide*tall, 4))
    out[on] = np.c_[open_, seen[:, :3]]
    out = out.reshape(tall, wide, 4)
    bare = (face < 0).reshape(tall, wide)
    if bare.any() and not bare.all(): out = out[tuple(ndimage.distance_transform_edt(bare, return_distances=False, return_indices=True))]
    # A pixel is as wide as a hand. Its light is that of the hand, not of one point.
    out = ndimage.gaussian_filter(out, (.6, .6, 0.))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.round(np.clip(out, 0., 1.)*255.).astype(np.uint8), "RGBA").save(path)
    print(f"{path}: {wide} x {tall}, {100.*(1.-bare.mean()):.0f} % of it used")


def main():
    say = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--") and not a.startswith("--with="))
    models = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not models:
        print(__doc__)
        return
    began = time.time()
    lamps = json.loads(Path(say["lamps"]).read_text()) if "lamps" in say else []
    shadow = Shadow()
    opened = [open_model(text, float(say.get("cut", 0.))) for text in models]
    for _, parts in opened+[open_model(a[7:]) for a in sys.argv[1:] if a.startswith("--with=")]:
        for q in parts: shadow.add(place(q["columns"], q["world"])[0], q["faces"])
    if "ground" in say: shadow.ground(float(say["ground"]))
    print(f"{shadow.count} triangles, {time.time()-began:.1f} s")
    rays = int(say.get("rays", 220)), int(say.get("lamp-rays", 14))
    if "sheet" in say:
        wide, _, tall = say.get("size", "512x512").partition("x")
        bake_sheet([q for _, parts in opened for q in parts if say.get("mesh", "") in q["name"]], shadow, lamps, (int(wide), int(tall or wide)), say["sheet"], *rays)
    else:
        for glb, parts in opened:
            bake_corners(glb, parts, shadow, lamps, *rays)
            to = Path(say["to"])/glb.path.name if "to" in say else glb.path
            glb.write(to)
            print(f"{to}: {sum(len(q['faces']) for q in parts)} triangles, {to.stat().st_size/1e6:.2f} MB")
    print(f"done in {time.time()-began:.0f} s")


if __name__ == "__main__": main()
