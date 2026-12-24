"""The carving knife out of Alice Dunn's drawer: carbon steel that has been sharpened for fifty
years, two scales of dark walnut on a full tang, three brass rivets.

    python tools/things/model.py knife      writes build/things/knife.npz and its three sheets

Millimetres. The axis is x with the point at -x, the edge looks to -z and the spine to +z, 0 is
the middle of the grip. The eye sees the side that looks to -y: it has most of the sheet, the
other side half the scale. Every colour is asked for at a place in space, never at a place on
the sheet, so no seam shows where two pieces of the sheet meet.
"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter

SIZE = (1024, 2048)		# Rows and columns of the sheets.
HEEL, LONG = -60., 195.	# The heel, and how far it is from there to the point.
STOCK = 1.1				# Half of the 2.2 mm that the steel is thick.
FRONT, BUTT = -57.5, 60.	# Where the scales begin and end.
RIVETS = (-45.5, .5, 45.)
ROUND = 3.				# The radius of a rivet.
# The edge as the stones have left it: it dips behind the heel and is a little hollow from there on.
EDGE = CubicSpline([0., 8., 24., 48., 78., 108., 132., 152., 169., 183., 195.], [-24.3, -23.1, -20.95, -19.0, -17.75, -16.95, -15.95, -14.4, -12.1, -9.35, -5.75])
NICKS = ((58., .75, .50), (97.5, .50, .36), (141., .95, .62))	# How far from the heel, half as wide, as deep.
CUT = .42				# Half of what the steel is thick where the bright cut begins: 17 to 28 degrees to each side.
OVAL = (8.6, 13.2, 2.4)	# SOLIDS["knife"] in hold.py: what the fingers close on.


def kit():
	"""model.py beside this file. tools/desk has another one of that name."""
	if "things_model" not in sys.modules:
		how = importlib.util.spec_from_file_location("things_model", Path(__file__).with_name("model.py"))
		sys.modules["things_model"] = importlib.util.module_from_spec(how)
		how.loader.exec_module(sys.modules["things_model"])
	return sys.modules["things_model"]


def ramp(a, b, x):
	t = np.clip((np.asarray(x, float)-a)/(b-a), 0., 1.)
	return t*t*(3.-2.*t)


def unit(v): return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


# ---- The blade. t runs from the heel to the point, z across it.

def spine(t):
	return 12.4-.004*t-16.72*np.clip((t-124.)/71., 0., 1.)**2.1


def keen(t):
	"""Where the edge runs."""
	z = EDGE(np.clip(t, 0., LONG))
	return np.where(t < 1.1, z+1.1-np.sqrt(np.maximum(1.1**2-(1.1-np.clip(t, 0., 1.1))**2, 0.)), z)	# The corner of the heel is worn round.


def nicked(t):
	"""The same with its nicks. They are not deeper than the bright cut."""
	return keen(t)+sum(deep*np.maximum(1.-np.abs(t-at)/wide, 0.)**.8 for at, wide, deep in NICKS)


def bevel(t):
	"""How far up the stone has cut. By hand that is never even."""
	b = 1.02+.16*np.sin(t*.071+1.)+.10*np.sin(t*.19+.4)+.05*np.sin(t*.47)
	return np.minimum(b, .42*np.maximum(spine(t)-keen(t), 0.))


def half(t, z):
	"""Half of what the steel is thick there: full at the spine, ground thin to the edge,
	thinner towards the point, and left as it came where the tang begins. Fifty years on the
	stone have bent the last seven millimetres above the cut towards the edge."""
	top, low = spine(t), keen(t)+bevel(t)
	q = np.clip((top-z)/np.maximum(top-low, 1e-6), 0., 1.)
	back = STOCK*(1.-.50*np.clip(t/LONG, 0., 1.)**1.4)*(1.-.62*ramp(188., 195., t))
	thin = CUT*(1.-.22*np.clip(t/LONG, 0., 1.))
	worn = .19*ramp(193., 160., t)
	far = np.minimum(7., .45*np.maximum(top-low, 1e-6))
	w = back+(thin+worn-back)*q+.085*np.sin(np.pi*q)*ramp(195., 170., t)-worn*np.clip((low+far-z)/far, 0., 1.)**2
	tang = np.maximum(ramp(-15., -6., z)*ramp(12., -.5, t), ramp(0., -2.4, t))
	return w+tang*(STOCK-w)


def blunt(t):
	"""Half of what is left of the thickness at the edge itself: the stone never reaches its corner."""
	return .22*ramp(1.7, .2, t)


WORN = .32				# How round the two corners of the spine are, and those of the tang after it.
LOW, NOTCH = -12.6, 2.	# The underside of the tang, and the round where the heel drops from it.


def under(t):
	"""The lower side of the neck between blade and scales."""
	return LOW-(NOTCH-np.sqrt(np.maximum(NOTCH**2-np.clip(t+NOTCH, 0., NOTCH)**2, 0.)))


def stations():
	near = [0., .12, .4, .8, 1.2, 1.7, 2.6, 4., 6., 8.5, 11.5, 15., 19., 23.5, 28.5, 34., 40., 46., 52.]
	far = list(np.arange(58., 170., 6.2))+[170., 174.5, 178.5, 182., 185., 187.7, 190., 192., 193.6, LONG]
	cut = [at+k*wide for at, wide, _ in NICKS for k in (-1.15, -1., -.5, 0., .5, 1., 1.15)]
	t = np.array(sorted(near+cut+[a for a in far if all(abs(a-at) > 2.4 for at, _, _ in NICKS)]))
	return t[np.r_[True, np.diff(t) > .05]]


def grid(rows, cols, flip=False):
	i, j = np.meshgrid(np.arange(rows-1), np.arange(cols-1), indexing="ij")
	a, b, c, d = i*cols+j, i*cols+j+1, i*cols+cols+j, i*cols+cols+j+1
	f = np.concatenate([np.stack((a, b, c), -1).reshape(-1, 3), np.stack((b, d, c), -1).reshape(-1, 3)])
	return f[:, ::-1] if flip else f


class Sheet:
	"""Puts pieces of the surface on the sheet. Places are counted in pixels."""

	def __init__(self): self.parts, self.where = [], []

	def add(self, what, p, uv, f, angle):
		"""angle: up to where a corner is smooth."""
		p, uv = np.asarray(p, float).reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2)
		e = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
		f = f[np.linalg.norm(e, axis=1) > 2e-6]	# Nothing thinner than a hair's shadow.
		f, n = kit().creased(p, f, angle)
		q = np.column_stack((p[f.ravel()], n.reshape(-1, 3), uv[f.ravel()]))
		q, back = np.unique(np.round(q, 4), axis=0, return_inverse=True)
		self.parts.append([q[:, :3], unit(q[:, 3:6]), q[:, 6:], back.reshape(-1, 3)])
		self.where.append(what)


def tidy(p, f, out, whole=False):
	"""Turns the faces so that they look away from a line of points inside; whole: all of them or none."""
	e = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
	wrong = (e*(p[f].mean(1)-out[f].mean(1))).sum(1) < 0.
	if whole: wrong[:] = np.linalg.norm(e[wrong], axis=1).sum() > np.linalg.norm(e[~wrong], axis=1).sum()
	f = f.copy()
	f[wrong] = f[wrong][:, ::-1]
	return f


def blade(s):
	t = np.r_[stations(), LONG+.35]	# At the last one everything has run together: the point is a little blunt.
	neck = np.array([HEEL-FRONT-.35, HEEL-FRONT, -2., -1.4, -.9, -.45, -.15, -.02])	# It ends just behind the front of the wood, where the band of the tang goes on.
	every = np.r_[neck, t]
	x, k0 = HEEL-every, len(neck)
	top = spine(np.clip(every, 0., LONG))
	r = np.minimum(WORN, .45*half(every, top))	# The spine is not sharp, thumbs have pressed on it.
	top = top-r
	point = np.array([x[-1], 0., .5*(spine(LONG)+keen(LONG))])
	low = keen(t)+bevel(t)
	split = (top[k0]-under(0.))/(top[k0]-low[0])	# Where the heel begins, as a share of the whole height.
	low = np.r_[top[:k0]-(top[:k0]-under(neck))/split, low]
	for side, (u0, v0, k) in ((-1., (52., 48., 10.)), (1., (30., 832., 5.))):
		what = "near" if side < 0 else "far"

		def piece(x, y, z, over=0.):
			"""A net over the stations from there on, and its place on the sheet."""
			p = np.stack(np.broadcast_arrays(x[:, None], y, z), -1).copy()
			q = np.stack(np.broadcast_arrays(u0+(HEEL-x[:, None])*k, v0+(12.4-z-over)*k), -1).copy()
			p[-1] = point
			return p.reshape(-1, 3), q.reshape(-1, 2), grid(*p.shape[:2])

		def flat(shares, first):
			z = top[first:, None]+(low-top)[first:, None]*np.array(shares)
			return piece(x[first:], side*half(every[first:, None], z), z)
		up = [0., .10, .24, .40, .58, 1.] if side < 0 else [0., .25, .55, 1.]
		down = [0., .14, .45, .75, 1.] if side < 0 else [0., .5, 1.]
		nets = [flat([a*split for a in up], 0), flat([split+(1.-split)*a for a in down], k0)]
		if side < 0:	# The spine belongs to the side that is seen, the seam lies behind it.
			a = np.linspace(0., np.pi/2, 4)
			w = half(every, top)-r
			y = np.concatenate([-w[:, None]-r[:, None]*np.cos(a), w[:, None]+r[:, None]*np.cos(a[::-1])], 1)
			z = np.concatenate([top[:, None]+r[:, None]*np.sin(a), top[:, None]+r[:, None]*np.sin(a[::-1])], 1)
			far = np.r_["1", np.zeros((len(x), 1)), np.cumsum(np.hypot(np.diff(y, axis=1), np.diff(z, axis=1)), axis=1)]
			nets.append(piece(x, y, z, top[:, None]+far-z))
		at = np.cumsum([0]+[len(p) for p, _, _ in nets])
		p, q, f = [np.concatenate(a) for a in ([n[0] for n in nets], [n[1] for n in nets], [n[2]+i for n, i in zip(nets, at)])]
		core = np.column_stack((p[:, 0], 0.*p[:, 0], np.minimum(p[:, 2], spine(np.clip(HEEL-p[:, 0], 0., LONG))-1.2)))
		s.add(what, p, q, tidy(p, f, core), 48.)
		# The bright cut along the edge, a surface of its own: its border is a corner of the steel.
		# A hand does not hold its angle, so it is a little round, and some of it always meets a lamp.
		z = np.stack((low[k0:], .5*(low[k0:]+keen(t)), nicked(t)), -1)
		a, b = half(t, z[:, 0]), blunt(t)
		p, q, f = piece(x[k0:], side*np.stack((a, .5*(a+b)+.05*ramp(0., 1.6, t)*ramp(195., 188., t), b), -1), z)
		s.add(what, p, q, tidy(p, f, p*[1., 0., 1.]+[0., 0., .4]), 20.)
	# What closes the neck and the heel, two millimetres wide.
	path = [(a, under(a), half(a, under(a))) for a in neck]+[(0., z, half(0., z)) for z in np.linspace(under(0.), low[k0], 7)]
	path = np.array(path+[(a, keen(a), blunt(a)) for a in t[t < 1.75]], float)
	far = np.r_[0., np.cumsum(np.hypot(np.diff(path[:, 0]), np.diff(path[:, 1])))]
	p = np.stack([np.column_stack((HEEL-path[:, 0], k*path[:, 2], path[:, 1])) for k in (-1., 1.)], 1).reshape(-1, 3)
	q = np.stack([np.column_stack((1360.+far*10., 960.+k*path[:, 2]*10.)) for k in (-1., 1.)], 1).reshape(-1, 2)
	s.add("heel", p, q, tidy(p, grid(len(path), 2), p+[-1., 0., 1.]), 50.)


# ---- The handle.

def sides(x):
	"""Upper and lower line of the handle, half of what it is thick and how square it is. The
	middle is what the fingers close on; forward it runs into the blade, at the butt it drops."""
	x = np.asarray(x, float)
	up = OVAL[1]-.75*ramp(-43., FRONT, x)+.25*ramp(38., 47., x)-1.1*ramp(44., 60., x)
	low = -OVAL[1]+.55*ramp(-43., FRONT, x)-3.7*ramp(35., 55., x)
	thick = OVAL[0]-1.35*ramp(-39., FRONT, x)+.55*ramp(38., 52., x)
	return up, low, thick, OVAL[2]+.35*ramp(38., 52., np.abs(x))


END, CORNER = 13., 3.4	# How long the rounding of the butt is, and how square.


def turn(count):
	"""Places along x that lie evenly round the corners of the butt."""
	return BUTT-END*(1.-np.sin(np.linspace(0., np.pi/2, count))**(2./CORNER))


def outline(x):
	"""The same with the butt rounded off: middle, half of what it is high, and how much of its
	thickness over the tang a scale still has."""
	up, low, thick, n = sides(np.minimum(x, BUTT))
	q = np.clip((x-(BUTT-END))/END, 0., 1.)
	d = np.clip((x-(BUTT-7.))/7., 0., 1.)
	return .5*(up+low), .5*(up-low)*(1.-q**CORNER)**(1./CORNER), thick, (1.-d**3.)**(1./3.), n


SOFT, CORNERED = 1.7, 1.5	# How round the front of the scales is over the steel, and at its two corners.


def drawn_in(x):
	"""How far the wood stays behind its own line in front: hands have rounded its corners."""
	d = np.clip(1.-(np.asarray(x, float)-FRONT)/CORNERED, 0., 1.)
	return CORNERED*(1.-np.sqrt(np.maximum(1.-d*d, 0.)))


def section(x, count):
	"""Half a slice of the handle, from the tang over the scale to the tang, even steps."""
	c, h, thick, deep, n = [float(a) for a in outline(x)]
	a = np.linspace(0., np.pi/2, 400)
	y, z = thick*np.sin(a)**(2./n), max(h, 1e-6)*np.cos(a)**(2./n)
	on = y > STOCK
	start = max(h, 1e-6)*max(1.-(STOCK/thick)**n, 0.)**(1./n)
	y, z = np.r_[STOCK, y[on]], np.r_[start, z[on]]
	far = np.r_[0., np.cumsum(np.hypot(np.diff(y), np.diff(z)))]
	k = np.r_[0., min(.24, .05*far[-1]), min(.68, .13*far[-1]), np.linspace(0., far[-1], count//2)[1:]]
	k[3] = max(k[3], 1.5*k[2])
	y, z = np.interp(k, far, y), np.interp(k, far, z)
	y, z = np.r_[y, y[:-1][::-1]], np.r_[z, -z[:-1][::-1]]
	return STOCK+(y-STOCK)*deep, c+z*(1.-float(drawn_in(x))/max(h, 1e-6))


def shrunk(x):
	"""How the wood is rounded against the steel, and how far it has shrunk away from it: the way in, along the
	outline's own normal, for the first three points of a slice and for the last three."""
	a, b = [outline(v)[:2] for v in (min(x, BUTT)-2e-3, min(x, BUTT))]
	out = []
	for k in (1., -1.):
		n = unit(np.array([-k*(b[0]+k*b[1]-a[0]-k*a[1]), k*2e-3]))
		out.append(-.30*np.array([1., .36, .06])[:, None]*n)
	return out


