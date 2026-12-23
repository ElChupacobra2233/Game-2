"""The operator's hand at rest, from a model made by artists: lean.npz for everything else here.

    python skin_model.py            fit, subdivide, unwrap and write build/skin/lean.npz

skin_source.npz is the right hand of the MakeHuman base body with its joints and weights. Its
makers, Data Collection AB, Joel Palmius and Jonas Hauquier, released it under CC0 1.0 in
September 2020. Here it is laid straight along DIGITS, so that skin_poses.py, skin_build.py and
skin_paint.py go on speaking of the same joints.
"""
from functools import lru_cache
from pathlib import Path
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from skin_hand import DIGITS, SCALE, CUFF, ramp, unit
from skin_lean import CACHE, face_charts, unwrap, split
from skin_pose import normals

SOURCE = Path(__file__).with_name("skin_source.npz")
LEVELS = 2
PLATES = [(180, 926, 181), (372, 965, 373), (564, 1004, 565), (756, 1043, 757), (878, 879, 868)]	# On the middle of each nail.
# The faces of each nail from the free edge to the root, two beside each other in a row.
NAILS = [((171, 170), (172, 173), (175, 894), (895, 174)), ((357, 356), (358, 359), (361, 932), (933, 360)), ((543, 542), (544, 545), (547, 970), (971, 546)),
	((729, 728), (730, 731), (733, 1008), (1009, 732)), ((845, 844), (846, 847), (849, 848))]
ROOT = .125	# Where the fold ends on the sheet of a nail, see skin_nail() in skin.gdshaderinc.


NAIL_ACROSS, NAIL_ALONG = 17, 15


def rest():
	d = np.load(CACHE/"lean.npz")
	return {k: d[k] for k in d.files}


def source():
	"""Points in millimetres: X to the fingertips, Y out of the back, Z to the little finger."""
	d = np.load(SOURCE)
	names = [str(b)[:-2] for b in d["bones"]]
	at = names.index
	head, tail, p = d["head"]*100., d["tail"]*100., d["P"]*100.
	w = d["W"].astype(float)
	wrist = head[at("wrist")]
	x = unit(head[at("finger3-1")]-wrist)
	z = head[at("finger5-1")]-head[at("finger2-1")]
	z = unit(z-x*(z@x))
	m = np.stack([x, np.cross(z, x), z])
	go = lambda q: (q-wrist)@m.T
	return go(p), d["Q"], w/w.sum(1, keepdims=True), names, go(head), go(tail)


def outward(p, q):
	n = np.zeros_like(p)
	f = np.cross(p[q[:, 2]]-p[q[:, 0]], p[q[:, 3]]-p[q[:, 1]])
	for k in range(4): np.add.at(n, q[:, k], f)
	return unit(n)


def frame(a, up):
	a = unit(a)
	u = unit(up-a*(up@a))
	return np.stack([a, u, np.cross(a, u)])


