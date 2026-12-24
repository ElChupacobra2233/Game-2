"""The sounds that all places share. Everything is made here from nothing, like the
rest of the game: no recordings, no downloads.

    python3 tools/town/common/make.py [NAME ...]     writes game/sound/town/common/*.ogg and register.json

Mono, 24 kHz, OGG Vorbis. A name draws its own chance, so one file can be made again
without touching the others. README.md beside this says what they are for.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))

import numpy as np
import soundfile as sf
from scipy import signal

import dsp as d
import equipment
import field
import town
import wire

OUT = d.RES / "town/common"
LATE = .1  # Seconds the pipe behind him comes after the real one. It is part of the file.
SOUNDS = {}  # name: (recipe, level, peak, loop, how it is made)


def sound(name, how, rms=-24., peak=-6., loop=False, name_of_old=""):
    """Register a recipe. How is one line for register.json."""
    def keep(recipe):
        SOUNDS[name] = (recipe, rms, peak, loop, how, name_of_old or "town common " + name)
        return recipe
    return keep


# The pipe -----------------------------------------------------------------------------

def line_of_his(channel, x):
    """The filters of his voice, as the recordings of his lines have them: the band, the
    cone of the desk telephone, the horn at the end of an empty hall. Without the grit,
    because the pipe is far too soft to overdrive anything."""
    low, high = {"speaker": (205, 4300), "radio": (235, 3590), "loudspeaker": (390, 3700)}.get(channel, (235, 3870))
    x = d.band(x, low, high, 3)
    if channel == "speaker":
        x = x + .22*d.band(x, 690, 1090) + .19*d.band(x, 2150, 2900)
    if channel == "loudspeaker":
        x = x + .5*d.band(x, 1100, 1900)
        x = wire.room(d.wet(x, .067, .21), 1.7, .33, 1900., .041)
    return x


def behind_him(channel):
    """The recording that knocks outside her window, once more, on his line."""
    x, rate = sf.read(d.RES / "field/downspout.ogg")
    assert rate == d.SR
    x = np.concatenate((d.zero(LATE), x, d.zero(.9 if channel == "loudspeaker" else 0.)))
    return line_of_his(channel, x)


for each in ("phone", "speaker", "radio", "loudspeaker"):
    sound(f"pipe_{each}", f"field/downspout.ogg, a tenth of a second late, through the {each} filter of his voice",
          rms=None, peak=-6.)(lambda each=each: behind_him(each))


def run():
    """One knock of the same pipe where it is clamped to the wall: the same tones, held short."""
    x = d.zero(.74)
    for at, level in [(.004, 1.), (d.random(.058, .071), .34)]:
        t = d.ticks(.66)
        tone = d.modes(t, [98, 145, 180, 271, 482, 771, 1064], .115, .012)
        tone += d.noise(t, 164, 1188)*.49*np.exp(-t*19)
        # What runs on along the iron.
        tone += .10*d.wave(t, d.random(1490, 1640))*np.exp(-t*9)*d.contour(t, 30, .3, 1.)
        d.add(x, tone*d.ramp(t, .0012, .09), at, level)
    return d.wet(x, .038, .16)


for take in range(4):
    sound(f"pipe_run{take}", "the seven tones of downspout with a short decay, as if clamped to a wall, and what runs on along the iron",
          rms=None, peak=-6.)(run)


# The clocks ---------------------------------------------------------------------------

def hall(x, seconds, level, dull=2300., before=.012):
    return wire.room(x, seconds, level, dull, before)


for take in range(3):
    sound(f"clack{take}", "tools/audio/town.py clack: a coil pulls, a pawl drops hard, the case answers",
          -20.5, -3., name_of_old=f"town_clack{take}")(lambda take=take: town.clack(take))
    sound(f"clack_far{take}", "tools/audio/town.py clack, through two walls: no edge, more of the case, and the corridor after it",
          rms=None, peak=-6.)(lambda take=take: hall(d.band(town.clack(take), 110, 1150, 1), .75, .42, 1500., .019))
    sound(f"clack_town{take}", "the same clack from across the water: a low knock and its return from the hills",
          rms=None, peak=-6.)(lambda take=take: hall(d.wet(d.band(town.clack(take), 170, 720, 2), .21, .30), 2.1, .55, 800., .06))


def twitch():
    """The second hand wants on and cannot. A pawl that does not let go."""
    x = d.zero(.30)
    for at, level in [(.003, 1.), (.031, .45), (.052, .22)]:
        t = d.ticks(.12)
        tone = d.modes(t, [1190, 1960, 3120], .012, .02) + .6*d.noise(t, 1100, 5200)*np.exp(-t*420)
        d.add(x, tone*d.ramp(t, .0005, .02), at, level)
    t = d.ticks(.24)
    return x + .16*d.wave(t := d.ticks(.30), 61)*np.exp(-t*24)*d.ramp(t, .004, .05)


for take in range(3):
    sound(f"twitch{take}", "three light knocks of a pawl that does not let go, and the coil behind it", rms=None, peak=-8.)(twitch)


# Boots --------------------------------------------------------------------------------

TAKES = 4


def boots(kind, how, rms):
    def keep(recipe):
        for take in range(TAKES):
            sound(f"step/{kind}{take}", how, rms, -5., name_of_old=f"town_{kind}{take}")(recipe)
        return recipe
    return keep


for kind, (recipe, rms) in town.SURFACES.items():
    if kind != "water":
        boots(kind, f"tools/audio/town.py {kind}: heel and ball of the foot, weight, and what lies loose on it", rms)(recipe)


@boots("stairs", "the ball of the foot first, then the heel; hollow wood below, now and then a tread that gives", -21.5)
def stairs():
    x = d.zero(.66)
    first = d.random(.010, .018)
    for at, strength in [(first, .82), (first + d.random(.085, .125), 1.)]:
        town.weight(x, at, .42*strength, 74, 17)
        t = d.ticks(.42)
        box = d.modes(t, np.array([96, 143, 207, 318, 466, 734])*d.random(.94, 1.07), .092, .02, .40)
        box += .5*d.noise(t, 180, 1700)*np.exp(-t*70)
        d.add(x, box*d.ramp(t, .0014, .06), at, .46*strength)
    if d.random() < .6:
        creak(x, .15 + d.random(0., .06), .24, .055)
    return d.band(x, 52, 5200)


def creak(x, at, seconds, strength, low=290, high=560):
    """Wood on a nail: it sticks and slips, and the note climbs with the load."""
    t = d.ticks(seconds)
    pitch = d.random(low, high)*(1. + .32*(t/seconds)**1.6 + .05*d.contour(t, 9., -1., 1.))
    slip = np.maximum(0., d.wave(t, pitch))**5
    tone = d.band(slip, 240, 3600, 1) + .5*d.ring(slip*.02, d.random(900, 1300), .012)
    d.add(x, d.norm(tone)*np.sin(np.pi*t/seconds)**1.3*d.contour(t, 24., .35, 1.), at, strength)


@boots("boards", "old floor boards: the joist below, and in two of three steps wood that sticks and slips on a nail", -22.)
def boards():
    x = d.zero(.68)
    for at, strength in town.parts():
        town.weight(x, at, .5*strength, 78, 21)
        t = d.ticks(.32)
        board = d.modes(t, np.array([109, 171, 246, 377, 588, 840])*d.random(.93, 1.09), .066, .02, .42)
        board += .42*d.noise(t, 200, 1600)*np.exp(-t*80)
        d.add(x, board*d.ramp(t, .0014, .05), at, .42*strength)
    if d.random() < .7:
        creak(x, .10 + d.random(0., .10), d.random(.20, .34), .10)
    return d.band(x, 50, 6000)


@boots("planks", "planks that lie loose over water: the hollow below, two or three small returns of the plank, a slap underneath", -21.5)
def planks():
    x = d.zero(.86)
    for at, strength in town.parts():
        town.weight(x, at, .38*strength, 71, 15)
        t = d.ticks(.40)
        plank = d.modes(t, np.array([88, 134, 226, 349, 512, 803])*d.random(.95, 1.06), .105, .02, .36)
        plank += .5*d.noise(t, 160, 2100)*np.exp(-t*62)
        d.add(x, plank*d.ramp(t, .001, .06), at, .44*strength)
    late = .19
    for bounce in range(int(d.random(2, 4))):
        t = d.ticks(.12)
        clap = d.modes(t, [231, 402, 688, 1120], .024, .05) + .7*d.noise(t, 300, 2600)*np.exp(-t*120)
        d.add(x, clap*d.ramp(t, .0008, .02), late, .17*.55**bounce)
        late += .078*.72**bounce + d.random(0., .012)
    slap(x, .24 + d.random(0., .08), .38, .10, 240, 1300)
    return d.band(x, 48, 6200)


def slap(x, at, seconds, strength, lo, hi):
    """Water that meets the underside of something and falls back."""
    t = d.ticks(seconds)
    body = d.noise(t, lo, hi)*d.contour(t, 26., .15, 1.)*np.exp(-t*9)*d.ramp(t, .03, .1)
    d.add(x, body, at, strength)
    bubbles(x, at + .02, seconds, strength*.8, 9, 320, 1500)


def bubbles(x, at, seconds, strength, count, lo, hi):
    """Air that the water has swallowed comes up again. Each one is a short rising note."""
    for _ in range(count):
        t = d.ticks(d.random(.018, .060))
        tone = d.wave(t, d.random(lo, hi)*(1. + d.random(1.5, 7.)*t))*np.exp(-t*d.random(55, 150))
        d.add(x, tone*d.ramp(t, .001, .008), at + seconds*d.random()**1.5, strength*d.random(.25, 1.))


@boots("grating", "an open steel grating: thin bars that ring for a fifth of a second, one of them loose", -23.)
def grating():
    x = d.zero(.62)
    for at, strength in town.parts():
        town.weight(x, at, .30*strength, 92, 26)
        t = d.ticks(.46)
        bars = d.modes(t, np.array([214, 397, 683, 1130, 1710, 2480, 3390])*d.random(.95, 1.06), .098, .03, .30)
        bars += .7*d.noise(t, 700, 5200)*np.exp(-t*150)
        d.add(x, bars*d.ramp(t, .0006, .06), at, .36*strength)
    at = .035 + d.random(0., .02)
    for tick in range(int(d.random(3, 7))):  # The loose one comes to rest.
        t = d.ticks(.07)
        d.add(x, d.modes(t, [1320, 2210, 3650], .013, .03)*d.ramp(t, .0004, .01), at, .13*.7**tick)
        at += .044*.84**tick
    return d.band(x, 56, 7600)


@boots("concrete", "a hard floor with a film of water: a short dull heel, and the film that lets go of the sole", -23.)
def concrete():
    x = d.zero(.48)
    for at, strength in town.parts():
        town.weight(x, at, .66*strength, 101, 31)
        t = d.ticks(.09)
        d.add(x, (d.noise(t, 500, 3400)*np.exp(-t*78) + .4*d.modes(t, [640, 1180, 2050], .009))*d.ramp(t, .001, .02), at, .26*strength)
        t = d.ticks(.16)
        film = d.noise(t, 1300, 7200)*d.contour(t, 95, .05, 1.)**2*np.exp(-t*25)
        d.add(x, film*d.ramp(t, .008, .06), at + .016, .20*strength)
    return d.band(x, 52, 7800)


def wade(deep):
    """A leg goes in, pushes the water aside and pulls it along. Deep is 0 at the ankle, 1 at the knee."""
    x = d.zero(.92 + .42*deep)
    at = .012 + .02*deep
    town.weight(x, at + .05*deep, (.36 - .2*deep), 70, 22)
    t = d.ticks(.42 + .2*deep)  # In.
    into = d.noise(t, 260 - 120*deep, 5200 - 2700*deep)*np.exp(-t*(17 - 8*deep))*d.contour(t, 52, .25, 1.)
    into += (.5 + .5*deep)*d.noise(t, 90, 420)*np.exp(-t*13)
    d.add(x, into*d.ramp(t, .006 + .035*deep, .12), at, .30)
    bubbles(x, at + .02, .50 + .3*deep, .085, round(34 + 30*deep), 230 - 60*deep, 1500 - 600*deep)
    t = d.ticks(.44 + .26*deep)  # And along.
    along = d.noise(t, 170, 1900 - 700*deep)*d.contour(t, 21, .3, 1.)*np.sin(np.pi*t/t[-1]).clip(0)**1.6
    d.add(x, along, .27 + .10*deep + d.random(0., .04), .12 + .07*deep)
    for _ in range(int(d.random(5, 9))):  # What runs off falls back.
        t = d.ticks(.05)
        drop = d.wave(t, d.random(900, 2600)*(1. + 5.*t))*np.exp(-t*110)
        d.add(x, drop*d.ramp(t, .0008, .01), d.random(.42, .80 + .4*deep), d.random(.015, .05))
    return d.band(x, 58, 8200 - 2600*deep)


boots("water", "to the ankle: the boot goes in, the water is pushed aside, air comes up, a few drops fall back", -22.)(lambda: wade(0.))
boots("deep", "to the knee: no edge at all, a long push, more air, and the water runs after the leg", -21.5)(lambda: wade(1.))


# Rain ---------------------------------------------------------------------------------
#
# A whisper has to be understood over all of this, for hours. So every bed gives way
# between 1.4 and 3.2 kHz, falls off above, breathes slowly, and has no single drop
# that one could know again when the loop comes round.

LONG = 25.5  # Seconds, of which the seam takes 1.5.


def patter(t, rate, contact, kinds=10, power=1.6):
    """So many drops a second on one material. Each kind of drop is made once."""
    out = np.zeros(len(t))
    for _ in range(kinds):
        out += signal.oaconvolve(d.impact(len(t), rate/kinds, power), contact())[:len(t)]
    return d.norm(out)


def on_water():
    u = d.ticks(.05)
    x = .5*d.noise(u, 1800, 8000)*np.exp(-u/.0012)
    note = d.wave(u, d.random(700, 2600)*(1. + u*d.random(5., 24.)))*np.exp(-u/d.random(.004, .013))
    return d.add(x, note, d.random(.002, .008), d.random(.5, 1.))*d.ramp(u, .0006, .01)


def on_stone():
    u = d.ticks(.02)
    return d.noise(u, 1100, 8800)*np.exp(-u/d.random(.0011, .0032))*d.ramp(u, .0004, .004)


def on_leaves():
    u = d.ticks(.05)
    x = d.noise(u, 420, d.random(2400, 4600))*np.exp(-u/d.random(.0028, .0065))
    return (x + .6*d.wave(u, d.random(210, 640))*np.exp(-u/.008))*d.ramp(u, .0012, .01)


def on_plate(low, spread, decay, hard=.5):
    """A drop on something that rings: tin, a car, a board."""
    def one():
        u = d.ticks(min(.16, 6*decay))
        x = d.modes(u, low*np.array([1., 1.62, 2.31, 3.37, 4.58, 6.9])*d.random(1. - spread, 1. + spread), decay, .03, .5)
        return (x + hard*d.noise(u, 700, 5200)*np.exp(-u/.0019))*d.ramp(u, .0007, .02)
    return one


def leave_room(x):
    """Step back where consonants are."""
    x = x - .42*d.band(x, 1400, 3200, 1)
    return x - .35*d.band(x, 4600, None, 1)


def bed(x, t, low=48, high=7600, speed=.17, deep=.72):
    gust = d.contour(t, speed, deep, 1.12)*d.contour(t, .61, .92, 1.05)
    return d.seam(d.band(leave_room(x*gust), low, high), 1.5)


def rain(name, how, rms=-27.):
    return sound(name, how, rms, -8., loop=True)


@rain("rain_open", "drops on wet ground and into puddles over a wide soft wash; gives way where speech is")
def rain_open():
    t = d.ticks(LONG)
    wash = d.noise(t, 380, 4200, 1) + .45*d.noise(t, 120, 520)
    x = .62*wash + .55*patter(t, 900., on_stone) + .50*patter(t, 160., on_water, 14, 2.2) + .14*d.noise(t, 55, 160)
    return bed(x, t)


@rain("rain_forest", "drops on leaves, heavier ones that fall from them, and slow wind in the crowns")
def rain_forest():
    t = d.ticks(LONG)
    crowns = d.noise(t, 170, 900, 1)*d.contour(t, .23, .35, 1.25)
    x = .55*crowns + .74*patter(t, 620., on_leaves, 14) + .30*patter(t, 46., on_leaves, 9, 1.1) + .30*d.noise(t, 500, 3400, 1)
    return bed(x + .10*patter(t, 22., on_water, 9), t, high=5600)


@rain("rain_porch", "a tin roof close overhead, open rain beyond its edge, a row of drops along the gutter")
def rain_porch():
    t = d.ticks(LONG)
    tin = patter(t, 340., on_plate(262., .22, .021, .7), 16, 1.7)
    edge = patter(t, 34., on_water, 9, .9)
    x = .80*tin + .42*(d.noise(t, 380, 3900, 1) + .5*patter(t, 420., on_stone)) + .20*edge + .22*d.noise(t, 70, 240)
    return bed(x, t, high=6200)


@rain("rain_car", "the roof of a car from inside: thin steel over a small closed room, no treble")
def rain_car():
    t = d.ticks(LONG)
    roof = patter(t, 300., on_plate(131., .20, .034, .35), 16, 1.8)
    glass = patter(t, 120., on_plate(690., .25, .006, .8), 10, 1.5)
    x = .85*roof + .24*glass + .40*d.noise(t, 60, 260) + .18*d.noise(t, 260, 1500, 1)
    return bed(x, t, high=4300)


@rain("rain_gallery", "a covered walk along a courtyard: rain in the yard and its return from the far wall, iron overhead")
def rain_gallery():
    t = d.ticks(LONG + 1.)
    yard = .60*d.noise(t, 360, 3900, 1) + .45*patter(t, 620., on_stone) + .48*patter(t, 130., on_water, 14, 2.1)
    x = d.wet(yard, .043, .30) + .34*patter(t, 90., on_plate(176., .2, .040, .3), 12, 1.6) + .16*d.noise(t, 60, 210)
    return bed(x[:round(LONG*d.SR)], t[:round(LONG*d.SR)], high=6400)


@rain("rain_in_kitchen", "the same rain from inside a small house: roof boards, one window, the walls take the rest", -29.)
def rain_in_kitchen():
    t = d.ticks(LONG)
    roof = patter(t, 420., on_plate(150., .22, .016, .25), 14, 1.6)
    pane = patter(t, 130., on_plate(620., .3, .005, .8), 12, 1.6)
    x = d.band(.8*roof + .6*d.noise(t, 60, 420), 45, 900, 1) + .22*pane
    return bed(x, t, high=4600)


@rain("rain_in_school", "the same rain from a long corridor: a wide flat roof far above, and the corridor that carries it", -30.)
def rain_in_school():
    t = d.ticks(LONG + 1.8)
    roof = d.band(patter(t, 520., on_plate(96., .25, .024, .2), 14, 1.5) + .8*d.noise(t, 50, 330), 40, 620, 1)
    x = hall(roof, 1.7, .55, 900., .02)[:len(t)][round(1.8*d.SR):]
    return bed(x, t[:len(x)], high=2600, deep=.8)


@rain("rain_in_cells", "the same rain through half a metre of concrete: only its weight is left, and a pipe in the wall that carries it down", -31.)
def rain_in_cells():
    t = d.ticks(LONG)
    x = d.noise(t, 38, 190) + .35*d.noise(t, 150, 420, 1)
    return bed(x + .20*running(t, 210, 620, 26.), t, high=1500, deep=.84)


def running(t, lo, hi, rate):
    """Water that runs in something narrow."""
    x = .5*d.noise(t, lo, hi, 1)*d.contour(t, 7., .45, 1.)
    for _ in range(10):
        u = d.ticks(.09)
        gulp = d.wave(u, d.random(lo, hi)*(1. + u*d.random(1., 8.)))*np.exp(-u/d.random(.012, .030))*d.ramp(u, .002, .02)
        x += signal.oaconvolve(d.impact(len(t), rate/10, 1.4), gulp)[:len(t)]*2.2
    return d.norm(x)


@rain("gutter", "a gutter that runs full: gulps of air in a tin channel")
def gutter():
    t = d.ticks(LONG)
    x = .8*running(t, 260, 1500, 60.) + .35*patter(t, 60., on_plate(330., .2, .02, .4), 10)
    return bed(x, t, low=140, high=4200, deep=.85)


@rain("spout", "a pipe that empties into deep water: a steady pour, bubbles below it")
def spout():
    t = d.ticks(LONG)
    x = .7*d.noise(t, 300, 2600, 1)*d.contour(t, 9., .7, 1.) + .8*running(t, 180, 900, 90.) + .3*patter(t, 120., on_water, 12)
    return bed(x, t, low=110, high=5200, deep=.9)


# Doors --------------------------------------------------------------------------------

def struck(x, at, strength, tones, decay, lo=200, hi=3000, edge=90., low=0.):
    """Something heavy meets something. Low is what the building gives back."""
    t = d.ticks(min(1.6, 7*decay))
    body = d.modes(t, np.array(tones)*d.random(.985, 1.015), decay, .006, .4)
    body += .8*d.noise(t, lo, hi)*np.exp(-t*edge)
    if low:
        body += low*d.wave(t, 58*(1. + .5*np.exp(-60*t)))*np.exp(-t*13)
    d.add(x, body*d.ramp(t, .001, .05), at, strength)


def latch(x, at, strength=.3):
    """A bolt the size of a thumb: it goes in, and it springs out again."""
    struck(x, at, strength, [1240, 2130, 3370, 4900], .013, 1200, 7600, 260.)
    struck(x, at + d.random(.045, .062), strength*.62, [1010, 1830, 2960], .015, 900, 6200, 220.)


def slide(x, at, seconds, strength, lo, hi, rough=60., tone=0.):
    """Metal or wood that moves along itself."""
    t = d.ticks(seconds)
    rub = d.noise(t, lo, hi)*d.contour(t, rough, .15, 1.)*np.sin(np.pi*(t/seconds)**.8).clip(0)**.7
    if tone:
        rub += .35*d.ring(rub*.02, tone, .02)
    d.add(x, rub, at, strength)


def hinge(x, at, seconds, strength, low=160, high=310):
    creak(x, at, seconds, strength, low, high)


@sound("door_wood_open", "a thumb latch, a panel door that comes off its stop, one hinge that wants oil", None, -9.)
def door_wood_open():
    x = d.zero(1.5)
    latch(x, .01, .34)
    struck(x, .16, .30, [138, 214, 331, 527], .05, 150, 1500, 70.)
    slide(x, .20, .72, .045, 160, 1500, 24.)
    hinge(x, .30, .62, .070)
    return hall(x, .45, .14)


@sound("door_wood_shut", "the panel meets the stop, the latch falls in, the frame rattles once", None, -7.5)
def door_wood_shut():
    x = d.zero(1.1)
    slide(x, 0., .30, .035, 160, 1300, 24.)
    struck(x, .30, 1., [92, 141, 219, 338, 540], .075, 120, 1900, 60., .7)
    latch(x, .315, .30)
    struck(x, .39, .16, [268, 431, 760], .03, 300, 2400, 110.)
    return hall(x, .5, .20)


@sound("door_iron_open", "a lever the length of a hand, a steel leaf that comes away from its frame, a dry hinge", None, -8.)
def door_iron_open():
    x = d.zero(2.4)
    struck(x, .01, .55, [420, 910, 1570, 2480], .034, 600, 5200, 130.)
    struck(x, .19, .50, [118, 263, 455, 822, 1390], .11, 140, 1800, 60., .3)
    slide(x, .24, 1.15, .06, 220, 2100, 30., 640.)
    hinge(x, .42, .95, .11, 118, 205)
    return hall(x, 1.3, .26, 1900.)


@sound("door_iron_shut", "a steel leaf falls into its frame, the lever drops, the building answers", None, -7.)
def door_iron_shut():
    x = d.zero(2.6)
    slide(x, 0., .34, .05, 200, 1700, 30.)
    struck(x, .33, 1., [71, 128, 243, 419, 707, 1190], .19, 90, 2300, 48., 1.)
    struck(x, .345, .32, [460, 980, 1660, 2540], .045, 700, 5400, 130.)
    struck(x, .43, .14, [360, 810, 1340], .05, 500, 3600, 120.)
    return hall(x, 1.7, .34, 1500.)


@sound("door_screen_open", "a light screen door against its spring", None, -9.)
def door_screen_open():
    x = d.zero(1.3)
    struck(x, .01, .4, [340, 690, 1240], .018, 500, 3600, 160.)
    t = d.ticks(.85)
    spring = d.wave(t, 196*(1. + .55*(t/.85)**1.4)*(1. + .01*d.contour(t, 30, -1., 1.)))
    spring = d.band(np.tanh(3*spring)*d.contour(t, 34, .2, 1.), 300, 3400, 1)*np.sin(np.pi*t/.85).clip(0)
    d.add(x, spring, .05, .12)
    hinge(x, .12, .5, .05, 380, 620)
    return hall(x, .35, .10)


@sound("door_screen_shut", "the spring pulls it back: a slap, and two smaller ones", None, -8.5)
def door_screen_shut():
    x = d.zero(1.1)
    for at, strength in [(.02, 1.), (.145, .38), (.232, .15)]:
        struck(x, at + d.random(0., .006), strength, [176, 305, 512, 870, 1430], .026, 260, 4200, 95.)
        t = d.ticks(.18)  # The wire cloth.
        d.add(x, d.noise(t, 1500, 6800)*np.exp(-t*34)*d.ramp(t, .002, .03), at, .10*strength)
    return hall(x, .35, .12)


@sound("door_push", "the bar of a school door, two leaves that give, air behind them", None, -8.)
def door_push():
    x = d.zero(2.2)
    struck(x, .01, .62, [290, 640, 1180, 1990], .04, 400, 4200, 120.)
    struck(x, .13, .60, [84, 156, 287, 470], .09, 110, 1400, 60., .5)
    slide(x, .16, .80, .05, 130, 900, 14.)
    struck(x, .52, .18, [240, 530, 990], .035, 300, 3000, 130.)
    return hall(x, 1.6, .34, 1700.)


@sound("door_school_shut", "two leaves swing past each other and come to rest in a long corridor", None, -7.5)
def door_school_shut():
    x = d.zero(2.6)
    struck(x, .05, 1., [78, 147, 265, 441, 730], .10, 100, 1700, 58., .8)
    struck(x, .31, .46, [83, 151, 281, 462], .09, 100, 1500, 62., .4)
    struck(x, .52, .15, [80, 149, 272], .08, 100, 1200, 66.)
    struck(x, .07, .22, [310, 670, 1210], .04, 400, 4200, 130.)
    return hall(x, 1.9, .40, 1600.)


@sound("bolt", "the bolt of the south door: a square bar of iron leaves its staple, runs the length of a hand and stops", None, -5.)
def bolt():
    x = d.zero(1.5)
    struck(x, .01, .34, [310, 720, 1330, 2250], .03, 400, 4600, 120.)
    slide(x, .07, .34, .22, 260, 3600, 70., 1120.)
    struck(x, .41, 1., [104, 233, 410, 788, 1420, 2310], .075, 160, 3900, 70., .6)
    struck(x, .475, .24, [380, 860, 1510], .03, 500, 4200, 130.)
    return hall(x, .9, .24, 2100.)


@sound("gate", "a gate of bars rolls along its rail and runs into the wall", None, -7.)
def gate():
    x = d.zero(3.6)
    struck(x, .01, .40, [390, 870, 1600, 2640], .04, 500, 5200, 110.)
    t = d.ticks(1.25)
    roll = d.noise(t, 70, 620)*(.55 + .45*d.wave(t, 11.*(1. + .5*t)))*d.shape(t, [0., .15, .95, 1.25], [0., .7, 1., .85])
    roll += .22*d.modes(t, [523, 1187], 9., .001)*d.contour(t, 18, 0., 1.)*d.shape(t, [0., .3, 1.25], [0., .6, 1.])
    d.add(x, roll, .08, .17)
    struck(x, 1.33, 1., [97, 188, 347, 612, 1043, 1720, 2630], .24, 120, 3900, 52., .8)
    struck(x, 1.45, .30, [362, 640, 1080, 1790], .16, 300, 3900, 90.)
    return hall(x, 1.8, .36, 1700.)


@sound("lock_turn", "a key goes in tooth by tooth and turns once", None, -9.)
def lock_turn():
    x = d.zero(1.1)
    for n in range(5):
        struck(x, .01 + .034*n + d.random(0., .008), .16 + .02*n, [2140, 3420, 5100], .006, 1800, 8200, 420.)
    slide(x, .30, .16, .05, 900, 5200, 60.)
    struck(x, .47, .85, [690, 1320, 2280, 3500], .022, 700, 6100, 170.)
    struck(x, .51, .30, [240, 520], .03, 260, 1800, 110.)
    return hall(x, .5, .12)


# The truck --------------------------------------------------------------------------------
# Only what is heard in the dark between two places. The drive itself belongs to the ride.

def engine(rpm, load, rough=.2):
    """Eight cylinders, no two of them alike, and an exhaust that ends under the floor."""
    t = np.arange(len(rpm))/d.SR
    fires = np.flatnonzero(np.diff(np.floor(np.cumsum(rpm)/60*4/d.SR)) > 0)
    own = [1., .78, .93, .70, .97, .83, .88, .64]
    k = d.ticks(.15)
    beats = []
    for _ in range(5):
        beat = d.wave(k, 57*(1. + .4*np.exp(-60*k)))*np.exp(-k*31) + .6*d.wave(k, d.random(112, 121))*np.exp(-k*42)
        beats.append((beat + .34*d.noise(k, 170, 1100)*np.exp(-k*64))*d.ramp(k, .0015, .03))
    x = d.zero(len(rpm)/d.SR + .2)
    for n, i in enumerate(fires):
        d.add(x, beats[n % 5], i/d.SR + d.random(0., .0022), own[n % 8]*load[i]*d.random(1. - rough, 1. + rough))
    x[:len(t)] += .045*d.noise(t, 160, 1500)*load*rpm/900.  # Fan and tappets.
    return x


def crank(x, at, seconds, first, last, strength=.30):
    """The starter pulls the engine over one compression after another."""
    struck(x, at, .34, [176, 402, 1290, 2210], .020, 260, 3800, 150., .2)
    t = d.ticks(seconds)
    push = .5 - .5*np.cos(2*np.pi*np.cumsum(d.shape(t, [0., seconds], [first, last]))/d.SR)
    pitch = 236*(1. - .27*push)*d.shape(t, [0., .06, seconds], [.3, 1., 1.05])
    whine = sum(np.sin(2*np.pi*np.cumsum(pitch*n)/d.SR + n)/n**.75 for n in (1, 2, 3, 5, 7))
    whine = d.band(whine*(.5 + .5*push) + d.noise(t, 260, 1900)*(.3 + .5*push), 150, 2300)
    whine += 1.6*push**5*d.noise(t, 45, 170)
    d.add(x, whine*d.ramp(t, .012, .05), at + .02, strength)


@sound("door", "the door of an old county truck: the button, the hinge, rain on the tin while it is open, the slam, the glass shakes in it", None, -5.)
def truck_door():
    x = d.zero(1.7)
    struck(x, .01, .40, [330, 760, 1490, 2310], .014, 500, 5200, 190.)
    struck(x, .055, .30, [205, 480, 1130], .03, 260, 3000, 110.)
    hinge(x, .10, .42, .085, 148, 236)
    for _ in range(52):
        struck(x, d.random(.08, .73), .045*d.random(.25, 1.), np.array([410, 930, 1720, 2950])*d.random(.7, 1.4), .007, 700, 6500, 380.)
    struck(x, .74, 1., [64, 97, 158, 246, 402, 655], .060, 90, 2100, 62., .85)
    struck(x, .752, .40, [520, 1180, 1960, 3240], .018, 800, 6000, 170.)
    for n in range(6):
        struck(x, .79 + .022*n + d.random(0., .006), .15*.74**n, [880, 1730, 2600], .008, 700, 4800, 260.)
    return hall(x, .16, .16, 1800.)


@sound("engine_start", "a tired starter turns, gives up, turns again, and the engine catches, runs up and settles", None, -6.)
def engine_start():
    x = d.zero(5.2)
    crank(x, .0, .62, 5.6, 7.4)
    struck(x, .64, .10, [610, 1370, 2450], .03, 500, 4200, 90.)
    crank(x, .86, .84, 6.0, 9.0)
    t = d.ticks(3.7)
    rpm = d.shape(t, [0., .16, .30, .62, 1.05, 1.7, 2.3, 3.7], [210, 420, 330, 1480, 1160, 800, 690, 690])
    load = d.shape(t, [0., .10, .26, .60, 1.05, 1.7, 2.3, 3.7], [0., .8, .55, 1.15, .72, .60, .56, .56])*d.ramp(t, .02, 1.5)
    d.add(x, engine(rpm*d.contour(t, 5., .97, 1.03), load, .34), 1.42, .62)
    return hall(x, .2, .18, 1500.)


@sound("engine_dead", "the same starter and no engine: it turns, turns slower, and then there is only the click of the relay", None, -8.)
def engine_dead():
    x = d.zero(3.6)
    crank(x, .0, .74, 5.2, 4.3)
    crank(x, 1.02, .82, 4.0, 2.1, .24)
    for at, strength in ((2.24, .32), (2.86, .26)):
        struck(x, at, strength, [176, 402, 1290, 2210], .020, 260, 3800, 150., .2)
    return hall(x, .2, .18, 1500.)


@sound("engine_off", "the key: the engine runs on for a breath, shakes the truck and is gone; the hot pipe ticks in the rain", None, -7.)
def engine_off():
    x = d.zero(5.)
    t = d.ticks(1.06)
    rpm = d.shape(t, [0., .30, .52, .80, 1.06], [690, 690, 470, 250, 90])
    load = d.shape(t, [0., .30, .34, .70, .98, 1.06], [.56, .56, .38, .62, .46, 0.])*d.ramp(t, .03, .02)
    d.add(x, engine(rpm, load, .3), 0., .62)
    struck(x, .295, .20, [940, 1880, 3150], .010, 900, 6200, 300.)
    for at, strength in [(.93, .75), (1.07, .46), (1.19, .22)]:  # On its springs.
        struck(x, at, strength, [34, 51, 88, 143], .075, 40, 420, 40., .5)
    struck(x, 1.10, .07, [310, 640, 1450], .03, 300, 2600, 90.)
    for at, strength in [(1.72, .085), (2.36, .060), (3.31, .070), (4.42, .045)]:
        struck(x, at, strength, np.array([2380, 3910, 5230])*d.random(.94, 1.04), .013, 1800, 7000, 420.)
    return hall(x, .2, .16, 1600.)


# Far off, and small things -----------------------------------------------------------

def over_water(x, lo, hi, seconds=2.6, level=.5):
    """A kilometre of wet air and the slope on the other side."""
    return hall(d.wet(d.band(x, lo, hi, 2), .33, .26), seconds, level, min(hi, 1500.), .11)


@sound("bridge_bell", "the bell of a rail crossing a kilometre away, fourteen strokes, the wind takes two of them", None, -9.)
def bridge_bell():
    x = d.zero(8.6)
    for n in range(14):
        t = d.ticks(1.1)
        d.add(x, field.crossing_bell(t, -96. + 7.*(n % 2)), .02 + .47*n, .8 + .2*(n % 2))
    t = np.arange(len(x))/d.SR
    return over_water(x*d.contour(t, .7, .22, 1.), 420, 2100, 2.2, .45)


@sound("siren_rise", "a fire siren with one motor: it winds up, holds, and runs down, a kilometre away", None, -9.)
def siren_rise():
    t = d.ticks(8.4)
    turn = d.shape(t, [0., .5, 1.3, 2.4, 3.6, 4.4, 5.6, 7., 8.4], [40, 150, 330, 452, 487, 478, 340, 190, 90])
    turn *= d.contour(t, 3., .994, 1.006)
    phase = 2*np.pi*np.cumsum(turn)/d.SR
    chop = np.tanh(2.2*np.sin(phase)) + .34*np.sin(2*phase + .6) + .18*np.sin(3*phase)
    chop *= (turn/487)**1.5
    chop += .05*d.noise(t, 260, 1500)*(turn/487)**2
    return over_water(chop*d.contour(t, .8, .5, 1.)*d.ramp(t, .4, 1.6), 170, 1250, 3., .55)


@sound("siren_twice", "the same siren as somebody works it who has no time: up, let go, up again, and then it runs down", None, -9.)
def siren_twice():
    t = d.ticks(8.4)
    turn = d.shape(t, [0., .4, 1., 1.7, 2.2, 3.2, 4.1, 4.9, 5.7, 7., 8.4], [60, 210, 390, 480, 487, 268, 455, 487, 480, 230, 90])
    turn *= d.contour(t, 3., .994, 1.006)
    phase = 2*np.pi*np.cumsum(turn)/d.SR
    chop = np.tanh(2.2*np.sin(phase)) + .34*np.sin(2*phase + .6) + .18*np.sin(3*phase)
    chop *= (turn/487)**1.5
    chop += .05*d.noise(t, 260, 1500)*(turn/487)**2
    return over_water(chop*d.contour(t, .8, .7, 1.)*d.ramp(t, .3, 1.6), 170, 1250, 2., .45)


def valley(n):
    """One of the six in the valley. Each has its own motor, and each stands farther down the river."""
    far = n/5
    t = d.ticks(10.)
    top = (486, 451, 512, 428, 467, 399)[n]
    turn = d.shape(t, [0., .6, 1.5, 2.9, 4.2, 6.3, 7.8, 10.], [40, 150, .69*top, .95*top, top, .97*top, .5*top, 90])
    turn = turn*d.contour(t, 2.4, .993, 1.007)
    x = np.tanh(2.2*np.sin(2*np.pi*np.cumsum(turn)/d.SR)) + (.30 - .2*far)*np.sin(4*np.pi*np.cumsum(turn)/d.SR + .6)
    x = x*(turn/top)**1.5*d.contour(t, .7 + .6*far, .62 - .42*far, 1.)  # The wind takes more of it.
    x = d.band(x*d.ramp(t, .5, 2.2), 170, 1350 - 830*far, 2 if n < 3 else 3)
    return hall(d.wet(x, .31 + .2*far, .26 + .2*far), 2.6 + 2.2*far, .5 + .9*far, 1500. - 900.*far, .11 + .12*far)


for number in range(6):
    sound(f"valley_siren{number}", f"siren {number + 1} of the valley, {(.7, 1.4, 2.3, 3.6, 5.2, 7.5)[number]} kilometres away", None, -9. - 2.4*number)(lambda n=number: valley(n))


@sound("bridge_crash", "timber and rails that go one after the other for four seconds, and then only the river", None, -7.)
def bridge_crash():
    x = d.zero(8.)
    at = .05
    for n in range(23):  # It gives slowly, then all at once, then the rest.
        big = np.exp(-((at - 1.9)/1.1)**2)
        struck(x, at, .25 + .85*big*d.random(.6, 1.), np.array([54, 88, 141, 230, 377, 610])*d.random(.8, 1.25), .10 + .12*big, 60, 900, 24., .8*big)
        at += d.random(.07, .34)*(1.4 - .9*big)
    t = d.ticks(3.4)
    groan = np.maximum(0., d.wave(t, 71*(1. + .25*d.contour(t, 1.6, -1., 1.))))**3
    d.add(x, d.norm(d.band(groan, 60, 620))*np.sin(np.pi*t/3.4).clip(0)**1.4, .1, .32)
    t = d.ticks(5.6)  # The river takes it.
    d.add(x, d.noise(t, 70, 700, 1)*d.shape(t, [0., .5, 1.6, 5.6], [0., 1., .5, 0.])*d.contour(t, 5., .5, 1.), 1.7, .34)
    return over_water(x, 38, 760, 3.4, .6)


def outdoor_bell():
    """Two gongs as wide as a hand in an aluminium box with a glass door, for two seconds.
    A smaller bell would not be heard through a door."""
    t = d.ticks(2.9)
    x = d.zero(2.9)
    cup, knock = d.ticks(1.05), d.ticks(.092)
    for n in range(40):
        high = n % 2
        at = .012 + n*.0497 + d.random(-.0009, .0009)
        level = (.72 + .28*min(1., n/4))*d.random(.86, 1.)
        d.add(x, equipment._cup(cup, [742, 934][high], .125 if n < 38 else .19, high), at, level)
        d.add(x, equipment._striker(knock, high), at - .0006, .42*level)
    # The box answers, and the wall of the station four metres behind it.
    x = d.norm(x) + .19*d.norm(d.band(x, 170, 420)) + .16*d.norm(d.band(x, 1500, 5200))
    return d.wet(d.wet(x, .0052, .22), .0247, .16)*d.ramp(t, .0008, .2)


@sound("booth_ring", "the telephone in the lot: two gongs as wide as a hand in a box of glass and aluminium, two seconds", None, -8., name_of_old="town common booth_ring")
def booth_ring():
    return d.band(outdoor_bell(), 150, 8200)


@sound("booth_ring_door", "the same bell at the same moment, through the south door and down the hall", None, -8., name_of_old="town common booth_ring")
def booth_ring_door():
    # Wood and wired glass keep the edge out, and the corridor holds what is left.
    return hall(d.band(d.band(outdoor_bell(), 170, 1150, 2), 0, 1900, 2), 1.25, .30, 950., .014)


# The mains ----------------------------------------------------------------------------

@sound("tubes", "two tubes where the hall begins: a choke sings at twice the mains and its multiples up to 4 kHz, and the gas fries", None, -9., loop=True)
def tubes():
    t = d.ticks(6.)  # Every tone comes round in it.
    x = np.zeros_like(t)
    for n in range(1, 33):
        # The tin of the lamp answers best where a small loudspeaker still has something.
        tone = 120.*n
        level = n**-.55*(.5 + 1.6*np.exp(-(np.log2(tone/840)/.75)**2) + .7*np.exp(-(np.log2(tone/2300)/.45)**2))
        turn = round(d.random(2, 23))
        x += level*np.sin(2*np.pi*(tone*t + d.random(0, 1)))*(1. + .17*np.sin(2*np.pi*(turn*t/6. + d.random(0, 1))))
    return d.norm(x) + .06*d.norm(d.noise(t, 1900, 6400)*np.abs(np.sin(2*np.pi*60*t))**3)


@sound("mains_out", "the main switch lets go: a hand of iron falls on its stop and bounces, the steel cabinet rings, the choke runs down, the tubes tick as they cool", None, -4.5)
def mains_out():
    x = d.zero(3.2)
    struck(x, .004, 1., [117, 196, 348, 590, 905], .10, 160, 2600, 56., .5)
    struck(x, .004, .55, [1180, 1930, 2870], .024, 900, 5600, 150.)
    struck(x, .057, .36, [196, 348, 590, 1390], .06, 260, 3000, 105.)
    struck(x, .093, .13, [348, 905, 1390, 2100], .03, 400, 3600, 160.)
    t = d.ticks(.7)
    d.add(x, (d.wave(t, 122*np.exp(-1.9*t)) + .4*d.wave(t, 366*np.exp(-1.9*t)))*np.exp(-5.5*t)*d.ramp(t, .002, .1), .01, .16)
    for at, pitch, level in [(.71, 3900, .050), (1.13, 3250, .038), (1.94, 4350, .030)]:
        struck(x, at, level, [pitch, 1.53*pitch], .022, 2400, 8200, 240.)
    return np.tanh(2.1*hall(x, 1.5, .24, 1900.)/np.abs(x).max())


TIN = [98, 145, 180, 271, 482, 771, 1064]  # The downspout, as field.py has it.


@sound("pipe_clip", "the same downspout is pushed back along the brick, and the spring of its clip closes", None, -7.)
def pipe_clip():
    x = d.zero(1.9)
    slide(x, .02, .36, .30, 220, 2400, 34., 271.)
    struck(x, .16, .16, TIN[2:6], .05, 200, 1900, 70.)
    # It is held now, so it rings short. The spring gives way, and then it has it.
    struck(x, .392, .46, TIN, .055, 180, 1800, 60.)
    struck(x, .421, .95, TIN, .070, 180, 2200, 60., .25)
    struck(x, .423, .40, [1840, 2710, 4130], .014, 1300, 6400, 200.)
    # The water in it has to find a new way down.
    t = d.ticks(1.3)
    d.add(x, running(t, 260, 1300, 34.)*d.shape(t, [0., .06, .35, 1.3], [0., 1., .5, 0.]), .47, .055)
    return d.wet(x, .038, .12)


@sound("palm_glass", "a wet palm lands on wired glass, stays, and slips a little", None, -10.)
def palm_glass():
    x = d.zero(2.1)
    # A pane as big as a tray, in putty all round: one short low note.
    struck(x, .012, .62, [121, 207, 293], .042, 120, 900, 80.)
    for n, at in enumerate([.010, .031, .043, .052, .067]):  # The palm, then the fingers.
        t = d.ticks(.22)
        skin = d.noise(t, 420, 2900)*np.exp(-t*95) + .40*d.noise(t, 1500, 6000)*np.exp(-t*42)
        d.add(x, skin*d.ramp(t, .0015, .05), at, .34 if n == 0 else d.random(.06, .12))
    # It holds. Then the water lets it go, by jerks.
    t = d.ticks(.94)
    jerks = d.contour(t, 13., 0., 1.)**2.2
    pitch = d.shape(t, [0., .3, .94], [640., 560., 410.])*d.contour(t, 21., .96, 1.05)
    squeak = d.wave(t, pitch) + .45*d.wave(t, 2*pitch) + .22*d.wave(t, 3*pitch)
    film = d.noise(t, 900, 5200)*d.contour(t, 30., .3, 1.)
    d.add(x, (.16*squeak*jerks + .07*film*(.4 + jerks))*d.shape(t, [0., .07, .5, .8, .94], [0., 1., .7, .5, 0.]), .74)
    return d.wet(x, .0071, .13)


@sound("radio_key", "her thumb on the key of the radio: a rubber cap, a contact, the carrier opens for a moment", None, -8.)
def radio_key():
    x = d.zero(.46)
    struck(x, .004, .5, [820, 1640, 2700], .008, 500, 4200, 260.)
    struck(x, .021, 1., [1480, 2660, 4300], .006, 1400, 7600, 420.)
    t = d.ticks(.26)
    d.add(x, d.band(np.tanh(1.6*d.noise(t, 420, 3400)), 340, 3300)*np.exp(-t*15)*d.ramp(t, .003, .05), .045, .26)
    return x


@sound("radio_off", "the key comes up, and the carrier falls shut", None, -9.)
def radio_off():
    x = d.zero(.36)
    t = d.ticks(.075)
    d.add(x, d.band(np.tanh(1.6*d.noise(t, 420, 3400)), 340, 3300)*d.ramp(t, .002, .004), .004, .34)
    struck(x, .082, .8, [1310, 2380, 3900], .007, 1200, 6400, 380.)
    struck(x, .10, .3, [760, 1500], .008, 500, 3600, 280.)
    return x


@sound("blanket_unfold", "a heavy wool blanket: taken up, opened twice in the air, laid down", None, -10.)
def blanket_unfold():
    x = d.zero(2.9)
    slide(x, .02, .42, .20, 300, 3400, 26.)
    for at, strength in [(.52, 1.), (1.12, .72)]:
        t = d.ticks(.46)
        flap = d.noise(t, 90, 780, 1)*d.shape(t, [0., .05, .12, .24, .46], [0., .5, 1., .35, 0.])
        flap += .30*d.noise(t, 700, 3600, 1)*d.shape(t, [0., .08, .14, .30, .46], [0., .6, 1., .2, 0.])
        d.add(x, flap*d.contour(t, 40., .5, 1.), at, .55*strength)
    slide(x, 1.72, .85, .16, 220, 2600, 13.)
    t = d.ticks(.3)
    d.add(x, d.noise(t, 60, 340)*np.exp(-t*15)*d.ramp(t, .02, .1), 1.80, .34)
    return x


@sound("blanket_lay", "folded wool is put down on canvas", None, -13.)
def blanket_lay():
    x = d.zero(.8)
    slide(x, .0, .30, .12, 260, 2600, 18.)
    t = d.ticks(.34)
    d.add(x, d.noise(t, 60, 420)*np.exp(-t*17)*d.ramp(t, .012, .1), .22, .5)
    slide(x, .30, .34, .08, 300, 2400, 16.)
    return x


@sound("cup_down", "a china cup is set down upside down on wool, its rim first", None, -12.)
def cup_down():
    x = d.zero(.6)
    struck(x, .01, .5, [1180, 2470, 3910], .020, 900, 5200, 260.)
    struck(x, .075, .9, [1140, 2390, 3830], .034, 700, 4200, 220., .1)
    slide(x, .08, .12, .03, 400, 2600, 30.)
    return x


@sound("receiver_up", "a receiver is lifted off its fork, the same recipe as on the desk", None, -9.)
def receiver_up(): return equipment.handset(True)


@sound("receiver_down", "a receiver is laid on its fork, and the fork goes down with it", None, -9.)
def receiver_down(): return equipment.handset(False)


# What is heard over the red line ----------------------------------------------------------
# The bracketed sounds of lines.json, by their cue. They lie on the same wire as the voices.

def wire_(x, hiss=.010, seconds=9.):
    """A carbon capsule and nine kilometres of wire. After so many seconds she has heard enough."""
    x = x[:round(seconds*d.SR)]
    t = np.arange(len(x))/d.SR
    x = d.norm(d.band(x, 240, 3700, 3))
    x = d.band(np.tanh(.42*x)/.42, 0, 3900, 3)
    return (x + 4.*hiss*d.noise(t, 300, 3300))*d.ramp(t, .03, .16)


def lapping(t, strength=1., often=2.1):
    """Water that stands in a room and cannot get out."""
    x = .55*d.noise(t, 300, 1700)*d.contour(t, often, 0., 1.)**2 + .8*d.noise(t, 90, 460)*d.contour(t, 1.2, .1, .8)
    for _ in range(max(1, round(t[-1]*1.7))):
        k = d.ticks(.13)
        d.add(x, d.wave(k, d.random(430, 980)*(1. + .8*k/.13))*np.exp(-k*32)*d.ramp(k, .004, .03), d.random(0., max(.1, t[-1] - .2)), d.random(.25, .8))
    return x*strength


def humming(t, pitch):
    """A transformer under water."""
    x = sum(d.wave(t, pitch*n, n*.7)*a for n, a in ((2, 1.), (3, .30), (4, .62), (6, .34), (8, .20), (10, .12)))
    return x*(1. + .16*d.contour(t, 7., -1., 1.)) + .16*d.noise(t, 500, 2600)*np.maximum(0., d.wave(t, pitch*2))**3


@sound("line/hum", "red line: water in the switch room, a transformer below it", None, -13.)
def line_hum():
    t = d.ticks(3.6)
    return wire_(lapping(t, .75) + .55*humming(t, 60.*d.contour(t, .8, .995, 1.005))*d.shape(t, [0., .9, 3.6], [.5, 1., 1.]))


@sound("line/spark", "red line: the hum climbs, one arc and two small ones, then only water", None, -9.5)
def line_spark():
    t = d.ticks(4.4)
    x = lapping(t, .6)
    rise = d.shape(t, [0., 1.2, 1.95, 1.96, 4.4], [60., 66., 83., 60., 60.])
    x += .62*humming(t, rise)*d.shape(t, [0., 1.3, 1.95, 1.96, 4.4], [.7, 1.1, 2.0, 0., 0.])
    for at, strength in ((1.95, 7.), (2.09, 2.6), (2.16, 1.5)):
        k = d.ticks(.16)
        d.add(x, d.noise(k, 380, 6200)*np.exp(-k*46)*d.ramp(k, .0004, .03), at, strength)
    return wire_(hall(x, 1.1, .22), seconds=4.3)


@sound("line/hall_water", "red line: water in an empty hall, thirty metres long", None, -14.)
def line_hall_water():
    return wire_(hall(lapping(d.ticks(2.7), 1., 1.5), 2.1, .85, 1900.), seconds=3.4)


@sound("line/screen", "red line: a screen door slaps, two rooms away", None, -9.)
def line_screen():
    x = d.zero(1.7)
    for at, strength in ((.24, 1.), (.40, .50), (.51, .24), (.59, .10)):
        struck(x, at, strength, [168, 337, 612, 1130, 1880], .024, 240, 3400, 85.)
    return wire_(hall(x, .7, .5, 1700.), .014, seconds=1.9)


@sound("line/platter", "red line: a heavy platter on a kitchen floor, one shard that turns round until it lies", None, -8.)
def line_platter():
    x = d.zero(2.4)
    struck(x, .22, 1., [610, 1290, 2140, 3230], .035, 500, 5200, 70.)
    for n in range(19):
        struck(x, .23 + .38*d.random(0., 1.)**2, d.random(.15, .6), np.array([1240, 2070, 2930, 3560])*d.random(.75, 1.35), d.random(.02, .06), 1100, 6500, 190.)
    at, step = .74, .125
    while step > .017:
        struck(x, at, .30*(step/.125)**.5, [1530, 2690, 3400], .022, 1300, 5200, 260.)
        at, step = at + step, step*.86
    return wire_(hall(x, .6, .4, 2400.), .014, seconds=2.5)


@sound("line/stair", "red line: one step of a stair cries under a foot, and again when the foot leaves it", None, -8.)
def line_stair():
    x = d.zero(2.1)
    struck(x, .18, .50, [128, 246, 410], .05, 140, 900, 60., .4)
    creak(x, .24, .74, .85, 330, 420)
    creak(x, 1.30, .34, .34, 430, 520)
    return wire_(hall(x, .8, .45, 1700.), .014, seconds=2.2)


@sound("line/stair_up", "red line: a step cries, and then the next one, higher and nearer", None, -8.)
def line_stair_up():
    x = d.zero(3.5)
    for at, pitch, strength in ((.20, 330, .55), (1.78, 395, 1.)):
        struck(x, at, .55*strength, [128, 246, 410], .05, 140, 900, 60., .4)
        creak(x, at + .06, .78, .85*strength, pitch, pitch + 50)
    return wire_(hall(x, .8, .40, 1800.), .014, seconds=3.6)


@sound("line/stair_down", "red line: three steps of the same stair cry one after the other, each lower and farther away", None, -8.)
def line_stair_down():
    x = d.zero(4.4)
    for n, (at, pitch) in enumerate(((.20, 330), (1.55, 287), (2.90, 249))):
        one = d.zero(1.3)
        struck(one, .02, .50, [128, 246, 410], .05, 140, 900, 60., .4)
        creak(one, .08, .74, .85, pitch, pitch + 70)
        d.add(x, wire.far(one, .95 - .17*n), at, 1.)
    return wire_(hall(x, .8, .45, 1700.), .014, seconds=4.5)


def of_the_house(name):
    """The strokes of a sound that the player makes in Alice's house later on, to the last one."""
    import importlib.util
    file = ROOT / "tools/town/house/sounds.py"
    spec = importlib.util.spec_from_file_location("house_sounds", file)
    house = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(house)
    d.seed("house " + name)
    return house.ALL[name][0]()[0]