def scale(s):
	for side, count, step, (u0, v0, k) in ((-1., 20, 2.15, (16., 452., 10.)), (1., 12, 4.6, (1366., 452., 5.))):
		soft = SOFT	# The round at its front.
		a = np.linspace(0., np.pi/2, 6 if side < 0 else 5)
		x = np.r_[FRONT+soft*(1.-np.sin(a)), np.arange(FRONT+soft+1.4, -34., step), np.arange(-33., 35., step*1.55), np.arange(35.6, BUTT-END-.7*step, step), turn(15 if side < 0 else 10)]
		x = np.sort(np.unique(np.round(x, 4)))
		less = soft*(1.-np.sqrt(np.maximum(1.-np.clip(1.-(x-FRONT)/soft, 0., 1.)**2, 0.)))
		p = []
		for b, l in zip(x, less):
			y, z = section(b, count)
			m = np.clip((y-STOCK)/max(y.max()-STOCK, 1e-6), 0., 1.)
			p.append(np.column_stack((np.full(len(y), b), side*(y-l*m), z)))
			top, low = shrunk(b)
			p[-1][:3, [0, 2]] += top; p[-1][:-4:-1, [0, 2]] += low
			p[-1][[0, -1], 1] = side*STOCK*.93	# Its rim lies in the steel, one cannot look in between.
		p = np.array(p)
		closed = p[0].copy()	# Its front, down to the tang.
		closed[:, 1] = side*STOCK*.98
		p = np.concatenate((closed[None], p))
		way = np.r_[0., np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).max(1))]
		around = section(0., count)
		around = np.r_[0., np.cumsum(np.hypot(np.diff(around[0]), np.diff(around[1])))]
		q = np.stack(np.meshgrid(u0+way*k, v0+around*k, indexing="ij"), -1)
		f = grid(*p.shape[:2])
		p = p.reshape(-1, 3)
		inside = np.column_stack((np.clip(p[:, 0], FRONT+3., BUTT-7.), 0*p[:, 1], np.clip(p[:, 2], -6., 6.)))
		s.add("wood near" if side < 0 else "wood far", p, q, tidy(p, f, inside, True), 44.)


