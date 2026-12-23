"""Everything that is heard at the Pine Rest: made from nothing, beside the station's own recipes.

~/.venv-kit/bin/python tools/town/motel_out/sounds.py [ID ...]     makes all, or only these, then checks
    --check           only measures what lies there and compares it with place.gd
    --pictures DIR    also writes spectrograms, 0 to 12 kHz upwards, one pixel for 5 ms

Writes game/sound/town/motel/<id>.ogg and register.json. The first line under
each function is its line in the register. Loops are built on a circle, so they
have no seam. Nobody has listened to any of this: it was judged by numbers and
by spectrograms.
"""
from __future__ import annotations

import os
os.environ.setdefault("OPENBLAS_NUM_THREADS", "2")

import argparse
import json
import re
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/audio"))

import dsp as d
import equipment
import field
import line_county
import town
from wire import around

OUT = d.RES/"town/motel"
PLACE = ROOT/"game/town/motel"

# What rings when it is touched: hertz, seconds until a third is left, share.
CYLINDER = ((418, .10, .8), (1093, .16, 1.), (1127, .13, .6), (1874, .085, .55), (2910, .05, .35), (4210, .03, .2))
GRATING = ((287, .05, .8), (612, .055, 1.), (1174, .05, .8), (1733, .04, .6), (2651, .028, .4), (3890, .018, .25))
BOARD = ((139, .060, 1.), (228, .050, .8), (384, .034, .6), (617, .022, .42), (1010, .012, .25))
KEY = ((3120, .060, 1.), (4310, .045, .7), (5870, .032, .5), (7440, .02, .3))
LOCK = ((690, .014, .8), (1460, .012, 1.), (2380, .009, .7), (3720, .006, .4))
DOOR = ((88, .055, 1.), (147, .045, .7), (236, .03, .45), (410, .018, .2))
WRENCH = ((1290, .05, .7), (2210, .06, 1.), (3460, .04, .6), (5030, .022, .3))
STAIR = ((174, .42, .5), (263, .50, 1.), (391, .44, .8), (668, .34, .55), (1042, .24, .32), (1610, .15, .16))
CHINA = ((2140, .022, 1.), (3390, .016, .6), (5180, .010, .35))


# Tools. ----------------------------------------------------------------------

def strike(x, at, gain, parts, skin=(700, 5000, .003, .5), soft=.0007, lean=.015):
    """One contact. Soft is how long the push takes: skin and wool are slow."""
    t = d.ticks(min(3., 6.5*max(p[1] for p in parts)))
    y = np.zeros_like(t)
    for hz, decay, share in parts:
        y += share*d.wave(t, hz*d.random(1-lean, 1+lean))*np.exp(-t/(decay*d.random(.85, 1.15)))
    lo, hi, fall, share = skin
    y += share*d.noise(t, lo, hi)*np.exp(-t/fall)
    return d.add(x, y*d.ramp(t, soft, .02), at, gain)


def rub(x, at, seconds, gain, lo, hi, rough=45., rise=.3):
    """Something is drawn along something else. It never moves evenly."""
    t = d.ticks(seconds)
    y = d.noise(t, lo, hi)*d.contour(t, rough, .05, 1.)**1.5*d.ramp(t, seconds*rise, seconds*(1-rise)*.9)
    return d.add(x, y, at, gain)


def grip(x, at, seconds, gain, rate, parts):
    """Stick and slip: it holds, lets go with a jerk, holds again."""
    now = 0.
    while now < seconds:
        u = now/seconds
        push = np.sin(np.pi*u)**.7
        strike(x, at+now, gain*push*d.random(.25, 1.), parts, (900, 4200, .0014, .25), .0004, .03)
        now += d.random(.6, 1.5)/(rate[0]+(rate[1]-rate[0])*np.sin(np.pi*u))
    return x


def drops(x, at, spread, count, gain, lo, hi):
    """Bubbles that close under water, each with a pitch that climbs."""
    for _ in range(count):
        t = d.ticks(d.random(.03, .09)*(700./max(lo, 200.))**.4)
        hz = lo*(hi/lo)**d.random()
        y = d.wave(t, hz*(1+d.random(2., 9.)*t))*np.exp(-t*d.random(45, 110))*d.ramp(t, .0015, .012)
        d.add(x, y, at+spread*d.random(), gain*d.random(.2, 1.)*(lo/hz)**.3)
    return x


def link(x, at, gain):
    """One steel link of a chain against the next."""
    parts = tuple((d.random(1500, 6200), d.random(.008, .024), d.random(.3, 1.)) for _ in range(4))
    return strike(x, at, gain, parts, (1800, 8000, .0012, .4), .0003)


def above(x, hi):
    """Heard through the floor of the gallery: only the body of it comes down."""
    return d.band(d.band(x, 60, hi), 0, hi*1.5)


def rings(seconds):
    return round(seconds*d.SR)


def air(n, lo, hi, order=2):
    """Noise on a circle: its last sample stands beside its first."""
    f = np.fft.rfftfreq(n, 1/d.SR)
    f[0] = 1e-3
    shape = 1/np.sqrt((1+(lo/f)**(2*order))*(1+(f/hi)**(2*order)))
    return d.norm(np.fft.irfft(np.fft.rfft(d.rng.standard_normal(n))*shape, n))


def tide(n, speed, lo=0., hi=1.):
    """Slow uneven change on the same circle."""
    count = max(3, round(n/d.SR*speed))
    knots = d.random(lo, hi, count)
    x = np.arange(n)*count/n
    i = x.astype(int)
    f = x-i
    return knots[i % count]+f*f*(3-2*f)*(knots[(i+1) % count]-knots[i % count])


def tone(n, hz, phase=0., sway=None):
    """A tone that fits a whole number of times into the circle."""
    turns = round(hz*n/d.SR)
    angle = d.TAU*turns*np.arange(n)/n+phase
    return np.sin(angle if sway is None else angle+sway*turns/n*d.SR)


