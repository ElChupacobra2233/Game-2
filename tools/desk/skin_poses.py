"""The things the operator holds, and how the hand closes on each of them.

Each function sets up one hold for skin_fit.py. The angles it finds are kept
in skin_poses.json, so that a build does not depend on the solver.
Run with the names of the holds to solve them again.
"""
import json, re, sys
from functools import lru_cache
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
import skin_hand as hand
from skin_hand import DIGITS, SCALE, unit, ramp
from skin_fit import Fit, mould, pad, middle, plate, root, spot
from skin_pose import Pose, Skin

KEPT = Path(__file__).with_suffix(".json")
LEAN = Path(__file__).resolve().parents[2]/"build"/"skin"/"lean.npz"
CUFF = np.array([-6., -1., 0.])*SCALE	# The joint of the sleeve, on the hand.
EYE = np.array([-63.97, -205.85, 494.41])	# The operator's, from the right-hand grip.


def centre(i, share=.5):
	d = DIGITS[i]
	return d.out(d.joints[2]+share*(d.length-d.joints[2]), 0., 0.)*SCALE


# Where the sleeve is fastened in each space, and which way the arm leaves it.
SLEEVE = {
	"red": ((26.5, 35.5, 74.5), (.4069, 0., .9135)), "beige": ((26.5, 35.5, 74.5), (.4069, 0., .9135)), "fist": ((26.5, 35.5, 74.5), (.4069, 0., .9135)),
	"point": ((151.3, 43.3, -21.1), (77., 1., 4.)), "tap": ((150.2, 73.5, -5.7), (.94, .34, 0.)), "pinch": ((138.4, 53.5, 11.8), (.840, .526, .133)),
	"pencil": ((150.9, 30.6, 58.7), (43., -13., 57.))}


def receiver(casting, roll, name):
	a = np.radians(15.)
	f = Fit([(-np.sin(a), 0., -np.cos(a)), (0., 1., 0.), (np.cos(a), 0., -np.sin(a))],
		[(46, 2, 0, 58, 40), (54, -4, 0, 62, 42), (56, -5, 0, 62, 42), (52, -6, 0, 56, 38)], (-30, -40, -20, 15, 12), (24, 35, 68), 8)
	f.solid = mould(casting, roll)
	f.firm = True
	for i in range(4):
		f.contact(pad(i, .52), (.85, .9, 1.1, .95)[i], 1.)
		f.contact(middle(i, .5), .5, .6)
	f.contact(pad(4, .5), .9, 1.)
	f.contact(centre(4), np.zeros(3), 0.)
	f.contact(CUFF, np.array(SLEEVE[name][0]), .3)
	arm = np.array(SLEEVE[name][1])

	def lanes(pose, p):
		x, m = p[[0, 2, 4, 6], 0], p[[1, 3, 5, 7], 0]
		# The thumb lies along the near side, its nail to the operator.
		nail = unit(p[9]-p[8])@unit(EYE)
		return np.concatenate([np.ravel(a) for a in [
			.10*(x-[-25.5, -6., 13., 31.]), .12*(np.diff(m)-18.6), .12*(np.diff(x)-[18.6, 18.2, 18.4]),
			[26.*min(-(pose.basis[:, 0]@arm)-.90, 0.), 5.*min(nail-.72, 0.), .05*max(pose.thumb[4]-24., 0.)]]])
	f.aim(lanes)
	return f


def red(): return receiver(1., -.45, "red")
def beige(): return receiver(.785, -.45, "beige")


# The way of the knock in the space of the fist, and right and up for the operator who watches it.
KNOCK, RIGHT, UP = np.array([[.05, -.59, -.81], [.76, .61, -.22], [-.61, .57, -.55]])
WATCH = np.array([-.508, .429, .747])	# From the fist to the eye.