def stand(x):
	"""How far the steel stands over the line of the wood. In front it is the spine of the blade, and the
	underside of its neck, that simply run on."""
	up, low = sides(FRONT)[:2]
	on = ramp(FRONT, FRONT+7., x)
	return (spine(0.)-up)*(1.-on)+.05*on, (low-LOW)*(1.-on)+.05*on


def tang(s):
	"""The steel all round between the scales: the back of the blade goes on over the whole handle, as wide, as
	round at its corners and as old. The wood has shrunk, so it stands out a little."""
	x = np.r_[FRONT, FRONT+.5, FRONT+1.1, FRONT+2., np.arange(-52., 44., 4.4), turn(13)]
	x = np.unique(np.round(x, 4))
	c, h = outline(x)[:2]
	up, low = stand(x)
	line = np.concatenate((np.column_stack((x, c+h+up)), np.column_stack((x, c-h-low))[::-1][1:]))
	deep = np.r_[drawn_in(x), drawn_in(x)[::-1][1:]]+.62	# Behind the edge of the wood, wherever that is.
	d = np.gradient(line, axis=0)
	d[[0, -1]] = [[1., 0.], [-1., 0.]]
	n = unit(np.column_stack((-d[:, 1], d[:, 0])))
	far = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
	a = np.linspace(0., np.pi/2, 3)
	round_ = np.column_stack((-(STOCK-WORN)-WORN*np.cos(a), -WORN+WORN*np.sin(a)))
	rows = np.concatenate(([[-STOCK, -9.]], round_, round_[::-1]*[-1., 1.], [[STOCK, -9.]]))
	rows[:, 0] *= 1.006	# A hair outside of the neck, which ends in there.
	off = np.where(rows[None, :, 1] < -8., -deep[:, None], rows[None, :, 1]+.006)
	p = np.stack([np.column_stack((line[:, 0]+n[:, 0]*off[:, k], np.full(len(line), y), line[:, 1]+n[:, 1]*off[:, k])) for k, y in enumerate(rows[:, 0])], 1)
	over = np.r_[0., np.cumsum(np.hypot(np.diff(rows[:, 0]), np.diff(np.maximum(rows[:, 1], -.8))))]
	# Two rows on the sheet, the upper and the lower half, but one surface.
	half_ = int(np.argmin(np.abs(far-.5*far[-1])))
	nets, at = [], 0
	for i, (a, b) in enumerate(((0, half_), (half_, len(line)-1))):
		q = np.stack(np.meshgrid(1080.+(far[a:b+1]-far[a])*7., 846.+i*46.+over*8., indexing="ij"), -1)
		nets.append((p[a:b+1].reshape(-1, 3), q.reshape(-1, 2), grid(*q.shape[:2])+at))
		at += len(nets[-1][0])
	p, q, f = [np.concatenate(a) for a in zip(*nets)]
	s.add("tang", p, q, tidy(p, f, np.column_stack((np.clip(p[:, 0], -90., BUTT-6.), 0*p[:, 1], np.clip(p[:, 2], -7., 7.)))), 60.)


