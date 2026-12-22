"""Light a model from six sides and keep each side apart.

A plate is what the camera at the station sees of a thing, without any light in
it: how much of a pixel it covers, and what it would return if it stood under a
grey sky, or if one lamp shone from the left, the right, the front or from
behind it. The shaders put the real sky, the lamps and the lightning back in.
Mitsuba only finds the hits. The shading is done here, so nothing is noisy that
does not have to be.
"""
import os

import numpy as np

import drjit as dr
import mitsuba as mi

mi.set_variant("llvm_ad_rgb")
dr.set_thread_count(int(os.environ.get("OMP_NUM_THREADS", "2")))

# Share of the light a wet surface returns, against needles at 1.
TONE = {"needle": 1., "bark": 1.25, "dead": 1.9, "earth": .8, "straw": 2.2, "leaf": 1.5, "wood": 1.8, "stone": 2.}
SIDES = {"left": (-1., .30, .12), "right": (1., .30, .12), "back": (.0, .34, -1.), "front": (.0, .25, 1.)}
KEYS = ("left", "right", "back", "front", "dome", "tone", "far")


def mesh(points, faces, name="m"):
    m = mi.Mesh(name, len(points), len(faces))
    p = mi.traverse(m)
    p["vertex_positions"] = mi.Float(np.asarray(points, np.float32).ravel())
    p["faces"] = mi.UInt32(np.asarray(faces, np.uint32).ravel())
    p.update()
    return m


def join(parts):
    """All parts of a model as one mesh, with the normal and the tone of each face."""
    points, faces, tone, n = [], [], [], 0
    for k, (p, f) in parts.items():
        if len(f):
            points.append(p)
            faces.append(np.asarray(f)+n)
            tone.append(np.full(len(f), TONE[k.split(".")[0]], np.float32))
            n += len(p)
    points, faces, tone = np.concatenate(points), np.concatenate(faces), np.concatenate(tone)
    a, b, c = (points[faces[:, i]] for i in range(3))
    n = np.cross(b-a, c-a)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    return points, faces, n.astype(np.float32), tone


class World:
    """Models and as many copies of them as there are trees, plus the ground."""

    def __init__(self):
        self.models, self.copies, self.ground = [], [], []

    def model(self, parts):
        self.models.append(join(parts))
        return len(self.models)-1

    def put(self, model, place, turn, size, lean=(0., 0.)):
        self.copies.append((model, *place, turn, size, *lean))

    def lay(self, parts):
        """Something that stands where its points are."""
        self.ground.append(join(parts))

    def build(self):
        scene = {"type": "scene"}
        used = sorted({c[0] for c in self.copies})
        for i in used:
            p, f, _, _ = self.models[i]
            scene[f"g{i}"] = {"type": "shapegroup", "m": mesh(p, f, f"g{i}")}
        T = mi.ScalarTransform4f
        turns, owner = [np.eye(3, dtype=np.float32)], [-1]
        for j, (i, x, y, z, turn, size, lx, lz) in enumerate(self.copies):
            c, s = np.cos(turn), np.sin(turn)
            # Turn about the trunk, then lean the whole tree.
            r = np.array([[c, 0., s], [0., 1., 0.], [-s, 0., c]])
            shear = np.array([[1., lx, 0.], [0., 1., 0.], [0., lz, 1.]])
            m = np.eye(4)
            m[:3, :3] = shear@r*size
            m[:3, 3] = x, y, z
            scene[f"t{j}"] = {"type": "instance", "to_world": T(m), "g": {"type": "ref", "id": f"g{i}"}}
            turns.append((shear@r).astype(np.float32))
            owner.append(i)
        ground = []
        for k, (p, f, _, _) in enumerate(self.ground):
            scene[f"e{k}"] = mesh(p, f, f"e{k}")
            ground.append(f"e{k}")
        self.scene = mi.load_dict(scene)
        # The tracer names a hit by its shape. Look the rest up in plain tables.
        number = {}
        for s in self.scene.shapes():
            number[s.id()] = int(dr.reinterpret_array(mi.UInt32, mi.ShapePtr(s))[0])
        size = max(number.values())+1
        copy = np.zeros(size, np.uint32)
        first = np.zeros(size, np.uint32)
        normal, tone, start, at = [], [], {}, 0
        for i in used:
            start[i] = at
            normal.append(self.models[i][2])
            tone.append(self.models[i][3])
            at += len(self.models[i][3])
        for j, c in enumerate(self.copies):
            copy[number[f"t{j}"]] = j+1
            first[number[f"t{j}"]] = start[c[0]]
        for k, name in enumerate(ground):
            first[number[name]] = at
            normal.append(self.ground[k][2])
            tone.append(self.ground[k][3])
            at += len(self.ground[k][3])
        self.copy, self.first = mi.UInt32(copy), mi.UInt32(first)
        self.normal = [mi.Float(np.concatenate(normal)[:, i]) for i in range(3)]
        self.tone = mi.Float(np.concatenate(tone))
        self.turns = [mi.Float(np.stack(turns)[:, i, j]) for i in range(3) for j in range(3)]
        return self

    def hit(self, ray):
        p = self.scene.ray_intersect_preliminary(ray)
        ok = p.is_valid()
        inst = dr.reinterpret_array(mi.UInt32, p.instance)
        shape = dr.reinterpret_array(mi.UInt32, p.shape)
        who = dr.select(inst != 0, inst, shape)
        face = dr.gather(mi.UInt32, self.first, who, ok)+p.prim_index
        turn = dr.gather(mi.UInt32, self.copy, who, ok)
        n = [dr.gather(mi.Float, c, face, ok) for c in self.normal]
        m = [dr.gather(mi.Float, c, turn, ok) for c in self.turns]
        n = dr.normalize(mi.Vector3f(*[m[3*i]*n[0]+m[3*i+1]*n[1]+m[3*i+2]*n[2] for i in range(3)])+1e-6)
        n = dr.select(dr.dot(n, ray.d) > 0., -n, n)
        return ok, dr.select(ok, p.t, 0.), n, dr.gather(mi.Float, self.tone, face, ok)


