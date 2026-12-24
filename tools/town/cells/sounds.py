"""Everything that can be heard at the sheriff's office: the front in the rain,
the office, the barred gate, five steps and the cell corridor filling with water.

All of it is computed here from noise, damped modes and air bubbles. The helpers
are those of tools/audio. These files are heard directly and not through a
telephone, so they keep their weight. What the red call plays is the very same
take, sent through the carbon capsule: call_hammer, call_pour, call_cells.

    build/venv/bin/python tools/town/cells/sounds.py            all files
    build/venv/bin/python tools/town/cells/sounds.py roll_1     some of them
    build/venv/bin/python tools/town/cells/sounds.py --check    measure them
    build/venv/bin/python tools/town/cells/sounds.py --pictures FOLDER [names]
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

HERE = Path(__file__).resolve()
sys.path.insert(0, str(HERE.parents[2] / "audio"))

import dsp as d  # noqa: E402
import equipment  # noqa: E402
import weather  # noqa: E402
from line_county import foot  # noqa: E402
from wire import around, carbon  # noqa: E402

FOLDER = d.RES / "town/cells"
REGISTER = FOLDER / "register.json"
SOURCE = "tools/town/cells/sounds.py"
LICENCE = "Original synthesis, no recorded or third-party material"
SR = d.SR


# ---------------------------------------------------------------------------
# The two rooms. One response each, the same for every sound made in them.

@lru_cache(None)
def answer(name):
    """cell: bare concrete, 1.4 by 7.5 m, about 1.1 s. office: small, furnished."""
    rng = np.random.default_rng({"cell": 1911, "office": 1912}[name])
    if name == "cell":
        bands = [(45, 240, 1.25, .8), (240, 1900, 1.1, 1.), (1900, 7500, .55, .55)]
        # Side walls, ceiling, then both ends of the corridor.
        taps = [(.0041, .5), (.0064, -.42), (.0087, .33), (.0121, -.28), (.0149, .2),
                (.0221, .34), (.0268, -.2), (.0437, .22), (.0655, -.13)]
        length, build = 1.45, .018
    else:
        bands = [(50, 240, .42, .7), (240, 1900, .34, 1.), (1900, 6500, .2, .5)]
        taps = [(.0072, .4), (.0113, -.31), (.0165, .22), (.0207, -.18)]
        length, build = .5, .010
    t = d.ticks(length)
    x = np.zeros_like(t)
    for lo, hi, seconds, gain in bands:
        x += gain*d.norm(d.band(rng.standard_normal(len(t)), lo, hi))*np.exp(-6.9*t/seconds)
    x *= 1.-np.exp(-t/build)
    x /= np.sqrt(np.sum(x**2))
    for at, gain in taps:
        x[round(at*SR)] += gain
    return x/np.sqrt(np.sum(x**2))


def inside(x, name, level):
    """A single sound with the return of its room behind it."""
    ir = answer(name)
    out = .55*level*signal.oaconvolve(x, ir)
    out[:len(x)] += x
    return out


def inside_loop(x, name, level):
    """The same for a loop: the tail of the end lies under the beginning."""
    ir = np.zeros(len(x))
    ir[:len(answer(name))] = answer(name)
    return x + level*np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(ir), len(x))


# ---------------------------------------------------------------------------
# Materials

def plate(lo, hi, count, tau, tilt=.5):
    """Modes of a sheet or a bar without harmonic order: (hz, seconds, gain)."""
    out = []
    for i in range(count):
        hz = lo*(hi/lo)**((i+d.random())/count)
        out.append((hz, tau*(lo/hz)**.45*d.random(.6, 1.3), (lo/hz)**tilt*d.random(.35, 1.)))
    return out


def struck(modes, contact=.001, grit=.3, skin=(700, 5500)):
    """One blow. The longer the contact, the softer the thing that strikes."""
    t = d.ticks(min(2.6, 7.*max(m[1] for m in modes)+.02))
    x = np.zeros_like(t)
    for hz, tau, gain in modes:
        x += gain*d.wave(t, hz)*np.exp(-t/tau)
    n = max(3, round(contact*SR))
    pulse = np.hanning(n+2)[1:-1]
    x = np.convolve(x, pulse/pulse.sum())[:len(t)]
    x /= max(1e-9, np.max(np.abs(x)))
    if grit:
        x += grit*.35*d.noise(t, *skin)*np.exp(-t/(.0016+contact))*(1.-np.exp(-t/.0002))
    x *= np.clip((t[-1]-t)/.02, 0., 1.)
    return x/np.max(np.abs(x))


def thud(hz, tau=.06, rough=.5):
    """Weight without a note: a falling half wave or three and the ground."""
    t = d.ticks(tau*7.)
    x = d.wave(t, hz*(1.+.7*np.exp(-t/.014)))*np.exp(-t/tau)
    x += rough*.6*d.noise(t, 35, hz*3.2)*np.exp(-t/(tau*.8))
    x *= 1.-np.exp(-t/.0014)
    x *= np.clip((t[-1]-t)/.02, 0., 1.)
    return .62*x/np.max(np.abs(x))


def bank(hits, modes):
    x = np.zeros_like(hits)
    for hz, tau, gain in modes:
        x += gain*d.ring(hits, hz, tau)*np.sqrt(hz)/30.
    return x


def drag(speed, modes, rate=900., air=.3, skin=(500, 4200)):
    """Something rough pulled over something hard, following a speed of 0 to 1."""
    n = len(speed)
    t = np.arange(n)/SR
    hits = (d.random(0., 1., n) < speed*rate/SR)*d.random(0., 1., n)**2.5
    x = d.norm(bank(hits*speed, modes)+1e-12)
    peak = max(1e-6, speed.max())
    x += air*d.noise(t, *skin)*(speed/peak)*d.contour(t, 48., .25, 1.)
    return .42*x*np.minimum(1., 3.*speed/peak)


def groan(t, rate, modes, rough=.2):
    """Stick and slip in a dry hinge. The rate wanders, so it never sings."""
    jitter = d.contour(t, 60., .8, 1.2)
    phase = np.cumsum(rate*jitter)/SR
    hits = np.maximum(0., np.diff(np.floor(phase), prepend=0.))*d.contour(t, 31., .2, 1.)
    x = d.norm(bank(hits, modes)+1e-12)
    return .5*(x + rough*d.noise(t, 200, 1500)*d.contour(t, 40., .05, 1.))


def bubbles(seconds, rate, small=.6, big=5., envelope=None, wrap=False):
    """Air closed in by water. Radius in mm, pitch and damping after Minnaert."""
    x = d.zero(seconds)
    grid = np.linspace(0., 1., 400)
    env = np.ones(400) if envelope is None else np.maximum(1e-6, np.interp(grid*seconds, *envelope))
    total = np.cumsum(env)
    total /= total[-1]
    count = round(rate*seconds*env.mean())
    for at in np.interp(d.random(0., 1., count), total, grid)*seconds:
        r = small*(big/small)**(d.random()**1.5)
        damp = 30.+250./r
        t = d.ticks(min(.22, 5.5/damp))
        hz = min(3260./r, 8200.)
        pop = d.wave(t, hz*(1.+t*4.*d.random()**3))*np.exp(-t*damp)*(1.-np.exp(-t/.0008))
        pop *= np.clip((t[-1]-t)/.004, 0., 1.)
        gain = d.random()**2*(r/big)**.55
        if wrap:
            around(x, pop, at, gain)
        else:
            d.add(x, pop, at, gain)
    return x


def splash(seconds, weight=1., sheets=5, spray=1.):
    """Water thrown by something: the push, torn sheets, then the air in it."""
    x = d.zero(seconds+.3)
    t = d.ticks(min(seconds, .5))
    push = d.noise(t, 45, 230)*d.shape(t, [0, .03, .12, t[-1]], [0, 1., .5, 0])
    d.add(x, push, 0., .8*weight)
    for i in range(sheets):
        s = d.ticks(d.random(.14, .34))
        sheet = .7*d.noise(s, 260, 1500)+.42*spray*d.noise(s, 1200, 6200)
        sheet *= d.contour(s, d.random(45, 90), .1, 1.)*(1.-np.exp(-s/.004))*np.exp(-s*d.random(11, 22))
        d.add(x, sheet*np.clip((s[-1]-s)/.03, 0, 1), i*seconds*.09*d.random(.6, 1.2), d.random(.4, 1.)*.75)
    b = bubbles(seconds, 330, .8, 9., ([0, .06, .25*seconds, seconds], [.1, 1., .6, 0.]))
    return d.add(x, b, .015, 1.1)


def bare(seconds):
    return d.zero(seconds)


# ---------------------------------------------------------------------------
# Loops

def rain_out():
    t = d.ticks(23.75)
    gust = d.contour(t, .35, .55, 1.1)*d.contour(t, 1.3, .82, 1.1)
    # Far drops melt into a sheet, near ones hit stones and brick one by one.
    x = (.34*d.noise(t, 700, 4200)+.2*d.noise(t, 2600, 9000)+.3*d.noise(t, 190, 900))*gust
    for rate, power, lo, hi, tau, gain in ((2600, 1.6, 1500, 7800, .0011, .42),
                                          (420, 2.2, 900, 5200, .0024, .4),
                                          (75, 2.4, 380, 2600, .0050, .27)):
        for _ in range(4):
            u = d.ticks(tau*9)
            grain = d.noise(u, lo*d.random(.8, 1.3), hi)*np.exp(-u/tau)*(1.-np.exp(-u/.0003))
            hits = d.impact(len(t), rate/4, power)
            x += .5*gain*d.norm(signal.oaconvolve(hits, grain)[:len(t)])*gust
    river = d.noise(t, 38, 190)*d.contour(t, .5, .5, 1.1)
    river += .5*d.noise(t, 150, 620)*d.contour(t, 1.7, .25, 1.1)
    x = d.seam(x+.82*river)
    # The river takes a breath against the embankment now and then.
    wet = bubbles(len(x)/SR, 34, 3., 15., wrap=True)
    puddle = bubbles(len(x)/SR, 90, .8, 3.2, wrap=True)
    return x+.23*d.norm(wet)+.16*d.norm(puddle)


def rain_in():
    t = d.ticks(20.75)
    gust = d.contour(t, .33, .6, 1.12)
    # Tar and boards swallow the top: what is left is weight and soft taps.
    x = d.noise(t, 48, 240)+.55*d.noise(t, 200, 720)+.11*d.noise(t, 700, 2100)
    x += .5*d.band(weather.shower(t, 420., False, True), 60, 900)
    x += .3*d.band(weather.shower(t, 60., False, True), 60, 1300)*d.contour(t, 1.5, .3, 1.2)
    x = d.seam(x*gust)
    # A gutter somewhere behind the wall.
    pipe = d.band(bubbles(len(x)/SR, 40, 2.5, 9., wrap=True), 120, 1100)
    return inside_loop(x+.13*d.norm(pipe), "office", .35)


def cell_water():
    t = d.ticks(23.75)
    x = .15*d.noise(t, 40, 170)*d.contour(t, .7, .3, 1.1)+.045*d.noise(t, 220, 1300)*d.contour(t, 1.6, .1, 1.)
    x = d.seam(x)
    total = len(x)/SR
    at = .4
    while at < total-.2:
        # A lap: the water leans on the wall, folds, and lets go of some air.
        size = d.random(.45, 1.)
        s = d.ticks(d.random(.7, 1.3))
        swell = d.noise(s, 55, 330)*np.sin(np.pi*s/s[-1])**2
        fold = d.noise(s, 300, 1700)*d.shape(s, [0, .4*s[-1], .52*s[-1], s[-1]], [0, .1, 1., 0])**1.5
        around(x, .30*swell+.13*fold*d.contour(s, 38., .1, 1.), at, size)
        around(x, bubbles(.55, 70, 2.2, 13., ([0, .15, .55], [.2, 1., 0.])), at+.42*s[-1], .62*size)
        if d.random() < .6:
            around(x, thud(d.random(68, 96), .05, .9), at+.47*s[-1], .27*size)
        at += d.random(1.1, 2.7)
    for at in (1.9, 4.75, 5.31, 9.2, 13.6, 14.9, 19.4):
        around(x, drip(d.random(.8, 1.3)), at, d.random(.55, 1.05))
    return inside_loop(x, "cell", .6)


def drip(size=1.):
    """A drop into standing water: the tick, then the bubble that closes."""
    x = bare(.2)
    t = d.ticks(.012)
    d.add(x, d.noise(t, 900, 5200)*np.exp(-t/.0014)*(1.-np.exp(-t/.0002)), .001, .12)
    for at, r, gain in ((.012, 4.2*size, 1.), (.031, 2.6*size, .35), (.066, 3.1*size, .22)):
        t = d.ticks(.09)
        d.add(x, d.wave(t, 3260./r*(1.+6.*t))*np.exp(-t*52.)*(1.-np.exp(-t/.0008)), at, gain)
    return x


def rill():
    t = d.ticks(15.75)
    x = (.3*d.noise(t, 900, 5200)+.3*d.noise(t, 260, 1200))*d.contour(t, 5.5, .35, 1.)*d.contour(t, .6, .7, 1.1)
    x += .14*d.noise(t, 60, 260)*d.contour(t, 2., .3, 1.)
    x = d.seam(x)
    n = len(x)/SR
    # Five edges, five sizes of little falls.
    for small, big, rate, gain in ((.6, 2., 210, .42), (1., 3.2, 150, .5), (1.8, 6., 70, .5), (3., 9., 22, .33)):
        x += gain*d.norm(bubbles(n, rate, small, big, wrap=True))
    return inside_loop(x, "cell", .5)


def burner():
    t = d.ticks(17.75)
    sizzle = np.zeros_like(t)
    for rate, lo, hi, tau, gain in ((900, 3200, 9500, .0006, 1.), (160, 1900, 7000, .0013, .7), (22, 900, 4200, .003, .4)):
        u = d.ticks(tau*9)
        grain = d.noise(u, lo, hi)*np.exp(-u/tau)*(1.-np.exp(-u/.0002))
        sizzle += gain*d.norm(signal.oaconvolve(d.impact(len(t), rate, 4.), grain)[:len(t)])
    x = sizzle*d.contour(t, 2.6, .15, 1.)*d.contour(t, .5, .5, 1.1)+.2*d.noise(t, 90, 420)
    x += .13*d.noise(t, 2500, 8000)
    x = d.seam(x)
    for at in (1.7, 4.9, 5.35, 8.8, 12.1, 15.2):
        tick = struck(plate(900, 6800, 9, .011, .3), .0005, .6)
        around(x, tick, at, d.random(7., 12.))
        around(x, thud(170, .012, .3), at, 2.2)
    return inside_loop(x, "office", .3)


def radio_idle():
    t = d.ticks(21.75)
    x = d.noise(t, 330, 2900)*d.contour(t, 3., .75, 1.05)+.4*d.noise(t, 1500, 5200)*d.contour(t, .7, .5, 1.)
    x += .3*d.noise(t, 100, 330)
    x += .12*(d.wave(t, 120.)+.5*d.wave(t, 240.)+.4*d.wave(t, 360.))
    x = d.seam(x)
    # Contacts and distant lightning, never at an even distance.
    for at in (1.3, 5.8, 8.1, 8.24, 13.9, 17.2, 20.1):
        s = d.ticks(d.random(.014, .05))
        crack = d.noise(s, 500, 4200)*np.exp(-s/.004)*d.contour(s, 220., .2, 1.)*(1.-np.exp(-s/.0003))
        around(x, crack, at, d.random(6., 11.))
        around(x, struck(plate(320, 2400, 6, .006), .0006, .4), at+.002, d.random(4., 7.))
    return inside_loop(d.band(x, 95, 5600), "office", .25)


def tarp():
    seconds = 17.
    x = d.seam(.16*d.noise(d.ticks(seconds+.75), 90, 700)*d.contour(d.ticks(seconds+.75), .8, .15, 1.))
    seconds = len(x)/SR
    for start, length, force in ((.3, 2.3, .8), (3.9, 1.5, .5), (6.4, 3., 1.), (10.8, 1.3, .45), (12.9, 2.6, .85)):
        s = d.ticks(length+.5)
        lift = d.shape(s, [0, .3*length, .7*length, length+.5], [0, 1., .8, 0])
        around(x, d.noise(s, 160, 1100)*lift*d.contour(s, 11., .05, 1.)**1.5, start, .5*force)
        at = start+d.random(.1, .3)
        while at < start+length:
            u = (at-start)/length
            hard = force*np.sin(np.pi*min(1., .15+u*.85))*d.random(.45, 1.)
            around(x, canvas(hard), at, 1.9*hard)
            at += d.random(.11, .36)*(1.3-.5*np.sin(np.pi*u))
    # The brick front gives a little of it back.
    return x+.24*np.roll(d.band(x, 90, 2600), round(.0137*SR))


def canvas(hard=1.):
    """One slap of wet canvas: air under it, then cloth on cloth and spray."""
    t = d.ticks(.3)
    x = .85*d.noise(t, 60, 340)*np.exp(-t/.034)
    x += .62*d.noise(t, 330, 1700)*np.exp(-t/(.012+.012*hard))
    x += .24*d.noise(t, 1500, 6200)*np.exp(-t/.016)*d.contour(t, 160., .1, 1.)
    x *= (1.-np.exp(-t/.0018))*np.clip((t[-1]-t)/.05, 0, 1)
    return x/np.max(np.abs(x))


def lamp_buzz():
    t = d.ticks(15.75)
    # A chopper on a tired battery. No mains here, so no even sixty.
    rate = 131.*d.contour(t, .5, .95, 1.03)*d.contour(t, 23., .975, 1.02)
    phase = np.cumsum(rate)/SR
    hits = np.maximum(0., np.diff(np.floor(phase), prepend=0.))*d.contour(t, 70., .35, 1.)
    modes = [(263, .006, 1.), (610, .004, .8), (1140, .0032, .7), (1970, .0025, .55), (3380, .0016, .4), (4900, .001, .25)]
    x = d.norm(bank(hits, modes))+.22*d.noise(t, 600, 4800)
    sag = np.clip(d.contour(t, 1.1, -.1, 1.5), .22, 1.)*np.clip(d.contour(t, 9., .1, 1.9), .45, 1.)
    x = d.seam(x*sag)
    for at in (2.2, 2.31, 6.7, 9.05, 9.12, 13.):
        around(x, struck(plate(700, 5200, 7, .006, .3), .0004, .7), at, d.random(2., 3.6))
    return inside_loop(x, "cell", .3)


# ---------------------------------------------------------------------------
# Keys, the gate, the iron, the doors

def keyed(x, at, gain, lo=1500):
    """Old steel key on iron. Small, bright, and gone at once."""
    d.add(x, struck(plate(lo, 8200, 9, .032, .25), .0002, .5, (2200, 8000)), at, gain)
    d.add(x, struck(plate(310, 1500, 5, .012, .4), .0008, .3), at, gain*.55)


def key_take():
    x = bare(.8)
    for at, gain in ((.006, .8), (.05, .35), (.118, 1.), (.171, .5), (.262, .62), (.31, .22), (.43, .3), (.55, .13)):
        keyed(x, at, gain)
    s = d.ticks(.16)
    d.add(x, drag(np.sin(np.pi*s/.16), plate(1300, 7000, 7, .01, .3), 700, .3, (1500, 7000)), .02, .12)
    d.add(x, thud(120, .02), .006, .3)
    return inside(x, "office", .4)


def key_hang():
    x = bare(1.1)
    keyed(x, .006, 1.)
    d.add(x, thud(140, .024), .006, .45)
    # It swings against the board, a little less far each time.
    at, gap, gain = .09, .15, .6
    while gain > .05:
        keyed(x, at, gain*d.random(.7, 1.1), 1250)
        d.add(x, thud(210, .012, .3), at, gain*.35)
        at += gap*d.random(.9, 1.1)
        gap *= .93
        gain *= .68
    return inside(x, "office", .4)


@lru_cache(None)
def _iron(name):
    """Fixed bodies, so the same thing sounds like itself in every file."""
    keep = d.rng
    d.seed("cells iron "+name)
    out = {"gate": lambda: plate(74, 4600, 30, .34, .16),
           "door": lambda: plate(58, 3900, 34, .24, .02),
           "bar": lambda: plate(280, 5600, 14, .075, .0),
           "case": lambda: plate(190, 5200, 15, .028, .15),
           "bolt": lambda: plate(105, 4200, 17, .05, .12),
           "sheet": lambda: plate(104, 3400, 28, .11, .02)}[name]()
    d.rng = keep
    return out


def rattle(x, at, gain, count, name="gate"):
    """Loose iron in its frame: each blow comes sooner and weaker."""
    gap = d.random(.055, .085)
    for _ in range(count):
        d.add(x, struck(_iron(name), .0009, .5), at, gain*d.random(.75, 1.1))
        d.add(x, thud(82, .035), at, gain*.5)
        at += gap*d.random(.75, 1.25)
        gain *= .74
    return at


def gate_wrong():
    x = bare(1.9)
    for at, gain in ((.006, .5), (.21, .38), (.285, .55), (.52, .42)):
        d.add(x, struck(_iron("case"), .0004, .6), at, gain)
        keyed(x, at+.002, gain*.5)
    s = d.ticks(.17)
    for at in (.03, .31, .54):
        d.add(x, drag(np.sin(np.pi*s/.17), _iron("case"), 420, .35, (900, 6000)), at, .11)
    rattle(x, .83, .8, 5)
    rattle(x, 1.24, .34, 3)
    return inside(x, "cell", .5)


def gate_turn():
    x = bare(1.75)
    s = d.ticks(.2)
    d.add(x, drag(np.sin(np.pi*s/.2)**.7, _iron("case"), 380, .3, (800, 5000)), .0, .16)
    # Over the pin, home against the ward.
    d.add(x, struck(_iron("case"), .0007, .5), .2, .6)
    d.add(x, thud(150, .02), .2, .35)
    t = d.ticks(.5)
    d.add(x, groan(t, d.shape(t, [0, .5], [38, 17]), _iron("case"), .12)*np.sin(np.pi*t/.5), .34, .07)
    for at, gain in ((.47, .22), (.61, .3), (.72, .4)):
        d.add(x, struck(_iron("case"), .0006, .5), at, gain)
    d.add(x, struck(_iron("bolt"), .0011, .5), .87, 1.)
    d.add(x, thud(66, .07), .872, 1.05)
    d.add(x, struck(_iron("gate"), .002, .15), .874, .42)
    d.add(x, struck(_iron("bolt"), .0009, .4), .935, .4)
    return inside(x, "cell", .55)


def gate_open():
    x = bare(3.5)
    d.add(x, struck(_iron("case"), .001, .4), .006, .35)
    t = d.ticks(2.3)
    swing = d.shape(t, [0, .25, .9, 1.7, 2.22, 2.3], [0, .6, .9, .8, 1., 0])
    rate = d.shape(t, [0, .5, 1.1, 1.8, 2.3], [16, 34, 27, 41, 58])
    hinge = plate(210, 2300, 9, .02, .5)
    d.add(x, groan(t, rate, hinge, .16)*swing*d.contour(t, 5., .15, 1.), .02, .15)
    d.add(x, d.noise(t, 42, 190)*swing, .02, .10)
    d.add(x, drag(swing*.8, _iron("gate"), 70, .06), .02, .05)
    d.add(x, struck(_iron("gate"), .0008, .55), 2.3, 1.)
    d.add(x, thud(61, .1), 2.3, 1.1)
    # Stone does not ring, it cracks.
    s = d.ticks(.06)
    d.add(x, d.noise(s, 500, 3600)*np.exp(-s/.006)*(1.-np.exp(-s/.0004)), 2.3, .22)
    rattle(x, 2.41, .3, 4)
    return inside(x, "cell", .6)


def iron_scrape():
    x = bare(1.9)
    t = d.ticks(1.25)
    pull = d.shape(t, [0, .04, .3, .4, .47, .62, 1.12, 1.25], [0, .7, .55, .06, .05, .9, 1., 0])
    d.add(x, drag(pull, _iron("bar"), 520, .6, (420, 4600)), .0, .3)
    d.add(x, d.noise(t, 60, 260)*pull*d.contour(t, 26., .1, 1.), 0., .07)
    chatter = groan(t, 27.+60.*pull, _iron("bar"), 0.)*pull
    d.add(x, chatter, 0., .09)
    # Its hook comes free of the wood and the end falls on the tiles.
    d.add(x, struck([(180, .02, 1.), (330, .015, .7), (720, .008, .5)], .002, .3), 1.19, .5)
    for at, gain in ((1.27, 1.), (1.352, .4), (1.40, .18)):
        d.add(x, struck(_iron("bar"), .0004, .5), at, gain)
        d.add(x, thud(128, .03), at, gain*.6)
    return inside(x, "office", .4)


def _weather_step(seconds, near):
    """Rain in the open doorway, and what is left of it behind the shut door."""
    t = d.ticks(seconds)
    u = d.ticks(.02)
    hits = signal.oaconvolve(d.impact(len(t), 1500, 1.7), d.noise(u, 900, 7000)*np.exp(-u/.0016))[:len(t)]
    x = .4*d.noise(t, 300, 7500)+.35*d.noise(t, 60, 500)+.35*d.norm(hits)
    dull = d.band(x, 45, 330)*.5
    return x*near+dull*(1.-near)


def _big_door():
    return [(63, .1, 1.), (97, .08, .9), (148, .06, .8), (231, .045, .6), (377, .03, .45),
            (590, .02, .35), (940, .012, .28), (1480, .008, .2), (2300, .005, .15)]


def door_shut():
    seconds = 2.7
    t = d.ticks(seconds)
    near = d.shape(t, [0, .5, .92, .97, seconds], [1., .8, .28, 0., 0.])
    x = .16*_weather_step(seconds, near)*np.clip(t/.03, 0, 1)*np.clip((seconds-t)/1.25, 0, 1)
    s = d.ticks(.95)
    fall = (s/.95)**2
    d.add(x, d.noise(s, 45, 260)*fall*np.clip((.95-s)/.01, 0, 1), .0, .2)
    d.add(x, groan(s, 14.+44.*fall, plate(260, 1900, 7, .016, .5), .1)*np.sin(np.pi*s/.95), 0., .045)
    d.add(x, struck(_big_door(), .0028, .35, (300, 3000)), .95, 1.)
    d.add(x, thud(52, .11), .95, 1.)
    d.add(x, struck(_iron("case"), .0007, .5), .972, .42)
    # Glass and the letter flap answer.
    for at, gain in ((.985, .2), (1.03, .11), (1.066, .06)):
        d.add(x, struck(plate(620, 5200, 10, .03, .3), .0006, .4), at, gain)
    return inside(x, "office", .42)


def door_push():
    seconds = 1.7
    t = d.ticks(seconds)
    x = .1*_weather_step(seconds, d.shape(t, [0, .3, .9, seconds], [0., .1, .8, 1.]))
    x *= np.clip(t/.03, 0, 1)*np.clip((seconds-t)/.6, 0, 1)
    d.add(x, struck(_big_door(), .006, .2, (200, 1500)), .004, .75)
    d.add(x, thud(70, .06), .004, .8)
    d.add(x, struck(_iron("case"), .0008, .5), .05, .35)
    # Swollen wood lets go of its frame.
    s = d.ticks(.34)
    d.add(x, drag(np.sin(np.pi*s/.34)**.6, [(170, .012, 1.), (290, .009, .8), (520, .006, .5)], 240, .5, (200, 1700)), .12, .19)
    s = d.ticks(1.)
    d.add(x, groan(s, d.shape(s, [0, .4, 1.], [22, 46, 25]), plate(240, 2000, 8, .017, .5), .1)*np.sin(np.pi*s)**1.2, .42, .085)
    return inside(x, "office", .35)


def lock_bent():
    x = bare(1.9)
    s = d.ticks(.24)
    for at, gain in ((.0, .14), (.36, .2), (.68, .22), (.93, .17)):
        d.add(x, drag(np.sin(np.pi*s/.24)**.6, _iron("case"), 330, .4, (700, 5000)), at, gain)
    for at, gain in ((.012, .45), (.235, .5), (.44, .62), (.58, .4), (.75, .7), (.88, .5), (1.02, .4)):
        d.add(x, struck(_iron("case"), .0006, .5), at, gain)
        d.add(x, thud(135, .018), at, gain*.4)
    # The flat of a hand on the door above it.
    d.add(x, struck(_iron("door"), .0045, .4, (300, 2400)), 1.27, .85)
    d.add(x, thud(74, .06), 1.27, .9)
    return inside(x, "cell", .55)


def stub_hand():
    x = bare(1.35)
    d.add(x, struck([(150, .016, 1.), (420, .012, .6), (1100, .005, .4)], .005, .6, (300, 2600)), .004, .8)
    t = d.ticks(.75)
    grip = d.shape(t, [0, .12, .5, .75], [0, .5, 1., 0])
    d.add(x, d.noise(t, 260, 1700)*grip*d.contour(t, 34., .08, 1.), .12, .1)
    d.add(x, groan(t, d.shape(t, [0, .75], [31, 12]), [(130, .02, 1.), (285, .02, .8), (640, .012, .5)], 0.)*grip, .14, .06)
    # Skin leaves the iron. The iron has not moved.
    d.add(x, struck([(190, .012, 1.), (510, .008, .5)], .004, .8, (400, 3000)), .87, .4)
    return inside(x, "cell", .5)


def release_fit():
    x = bare(1.15)
    d.add(x, struck(_iron("bar"), .0004, .5), .004, .5)
    d.add(x, struck(_iron("bar"), .0004, .5), .11, .3)
    s = d.ticks(.34)
    d.add(x, drag(d.shape(s, [0, .05, .28, .34], [0, .6, 1., 0]), _iron("bar"), 420, .35, (600, 5000)), .15, .17)
    d.add(x, struck(_iron("bolt"), .001, .5), .49, 1.)
    d.add(x, thud(88, .05), .49, .8)
    d.add(x, struck(_iron("bar"), .0006, .3), .491, .35)
    d.add(x, struck(_iron("bolt"), .001, .4), .56, .25)
    return inside(x, "cell", .55)


def release_turn():
    x = bare(3.1)
    t = d.ticks(2.5)
    load = d.shape(t, [0, .2, 1.2, 2.3, 2.5], [0, .8, 1., .9, 0])
    d.add(x, groan(t, d.shape(t, [0, .6, 2.5], [13, 24, 30]), plate(130, 1500, 9, .022, .5), .15)*load*d.contour(t, 6., .1, 1.), 0., .10)
    d.add(x, d.noise(t, 38, 170)*load*d.contour(t, 9., .3, 1.), 0., .06)
    # The iron takes hold first. Then the pawl, and behind the concrete the chain it holds.
    d.add(x, struck(_iron("bolt"), .0014, .4), .004, .45)
    chain = bare(3.1)
    at, gap = .16, .29
    while at < 2.33:
        gain = d.random(.6, .85)
        d.add(x, struck(_iron("bolt"), .0007, .55), at, gain)
        d.add(x, thud(92, .03), at, .6*gain)
        for _ in range(6):
            link = struck(plate(340, 3600, 8, .02, .3), .0005, .5)
            d.add(chain, link, at+d.random(.015, gap), d.random(.15, .6))
        at += gap*d.random(.92, 1.08)
        gap = max(.15, gap*.93)
    d.add(x, d.band(chain, 90, 1250), 0., .8)
    d.add(x, struck(_iron("door"), .0012, .6), 2.44, 1.7)
    d.add(x, thud(55, .1), 2.44, 1.6)
    d.add(x, struck(_iron("bolt"), .001, .4), 2.52, .4)
    return inside(x, "cell", .6)


# ---------------------------------------------------------------------------
# What the call lets one hear beforehand

def roll(seconds, weight, near, wet=False):
    """A steel door on two wheels, a rail with a joint in it, and the stop."""
    x = bare(seconds+1.)
    d.add(x, struck(_iron("bolt"), .001, .5), .004, .5)
    d.add(x, thud(80, .05), .004, .5)
    t = d.ticks(seconds)
    u = t/seconds
    speed = np.interp(u, [0, .12, .55, .93, 1.], [.0, .45, .8, 1., .9]) if not wet else \
        np.interp(u, [0, .1, .32, .42, .8, 1.], [0., .4, .55, .3, .75, .7])
    # Wheels are not round: the rumble follows the way, not the time.
    way = np.cumsum(speed)/SR
    lumps = .55+.45*np.sin(d.TAU*way*8.3+1.1*np.sin(d.TAU*way*3.1))
    x[:len(t)] += .27*d.noise(t, 36, 210)*speed*lumps*weight
    x[:len(t)] += .2*drag(speed, _iron("door"), 260, .25, (260, 2600))*(.5+.5*lumps)
    x[:len(t)] += .075*groan(t, 26.+34.*speed, plate(320, 2900, 9, .018, .4), 0.)*speed*d.contour(t, 7., .05, 1.)
    for part in (.27, .33, .61, .67, .9):
        at = float(np.interp(part*way[-1], way, t))
        d.add(x, struck(_iron("door"), .0015, .4), at, .22*d.random(.7, 1.1))
        d.add(x, thud(77, .03), at, .3)
    d.add(x, struck([(h*(1.12-.12*weight), q*(.7+.4*weight), g) for h, q, g in _iron("door")], .0008, .9), seconds, 2.1)
    d.add(x, struck(_iron("bolt"), .0006, .7), seconds+.003, 1.5)
    d.add(x, thud(64-10*weight, .08+.04*weight), seconds, 1.1+.4*weight)
    rattle(x, seconds+.085, .55, 4, "door")
    if wet:
        # The lower edge ploughs through the water and sends it to the wall.
        s = d.ticks(seconds)
        plough = (d.noise(s, 120, 900)+.45*d.noise(s, 800, 4200))*d.contour(s, 17., .2, 1.)
        x[:len(s)] += .17*plough*speed
        b = bubbles(seconds, 170, 1.2, 11.)
        x[:len(b)] += .5*b*speed[:len(b)]
        d.add(x, splash(.9, 1.2), seconds-.02, .6)
    x = d.band(x, 28, 1700+7800*near)
    return inside(x, "cell", .5+.85*(1.-near))


def roll_1():
    return roll(1.45, .85, 1.)


def roll_2():
    return roll(1.85, 1., .6)


def roll_3():
    return roll(3.1, 1.3, .38, wet=True)


# One pipe for the knuckle, the answer and the hammer. Bending modes of a
# water filled iron pipe between two brackets.
PIPE = [(118, .06, .35), (203, .07, .42), (327, .12, .8), (489, .13, .85), (561, .12, .65), (838, .11, .85), (1175, .09, .75),
        (1290, .08, .6), (1790, .06, .6), (2430, .045, .5), (3170, .03, .4), (4080, .02, .3)]


def pipe(contact, grit=.3, stretch=1.):
    return struck([(hz*d.random(.996, 1.004), tau*stretch, gain*d.random(.6, 1.15)) for hz, tau, gain in PIPE],
                  contact, grit, (900, 6000))


def knock_pipe():
    x = bare(1.)
    d.add(x, pipe(.0021, .2), .004, 1.)
    d.add(x, thud(112, .024), .004, .5)
    return inside(x, "cell", .5)


def answer_pipe():
    x = bare(1.7)
    for at, gain in ((.004, .85), (.52, 1.)):
        # Along the iron the high part arrives first, through the air the rest.
        d.add(x, d.band(pipe(.0016, .1, 1.35), 500, 3000), at, .3*gain)
        d.add(x, pipe(.0024, .1, 1.35), at+.009, gain)
        d.add(x, thud(104, .03), at+.009, .4*gain)
    return inside(d.band(x, 40, 1650), "cell", 1.15)


def _along(at_first, contact, gain, long=1.):
    """One knock from further along the pipe. The high part arrives first, through the iron."""
    x = bare(1.25)
    d.add(x, d.band(pipe(contact*.7, .1, 1.35*long), 500, 3000), at_first, .3*gain)
    d.add(x, pipe(contact, .1, 1.35*long), at_first+.009, gain)
    d.add(x, thud(104, .03), at_first+.009, .62*gain)
    return inside(d.band(x, 40, 1650), "cell", 1.15)


def answer_one():
    return _along(.004, .0028, 1.)


def answer_more():
    # Whoever knocks has taken the time for this one.
    return _along(.004, .0031, 1., 1.3)


def answer_here():
    """A knuckle on the pipe an arm away, from the other side of it."""
    x = bare(1.3)
    d.add(x, pipe(.0027, .12, 1.2), .004, 1.)
    d.add(x, thud(96, .034), .004, .7)
    t = d.ticks(.5)
    # Skin on wet iron, going away downwards.
    d.add(x, d.noise(t, 500, 3200)*d.shape(t, [0, .06, .34, .5], [0, 1., .5, 0])*d.contour(t, 42., .05, 1.), .30, .035)
    return inside(x, "cell", .34)


def blow_pipe():
    """The crooked iron on the water pipe, as hard as an arm can."""
    x = bare(1.5)
    d.add(x, pipe(.00032, .8, .75), .004, 1.)
    d.add(x, struck(_iron("bar"), .0003, .6), .004, .9)
    d.add(x, thud(d.random(70, 80), .045), .005, .5)
    d.add(x, struck(_iron("bolt"), .0009, .4), .006, .35)
    # It springs back and touches once more.
    d.add(x, pipe(.0006, .4, .6), d.random(.085, .115), .16)
    return inside(x, "cell", .7)


def blow_bars():
    x = bare(1.7)
    d.add(x, struck(_iron("gate"), .0004, .6), .004, 1.)
    d.add(x, struck(_iron("bar"), .0003, .6), .004, 1.1)
    d.add(x, thud(84, .04), .005, .3)
    rattle(x, d.random(.07, .10), .34, 4)
    return inside(x, "cell", .65)


def blow_wall():
    """On painted brick: a hard dead crack, a chip of paint, the iron hums in the fist."""
    x = bare(1.2)
    d.add(x, struck([(hz*d.random(.97, 1.03), tau*.55, gain) for hz, tau, gain in _iron("bar")], .00025, .8), .004, 1.)
    d.add(x, thud(d.random(118, 134), .019, 1.3), .004, .75)
    s = d.ticks(.07)
    d.add(x, d.noise(s, 900, 6500)*np.exp(-s/.012), .005, .4)
    at = .16
    for _ in range(5):
        chip = d.ticks(.02)
        d.add(x, d.noise(chip, 1800, 7500)*np.exp(-chip/.003), at, d.random(.02, .07))
        at += d.random(.02, .13)
    return inside(x, "cell", .5)


def blow_wood():
    """On oak and drawers. What lies on it jumps."""
    x = bare(1.1)
    d.add(x, struck([(hz*d.random(.95, 1.05), tau, gain) for hz, tau, gain in
                     ((172, .020, 1.), (286, .019, .95), (447, .015, .9), (812, .011, .8), (1510, .007, .6), (2600, .004, .4))], .0005, .8), .004, 1.)
    d.add(x, thud(d.random(76, 88), .03, 1.1), .004, .42)
    d.add(x, struck(_iron("bar"), .0005, .3), .005, .22)
    at = .05
    for gain in (.09, .05, .03):
        d.add(x, struck(_iron("case"), .0008, .4), at, gain)
        at += d.random(.05, .09)
    return inside(x, "office", .4)


def blow_steel():
    """On a steel desk or a filing cabinet. It is a box, so it booms, and what is in the drawers jumps."""
    x = bare(1.5)
    d.add(x, struck([(hz*d.random(.97, 1.03), tau, gain) for hz, tau, gain in _iron("sheet")], .0006, .6, (600, 5000)), .004, 1.)
    d.add(x, struck(_iron("bar"), .0003, .6), .004, .6)
    d.add(x, thud(d.random(72, 84), .045, .8), .004, .34)
    rattle(x, d.random(.05, .07), .3, 5, "case")
    return inside(x, "office", .45)


def hammer():
    x = bare(3.7)
    at = .004
    while at < 3.45:
        gain = d.random(.62, 1.)
        d.add(x, pipe(.00035, .8, .55), at, gain)
        # The brackets pull at the wall.
        d.add(x, thud(d.random(70, 82), .045), at, .75*gain)
        d.add(x, struck(_iron("bolt"), .0009, .4), at+.001, .33*gain)
        if d.random() < .38:
            d.add(x, pipe(.0005, .5, .5), at+d.random(.05, .08), .26*gain)
        # He loses his breath once and goes on harder.
        at += d.random(.17, .25) if not 1.55 < at < 1.8 else .47
    return inside(x, "cell", .7)


def pour():
    """Over the sill, down five steps, along the floor, and then it lies still."""
    seconds = 4.3
    t = d.ticks(seconds)
    body = d.shape(t, [0, .05, .5, 1.3, 2.4, 3.5, seconds], [0, .75, 1., .72, .3, .07, 0.])
    x = (.62*d.noise(t, 38, 230)+.5*d.noise(t, 200, 1100)+.24*d.noise(t, 1000, 6500))*body*d.contour(t, 13., .45, 1.1)
    for i in range(5):
        at = .012+.15*i+.02*i*i
        d.add(x, splash(.9, 1.5, 6, 1.2), at, .62-.05*i)
        d.add(x, thud(84-5*i, .06, 1.), at+.01, .8-.08*i)
    # It reaches the far wall and comes back.
    d.add(x, splash(1., 1.6, 5, .5), 1.32, .5)
    d.add(x, d.noise(d.ticks(1.2), 45, 260)*np.sin(np.pi*d.ticks(1.2)/1.2)**2, 1.75, .33)
    d.add(x, bubbles(seconds, 420, .9, 14., ([0, .1, 1.2, 2.6, 4.1, seconds], [.3, 1., .8, .35, .05, 0.])), 0., .85)
    return inside(x, "cell", .6)


def rise():
    seconds = 2.7
    t = d.ticks(seconds)
    swell = d.shape(t, [0, .5, 1.15, 1.6, seconds], [.04, .5, 1., .4, 0.])
    x = .5*d.noise(t, 32, 135)*swell+.13*d.noise(t, 150, 800)*swell*d.contour(t, 9., .2, 1.)
    x *= np.clip(t/.02, 0, 1)
    d.add(x, splash(.8, 1.4, 4, .55), 1.16, .62)
    d.add(x, struck(_iron("door"), .007, .1, (200, 1200)), 1.18, .5)
    d.add(x, thud(58, .09, .9), 1.18, .75)
    d.add(x, bubbles(seconds-.9, 80, 2., 14., ([0, .3, 1.8], [.3, 1., 0.])), .85, .6)
    return inside(x, "cell", .65)


def under():
    seconds = 6.
    t = d.ticks(seconds)
    # Up to the ceiling there is no air left to carry anything bright.
    calm = np.clip(t/.05, 0, 1)*np.clip((seconds-t)/1.1, 0, 1)
    x = (.075*d.noise(t, 30, 120)*d.contour(t, .9, .5, 1.1)+.022*d.noise(t, 120, 420)*d.contour(t, 2.3, .1, 1.))*calm
    blow = [(71, .06, .6), (113, .06, .9), (179, .055, 1.), (264, .045, .8), (402, .03, .6)]
    for at, gain in ((.55, .72), (1.97, .9), (3.42, 1.), (4.71, .55)):
        d.add(x, struck(blow, .011, 0.), at, gain)
        d.add(x, thud(56, .06, 1.2), at, .6*gain)
        # The wool gives, rubs the wood, and hangs again.
        s = d.ticks(.42)
        d.add(x, d.noise(s, 140, 620)*np.sin(np.pi*s/.42)**2*d.contour(s, 25., .2, 1.), at+.03, .07*gain)
    d.add(x, d.band(bubbles(seconds-.6, 9, 5., 16.), 60, 620), .2, .16)
    return d.band(inside(x, "cell", .5), 28, 760)


# ---------------------------------------------------------------------------
# Cloth, reel, cable, cup

def blanket():
    x = bare(1.25)
    t = d.ticks(1.)
    pull = d.shape(t, [0, .06, .2, .3, .62, 1.], [0, .7, .45, 1., .6, 0])
    wool = d.noise(t, 130, 900)+.42*d.noise(t, 800, 2900)*d.contour(t, 85., .1, 1.)
    d.add(x, wool*pull*d.contour(t, 19., .3, 1.), 0., .5)
    for at, gain in ((.27, .8), (.66, .5)):
        s = d.ticks(.24)
        d.add(x, d.noise(s, 45, 260)*np.exp(-s/.05)*(1.-np.exp(-s/.006)), at, gain)
    return inside(x, "cell", .3)


def tarp_pull():
    x = bare(2.)
    t = d.ticks(1.05)
    pull = d.shape(t, [0, .05, .3, .55, 1.05], [0, .55, 1., .7, 0])
    crackle = d.norm(signal.oaconvolve(d.impact(len(t), 260, 3.), d.noise(d.ticks(.02), 500, 5200)*np.exp(-d.ticks(.02)/.0035))[:len(t)])
    d.add(x, (.55*d.noise(t, 140, 1300)+.26*d.noise(t, 1100, 5600)+.4*crackle)*pull*d.contour(t, 22., .2, 1.), 0., .36)
    for at, gain in ((.17, .5), (.43, .65), (.8, 1.35)):
        d.add(x, canvas(1.), at, gain)
    d.add(x, thud(66, .06, 1.), .8, .8)
    # The water that stood in its folds.
    d.add(x, splash(.7, .7, 4, 1.1), .84, .45)
    d.add(x, bubbles(.9, 85, .8, 4., ([0, .2, .9], [.6, 1., 0.])), .95, .28)
    return x+.2*np.roll(d.band(x, 90, 2600), round(.0137*SR))*np.clip(np.arange(len(x))/SR/.02, 0, 1)


WOOD = [(96, .035, 1.), (163, .03, .9), (247, .024, .8), (391, .017, .6), (602, .012, .45), (980, .007, .3), (1560, .004, .2)]


def reel():
    x = bare(1.9)
    t = d.ticks(1.4)
    turn = d.shape(t, [0, .12, .7, 1.25, 1.4], [0, .5, 1., .7, 0])
    d.add(x, struck(WOOD, .004, .3, (250, 1800)), .004, .45)
    d.add(x, d.noise(t, 38, 200)*turn*d.contour(t, 13., .25, 1.), 0., .2)
    d.add(x, drag(turn, WOOD, 130, .3, (250, 1900)), 0., .16)
    d.add(x, groan(t, d.shape(t, [0, .7, 1.4], [15, 33, 12]), [(210, .02, 1.), (455, .015, .7), (870, .009, .5), (1420, .006, .3)], .1)*turn*d.contour(t, 5., .05, 1.), 0., .11)
    # Two staves of the flange, then it leans back.
    for at, gain in ((.38, .3), (.82, .36), (1.38, 1.), (1.51, .33)):
        d.add(x, struck(WOOD, .0028, .3, (250, 2200)), at, gain)
        d.add(x, thud(72, .05), at, .7*gain)
    return inside(x, "office", .16)


def cable_take():
    x = bare(1.45)
    t = d.ticks(.95)
    lift = d.shape(t, [0, .05, .25, .6, .95], [0, .8, .5, 1., 0])
    strands = [(230, .012, .8), (460, .01, .9), (910, .008, .8), (1720, .006, .6), (2950, .004, .4)]
    d.add(x, drag(lift, strands, 330, .4, (350, 3600)), 0., .22)
    d.add(x, d.noise(t, 60, 280)*lift*d.contour(t, 16., .2, 1.), 0., .13)
    d.add(x, thud(94, .04), .004, .5)
    # Lead does not ring. It taps.
    lead = [(520, .008, 1.), (890, .007, .8), (1430, .005, .6), (2380, .003, .35)]
    for at, gain in ((.33, .6), (.52, .85), (.66, .5), (.77, .7), (.86, .35), (1.02, .22)):
        d.add(x, struck(lead, .0008, .4, (900, 4500)), at, gain)
        d.add(x, thud(190, .01, .3), at, .3*gain)
    return inside(x, "office", .14)


def cup():
    x = bare(.55)
    d.add(x, struck([(170, .014, 1.), (310, .01, .5)], .009, .3, (180, 1100)), .004, .8)
    china = [(1130, .02, .5), (1890, .024, .8), (2710, .018, .6), (3920, .012, .35), (690, .012, .5)]
    d.add(x, struck(china, .003, 0.), .008, .23)
    d.add(x, struck(china, .002, 0.), .094, .10)
    t = d.ticks(.22)
    d.add(x, d.noise(t, 180, 1400)*np.sin(np.pi*t/.22)**2*d.contour(t, 40., .2, 1.), .05, .07)
    return inside(x, "cell", .25)


# ---------------------------------------------------------------------------
# Feet

def wade():
    x = bare(1.35)
    t = d.ticks(1.05)
    peak = d.random(.26, .38)
    push = d.shape(t, [0, .06, peak, peak+.3, 1.05], [0, .4, 1., .4, 0])
    d.add(x, (.6*d.noise(t, 48, 260)+.42*d.noise(t, 220, 1200)+.12*d.noise(t, 1100, 4800))*push*d.contour(t, 21., .3, 1.), 0., .45)
    d.add(x, splash(.55, 1., 3, .5), peak-.05, .5)
    # The boot finds the floor under all that.
    d.add(x, thud(d.random(62, 78), .06, .8), peak+.12, .55)
    d.add(x, bubbles(1.1, 150, 1.5, 13., ([0, peak, .7, 1.1], [.15, 1., .5, 0.])), .02, .75)
    return inside(x, "cell", .5)


def wet():
    x = equipment.wet_step()
    x = x/np.max(np.abs(x))
    d.add(x, thud(d.random(76, 92), .035), .012, .35)
    return inside(x, "cell", .32)


def gravel():
    x = foot("gravel")
    x = .8*x/np.max(np.abs(x))
    second = d.random(.11, .15)
    for at, gain in ((.012, 1.), (second, .7)):
        d.add(x, thud(d.random(78, 100), .035, 1.), at, .62*gain)
        s = d.ticks(.16)
        crunch = d.noise(s, 260, 1500)*d.contour(s, 70., .05, 1.)**2*np.sin(np.pi*s/.16)
        d.add(x, crunch, at, .2*gain)
    d.add(x, bubbles(.3, 90, 1., 5.), .06, .3)
    return x


def board():
    x = foot("lino")
    x = .7*x/np.max(np.abs(x))
    d.add(x, thud(d.random(84, 104), .024, 1.3), .01, .55)
    d.add(x, thud(d.random(105, 130), .018, 1.3), d.random(.11, .15), .3)
    return inside(x, "office", .35)


# name: (recipe, loudness, what it is and how it was made)
# Loops carry their mean level in dBFS, single sounds their highest peak.
LOOPS = {
    "rain_out": (rain_out, -24., "Filtered noise and three sizes of short impact grains for gravel and brick, low noise and large bubbles for the river"),
    "rain_in": (rain_in, -26., "Low noise and soft roof impacts below 1.3 kHz, a gutter of bubbles, small furnished room"),
    "cell_water": (cell_water, -27., "Slow low swells with folded noise and Minnaert bubbles, seven drips, concrete corridor of 1.1 s"),
    "rill": (rill, -27., "Four sizes of small bubbles over thin modulated noise, concrete corridor"),
    "burner": (burner, -30., "Sparse high impact grains and six ticks of warming sheet steel, small room; meant to be quiet"),
    "radio_idle": (radio_idle, -30., "Band limited receiver noise with a trace of hum and seven uneven clicks, small room; meant to be very quiet"),
    "tarp": (tarp, -25., "Five gusts of fluttering low noise, each slap a short burst of cloth noise over pushed air, one brick reflection"),
    "lamp_buzz": (lamp_buzz, -30., "Irregular pulse train near 131 Hz through six short resonances, sagging and flickering, concrete corridor; meant to be quiet"),
}
SINGLES = {
    "key_take": (key_take, -8., "Eight small damped steel strikes and a short scrape on a hook, small room"),
    "key_hang": (key_hang, -8., "Steel strike on a hook, then a key swinging against the board, each tick weaker, small room"),
    "gate_wrong": (gate_wrong, -6., "Taps and scrapes on a lock case, two short rattles of the gate's 30 modes, concrete corridor"),
    "gate_turn": (gate_turn, -4., "Scrape into the lock, tick over the pin, three levers, heavy bolt with a low thud, concrete corridor"),
    "gate_open": (gate_open, -4., "Stick and slip in the hinge over low noise, at 2.3 s the gate's modes and a stone crack, concrete corridor"),
    "iron_scrape": (iron_scrape, -5., "Two pulls of random grains through bar modes over floor noise, then the free end drops on tile, small room"),
    "door_shut": (door_shut, -4., "Rain noise, falling air and hinge, heavy door modes at 0.95 s, after which only the dull part of the rain is left"),
    "door_push": (door_push, -6., "Shoulder on heavy door modes, swollen frame, hinge, rain growing in the gap, small room"),
    "lock_bent": (lock_bent, -6., "Seven lock case strikes with grinding between them, one flat hand on the cell door, concrete corridor"),
    "stub_hand": (stub_hand, -12., "Soft hand strike, skin friction and a strained low creak, hand leaves again; meant to be quiet"),
    "release_fit": (release_fit, -5., "Bar strikes and scrape, then a seat of bolt modes with a low thud, concrete corridor"),
    "release_turn": (release_turn, -4., "About eleven pawl strikes, dulled chain links behind them, loaded creak, final drop at 2.44 s, concrete corridor"),
    "roll_1": (roll_1, -4., "Nearest and lightest cell door: wheel rumble, rail joints, plate modes and stop at 1.45 s, concrete corridor"),
    "roll_2": (roll_2, -4., "Middle cell door: same recipe, heavier, duller, more room, stop at 1.85 s"),
    "roll_3": (roll_3, -4., "Last cell door: same recipe, heaviest, stalls once, ploughs through water, stop at 3.1 s"),
    "knock_pipe": (knock_pipe, -8., "Twelve bending modes of one water pipe under a 2 ms knuckle contact, concrete corridor"),
    "answer_pipe": (answer_pipe, -11., "The same twelve pipe modes struck twice from further along: duller, longer, mostly room; quieter than the knock. The game adds the pause before it"),
    "hammer": (hammer, -4., "The same pipe under a hard 0.35 ms contact, about fifteen uneven blows, brackets thudding in the wall, concrete corridor"),
    "rise": (rise, -6., "Low noise swell, at 1.16 s a splash and the soft struck modes of a cell door, bubbles, concrete corridor"),
    "pour": (pour, -4., "Broad noise surge, five splashes with thuds 0.15 s and more apart, return wave, over a thousand bubbles thinning out, concrete corridor"),
    "blanket": (blanket, -12., "Soft fibre noise with two low flaps of cloth; meant to be quiet"),
    "tarp_pull": (tarp_pull, -5., "Cloth noise and crackle, three canvas slaps, then the water from its folds, one brick reflection"),
    "reel": (reel, -6., "Wood modes, rolling low noise and dry creak, half a turn that ends against its flange"),
    "cable_take": (cable_take, -9., "Coarse grains through short strand modes, six dull taps of a lead tag"),
    "cup": (cup, -22., "Soft contact on wool with a trace of damped china modes; meant to be almost nothing"),
    "under": (under, -8., "Low water noise below 760 Hz, four slow blows with an 11 ms contact, wool friction, large bubbles; dull on purpose"),
}
STEPS = {
    "wade": (wade, -7., "One step in knee deep water: pushed low noise, splash, boot on the floor, large bubbles, concrete corridor"),
    "wet": (wet, -9., "equipment.wet_step() with a lower heel, concrete corridor"),
    "gravel": (gravel, -9., "line_county.foot(gravel) with a low heel, wet crunch and a few bubbles, open air"),
    "board": (board, -10., "line_county.foot(lino) with the weight of the concrete under it, small room"),
}
BLOWS = {
    "blow_pipe": (blow_pipe, -4., "The water pipe under a 0.32 ms contact with the modes of the crooked iron in it, one spring back, concrete corridor"),
    "blow_bars": (blow_bars, -4., "The gate's 30 modes and the iron's own under a 0.3 ms contact, four weaker rattles, concrete corridor"),
    "blow_wall": (blow_wall, -5., "The iron's modes cut short, a hard thud, a burst of grit and five falling chips, concrete corridor"),
    "blow_steel": (blow_steel, -4.5, "28 modes of a sheet steel box, the iron's own under a 0.3 ms contact, a low thud, five rattles of drawers, small room"),
    "blow_wood": (blow_wood, -5., "Five damped wood modes, a low thud, the iron and three small things that jump, small room"),
}
for _name, _entry in BLOWS.items():
    for _i in range(2):
        SINGLES[f"{_name}{_i}"] = _entry
SINGLES.update({
    "answer_one": (answer_one, -11., "One knock of answer_pipe. The game gives her blows back with it, at her own distances"),
    "answer_more": (answer_more, -9.5, "The same with a longer contact: the one that is too many"),
    "answer_here": (answer_here, -9., "One knuckle on the pipe close by, then skin on wet iron going away; hardly any room"),
})
for _name, _entry in STEPS.items():
    for _i in range(4):
        SINGLES[f"{_name}{_i}"] = _entry
CALLS = {
    "call_hammer": (("hammer",), "hammer"),
    "call_pour": (("pour",), "pour"),
    "call_cells": (("roll_1", "roll_2", "roll_3"), "roll_1, roll_2 and roll_3 one after another"),
}


def raw(name):
    """The take before its loudness. The same for the room and for the wire."""
    d.seed("cells "+name)
    return d.band(SINGLES[name][0](), 28, None)


def finish(x, peak, drive=.8):
    """Off with silence at both ends, a rounded top, the wanted peak."""
    x = x/np.max(np.abs(x))
    first = max(0, np.flatnonzero(np.abs(x) > .004)[0]-round(.002*SR))
    last = np.flatnonzero(np.abs(x) > .0018)[-1]+1
    x = x[first:last]
    t = np.arange(len(x))/SR
    x = x*np.clip(t/.0015, 0, 1)*np.clip((t[-1]-t)/min(.12, .3*t[-1]), 0, 1)**1.5
    x = np.tanh(drive*x)
    return x/np.max(np.abs(x))*d.db(peak)


def phone(name):
    """What a carbon capsule makes of the same take."""
    parts = [raw(source) for source in CALLS[name][0]]
    gap = .35
    x = d.zero(sum(len(p) for p in parts)/SR+gap*len(parts))
    at = 0.
    for part in parts:
        part = finish(part, 0., .3)
        d.add(x, part, at)
        at += len(part)/SR+gap
    return finish(carbon(x), -5., .3)


def render(name):
    if name in CALLS:
        return phone(name)
    if name in LOOPS:
        build, level, _ = LOOPS[name]
        d.seed("cells "+name)
        x = build()
        # Take the weight out below hearing without touching the seam.
        spectrum = np.fft.rfft(x)
        hz = np.fft.rfftfreq(len(x), 1/SR)
        x = np.fft.irfft(spectrum*(1.-np.exp(-(hz/30.)**4)), len(x))
        return d.master(x, level, peak=-4., loop=True)
    return finish(raw(name), SINGLES[name][1])


def about(name):
    if name in CALLS:
        return f"The takes of {CALLS[name][1]} (same recipe and seed) through wire.carbon(), nothing else"
    return (LOOPS.get(name) or SINGLES[name])[2]


NAMES = [*LOOPS, *SINGLES, *CALLS]


# ---------------------------------------------------------------------------
# Measuring

def measure(name, x):
    """Returns a line of numbers and a list of complaints."""
    bad = []
    peak = 20*np.log10(np.max(np.abs(x)))
    rms = 20*np.log10(np.std(x))
    f, power = signal.welch(x, SR, nperseg=4096)
    centre = float(np.sum(f*power)/np.sum(power))
    low = float(power[f < 250].sum()/power.sum())
    k = int(np.argmax(power))
    tone = float(power[max(0, k-1):k+2].sum()/power.sum())
    seconds = len(x)/SR
    if peak > -1.:
        bad.append("peak")
    if np.sum(np.abs(x) > .985):
        bad.append("clipped")
    if name in LOOPS:
        jump = abs(x[0]-x[-1])/np.percentile(np.abs(np.diff(x)), 99.9)
        n = round(.05*SR)
        # Level left and right of the seam, against the way it varies anyway.
        frames = 20*np.log10(np.std(x[:len(x)//n*n].reshape(-1, n), axis=1)+1e-9)
        step = abs(frames[0]-frames[-1])/max(.5, np.percentile(np.abs(np.diff(frames)), 99))
        if jump > 1.2:
            bad.append("seam jump")
        if step > 1.3:
            bad.append("seam level")
        if not 12. <= seconds <= 24.05:
            bad.append("length")
        if not -31. < rms < -23.:
            bad.append("level")
        if frames.min() < -70:
            bad.append("dead gap")
        extra = f"seam {jump:.2f}/{step:.2f}"
    else:
        top = np.max(np.abs(x))
        start = np.flatnonzero(np.abs(x) > top*.01)[0]/SR
        if start > .015:
            bad.append("late start")
        n = round(.02*SR)
        frames = 20*np.log10(np.std(x[:len(x)//n*n].reshape(-1, n), axis=1)+1e-9)-20*np.log10(top)
        quiet = frames < -62
        gap = longest = 0
        for q in quiet[:-10]:
            gap = gap+1 if q else 0
            longest = max(longest, gap)
        if longest*.02 > .15 and name not in CALLS:
            bad.append("dead gap")
        if abs(x[-1]) > .002:
            bad.append("cut end")
        extra = f"start {start*1000:4.1f} ms"
    if not (80 if name == "under" else 120) < centre < 5200:
        bad.append("centroid")
    if tone > .4:
        bad.append("one tone")
    return f"{seconds:6.2f}s peak {peak:6.1f} rms {rms:6.1f} centre {centre:5.0f} low {low:4.2f} tone {tone:4.2f}@{f[k]:4.0f} {extra}", bad


def check():
    book = json.loads(REGISTER.read_text())
    wrong = 0
    if set(book) != set(NAMES) or {p.stem for p in FOLDER.glob("*.ogg")} != set(NAMES):
        print("Register, folder and script do not name the same files")
        wrong += 1
    for name in NAMES:
        path = FOLDER/f"{name}.ogg"
        x, rate = sf.read(path)
        line, bad = measure(name, x)
        if rate != SR or x.ndim != 1:
            bad.append("format")
        if len(x) != book[name]["frames"] or hashlib.sha256(path.read_bytes()).hexdigest() != book[name]["sha256"]:
            bad.append("register")
        wrong += bool(bad)
        print(f"{name:13s} {line}  {'WRONG: '+', '.join(bad) if bad else 'ok'}")
    # The call and the later event must be one event: compare their courses.
    for name, (sources, _) in CALLS.items():
        call = np.abs(sf.read(FOLDER/f"{name}.ogg")[0])
        real = []
        for s in sources:
            real += [np.abs(d.band(sf.read(FOLDER/f"{s}.ogg")[0], 236, 3480)), np.zeros(round(.35*SR))]
        real = np.concatenate(real)
        n = min(len(call), len(real))//480*480
        a, b = (v[:n].reshape(-1, 480).mean(axis=1) for v in (call, real))
        same = np.corrcoef(a, b)[0, 1]
        wrong += same < .85
        print(f"{name:13s} follows its source: {same:.2f}")
    print("all right" if not wrong else f"{wrong} to look at")
    return wrong


def pictures(folder, names):
    """Wave and spectrogram (40 Hz to 12 kHz, logarithmic, 75 dB) as PNG, six to a page."""
    from PIL import Image, ImageDraw
    folder.mkdir(parents=True, exist_ok=True)
    wide, tall, top = 600, 300, 90
    warm = np.stack([np.interp(np.linspace(0, 1, 256), [0, .25, .5, .75, 1.], c) for c in
                     ([0, 60, 180, 250, 255], [0, 15, 45, 140, 255], [10, 110, 110, 40, 200])], axis=1).astype(np.uint8)
    for start in range(0, len(names), 6):
        page = Image.new("RGB", (3*(wide+12), 2*(tall+top+30)), "white")
        draw = ImageDraw.Draw(page)
        for i, name in enumerate(names[start:start+6]):
            left, y = (i % 3)*(wide+12), (i//3)*(tall+top+30)
            x, _ = sf.read(FOLDER/f"{name}.ogg")
            draw.text((left+4, y+2), f"{name}  {len(x)/SR:.2f} s, lines at 100, 1000, 10000 Hz and every 0.5 s", fill="black")
            edges = np.linspace(0, len(x), wide+1).astype(int)
            scale = .48*top/np.max(np.abs(x))
            for k in range(wide):
                part = x[edges[k]:edges[k+1]]
                draw.line((left+k, y+15+top/2-part.max()*scale, left+k, y+15+top/2-part.min()*scale), fill=(30, 60, 120))
            f, t, p = signal.spectrogram(np.pad(x, 512), SR, nperseg=1024, noverlap=1024-128, window="hann")
            p = 10*np.log10(p+1e-14)
            hz = 40.*300.**np.linspace(1, 0, tall)
            row = np.clip(np.round(hz/f[1]).astype(int), 0, len(f)-1)
            col = np.linspace(0, len(t)-1, wide).astype(int)
            shade = np.clip((p[row][:, col]-p.max()+75)/75, 0, 1)
            page.paste(Image.fromarray(warm[(shade*255).astype(int)]), (left, y+15+top))
            for mark in (100, 1000, 10000):
                level = y+15+top+tall*(1-np.log(mark/40.)/np.log(300.))
                draw.line((left, level, left+6, level), fill="white")
            for half in range(1, int(len(x)/SR*2)+1):
                if len(x) < 8*SR:
                    at = left+half*.5*SR/len(x)*wide
                    draw.line((at, y+15+top+tall-6, at, y+15+top+tall), fill="white")
        path = folder/f"cells_{start//6}.png"
        page.save(path)
        print(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("only", nargs="*")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--pictures", type=Path)
    opts = parser.parse_args()
    names = opts.only or NAMES
    if set(names)-set(NAMES):
        parser.error("unknown: "+", ".join(sorted(set(names)-set(NAMES))))
    if opts.pictures:
        return pictures(opts.pictures, names)
    if opts.check:
        return int(check() > 0)
    book = json.loads(REGISTER.read_text()) if REGISTER.exists() else {}
    for name in names:
        x = render(name)
        path = FOLDER/f"{name}.ogg"
        d.write(path, x)
        book[name] = {"source": SOURCE, "licence": LICENCE, "about": about(name), "loop": name in LOOPS,
                      "frames": len(x), "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        print(f"{name:13s} {len(x)/SR:6.2f}s", flush=True)
    book = {name: book[name] for name in NAMES if name in book}
    REGISTER.write_text(json.dumps(book, indent=1)+"\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