def face(x, z):
	"""How far the scale stands from the middle there."""
	up, low, thick, n = sides(x)
	return thick*np.maximum(1.-np.abs((z-.5*(up+low))/(.5*(up-low)))**n, 0.)**(1./n)


def rivets(s):
	"""Their heads were ground off together with the wood and follow its curve. Hands have left them a hair higher."""
	for side, around, rings, (u0, v0, k) in ((-1., 28, (0., 1.6, 2.6, 2.9, ROUND, ROUND+.02), (1414., 700., 15.)), (1., 14, (0., 2.6, ROUND, ROUND+.02), (1800., 690., 8.))):
		for i, at in enumerate(RIVETS):
			lift = np.interp(rings, (0., 1.6, 2.6, 2.9, ROUND, ROUND+.02), (.115, .105, .080, .058, .030, -.30))
			a = np.linspace(0., 2*np.pi, around, endpoint=False)
			ring = np.array([(at+r*np.cos(a), r*np.sin(a)) for r in rings]).transpose(0, 2, 1)
			mid = float(.5*(sides(at)[0]+sides(at)[1]))*.6
			y = face(ring[..., 0], ring[..., 1]+mid)+lift[:, None]
			p = np.stack((ring[..., 0], side*y, ring[..., 1]+mid), -1)
			wide = np.array(rings)+np.r_[np.zeros(len(rings)-1), .25]	# The rim has a place of its own on the sheet.
			q = np.stack((u0+i*(110. if side < 0 else 60.)+wide[:, None]*np.cos(a)*k, v0-wide[:, None]*np.sin(a)*k), -1)
			r, j = np.meshgrid(np.arange(len(rings)-1), np.arange(around), indexing="ij")
			b = (j+1) % around
			f = np.concatenate((np.stack((r*around+j, r*around+b, r*around+around+j), -1).reshape(-1, 3), np.stack((r*around+b, r*around+around+b, r*around+around+j), -1).reshape(-1, 3)))
			p, q = p.reshape(-1, 3), q.reshape(-1, 2)
			s.add("rivet near" if side < 0 else "rivet far", p, q, tidy(p, f, p*0.+[at, 0., mid]), 50.)


# ---- What it looks like.

