"""Every sound of Kit's house: the lane, the river, the porch, the kitchen.

    python tools/town/kit/sounds.py            all of them, and register.json
    python tools/town/kit/sounds.py chair gas  only these
    python tools/town/kit/sounds.py --check    measure what lies in the folder

Everything is computed. Rubbing things are not drawn as tones: a leg, a hinge or
a pencil moves with a speed, sticks and lets go after a stretch of way, and each
of these little releases strikes the same body. That is why the judder of the
chair gets quicker and slower with the hand that pushes it.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from scipy import signal
import soundfile as sf

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/audio"))

import dsp as d                                    # noqa: E402
import equipment                                   # noqa: E402
import field                                       # noqa: E402
import mix                                         # noqa: E402
import weather                                     # noqa: E402
from line_county import _chain, _creak, panels     # noqa: E402
from wire import around, far, grains, room         # noqa: E402

FOLDER = ROOT/"game/sound/town/kit"
LICENCE = "Original synthesis, no samples"

# Tools. ----------------------------------------------------------------------


def slips(t, way, stride, load=None, spread=.35, idle=.9):
    """The moments at which a dragged thing lets go. way is its speed in m/s.

    The slower it moves, the longer it sticks, so the last jumps are wide apart.
    """
    out = np.zeros(len(t))
    gone = np.cumsum(way)/d.SR
    mark = stride*d.random(.2, 1.)
    while mark < gone[-1]:
        i = int(np.searchsorted(gone, mark))
        size = d.random(1.-spread, 1.+spread)*(1.+idle*np.exp(-way[i]/.09))
        out[i] += size*(1. if load is None else load[i])
        mark += stride*size
    return out


def struck(force, body):
    """One body, (Hz, seconds, weight) for each mode, driven by a force."""
    return sum(gain*d.ring(force, hz, decay) for hz, decay, gain in body)


def tapped(target, at, body, gain=1., skin=(600, 5000, .003, .4), soft=.0006):
    """A single contact. skin is the noise of the two surfaces meeting."""
    t = d.ticks(min(.6, 7.*max(m[1] for m in body)+.03))
    x = sum(g*d.wave(t, hz*d.random(.985, 1.015))*np.exp(-t/(decay*d.random(.85, 1.15)))
            for hz, decay, g in body)
    lo, hi, life, share = skin
    x += share*d.noise(t, lo, hi)*np.exp(-t/life)
    return d.add(target, x*d.ramp(t, soft, .02), at, gain)


def bubbles(n, times, sizes, gains):
    """Air closed in by water. Small ones are high, all of them climb a little."""
    x = np.zeros(n+d.SR//2)
    for at, hz, gain in zip(times, sizes, gains):
        life = min(.05, 9./hz*d.random(.7, 1.5))
        u = d.ticks(life*6.)
        d.add(x, d.wave(u, hz*(1.+u*d.random(1., 9.)))*np.exp(-u/life)*d.ramp(u, .0006, life), at, gain)
    return x


def closed(x, seconds):
    """Bubbles and drops that run over the end go on at the beginning."""
    n = round(seconds*d.SR)
    out = x[:n].copy()
    rest = x[n:2*n]
    out[:len(rest)] += rest
    return out


def drops(seconds, rate, lo, hi, life=1.):
    """Rain on open water, as a loop: each drop shuts in one small bubble."""
    count = round(seconds*rate)
    hz = lo*(hi/lo)**d.rng.random(count)
    return closed(bubbles(round(seconds*d.SR), d.random(0, seconds, count), hz,
                          d.rng.random(count)**3.*(lo/hz)**.4*life), seconds)


def finish(x, loud, peak=-3., loop=False, low=32.):
    """Level by the loudest eighth of a second, so blows keep their edge.
    Loops are set by their mean. Only what stands above the knee is rounded."""
    if loop:
        # Run the filter in on the end of the loop, else the seam would show.
        n = 2*d.SR
        x = d.band(np.concatenate((x[-n:], x)), low, None)[n:]
        measure = np.sqrt(np.mean(x**2))
    else:
        x = d.band(x, low, None)
        x = x*d.ramp(np.arange(len(x))/d.SR, .0025, .03)
        w = min(len(x), d.SR//8)
        measure = np.sqrt(np.convolve(d.band(x, 150, None)**2, np.ones(w)/w, "valid").max())
    x = x*d.db(loud)/measure
    top, knee = d.db(peak), .6*d.db(peak)
    over = np.abs(x) > knee
    x[over] = np.sign(x[over])*(knee+(top-knee)*np.tanh((np.abs(x[over])-knee)/(top-knee)))
    return x


# Materials. (Hz, seconds, weight) --------------------------------------------

# Thin legs and a table top hardly move air at their lowest modes.
FRAME = [(127, .014, .9), (196, .013, 1.3), (274, .012, 1.35), (391, .011, 1.2), (548, .0095, 1.),
         (766, .0075, .90), (1090, .0055, .78), (1610, .0038, .60), (2420, .0026, .42), (3650, .0016, .26)]
BOARDS = [(92, .034, .5), (148, .030, .6), (233, .021, .6), (371, .014, .5), (640, .008, .35), (1150, .004, .2)]
TABLE = [(171, .024, .22), (268, .022, .45), (430, .016, .65), (715, .011, .6), (1240, .006, .45), (2100, .003, .3)]
CLAY = [(610, .012, .5), (1130, .017, .9), (1870, .013, .8), (2740, .009, .5), (4100, .005, .3)]
CHINA = [(1480, .022, .5), (2310, .031, .8), (3720, .022, .7), (5260, .013, .4), (7400, .007, .2)]
KEY = [(2930, .024, .6), (4470, .035, .8), (6380, .028, .7), (8150, .017, .4)]
LOCK = [(410, .012, .6), (890, .010, .8), (1730, .009, .9), (2960, .006, .7), (4700, .004, .4)]
PICKETS = [(118, .034, .4), (187, .030, .65), (296, .024, .8), (463, .017, .75), (790, .011, .55), (1390, .006, .35)]
DOOR = [(68, .045, .5), (109, .042, .8), (163, .036, .7), (247, .024, .5), (418, .013, .3), (730, .008, .16)]
STRAP = [(710, .0042, .75), (1180, .0036, 1.), (1930, .0028, .9), (2870, .0021, .7), (4250, .0014, .4)]


def squeal(t, way, stride, roughness):
    """Dry iron on a pin. Many small releases a second, no two quite alike."""
    # Pressed as hard as it is pushed: it comes out of nothing and goes back.
    force = slips(t, way, stride, (way/max(way))**.8, spread=roughness, idle=2.2)
    x = struck(force, STRAP) + .12*struck(force, PICKETS)
    grind = d.noise(t, 900, 5200)*way/max(way)
    return x + .10*np.std(x)*grind*d.contour(t, 60., .1, 1.)


# Single sounds. --------------------------------------------------------------

def gate():
    """Lifted off its latch, a push, a hesitation, a longer push, then grass."""
    t = d.ticks(1.66)
    x = np.zeros_like(t)
    tapped(x, .012, LOCK, .30, (900, 6000, .002, .5))
    tapped(x, .034, PICKETS, .42, (300, 2200, .004, .4))
    tapped(x, .061, LOCK, .12)
    way = d.shape(t, [0., .07, .13, .24, .36, .52, .60, .74, .80, .92, 1.06, 1.22, 1.36, 1.42, 1.66],
                  [0., 0., .22, .52, .60, .34, .0, .0, .16, .46, .74, .62, .30, .0, .0])
    # The pin is a finger thick: a tenth of a millimetre of way each time.
    x += .55*squeal(t, way*d.contour(t, 11., .82, 1.12), .00066, .16)
    # The lower strap is looser and only groans.
    low = slips(t, way*d.contour(t, 7., .7, 1.2), .0062, way/max(way), spread=.5)
    x += .30*struck(low, PICKETS)+.30*struck(low, STRAP)
    # Wet grass bends under the lower rail and takes the swing out of it.
    brush = d.shape(t, [0., 1.02, 1.30, 1.42, 1.50, 1.66], [0., 0., .5, 1., .25, 0.])
    x += .15*brush*(d.noise(t, 700, 4200)*d.contour(t, 55., .15, 1.)+.6*d.noise(t, 250, 900))
    tapped(x, 1.405, PICKETS, 1.15, (140, 900, .018, 1.), .005)
    tapped(x, 1.468, PICKETS, .42, (300, 1700, .006, .5), .003)
    return finish(room(x, .10, .05, 2600.)[:len(t)], -18.5)


def gate_shut():
    """Shaken once, there and back. The chain has no slack to give."""
    x = d.zero(.56)
    for at, gain in ((.012, .9), (.105, .62), (.215, 1.), (.292, .45), (.361, .2)):
        tapped(x, at, PICKETS, gain, (260, 2600, .005, .6), .001)
        for _ in range(4):
            link = [(hz, .010, .5) for hz in d.random(1700, 7200, 4)]
            tapped(x, at+d.random(.002, .055), link, gain*d.random(.10, .30), (1800, 9000, .0016, .8), .0003)
    d.add(x, d.norm(_chain(.22)), .16, .075)
    return finish(x, -20.)


def scrape(t, way, body, grain, rough=(900, 6500)):
    """Fired clay with sand under it."""
    force = slips(t, way, grain, spread=.7, idle=.3)*d.random(.3, 1., len(t))
    x = struck(force, body)+.4*struck(force, BOARDS)
    sand = d.norm(d.ring(d.impact(len(t), 1700, 4.), 3300, .0008)+d.ring(d.impact(len(t), 900, 4.), 1900, .0012))
    x += np.std(x)*(.8*sand+.45*d.noise(t, *rough))*(way/max(way))
    return x


def pot_up():
    """Dragged a hand's breadth, then tilted on to its rim. Earth inside keeps it dull."""
    t = d.ticks(.62)
    way = d.shape(t, [0., .02, .09, .19, .25, .33, .45, .54, .62], [0., .10, .30, .22, .03, .10, .06, 0., 0.])
    x = 1.*d.norm(scrape(t, way, CLAY, .0016))*.16
    tapped(x, .008, CLAY, .30, (700, 5000, .002, .5))
    tapped(x, .262, BOARDS, .32, (300, 2000, .006, .5), .002)
    tapped(x, .470, CLAY, .14)
    return finish(x, -21.)


