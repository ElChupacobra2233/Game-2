"""The hand closed round the things that are carried: the flashlight, the crooked iron,
the kitchen knife and the fire axe.

    python tools/things/model.py torch bar hook knife axe    the things and their sheets
    python tools/things/grasp.py torch bar knife axe         find the angles of the joints
    python tools/things/hold.py build torch bar knife axe    press the skin on the thing and light both
    python tools/things/hold.py turned                       the iron as it is carried, turned in the fist
    python tools/things/export.py torch hook knife axe       the things as .glb, with the shade of the hand
    python tools/things/view.py out.png            both arms as the eye has them, in grey
    python tools/things/test_hold.py               against the grip on the red receiver

Everything is a right hand in millimetres. The left one is its mirror image. The axis of a
thing is x with the head at -x, on the side of the first finger. The back of the hand looks
to +y and the forearm leaves at +z. Where both arms lie before the eye, and whether a thing
is turned round in the fist, slid or spun, stands in START of scene/work.gd: see lies().
"""
import json, re, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"desk"))	# The operator's hand is made there.
import skin_poses as holds
from skin_hand import unit
from skin_model import rest
from skin_pose import Pose

ROOT = Path(__file__).resolve().parents[2]
KEPT = Path(__file__).with_name("grasp.json")
BUILT = ROOT/"build"/"things"


def round_(r):
	return lambda p: np.hypot(p[..., 1], p[..., 2])-r


def hexagon(half, edge=1.1, roll=0.):
	"""half: from the axis to a flat side. edge: how round the arrises are."""
	c, s = np.cos(roll), np.sin(roll)
	k = np.array([-.866025404, .5, .577350269])

	def solid(p):
		y, z = np.abs(p[..., 1]*c-p[..., 2]*s), np.abs(p[..., 1]*s+p[..., 2]*c)
		r = half-edge
		t = 2.*np.minimum(k[0]*y+k[1]*z, 0.)
		y, z = y-t*k[0], z-t*k[1]
		y = y-np.clip(y, -k[2]*r, k[2]*r)
		z = z-r
		return np.hypot(y, z)*np.where(z < 0., -1., 1.)-edge
	return solid


def oval(thick, tall, n=2.4):
	"""A handle whose flat sides lie to the palm and to the finger tips."""
	def solid(p):
		y, z = p[..., 1], p[..., 2]
		q = (np.abs(y/thick)**n+np.abs(z/tall)**n+1e-12)**(1./n)
		return np.hypot(y, z)*(1.-1./np.maximum(q, 1e-3))
	return solid


def palm(x, z):
	"""A point on the skin of the palm."""
	r = palm.rest = getattr(palm, "rest", None) or rest()
	p, n = r["p"].astype(float), r["n"]
	at = np.flatnonzero(n[:, 1] < -.55)
	return p[at[np.argmin(np.hypot(p[at, 0]-x, p[at, 2]-z))]]


# What the hand feels of each thing, as a distance.
SOLIDS = dict(torch=round_(19.8), bar=hexagon(9.5, roll=np.pi/6.), knife=oval(8.6, 13.2), axe=oval(11.5, 17.))


def load(name):
	"""The angles that grasp.py has found."""
	k = json.loads(KEPT.read_text())[name]
	x = np.array(k["x"])
	return Pose(x[:20].reshape(4, 5), x[20:25], x[25], np.array(k["frame"]), x[29:32])


def frame(name):
	"""Where the cuff sits and how the forearm lies: the wrist is straight. The rows of the
	second are the axes of the sleeve in the space of the thing, z towards the elbow."""
	pose = load(name)
	z = -pose.basis[:, 0]
	y = pose.basis[:, 1]
	return pose.basis@holds.CUFF+pose.origin, np.stack((np.cross(y, z), y, z))


def start():
	"""The settings of scene/work.gd: where both arms lie in the picture that was chosen."""
	said = re.search(r"const START := (\{.*?\})\n", (Path(__file__).with_name("scene")/"work.gd").read_text(), re.S).group(1)
	# There .5 and 5. are numbers, here they have to be 0.5 and 5.0.
	return json.loads(re.sub(r"(?<![\w.])(-?)\.(?=\d)", r"\g<1>0.", re.sub(r"(?<=\d)\.(?!\d)", ".0", said)))


