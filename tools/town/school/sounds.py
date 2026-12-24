#!/usr/bin/env python3
"""Every sound of the school, from nothing: NumPy, mono, 24 kHz, OGG.

	python3 tools/town/school/sounds.py [name ...]

Loops are made in the frequency domain or wrapped round, so they have no seam.
Needs NumPy and ffmpeg. The whole set takes a few seconds.
"""
import json, pathlib, subprocess, sys, zlib
import numpy as np

R = 24000
OUT = pathlib.Path(__file__).resolve().parents[3]/"game/sound/town/school"
SOUNDS = {}

def sound(note, loop=False, peak=.5):
	def keep(f):
		SOUNDS[f.__name__] = (f, note, loop, peak)
		return f
	return keep

def t(s): return np.arange(int(R*s))/R
def noise(rng, s): return rng.standard_normal(int(R*s))
def band(x, low, high, soft=.25):
	"""Circular, so whatever goes in as a loop comes out as one."""
	f = np.fft.rfftfreq(len(x), 1/R)+1e-6
	lo = 1/(1+np.exp(-np.log(f/low)/soft*2)) if low else 1
	hi = 1/(1+np.exp(np.log(f/high)/soft*2)) if high else 1
	return np.fft.irfft(np.fft.rfft(x)*lo*hi, len(x))
def fall(s, tau, rise=.001): return (1-np.exp(-t(s)/rise))*np.exp(-t(s)/tau)
def put(x, at, y, gain=1.):
	i = int(at*R); n = min(len(y), len(x)-i)
	if n > 0: x[i:i+n] += y[:n]*gain
def ring(s, partials):
	"""(frequency, seconds to fall, gain)"""
	return sum(g*np.sin(2*np.pi*f*t(s)+i)*np.exp(-t(s)/d) for i, (f, d, g) in enumerate(partials))
def room(x, rng, s=1.6, mix=.35, dull=2600, wrap=False):
	"""Hard walls over water: dense, dull, long."""
	tail = band(noise(rng, s), 120, dull)*np.exp(-t(s)/(s*.24)); tail /= np.sqrt(np.sum(tail**2))
	n = len(x) if wrap else len(x)+len(tail)
	if wrap:
		pad = np.zeros(n); k = min(n, len(tail)); pad[:k] = tail[:k]
		wet = np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(pad), n)
		return x+wet*mix
	wet = np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(tail, n), n)
	return np.pad(x, (0, n-len(x)))+wet*mix
def drip(rng, f=None):
	f = f or rng.uniform(700, 1900); s = .12
	sweep = f*(1+.5*t(s)/s)
	return np.sin(2*np.pi*np.cumsum(sweep)/R)*fall(s, .022, .002)

def _hum(rng, s, climb=0.):
	"""Mains at 60 Hz through water and an iron pipe. Whole cycles in a loop."""
	x = np.zeros(int(R*s)); k = t(s)
	up = 1+climb*(k/s)**2
	for n, g in [(1,.35),(2,1.),(3,.16),(4,.5),(6,.33),(8,.18),(10,.13),(14,.07),(20,.03)]:
		wob = 1+.18*np.sin(2*np.pi*k*round((.3+n*.07)*s)/s+n)
		x += g*wob*np.sin(2*np.pi*60*n*np.cumsum(up)/R+n*1.7)
	shiver = band(noise(rng, s), 900, 4200)*(.5+.5*np.sin(2*np.pi*120*k))**3
	return x+shiver*(.22+1.5*climb)

@sound("60 Hz and its even partials, with a shiver of noise that opens at 120 Hz", True, .32)
def hum(rng): return room(_hum(rng, 8.), rng, mix=.25, wrap=True)

@sound("The hum climbing by a quarter over two seconds and sinking back", peak=.4)
def hum_swell(rng):
	x = _hum(rng, 2.4, .25)*np.sin(np.pi*t(2.4)/2.4)**1.5
	return room(x, rng)

@sound("Slow water against tiles: noise under 700 Hz in swells, a few drops", True, .22)
def water(rng):
	s = 14.; k = t(s); x = np.zeros(int(R*s))
	for i in range(5):
		x += band(noise(rng, s), 110*(i+1), 260*(i+1))*(.5+.5*np.sin(2*np.pi*k*(i+2)/s+i*2.1))**3/(i+1)
	for i in range(11): put(x, rng.uniform(.2, s-.4), drip(rng), x.std()*rng.uniform(1.5, 4))
	return room(x, rng, 2.2, .5, wrap=True)