def patter(n, rate, power, lo, hi, life):
    """Rain as single hits. The splash is short noise, never the same."""
    x = np.zeros(n)
    kinds = 8
    for _ in range(kinds):
        t = d.ticks(life*7)
        hit = d.noise(t, lo*d.random(.8, 1.25), hi*d.random(.8, 1.2))*np.exp(-t/(life*d.random(.7, 1.4)))*d.ramp(t, .0006, .004)
        hits = d.impact(n, rate/kinds, power)
        x += np.fft.irfft(np.fft.rfft(hits)*np.fft.rfft(hit, n), n)
    return d.norm(x)


def sheet(n, rate, parts, power=2.5):
    """Drops on sheet metal, every mode with its own life, on the circle."""
    hits = np.fft.rfft(d.impact(n, rate, power))
    x = np.zeros(n)
    for hz, decay, share in parts:
        t = d.ticks(decay*9)
        x += share*d.norm(np.fft.irfft(hits*np.fft.rfft(np.sin(d.TAU*hz*t)*np.exp(-t/decay), n), n))
    return d.norm(x)


# Loops. ----------------------------------------------------------------------

def rain():
    """Dense hits on wet asphalt, a wide hiss off the river and three loose sheets of tin, the wind moving slowly between them."""
    n = rings(26)
    gust = tide(n, .28, .62, 1.12)
    x = .50*air(n, 320, 2600, 1)*gust+.22*air(n, 1800, 6800)*tide(n, .5, .6, 1.1)
    x += .55*patter(n, 1500, 1.8, 900, 6200, .0021)*tide(n, .7, .65, 1.1)
    x += .24*patter(n, 120, 2.6, 420, 3000, .0052)*tide(n, .9, .4, 1.1)
    for _ in range(3):
        lean = d.random(.8, 1.25)
        tin = sheet(n, 42, tuple((hz*lean, life, share) for hz, life, share in ((307, .034, 1.), (521, .028, .8), (894, .018, .6), (1510, .010, .35))))
        x += .10*np.tanh(tin*.4)/.4*tide(n, .3, .1, 1.)
    x += .20*air(n, 60, 260)*tide(n, .3, .4, 1.)
    return x


def river():
    """Low noise that swells slowly, eddies behind the steel legs of the walkway and bubbles which close late."""
    n = rings(31)
    x = 1.*air(n, 42, 170)*tide(n, .22, .45, 1.15)
    x += .52*air(n, 150, 520)*tide(n, .55, .35, 1.1)
    x += .15*air(n, 500, 1900)*tide(n, .9, .3, 1.1)
    # The water piles up at a leg and lets go again.
    for _ in range(30):
        t = d.ticks(d.random(.9, 2.6))
        surge = d.noise(t, 110, 430)+.35*d.noise(t, 400, 1300)*d.contour(t, 9., .1, 1.)
        around(x, surge*d.ramp(t, t[-1]*.35, t[-1]*.6), d.random(0., 31.), d.random(.12, .5))
    for _ in range(85):
        y = drops(d.zero(.7), 0., .42, d.rng.integers(2, 7), .5, 150, 620)
        around(x, y, d.random(0., 31.), d.random(.15, .7))
    # Something thin of steel shivers in the current.
    x += .035*air(n, 176, 181, 3)*tide(n, .5, 0., 1.)
    return x


def fir_hum():
    """Mains tone of 120 Hz with its overtones, and noise that is let through for a moment twice in every cycle, like arcing behind dirty glass."""
    n = rings(16)
    load = tide(n, .7, .72, 1.06)
    x = .20*tone(n, 60)+.72*tone(n, 120)+.42*tone(n, 240, .4)+.30*tone(n, 360, 1.3)+.19*tone(n, 480, 2.)
    x += .13*tone(n, 600, .3)+.10*tone(n, 840, 1.9)+.06*tone(n, 1080, .8)
    gate = np.maximum(tone(n, 120, .7), 0.)**9
    dirt = air(n, 1300, 5200)*gate*(.35+.65*tide(n, 17., 0., 1.)**2)
    crackle = patter(n, 26, 4., 1800, 7000, .0016)*(.3+gate)*tide(n, 1.1, 0., 1.)**2
    return x*load+.95*dirt*tide(n, .9, .35, 1.15)+.16*crackle+.09*air(n, 90, 400)


def ice_machine():
    """A piston compressor at 29 turns a second with every other stroke weaker, a fan with a bent blade, a loose grille and a slow drip."""
    n = rings(22)
    drag = np.sin(d.TAU*3*np.arange(n)/n)*.011+np.sin(d.TAU*8*np.arange(n)/n+1.)*.004
    x = np.zeros(n)
    for k, share in ((1, .55), (2, 1.), (3, .30), (4, .46), (5, .16), (6, .24), (8, .13), (10, .07)):
        x += share*tone(n, 29*k, .7*k, drag)
    limp = .74+.26*tone(n, 14.5, 0., drag)
    x *= limp*tide(n, .5, .85, 1.08)
    beat = np.maximum(tone(n, 29, .4, drag), 0.)**14
    x += .55*air(n, 170, 900)*(.35+.65*beat)
    x += .34*air(n, 260, 2100)*(.75+.25*tone(n, 11.5))
    x += .30*sheet(n, 58, ((742, .011, 1.), (1260, .008, .7), (2310, .005, .4)), 1.5)*beat**.5*tide(n, .8, .0, 1.)**2
    for _ in range(9):
        around(x, drops(strike(d.zero(.3), .004, .4, ((530, .02, 1.), (910, .013, .5)), (700, 4000, .002, .5)), .012, .05, 2, .8, 700, 1500), d.random(0., 22.), d.random(.3, .6))
    return x