def lies(name, s=None):
	"""How a thing lies in the fist, a turn and a place in millimetres. NAME_over: turned round,
	its head leaves on the side of the little finger. NAME_slide: how far the hand sits towards
	the head, in metres. NAME_spin: turned about its own axis, in degrees."""
	s = s or start()
	over, slide, a = s.get(name+"_over", False), s.get(name+"_slide", 0.), np.radians(s.get(name+"_spin", 0.))
	c, k = np.cos(a), np.sin(a)
	r = np.array([[1., 0., 0.], [0., c, -k], [0., k, c]])
	if over: r = np.diag([-1., -1., 1.])@r
	return r, np.array([-slide if over else slide, 0., 0.])*1000.


def fitted(name):
	"""The thing in the space of the fist."""
	m, (r, t) = dict(np.load(BUILT/(name+".npz"))), lies(name)
	m["p"], m["n"] = m["p"]@r.T+t, m["n"]@r.T
	return m


def placed(s, name, side):
	"""Thing and hand before the eye, a turn and a place in metres for each. at is the middle
	of the thing and stays that, whatever the hand does."""
	at = np.array(s[name+"_at"], float)
	head = unit(np.array(s[name+"_to"], float)-at if name+"_to" in s else np.array(s[name+"_head"], float))
	grip, elbow = -head if s.get(name+"_over") else head, np.array(s[name+"_elbow"], float)
	out, a = unit(elbow-grip*(elbow@grip)), np.radians(s.get(name+"_roll", 0.))
	out = np.cos(a)*out-np.sin(a)*side*np.cross(grip, out)
	x = -grip*side
	hand = np.stack((x, np.cross(out, x), out), 1)@np.diag([side, 1., 1.])
	return (hand@lies(name, s)[0], at), (hand, at+head*s.get(name+"_slide", 0.))


def told(name):
	"""What was baked, for whoever compares it with what is asked for."""
	s = start()
	return dict(over=bool(s.get(name+"_over", False)), **{k: float(s.get(name+"_"+k, 0.)) for k in ("slide", "spin", "back")})


def held_where(q, m):
	"""The solver takes the flashlight for an even round bar. Its switch, its rings and its cap
	are not: from where to where it is held, and how deep the skin is in what is really there."""
	x, r, a = m["p"][:, 0], np.hypot(m["p"][:, 1], m["p"][:, 2]), np.arctan2(m["p"][:, 2], m["p"][:, 1])
	wide = np.zeros((int(np.ptp(x))+2, 24))
	low = x.min()
	for i in range(-2, 3):
		for k in range(-1, 2):
			np.maximum.at(wide, (np.clip(np.int64(x-low)+i, 0, len(wide)-1), (np.int64((a+np.pi)/np.pi*12.)+k) % 24), r)
	i, k = np.int64(np.floor(q[:, 0]-low)), np.int64((np.arctan2(q[:, 2], q[:, 1])+np.pi)/np.pi*12.) % 24
	there = (i >= 0) & (i < len(wide))
	deep = np.where(there, np.hypot(q[:, 1], q[:, 2])-wide[np.clip(i, 0, len(wide)-1), k], 99.)
	on = deep < .8
	return q[on, 0].min(), q[on, 0].max(), deep.min()


# How the web between thumb and first finger lies on a thick handle: its radius (of an oval one the
# mean, only for the distances round it), and where along and round it that begins, is full, is full
# to the end, and has faded out. reach: how far round the handle the skin is looked for that comes
# to lie on it.
WEB = dict(torch=dict(radius=19.8, along=(-56., -44., -22., -6.), round_=(-78., -52., 30., 58.)),
	axe=dict(radius=14., along=(-54., -42., -25., -9.), round_=(-25., 5., 92., 120.), reach=128.))
# The hollow of the palm behind a thick handle: its flesh gives, and comes a part of the way.
PALM = dict(axe=dict(radius=14., along=(-34., -16., 8., 24.), round_=(-30., 5., 100., 135.), reach=150., share=.5, fall=26.))
FINISHED = ("torch", "bar", "knife", "axe")
# Whose digits leave each other by the nearest skin, see parted(). The flashlight and the bar were
# made before it and accepted as they are.
PARTED = ("axe",)


