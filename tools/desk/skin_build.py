"""Pose the one hand for everything the operator does with it and write the models.

    python skin_lean.py             the mesh at rest and its unwrap
    python skin_poses.py [names]    only to solve a hold again
    python skin_build.py [names]    grip.glb, press.glb, tuning.glb, writing.glb, skin_*.glb
    python skin_paint.py            the sheets they share

Vertex colour: r how much of the room a point sees, g how loose its skin is,
b how thin the flesh behind it is, a what it sees with the hand open.
TEXCOORD_2 and 3 hold the share of the three joints of a digit and its number.
TEXCOORD_4 and 5, only round the handsets, hold what the skin has given way
there, to be undone before the fingers open, and its normal without that.
"""
import sys
from pathlib import Path
import numpy as np
from scipy.sparse import diags, identity
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
import skin_hand as hand
import skin_poses as holds
from skin_hand import DIGITS, SCALE, ramp, unit
from skin_lean import CACHE, nearest, tangents
from skin_pose import Skin, normals, stiffness, turn
import skin_glb

OUT = Path(__file__).resolve().parents[2]/"game"/"desk"
PENCIL_SCALE = 1.174	# writing.gd enlarges the whole pose by this.
NAIL_ACROSS, NAIL_ALONG = 13, 11
# How far each digit opens on its way to a handset, as in grip.gdshader.
OPEN = np.array([(.34, .66, .40), (.36, .74, .42), (.42, .80, .44), (.48, .84, .44), (.40, .16, .34)])


def rest():
	d = np.load(CACHE/"lean.npz")
	return {k: d[k] for k in d.files}


def along_skin(n):
	a = np.where(np.abs(n[:, 1:2]) < .8, [[0., 1., 0.]], [[1., 0., 0.]])
	u = unit(np.cross(a, n))
	return u, np.cross(n, u)


def slope(solid, p, h=.05):
	return unit(np.stack([solid(p+h*e)-solid(p-h*e) for e in np.eye(3)], axis=-1))


class Flesh:
	"""Spreads what a contact does to the skin over its surroundings."""

	def __init__(self, faces, count, reach=3.2):
		self.faces, self.count = faces, count
		self.l = stiffness(faces, count)
		self.k = (self.l.T@self.l)*reach**4+identity(count)*1.

	def give(self, push, held):
		w = np.where(held, 400., 0.)
		lu = splu((self.k+diags(w)).tocsc())
		return np.column_stack([lu.solve(w*push[:, i]) for i in range(push.shape[1])])


def yield_to(p, n, flesh, solid, hard, swell=.30, rounds=2):
	"""The pads flatten against what is held and swell around its edge, not under a nail."""
	for turn_ in range(rounds):
		d = solid(p)
		held = d < 0.
		if not held.any(): break
		g = slope(solid, p)
		depth = np.where(held, -d, 0.)
		u = flesh.give(depth[:, None]*g, held)
		if turn_ == 0:
			ring = flesh.give(depth[:, None], held)[:, 0]*(~held)
			u += n*(swell*ring*(1.-hard)*np.clip(1.-(n*-g).sum(1), 0., 1.))[:, None]
		p = p+u
		d = solid(p)
		p = p+np.maximum(-d, 0.)[:, None]*slope(solid, p)
	return p


def webbing(p, faces, rounds=22):
	"""The share each finger has in the skin at rest. In the web it passes from
	one to the next over a few millimetres, or fingers that bend apart tear it."""
	part = Skin(p).part
	who, s, _, _ = nearest(p)
	web = ((who < 4)*ramp(-22., -8., s)*ramp(38., 28., s))[:, None]
	l = stiffness(faces, len(p))
	for _ in range(rounds): part = part+.7*web*(l@part)
	return part/part.sum(1, keepdims=True)


def eased(p, start, faces, rounds=25, root=52., own=1.):
	"""The web of the thumb hangs in a curve from one digit to the other. Bent
	with the two alone it meets the thumb in a square notch, and beside a thumb
	level with the hand it folds into a slit. root: where it begins.
	own: how much of the thumb's own skin goes with it."""
	x, y, z = start.T
	w = ramp(root, root+12., x)*ramp(100., 90., x)*ramp(-44., -34., y)*ramp(16., 6., y)*ramp(-70., -60., z)*ramp(-14., -24., z)
	if own < 1.: w = w*(own+(1.-own)*ramp(1., .7, Skin(start).thumb))
	m = stiffness(faces, len(p))+identity(len(p))
	for _ in range(rounds): p = p+(.6*w)[:, None]*(m@p-p)
	return p