def old_hiss():
    """Thin noise between 2 and 8 kHz with a narrow whistle that wanders and a flutter where the washer gives."""
    n = rings(13)
    flutter = 1-.35*np.maximum(tone(n, 23), 0.)**3*tide(n, 1.6, 0., 1.)
    x = air(n, 2300, 7600)*tide(n, 2.2, .75, 1.08)*flutter
    x += .30*air(n, 3350, 3620, 3)*tide(n, 1.3, .1, 1.)
    return x+.18*air(n, 700, 2000)*tide(n, 3., .4, 1.)


def rain_door():
    """The rain from outside with a doorway around it, and in front of it single drops off the lintel into a puddle on concrete."""
    n = rings(19)
    x = .72*air(n, 210, 1500, 1)*tide(n, .4, .7, 1.1)+.42*patter(n, 1100, 1.7, 600, 4200, .0026)*tide(n, .8, .65, 1.1)
    x += .24*patter(n, 90, 2.4, 380, 2400, .006)
    # The room behind it answers at a few low places.
    x += .20*air(n, 88, 104, 2)+.15*air(n, 168, 190, 2)
    row = [(d.random(0., .5), d.random(.55, 1.05), d.random(.7, 1.3)) for _ in range(5)]
    for start, gap, size in row:
        at = start
        while at < 19.:
            y = strike(d.zero(.25), .002, .5, ((410/size, .008, .6),), (700, 5200, .0028, 1.))
            drops(y, .008, .03, 2, 1.1, 620/size, 1500/size)
            around(x, y, at, d.random(.45, .95))
            at += gap*d.random(.8, 1.25)
    return x


def phone_ring():
    """Two brass gongs struck in turn by a clapper at 20 Hz for two seconds, the coil and the case under them, then four seconds of nothing but the gongs dying away."""
    n = rings(6)
    x = np.zeros(n)
    cup, hit = d.ticks(1.3), d.ticks(.092)
    for i in range(80):
        high = i % 2
        at = .012+i*.025+d.random(-.0008, .0008)
        # The clapper needs three strokes until it swings fully.
        level = min(1., .34+.17*i)*d.random(.84, 1.)*(.86 if high else 1.)
        last = i > 77
        bell = equipment._cup(cup, (988, 1244)[high], .30 if last else .15, high)
        around(x, bell, at, .5*level)
        around(x, d.band(equipment._striker(hit, high), 150, 5200), at, .30*level)
        around(x, d.modes(hit, [137, 262, 418, 655], .016, .03)*d.ramp(hit, .002, .03), at+.004, .34*level)
    t = d.ticks(2.02)
    around(x, (d.wave(t, 20.)*.3+d.wave(t, 40.)+.5*d.wave(t, 120.))*.05*d.ramp(t, .03, .03), .005)
    return d.band(np.concatenate((x, x)), 90, 7200)[n:]


# The bottle. -----------------------------------------------------------------

def bottle_down():
    """Eight kilograms on iron grating: a falling thud of 68 Hz, the dull ring of a full cylinder, bars that answer, and the foot rim that rocks once."""
    x = d.zero(1.25)
    town.weight(x, .006, 1.5, 68., 21.)
    town.weight(x, .012, .6, 118., 30.)
    strike(x, .006, .42, CYLINDER, (500, 3600, .005, .8))
    strike(x, .008, .34, GRATING, (900, 5200, .003, .4))
    # It leans over, comes back and stands.
    for at, gain in ((.255, .46), (.352, .17)):
        town.weight(x, at, 1.1*gain, 82., 32.)
        strike(x, at, .40*gain, CYLINDER, (700, 4200, .004, .6))
        strike(x, at+.003, .42*gain, GRATING)
    return x


def bottle_up():
    """The foot rim grinds over a bar and is free, a short ring, a canvas strap that takes the weight."""
    x = d.zero(1.1)
    rub(x, .0, .20, .16, 500, 3300, 70., .5)
    grip(x, .02, .15, .10, (40, 90), GRATING)
    strike(x, .19, .30, CYLINDER, (800, 4200, .003, .5))
    strike(x, .20, .13, GRATING)
    rub(x, .24, .42, .13, 220, 1500, 30.)
    grip(x, .38, .22, .035, (25, 60), ((410, .010, 1.), (760, .007, .6)))
    return x


def bottle_touch():
    """The flat of a hand on a full cylinder: a dull pat that the skin damps at once."""
    x = d.zero(.6)
    town.weight(x, .004, .5, 108., 44.)
    strike(x, .004, .16, tuple((hz, life*.35, share) for hz, life, share in CYLINDER), (240, 1700, .012, 1.3), .003)
    return rub(x, .07, .26, .05, 400, 2600, 50.)


def bottle_ring():
    """Only the ring of the steel, begun so softly that no blow is heard."""
    x = d.zero(2.4)
    strike(x, .004, .5, tuple((hz, life*4.2, share) for hz, life, share in CYLINDER[1:5]), (900, 2600, .01, .03), .012, .004)
    return x


# The plank. ------------------------------------------------------------------

def plank_rock():
    """A board that tips: one hollow end and then the other, each with its own pitch, and loose grating that jumps under it."""
    x = d.zero(1.0)
    for at, gain, lean in ((.005, .72, 1.), (.142, 1., .86)):
        strike(x, at, .62*gain, tuple((hz*lean, life*1.25, share) for hz, life, share in BOARD), (300, 2600, .006, .7))
        town.weight(x, at, .42*gain, 96.*lean, 30.)
    at, gap, gain = .160, .058, .34
    while gain > .03:
        strike(x, at, gain*d.random(.6, 1.), GRATING, (1200, 7000, .002, .5), .0004, .05)
        at += gap*d.random(.75, 1.2)
        gap *= .93
        gain *= .74
    return x


def plank_creak():
    """Wet wood that sticks to a nail and lets go in jumps, slower towards the end."""
    x = d.zero(1.7)
    grip(x, .01, .95, .5, (14, 62), ((318, .016, 1.), (547, .012, .8), (1180, .006, .4)))
    grip(x, 1.12, .32, .22, (11, 34), ((282, .017, 1.), (501, .012, .7)))
    return x


