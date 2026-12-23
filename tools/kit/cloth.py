"""Cloth that hangs, lies and folds. The threads are worked out by Blender (bpy), without
its window. What was worked out once is kept in build/town/cloth and comes back at once.

    from cloth import *
    fx.add("curtain", curtain(1.45, 1.2, full=2.2, pleats=9).move(...))      # on a rail
    c = piece(1.9, 1.5, .03).lay()                                           # flat, over things
    c = drape(c.move(0, .8, 0), solid=[mattress, body], frames=70)
    fx.add("blanket", c.mesh(thick=.005))

A piece is a grid of threads in metres. drape() lets it fall over solid shapes, with some
of its points held or led. mesh() makes a surface of it, with a texture place in metres.
"""
import hashlib
import sys
from math import pi, sin, cos
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path: sys.path.insert(0, str(HERE))
from shapes import Mesh, grid, soft_normals

KEEP = HERE.parents[1]/"build/town/cloth"


class Cloth:
    """Rows by columns of points. Row 0 is the upper edge of what hangs."""

    def __init__(self, p, uv):
        self.p, self.uv = np.asarray(p, float), np.asarray(uv, float)

    @property
    def shape(self): return self.p.shape[:2]

    def like(self, p): return Cloth(np.asarray(p, float).reshape(self.p.shape), self.uv)

    def move(self, x=0., y=0., z=0.): return self.like(self.p+[x, y, z])

    def turn(self, axis, degrees):
        a = degrees*pi/180
        c, s = cos(a), sin(a)
        m = {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]
        return self.like(self.p@np.array(m, float).T)

    def lay(self): return self.like(np.stack([self.p[..., 0], 0*self.p[..., 1], -self.p[..., 1]-np.ptp(self.uv[..., 1])/2], -1))

    def finer(self, times=1):
        """Halve the squares along a smooth line through the points."""
        p, uv = self.p, self.uv
        for _ in range(times): p, uv = _between(p), _between(uv, False)
        return Cloth(p, uv)

    def mesh(self, thick=0., finer=0, crease=None):
        """A surface. thick: metres, with a hem all round. Without it the cloth is one sheet
        and needs a finish that shows both sides (sheet, curtain, blanket, knit ...)."""
        c = self.finer(finer) if finer else self
        top = grid(c.p, c.uv)
        n = _normals(c.p)
        top = top.like(top.p, n.reshape(-1, 3)) if len(top.p) == c.p.shape[0]*c.p.shape[1] else top
        if not thick: return top
        r, k = c.shape
        rim = np.concatenate([[(0, j) for j in range(k)], [(i, k-1) for i in range(1, r)], [(r-1, j) for j in range(k-2, -1, -1)], [(i, 0) for i in range(r-2, 0, -1)]])
        a, m = c.p[rim[:, 0], rim[:, 1]], n[rim[:, 0], rim[:, 1]]
        inner = c.p[np.clip(rim[:, 0], 1, r-2), np.clip(rim[:, 1], 1, k-2)]
        out = a-inner
        out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
        w = np.linspace(0, pi, 5)
        ring = np.stack([a+m*(thick/2)*cos(q)+out*(thick/2)*sin(q) for q in w], 0)
        ring = np.concatenate([ring, ring[:, :1]], 1)
        u = c.uv[rim[:, 0], rim[:, 1]]
        u = np.concatenate([u, u[:1]], 0)
        hem = grid(ring, np.stack([u+[0, q*thick/2] for q in w], 0))
        hem = hem.like(hem.p, _away(ring, np.concatenate([a, a[:1]], 0)))
        up = Mesh(top.p+n.reshape(-1, 3)*thick/2, top.n, top.t, top.e, top.uv, top.tone)
        down = Mesh(top.p-n.reshape(-1, 3)*thick/2, -top.n, top.t[:, ::-1], top.e, top.uv, top.tone)
        side = np.cross(hem.p[hem.t[:, 1]]-hem.p[hem.t[:, 0]], hem.p[hem.t[:, 2]]-hem.p[hem.t[:, 0]])
        flip = (side*hem.n[hem.t[:, 0]]).sum(1) < 0
        hem.t[flip] = hem.t[flip][:, ::-1]
        return up+down+hem


def _away(ring, middle):
    d = ring-middle[None]
    return (d/np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-9)).reshape(-1, 3)