@sound("line/drawer", "red line: the drawer of tools/town/house/sounds.py stroke for stroke, two rooms away", None, -8.)
def line_drawer():
    x = np.concatenate((d.zero(.25), of_the_house("drawer")))
    return wire_(hall(x, .6, .35, 2400.), .014, seconds=2.6)


@sound("line/handle", "red line: a door knob is turned slowly as far as it goes, and held there", None, -11.)
def line_handle():
    x = d.zero(1.9)
    slide(x, .16, .92, .12, 420, 3000, 17., 1130.)
    creak(x, .30, .60, .22, 620, 760)
    struck(x, 1.12, .9, [590, 1240, 2260, 3080], .018, 500, 4600, 170.)
    return wire_(hall(x, .4, .25), .016, seconds=2.0)


@sound("line/breath_old", "beige line: an old woman breathes twice, close to the mouthpiece", None, -12.)
def line_breath():
    x = d.zero(4.7)
    for at, seconds, lo, hi, strength in ((.15, 1.05, 760, 3300, .62), (1.38, 1.15, 330, 1900, 1.), (2.95, .92, 820, 3300, .55), (4.02, .60, 330, 1800, .7)):
        t = d.ticks(seconds)
        air = d.noise(t, lo, hi, 1)*np.sin(np.pi*(t/seconds)**(.8 if lo > 500 else .55))**1.4*d.contour(t, 13., .72, 1.)
        air += .16*d.ring(air*.05, d.random(690, 840), .010)  # There is something in her chest.
        d.add(x, air, at, strength)
    return wire_(x, .013)