def fitted():
	"""Each bone goes to the same bone of DIGITS, straight. The skin follows by its weights."""
	p, q, w, names, head, tail = source()
	at, n = names.index, outward(p, q)
	up = np.array([0., 1., 0.])
	moves = {}
	for i, d in enumerate(DIGITS):
		f = i+2 if i < 4 else 1
		j = [head[at("finger%d-%d" % (f, k))] for k in (1, 2, 3)]
		tip = unit(tail[at("finger%d-3" % f)]-j[2])
		own = w[:, at("finger%d-3" % f)] > .6
		end = j[2]+tip*((p[own]-j[2])@tip).max()
		nail = unit(n[list(PLATES[i])].mean(0))
		# The makers put the first joint at the web. The knuckle lies further back.
		way = unit(head[at("metacarpal%d" % (i+1))]-j[0]) if i < 4 else unit(unit(j[0]-j[1])+unit(np.array([6., -6., -14.])-j[1]))
		root = j[0]+way*max(d.joints[1]*SCALE-np.linalg.norm(j[1]-j[0]), 0.)
		a = [root, j[1], j[2], end]
		b = [d.pivot(0)*SCALE, d.pivot(1)*SCALE, d.pivot(2)*SCALE, (d.root+d.a*d.length)*SCALE]
		for k in range(3):
			long = np.linalg.norm(b[k+1]-b[k])/np.linalg.norm(a[k+1]-a[k])
			moves["finger%d-%d" % (f, k+1)] = (a[k], frame(a[k+1]-a[k], nail), np.diag([long, 1., 1.]), np.stack([d.a, d.d, d.b]), b[k])
	for k in range(4):
		a, b = moves["finger%d-1" % (k+2)][0], DIGITS[k].pivot(0)*SCALE
		moves["metacarpal%d" % (k+1)] = (np.zeros(3), frame(a, up), np.diag([np.linalg.norm(b)/np.linalg.norm(a), 1., 1.]), frame(b, up), np.zeros(3))
	moves["wrist"] = moves["metacarpal2"]
	fore = (np.zeros(3), frame(-head[at("lowerarm02")], up), np.eye(3), np.eye(3), np.zeros(3))
	moves["lowerarm01"] = moves["lowerarm02"] = fore
	out = np.zeros_like(p)
	for name, (a, f, long, g, b) in moves.items(): out += w[:, at(name)][:, None]*((p-a)@f.T@long@g+b)
	return out, q


def plates(p, q):
	"""For the corners of every face: across the nail from -1 to 1, and from its root to its free edge."""
	which, sheet = np.zeros(len(q), int), np.zeros((len(q), 4, 2))
	for i, (d, rows) in enumerate(zip(DIGITS, NAILS)):
		z = d.local(p/SCALE)[2]
		faces = [f for row in rows for f in row]
		which[faces] = i+1
		# The line down the middle is what the two columns share.
		line = [set(q[a]) & set(q[b]) for a, b in rows]
		middle = set().union(*line)
		at = [sorted(line[0]-line[1])[0]]
		for a in line: at.append((sorted(a-{at[-1]}))[0])
		far = np.concatenate(([0.], np.cumsum(np.linalg.norm(np.diff(p[at], axis=0), axis=1))))
		down = 1.-(1.-ROOT)*far/far[-1]
		for k, row in enumerate(rows):
			for f in row:
				top = {at[k]}
				side = np.sign(z[q[f]].mean()-z[at].mean())
				# The corner beside the middle point of the upper line lies on the upper line.
				ring = list(q[f])
				m = ring.index(at[k])
				beside = ring[(m+1) % 4] if ring[(m+1) % 4] not in middle else ring[(m-1) % 4]
				for c, v in enumerate(q[f]):
					sheet[f, c] = (0. if v in middle else side, down[k] if v in (at[k], beside) else down[k+1])
	return which, sheet


def finer(p, q, levels=LEVELS):
	"""Subdivided, cut inside the sleeve and closed there."""
	import bpy, bmesh
	bpy.ops.wm.read_factory_settings(use_empty=True)
	me = bpy.data.meshes.new("hand")
	me.from_pydata(p.tolist(), [], q.tolist())
	which, sheet = plates(p, q)
	for i in range(6): me.materials.append(bpy.data.materials.new("part%d" % i))
	me.polygons.foreach_set("material_index", which.astype(np.int32))
	me.uv_layers.new(name="nail")
	me.uv_layers["nail"].data.foreach_set("uv", sheet.ravel())
	ob = bpy.data.objects.new("hand", me)
	bpy.context.scene.collection.objects.link(ob)
	bm = bmesh.new()
	bm.from_mesh(me)
	far = [f for f in bm.faces if max(v.co.x for v in f.verts) < CUFF*SCALE-22.]
	bmesh.ops.delete(bm, geom=far, context='FACES')
	bm.to_mesh(me)
	bm.free()
	m = ob.modifiers.new("finer", 'SUBSURF')
	m.levels = m.render_levels = levels
	m.uv_smooth = 'NONE'
	done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
	bm = bmesh.new()
	bm.from_mesh(done)
	bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(CUFF*SCALE, 0, 0), plane_no=(-1, 0, 0), clear_outer=True)
	bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
	bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='SHORT_EDGE')
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	bm.verts.ensure_lookup_table()
	v = np.array([list(x.co) for x in bm.verts])
	t = np.array([[x.index for x in f.verts] for f in bm.faces])
	lay = bm.loops.layers.uv["nail"]
	horn = np.array([f.material_index for f in bm.faces])
	sheet = np.array([[list(l[lay].uv) for l in f.loops] for f in bm.faces])
	bm.free()
	return v, t, horn, sheet