def _normals(p):
    a, b = np.gradient(p, axis=0), np.gradient(p, axis=1)
    n = np.cross(b, -a)
    return n/np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def _between(p, smooth=True):
    """Twice as fine: Catmull-Rom between neighbours, first down, then across."""
    def rows(q):
        out = np.zeros((2*len(q)-1,)+q.shape[1:])
        out[::2] = q
        if smooth and len(q) > 3:
            e = np.concatenate([2*q[:1]-q[1:2], q, 2*q[-1:]-q[-2:-1]])
            out[1::2] = (-e[:-3]+9*e[1:-2]+9*e[2:-1]-e[3:])/16
        else: out[1::2] = (q[:-1]+q[1:])/2
        return out
    return rows(rows(p).swapaxes(0, 1)).swapaxes(0, 1)


def piece(wide, high, step=.025, at=(0., 0.)):
    """Flat cloth that hangs from y = 0 down, its middle over x = 0, looking along +Z.
    at: where its lower left corner lies on the sheet of the finish."""
    n, m = max(4, round(wide/step)+1), max(4, round(high/step)+1)
    x, y = np.meshgrid(np.linspace(-wide/2, wide/2, n), np.linspace(0, -high, m))
    return Cloth(np.stack([x, y, 0*x], -1), np.stack([x+wide/2+at[0], y+high+at[1]], -1))


def pleats(s, wide, full, count, seed=1, uneven=.25):
    """Where the upper edge of a gathered cloth lies: x and z for shares s of its width.
    full: how many times wider the cloth is than its rail."""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 4001)
    grow = 1+uneven*np.interp(t*count, np.arange(count+2), rng.uniform(-1, 1, count+2))
    phase = np.cumsum(grow); phase = (phase-phase[0])/(phase[-1]-phase[0])*count*2*pi
    swing = 1+uneven*np.interp(t*count, np.arange(count+2), rng.uniform(-1, 1, count+2))
    low, high = 0., wide
    for _ in range(40):
        a = (low+high)/2
        z = a*np.sin(phase)*swing
        length = np.hypot(np.diff(t*wide), np.diff(z)).sum()
        low, high = (a, high) if length < wide*full else (low, a)
    d = np.r_[0, np.cumsum(np.hypot(np.diff(t*wide), np.diff(z)))]; d /= d[-1]
    return np.interp(s, d, t*wide)-wide/2, np.interp(s, d, z)


def curtain(wide, high, full=2., pleats_=None, step=.025, seed=1, held=None, solid=(), frames=70, uneven=.3, at=(0., 0.), stiff=12., bend=.6, press=0., finer=0, **more):
    """A curtain on a rail along X from -wide/2 to wide/2, its upper edge on y = 0. pleats_:
    how many. held: (share of the height, width left, x) of a band that ties it back."""
    c = piece(wide*full, high, step, at)
    count = pleats_ or max(2, round(wide/.13))
    s = np.linspace(0, 1, c.shape[1])
    x, z = pleats(s, wide, full, count, seed, uneven)
    pins = np.zeros(c.shape, bool)
    pins[:2] = True
    end = c.p.copy()
    end[:, :, 0], end[:, :, 2] = x[None], z[None]
    # Start gathered already, and let the weight find the folds further down.
    rng = np.random.default_rng(seed+5)
    fall = np.linspace(0, 1, c.shape[0])[:, None]
    begin = end.copy()
    begin[:, :, 2] *= 1-.25*fall
    begin[:, :, 0] += fall*.02*np.interp(s*count, np.arange(count+2), rng.uniform(-1, 1, count+2))[None]
    lead = [begin[pins]]
    if held:
        share, left, x0 = held
        row = int(round(share*(c.shape[0]-1)))
        band = np.zeros(c.shape, bool); band[row:row+2] = True
        pins |= band
        a = begin.copy()
        for k in (0, 1):
            a[row+k, :, 0] = x0+(s-.5)*left
            a[row+k, :, 2] = begin[row, :, 2]*.55+.02*np.sin(s*pi)
            a[row+k, :, 1] = begin[row+k, :, 1]+.04
        lead = [begin[pins], a[pins]]
    out = drape(c.like(begin), pins=pins, lead=lead, solid=solid, frames=frames, stiff=stiff, bend=bend, **more)
    return out.mesh(finer=finer)