@sound("line/knocks_soft", "red line: three knocks with one knuckle on a cottage door, heard from upstairs", None, -9.)
def line_knocks():
    x = d.zero(2.3)
    for at, strength in ((.28, .82), (.80, .74), (1.34, .9)):
        struck(x, at, strength, [212, 371, 588, 940], .034, 220, 1700, 75., .3)
    return wire_(hall(x, .7, .55, 1500.), .014, seconds=2.4)


@sound("line/chain", "red line: a door chain is pushed along its rail, falls out and swings against the wood", None, -9.)
def line_chain():
    x = d.zero(2.)
    for n in range(17):
        struck(x, .16 + .030*n + d.random(0., .012), d.random(.12, .34), np.array([1720, 2630, 3480])*d.random(.85, 1.15), .012, 1400, 6200, 300.)
    slide(x, .16, .52, .10, 900, 4200, 40., 1900.)
    for at, strength in ((.74, 1.), (.98, .42), (1.17, .24), (1.32, .12)):
        struck(x, at, .55*strength, [233, 480, 860], .020, 260, 2200, 120.)
        for n in range(3):
            struck(x, at + .012*n, .4*strength, np.array([1610, 2480, 3390])*d.random(.9, 1.1), .018, 1300, 5800, 260.)
    return wire_(hall(x, .5, .35), .014, seconds=2.1)