def pot_down():
    """The rim first, then the foot of it rocks until it stands."""
    t = d.ticks(.60)
    x = np.zeros_like(t)
    way = d.shape(t, [0., .02, .10, .14, .60], [0., .06, .05, 0., 0.])
    x += .05*d.norm(scrape(t, way, CLAY, .0014))
    for at, gain in ((.135, 1.), (.214, .46), (.272, .27), (.314, .15), (.342, .08)):
        tapped(x, at, CLAY, 1.*gain, (700, 5200, .003, .5), .0008)
        tapped(x, at+.0015, BOARDS, .8*gain, (200, 1200, .007, .5), .0015)
    return finish(room(x, .09, .05, 2400.)[:len(t)], -19.5)


def key_up():
    """Bit and bow leave the wood one after the other."""
    t = d.ticks(.42)
    way = d.shape(t, [0., .015, .06, .11, .15, .42], [0., .06, .16, .05, 0., 0.])
    force = slips(t, way, .0011, spread=.7)
    x = .30*struck(force, KEY)+.22*struck(force, TABLE)
    x += .02*d.noise(t, 1500, 7000)*way/max(way)
    for at, gain in ((.010, .5), (.118, .42), (.149, .8)):
        tapped(x, at, KEY, gain, (2000, 9500, .0012, .5), .0003)
        tapped(x, at+.0006, TABLE, .5*gain, (400, 2500, .003, .3))
    tapped(x, .213, KEY, .13, (2500, 9000, .001, .2), .0008)
    return finish(x, -25.)


def door_locked():
    """The knob turns a little and stops. The door leans on its bolt twice."""
    x = d.zero(.82)
    t = d.ticks(.82)
    way = d.shape(t, [0., .02, .07, .14, .17, .82], [0., .05, .14, .07, 0., 0.])
    x += .10*struck(slips(t, way, .0035, spread=.6), LOCK)
    for at, gain in ((.018, .28), (.158, .55), (.171, .24)):
        tapped(x, at, LOCK, gain, (900, 6000, .002, .5), .0005)
    for at, gain in ((.262, 1.), (.291, .33), (.437, .72), (.470, .22)):
        tapped(x, at, DOOR, gain, (140, 800, .012, .5), .003)
        tapped(x, at+.004, LOCK, .34*gain, (700, 4000, .003, .5))
    tapped(x, .610, LOCK, .30, (900, 6000, .002, .5))
    tapped(x, .636, LOCK, .12)
    return finish(room(x, .16, .07, 2200.)[:len(t)], -20.)