class Steel:
	"""Fifty years on one side of the blade: what onions, meat and dish water have left on the
	steel and what stone and cloth have taken off again. Asked for by t and z."""
	FROM, TO, STEP = (-126., -30.), (202., 22.), .1

	def __init__(self, seed):
		self.seed = seed
		self.shape = tuple(int(round((self.TO[i]-self.FROM[i])/self.STEP)) for i in (1, 0))
		t, z = np.meshgrid(self.FROM[0]+(np.arange(self.shape[1])+.5)*self.STEP, self.FROM[1]+(np.arange(self.shape[0])+.5)*self.STEP)
		rng = np.random.default_rng(seed)
		big, mid, small, grain = self.cloud(1, 70., 2.1), self.cloud(2, 19., 1.9), self.cloud(3, 5., 1.4), self.cloud(4, .9, .7)
		hue, ebb, wiped, slow, cloth = self.cloud(5, 50., 2.3), self.cloud(6, 30., 2.4), self.cloud(7, 1.6, 1.1, 24.), self.cloud(10, 45., 2.6), self.cloud(11, 5., 1.3, 20.)
		on, low, cut = np.clip(t, 0., LONG), z-keen(t), bevel(np.clip(t, 0., LONG))
		tall = np.maximum(spine(on)-keen(on), 1.)
		high = np.maximum(spine(on)-z, 0.)
		hand = np.exp(-np.maximum(t, 0.)/30.)	# Where the cloth never gets, close to the handle.
		# So far it goes into the meat. Above that line it is browner, below it blue and grey.
		line = low-tall*.56-2.6*slow-1.1*mid
		above = ramp(-1.6, 1.6, line)
		age = .60+.12*big+.075*mid+.035*small+.065*wiped+.075*cloth+.24*hand+.10*above-.36*ramp(10., 1.2, low)*(1.-.4*hand)-.08*ramp(135., 195., t)
		# Every cook leaves a rim where the juice has dried, sharp on one side.
		dried = sum(k*np.exp(-np.maximum(c-a, 0.)/.012)*np.exp(-np.maximum(a-c, 0.)/wide) for a, c, k, wide in ((line/3., 0., .8, .22), (ebb, .22, 1., .10), (ebb, -.40, .8, .09), (hue, .35, .6, .08), (mid, .62, .7, .12)))
		age = age+.085*dried*ramp(-1., .3, small+.4*grain)
		freckle = ramp(.84, .95, self.cloud(8, 1.3, .8)+.10*mid+.12*hand+.05*above-.08*ramp(9., 2., low))
		# Along the blade it has been wiped, across the edge it has been whetted.
		hair = self.lines(rng, 2600, (5., 60.), 2.2, .55)
		deep = self.lines(rng, 150, (6., 70.), 7., 1.)
		stone = self.whetted(rng, low, t)
		bare = np.clip(.46*hair*ramp(-1., .3, wiped)+.80*deep+.60*stone, 0., 1.)*(1.-.35*hand)
		age = np.clip(age-.10*hair-.25*bare, 0., 1.)
		tone = np.array([(0., .462, .462, .456), (.25, .338, .345, .348), (.50, .224, .235, .246), (.72, .143, .156, .172), (.88, .094, .103, .116), (1., .060, .064, .070)])
		c = np.stack([np.interp(age, tone[:, 0], tone[:, i]) for i in (1, 2, 3)], -1)
		# Brown where it was wet for long, blue where it was hot meat.
		way = np.clip(.55*hue+.55*(2.*above-1.)*ramp(150., 60., t)+.45*hand+.15*mid, -1., 1.)*ramp(.10, .45, age)
		c = c*np.where(way[..., None] > 0., 1.+way[..., None]*np.array([.235, .015, -.270]), 1.-way[..., None]*np.array([-.060, -.005, .070]))
		c = c*(1.+.05*grain+.04*small+.05*wiped)[..., None]
		c = c*(1.-.45*freckle)[..., None]+np.array([.034, .022, .014])*(.45*freckle)[..., None]
		clean = np.array([.560, .545, .515])
		c = c+(clean*.86-c)*(.55*bare)[..., None]
		rough = .305+.165*age+.035*small+.03*grain+.18*freckle-.03*wiped
		h = -.010*freckle-.0065*bare-.0025*hair+.0015*grain+.0012*small
		metal = 1.-.36*age-.25*freckle
		# The cut itself has seen nothing but the stone.
		fresh = ramp(cut+.10, cut-.10, low)
		soft = ramp(cut+1.5, cut, low)*(1.-fresh)
		across = self.cloud(9, .55, .6, .14)
		c = c+(clean-c)*(.30*soft)[..., None]
		c = c*(1.-fresh)[..., None]+(np.array([.740, .725, .700])*(1.+.10*across+.05*small)[..., None])*fresh[..., None]
		rough = rough*(1.-fresh)+(.195+.045*across+.03*small)*fresh
		metal = metal*(1.-fresh)+fresh
		h = h*(1.-fresh)+.0016*across*fresh
		self.maps = [c[..., 0], c[..., 1], c[..., 2], rough, metal, h, age]

	def cloud(self, seed, size, beta, long=1.):
		"""Noise whose largest pieces are that many millimetres wide, and longer along the blade."""
		h, w = self.shape
		return kit().noise(self.shape, self.seed*100+seed, beta, (w/h, long), w*self.STEP/size)

	def draw(self, rows):
		"""Fine lines (t, z, length, lean, strength), drawn twice as large so that they are soft."""
		from PIL import Image, ImageDraw
		h, w = self.shape
		im = Image.new("L", (w*2, h*2), 0)
		d = ImageDraw.Draw(im)
		k = 2./self.STEP
		for t, z, long, lean, strong in sorted(rows, key=lambda r: r[4]):
			x, y = (t-self.FROM[0])*k, (z-self.FROM[1])*k
			# Each fades in and out: three pieces, the middle one the brightest.
			dx, dy = long*np.cos(lean)*k, long*np.sin(lean)*k
			for a, b, s in ((0., 1., .45), (.18, .85, .75), (.36, .66, 1.)): d.line((x+dx*a, y+dy*a, x+dx*b, y+dy*b), fill=int(255*strong*s), width=1)
		return np.asarray(im.resize((w, h), Image.BOX), np.float32)/255.*1.9

	def lines(self, rng, count, long, lean, strong):
		t, z = rng.uniform(-20., LONG+5., count), rng.uniform(-26., 14., count)
		return np.clip(self.draw(np.column_stack((t, z, rng.uniform(*long, count)*rng.uniform(.3, 1., count), np.radians(rng.normal(0., lean, count)), strong*rng.uniform(.25, 1., count)**1.5))), 0., 1.)

	def whetted(self, rng, low, t):
		"""Where the stone has slipped over the shoulder of the cut: short lines side by side."""
		rows = []
		for _ in range(150):
			at, lean = rng.uniform(4., LONG-8.), np.radians(rng.normal(27., 6.))
			long, strong = rng.uniform(2.5, 8.), rng.uniform(.25, .9)
			for _ in range(rng.integers(3, 12)):
				a = at+rng.uniform(-3.5, 3.5)
				rows.append((a, float(keen(a))+rng.uniform(.4, 1.6), long*rng.uniform(.5, 1.), lean+rng.normal(0., .02), strong*rng.uniform(.4, 1.)))
		return np.clip(self.draw(rows), 0., 1.)*ramp(8., 2.5, low)

	def __call__(self, t, z):
		from scipy.ndimage import map_coordinates
		at = np.stack(((z-self.FROM[1])/self.STEP-.5, (t-self.FROM[0])/self.STEP-.5))
		m = [map_coordinates(a, at, order=1, mode="nearest") for a in self.maps]
		return np.stack(m[:3], -1), m[3], m[4], m[5], m[6]


WAYS = unit(np.random.default_rng(77).normal(size=(256, 3)))


def drawn(i, j, k, seed):
	"""A number that belongs to a cell of space, from 0 to 2**32."""
	n = (i*374761393+j*668265263+k*1440662683+seed*1274126177) & 0xffffffff
	n = ((n ^ (n >> 13))*1103515245) & 0xffffffff
	return ((n ^ (n >> 16))*2654435769) & 0xffffffff


def wave(p, seed):
	"""Even noise of a place in space, about -1 to 1, one bump to the unit."""
	i = np.floor(p).astype(np.int64)
	f = p-i
	u = f*f*f*(f*(f*6.-15.)+10.)
	out = np.zeros(p.shape[:-1])
	for a in (0, 1):
		for b in (0, 1):
			for c in (0, 1):
				g = WAYS[drawn(i[..., 0]+a, i[..., 1]+b, i[..., 2]+c, seed) >> 24]
				w = (u[..., 0] if a else 1.-u[..., 0])*(u[..., 1] if b else 1.-u[..., 1])*(u[..., 2] if c else 1.-u[..., 2])
				out += w*((f-[a, b, c])*g).sum(-1)
	return out*1.7


def waves(p, seed, octaves=3):
	return sum(wave(p*2.**k, seed+k)*.5**k for k in range(octaves))/sum(.5**k for k in range(octaves))


