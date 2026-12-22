"""Paint the sheets that every pose of the hand shares.

skin_relief: red and green the slope of the skin against the lean mesh, blue
how rough it is. skin_tone: the colour as display values, alpha how open the
skin is (creases and grooves fall towards 0). Light and shadow are not in here.

    python skin_paint.py [size]     "form" as second word measures the form anew
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
import skin_hand as hand
from skin_hand import DIGITS, FINGERS, SCALE, ramp, unit
from skin_lean import CACHE, nearest, tangents

OUT = Path(__file__).resolve().parents[2]/"game"/"desk"
SIZE = 2048
RNG = np.random.default_rng(1961)
TABLE = [np.random.default_rng(90+i).random((32, 32, 32)).astype('f') for i in range(6)]


def bell(x):
	return np.exp(-x*x)


def noise(p, size, seed=0, octaves=1):
	"""Smooth noise between -1 and 1 with features of about that many millimetres."""
	out, gain, total = 0., 1., 0.
	for o in range(octaves):
		q = np.asarray(p)/(size*.5**o)+17.3*(seed+o)
		i = np.floor(q)
		t = q-i
		q = i+t*t*(3.-2.*t)
		out = out+gain*map_coordinates(TABLE[(seed+o) % 6], q.reshape(-1, 3).T, order=1, mode='grid-wrap', output='f').reshape(q.shape[:-1])
		total += gain
		gain *= .5
	return 2.*out/total-1.


def cells(p, size, seed=0, warp=(1., 1., 1.)):
	"""Distance from the border between cells, in cells. Also a number for each cell."""
	q = np.asarray(p, 'f')*np.array(warp, 'f')/size
	base = np.floor(q).astype(np.int64)+512
	key = np.unique((base[:, 0] << 40) | (base[:, 1] << 20) | base[:, 2])
	c = np.stack((key >> 40, (key >> 20) & 0xfffff, key & 0xfffff), axis=-1)
	near = np.stack(np.meshgrid(*[(-1, 0, 1)]*3, indexing='ij'), axis=-1).reshape(-1, 3)
	c = np.unique((c[:, None]+near).reshape(-1, 3)@np.array([1 << 40, 1 << 20, 1]))
	c = np.stack((c >> 40, (c >> 20) & 0xfffff, c & 0xfffff), axis=-1)
	k = (c[:, 0]*73856093 ^ c[:, 1]*19349663 ^ c[:, 2]*83492791 ^ (seed*2654435)) & 0xffffff
	r = []
	for _ in range(3):
		k = (k*1103515245+12345) & 0x7fffffff
		r.append(k/2147483648.)
	at = c-512+np.stack(r, axis=-1)
	d, i = cKDTree(at).query(q, k=2, workers=2)
	return (d[:, 1]-d[:, 0]).astype('f'), r[0][i[:, 0]].astype('f')


class Place:
	"""Where on the hand each point lies, in the terms an anatomist would use."""

	def __init__(self, p, n):
		self.p, self.n = p, n
		self.q = q = p/SCALE
		self.who, self.s, self.y, self.z = nearest(p)
		self.x, self.over, self.side = q.T
		d = np.stack([d.d for d in DIGITS])[self.who]
		self.on = np.where(self.who == 4, ramp(28., 44., self.s), ramp(2., 16., self.s))*(np.hypot(self.y, self.z) < 18.)
		up = np.where(self.on > .5, (n*d).sum(1), n[:, 1])
		self.back = ramp(-.62, .50, up)		# The hairy side.
		self.front = 1.-self.back
		self.joints = np.stack([a.joints for a in DIGITS])[self.who]
		self.wide = np.array([.98, 1., .94, .825, 1.18])[self.who]
		self.nail = np.stack([a.nail for a in DIGITS])[self.who]
		self.arc = np.arctan2(self.z, np.maximum(self.y, .01))*np.hypot(self.y, self.z)
		self.under = np.arctan2(self.z, np.maximum(-self.y, .01))*np.hypot(self.y, self.z)
		self.aslant, self.root = aslant(self), roots(self)

	def take(self, m):
		o = object.__new__(Place)
		for k, v in self.__dict__.items(): o.__dict__[k] = v[m]
		return o


def aslant(a):
	"""Between the joints of a finger shallow lines run across it, at small
	angles to each other. None goes all the way round."""
	p, arc = a.p, a.arc/a.wide
	out = np.zeros(len(p))
	for k, (lean, apart, wide, deep) in enumerate([(.24, 1.7, .19, 1.), (-.19, 2.3, .20, .85), (.05, 3.9, .24, .9)]):
		at = a.s+lean*arc+.030*arc*arc*np.sign(lean)*.4+1.2*noise(p, 6.5, k+1)+.42*noise(p, 1.9, k+3)
		off = np.abs((at/apart+100.) % 1.-.5)*apart
		some = ramp(-.34, .36, .75*noise(p, 3.7, k+2)+.45*noise(p, 1.4, k))
		out = np.maximum(out, deep*fold(off, wide)*some)
	return out*a.back*a.on


def roots(a):
	"""Where hairs would stand: on the near half of each finger, a few on the
	middle one, more towards the wrist and the outer edge of the hand."""
	d = np.load(CACHE/"lean.npz")
	q, n = d["p"].astype(float), d["n"].astype(float)
	who, s, y, z = nearest(q)
	m, pip, dip, _ = np.stack([d_.joints for d_ in DIGITS])[who].T
	on = s > 14.
	up = np.where(on, (n*np.stack([d_.d for d_ in DIGITS])[who]).sum(1), n[:, 1])
	often = np.where(on, np.where(s < pip-7., .34, np.where((s > pip+7.) & (s < dip-5.), .13, 0.)), .10+.12*ramp(40., -5., q[:, 0]/SCALE))
	r = np.random.default_rng(23)
	k = (r.random(len(q)) < often*(who != 4)) & (up > .45)
	at = q[k]+r.normal(size=(k.sum(), 3))*[.4, .1, .4]
	far, i = cKDTree(at).query(a.p, distance_upper_bound=.9, workers=2)
	big = np.append(r.uniform(.55, 1.15, len(at)), 1.)[i]
	return np.where(np.isfinite(far), bell(np.minimum(far, 9.)/(.17*big))*big, 0.)*a.back


def fold(d, wide):
	"""A crease: a sharp line with soft shoulders."""
	a = np.abs(d)/wide
	return np.exp(-a**1.35)


def crook(d, wide):
	"""A crease on the inside of a joint: the skin rolls into it from both sides."""
	return .46*fold(d, wide)+.54*bell(d/(3.4*wide))


# Lines of the palm in the space of the hand, as x and z, with depth and width.
# None ends abruptly, and side lines leave the long ones at a flat angle.
LINES = [
	([(78., -37.), (70., -27.), (60., -17.), (46., -9.5), (32., -6.5), (18., -6.), (8., -7.)], .66, .74),	# Round the ball of the thumb.
	([(77., -36.), (74., -24.), (68., -10.), (59., 4.), (50., 17.), (43., 28.)], .56, .66),
	([(95., -14.), (90., -7.), (83., 3.), (77., 14.), (73., 26.), (71., 38.)], .60, .70),
	([(58., 2.), (48., 3.), (36., 5.), (24., 5.)], .20, .50), ([(66., -30.), (56., -26.), (47., -22.)], .18, .42),
	([(88., 16.), (80., 15.), (70., 12.)], .18, .42), ([(62., 26.), (52., 30.), (44., 36.)], .17, .40),
	([(-1., -24.), (.5, -8.), (.8, 8.), (-.5, 24.)], .56, .66), ([(-8., -24.), (-7., -8.), (-6.6, 8.), (-8., 24.)], .40, .60),
	([(5., -18.), (6., -4.), (5., 10.)], .22, .48),
	([(74., -24.), (70., -15.), (62., -7.), (55., -3.)], .20, .40), ([(60., -16.5), (52., -15.), (43., -14.)], .17, .36),
	([(46., -9.), (38., -11.), (27., -12.5)], .19, .38), ([(83., 3.), (78., 8.), (69., 13.)], .20, .40),
	([(78., 13.), (79., 22.), (77., 31.)], .19, .38), ([(66., -7.), (60., -1.), (50., 5.)], .15, .36),
	([(91., -9.), (92., 0.), (89., 9.)], .17, .38), ([(52., 15.), (47., 18.), (37., 20.)], .16, .38),
	([(33., 14.), (30., 24.), (31., 34.)], .13, .36), ([(22., 12.), (20., 22.), (21., 32.)], .12, .36)]


def relief(a):
	"""Height of the skin in millimetres over the modelled form."""
	p, s, z = a.p, a.s, a.z
	m, pip, dip, end = a.joints.T
	h = np.zeros(len(p))
	drift = noise(p, 5., 1)
	jitter = .40*noise(p, 3.6, 2)+.20*noise(p, 1.2, 3)
	back, front = a.back*a.on, a.front*a.on
	thumb = a.who == 4
	w = a.wide
	# Loose skin over the middle joints lies in folds that close at the sides.
	# Bent fingers draw them flat, see loose in skin_build.py.
	first = np.where(thumb, dip, pip)
	u, v = (s-first)/w, a.arc/w
	reach = bell((u-.2)/7.4)*bell(np.abs(v/9.4)**2.4)*back
	broken = .5*noise(p, 2.4, 4)+.5*noise(p, 6., 1)
	for k, (at, deep, wide) in enumerate([(-9.3, .05, .30), (-7.7, .09, .32), (-6.3, .14, .34), (-5., .19, .36), (-3.8, .17, .32), (-2.7, .24, .36), (-1.6, .20, .32), (-.6, .27, .36), (.5, .20, .32), (1.6, .24, .34), (2.8, .17, .32), (4.1, .19, .34), (5.5, .12, .32), (7.1, .08, .30), (8.8, .05, .30)]):
		bow = at*(1.-.36*(v/8.)**2)+.16*np.sin(.62*v+1.9*k+a.who)+.55*jitter
		gap = ramp(-.55, .22, broken+.22*np.sin(1.1*v+2.3*k))
		h -= deep*fold(u-bow, wide)*reach*(.25+.75*gap)*1.15
	# Short oblique lines join them.
	h -= .055*bell((np.abs((u*.55+v+1.1*jitter+40.) % 2.6-1.3))/.20)*bell((u-.2)/5.5)*bell(np.abs(v/7.5)**2)*back*ramp(-.1, .4, noise(p, 2.8, 5))
	h += .22*bell(u/6.4)*bell(v/7.)*back	# The folds stand a little proud.
	# Fine lines between them, and across the last joint.
	h -= .035*np.maximum(np.cos((u+.05*v*v*np.tanh(u/2.2)+jitter*1.2)*6.3), 0.)**4*bell(u/11.)*bell(np.abs(v/8.2)**3)*back
	u = (s-np.where(thumb, m+400., dip))/w
	for k, (at, deep) in enumerate([(-4.1, .04), (-3., .08), (-2., .11), (-1.1, .15), (-.2, .13), (.8, .12), (1.9, .09), (3.1, .05)]):
		h -= deep*fold(u-at*(1.-.18*(v/7.)**2)-.12*np.sin(.7*v+k+a.who)-.4*jitter, .27)*bell(np.abs(v/8.4)**2.4)*back*(.4+.6*ramp(-.4, .3, broken))
	# Knuckles of the hand: short shallow lines across, none runs far.
	near = np.zeros(len(p))
	for d in DIGITS:
		c = d.root+d.a*1.5
		near = np.maximum(near, bell(np.linalg.norm((a.q-c)*[1., .4, 1.], axis=1)/11.)*a.back*(a.over > c[1]))
	on = near > .02
	bent = p[on]+np.stack([noise(p[on], 3.1, k+2) for k in range(3)], axis=-1)*.7
	line, _ = cells(bent, 2.3, 21, (1.35, 1., .40))
	h[on] -= .040*near[on]*bell(line/.13)*ramp(-.45, .35, noise(p[on], 2.9, 5))
	# Where the thumb closes on the hand its web gathers in faint folds that
	# run together towards the wrist.
	x, z_ = a.x-34., a.side+17.
	fan = np.arctan2(z_, np.maximum(x, 1.))
	run = np.hypot(x, z_)
	gather = bell((run-36.)/20.)*bell((fan+.58)/.34)*(1.-a.on)*ramp(-.25, .35, noise(p, 5.2, 3))*ramp(.2, .8, a.back)
	h -= .062*np.maximum(np.cos(fan*68.+1.3*noise(p, 9., 4)+.8*noise(p, 3.2, 0)), 0.)**3*gather
	# The back of the wrist lies in thin lines from side to side.
	across = np.maximum(np.cos((a.x+.5*drift+1.1*noise(p, 8., 3))*2.4), 0.)**5
	h -= .055*across*bell((a.x+2.)/11.)*a.back*ramp(-.3, .3, noise(p, 4.6, 1))
	# Creases inside the joints.
	v = a.under/w
	ragged = [.42+.78*ramp(-.62, .5, .6*noise(p, 3.4, k+1)+.4*noise(p, 1.3, k+3)) for k in range(2)]
	for at, marks in ((dip, [(-.3, .42, .56), (1.6, .12, .40), (-2.1, .09, .38)]), (np.where(thumb, m, pip), [(-1.7, .43, .58), (1.4, .48, .60), (3.5, .13, .40), (-3.9, .14, .40), (-.2, .09, .36)])):
		for k, (off, deep, wide) in enumerate(marks):
			d = (s-at)/w-off-.018*v*v*np.sign(off)-.3*np.sin(.5*v+k+a.who)-.55*jitter
			h -= deep*crook(d, wide)*front*(1.-.72*ramp(4.5, 10.5, np.abs(v)))*ragged[k % 2]
	base = np.where(thumb, 57., .47*pip)
	for k, (off, deep, wide) in enumerate([(-1.6, .36, .56), (1.1, .42, .60), (4., .13, .42), (-4.6, .10, .40)]):
		d = (s-base)/w-off-.4*np.sin(.33*v+k+a.who)-.6*jitter
		h -= deep*crook(d, wide)*front*ramp(9.6, 4.6, np.abs(v+.9*noise(p, 3.1, k+1)))*ragged[k % 2]
	for knots, deep, wide in LINES:
		m_ = (a.over < 3.) & (a.on < .8)
		if not m_.any(): continue
		r, t = hand.run_past(a.x[m_], a.side[m_]+.7*drift[m_]+.5*jitter[m_], (knots, [.12]+[1.]*(len(knots)-2)+[.05], 1.), .4)
		g = np.zeros(len(p))
		g[m_] = deep*crook(r, wide*(.62+.38*t))*t*(1.-a.back[m_])*(1.-a.on[m_])
		h -= g*(.62+.38*noise(p, 6., 5)+.45*(ragged[0]-.8))
	# Between them lies a wide net of faint ones.
	net, _ = cells(p+np.stack([noise(p, 4.2, k) for k in range(3)], axis=-1)*1.2, 7.4, 17, (1., 1., .72))
	h -= .052*bell(net/.075)*(1.-a.back)*(1.-a.on)*ramp(-.25, .55, noise(p, 5.2, 4))
	return h+grain(a)


def grain(a):
	"""The network of lines on the back, ridges on the pads."""
	p, s, z = a.p, a.s, a.z
	end = a.joints[:, 3]
	wrap = p+np.stack([noise(p, 1.9, k) for k in range(3)], axis=-1)*.34
	fine, _ = cells(wrap, .92, 3, (1.35, 1., 1.))
	wide, tall = cells(wrap, 2.7, 7, (1.5, 1., .92))
	back = a.back
	net = -(.019*bell(fine/.16)+.033*bell(wide/.10)*ramp(-.6, .3, noise(p, 6.4, 0)))*back+.010*(tall-.5)*back
	net += .006*noise(p, .42, 4)*back
	# Loose skin never lies quite flat.
	net += .055*noise(p*[1.3, 1., .8], 3.3, 2, 2)*back
	net -= .052*a.aslant+.030*a.root
	# Ridges run across the pads and turn round their middle.
	f = a.front
	c = end-.40*(end-a.joints[:, 2])
	u, v = s-c, a.under
	near = a.on*ramp(-18., -8., u)
	turn = np.array([.5, -.8, .3, .9, -.6])[a.who]
	# Below the core they run down beside each other and out at one side.
	loop = np.hypot(np.maximum(u+.6, 0.)*.92, (v-turn+.22*u*turn)*.88+.35)
	flow = np.where(near > .5, loop, a.x*.96+.25*a.side)+.8*noise(p, 5., 2)
	pores = np.maximum(np.cos(flow*2.*np.pi/.52), -.35)
	net += .012*pores*f*(1.-.45*ramp(-.2, .5, noise(p, 7., 1)))*ramp(.2, 3.4, np.where(near > .5, loop, 9.))
	# Dry skin: short cracks between the ridges and light wear.
	crack, _ = cells(wrap, 3.6, 11, (1., 1., 2.1))
	net -= .035*bell(crack/.05)*f*ramp(-.1, .5, noise(p, 9., 3))
	return net


def tones(a, h):
	"""Linear colour from what is in the skin: blood, pigment and horn."""
	p, s = a.p, a.s
	m, pip, dip, end = a.joints.T
	thumb = a.who == 4
	first = np.where(thumb, dip, pip)
	w = a.wide
	base = np.log(np.array([[.415, .272, .196]]))*a.back[:, None]+np.log(np.array([[.500, .312, .222]]))*a.front[:, None]
	blood = .21*noise(p, 9., 1, 2)+.20*noise(p, 3.4, 2, 2)+.10*noise(p, 1.3, 5)
	pigment = .12*noise(p, 13., 3, 2)+.10*noise(p, 2.2, 4, 2)
	horn = .10*noise(p, 7., 5)
	u = (s-first)/w
	joint = bell(u/6.8)*bell(a.arc/w/9.5)*a.back*a.on
	last = bell((s-dip)/w/4.6)*bell(a.arc/w/8.5)*a.back*a.on*(~thumb)
	blood += .50*joint+.32*last
	pigment += .20*joint+.10*last
	for d in DIGITS:
		c = d.root+d.a*1.5
		near = bell(np.linalg.norm(a.q-c-[0., 9., 0.], axis=1)/9.5)*a.back
		blood += .40*near
		pigment += .10*near
	# Blood stands in the fingertips and around the nails, the heel is mottled.
	tip = ramp(dip+5., end-3., s)*a.on
	blood += tip*(.62*a.front+.42*a.back)
	start, long = a.nail[:, 0], a.nail[:, 1]
	ring = bell((s-start+1.5)/3.)*bell(a.z/w/7.5)*a.back*a.on
	blood += .30*ring
	heel = (1.-a.on)*a.front*(bell(np.hypot(a.x-28., a.side-24.)/17.)+bell(np.hypot(a.x-30., a.side+22.)/19.)+.7*bell((a.x-84.)/10.))
	blood += heel*(.36+.55*noise(p, 3.6, 3, 2))
	blood -= .16*(1.-a.on)*a.back*bell((a.x-46.)/22.)
	# Between the joints the back of a finger is paler and yellower.
	pale = a.on*a.back*(1.-joint)*(1.-tip)
	blood -= .15*pale
	blood += pale*(.17*noise(p, 2.7, 6, 2)+.12*noise(p, 6., 7))+.07*a.aslant+.30*a.root
	pigment += pale*.12*noise(p, 1.7, 8)+.06*a.aslant+.42*a.root
	horn += .32*a.front*(1.-tip)+.34*a.front*ramp(.03, .30, -h)
	pigment += .24*a.back*ramp(.04, .30, -h)-.12*a.front
	blood += .40*a.front*ramp(.10, .50, -h)
	# Spots that years have left, a few pale marks of old cuts.
	for c, r, k in SPOTS:
		d = np.linalg.norm(p-c, axis=1)
		pigment += k*ramp(1.25, .55, d/r+.28*noise(p, 1.1, 2))
	for c, along, long_, k in CUTS:
		q = p-c
		t = q@along
		d = np.linalg.norm(q-t[:, None]*along-.0*q, axis=1)
		mark = bell((d+.12*noise(p, 1.2, 1))/.36)*ramp(long_, long_*.6, np.abs(t))*k
		blood -= .32*mark
		pigment -= .20*mark
	# Tendons press the blood away, veins show blue through the skin.
	cord, vein = np.zeros(len(p)), np.zeros(len(p))
	m_ = (a.over > 0.) & (a.x < 106.)
	if m_.any():
		for line in hand.CORDS:
			r, t = hand.run_past(a.x[m_], a.side[m_], line, 0.)
			cord[m_] = np.maximum(cord[m_], t*bell(r/2.1))
		for line in hand.VEINS:
			r, t = hand.run_past(a.x[m_], a.side[m_], line)
			vein[m_] = np.maximum(vein[m_], t*bell(r/1.7))
	cord *= a.back
	vein *= a.back
	blood -= .17*cord
	horn += .12*cord
	log = base-blood[:, None]*[.055, .40, .33]-pigment[:, None]*[.34, .52, .70]-horn[:, None]*[.02, .08, .30]
	log += vein[:, None]*[-.31, -.08, .02]
	c = np.exp(log)
	# Dry skin scatters more on what stands up.
	ash = (.20*joint+.20*ring+.12*a.back)*ramp(-.02, .06, h)*ramp(-.3, .4, noise(p, 2.6, 0, 2))
	c = c+(np.array([[.52, .43, .37]])-c)*np.clip(ash, 0., .4)[:, None]
	# A little ink from the ballpoint, worn nearly off.
	i = DIGITS[1]
	d = np.linalg.norm(p-i.out(i.joints[2]+3., 1.5, -7.4)*SCALE, axis=1)
	ink = .30*ramp(3.1, .8, d+1.2*noise(p, 1.6, 4))*ramp(-.3, .3, noise(p, .8, 1))
	c = c*(1.-ink[:, None]*[.55, .40, .10])
	# Oil lies on the fingers and in the pores of the back, folds are dull.
	rough = .53+.08*a.front*(1.-tip)-.03*a.back*a.on+.05*noise(p, 1.7, 1, 2)+.05*noise(p, 11., 2)
	rough = rough+.14*ramp(.03, .25, -h)+.07*joint+.03*cord-.03*a.front*tip+.05*vein
	return np.clip(c, .01, .9), np.clip(rough, .2, .95)


def marks():
	"""Fixed places for spots and scars on the back."""
	spots, cuts = [], []
	r = np.random.default_rng(1997)
	d = np.load(CACHE/"lean.npz")
	p, n = d["p"].astype(float), d["n"]
	q = p[(n[:, 1] > .6) & (p[:, 0] > -8.) & (p[:, 0] < 122.)]
	for _ in range(46):
		big = r.random() < .16
		spots.append((q[r.integers(len(q))], r.uniform(1.1, 2.1) if big else r.uniform(.28, .75), r.uniform(.2, .4) if big else r.uniform(.14, .40)))
	for at, way, long_, k in [((61., 0., 21.), (.8, 0., .6), 5.5, .9), ((112., 0., -27.), (.35, 0., .94), 3.4, 1.), ((38., 0., -2.), (1., 0., -.3), 3., .7)]:
		c = q[np.argmin(np.hypot(q[:, 0]-at[0], q[:, 2]-at[2]))]
		cuts.append((c, unit(np.array(way)), long_, k))
	return spots, cuts


SPOTS, CUTS = marks() if (CACHE/"lean.npz").exists() else ([], [])


def raster(uv, t, size, rim=2.5):
	"""The face and the place in it for every texel, and a few past each border."""
	face = np.full((size, size), -1, np.int32)
	bary = np.zeros((size, size, 2), 'f')
	best = np.full((size, size), -rim, 'f')
	q = uv*size-.5
	for i, (a, b, c) in enumerate(q[t]):
		x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)-rim).astype(int), 0)
		x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)+rim).astype(int)+1, size)
		x, y = np.arange(x0, x1)[None], np.arange(y0, y1)[:, None]
		e, f = b-a, c-a
		det = e[0]*f[1]-e[1]*f[0]
		if abs(det) < 1e-9: continue
		u = ((x-a[0])*f[1]-(y-a[1])*f[0])/det
		v = ((y-a[1])*e[0]-(x-a[0])*e[1])/det
		w = 1.-u-v
		# How far outside, in texels.
		g = c-b
		out = np.minimum(np.minimum(u*abs(det)/np.hypot(*f), v*abs(det)/np.hypot(*e)), w*abs(det)/np.hypot(*g))
		out = np.minimum(out, 0.)
		here = best[y0:y1, x0:x1]
		m = out > here
		if not m.any(): continue
		here[m] = out[m]
		face[y0:y1, x0:x1][m] = i
		bary[y0:y1, x0:x1][m] = np.stack((u[m], v[m]), axis=-1)
	return face, bary, best


def spread(image, mask):
	"""Carry the colours of the pieces over the gaps between them."""
	at = distance_transform_edt(~mask, return_distances=False, return_indices=True)
	return image[at[0], at[1]]


def form(size, anew=False):
	"""Where each texel lies on the skin and which way the skin faces there."""
	path = CACHE/("texels_%d.npz" % size)
	if path.exists() and not anew:
		d = np.load(path)
		return {k: d[k] for k in d.files}
	d = np.load(CACHE/"lean.npz")
	at, uv, t = d["at"], d["uv"].astype(float), d["t"]
	p, n = d["p"].astype(float)[at], d["n"].astype(float)[at]
	sheet = np.column_stack((uv[:, 0], 1.-uv[:, 1]))
	tan = tangents(p, n, sheet*[1., -1.], t)
	face, bary, best = raster(sheet, t, size)
	mask = face >= 0
	f = t[face[mask]]
	b = np.column_stack((1.-bary[mask].sum(1), bary[mask]))[..., None]
	P = (p[f]*b).sum(1)
	N = unit((n[f]*b).sum(1))
	T = (tan[f][..., :3]*b).sum(1)
	T = unit(T-N*(T*N).sum(1, keepdims=True))
	B = np.cross(N, T)*tan[f[:, 0], 3][:, None]
	G = np.zeros_like(P)
	print("Texels", len(P), "of", size*size, flush=True)
	step = 200000
	for i in range(0, len(P), step):
		k = slice(i, i+step)
		q = P[k]
		g = hand.gradient(q, .05)
		q = q-np.clip(hand.field(q), -.6, .6)[:, None]*g/np.maximum((g*g).sum(1, keepdims=True), .1)
		P[k], G[k] = q, unit(hand.gradient(q, .05))
		print("%d%%" % (100*min(i+step, len(P))//len(P)), end=" ", flush=True)
	print()
	out = dict(mask=mask, strict=best > -1e-3, p=P.astype('f'), g=G.astype('f'), t=T.astype('f'), b=B.astype('f'))
	np.savez(path, **out)
	return out


def tilt(h, p, mask):
	"""The slope of a height on the skin, from the texels to each side."""
	size = mask.shape[0]
	full = np.zeros((size, size, 4), 'f')
	full[mask] = np.column_stack((p, h))
	sides = []
	for axis in (0, 1):
		a, b = np.roll(full, 1, axis), np.roll(full, -1, axis)
		ma, mb = np.roll(mask, 1, axis), np.roll(mask, -1, axis)
		a = np.where(ma[..., None], a, full)[mask]
		b = np.where(mb[..., None], b, full)[mask]
		sides.append(b-a)
	u, v = sides
	e, f, g = (u[:, :3]**2).sum(1), (u[:, :3]*v[:, :3]).sum(1), (v[:, :3]**2).sum(1)
	det = np.maximum(e*g-f*f, 1e-9)
	a, b = (g*u[:, 3]-f*v[:, 3])/det, (e*v[:, 3]-f*u[:, 3])/det
	return a[:, None]*u[:, :3]+b[:, None]*v[:, :3]


def even(a, T, B, mask):
	"""The measured form has a thin seam wherever a digit ends beside the next,
	and a flat spot at the end of each. Skin has neither: there the way it faces
	comes from its surroundings."""
	size = mask.shape[0]
	k = 2.5*size/2048.

	def soft(q, width):
		full = np.zeros((size, size), 'f')
		full[mask] = q
		return gaussian_filter(full, width)[mask]
	calm = unit(np.stack([soft(a.n[:, i], k) for i in range(3)], axis=-1))
	kink = np.clip(1.6*soft(ramp(.010, .024, 1.-(calm*a.n).sum(1)), .5*k), 0., 1.)
	start, long = a.nail[:, 0], a.nail[:, 1]
	kink *= 1.-ramp(-3.5, -1.5, a.y)*ramp(-7., -4., a.s-start)*ramp(4., 2., a.s-start-long)*a.on
	kink *= ramp(1.5*k, 3.*k, distance_transform_edt(mask)[mask])
	n = unit(a.n*(1.-kink[:, None])+calm*kink[:, None])
	lean = unit(np.cross(T, B))
	lean *= np.sign((lean*n).sum(1, keepdims=True))
	tip = (ramp(2.4, 1.3, np.hypot(a.y, a.z))*ramp(-1.2, -.4, a.s-a.joints[:, 3])*a.on)[:, None]
	return unit(n*(1.-tip)+lean*tip)


def paint(size=SIZE, anew=False):
	x = form(size, anew)
	mask, strict, P, G, T, B = [x[k] for k in ("mask", "strict", "p", "g", "t", "b")]
	a = Place(P, G)
	G = even(a, T, B, mask)
	h = relief(a).astype('f')
	d = tilt(h, P, mask)
	d -= G*(d*G).sum(1, keepdims=True)
	true = unit(G-np.clip(d, -1.5, 1.5))
	flat = np.zeros((size, size), 'f')
	flat[mask] = h
	keep = strict[mask]
	full = spread(flat, mask)
	cavity = np.zeros((size, size), 'f')
	k_ = size/2048.
	for r, k in ((2.2, 2.6), (6., 1.7), (15., .9)): cavity += k*np.maximum(gaussian_filter(full, r*k_)-full, 0.)
	# Even the bottom of a crease gets the light that runs through the skin,
	# most where the skin is thick and wet, on the inside of the hand.
	inner = np.zeros((size, size), 'f')
	inner[mask] = a.front
	inner = spread(inner, mask)
	cavity = .14+.24*inner+(.86-.24*inner)*np.exp(-(1.05-.25*inner)*cavity)
	c, rough = tones(a, h)
	print("Colour of the back %s, of the palm %s" % tuple(np.round(c[m].mean(0), 3) for m in ((a.back > .9) & (a.on < .1), (a.front > .9) & (a.on < .1))))
	def sheet(q):
		full = np.zeros((size, size)+q.shape[1:], 'f')
		full[mask] = q
		return spread(full, mask)
	colour = sheet(c.astype('f'))
	slope = sheet(np.column_stack(((true*T).sum(1), (true*B).sum(1))).astype('f'))
	shown = np.where(colour < .0031308, colour*12.92, 1.055*np.maximum(colour, 1e-6)**(1./2.4)-.055)
	dither = np.random.default_rng(5).random((size, size, 1))-.5
	out = np.dstack((shown*255.+dither, cavity[..., None]*255.))
	Image.fromarray(np.uint8(np.clip(np.round(out), 0, 255)), "RGBA").save(OUT/"skin_tone.png", compress_level=6)
	out = np.dstack((slope*127.5+127.5, sheet(rough.astype('f'))*255.))
	Image.fromarray(np.uint8(np.clip(np.round(out), 0, 255)), "RGB").save(OUT/"skin_relief.png", compress_level=6)
	np.savez(CACHE/"sheet.npz", height=flat, mask=mask)


if __name__ == "__main__":
	paint(int(sys.argv[1]) if len(sys.argv) > 1 else SIZE, "form" in sys.argv)