def cone(axis, spread, u, v):
    """Directions scattered evenly about an axis, which may differ per ray."""
    b = dr.normalize(dr.cross(axis, mi.Vector3f(.123, .1, -.987)))
    c = dr.cross(axis, b)
    r, t = dr.sqrt(u)*np.tan(spread), 2.*np.pi*v
    return dr.normalize(axis+b*(r*dr.cos(t))+c*(r*dr.sin(t)))


def shade(world, ray, rng, reach=60., sky=2, soft=.22, fuzz=.55, sides=SIDES, lift=.004):
    """Coverage, the sides, tone and distance for a bundle of rays."""
    hit, t, n, tone = world.hit(ray)
    at = ray.o+ray.d*t+n*lift
    out = {"cover": dr.select(hit, 1., 0.), "tone": dr.select(hit, tone, 0.), "far": t}

    def seen(d):
        return dr.select(world.scene.ray_test(mi.Ray3f(at, d, reach, 0., []), hit), 0., 1.)

    # Left and right as the camera sees them.
    away = dr.normalize(mi.Vector3f(ray.d.x, 0., ray.d.z))
    right = mi.Vector3f(-away.z, 0., away.x)
    for name, axis in sides.items():
        a = dr.normalize(right*axis[0]+mi.Vector3f(0., axis[1], 0.)-away*axis[2])
        d = cone(a, soft, rng.next_float32(), rng.next_float32())
        # Needles are round and wet. A flat blade stands for a brush of them.
        c = dr.dot(n, d)
        g = fuzz*(.30+.35*dr.abs(c))*1.6+(1.-fuzz)*dr.maximum(c, 0.)
        if name == "back":
            g = fuzz*.55+(1.-fuzz)*dr.maximum(c, 0.)
        out[name] = dr.select(hit, seen(d)*g, 0.)
    dome = mi.Float(0.)
    for _ in range(sky):
        z = rng.next_float32()
        t = 2.*np.pi*rng.next_float32()
        r = dr.sqrt(1.-z*z)
        d = mi.Vector3f(r*dr.cos(t), z*.98+.02, r*dr.sin(t))
        c = dr.dot(n, d)
        g = fuzz*(.30+.35*dr.abs(c))*1.6+(1.-fuzz)*dr.maximum(c, 0.)
        # The deck is a little brighter low down than overhead.
        dome += seen(d)*g*(1.25-.5*z)
    out["dome"] = dr.select(hit, dome/sky*1.6, 0.)
    return out


def render(world, lines, size, spp, seed, **more):
    """lines(x, y) turns picture coordinates, 0 to 1 from the top left, into rays."""
    w, h = size
    keys = [k for k in KEYS if k in ("tone", "far", "dome") or k in more.get("sides", SIDES)]
    acc, total = None, 0
    batch = max(1, min(8, int(6e6//(w*h))))
    while total < spp:
        rng = mi.PCG32(size=w*h*batch, initstate=seed*97+total)
        i = dr.arange(mi.UInt32, w*h*batch)//batch
        k = dr.arange(mi.UInt32, w*h*batch) % batch
        # Even steps across the pixel in x, by chance in y.
        x = (mi.Float(i % w)+(mi.Float(k)+rng.next_float32())/batch)/w
        y = (mi.Float(i//w)+rng.next_float32())/h
        out = shade(world, lines(x, y), rng, **more)
        dr.eval(out)
        got = {k: np.asarray(out[k]).reshape(h, w, batch).sum(-1) for k in ["cover"]+keys}
        acc = got if acc is None else {k: acc[k]+got[k] for k in got}
        total += batch
    full = np.maximum(acc["cover"], 1.)
    return acc["cover"]/total, {k: acc[k]/full for k in keys}


def front(parts, box, size, spp=16, seed=1, **more):
    """One model straight on from +z. box is x0, x1, y0, y1 in metres."""
    world = World()
    world.lay(parts)
    world.build()
    x0, x1, y0, y1 = box
    return render(world, lambda x, y: mi.Ray3f(mi.Point3f(x0+(x1-x0)*x, y1+(y0-y1)*y, 60.), mi.Vector3f(0., 0., -1.)),
                  size, spp, seed, **more)


def fill(layer, cover):
    """Carry a layer out over the empty parts, so nothing bleeds in at an edge."""
    from scipy.ndimage import zoom
    levels = [(layer*cover, cover.copy())]
    while min(levels[-1][1].shape) > 2:
        v, c = levels[-1]
        h, w = c.shape
        v = np.pad(v, ((0, h % 2), (0, w % 2)))
        c = np.pad(c, ((0, h % 2), (0, w % 2)))
        half = lambda a: .25*(a[::2, ::2]+a[1::2, ::2]+a[::2, 1::2]+a[1::2, 1::2])
        levels.append((half(v), half(c)))
    v, c = levels[-1]
    out = v/np.maximum(c, 1e-6)
    for v, c in reversed(levels[:-1]):
        up = np.repeat(np.repeat(out, 2, 0), 2, 1)[:c.shape[0], :c.shape[1]]
        w = np.clip(c*4., 0., 1.)
        out = np.where(c > 1e-4, v/np.maximum(c, 1e-4), up)*w+up*(1.-w)
    return out