def door_open():
    """Key, bolt, knob. The paint has stuck to the frame since the damp set in."""
    t = d.ticks(1.72)
    x = np.zeros_like(t)
    for at, gain in ((.010, .22), (.041, .12), (.066, .16), (.089, .13), (.113, .24), (.139, .34)):
        tapped(x, at, KEY, .35*gain, (1800, 8000, .001, .6))
        tapped(x, at, LOCK, gain, (900, 6500, .0018, .6))
    way = d.shape(t, [0., .20, .27, .36, .38, 1.72], [0., 0., .10, .06, 0., 0.])
    x += .07*struck(slips(t, way, .004, spread=.6), LOCK)
    tapped(x, .372, LOCK, 1., (600, 5000, .003, .5))
    tapped(x, .380, DOOR, .60, (200, 1500, .006, .5), .001)
    tapped(x, .402, LOCK, .3)
    tapped(x, .545, LOCK, .28)
    tapped(x, .590, LOCK, .42)
    # A shoulder. The seam lets go from the lock upwards, all within a tenth.
    at = .705
    while at < .812:
        crack = [(hz, .004, .6) for hz in d.random(500, 3200, 4)]
        tapped(x, at, crack, d.random(.15, .6), (500, 5200, .0025, .9), .0004)
        at += d.random(.004, .019)
    tapped(x, .800, DOOR, 1.5, (90, 700, .020, .5), .004)
    # The hinges are oiled, though not lately.
    way = d.shape(t, [0., .84, .95, 1.10, 1.30, 1.48, 1.72], [0., 0., .30, .38, .20, 0., 0.])
    groan = slips(t, way*d.contour(t, 9., .6, 1.2), .0052, way/max(way), spread=.45)
    x += .30*struck(groan, STRAP)+.030*struck(groan, DOOR)
    # Its foot brushes the lino, and the room's air comes to meet it.
    x += .040*d.noise(t, 350, 2600)*(way/.38)*d.contour(t, 30., .3, 1.)
    x += .035*d.noise(t, 70, 340)*d.shape(t, [0., .80, .98, 1.40, 1.72], [0., 0., 1., .3, 0.])
    tapped(x, 1.490, DOOR, .16, (150, 900, .010, .4), .003)
    return finish(room(x, .20, .09, 2300.)[:len(t)], -19.5)


def switch_dead():
    """A toggle of 1950 over its spring. The lamp says nothing to it."""
    x = d.zero(.24)
    plate = [(520, .008, .6), (1180, .007, .8), (2250, .005, .9), (3900, .003, .6)]
    tapped(x, .006, plate, .20, (1200, 7000, .0012, .5))
    tapped(x, .031, plate, 1., (900, 9000, .0014, .9), .0003)
    tapped(x, .0345, BOARDS, .30, (300, 2000, .004, .4))
    tapped(x, .043, plate, .33, (900, 9000, .0012, .6), .0003)
    return finish(room(x, .12, .06, 2600.)[:len(x)], -24.)


# The stove. The three files have one gas and one burner in them.

IGNITER = (.41, .67, .93, 1.19)
CATCH = 1.4


def _gas(t):
    """Gas out of a brass jet into a mixing tube: a hiss with a hollow behind it."""
    return .80*d.noise(t, 1900, 9000)+.36*d.noise(t, 480, 1500)+.10*d.noise(t, 120, 420)


def _flame(t):
    """Forty small flames. They flutter, each for itself, and never in step."""
    x = np.zeros_like(t)
    for lo, hi, gain, speed in ((55, 160, .62, 9.), (130, 330, .80, 13.), (300, 760, .62, 17.),
                                (700, 1700, .36, 23.), (1600, 4200, .20, 31.), (4000, 9000, .085, 40.)):
        x += gain*d.noise(t, lo, hi)*d.contour(t, speed, .55, 1.15)
    return x


def gas():
    """Pushed, turned, gas, and four sparks that find nothing yet."""
    t = d.ticks(CATCH+.07)
    x = .050*_gas(t)*d.shape(t, [0., .150, .175, .25, .40, t[-1]], [0., 0., .7, 1.15, 1., 1.])
    x *= d.contour(t, 14., .93, 1.05)
    knob = [(330, .012, .6), (760, .010, .9), (1490, .007, .7), (2800, .004, .4)]
    tapped(x, .010, knob, .34, (500, 4000, .003, .5))
    way = d.shape(t, [0., .05, .10, .20, .235, t[-1]], [0., 0., .12, .10, 0., 0.])
    x += .055*struck(slips(t, way, .003, spread=.6), knob)
    tapped(x, .236, knob, .42, (700, 5000, .002, .5))
    for at in IGNITER:
        # The hammer in the igniter, and the spark a hair later.
        tapped(x, at-.004, knob, .10, (900, 6000, .0015, .4))
        tapped(x, at, [(2100, .0025, .5), (3850, .002, .7), (6900, .0012, .6)], .52*d.random(.9, 1.1),
               (2500, 10500, .0007, 1.2), .0001)
    # The game starts the next file up to two frames after 1.4 s. The hiss waits
    # that long and is gone when the other has it.
    return finish(np.concatenate((x[:-round(.045*d.SR)], x[-round(.045*d.SR):]*np.linspace(1., 0., round(.045*d.SR)))), -23.5)


def gas_catches():
    """What has gathered under the ring goes at once: a soft push, no bang."""
    t = d.ticks(2.1)
    x = .050*_gas(t)*d.shape(t, [0., .012, .040, .11, .3, 2.1], [0., 1.4, 1.4, .7, .3, .1])
    # It runs round the ring in a twentieth of a second, so the front is soft.
    front = d.shape(t, [0., .030, .048, .070, .100, .160, .260, .420, 2.1], [0., 0., .30, 1., .80, .30, .09, 0., 0.])
    pitch = 62.+75.*np.exp(-np.maximum(t-.045, 0.)/.035)
    x += .50*np.sin(d.TAU*np.cumsum(pitch)/d.SR)*front**1.3
    x += front*(.34*d.noise(t, 60, 260)+.20*d.noise(t, 230, 900)+.085*d.noise(t, 800, 3600))
    # The iron grate and the pan above it have been moved.
    tapped(x, .078, [(214, .05, .4), (487, .035, .4), (1130, .02, .25)], .055, (300, 1500, .01, .2), .004)
    settle = d.shape(t, [0., .05, .12, .24, .40, .62, .95, 2.05, 2.1], [0., .1, 1., .72, 1.02, .88, .72, .02, 0.])
    x += .085*_flame(t)*settle
    return finish(x, -18.5)