def by_nails(p):
	"""1 where skin at rest lies on a nail or in the folds round it. It cannot give."""
	who, s, y, z = nearest(p)
	out = np.zeros(len(p))
	for i, d in enumerate(DIGITS):
		start, long, wide, _ = d.nail
		m = (who == i) & (y > 0.)
		out[m] = (ramp(start-6., start-3., s)*ramp(start+long+2., start+long, s)*ramp(.5*wide+4., .5*wide+2., np.abs(z)))[m]
	return out


def part_ways(p, start, faces, flesh, hard, rounds=3):
	"""Digits that lie against each other share the room between them. Where the
	skin is hard the other one gives all of it."""
	for _ in range(rounds):
		n = normals(p, faces)
		tree = cKDTree(p)
		near = tree.query_ball_point(p, 5.5)
		i = np.repeat(np.arange(len(p)), [len(a) for a in near])
		j = np.concatenate([np.array(a, int) for a in near])
		far = np.linalg.norm(start[i]-start[j], axis=1) > 13.
		facing = (n[i]*n[j]).sum(1) < .2
		i, j = i[far & facing], j[far & facing]
		if not len(i): break
		d = ((p[i]-p[j])*n[j]).sum(1)
		aside = np.linalg.norm(p[i]-p[j]-d[:, None]*n[j], axis=1)
		ok = (d < .12) & (aside < 2.2)
		if not ok.any(): break
		push = np.zeros((len(p), 3))
		best = np.zeros(len(p))
		for a, b, c in zip(i[ok], j[ok], d[ok]):
			if .12-c > best[a]:
				best[a] = .12-c
				push[a] = n[b]*(.12-c)*(.55+.45*hard[b])*(1.-hard[a])
		p = p+flesh.give(push, (best > 0.) | (hard > .95))
	return p


def nails():
	"""The five plates at rest: points, faces, uv, the digit and the way out."""
	out = []
	for i, d in enumerate(DIGITS):
		u, t = np.meshgrid(np.linspace(-1., 1., NAIL_ACROSS), np.linspace(0., 1., NAIL_ALONG))
		u = .35*np.sin(u*np.pi*.5)+.65*u
		start, long, wide, bow = d.nail
		z = .5*wide*u
		a, b = d.fold_line(z)-1.7, d.free_line(z)
		s = a+(b-a)*t
		z = u*(d.half_nail(s)+.42)
		# Worn nails follow the fingertip down at their free end.
		top = d.plate(s, z)-.05*np.maximum(s-start-.55*long, 0.)**2
		# Long ridges and a slight unevenness, so that no two shine alike.
		phase = 1.7*i
		top = top+.035*np.sin(3.1*u+phase)*np.sin(2.3*t+phase)+.03*np.cos(5.*u*1.3+phase)
		shape = u.shape
		p = d.out(s, top, z)*SCALE
		e, f = np.gradient(p, axis=1), np.gradient(p, axis=0)
		n = unit(np.cross(f, e))
		n = n*np.sign((n*d.d).sum(-1, keepdims=True))
		at = np.arange(p.shape[0]*p.shape[1]).reshape(shape)
		q = np.stack((at[:-1, :-1], at[:-1, 1:], at[1:, :-1], at[1:, 1:]), axis=-1).reshape(-1, 4)
		faces = np.vstack((q[:, [0, 1, 2]], q[:, [2, 1, 3]]))
		uv = np.stack((u, t), axis=-1)
		# The cut edge is seen from the front, a little of the underside with it.
		rim = np.concatenate((at[:, 0], at[-1, 1:-1], at[::-1, -1]))
		edge = p.reshape(-1, 3)[rim]
		m = n.reshape(-1, 3)[rim]
		away = unit(np.gradient(edge, axis=0))
		away = unit(np.cross(away, m))
		away = away*np.sign((away*(edge-p.reshape(-1, 3).mean(0))).sum(-1, keepdims=True))
		low = edge-m*.33
		inner = low-m*.02-away*1.2
		k = p.shape[0]*p.shape[1]
		c = len(rim)
		ring = np.vstack((edge, low, low, inner))
		ring_n = np.vstack((unit(away+.25*m), unit(away-.25*m), -m, -m))
		b = np.arange(c-1)
		wall = [np.stack(x, axis=-1) for x in [(k+b, k+b+1, k+c+b), (k+b+1, k+c+b+1, k+c+b), (k+2*c+b, k+2*c+b+1, k+3*c+b), (k+2*c+b+1, k+3*c+b+1, k+3*c+b)]]
		points = np.vstack((p.reshape(-1, 3), ring))
		way = np.vstack((n.reshape(-1, 3), ring_n))
		sheet = np.vstack((uv.reshape(-1, 2), np.repeat(uv.reshape(-1, 2)[rim][None], 4, 0).reshape(-1, 2)*[1., 1.]-np.column_stack((np.zeros(4*c), np.repeat([2., 2., 2., 3.], c)))))
		faces = np.vstack([faces]+wall)
		cross = np.cross(points[faces[:, 1]]-points[faces[:, 0]], points[faces[:, 2]]-points[faces[:, 0]])
		back = (cross*way[faces].sum(1)).sum(1) < 0.
		faces[back] = faces[back][:, ::-1]
		out.append(dict(p=points, n=way, uv=sheet, f=faces, digit=np.full(len(points), i)))
	base, all_ = 0, []
	for o in out:
		o["f"] = o["f"]+base
		base += len(o["p"])
		all_.append(o)
	return {k: np.concatenate([o[k] for o in all_]) for k in all_[0]}