def in_sleeve(p, name, gap=11., lip=2.):
	"""What the cuff leaves of the room for the skin at its mouth and behind it. Without
	this the wrist is lit to the very edge of the cloth and looks sawn off."""
	cuff, sleeve = frame(name)
	arm = "hook" if name == "bar" else name
	slipped = -1000.*start().get(arm+"_back", 0.)	# Towards the hand, as work.gd places it.
	deep = (p-cuff)@sleeve[2]-lip+slipped
	return np.clip(.5*(1.-deep/np.hypot(deep, gap)), .02, 1.)


def sinews(p0, n0):
	"""How far a hand that holds something heavy raises the skin of its back over the
	tendons, and lets it sink between the knuckles. Millimetres, for the hand at rest."""
	from skin_hand import DIGITS, SCALE, ramp
	q = p0/SCALE
	h = np.zeros(len(q))
	heads = np.array([d.pivot(0) for d in DIGITS[:4]])
	for k, (a, tall) in enumerate(zip(heads, (1.15, 1.25, 1.1, .85))):
		b = np.array([13., 0., a[2]*.30])
		way = np.array([b[0]-a[0], b[2]-a[2]])
		long = np.hypot(*way)
		way /= long
		x, z = q[:, 0]-a[0], q[:, 2]-a[2]
		s, across = x*way[0]+z*way[1], z*way[0]-x*way[1]
		wide = 2.1+1.1*ramp(24., 4., s)
		h += tall*np.exp(-(across/wide)**2)*ramp(1., 9., s)*ramp(long, long-22., s)
	for a, b in zip(heads[:-1], heads[1:]):
		m = .5*(a+b)-np.array([3., 0., 0.])
		h -= .95*np.exp(-((q[:, 0]-m[0])/8.5)**2-((q[:, 2]-m[2])/3.4)**2)
	h *= ramp(.25, .7, n0[:, 1])
	d = DIGITS[4]	# The long tendon of the thumb, and its middle joint.
	s, y, z = d.local(q)
	_, p, _, _ = d.joints
	on = ramp(.0, .55, n0@d.d)*ramp(2., 6., y)
	h += on*(1.9*np.exp(-(z/2.8)**2)*ramp(-8., 8., s)*ramp(p-3., p-14., s)+1.9*np.exp(-(z/6.)**2-((s-p)/6.5)**2))
	h -= on*(.9*np.exp(-((z-7.)/3.2)**2-((s-6.)/14.)**2)+.9*np.exp(-((z+7.)/3.2)**2-((s-6.)/14.)**2))	# The hollows on both sides of it.
	return h


def draped(p, n, solid, radius, along, round_, reach=100., share=1., fall=46.):
	"""The web between the thumb and the first finger lies on a thick handle, one does not
	look through under it. How far each point goes down, for a handle along x."""
	from scipy.spatial import cKDTree
	from skin_hand import ramp
	r = np.hypot(p[:, 1], p[:, 2])
	out = np.stack((np.zeros(len(p)), p[:, 1]/r, p[:, 2]/r), 1)
	a = np.degrees(np.arctan2(p[:, 2], p[:, 1]))
	gap = solid(p)
	at = np.stack((p[:, 0], np.radians(a)*radius), 1)
	under = np.flatnonzero(((n*out).sum(1) < -.35) & (gap < 16.) & (np.abs(a) < reach))
	d, k = cKDTree(at[under]).query(at, k=24)
	w = np.exp(-(d/3.2)**2)+1e-6
	g = (w*np.maximum(gap[under][k]-.15, 0.)).sum(1)/w.sum(1)
	g *= ramp(along[0], along[1], p[:, 0])*ramp(along[3], along[2], p[:, 0])*ramp(round_[0], round_[1], a)*ramp(round_[3], round_[2], a)
	# What is nearer to the metal than its neighbours stops there.
	return -out*np.minimum(share*g*ramp(fall, 6., gap), np.maximum(gap, 0.))[:, None]