def fist(over=(0, .66, -95.), bends=(15., 24.), rest=((62., 2., 0., 98., 50.), (64., 0., 0., 102., 54.), (70., -3., 0., 102., 54.), (76., -7., 0., 98., 50.)), thumb=(10., -20., -20., 14., 22.), pull=.12, nail=.8, behind=9.):
	"""Knocking: the middle joints of the first two fingers go ahead of the rest. The thumb
	lies folded along the side of the first, its nail to the operator, its end behind the knuckle."""
	a = np.radians(20.)
	frame = np.array([(-np.sin(a), 0., -np.cos(a)), (0., 1., 0.), (np.cos(a), 0., -np.sin(a))])
	want = np.array(rest)
	f = Fit(frame, rest, thumb, (25, 33, 62), 9, loose=.45)
	f.firm = True
	i, arm = DIGITS[0], np.array(SLEEVE["fist"][1])
	f.contact(CUFF, np.array(SLEEVE["fist"][0]), .4)
	for q in (pad(4, .55), middle(*over), pad(4, 1.), spot(0, i.joints[1]-2., 0.), centre(4, .55)):
		f.contact(q, np.zeros(3), 0.)

	def shape(pose, p):
		touch, side, end, knuckle, bone = p[1:6]
		g = pose.fingers
		return np.r_[26.*min(-(pose.basis[:, 0]@arm)-.93, 0.), 25.*(pose.basis[:, 0]-frame[0]), 25.*(pose.basis[:, 1]-frame[1]),
			.6*(touch-side), .25*(pose.thumb[3:]-np.array(bends)), .5*min((knuckle-end)@KNOCK-behind, 0.), 9.*min(unit(bone-touch)@WATCH-nail, 0.),
			pull*(g[:, [0, 3]]-want[:, [0, 3]]).ravel(), .12*(g[:, 1]-want[:, 1]), .12*g[:, 2]]
	f.aim(shape)
	return f


# Where up from the key lies for the hand at each switch of the radio, the
# second rows of the turns in BENDS of radio_reach.gd. There press.gdshader
# draws the finger 29.5 degrees straighter.
def about(axis, angle):
	return Rotation.from_rotvec(np.array(axis, float)*angle).as_matrix()


RADIO = [(about((0, 1, 0), a)@about((0, 0, 1), b)@about((1, 0, 0), c))[1]
	for a, b, c in ((.7127, .898, -1.0436), (.4827, .7337, -1.2305), (.0341, .9778, -.9053), (.419, 1.1305, -.4512))]


# The hand in the room on the fourth switch, and as it lifts off again. The operator's cup stands beside it.
FOURTH = np.array([[.345485, -.938419, -.003128], [.173401, .067114, -.982562], [.922265, .338918, .185910]])
LIFTED = np.array([[94.40, 800.54, -121.62], [94.18, 800.54, -117.02], [93.96, 803.84, -114.35]])


def about_cup(q):
	"""Room between points in the space of that hand and the cup, as radio_reach_test.gd has it."""
	p = (q@FOURTH.T)[None]+LIFTED[:, None]
	return np.maximum(p[..., 1]-848.5, np.hypot(p[..., 0]-174., p[..., 2]+38.)-42.)


def point(first=(24., 30., 0.), rest=((50., 0., 0., 98., 58.), (54., -3., 0., 102., 60.), (54., -7., 0., 100., 57.)), thumb=(20., 2., 12., 12., 24.), pull=.10):
	"""One finger on a key of the radio, the others folded away. radio_reach.gd turns the hand
	at every switch, so what must stay clear is measured there and not in this space."""
	want = np.array(rest)
	x = unit([-.965, .06, .245])
	y = unit(np.array([.05, 1., -.10])-x*(np.array([.05, 1., -.10])@x))
	f = Fit([x, y, np.cross(x, y)], [(first[0], 2, 0, first[1], first[2]), *rest], thumb, (149, 45, -21), 8)
	f.solid = lambda p: np.where(np.hypot(p[..., 0]-5., p[..., 2]+1.) < 15., p[..., 1], 1e3)	# The cap under the finger.
	f.contact(pad(0, .66), np.array([5., -.6, -1.]), 2.)
	f.contact(CUFF, np.array(SLEEVE["point"][0]), .35)
	tips = Skin(np.array([pad(0, t, a) for t in (.45, .6, .75, .9, 1.02) for a in (150., 180., 210.)]))
	folded = Skin(np.array([spot(i, DIGITS[i].joints[1]+t, a) for i in (1, 2, 3) for t in (-7., 0., 7., 15., 22., 28., 34.) for a in (0., 45., 90., 135., -45., -90., -135.)]
		+[spot(4, DIGITS[4].joints[2]+t, a) for t in (0., 12., 24.) for a in (0., 90., 180., 270.)]))

	def shape(pose, p):
		d, a = pose.fingers[0], pose.fingers[1:]
		out = [.10*(d[0]-first[0]), .10*(d[3]-first[1]), .06*(d[4]-first[2]), pull*(a[:, [0, 3]]-want[:, [0, 3]]), .10*(a[:, 1]-want[:, 1]), .10*a[:, 2], .10*(pose.thumb-thumb)]
		straight = pose.fingers.copy()
		straight[0, 3] -= 29.5
		# A key goes down 5.7 mm. Nothing else may reach the switches beside it.
		tip, rest = tips.bend(Pose(straight, pose.thumb, pose.cup, pose.basis, pose.origin)), folded.bend(pose)
		for up in RADIO: out.append(.30*np.minimum(rest@up-(tip@up).min()-7., 0.))
		out.append(1.5*np.minimum(about_cup(rest)-3., 0.))
		return out
	f.aim(lambda pose, p: np.concatenate([np.ravel(a) for a in shape(pose, p)]))
	f.clear([0], .6)
	return f