def bones(p, pose):
	"""A bent joint pushes the two heads of its bone against the skin of the
	back, and the skin between the knuckles of a fist sinks."""
	who, s, y, z = nearest(p)
	out = np.zeros((len(p), 3))
	strain = getattr(pose, "strain", None)
	for i, d in enumerate(DIGITS):
		m = np.flatnonzero((who == i) & (y > 0.) & (s > -16.))
		if not len(m): continue
		w = d.table(d.joints[1])[0]/9.95
		a = np.arctan2(z[m], y[m])*np.hypot(y[m], z[m])/w
		f = pose.thumb if i == 4 else pose.fingers[i]
		bell = lambda x: np.exp(-x*x)
		rise = np.zeros(len(m))
		if i < 4:
			u = (s[m]-d.joints[1])/w-.3
			rise += ramp(20., 78., f[3])*(1.05*bell((np.abs(a)-4.7)/2.6)+.25*bell(a/2.4))*bell(u/4.4)
			t = s[m]/w-1.
			rise += ramp(28., 80., f[0])*(1.2*bell(t/7.)*bell(z[m]/5.2)-.9*bell((t-1.)/8.)*bell((np.abs(z[m])-9.6)/3.))
			if strain: rise += (.4+.6*ramp(12., 34., f[0]))*1.7*bell(t/6.5)*bell(z[m]/4.8)
		u = (s[m]-d.joints[2])/w
		rise += ramp(16., 66., f[4])*.5*(bell((np.abs(a)-3.7)/2.4)+.55*bell(a/2.4))*bell(u/3.3)
		way = unit(y[m, None]*d.d+z[m, None]*d.b)
		out[m] = (rise*w*SCALE*ramp(0., 3.5, y[m]))[:, None]*way
	return out+strung(p, strain) if strain else out


# How far the cords of the four fingers stand out of the back of a hand that
# holds one of them stretched, in millimetres.
STRAIN = dict(tap=(2.4, .95, .9, .65))


def strung(p, pull):
	"""The cords on the back of the hand, the furrows between them, the hollows
	between the knuckles and the shafts of the fingers, leaner than their joints."""
	x, y, z = (p/SCALE).T
	bell = lambda x: np.exp(-x*x)
	off, tall = zip(*[hand.run_past(x, z, line, 0.) for line in hand.CORDS[:4]])
	rise = sum(k*np.minimum(t/.5, 1.)*(bell(r/2.2)-.36*bell((r-5.6)/2.6)) for r, t, k in zip(off, tall, pull))
	for a, b in zip(off, off[1:]): rise = rise-1.1*bell((a-b)/8.)*ramp(34., 58., x)*ramp(100., 84., x)
	for a, b in zip(DIGITS[:3], DIGITS[1:4]):
		q, way = p/SCALE-.5*(a.root+b.root), unit(a.a+b.a)
		rise = rise-2.1*bell((q@way-1.)/8.5)*bell(q@unit(np.cross(way, a.d+b.d))/3.7)
	out = (rise*ramp(1., 7., y)*(x < 112.)*SCALE)[:, None]*[0., 1., 0.]
	who, s, y, z = nearest(p)
	for i, d in enumerate(DIGITS[:4]):
		m = np.flatnonzero((who == i) & (s > 4.))
		a, b, c = d.joints[:3]+[0., 0., 0.]
		thin = bell((s[m]-.5*b)/(.27*b))+.7*bell((s[m]-.52*(b+c))/(.24*(c-b)))
		out[m] -= ((.75 if i == 0 else .5)*thin*ramp(4., 12., s[m])*SCALE)[:, None]*unit(y[m, None]*d.d+z[m, None]*d.b)
	return out