def build():
	p, f, horn, plate = finer(*fitted())
	n = normals(p, f)
	if n[np.argmax(p[:, 0])][0] < 0.: f, plate, n = f[:, ::-1], plate[:, ::-1], -n
	c, _ = face_charts(p, f)
	at, sheet, corners = split(p, f, unwrap(p, f, c))
	CACHE.mkdir(parents=True, exist_ok=True)
	np.savez(CACHE/"lean.npz", p=p, f=f, n=n, chart=c, at=at, uv=sheet, t=corners, horn=horn, plate=plate)
	print("Hand at rest /", len(p), "points /", len(f), "faces /", len(at), "with seams / charts", np.bincount(c, minlength=13))


@lru_cache
def round_bones(i):
	"""How far the skin of a digit lies from its bones, by the place along it and the angle round it."""
	from skin_lean import nearest
	r, d = rest(), DIGITS[i]
	who, s, y, z = nearest(r["p"])
	own = (who == i) & (s > 8.)
	a, far = np.arctan2(z, y)[own], np.hypot(y, z)[own]
	s = s[own]
	at = np.concatenate([np.column_stack((s, a+turn)) for turn in (-2.*np.pi, 0., 2.*np.pi)])
	return LinearNDInterpolator(at*[1., 9.], np.tile(far, 3))


def wall(i, s, angle):
	"""The same for one place, angle in radians, 0 at the nail's side."""
	d = DIGITS[i]
	a = (angle+np.pi) % (2.*np.pi)-np.pi
	return float(round_bones(i)(np.clip(s, 9., d.length-.4), 9.*a))


def on_nail(i, across, along):
	"""A point of a nail at rest: from side to side, -1 to 1, and from the fold to the free edge."""
	k = nails()
	own = (k["digit"] == i) & (k["uv"][:, 1] >= 0.)
	p = k["p"][own].reshape(-1, 3)[:NAIL_ACROSS*NAIL_ALONG].reshape(NAIL_ALONG, NAIL_ACROSS, 3)
	u = k["uv"][own][:NAIL_ACROSS, 0]
	t = np.clip(ROOT+(1.-ROOT)*along, 0., 1.)*(NAIL_ALONG-1)
	row = min(int(t), NAIL_ALONG-2)
	line = p[row]+(t-row)*(p[row+1]-p[row])
	return np.array([np.interp(across, u, line[:, c]) for c in range(3)])


