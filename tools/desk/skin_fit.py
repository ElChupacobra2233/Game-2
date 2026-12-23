"""Close the hand around the things it holds: find the angles of its joints."""
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
import skin_hand as hand
from skin_hand import DIGITS, SCALE, unit, ramp
from skin_lean import nearest
from skin_pose import Skin, Pose


def spot(i, s, angle=180.):
	"""A place on the skin of a digit. 0 is the nail's side, 90 towards the little finger."""
	d = DIGITS[i]
	a = np.radians(angle)
	r = d.wall(np.array([float(s)]), np.array([np.cos(a)]), np.array([np.sin(a)]))[0]
	return d.out(float(s), r*np.cos(a), r*np.sin(a))*SCALE


def pad(i, share=.5, angle=180.):
	d = DIGITS[i]
	return spot(i, d.joints[2]+share*(d.length-d.joints[2]), angle)


def middle(i, share=.5, angle=180.):
	d = DIGITS[i]
	return spot(i, d.joints[1]+share*(d.joints[2]-d.joints[1]), angle)


def brink(i, across):
	"""A point on the free edge of a nail, from -1 at one corner to 1 at the other."""
	d = DIGITS[i]
	s = float(d.free_line(np.array([across*.5*d.nail[2]]))[0])
	z = np.array([across*(float(d.half_nail(np.array([s]))[0])+.42)])
	return d.out(s, float(d.plate(np.array([s]), z)[0]), float(z[0]))*SCALE


def plate(i, share, across):
	"""A point on a nail: from root to free edge, from side to side."""
	d = DIGITS[i]
	s = np.array([d.nail[0]+share*d.nail[1]])
	z = across*d.half_nail(s)
	return d.out(float(s[0]), float(d.plate(s, z)[0]), float(z[0]))*SCALE


def root(i, share=.7, angle=180.):
	d = DIGITS[i]
	return spot(i, d.joints[1]*share, angle)


class Bones:
	"""Beads along each digit that keep the digits out of each other."""

	def __init__(self):
		at, r, who, along = [], [], [], []
		for i, d in enumerate(DIGITS):
			for s in np.linspace(.30*d.joints[1] if i < 4 else .55*d.joints[1], d.length-7., 13):
				row = d.section(np.array([s]))[0]
				at.append(d.out(s, .5*(row[1]-row[2])*.6, 0.)*SCALE)
				r.append(row[0]*SCALE*.98)
				who.append(i)
				along.append(s)
		self.at, self.r, self.who, self.along = np.array(at), np.array(r), np.array(who), np.array(along)
		a, b = np.triu_indices(len(self.at), 1)
		keep = (self.who[a] != self.who[b])
		self.a, self.b = a[keep], b[keep]

	def overlap(self, p):
		gap = np.linalg.norm(p[self.a]-p[self.b], axis=1)-self.r[self.a]-self.r[self.b]
		return np.minimum(gap+.7, 0.)