def pressing(p):
	"""The thumb seen from its side while it bears down on an edge. The end of its
	middle bone stands out at the joint, the bone behind it is slimmer than either
	end, and the flesh of the two pads meets in the folds underneath."""
	who, s, y, z = nearest(p)
	m = np.flatnonzero((who == 4) & (s > 34.))
	out = np.zeros((len(p), 3))
	if not len(m): return out
	d, s = DIGITS[4], s[m]
	a = np.abs(np.arctan2(z[m], y[m]))	# 0 at the nail, pi at the pad.
	bell = lambda x: np.exp(-x*x)
	back, side, front = np.clip(np.cos(a), 0., 1.), np.sin(a), np.clip(-np.cos(a), 0., 1.)
	rise = .42*bell((s-77.4)/6.4)*(bell((a-.70)/.50)+.62*bell(a/.36)+.62*bell((a-1.52)/.42))
	rise -= bell((s-62.)/8.5)*(.60*back+.95*side+.35*front)
	rise += .80*bell((s-91.)/5.6)*front+.60*bell((s-68.)/5.)*front
	# Pressed flesh wells up beside the nail and behind its root.
	rise += .55*bell((a-1.26)/.20)*ramp(91., 95., s)*ramp(107., 102., s)+.30*bell((s-90.6)/1.3)*ramp(1.35, .9, a)
	# The folds run together towards the axis of the joint.
	near = ramp(1.2, 1.9, a)
	fan = .42+.58*front
	for at, deep, wide in ((0., 1.5, 1.75), (-4.9, .55, 1.5), (4.4, .45, 1.5)):
		rise -= deep*near*bell((s-79.1-at*fan)/wide)
	rise -= .9*ramp(1.5, 2.2, a)*bell((s-47.5)/2.6)
	way = unit(y[m, None]*d.d+z[m, None]*d.b)
	out[m] = (rise*SCALE*ramp(0., 3.5, np.hypot(y[m], z[m])))[:, None]*way
	return out


def lined(p, loose):
	"""Its folds underneath deepen, those over the joint are not drawn quite flat."""
	who, s, y, z = nearest(p)
	a = np.abs(np.arctan2(z, y))
	here = (who == 4)*np.exp(-((s-79.)/6.)**2)
	return np.maximum(loose, here*(2.*ramp(1.05, 1.75, a)+.95*ramp(1.35, .95, a)))


def flowing(p, n, start, faces, reach=5., keep=.12):
	"""The ball of the thumb runs into the heel of the hand. Swung far over the
	palm it would stand out over the heel like a thing plugged in, so the skin
	takes the evenest way from one to the other and keeps a trace of the fold."""
	x, y, z = start.T
	w = ramp(4., 14., x)*ramp(56., 42., x)*ramp(-8., -15., y)*ramp(-47., -37., z)*ramp(6., -4., z)
	l = stiffness(faces, len(p))
	hold = 40.*(1.-w)**3+.0015
	q = splu(((l.T@l)*reach**4+diags(hold)).tocsc())
	even = np.column_stack([q.solve(hold*p[:, i]) for i in range(3)])
	w = w[:, None]
	p = p+(1.-keep)*np.minimum(1.6*w, 1.)*(even-p)
	return p, unit(n+np.minimum(2.*w, 1.)*(normals(p, faces)-n))


def carried(rest_p, rest_n, pose, arm, part=None, bony=True, form=None):
	"""Points and normals after the pose, by the lean of two short steps on the skin."""
	u, v = along_skin(rest_n)
	h = .04

	def shift(q):
		s = Skin(q)
		if part is not None: s.part = part
		if bony: s.p = s.p+bones(q, pose)/SCALE
		if form is not None: s.p = s.p+form(q)/SCALE
		return at_wrist(s.bend(pose), q, pose, arm)
	p = shift(rest_p)
	a, b = shift(rest_p+h*u)-p, shift(rest_p+h*v)-p
	return p, unit(np.cross(a, b)), np.linalg.norm(a, axis=1)/h, np.linalg.norm(b, axis=1)/h, u, v


def at_wrist(p, q, pose, arm):
	"""Turn what lies in the sleeve the way the sleeve goes."""
	joint = pose.basis@(holds.CUFF)+pose.origin
	way, to = -pose.basis[:, 0], unit(np.array(arm, float))
	axis = np.cross(way, to)
	angle = np.arcsin(np.clip(np.linalg.norm(axis), 0., 1.))
	if angle < 1e-4: return p
	w = ramp(16., -14., q[:, 0])
	return np.einsum('nij,nj->ni', turn(unit(axis), angle*w), p-joint)+joint