STROKE = 5.4	# A key of the telephone goes down so far.


def tap(slope=7.5, roll=34., at=1.8, first=(10., -7., 0., 12., 2.), rest=((17., 2., 0., 71., 38.), (23., 1., 0., 75., 40.), (29., -2., 0., 76., 42.)), thumb=(16., 24., 6., 14., 24.)):
	"""The first finger goes ahead to a key of the telephone, a little bent. The others lie loosely
	folded beside it, clear of the keys because the hand leans on its thumb side, and the thumb
	rests along them."""
	slope, roll = np.radians((slope, roll))
	x = np.array([-np.cos(slope), -np.sin(slope), 0.])
	y = unit(np.array([0., 1., 0.])-x*x[1])
	z = np.cross(x, y)
	up = y*np.cos(roll)-z*np.sin(roll)
	want, easy = np.array([first, *rest]), np.array(thumb)
	f = Fit([x, up, z*np.cos(roll)+y*np.sin(roll)], want, thumb, (145., 73., -4.5), 8)

	def key(p):
		"""The cap that goes down under the finger, and those that stay up behind it. In the
		outer columns the hand is turned, and a corner of the next cap comes nearer."""
		over, near = p[..., 1]-STROKE-.3, 12.9-.24*np.abs(p[..., 2])-p[..., 0]
		edge = np.hypot(np.maximum(over, 0.), np.maximum(near, 0.))
		return np.minimum(p[..., 1], np.where((over > 0.) & (near > 0.), edge, np.maximum(over, near)))
	f.solid = key
	f.contact(pad(0, .60), np.array([at, -.7, -4.]), 2.)	# The fingertip ends short of the next cap.
	f.contact(CUFF, np.array(SLEEVE["tap"][0]), .05)

	def shape(pose, p):
		a = pose.fingers
		return np.r_[.35*(a[0]-want[0]), .14*(a[1:, 0]-want[1:, 0]), .06*(a[1:, 3]-want[1:, 3]), .10*(a[1:, 1]-want[1:, 1]), .10*a[1:, 2],
			.12*(pose.thumb-easy), 30.*(pose.basis[:, 0]-x), 20.*(pose.basis[:, 1]-up)]
	f.aim(shape)
	f.clear([0], .6)
	f.spare([1, 2, 3, 4], 3.4, .9)
	return f


WHEEL_TURN = np.array([[1., 0., 0.], [0., 0., -1.], [0., 1., 0.]])


BEND = (.445, .74, -.74)
AXLE = np.array([17.922014, -15.553484, -27.812192])
ELBOW = (125., 48., 540.)	# From the middle of the wheel. LOW_ELBOW in radio_reach.gd.
SEEN = np.array([408.8, 467.6, 8.])	# The operator's eye at the radio, from the hand on the wheel.
WHEEL = WHEEL_TURN@about((0, 1, 0), BEND[0])@about((0, 0, 1), BEND[1])@about((1, 0, 0), BEND[2])


# The tuning wheel on the desk, and what stands about it as radio_reach_test.gd
# measures it: the stem and basket of the microphone, its foot, the console.
DIAL, FACE = np.array([-181.966, 825., -113.816]), about((0, 1, 0), -.048)
STAND = [np.array([[float(v) for v in row.split(",")] for row in re.findall(r"Vector3\(([^)]*)\)", block)])*1000.
	for block in re.findall(r"const (?:MIC|CAP) := \[(.*?)\]", Path(__file__).with_name("radio_reach_test.gd").read_text(), re.S)]
