"""The things in the hands: a torch for three D cells and a pry bar of hexagonal steel.
Millimetres, the axis is x with the head at -x, 0 is the middle of the grip.

    python tools/things/model.py torch bar hook knife axe    writes build/things/name.npz and its three sheets

surface: colour as displayed, and roughness. relief: slope along u and v, the mean square of
both, and how open the groove is. stuff: metal, how open the place is, 0, 0.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"desk"))	# The operator's hand is made there.
from skin_hand import ramp, unit

OUT = Path(__file__).resolve().parents[2]/"build"/"things"
STEEP = 1.5		# The slope that a full sheet value stands for.


def noise(shape, seed, beta=1.6, stretch=(1., 1.), low=1.):
	"""Even noise from -1 to 1 that repeats at the borders. stretch: longer along v or u."""
	rng = np.random.default_rng(seed)
	h, w = shape
	fy, fx = np.fft.fftfreq(h)*h*stretch[0], np.fft.rfftfreq(w)*w*stretch[1]
	r = np.sqrt(fy[:, None]**2+fx[None]**2)
	a = np.where(r < low, 0., np.maximum(r, low)**-beta)
	n = np.fft.irfft2(np.fft.rfft2(rng.normal(size=shape))*a, s=shape)
	rank = np.argsort(np.argsort(n.ravel()[::7]))
	order = np.sort(n.ravel()[::7])
	return (np.interp(n, order, np.linspace(-1., 1., len(order)))).astype(np.float32)


def display(c):
	c = np.clip(c, 0., 1.)
	return np.where(c < .0031308, c*12.92, 1.055*c**(1/2.4)-.055)


def scratches(shape, count, seed, long=(8, 90), lean=None, wide=1):
	"""Lines drawn four times as large, so that their edges are soft."""
	rng = np.random.default_rng(seed)
	h, w = shape
	im = Image.new("L", (w, h), 0)
	d = ImageDraw.Draw(im)
	for _ in range(count):
		x, y = rng.uniform(0, w), rng.uniform(0, h)
		a = rng.uniform(0., np.pi) if lean is None else rng.normal(lean, .35)
		l = rng.uniform(*long)*rng.uniform(.3, 1.)
		x2, y2 = x+l*np.cos(a), y+l*np.sin(a)
		d.line((x, y, x2, y2), fill=int(rng.uniform(70, 255)), width=wide)
		if x2 > w: d.line((x-w, y, x2-w, y2), fill=160, width=wide)
	return np.asarray(im.filter(ImageFilter.GaussianBlur(.6)), np.float32)/255.


def slopes(h, mm_u, mm_v):
	"""Of a height in millimetres, along u and along v."""
	return (np.roll(h, -1, 1)-np.roll(h, 1, 1))/(2.*mm_u), np.gradient(h, axis=0)/mm_v


def save(name, colour, rough, su, sv, open_, metal, deep):
	OUT.mkdir(parents=True, exist_ok=True)
	b = lambda a: np.uint8(np.clip(np.round(np.asarray(a)*255.), 0, 255))
	su, sv = np.clip(su/STEEP, -1., 1.), np.clip(sv/STEEP, -1., 1.)
	Image.fromarray(np.dstack((b(display(colour)), b(rough)))).save(OUT/(name+"_surface.png"))
	Image.fromarray(np.dstack((b(.5+.5*su), b(.5+.5*sv), b(su*su+sv*sv), b(open_)))).save(OUT/(name+"_relief.png"))
	Image.fromarray(np.dstack((b(metal), b(deep), b(metal*0.)))).save(OUT/(name+"_stuff.png"))


def rounded(line):
	"""A profile of (x, r, radius of the rounding) as a fine line."""
	out = []
	for i, (x, r, k) in enumerate(line):
		p = np.array([x, r], float)
		if k <= 0. or i in (0, len(line)-1):
			out.append(p)
			continue
		a, b = np.array(line[i-1][:2], float)-p, np.array(line[i+1][:2], float)-p
		la, lb = np.linalg.norm(a), np.linalg.norm(b)
		half = .5*np.arccos(np.clip(a@b/(la*lb), -1., 1.))
		cut = min(k/np.tan(half), .48*la, .48*lb)
		for t in np.linspace(0., 1., 6):
			out.append((1-t)**2*(p+a/la*cut)+2*t*(1-t)*p+t*t*(p+b/lb*cut))
	out = np.array(out)
	keep = np.r_[True, np.linalg.norm(np.diff(out, axis=0), axis=1) > 1e-4]
	return out[keep]


def lathe(line, step=2.2, around=96):
	"""Points, normals, uv and faces of a turned part. v runs with the length of the profile."""
	p = [line[0]]
	for a, b in zip(line, line[1:]):
		n = max(1, int(np.ceil(np.linalg.norm(b-a)/step)))
		p += [a+(b-a)*(k+1)/n for k in range(n)]
	p = np.array(p)
	s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
	d = np.gradient(p, s, axis=0)
	n = unit(np.column_stack((-d[:, 1], d[:, 0])))	# To the outside when x grows.
	a = np.linspace(0., 2*np.pi, around+1)
	c, k = np.cos(a), np.sin(a)
	q = np.stack((np.repeat(p[:, :1], around+1, 1), p[:, 1:]*c, p[:, 1:]*k), -1)
	m = np.stack((np.repeat(n[:, :1], around+1, 1), n[:, 1:]*c, n[:, 1:]*k), -1)
	uv = np.stack(np.meshgrid(a/(2*np.pi), s/s[-1]), -1)
	i, j = np.meshgrid(np.arange(len(p)-1), np.arange(around), indexing="ij")
	w = around+1
	f = np.concatenate([np.stack((i*w+j, i*w+j+1, i*w+w+j), -1).reshape(-1, 3), np.stack((i*w+j+1, i*w+w+j+1, i*w+w+j), -1).reshape(-1, 3)])
	return q.reshape(-1, 3), m.reshape(-1, 3), uv.reshape(-1, 2), f, p, s


FRONT = -200.		# Of the torch, seen from the middle of the hand.
BODY = [(5., 24.4, 0), (1.2, 25.0, .4), (0., 26.2, .7), (1.0, 28.0, 1.2), (15., 28.5, .5), (15.7, 27.1, .2), (16.8, 27.1, .2), (17.5, 28.6, .5), (25., 28.7, 4.), (39., 28.0, 5.), (64., 21.5, 6.), (67., 20.6, .7),
	(67.7, 19.1, .2), (69., 19.1, .2), (69.8, 19.9, .4), (112., 19.9, .3), (112.7, 19.2, .2), (113.7, 19.2, .2), (114.4, 19.9, .3), (262., 19.9, .3), (262.7, 19.2, .2), (263.7, 19.2, .2), (264.4, 19.9, .3), (282.6, 19.9, .4),
	(283.3, 18.8, .2), (284.6, 18.8, .2), (285.4, 20.2, .6), (306., 20.2, 1.), (311.3, 17.6, 1.4), (312.8, 16.4, .8), (312.8, 14.4, .5), (310.6, 13.6, .3), (310.6, .2, 0)]


def torch():
	line = rounded([(x+FRONT, r, k) for x, r, k in BODY])
	p, n, uv, f, prof, s = lathe(line)
	size = (2048, 1024)
	v, u = np.meshgrid((np.arange(size[0])+.5)/size[0]*s[-1], (np.arange(size[1])+.5)/size[1], indexing="ij")
	x = np.interp(v[:, 0], s, prof[:, 0])-FRONT
	r = np.interp(v[:, 0], s, prof[:, 1])
	x, mm_u, mm_v = x[:, None], 2*np.pi*r[:, None]/size[1], s[-1]/size[0]
	# Diamonds cut by two rollers, 1.3 mm from point to point round the barrel.
	grip = ramp(114.6, 115.4, x)*ramp(261.8, 261., x)
	count = 96
	along = v[:, :1]/(2*np.pi*19.9/count)*.62
	ridge = lambda t: np.abs(t-np.floor(t)-.5)*2.	# 1 in the groove.
	a, b = ridge(u*count+along), ridge(u*count-along)
	cut = np.maximum(ramp(.42, 1., a), ramp(.42, 1., b))*grip
	coin = ramp(287., 288., x)*ramp(304., 303., x)*ramp(.55, 1., ridge(u*150.))	# The edge of the cap at the end.
	n1, n2, n3 = noise(size, 1, 1.3), noise(size, 2, 1.0, (1., 1.4)), noise(size, 3, 2.0)
	fine = noise(size, 4, .55)
	# How sharp the profile turns outwards, worn bright there.
	way = unit(np.gradient(prof, s, axis=0))
	bend = np.gradient(np.unwrap(np.arctan2(way[:, 1], way[:, 0])), s)
	edge = np.interp(v[:, 0], s, np.clip(-bend, 0., 2.))
	k = np.exp(-.5*(np.arange(-14, 15)*mm_v/.42)**2)
	edge = np.convolve(edge, k/k.sum(), "same")[:, None]
	head = ramp(20., 0., x)*.10+ramp(300., 308., x)*.12
	worn = ramp(.42, .66, edge*(.62+head)+.26*n1+.20*n2+.12*fine-.16)
	knock = ramp(.965, .985, noise(size, 7, 1.35)+.06*fine+.02*head)*(1.-.7*grip)
	lines = np.maximum(scratches(size, 200, 11, (6, 70)), .8*scratches(size, 110, 12, (20, 150), lean=1.5))
	tips = grip*ramp(.40, .05, np.maximum(a, b))*ramp(-.2, .8, n3+.4*n2+.35)
	bare = np.clip(np.maximum.reduce([worn, .8*knock, .55*lines*ramp(-.3, .7, n2), .50*tips]), 0., 1.)
	dust = np.clip(cut*(.35+.5*n1)+ramp(.0, .6, np.interp(v[:, 0], s, np.clip(bend, 0., 2.)))[:, None]*.6, 0., 1.)
	black = np.array([.050, .049, .050])*(1.+.10*n3)[..., None]
	metal_c = np.array([.45, .44, .42])*(1.+.18*n2+.14*fine)[..., None]
	colour = black*(1.-bare)[..., None]+metal_c*bare[..., None]
	colour = colour*(1.-.5*dust)[..., None]+np.array([.040, .034, .026])*(.5*dust)[..., None]
	metal = np.clip(.62*(1.-dust)*(1.-bare)+.95*bare, 0., 1.)
	rough = np.clip(.40+.05*n1+.04*fine+.20*dust-.06*grip+(.08-.05*n2)*bare, .18, .9)
	h = -.42*cut-.35*coin-.03*bare+.006*n1
	su, sv = slopes(h, mm_u, mm_v)
	open_ = 1.-.55*cut-.4*coin
	save("torch", colour, rough, su, sv, open_, metal, open_*0.+1.)
	parts = [(p, n, uv, f, 0.)]
	# The rubber over the switch, on the side of the thumb.
	dome = rounded([(0., 9.3, 0), (1.5, 9.1, .5), (1.9, 7.9, .3), (1.2, 7.2, .3), (2.9, 6.6, 1.2), (3.6, 4.2, 2.), (3.7, .05, 0)])
	q, m, w, g, _, _ = lathe(dome[::-1], .8, 40)
	turn = np.array([[0., 0., 1.], [1., 0., 0.], [0., 1., 0.]])	# Its axis stands on the barrel.
	way = SWITCH
	c, k = np.cos(way), np.sin(way)
	spin = np.array([[0., 0., 1.], [c, -k, 0.], [k, c, 0.]])
	q = q@spin.T
	low = 19.4-19.9+np.sqrt(np.maximum(19.9**2-(q@np.array([0., -k, c]))**2, 0.))	# Bedded into the round barrel.
	q = q+np.array([0., c, k])*low[:, None]+np.array([88.+FRONT, 0., 0.])
	parts.append((q, m@spin.T*-1., w*[.1, .02]+[.45, .30], g[:, ::-1], 1.))
	# Glass and mirror. The mirror is only for whoever looks into it.
	bowl = np.array([(6., 24.4), (10., 22.8), (18., 19.), (27., 13.4), (33., 7.), (35., .2)])+[FRONT, 0.]
	q, m, w, g, _, _ = lathe(bowl, 2., 64)
	parts.append((q, -m, w*[1., .02]+[0., .9], g[:, ::-1], 2.))
	return parts


SWITCH = np.radians(150.)	# Round the barrel from the back of the hand, over the wrist, to the finger tips.


def hex_ring(half, edge, count, roll=np.pi/6.):
	"""Points round a hexagon with rounded arrises, flat sides to +y and -y, evenly spaced."""
	from hold import hexagon
	solid = hexagon(half, edge, roll)
	t = np.linspace(0., 2*np.pi, count, endpoint=False)
	way = np.stack((np.cos(t), np.sin(t)), -1)
	r = np.full(count, half*.9)
	for _ in range(60): r = r-solid(np.column_stack((0*r, way*r[:, None])))
	fine = way*r[:, None]
	return fine


HALF, BUTT, NECK, BOW, TURN = 9.5, 112., -338., 40., np.radians(128.)


def bar(count=96):
	"""Swept along its axis: square end, shaft, hook and claw with its slot."""
	steps = list(np.arange(BUTT, NECK, -2.4))+[NECK]
	arc = np.linspace(0., 1., 30)[1:]
	blade = np.linspace(0., 1., 30)[1:]
	centre, along, reach = [], [], []
	for x in steps:
		centre.append((x, 0., 0.)); along.append((-1., 0., 0.)); reach.append(BUTT-x)
	for t in arc:
		a = TURN*t
		centre.append((NECK-BOW*np.sin(a), 0., -BOW*(1.-np.cos(a)))); along.append((-np.cos(a), 0., -np.sin(a))); reach.append(BUTT-NECK+BOW*a)
	c0, d0, r0 = np.array(centre[-1]), np.array(along[-1]), reach[-1]
	for t in blade:
		a = TURN+np.radians(16.)*t
		d = np.array((-np.cos(a), 0., -np.sin(a)))
		centre.append(tuple(c0+52.*t*unit(d0+d))); along.append(tuple(d)); reach.append(r0+52.*t)
	centre, along, reach = np.array(centre), np.array(along), np.array(reach)
	total = reach[-1]
	ring = hex_ring(HALF, 1.1, count)
	flat = ramp(BUTT-NECK+BOW*TURN*.55, total, reach)	# From hexagon to claw.
	wide = 1.+.62*ramp(BUTT-NECK+BOW*TURN*.7, total-6., reach)
	thick = 1.-.86*ramp(BUTT-NECK+BOW*TURN*.45, total, reach)**.85
	side = np.cross(along, [0., 1., 0.])	# Out of the hook and into it.
	pts = []
	for i in range(len(centre)):
		y, z = ring[:, 0].copy(), ring[:, 1].copy()
		# The blade becomes a slab with rounded corners.
		a = np.arctan2(z/9.5, y/9.5)
		k = (np.abs(np.cos(a))**5+np.abs(np.sin(a))**5)**-.2
		sy, sz = 9.5*k*np.cos(a), 9.5*k*np.sin(a)
		y, z = y+(sy-y)*flat[i], z+(sz-z)*flat[i]
		pts.append(centre[i]+np.outer(y*wide[i], [0., 1., 0.])+np.outer(z*thick[i], side[i]))
	pts = np.array(pts)
	# The square end: struck so often that its rim has a small round.
	first = [pts[0]*[1., .0, .0]+pts[0]*[0., k, k]+[d, 0., 0.] for k, d in ((.02, 1.2), (.5, 1.2), (.86, 1.15), (.95, .8), (.99, .3))]
	pts = np.concatenate([np.array(first), pts])
	reach = np.r_[np.linspace(-9., -.4, 5), reach]
	n = len(pts)
	slot = ramp(total-27., total, reach)**.72*5.6*(reach > total-27.)+0.
	# Push the middle of the claw apart into two tines.
	v = pts.copy()
	y = v[..., 1]
	w = np.abs(y).max(1, keepdims=True)
	v[..., 1] = np.where(slot[:, None] > 0., np.sign(np.where(y == 0., 1e-6, y))*(slot[:, None]+np.abs(y)*(1.-slot[:, None]/w)), y)
	i, j = np.meshgrid(np.arange(n-1), np.arange(count), indexing="ij")
	k = (j+1) % count
	cross = (np.sign(pts[-1][j, 1]+1e-6) != np.sign(pts[-1][k, 1]+1e-6)) & (reach[i+1] > total-27.)	# No skin over the slot.
	f = np.concatenate([np.stack((i*count+j, i*count+k, i*count+count+j), -1)[~cross], np.stack((i*count+k, i*count+count+k, i*count+count+j), -1)[~cross]])
	uv = np.column_stack((np.tile(np.arange(count)/count, n), np.repeat((reach-reach[0])/(total-reach[0]), count)))
	v = v.reshape(-1, 3)
	# The walls of the slot and the end of each tine.
	extra_p, extra_f, extra_uv = [v], [f], [uv]
	at = len(v)
	rows = np.flatnonzero(reach > total-27.)
	rows = np.r_[rows[0]-1, rows]
	jump = [j for j in range(count) if np.sign(pts[-1][j, 1]+1e-6) != np.sign(pts[-1][(j+1) % count, 1]+1e-6)]
	(a1, a2) = jump
	for s1, s2 in (((a1+1) % count, a2), ((a2+1) % count, a1)):
		q = np.concatenate([v[rows*count+s1], v[rows*count+s2]])
		m = len(rows)
		g = np.concatenate([np.stack((np.arange(m-1), np.arange(m-1)+1, np.arange(m-1)+m), -1), np.stack((np.arange(m-1)+1, np.arange(m-1)+m+1, np.arange(m-1)+m), -1)])
		extra_p.append(q); extra_f.append(g+at); extra_uv.append(np.column_stack((np.r_[np.full(m, s1/count), np.full(m, s1/count+.02)], np.tile(uv[rows*count, 1], 2))))
		at += len(q)
	last = v[(n-1)*count:n*count]
	for sign in (1., -1.):
		who = np.flatnonzero(np.sign(pts[-1][:, 1]+1e-6) == sign)
		start = who[np.flatnonzero(np.diff(np.r_[who[-1]-count, who]) > 1)[0]] if (np.diff(np.r_[who[-1]-count, who]) > 1).any() else who[0]
		order = [(start+t) % count for t in range(len(who))]
		q = last[order]
		g = np.array([(0, t, t+1) for t in range(1, len(q)-1)])
		extra_p.append(q); extra_f.append(g+at); extra_uv.append(np.column_stack((np.full(len(q), .5), np.full(len(q), .999))))
		at += len(q)
	p, f, uv = np.concatenate(extra_p), np.concatenate(extra_f), np.concatenate(extra_uv)
	bar_sheet(total-reach[0])
	return [("sharp", p, uv, f, 0.)]


def bar_sheet(total):
	size = (4096, 512)
	mm_u, mm_v = 66./size[1], total/size[0]
	v, u = np.meshgrid((np.arange(size[0])+.5)/size[0]*total, (np.arange(size[1])+.5)/size[1], indexing="ij")
	st = (size[0]*mm_v/(size[1]*mm_u), 1.)	# Even noise on a long narrow sheet.
	n1, n2, n3, n4 = [noise(size, k, b, (1./st[0], 1.)) for k, b in ((21, 1.35), (22, 1.0), (23, 1.9), (24, 1.2))]
	fine = noise(size, 25, .5, (1./st[0], 1.))
	x = BUTT-(v-9.)
	near = 5.5-np.abs(((u*6.) % 1.)-.5)*11.	# Millimetres from the nearest arris.
	grip = np.exp(-(x/75.)**2)
	claw = ramp(NECK-30., NECK-150., x)+ramp(total-95., total-30., v)
	butt = ramp(26., 4., v)
	gone = ramp(.18, .30, .80*np.exp(-(near/1.45)**2)+.30*n1+.18*n2+.10*fine+.46*butt+.62*claw+.10*grip-.40)
	chips = ramp(.80, .84, n4+.10*fine)
	gone = np.maximum(gone, chips)
	lines = np.maximum(scratches(size, 340, 31, (10, 120)), .9*scratches(size, 120, 32, (20, 160), lean=1.57))
	gone = np.clip(np.maximum(gone, .8*lines*ramp(-.4, .5, n3)), 0., 1.)
	# Hands and use keep some of it bright, the rest has rusted.
	bright = np.clip(ramp(.0, .55, np.exp(-(near/1.5)**2)*1.25+.40*n2+.55*grip+.50*butt+.95*ramp(total-85., total-15., v)-.35)+.7*lines, 0., 1.)
	rust = np.array([.150, .060, .022])*(1.+.45*n2+.25*fine)[..., None]
	rust = rust+np.array([.10, .045, .010])*ramp(.35, .9, n4)[..., None]
	steel = np.array([.60, .58, .55])*(1.+.12*n1+.12*fine)[..., None]
	iron = steel*bright[..., None]+rust*(1.-bright)[..., None]
	paint = np.array([.0250, .0300, .0300])*(1.+.30*n3+.12*fine)[..., None]
	# Rust has run out from under the paint.
	halo = np.clip(np.asarray(Image.fromarray(np.uint8(255*gone*(1.-bright))).filter(ImageFilter.GaussianBlur(7)), np.float32)/255.*1.6, 0., 1.)*(1.-gone)
	paint = paint*(1.-.5*halo)[..., None]+np.array([.070, .028, .011])*(.5*halo)[..., None]
	colour = paint*(1.-gone)[..., None]+iron*gone[..., None]
	metal = gone*(.92*bright+.10*(1.-bright))
	rough = (1.-gone)*(.40+.09*n1+.06*fine+.18*halo-.10*grip)+gone*(bright*(.33+.06*fine)+(1.-bright)*(.80+.06*fine))
	h = .11*(1.-gone)+.035*(1.-bright)*gone*fine+.012*n1-.03*lines
	h = gaussian_filter(h, .7, mode=("nearest", "wrap"))
	su, sv = slopes(h, mm_u, mm_v)
	save("bar", colour, np.clip(rough, .2, .95), su, sv, 1.-.25*halo, metal, metal*0.+1.)


def creased(p, f, angle=38.):
	"""Normals for every corner of a face, smooth up to this angle. Returns split points."""
	from skin_pose import normals
	e = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
	size = np.linalg.norm(e, axis=1)
	keep = size > 1e-9
	f, e, size = f[keep], e[keep], size[keep]
	g = e/size[:, None]
	# Points at one place belong together.
	key = np.unique(np.round(p/1e-3).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
	corner = key[f].ravel()
	order = np.argsort(corner, kind="stable")
	face = np.repeat(np.arange(len(f)), 3)[order]
	start = np.r_[0, np.flatnonzero(np.diff(corner[order]))+1, len(order)]
	n = np.zeros((len(order), 3))
	limit = np.cos(np.radians(angle))
	for a, b in zip(start[:-1], start[1:]):
		q = face[a:b]
		near = (g[q]@g[q].T > limit).astype(float)*size[q][None]
		n[a:b] = near@g[q]
	out = np.zeros_like(n)
	out[order] = unit(n)
	return f, out.reshape(-1, 3, 3)


def hook():
	"""The bar again, a sixth of a turn back in the fist: the claw then hangs
	to the left when the arm comes from the right and the thumb's side of the hand is seen."""
	c, s = .5, -np.sqrt(.75)
	r = np.array([[1., 0., 0.], [0., c, -s], [0., s, c]])
	return [(how, p@r.T, uv, f, kind) for how, p, uv, f, kind in bar()]