@sound("line/cup", "red line: a wall heater ticks, somebody lifts a cup, turns it over and sets it down on its rim", None, -10.)
def line_cup():
    x = d.zero(4.4)
    for at in (.12, .55, 1.06, 1.38, 2.04, 2.61, 3.43, 4.02):
        struck(x, at, d.random(.20, .34), np.array([1190, 2140, 3300])*d.random(.96, 1.04), .012, 1000, 4600, 330.)
    struck(x, 1.55, .32, [1180, 2470, 3580], .05, 900, 5200, 240.)
    slide(x, 1.6, .42, .035, 700, 3000, 22.)
    struck(x, 2.86, .85, [1140, 2390, 3510], .045, 700, 4600, 200.)
    struck(x, 2.94, .30, [1150, 2410, 3530], .030, 700, 4600, 230.)
    return wire_(hall(x, .45, .35, 2600.), .016, seconds=4.4)


@sound("line/drown", "beige line: water comes into the cable, two gulps, and the line is dead", None, -11.)
def line_drown():
    t = d.ticks(2.15)
    x = lapping(t, 1., 3.4)*d.shape(t, [0., .8, 1.8, 2.15], [.25, 1., 1.6, 1.5])
    x += d.noise(t, 260, 820)*d.contour(t, 12., 0., 1.)**3*d.shape(t, [0., .5, 2.15], [0., .8, 1.8])
    for at, pitch in ((1.12, 300), (1.62, 250)):
        k = d.ticks(.36)
        d.add(x, d.wave(k, pitch*(1. + 1.1*(k/.36)**2))*np.sin(np.pi*k/.36), at, 1.5)
    x = np.concatenate((x*d.ramp(t, .1, .004), d.zero(.02)))
    return wire_(x, .012)