@sound("Rain on asphalt and on a flat roof", True, .3)
def rain(rng):
	s = 12.; k = t(s)
	x = band(noise(rng, s), 500, 7000)*(1+.15*np.sin(2*np.pi*k*3/s))+.8*band(noise(rng, s), 90, 420)
	level = x.std()
	for i in range(500):
		put(x, rng.uniform(0, s-.05), band(noise(rng, .03), 800, 6000)*fall(.03, .004), level*rng.uniform(.5, 3))
	return x

@sound("On the dry landing, the switch down: the hum comes back by itself, climbs, and cracks as in the red call", peak=.62)
def hum_back(rng):
	x = np.zeros(int(R*7.4)); n = int(R*4.)
	x[:n] += _hum(rng, 4., .12)*np.linspace(0, 1, n)**1.8*.10
	put(x, 3.97, spark(rng)); return room(x, rng, 1.9, .3, 2400)

@sound("Arc over water: a train of short cracks, the hum torn off, a hiss", peak=.62)
def shock(rng):
	x = np.zeros(int(R*.75))
	for i in range(26): put(x, abs(rng.normal(.0, .11)), band(noise(rng, .02), 1200, 9500)*fall(.02, .003, .0002), rng.uniform(.3, 1))
	put(x, 0, _hum(rng, .3)*fall(.3, .09), .25); put(x, .05, band(noise(rng, .6), 2500, 7500)*fall(.6, .13, .03), .12)
	return room(x, rng, mix=.4)

@sound("The hum climbs, a breaker cracks, the iron rings out. The end of the red call", peak=.7)
def spark(rng):
	x = np.zeros(int(R*2.6)); put(x, 0, _hum(rng, .55, .5)*np.linspace(.3, 1, int(R*.55)), .14)
	put(x, .55, band(noise(rng, .25), 180, 9000)*fall(.25, .018, .0002), 1.); put(x, .555, ring(1.6, [(93,.2,1),(211,.35,.4),(388,.5,.25),(761,.4,.12)]), .5)
	put(x, .57, _hum(rng, 1.2)*np.exp(-t(1.2)/.16), .1)
	return room(x, rng, 2.4, .6)

@sound("A big knife switch pulled down: spring, blade, box", peak=.6)
def switch(rng):
	x = np.zeros(int(R*.8)); put(x, 0, band(noise(rng, .09), 700, 3200)*np.linspace(.1, 1, int(R*.09)), .12)
	put(x, .1, band(noise(rng, .06), 300, 7000)*fall(.06, .006, .0002), 1); put(x, .1, ring(.6, [(142,.07,1),(333,.1,.5),(905,.08,.25),(1630,.05,.12)]), .7)
	put(x, .16, band(noise(rng, .05), 400, 5000)*fall(.05, .005), .4)
	return room(x, rng, .5, .2)

@sound("The same switch pushed up against its stop", peak=.35)
def switch_stuck(rng):
	x = np.zeros(int(R*.4)); put(x, 0, ring(.35, [(170,.04,1),(410,.05,.5),(980,.03,.2)])); put(x, .07, ring(.3, [(165,.03,.5),(402,.04,.3)]))
	return x+.1*band(noise(rng, .4), 500, 2500)*fall(.4, .05)

@sound("A palm on an iron pipe that hums", peak=.35)
def pipe_touch(rng):
	x = _hum(rng, 1.5)*np.sin(np.pi*t(1.5)/1.5); put(x, .0, ring(.6, [(280,.12,1),(777,.2,.5),(1522,.15,.2)]), 1.2); return x

@sound("The same pipe, dead", peak=.3)
def pipe_dead(rng): return ring(.8, [(280,.12,1),(777,.2,.5),(1522,.15,.2)])*(1-np.exp(-t(.8)/.002))

@sound("A chain pulled through two door handles", peak=.5)
def chain(rng):
	x = np.zeros(int(R*1.1))
	for i in range(17):
		f = rng.uniform(1500, 4200); put(x, .05+abs(rng.normal(.25, .19)), ring(.12, [(f,.02,1),(f*1.47,.014,.6),(f*2.2,.01,.3)]), rng.uniform(.2, 1))
	put(x, .3, ring(.5, [(118,.09,1),(247,.12,.5)]), .9)
	return x

