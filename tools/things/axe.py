"""The fire axe out of the red case at Bellwether Elementary: a pick-head axe of the smaller
size, bought in 1951. Millimetres as in model.py: x along the handle with the head at -x, the
blade to -z, the pick to +z, 0 in the middle of the grip. The eye sees it from -y.

    python tools/things/model.py axe

Head, handle, end grain and wedge are one mesh on one sheet. Everything that is painted on
it is worked out in space, at the place where a texel lies on the axe, and never on the
sheet: chips, grain and dirt run over every cut of the unwrap. What the sheets hold is
said in model.py.
"""
import importlib.util
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.spatial import cKDTree
from skin_hand import ramp, unit

SIZE = 2048
bell = lambda q: np.exp(-q*q)


def kit():
	"""model.py beside this file. The desk has one of the same name, and it comes first."""
	found = importlib.util.spec_from_file_location("things_model", Path(__file__).with_name("model.py"))
	m = importlib.util.module_from_spec(found)
	found.loader.exec_module(m)
	return m


def curve(places, soft):
	"""An even line through a few places, as a function."""
	x, y = np.array(places, float).T
	t = np.linspace(x[0], x[-1], int((x[-1]-x[0])/.2)+1)
	v = PchipInterpolator(x, y)(t)
	k = min(int(5.*soft/.2)+1, len(v)-1)
	# Turned about its ends, so that it keeps its slope there.
	v = np.r_[2.*v[0]-v[k:0:-1], v, 2.*v[-1]-v[-2:-k-2:-1]]
	v = gaussian_filter1d(v, soft/.2)[k:-k]
	return lambda q: np.interp(q, t, v)


# ------------------------------------------------------------------ the shape of the head
EDGE, POINT = -123.5, 111.5		# Where blade and pick end.
TOP = curve([(-126., 317.6), (-116., 316.2), (-95., 312.9), (-70., 310.2), (-45., 309.1), (-20., 309.), (12., 309.), (27., 308.), (44., 303.4), (68., 293.2), (91., 282.4), (111.5, 273.6)], 4.)
LOW = curve([(-126., 188.), (-112., 201.6), (-100., 212.6), (-84., 225.4), (-64., 237.2), (-45., 243.8), (-24., 246.2), (0., 245.6), (20., 246.6), (36., 250.2), (58., 256.6), (82., 261.8), (100., 264.6), (111.5, 265.8)], 4.)
WEDGE = curve([(0., .28), (4.7, 1.86), (11., 2.55), (18., 3.3), (30., 4.4), (55., 6.0), (85., 7.9), (130., 9.6)], .35)
# Half the thickness on the middle line from where the blade begins to swell to the end of the
# pick. The hammer has drawn both out of the block round the eye, in a hollow sweep of thirty
# to forty millimetres.
BODY = curve([(-80., 5.3), (-70., 6.0), (-61., 6.55), (-54., 7.15), (-48., 8.1), (-42., 10.0), (-36., 12.7), (-30., 15.1), (-24., 16.6), (-16., 17.4), (-4., 17.7), (6., 17.5), (14., 16.8), (22., 15.3), (30., 13.2), (37., 11.8), (45., 10.8), (56., 9.7), (68., 8.6), (82., 7.1), (96., 5.5), (105., 4.5), (111.5, 3.9)], 2.5)
CROWN = curve([(-125., .30), (-60., .30), (-34., .17), (0., .13), (40., .13), (111.5, .10)], 6.)	# How much thinner it is above and below than in the middle.
CHAMFER = curve([(20., 3.0), (38., 4.5), (60., 4.3), (80., 3.4), (100., 2.1), (111.5, 1.35)], 3.)	# The pick has eight sides, the four small ones as broad as this.
EYE = (25., 9.6)			# Half the hole for the handle, along z and along y.
OUTER = 2.4					# How square eye and handle are, see oval() in hold.py.
NICKS = [(.19, .8, .9), (.44, .5, .7), (.74, 1.15, 1.3)]	# Place on the edge, depth, half breadth.
SCORES = (9, 12)			# Which scores near and far cheek have, see scores().


def edge_line():
	"""The three lines round the blade: its top, the cutting edge and its lower side, each from
	the corner on, (z, height). The corners have been rounded by hand and stone."""
	z = np.linspace(-116., -36., 400)
	top = np.column_stack((z, TOP(z)))
	z = np.linspace(-111.5, -36., 400)
	low = np.column_stack((z, LOW(z)))
	a, b = top[0], low[0]
	t = np.linspace(0., 1., 600)[:, None]
	out = unit(np.array([b[1]-a[1], a[0]-b[0]]))
	out = out*np.sign(-out[0])
	cut = a+(b-a)*t+out*8.8*4.*t*(1.-t)

	def corner(p, q, k):
		"""p and q leave the same corner. Both get half of its rounding."""
		c = p[0]
		far = lambda r: np.r_[0., np.cumsum(np.linalg.norm(np.diff(r, axis=0), axis=1))]
		i, j = np.searchsorted(far(p), k), np.searchsorted(far(q), k)
		w = np.linspace(0., 1., 41)[:, None]
		arc = (1.-w)**2*p[i]+2.*w*(1.-w)*c+w*w*q[j]
		return np.vstack((arc[20::-1], p[i+1:])), np.vstack((arc[20:], q[j+1:]))
	top, cut = corner(top, cut, 4.2)
	low, back = corner(low, cut[::-1], 5.6)
	return top, back[::-1], low


def along(line, t):
	"""Places on a line by the share of its length."""
	s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
	return np.column_stack([np.interp(np.asarray(t)*s[-1], s, line[:, k]) for k in (0, 1)])


def half_thick(z, h, cut):
	"""Half the thickness of the head at a place seen from its side. The cheeks are crowned: an
	axe with flat ones sticks in the wood."""
	q = np.clip(2.*(TOP(z)-h)/(TOP(z)-LOW(z))-1., -1., 1.)
	middle = WEDGE(cut)+(BODY(z)-WEDGE(cut))*ramp(-78., -54., z)
	return middle*(1.-CROWN(z)*ramp(4., 30., cut)*np.abs(q)**2.2)


TURN = np.radians([0., 30., 60., 90.])


def long_edge(z, limit=1e9):
	"""The four long edges in section, from the narrow side to the cheek: how far below the narrow
	side and how far inside the cheek the four points lie. Round on the blade, a chamfer on the pick."""
	r = min(float(np.interp(z, [-125., -112., -90., -40., 0., 40., 100., 112.], [.4, .8, 1.5, 2.4, 2.6, 2.3, 1.5, 1.3])), limit)
	c, w = float(CHAMFER(z)), float(ramp(18., 40., z))
	bend = np.array([0., .14, .86, 1.16])
	return (1.-w)*r*(1.-np.cos(TURN))+w*c*bend, (1.-w)*r*(1.-np.sin(TURN))+w*c*bend[::-1]


def oval_line(half, count, start=0.):
	"""Points round an eye or a handle at even distances, (y, z). It begins at +y, away from
	whoever carries it, and goes over -z to the side that is seen."""
	a = np.linspace(0., 2.*np.pi, 4001)
	y, z = np.cos(a), -np.sin(a)
	k = (np.abs(y/half[0])**OUTER+np.abs(z/half[1])**OUTER)**(-1./OUTER)
	p = np.column_stack((y*k, z*k))
	s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
	t = (np.arange(count+1)/count+start)*s[-1]
	return np.column_stack([np.interp(t, s, p[:, i]) for i in (0, 1)])


class Mesh:
	"""Pieces with their places on the sheet, in texels, and what they are made of."""
	def __init__(self): self.p, self.uv, self.f, self.of, self.count = [], [], [], [], 0

	def add(self, p, uv, f, of, way):
		"""way: a direction for every point that leads out of the thing."""
		p, uv, f = np.asarray(p, float).reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2), np.asarray(f)
		n = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
		size = np.linalg.norm(n, axis=1)
		f, n = f[size > 1e-7], n[size > 1e-7]
		out = np.broadcast_to(np.asarray(way, float), p.shape)[f].sum(1)
		back = (n*out).sum(1) < 0.
		f[back] = f[back][:, ::-1]
		self.p.append(p); self.uv.append(uv); self.f.append(f+self.count); self.of.append(np.full(len(f), of)); self.count += len(p)


def net(rows, cols):
	i, j = np.meshgrid(np.arange(rows-1), np.arange(cols-1), indexing="ij")
	a = i*cols+j
	return np.concatenate([np.stack((a, a+1, a+cols), -1).reshape(-1, 3), np.stack((a+1, a+cols+1, a+cols), -1).reshape(-1, 3)])


def zipped(a, b, pa, pb):
	"""Faces between two lines of points with different numbers of them."""
	out, i, j = [], 0, 0
	while i < len(a)-1 or j < len(b)-1:
		first = j == len(b)-1 or (i < len(a)-1 and np.linalg.norm(pa[i+1]-pb[j]) < np.linalg.norm(pa[i]-pb[j+1]))
		out.append((a[i], a[i+1], b[j]) if first else (a[i], b[j+1], b[j]))
		i, j = (i+1, j) if first else (i, j+1)
	return np.array(out)