@sound("line/hammer", "red line: a bed iron on a water pipe, five times, and water that comes down steps", None, -9.)
def line_hammer():
    x = d.zero(3.9)
    for at, strength in ((.18, .9), (.71, 1.), (1.20, .86), (2.02, 1.), (2.50, .94)):
        struck(x, at, strength, [388, 731, 1284, 1990, 2870], .16, 300, 4200, 80.)
    t = d.ticks(3.9)
    fall = d.noise(t, 380, 3000, 1)*d.contour(t, 9., .5, 1.) + .7*d.noise(t, 200, 900)*d.contour(t, 5., .2, 1.)
    return wire_(hall(x + .13*fall*d.shape(t, [0., 1.6, 3.9], [.5, 1., 1.3]), 1.3, .42, 1900.), seconds=4.1)


@sound("line/cells", "red line: a barred door rolls and strikes its stop, then the next one, then the third, each nearer", None, -8.)
def line_cells():
    x = d.zero(5.6)
    for at, strength in ((.10, .42), (1.78, .64), (3.46, 1.)):
        t = d.ticks(1.12)
        roll = d.noise(t, 210, 1500, 1)*(.45 + .55*np.maximum(0., d.wave(t, d.shape(t, [0., 1.12], [9., 15.])))**2)
        roll += .4*d.ring(roll*.03, 610, .03)
        d.add(x, roll*np.sin(np.pi*(t/1.12)**1.5).clip(0)**.6, at, .20*strength)
        struck(x, at + 1.13, strength, [244, 431, 768, 1340, 2210], .15, 200, 3400, 60., .5)
        struck(x, at + 1.20, .24*strength, [890, 1710, 2700], .04, 700, 4200, 150.)
    return wire_(hall(x, 1.6, .55, 1700.), seconds=5.9)