def drape(cloth, pins=None, lead=None, solid=(), frames=70, stage=25, stiff=15., bend=.5, mass=.3, thick=.004, slide=8., quality=6, damp=1., self_=True, rest=None, push=(), shrink=0., say=True):
    """Let a cloth fall. pins: a mask of points that are held; lead: where these go, one
    list of places for every stage of `stage` frames. solid: meshes that it meets. stiff,
    bend: threads and folds, a sheet .5 and a wool blanket 3. rest: another Cloth whose
    lengths the threads keep. push: (mesh, (dx, dy, dz)) solids that move by so much."""
    solid = list(solid)
    todo = [cloth.p, np.zeros(0) if pins is None else pins, *(lead or []), *[s.p for s in solid], *[s.p for s, _ in push], np.array([d for _, d in push], float).ravel(), np.zeros(0) if rest is None else rest.p,
            np.array([frames, stage, stiff, bend, mass, thick, slide, quality, damp, self_, shrink], float)]
    name = hashlib.sha1(b"".join(np.ascontiguousarray(np.round(np.asarray(a, float), 6)).tobytes() for a in todo)).hexdigest()[:16]
    kept = KEEP/f"{name}.npy"
    if kept.exists(): return cloth.like(np.load(kept))
    import time
    start = time.time()
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    # Blender counts z upwards.
    up = lambda p: np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)
    back = lambda p: np.stack([p[..., 0], p[..., 2], -p[..., 1]], -1)

    def thing(label, p, faces):
        m = bpy.data.meshes.new(label)
        m.from_pydata(up(np.asarray(p, float)).tolist(), [], np.asarray(faces).tolist())
        m.update()
        o = bpy.data.objects.new(label, m)
        bpy.context.collection.objects.link(o)
        return o

    r, k = cloth.shape
    i = np.arange(r*k).reshape(r, k)
    quads = np.stack([i[1:, :-1], i[1:, 1:], i[:-1, 1:], i[:-1, :-1]], -1).reshape(-1, 4)
    flat = cloth.p.reshape(-1, 3)
    o = thing("cloth", flat, quads)
    for number, s in enumerate(solid+[m for m, _ in push]):
        # Corners that stand on the same place are one.
        key, first, where = np.unique(np.round(s.p*1e4).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        t = where.reshape(-1)[s.t]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
        b = thing(f"solid{number}", s.p[first], t)
        b.modifiers.new("solid", "COLLISION")
        b.collision.thickness_outer = max(thick, .002)
        b.collision.cloth_friction = slide
        if number >= len(solid):
            way = push[number-len(solid)][1]
            b.location = (0, 0, 0); b.keyframe_insert("location", frame=1)
            b.location = tuple(up(np.asarray(way, float))); b.keyframe_insert("location", frame=1+stage)
    if pins is not None:
        group = o.vertex_groups.new(name="pins")
        at = np.flatnonzero(np.asarray(pins).ravel())
        group.add(at.tolist(), 1., "REPLACE")
        if lead:
            o.shape_key_add(name="start")
            keys = []
            for number, where in enumerate(lead):
                key = o.shape_key_add(name=f"lead{number}")
                q = flat.copy(); q[at] = where
                key.data.foreach_set("co", up(q).ravel())
                keys.append(key)
            for number, key in enumerate(keys):
                key.value = 0; key.keyframe_insert("value", frame=1+stage*number)
                key.value = 1; key.keyframe_insert("value", frame=1+stage*(number+1))
                if number+1 < len(keys): key.value = 0; key.keyframe_insert("value", frame=1+stage*(number+2))
            for curve in _curves(o.data.shape_keys):
                for point_ in curve.keyframe_points: point_.interpolation = "LINEAR"
    mod = o.modifiers.new("cloth", "CLOTH")
    s = mod.settings
    s.quality, s.mass = quality, mass
    s.tension_stiffness = s.compression_stiffness = stiff
    s.shear_stiffness, s.bending_stiffness = stiff*.35, bend
    s.air_damping, s.tension_damping, s.compression_damping, s.shear_damping, s.bending_damping = damp, 5, 5, 5, .5
    s.shrink_min = shrink
    if pins is not None: s.vertex_group_mass = "pins"
    c = mod.collision_settings
    c.distance_min, c.use_self_collision, c.self_distance_min, c.collision_quality = max(.001, thick), bool(self_), max(.001, thick), 3
    c.self_friction = slide
    total = frames+stage*len(lead or [])
    mod.point_cache.frame_start, mod.point_cache.frame_end = 1, total
    scene.frame_end = total
    for f in range(1, total+1): scene.frame_set(f)
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    q = np.zeros(len(flat)*3, np.float32)
    e.vertices.foreach_get("co", q)
    out = back(q.reshape(-1, 3).astype(float))
    if not np.isfinite(out).all() or np.abs(out-flat).max() > 20: raise RuntimeError("The cloth has flown away: fewer stiff threads or more quality")
    KEEP.mkdir(parents=True, exist_ok=True)
    np.save(kept, out.astype(np.float32))
    if say: print(f"  cloth of {len(flat)} points, {total} frames, {time.time()-start:.0f} s", flush=True)
    return cloth.like(out)


def _curves(data):
    """The curves of an action, whichever way this Blender keeps them."""
    action = data.animation_data.action
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])): return list(action.fcurves)
    out = []
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in getattr(strip, "channelbags", []): out += list(bag.fcurves)
    return out