def gas_open():
    """Gas out of a burner that has no flame: a thin, even hiss."""
    t = d.ticks(5.25)
    x = _gas(t)*d.contour(t, 9., .9, 1.08)
    return finish(d.seam(x), -21., loop=True)


def pulled():
    """The river takes hold of her legs, goes over her head and lets go of her."""
    t = d.ticks(3.0)
    swell = d.shape(t, [0., .12, .45, 1.25, 1.9, 2.6, 3.0], [0., .5, 1., .8, .35, .1, 0.])
    x = d.noise(t, 50, 420)*swell+.35*d.noise(t, 400, 1900)*swell*d.contour(t, 9., .3, 1.)
    # Air on its way up.
    for at in np.sort(d.random(.5, 1.9, 26)):
        s = d.ticks(.07); f = d.random(180., 520.)
        d.add(x, np.sin(d.TAU*(f*s+f*2.2*s*s))*np.exp(-s*46)*d.ramp(s, .003, .02), at, .28)
    return finish(d.wet(x, .03, .16), -15.)


def burner():
    """The same ring of flames, near by."""
    t = d.ticks(6.75)
    x = _flame(t)+.17*_gas(t)
    # Now and then a drop of the wet kettle or a grain of dust.
    lick = d.noise(t, 90, 420)*np.maximum(d.contour(t, 5., -1., 1.), 0.)**2
    return finish(d.seam(x+.8*lick), -24., loop=True)


def pilot():
    """A flame as large as a fingernail."""
    t = d.ticks(4.75)
    x = .5*d.noise(t, 240, 800)*d.contour(t, 7., .4, 1.1)+.42*d.noise(t, 900, 2600)*d.contour(t, 11., .6, 1.1)
    x += .30*d.noise(t, 2600, 7600)
    x += .5*d.noise(t, 110, 330)*np.maximum(d.contour(t, 6., -1.2, 1.), 0.)
    return finish(d.seam(x), -30., loop=True)


# The table. ------------------------------------------------------------------

def pencil():
    """Half a word. Then it lies down, turns over its edges on the paper, goes
    over the rim of the pad on to the wood, and rocks to a stop."""
    x = d.zero(1.58)
    for at, kind, gain in ((.010, 1, 1.), (.135, 2, .8), (.232, 3, .9), (.392, 2, .75), (.487, 1, 1.05), (.640, 3, .7)):
        d.add(x, field.graphite(kind), at, .17*gain)
        tapped(x, at+.002, TABLE, .035*gain, (300, 1500, .004, .4), .002)
    tapped(x, .800, [(980, .006, .7), (2150, .005, .8), (3900, .003, .4)], .34, (700, 5000, .002, .5))
    tapped(x, .802, TABLE, .16, (250, 1200, .005, .4), .001)
    # Six edges, 3.7 mm apart. It loses speed at every one of them.
    at, speed = .835, .20
    while speed > .028 and at < 1.42:
        wood = at > 1.03
        body = [(m*d.random(.96, 1.04), s, g) for m, s, g in ((1040, .005, .7), (2290, .0045, .9), (4050, .003, .5))]
        gain = (.30 if wood else .13)*(.35+speed/.2)*d.random(.7, 1.15)
        tapped(x, at, body, gain, (900, 6500, .0014, .5) if wood else (500, 2600, .003, .7), .0004)
        tapped(x, at+.0004, TABLE, (.15 if wood else .05)*(.35+speed/.2), (300, 1300, .003, .2))
        at += .0037/speed
        speed *= .955 if wood else .965
    # Not quite over the next edge, and back.
    tapped(x, at+.045, [(1040, .005, .7), (2290, .004, .7)], .07)
    tapped(x, at+.082, [(1040, .005, .7), (2290, .004, .7)], .03)
    return finish(x, -24.)


KEY_FALLS = 1.30


def pour():
    """Cold tea over the edge of a cup, on to a pad and a table. The key comes
    late, slides down the inside, and lands in what is there."""
    t = d.ticks(2.78)
    x = np.zeros_like(t)
    tapped(x, .012, CHINA, .10, (900, 5000, .003, .4))
    tapped(x, .014, TABLE, .16, (200, 1000, .006, .4), .002)
    flow = d.shape(t, [0., .42, .46, .56, .78, 1.02, 1.22, 1.40, 1.56, 2.78], [0., 0., .5, 1., .92, .80, .52, .20, 0., 0.])
    # A dry table patters. As the puddle grows, bubbles take over from it.
    puddle = d.shape(t, [0., .45, .75, 1.3, 2.78], [0., 0., .55, 1., 1.])
    force = d.impact(len(t), 950, 3.)*flow*(1.-.72*puddle)
    x += .085*struck(force, TABLE)+.95*struck(force, [(1350, .0014, .8), (2400, .001, .9), (4300, .0007, .7)])
    x += .034*flow*d.contour(t, 38., .25, 1.15)*(d.noise(t, 700, 3000)+.55*d.noise(t, 2600, 8000)+.35*d.noise(t, 220, 700))
    times = d.random(.47, 1.56, 520)
    keep = d.rng.random(520) < np.interp(times, t, flow*puddle)
    times = times[keep]
    sizes = 620*(4600/620)**d.rng.random(len(times))
    d.add(x, bubbles(len(t), times, sizes, .17*d.rng.random(len(times))**2.), 0.)
    # It runs over the edge of the pad: paper drinks, wood does not.
    x += .008*d.shape(t, [0., .8, 1.2, 1.9, 2.3, 2.78], [0., 0., 1., .5, 0., 0.])*d.noise(t, 500, 2600)*d.contour(t, 21., .0, 1.)**2
    # Brass along glaze, a sixth of a second, faster and faster.
    way = d.shape(t, [0., 1.10, 1.13, KEY_FALLS-.028, KEY_FALLS-.02, 2.78], [0., 0., .08, .42, 0., 0.])
    force = slips(t, way, .0021, spread=.7)
    x += .060*struck(force, CHINA)+.050*struck(force, KEY)+.020*way/.42*d.noise(t, 2200, 8500)
    tapped(x, KEY_FALLS-.026, CHINA, .24, (2500, 9000, .001, .4))
    for at, gain in ((0., 1.), (.052, .42), (.081, .30), (.098, .16), (.109, .09), (.116, .05)):
        tapped(x, KEY_FALLS+at, KEY, .34*gain, (2000, 9500, .0012, .6), .0002)
        tapped(x, KEY_FALLS+at+.0004, TABLE, .75*gain, (300, 2500, .004, .4), .0005)
    for _ in range(9):
        tapped(x, KEY_FALLS+d.random(.004, .09), [(d.random(900, 3800), .003, .5)], .07, (1200, 6000, .002, .7))
    # What still hangs on the rim.
    for at, gain, hz in ((1.655, .8, 1270), (1.748, .5, 1910), (1.905, .75, 1090), (2.140, .42, 1540)):
        tapped(x, at, TABLE, .11*gain, (600, 4200, .0022, .9))
        d.add(x, bubbles(round(.1*d.SR), [0.], [hz], [.16*gain]), at+.006)
    # The cup goes back.
    tapped(x, 2.520, CHINA, .20, (800, 5000, .002, .5))
    tapped(x, 2.521, TABLE, .42, (200, 1200, .006, .4), .001)
    tapped(x, 2.556, CHINA, .09)
    return finish(room(x, .16, .055, 3000.)[:len(t)], -21.)