from knife import knife
from axe import axe	# It takes what it needs from here when it is made.
MAKE = dict(torch=torch, bar=bar, hook=hook, knife=knife, axe=axe)

if __name__ == "__main__":
	for name in sys.argv[1:] or list(MAKE):
		p_, n_, uv_, f_, k_, at = [], [], [], [], [], 0
		for part in MAKE[name]():
			if part[0] is not None and isinstance(part[0], str):
				_, p, uv, f, kind = part
				f, n = creased(p, f)
				q = np.column_stack((p[f.ravel()], n.reshape(-1, 3), uv[f.ravel()]))
				q, back = np.unique(np.round(q, 4), axis=0, return_inverse=True)
				p, n, uv, f = q[:, :3], unit(q[:, 3:6]), q[:, 6:], back.reshape(-1, 3)
			else: p, n, uv, f, kind = part
			p_.append(p); n_.append(n); uv_.append(uv); f_.append(f+at); k_.append(np.full(len(p), kind)); at += len(p)
		OUT.mkdir(parents=True, exist_ok=True)
		p, n, f = np.concatenate(p_), np.concatenate(n_), np.concatenate(f_)
		g = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
		same = ((g*n[f].sum(1)).sum(1) > 0.).mean()
		np.savez(OUT/(name+".npz"), p=p, n=n, uv=np.concatenate(uv_), f=f, kind=np.concatenate(k_))
		print(name, len(p), "points", len(f), "faces, looking the way of their normals %.3f" % same, "from", p.min(0).round(1), "to", p.max(0).round(1))