def parted(p, start, faces, flesh, hard, rounds=3):
	"""skin_build.part_ways for digits that lie close side by side: every point leaves the
	other digit through the nearest skin. That one takes the farthest, and where the end of
	the little finger touches its neighbour it folded the side of the one over the other."""
	from scipy.spatial import cKDTree
	from skin_pose import normals
	size, was = len(p), p
	for _ in range(rounds):
		n = normals(p, faces)
		near = cKDTree(p).query_ball_point(p, 5.5)
		i = np.repeat(np.arange(size), [len(a) for a in near])
		j = np.concatenate([np.array(a, int) for a in near])
		far = np.linalg.norm(start[i]-start[j], axis=1) > 13.
		i, j = i[far], j[far]
		if not len(i): break
		gap = np.linalg.norm(p[i]-p[j], axis=1)
		least = np.full(size, np.inf)
		np.minimum.at(least, i, gap)
		at = gap < least[i]+.9
		i, j, w = i[at], j[at], 1./(gap[at]+.25)**2
		mean = lambda a: np.bincount(i, w*a, size)/np.maximum(np.bincount(i, w, size), 1e-12)
		way = np.stack([mean(n[j, k]) for k in range(3)], 1)
		way /= np.maximum(np.linalg.norm(way, axis=1), 1e-9)[:, None]
		deep = np.where(np.isfinite(least), .12-mean(((p[i]-p[j])*n[j]).sum(1)), 0.)
		held = (deep > 0.) & ((n*way).sum(1) < .2)
		if not held.any(): break
		push = way*(np.where(held, deep, 0.)*(.55+.45*mean(hard[j]))*(1.-hard))[:, None]
		p = p+flesh.give(push, held | (hard > .95))
	return mended(p, start, faces, np.linalg.norm(p-was, axis=1))


def mended(p, start, faces, moved, reach=4.):
	"""Between the roots of the fingers of a closed fist there is more skin than room, and
	what the joints and parted() push about there lies in crumpled folds. It takes the evenest
	way from one finger to the next instead."""
	from scipy.sparse import diags, identity
	from scipy.sparse.linalg import splu
	from skin_hand import ramp
	from skin_lean import nearest
	from skin_pose import normals, stiffness
	who, s, y, z = nearest(start)
	a, some = np.degrees(np.arctan2(z, y)), who < 4
	w = some*ramp(-14., -8., s)*ramp(30., 24., s)*ramp(.5, 1.4, moved)
	web = ramp(7., 12., s)*ramp(28., 22., s)	# The web itself, on the flank towards the next finger and on that towards the last.
	for side, last in ((a, who < 3), (-a, (who > 0) & some)): w = np.maximum(w, last*web*ramp(45., 75., side)*ramp(178., 160., side))
	own = lambda q: unit(np.cross(q[faces[:, 1]]-q[faces[:, 0]], q[faces[:, 2]]-q[faces[:, 0]]))
	def bent(q):	# How far the faces round a point lean away from its normal.
		out = np.ones(len(q)); np.minimum.at(out, faces.ravel(), (own(q)[:, None]*normals(q, faces)[faces]).sum(2).ravel()); return 1.-out
	w = np.maximum(w, some*ramp(-4., 2., s)*ramp(34., 28., s)*ramp(.04, .12, bent(p)-bent(start)))
	l = stiffness(faces, len(p))
	m = l+identity(len(p))
	for _ in range(6): w = np.maximum(w, np.minimum(1.25*(m@w), 1.))*some*ramp(38., 30., s)	# And a little around it.
	hold = 40.*(1.-w)**3+.004
	q = splu(((l.T@l)*reach**4+diags(hold)).tocsc())
	even = np.column_stack([q.solve(hold*p[:, i]) for i in range(3)])
	return p+np.minimum(1.6*w, 1.)[:, None]*(even-p)


def touched(p, n, start, solid, wide=3.2, over=10.):
	"""Where skin lies on the thing or against other skin no light comes in from the side
	either: a soft dark line of two or three millimetres, and round it a shade as broad as what
	lies there is thick. The rays of openness() end on the points of a mesh that is as coarse as
	that line, and miss it. wide: how broad the line is, over: how broad the shade."""
	from scipy.spatial import cKDTree
	from skin_hand import ramp
	gap = solid(p)
	out = (.38+.62*ramp(0., wide, gap))*(.70+.30*ramp(1., over+1., gap))
	near = cKDTree(p).query_ball_point(p, over)
	i = np.repeat(np.arange(len(p)), [len(a) for a in near])
	j = np.concatenate([np.array(a, int) for a in near])
	other = np.linalg.norm(start[i]-start[j], axis=1) > 13.
	i, j = i[other], j[other]
	way = p[j]-p[i]
	far = np.maximum(np.linalg.norm(way, axis=1), 1e-3)
	least, above = np.full(len(p), wide), np.zeros(len(p))
	facing = (n[i]*n[j]).sum(1) < .1
	np.minimum.at(least, i[facing], far[facing])
	np.maximum.at(above, i, ramp(over, 1.5, far)*ramp(.10, .60, (way*n[i]).sum(1)/far))
	return out*(.42+.58*ramp(.2, wide, least))*(1.-.46*above)


