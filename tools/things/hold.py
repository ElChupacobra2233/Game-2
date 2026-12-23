"""The hand closed round the things that are carried: the flashlight, the crooked iron, and
the grips of the knife and the axe that are still to be modelled.

    python tools/things/model.py torch bar hook    the things and their sheets
    python tools/things/grasp.py torch bar         find the angles of the joints
    python tools/things/hold.py build torch bar    press the skin on the thing and light both
    python tools/things/hold.py turned             the iron as it is carried, turned in the fist
    python tools/things/export.py                  game/town/held
    python tools/things/test_hold.py               against the grip on the red receiver

Everything is a right hand in millimetres. The left one is its mirror image. The axis of a
thing is x with the head at -x, on the side of the first finger. The back of the hand looks
to +y and the forearm leaves at +z.
"""
import json, sys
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


def build(names):
	"""What skin_build.py does for the telephones, for the things."""
	from types import SimpleNamespace
	import skin_build as b
	old = holds.load
	holds.load = lambda n: load(n) if n in SOLIDS else old(n)
	for name in names:
		cuff, sleeve = frame(name)
		holds.HOLDS[name] = lambda s=SOLIDS[name]: SimpleNamespace(firm=True, solid=s)
		holds.SLEEVE[name] = (tuple(cuff), tuple(sleeve[2]))
		b.FILES[name] = ("tuning.glb", "../../build/things/"+name+"_hand.glb")
		m = np.load(BUILT/(name+".npz"))
		b.held = lambda n: [(m["p"], m["f"])]
		b.write(name)
		q = np.load(b.CACHE/(name+".npz"))
		pivots, hinges, tips = b.joints(name)
		# What the hand leaves of the light on the thing itself.
		np.savez(BUILT/(name+"_seen.npz"), see=thing_sees(b, q, m))
		(BUILT/(name+".json")).write_text(json.dumps(dict(cuff=(cuff*.001).round(6).tolist(), sleeve=sleeve.round(6).tolist(),
			pivots=np.round(pivots, 6).tolist(), hinges=np.round(hinges, 6).tolist(), tips=np.round(tips, 6).tolist())))
		print(name, "pressed: deepest %.2f mm" % SOLIDS[name](q["p"]).min(), flush=True)


def turned(name="hook", of="bar"):
	"""The same hand on the same shaft, only the thing has turned in it by a flat or two."""
	import skin_build as b
	m = np.load(BUILT/(name+".npz"))
	d = SOLIDS[of]
	x = np.abs(m["p"][:, 0]) < 60.
	print(name, "shaft leaves the one that was held by %.3f mm at most" % np.abs(d(m["p"][x])).max())
	np.savez(BUILT/(name+"_seen.npz"), see=thing_sees(b, np.load(b.CACHE/(of+".npz")), m))
	(BUILT/(name+".json")).write_text((BUILT/(of+".json")).read_text())


def thing_sees(b, q, m, count=80):
	s = b.rays(q["p"], q["f"], [(m["p"], m["f"]), (q["nail_p"], q["nail_f"])])
	rng = np.random.default_rng(5)
	free = np.zeros(len(m["p"]))
	for _ in range(count):
		d = unit(m["n"]+unit(rng.normal(size=m["p"].shape))*.999)
		hit = s.run((m["p"]+m["n"]*.12+d*.03).astype("f"), d.astype("f"), query="DISTANCE")
		free += np.clip(hit/90., 0., 1.)**.6
	return free/count


if __name__ == "__main__":
	if sys.argv[1] == "build": build(sys.argv[2:] or ["torch", "bar"])
	if sys.argv[1] == "turned": turned()