@sound("A steel door against its frame", peak=.45)
def door_shut(rng):
	x = ring(.8, [(74,.12,1),(161,.16,.6),(338,.1,.3),(690,.06,.12)]); put(x, 0, band(noise(rng, .08), 200, 3000)*fall(.08, .012), .7); return x

@sound("Knuckles on a small plywood door, twice", peak=.45)
def knock(rng):
	x = np.zeros(int(R*.6))
	for at, g in [(0,.8),(.21,1.)]: put(x, at, ring(.25, [(196,.03,1),(371,.035,.7),(820,.015,.3)])*fall(.25, .06), g)
	return room(x, rng, .5, .15)

@sound("The flat of a fist on the small plywood door, five times, the latch jumping", peak=.62)
def hammer(rng):
	x = np.zeros(int(R*1.7))
	for at, g in [(0,.75),(.19,.9),(.37,1.),(.57,.85),(.74,1.)]:
		at = max(0., at+rng.normal(0, .012)); put(x, at, ring(.4, [(94,.07,1),(151,.05,.8),(287,.035,.45),(530,.02,.2)])*fall(.4, .1), g); put(x, at, band(noise(rng, .05), 150, 1500)*fall(.05, .010, .0004), g*.55)
		for k in range(3): put(x, at+.035+.022*k+rng.uniform(0, .006), ring(.06, [(1830,.008,1),(2960,.006,.6),(4100,.004,.3)]), g*.16*.6**k)
	return room(x, rng, .8, .3, 2200)

@sound("Plywood on a magnet latch, a dry hinge", peak=.4)
def little_door(rng):
	x = np.zeros(int(R*1.1)); put(x, 0, ring(.2, [(310,.02,1),(940,.012,.5)])); k = t(.8)
	put(x, .12, np.sin(2*np.pi*np.cumsum(620+130*np.sin(2*np.pi*k*1.1)+rng.standard_normal(len(k)).cumsum()*.12)/R)**5*np.sin(np.pi*k/.8)**2*(.6+.4*np.sin(2*np.pi*23*k)), .22)
	return room(x, rng, .5, .2)

@sound("Wool and rubber boots picked up off a shelf, water running off", peak=.35)
def lift(rng):
	x = band(noise(rng, 1.4), 250, 2400)*(np.exp(-((t(1.4)-.25)/.13)**2)+.6*np.exp(-((t(1.4)-.7)/.2)**2))
	for i in range(12): put(x, .6+abs(rng.normal(.1, .25)), drip(rng), x.std()*rng.uniform(.6, 2))
	return x

@sound("A drawing turned over on a counter", peak=.3)
def paper(rng):
	x = band(noise(rng, .5), 1400, 8000)*np.abs(band(noise(rng, .5), 4, 45))*np.sin(np.pi*t(.5)/.5); return x

@sound("Card out of a brass holder", peak=.3)
def card(rng):
	x = band(noise(rng, .35), 1800, 7000)*np.linspace(.2, 1, int(R*.35))**2*.3; put(x, .29, ring(.06, [(2100,.008,1),(3300,.006,.5)]), .5); return x

@sound("Card pushed over linoleum under a door, taken from the other side", peak=.3)
def card_under(rng):
	x = np.zeros(int(R*1.6)); put(x, 0, band(noise(rng, .5), 1000, 5000)*np.sin(np.pi*t(.5)/.5), .4)
	put(x, 1.05, band(noise(rng, .3), 1300, 6000)*np.sin(np.pi*t(.3)/.3)**2, .3); return x

@sound("A receiver knocking on the front of a counter, no tone in it", peak=.4)
def receiver(rng):
	x = np.zeros(int(R*1.5))
	for i, g in enumerate([1,.6,.38,.2,.1]): put(x, i*.27-.02*i*i, ring(.15, [(240,.025,1),(610,.02,.5),(1450,.01,.3)]), g)
	return x

@sound("The relay of a loudspeaker, and its empty line for a moment", peak=.3)
def speaker_tick(rng):
	x = band(noise(rng, 1.), 400, 2600)*.05*np.sin(np.pi*t(1.)); put(x, .1, ring(.05, [(1200,.005,1),(2700,.003,.5)])); return room(x, rng, 1.8, .5)