HEAD, HOLE, WOOD, GRAIN, WEDGED, IRON = range(6)
FINE, FAR = 6., 4.08				# Texels to the millimetre on the side that is seen, and on the other.
NEAR_AT, FAR_AT = (12., 176.), (1530., 14.)


def head(m):
	top, cut, low = edge_line()
	tree = cKDTree(cut)
	front = np.array([[-36., TOP(-36.)], [-36., LOW(-36.)]])
	sine = np.sin(np.radians(np.linspace(-90., 90., 15)))
	blade = np.array([0., 2.1, 4.3, 5.3, 10.5, 16., 22., 29., 36., 44., 52., 60., 67.5, 75., 82., 88.6])/88.6
	z = np.r_[-32.4, -29., (EYE[0]+.8)*sine, 29.2, 33., 37.5, 43., 49.5, 57., 66., 75., 84., 92., 99., 105., 109.6, POINT-.95, POINT-.25, POINT]
	shrink = np.r_[np.zeros(len(blade)+len(z)-3), .12, .62, 1.35]	# The point has rounded edges.
	share = np.array([0., .028, .068, .125, .195, .275, .355, .435, .515, .595, .675, .755, .83, .895, .945, .98, 1.])
	t0 = np.linspace(0., 1., 300)
	rows = 1+4+(len(share)-2)+4+1

	def corners(i):
		"""One line over the head, from the top to the lower side: its places and its length."""
		if i < len(blade):
			w = blade[i]
			e, f = along(cut, t0), front[0]+(front[1]-front[0])*t0[:, None]
			a, b = along(top, [w])[0], along(low, [w])[0]
			q = (1.-w)*e+w*f+(1.-t0)[:, None]*a+t0[:, None]*b
			q -= (1.-w)*(1.-t0)[:, None]*top[0]+w*(1.-t0)[:, None]*front[0]+(1.-w)*t0[:, None]*low[0]+w*t0[:, None]*front[1]
		else:
			u = z[i-len(blade)]
			k = shrink[i]
			q = np.column_stack((np.full(300, u), TOP(u)-k+(LOW(u)-TOP(u)+2.*k)*t0))
		return q

	place, side, drawn = [], [], []		# Point for point: (z, height), half the thickness, how far over the edge.
	for i in range(len(blade)+len(z)):
		q = corners(i)
		s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
		at = lambda d: np.column_stack([np.interp(d, s, q[:, k]) for k in (0, 1)])
		thick = lambda d: half_thick(at(d)[:, 0], at(d)[:, 1], tree.query(at(d))[0])-shrink[i]
		mid = q[150, 0]
		up, back = long_edge(mid, .8*float(thick(np.array([2.]))[0]))
		r = up[-1]
		d = np.r_[up, r+share[1:-1]*(s[-1]-2.*r), s[-1]-up[::-1]]
		half = thick(np.clip(d, r, s[-1]-r))
		half[:4] -= back
		half[-4:] -= back[::-1]
		# To the middle, or to the hole for the handle.
		u = abs(mid)/(EYE[0]+.8)
		rim = (EYE[1]+.8)*max(1.-u**OUTER, 0.)**(1./OUTER) if u < 1. else 0.
		place.append(np.vstack((at(d[:1]), at(d), at(d[-1:]))))
		side.append(np.r_[rim, half, rim])
		a = np.r_[np.cumsum(np.hypot(np.diff(up), np.diff(back))[::-1])[::-1], 0.]
		over = np.r_[a[0]+half[0]-rim, a]
		wide = 2.*(a[0]+half[0])
		drawn.append((over, np.r_[a[0]+half[0]+rim, wide-a]))
	place, side = np.array(place), np.array(side)
	n = len(place)

	def sheet(i, j, other):
		"""Where a point lies on the sheet: the cheek flat, top and lower side unrolled from it."""
		at = place[i, np.clip(j, 4, rows-5)]
		over = 0.
		if j < 5 or other and j <= 4: over = -drawn[i][other][min(j, 4)]
		if j > rows-6: over = drawn[i][other][min(rows-1-j, 4)]
		return NEAR_AT[0]+FINE*(at[0]-EDGE), NEAR_AT[1]+FINE*(317.6-at[1]+over)
	near = np.array([[sheet(i, j, 0) for j in range(rows)] for i in range(n)])
	far_ = np.array([[sheet(i, j, 1) for j in range(rows)] for i in range(n)])
	# The other cheek lies on its side, turned by a quarter and not mirrored.
	cheek = np.stack((FAR_AT[0]+FAR*(317.6-place[..., 1]), FAR_AT[1]+FAR*(place[..., 0]-EDGE)), -1)
	solid = lambda sign, i, j: np.stack((-place[i, j][..., 1], sign*side[i, j], place[i, j][..., 0]), -1)
	every, all_rows = np.arange(n), np.arange(rows)
	i, j = np.meshgrid(every, all_rows, indexing="ij")
	middle = np.stack((-(.5*(TOP(place[..., 0])+LOW(place[..., 0]))), 0.*side, place[..., 0]), -1)

	def lay(sign, take, uv, skip=1):
		"""A strip of rows over the whole head. The first line, the edge with its nicks, comes after."""
		p = solid(sign, i[:, take], j[:, take])
		way = p-middle[:, take]
		way[..., 1] = sign*np.maximum(np.abs(way[..., 1]), .2)*3.
		f = net(n, len(take))
		f = f[(f//len(take)).min(1) >= skip]
		# Nothing spans the hole.
		m.add(p, uv[:, take], f, HEAD, way.reshape(-1, 3))
	near_rows = all_rows
	# The other cheek is only seen in a blow: half as many rows.
	coarse = np.unique(np.round(np.linspace(4., rows-5., 9)).astype(int))
	lay(-1., near_rows, near)
	lay(1., all_rows[:5], far_, 0)
	lay(1., all_rows[-5:], far_, 0)
	lay(1., coarse, cheek)
	# The edge: finer than the lines behind it, because of its nicks.
	line = place[0]
	s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
	marks = [(a*s[-1]+b*w, d*k) for a, d, w in NICKS for b, k in ((-1., 0.), (-.25, 1.), (.35, .8), (1.1, 0.))]
	keep = [k for k in range(rows) if min(abs(s[k]-a) for a, _ in marks) > .8 or k in (0, rows-1)]
	stops = np.array(sorted([(s[k], 0., k) for k in keep]+[(a, d, -1) for a, d in marks]))
	q = np.column_stack([np.interp(stops[:, 0], s, line[:, k]) for k in (0, 1)])
	inward = unit(place[1]-place[0])
	q = q+stops[:, 1:2]*np.column_stack([np.interp(stops[:, 0], s, inward[:, k]) for k in (0, 1)])
	thin = np.interp(stops[:, 0], s, side[0])+stops[:, 1]*.38
	for sign, uv in ((-1., near), (1., None)):
		a = np.column_stack((-q[:, 1], sign*thin, q[:, 0]))
		b = solid(sign, np.full(rows, 1), all_rows)
		if sign < 0.:
			take = all_rows
			ua = np.column_stack((NEAR_AT[0]+FINE*(q[:, 0]-EDGE), np.interp(stops[:, 0], s, near[0, :, 1])))
			ub = near[1]
		else:
			take = coarse
			ua = np.column_stack((FAR_AT[0]+FAR*(317.6-q[:, 1]), FAR_AT[1]+FAR*(q[:, 0]-EDGE)))
			ub = cheek[1]
		b, ub = b[take], ub[take]
		f = zipped(np.arange(len(a)), len(a)+np.arange(len(b)), a, b)
		both = np.vstack((a, b))
		m.add(both, np.vstack((ua, ub)), f, HEAD, (both-[-258., 0., -80.])*[.012, 0., .012]+[0., sign, 0.])
	# What is left of the edge itself: three tenths of a millimetre to each side.
	k = len(q)
	a, b = np.column_stack((-q[:, 1], -thin, q[:, 0])), np.column_stack((-q[:, 1], thin, q[:, 0]))
	left = np.column_stack((NEAR_AT[0]+FINE*(q[:, 0]-EDGE), np.interp(stops[:, 0], s, near[0, :, 1])))
	m.add(np.vstack((a, b)), np.vstack((left, left-np.column_stack((FINE*2.*thin, 0.*thin)))), net(2, k), HEAD, (np.vstack((a, b))+[258., 0., 0.])*[.012, 0., 0.]-[0., 0., 1.])
	# The blunt end of the pick.
	take, other = all_rows[1:-1], np.r_[1:4, coarse, rows-4:rows-1]
	a, b = solid(-1., np.full(len(take), n-1), take), solid(1., np.full(len(other), n-1), other)
	base = near[n-1][take][:, 0].max()+FINE*1.2
	end = np.vstack((a, b))
	uv = np.column_stack((base+FINE*(end[:, 1]+4.6), NEAR_AT[1]+FINE*(317.6+end[:, 0])))
	m.add(end, uv, zipped(np.arange(len(a)), len(a)+np.arange(len(b)), a, b), HEAD, [0., 0., 1.])
	# The rim of the hole on top, broken with a file, its wall, and a floor that ends in the wood.
	theta = np.radians(np.linspace(-90., 90., 15))
	ring = []
	for grow, deep in ((.8, 0.), (0., .8), (0., 4.6), (-1.5, 4.8)):
		u, v = np.sin(theta), np.maximum(1.-np.abs(np.sin(theta))**OUTER, 0.)**(1./OUTER)
		zz = np.r_[(EYE[0]+grow)*u, (EYE[0]+grow)*u[-2:0:-1]]
		yy = np.r_[-(EYE[1]+grow)*v, (EYE[1]+grow)*v[-2:0:-1]]
		zz, yy = np.r_[zz, zz[:1]], np.r_[yy, yy[:1]]
		ring.append(np.column_stack((-TOP(zz)+deep, yy, zz)))
	ring = np.array(ring)
	far = np.r_[0., np.cumsum(np.linalg.norm(np.diff(ring[1], axis=0), axis=1))]
	uv = np.stack([np.column_stack((1450.+far*4.6, np.full(len(far), 1268.+d*5.))) for d in (0., 1.1, 4.9, 6.6)])
	m.add(ring, uv, net(4, ring.shape[1]), HOLE, (np.array([-12., 0., 0.])-ring*[0., 1., 1.]).reshape(-1, 3))
	return dict(cut=cut)


# ------------------------------------------------------------------ the handle
TALL = curve([(-256., 25.2), (-246., 26.3), (-237., 26.4), (-224., 24.4), (-204., 20.7), (-180., 17.9), (-150., 16.6), (-120., 16.5), (-92., 16.9), (-72., 17.), (72., 17.), (104., 16.9), (150., 16.2), (210., 15.3), (262., 14.9),
	(300., 15.6), (326., 17.6), (347., 20.6), (364., 23.2), (376., 24.4), (392., 24.8)], 5.)
THICK = curve([(-256., 9.7), (-248., 11.6), (-238., 12.9), (-222., 12.7), (-200., 12.), (-170., 11.4), (-130., 11.1), (-92., 11.4), (-72., 11.5), (72., 11.5), (110., 11.4), (170., 11.1), (240., 10.9), (300., 11.2), (335., 12.2), (362., 13.2), (392., 13.4)], 5.)
SWAY = curve([(-320., 0.), (74., 0.), (112., -.9), (160., -2.9), (205., -3.), (245., .2), (285., 5.6), (316., 8.), (345., 6.), (392., -2.)], 5.)	# To the blade and back again.
SLANT = curve([(-320., 0.), (290., 0.), (340., -.08), (386., -.20), (392., -.20)], 6.)
BUTT = 381.
WEDGE_IN, IRON_IN = (20.6, 1.8), (7.9, 1.45)	# The wooden wedge and the iron one across it: half of length and breadth.
CUT_AT = -11.					# Here the handle is cut in two on the sheet: under the middle finger.
ROUND = 30
FIST = (-53., 46.)				# Between these the rings lie three millimetres apart, for the shade of the fingers.
UPPER = dict(at=(12., 992.), size=(1410., 516.), rows=[-255., -247.5, -241., -234., -225., -214., -201., -186., -168., -148., -126., -104., -84., -67., *np.arange(FIST[0], CUT_AT, 3.), CUT_AT])
LOWER = dict(at=(12., 1528.), size=(1880., 508.), rows=[CUT_AT, *np.arange(CUT_AT+3., FIST[1]+.1, 3.), 60., 78., 100., 122., 144., 166., 188., 210., 232., 253., 273., 292., 309., 324., 337., 348., 358., 367., 374.5])


def ring_at(x, tight=0., back=0.):
	"""The handle's section: its middle sways, and at the butt it is cut aslant."""
	q = oval_line((THICK(x)-tight, TALL(x)-tight), ROUND)
	return np.column_stack((x+back+SLANT(x)*q[:, 1], q[:, 0], q[:, 1]+SWAY(x)))


def handle(m):
	share = np.arange(ROUND+1)/ROUND
	for part in (UPPER, LOWER):
		x = np.array(part["rows"])
		p = [ring_at(a) for a in x]
		stops = list(x)
		if part is LOWER:
			# A rounded edge, and the cut face of the fawn's foot.
			for tight, back in ((.45, 2.1), (1.5, 3.7), (3.2, 4.8), (5.2, 5.2)):
				p.append(ring_at(BUTT-5.2, tight, back)); stops.append(stops[-1]+2.1)
		p, stops = np.array(p), np.array(stops)
		(u0, v0), (w, h) = part["at"], part["size"]
		u = u0+w*(stops-stops[0])/(stops[-1]-stops[0])
		uv = np.stack(np.broadcast_arrays(u[:, None], v0+h*share[None]), -1)
		centre = np.stack((p[..., 0], 0.*p[..., 0], np.broadcast_to(SWAY(p[..., :1].mean(1)), p.shape[:2])), -1)
		m.add(p, uv, net(len(p), ROUND+1), WOOD, (p-centre+(np.arange(len(p)) >= len(x))[:, None, None]*[30., 0., 0.]).reshape(-1, 3))
		if part is LOWER:
			rim = p[-1, :-1]
			c = rim.mean(0)
			q = np.vstack((rim, c+.5*(rim-c)+[.5, 0., 0.], c+[.65, 0., 0.]))
			i = np.arange(ROUND)
			j = (i+1) % ROUND
			f = np.vstack((np.column_stack((i, j, ROUND+i)), np.column_stack((j, ROUND+j, ROUND+i)), np.column_stack((ROUND+i, ROUND+j, np.full(ROUND, 2*ROUND)))))
			m.add(q, np.column_stack((1600.+5.4*(q[:, 2]-c[2]), 1430.+5.4*q[:, 1])), f, WOOD, [1., 0., 0.])
	# The other end stands out of the eye by two millimetres and a half.
	rows = []
	for tight, x in ((.75, -TOP(0.)+5.), (.75, -TOP(0.)-1.4), (1.05, -TOP(0.)-2.2), (1.8, -TOP(0.)-2.5)):
		q = oval_line((EYE[1]-tight, EYE[0]-tight), ROUND)
		rows.append(np.column_stack((np.full(len(q), x), q)))
	rows = np.array(rows)
	put = lambda q: np.column_stack((1740.+7.4*q[:, 2], 1118.+7.4*q[:, 1]))
	wide = [put(rows[-1]+unit(rows[-1]*[0., 1., 1.])*d) for d in (8.5, 2.1, .9, 0.)]
	m.add(rows, np.array(wide), net(4, ROUND+1), GRAIN, (rows*[0., 1., 1.]+[-2., 0., 0.]).reshape(-1, 3))
	rim = rows[-1][:-1]
	q = np.vstack((rim, rim*[1., .5, .55]-[.05, 0., 0.], [[rim[0, 0]-.06, 0., 0.]]))		# Nowhere as high as the wedges.
	i = np.arange(ROUND)
	j = (i+1) % ROUND
	f = np.vstack((np.column_stack((i, j, ROUND+i)), np.column_stack((j, ROUND+j, ROUND+i)), np.column_stack((ROUND+i, ROUND+j, np.full(ROUND, 2*ROUND)))))
	m.add(q, put(q), f, GRAIN, [-1., 0., 0.])
	top = rim[0, 0]
	# The wedge that spreads it, and an iron one driven across.
	for of, long, wide, high, turn, at in ((WEDGED, *WEDGE_IN, .16, 0., (1485., 1322.)), (IRON, *IRON_IN, .24, 52., (1780., 1322.))):
		c, k = np.cos(np.radians(turn)), np.sin(np.radians(turn))
		loop = np.array([(-long, -wide*.78), (long, -wide), (long, wide), (-long, wide*.78)])
		low, mid, up = loop, loop*[.996, .93], loop*[.988, .78]
		q = np.array([[(top+(.3 if a is low else -h), b[1]*c+b[0]*k, b[0]*c-b[1]*k) for b in np.vstack((a, a[:1]))] for a, h in ((low, 0.), (mid, high*.8), (up, high))])
		edge = np.array([0., 2.*long, 2.*long+2.*wide, 4.*long+2.*wide, 4.*long+4.*wide])
		flat = lambda a: np.vstack((a, a[:1]))
		m.add(q, np.stack([np.column_stack((at[0]-20.+edge*3., np.full(5, at[1]+24.+r*4.))) for r in range(3)]), net(3, 5), of, (q*[0., 1., 1.]+[-.3, 0., 0.]).reshape(-1, 3))
		m.add(q[-1][:4], np.column_stack((at[0]+flat(up)[:4, 0]*5.+60., at[1]+flat(up)[:4, 1]*5.)), np.array([(0, 1, 2), (0, 2, 3)]), of, [-1., 0., 0.])


# ------------------------------------------------------------------ colours in space
class Grain:
	"""Even noise from -1 to 1 all through space. It repeats after so many cells, askew."""
	def __init__(self, seed, beta=1.6, n=96, low=1.):
		rng = np.random.default_rng(seed)
		f = np.fft.fftfreq(n)*n
		r = np.sqrt(f[:, None, None]**2+f[None, :, None]**2+(np.fft.rfftfreq(n)*n)[None, None]**2)
		v = np.fft.irfftn(np.fft.rfftn(rng.normal(size=(n,)*3))*np.where(r < low, 0., np.maximum(r, low)**-beta), s=(n,)*3)
		order = np.sort(v.ravel()[::11])
		self.v = np.interp(v, order, np.linspace(-1., 1., len(order))).astype(np.float32)
		self.turn = np.linalg.qr(rng.normal(size=(3, 3)))[0]
		self.off = rng.uniform(0., n, 3)

	def __call__(self, p, cell, fine=1):
		"""cell: millimetres from one value to the next, for all ways or for x, y and z."""
		q = (p/np.asarray(cell, float))@self.turn.T+self.off
		return map_coordinates(self.v, q.T, order=fine, mode="grid-wrap")


def raster(q, f, size=SIZE):
	"""For every texel the face that lies on it and where in it."""
	who, inside = np.full((size, size), -1, np.int32), np.zeros((size, size, 3), np.float32)
	for k, (a, b, c) in enumerate(q[f]-.5):
		low, high = np.maximum(np.ceil(np.minimum(np.minimum(a, b), c)-1e-6), 0).astype(int), np.minimum(np.floor(np.maximum(np.maximum(a, b), c)+1e-6), size-1).astype(int)
		if (high < low).any(): continue
		x, y = np.meshgrid(np.arange(low[0], high[0]+1), np.arange(low[1], high[1]+1))
		det = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
		if abs(det) < 1e-9: continue
		v = ((x-a[0])*(c[1]-a[1])-(c[0]-a[0])*(y-a[1]))/det
		w = ((b[0]-a[0])*(y-a[1])-(x-a[0])*(b[1]-a[1]))/det
		on = (v > -1e-5) & (w > -1e-5) & (v+w < 1.+1e-5)
		who[y[on], x[on]] = k
		inside[y[on], x[on]] = np.column_stack((1.-v[on]-w[on], v[on], w[on]))
	return who, inside


# Letters cut into oiled board, nine millimetres tall. The inside of B and R hangs on bridges.
def letters(text, tall=9., bold=1.95, gap=.62, apart=1.55, dots=24):
	"""How much paint has gone through the board, dots to the millimetre: advance and height."""
	h, b = tall, bold

	def bow(x0, y0, x1, y1, w, r):
		"""The right half of a ring with its corners cut round."""
		a = np.radians(np.linspace(-90., 0., 6))
		line = lambda k, q: [(x0, y0+k)]+[(x1-k-q+q*np.cos(t), y0+k+q+q*np.sin(t)) for t in a]+[(x1-k-q+q*np.cos(t), y1-k-q+q*np.sin(t)) for t in a+np.pi*.5]+[(x0, y1-k)]
		return line(0., r)+line(w, max(r-w, .3))[::-1]
	box = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
	bar = lambda x0, x1, high=h, w=b: [(x0, high), (x0+w, high), (x1+w, 0.), (x1, 0.)]	# A leaning stroke, from its upper to its lower end.
	thin = b*.94
	shapes = {
		"B": (6.1, [box(0., 0., b, h), bow(b+gap, 0., 6.05, .54*h, thin, 2.1), bow(b+gap, .54*h-thin, 5.7, h, thin, 2.)]),
		"E": (5.2, [box(0., 0., b, h), box(0., 0., 5.2, thin), box(0., h-thin, 5.1, h), box(b+gap, .5*h-.45*b, 4.6, .5*h+.45*b)]),
		"L": (4.9, [box(0., 0., b, h), box(0., 0., 4.9, thin)]),
		"W": (8.6, [bar(0., 1.6), bar(3.32, 1.6, .80*h), bar(3.32, 5.05, .80*h), bar(6.65, 5.05)]),
		"T": (5.7, [box(0., h-thin, 5.7, h), box(2.85-.5*b, 0., 2.85+.5*b, h)]),
		"H": (6., [box(0., 0., b, h), box(6.-b, 0., 6., h), box(b-.1, .5*h-.45*b, 6.-b+.1, .5*h+.45*b)]),
		"R": (6.2, [box(0., 0., b, h), bow(b+gap, .44*h, 6., h, thin, 2.1), [(3.0, .44*h+.4), (4.9, .44*h+.4), (6.35, 0.), (4.25, 0.)]]),
		"M": (7.6, [box(0., 0., b, h), box(7.6-b, 0., 7.6, h), [(b-.3, h), (b+.75, h), (4.6, 2.4), (3., 2.4)], [(7.6-b+.3, h), (7.6-b-.75, h), (3., 2.4), (4.6, 2.4)]]),
		".": (2.1, [box(0., 0., 2.05, 2.05)]), " ": (2.6, [])}
	rng = np.random.default_rng(51)
	x, polygons = 1.5, []
	for c in text:
		wide, parts = shapes[c]
		# Every letter is a board of its own, laid on by eye.
		lift, lean = rng.normal(0., .10), np.radians(rng.normal(0., .55))
		for q in parts:
			q = np.array(q, float)
			polygons.append(np.column_stack((x+q[:, 0]*np.cos(lean)-q[:, 1]*np.sin(lean), 1.5+lift+q[:, 1]*np.cos(lean)+q[:, 0]*np.sin(lean))))
		x += wide+apart
	size = (int((x+1.5)*dots), int((h+3.)*dots))
	im = Image.new("L", size, 0)
	d = ImageDraw.Draw(im)
	for q in polygons: d.polygon([tuple(a*dots) for a in q], fill=255)
	return np.asarray(im.filter(ImageFilter.GaussianBlur(.075*dots)), np.float32)/255., dots, x-apart


WORDS = "BELLWETHER ELEM."
WORDS_FROM = -80.					# Where they begin, beside the thumb. They run to the head.


class Texels:
	"""All places on the sheet that something lies on."""
	def __init__(self, p, n, uv, f, of):
		self.who, inside = raster(uv, f)
		self.on = self.who >= 0
		self.k, self.b = self.who[self.on], inside[self.on].astype(np.float64)
		corner = f[self.k]
		mix = lambda a: (a[corner]*self.b[..., None]).sum(1)
		self.p, self.n = mix(p), unit(mix(n))
		self.of = of[self.k]
		# How a face lies on the sheet: millimetres for one texel to the right and one down.
		a, b, c = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]
		q, r, s = uv[f[:, 0]], uv[f[:, 1]], uv[f[:, 2]]
		m = np.stack((r-q, s-q), -1)
		det = m[:, 0, 0]*m[:, 1, 1]-m[:, 0, 1]*m[:, 1, 0]
		det = np.where(np.abs(det) < 1e-9, 1e-9, det)
		back = np.stack((np.stack((m[:, 1, 1], -m[:, 0, 1]), -1), np.stack((-m[:, 1, 0], m[:, 0, 0]), -1)), 1)/det[:, None, None]
		j = np.stack((b-a, c-a), -1)@back
		self.long = np.sqrt(np.abs(np.linalg.norm(np.cross(j[..., 0], j[..., 1]), axis=1)))	# Millimetres to a texel.
		self.dual = j@np.linalg.pinv(np.swapaxes(j, 1, 2)@j, rcond=1e-6)
		self.mm = self.long[self.k]

	def full(self, a, empty=0.):
		out = np.full((SIZE, SIZE)+np.shape(a)[1:], empty, np.float32)
		out[self.on] = a
		return out

	def soften(self, a, texels):
		"""A little blur that takes nothing from beside the pieces."""
		w = gaussian_filter(self.on.astype(np.float32), texels)
		return (gaussian_filter(self.full(a), texels)/np.maximum(w, 1e-4))[self.on]

	def slope(self, h, tangent):
		"""Of a height in millimetres, along the tangent and along v, as things.gdshader takes it."""
		a, on = self.full(h), self.on
		step = []
		for axis in (1, 0):
			plus, minus = np.roll(a, -1, axis), np.roll(a, 1, axis)
			p_on, m_on = np.roll(on, -1, axis), np.roll(on, 1, axis)
			plus, minus = np.where(p_on, plus, a), np.where(m_on, minus, a)
			step.append(((plus-minus)/np.maximum(p_on.astype(float)+m_on, 1.))[on])
		g = np.einsum("nij,nj->ni", self.dual[self.k], np.stack(step, -1))
		t = unit(tangent[:, :3]-self.n*(tangent[:, :3]*self.n).sum(1, keepdims=True))
		b = np.cross(self.n, t)*tangent[:, 3:]
		return (g*t).sum(1), -(g*b).sum(1)


def flakes(t, take, e, cell, chance, seed, warp):
	"""Old enamel is brittle: it goes in pieces with corners. take: which texels, e: how far they
	are from an edge. chance: how likely a piece at such a distance is gone."""
	rng = np.random.default_rng(seed)
	p, area = t.p[take], t.mm[take]**2
	count = int(area.sum()/(cell*cell*.8))
	at = rng.choice(len(p), count, p=area/area.sum())
	gone = rng.random(count) < chance(e[at])
	return gone[cKDTree(p[at]).query(p+warp*.34*cell)[1]]


def scores(z, h, seed, singles, bundles):
	"""Where something hard has gone over a cheek, how deep, 0 to 1: long single strokes, a little
	bent and pressed unevenly, and short ones that lie side by side. z and h in millimetres."""
	rng = np.random.default_rng(seed)
	at, deep, wide = [], [], []
	def stroke(z0, h0, way, long, width, depth, bend):
		s = np.linspace(0., 1., int(long/.1)+2)
		a = way+bend*(s-.5)
		press = np.sin(np.pi*s**rng.uniform(.6, 1.6))**.55
		press *= np.clip(1.+.30*np.sin(s*long/rng.uniform(1.5, 3.)+rng.uniform(0., 6.))+.22*np.sin(s*long/.7+rng.uniform(0., 6.)), .15, 1.2)
		at.append(np.column_stack((z0+np.cumsum(np.cos(a))*long/len(s), h0+np.cumsum(np.sin(a))*long/len(s))))
		deep.append(depth*press)
		wide.append(width*(.5+.5*press))
	for _ in range(singles):
		way = np.radians(rng.choice((-1., 1.))*rng.uniform(6., 42.))
		big = rng.random()
		stroke(rng.uniform(-96., 62.), rng.uniform(222., 306.), way, 14.+56.*big**1.6, .24+.42*rng.random()**2., .34+.72*rng.random()**1.4, rng.normal(0., .16))
	for _ in range(bundles):
		z0, h0, way, long = rng.uniform(-90., 60.), rng.uniform(222., 302.), np.radians(rng.uniform(-75., 75.)), rng.uniform(5., 17.)
		for k in range(rng.integers(3, 8)):
			o = (k+rng.uniform(-.3, .3))*rng.uniform(.7, 1.6)
			stroke(z0-np.sin(way)*o+rng.uniform(-2., 2.), h0+np.cos(way)*o, way+rng.normal(0., .05), long*rng.uniform(.4, 1.1), rng.uniform(.2, .34), rng.uniform(.2, .62), 0.)
	deep, wide = np.concatenate(deep), np.concatenate(wide)
	d, k = cKDTree(np.vstack(at)).query(np.column_stack((z, h)))
	return np.clip(deep[k], 0., 1.)*ramp(1.3, .5, 2.*d/wide[k])


def enamel(t, take, info, noise, scratches):
	"""The head: red over grey primer over dark steel, and the bare steel of edge and point."""
	n1, n2, n3, peel = noise
	p, n = t.p[take], t.n[take]
	z, h = p[:, 2], -p[:, 0]
	mm = t.mm[take]
	cut = cKDTree(info["cut"]).query(np.column_stack((z, h)))[0]
	point = POINT-z
	# Everything that stands out: the four long edges, the rim of the hole, the end of the pick.
	lines = []
	q = np.linspace(-115., POINT, 900)
	below, inside = np.array([long_edge(k) for k in q]).transpose(1, 2, 0)
	# A round edge is worn along its back, a chamfer at both of its corners.
	two = ramp(18., 40., q)
	backs = [[(1.-two)*.5*(a[1]+a[2])+two*.5*(a[i]+a[i+1]) for a in (below, inside)] for i in (0, 2)]
	for a, f in ((TOP, -1.), (LOW, 1.)):
		c = cKDTree(info["cut"]).query(np.column_stack((q, a(q))))[0]
		half = half_thick(q, a(q)+f*2., c)
		for down, back in backs:
			for s in (-1., 1.): lines.append(np.column_stack((-(a(q)+f*down), s*np.maximum(half-back, 0.), q)))
	e = cKDTree(np.vstack(lines)).query(p)[0]
	a = np.radians(np.linspace(0., 360., 400))
	k = (np.abs(np.cos(a)/(EYE[0]+.4))**OUTER+np.abs(np.sin(a)/(EYE[1]+.4))**OUTER)**(-1./OUTER)
	rim = cKDTree(np.column_stack((-TOP(k*np.cos(a)), k*np.sin(a), k*np.cos(a)))).query(p)[0]
	coarse, middle, fine = n1(p, .30), n2(p, .14), n3(p, .15)
	# Where hands and hooks have rubbed: the swelling round the eye, and the corners of the blade.
	corner = np.exp(-(np.minimum(np.hypot(z+114., h-314.), np.hypot(z+110., h-204.))/16.)**2)
	proud = ramp(14.4, 17.4, np.abs(p[:, 1]))
	warp = np.column_stack((n2(p, .11), n2(p+40., .11), n2(p-70., .11)))
	near = np.minimum(e, rim+.4)
	# Some stretches of an edge have always been hit, others never.
	hit = np.clip(.60+.72*n1(p+300., .75)+.22*middle+.35*corner, .05, 1.3)
	lost = flakes(t, take, near, 1.0, lambda d: .85*bell(d/.95), 71, warp) & (hit > .30)
	lost |= flakes(t, take, near, 2.3, lambda d: .60*bell(d/1.9)+.0018, 72, warp) & (hit > .62)
	lost |= flakes(t, take, near, 4.6, lambda d: .36*bell(d/3.6)+.0009, 73, warp) & (hit > .92)
	# Worn thin and not broken: the paint gets lighter there and then it is gone.
	thin = ramp(.55, 1.05, bell(e/1.4)*(.55+.52*hit)+.42*coarse+.22*middle+.10*fine)
	lost |= thin > .80
	# Up to here the blade has been filed, and the point with it, again and again. Some strokes
	# have run on into the paint.
	way = np.radians(24.)
	stroke = lambda a, wide, long, off: np.column_stack(((np.cos(a)*z+np.sin(a)*h)/long, (np.cos(a)*h-np.sin(a)*z)/wide, p[:, 1]/3.+off))
	runs = ramp(.30, 1., n3(stroke(way, .19, 14., 200.), 1.))*ramp(-.5, .5, n1(p-90., .5))
	filed = 29.3+1.5*n1(p, .75)+.40*middle+.22*fine+3.4*runs
	filed = np.minimum(cut-filed, point-(19.3+1.5*n1(p, .5)+.45*middle+.22*fine+2.6*runs))
	lost |= flakes(t, take, np.abs(filed), 1.4, lambda d: .16*bell(d/1.5), 74, warp)
	bare = filed < 0.
	lost |= bare
	# How far it is from the paint that is left, for the primer that shows round every chip.
	at = np.zeros(len(t.p), bool)
	at[np.flatnonzero(take)] = lost
	gone = np.zeros((SIZE, SIZE), bool)
	gone[t.on] = at
	place = t.full(t.p)
	def beyond(what):
		"""How far the nearest texel that is not so, and whether the light lies on that side of it:
		it comes from above and from the blade, as in the hall."""
		d, (i, j) = distance_transform_edt(what, return_indices=True)
		way = place[i, j][t.on][take]-p
		way = (way*[-.80, 0., -.60]).sum(1)/np.maximum(np.linalg.norm(way, axis=1), 1e-3)
		return d[t.on][take]*mm, way
	off, shaded = beyond(gone | ~t.on)
	first = off < np.clip(.08+.78*coarse+.34*middle, 0., 1.6)*(1.-.5*bare)	# Here it shows, there it went with the paint.
	primer = lost & first
	steel = lost & ~first
	rim_of, lit = beyond(~gone)		# The other way, into the paint.
	red = ~lost
	# --- how the paint takes the light. The hall has none that would draw a line on the cheek, only
	# grey from behind. So the dull shine of old enamel stands in its colour: along the upper
	# third, where the crowned cheek leans up a little, and on the swelling, as cool as the
	# window, and warm on the flank that looks towards the lit door. The orange peel breaks it.
	front = np.maximum(np.abs(n[:, 1]), .25)
	rise, left = -n[:, 0]/front, -n[:, 2]/front
	skin1, skin2 = peel(p+11., .24), peel(p-57., .24)
	wave = .6*skin1+.4*peel(p+21., .50)
	gloss = np.exp(-((rise-.062+.030*wave)/.046)**2-((left-.06+.08*skin2)/.27)**2)
	warm = np.exp(-((left-.44+.07*skin2)/.17)**2-((rise-.02+.05*wave)/.16)**2)
	wiped = np.clip(.74+.42*n1(p-260., .62)+.20*middle, .15, 1.15)	# Not everywhere as smooth.
	# --- the paint: darkened by smoke and floor wax, never one red all over
	colour = np.array([.222, .0225, .0158])*(1.+.13*n1(p, .55)+.05*middle)[:, None]
	brown_ = ramp(-.25, .95, n1(p+90., .95)+.25*middle)
	colour = colour*(1.-.30*brown_)[:, None]+np.array([.108, .0215, .0145])*(.30*brown_)[:, None]
	# The flank towards the pick and the lower chamfer look away from the light, the upper one into it.
	colour = colour*np.clip(1.+.34*np.clip(left, -.6, .5)+.30*np.clip(rise, -1., 1.)+.035*wave, .5, 1.5)[:, None]
	up = np.clip(-n[:, 0], 0., 1.)			# It has hung with its head up.
	high = ramp(LOW(0.)-20., TOP(0.)+6., h)
	veil = np.clip(.02+.07*high+.09*n1(p-150., .8)+.05*middle, 0., .28)		# Dust that nobody has wiped off.
	colour = colour*(1.-veil)[:, None]+np.array([.105, .078, .058])*veil[:, None]
	colour = colour+np.array([.052, .070, .078])*(gloss*wiped)[:, None]+np.array([.060, .036, .018])*(warm*wiped)[:, None]
	rough = .235+.18*veil+.05*n1(p, .9)+.03*middle+.015*fine
	metal = np.zeros(len(p))
	# Thinned paint is paler and shows the grey below.
	pale = ramp(.10, .80, thin)*.45
	colour = colour*(1.-pale)[:, None]+np.array([.190, .080, .060])*pale[:, None]
	dots = ramp(.90, 1., peel(p-33., .11)+.10*n1(p, .8))		# Pin holes and what flies have left.
	colour = colour*(1.-.75*dots)[:, None]+np.array([.030, .020, .015])*(.75*dots)[:, None]
	# Three coats stand along every chip like a small step: light where it looks into the light.
	step = np.exp(-(rim_of/.42)**2)*np.clip(.16+.95*lit, 0., 1.)*(filed > .8)
	colour = colour*(1.-.62*step)[:, None]+np.array([.400, .180, .150])*(.62*step)[:, None]
	colour = colour*(1.-.30*np.exp(-(rim_of/.50)**2)*np.clip(-lit, 0., 1.))[:, None]
	# --- primer, and what has rusted under it
	grey = np.array([.172, .155, .128])*(1.+.16*coarse+.12*fine)[:, None]
	grey = grey*(1.-.42*ramp(-.1, .9, middle))[:, None]+np.array([.13, .085, .050])*(.42*ramp(-.1, .9, middle))[:, None]
	dark = np.array([.115, .104, .094])*(1.+.22*coarse+.20*fine)[:, None]
	brown = ramp(.05, .75, n1(p-200., .22)+.35*middle)
	dark = dark*(1.-.62*brown)[:, None]+np.array([.115, .052, .022])*(.62*brown)[:, None]
	# Dirt sits along the broken paint, and its step throws a little shade.
	under = np.clip(.38*bell(off/.34)+.42*bell(off/.62)*np.clip(shaded, 0., 1.), 0., .8)
	dark, grey = dark*(1.-under)[:, None], grey*(1.-.8*under)[:, None]
	colour = np.where(primer[:, None], grey, np.where(steel[:, None], dark, colour))
	rough = np.where(primer, .66+.05*fine, np.where(steel, .47+.20*brown+.05*fine, rough))
	metal = np.where(steel, .72*(1.-.8*brown), metal)
	# --- bare steel: strokes of the file, all of them the same way, aslant over the bevel
	file1 = n3(stroke(way, .085, 9., 0.), 1.)
	broad = n2(stroke(way, .16, 11., 9.), 1.)
	marks = .66*file1+.34*broad
	coarse_ = ramp(.72, .94, n3(stroke(way, .17, 15., 60.), 1.))		# A few went deeper than the others.
	# The edge itself, whetted with a stone: four millimetres, as even as a hand can.
	honed = ramp(4.35, 3.75, cut+.22*n1(p+850., .62)+.07*middle)
	stone = n3(stroke(np.radians(-68.), .085, 6., 130.), 1.)
	tarnish = ramp(-.20, 1.2, n1(p+640., .34)+.35*middle+.20*fine)
	keen = ramp(1.2, .3, cut+.12*middle)
	far = np.minimum(cut/29.5, np.maximum(point, 0.)/19.5)
	shine = np.array([.322, .322, .322])*np.maximum(1.+.24*marks+.05*fine, .25)[:, None]
	shine = shine*(1.16-.30*far)[:, None]*(1.+np.array([.045, 0., -.075])*(far-.45)[:, None])		# Brighter and cooler towards the edge.
	# Oil and smoke have dried on it, thickest along the paint where no hand rubs it off.
	film = np.clip(.10+.17*n1(p+500., .42)+.10*middle+.66*ramp(.40, .98, far), 0., 1.)*(1.-.85*honed)
	shine = shine*(1.-.80*film)[:, None]+np.array([.070, .057, .045])*(.80*film*(1.+.25*marks))[:, None]
	shine = shine*(1.+.60*coarse_*(1.-.45*film)*(1.-honed))[:, None]
	ground = np.array([.500, .505, .510])*(1.-.34*tarnish)[:, None]+np.array([.180, .160, .138])*(.34*tarnish)[:, None]
	shine = shine*(1.-.80*honed)[:, None]+ground*(.80*honed*(1.+.10*stone+.30*keen))[:, None]
	shine = shine*(1.-.30*bell((cut-4.25-.22*n1(p+850., .62))/.45))[:, None]		# The line where the stone began.
	# Rust: small spots, and a breath of it along the paint.
	speck = np.maximum(ramp(.90, 1.08, .86*peel(p+700., .15)+.16*fine+.42*n1(p+77., .62)-.14*honed), .70*ramp(.62, 1.0, ramp(.60, 1., far)*.55+.45*n1(p-321., .10)+.25*middle))
	shine = shine*(1.-.85*speck)[:, None]+np.array([.062, .027, .012])*(.85*speck)[:, None]
	filed_in = ramp(.25, -.55, filed)*(~primer)
	colour = colour*(1.-filed_in)[:, None]+shine*filed_in[:, None]
	rough = rough*(1.-filed_in)+np.clip(.31+.04*marks+.17*film+.38*speck-.10*honed+.12*honed*tarnish-.05*coarse_, .18, .9)*filed_in
	metal = metal*(1.-filed_in)+np.clip(.98-.22*film-.55*speck, 0., 1.)*filed_in
	# --- scratches: through the gloss, some of them down to the primer
	fine_lines = scratches((SIZE, SIZE), 620, 401, (10, 150))[t.on][take]
	deep_lines = scratches((SIZE, SIZE), 74, 402, (40, 330), wide=2)[t.on][take]*ramp(-.35, .25, n1(p, .5))
	rub = proud*ramp(-.1, .7, n3(np.column_stack((z/7., h/.30, p[:, 1]*0.)), 1.)+.5*coarse)	# The straps of the case.
	light = np.clip(.42*fine_lines+.40*rub, 0., 1.)*red
	colour = colour*(1.-.50*light)[:, None]+np.array([.265, .080, .058])*(.50*light)[:, None]
	rough = np.clip(rough+.16*light, .1, .95)
	hurt = ramp(.35, .75, deep_lines)*red
	colour = colour*(1.-.85*hurt)[:, None]+grey*.80*(.85*hurt)[:, None]
	rough = rough*(1.-hurt)+.62*hurt
	# What it has met in forty-six years: every side has its own.
	score, flat = np.zeros(len(p)), np.abs(n[:, 1]) > .55
	for side, seed in ((-1., SCORES[0]), (1., SCORES[1])):
		m = flat & (p[:, 1]*side > 0.)
		score[m] = scores(z[m], h[m], seed, 17, 6)
	through = .72*ramp(.06, .36, score)*red
	colour = colour*(1.-through)[:, None]+np.array([.250, .092, .070])*through[:, None]
	through = ramp(.46, .62, score)*red
	colour = colour*(1.-through)[:, None]+grey*through[:, None]
	rough = rough*(1.-through)+.62*through
	through = ramp(.80, .90, score)*red
	colour = colour*(1.-through)[:, None]+dark*through[:, None]
	metal = metal*(1.-through)+.6*through
	# --- dust on whatever looked up, dirt in the corners where the blade runs into the eye
	sweep = np.where(z < 0., bell((z+48.)/13.), .5*bell((z-48.)/16.))*np.clip(.8+.4*coarse+.25*middle, 0., 1.3)		# In the hollows a breath of smoke stayed.
	dust = np.clip(ramp(.30, .95, up)*(.66+.34*coarse+.24*middle), 0., 1.)
	seam = bell(np.maximum(np.hypot(z/EYE[0], p[:, 1]/EYE[1])-1., 0.)*9.)*ramp(20., 4., h-LOW(z))
	grime = np.clip(np.maximum(.75*bell(rim/1.8)*ramp(.4, .9, up), .85*seam)+.12*sweep*red, 0., 1.)
	dust *= 1.-.55*filed_in*(up < .3)
	colour = colour*(1.-.62*dust)[:, None]+np.array([.098, .082, .063])*(.62*dust)[:, None]
	colour = colour*(1.-.8*grime)[:, None]+np.array([.035, .027, .020])*(.8*grime)[:, None]
	rough = np.clip(rough+.34*dust+.25*grime, .15, .95)
	metal = metal*(1.-.8*dust)*(1.-grime)
	# --- what stands how high. The enamel lies two tenths of a millimetre thick.
	coat = .20*red+.055*primer+(.030*rim_of*np.exp(-rim_of/.5))*red
	h_ = coat+(.021*peel(p, .27, 3)+.17*n1(p, .95, 3))*red	# Orange peel, and under it what the hammer has left.
	h_ += ((.0125*marks-.016*coarse_)*(1.-.8*honed)+.0055*stone*honed+.030*peel(p+60., 1.5)*(1.-.8*honed))*filed_in	# No file leaves a plane.
	h_ += .020*brown*fine*steel-.05*speck*filed_in*.6
	h_ -= .022*fine_lines*red+.10*hurt+.13*score*red
	return colour, rough, metal, h_, 1.-.5*grime-.15*dust


def hickory(p, noise, shift=0.):
	"""The inside of a tree that grew slowly: its rings, the wide vessels of every spring, the long
	fibre. Its heart lay behind the handle, so that the side that is seen shows long flames."""
	n1, n2, n3, peel = noise
	x, y, z = p.T
	q = p+shift
	bend = 2.1*n1(q, (4.2, .75, .65))+.55*n2(q, (1.3, .25, .22))+.16*n3(q+70., (1.1, .16, .16))
	r = np.hypot(y-66.-.021*x, z-5.+.030*x)+bend
	ring = r/2.7+.35*n1(q+55., (6., 2., 2.))
	year = np.floor(ring)
	t = ring-year
	own = np.modf(np.abs(np.sin(year*12.9898)*43758.5453))[0]		# Every year has its own.
	dash = .5+.5*n3(q, (4., .10, .10))
	# The vessels of the spring stand in rows and end after some millimetres: where a ring is cut
	# across, on the narrow sides, it is a row of short strokes and no line.
	row = ramp(-.50, .55, n3(q+12., (1.15, .075, .075))+.35*n2(q+81., (.9, .2, .2)))
	spring = np.exp(-t/.17)*ramp(0., .035, t)*(.40+.60*own)*(.28+.72*row)			# Sudden in spring, and fading until winter.
	pores = ramp(.52, .95, n3(q+31., (2.2, .055, .055))+.42*spring)
	fibre = n3(q+99., (4.5, .15, .15))
	band = n2(q-44., (5., .13, .13))
	heart = ramp(.15, .80, n1(q+140., (10., .42, .36))+.25*band)	# Darker streaks: here the heart of the tree begins.
	flat = np.array([.455, .292, .150])*(1.+.075*fibre+.11*band)[:, None]
	dark = .54*spring*(.55+.45*dash)
	flat = flat*(1.-dark)[:, None]+np.array([.215, .112, .048])*dark[:, None]
	flat = flat*(1.-.50*heart)[:, None]+np.array([.205, .106, .049])*(.50*heart)[:, None]
	flat = flat*(1.-.33*pores)[:, None]+np.array([.110, .060, .029])*(.33*pores)[:, None]
	return flat, pores, spring, fibre, band


def timber(t, take, noise):
	"""The handle: hickory under yellowed varnish, and what hands have made of both."""
	n1, n2, n3, peel = noise
	p, n = t.p[take], t.n[take]
	x, y, z = p.T
	flat, pores, spring, fibre, band = hickory(p, noise)
	# Hands were at the middle and a span above it, and above the foot, always on the same places.
	held = np.maximum(ramp(-172., -112., x)*ramp(156., 94., x), ramp(196., 232., x)*ramp(338., 312., x))
	aside = np.abs(z-SWAY(x))/TALL(x)
	round_ = ramp(.35, 1., aside)				# The narrow sides are worn first.
	wear = held*.70+.17*round_*(.4+held)+.24*n1(p, (1.4, .34, .34))+.05*n3(p, (3., .10, .10))
	film = np.clip((.80-wear)/.50, 0., 1.)		# How much of it is left. It goes slowly, and at last in long flakes.
	varnish = ramp(-.05, .21, film-.36+.24*n2(p, (1.5, .10, .10))+.10*n3(p+9., (3., .10, .10)))	# Thin at the border: worn, not torn.
	varnish *= 1.-ramp(.90, .98, peel(p+210., (.55, .16, .16))+.05*fibre)*.9	# And here and there a splinter.
	amber = flat*np.array([.775, .665, .520])+np.array([.006, .0035, .001])
	amber = amber*(1.+.12*n1(p+31., 1.5)-.10*ramp(-190., -240., x))[:, None]
	bare = flat*np.array([.72, .685, .620])
	# The dirt of hands goes into bare wood and stays there, grey and brown.
	dirt = np.clip(held*(.66+.32*n1(p-60., (2., .5, .5))+.16*band+.10*fibre+.16*round_), 0., 1.)
	bare = bare*(1.-.66*dirt)[:, None]+np.array([.082, .057, .038])*(.66*dirt)[:, None]
	tint = varnish*(.20+.80*ramp(.05, .95, film))	# The last of it is thin and pale.
	colour = bare*(1.-tint)[:, None]+amber*tint[:, None]
	edge = varnish*(1.-varnish)*4.				# Dark along the border of what is left.
	colour = colour*(1.-.10*edge)[:, None]
	rough = (.60-.10*dirt+.05*fibre)*(1.-varnish)+(.25+.12*(1.-film)+.055*n1(p, .7)+.05*pores+.02*fibre)*varnish
	rough = rough+(.90-rough)*held*ramp(.40, .85, np.abs(n[:, 2]))*(1.-.4*varnish)		# Where the fist rubs, the narrow sides are raw.
	height = .030*varnish*(.4+.6*film)-.055*pores*(1.-.55*varnish)+.012*fibre*(1.-.7*varnish)-.028*spring*(1.-.6*varnish)+.020*n1(p, (3., .5, .5), 3)
	# One short crack along the grain where it has dried out. The fibres bridge it.
	crack = np.zeros(len(p))
	for at, z0, long, lean in ((-219., -5.5, 15., .03),):
		s = (x-at)/long
		off = z-SWAY(x)-z0-lean*(x-at)-1.3*n1(p, (1.1, 10., 10.))-.30*n2(p, (.25, 10., 10.))
		crack = np.maximum(crack, bell(off/(.21*np.sqrt(np.maximum(1.-np.abs(s), 1e-3))))*(np.abs(s) < 1.)*(y < 0.)*ramp(-.45, .10, n3(p, (1.4, .3, .3))))
	colour = colour*(1.-.62*crack)[:, None]+np.array([.046, .024, .012])*(.62*crack)[:, None]
	height = height-.12*crack
	# Knocks: the wood is pressed in, the varnish on it has gone dull.
	dents = np.array([(-198., -11., 4.6, 2.2), (-121., 8., 3.2, 1.7), (-92., -13., 5., 2.4), (74., 12., 6., 2.5), (150., -8., 4., 2.), (221., 3., 7., 2.2), (300., -6., 3., 3.), (341., -13., 5., 2.6)])
	for a, b, long, wide in dents:
		k = bell((x-a)/long)*bell((z-b)/wide)*(y < 0.)
		height = height-.30*k
		colour = colour*(1.-.22*k)[:, None]
		rough = rough+.12*k
	# How it stands in the light, as with the paint of the head: it falls off towards both narrow
	# sides, more on the one away from the window, and where varnish is left a long soft shine
	# lies along it, broken by grain and wear.
	colour = colour*(1.-.46*ramp(.22, 1.05, np.abs(n[:, 2]))-.12*ramp(-.1, .9, n[:, 2]))[:, None]
	left = -n[:, 2]/np.maximum(np.abs(n[:, 1]), .25)
	shine = np.exp(-((left-.27+.10*n2(p-300., (2.4, .3, .3)))/(.13+.04*n1(p+222., .8)))**2)*np.clip(.62+.55*n1(p+130., (1.9, .6, .6))+.22*band-.45*pores-.35*spring, 0., 1.2)
	shine *= varnish*(.35+.65*film)+.16*(1.-varnish)
	colour = colour+np.array([.105, .094, .080])*shine[:, None]
	# Where the wood goes into the eye: dirt, and a dark line.
	under = bell(np.maximum(x+247., 0.)/3.2)
	colour = colour*(1.-.62*under)[:, None]+np.array([.030, .022, .016])*(.62*under)[:, None]
	rough = rough+.25*under
	# The name of the school, through a stencil, with a brush that was too dry. The colour has run
	# a little along the grain, lies thin on the hard ribs of it, and hands have taken the
	# beginning of the name nearly off.
	im, dots, long = letters(WORDS)
	ahead, up = WORDS_FROM-x, -(z-.2)
	take_ = (y < 0.) & (ahead > -2.) & (ahead < long+2.) & (np.abs(up) < 6.4)
	ink = np.zeros(len(p))
	run = .13*n3(p+44., (.55, .11, .11))+.13*n2(p+52., (1., .17, .17))
	level = lambda k: map_coordinates(im, np.stack(((up[take_]+4.5+1.5+.10*n3(p[take_]+5., .12))*dots-.5, (ahead[take_]+run[take_]+k+1.5)*dots-.5)), order=1, mode="constant")
	ink[take_] = .60*level(0.)+.20*level(.14)+.20*level(-.14)
	hands = ramp(66., 6., ahead)				# From the thumb to the fourth or fifth letter.
	rubbed = .20*(1.-varnish)+.36*n2(p+17., (.70, .070, .070))+.16*n1(p+400., (1., .4, .4))+.26*pores+.06*fibre+hands*(.20+.30*n1(p+640., (.8, .3, .3))+.20*n2(p-90., (.8, .09, .09)))
	stay = ramp(.70, .26, rubbed)
	thin = np.clip(.80+.20*spring-.16*fibre-.13*band-.16*hands, .45, 1.)
	ink_on = np.clip(ink, 0., 1.)*(.13+.87*stay)*thin
	colour = colour*(1.-ink_on)[:, None]+np.array([.0165, .0150, .0140])*(1.+.4*fibre)[:, None]*ink_on[:, None]
	rough = rough*(1.-ink_on)+(.52+.08*fibre)*ink_on
	height = height+.020*ink_on
	return colour, rough, 0.*x, height, 1.-.45*crack-.45*under-.25*pores*(1.-varnish)


def cut_wood(t, take, of, noise):
	"""The end of the handle in the eye, and the wooden wedge in it: rings and open vessels, grey
	with dust and brown with old oil."""
	n1, n2, n3, peel = noise
	p = t.p[take]
	x, y, z = p.T
	flat, _, spring, _, band = hickory(p, noise)
	other, _, ring, _, _ = hickory(np.column_stack((x, .62*z+38., y+9.)), noise, 260.)
	wedge = of[take] == WEDGED
	spring = np.where(wedge, .6*ring, spring)
	holes = ramp(.60, .95, n3(p, .10)+.62*spring)
	fleck = n3(p, (1., .30, .07))				# The rays, from the heart to the bark.
	colour = np.where(wedge[:, None], other*np.array([.50, .45, .37]), flat*np.array([.40, .335, .265]))
	colour = colour*(1.-.30*spring+.07*fleck)[:, None]
	colour = colour*(1.-.55*holes)[:, None]
	# It has dried for half a century: cracks along the rays, from the slot of the wedge outwards.
	check = np.zeros(len(p))
	for z0, side, long, wide, lean in ((-16.4, 1., 4.6, .15, .22), (-5.2, -1., 6.7, .21, -.12), (3.4, 1., 7.1, .18, .07), (10.8, -1., 5.2, .14, .20), (17.6, 1., 3.4, .11, -.25)):
		s = (y*side-1.6)/long
		off = z-z0-lean*(y*side-1.6)-.50*n2(p+z0, .11)
		check = np.maximum(check, bell(off/(wide*np.sqrt(np.clip(1.-s, .02, 1.))))*(s > 0.)*(s < 1.)*(~wedge))
	# The slot was sawn over the whole breadth. Where the wedge ends it stands open.
	half = WEDGE_IN[1]*np.interp(z, (-WEDGE_IN[0], WEDGE_IN[0]), (.78, 1.))
	beside = np.where(np.abs(z) < WEDGE_IN[0], np.abs(np.abs(y)-half)/(.16+.09*n1(p, .3)), np.abs(y)/(.34+.08*n1(p, .3)))
	c, k = np.cos(np.radians(52.)), np.sin(np.radians(52.))
	iron = np.maximum(np.abs(y*k+z*c)-IRON_IN[0], np.abs(y*c-z*k)-IRON_IN[1])	# How far from the iron one.
	joint = np.maximum(bell(beside), bell(np.maximum(iron, 0.)/.28))
	stain = bell(np.maximum(iron, 0.)/1.6)*(.6+.4*n2(p, .12))		# Its rust has gone into the wood.
	colour = colour*(1.-.45*stain)[:, None]+np.array([.060, .028, .013])*(.45*stain)[:, None]
	round_ = np.hypot(z/EYE[0], y/EYE[1])
	dark = ramp(.62, 1.0, round_+.10*n1(p, .25))
	colour = colour*(1.-.50*dark)[:, None]
	oil = ramp(-.1, .9, n1(p-444., .28)+.3*n2(p, .12))
	colour = colour*(1.-.38*oil)[:, None]
	dust = np.clip(.34+.34*n1(p, .22)+.22*n2(p, .1), 0., 1.)*(1.-.5*dark)
	colour = colour*(1.-.55*dust)[:, None]+np.array([.100, .084, .064])*(.55*dust)[:, None]
	colour = colour*(1.-.85*np.maximum(check, joint))[:, None]
	rough = .70+.12*dust-.16*oil
	height = -.07*holes-.20*check-.022*spring+.02*n2(p, .1)-.14*joint
	return colour, rough, 0.*x, height, 1.-.45*check-.40*joint-.2*holes


def irons(t, take, of, noise):
	"""The wall of the hole and the small iron wedge: dark, brown, dull."""
	n1, n2, n3, peel = noise
	p = t.p[take]
	rust = ramp(-.35, .5, n1(p, .2)+.4*n2(p, .08))
	colour = np.array([.150, .138, .125])*(1.+.2*n3(p, .16))[:, None]
	colour = colour*(1.-.7*rust)[:, None]+np.array([.115, .050, .021])*(.7*rust)[:, None]
	return colour, .58+.20*rust, .6*(1.-.8*rust), .03*rust*n3(p, .16), np.ones(len(p))


def axe():
	from skin_lean import tangents
	k = kit()
	m = Mesh()
	info = head(m)
	handle(m)
	p, uv, f, of = np.concatenate(m.p), np.concatenate(m.uv), np.concatenate(m.f), np.concatenate(m.of)
	e = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
	keep = np.linalg.norm(e, axis=1) > 1e-7
	f, of = f[keep], of[keep]
	f, n = k.creased(p, f, 40.)
	q = np.column_stack((p[f.ravel()], n.reshape(-1, 3), uv[f.ravel()]))
	q, back = np.unique(np.round(q, 4), axis=0, return_inverse=True)
	p, n, uv, f = q[:, :3], unit(q[:, 3:6]), q[:, 6:], back.reshape(-1, 3)
	t = Texels(p, n, uv, f, of)
	noise = Grain(1, 2.2), Grain(2, 1.9), Grain(3, 1.35), Grain(4, 2.6, low=12.)
	colour, rough, metal, height, open_ = np.zeros((len(t.p), 3)), np.zeros(len(t.p)), np.zeros(len(t.p)), np.zeros(len(t.p)), np.ones(len(t.p))
	for kinds, make in (((HEAD,), lambda w: enamel(t, w, info, noise, k.scratches)), ((WOOD,), lambda w: timber(t, w, noise)), ((GRAIN, WEDGED), lambda w: cut_wood(t, w, t.of, noise)), ((HOLE, IRON), lambda w: irons(t, w, t.of, noise))):
		take = np.isin(t.of, kinds)
		colour[take], rough[take], metal[take], height[take], open_[take] = make(take)
	height = t.soften(height, .55)
	tan = tangents(p, n, uv/SIZE*[1., -1.], f)
	corner = f[t.k]
	su, sv = t.slope(height, (tan[corner]*t.b[..., None]).sum(1)*[1., 1., 1., 0.]+[0., 0., 0., 1.]*tan[corner[:, :1], 3])
	# Whatever lies beside a piece takes the nearest colour of it, for the smaller sheets.
	near = distance_transform_edt(~t.on, return_distances=False, return_indices=True)
	fill = lambda a: t.full(a)[near[0], near[1]]
	k.save("axe", fill(np.clip(colour, 0., 1.)), fill(np.clip(rough, .16, .95)), fill(su), fill(sv), fill(np.clip(open_, 0., 1.)), fill(np.clip(metal, 0., 1.)), fill(np.ones(len(t.p))))
	print("axe: %d faces, head %d, %.0f%% of the sheet used" % (len(f), (of == HEAD).sum(), 100.*t.on.mean()))
	return [(p, n, uv/SIZE, f, 0.)]