CHAIR = (.055, .815)     # the legs begin to move, and stand


def chair():
    """Somebody gets up. The joints take the weight, the two hind legs judder
    over the lino, each in its own time, and the front ones come after."""
    t = d.ticks(1.16)
    way = d.shape(t, [0., .055, .10, .17, .28, .40, .52, .62, .70, .77, .815, 1.16],
                  [0., 0., .10, .25, .43, .52, .47, .33, .19, .08, 0., 0.])
    way = way*d.contour(t, 13., .84, 1.10)
    # Hands on the table, weight on the back edge of the seat, then off it.
    load = d.shape(t, [0., .08, .22, .45, .70, 1.16], [1.25, 1.25, 1.1, .95, .85, .85])
    left = slips(t, way, .0086, load, .30)
    right = slips(t, way*1.03, .0101, load*.86, .30)
    front = slips(t, way, .0049, .30*load, .60)
    # A release is no click: the leg travels for a millisecond, and what is
    # heard of that is its start and its stop. The floor gets the slower push.
    u = d.ticks(.0013)
    travel = np.sin(d.TAU*u/u[-1])*np.sin(np.pi*u/u[-1])
    travel /= np.sqrt(np.sum(travel**2))
    u = d.ticks(.0060)
    push = np.sin(np.pi*u/u[-1])**2
    push /= np.sqrt(np.sum(push**2))
    x = np.zeros_like(t)
    for force, lean in ((left, 1.), (right, 1.075), (front, 1.21)):
        heavy = signal.oaconvolve(force, travel)[:len(t)]
        body = [(hz*lean*d.random(.98, 1.02), decay, gain) for hz, decay, gain in FRAME]
        x += struck(heavy+.10*force, body)
    x *= .26
    # Between two releases the foot of the leg grates over dust and wax.
    held = signal.lfilter([1.], [1., -np.exp(-1./(.0075*d.SR))], left+right+front)
    held /= held.max()
    grit = d.noise(t, 330, 1500)+.55*d.noise(t, 1300, 3600)+.16*d.noise(t, 3400, 8000)
    x += .13*grit*(way/.5)**.8*(.22+1.5*held)
    # The floor under it is a drum of boards.
    x += .026*struck(signal.oaconvolve(left+right, push)[:len(t)], [(74, .020, .7), (108, .018, 1.), (161, .014, .8)])
    # Glue joints, before anything moves, and once more when it is free.
    d.add(x, _creak(.075, (45., 95.)), .004, .14)
    d.add(x, _creak(.11, (30., 70.)), .60, .050)
    # The front legs were up by a finger's breadth. They come down, not together.
    for at, gain in ((.838, 1.), (.861, .62), (.934, .20)):
        tapped(x, at, FRAME, .95*gain, (250, 2400, .006, .8), .0009)
        tapped(x, at+.001, [(74, .036, 1.), (108, .030, .8), (161, .022, .6)], .60*gain, (90, 500, .012, .3), .003)
    return finish(room(x, .19, .075, 2500.)[:len(t)], -15.5, peak=-2.)


def wall_phone():
    """Off the hook, held to an ear, and back. No tone, no hum, not even a room."""
    x = d.zero(1.75)
    d.add(x, equipment.handset(True), .005, 1.)
    # A palm on Bakelite is all there is to hear.
    for at, length, gain in ((.40, .16, .035), (.86, .22, .045)):
        t = d.ticks(length)
        d.add(x, d.noise(t, 280, 1700)*d.contour(t, 40., .0, 1.)**2*d.ramp(t, .04, .09), at, gain)
    d.add(x, equipment.handset(False), 1.17, 1.05)
    return finish(x, -21.)


def ring():
    """The house bell, an older set than the beige one in the station: the same two
    cups, a third lower, on a wooden wall between bare boards."""
    x = equipment.telephone(False)
    t = np.arange(int(len(x)*1.21))/1.21
    x = np.interp(t, np.arange(len(x)), x)
    x = .8*x+.35*d.band(x, 150, 900)
    return finish(d.wet(x, .021, .20), -19.)


def truck_doors():
    """Two doors of a truck, one after the other: sheet metal on rubber, the latch,
    and what lies loose inside."""
    x = d.zero(1.9)
    for at, gain, tune in ((.06, 1., 1.), (.80, .82, 1.07)):
        t = d.ticks(.8)
        thud = d.modes(t, [58*tune, 91*tune, 137*tune, 214*tune, 318*tune], .055, .10)*d.ramp(t, .002, .2)
        slap = d.noise(t, 120, 1500)*np.exp(-t*46)
        latch = d.modes(t, [910*tune, 1630*tune, 2740*tune], .009, .1)+.5*d.noise(t, 1500, 7000)*np.exp(-t*210)
        loose = d.noise(t, 700, 4200)*np.exp(-((t-.085)/.045)**2)*.10
        d.add(x, thud+.8*slap+loose, at, gain)
        d.add(x, latch, at+.011, .30*gain)
    return finish(d.wet(x, .03, .16), -16.)