class Fit:
	"""frame: the hand's X, Y, Z in the space of the thing held."""

	def __init__(self, frame, fingers, thumb, origin, cup=5., loose=1.):
		self.frame = np.array(frame, float).T
		self.guess = np.concatenate((np.ravel(fingers), thumb, [cup], np.zeros(3), origin)).astype(float)
		self.bones = Bones()
		self.loose = loose
		self.touch, self.need = [], []
		self.solid = None
		self.firm = False		# A nail pressed by the next finger keeps its folds, the finger gives.
		self.wrist = None
		self.spared = None
		self.skip = None	# Skin that has aims of its own.
		self.free = np.ones(len(self.guess), bool)

	def pose(self, x):
		return Pose(x[:20].reshape(4, 5), x[20:25], x[25], Rotation.from_rotvec(np.radians(x[26:29])).as_matrix()@self.frame, x[29:32])

	def contact(self, point, want, weight=1.):
		"""want: a place, or how deep the solid presses into the skin."""
		self.touch.append(point)
		self.need.append((want, weight))

	def clear(self, digits, gap=.35, weight=1.5):
		"""Nails do not give way: their edges stay off what is held."""
		for i in digits:
			for across in (-1., -.4, .4, 1.):
				self.touch.append(brink(i, across))
				self.need.append((None, (gap, weight)))

	def spare(self, digits, gap, weight=.55):
		"""Whole digits that keep their distance from what is held."""
		self.spared = (digits, gap, weight)

	def aim(self, call):
		self.aims = getattr(self, "aims", [])+[call]

	def solve(self, skin_points, rounds=60, prior=None, report=True):
		marks = np.array([hand.unit([0., 0., 0.])*0.] if not self.touch else self.touch)
		n, m = len(marks), len(self.bones.at)
		points = np.vstack((marks, self.bones.at, skin_points))
		skin = Skin(points)
		base = self.guess if prior is None else prior
		apart = np.isin(nearest(skin_points)[0], self.spared[0]) if self.spared else None
		stiff = np.concatenate((np.tile([.055, .11, .16, .05, .06], 4), [.05, .05, .06, .06, .06], [.12], [.05]*3, [.012]*3))/self.loose

		def residual(y):
			x = self.guess.copy()
			x[self.free] = y
			p = skin.bend(self.pose(x))
			out = [(x-base)*stiff, 1.6*self.bones.overlap(p[n:n+m])]
			f = x[:20].reshape(4, 5)
			# The last joint follows the middle one, and neither bends back.
			out.append(.05*np.diff(f[:, [0, 3]], axis=0).ravel())
			out += [.035*(f[:, 4]-.62*f[:, 3]), .35*np.minimum(f[:, 3], 0.), .3*np.minimum(f[:, 4]+4., 0.), .12*np.maximum(f[:, 3]-104., 0.), .12*np.maximum(f[:, 4]-72., 0.)]
			out.append(.2*np.r_[max(x[24]-40., 0.), min(x[24]+12., 0.), max(x[23]-48., 0.), min(x[23]+6., 0.)])
			for i, (want, weight) in enumerate(self.need):
				if want is None: out.append(np.atleast_1d(weight[1]*np.minimum(self.solid(p[i][None])[0]-weight[0], 0.)))
				elif np.ndim(want): out.append(weight*(p[i]-want))
				else: out.append(np.atleast_1d(weight*(self.solid(p[i][None])[0]+want)))
			if self.solid is not None:
				out.append(.55*np.minimum(self.solid(p[n+m:])+1.1, 0.))
			if self.spared:
				out.append(self.spared[2]*np.minimum(self.solid(p[n+m:][apart])-self.spared[1], 0.))
			for call in getattr(self, "aims", []): out.append(np.atleast_1d(call(self.pose(x), p[:n])))
			return np.concatenate(out)

		r = least_squares(residual, self.guess[self.free], method='trf', max_nfev=rounds, x_scale='jac')
		x = self.guess.copy()
		x[self.free] = r.x
		self.guess = x
		if report:
			p = skin.bend(self.pose(x))
			print("  cost %.2f after %d" % (r.cost, r.nfev))
			for i, (want, weight) in enumerate(self.need):
				d = np.linalg.norm(p[i]-want) if want is not None and np.ndim(want) else self.solid(p[i][None])[0]
				print("  mark", i, np.round(p[i], 1), "%.2f" % d)
			print("  digits overlap %.2f" % -(self.bones.overlap(p[n:n+m])-.0).min(), "deepest in solid %.2f" % (self.solid(p[n+m:]).min() if self.solid is not None else 0.))
			print("  fingers", np.round(x[:20].reshape(4, 5)).tolist(), "thumb", np.round(x[20:25]).tolist(), "cup %.0f" % x[25], "turn", np.round(x[26:29]).tolist(), "at", np.round(x[29:], 1).tolist())
		return self.pose(x)


def mould(casting, roll):
	"""Distance to the handset in the space of the hand that carries it."""
	c, s = np.cos(roll), np.sin(roll)

	def solid(p):
		x, y, z = p[..., 0], p[..., 1]*c-p[..., 2]*s, p[..., 1]*s+p[..., 2]*c
		u = np.abs(x)/casting
		taper = ramp(18., 91., u)
		arch = (-30.*(u/116.)**2-12.*taper*taper)*casting
		ry, rz = (16.+4.1*taper)*casting, (22.+9.*taper)*casting
		dy, dz = y-arch, z
		q = ((np.abs(dy)/ry)**3.1+(np.abs(dz)/rz)**3.1+1e-12)**(1./3.1)
		r = np.hypot(dy, dz)
		return r*(1.-1./np.maximum(q, 1e-3))
	return solid


def mould_mesh(casting, roll, half=108.):
	x, a = np.meshgrid(np.linspace(-half, half, 81), np.linspace(0., 2.*np.pi, 73)[:-1], indexing='ij')
	x = x*casting
	u = np.abs(x)/casting
	taper = ramp(18., 91., u)
	arch = (-30.*(u/116.)**2-12.*taper*taper)*casting
	ry, rz = (16.+4.1*taper)*casting, (22.+9.*taper)*casting
	k = (np.abs(np.cos(a)/ry)**3.1+np.abs(np.sin(a)/rz)**3.1)**(-1./3.1)
	y, z = arch+k*np.cos(a), k*np.sin(a)
	c, s = np.cos(roll), np.sin(roll)
	p = np.stack((x, y*c+z*s, -y*s+z*c), axis=-1).reshape(-1, 3)
	i = np.arange(80)[:, None]*72+np.arange(72)
	j = np.arange(80)[:, None]*72+(np.arange(72)+1) % 72
	return p, np.vstack([np.stack(q, axis=-1).reshape(-1, 3) for q in [(i, i+72, j), (j, i+72, j+72)]])