def walnut(p, seed, heart):
	"""Colour, roughness and height of a dark board with its heart over there. Rings, fibres and
	vessels are where they are in the wood: the shape of the handle cuts them open."""
	x, y, z = p[..., 0], p[..., 1], p[..., 2]
	slow = np.stack((x/70., y/22., z/22.), -1)
	y = y+.030*x+1.5*wave(slow, seed)+.25*wave(slow*3.1, seed+1)
	z = z-.016*x+1.3*wave(slow+7.3, seed+2)+.20*wave(slow*3.3, seed+3)
	r = np.hypot(y-heart[0], z-heart[1])+.16*wave(np.stack((x/9., y/2., z/2.), -1), seed+4)
	k = r/1.55+.75*wave(np.stack((0.*x, r/5., 0.*x), -1), seed+5)
	ring = np.floor(k).astype(np.int64)
	k = k-ring
	own = lambda n: (drawn(ring, 0*ring+n, 0*ring, seed)/4294967296.)
	late = ramp(.25+.3*own(1), .90, k)*ramp(1., .90, k)*(.25+.75*own(2))	# Slowly darker, then lighter again.
	fibre = waves(np.stack((x/14., y/.42, z/.42), -1), seed+6, 3)
	tone = waves(np.stack((x/40., y/8., z/8.), -1), seed+9, 3)
	streak = ramp(.10, .75, waves(np.stack((x/34., y/1.1, z/1.1), -1), seed+14, 3))	# Dark stripes that come and go.
	# Vessels: thin tubes along the grain, more of them where a ring begins.
	cell = .40
	i, j = np.floor(y/cell).astype(np.int64), np.floor(z/cell).astype(np.int64)
	pore = np.zeros(x.shape)
	for a in (-1, 0, 1):
		for b in (-1, 0, 1):
			h = lambda n: drawn(i+a, j+b, 0*i+n, seed+20)/4294967296.
			wide = .030+.045*h(3)
			d = np.hypot(y-(i+a+.15+.7*h(1))*cell, z-(j+b+.15+.7*h(2))*cell)
			# No vessel runs through the whole board: each is cut here and there.
			cut = ramp(-.35, .15, wave(np.stack((x/7.+31.*h(5), 9.*h(6)+0.*x, 0.*x), -1), seed+31))
			pore = np.maximum(pore, ramp(wide+.055, wide-.03, d)*(h(4) < .22+.36*ramp(.55, .05, k))*cut)
	light, dark = np.array([.082, .0425, .0230]), np.array([.027, .0145, .0096])
	c = light+(dark-light)*np.clip(.40*late+.14*own(3)+.62*streak-.04, 0., 1.)[..., None]
	c = c*(1.+.28*tone+.15*fibre)[..., None]
	return c, late, fibre, pore, tone


# Where the handle has been knocked: place along x and z, half as long, half as wide, how it lies, how deep.
KNOCKS = {True: ((-52.6, 7.4, 1.5, .42, .5, .16), (-38.5, -5.2, 1.1, .30, 1.2, .11), (-50.2, -8.6, .8, .55, 2.3, .13), (52.3, -8.8, 1.7, .50, .35, .17), (49.0, 4.6, .9, .42, 1.9, .12), (56.2, -3.4, 1.0, .60, 1.1, .15), (39.4, 9.2, 1.4, .26, .15, .10), (-31.0, 9.6, 1.6, .22, 2.9, .08)),
	False: ((-51.0, -6.0, 1.4, .45, .8, .15), (47.0, 3.0, 1.2, .50, 2.0, .15), (54.0, -8.0, .9, .6, 1.3, .14))}


def handled(p, near):
	"""The same after fifty years of wet hands. Where they close it is almost black, its pores are full and it
	shines like leather; at the edges, in front and at the butt it is rubbed down to paler wood that has gone
	grey and dry; in every corner sits dirt."""
	c, late, fibre, pore, tone = walnut(p, 300 if near else 500, (33., 66.) if near else (-36., -62.))
	x, y, z = p[..., 0], np.abs(p[..., 1]), p[..., 2]
	worn = waves(np.stack((x/9., y/5., z/5.), -1), 700+near, 3)
	blot = waves(np.stack((x/17., y/9., z/9.), -1), 720+near, 3)
	rag = waves(np.stack((x/2.6, y/1.1, z/1.1), -1), 740+near, 2)
	up, low = sides(x)[:2]
	mid, tall = .5*(up+low), .5*(up-low)
	grip = ramp(-55., -42., x+4.*worn)*ramp(55., 43., x+4.*worn)
	# What sticks out is rubbed: both long edges, the corners in front, the round of the butt.
	brink = np.maximum.reduce([ramp(.86, .99, np.abs(z-mid)/tall+.05*worn+.02*rag), .85*ramp(FRONT+2.2, FRONT+.5, x+.7*worn+.3*rag), .70*ramp(BUTT-7., BUTT-1., x+2.*worn+.4*rag)])
	brink = brink*(1.-.45*grip)*np.clip(.75+.55*blot+.25*rag, .15, 1.)
	dry = np.clip(.85*(1.-grip)+.25*worn, 0., 1.)*(1.-.4*brink)
	full = np.clip(.35+.65*grip+.20*blot-.35*brink, 0., 1.)	# How far grease has filled it.
	c = c*(1.-.70*pore*(1.-.55*full))[..., None]
	c = c*(1.-(.34*grip+.16*np.clip(blot, -.6, 1.)*(.4+.6*grip)))[..., None]
	pale = c.mean(-1, keepdims=True)*np.array([1.50, 1.02, .68])*1.30+np.array([.036, .023, .0140])
	c = c+(pale-c)*(.60*brink)[..., None]
	grey = c.mean(-1, keepdims=True)
	c = c+(grey*np.array([1.14, 1.02, .87])*1.12+.004-c)*(.38*dry)[..., None]
	seam = np.exp(-np.maximum(y-STOCK, 0.)/.30)
	front = np.exp(-np.maximum(x-FRONT, 0.)/.22)*ramp(SOFT+2.6, SOFT+.6, y)	# In front, down where it meets the blade.
	spot = np.min([np.hypot(x-at, z-.3*(sides(at)[0]+sides(at)[1])) for at in RIVETS], axis=0)
	ring = np.exp(-np.maximum(spot-ROUND, 0.)/.10)
	halo = np.exp(-np.maximum(spot-ROUND, 0.)/.9)*np.clip(.6+.6*rag, 0., 1.)	# Green and black have crept out of the brass.
	dirt = np.clip(np.maximum.reduce([.90*seam, .95*front, .85*ring, .28*halo])+.16*ramp(.15, .8, worn)*grip, 0., .95)
	c = c*(1.-.78*dirt)[..., None]+np.array([.013, .010, .0075])*(.6*dirt)[..., None]
	# A crack has run from the front into the first rivet, along the grain.
	way = 2.1+.035*(x-FRONT)+.22*wave(np.stack((x/3.1, 0.*x, 0.*x), -1), 41)
	crack = np.exp(-((z-way)/.060)**2)*ramp(RIVETS[0]-3.2, RIVETS[0]-4.4, x)*ramp(FRONT+.2, FRONT+.8, x) if near else 0.*x
	c = c*(1.-.80*crack)[..., None]
	dent, rim = np.zeros(x.shape), np.zeros(x.shape)
	h = np.zeros(x.shape)
	for ax, az, a0, b0, turn_, deep in KNOCKS[bool(near)]:
		a, b = (x-ax)*np.cos(turn_)+(z-az)*np.sin(turn_), (z-az)*np.cos(turn_)-(x-ax)*np.sin(turn_)
		q = np.sqrt((a/a0)**2+(b/b0)**2)*(1.+.12*rag)
		dent = np.maximum(dent, np.exp(-q**2)); h = h-deep*np.exp(-q**2)
		rim = np.maximum(rim, np.exp(-((q-1.5)/.35)**2)*ramp(-.3, .6, b/b0))
	rng = np.random.default_rng(4 if near else 5)
	scar = np.zeros(x.shape)	# And fine scratches from the drawer.
	for _ in range(30):
		at, turn_ = np.array([rng.uniform(FRONT, BUTT), rng.uniform(-14., 13.)]), rng.uniform(0., np.pi)
		a, b = (x-at[0])*np.cos(turn_)+(z-at[1])*np.sin(turn_), (z-at[1])*np.cos(turn_)-(x-at[0])*np.sin(turn_)
		scar = np.maximum(scar, rng.uniform(.25, .9)*np.exp(-(a/rng.uniform(.8, 3.2))**4-(b/rng.uniform(.035, .075))**2))
	scar = scar*(1.-.55*grip)
	c = c*(1.-.50*dent)[..., None]+np.array([.060, .042, .028])*(.35*rim+.22*scar*(1.-dirt))[..., None]
	rough = .43-.135*full+.06*dry+.05*brink+.025*fibre*(1.-.7*full)+.12*pore*(1.-full)+.22*dirt*(1.-.7*halo)+.05*np.clip(blot, -1., 1.)+.03*rag+.10*scar
	h = h+.010*late*(1.-.6*full)+.005*fibre*(1.-.75*full)-.045*pore*(1.-.85*full)-.10*crack-.012*scar+.030*worn+.004*rag
	return c, rough, 0.*x, h, 1.-.45*np.maximum.reduce([.9*seam, .8*front, .5*ring, .5*pore*(1.-full), crack, .4*dent])