def shirt():
    """Twill, starched. The wire of the hanger walks on the paint of the door."""
    t = d.ticks(1.05)
    way = d.shape(t, [0., .03, .12, .22, .32, .43, .56, .70, .85, 1.05], [0., .3, 1., .55, .15, .60, .38, .10, .18, 0.])
    thread = d.rng.standard_normal(len(t)*2)
    along = np.cumsum(.10+.80*way*d.contour(t, 27., .5, 1.))
    pile = d.norm(d.band(np.interp(along, np.arange(len(thread)), thread), 420, 5200))
    x = .070*way*d.contour(t, 85., .25, 1.)*(pile+.7*d.noise(t, 170, 800))
    # Folds that open.
    for at, gain in ((.075, .8), (.20, .45), (.43, .6)):
        u = d.ticks(.07)
        d.add(x, (d.noise(u, 130, 900)+.4*d.noise(u, 900, 4000))*np.exp(-u/.014)*d.ramp(u, .006, .02), at, .055*gain)
    wire = [(870, .020, .5), (1630, .028, .7), (2790, .024, .7), (4380, .015, .4)]
    x += .020*struck(slips(t, way*.12, .0042, spread=.7), wire)
    for at, gain in ((.148, .6), (.236, 1.), (.317, .42), (.498, .5), (.566, .3), (.668, .16)):
        tapped(x, at, wire, .115*gain, (1200, 7000, .0012, .5))
        tapped(x, at+.0006, DOOR, .05*gain, (250, 1500, .004, .4), .001)
    # The badge, on its own pin, once.
    tapped(x, .262, [(3150, .012, .6), (5230, .014, .8), (7600, .008, .5)], .10, (2500, 9500, .001, .6), .0003)
    tapped(x, .291, [(3150, .010, .6), (5230, .012, .7)], .035)
    return finish(x, -25.)


# Weather and water. ----------------------------------------------------------

def river():
    """A quarter of a mile of brown water going by, and the rain that falls on it."""
    t = d.ticks(12.75)
    x = .95*d.noise(t, 38, 170)*d.contour(t, .5, .6, 1.1)+.85*d.noise(t, 130, 480)*d.contour(t, .8, .62, 1.1)
    x += .50*d.noise(t, 420, 1500)*d.contour(t, 1.3, .55, 1.1)+.16*d.noise(t, 1300, 5200)
    # Eddies at the posts of the landing.
    for _ in range(3):
        x += .34*d.noise(t, 210, 760)*np.maximum(d.contour(t, 1.9, -.7, 1.), 0.)**1.4
    x = d.norm(d.seam(x))
    n = 230
    at = np.sort(d.random(0., 12., n))
    lap = bubbles(12*d.SR, at, 230*(1150/230)**d.rng.random(n), d.rng.random(n)**2.5)
    x += .26*d.norm(closed(lap, 12.))
    x += .20*d.norm(drops(12., 420, 1500, 9000))+.05*d.norm(drops(12., 26, 900, 3200))
    return finish(x, -21., loop=True)


def _ground(seconds, rate, body, skin, power=3.):
    """Rain on one kind of ground: every drop its own size, the ground the same."""
    t = d.ticks(seconds+.75)
    hits = d.impact(len(t), rate, power)
    u = d.ticks(.05)
    kernel = skin[2]*d.noise(u, skin[0], skin[1])*np.exp(-u/skin[3])
    kernel += sum(g*d.wave(u, hz)*np.exp(-u/s) for hz, s, g in body)
    return d.norm(d.seam(signal.oaconvolve(hits, kernel*d.ramp(u, .0004, .01))[:len(t)]))


def rain_lane():
    """Gravel ticks, grass only sighs, and leaves are small wet drums."""
    t = d.ticks(12.75)
    gust = d.contour(t, .45, .72, 1.12)
    x = d.norm(d.seam((.50*d.noise(t, 500, 2200)+.52*d.noise(t, 1800, 7000)+.20*d.noise(t, 150, 520)
                       + .16*d.noise(t, 6000, 10500))*gust))*.62
    for k in range(4):
        x += .19*_ground(12., 620, [(1900+430*k, .0012, .6), (3650+510*k, .0008, .5)], (1500, 8000, .7, .0011), 4.)
    for k in range(4):
        x += .21*_ground(12., 210, [(430+130*k, .0040, .6), (980+170*k, .0026, .5)], (400, 3800, .8, .0023), 3.5)
    x += .20*_ground(12., 900, [], (450, 2600, 1., .0045), 2.)
    # Near by, a few that can be told apart, and the ruts are full.
    x += .13*_ground(12., 9, [(520, .006, .7), (1130, .004, .5)], (400, 4500, .9, .0035), 1.5)
    x += .13*d.norm(drops(12., 60, 900, 5200))
    return finish(x, -22., loop=True)


def rain_roof():
    """Corrugated sheet on battens, an arm's length over the head."""
    t = d.ticks(10.75)
    sheet = ((310, .011, .8), (520, .010, 1.), (870, .008, .9), (1480, .0055, .7), (2560, .0035, .5), (4300, .002, .3))
    fine = panels(t, 900, sheet, 5)
    big = panels(t, 38, [(hz*.86, decay*1.5, gain) for hz, decay, gain in sheet], 6)
    x = .62*fine+.42*np.tanh(big*.3)/.3
    x += .30*d.norm(weather.shower(t, 420., False, False))
    x += .34*d.noise(t, 170, 620)+.13*d.noise(t, 2200, 8200)
    x = d.norm(d.seam(x*d.contour(t, .6, .78, 1.1)))
    # Under it the porch gives back a little.
    return finish(x, -21., loop=True)