def trimmed(k):
	"""The nails of somebody who works with her hands: no two cut alike, the corners worn round,
	the white rim uneven and dull. The plates of the desk all end in the same thin white line."""
	from skin_hand import ramp
	p, uv, see = k["p"].copy(), k["uv"].copy(), k["see"].copy()
	for i in range(5):
		on = np.flatnonzero(k["digit"] == i)
		across = len(np.unique(np.round(uv[on][uv[on][:, 1] == 0.][:, 0], 5)))
		plate = on[uv[on, 1] >= 0.].reshape(-1, across)		# Row for row from the root to the edge.
		rims = on[uv[on, 1] < 0.].reshape(-1, across)
		u, v = uv[plate, 0], uv[plate, 1]
		back = v*np.clip([.07, .055, .075, .06, .085][i]*np.abs(u)**2.6+[.010, -.014, .012, -.012, .016][i]*u*v, -.02, .2)
		rows = np.arange(len(plate))/(len(plate)-1.)
		q = np.stack([[np.interp(rows-back[:, c], rows, p[plate[:, c], a]) for c in range(across)] for a in range(3)]).transpose(2, 1, 0)
		p[rims] += (q[-1]-p[plate[-1]])[None]
		p[plate] = q
		uv[plate, 1] = v+([.012, .016, .026, .004, .020][i]+.010*np.sin(2.6*u+1.9*i))*ramp(.70, .97, v)
		see[plate] *= 1.-.30*ramp(.84, .95, v)
		see[rims] *= .62
	k["p"], k["uv"], k["see"] = p, uv, see


ACROSS = ("knife",)		# Where the thumb lies on the fingers. The two others were finished without this.


def laid_on(p, f, p0):
	"""Where the thumb lies across the fingers its pad spreads and closes the gap. This one keeps its round belly,
	three millimetres above the skin that the eye sees beside its outline, and seemed to float. What is left of
	the light there: hardly any where they touch, and all of it again after eight millimetres."""
	from scipy.spatial import cKDTree
	from skin_hand import ramp
	from skin_lean import nearest
	who, s, _, _ = nearest(p0)
	parts = [np.flatnonzero((who == 4) & (s > 26.)), np.flatnonzero((who < 4) & (s > 12.))]
	share = np.array([(i, j, 4-i-j) for i in range(5) for j in range(5-i)])/4.
	out = np.ones(len(p))
	for one, other, deep in ((parts[0], parts[1], .35), (parts[1], parts[0], .88)):
		spots = np.einsum("kj,tjc->tkc", share, p[f[np.isin(f, other).all(1)]]).reshape(-1, 3)
		d = cKDTree(spots).query(p[one])[0]
		out[one] = 1.-deep*(1.-ramp(1.5, 8., d))
	return out


def finished(b, made):
	"""skin_build.make, and after it what a hand has that holds something heavy."""
	def make(name):
		q = made(name)
		if name not in FINISHED: return q
		before = b.normals(q["p"], q["f"])
		q["p"] = q["p"]+q["n"]*sinews(q["rest"], rest()["n"])[:, None]
		if name in WEB: q["p"] = q["p"]+draped(q["p"], q["n"], SOLIDS[name], **WEB[name])
		if name in PALM: q["p"] = q["p"]+draped(q["p"], q["n"], SOLIDS[name], **PALM[name])
		q["n"] = unit(q["n"]+b.normals(q["p"], q["f"])-before)
		k = q["nail"]
		if name in PARTED: trimmed(k)
		see = b.past_horn(q["p"], q["n"], q["f"], b.held(name), [(k["p"], k["f"])], SOLIDS[name])
		if name in PARTED: see = see*touched(q["p"], q["n"], q["rest"], SOLIDS[name])
		for _ in range(2): see = b.settled(see, q["f"])
		if name in ACROSS: see = see*laid_on(q["p"], q["f"], q["rest"])
		if name in PARTED:
			# What lies deep between fingers and palm is darker than the rays say, and no light
			# from the window runs along the edge of a finger that lies on another.
			see, k["see"] = see*(.60+.40*see), k["see"]*(.60+.40*k["see"])
		q["see"] = see*in_sleeve(q["p"], name)
		return q
	return make