def plank_lift():
    """A board drawn off a steel edge, a knock when its end comes free, and a little water that runs from it."""
    x = d.zero(1.35)
    rub(x, .0, .46, .34, 240, 2100, 38., .4)
    grip(x, .03, .38, .16, (18, 55), BOARD)
    strike(x, .44, .50, BOARD, (300, 2400, .006, .6))
    strike(x, .447, .13, GRATING)
    return drops(x, .56, .5, 9, .06, 700, 2200)


def plank_lay():
    """The near end of the board on steel, the board pushed over the gap, the far end with one small bounce, and nothing more."""
    x = d.zero(1.7)
    strike(x, .005, .62, BOARD, (300, 2600, .006, .7))
    town.weight(x, .005, .4, 90., 28.)
    strike(x, .009, .20, GRATING)
    rub(x, .10, .56, .17, 220, 1900, 34., .35)
    for at, gain in ((.72, 1.), (.815, .26)):
        strike(x, at, .72*gain, tuple((hz*.9, life*1.2, share) for hz, life, share in BOARD), (300, 2400, .006, .7))
        town.weight(x, at, .6*gain, 82., 24.)
        strike(x, at+.003, .30*gain, GRATING)
    return x


def foot_over():
    """A rubber sole drags over an iron edge and the weight finds nothing; the grit it pushed off reaches the water later."""
    x = d.zero(1.75)
    strike(x, .004, .20, GRATING, (300, 2000, .008, .8), .002)
    rub(x, .005, .36, .42, 420, 3900, 64., .25)
    grip(x, .05, .26, .10, (45, 95), GRATING)
    strike(x, .36, .16, GRATING)
    rub(x, .42, .30, .07, 180, 900, 18.)
    for at in (1.02, 1.09, 1.21):
        drops(x, at, .03, 2, .15, 800, 1900)
    return x


def water_under():
    """The river closes over a hollow behind a leg: low bubbles, one slap against steel, a run of small ones."""
    x = d.zero(2.4)
    rub(x, .0, 1.5, .24, 120, 620, 6., .4)
    drops(x, .25, .55, 11, .8, 130, 420)
    strike(x, .74, .10, ((163, .09, 1.), (271, .07, .6)), (150, 900, .03, 1.2), .006)
    drops(x, .85, .8, 15, .34, 300, 950)
    return rub(x, 1.0, 1.2, .10, 260, 1500, 9., .3)


# Keys and doors. -------------------------------------------------------------

def _tag(x, at, gain):
    """The plastic tag of a motel key against the board."""
    return strike(x, at, gain, ((880, .010, 1.), (1530, .008, .8), (2660, .005, .4)), (900, 5000, .002, .5))


def key_back():
    """Lifted a finger's width and let go: the ring on its brass hook, the tag against the board, twice more and less."""
    x = d.zero(.75)
    strike(x, .005, .10, KEY)
    for at, gain in ((.10, 1.), (.215, .42), (.30, .18)):
        _tag(x, at, .42*gain)
        strike(x, at+.011, .11*gain, KEY)
    return x


def key_take():
    """A brass key comes off its hook, swings against its tag and is closed in a hand."""
    x = d.zero(.85)
    rub(x, .0, .10, .06, 2200, 7000, 60.)
    for at, gain in ((.06, .8), (.115, 1.), (.19, .55), (.26, .6), (.33, .3)):
        strike(x, at, .17*gain, KEY, (2500, 9000, .0015, .4))
    _tag(x, .13, .22)
    _tag(x, .28, .16)
    return rub(x, .34, .24, .07, 300, 1700, 40.)


def tag_turn():
    """A plastic tag scrapes half round on its nail and lies flat again, the other side out."""
    x = d.zero(.7)
    rub(x, .0, .22, .12, 900, 4600, 70., .4)
    strike(x, .09, .06, KEY)
    _tag(x, .235, .46)
    _tag(x, .30, .17)
    return x


def key_turn():
    """Five pins ride over the key, a breath of nothing, then the cylinder turns and the bolt goes back."""
    x = d.zero(1.15)
    for i in range(5):
        strike(x, .012+i*.034*d.random(.9, 1.12), .13+.02*i, ((2980, .005, 1.), (4700, .004, .6)), (1500, 7000, .0015, .6))
    rub(x, .42, .17, .09, 900, 3600, 80.)
    strike(x, .60, .52, LOCK, (600, 4200, .004, .6))
    strike(x, .604, .30, DOOR)
    strike(x, .66, .15, LOCK)
    return x


def door_locked():
    """The knob turns a little and stops, and the door gives twice against its bolt without opening."""
    x = d.zero(.95)
    strike(x, .006, .16, LOCK)
    rub(x, .02, .12, .07, 700, 3000, 60.)
    for at, gain in ((.17, 1.), (.34, .7)):
        strike(x, at, .36*gain, DOOR, (200, 1400, .010, .7), .0015)
        strike(x, at+.006, .20*gain, LOCK)
        strike(x, at+.034, .09*gain, LOCK)
    return x


def door_open():
    """The latch, a swollen door that comes off its rubber, and a hinge that has had salt air for thirty years, low and slow."""
    x = d.zero(1.6)
    strike(x, .006, .34, LOCK)
    strike(x, .05, .16, LOCK)
    strike(x, .12, .30, DOOR, (160, 1200, .018, .8), .003)
    rub(x, .11, .24, .16, 300, 2200, 50.)
    grip(x, .28, .80, .15, (24, 88), ((436, .012, 1.), (873, .009, .6), (1610, .006, .35)))
    return rub(x, .22, 1.0, .06, 90, 520, 5.)


def door_shut():
    """A push of air, the leaf against its rubber, the latch behind it: pressed to by the rain and not thrown."""
    x = d.zero(1.0)
    rub(x, .0, .30, .11, 90, 700, 9., .8)
    town.weight(x, .27, .8, 74., 26.)
    strike(x, .27, .46, DOOR, (150, 1100, .012, .8), .003)
    strike(x, .292, .30, LOCK)
    strike(x, .345, .10, LOCK)
    return x