@sound("Somebody small shifts in a cupboard: cloth, a heel on plywood", peak=.3)
def child_shift(rng):
	x = band(noise(rng, .9), 300, 1900)*np.exp(-((t(.9)-.3)/.12)**2)*.3; put(x, .5, ring(.2, [(150,.035,1),(290,.03,.5)])); return room(x, rng, .6, .2)

@sound("A wet rope and its clip against a hollow flagpole, uneven", peak=.4)
def flag_rope(rng):
	x = np.zeros(int(R*2.6))
	for at, g in [(0,1),(.42,.5),(.61,.8),(1.3,.6)]: put(x, at, ring(1.2, [(412,.5,1),(1131,.35,.6),(2217,.2,.3),(3660,.1,.15)]), g)
	return x

def _chair(rng, s, load, f0):
	"""Four rubber feet on tiles under water, stick and slip; it stands with a knock."""
	n = int(R*s); k = t(s); grip = band(noise(rng, s), 3, 22); grip = np.clip(.5+grip/grip.std()*.5, 0, None)
	push = np.sin(np.pi*np.clip(k/(s*.8), 0, 1))**.6
	groan = np.sin(2*np.pi*np.cumsum(f0*(1+.10*grip))/R)+.5*np.sin(2*np.pi*np.cumsum(2.02*f0*(1+.10*grip))/R)
	x = (groan*.35+band(noise(rng, s), 260, 1500)*.8)*grip*push*load
	put(x, s*.83, ring(.16, [(172,.03,1),(395,.02,.5),(930,.01,.25)]), 1.1)
	return x

@sound("A small chair pushed back, a long way off", peak=.22)
def chair_far(rng): return band(room(_chair(rng, .9, .7, 190.), rng, 2.2, .9, 1500), 90, 1500)

@sound("Another behind a classroom door", peak=.32)
def chair_right(rng): return band(room(_chair(rng, .7, .8, 235.), rng, 1.6, .5, 2000), 90, 2100)

@sound("Another on the floor above: only what goes through the ceiling", peak=.34)
def chair_up(rng): return band(room(_chair(rng, 1.1, .8, 160.), rng, 1.4, .4, 900), 50, 620)

# The fire axe. ---------------------------------------------------------------

def _shatter(rng, x, at, many, long, g):
	"""Plate glass: every piece rings for itself, high and out of tune."""
	for _ in range(many):
		f = rng.uniform(2100, 8200); put(x, at+min(long*2.2, rng.exponential(long)), ring(.16, [(f,rng.uniform(.006,.035),1),(f*rng.uniform(1.4,1.9),rng.uniform(.004,.016),.6),(f*rng.uniform(2.1,2.6),.004,.3)]), g*rng.uniform(.10, 1.)**2)
def _plop(rng, x, at, g):
	"""Something small goes into the water: a slap, and the hole that closes."""
	put(x, at, band(noise(rng, .09), 500, 5200)*fall(.09, .014), g*.8); put(x, at+.02, drip(rng, rng.uniform(360, 1100)), g)
def _wood(rng, g=1.):
	x = np.zeros(int(R*.42)); put(x, 0, ring(.4, [(96*rng.uniform(.95,1.05),.055,1),(171,.045,.9),(318,.028,.6),(640,.014,.4),(1240,.008,.3)]), .9); put(x, 0, band(noise(rng, .06), 220, 4200)*fall(.06, .007, .0003), .8); return x*g
def _tear(rng, x, at, s, g):
	"""Plywood lets go fibre by fibre."""
	k = np.sort(rng.uniform(0, 1, int(s*190))**1.7)*s
	for q in k: put(x, at+q, band(noise(rng, .014), rng.uniform(500, 1500), rng.uniform(3200, 8800))*fall(.014, rng.uniform(.0009, .0035), .0002), g*rng.uniform(.1, 1.)**2*(1-.7*q/s))
	put(x, at, band(noise(rng, s), 380, 2600)*fall(s, s*.3, .01), g*.05)
def _iron(rng, s=.9, g=1.): return g*ring(s, [(1130*rng.uniform(.98,1.02),.10,.5),(1874,.16,.8),(3260,.09,.7),(5210,.05,.4)])
def _wave(rng, x, at, s, g):
	n = noise(rng, s); k = t(s); put(x, at, (band(n, 260, 1500)*(1-np.exp(-k/.012))*np.exp(-k/(s*.22))+band(n, 1400, 5200)*np.exp(-((k-s*.16)/(s*.10))**2)*.8), g)