def turned_over(p, n, f, lean=.12):
	area = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
	way = n[f].mean(1)
	return (area*way).sum(1) <= lean*np.linalg.norm(area, axis=1)*np.linalg.norm(way, axis=1)


def unfold(p, n, f, solid=None, rounds=60):
	"""Where skin meets skin a push can turn a face over. Even those places out."""
	m = stiffness(f, len(p))+identity(len(p))
	p = p.copy()
	for _ in range(rounds):
		bad = turned_over(p, n, f)
		if not bad.any(): break
		w = np.zeros(len(p))
		w[f[bad].ravel()] = 1.
		w = np.minimum(w+.5*(m@w), 1.)
		p += (.55*w)[:, None]*(m@p-p)
		if solid is not None:
			at = np.flatnonzero((w > 0.) & (solid(p) < 0.))
			if len(at): p[at] -= solid(p[at])[:, None]*slope(solid, p[at])
	return p


def rays(v, f, extra=()):
	from embreex import rtcore_scene as scene
	from embreex.mesh_construction import TriangleMesh
	s = scene.EmbreeScene()
	TriangleMesh(s, v.astype('f')[f])
	for a, b in extra: TriangleMesh(s, np.asarray(a, 'f')[b])
	return s


def openness(p, n, f, extra, seen_p, seen_n, solid=None, count=96, far=90.):
	"""How much of the room each point sees past the hand and what it holds."""
	s = rays(p, f, extra)
	rng = np.random.default_rng(11)
	free = np.zeros(len(seen_p))
	for _ in range(count):
		d = unit(seen_n+unit(rng.normal(size=seen_p.shape))*.999)
		hit = s.run((seen_p+seen_n*.25+d*.05).astype('f'), d.astype('f'), query='DISTANCE')
		free += np.clip(hit/far, 0., 1.)**.6
	# Skin that lies on something sees nothing.
	if solid is not None: free *= ramp(.05, .9, solid(seen_p+seen_n*.3))
	return free/count


def past_horn(p, n, f, extra, horn, solid=None):
	"""The same for the skin itself. Half of the light comes through a nail, so
	the groove under its free edge is dim and not black."""
	see = openness(p, n, f, extra+horn, p, n, solid)
	near = cKDTree(np.vstack([a for a, _ in horn])).query(p)[0] < 2.4
	see[near] = np.maximum(see[near], .5*openness(p, n, f, extra, p[near], n[near], solid))
	return see


def light_behind(p, n, f, extra, seen_p, seen_n, count=64):
	"""What passes the flesh behind each point, if there is air beyond it."""
	flesh, all_ = rays(p, f), rays(p, f, extra)
	rng = np.random.default_rng(12)
	total = np.zeros(len(seen_p))
	for _ in range(count):
		d = unit(-seen_n+unit(rng.normal(size=seen_p.shape))*.75)
		start = seen_p-seen_n*.12
		thick = flesh.run(start.astype('f'), d.astype('f'), query='DISTANCE')
		out = start+d*(np.minimum(thick, 60.)+.3)[:, None]
		beyond = all_.run(out.astype('f'), d.astype('f'), query='DISTANCE')
		total += np.exp(-np.minimum(thick, 60.)/4.2)*np.clip(beyond/60., .05, 1.)
	return total/count


def flex(p, share, angles, pivots, hinges, back=False):
	"""skin_flex() of skin_joints.gdshaderinc, or the way back."""
	who = np.round(share[:, 3]).astype(int)
	for k in ((0, 1, 2) if back else (2, 1, 0)):
		a = (share[:, k]*angles[who, k]*(-1. if back else 1.))[:, None]
		c, h = pivots[who*3+k], hinges[who*3+k]
		q = p-c
		p = c+q*np.cos(a)+np.cross(h, q)*np.sin(a)+h*(h*q).sum(1, keepdims=True)*(1.-np.cos(a))
	return p


def packed(n):
	"""A direction in one number: two of eleven bits on the faces of an octahedron."""
	n = n/np.abs(n).sum(1, keepdims=True)
	low = n[:, 2] < 0.
	q = n[:, :2].copy()
	q[low] = (1.-np.abs(n[low][:, 1::-1]))*np.where(n[low][:, :2] < 0., -1., 1.)
	q = np.clip(np.round((q*.5+.5)*2047.), 0, 2047)
	return q[:, 0]*2048.+q[:, 1]