def brass(p, at, seed):
	"""Dull, polished a little round by hands because the wood beside it wears faster, and dark at its rim, where the wood keeps the wet."""
	q = np.stack(((p[..., 0]-at[0]), 0.*p[..., 0]+seed, (p[..., 2]-at[1])), -1)
	r = np.hypot(q[..., 0], q[..., 2])
	a, b = waves(q/1.7, 800+seed, 3), waves(q/.30, 810+seed, 2)
	rub = np.zeros(r.shape)
	rng = np.random.default_rng(900+seed)
	for _ in range(16):
		turn_, off = rng.normal(0., .3), rng.uniform(-3., 3.)
		rub = np.maximum(rub, rng.uniform(.1, .5)*np.exp(-((q[..., 2]*np.cos(turn_)-q[..., 0]*np.sin(turn_)-off)/.045)**2))
	old = np.clip(.42+.40*a+.10*b+.62*ramp(1.7, 2.95, r+.35*a)-.30*rub, 0., 1.)
	c = np.array([.330, .232, .112])+(np.array([.088, .060, .034])-np.array([.330, .232, .112]))*old[..., None]
	edge = ramp(2.86, 2.99, r)
	c = c*(1.-.72*edge)[..., None]
	return c, .29+.15*old+.04*b+.15*edge, .92-.30*old-.3*edge, -.050*r*r-.05*ramp(2.5, 3., r)-.004*rub+.004*a, 1.-.45*edge


def spread(s):
	"""For every pixel of the sheet: which piece lies there, the place in space, the normal, the
	way u runs on it, and how far in space one pixel along u and along v leads."""
	from skin_lean import tangents
	h, w = SIZE
	which = np.full(SIZE, -1, int)
	at, n, t, du, dv = [np.zeros(SIZE+(k,), np.float32) for k in (3, 3, 4, 3, 3)]
	for k, (p, nn, q, f) in enumerate(s.parts):
		tt = tangents(p, nn, q/[w, h]*[1., -1.], f)
		for a in f:
			v = q[a]
			e = np.array([v[1]-v[0], v[2]-v[0]])
			det = e[0, 0]*e[1, 1]-e[0, 1]*e[1, 0]
			if abs(det) < 1e-9: continue
			lo, hi = np.floor(v.min(0)-.5).astype(int), np.ceil(v.max(0)+.5).astype(int)
			x, y = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], w)), np.arange(max(lo[1], 0), min(hi[1], h)))
			dx, dy = x+.5-v[0, 0], y+.5-v[0, 1]
			b, c = (dx*e[1, 1]-dy*e[1, 0])/det, (dy*e[0, 0]-dx*e[0, 1])/det
			on = (b > -1e-6) & (c > -1e-6) & (b+c < 1.+1e-6)
			if not on.any(): continue
			x, y, b, c = x[on], y[on], b[on][:, None], c[on][:, None]
			mix = lambda m: m[a[0]]*(1.-b-c)+m[a[1]]*b+m[a[2]]*c
			which[y, x], at[y, x], n[y, x], t[y, x] = k, mix(p), mix(nn), mix(tt)
			g, m = p[a[1]]-p[a[0]], p[a[2]]-p[a[0]]
			du[y, x], dv[y, x] = (g*e[1, 1]-m*e[0, 1])/det, (m*e[0, 0]-g*e[1, 0])/det
	return which, at, n, t, du, dv