# Oxygen. ---------------------------------------------------------------------

def _gas(x, at, times, values, gain, lo=1500, hi=7600):
    t = d.ticks(times[-1])
    y = d.noise(t, lo, hi)*d.contour(t, 24., .8, 1.08)+.35*d.noise(t, 500, 1700)*d.contour(t, 13., .5, 1.)
    return d.add(x, y*d.shape(t, times, values), at, gain)


def _wheel(x, at, seconds, gain):
    """A small hand wheel on a dry spindle."""
    rub(x, at, seconds, .5*gain, 700, 3300, 34., .4)
    return grip(x, at, seconds, .7*gain, (22, 70), ((1120, .007, 1.), (1890, .006, .7), (2940, .004, .4)))


def valve_shut():
    """Three short turns of a dry hand wheel, the leak under it thinner with each and gone with the last."""
    x = d.zero(1.9)
    _gas(x, 0., [0., .05, .35, .55, .85, 1.05, 1.33, 1.5], [0., .8, .75, .45, .42, .16, .12, 0.], .15, 2300)
    for at, gain in ((.03, .8), (.52, .9), (1.02, 1.)):
        _wheel(x, at, .30, .30*gain)
    return strike(x, 1.36, .16, WRENCH, (900, 4000, .003, .4), .001)


def valve_open():
    """The wheel gives in small steps, and out of nothing a steady flow of gas begins, rises for two seconds and settles."""
    x = d.zero(4.0)
    for at, gain in ((.02, .8), (.55, .65), (1.12, .5)):
        _wheel(x, at, .36, .26*gain)
    _gas(x, .30, [0., .5, 1.1, 1.9, 2.5, 3.65], [0., .10, .42, 1., .72, 0.], .26, 1100, 6400)
    return x


def valve_stiff():
    """A hand strains at a wheel that does not turn: skin, a short creak, let go."""
    x = d.zero(.85)
    rub(x, .0, .34, .16, 260, 1500, 30., .5)
    grip(x, .09, .22, .17, (16, 40), ((760, .009, 1.), (1330, .007, .7), (2240, .005, .4)))
    return strike(x, .40, .09, WRENCH, (400, 2200, .006, .8), .002)


def valve_sigh():
    """The wheel moves a little, and the short breath of gas that stood in the neck comes out."""
    x = d.zero(1.1)
    _wheel(x, .0, .16, .20)
    return _gas(x, .12, [0., .05, .16, .45, .8], [0., 1., .55, .14, 0.], .24, 900, 5200)


def _bite(x, at, gain):
    """The jaw of a wrench closes on a brass nut."""
    strike(x, at, gain, WRENCH, (900, 6000, .002, .5))
    return strike(x, at+.028, .4*gain, WRENCH)


def collar_stuck():
    """The wrench bites, brass creaks under load, nothing turns, and the jaw slips back."""
    x = d.zero(1.05)
    _bite(x, .006, .28)
    grip(x, .16, .36, .17, (14, 34), ((940, .010, 1.), (1710, .008, .7), (3050, .005, .3)))
    return strike(x, .60, .20, WRENCH)


def collar_move():
    """The wrench bites and the thread gives in three pulls, a grating of brass on brass in each, then the collar seats."""
    x = d.zero(2.4)
    for at, gain in ((.006, 1.), (.68, .8), (1.28, .8)):
        _bite(x, at, .26*gain)
        rub(x, at+.10, .38, .13*gain, 700, 3700, 48., .4)
        grip(x, at+.10, .36, .15*gain, (32, 92), ((1080, .008, 1.), (2040, .006, .7), (3300, .004, .4)))
    strike(x, 1.86, .34, WRENCH, (500, 3600, .004, .6))
    town.weight(x, 1.86, .22, 130., 40.)
    return x


def done_click():
    """One small click of metal that is already home."""
    x = d.zero(.32)
    strike(x, .004, .3, ((1620, .012, 1.), (2870, .009, .7), (4400, .005, .3)), (1200, 6000, .0015, .4))
    return strike(x, .052, .08, ((1480, .010, 1.), (2610, .007, .6)))


def hose_sigh():
    """Gas moves in a rubber hose and stops again: soft noise with one hollow place, up and down once."""
    t = d.ticks(1.7)
    x = d.noise(t, 380, 1500)+.6*d.noise(t, 690, 840, 2)+.28*d.noise(t, 1600, 5200)
    return x*np.sin(np.pi*np.clip(t/1.62, 0, 1))**2.2*d.contour(t, 9., .7, 1.05)


# The telephone in six. -------------------------------------------------------

def _ting(x, at, gain):
    """The gongs in the case hear every knock."""
    t = d.ticks(.7)
    d.add(x, equipment._cup(t, 988, .16, 0), at, gain)
    return d.add(x, equipment._cup(t, 1244, .14, 1), at+.002, .7*gain)


def receiver_up():
    """The station's own bakelite and fork springs, and the gongs of the case that hum very faintly with it."""
    x = d.zero(.95)
    d.add(x, equipment.handset(True), .0)
    return _ting(x, .02, .030)


def receiver_down():
    """The receiver laid back on its fork, the same springs the other way, and a last trace of both gongs."""
    x = d.zero(1.1)
    d.add(x, equipment.handset(False), .0)
    return _ting(x, .32, .042)


def receiver_dead():
    """Lifted, the fork pressed twice, only the thin rustle of a capsule without a line, and laid back."""
    x = d.zero(2.5)
    d.add(x, equipment.handset(True), .0)
    for at in (.62, .83):
        equipment.hit(x, at, .30, [590, 1230, 2574], .009, .8)
        equipment.hit(x, at+.075, .16, [590, 1230, 2574], .008, .8)
    t = d.ticks(1.2)
    d.add(x, d.noise(t, 500, 2900)*d.ramp(t, .2, .3), .3, .018)
    return d.add(x, equipment.handset(False), 1.55, .85)