def opened(name, rest_p, rest_n, closed, share, pose, arm, part=None):
	"""The hand on its way to the handset, before anything has pressed it: what
	to add to the closed one before its joints open, its normals, and the points."""
	wide = type(pose)(pose.fingers, pose.thumb, pose.cup, pose.basis, pose.origin)
	wide.fingers[:, [0, 3, 4]] -= np.degrees(OPEN[:4])
	pivots, hinges, _ = joints(name)
	pivots = pivots*1000.*(PENCIL_SCALE if name == "pencil" else 1.)
	p, n, _, _, _, _ = carried(rest_p, rest_n, wide, arm, part)
	# The root of the thumb swings another way than a pose can say. The skin
	# between it and the first finger follows both.
	s = Skin(rest_p)
	swing = np.column_stack([np.asarray(w)*s.thumb for w in s.joint[4]]+[np.full(len(p), 4.)])
	q = flex(p, swing, -OPEN, pivots, hinges)
	n = unit(flex(p+n, swing, -OPEN, pivots, hinges)-q)
	k = flex(q, share, -OPEN, pivots, hinges, True)
	way = unit(flex(q+n, share, -OPEN, pivots, hinges, True)-k)
	return k-closed, way, q, n


def held(name):
	from skin_fit import mould_mesh
	if name == "red": return [mould_mesh(1., -.45)]
	if name == "beige": return [mould_mesh(.785, -.45)]
	if name in ("point", "pencil"):
		q = np.array([[-90., 0., -140.], [250., 0., -140.], [250., 0., 140.], [-90., 0., 140.]])
		out = [(q, np.array([[0, 2, 1], [0, 3, 2]]))] if name == "pencil" else []
		if name == "pencil":
			a = np.linspace(0., 2.*np.pi, 25)[:-1]
			u = unit(np.cross(holds.PENCIL, [.3, 1., .2]))
			w = np.cross(holds.PENCIL, u)
			ring = holds.BARREL*(np.cos(a)[:, None]*u+np.sin(a)[:, None]*w)
			i, j = np.arange(24), (np.arange(24)+1) % 24
			out.append((np.vstack((holds.PENCIL*12.+ring, holds.PENCIL*157.+ring)), np.vstack((np.stack((i, i+24, j), 1), np.stack((j, i+24, j+24), 1)))))
		return out
	return []


def make(name):
	r = rest()
	p0, f, n0 = r["p"], r["f"], r["n"]
	flesh = Flesh(f, len(p0))
	pose = holds.load(name)
	pose.strain = STRAIN.get(name)
	hold = holds.HOLDS[name]()
	arm = holds.SLEEVE[name][1]
	part = webbing(p0, f)
	form = pressing if name == "pinch" else None
	p, n, su, sv, u, v = carried(p0, n0, pose, arm, part, form=form)
	if name == "pinch": p, n = flowing(p, n, p0, f)
	before, even = normals(p, f), p.copy()
	hard = by_nails(p0) if hold.firm else np.zeros(len(p0))
	if name == "pencil": p = eased(p, p0, f)
	if name == "tap": p = eased(p, p0, f, 60, 26., 0.)
	p = part_ways(p, p0, f, flesh, hard)
	if hold.solid is not None: p = yield_to(p, n, flesh, hold.solid, hard)
	p = unfold(p, n, f, hold.solid)
	# What the contacts changed, added to the exact normals of the pose.
	change = normals(p, f)-before
	m = stiffness(f, len(p))+identity(len(p))
	change = .35*change+.65*(m@change)
	n = unit(n+change)
	for k in range(40):
		bad = turned_over(p, n, f, .02)
		if not bad.any(): break
		at = np.unique(f[bad])
		if k > 11: at = np.unique(f[np.isin(f, at).any(1)])
		if k%2: p[at] += .5*(m@p-p)[at]
		n[at] = normals(p, f)[at]
	else:
		print(name, "/", int(bad.sum()), "faces still lie against their normals")
	plates = nails()
	np_, nn, _, _, _, _ = carried(plates["p"], plates["n"], pose, arm, form=form)
	np_, nn = bedded(np_, nn, plates["digit"], p0, even, p)
	# Skin taken lengthwise over a bent joint loses its folds, pressed skin gains.
	way = lengthwise(p0)
	stretch = np.sqrt((su*(u*way).sum(1))**2+(sv*(v*way).sum(1))**2)
	loose = np.clip(1.-np.where(stretch > 1., 2.1, 1.05)*(stretch-1.), 0., 1.6)
	if name == "pinch": loose = lined(p0, loose)
	extra = held(name)
	s, k = Skin(p0), Skin(plates["p"])
	s.part = part
	share, share_n = shares(s), shares(k)
	horn = [(np_, plates["f"])]
	see = past_horn(p, n, f, extra, horn, hold.solid)
	thin = light_behind(p, n, f, extra+horn, p, n)
	see_n = openness(p, n, f, extra, np_+nn*.5, nn)
	out = dict(p=p, n=n, f=f, see=see, thin=thin, loose=loose, share=share, at=r["at"], uv=r["uv"], t=r["t"], rest=p0,
		nail=dict(p=np_, n=nn, uv=plates["uv"], f=plates["f"], see=see_n, share=share_n, digit=plates["digit"]))
	# The hand on the wheel lets go in sight. Then nothing lies on its fingers.
	if name == "pinch": out["wide"] = past_horn(p, n, f, extra, horn)
	if name in ("red", "beige"):
		give, way, q, m = opened(name, p0, n0, p, share, pose, arm, part)
		give_n, way_n, qn, mn = opened(name, plates["p"], plates["n"], np_, share_n, pose, arm)
		plates_open = [(qn, plates["f"])]
		out["give"] = np.column_stack((give*.001, packed(way)))
		out["wide"] = past_horn(q, m, f, [], plates_open)
		out["nail"]["give"] = np.column_stack((give_n*.001, packed(way_n)))
		out["nail"]["wide"] = openness(q, m, f, [], qn+mn*.5, mn)
		np.savez(CACHE/(name+"_open.npz"), p=q, n=m, f=f, see=out["wide"], nail_p=qn, nail_n=mn, nail_f=plates["f"], give=give)
		print(name, "opens / skin given back up to %.2f mm, typically %.2f" % (np.linalg.norm(give, axis=1).max(), np.percentile(np.linalg.norm(give, axis=1), 90)))
	return out


