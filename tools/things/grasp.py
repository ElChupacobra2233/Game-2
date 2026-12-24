"""Close the hand on a shaft one digit after the other: first the shaft is laid into the
palm, then every finger folds over it until its three bones lie on it, then the thumb."""
import json, sys
from pathlib import Path
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"desk"))	# The operator's hand is made there.
import hold as things
from skin_fit import Bones, middle, pad, root, spot
from skin_hand import DIGITS, SCALE, unit
from skin_lean import nearest
from skin_pose import Pose, Skin

palm = things.palm
SPREAD = np.array([-5.8, 4.5, 1.5, -6.])
TWIST = np.array([0., 2., 1., -1.])


def laid(solid, first, last, deep=1.4, cup=9.):
	"""The frame of a shaft that lies on the palm from one place to another."""
	a, b = palm(*first), palm(*last)
	x = unit(b-a)
	up = np.array([0., 1., 0.])
	y = unit(up-x*(up@x))
	r = np.stack((x, y, np.cross(x, y)))
	grid = np.array([palm(u, v) for v in np.linspace(-30., 30., 13) for u in np.linspace(50., 92., 15)])
	flat = Pose(np.zeros((4, 5)), np.zeros(5), cup)
	grid = Skin(grid).bend(flat)
	off = .5*(a+b)-y*20.
	for _ in range(60):
		d = solid((grid-off)@r.T).min()
		off = off+y*(d+deep)*.7
	return r, off


def spots(i, lo, hi, n, angle=180.):
	return [spot(i, s, angle) for s in np.linspace(lo, hi, n)]


def soft(d, k=.5): return -k*np.log(np.exp(-d/k).mean(-1))


def close(name, solid, first, last, bend, thumb, over=None, at=None, sink=(.7, .7, .9), cup=9., lane=18.4, spread=SPREAD, deep=1.4, thumb_pull=.05, couple=0., report=True):
	r, off = laid(solid, first, last, deep, cup)
	fingers = np.array([[b[0], s, t, b[1], b[2]] for b, s, t in zip(bend, spread, TWIST)], float)
	pose = lambda f, t=thumb: Pose(f, t, cup, r, -r@off)
	mids = {}
	surface = palm.rest["p"].astype(float)
	skin_n = palm.rest["n"]
	heel = np.flatnonzero((surface[:, 0] > 14.) & (surface[:, 0] < 78.) & (skin_n[:, 1] < -.35) & (Skin(surface).thumb < .35))
	base = Skin(surface[heel]).bend(pose(fingers))		# The heel of the hand, for the finger tips.
	base_n = skin_n[heel]@r.T
	for i in (1, 2, 0, 3):
		d = DIGITS[i]
		a, b, c = d.joints[1], d.joints[2], d.length
		own = Skin(np.array(spots(i, .25*a, .92*a, 8)+spots(i, a+.12*(b-a), b-.08*(b-a), 7)+spots(i, b+.18*(c-b), c-2., 6)+[middle(i, .5), spot(i, c-.5, 180.), spot(i, c-1., 150.), spot(i, c-1., 210.)]))
		neighbour = {1: None, 2: (1, 1.), 0: (1, -1.), 3: (2, 1.)}[i]

		def residual(y, full=False):
			f = fingers.copy()
			f[i] = y
			p = own.bend(pose(f))
			s = solid(p[:21])
			tip = p[22:25]
			# How far the end of the finger stands off the palm, along the palm's own normal.
			q = tip[:, None]-base[None]
			far = np.linalg.norm(q, axis=-1)
			near = far.argmin(1)
			room = np.where(far.min(1) < 14., (q[np.arange(3), near]*base_n[near]).sum(1), far.min(1)).min()
			out = [1.*(soft(s[:8])+sink[0]), 1.*(soft(s[8:15])+sink[1]), 1.*(soft(s[15:])+sink[2]), .8*np.minimum(s+1.6, 0.), .7*min(room-.5, 0.),
				.03*(y[[0, 3, 4]]-bend[i]), .10*(y[1]-spread[i]), .3*(y[2]-TWIST[i]), .3*min(y[4]-12., 0.), .10*max(y[3]-108., 0.),
				couple*(y[4]-.62*y[3])]	# The last joint follows the middle one.
			if neighbour is not None: out.append(.45*(p[21, 0]-mids[neighbour[0]]-neighbour[1]*lane))
			if full: return s, p, room
			return np.concatenate([np.ravel(v) for v in out])
		best = None
		for start in (bend[i], (bend[i][0]-14., bend[i][1]+6., bend[i][2]-8.), (bend[i][0]+8., bend[i][1]-10., bend[i][2]+4.)):
			g = least_squares(residual, [start[0], spread[i], TWIST[i], start[1], start[2]], x_scale=[10., 3., 3., 10., 10.], max_nfev=60)
			if best is None or g.cost < best.cost: best = g
		fingers[i] = best.x
		s, p, room = residual(best.x, True)
		mids[i] = p[21, 0]
		if report: print(name, "finger", i, np.round(best.x, 1), "cost %.2f" % best.cost, "bones on the shaft %.2f %.2f %.2f" % (s[:8].min(), s[8:15].min(), s[15:].min()), "tip off the palm %.1f" % room, "lane %.1f" % p[21, 0], flush=True)
	# The thumb comes round from the other side.
	d = DIGITS[4]
	a, b, c = d.joints[1], d.joints[2], d.length
	who, along, _, _ = nearest(surface)
	ball = np.flatnonzero((who == 4) & (along > 8.))
	ball = surface[ball[np.random.default_rng(2).choice(len(ball), 260, replace=False)]]
	own = Skin(np.vstack((np.array(spots(4, .45*a, .95*a, 6)+spots(4, a+2., b-2., 6)+spots(4, b+3., c-2., 6)+[pad(4, .5), spot(4, c-1., 180.), pad(4, .5, 0.)]), ball)))
	bones = Bones()
	beads = Skin(bones.at)
	goal = Skin(np.array([spot(0, *over)])).bend(pose(fingers))[0] if over else None

	def residual(y, full=False):
		p = own.bend(pose(fingers, y))
		s = solid(p[:18])
		e = bones.overlap(beads.bend(pose(fingers, y)))
		w = solid(p[21:])
		out = [.9*np.minimum(s+1.2, 0.), .45*np.minimum(w+1.2, 0.), 1.4*e, thumb_pull*(y-np.array(thumb))*[1., 1., 1.2, 1.3, .9], .2*max(y[4]-48., 0.), .2*min(y[4]+4., 0.), .2*min(y[3]+2., 0.), .2*max(y[3]-34., 0.)]
		if goal is not None: out.append(.3*(p[18]-goal))
		else: out += [1.*(solid(p[18][None])+.9), .30*(p[18]-at), .5*(soft(s[6:12])+.2)]
		if full: return s, p, e
		return np.concatenate([np.ravel(v) for v in out])
	g = None
	for y0 in (0., 25., 45.):
		for y1 in (-8., -30., -52.):
			for y2 in (-30., 0.):
				k = least_squares(residual, np.array([y0, y1, y2, 16., 22.]), x_scale=10., max_nfev=40)
				if g is None or k.cost < g.cost: g = k
	s, p, e = residual(g.x, True)
	if report: print(name, "thumb", np.round(g.x, 1), "cost %.2f" % g.cost, "pad at", np.round(p[18], 1), "to", None if goal is None else np.round(goal, 1), "in the shaft %.2f" % s.min(), "in a finger %.2f" % e.min(), flush=True)
	x = np.concatenate((fingers.ravel(), g.x, [cup], np.zeros(3), -r@off))
	return x, r