@sound("line/under", "red line: a cell full of water, and something that knocks slowly behind a wet blanket", None, -12.)
def line_under():
    t = d.ticks(4.6)
    x = d.band(lapping(t, .55, 1.3), 80, 620, 2)
    for at in (.52, 1.86, 3.24):
        struck(x, at, 1.5, [118, 242, 366], .075, 110, 520, 36., .5)
    return wire_(d.band(hall(x, 1.2, .6, 700.), 80, 760, 2), .016, 4.6)


@sound("line/kitchen", "red line: a gate squeaks and falls to, a stove is lit, a pencil writes six words", None, -10.)
def line_kitchen():
    x = d.zero(5.2)
    creak(x, .10, .52, .50, 540, 640)
    struck(x, .74, .75, [310, 640, 1180, 2100], .05, 280, 3600, 90.)
    for at in (1.72, 1.94, 2.13):
        struck(x, at, .34, [1840, 2960], .006, 1500, 6200, 420.)
    t = d.ticks(1.05)
    d.add(x, d.noise(t, 130, 900, 1)*d.shape(t, [0., .05, .22, 1.05], [0., 1., .28, .16])*d.ramp(t, .01, .3), 2.17, .62)
    at = 3.30
    for word in range(6):
        for _ in range(int(d.random(2, 5))):
            seconds = d.random(.045, .085)
            slide(x, at, seconds, .16, 1300, 4300, 60.)
            at += seconds + d.random(.004, .02)
        at += d.random(.05, .10)
    return wire_(x, .014)


