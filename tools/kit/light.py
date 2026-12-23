"""Traces the light of a place. Run after the model was written:

    python tools/kit/light.py motel --draft        # about a minute, to look at
    python tools/kit/light.py motel                # once, for keeps
    python tools/kit/light.py motel --state b      # the place in another state

The plan is tools/town/<place>/plan.py. It says which box the light fills, which lamps
there are and which of up to four groups each lamp belongs to. Every group has a layer
of its own, so the game can turn it up and down. See LAMPS below for the kinds.

Light is kept where the model says (charts.py): in the texels of flat faces and in the
corners of everything else. From each of these places rays go out over the half sphere,
and what they hit gives back its colour times the light that is kept there. That is
repeated until the light has gone round the room five times. Whatever moves takes its
light from a volume of cells, and polished things have one picture of the room.
"""
import argparse
import importlib.util
import json
import sys
import time
from math import pi
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import charts as light_charts

FINE = {"rays": 320, "bounce": 48, "rounds": 5, "lamp": 1., "step": 1, "cell": 1., "cells": 320, "corners": 640}
MIDDLE = {"rays": 128, "bounce": 32, "rounds": 4, "lamp": .5, "step": 2, "cell": 1., "cells": 128, "corners": 256}
DRAFT = {"rays": 48, "bounce": 16, "rounds": 3, "lamp": .25, "step": 3, "cell": 1.35, "cells": 64, "corners": 96}
LUMA = np.array([.2126, .7152, .0722])
REACH = .16			# Contact: how near things have to be to count.


# --- LAMPS: what a plan may hold ----------------------------------------------

def ball(at, radius, colour, group=0, samples=24, aim=None, shade=None):
    """A bulb, a mantle, a small glow. colour: radiance of white paper one metre away.
    With aim and shade=(inner, outer) it sits in a shade: cosines round the axis."""
    return {"kind": "ball", "a": at, "b": at, "radius": radius, "colour": colour, "group": group, "samples": samples, "aim": aim, "shade": shade}


def rod(a, b, radius, colour, group=0, samples=32):
    """A tube. colour: radiance of white paper one metre away from its middle."""
    return {"kind": "rod", "a": a, "b": b, "radius": radius, "colour": colour, "group": group, "samples": samples}


def pane(corner, a, b, colour, group=0, samples=64):
    """A bright rectangle that shines along a x b: a window, a sign. colour: its radiance."""
    return {"kind": "pane", "corner": corner, "u": a, "v": b, "colour": colour, "group": group, "samples": samples}


def sky(zenith, horizon, group=0, ground=(0., 0., 0.)):
    """What rays find that leave the place."""
    return {"kind": "sky", "zenith": zenith, "horizon": horizon, "ground": ground, "group": group}


def through(lamp, corner, a, b, mask=None):
    """Only what passes the opening at corner, a wide and b high, counts: the light of a door
    that the game opens and shuts. mask: how much of it is free, rows from below, 0 to 1,
    for somebody who stands in it."""
    return dict(lamp, gate=(np.asarray(corner, float), np.asarray(a, float), np.asarray(b, float), mask))


def outline(mesh, corner, a, b, size=(48, 112)):
    """The mask of a mesh that stands in an opening, 0 where it hides the light."""
    from PIL import ImageDraw
    corner, a, b = (np.asarray(v, float) for v in (corner, a, b))
    x, y = (mesh.p-corner)@a/(a@a)*size[0]*4, (mesh.p-corner)@b/(b@b)*size[1]*4
    im = Image.new("L", (size[0]*4, size[1]*4), 255)
    draw = ImageDraw.Draw(im)
    for t in mesh.t: draw.polygon([(x[i], y[i]) for i in t], fill=0)
    return np.asarray(im.resize(size, Image.BOX), "f4")/255.


def _spots(lamp, share):
    """Points of a lamp, with weight and, where they have one, the side they shine to."""
    k = max(4, int(round(lamp["samples"]*share)))
    colour = np.asarray(lamp["colour"], float)
    if lamp["kind"] == "ball":
        i = np.arange(k)+.5
        z, a = 1-2*i/k, i*2.399963
        d = np.stack([np.sqrt(1-z*z)*np.cos(a), z, np.sqrt(1-z*z)*np.sin(a)], 1)
        return np.asarray(lamp["a"], float)+d*lamp["radius"], np.zeros((k, 3)), np.tile(colour/k, (k, 1))
    if lamp["kind"] == "rod":
        a, b = np.asarray(lamp["a"], float), np.asarray(lamp["b"], float)
        t = (np.arange(k)+.5)/k
        w = (b-a)/np.linalg.norm(b-a)
        side = np.cross(w, [0, 1., 0] if abs(w[1]) < .9 else [1., 0, 0]); side /= np.linalg.norm(side)
        over = np.cross(w, side)
        g = np.arange(k)*2.399963
        return a+(b-a)*t[:, None]+lamp["radius"]*.7*(np.cos(g)[:, None]*side+np.sin(g)[:, None]*over), np.zeros((k, 3)), np.tile(colour/k, (k, 1))
    u, v = np.asarray(lamp["u"], float), np.asarray(lamp["v"], float)
    wide, high = np.linalg.norm(u), np.linalg.norm(v)
    m = max(2, int(round(np.sqrt(k*wide/high)))); n = max(2, int(round(k/m)))
    s, t = np.meshgrid((np.arange(m)+.5)/m, (np.arange(n)+.5)/n, indexing="ij")
    s = s+((np.arange(n) % 2)-.5)[None]*.5/m
    out = np.cross(u, v); out /= np.linalg.norm(out)
    p = np.asarray(lamp["corner"], float)+s.reshape(-1, 1)*u+t.reshape(-1, 1)*v
    return p, np.tile(out, (len(p), 1)), np.tile(colour*wide*high/len(p)/pi, (len(p), 1))


# --- Rays ---------------------------------------------------------------------