# Small things. ---------------------------------------------------------------

def paper():
    """A pad turned to the lamp: short bursts of stiff noise where the sheet buckles."""
    x = d.zero(.85)
    rub(x, .0, .30, .20, 900, 6200, 55., .4)
    rub(x, .30, .34, .14, 1300, 7400, 40., .3)
    for _ in range(17):
        strike(x, .02+.55*d.random(), d.random(.03, .13), ((d.random(1100, 2600), .004, 1.),), (1500, 8000, .002, 1.))
    return x


def ice_drop():
    """Four cubes slide off the tray into the bin of the machine, heard through its steel door."""
    x = d.zero(1.7)
    d.add(x, line_county._ice(((231, .040, 1.), (402, .030, .8), (760, .018, .5)), 4, .5, .8), .0)
    rub(x, .0, .30, .05, 600, 2600, 40.)
    return d.band(x, 90, 3000)


def chain_rattle():
    """A chain across a walkway, lifted and let go: some thirty links, close and then thinner, and two swings against the post."""
    x = d.zero(1.8)
    at = .01
    while at < 1.05:
        link(x, at, .34*d.random(.25, 1.)*(1-.75*at/1.05))
        at += d.random(.4, 1.6)*(.022+.045*at)
    for at, gain in ((.50, .5), (.98, .24)):
        strike(x, at, .4*gain, ((342, .09, 1.), (811, .07, .7), (1490, .04, .4)), (900, 5000, .002, .3))
    return x


def bed_cough():
    """One weak breath through a wall: noise shaped by a throat, drawn in unevenly, let go with two small catches, nothing above 1 kHz."""
    x = d.zero(2.5)
    for at, seconds, gain, lo, hi in ((.0, .85, .55, 420, 980), (1.0, .85, 1., 260, 760)):
        t = d.ticks(seconds)
        throat = d.noise(t, lo, hi)+.7*d.noise(t, lo*1.1, lo*1.45, 2)
        rattle = 1-.45*np.maximum(np.sin(d.TAU*(21.*t+2.*np.sin(5.*t))), 0.)**2
        d.add(x, throat*rattle*np.sin(np.pi*t/seconds)**1.5, at, gain)
    for at, gain in ((1.02, .9), (1.23, .55)):
        t = d.ticks(.20)
        d.add(x, (d.noise(t, 150, 620)+.4*d.noise(t, 600, 1300))*np.exp(-t/.045)*d.ramp(t, .012, .05), at, gain)
    return d.band(d.band(x, 130, 900), 0, 1050)


def cloth():
    """A wool blanket drawn straight and folded once, with the soft push of air under it."""
    x = d.zero(1.35)
    rub(x, .0, .50, .30, 200, 1700, 22., .5)
    rub(x, .52, .40, .24, 260, 2300, 26., .3)
    rub(x, .60, .34, .30, 70, 330, 6., .3)
    return rub(x, .98, .28, .10, 300, 1900, 30., .4)


def cup_down():
    """China mouth down on folded wool: a soft low push, a trace of glaze, and the wool that gives."""
    x = d.zero(.75)
    town.weight(x, .010, .5, 142., 46.)
    strike(x, .012, .055, CHINA, (260, 1500, .010, 1.6), .003)
    strike(x, .105, .020, CHINA, (300, 1500, .008, 1.2), .003)
    return rub(x, .02, .30, .05, 250, 1700, 25., .2)


def breath_catch():
    """Air drawn in through a half open mouth and stopped short; noise only, no tone in it."""
    x = d.zero(.75)
    t = d.ticks(.40)
    mouth = d.noise(t, 520, 1150)+.75*d.noise(t, 1500, 2500)+.3*d.noise(t, 3000, 5200)
    d.add(x, mouth*d.shape(t, [0., .10, .29, .345, .40], [0., .32, 1., .10, 0.]), .0, 1.)
    t = d.ticks(.05)
    return d.add(x, d.noise(t, 200, 800)*np.exp(-t/.009)*d.ramp(t, .002, .02), .345, .28)


# Overhead, and on the stair. -------------------------------------------------

def knock_soft():
    """One knuckle on a floor, and what a ceiling leaves of it: 92, 171 and 288 Hz and a little of the bone."""
    x = d.zero(.7)
    strike(x, .006, .8, ((92, .070, .7), (171, .055, 1.), (288, .040, 1.), (520, .022, .7)), (200, 1100, .008, .8), .0025)
    return above(x, 900)


def chain_slide():
    """A door chain drawn along its rail in one pull, dropping out and swinging against the wood twice, all of it dulled by a floor."""
    x = d.zero(1.5)
    at = .01
    while at < .52:
        link(x, at, d.random(.3, 1.)*(.5+at))
        at += d.random(.6, 1.4)/38.
    rub(x, .0, .55, .30, 600, 3000, 60., .6)
    for at, gain in ((.60, 1.), (.79, .6), (.95, .3)):
        strike(x, at, .8*gain, ((233, .03, 1.), (470, .02, .7), (890, .012, .5)), (500, 3000, .004, .5))
        link(x, at+.012, .6*gain)
    return above(x, 1700)


def door_above():
    """The latch, the leaf and the hinge of the door upstairs, and the boards that take a first step, below 800 Hz."""
    x = d.zero(1.7)
    strike(x, .006, .9, LOCK)
    strike(x, .10, .5, DOOR, (160, 1200, .018, .8), .003)
    grip(x, .22, .62, .50, (22, 70), ((390, .013, 1.), (640, .010, .7)))
    town.weight(x, 1.02, .5, 78., 22.)
    strike(x, 1.02, .22, BOARD, (200, 900, .012, .6), .004)
    return above(x, 800)