@sound("line/chair", "red line: a kitchen chair is pushed back over boards", None, -8.)
def line_chair():
    x = d.zero(1.7)
    creak(x, .20, .52, .9, 205, 260)
    slide(x, .18, .60, .24, 260, 2100, 34., 520.)
    creak(x, .74, .20, .40, 270, 330)
    struck(x, .93, .42, [176, 330, 560], .035, 180, 1500, 90., .3)
    return wire_(hall(x, .45, .30), .014, seconds=1.8)


@sound("line/valley", "red line: everybody who has called tonight speaks at once; the water comes, and one after another stops in the middle of a word", None, -10.)
def line_valley():
    folder = OUT.parent/"vo"
    lines = json.loads((OUT.parents[2]/"town/lines.json").read_text())
    here = [row["id"] for rows in lines.values() for row in rows if row["channel"] in ("phone", "red") and row.get("speaker") not in ("", "Voice", "You", None) and (folder/f"{row['id']}.ogg").exists()]
    here = [id for id in here if id != "t_owen_red_0"]
    x = d.zero(8.2)
    last = 6.3  # Owen's.
    for n in range(22):
        ends = 1.9 + (last - 1.9)*(n/21)**.8
        at = 0.
        while at < ends:
            id = "t_owen_red_0" if n == 21 and at > 3.6 else here[int(d.random(0, len(here) - .01))]
            take, rate = sf.read(folder/f"{id}.ogg")
            take = signal.resample_poly(take, d.SR, rate) if rate != d.SR else take
            if at == 0.:
                take = take[round(d.random(.2, .8)*d.SR):]
            take = take[:max(0, round((ends - at)*d.SR))]
            if len(take) < 200:
                break
            t = np.arange(len(take))/d.SR
            d.add(x, take*d.ramp(t, .02, .003), at, d.random(.55, 1.)*(1.25 if n > 18 else 1.))
            at += len(take)/d.SR + d.random(.05, .3)
    t = np.arange(len(x))/d.SR
    x = d.norm(x)*.8 + lapping(t, 1., 2.4)*d.shape(t, [0., 1.6, 5., 6.4, 7.6, 8.2], [0., .10, .55, .60, .35, 0.])
    return wire_(x, .008)


# In the school. Nobody is there who could push them back.

@sound("chair_far", "a small steel chair on lino, at the other end of the corridor", None, -9.)
def chair_far():
    x = d.zero(1.1)
    creak(x, .04, .34, .8, 410, 520)
    slide(x, .02, .42, .30, 500, 3600, 46., 930.)
    struck(x, .47, .35, [540, 1090, 1980], .03, 500, 4000, 150.)
    return hall(x, 2.1, .95, 1700., .034)


@sound("chair_right", "another one, behind a classroom door", None, -9.)
def chair_right():
    x = d.zero(1.2)
    creak(x, .05, .42, .9, 330, 420)
    slide(x, .03, .50, .30, 420, 2800, 38., 760.)
    struck(x, .57, .32, [430, 870, 1650], .03, 400, 3000, 140.)
    return hall(d.band(x, 90, 1700, 1), 1.3, .5, 1500., .021)


@sound("chair_up", "another one, on the floor above", None, -9.)
def chair_up():
    x = d.zero(1.2)
    creak(x, .05, .40, .7, 300, 380)
    slide(x, .03, .52, .45, 90, 900, 34.)
    struck(x, .58, 1., [74, 133, 218], .07, 70, 600, 50., .6)
    return hall(d.band(x, 50, 620, 2), 1.4, .4, 700., .018)


# ---------------------------------------------------------------------------------------

def finish(x, rms, peak, loop):
    if not np.isfinite(x).all() or np.abs(x).max() < 1e-6:
        raise ValueError("Invalid or silent")
    if not loop:  # Nothing of the end that nobody could hear.
        loud = np.flatnonzero(np.abs(x) > d.db(-64)*np.abs(x).max())
        x = x[:loud[-1] + round(.03*d.SR)]
    if rms is None:  # Only the peak counts for something this short.
        t = np.arange(len(x))/d.SR
        return x*(1. if loop else d.ramp(t, .002, .03))/np.abs(x).max()*d.db(peak)
    return d.master(x, rms, peak, loop)


# What she carries --------------------------------------------------------------------------

@sound("blow_air", "an arm goes back, a wet sleeve, and two pounds of iron come forward through the air", None, -15.)
def blow_air():
    x = d.zero(.62)
    t = d.ticks(.13)
    d.add(x, d.noise(t, 420, 3600)*np.sin(np.pi*t/.13)**1.5*d.contour(t, 60., .2, 1.), 0., .10)
    # The iron is a hand's breadth wide at its claw: a low breath that rises and falls with its speed.
    t = d.ticks(.40)
    fast = d.shape(t, [0., .11, .15, .24, .40], [0., .85, 1., .30, 0.])
    for low, high, gain in ((140, 420, .8), (380, 1100, 1.), (900, 2600, .5)):
        d.add(x, d.norm(d.noise(t, low, high))*fast**(1.+low/500.)*d.contour(t, 34., .55, 1.), .06, gain)
    return x


# When something goes wrong -----------------------------------------------------------------

@sound("keys", "the beige telephone: four of its keys go down, one after the other, without haste", None, -9.)
def keys():
    x = d.zero(2.4)
    for at in (.24, .69, 1.12, 1.68):
        d.add(x, equipment.dial_key(), at, d.random(.86, 1.))
    return x


def shower(t, strength=1.):
    """Rain on wet boards, as a capsule hears it that somebody carries through it."""
    x = .5*d.noise(t, 500, 3400)*d.contour(t, 11., .55, 1.)
    for _ in range(round(t[-1]*19)):
        struck(x, d.random(0., max(.1, t[-1] - .1)), d.random(.10, .42), np.array([740, 1370, 2240])*d.random(.7, 1.3), .008, 600, 3600, 260.)
    return x*strength


@sound("line/planks", "red line: rain on a walkway, four slow steps over boards, the last one gives a little", None, -9.5)
def line_planks():
    t = d.ticks(5.2)
    x = shower(t, .17)
    for at, strength in ((.55, .72), (1.62, .80), (2.72, .86), (3.98, 1.)):
        d.add(x, d.norm(planks()), at, strength)
    creak(x, 1.74, .34, .16, 260, 330)
    creak(x, 4.14, .78, .42, 215, 345)
    return wire_(hall(x, .5, .16), .013, 5.1)


@sound("line/river", "red line: a foot that finds no board, nothing for a second, and then the river, first from above and then from below", None, -7.5)
def line_river():
    t = d.ticks(6.6)
    above = d.shape(t, [0., 1.50, 1.56, 6.6], [1., 1., 0., 0.])
    x = shower(t, .20)*above
    struck(x, .30, 1., [262, 431, 790, 1370, 2290], .040, 240, 4200, 74., .4)  # The edge of the last one.
    slide(x, .34, .20, .42, 420, 3400, 48.)
    struck(x, .62, .34, [590, 1190, 2350], .024, 500, 4300, 150.)  # Something of hers against a post.
    k = d.ticks(1.5)
    d.add(x, d.noise(k, 260, 3600, 1)*np.exp(-k*3.4)*d.contour(k, 24., .45, 1.)*d.ramp(k, .003, .3), 1.50, 2.1)
    struck(x, 1.50, 1.6, [250, 390, 560], .07, 240, 1500, 26., .4)
    under = d.ticks(4.9)
    d.add(x, d.noise(under, 240, 620, 2)*d.contour(under, 3.2, .35, 1.)*d.shape(under, [0., .35, 2.6, 4.9], [0., 1., .8, .25]), 1.66, .62)
    bubbles(x, 1.72, 3.6, 1.1, 90, 250, 760)
    return wire_(x, .010, 6.4)


@sound("line/ring_far", "red line: the red telephone rings in the station, twice, heard through its own line from the other end", None, -9.)
def line_ring_far():
    x = d.zero(6.9)
    for at in (.35, 3.75):
        d.add(x, d.norm(equipment.telephone(True)), at, .9)
    return wire_(hall(x, 1.5, 1.1, 1500., .02), .016, 6.7)