class Room:
    """The model in the ray tracer, and what each place in it gives back."""

    def __init__(self, model, lamps, state=0):
        global mi, dr
        import mitsuba as mi
        import drjit as dr
        mi.set_variant("llvm_ad_rgb")
        self.m, self.lamps = model, [l for l in lamps if l["kind"] != "sky"]
        self.sky = [l for l in lamps if l["kind"] == "sky"]
        self.groups = 1+max([l["group"] for l in lamps], default=0)
        keep = (model["mask"] >> state) & 1 > 0
        t = model["t"][keep]
        self.width, self.height = map(int, model["sheet"])
        self.count = self.width*self.height+len(model["points"])
        p = model["p"].astype("f4")
        mesh = mi.Mesh("place", len(p), len(t))
        params = mi.traverse(mesh)
        params["vertex_positions"] = p.ravel()
        params["faces"] = t.astype("u4").ravel()
        params.update()
        self.scene = mi.load_dict({"type": "scene", "mesh": mesh})
        a, b, c = (p[t[:, k]] for k in range(3))
        n = np.cross(b-a, c-a); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.tri = mi.Vector3u(t.T.astype("u4"))
        self.normal = mi.Vector3f(n.T.astype("f4"))
        self.chart = mi.Int32(model["chart"][keep].astype("i4"))
        self.thin = mi.Bool(model["table"][model["stock"][keep], 3] > 0)
        self.uv = mi.Point2f(model["uv2"].T.astype("f4"))
        self.first = mi.Int32(model["first"].astype("i4"))
        self.back = [mi.Float(0.)]*(3*self.groups)
        # Which stock keeps its light where.
        table = model["table"]
        self.albedo = np.zeros((self.count, 3), "f4")
        self.through = np.zeros(self.count, "f4")
        for i in range(len(model["at"])):
            (x, y), (w, h) = model["at"][i], model["shape"][i]
            g = light_charts.GUTTER
            rows = np.arange(max(0, y-g), y+h+g)[:, None]*self.width+np.arange(max(0, x-g), x+w+g)[None]
            self.albedo[rows] = table[model["chart_stock"][i], :3]
            self.through[rows] = table[model["chart_stock"][i], 3]
        self.albedo[self.width*self.height:] = table[model["owner"], :3]
        self.through[self.width*self.height:] = table[model["owner"], 3]

    def give(self, light):
        """Set what every place gives back, from the light that falls on it: (count, 3 groups)."""
        out = light.reshape(self.count, self.groups, 3)*self.albedo[:, None]
        self.back = [mi.Float(out[:, g, c].astype("f4")) for g in range(self.groups) for c in range(3)]
        dr.eval(self.back)

    def _find(self, o, d, dice):
        """What comes back along rays: colours of all groups, distance, and whether the
        back of something solid was hit."""
        hit = self.scene.ray_intersect_preliminary(mi.Ray3f(mi.Point3f(o), mi.Vector3f(d)), coherent=False)
        good = hit.is_valid()
        prim = hit.prim_index
        t = dr.select(good, hit.t, 1e4)
        front = dr.dot(dr.gather(mi.Vector3f, self.normal, prim, good), d) < 0
        inside = good & ~front & ~dr.gather(mi.Bool, self.thin, prim, good)
        corner = dr.gather(mi.Vector3u, self.tri, prim, good)
        flat = dr.gather(mi.Int32, self.chart, prim, good) >= 0
        u, v = hit.prim_uv.x, hit.prim_uv.y
        w = 1-u-v
        at = [dr.gather(mi.Point2f, self.uv, corner[k], good & flat) for k in range(3)]
        x = at[0].x*w+at[1].x*u+at[2].x*v
        y = at[0].y*w+at[1].y*u+at[2].y*v
        texel = mi.UInt32(dr.clip(y*self.height, 0, self.height-1))*self.width+mi.UInt32(dr.clip(x*self.width, 0, self.width-1))
        pick = dr.select(dice < w, corner[0], dr.select(dice < w+u, corner[1], corner[2]))
        place = dr.gather(mi.Int32, self.first, pick, good & ~flat)
        index = dr.select(flat, texel, mi.UInt32(dr.maximum(place, 0))+self.width*self.height)
        use = good & ~inside
        out = [dr.gather(mi.Float, b, index, use) for b in self.back]
        for l in self.sky:
            g = l["group"]*3
            up = dr.clip(d.y, 0, 1)
            for c in range(3):
                value = dr.select(d.y > 0, l["horizon"][c]+(l["zenith"][c]-l["horizon"][c])*dr.sqrt(up), l["ground"][c])
                out[g+c] = dr.select(good, out[g+c], value)
        return out, t, inside

    def gather(self, points, normals, rays, seed=1, sphere=False, block=1 << 21):
        """Mean of what comes in at points: over the half sphere as white paper sees it, or
        over the whole sphere with its lean. Gives light, nearness, contact, buried, lean."""
        n = len(points)
        k = 3*self.groups
        light, near, touch, dark = np.zeros((n, k), "f4"), np.zeros(n, "f4"), np.zeros(n, "f4"), np.zeros(n, "f4")
        lean = np.zeros((n, k), "f4") if sphere else None
        luma = LUMA.tolist()
        for s in range(0, n, block):
            p = mi.Point3f(points[s:s+block].T.astype("f4"))
            nn = mi.Normal3f(normals[s:s+block].T.astype("f4")) if normals is not None else mi.Normal3f(0, 1, 0)
            frame = mi.Frame3f(nn)
            ray_id = dr.arange(mi.UInt32, len(points[s:s+block]))
            r1, r2 = mi.sample_tea_float32(ray_id, seed, 9), mi.sample_tea_float32(ray_id, seed+911, 9)
            total = dr.opaque(mi.UInt32, rays)
            share = 1/mi.Float(total)

            def go(i, *_): return i < total

            def step(i, sums, leans, a, b, c):
                u1 = (mi.Float(i)+r1)*share
                u2 = mi.Float(i)*.6180339887+r2
                u2 = u2-dr.floor(u2)
                if sphere:
                    z = 1-2*u1
                    r = dr.safe_sqrt(1-z*z)
                    sn, cs = dr.sincos(2*pi*u2)
                    d = mi.Vector3f(r*cs, z, r*sn)
                    o = p
                else:
                    r = dr.sqrt(u1)
                    sn, cs = dr.sincos(2*pi*u2)
                    d = frame.to_world(mi.Vector3f(r*cs, r*sn, dr.safe_sqrt(1-u1)))
                    o = p+nn*.0012
                dice = mi.sample_tea_float32(ray_id*7919+i, seed+77, 5)
                seen, t, inside = self._find(o, d, dice)
                if sphere:
                    for g in range(self.groups):
                        l = seen[3*g]*luma[0]+seen[3*g+1]*luma[1]+seen[3*g+2]*luma[2]
                        for q, axis in enumerate((d.x, d.y, d.z)): leans[3*g+q] = leans[3*g+q]+l*axis
                sums = [x+y for x, y in zip(sums, seen)]
                return i+1, sums, leans, a+1/dr.maximum(t, .004), b+dr.minimum(t/REACH, 1), c+dr.select(inside, mi.Float(1), 0)

            none = lambda: dr.zeros(mi.Float, len(points[s:s+block]))
            state = (mi.UInt32(0), [none() for _ in range(k)], [none() for _ in range(k if sphere else 0)], none(), none(), none())
            state = dr.while_loop(state, go, step)
            _, sums, leans, a, b, c = state
            e = slice(s, s+block)
            dr.eval(sums, leans, a, b, c)
            for q in range(k): light[e, q] = np.array(sums[q])/rays
            if sphere:
                for q in range(k): lean[e, q] = np.array(leans[q])/rays
            near[e], touch[e], dark[e] = rays/np.maximum(np.array(a), 1e-6), np.array(b)/rays, np.array(c)/rays
        return light, near, touch, dark, lean

    def direct(self, points, normals, share, over=None, block=1 << 21):
        """Light straight from the lamps, as white paper sees it. With normals None the mean
        over the sphere and its lean. Also the visible share of every group's lamps.
        over: the two sides of what each point stands for. The rays start all over it, so
        that the edge of a shadow has no teeth."""
        n, k = len(points), 3*self.groups
        light = np.zeros((n, k), "f4")
        lean = np.zeros((n, k), "f4") if normals is None else None
        seen, due = np.zeros((n, self.groups), "f4"), np.zeros((n, self.groups), "f4")
        for lamp in self.lamps:
            P, O, W = _spots(lamp, share)
            sp, so, sw = mi.Point3f(P.T.astype("f4")), mi.Vector3f(O.T.astype("f4")), mi.Vector3f(W.T.astype("f4"))
            sided = bool(np.abs(O).sum() > 0)
            axis = None
            if lamp["kind"] == "rod":
                axis = np.asarray(lamp["b"], float)-np.asarray(lamp["a"], float); axis = mi.Vector3f((axis/np.linalg.norm(axis)).tolist())
            g = lamp["group"]*3
            gate = lamp.get("gate")
            if gate:
                gc, gu, gv, mask = gate
                gn = np.cross(gu, gv); gn /= np.linalg.norm(gn)
                su, sv = (gu/(gu@gu)).tolist(), (gv/(gv@gv)).tolist()
                if mask is not None: free_ = mi.Float(np.ascontiguousarray(mask, "f4").ravel())
            for s in range(0, n, block):
                p = mi.Point3f(points[s:s+block].T.astype("f4"))
                nn = None if normals is None else mi.Normal3f(normals[s:s+block].T.astype("f4"))
                wide, high = (None, None) if over is None else (mi.Vector3f(a[s:s+block].T.astype("f4")) for a in over)
                total = dr.opaque(mi.UInt32, len(P))
                size = len(points[s:s+block])

                def go(i, *_): return i < total

                def step(i, sums, leans, a, b):
                    q = dr.gather(mi.Point3f, sp, i)
                    w = dr.gather(mi.Vector3f, sw, i)
                    o = p if nn is None else p+nn*.0012
                    if wide is not None:
                        x_, y_ = (mi.Float(i)+.5)*.7548776662, (mi.Float(i)+.5)*.5698402910
                        o = o+wide*(x_-dr.floor(x_)-.5)+high*(y_-dr.floor(y_)-.5)
                    d = q-o
                    square = dr.maximum(dr.squared_norm(d), 1e-5)
                    far = dr.sqrt(square)
                    d = d/far
                    fall = mi.Float(1) if nn is None else dr.maximum(dr.dot(d, nn), 0)
                    out = 1/dr.maximum(square, .25*lamp.get("radius", .01)**2+1e-4)
                    if sided: out = out*dr.maximum(-dr.dot(dr.gather(mi.Vector3f, so, i), d), 0)
                    if axis is not None: out = out*dr.safe_sqrt(1-dr.square(dr.dot(axis, d)))
                    if lamp.get("aim") is not None:
                        way = mi.Vector3f((np.asarray(lamp["aim"], float)/np.linalg.norm(lamp["aim"])).tolist())
                        x = dr.clip((-dr.dot(way, d)-lamp["shade"][0])/(lamp["shade"][1]-lamp["shade"][0]), 0, 1)
                        out = out*x*x*(3-2*x)
                    fall = fall*out
                    if gate:
                        way_ = (mi.Point3f(gc.tolist())-o)
                        depth = dr.dot(way_, mi.Vector3f(gn.tolist()))/dr.dot(d, mi.Vector3f(gn.tolist()))
                        x_ = d*depth-way_
                        a_, b_ = dr.dot(x_, mi.Vector3f(su)), dr.dot(x_, mi.Vector3f(sv))
                        inside_ = (depth > 0) & (depth < far) & (a_ > 0) & (a_ < 1) & (b_ > 0) & (b_ < 1)
                        fall = dr.select(inside_, fall, 0)
                        if mask is not None:
                            h_, w_ = mask.shape
                            fall = fall*dr.gather(mi.Float, free_, mi.UInt32(dr.clip(b_*h_, 0, h_-1))*w_+mi.UInt32(dr.clip(a_*w_, 0, w_-1)), inside_)
                    alive = fall > 0
                    free = alive & ~self.scene.ray_test(mi.Ray3f(mi.Point3f(o), mi.Vector3f(d), far-.004, 0., []), alive)
                    got = dr.select(free, fall, 0)
                    sums = [sums[c]+w[c]*got for c in range(3)]
                    if nn is None:
                        l = got*(w[0]*LUMA[0]+w[1]*LUMA[1]+w[2]*LUMA[2])
                        leans = [leans[0]+l*d.x, leans[1]+l*d.y, leans[2]+l*d.z]
                    return i+1, sums, leans, a+got, b+fall

                zero = lambda: dr.zeros(mi.Float, size)
                _, sums, leans, a, b = dr.while_loop((mi.UInt32(0), [zero(), zero(), zero()], [zero(), zero(), zero()] if nn is None else [], zero(), zero()), go, step)
                dr.eval(sums, leans, a, b)
                e = slice(s, s+block)
                scale = 1. if normals is not None else .25		# A sphere has four times the skin of its disc.
                for c in range(3): light[e, g+c] += np.array(sums[c])*scale
                if normals is None:
                    for c in range(3): lean[e, g+c] += np.array(leans[c])*scale
                bright = float(np.dot(np.asarray(lamp["colour"], float), LUMA))
                seen[e, g//3] += np.array(a)*bright
                due[e, g//3] += np.array(b)*bright
        return light, seen/np.maximum(due, 1e-9), lean


# --- Places where light is kept -------------------------------------------------

class Places:
    """All texels of the charts and all corners, in a finer or a coarser step."""

    def __init__(self, model, step, state):
        self.m, self.step = model, step
        self.width, self.height = map(int, model["sheet"])
        P, N, U, V, self.span = [], [], [], [], []
        base = 0
        self.alive = [(int(m) >> state) & 1 for m in model["chart_mask"]]
        for i in range(len(model["at"])):
            w, h = model["shape"][i]
            cw, ch = max(2, -(-w//step)), max(2, -(-h//step))
            self.span.append((base, cw, ch) if self.alive[i] else None)
            if not self.alive[i]: continue
            sx, sy = model["size"][i]
            u, v = np.meshgrid((np.arange(cw)+.5)/cw*sx, (np.arange(ch)+.5)/ch*sy)
            p = model["corner"][i]+u.reshape(-1, 1)*model["right"][i]+v.reshape(-1, 1)*model["down"][i]
            P.append(p); N.append(np.tile(model["out"][i], (len(p), 1)))
            U.append(np.tile(model["right"][i]*sx/cw, (len(p), 1))); V.append(np.tile(model["down"][i]*sy/ch, (len(p), 1)))
            base += len(p)
        self.flat = base
        self.live = np.flatnonzero((model["point_mask"] >> state) & 1)
        corner = model["points"][self.live]
        self.p = np.concatenate(P+[corner[:, :3]]) if base or len(corner) else np.zeros((0, 3))
        self.n = np.concatenate(N+[corner[:, 3:]]) if base or len(corner) else np.zeros((0, 3))
        none = np.zeros((len(corner), 3))
        self.over = np.concatenate(U+[none]), np.concatenate(V+[none])

    def spread(self, values, soften=None, buried=None, smooth=False):
        """From the places to (sheet, corners). soften: texels of blur for each place."""
        k = values.shape[1]
        sheet = np.zeros((self.height, self.width, k), "f4")
        g = light_charts.GUTTER
        for i, span in enumerate(self.span):
            if span is None: continue
            s, cw, ch = span
            w, h = self.m["shape"][i]
            x, y = self.m["at"][i]
            block = values[s:s+cw*ch].reshape(ch, cw, k)
            valid = np.ones((ch, cw), bool) if buried is None else ~buried[s:s+cw*ch].reshape(ch, cw)
            if not valid.any(): valid[:] = True
            if not valid.all():
                near = nd.distance_transform_edt(~valid, return_distances=False, return_indices=True)
                block = block[near[0], near[1]]
            if soften is not None: block = _blur(block, soften[s:s+cw*ch].reshape(ch, cw), valid)
            if (cw, ch) != (w, h):
                yy = np.clip((np.arange(h)+.5)*ch/h-.5, 0, ch-1); xx = np.clip((np.arange(w)+.5)*cw/w-.5, 0, cw-1)
                y0, x0 = np.minimum(yy.astype(int), ch-2), np.minimum(xx.astype(int), cw-2)
                fy, fx = (yy-y0)[:, None, None], (xx-x0)[None, :, None]
                block = ((block[y0][:, x0]*(1-fx)+block[y0][:, x0+1]*fx)*(1-fy)+(block[y0+1][:, x0]*(1-fx)+block[y0+1][:, x0+1]*fx)*fy)
            rows = np.clip(np.arange(-g, h+g), 0, h-1); cols = np.clip(np.arange(-g, w+g), 0, w-1)
            sheet[y-g:y+h+g, x-g:x+w+g] = block[rows][:, cols]
        corners = np.zeros((len(self.m["points"]), k), "f4")
        corners[self.live] = values[self.flat:]
        return sheet, corners


def _blur(block, reach, valid):
    """Blur by as many texels as each place allows, from a stack of blurred copies."""
    h, w, k = block.shape
    most = float(reach.max())
    if most < .4 or min(h, w) < 2: return block
    levels = [0.]+[s for s in (.7, 1.4, 2.8, 5.6, 11.2) if s < most*1.42]
    stack = [block]
    for s in levels[1:]:
        s_ = (min(s, h*.4), min(s, w*.4))
        stack.append(np.stack([nd.gaussian_filter(block[..., c], s_, mode="nearest", truncate=2.5) for c in range(k)], -1))
    if len(stack) == 1: return block
    at = np.interp(reach, levels, np.arange(len(levels)))
    lo = np.minimum(at.astype(int), len(stack)-2)
    f = (at-lo)[..., None]
    out = np.zeros_like(block)
    for i in range(len(stack)-1):
        m = lo == i
        if m.any(): out[m] = stack[i][m]*(1-f[m])+stack[i+1][m]*f[m]
    return out


def _neighbours(model):
    """Which corners share an edge, for smoothing the light on folds."""
    from scipy import sparse
    t = model["t"][model["chart"] < 0]
    f = model["first"][t]
    n = len(model["points"])
    a = np.concatenate([f[:, 0], f[:, 1], f[:, 2], f[:, 1], f[:, 2], f[:, 0]]); b = np.concatenate([f[:, 1], f[:, 2], f[:, 0], f[:, 0], f[:, 1], f[:, 2]])
    p, normal = model["points"][:, :3], model["points"][:, 3:]
    w = np.clip((normal[a]*normal[b]).sum(1), 0, 1)**4/np.maximum(np.linalg.norm(p[a]-p[b], axis=1), .002)
    m = sparse.coo_matrix((w, (a, b)), shape=(n, n)).tocsr()
    return sparse.diags(1/np.maximum(np.asarray(m.sum(1)).ravel(), 1e-9))@m


STOPS = 14.			# Between the brightest and the darkest light that a sheet can hold.
LIMIT = 6.			# Above this it is white on any film.


def encode(v, scale, seed=1):
    """Light in equal steps for the eye, dithered, or dark walls would show contours."""
    dither = np.random.default_rng(seed).random(v.shape, dtype=np.float32)
    return np.clip((np.log2(np.maximum(v, 1e-12)/scale)/STOPS+1)*255+dither, 0, 255).astype("u1")


def shares(light):
    """Roots of the shares of red and blue of colours (..., 3)."""
    total = np.maximum(light.sum(-1, keepdims=True), 1e-9)
    c = light/total
    return np.sqrt(np.clip(np.stack([c[..., 0], c[..., 2]], -1), 0, 1))


# --- The whole way ----------------------------------------------------------------

def plan_of(place):
    path = ROOT/"tools/town"/place/"plan.py"
    sys.path.insert(0, str(path.parent))
    spec = importlib.util.spec_from_file_location("plan", path)
    plan = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(plan)
    return plan


def bake(place, dose, threads=2, state="", out=None):
    start = time.time()
    plan = plan_of(place)
    plan.STATE = state
    lamps = plan.lamps(state) if callable(getattr(plan, "lamps", None)) else plan.LAMPS
    with np.load(ROOT/"build/town"/place/"model.npz") as z: model = {k: z[k] for k in z.files}
    states = [str(s) for s in model["states"]]
    number = states.index(state) if state in states else 0
    room = Room(model, lamps, number)
    dr.set_thread_count(threads)
    places = Places(model, dose["step"], number)
    say = lambda what: print(f"{time.time()-start:6.1f} s  {what}", flush=True)
    say(f"{places.flat} texels and {len(places.live)} corners, {len(room.lamps)} lamps in {room.groups} groups")
    k = 3*room.groups
    lit, seen, leaf, through = _straight(room, places, model, dose["lamp"])
    say("lamps")
    near_corner = _neighbours(model)
    density = np.concatenate([np.full(s[1]*s[2], s[1]/model["size"][i][0]) for i, s in enumerate(places.span) if s]+[np.zeros(len(places.live))])
    extra = np.zeros_like(lit)
    buried = np.zeros(len(places.p), bool)
    for turn in range(dose["rounds"]+1):
        last = turn == dose["rounds"]
        rays = dose["rays"] if last else dose["bounce"]
        sheet, corner = places.spread(lit+extra, buried=buried if turn else None)
        room.give(np.concatenate([sheet.reshape(-1, k), corner]))
        flat = places.flat
        parts = [room.gather(places.p[:flat], places.n[:flat], rays, 11+turn), room.gather(places.p[flat:], places.n[flat:], dose["corners"] if last else rays, 57+turn)]
        got, near, touch, dark = (np.concatenate([a[i] for a in parts]) for i in range(4))
        if len(leaf):
            behind = room.gather(places.p[leaf], -places.n[leaf], rays, 91+turn)[0]
            got[leaf] += behind*_pass(through[leaf], model, places, leaf)
        buried = dark > .34
        # Noise falls with the root of the rays, and light from far away changes slowly.
        reach = np.clip(near*density*(.10 if last else .22)*np.sqrt(320/rays)**.5, 0, 12.)
        sheet, corner = places.spread(got, soften=reach, buried=buried)
        for _ in range(1 if last else 2): corner = corner*.5+(near_corner@corner)*.5
        extra = _back(places, sheet, corner)
        say(f"round {turn+1} of {dose['rounds']+1}, {rays} rays")
    # Light from the walls is soft, a coarse step will do for it. Shadows of the lamps and wear
    # have edges: they are always measured for every pixel of the sheet.
    sheet, corner = places.spread(extra, buried=buried)
    if dose["step"] > 1:
        whole = Places(model, 1, number)
        touch = _back(whole, *places.spread(touch[:, None], buried=buried))[:, 0]
        buried = _back(whole, *places.spread(buried[:, None].astype("f4")))[:, 0] > .5
        places = whole
        lit, seen, _, _ = _straight(room, places, model, dose["lamp"])
    lit[buried] = 0
    more = places.spread(lit, buried=buried)
    sheet, corner = sheet+more[0], corner+more[1]
    marks = np.column_stack([seen[:, 0], seen[:, 1] if room.groups > 1 else seen[:, 0]*0, touch, seen[:, 2] if room.groups > 2 else seen[:, 0]*0])
    mark_sheet, mark_corner = places.spread(marks, buried=buried)
    room.give(np.concatenate([sheet.reshape(-1, k), corner]))
    worn = _wear(plan, places, model, touch, buried)
    wear_sheet, wear_corner = places.spread(worn)
    say("flat faces and corners")

    # The volume.
    low, high = (np.asarray(v, float) for v in plan.BOX)
    cell = getattr(plan, "CELL", .08)*dose["cell"]
    cells = np.maximum(4, np.ceil((high-low)/cell).astype(int))
    axes = [low[a]+(np.arange(cells[a])+.5)/cells[a]*(high[a]-low[a]) for a in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    straight, _, lean0 = room.direct(grid, None, dose["lamp"])
    round_, _, _, dark, lean1 = room.gather(grid, None, dose["cells"], 5, sphere=True)
    mean, lean = straight+round_, lean0+lean1
    block = np.concatenate([mean, lean], 1).reshape(*cells, 2*k)
    bad = (dark > .30).reshape(*cells)
    if bad.any() and not bad.all():
        at = nd.distance_transform_edt(bad, return_distances=False, return_indices=True)
        block = block[tuple(at)]
    say(f"volume of {cells[0]} x {cells[1]} x {cells[2]} cells")

    # One picture for polished things.
    eye = np.asarray(plan.VIEW, float)
    picture = _picture(room, eye)
    say("picture")
    folder = out or ROOT/"game/town"/place/("light"+("_"+state if state else ""))
    _write(folder, place, plan, model, room, lamps, sheet, corner, mark_sheet, mark_corner, wear_sheet, wear_corner, block, cells, low, high, picture, eye, dose)
    say(f"done: {sum(f.stat().st_size for f in folder.iterdir())/1e6:.1f} MB in {folder.relative_to(ROOT) if folder.is_relative_to(ROOT) else folder}")


def _straight(room, places, model, share):
    """Light straight from the lamps at all places, also through thin cloth from behind."""
    lit, seen, _ = room.direct(places.p, places.n, share, places.over)
    through = np.concatenate([np.full((s[1]*s[2]), model["table"][model["chart_stock"][i], 3]) for i, s in enumerate(places.span) if s]+[model["table"][model["owner"][places.live], 3]]) if len(places.p) else np.zeros(0)
    leaf = np.flatnonzero(through > 0)
    if len(leaf): lit[leaf] += room.direct(places.p[leaf], -places.n[leaf], share, tuple(a[leaf] for a in places.over))[0]*_pass(through[leaf], model, places, leaf)
    return lit, seen, leaf, through


def _pass(through, model, places, leaf):
    """What a thin cloth shows on one side of the light on the other. Kept as light on
    its face, so divided by its colour."""
    stock = np.concatenate([np.full(s[1]*s[2], model["chart_stock"][i]) for i, s in enumerate(places.span) if s]+[model["owner"][places.live]])[leaf]
    return through[:, None]/np.maximum(np.tile(model["table"][stock, :3].mean(1, keepdims=True), (1, 1)), .05)


def _back(places, sheet, corner):
    """Read softened values again at the places."""
    out = [np.zeros((0, sheet.shape[2]), "f4")]
    for i, span in enumerate(places.span):
        if span is None: continue
        _, cw, ch = span
        w, h = places.m["shape"][i]
        x, y = places.m["at"][i]
        rows = np.clip(((np.arange(ch)+.5)*h/ch).astype(int), 0, h-1); cols = np.clip(((np.arange(cw)+.5)*w/cw).astype(int), 0, w-1)
        out.append(sheet[y+rows][:, x+cols].reshape(ch*cw, -1))
    return np.concatenate(out+[corner[places.live]])


def _wear(plan, places, model, touch, buried):
    """Grime, damp, worn and a spare one, as wear(p, n, contact, stock) of the plan says."""
    out = np.zeros((len(places.p), 4), "f4")
    contact = np.where(buried, .5, touch)
    f = getattr(plan, "wear", None)
    if f is None:
        out[:, 0] = np.clip((.62-contact)*1.3, 0, 1)
        return out
    values = f(places.p, places.n, contact)
    for i, v in enumerate(values): out[:, i] = np.clip(v, 0, 1)
    return out


def rewear(place, state=""):
    """Only the wear of the plan again, over light that is there already: seconds."""
    global mi
    import mitsuba as mi
    mi.set_variant("scalar_rgb")
    start = time.time()
    plan = plan_of(place)
    plan.STATE = state
    folder = ROOT/"game/town"/place/("light"+("_"+state if state else ""))
    with np.load(ROOT/"build/town"/place/"model.npz") as z: model = {k: z[k] for k in z.files}
    if f'MODEL := "{model["digest"]}"' not in (folder/"numbers.gd").read_text(): raise SystemExit("this light belongs to another model: trace it")
    states = [str(s) for s in model["states"]]
    places = Places(model, 1, states.index(state) if state in states else 0)
    marks = np.asarray(Image.open(folder/"marks.png"), "f4")/255
    high = marks.shape[0]//4
    table = np.array(mi.Bitmap(str(folder/"corners.exr")).convert(mi.Bitmap.PixelFormat.RGBA, mi.Struct.Type.Float32, False)).astype("f4")
    c = table.reshape(-1, 5, 4)
    # Whoever is not seen comes last and may have changed since.
    n = min(len(model["points"]), len(c))
    near = np.ones((len(model["points"]), 1), "f4")
    near[:n] = c[:n, 3, 2:3]
    touch = _back(places, marks[2*high:3*high][..., 2:3].repeat(2, 0).repeat(2, 1), near)[:, 0]
    sheet, corner = places.spread(_wear(plan, places, model, touch, np.zeros(len(touch), bool)))
    marks[3*high:] = (sheet[0::2, 0::2]+sheet[1::2, 0::2]+sheet[0::2, 1::2]+sheet[1::2, 1::2])/4
    c[:n, 4] = corner[:n]
    desk = ROOT/"build/town"/place/("writing_"+folder.name)		# Two states may be traced side by side.
    desk.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(marks*255+.5, 0, 255).astype("u1")).save(desk/"marks.png", compress_level=6)
    mi.Bitmap(table).convert(mi.Bitmap.PixelFormat.RGBA, mi.Struct.Type.Float16, False).write(str(desk/"corners.exr"))
    for name in ("marks.png", "corners.exr"): (desk/name).replace(folder/name)
    print(f"wear of {folder.relative_to(ROOT)} in {time.time()-start:.1f} s")


SHARP, SATIN, DULL = (0, 0, 256), (256, 0, 128), (256, 128, 64)


def _unfold(size):
    """Directions of the texels of an octahedral picture with one texel of rim."""
    inner = size-2
    c = ((np.arange(size)-1+.5)/inner)*2-1
    x, z = np.meshgrid(c, c)
    # A place beyond the rim is the place that the folded edge meets there.
    def fold(a, b):
        over = np.abs(a) > 1
        return np.where(over, np.sign(a)*2-a, a), np.where(over, -b, b)
    x, z = fold(x, z)
    z, x = fold(z, x)
    y = 1-np.abs(x)-np.abs(z)
    lower = y < 0
    fx = np.where(lower, (1-np.abs(z))*np.where(x < 0, -1, 1), x); fz = np.where(lower, (1-np.abs(x))*np.where(z < 0, -1, 1), z)
    d = np.stack([fx, y, fz], -1)
    return d/np.linalg.norm(d, axis=-1, keepdims=True)


def _picture(room, eye):
    d = _unfold(256).reshape(-1, 3)
    total = np.zeros((len(d), 3*room.groups), "f4")
    rng = np.random.default_rng(4)
    for i in range(8):
        w = d+rng.normal(0, .004, d.shape); w /= np.linalg.norm(w, axis=1, keepdims=True)
        dice = mi.Float(rng.random(len(d)).astype("f4"))
        seen, _, _ = room._find(mi.Point3f(np.tile(eye, (len(d), 1)).T.astype("f4")), mi.Vector3f(w.T.astype("f4")), dice)
        total += np.stack([np.array(s) for s in seen], 1)/8
    return total.reshape(256, 256, -1)


def _gloss(picture, size, spread):
    """The same picture as a duller face shows it."""
    d = _unfold(256)[1:-1, 1:-1].reshape(-1, 3)[::3]
    v = picture[1:-1, 1:-1].reshape(-1, picture.shape[2])[::3]
    w = _unfold(size).reshape(-1, 3)
    out = np.zeros((len(w), v.shape[1]), "f4")
    for s in range(0, len(w), 1024):
        k = np.exp((w[s:s+1024]@d.T-1)/spread**2)
        out[s:s+1024] = k@v/k.sum(1, keepdims=True)
    return out.reshape(size, size, -1)


TEXTURE = '''[remap]

importer="{importer}"
type="{type}"{uid}

[deps]

source_file="{res}"

[params]

compress/mode={mode}
compress/high_quality=true
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
{more}mipmaps/generate={mip}
mipmaps/limit=-1
{rest}'''
FLAT = '''roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
'''


def picture_sidecar(path, mode=2, mip=False, slices=None):
    """How a picture is imported: 2 packed for the graphics card, 0 and 3 as it is."""
    if not Path(path).resolve().is_relative_to(ROOT/"game"): return
    side = Path(str(path)+".import")
    res = "res://"+str(Path(path).resolve().relative_to(ROOT/"game"))
    old = side.read_text() if side.exists() else ""
    uid = next((l for l in old.splitlines() if l.startswith("uid=")), "")
    if slices:
        text = TEXTURE.format(importer="3d_texture", type="CompressedTexture3D", uid="\n"+uid if uid else "", res=res, mode=mode, mip="false", more="compress/channel_pack=1\n",
                              rest=f"slices/horizontal={slices[0]}\nslices/vertical={slices[1]}\n")
    else:
        text = TEXTURE.format(importer="texture", type="CompressedTexture2D", uid="\n"+uid if uid else "", res=res, mode=mode, mip="true" if mip else "false", more="compress/normal_map=0\ncompress/channel_pack=0\n", rest=FLAT)
    strip = lambda t: [l for l in t.splitlines() if l.split("=")[0] in ("importer", "compress/mode", "mipmaps/generate", "slices/horizontal", "slices/vertical", "source_file")]
    if strip(old) != strip(text) or "valid=false" in old: side.write_text(text)


def _slices(block, columns=8):
    """(x, y, z, 4) to one sheet of slices along z."""
    nx, ny, nz, c = block.shape
    rows = -(-nz//columns)
    sheet = np.zeros((rows*ny, columns*nx, c), block.dtype)
    for z in range(nz):
        y, x = z//columns*ny, z % columns*nx
        sheet[y:y+ny, x:x+nx] = block[:, :, z].transpose(1, 0, 2)
    return sheet, (columns, rows)


def _write(folder, place, plan, model, room, lamps, sheet, corner, mark_sheet, mark_corner, wear_sheet, wear_corner, block, cells, low, high, picture, eye, dose):
    # Every file is made elsewhere and moved, so that an import never sees half a picture.
    folder.mkdir(parents=True, exist_ok=True)
    desk = ROOT/"build/town"/place/("writing_"+folder.name)
    desk.mkdir(parents=True, exist_ok=True)
    G = room.groups
    h, w = sheet.shape[:2]
    all_ = np.concatenate([sheet.reshape(-1, G, 3), corner.reshape(-1, G, 3)])
    luma = all_@LUMA
    top = lambda a, q: float(np.clip(np.quantile(a[a > 0], q), 1e-6, LIMIT)) if (a > 0).any() else 1e-6
    face_scale = np.array([top(luma[:, g], .9997) for g in range(G)]+[1e-6]*(4-G))
    faces = np.zeros((h, w, 4), "u1")
    for g in range(G): faces[..., g] = encode(sheet.reshape(h, w, G, 3)[:, :, g]@LUMA, face_scale[g], g)
    save = lambda name, a, **kw: (Image.fromarray(a).save(desk/name, compress_level=6), picture_sidecar(folder/name, **kw), (desk/name).replace(folder/name))
    save("faces.png", faces, mode=0)
    # Colours, shares and wear change slowly. Half the size will do.
    half = lambda a: (a[0::2, 0::2]+a[1::2, 0::2]+a[0::2, 1::2]+a[1::2, 1::2])/4
    tone = np.full((h, w, 8), np.sqrt(1/3), "f4")
    for g in range(G): tone[..., 2*g:2*g+2] = shares(sheet.reshape(h, w, G, 3)[:, :, g])
    bands = [half(tone[..., :4]), half(tone[..., 4:]), half(mark_sheet), half(wear_sheet)]
    marks = np.concatenate(bands, 0)
    save("marks.png", np.clip(marks*255+.5, 0, 255).astype("u1"))
    # The corners: five texels each, as plain light.
    n = len(corner)
    across = 256
    rows = max(1, -(-n//across))
    c = np.zeros((n, 5, 4), "f4")
    rgb = np.concatenate([corner.reshape(n, G, 3), np.zeros((n, 4-G, 3), "f4")], 1)
    for i in range(3): c[:, i, :3], c[:, i, 3] = rgb[:, i], rgb[:, 3, i]
    c[:, 3], c[:, 4] = mark_corner, wear_corner
    table = np.zeros((rows*across, 5, 4), "f4")
    table[:n] = c
    image = table.reshape(rows, across*5, 4)
    mi.Bitmap(image, mi.Bitmap.PixelFormat.RGBA).convert(mi.Bitmap.PixelFormat.RGBA, mi.Struct.Type.Float16, False).write(str(desk/"corners.exr"))
    picture_sidecar(folder/"corners.exr", mode=3)
    (desk/"corners.exr").replace(folder/"corners.exr")
    # The volume: lean and mean of the groups side by side.
    nx, ny, nz = cells
    mean, lean = block[..., :3*G].reshape(nx, ny, nz, G, 3), block[..., 3*G:].reshape(nx, ny, nz, G, 3)
    dim = mean@LUMA
    field_scale = np.array([top(dim[..., g], .9995) for g in range(G)]+[1e-6]*(4-G))
    field = np.zeros((4*nx, ny, nz, 4), "u1")
    field[..., :3] = 128
    for g in range(G):
        way = lean[..., g, :]/np.maximum(dim[..., g, None], 1e-9)
        size = np.linalg.norm(way, axis=-1, keepdims=True)
        way = way*np.minimum(1, .985/np.maximum(size, 1e-6))
        field[g*nx:(g+1)*nx, ..., :3] = np.clip((way*.5+.5)*255+.5, 0, 255).astype("u1")
        field[g*nx:(g+1)*nx, ..., 3] = encode(dim[..., g], field_scale[g])
    sheet3, slices = _slices(field)
    save("field.png", sheet3, mode=0, slices=slices)
    hue = np.full((2*nx, ny, nz, 4), np.sqrt(1/3), "f4")
    for g in range(G): hue[(g//2)*nx:(g//2+1)*nx, ..., (g % 2)*2:(g % 2)*2+2] = shares(mean[..., g, :])
    sheet3, slices = _slices(np.clip(hue*255+.5, 0, 255).astype("u1"))
    save("hue.png", sheet3, mode=0, slices=slices)
    # The picture, sharp, satin and dull.
    p = picture.reshape(256, 256, G, 3)@LUMA
    view_scale = np.array([top(p[..., g], .9995) for g in range(G)]+[1e-6]*(4-G))
    view = np.zeros((256, 384, 4), "f4")
    for (x, y, size), tile in zip((SHARP, SATIN, DULL), (p, _gloss(p, 128, .10), _gloss(p, 64, .26))): view[y:y+size, x:x+size, :G] = tile
    kept = np.stack([encode(view[..., g], view_scale[g]) for g in range(4)], -1)
    # In the two free corners the colours of what is mirrored, two groups in each.
    around = _gloss(picture.reshape(256, 256, G*3), 64, .10).reshape(64, 64, G, 3)
    both = np.full((64, 64, 8), np.sqrt(1/3), "f4")
    for g in range(G): both[..., 2*g:2*g+2] = shares(around[:, :, g])
    both = np.clip(both*255+.5, 1, 255).astype("u1")
    kept[128:192, 320:384], kept[192:256, 256:320] = both[..., :4], both[..., 4:]
    save("view.png", kept, mode=0)
    # The numbers.
    dirs = _unfold(256)[1:-1, 1:-1]
    due, tilt = [], []
    for g in range(4):
        if g >= G: due.append(1e-6); tilt.append([0, 0, 0]); continue
        due.append(max(1e-6, float(p[1:-1, 1:-1, g].mean())))
        tilt.append((p[1:-1, 1:-1, g, None]*dirs).mean((0, 1))/due[-1])
    shine = []
    for l in lamps:
        if l["kind"] == "sky" or l.get("hidden"): continue
        col = np.asarray(l["colour"], float)
        if l["kind"] == "pane":
            o, u, v = (np.asarray(l[q], float) for q in ("corner", "u", "v"))
            if np.linalg.norm(u) < np.linalg.norm(v): u, v = v, u
            r = np.linalg.norm(v)/2
            shine.append((o+v/2+u*.02, o+v/2+u*.98, r, l["group"], col))
        else:
            r = l["radius"]
            size = np.linalg.norm(np.asarray(l["b"], float)-np.asarray(l["a"], float))
            # From light at one metre to the radiance of the glass.
            shine.append((l["a"], np.asarray(l["b"], float)+[0, 1e-3 if size < 1e-3 else 0, 0], r, l["group"], col/max(r*r+2*r*size/pi, 1e-6)))
    shine = shine[:8]
    v3 = lambda a: "Vector3("+",".join(f"{float(x):.6g}" for x in a)+")"
    v4 = lambda a: "Vector4("+",".join(f"{float(x):.6g}" for x in a)+")"
    room_box = getattr(plan, "ROOM", plan.BOX)
    lines = [f"## Written by tools/kit/light.py for {place}: the numbers that belong to the light in this folder.",
             f'const MODEL := "{model["digest"]}"', f'const DOSE := "{dose["name"]}"', f"const LOW := {v3(low)}", f"const SPAN := {v3(high-low)}", f"const CELLS := {v3(cells)}", f"const SHEET := Vector2({w},{h})",
             f"const FACES := {v4(face_scale)}", f"const FIELD := {v4(field_scale)}", f"const PICTURE := {v4(view_scale)}", f"const EYE := {v3(eye)}", f"const ROOM_LOW := {v3(room_box[0])}", f"const ROOM_HIGH := {v3(room_box[1])}",
             f"const DUE := {v4(due)}", *[f"const LEAN_{a} := {v4([tilt[g][i] for g in range(4)])}" for i, a in enumerate("XYZ")],
             "## Two ends of every lamp, with radius and group, and its radiance.", "const LAMPS: Array[Vector4] = [", *[f"\t{v4([*a, r])},{v4([*b, g])},{v4([*col, 0.])}," for a, b, r, g, col in shine], "]"]
    (folder/"numbers.gd").write_text("\n".join(lines)+"\n")


if __name__ == "__main__":
    ask = argparse.ArgumentParser()
    ask.add_argument("place"); ask.add_argument("--draft", action="store_true"); ask.add_argument("--middle", action="store_true")
    ask.add_argument("--state", default=""); ask.add_argument("--threads", type=int, default=2)
    ask.add_argument("--wear", action="store_true", help="only grime, damp and wear again")
    ask.add_argument("--out", help="a folder outside the game, while others work with the light that is there")
    a = ask.parse_args()
    if a.wear: raise SystemExit(rewear(a.place, a.state))
    dose = dict(DRAFT if a.draft else MIDDLE if a.middle else FINE, name="draft" if a.draft else "middle" if a.middle else "fine")
    bake(a.place, dose, a.threads, a.state, Path(a.out).resolve() if a.out else None)