def kitchen():
    """The same rain through a ceiling, and air that finds a way under the door."""
    t = d.ticks(12.75)
    gust = d.contour(t, .4, .75, 1.1)
    above = .9*d.noise(t, 90, 420)+.42*d.noise(t, 330, 900)+.10*d.noise(t, 800, 2300)
    above += .34*d.band(weather.shower(t, 150., False, True), 90, 900)
    x = d.norm(above*gust)
    draught = np.maximum(d.contour(t, .55, -.5, 1.), 0.)**1.3
    x += .30*draught*(d.noise(t, 260, 620)+.35*d.noise(t, 1100, 3000))
    # The icebox is off. There is no hum in this file, at any frequency.
    x += .05*d.noise(t, 400, 6000)
    return finish(d.seam(x), -30., loop=True)


BEAT = 1.35


def _under(x, hz=520.):
    """A metre of water and a windshield. High notes stay in the car."""
    n = len(x)
    twice = np.concatenate((x, x))
    return (d.band(twice, 45, hz, 2)+.07*d.band(twice, hz, 1900, 1))[n:]


def wipers():
    """Two arms, one a little late. They stop at one side, drag, stop at the other."""
    seconds = 8*BEAT
    x = d.zero(seconds)
    stop = [(63, .060, 1.), (97, .052, .9), (151, .036, .7), (242, .022, .5), (410, .012, .3)]
    for i in range(8):
        for off, gain, body in ((.055, 1., 1.), (.128, .62, 1.06), (.735, .60, .93), (.798, .38, 1.)):
            hit = d.zero(.6)
            tapped(hit, .004, [(hz*body, s, g) for hz, s, g in stop], 1., (120, 900, .012, .5), .005)
            around(x, hit, i*BEAT+off, gain*d.random(.88, 1.1))
        for start, length, gain in ((.19, .53, 1.), (.86, .49, .8)):
            u = d.ticks(length)
            speed = np.sin(np.pi*u/u[-1])
            rubber = struck(slips(u, .5*speed*d.contour(u, 13., .8, 1.1), .0125, spread=.4), [(118, .016, 1.), (187, .012, .8), (333, .008, .5)])
            rub = .55*d.norm(d.noise(u, 110, 700)*speed)+.65*d.norm(rubber)
            around(x, rub*d.ramp(u, .05, .06), i*BEAT+start, .115*gain*d.random(.85, 1.1))
    x = _under(x)
    t = d.ticks(seconds+.75)
    x += .06*np.std(x)*d.seam(d.noise(t, 50, 260))*6.*.5
    # The worm drive of the motor, felt more than heard: whole turns only.
    s = d.ticks(seconds)
    turns = round(43.*seconds)/seconds
    x += .10*np.std(x)*(d.wave(s, turns)+.5*d.wave(s, 2*turns, 1.))
    return finish(x, -23., loop=True)


CARRIER = 985.


def car_hum():
    """A heater fan that turns in water, and the telephone that is still up."""
    seconds = 8.
    s = d.ticks(seconds)
    slow = d.TAU/seconds
    # All tones close after eight seconds, their wavering too.
    sway = .9*np.sin(2*slow*s)+.5*np.sin(5*slow*s+1.)
    x = np.zeros_like(s)
    for k, gain in ((1, .8), (2, 1.), (3, .42), (4, .30), (6, .16), (7, .10)):
        x += gain*np.sin(d.TAU*41.5*k*s+k*.35*sway+1.7*k)*(1.+.12*np.sin((k+1)*slow*s+k))
    t = d.ticks(seconds+.75)
    x += .55*d.seam(d.noise(t, 60, 330)*d.contour(t, 2.3, .6, 1.1))
    x += .08*d.seam(d.noise(t, 300, 1500))
    x = d.norm(x)
    # Three seconds near, three seconds nearly away. Never a melody, one pitch.
    x += .040*np.sin(d.TAU*CARRIER*s+.6*np.sin(3*slow*s))*(.62+.38*np.sin(slow*s))
    return finish(x, -25., loop=True)


def drip():
    """The gutter has a low place. Into the puddle beside the step, now and then
    on the edge of the step itself."""
    x = d.zero(9.)
    at = .31
    while at < 8.72:
        count = 1 if d.random() < .68 else 2
        for j in range(count):
            size = d.random(.75, 1.2)*(1. if j == 0 else .6)
            drop = d.zero(.42)
            tapped(drop, .003, [(d.random(380, 620), .004, .5)], .30*size, (700, 6500, .0016, .9), .0004)
            if d.random() < .78:
                hz = d.random(760, 1250)/size
                d.add(drop, bubbles(round(.2*d.SR), [0.], [hz], [.62*size]), .003+d.random(.010, .019))
                if d.random() < .5:
                    d.add(drop, bubbles(round(.2*d.SR), [0.], [hz*d.random(1.5, 2.2)], [.2*size]), d.random(.034, .06))
            else:
                tapped(drop, .004, BOARDS, .30*size, (500, 3000, .003, .8))
            for _ in range(3):
                tapped(drop, d.random(.05, .16), [(d.random(1800, 5200), .0018, .5)], .035, (2000, 8000, .0012, .6))
            around(x, drop, at+j*d.random(.085, .17), 1.)
        at += d.random(.34, 1.25)
    return finish(x, -36., peak=-5., loop=True)


# The red line. ---------------------------------------------------------------

GATE_AT, GAS_AT, PENCIL_AT, CHAIR_AT = .22, 2.32, 5.55, .52


def _wire(x):
    """Exactly what mix.py does with a sound that comes over the red telephone."""
    t = np.arange(len(x))/d.SR
    x = x+.0045*d.noise(t, 300, 3400)*d.contour(t, 5., .6, 1.)
    return mix.channel("you_red", {"speaker": ""}, x)


def _again(name):
    """The very take the kitchen will play, not another one like it."""
    state = d.rng.bit_generator.state
    d.seed("kit "+name)
    x = SOUNDS[name][0]()
    d.rng.bit_generator.state = state
    return x


def call_kitchen():
    """Gate, gas, pencil, in the order in which she will do it."""
    x = d.zero(7.35)
    d.add(x, far(_again("gate"), .72), GATE_AT, 1.35)
    d.add(x, _again("gas"), GAS_AT, 1.15)
    d.add(x, _again("gas_catches"), GAS_AT+CATCH+.01, .85)
    d.add(x, _again("pencil"), PENCIL_AT, 1.7)
    return _wire(room(x, .22, .10, 2300.)[:len(x)])


def call_chair():
    """A second chair. It is nearer to the receiver than anything before it."""
    x = d.zero(2.35)
    d.add(x, _again("chair"), CHAIR_AT)
    return _wire(room(x, .22, .10, 2300.)[:len(x)])