RODS = [(STAND[0][:-1], STAND[0][1:], np.full(12, 6.8)), (STAND[1][[0, 1, 2, 5]], STAND[1][[1, 2, 5, 6]], np.array([9., 14.5, 17.5, 11.6]))]
CONSOLE = about((0, 1, 0), .304)@about((1, 0, 0), .223)


def about_radio(q, turn):
	"""Room between points in the space of the wheel and the things on the desk."""
	p = (q@about((0, 0, 1), turn).T+[0., 0., -.5])@FACE.T+DIAL
	near = p[..., 1]-760.5
	for a, b, r in RODS:
		way = b-a
		t = np.clip(((p[..., None, :]-a)*way).sum(-1)/(way*way).sum(-1), 0., 1.)
		near = np.minimum(near, (np.linalg.norm(p[..., None, :]-a-t[..., None]*way, axis=-1)-r).min(-1))
	near = np.minimum(near, np.maximum(p[..., 1]-790.5, np.hypot(p[..., 0]+38., p[..., 2]+72.)-61.5))
	k = (p-[-393., 787., -33.])@CONSOLE
	for middle, half in (((0., 3., 0.), (205., 16., 78.5)), ((0., 25., 0.), (196., 9., 60.))):
		near = np.minimum(near, (np.abs(k-middle)-half).max(-1))
	return near


def pinch():
	"""The thumb over the tuning collar and two fingers under it, the hand on edge and to the right
	of the wheel. The dial and its pointer stay in sight between them. The thumb bears down with its
	end joint bent, or it is a straight rod from here, and turns its nail a little towards the eye."""
	x = unit([-.179, -.660, -.729])
	y = unit(np.array([.893, -.421, .162])-x*(np.array([.893, -.421, .162])@x))
	f = Fit([x@WHEEL, y@WHEEL, np.cross(x, y)@WHEEL], [(9, 22, -4, 65, 13), (27, 23, 13, 45, 23), (45, 2, 0, 51, 32), (38, -15, 0, 56, 36)],
		(-6, -61, -41, -6, -11), (np.array([70.8, 34.9, 95.5])-AXLE)@WHEEL, 14, 1.3)

	def ring(p):
		"""The collar, the hub inside it and the flange they stand on."""
		q = p@WHEEL.T+AXLE
		r, z = np.hypot(q[..., 0], q[..., 1]), q[..., 2]
		return np.minimum(np.minimum(np.maximum(r-24.43, z+2.35), np.maximum(r-19.4, z)), np.maximum(r-44.8, z+13.4))
	f.solid = ring
	f.firm = True
	holds = ((0, .80), (1, .78), (4, .80))
	turn, deep = np.radians([-65., -113., 56.]), np.array([24.1, 24.1, 23.2])
	touch = np.stack([deep*np.cos(turn), deep*np.sin(turn), [-2.6, -3.5, -4.6]], 1)
	for (i, share), at in zip(holds, touch): f.contact(pad(i, share), (at-AXLE)@WHEEL, 1.6)
	for i, share in holds: f.contact(centre(i, share), np.zeros(3), 0.)
	f.contact(CUFF, np.zeros(3), 0.)
	# The tips end above the flange.
	f.clear([0, 1, 4])
	for i in (0, 1, 4):
		for along in (.9, 1., 1.08):
			for angle in (100., 140., 180., 220., 260.):
				f.touch.append(pad(i, along, angle))
				f.need.append((None, (.55, 2.5)))
	skin = Skin(np.array([spot(i, s, a) for i, d in enumerate(DIGITS) for s in (*(d.joints[1]*t for t in (.5, 1., 1.3, 1.7, 2.1)), d.length-8., d.length-2.) if s < d.length for a in (0., 90., 180., 270.)]))
	hoops = [(t, 38. if t < 30. else 41. if t < 60. else 50., a) for t in (-6., 8., 25., 45., 70., 100., 140., 190.) for a in np.radians(np.arange(0., 360., 36.))]
	along, wide, round_ = np.array(hoops).T

	def face(pose, p):
		out = [1.2*(1.-unit((p[3+k]-p[k])@WHEEL.T)@unit([touch[k, 0], touch[k, 1], 9.])) for k in range(2)]
		g = pose.fingers
		out += [12.*(unit(p[5]-p[2])@unit(SEEN-p[5])-.39), .4*(pose.thumb[4]-29.), .3*min(pose.thumb[3]+14., 0.)]
		return np.r_[out, .10*np.minimum(g[:2, 4]-14., 0.), .15*np.maximum(np.abs(g[:, 1])-14., 0.), .1*np.maximum(np.abs(g[:, 2])-9., 0.)]

	def room(pose, p):
		"""The wheel turns the wrist between two stops. Hand and sleeve stay clear at both and a little beyond."""
		q, joint = skin.bend(pose)@WHEEL.T+AXLE, p[6]@WHEEL.T+AXLE
		arm = unit(np.array(ELBOW)-joint)
		u = unit(np.cross(arm, [0., 1., 0.]))
		cloth = joint+along[:, None]*arm+wide[:, None]*(np.cos(round_)[:, None]*u+np.sin(round_)[:, None]*np.cross(u, arm))
		out = [40.*min(-(WHEEL@pose.basis[:, 0])@arm-np.cos(np.radians(38.)), 0.)]
		for turn in (-.25, -.04, .142):
			out.append(.5*np.minimum(about_radio(q, turn)-3.7, 0.))
			out.append(.25*np.minimum(about_radio(cloth, turn)-2.5, 0.))
		return np.concatenate([np.atleast_1d(o) for o in out])
	f.aim(face)
	f.aim(room)
	return f