def build(names):
	"""What skin_build.py does for the telephones, for the things."""
	from types import SimpleNamespace
	import skin_build as b
	old = holds.load
	holds.load = lambda n: load(n) if n in SOLIDS else old(n)
	b.make = finished(b, b.make)
	ways = b.part_ways
	for name in names:
		b.part_ways = parted if name in PARTED else ways
		cuff, sleeve = frame(name)
		holds.HOLDS[name] = lambda s=SOLIDS[name]: SimpleNamespace(firm=True, solid=s)
		holds.SLEEVE[name] = (tuple(cuff), tuple(sleeve[2]))
		b.FILES[name] = ("tuning.glb", "../../build/things/"+name+"_hand.glb")
		m = fitted(name)
		b.held = lambda n: [(m["p"], m["f"])]
		b.write(name)
		q = np.load(b.CACHE/(name+".npz"))
		pivots, hinges, tips = b.joints(name)
		# What the hand leaves of the light on the thing itself.
		np.savez(BUILT/(name+"_seen.npz"), see=thing_sees(b, q, m, 160 if name in PARTED else 80, name in PARTED))
		(BUILT/(name+".json")).write_text(json.dumps(dict(cuff=(cuff*.001).round(6).tolist(), sleeve=sleeve.round(6).tolist(),
			pivots=np.round(pivots, 6).tolist(), hinges=np.round(hinges, 6).tolist(), tips=np.round(tips, 6).tolist(), **told(name))))
		print(name, "pressed: deepest %.2f mm" % SOLIDS[name](q["p"]).min(), flush=True)
		if name == "torch": print("on the barrel from %.0f to %.0f mm, deepest %.2f mm in its real outline" % held_where(q["p"], m), flush=True)


def turned(name="hook", of="bar"):
	"""The same hand on the same shaft, only the thing has turned in it by a flat or two."""
	import skin_build as b
	m = fitted(name)
	d = SOLIDS[of]
	x = np.abs(m["p"][:, 0]) < 60.
	print(name, "shaft leaves the one that was held by %.3f mm at most" % np.abs(d(m["p"][x])).max())
	np.savez(BUILT/(name+"_seen.npz"), see=thing_sees(b, np.load(b.CACHE/(of+".npz")), m))
	(BUILT/(name+".json")).write_text(json.dumps({**json.loads((BUILT/(of+".json")).read_text()), **told(name)}))


def thing_sees(b, q, m, count=80, close=False):
	"""close: with a dark line where skin lies on it, see touched(), and without a step where the
	sheet is cut. The rings of the thing have to be as fine as that line."""
	s = b.rays(q["p"], q["f"], [(m["p"], m["f"]), (q["nail_p"], q["nail_f"])])
	rng = np.random.default_rng(5)
	free = np.zeros(len(m["p"]))
	for _ in range(count):
		d = unit(m["n"]+unit(rng.normal(size=m["p"].shape))*.999)
		hit = s.run((m["p"]+m["n"]*.12+d*.03).astype("f"), d.astype("f"), query="DISTANCE")
		free += np.clip(hit/90., 0., 1.)**.6
	free /= count
	if not close: return free
	from scipy.spatial import cKDTree
	from skin_hand import ramp
	away = cKDTree(np.vstack((q["p"], q["nail_p"]))).query(m["p"], distance_upper_bound=20.)[0]
	free *= .45+.55*ramp(.4, 4., np.minimum(away, 20.))
	# What lies at one place and looks one way is one point.
	same = np.unique(np.round(np.column_stack((m["p"]/.02, m["n"]/.2))).astype(int), axis=0, return_inverse=True)[1].ravel()
	return (np.bincount(same, free)/np.bincount(same))[same]


if __name__ == "__main__":
	if sys.argv[1] == "build": build(sys.argv[2:] or ["torch", "bar"])
	if sys.argv[1] == "turned": turned()