@sound("The little hammer into the pane: it falls out of the frame, the pieces go into the water", peak=.62)
def pane(rng):
	x = np.zeros(int(R*2.7)); put(x, 0, ring(.1, [(2650,.012,1),(4300,.007,.7)])*fall(.1, .03), .8); put(x, 0, band(noise(rng, .08), 1200, 9500)*fall(.08, .010, .0002), 1.)
	_shatter(rng, x, .002, 110, .07, .75); _shatter(rng, x, .30, 40, .16, .35)
	for i in range(13): _plop(rng, x, .34+rng.exponential(.16), rng.uniform(.15, .8))
	_shatter(rng, x, 1.15, 5, .20, .16)
	# The little hammer comes back against the case on its chain, as place.gd lets it swing.
	for at, g in ((.77, .20), (1.53, .12), (2.30, .065)): put(x, at, ring(.3, [(1874,.05,1),(3260,.030,.7),(5210,.016,.4)]), g)
	return room(x, rng, 1.6, .28, 4200)

@sound("The axe lifted out of its clip: a spring, wood along steel, one tooth of glass breaks off", peak=.42)
def axe_out(rng):
	x = np.zeros(int(R*1.2)); put(x, .02, ring(.3, [(930,.03,1),(1720,.05,.7),(2900,.02,.4)]), .8); put(x, .10, band(noise(rng, .45), 500, 2600)*np.sin(np.pi*t(.45)/.45)**2, .22); put(x, .42, _iron(rng, .6), .40); _shatter(rng, x, .50, 7, .05, .5); _plop(rng, x, .86, .5)
	return room(x, rng, 1.2, .25, 3000)

@sound("The axe taken up again where it leans: the handle comes off the crate, the head off the step", peak=.34)
def axe_up(rng):
	x = np.zeros(int(R*1.)); put(x, .02, band(noise(rng, .24), 420, 2200)*np.sin(np.pi*t(.24)/.24)**2, .20); put(x, .15, _wood(rng), .30); put(x, .24, _iron(rng, .6), .26)
	return room(x, rng, 1.1, .22, 2800)

def _blow(rng, what):
	x = np.zeros(int(R*1.1))
	if what=="wood": put(x, .002, _wood(rng)); _tear(rng, x, .01, .10, .5); put(x, .003, _iron(rng, .4), .12)
	if what=="wall":
		put(x, .002, band(noise(rng, .07), 700, 7500)*fall(.07, .006, .0002), 1.); put(x, .002, ring(.2, [(126,.018,1),(233,.012,.7)]), .8); put(x, .003, _iron(rng, .8), .55)
		for _ in range(7): _plop(rng, x, .25+rng.uniform(0, .35), rng.uniform(.05, .25))
	if what=="steel": put(x, .002, ring(1., [(148,.11,1),(263,.16,.8),(421,.12,.7),(790,.09,.5),(1510,.05,.4)]), .8); put(x, .002, band(noise(rng, .05), 900, 7000)*fall(.05, .004, .0002), .8); put(x, .003, _iron(rng, .8), .5)
	if what=="water": _wave(rng, x, .0, .9, 1.); [_plop(rng, x, .12+rng.exponential(.16), rng.uniform(.1, .5)) for _ in range(14)]
	return room(x, rng, 1.3, .28, 2600)
for _n in ("wood", "wall", "steel", "water"):
	for _i in (0, 1):
		def _f(rng, what=_n): return _blow(rng, what)
		_f.__name__ = f"blow_{_n}{_i}"; sound(f"The axe against {_n}, as hard as she can", peak=.42 if _n=="water" else .58)(_f)

@sound("The axe into the wired glass of a classroom door: it cracks from edge to edge, and the wire holds it", peak=.6)
def blow_glass(rng):
	x = np.zeros(int(R*1.1)); put(x, 0, band(noise(rng, .08), 900, 9500)*fall(.08, .010, .0002), 1.); put(x, .002, ring(.3, [(205,.05,1),(410,.03,.5),(655,.02,.3)]), .8); _shatter(rng, x, .004, 34, .035, .35)
	for k in range(9): put(x, .06+.055*k+rng.uniform(0, .02), band(noise(rng, .02), 1800, 7000)*fall(.02, .003, .0003), .16*.8**k)
	return room(x, rng, 1.3, .28, 3600)