def bedded(q, m, digit, p, before, after):
	"""A nail goes where the skin under it is pushed."""
	who, s, y, z = nearest(p)
	q, m = q.copy(), m.copy()
	for i, d in enumerate(DIGITS):
		start, long, wide, _ = d.nail
		bed = (who == i) & (y > 0.) & (np.abs(z) < .5*wide+1.) & (s > start-1.) & (s < start+long)
		a, b = before[bed], after[bed]
		u, _, v = np.linalg.svd((a-a.mean(0)).T@(b-b.mean(0)))
		turned = (u@np.diag([1., 1., np.linalg.det(u@v)])@v).T
		at = digit == i
		q[at] = (q[at]-a.mean(0))@turned.T+b.mean(0)
		m[at] = m[at]@turned.T
	return q, m


def lengthwise(p):
	"""Along the nearest digit, or along the hand."""
	who, s, y, z = nearest(p)
	a = np.stack([d.a for d in DIGITS])[who]
	return unit(np.where((s > -12.)[:, None], a, [[1., 0., 0.]]))


def shares(s):
	who = np.where(s.thumb > .5, 4, np.argmax(s.part, axis=1))
	own = np.where(who == 4, s.thumb, np.take_along_axis(s.part, np.minimum(who, 3)[:, None], 1)[:, 0]*(1.-s.thumb))
	w = np.stack([np.stack(j, axis=-1) for j in s.joint], axis=1)[np.arange(len(who)), who]
	return np.column_stack((w[:, 0]*own, w[:, 1]*own, w[:, 2]*own, who))


def joints(name):
	"""Where the joints lie in a pose, about which lines they bend and where the digits end, in metres."""
	pose, arm = holds.load(name), holds.SLEEVE[name][1]
	size = .001/(PENCIL_SCALE if name == "pencil" else 1.)

	def carry(p, i, upto):
		"""A point of digit i after the joints below number upto have turned."""
		q = Skin(np.array([p])*SCALE)
		q.part[:] = 0.
		q.part[:, min(i, 3)] = 1.
		q.thumb[:] = float(i == 4)
		w = [np.ones(1) if k < upto else np.zeros(1) for k in range(3)]
		q.joint = [tuple(w)]*5
		return at_wrist(q.bend(pose), np.array([p])*SCALE, pose, arm)[0]
	pivots, hinges = [], []
	tips = np.array([carry(d.out(d.joints[2]+12., 0., 0.), i, 3) for i, d in enumerate(DIGITS)])
	for i, d in enumerate(DIGITS):
		for k in range(3):
			a = carry(d.pivot(k), i, k)
			b = unit(carry(d.pivot(k)-d.b*5., i, k)-a)
			if i == 4 and k == 0:
				# The root of the thumb swings it away from the fingers.
				away = unit(tips[4]-tips[:2].mean(0))
				b = unit(np.cross(away, unit(tips[4]-a)))
				b = b if np.cross(b, tips[4]-a)@away < 0. else -b
			pivots.append(a*size)
			hinges.append(b)
	# The middle of the rounding at the end, as deep as test_hand_shade.py takes the rods.
	ends = np.array([carry(d.out(d.length-(9.7 if i == 4 else 7.8), 0., 0.), i, 3) for i, d in enumerate(DIGITS)])
	return np.array(pivots), np.array(hinges), ends*size