PENCIL = unit([.727, .647, .227])
BARREL = 5.2


def on_barrel(t, angle, deep=0.):
	"""A place on the pencil: millimetres from its point, degrees from the top towards the operator."""
	up = unit(np.array([0., 1., 0.])-PENCIL*PENCIL[1])
	side = np.cross(PENCIL, up)
	side = side if side[2] > 0. else -side
	a = np.radians(angle)
	return PENCIL*t+(BARREL-deep)*(np.cos(a)*up+np.sin(a)*side)


RISE = unit(np.array([0., 1., 0.])-PENCIL*PENCIL[1])	# Up from the pencil, and off it towards the operator.
SIDE = np.cross(PENCIL, RISE)*np.sign(np.cross(PENCIL, RISE)[2])
FACING = unit([-.036, .59, .81])


@lru_cache
def places(part):
	"""Points of the skin at rest: the web of the thumb, the heel, the ends of three fingers."""
	p = np.load(LEAN)["p"].astype(float)
	x, y, z = p.T
	if part == "web": at = (x > 56.) & (x < 98.) & (z > -64.) & (z < -19.) & (y > -38.) & (y < 9.)
	elif part == "heel": at = (x > 2.) & (x < 62.) & (z > 12.) & (y < -6.)
	else:
		s = Skin(p)
		at = np.any([(s.who == i) & (s.at[:, i, 0] > DIGITS[i].joints[1]) for i in (1, 2, 3)], axis=0)
	return Skin(p[np.random.default_rng(3).permutation(np.flatnonzero(at))[:90 if part == "heel" else 150]])


