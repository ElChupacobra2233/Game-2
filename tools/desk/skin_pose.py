"""Bend the hand at rest. Angles in degrees, lengths in millimetres.

Every joint turns about a point inside its bones, and the skin around it turns
by a share of the angle, so that it stretches over a knuckle and folds on the
inside. Skin that meets skin or a held thing afterwards gives way.
"""
import numpy as np
from scipy.sparse import coo_matrix, identity, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
import skin_hand as hand
from skin_hand import DIGITS, FINGERS, THUMB, SCALE, ramp, unit


def turn(axis, angle):
	"""Rotation about one axis, one matrix for each angle."""
	x, y, z = unit(axis)
	angle = np.asarray(angle, float)
	c, s = np.cos(angle), np.sin(angle)
	k = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
	e = np.eye(3)
	return e*c[..., None, None]+k*s[..., None, None]+np.outer((x, y, z), (x, y, z))*(1.-c)[..., None, None]


def about(p, pivot, m):
	return np.einsum('...ij,...j->...i', m, p-pivot)+pivot


class Skin:
	"""Points of the hand at rest with the share each joint has in them."""

	def __init__(self, p):
		self.p = np.asarray(p, float)/SCALE
		n = len(self.p)
		at = np.stack([np.stack(d.local(self.p), axis=-1) for d in DIGITS], axis=1)
		self.at = at
		s, y, z = np.moveaxis(at, -1, 0)
		# Fingers share the skin of the palm, each keeps its own past the web.
		wide = 11.-7.6*ramp(-6., 22., s[:, :4])
		pull = np.exp(-(z[:, :4]/wide)**2-np.maximum(y[:, :4]-16., 0.)**2/40.)+1e-9
		free = s[:, :4].max(1) > 23.
		part = pull/pull.sum(1, keepdims=True)
		r = np.hypot(y, z)
		who = np.argmin(np.where((s > -4.) & (s < np.array([d.length for d in DIGITS])+6.), r, 1e3), axis=1)
		# Past the web a finger keeps its own skin and nobody else's.
		solo = np.eye(4)[np.minimum(np.argmin(r[:, :4], axis=1), 3)]
		t = ramp(15., 24., np.take_along_axis(s[:, :4], np.argmin(r[:, :4], axis=1)[:, None], 1)[:, 0])[:, None]
		self.part = part*(1.-t)+solo*t
		# The thumb takes the ball of the palm with it, and half of the web.
		palm_bones = [(np.array([4., 0., -13.]), FINGERS[0].out(60., 0., 0.)), (np.array([4., 0., -3.]), FINGERS[1].out(60., 0., 0.)),
			(np.array([4., -2., 14.]), FINGERS[3].out(40., 0., 0.))]
		near = np.min([hand.capsule(self.p, a, b, 0., 0.) for a, b in palm_bones], axis=0)
		own = hand.capsule(self.p, THUMB.out(3., 0., 0.), THUMB.out(104., 0., 0.), 0., 0.)
		a, b = np.maximum(near-5.5, .4)**2, np.maximum(own-7.5, .4)**2
		w = a/(a+b)*ramp(-10., 26., s[:, 4])
		self.thumb = np.where(own < 17., np.where(s[:, 4] > 62., 1., w), w)
		self.thumb[(s[:, :4] > 22.).any(1) & (r[:, :4].min(1) < 16.)] = 0.
		self.who = who
		self.joint = [self._shares(i) for i in range(5)]

	def _shares(self, i):
		d = DIGITS[i]
		s, y, z = np.moveaxis(self.at[:, i], -1, 0)
		_, p, q, _ = d.joints
		under = ramp(4., -9., y)
		f = d.table(d.joints[1])[0]/9.95
		if i == 4:
			return (ramp(-10., 26., s), ramp(p-13.-3.*under, p+12.+1.*under, s), ramp(q-10., q+9.5, s))
		return (ramp(-15.+5.*under, 12.+11.*under, s), ramp(p-9.5*f, p+9.*f, s), ramp(q-7.4*f, q+7.2*f, s))

	def bend(self, pose):
		p, out = self.p, np.zeros_like(self.p)
		for i, d in enumerate(DIGITS[:4]):
			at = self.part[:, i] > 1e-6
			f = pose.fingers[i]
			w1, w2, w3 = [w[at] for w in self.joint[i]]
			q = p[at]
			q = about(q, d.pivot(2), turn(-d.b, np.radians(f[4])*w3))
			q = about(q, d.pivot(1), turn(-d.b, np.radians(f[3])*w2))
			m = turn(d.d, -np.radians(f[1])*w1)@turn(-d.b, np.radians(f[0])*w1)@turn(d.a, np.radians(f[2])*w1)
			q = about(q, d.pivot(0), m)
			# The outer two bones of the palm give a little.
			q = about(q, np.array([18., 0., d.root[2]]), turn((0., 0., -1.), np.radians(pose.cup)*(0., .1, .5, 1.)[i]*ramp(8., 50., self.p[at, 0])))
			out[at] += self.part[at, i][:, None]*q
		w = self.thumb
		at = w > 1e-6
		d, f = THUMB, pose.thumb
		w1, w2, w3 = [x[at] for x in self.joint[4]]
		q = about(p[at], d.pivot(2), turn(-d.b, np.radians(f[4])*w3))
		q = about(q, d.pivot(1), turn(-d.b, np.radians(f[3])*w2))
		# Across the palm, away from it, and round its own length.
		m = turn((0., 1., 0.), -np.radians(f[0])*w1)@turn((1., 0., 0.), np.radians(f[1])*w1)@turn(d.a, np.radians(f[2])*w1)
		q = about(q, d.pivot(0), m)
		out[at] += w[at, None]*(q-out[at])
		return out@pose.basis.T*SCALE+pose.origin


class Pose:
	"""fingers: knuckle, spread towards the little finger, twist, middle joint, last joint."""

	def __init__(self, fingers, thumb, cup=0., basis=np.eye(3), origin=(0., 0., 0.)):
		self.fingers = np.array(fingers, float)
		self.thumb = np.array(thumb, float)
		self.cup = float(cup)
		self.basis = np.array(basis, float)
		self.origin = np.array(origin, float)


def stiffness(t, n):
	i = np.r_[t[:, 0], t[:, 1], t[:, 2]]
	j = np.r_[t[:, 1], t[:, 2], t[:, 0]]
	m = coo_matrix((np.ones(len(i)), (i, j)), shape=(n, n)).tocsr()
	m = ((m+m.T) > 0).astype(float)
	return diags(1./np.maximum(np.asarray(m.sum(1)).ravel(), 1.))@m-identity(n)


def normals(v, t):
	e = np.cross(v[t[:, 1]]-v[t[:, 0]], v[t[:, 2]]-v[t[:, 0]])
	n = np.zeros_like(v)
	for k in range(3):
		a = unit(v[t[:, (k+1) % 3]]-v[t[:, k]])
		b = unit(v[t[:, (k+2) % 3]]-v[t[:, k]])
		np.add.at(n, t[:, k], unit(e)*np.arccos(np.clip((a*b).sum(1), -1., 1.))[:, None])
	return unit(n)