def bare(t):
	"""Where along its back the steel has been rubbed, 0 to 1: long stretches, broken here and there."""
	at = np.stack((np.asarray(t, float), 0.*t, 0.*t), -1)
	return np.clip(.25+1.5*wave(at/17.+3.3, 71)+.55*wave(at/5.3, 72), 0., 1.)*ramp(-.62, .10, wave(at/1.55, 73))


def polished(t):
	"""The same on the tang, where the hand slides over it: few places, long and soft at their ends."""
	at = np.stack((np.asarray(t, float), 0.*t, 0.*t), -1)
	return ramp(.10, .75, wave(at/21.+8.1, 75)+.30*wave(at/6.1, 76))*(.8+.2*wave(at/1.9, 77))


def rubbed(c, rough, metal, how):
	"""Bare steel full of the finest scratches: it scatters what little light there is instead of mirroring one place."""
	how = np.clip(how, 0., 1.)
	return c+(np.array([.600, .580, .545])-c)*how[..., None], rough+(.47-rough)*how, metal+(.42-metal)*how


def paint(s):
	which, p, n, t, du, dv = spread(s)
	# Beyond its border every piece goes on as it was there, so that smaller copies stay clean.
	i, j = distance_transform_edt(which < 0, return_distances=False, return_indices=True)
	which, p, n, t, du, dv = [a[i, j] for a in (which, p, n, t, du, dv)]
	colour, (rough, metal, high, open_) = np.zeros(SIZE+(3,)), [np.ones(SIZE) for _ in range(4)]
	sides_ = {-1.: Steel(1), 1.: Steel(2)}
	rows, cols = np.mgrid[:SIZE[0], :SIZE[1]]+.5
	seen = 0
	for k, what in enumerate(s.where):
		on = which == k
		q = p[on].astype(float)
		if what in ("near", "far"):
			# On the sheet the blade is flat and its spine folded up beside it.
			u0, v0, scale_ = (52., 48., 10.) if what == "near" else (30., 832., 5.)
			away, up_ = (cols[on]-u0)/scale_, 12.4-(rows[on]-v0)/scale_
			c, r, m, h, _ = sides_[-1. if what == "near" else 1.](away, up_)
			# Where the wood begins a dark line of old fat has stayed, and little light gets in there.
			d = np.maximum(FRONT-HEEL+away, 0.)+np.maximum(sides(FRONT)[1]-up_, 0.)
			d = d+.12*waves(np.stack((away/1.3, up_/1.3, 0.*away), -1), 60, 2)
			grime = .80*np.exp(-np.maximum(d, 0.)/.42)
			c = c*(1.-grime)[:, None]+np.array([.020, .015, .011])*grime[:, None]
			r, m, o = r+(.62-r)*grime, m*(1.-.8*grime), 1.-.45*np.exp(-np.maximum(d, 0.)/1.6)
			if what == "near":	# Its spine is folded up beside it. Both corners are bare where cloth, hand and drawer rub.
				far = up_-(spine(np.clip(away, 0., LONG))-WORN)
				wide = 2.*half(np.clip(away, 0., LONG), spine(np.clip(away, 0., LONG))-WORN)
				rub = np.maximum(np.exp(-((far-.27)/.24)**2), .8*np.exp(-((far-wide+.13)/.24)**2)+.22*ramp(.4, .6, far))
				c, r, m = rubbed(c, r, m, rub*bare(away)*ramp(LONG+1., LONG-14., away))
		elif what in ("heel", "tang"):
			if what == "heel": c, r, m, h, _ = sides_[-1.](HEEL-q[:, 0], q[:, 2])
			else: c, r, m, h, _ = sides_[-1.](HEEL-q[:, 0]-(13.-np.abs(q[:, 2])), 8.*np.clip(q[:, 2]/6., -1., 1.)+q[:, 1])	# Along the strip and across it.
			o = np.ones(len(q))
			if what == "tang":	# The same steel as the blade's. A few places are rubbed, and dirt sits where the wood begins.
				wall = ramp(.985, 1.003, np.abs(q[:, 1])/STOCK)
				corner = np.exp(-((np.abs(q[:, 1])/STOCK-.88)/.13)**2)
				run = HEEL-q[:, 0]+90.*(q[:, 2] < 0.)	# How far along the strip, the lower half after the upper one.
				c, r, m = rubbed(c, r, m, .12+.07*wave(np.stack((run/8., 0.*run, 0.*run), -1), 78)+.05*wave(np.stack((run/2.3, q[:, 1]/1.4, 0.*run), -1), 79)+(.10+.30*corner)*polished(run))
				c = c*(1.-.85*wall)[:, None]+np.array([.013, .010, .0075])*wall[:, None]
				r, m, o = r+(.70-r)*wall, m*(1.-.85*wall), 1.-.55*wall
		elif what.startswith("wood"): c, r, m, h, o = handled(q, what == "wood near")
		else:
			at = min(RIVETS, key=lambda a: abs(a-np.median(q[:, 0])))	# Not the mean: beyond the rim the piece goes on, farther to one side.
			seen += 1
			c, r, m, h, o = brass(q, [at, .3*(sides(at)[0]+sides(at)[1])], seen)
		colour[on], rough[on], metal[on], high[on], open_[on] = c, r, m, h, o
	# From heights on the sheet to the slope in space, and that along and across the tangents.
	hu, hv = .5*(np.roll(high, -1, 1)-np.roll(high, 1, 1)), .5*(np.roll(high, -1, 0)-np.roll(high, 1, 0))
	other = lambda a: a != which
	border = other(np.roll(which, 1, 1)) | other(np.roll(which, -1, 1)) | other(np.roll(which, 1, 0)) | other(np.roll(which, -1, 0))
	hu[border], hv[border] = 0., 0.
	aa, ab, bb = (du*du).sum(-1), (du*dv).sum(-1), (dv*dv).sum(-1)
	det = np.maximum(aa*bb-ab*ab, 1e-12)
	lean = du*((bb*hu-ab*hv)/det)[..., None]+dv*((aa*hv-ab*hu)/det)[..., None]
	along = unit(t[..., :3])
	across = np.cross(unit(n), along)*np.sign(t[..., 3:])
	kit().save("knife", colour, np.clip(rough, .16, .95), (lean*along).sum(-1), -(lean*across).sum(-1), open_, np.clip(metal, 0., 1.), np.ones(SIZE))


def knife():
	s = Sheet()
	blade(s)
	scale(s)
	tang(s)
	rivets(s)
	paint(s)
	return [(p, n, q/[SIZE[1], SIZE[0]], f, 0.) for p, n, q, f in s.parts]
