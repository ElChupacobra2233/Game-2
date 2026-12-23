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

import dsp as d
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


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="Beginnings of names")
    options = parser.parse_args()
    (OUT/"step").mkdir(parents=True, exist_ok=True)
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