@lru_cache
def nails():
	"""The five plates at rest: points, faces, uv, the digit and the way out. Each lies on the nail
	of the model as one even curve. Its rim goes under the folds at the sides and the root."""
	r, out = rest(), []
	for i, d in enumerate(DIGITS):
		here = r["horn"] == i+1
		at, first = np.unique(r["f"][here], return_index=True)
		u0, t0 = r["plate"][here].reshape(-1, 2)[first].T
		s, y, z = d.local(r["p"][at]/SCALE)
		inside = np.abs(u0) < .97
		mid = .5*(z[u0 > .97].mean()+z[u0 < -.97].mean())
		half = .5*(z[u0 > .97].mean()-z[u0 < -.97].mean())
		start, end = s[(np.abs(u0) < .1)].min(), s[(np.abs(u0) < .1)].max()
		# The thumb's lies a little askew.
		askew = [.5*(s[(u0 > .97) & (np.abs(t0-k) < .02)].mean()-s[(u0 < -.97) & (np.abs(t0-k) < .02)].mean()) for k in (t0.min(), 1.)]
		# The even curve: along the nail a little hollow or domed, across it an arch.
		terms = lambda s, z: np.stack([np.ones_like(s), (s-start)/10., ((s-start)/10.)**2, z/5., (z/5.)**2, (z/5.)**4, (s-start)*z/50.], axis=-1)
		c = np.linalg.lstsq(terms(s, z-mid)[inside], y[inside], rcond=None)[0]
		u, t = np.meshgrid(np.linspace(-1., 1., NAIL_ACROSS), np.linspace(0., 1., NAIL_ALONG))
		u = np.sin(u*np.pi*.5)*.35+.65*u
		wide = half*(1.10-.10*(1.-t)**3+.02*t)
		q = u*wide
		near = start-.5+.60*half*np.abs(u)**2.3+.8*askew[0]*u
		far = end+.35-.46*half*np.abs(u)**2.2+.8*askew[1]*u
		w = near+(far-near)*t
		rise = .17+.07*ramp(.6, 1., t)
		rise = rise-(rise+.16)*np.maximum(ramp(.84, 1., np.abs(u))*ramp(1.12, .88, t), ramp(.14, .0, t))
		rise = rise+.012*np.sin(3.1*u+1.7*i)*np.sin(5.3*t+1.7*i)
		p = d.out(w, terms(w, q)@c+rise, q+mid)*SCALE
		e, f = np.gradient(p, axis=1), np.gradient(p, axis=0)
		n = unit(np.cross(f, e))
		n = n*np.sign((n*d.d).sum(-1, keepdims=True))
		k = np.arange(p.shape[0]*p.shape[1]).reshape(u.shape)
		quads = np.stack((k[:-1, :-1], k[:-1, 1:], k[1:, :-1], k[1:, 1:]), axis=-1).reshape(-1, 4)
		faces = np.vstack((quads[:, [0, 1, 2]], quads[:, [2, 1, 3]]))
		uv = np.stack((u, t), axis=-1).reshape(-1, 2)
		p, n = p.reshape(-1, 3), n.reshape(-1, 3)
		# The cut edge is seen from the front, a little of the underside with it.
		rim = k[-1]
		edge, m = p[rim], n[rim]
		away = unit(np.cross(unit(np.gradient(edge, axis=0)), m))
		away = away*np.sign((away*(edge-p.mean(0))).sum(-1, keepdims=True))
		low = edge-m*.40
		inner = low-m*.02-away*1.1
		k, c = len(p), len(rim)
		b = np.arange(c-1)
		wall = [np.stack(x, axis=-1) for x in [(k+b, k+b+1, k+c+b), (k+b+1, k+c+b+1, k+c+b), (k+2*c+b, k+2*c+b+1, k+3*c+b), (k+2*c+b+1, k+3*c+b+1, k+3*c+b)]]
		points = np.vstack((p, edge, low, low, inner))
		way = np.vstack((n, unit(away+.25*m), unit(away-.25*m), -m, -m))
		sheet = np.vstack((uv, np.repeat(uv[rim][None], 4, 0).reshape(-1, 2)-np.column_stack((np.zeros(4*c), np.repeat([2., 2., 2., 3.], c)))))
		faces = np.vstack([faces]+wall)
		cross = np.cross(points[faces[:, 1]]-points[faces[:, 0]], points[faces[:, 2]]-points[faces[:, 0]])
		over = (cross*way[faces].sum(1)).sum(1) < 0.
		faces[over] = faces[over][:, ::-1]
		out.append(dict(p=points, n=way, uv=sheet, f=faces, digit=np.full(len(points), i)))
	base, all_ = 0, []
	for o in out:
		o["f"] = o["f"]+base
		base += len(o["p"])
		all_.append(o)
	return {k: np.concatenate([o[k] for o in all_]) for k in all_[0]}


if __name__ == "__main__":
	build()