def write_joints():
	line = lambda q: ",\n\t\t".join("Vector3(%s)" % ",".join("%.6g" % round(float(c), 6) for c in v) for v in q)
	text = "## The joints of the operator's hand in the poses it was modelled in, three to a\n## digit, and the ends of the digits, thumb last. Written by tools/desk/skin_build.py.\n"
	found = {k: joints(k) for k in holds.HOLDS}
	for i, name in enumerate(("PIVOTS", "HINGES", "TIPS")):
		text += "const %s := {\n" % name+",\n".join('\t"%s": [%s]' % (k, line(v[i])) for k, v in found.items())+"}\n"
	(OUT/"skin_joints.gd").write_text(text)


def byte(a):
	return np.uint8(np.clip(np.round(np.asarray(a)*255.), 0, 255))


def surface(q, unit_size):
	at, uv, t = q["at"], q["uv"], q["t"]
	p, n = q["p"][at], q["n"][at]
	sheet = np.column_stack((uv[:, 0], 1.-uv[:, 1]))
	tan = tangents(p, n, sheet*[1., -1.], t)
	color = np.column_stack((byte(q["see"][at]), byte(q["loose"][at]*.5), byte(q["thin"][at]), byte(q.get("wide", q["see"])[at])))
	palm = {"POSITION": p*unit_size, "NORMAL": n, "TANGENT": tan, "COLOR_0": color, "TEXCOORD_0": sheet,
		"TEXCOORD_2": q["share"][at][:, :2], "TEXCOORD_3": q["share"][at][:, 2:], "faces": t}
	if "give" in q: palm.update(TEXCOORD_4=q["give"][at][:, :2], TEXCOORD_5=q["give"][at][:, 2:])
	k = q["nail"]
	tan = tangents(k["p"], k["n"], k["uv"]*[1., -1.], k["f"])
	color = np.column_stack((byte(k["see"]), byte((k["digit"]+.5)/5.), np.full(len(k["p"]), 90, np.uint8), byte(k.get("wide", k["see"]))))
	nail = {"POSITION": k["p"]*unit_size, "NORMAL": k["n"], "TANGENT": tan, "COLOR_0": color, "TEXCOORD_0": k["uv"],
		"TEXCOORD_2": k["share"][:, :2], "TEXCOORD_3": k["share"][:, 2:], "faces": k["f"]}
	if "give" in k: nail.update(TEXCOORD_4=k["give"][:, :2], TEXCOORD_5=k["give"][:, 2:])
	return {"Palm": palm, "Nail": nail}


FILES = dict(red=("grip.glb", "grip.glb"), beige=("tuning.glb", "skin_beige.glb"), fist=("tuning.glb", "skin_fist.glb"),
	point=("press.glb", "press.glb"), tap=("press.glb", "skin_tap.glb"), pinch=("tuning.glb", "tuning.glb"), pencil=("pencil/writing.glb", "pencil/writing.glb"))


def write(name):
	q = make(name)
	size = .001/(PENCIL_SCALE if name == "pencil" else 1.)
	np.savez(CACHE/(name+".npz"), p=q["p"], n=q["n"], f=q["f"], see=q["see"], thin=q["thin"], loose=q["loose"], nail_p=q["nail"]["p"], nail_n=q["nail"]["n"], nail_f=q["nail"]["f"], nail_uv=q["nail"]["uv"])
	source, target = FILES[name]
	skin_glb.exchange(OUT/source, OUT/target, surface(q, size))
	print(name, "/", len(q["at"]), "points /", len(q["t"])+len(q["nail"]["f"]), "triangles / open %.2f / loose %.2f-%.2f" % (q["see"].mean(), q["loose"].min(), q["loose"].max()), end="")
	try: print(" / sleeve", sum(len(s["faces"]) for s in skin_glb.surfaces(OUT/target, "Sleeve").values()))
	except StopIteration: print()


if __name__ == "__main__":
	for name in sys.argv[1:] or list(FILES): write(name)
	write_joints()