# id: builder, loop, gain the place is advised to use, how it was made.
SOUNDS = {
    "gate": (gate, False, 0, "Stick and slip of a pin in two iron straps, struck picket frame, two pushes, wet grass at the end"),
    "gate_shut": (gate_shut, False, 0, "Five blows of a picket frame, loose chain links drawn one by one"),
    "pot_up": (pot_up, False, 0, "Fired clay dragged over grit on boards, then tilted"),
    "pot_down": (pot_down, False, 0, "Clay rim and foot rocking to rest on boards in shortening steps"),
    "key_up": (key_up, False, 0, "Small brass modes over a table top, three contacts and a scrape"),
    "door_locked": (door_locked, False, 0, "Knob against its stop, door leaning twice on a shut bolt"),
    "door_open": (door_open, False, 0, "Key and bolt, paint letting go in small cracks, door body, dry hinge by stick and slip"),
    "switch_dead": (switch_dead, False, 0, "Toggle over its spring, plate and wall, nothing after it"),
    "gas": (gas, False, 0, "Knob, jet hiss from filtered noise, four igniter ticks at .41 .67 .93 1.19 s; hiss lasts to 1.47 s"),
    "gas_catches": (gas_catches, False, 0, "Same hiss, soft pressure pulse falling from 137 to 62 Hz, flutter of forty flames fading out"),
    "pencil": (pencil, False, 0, "Graphite over paper grain (field.graphite), six-edged pencil losing speed over paper, then wood"),
    "pour": (pour, False, 0, "Patter that turns into bubbles as the puddle grows, key along china, key on wood at 1.30 s, last drops, cup down"),
    "chair": (chair, False, 0, "Two hind legs in stick and slip over lino, each release striking one wooden frame and the floor, front legs set down"),
    "ring": (ring, False, 0, "Bells of equipment.telephone, a third lower, in a small bare room"),
    "truck_doors": (truck_doors, False, 0, "Two struck doors of sheet metal, latch and loose things, all modes and noise"),
    "wall_phone": (wall_phone, False, 0, "Receiver off and on its hook (equipment.handset), silence of the line between"),
    "shirt": (shirt, False, 0, "Speed-driven weave noise, hanger wire and one badge against a door"),
    "river": (river, True, -9, "Broad moving noise bands, eddies, trapped air near by, rain drops as single bubbles"),
    "rain_lane": (rain_lane, True, -10, "Drop trains on gravel, leaf and grass with a kernel of their own, over distant rain"),
    "rain_roof": (rain_roof, True, -8, "Drop trains on five and six tin sheets with their own modes (line_county.panels)"),
    "kitchen": (kitchen, True, -6, "Rain through a ceiling and a faint draught, no hum"),
    "gas_open": (gas_open, True, -8, "The jet hiss of the stove alone, seamless"),
    "pulled": (pulled, False, 0, "Two bands of noise in one swell and 26 rising bubbles"),
    "burner": (burner, True, -8, "Six noise bands fluttering out of step, with the jet"),
    "wipers": (wipers, True, -5, "Two arms, stops and rubber drag every 1.35 s, eight times, below 520 Hz"),
    "car_hum": (car_hum, True, -8, "Fan harmonics of 41.5 Hz closing after 8 s, 985 Hz carrier at least 31 dB below them"),
    "pilot": (pilot, True, -10, "Three thin noise bands and a slow flutter"),
    "drip": (drip, True, -4, "Irregular drops, each a contact and a rising bubble"),
    "call_kitchen": (call_kitchen, False, 0, "The same takes of gate, gas, gas_catches and pencil through the red line's filter (mix.channel)"),
    "call_chair": (call_chair, False, 0, "The same take of chair through the red line's filter (mix.channel)"),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("only", nargs="*")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--to", type=Path, default=FOLDER)
    opts = parser.parse_args()
    if opts.check:
        sys.exit(check(opts.to))
    book = opts.to/"register.json"
    takes = json.loads(book.read_text()) if book.exists() else {}
    for name, (build, loop, gain, how) in SOUNDS.items():
        if opts.only and name not in opts.only:
            continue
        d.seed("kit "+name)
        path = opts.to/f"{name}.ogg"
        d.write(path, build())
        x = sf.read(path)[0]
        takes[name] = {"seconds": round(len(x)/d.SR, 3), "peak": round(20*np.log10(np.abs(x).max()), 1),
                       "loop": loop, "how": how, "frames": len(x), "source": "tools/town/kit/sounds.py",
                       "licence": LICENCE, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        if loop:
            takes[name]["gain"] = gain
        print(name, takes[name]["seconds"], flush=True)
    book.write_text(json.dumps({name: takes[name] for name in SOUNDS if name in takes}, indent=1)+"\n")


def check(folder):
    """Length, level, colour and the seam of what lies in the folder."""
    wrong = 0
    print(f"{'':13s} {'sec':>6s} {'peak':>6s} {'rms':>6s} {'centre':>6s} {'dc':>8s} {'ends':>13s}  seam: step/usual, dB over it")
    for name, (_, loop, _, _) in SOUNDS.items():
        x, rate = sf.read(folder/f"{name}.ogg")
        power = np.abs(np.fft.rfft(x))**2
        hz = np.fft.rfftfreq(len(x), 1/rate)
        peak, rms = 20*np.log10(np.abs(x).max()), 20*np.log10(np.std(x))
        row = f"{name:13s} {len(x)/rate:6.2f} {peak:6.1f} {rms:6.1f} {np.sum(hz*power)/np.sum(power):6.0f} {x.mean():8.5f}"
        row += f" {abs(x[0]):.4f} {abs(x[-1]):.4f}"
        bad = rate != 24000 or x.ndim != 1 or peak > -1. or abs(x.mean()) > .001
        if loop:
            steps = np.abs(np.diff(x))
            step = abs(x[0]-x[-1])/np.quantile(steps, .99)
            w = rate//4
            a, b = np.std(x[-w:]), np.std(x[:w])
            row += f"   {step:.2f}  {20*np.log10((b+1e-9)/(a+1e-9)):+.1f}"
            bad |= step > 1.5
        else:
            bad |= max(abs(x[0]), abs(x[-1])) > .004
        wrong += bad
        print(row, "  WRONG" if bad else "")
    return wrong


if __name__ == "__main__":
    main()