GRASPS = {
	"torch": lambda: dict(solid=things.SOLIDS["torch"], first=(86., -25.), last=(74., 24.), deep=5.5, bend=[(38, 62, 40), (48, 64, 42), (42, 66, 42), (36, 66, 30)], couple=.12, thumb=(-5, -20, -10, 0, 5), at=np.array([-50., -5., 19.]), thumb_pull=.03),
	"bar": lambda: dict(solid=things.SOLIDS["bar"], first=(86., -25.), last=(66., 24.), bend=[(82, 104, 36), (84, 104, 38), (85, 104, 38), (84, 100, 36)], thumb=(16, -22, -24, 16, 24), over=(DIGITS[0].joints[1]+15., -45.)),
	"knife": lambda: dict(solid=things.SOLIDS["knife"], first=(86., -25.), last=(66., 24.), bend=[(80, 100, 36), (82, 100, 38), (83, 100, 38), (82, 98, 36)], thumb=(16, -22, -24, 16, 24), over=(DIGITS[0].joints[1]+15., -45.)),
	"axe": lambda: dict(solid=things.SOLIDS["axe"], first=(85., -25.), last=(66., 24.), bend=[(74, 92, 34), (76, 92, 36), (77, 92, 36), (76, 88, 34)], thumb=(14, -24, -24, 16, 24), over=(DIGITS[0].joints[2]-3., -40.)),
}

# What was set by hand afterwards, by the number of the digit. On top of the flashlight the first
# finger reaches under the barrel and the thumb lies along its far side. On the bar the thumb
# bends over the first finger and lies on the middle one.
BY_HAND = dict(torch={0: (37.4, 3.8, -.7, 69.5, 49.), 4: (-14., -10., -16., 0., 34.)}, bar={4: (-16.3912, -55.46, 4.2954, 37.3927, 45.2332)})

if __name__ == "__main__":
	kept = things.KEPT
	for name in sys.argv[1:] or list(GRASPS):
		x, r = close(name, **GRASPS[name]())
		for digit, angles in BY_HAND.get(name, {}).items(): x[digit*5:digit*5+5] = angles
		old = json.loads(kept.read_text()) if kept.exists() else {}
		old[name] = dict(x=[round(float(v), 4) for v in x], frame=np.round(r, 6).tolist())
		kept.write_text(json.dumps(old, indent=0))