def pencil():
	"""The marking grip: pads of thumb and first finger, the side of the second below.
	The pencil lies in the web of the thumb and the heel of the hand on the paper."""
	x = unit([-.62, .10, -.78])
	y = unit(np.array([.66, .62, -.42])-x*(np.array([.66, .62, -.42])@x))
	f = Fit([x, y, np.cross(x, y)], [(38, 0, 0, 55, 14), (46, 0, 0, 66, 26), (54, -2, 0, 74, 38), (56, -4, 0, 74, 38)], (-5, -40, -38, 8, 2), (164, 40, 54), 8, 2.)

	def held(p):
		t = np.clip(p@PENCIL, 9., 150.)
		off = p-t[..., None]*PENCIL
		barrel = np.linalg.norm(off, axis=-1)-BARREL
		# Behind the fingers skin gives way downwards, never over the top.
		h, s = off@RISE, off@SIDE
		below = -h-np.sqrt(np.maximum(BARREL**2-s**2, 0.))
		barrel = np.where((t > 58.) & (t < 112.) & (np.abs(s) < BARREL) & (h > -BARREL) & (h < 9.), below, barrel)
		return np.minimum(barrel, p[..., 1]-1.)
	f.solid = held
	f.contact(pad(0, .60), on_barrel(50., -28.), 1.2)
	f.contact(pad(4, .55), on_barrel(54., 105., 1.6), 1.1)
	d = DIGITS[1]
	f.contact(spot(1, d.joints[2]+.40*(d.length-d.joints[2]), -118.), on_barrel(43., -160.), 1.)
	f.contact(CUFF, np.array(SLEEVE["pencil"][0]), .05)
	f.contact(centre(0, .60), np.zeros(3), 0.)
	f.contact(centre(4, .55), np.zeros(3), 0.)
	away = [unit(on_barrel(t, a)-PENCIL*t) for t, a in ((50., -28.), (54., 105.))]

	def grasp(pose, p):
		"""The nails look away from the pencil, that of the thumb at the operator."""
		first, thumb = unit(p[4]-p[0]), unit(p[5]-p[1])
		return [6.*min(first@away[0]-.75, 0.), 9.*min(thumb@away[1]-.9, 0.), 4.*min(thumb@FACING-.45, 0.)]

	def easy(pose, p):
		a, t = pose.fingers, pose.thumb
		return np.r_[.5*min(pose.cup-3., 0.), .12*min(a[0, 0]-18., 0.), .05*max(a[0, 3]-66., 0.), .22*np.minimum(a[:, 1]+[15., 13., 10., 10.], 0.), .15*np.maximum(np.abs(a[:, 2])-10., 0.),
			.25*min(t[1]+48., 0.), .25*min(t[2]+45., 0.), .1*min(t[4], 0.), 1.2*min(p[3, 1]-31., 0.)]

	def web(pose, p):
		skin = places("web")
		q = skin.bend(pose)
		off = q-(q@PENCIL)[:, None]*PENCIL
		h, s, r = off@RISE, off@SIDE, BARREL+.4
		past = np.where(skin.thumb < .25, s+r, np.where(skin.thumb > .75, r-s, 1e3))
		return .30*np.maximum(np.minimum(h+r, past), 0.)

	def heel(pose, p):
		y = places("heel").bend(pose)[:, 1]
		return np.r_[.45*np.minimum(y+.2, 0.), .6*(np.sort(y)[:3].mean()-.4)]

	def tips(pose, p):
		"""They float over the paper, or every fold of it would lift the wrist."""
		y = places("tips").bend(pose)[:, 1]
		return np.r_[.6*np.minimum(y-3.9, 0.), .3*(np.sort(y)[:3].mean()-3.9)]
	for call in (grasp, easy, web, heel, tips): f.aim(call)
	f.clear([1, 2, 3])
	# The pencil lies beside the nail of the second finger, not on it.
	for share in (.0, .3, .6):
		f.touch.append(plate(1, share, -1.))
		f.need.append((None, (.5, 1.8)))
	f.skip = lambda p: (p[:, 0] < 62.) & (p[:, 1] < -6.) | (p[:, 0] > 56.) & (p[:, 0] < 98.) & (p[:, 2] > -64.) & (p[:, 2] < -19.) & (p[:, 1] > -38.) & (p[:, 1] < 9.)
	return f


HOLDS = dict(red=red, beige=beige, fist=fist, point=point, tap=tap, pinch=pinch, pencil=pencil)


def load(name):
	x = np.array(json.loads(KEPT.read_text())[name])
	return HOLDS[name]().pose(x)


def solve(names, points, rounds=26):
	kept = json.loads(KEPT.read_text()) if KEPT.exists() else {}
	for name in names:
		print(name)
		f = HOLDS[name]()
		if "again" in sys.argv and name in kept: f.guess = np.array(kept[name])
		f.solve(points[~f.skip(points)] if f.skip else points, rounds)
		kept[name] = [round(float(v), 3) for v in f.guess]
		KEPT.write_text("{\n"+",\n".join('"%s": %s' % (k, json.dumps(kept[k])) for k in HOLDS if k in kept)+"\n}\n")


if __name__ == "__main__":
	v = np.load(LEAN)["p"].astype(float)
	v = v[np.random.default_rng(1).choice(len(v), 520, replace=False)]
	solve([a for a in sys.argv[1:] if a in HOLDS] or list(HOLDS), v[v[:, 0] > 8.])