@sound("First blow at his door: the edge bites into plywood and is worked loose", peak=.66)
def split_1(rng):
	x = np.zeros(int(R*1.2)); put(x, .002, _wood(rng), 1.); _tear(rng, x, .004, .16, .75); k = t(.16); put(x, .40, np.sin(2*np.pi*np.cumsum(410+190*k/.16)/R)**3*np.sin(np.pi*k/.16)**2, .22); _tear(rng, x, .42, .16, .30)
	return room(x, rng, 1.0, .26, 2600)

@sound("Second blow: it goes through, the board splits along its length, chips on water", peak=.70)
def split_2(rng):
	x = np.zeros(int(R*1.5)); put(x, .002, _wood(rng), 1.); _tear(rng, x, .004, .34, 1.); put(x, .05, ring(.3, [(231,.05,1),(377,.04,.6)]), .5); _tear(rng, x, .46, .22, .5)
	for i in range(6): _plop(rng, x, .30+rng.uniform(0, .5), rng.uniform(.1, .4))
	return room(x, rng, 1.1, .26, 2600)

@sound("Third blow: the hinges tear out, the door falls flat into the water, the water comes back from the walls", peak=.78)
def door_falls(rng):
	x = np.zeros(int(R*3.6)); put(x, .002, _wood(rng), 1.); _tear(rng, x, .004, .40, 1.1)
	for at in (.10, .17): put(x, at, ring(.3, [(1460,.02,1),(2380,.03,.6),(3900,.01,.4)]), .35)
	k = t(.4); put(x, .28, np.sin(2*np.pi*np.cumsum(230+90*k/.4+14*rng.standard_normal(len(k)).cumsum()*.04)/R)**5*np.sin(np.pi*k/.4)**2, .28)
	put(x, .74, ring(.5, [(71,.09,1),(118,.07,.8),(204,.04,.5)]), 1.1); _wave(rng, x, .735, 1.3, 1.6); _wave(rng, x, 1.25, 1.6, .35); _wave(rng, x, 1.9, 1.5, .20)
	for i in range(26): _plop(rng, x, .95+rng.exponential(.35), rng.uniform(.05, .5))
	return room(x, rng, 1.5, .30, 2600)

@sound("The axe let go: the head goes under, the handle knocks on the fallen door", peak=.55)
def axe_down(rng):
	x = np.zeros(int(R*1.7)); _wave(rng, x, .0, .8, .9); put(x, .05, _iron(rng, .6), .16); put(x, .05, ring(.2, [(140,.03,1),(260,.02,.6)]), .5); put(x, .22, _wood(rng), .55); put(x, .39, _wood(rng), .22); put(x, .47, _wood(rng), .10)
	for i in range(8): _plop(rng, x, .2+rng.exponential(.25), rng.uniform(.1, .4))
	return room(x, rng, 1.1, .26, 2600)

def main():
	OUT.mkdir(parents=True, exist_ok=True)
	want = sys.argv[1:] or list(SOUNDS)
	for name in want:
		f, note, loop, peak = SOUNDS[name]
		x = np.asarray(f(np.random.default_rng(zlib.crc32(name.encode()))), float)
		x -= x.mean(); x *= peak/np.abs(x).max()
		if not loop:
			n = int(R*.02); x[-n:] *= np.linspace(1, 0, n)
		subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(R),"-ac","1","-i","-","-c:a","libvorbis","-q:a","5","-map_metadata","-1","-fflags","+bitexact","-flags:a","+bitexact",str(OUT/(name+".ogg"))], input=x.astype("<f4").tobytes(), check=True)
		seam = abs(x[0]-x[-1])/(np.abs(np.diff(x)).max()+1e-9) if loop else 0
		print(f"{name:14s}{len(x)/R:6.2f} s  rms {np.sqrt((x**2).mean()):.3f}"+(f"  seam {seam:.2f} of the largest step" if loop else ""))
	(OUT/"register.json").write_text(json.dumps({k: {"how": v[1], "loop": v[2], "source": "tools/town/school/sounds.py"} for k, v in sorted(SOUNDS.items())}, indent=1)+"\n")

main()
