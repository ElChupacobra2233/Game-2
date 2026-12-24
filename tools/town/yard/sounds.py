"""Every sound of the yard, from formulas alone.

  python tools/town/yard/sounds.py [names] [--to folder]

needs numpy, scipy and soundfile (tools/audio/requirements.txt). Loops are made
on a circle: noise is shaped in the frequency domain and whatever rings past the
end goes on at the beginning, so there is no seam to hide.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))

import dsp as d  # noqa: E402
import equipment  # noqa: E402
import field  # noqa: E402

FOLDER = ROOT / "game/sound/town/yard"
LICENCE = "Original synthesis, no recorded or third-party material"
HERE = "tools/town/yard/sounds.py"


# Tools. ----------------------------------------------------------------------

def curve(n, points):
    """Gain over the bins of a real transform, from (Hz, dB) points."""
    hz = np.fft.rfftfreq(n, 1/d.SR)
    f, level = zip(*points)
    return d.db(np.interp(np.log(np.maximum(hz, 1.)), np.log(f), level))


def hiss(n, points):
    """Noise of one colour that closes on itself after n samples."""
    return d.norm(np.fft.irfft(np.fft.rfft(d.rng.standard_normal(n))*curve(n, points), n))


def tint(x, points, loop=False):
    """Colour without a phase of its own. One-shots get room to ring out."""
    if loop:
        return np.fft.irfft(np.fft.rfft(x)*curve(len(x), points), len(x))
    pad = 4096
    n = len(x)+2*pad
    y = np.fft.irfft(np.fft.rfft(np.pad(x, pad))*curve(n, points), n)
    return y[pad:pad+len(x)]


def swell(n, speed, lo, hi):
    """A slow random curve that ends where it begins."""
    count = max(3, round(n/d.SR*speed))
    knots = d.random(lo, hi, count)
    x = np.arange(n)*count/n
    i = x.astype(int)
    f = x-i
    return knots[i % count]+f*f*(3-2*f)*(knots[(i+1) % count]-knots[i % count])


def scatter(n, kernels, rate, power=2., when=None):
    """Drops fall anywhere on the circle, each with one of the given sounds."""
    out = np.zeros(n)
    count = d.rng.poisson(rate*n/d.SR)
    place = d.rng.integers(0, n, count)
    if when is not None:
        place = place[d.rng.random(count) < when[place]/when.max()]
        count = len(place)
    which = d.rng.integers(0, len(kernels), count)
    force = d.rng.random(count)**power
    for k, kernel in enumerate(kernels):
        train = np.zeros(n)
        np.add.at(train, place[which == k], force[which == k])
        out += np.fft.irfft(np.fft.rfft(train)*np.fft.rfft(kernel, n), n)
    return out


def lay(target, fragment, at, gain=1.):
    """Add on a circle."""
    i = (round(at*d.SR)+np.arange(len(fragment))) % len(target)
    np.add.at(target, i, fragment*gain)


def body(seconds, parts, touch=.0004):
    """A struck thing. Parts are (Hz, gain, seconds to 1/e). Touch is how long the
    two stay together: the longer, the less of the high modes is set going."""
    t = d.ticks(seconds)
    x = np.zeros_like(t)
    for hz, gain, life in parts:
        if hz > 11200:
            continue
        soft = 1./(1.+(hz*touch*1.4)**2)
        x += gain*soft*np.sin(d.TAU*hz*t+d.random(-.3, .3))*np.exp(-t/life)
    return x*np.clip(t/max(.0002, touch*.5), 0, 1)


def scrape(seconds, lo, hi, life):
    """The noise of the touch itself."""
    t = d.ticks(seconds)
    return d.noise(t, lo, hi)*np.exp(-t/life)*np.clip(t/.0003, 0, 1)


def sheet(lo, hi, count, life, tilt=.7):
    """The crowded modes of a thin plate, evenly spread in Hz, highs first to die."""
    f = np.linspace(lo, hi, count)+d.random(-.45, .45, count)*(hi-lo)/count
    return [(hz, d.random(.35, 1.)*(lo/hz)**tilt, life*(lo/hz)**.42*d.random(.7, 1.3)) for hz in f]


def bubble(hz, rise=.12, gain=1.):
    """A pocket of air closed under water (Minnaert), with its real damping."""
    loss = .014+1.1e-5*hz
    life = 1./(np.pi*hz*loss)
    t = d.ticks(min(.16, life*6+.002))
    pitch = hz*(1.+rise*t/life*.3)
    x = np.sin(d.TAU*np.cumsum(pitch)/d.SR)*np.exp(-t/life)
    return gain*x*d.ramp(t, .0004, .001)


def bubbles(count, lo, hi, slope=.5):
    """Bigger pockets are louder and rarer."""
    out = []
    for _ in range(count):
        hz = lo*(hi/lo)**d.random()
        out.append(bubble(hz, d.random(0., .5), (lo/hz)**slope))
    return out


def space(x, seconds, level, points, first=.004, loop=False):
    """What the walls give back: noise that thins out and loses its top."""
    t = d.ticks(seconds*1.3)
    tail = d.rng.standard_normal(len(t))*np.exp(-6.9*t/seconds)
    # Few reflections at first, then more of them than can be told apart.
    tail *= d.rng.random(len(t)) < np.clip((t/seconds*2.2)**1.5+.004, 0, 1)
    tail = tint(tail, points)
    tail /= np.sqrt(np.sum(tail**2))
    tail = np.concatenate([np.zeros(round(first*d.SR)), tail])
    if loop:
        n = len(x)
        return x+level*np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(tail, n), n)
    return x+level*signal.fftconvolve(x, tail)[:len(x)]


def loud(x):
    """Level of the part that is heard, pauses left out."""
    hop = round(.03*d.SR)
    power = np.array([np.mean(x[i:i+hop]**2) for i in range(0, max(1, len(x)-hop+1), hop)])
    return np.sqrt(np.mean(power[power > power.max()*.004]))


def finish(x, level, peak=-4., loop=False, out=.06):
    """One loudness for the part that is heard and a round ceiling over it."""
    if not np.isfinite(x).all() or np.std(x) < 1e-9:
        raise ValueError("Invalid or silent sound")
    if not loop:
        t = np.arange(len(x))/d.SR
        x = tint(x, [(12, -60), (28, -12), (45, 0), (12000, 0)])
        x = x*np.clip(t/.0015, 0, 1)*np.sin(np.pi/2*np.clip((t[-1]-t)/out, 0, 1))**2
    top = d.db(peak)
    gain = d.db(level)/loud(x)
    for _ in range(6):
        gain *= d.db(level)/loud(np.tanh(x*gain/top)*top)
    return np.tanh(x*gain/top)*top


# Rain. -----------------------------------------------------------------------

OPEN = [(40, -30), (110, -13), (260, -9), (600, -4), (1300, -1), (2600, 0), (4400, -4), (8000, -11), (12000, -20)]


def drop_on_water(size):
    """The slap of the drop, then the pocket it leaves. Only heavy drops leave a deep one."""
    x = d.zero(.07)
    d.add(x, scrape(.012, 1800, 9500, .0006+.0009*size), 0., .55*size)
    hz = d.random(1300, 3300)/size**.8
    d.add(x, bubble(hz, d.random(.05, .6)), d.random(.004, .017), size**1.3)
    if d.random() < .4:
        d.add(x, bubble(hz*d.random(1.3, 2.4), .2), d.random(.012, .03), .4*size)
    return x


def rain():
    n = round(26*d.SR)
    # Near a hundred thousand drops a second over the whole yard are a noise.
    # Its two parts, water and roofs, do not rise and fall together.
    pond = hiss(n, OPEN)*swell(n, .6, .86, 1.10)
    roofs = hiss(n, [(60, -14), (150, -3), (420, 0), (1100, -3), (2600, -12), (6000, -26), (12000, -40)])
    x = .60*pond+.34*roofs*swell(n, .35, .7, 1.15)
    fine = [drop_on_water(d.random(.35, .75)) for _ in range(70)]
    x += .50*d.norm(scatter(n, fine, 1300, 1.8))*swell(n, .9, .8, 1.15)
    # The ones that fall within a step or two can be told apart.
    heavy = [drop_on_water(d.random(.8, 1.7)) for _ in range(60)]
    x += .52*np.tanh(d.norm(scatter(n, heavy, 42, 2.2))*.25)/.25
    # Rain comes in curtains.
    x *= swell(n, .22, .88, 1.10)
    return tint(x, [(40, -20), (90, -4), (200, 0), (3500, 0), (6500, -4), (12000, -13)], True)


def eaves():
    n = round(17*d.SR)
    x = np.zeros(n)
    length = n/d.SR
    # Six places where the gutter overflows. Each lets go in its own time.
    for beat, deep, gain in ((.31, 720, 1.), (.47, 980, .8), (.73, 560, 1.1), (1.13, 1350, .62), (.39, 1720, .45), (1.9, 430, 1.2)):
        count = round(length/beat)
        for i in range(count):
            at = (i+d.random(-.13, .13))*length/count
            hit = d.zero(.2)
            d.add(hit, scrape(.03, 900, 8000, .0024), 0., .62)
            d.add(hit, bubble(deep*d.random(.86, 1.2), d.random(.2, .8)), d.random(.009, .02), .72)
            for _ in range(d.rng.integers(2, 7)):
                d.add(hit, bubble(d.random(1600, 5200), .3), d.random(.02, .13), d.random(.10, .42))
            lay(x, hit, at, gain*d.random(.5, 1.))
    x = d.norm(x)
    # A thread of water runs down the boards into the flood.
    thread = swell(n, 5., .25, 1.)*swell(n, .7, .5, 1.)
    run = d.norm(scatter(n, bubbles(90, 700, 5200, .35), 260, 2., thread))
    wash = hiss(n, [(100, -30), (300, -10), (1200, 0), (3500, -2), (7000, -9), (12000, -22)])
    # Down in the pipe it swallows air.
    gulp = d.norm(scatter(n, bubbles(40, 170, 620, .4), 24, 1.6, swell(n, 1.4, 0., 1.)**2))
    pipe = tint(gulp, [(60, -20), (160, 0), (420, 0), (900, -14), (4000, -40)], True)
    x = .86*x+.27*run+.15*wash*thread+.24*pipe
    # The wall stands a hand's breadth behind it.
    x = space(x, .11, .34, [(100, -12), (400, 0), (3000, -3), (12000, -16)], .0013, True)
    return tint(x, [(60, -24), (150, -4), (400, 0), (7000, 0), (12000, -8)], True)


def shed_roof():
    n = round(19*d.SR)
    # Seventy spots on the corrugated sheet, near a nail or far from one.
    def spot(heavy):
        touch = d.random(.00045, .0009) if heavy else d.random(.00018, .0004)
        life = d.random(.018, .038)
        parts = sheet(d.random(230, 420), 5600, 34, life, .22)
        x = body(.16, parts, touch)
        d.add(x, scrape(.02, 700, 6000, .0012), 0., .9)
        return x/np.sqrt(np.sum(x**2))
    light = d.norm(scatter(n, [spot(False) for _ in range(70)], 1500, 1.8))
    big = d.norm(scatter(n, [spot(True) for _ in range(50)], 60, 2.4))
    big = np.tanh(big*.35)/.35
    wash = hiss(n, [(60, -18), (180, -3), (500, 0), (1500, -3), (4000, -10), (12000, -26)])
    gust = swell(n, .8, .72, 1.15)*swell(n, .23, .85, 1.1)
    x = (.70*light+.27*wash)*gust+.52*big
    # Under it, two metres of dry boards and a wet floor.
    x = space(x, .19, .55, [(70, -14), (150, -4), (500, 0), (2000, -3), (8000, -18)], .005, True)
    runnel = d.norm(scatter(n, bubbles(50, 600, 2600, .6), 130, 2., swell(n, 3., .1, 1.)))
    return tint(x+.13*runnel, [(50, -24), (110, -8), (300, 0), (3500, 0), (12000, -12)], True)


# The coin telephone. -----------------------------------------------------------

# Aluminium box, one glass door, a brass pair on a 20 Hz ringing current.
GONGS = (((1062, 1., .33), (1067, .5, .30), (2510, .95, .19), (2531, .5, .18), (4390, .70, .12), (4420, .4, .11), (6640, .35, .07)),
         ((1312, 1., .31), (1319, .45, .28), (3094, .9, .18), (3122, .5, .17), (5390, .62, .11), (5441, .4, .10), (8120, .25, .06)))


def ringer(seconds, tail=1.2):
    """The clapper goes over and back with the current and stops when it does."""
    x = d.zero(seconds+tail)
    count = round(seconds*40)
    for i in range(count):
        at = .006+i/40.+d.random(-.0008, .0008)
        force = d.random(.78, 1.)*min(1., .5+.13*i)
        cup = GONGS[i % 2]
        # The next stroke cuts into what is left of the last, except at the end.
        hold = 1. if i > count-3 else .2
        parts = [(hz*d.random(.9994, 1.0006), g*d.random(.8, 1.1), life*hold) for hz, g, life in cup]
        d.add(x, body(min(tail, 1.1), parts, .00013), at, force)
        d.add(x, scrape(.012, 2500, 9500, .0009), at, .8*force)
        # The frame of the ringer sits on the back plate.
        d.add(x, body(.09, [(168, .5, .014), (327, .4, .011), (611, .3, .009), (1430, .16, .005)], .0005), at+.001, .30*force)
    return x


def booth_air(x, loop=False):
    """A cabin of glass and metal, 90 cm wide, with water on the floor."""
    x = space(x, .16, .42, [(150, -9), (380, 0), (1500, 0), (5000, -5), (12000, -14)], .0026, loop)
    return tint(x, [(80, -16), (180, 0), (205, 3), (240, 0), (370, 0), (395, 2.5), (430, 0), (12000, 0)], loop)


# A closed pane of 5 mm holds back the top. The gaps round the door do not.
SHUT = [(60, -10), (180, 0), (500, -2), (1000, -5), (1400, -9), (2500, -15), (4500, -23), (8000, -33), (12000, -42)]


def box_ring():
    n = round(12*d.SR)
    x = np.zeros(n)
    for at in (0., 6.):
        lay(x, ringer(2.), at)
    x = tint(booth_air(x, True), SHUT, True)
    # It comes across the lot and off the wall of the station.
    return space(x, .5, .20, [(100, -12), (400, 0), (1500, -2), (5000, -16), (12000, -40)], .031, True)


def box_ring_near():
    x = booth_air(ringer(2., 1.0))
    return tint(x, [(80, -8), (300, 0), (3000, 0), (6000, -3), (12000, -10)])


def alloy(low, life, count=16):
    """A hollow aluminium section."""
    return sheet(low, low*24, count, life, .45)


def rattle(x, at, count, gap, parts, gain, touch=.0002, slow=1.12):
    for i in range(count):
        d.add(x, body(.12, parts, touch), at, gain*.74**i*d.random(.7, 1.1))
        at += gap*slow**i*d.random(.8, 1.2)


def box_door():
    """Seal lets go, the leaf swings through ankle-deep water, meets its stop."""
    x = d.zero(1.32)
    frame, pane = alloy(290, .03), sheet(520, 6200, 20, .022, .5)
    # A magnet strip and a stiff handle.
    d.add(x, body(.3, frame, .0006), .012, .7)
    d.add(x, scrape(.06, 500, 5200, .009), .012, .5)
    rattle(x, .03, 5, .021, pane, .34)
    t = d.ticks(.72)
    # Two dry hinges give a short complaint, never the same tone for long.
    pitch = d.shape(t, [0, .1, .25, .4, .55, .72], [410, 520, 470, 610, 540, 390])*d.contour(t, 40, .93, 1.07)
    slip = np.maximum(0, np.diff((np.sin(np.cumsum(d.TAU*pitch/4/d.SR)) > .3).astype(float), prepend=0))
    slip *= d.contour(t, 60, .1, 1.)
    groan = sum(g*d.ring(slip, hz, life) for hz, g, life in ((430, 1, .012), (690, .7, .009), (1290, .6, .006), (2350, .4, .004)))
    d.add(x, d.norm(groan)*d.ramp(t, .1, .3)*d.contour(t, 9, .05, 1.), .05, .055)
    # Its lower edge pushes the flood aside.
    push = tint(d.rng.standard_normal(len(t)), [(60, -20), (180, 0), (600, -2), (1800, -10), (6000, -24)])
    d.add(x, d.norm(push)*d.ramp(t, .22, .34)*d.contour(t, 24, .3, 1.), .06, .085)
    for _ in range(38):
        d.add(x, bubble(d.random(420, 2100), .3), .12+.75*d.random()**.8, d.random(.01, .06))
    d.add(x, body(.42, frame, .0009), .727, 1.)
    d.add(x, body(.3, [(96, 1., .035), (171, .8, .03), (262, .5, .024)], .002), .727, .85)
    d.add(x, scrape(.05, 300, 3600, .008), .727, .5)
    rattle(x, .745, 6, .026, pane, .42)
    return space(x, .2, .16, [(100, -6), (400, 0), (3000, -3), (12000, -16)], .003)


HANDSET = [(438, .7, .012), (905, 1., .010), (1540, .7, .007), (2480, .5, .005), (3900, .3, .003)]
CRADLE = [(610, .8, .03), (1180, 1., .024), (1910, .6, .019), (3150, .5, .013), (4870, .3, .009), (7100, .2, .006)]
CASE = [(142, 1., .03), (233, .8, .026), (391, .6, .021), (707, .4, .016)]


def cord(x, at, seconds, gain, rate=95.):
    """Steel links of an armoured flex sliding over each other."""
    t = d.ticks(seconds)
    links = d.impact(len(t), rate, 3.)*d.contour(t, 11, .05, 1.)
    y = sum(g*d.ring(links, hz, life) for hz, g, life in ((2150, .6, .004), (3420, 1., .0035), (5230, .8, .0025), (7800, .5, .0015)))
    d.add(x, y*d.ramp(t, .03, .35*seconds), at, gain)


def box_lift():
    x = d.zero(.86)
    d.add(x, body(.1, HANDSET, .0004), .006, .5)
    d.add(x, body(.2, CRADLE, .0002), .014, .42)
    # The hook comes up under its spring and the switch behind it closes.
    d.add(x, body(.2, CRADLE, .00025), .083, .7)
    d.add(x, body(.2, CASE, .001), .085, .7)
    d.add(x, body(.05, [(1650, 1., .004), (3300, .7, .003), (5600, .5, .002)], .0001), .103, .4)
    cord(x, .07, .7, 1.1)
    d.add(x, body(.09, CASE, .0008), .31, .16)
    return space(x, .15, .3, [(150, -9), (380, 0), (1500, 0), (5000, -6), (12000, -16)], .0026)


def box_hang():
    x = d.zero(.98)
    cord(x, 0., .36, .5, 60.)
    d.add(x, body(.1, HANDSET, .0005), .112, .55)
    d.add(x, body(.2, CRADLE, .0003), .114, .35)
    # Its weight takes the hook down to the stop.
    d.add(x, body(.1, HANDSET, .0004), .186, 1.)
    d.add(x, body(.28, CRADLE, .00025), .187, .9)
    d.add(x, body(.25, CASE, .0014), .188, 1.25)
    d.add(x, scrape(.03, 500, 5000, .004), .186, .5)
    d.add(x, body(.1, CRADLE, .0002), .229, .3)
    d.add(x, body(.05, [(1650, 1., .004), (3300, .7, .003)], .0001), .243, .25)
    # The loop of the cord swings back against the box, less each time.
    cord(x, .24, .6, .8, 70.)
    for at, gain in ((.43, .2), (.60, .12), (.735, .06)):
        d.add(x, body(.1, CASE, .0006), at, gain)
        d.add(x, body(.06, [(2150, 1., .004), (3420, .8, .003)], .0002), at+.002, .7*gain)
    return space(x, .15, .3, [(150, -9), (380, 0), (1500, 0), (5000, -6), (12000, -16)], .0026)


def box_tone():
    """Dial tone from a line that has stood in water: hum, crackle, and it sags."""
    t = d.ticks(2.7)
    on = np.clip((t-.17)/.004, 0, 1)
    sag = d.shape(t, [0, 1.5, 2.1, 2.7], [1., .97, .72, .5])
    tone = (d.wave(t, 350.)+d.wave(t, 440.))*sag
    hum = .3*d.wave(t, 60)+.5*d.wave(t, 120)+.42*d.wave(t, 180)+.2*d.wave(t, 300)+.12*d.wave(t, 540)
    x = on*(tone*.5+hum*.30*d.contour(t, 2., .7, 1.2)+.055*d.noise(t, 300, 3400))
    crack = d.impact(len(t), 26, 6.)
    x += on*.8*(d.ring(crack, 900, .0011)+d.ring(crack, 2100, .0007))
    d.add(x, body(.04, [(760, 1., .004), (1900, .8, .002)], .0002), .168, .9)
    # An earpiece has no low end and little top.
    x = tint(np.tanh(x*.9), [(60, -40), (200, -18), (330, -3), (600, 0), (2200, 2), (3300, -1), (4300, -22), (12000, -60)])
    return x*np.clip((t[-1]-t)/.5, 0, 1)**1.5


FLAP = [(1210, .8, .028), (2230, 1., .022), (2980, .6, .02), (4350, .6, .013), (6100, .4, .009), (8300, .25, .006)]


def coin_flap():
    x = d.zero(.66)
    # A finger pushes it in against a small coil spring.
    d.add(x, body(.08, FLAP, .0005), .008, .3)
    t = d.ticks(.17)
    d.add(x, d.noise(t, 1200, 6500)*d.contour(t, 70, .1, 1.)*d.ramp(t, .03, .06), .012, .035)
    d.add(x, body(.1, CASE, .0009), .165, .3)
    d.add(x, body(.1, FLAP, .0003), .166, .4)
    # Let go, it claps shut and bounces.
    at, gain = .335, 1.
    for gap in (.052, .035, .023, .015, .009, .0):
        d.add(x, body(.2, FLAP, .0002), at, gain)
        d.add(x, body(.1, CASE, .0008), at, .35*gain)
        at += gap
        gain *= .5
    return space(x, .14, .22, [(150, -9), (380, 0), (2500, 0), (12000, -12)], .0026)


def truck_key():
    """A key on a brass tag down the chute into the steel cup."""
    x = d.zero(1.05)
    key = [(3870, 1., .03), (5230, .8, .024), (6910, .7, .018), (9100, .5, .012)]
    tag = [(2740, 1., .05), (4480, .7, .034), (7350, .5, .02)]
    cup = [(870, .6, .026), (1390, .7, .024), (2060, .6, .02), (3240, .4, .015)]
    chute = [(540, 1., .02), (1010, .8, .017), (1730, .6, .013), (2900, .4, .009)]
    for at, gain in ((.01, .3), (.061, .24), (.104, .34), (.153, .28), (.189, .4)):
        d.add(x, body(.09, chute, .0003), at, gain)
        d.add(x, body(.1, key if d.random() < .5 else tag, .00008), at+.001, .4*gain)
    t = d.ticks(.2)
    d.add(x, d.noise(t, 2200, 7800)*d.contour(t, 90, 0., 1.)*d.ramp(t, .03, .03), .02, .03)
    at, gain = .238, 1.
    for i, gap in enumerate((.117, .083, .064, .046, .031, .019, .0)):
        d.add(x, body(.3, cup, .0002), at, .8*gain)
        d.add(x, body(.25, tag if i % 2 else key, .00006), at+.0005, 1.*gain)
        d.add(x, body(.25, key if i % 2 else tag, .00006), at+d.random(.006, .019), .6*gain)
        d.add(x, body(.1, CASE, .0008), at, .3*gain)
        at += gap
        gain *= .62
    return space(x, .14, .2, [(150, -9), (380, 0), (2500, 0), (12000, -12)], .0026)


# The loose downspout. ----------------------------------------------------------

# The same pipe as in tools/audio/field.py, which hangs behind the trainer's
# voice. Its first seven modes, then the crowd above them and the column of air.
PIPE = [(98, .5, .15), (145, .62, .14), (180, .7, .13), (271, .7, .12), (482, .62, .10), (771, .5, .075), (1064, .42, .06),
        (1391, .34, .045), (1822, .26, .036), (2370, .12, .028), (3110, .08, .02), (4020, .05, .014)]
COLUMN = [(54, .5, .16), (107, .4, .13), (161, .3, .1), (322, .16, .06)]
BOARD = [(118, 1., .03), (194, .8, .026), (311, .6, .019), (523, .4, .013), (890, .25, .008)]


def knock(where, force=1.):
    """Where along the pipe decides how much of each mode is heard."""
    x = d.zero(1.2)
    parts = [(hz*d.random(.997, 1.003), g*(.25+abs(np.sin((i+1)*np.pi*where))), life) for i, (hz, g, life) in enumerate(PIPE)]
    d.add(x, body(1.1, parts, .0011/force**.3), 0., .8)
    d.add(x, body(.6, COLUMN, .002), 0., .28)
    d.add(x, body(.2, BOARD, .0015), 0., 1.1)
    d.add(x, scrape(.05, 300, 3400, .0055), 0., .36)
    return x*force


def outdoors(x, level=.12):
    """Wet ground, one wall, nothing else."""
    return space(x, .34, level, [(100, -8), (300, 0), (1600, -3), (5000, -14), (12000, -34)], .009)


def pipe_knock(which):
    x = d.zero(1.62)
    # The swing ends at the wall. It bounces once or twice on its loose strap.
    where, bounces = ((.31, ((.02, 1.), (.121, .34), (.187, .13))),
                      (.43, ((.02, .92), (.094, .46), (.149, .25), (.189, .1))),
                      (.24, ((.02, .8), (.216, .5), (.283, .15))))[which-1]
    for at, force in bounces:
        d.add(x, knock(where, force), at)
    strap = [(1480, 1., .02), (2690, .8, .014), (4110, .5, .009)]
    for at in (.041, .078, .133, .205):
        d.add(x, body(.08, strap, .0002), at+d.random(0, .02), d.random(.02, .07))
    # The water inside is shaken loose.
    for _ in range(26):
        d.add(x, bubble(d.random(320, 1900), .3), .06+d.random()**1.6*1.1, d.random(.006, .035))
    return outdoors(x)


def pipe_clip():
    x = d.zero(1.28)
    # Pushed along the boards, wet tin on paint.
    t = d.ticks(.4)
    rub = d.noise(t, 180, 900)+.5*d.noise(t, 900, 3600)
    drive = d.norm(d.band(rub*d.contour(t, 60, .1, 1.), 80, 4000))
    tin = sum(g*d.ring(drive, hz, .012) for hz, g, _ in PIPE[2:9])
    d.add(x, (.5*d.norm(tin)+.4*drive)*d.ramp(t, .1, .1)*d.contour(t, 13, .3, 1.), .01, .14)
    # It strikes the wall once more and is caught in the middle of it.
    last = knock(.4, .3)
    d.add(x, last*np.clip((.295-d.ticks(len(last)/d.SR))/.02, 0, 1), .18, .8)
    # The spring clip opens, jumps over the edge and holds.
    clip = [(690, .7, .02), (1530, 1., .024), (2410, .8, .019), (3890, .6, .013), (6020, .4, .008)]
    d.add(x, body(.1, clip, .0003), .418, .4)
    d.add(x, body(.25, clip, .00012), .466, 1.3)
    d.add(x, scrape(.02, 1200, 9000, .0015), .466, .7)
    # Now that it is held it has no voice left, only the wall behind it.
    held = [(hz, g, life*.22) for hz, g, life in PIPE]
    d.add(x, body(.3, held, .0012), .469, 1.)
    d.add(x, body(.2, BOARD, .0015), .469, 1.3)
    d.add(x, body(.1, clip, .0002), .513, .22)
    for _ in range(16):
        d.add(x, bubble(d.random(420, 1900), .3), .52+d.random()*.5, d.random(.01, .04))
    return outdoors(x)


# The medics' shed. --------------------------------------------------------------

def shed_air(x, level=.3):
    return space(x, .22, level, [(70, -6), (150, 1), (500, 0), (2000, -5), (8000, -20)], .005)


def steel(scale=1.):
    """An empty cylinder of 17 cm, 84 cm tall, walls of 5 mm. Rings of n = 2, 3, 4
    waves round the shell, each again with one and two waves along it, all in
    pairs because no tube is perfectly round. Below them the air inside."""
    parts = [(207*scale, .10, .22)]
    for hz, gain, life in ((452, 1., 1.05), (556, .62, .82), (806, .40, .60), (1238, .70, .56), (1331, .42, .46), (1544, .26, .36),
                           (2361, .40, .27), (2487, .24, .22), (3806, .22, .13), (5530, .12, .07), (7480, .06, .04)):
        hz *= scale*d.random(.994, 1.006)
        parts += [(hz, gain, life), (hz*(1+d.random(.0016, .0034)), gain*d.random(.4, .7), life*.93)]
    return parts


def bottle_ring(scale, touch):
    x = d.zero(2.7)
    d.add(x, body(2.65, steel(scale), touch), .008, .55)
    d.add(x, scrape(.03, 900, 7000, .0018), .008, .4)
    # The valve and the loose cap on it, and the foot on the boards.
    d.add(x, body(.1, [(2920, 1., .012), (4710, .7, .008), (6800, .4, .005)], .0002), .019, .16)
    d.add(x, body(.2, [(88, 1., .05), (133, .7, .04), (240, .4, .024)], .003), .009, .6)
    d.add(x, body(.2, [(88, 1., .04), (133, .7, .03)], .003), .118, .13)
    return shed_air(x, .22)


def bottle_full():
    """Two thousand pounds to the square inch press on the wall. The blow goes into the floor."""
    x = d.zero(.72)
    d.add(x, body(.4, [(268, 1., .036), (431, .75, .030), (702, .42, .021), (1190, .2, .012), (1830, .08, .008)], .0009), .008, .9)
    d.add(x, body(.4, [(74, .6, .06), (112, .9, .05), (171, .8, .038)], .003), .009, 1.)
    d.add(x, scrape(.04, 250, 2400, .005), .008, .42)
    d.add(x, body(.2, [(74, 1., .05), (171, .5, .03)], .003), .093, .16)
    return shed_air(x, .26)


def bottle_lift():
    x = d.zero(1.5)
    t = d.ticks(1.4)
    # Sleeve and coat against painted steel.
    cloth = d.noise(t, 350, 2600)*d.contour(t, 30, .1, 1.)+.4*d.noise(t, 2600, 6500)*d.contour(t, 44, 0., 1.)
    x[:len(t)] += .05*cloth*d.shape(t, [0, .08, .3, .5, .7, .95, 1.25, 1.4], [0, .8, .35, .3, 1., .55, .3, 0])
    # It is tipped, turns on its rim over the boards and comes free.
    roll = d.ticks(.42)
    grit = d.norm(d.band(d.impact(len(roll), 900, 3.)*d.contour(roll, 34, .1, 1.), 70, 1500))
    d.add(x, (grit+.4*d.noise(roll, 90, 420))*d.ramp(roll, .07, .1), .20, .085)
    short = [(268, 1., .03), (431, .6, .024), (702, .35, .017), (1190, .2, .01)]
    d.add(x, body(.2, short, .001), .21, .34)
    d.add(x, body(.3, [(82, 1., .05), (126, .7, .04), (210, .4, .026)], .003), .625, .6)
    d.add(x, body(.2, short, .0009), .632, .3)
    # Neighbour touched in passing: the next bottle answers, very low.
    d.add(x, body(.8, [(hz, g, life*.4) for hz, g, life in steel(1.)], .0003), .64, .05)
    d.add(x, body(.1, [(2920, 1., .012), (4710, .7, .008)], .0002), .71, .09)
    d.add(x, body(.1, [(2920, 1., .012), (4710, .7, .008)], .0002), .93, .06)
    # The weight comes to rest against a chest.
    d.add(x, body(.2, [(93, 1., .035), (150, .5, .025)], .006), .98, .4)
    return shed_air(x, .24)


def bottle_down():
    """The rim of the foot first, then the whole of it. Out in the lot the water takes the rest."""
    x = d.zero(.95)
    short = [(268, 1., .03), (431, .6, .024), (702, .35, .017), (1190, .2, .01)]
    for at, gain in ((.03, .45), (.145, 1.), (.215, .22)):
        d.add(x, body(.3, [(82, 1., .05), (126, .7, .04), (210, .4, .026)], .003), at, .8*gain)
        d.add(x, body(.2, short, .0009), at+.004, .5*gain)
        d.add(x, scrape(.05, 300, 2600, .004), at, .2*gain)
    d.add(x, body(.1, [(2920, 1., .012), (4710, .7, .008)], .0002), .16, .07)
    # The sleeve lets go of it.
    t = d.ticks(.4)
    d.add(x, d.noise(t, 350, 2600)*d.ramp(t, .08, .25), .30, .03)
    return shed_air(x, .2)


def friction(t, pitch, modes, force):
    """Stick and slip: every release strikes the wood it sits in."""
    phase = np.cumsum(pitch)/d.SR
    slip = np.maximum(0, np.diff(np.floor(phase+.12*d.contour(t, 80, -1., 1.)), prepend=0))*force
    slip *= d.contour(t, 55, .25, 1.)
    return d.norm(sum(g*d.ring(slip, hz, life) for hz, g, life in modes))


PLANKS = [(71, .45, .04), (124, .75, .04), (187, .7, .034), (296, .5, .025), (468, .35, .017), (760, .2, .011)]
IRON = [(980, 1., .02), (1730, .8, .016), (2890, .6, .011), (4600, .4, .007)]


def shed_door():
    x = d.zero(1.36)
    rattle(x, .01, 4, .034, IRON, .33, .0003)
    d.add(x, body(.3, PLANKS, .0022), .035, .42)
    t = d.ticks(.78)
    # Swollen boards drag over the sill, the strap hinge speaks between.
    drag = d.norm(d.band(d.impact(len(t), 1300, 3.)*d.contour(t, 36, .05, 1.), 120, 2400))
    d.add(x, drag*d.ramp(t, .05, .45), .05, .10)
    pull = d.shape(t, [0, .12, .3, .45, .62, .78], [0, 1., .45, .9, .5, 0])
    rate = d.shape(t, [0, .15, .35, .5, .78], [70, 128, 96, 150, 60])*d.contour(t, 20, .85, 1.15)
    creak = friction(t, rate, ((236, .8, .013), (412, 1., .011), (655, .7, .008), (1180, .5, .005), (2050, .25, .003)), pull)
    d.add(x, creak*pull, .06, .11)
    d.add(x, body(.4, PLANKS, .0028), .822, 1.)
    d.add(x, scrape(.05, 200, 2200, .008), .822, .34)
    rattle(x, .838, 4, .041, IRON, .24, .0003)
    d.add(x, body(.3, PLANKS, .003), .934, .2)
    return outdoors(x, .16)


# Truck and south door. ------------------------------------------------------------

SKIN = [(63, .45, .05), (97, .6, .05), (151, .8, .045), (229, .6, .036), (344, .5, .028), (520, .36, .02), (811, .25, .014), (1290, .16, .01)]
LATCH = [(730, .8, .012), (1270, 1., .011), (2140, .7, .008), (3400, .5, .005), (5600, .3, .003)]


def truck_door():
    x = d.zero(2.3)
    d.add(x, body(.1, LATCH, .0003), .008, .45)
    d.add(x, body(.1, LATCH, .0002), .069, .85)
    d.add(x, body(.3, SKIN, .0016), .072, .5)
    # The rubber was stuck with rain.
    t = d.ticks(.16)
    d.add(x, d.noise(t, 350, 2800)*d.ramp(t, .02, .1), .078, .045)
    t = d.ticks(.62)
    pull = d.shape(t, [0, .1, .3, .42, .62], [0, .8, .35, 1., 0])
    rate = d.shape(t, [0, .2, .4, .62], [92, 141, 118, 70])
    groan = friction(t, rate, ((198, 1., .013), (367, .9, .01), (742, .6, .007), (1420, .35, .004)), pull)
    d.add(x, groan*pull, .13, .085)
    d.add(x, body(.1, SKIN[2:], .0008), .70, .25)
    # In, on a tired bench seat.
    s = d.ticks(.4)
    d.add(x, d.noise(s, 140, 1300)*d.contour(s, 25, .1, 1.)*d.ramp(s, .1, .2), .82, .04)
    for at, hz in ((.93, 212.), (1.02, 263.)):
        d.add(x, body(.25, [(hz, 1., .05), (hz*2.7, .4, .03)], .002), at, .07)
    # A heavy door of 1980 does not close quietly. The glass is down in its slot.
    d.add(x, body(.6, SKIN, .0026), 1.452, 1.8)
    d.add(x, body(.1, LATCH, .0003), 1.449, .8)
    d.add(x, body(.1, LATCH, .0002), 1.474, .55)
    d.add(x, scrape(.08, 150, 2600, .013), 1.452, .6)
    rattle(x, 1.47, 6, .028, sheet(610, 5200, 14, .015, .5), .22)
    return outdoors(x, .15)


def truck_locked():
    x = d.zero(.74)
    for at, gain in ((.01, .8), (.262, 1.)):
        # The flap comes up and moves nothing.
        d.add(x, body(.1, LATCH, .0003), at, .4*gain)
        d.add(x, body(.1, LATCH, .0002), at+.047, .8*gain)
        d.add(x, body(.25, SKIN[1:], .0015), at+.049, .6*gain)
        d.add(x, body(.1, LATCH, .00025), at+.134, .55*gain)
        d.add(x, body(.2, SKIN[2:], .0009), at+.135, .28*gain)
    return outdoors(x, .15)


DOOR = [(58, .28, .05), (89, .5, .05), (138, .75, .045), (217, .8, .038), (335, .5, .028), (549, .35, .019), (930, .2, .012)]
BRASS = [(890, .8, .014), (1460, 1., .012), (2330, .7, .009), (3720, .5, .006), (5900, .25, .004)]


def door_out():
    x = d.zero(1.95)
    d.add(x, body(.1, BRASS, .0003), .008, .4)
    d.add(x, body(.1, BRASS, .0002), .091, .85)
    d.add(x, body(.3, DOOR, .002), .097, .4)
    t = d.ticks(.2)
    d.add(x, d.noise(t, 250, 2300)*d.ramp(t, .03, .13), .1, .05)
    # Along the hall behind it, a room that is dry and has a clock in it.
    t = d.ticks(1.1)
    d.add(x, d.noise(t, 70, 480)*d.ramp(t, .25, .4), .15, .014)
    pull = d.shape(t, [0, .15, .4, .62, 1.1], [0, .7, .3, .6, 0])
    rate = d.shape(t, [0, .3, .7, 1.1], [58, 84, 75, 40])
    groan = friction(t, rate, ((174, 1., .014), (318, .8, .011), (597, .6, .008), (1105, .3, .005)), pull)
    d.add(x, groan*pull, .16, .045)
    d.add(x, body(.6, DOOR, .003), 1.27, 1.2)
    d.add(x, body(.1, BRASS, .0002), 1.283, .7)
    d.add(x, scrape(.06, 150, 1900, .01), 1.27, .4)
    return space(outdoors(x, .1), .45, .13, [(90, -4), (250, 0), (900, -3), (3000, -14), (12000, -36)], .011)


BOLT = [(640, 1., .02), (1105, .9, .017), (1960, .6, .012), (3300, .4, .008), (5100, .2, .005)]


def door_bolted():
    """The handle turns freely. The door gives two millimetres and stops."""
    x = d.zero(1.02)
    d.add(x, body(.1, BRASS, .0003), .008, .4)
    d.add(x, body(.1, BRASS, .0002), .079, .75)
    for at, gain in ((.146, 1.), (.405, .8)):
        d.add(x, body(.5, DOOR, .0022), at, 1.1*gain)
        d.add(x, body(.15, BOLT, .0004), at+.003, .7*gain)
        d.add(x, scrape(.04, 200, 2200, .006), at, .35*gain)
        d.add(x, body(.15, BOLT, .0004), at+.052, .26*gain)
        d.add(x, body(.3, DOOR, .0025), at+.055, .3*gain)
    d.add(x, body(.1, BRASS, .0003), .668, .5)
    return outdoors(x, .14)


def bolt():
    """From outside, through the door: iron runs back in its keeps and stops."""
    x = d.zero(.92)
    d.add(x, body(.15, BOLT, .0004), .01, .5)
    t = d.ticks(.27)
    run = d.impact(len(t), 420, 2.)*d.contour(t, 30, .2, 1.)
    slide = sum(g*d.ring(run, hz, life) for hz, g, life in BOLT)
    d.add(x, d.norm(slide)*d.ramp(t, .05, .03), .05, .16)
    d.add(x, body(.3, BOLT, .0004), .318, 1.5)
    d.add(x, body(.5, DOOR, .0024), .319, 1.35)
    d.add(x, body(.15, BOLT, .0004), .371, .35)
    x = tint(x, [(40, 0), (400, 0), (1000, -3), (2200, -8), (4500, -17), (12000, -36)])
    return outdoors(x, .14)


# The room behind the glass. ---------------------------------------------------------

# An old single pane in a wooden sash, and the rain on it.
PANE = [(60, -6), (150, -2), (400, 0), (900, -3), (1400, -7), (2400, -14), (4500, -24), (8000, -36), (12000, -48)]


def desk_ring():
    """The beige set of tools/audio/equipment.py, as it reaches the yard."""
    bell = np.concatenate([equipment.telephone(False), d.zero(.55)])
    x = space(bell, .5, .5, [(100, -8), (300, 0), (1500, -1), (4000, -8), (12000, -24)], .006)
    return outdoors(tint(x, PANE), .14)


def chair_turn():
    """The seat goes round by itself, slower and slower. Nobody has touched it."""
    t = d.ticks(4.4)
    x = np.zeros_like(t)
    # The dry place in the bushing comes round once a turn. The turns get longer.
    turns = ((.10, .34, 1.), (.72, .40, .86), (1.49, .50, .7), (2.48, .66, .52), (3.62, .5, .27))
    modes = ((178, .6, .016), (291, 1., .013), (463, .8, .009), (781, .5, .006), (1460, .25, .003))
    for i, (at, length, gain) in enumerate(turns):
        u = d.ticks(length)
        pace = 150*.80**i
        rate = d.shape(u/length, [0, .3, .6, 1.], [pace*.7, pace*1.1, pace, pace*.55])*d.contour(u, 24, .88, 1.12)
        load = np.sin(np.pi*np.clip(u/length, 0, 1))**1.3
        d.add(x, friction(u, rate, modes, load)*load, at, gain)
        # A caster gives a little under the shifting weight.
        d.add(x, body(.1, [(171, 1., .012), (378, .8, .01), (619, .6, .007)], .0008), at+length*.8, .8*gain)
    x += .05*d.noise(t, 150, 700)*d.shape(t, [0, .1, 2.5, 4.2, 4.4], [0, 1., .5, 0, 0])
    x = space(x, .4, .5, [(100, -8), (300, 0), (1500, -2), (4000, -10), (12000, -26)], .006)
    return tint(x, PANE)


# Legs in the flood. -----------------------------------------------------------------

def wade(which):
    """One leg goes forward through water up to the knee and finds the ground."""
    lead = d.random(.15, .21)
    x = d.zero(1.16)
    t = d.ticks(1.1)
    # A heap of water piles up before the shin and falls back behind it.
    heap = d.shape(t, [0, lead*.5, lead, lead+.10, lead+.3, lead+.62, 1.1], [0, .45, 1., .62, .30, .09, 0])
    mass = d.noise(t, 70, 340)*.95+d.noise(t, 220, 900)*.60
    skin = d.noise(t, 700, 2600)*.36*d.contour(t, 48, .2, 1.)+.13*d.noise(t, 2200, 7000)*d.contour(t, 80, 0., 1.)
    x[:len(t)] += d.random(.13, .19)*(mass*d.contour(t, 19, .55, 1.)+skin)*heap
    # The hole closes and takes air down with it. Big pockets first.
    for _ in range(d.rng.integers(80, 150)):
        late = d.random()**1.3
        hz = d.random(230, 480)*(1+5.5*d.random()**1.4)*(1+.7*late)
        d.add(x, bubble(hz, d.random(.1, .7)), lead*.55+.62*late, (.03+.30*d.random()**3)*(420/(hz+200))**.4*(1-.5*late))
    # The boot meets asphalt. Water swallows everything but the weight.
    foot = lead+d.random(.05, .09)
    d.add(x, body(.25, [(61, .7, .045), (94, .8, .04), (147, .5, .025)], .005), foot, .26)
    d.add(x, body(.12, [(230, 1., .014), (410, .5, .01)], .002), foot+.012, .10)
    # Drops run off the trouser leg.
    for _ in range(d.rng.integers(7, 13)):
        at = lead+.28+.48*d.random()
        d.add(x, scrape(.01, 1500, 7000, .001), at, d.random(.03, .10))
        d.add(x, bubble(d.random(1300, 3600), .4), at+.009, d.random(.05, .17))
    return outdoors(x, .13)


# Cider Bridge, two kilometres off. -----------------------------------------------------

def far(x, cut, fade, echo=.8, valley=2.4):
    """Air takes the top, hills and river give back the rest, and the wind lets some
    of it through at a time."""
    top = [(50, 0), (cut*.6, 0), (cut, -5), (cut*1.8, -20), (cut*3.4, -46), (12000, -90)]
    x = space(tint(x, top), valley, echo, [(80, -3), (250, 0), (700, -2), (1500, -10), (12000, -50)], .06)
    # Two slower paths over the water.
    y = x.copy()
    d.add(y, x, .31, .20)
    d.add(y, x, .74, .12)
    t = np.arange(len(x))/d.SR
    low = d.band(y, 0, 600)
    return (low*d.contour(t, 1.1, .62, 1.)+(y-low)*d.contour(t, 1.7, .35, 1.))*fade(t)


def far_bell():
    """The bell of tools/audio/mix.py strokes(), on the same beat of .382 s."""
    x = d.zero(11.5)
    for i in range(22):
        start = .3+.382*i
        s = d.ticks(1.08)
        d.add(x, field.crossing_bell(s, (i % 8)*.57), start, d.random(1.86, 2.24))
        d.add(x, field.tap(s, 252, .029, .52), start+.079, .325)
    # It has rung for a while when the wind first brings it.
    return far(x, 1250, lambda t: d.shape(t, [0, 1.6, 4., 7.6, 9.4, 11.4], [.10, .75, 1., .85, .38, 0]), .3, 1.6)


def far_siren():
    """The two rotors of tools/audio/mix.py alarm(), 1 to 1.24. A real one is heavy
    and takes seconds to gather speed, so the curve is the same and the time longer."""
    x = d.zero(12.2)
    slow = 4.1
    t = d.ticks(1.01*slow)
    for at in (.25, 5.05):
        f = d.shape(t/slow, [0., .23, .68, 1.01], [368, 512, 532, 448])
        # The rotor has mass: no corner in its speed.
        soft = np.hanning(round(.7*d.SR))
        f = np.convolve(np.pad(f, len(soft)//2, mode="edge"), soft/soft.sum(), "same")[len(soft)//2:][:len(t)]
        f *= d.contour(t, 5., .998, 1.002)
        horn = d.wave(t, f)+.43*d.wave(t, 2*f)+.19*d.wave(t, 3*f)+.8*d.wave(t, f*1.24)+.27*d.wave(t, 2.48*f)
        d.add(x, horn*d.ramp(t, .9, 1.5)**1.4, at)
    return far(x, 1050, lambda t: d.shape(t, [0, .5, 9.6, 12.2], [.6, 1., .9, 0]), .7)


def far_crash():
    """Four hundred feet of timber and steel sit down in the river. It has no start."""
    t = d.ticks(11.)
    x = np.zeros_like(t)
    weight = d.shape(t, [0, .7, 1.7, 2.6, 4.2, 6.5, 9., 11.], [0, .22, 1., .85, .55, .24, .07, 0])
    x += (.8*d.noise(t, 38, 130)+.75*d.noise(t, 100, 330)+.26*d.noise(t, 300, 900))*weight*d.contour(t, 5., .45, 1.)
    # Spans follow one another. Each blow is blurred by its own way over the valley.
    for at, gain in ((1.15, .55), (1.62, .9), (1.98, .6), (2.55, 1.), (3.05, .5), (3.9, .62), (4.5, .3), (5.6, .28)):
        s = d.ticks(1.9)
        blow = d.noise(s, 45, 210)+.6*d.noise(s, 160, 620)
        d.add(x, blow*np.exp(-s/.42)*d.ramp(s, .11, .6), at+d.random(-.05, .05), .95*gain)
    # Girders are bent, which is a groan and not a clang.
    for at, length, hz, gain in ((.9, 1.5, 131., .34), (2.2, 2.1, 97., .42), (3.7, 1.8, 163., .24)):
        s = d.ticks(length)
        rate = hz*d.shape(s/length, [0, .3, .7, 1.], [.86, 1.05, .93, .72])*d.contour(s, 9, .95, 1.05)
        pull = np.sin(np.pi*s/length)**1.5
        d.add(x, friction(s, rate/3, ((hz, 1., .05), (hz*1.83, .8, .04), (hz*3.1, .6, .03), (hz*4.7, .3, .02)), pull)*pull, at, gain)
    # Then the river closes over it.
    wash = d.noise(t, 160, 1100)*d.shape(t, [0, 2.4, 4.3, 6., 9.5, 11.], [0, .1, .42, .32, .06, 0])
    x += wash*d.contour(t, 3., .6, 1.)
    return far(x, 620, lambda u: d.shape(u, [0, .2, 9.5, 11.], [0, 1., .8, 0]), .7)


# ------------------------------------------------------------------------------------

# name: (builder, level in dB, how it was made)
LOOPS = {
    "rain": (rain, -20., "Shaped noise for the whole yard, 1,300 fine and 42 heavy drops a second, each a slap and a closing air bubble"),
    "eaves": (eaves, -23.5, "Six drip points in their own time over a runnel of bubbles and a pipe that gulps, one wall behind"),
    "shed_roof": (shed_roof, -20., "1,500 drops a second on 120 spots of a corrugated sheet, 34 plate modes each, heard from the shed under it"),
    "box_ring": (box_ring, -20.5, "Two brass gongs on 20 Hz, 2 s on and 4 s off, twice, inside a small cabin and through its pane"),
}
SHOTS = {
    "box_ring_near": (box_ring_near, -18.5, "The same two gongs for one ring of 2 s, heard with the door open"),
    "box_door": (box_door, -21., "Modes of a hollow aluminium leaf and its pane, a dry hinge, the flood pushed aside, the stop after .7 s"),
    "box_lift": (box_lift, -22., "Handset out of a steel hook, the hook spring and switch, links of the armoured cord"),
    "box_tone": (box_tone, -26., "350 and 440 Hz with mains hum and crackle through an earpiece, sagging"),
    "box_hang": (box_hang, -21.5, "Handset into the hook, hook to its stop, the cord swinging back against the case"),
    "coin_flap": (coin_flap, -23., "Modes of a small steel flap, pushed in and clapping shut in shrinking bounces"),
    "truck_key": (truck_key, -21.5, "Key and brass tag down a sheet chute, seven bounces in a steel cup"),
    "pipe_knock_1": (lambda: pipe_knock(1), -22., "The modes of field.py downspout, its air column and the clapboard, struck at .31 of the length"),
    "pipe_knock_2": (lambda: pipe_knock(2), -22.5, "The same pipe struck at .43, with three bounces"),
    "pipe_knock_3": (lambda: pipe_knock(3), -23., "The same pipe struck at .24, two slower blows"),
    "pipe_clip": (pipe_clip, -21.5, "The pipe rubbed along the wall, a spring clip, then its modes damped to a fifth"),
    "bottle_full": (bottle_full, -21., "Three heavily damped shell modes and the floor boards"),
    "bottle_ring_1": (lambda: bottle_ring(1., .00022), -21., "Shell modes of an empty steel cylinder of 17 by 84 cm in split pairs"),
    "bottle_ring_3": (lambda: bottle_ring(1.043, .00028), -21.5, "The same cylinder with a slightly thicker wall, 4 % higher"),
    "bottle_lift": (bottle_lift, -23.5, "Coat on steel, the foot rolling over boards, weight taken off the floor"),
    "bottle_down": (bottle_down, -23., "The rim of the foot, then its whole weight, a sleeve that lets go"),
    "shed_door": (shed_door, -21.5, "Wet planks dragging, stick and slip in a strap hinge, the stop after .8 s"),
    "truck_door": (truck_door, -20., "Latch, stuck rubber, hinge, bench seat, then sheet-metal modes of the slam at 1.45 s"),
    "truck_locked": (truck_locked, -22.5, "The outside handle lifted twice, the door skin answering"),
    "door_out": (door_out, -21., "Knob, seal, two slow hinges, the closing of a heavy wooden door"),
    "door_bolted": (door_bolted, -20.5, "Knob, then the door leaf twice against a loose iron bolt"),
    "bolt": (bolt, -21.5, "Iron running back in its keeps, filtered by the door between"),
    "desk_ring": (desk_ring, -24.5, "equipment.py telephone, the room round it and a single pane between"),
    **{f"wade_{i}": ((lambda i=i: wade(i)), -22., "Water piled up by a shin, about a hundred bubbles as it closes, the foot under water, drops off the leg")
       for i in range(1, 6)},
    "chair_turn": (chair_turn, -31., "Stick and slip in a dry bushing, five turns that get longer, behind the pane"),
    "far_bell": (far_bell, -25.5, "The crossing bell of the scene bus_river, 22 strokes at .382 s, over 2 km of river"),
    "far_siren": (far_siren, -25., "The two rotors of the scene bus_river, twice, at a quarter of the speed, over 2 km of river"),
    "far_crash": (far_crash, -22.5, "Eight blurred falls, bending girders, then water, over 2 km of river"),
}
SOUNDS = {**LOOPS, **SHOTS}


def render(name):
    build, level, _ = SOUNDS[name]
    d.seed("yard "+name)
    x = build()
    out = .6 if name.startswith("far_") else .3 if name.startswith("bottle_ring") else .06
    return finish(x, level, -4. if name in LOOPS else -2.5, name in LOOPS, out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("only", nargs="*", help="Names")
    parser.add_argument("--to", type=Path, default=FOLDER)
    opts = parser.parse_args()
    unknown = set(opts.only)-SOUNDS.keys()
    if unknown:
        parser.error("no sound called "+", ".join(sorted(unknown)))
    register = opts.to/"register.json"
    takes = json.loads(register.read_text(encoding="utf-8")) if register.exists() else {}
    for name, (_, _, how) in SOUNDS.items():
        if opts.only and name not in opts.only:
            continue
        x = render(name)
        path = opts.to/f"{name}.ogg"
        d.write(path, x)
        takes[name] = {"place": "yard", "loop": name in LOOPS, "frames": len(x), "how": how, "source": HERE,
                       "licence": LICENCE, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        print(f"{name:15s} {len(x)/d.SR:6.2f}s  heard {20*np.log10(loud(x)):6.1f}  peak {20*np.log10(abs(x).max()):6.1f} dB", flush=True)
    takes = {name: takes[name] for name in SOUNDS if name in takes}
    register.write_text(json.dumps(takes, indent=1)+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()
