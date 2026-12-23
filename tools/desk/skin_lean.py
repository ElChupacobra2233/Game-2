"""The unwrap of the hand at rest, shared by every pose.

The skin is cut like a glove: a back and a palm, and for each digit a half
above and a half below the line along its side. unwrap() needs Blender's bpy.
"""
from pathlib import Path
import numpy as np
import skin_hand as hand
from skin_hand import DIGITS, SCALE, ramp, unit

CACHE = Path(__file__).resolve().parents[2]/"build"/"skin"
CUT = dict(index=20.5, middle=21., ring=20., little=17., thumb=47.)


def nearest(p):
	"""Which digit a point belongs to, how far along it and how far off its middle."""
	q = np.asarray(p)/SCALE
	at = np.stack([np.stack(d.local(q), axis=-1) for d in DIGITS], axis=-2)
	off = np.hypot(at[..., 1]/1.25, at[..., 2])+np.maximum(-at[..., 0], 0.)*2.
	who = np.argmin(off, axis=-1)
	s, y, z = np.moveaxis(np.take_along_axis(at, who[..., None, None], axis=-2)[..., 0, :], -1, 0)
	return who, s, y, z


def chart(p):
	"""0 the back, 1 the palm, then two halves for each digit."""
	who, s, y, z = nearest(p)
	q = np.asarray(p)/SCALE
	cut = np.array(list(CUT.values()))[who]
	long = np.array([d.length for d in DIGITS])[who]
	# Along the sides the line sits a little low, at the tip under the free edge.
	low = -1.4+3.8*ramp(long-6.5, long-1.2, s)
	on = (s > cut) & (np.hypot(y, z) < 17.)
	side = np.clip(q[..., 2], -60., 60.)
	level = -4.2+hand.ARCH(side)*ramp(0., 80., q[..., 0])
	# The fold between thumb and first finger belongs to the back.
	level = level-6.5*ramp(-24., -40., q[..., 2])*ramp(30., 56., q[..., 0])
	palm = np.where(q[..., 1] > level, 0, 1)
	return np.where(on, 2+2*who+(y < low), palm)


def face_charts(v, t):
	c = chart(v[t].mean(1))
	cap = v[t].max(1)[:, 0] < v[:, 0].min()+.8
	# Smooth the borders: a face takes the side of two of its neighbours.
	edge = {}
	for k in range(3):
		for i, (a, b) in enumerate(np.sort(t[:, [k, (k+1) % 3]], axis=1)): edge.setdefault((a, b), []).append(i)
	near = [[] for _ in t]
	for pair in edge.values():
		if len(pair) == 2:
			near[pair[0]].append(pair[1])
			near[pair[1]].append(pair[0])
	for _ in range(12):
		new, moved = c.copy(), 0
		for i, n in enumerate(near):
			if len(n) == 3:
				o = c[n]
				for k in o:
					if k != c[i] and (o == k).sum() >= 2:
						new[i] = k
						moved += 1
						break
		c = new
		if not moved: break
	return np.where(cap, 12, c), near


def unwrap(v, t, c):
	"""Flatten each piece and pack them, the backs of the fingers a little larger."""
	import bpy, bmesh
	bpy.ops.wm.read_factory_settings(use_empty=True)
	me = bpy.data.meshes.new("skin")
	me.from_pydata(v.tolist(), [], t.tolist())
	ob = bpy.data.objects.new("skin", me)
	bpy.context.scene.collection.objects.link(ob)
	bpy.context.view_layer.objects.active = ob
	ob.select_set(True)
	bm = bmesh.new()
	bm.from_mesh(me)
	bm.faces.ensure_lookup_table()
	for e in bm.edges:
		e.seam = bool(len(e.link_faces) != 2 or c[e.link_faces[0].index] != c[e.link_faces[1].index])
	bm.to_mesh(me)
	bm.free()
	me.uv_layers.new(name="skin")
	bpy.ops.object.mode_set(mode='EDIT')
	bpy.ops.mesh.select_all(action='SELECT')
	bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=0.)
	bpy.ops.uv.minimize_stretch(iterations=60)
	bpy.ops.uv.average_islands_scale()
	bpy.ops.object.mode_set(mode='OBJECT')
	uv = np.empty(len(t)*6)
	me.uv_layers["skin"].data.foreach_get("uv", uv)
	uv = uv.reshape(-1, 3, 2)
	size = np.array([.92, .78]+[1.16, 1.02]*4+[1.14, 1.02]+[.18])
	for k in range(13):
		at = c == k
		if at.any():
			m = uv[at].reshape(-1, 2).mean(0)
			uv[at] = m+(uv[at]-m)*size[k]
	me.uv_layers["skin"].data.foreach_set("uv", uv.ravel())
	bpy.ops.object.mode_set(mode='EDIT')
	bpy.ops.mesh.select_all(action='SELECT')
	bpy.ops.uv.select_all(action='SELECT')
	bpy.ops.uv.pack_islands(rotate=True, rotate_method='ANY', scale=True, margin_method='FRACTION', margin=.004, shape_method='CONCAVE')
	bpy.ops.object.mode_set(mode='OBJECT')
	me.uv_layers["skin"].data.foreach_get("uv", uv.reshape(-1))
	uv = uv.ravel().copy()
	me.uv_layers["skin"].data.foreach_get("uv", uv)
	return uv.reshape(-1, 3, 2)


def split(v, t, uv):
	"""One vertex for every point and place on the sheet. Returns rest index, uv, faces."""
	key = np.column_stack((t.ravel(), np.round(uv.reshape(-1, 2)*65536.).astype(np.int64)))
	_, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
	return key[first, 0], uv.reshape(-1, 2)[first], back.reshape(-1, 3)


def tangents(v, n, uv, t):
	"""Per vertex, along u, square to the normal, with the side v runs to."""
	a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
	p, q, r = uv[t[:, 0]], uv[t[:, 1]], uv[t[:, 2]]
	e, f, g, h = b-a, c-a, q-p, r-p
	det = g[:, 0]*h[:, 1]-g[:, 1]*h[:, 0]
	det = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
	along, over = (e*h[:, 1:]-f*g[:, 1:])/det, (f*g[:, :1]-e*h[:, :1])/det
	# Large triangles count for more, stretched ones do not.
	area = np.linalg.norm(np.cross(e, f), axis=1, keepdims=True)
	along, over = unit(along)*area, unit(over)*area
	x, y = np.zeros_like(v), np.zeros_like(v)
	for k in range(3):
		np.add.at(x, t[:, k], along)
		np.add.at(y, t[:, k], over)
	x = unit(x-n*(x*n).sum(1, keepdims=True))
	# A face with no width on the sheet, like the cut of a nail, takes any.
	weak = np.linalg.norm(x, axis=1) < .5
	x[weak] = unit(np.cross(n[weak], np.where(np.abs(n[weak][:, :1]) > .7, [0., 1., 0.], [1., 0., 0.])))
	side = np.where((np.cross(n, x)*y).sum(1) < 0., -1., 1.)
	return np.column_stack((x, side))