def _slip(x, at, gain, drag=.27):
    """A felt sole that is hardly lifted: the heel, the front, and the pull after it."""
    town.weight(x, at, .42*gain, 112., 40.)
    t = d.ticks(.12)
    pat = d.noise(t, 220, 1500)*np.exp(-t/.020)+.3*d.noise(t, 1500, 4600)*np.exp(-t/.010)
    d.add(x, pat*d.ramp(t, .004, .05), at, .30*gain)
    return rub(x, at+.06, drag, .15*gain, 700, 4300, 42., .3)


def slipper():
    """An old woman's slipper on wet concrete: a soft pat, then the felt that drags a quarter of a second."""
    return _slip(d.zero(.6), .006, 1.)


def slipper_iron():
    """The same slipper on an iron tread, and the whole stair that sings with it very faintly for a second."""
    x = _slip(d.zero(2.2), .006, 1., .20)
    strike(x, .010, .038, STAIR, (300, 1200, .01, .1), .004, .02)
    return strike(x, .075, .013, tuple((hz*1.02, life, share) for hz, life, share in STAIR), (300, 1200, .01, .1), .004, .02)


def slipper_deck():
    """The same slipper on wet planks over grating: hollow wood under the pat, a little water pressed out, one bar that ticks."""
    x = _slip(d.zero(.75), .006, .9, .22)
    strike(x, .008, .20, BOARD, (250, 1500, .008, .5), .003)
    drops(x, .03, .16, 8, .05, 600, 1900)
    return strike(x, .085, .035, GRATING)


def third_step():
    """A heavy foot without a shoe on the same planks: more weight and no edge, water that is pressed out, and skin that comes off the wood late."""
    x = d.zero(1.0)
    town.weight(x, .008, .8, 68., 18.)
    town.weight(x, .115, .5, 78., 20.)
    strike(x, .012, .40, tuple((hz*.84, life*1.3, share) for hz, life, share in BOARD), (150, 800, .014, .6), .007)
    t = d.ticks(.17)
    d.add(x, (d.noise(t, 260, 1200)+.25*d.noise(t, 1100, 3200))*d.contour(t, 60., .2, 1.)*np.exp(-t/.045)*d.ramp(t, .008, .06), .02, .34)
    drops(x, .05, .24, 20, .10, 320, 1100)
    # The sole lets go.
    t = d.ticks(.13)
    d.add(x, d.noise(t, 280, 1400)*np.exp(-((t-.08)/.024)**2), .46, .10)
    return drops(x, .56, .14, 4, .07, 600, 1500)


LOOPS = {"rain": (rain, -19.), "river": (river, -19.), "rain_door": (rain_door, -19.), "fir_hum": (fir_hum, -21.),
         "ice_machine": (ice_machine, -21.), "phone_ring": (phone_ring, -21.), "old_hiss": (old_hiss, -25.)}

# As loud as the station's one-shots, -21, and quieter where the thing itself is.
SHOTS = {"bottle_down": (bottle_down, -20.), "bottle_up": (bottle_up, -23.), "bottle_touch": (bottle_touch, -25.),
         "bottle_ring": (bottle_ring, -32.), "plank_rock": (plank_rock, -20.), "plank_creak": (plank_creak, -25.),
         "plank_lift": (plank_lift, -22.), "plank_lay": (plank_lay, -20.5), "foot_over": (foot_over, -22.),
         "water_under": (water_under, -25.), "key_back": (key_back, -25.), "key_take": (key_take, -25.),
         "tag_turn": (tag_turn, -25.), "key_turn": (key_turn, -23.5), "door_locked": (door_locked, -22.),
         "door_open": (door_open, -22.), "door_shut": (door_shut, -21.), "valve_shut": (valve_shut, -24.),
         "valve_open": (valve_open, -24.), "valve_stiff": (valve_stiff, -25.), "valve_sigh": (valve_sigh, -25.),
         "collar_stuck": (collar_stuck, -24.), "collar_move": (collar_move, -23.), "done_click": (done_click, -27.),
         "hose_sigh": (hose_sigh, -29.), "receiver_up": (receiver_up, -22.), "receiver_down": (receiver_down, -22.),
         "receiver_dead": (receiver_dead, -23.), "paper": (paper, -26.), "ice_drop": (ice_drop, -24.),
         "chain_rattle": (chain_rattle, -23.), "bed_cough": (bed_cough, -28.), "cloth": (cloth, -27.),
         "cup_down": (cup_down, -26.), "breath_catch": (breath_catch, -28.), "knock_soft": (knock_soft, -23.),
         "chain_slide": (chain_slide, -24.), "door_above": (door_above, -24.), "slipper": (slipper, -24.),
         "slipper_iron": (slipper_iron, -24.), "slipper_deck": (slipper_deck, -24.), "third_step": (third_step, -26.)}
ALL = {**LOOPS, **SHOTS}


# Finishing and measuring. ----------------------------------------------------

def loud(x):
    """RMS of the parts that sound: 50 ms pieces within 20 dB of the loudest."""
    k = round(.05*d.SR)
    power = np.array([np.mean(x[i:i+k]**2) for i in range(0, max(1, len(x)-k+1), k)])
    return np.sqrt(np.mean(power[power > power.max()*.01]))


def finish(x, level, loop):
    if not np.isfinite(x).all() or np.std(x) < 1e-6: raise ValueError("Invalid or silent")
    if not loop:
        x = d.band(x, 38, 10500)
        heard = np.flatnonzero(np.abs(x) > np.abs(x).max()*d.db(-58))
        x = x[:min(len(x), heard[-1]+round(.06*d.SR))]
        x = x*d.ramp(np.arange(len(x))/d.SR, .001, .05)
    ceil = d.db(-5.)
    for _ in range(4):	# The rounding of the peaks takes a little of the level.
        x = x*d.db(level)/loud(np.tanh(x/ceil)*ceil)
    return np.tanh(x/ceil)*ceil


