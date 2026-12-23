"""The bones of the operator's right hand at rest, in millimetres.

X runs from the wrist to the fingertips, Y out of the back of the hand and Z
towards the little finger. Every digit is straight here. skin_model.py lays
the skin over these bones, skin_pose.py bends them, skin_paint.py finds the
joints, nails, tendons and veins by them.

One hand serves every pose, so whoever picks up the telephone also holds the
pencil: about forty, 182 mm from the wrist to the middle fingertip, dry, lean.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates

SCALE = .965	# The tables were taken from a hand of 189 mm.
TRIM = 1.9	# The nails are kept short.


def unit(v):
	v = np.asarray(v, float)
	return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def ramp(a, b, x):
	t = np.clip((x-a)/(b-a), 0., 1.)
	return t*t*(3.-2.*t)


def girth(row, cos, sin):
	"""Radius of a section in one direction around its middle."""
	w, d, p, back, front = np.moveaxis(row, -1, 0)
	above = cos > 0.
	b, n = np.where(above, d, p), np.where(above, back, front)
	return ((np.abs(sin)/w)**n+(np.abs(cos)/b)**n)**(-1./n)


def round_end(t, a):
	"""What is left of a section t millimetres before the end of a digit."""
	q = np.clip(t/a, 0., 1.)
	return np.sqrt(np.maximum(1.-(1.-q)**2.15, 0.))


class Digit:
	"""One finger or the thumb: its joints on a straight axis, and its sections."""

	def __init__(self, name, root, along, dorsal, joints, sections, cap, nail, sway=()):
		self.name = name
		self.root = np.array(root, float)
		self.a = unit(along)
		dorsal = np.array(dorsal, float)
		self.d = unit(dorsal-self.a*(self.a@dorsal))
		self.b = np.cross(self.a, self.d)		# Towards the little finger side.
		self.joints = np.array(joints, float)	# MCP, PIP, DIP and the end of the skin.
		t = np.array(sections, float)
		self.length = self.joints[-1]
		self.stations = t[:, 0]
		self.cap = cap
		self.table = PchipInterpolator(t[:, 0], t[:, 1:], axis=0)
		sway = np.array(sway or [(0., 0., 0.), (self.length, 0., 0.)], float)
		self.sway = PchipInterpolator(sway[:, 0], sway[:, 1:], axis=0)
		self.nail = nail
		if nail: self._seat(*nail)

	def _seat(self, start, long, wide, bow):
		# The plate leaves its fold, runs level over the bed and ends free.
		back = self.table(np.clip(start+np.array([-2.6, 0., .22*long, .52*long]), 0., self.length))[:, 1]
		s = start+np.array([-2.6, 0., .22*long, .52*long])
		y = back+np.array([-1.45, -.62, .10, .34])
		fit = np.polyfit(s, y, 2)
		self.plate_line = lambda q: np.polyval(fit, q)

	def pivot(self, i):
		return self.root+self.a*self.joints[i]

	def local(self, p):
		"""Distance along the bones, height above them and offset to the side."""
		q = np.asarray(p)-self.root
		s, y, z = q@self.a, q@self.d, q@self.b
		off = self.sway(np.clip(s, 0., self.length))
		return s, y-off[..., 0], z-off[..., 1]

	def out(self, s, y, z):
		s, y, z = np.broadcast_arrays(np.asarray(s, float), y, z)
		off = self.sway(np.clip(s, 0., self.length))
		return self.root+s[..., None]*self.a+(y+off[..., 0])[..., None]*self.d+(z+off[..., 1])[..., None]*self.b

	def section(self, s):
		row = np.array(self.table(np.clip(s, self.stations[0], self.length)))
		end = round_end(self.length-np.asarray(s), self.cap)
		row[..., 0] *= end
		row[..., 1] *= np.maximum(end, 0.)**.9
		row[..., 2] *= end
		row[..., :3] = np.maximum(row[..., :3], 1e-3)
		return row

	def wall(self, s, cos, sin):
		return girth(self.section(s), cos, sin)

	# The nail. Its outline: how far across, and where fold and free edge run.
	def half_nail(self, s):
		start, long, wide, bow = self.nail
		t = np.clip((s-start)/long, 0., 1.)
		return .5*wide*(.925+.075*np.sin(np.pi*np.clip(t*.9+.12, 0., 1.)))

	def fold_line(self, z):
		start, long, wide, bow = self.nail
		return start+.155*long*np.clip(np.abs(z)/(.5*wide), 0., 1.)**2.5

	def free_line(self, z):
		start, long, wide, bow = self.nail
		return start+long-TRIM-.17*long*np.clip(np.abs(z)/(.5*wide), 0., 1.)**2.6

	def plate(self, s, z):
		"""Height of the top of the nail over the bones."""
		start, long, wide, bow = self.nail
		r = bow*(1.-.10*np.clip((s-start)/long, 0., 1.))
		return self.plate_line(s)-(r-np.sqrt(np.maximum(r*r-z*z, 1.)))


# s, W, D, P and how square the section is above and below its middle.
def finger(f, joints):
	m, p, d, e = joints
	return [(s, w*f, up*f, down*f, n, k) for s, w, up, down, n, k in [
		(m-24., 5.5, 5., 5., 2., 2.), (m-12., 8.8, 9.4, 10.5, 2.1, 2.2), (m-2., 10.2, 11.7, 14.4, 2.15, 2.2),
		(m+.10*(p-m), 10.6, 11.4, 15.2, 2.2, 2.2), (m+.28*(p-m), 10.6, 10.0, 14.8, 2.25, 2.2),
		(m+.44*(p-m), 10.2, 9.1, 13.3, 2.35, 2.25), (m+.54*(p-m), 9.75, 8.6, 12.0, 2.4, 2.35),
		(m+.68*(p-m), 9.35, 8.25, 11.8, 2.5, 2.4), (m+.84*(p-m), 9.45, 8.6, 10.9, 2.5, 2.45),
		(p-1.8, 9.95, 9.1, 9.95, 2.45, 2.5), (p+1.6, 9.95, 9.05, 9.6, 2.45, 2.5),
		(p+.18*(d-p), 9.35, 8.25, 9.95, 2.5, 2.4), (p+.46*(d-p), 8.75, 7.3, 9.95, 2.5, 2.3),
		(p+.76*(d-p), 8.55, 6.95, 8.95, 2.5, 2.4), (d-.6, 8.85, 7.0, 7.85, 2.5, 2.5),
		(d+2.4, 8.75, 6.8, 7.9, 2.5, 2.4), (d+.26*(e-d), 8.55, 6.5, 8.6, 2.5, 2.3),
		(d+.46*(e-d), 8.60, 6.1, 8.95, 2.45, 2.25), (d+.68*(e-d), 8.45, 5.5, 8.7, 2.4, 2.2),
		(d+.86*(e-d), 8.0, 4.8, 7.6, 2.3, 2.1), (e, 7.5, 4.2, 6.6, 2.2, 2.05)]]


INDEX = Digit("index", (88., .2, -24.), (1., -.012, -.075), (.02, 1., -.06), (0., 41., 65., 88.6),
	finger(.98, (0., 41., 65., 88.6)), 8.8, (74.6, 12., 8.4, 9.6), [(0., 0., 0.), (41., 0., -.4), (65., 0., .1), (88.6, 0., .9)])
MIDDLE = Digit("middle", (91.5, 1.6, -4.2), (1., -.012, .004), (0., 1., 0.), (0., 45.5, 73., 97.6),
	finger(1.0, (0., 45.5, 73., 97.6)), 9., (83.7, 11.3, 8.2, 10.), [(0., 0., 0.), (45.5, 0., .1), (97.6, 0., .2)])
RING = Digit("ring", (85.5, -1.0, 14.6), (1., -.015, .072), (0., 1., .09), (0., 42., 68., 91.6),
	finger(.94, (0., 42., 68., 91.6)), 8.5, (79.5, 10.6, 8.2, 9.3), [(0., 0., 0.), (42., 0., .5), (68., 0., .2), (91.6, 0., -.6)])
LITTLE = Digit("little", (76.5, -5.6, 31.), (1., -.02, .165), (0., 1., .24), (0., 33.5, 52.5, 73.2),
	finger(.825, (0., 33.5, 52.5, 73.2)), 7.4, (64.1, 6.9, 6.6, 7.7), [(0., 0., 0.), (33.5, 0., .8), (52.5, 0., .5), (73.2, 0., -.7)])
THUMB = Digit("thumb", (16., -8.5, -20.5), (.80, -.235, -.552), (.26, .66, -.70), (0., 46., 79.5, 108.), [
	(-12., 7., 6., 7., 2., 2.), (0., 11., 9., 11.5, 2.1, 2.1), (12., 12.8, 10.6, 15.6, 2.1, 2.1), (24., 13., 10.8, 16.6, 2.1, 2.1),
	(36., 12.6, 11.2, 15.4, 2.1, 2.1), (44., 12.7, 11.7, 13.7, 2.2, 2.2), (48.5, 12.5, 11.4, 12.7, 2.2, 2.2),
	(57., 11.2, 9.7, 11.8, 2.3, 2.3), (66., 10.7, 9.0, 11.8, 2.4, 2.35), (74., 11.1, 9.2, 10.8, 2.4, 2.4),
	(79., 11.75, 9.4, 10.0, 2.4, 2.45), (83.5, 11.65, 8.8, 10.4, 2.5, 2.35), (89., 11.5, 8.2, 11.2, 2.45, 2.25),
	(95., 11.45, 7.4, 11.4, 2.4, 2.2), (101., 10.9, 6.6, 10.5, 2.3, 2.1), (108., 10., 5.6, 8.8, 2.2, 2.05)],
	10.6, (93.7, 12.9, 10.2, 12.6))

DIGITS = [INDEX, MIDDLE, RING, LITTLE, THUMB]
FINGERS = DIGITS[:4]

# Sections of the hand and the forearm: to the side, half breadth, back, palm.
CUFF = -40.	# Where the skin ends, well inside the sleeve.
ARCH = PchipInterpolator([-60., -36., -24., -4.2, 14.6, 31., 44., 60.], [-6., -2.6, -.8, .9, -.9, -5.6, -9.6, -14.])


def capsule(p, a, b, ra, rb):
	p, a, b = np.asarray(p), np.array(a, float), np.array(b, float)
	ab = b-a
	t = np.clip((p-a)@ab/(ab@ab), 0., 1.)
	return np.linalg.norm(p-a-t[..., None]*ab, axis=-1)-(ra+(rb-ra)*t)


# What runs under the skin of the back, as places (x, z) and heights.
CORDS = [([(16., -1.5), (34., -7.), (52., -14.), (70., -20.), (88., -24.)], [0., .22, .42, .66, .50], 1.9),
	([(16., .5), (34., -.5), (52., -2.), (72., -3.6), (92., -4.2)], [0., .20, .40, .64, .46], 1.9),
	([(16., 2.5), (34., 5.), (52., 8.6), (68., 12.), (86., 14.6)], [0., .20, .38, .60, .44], 1.8),
	([(16., 4.5), (32., 11.), (46., 18.), (60., 25.), (77., 31.)], [0., .16, .30, .50, .40], 1.7),
	([(62., 11.), (66., 17.), (68., 22.), (66., 27.)], [.10, .24, .24, .10], 1.5)]
VEINS = [([(98., -14.5), (82., -14.), (66., -11.5), (52., -11.), (42., -15.5), (30., -20.), (14., -23.), (-6., -20.), (-30., -17.)], [.16, .40, .46, .52, .50, .42, .36, .34, .30], 1.35),
	([(97., 5.5), (80., 5.), (66., 2.5), (57., 3.), (47., -3.), (42., -15.5)], [.14, .36, .42, .44, .46, .42], 1.25),
	([(88., 24.), (74., 22.5), (60., 17.), (46., 15.), (32., 17.), (16., 16.), (-6., 11.), (-30., 9.)], [.14, .36, .44, .46, .40, .34, .30, .26], 1.35),
	([(57., 3.), (54., 9.), (60., 17.)], [.36, .30, .36], 1.1), ([(66., -34.), (54., -29.), (44., -25.), (30., -20.)], [.12, .30, .32, .34], 1.2)]


def run_past(x, z, line, wander=.55, keep={}):
	"""How far a point lies from a winding line, and how high the line is there.
	Looked up in a map with five places to the millimetre."""
	key = (tuple(line[0]), wander)
	if key not in keep:
		u, v = np.meshgrid(np.arange(-46., 124., .2), np.arange(-62., 62., .2), indexing='ij')
		keep[key] = [a.astype('f') for a in _run_past(u, v, line, wander)]
	at = np.stack(((np.asarray(x)+46.)/.2, (np.asarray(z)+62.)/.2))
	return [map_coordinates(a, at.reshape(2, -1), order=1, mode='nearest').reshape(np.shape(x)) for a in keep[key]]


def _run_past(x, z, line, wander):
	knots, tall, width = line
	k = np.array(knots, float)
	t = np.linspace(0., 1., len(k))
	q = np.linspace(0., 1., 12*len(k))
	path = np.column_stack([PchipInterpolator(t, k[:, i])(q) for i in range(2)])
	path[:, 1] += wander*np.sin(path[:, 0]*.31+k[0, 1])*np.sin(q*np.pi)
	high = np.interp(q, t, tall)
	near, at = np.full(x.shape, 1e3), np.zeros(x.shape)
	for a, b, g, h in zip(path[:-1], path[1:], high[:-1], high[1:]):
		d = b-a
		u = np.clip(((x-a[0])*d[0]+(z-a[1])*d[1])/(d@d), 0., 1.)
		r = np.hypot(x-a[0]-u*d[0], z-a[1]-u*d[1])
		less = r < near
		near = np.where(less, r, near)
		at = np.where(less, g+(h-g)*u, at)
	return near, at