@sound("line/picked_up", "red line: the receiver is lifted; a clock, rain on a window, somebody who breathes in and listens", None, -12.)
def line_picked_up():
    x = d.zero(4.2)
    d.add(x, d.norm(equipment.handset(True)), .12, 1.)
    t = np.arange(len(x))/d.SR
    x += .055*d.noise(t, 420, 2600)*d.contour(t, 8., .5, 1.)*d.shape(t, [0., .4, .8, 4.2], [0., 0., 1., 1.])
    for at in (.95, 1.95, 2.95, 3.95):
        struck(x, at, .10, [1480, 2620], .007, 1200, 4400, 420.)
    k = d.ticks(1.05)
    d.add(x, d.noise(k, 640, 2700, 1)*np.sin(np.pi*(k/1.05)**.8).clip(0)**1.5*d.contour(k, 13., .7, 1.), 1.35, .30)
    return wire_(x, .013, 4.1)


@sound("line/laid_down", "red line: the receiver goes back into its cradle, and nobody is there any more", None, -9.)
def line_laid_down():
    x = d.zero(2.4)
    d.add(x, d.norm(equipment.handset(False)), .42, 1.)
    y = wire_(x, .014, 2.4)
    t = np.arange(len(y))/d.SR
    return y*d.shape(t, [0., .97, .985, 2.4], [1., 1., 0., 0.])  # The line goes with it.


# Not on any line. This is what she hears herself, and it ends when she does.

def heart(x, at, strength):
    """Two beats of one's own heart, felt more than heard."""
    for late, level in ((0., 1.), (.19, .62)):
        t = d.ticks(.30)
        d.add(x, d.wave(t, 64*(1. + .7*np.exp(-t*30)))*np.exp(-t*15)*d.ramp(t, .006, .06) + .20*d.noise(t, 60, 260)*np.exp(-t*20), at + late, strength*level)


@sound("died_shock", "the hum closes round her and breaks off, a high tone in the ears, the heart beats twice and stops", None, -5.)
def died_shock():
    x = d.zero(3.6)
    t = d.ticks(.52)
    grip = np.tanh(3.*humming(t, 60.*np.ones_like(t))) + .9*d.noise(t, 700, 6800)*np.maximum(0., d.wave(t, 120.*np.ones_like(t)))**2
    d.add(x, grip*d.ramp(t, .002, .004), .0, 1.)
    struck(x, .52, 1.2, [310, 640, 1430], .03, 300, 6000, 60., .6)
    t = d.ticks(2.9)
    d.add(x, d.wave(t, 3170.*np.ones_like(t))*d.shape(t, [0., .05, .8, 2.9], [0., 1., .55, 0.]), .60, .050)
    heart(x, 1.02, .85)
    heart(x, 2.04, .55)
    return x


@sound("died_fall", "a board goes, air for a second, and the river, which closes over her", None, -5.)
def died_fall():
    x = d.zero(4.4)
    struck(x, .01, 1., [196, 344, 701, 1290, 2310], .045, 180, 5200, 70., .5)
    slide(x, .05, .22, .4, 300, 3600, 44.)
    t = d.ticks(1.05)
    d.add(x, d.noise(t, 240, 1900, 1)*(t/1.05)**1.6*d.contour(t, 9., .7, 1.)*d.ramp(t, .1, .01), .16, .55)
    k = d.ticks(1.3)
    d.add(x, d.noise(k, 60, 6200, 1)*np.exp(-k*4.6)*d.ramp(k, .002, .3), 1.21, 2.0)
    struck(x, 1.21, 1.9, [62, 97, 148], .13, 60, 900, 18., 1.1)
    under = d.ticks(3.)
    d.add(x, d.noise(under, 50, 300, 2)*d.contour(under, 2.6, .4, 1.)*d.shape(under, [0., .25, 1.6, 3.], [0., 1., .7, 0.]), 1.38, 1.0)
    bubbles(x, 1.40, 2.2, .55, 80, 170, 620)
    heart(x, 2.9, .5)
    return x


@sound("died_water", "the water reaches the ceiling; two gulps, everything far away, the heart beats twice and stops", None, -6.)
def died_water():
    x = d.zero(4.4)
    t = d.ticks(1.1)
    d.add(x, (d.noise(t, 200, 3800)*d.contour(t, 14., .1, 1.)**2 + .8*d.noise(t, 90, 500)*d.contour(t, 5., .2, 1.))*d.shape(t, [0., .2, .85, 1.1], [.4, 1., 1.5, 0.])*d.ramp(t, .01, .03), 0., .9)
    under = d.ticks(3.4)
    d.add(x, d.noise(under, 45, 260, 2)*d.contour(under, 2.2, .45, 1.)*d.shape(under, [0., .2, 2.2, 3.4], [0., 1., .7, 0.]), .95, 1.1)
    for at, pitch in ((1.12, 235), (1.71, 188)):
        k = d.ticks(.42)
        d.add(x, d.wave(k, pitch*(1. + 1.0*(k/.42)**2))*np.sin(np.pi*k/.42), at, .55)
    bubbles(x, 1.05, 2.0, .42, 70, 170, 700)
    heart(x, 2.35, .8)
    heart(x, 3.50, .45)
    return x


@sound("died_kit", "a chair behind her is pushed back over the boards, two steps, and the light goes out", None, -6.)
def died_kit():
    x = d.zero(3.2)
    creak(x, .04, .52, .62, 205, 262)
    slide(x, .02, .62, .30, 220, 2600, 34., 520.)
    struck(x, .80, .52, [148, 296, 540], .04, 140, 1500, 80., .5)
    for at, strength in ((1.42, .85), (2.02, 1.)):
        town.weight(x, at, .62*strength, 74, 17)
        struck(x, at, .34*strength, [104, 187, 342, 610], .05, 110, 1500, 90.)
    struck(x, 2.42, .30, [1450, 2630, 4100], .008, 1100, 6800, 300.)  # The switch of the lamp.
    return hall(x, .4, .16)


@sound("died_valley", "the dam: a long way off, then under the floor, then the windows, and nothing", None, -4.5)
def died_valley():
    x = d.zero(4.1)
    t = d.ticks(3.0)
    comes = d.shape(t, [0., 1.2, 2.3, 2.96, 3.0], [.05, .28, .8, 1.5, 0.])
    d.add(x, (d.noise(t, 32, 210, 1)*d.contour(t, 5., .6, 1.) + .55*d.noise(t, 200, 2600, 1)*(t/3.)**2.4*d.contour(t, 12., .5, 1.))*comes, 0., 1.)
    at = 1.5
    while at < 2.86:
        struck(x, at, .15 + .5*(at - 1.5)/1.4, np.array([92, 171, 330, 618])*d.random(.8, 1.3), .06, 90, 1800, 50., .3)
        at += d.random(.06, .24)
    for n in range(26):
        struck(x, 2.55 + .40*d.random()**.7, d.random(.12, .42), np.array([1650, 2860, 4400])*d.random(.7, 1.3), .02, 1300, 7600, 150.)
    return x


@sound("line/wading", "red line: a river in the rain, close by; five slow steps into it, each one deeper", None, -9.5)
def line_wading():
    t = d.ticks(5.6)
    x = shower(t, .15) + .30*running(t, 160, 900, 2.)
    for at, deep, strength in ((.50, 0., .70), (1.55, 0., .80), (2.65, 1., .90), (3.80, 1., 1.), (4.70, 1., .95)):
        d.add(x, d.norm(wade(deep)), at, strength)
    return wire_(x, .013, 5.4)


@sound("line/current", "red line: gravel goes from under a foot, the current takes her, and then the river from below", None, -7.5)
def line_current():
    t = d.ticks(6.2)
    above = d.shape(t, [0., 1.05, 1.30, 6.2], [1., 1., 0., 0.])
    x = (shower(t, .15) + .30*running(t, 160, 900, 2.))*above
    slide(x, .12, .60, .55, 180, 1900, 30.)
    k = d.ticks(1.4)
    d.add(x, d.noise(k, 220, 3200, 1)*d.shape(k, [0., .15, .60, 1.4], [0., 1., .55, 0.])*d.contour(k, 18., .45, 1.), .45, 1.8)
    under = d.ticks(4.9)
    d.add(x, d.noise(under, 240, 620, 2)*d.contour(under, 3.2, .35, 1.)*d.shape(under, [0., .35, 2.6, 4.9], [0., 1., .8, .25]), 1.15, .62)
    bubbles(x, 1.25, 3.5, 1.1, 90, 250, 760)
    return wire_(x, .010, 6.)


@sound("died_river", "gravel goes from under her, the current has her by the legs, and the river closes over her", None, -5.)
def died_river():
    x = d.zero(4.4)
    slide(x, .01, .50, .60, 120, 2400, 30.)
    t = d.ticks(1.25)
    d.add(x, d.noise(t, 120, 3400, 1)*d.shape(t, [0., .5, 1.1, 1.25], [.15, .7, 1.4, 0.])*d.contour(t, 10., .3, 1.), .10, 1.)
    struck(x, 1.24, 1.5, [58, 92, 140], .13, 55, 800, 18., 1.1)
    under = d.ticks(3.)
    d.add(x, d.noise(under, 50, 300, 2)*d.contour(under, 2.6, .4, 1.)*d.shape(under, [0., .25, 1.6, 3.], [0., 1., .7, 0.]), 1.38, 1.0)
    bubbles(x, 1.40, 2.2, .55, 80, 170, 620)
    heart(x, 2.9, .5)
    return x


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="Beginnings of names")
    options = parser.parse_args()
    for folder in ("step", "line"):
        (OUT/folder).mkdir(parents=True, exist_ok=True)
    register = OUT / "register.json"
    known = json.loads(register.read_text()) if register.exists() else {}
    for name, (recipe, rms, peak, loop, how, chance) in SOUNDS.items():
        if options.names and not name.startswith(tuple(options.names)) and (OUT/f"{name}.ogg").exists():
            continue
        d.seed(chance)
        x = finish(recipe(), rms, peak, loop)
        d.write(OUT/f"{name}.ogg", x)
        known[name] = {"made": how, "loop": loop, "seconds": round(len(x)/d.SR, 3)}
        print(f"{name:18s} {len(x)/d.SR:6.2f} s", flush=True)
    known = {name: known[name] for name in sorted(known) if name in SOUNDS}
    register.write_text(json.dumps(known, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