def write(path, x):
    """In pieces: the encoder does not survive long ones."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(f".{os.getpid()}.part")
    with sf.SoundFile(temp, "w", d.SR, 1, format="OGG", subtype="VORBIS", compression_level=.35) as out:
        for i in range(0, len(x), 8192): out.write(x[i:i+8192])
    # A new encode has a new serial number. What sounds the same stays as it was.
    if path.exists() and np.array_equal(sf.read(temp)[0], sf.read(path)[0]): temp.unlink()
    else: os.replace(temp, path)


def register():
    lines = {key: {"loop": key in LOOPS, "made": ALL[key][0].__doc__.strip().splitlines()[0]} for key in sorted(ALL)}
    text = {"source": "tools/town/motel_out/sounds.py", "licence": "Original synthesis for this game, no foreign material",
            "format": "mono, 24000 Hz, OGG Vorbis", "listened": "Judged by measurement and spectrogram only, by nobody's ears", "files": lines}
    (OUT/"register.json").write_text(json.dumps(text, indent=1, ensure_ascii=False)+"\n", encoding="utf-8")


def needed():
    """Every id in the scripts of the place, and what could not be read out of them."""
    ids, dark = set(), set()
    word = r'(?<![=!]=)(?<![=!]= )"([a-z][a-z0-9_]*)"'
    for path in sorted(PLACE.glob("*.gd")):
        text = "\n".join(line.split("\t#")[0] for line in path.read_text(encoding="utf-8").splitlines())
        # Rows of a table, or of what is still to come: [seconds, sound, ...]
        rows = re.findall(r'\[[-\d.+*k]+,("\w+"|[a-z_]\w*),', text)
        first = []
        for call in re.finditer(r'(?<![\w.])(?:play|loop)\(', text):
            depth, end = 0, call.end()
            while text[end] not in ",)" or depth:
                depth += (text[end] in "([{")-(text[end] in ")]}")
                end += 1
            first.append(text[call.end():end])
        for each in first+rows:
            found = re.findall(word, each)
            if not found and each.isidentifier():
                for value in re.findall(r'var %s\b[^=\n]*=(.*)' % each, text): found += re.findall(word, value)
            ids.update(found)
            if not found: dark.add(f"{path.name}: {each}")
    return ids, dark


def check():
    bad = []
    print(f"{'':14s}  sec   peak    rms  active  centre  seam")
    for key in ALL:
        path = OUT/f"{key}.ogg"
        if not path.exists():
            bad.append(f"{key} is not there")
            continue
        x, rate = sf.read(path)
        if rate != d.SR or x.ndim != 1: bad.append(f"{key} is not mono 24 kHz")
        peak = 20*np.log10(np.abs(x).max())
        if peak > -3.: bad.append(f"{key} peaks at {peak:.1f}")
        active = 20*np.log10(loud(x))
        if abs(active-ALL[key][1]) > 1.: bad.append(f"{key} is {active:.1f}, not {ALL[key][1]}")
        power = np.abs(np.fft.rfft(x))**2
        centre = np.sum(power*np.fft.rfftfreq(len(x), 1/rate))/np.sum(power)
        seam = ""
        if key in LOOPS:
            # The step over the end, among all steps, and the level on both sides.
            jump = np.mean(np.abs(np.diff(x)) < abs(x[0]-x[-1]))*100
            k = round(.1*rate)
            sides = 10*np.log10((np.mean(x[:k]**2)+1e-9)/(np.mean(x[-k:]**2)+1e-9))
            seam = f"step larger than {jump:.0f}% of all, level {sides:+.1f} dB"
            if abs(x[0]-x[-1]) > np.quantile(np.abs(np.diff(x)), .9995): bad.append(f"{key} jumps at its seam")
        elif np.abs(x[-20:]).max() > .003: bad.append(f"{key} is cut off")
        print(f"{key:14s} {len(x)/rate:5.2f} {peak:6.1f} {20*np.log10(np.std(x)):6.1f}  {active:6.1f}  {centre:6.0f}  {seam}")
    ids, dark = needed()
    print(len(ids), "ids in the scripts,", len(ALL), "made. Not named there:", ", ".join(sorted(set(ALL)-ids)) or "none")
    print("Read through their tables:", "; ".join(sorted(dark)) or "none")
    bad += [f"{key} is played and not made" for key in sorted(ids-set(ALL))]
    for each in bad: print("WRONG ", each)
    return not bad


def picture(key, folder):
    """A spectrogram as a gray PNG, 80 dB from black to white."""
    x, rate = sf.read(OUT/f"{key}.ogg")
    x = np.concatenate((x[-rate:], x[:rate*3])) if key in LOOPS and key != "phone_ring" else x
    x = np.pad(x, 512)
    _, _, z = signal.stft(x, rate, nperseg=512, noverlap=512-120, boundary=None)
    level = 20*np.log10(np.abs(z)+1e-7)
    image = (np.clip((level-level.max()+80)/80, 0, 1)*255).astype(np.uint8)[::-1]
    rows = b"".join(b"\0"+row.tobytes() for row in image)
    def chunk(kind, data): return struct.pack(">I", len(data))+kind+data+struct.pack(">I", zlib.crc32(kind+data))
    Path(folder).mkdir(parents=True, exist_ok=True)
    head = struct.pack(">IIBBBBB", image.shape[1], image.shape[0], 8, 0, 0, 0, 0)
    (Path(folder)/f"{key}.png").write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", head)+chunk(b"IDAT", zlib.compress(rows))+chunk(b"IEND", b""))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("only", nargs="*")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--pictures")
    opts = parser.parse_args()
    if set(opts.only)-set(ALL): parser.error("unknown: "+", ".join(sorted(set(opts.only)-set(ALL))))
    if not opts.check:
        for key in opts.only or ALL:
            build, level = ALL[key]
            d.seed(f"motel_{key}")
            write(OUT/f"{key}.ogg", finish(build(), level, key in LOOPS))
        register()
    if opts.pictures:
        for key in opts.only or ALL: picture(key, opts.pictures)
    sys.exit(0 if check() else 1)
