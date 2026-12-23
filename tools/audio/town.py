"""Boots on the ground of the town, and the clocks that jump. Made like field.py, from nothing.

python3 tools/audio/town.py [NAME ...]     writes game/sound/town/step/*.ogg and game/sound/town/clack*.ogg
"""
from __future__ import annotations

import argparse

import dsp as d
import equipment
import field
import numpy as np

TAKES = 4


def weight(x, at, strength, low=88., decay=27.):
    """What a heel puts into any ground: a short push far below the noise of it."""
    t = d.ticks(.17)
    push = d.wave(t, low*d.random(.93, 1.08)*(1 + .5*np.exp(-88*t)))*np.exp(-t*decay)
    push += .55*d.noise(t, 48, 210)*np.exp(-t*24)
    d.add(x, push*d.ramp(t, .0035, .04), at, strength)


def parts():
    """Heel, and the ball of the foot after it. No two of them at the same distance."""
    heel = d.random(.010, .020)
    return [(heel, 1.), (heel + d.random(.105, .160), d.random(.55, .80))]


def grains(x, at, strength, count, sizes, spread, lo, hi, last=.024):
    """Loose stuff that is pushed aside: many small hits, dense first and thin afterwards."""
    for _ in range(count):
        t = d.ticks(d.random(.006, last))
        size = d.random(*sizes)
        stone = d.wave(t, d.random(lo, hi)/size)*np.exp(-t*d.random(190, 520)*size**-.4)
        stone += .8*d.noise(t, 900, 7800)*np.exp(-t*d.random(300, 900))
        d.add(x, stone*d.ramp(t, .0004, .004), at + spread*d.random()**1.9, strength*size*d.random(.25, 1.))


def gravel():
    x = d.zero(.52)
    for at, strength in parts():
        weight(x, at, .34*strength)
        t = d.ticks(.2)
        crush = d.noise(t, 700, 5200)*d.contour(t, 90, .1, 1.)*np.exp(-t*d.random(17, 25))
        crush += .5*d.noise(t, 260, 900)*np.exp(-t*30)
        d.add(x, crush*d.ramp(t, .004, .06), at, .26*strength)
        grains(x, at, .20*strength, 64, (.6, 1.8), .17, 1500, 4100)
    grains(x, .27, .07, 11, (.5, 1.2), .17, 1900, 4600)
    return d.band(x, 52, 8200)


def asphalt():
    x = d.zero(.44)
    for at, strength in parts():
        weight(x, at, .6*strength, 96)
        t = d.ticks(.1)
        grit = d.noise(t, 900, 4800)*np.exp(-t*d.random(42, 60)) + .6*d.noise(t, 300, 1100)*np.exp(-t*46)
        d.add(x, grit*d.ramp(t, .0015, .03), at, .27*strength)
        grains(x, at, .055*strength, 13, (.4, .9), .09, 1900, 4400)
        # The road is wet all night: a thin sheet leaves the sole.
        t = d.ticks(.12)
        sheet = d.noise(t, 1500, 6200)*d.contour(t, 80, .1, 1.)*np.exp(-t*34)
        d.add(x, sheet*d.ramp(t, .006, .05), at + .012, .11*strength)
    return d.band(x, 52, 7000)


def wood():
    x = d.zero(.56)
    for at, strength in parts():
        weight(x, at, .55*strength, 82, 19)
        t = d.ticks(.3)
        board = d.modes(t, np.array([118, 187, 263, 402, 611, 905])*d.random(.92, 1.1), .062, .02, .42)
        board += .4*d.noise(t, 200, 1900)*np.exp(-t*85)
        d.add(x, board*d.ramp(t, .0012, .05), at, .42*strength)
    if d.random() < .7:
        # One nail gives.
        t = d.ticks(.19)
        pitch = d.random(410, 640)
        nail = d.wave(t, pitch*(1 + .24*d.contour(t, 26, 0., 1.)))*d.contour(t, 60, .0, 1.)
        d.add(x, nail*d.ramp(t, .03, .08), .19 + d.random(0., .06), .05)
    return d.wet(d.band(x, 48, 5200), .013, .15)


def iron():
    x = d.zero(.72)
    ring_of = np.array([233, 419, 688, 1046, 1571, 2210, 3140])*d.random(.95, 1.06)
    for at, strength in parts():
        weight(x, at, .42*strength, 91)
        t = d.ticks(.55)
        plate = d.modes(t, ring_of, .125, .006, .30)*np.exp(-t*3.)
        plate += .7*d.noise(t, 700, 5600)*np.exp(-t*160)
        d.add(x, plate*d.ramp(t, .0007, .08), at, .32*strength)
    # The tread lies loose on its frame and answers once.
    t = d.ticks(.2)
    d.add(x, d.modes(t, ring_of*1.31, .043, .01, .4)*d.ramp(t, .0008, .06), .055 + d.random(0., .03), .10)
    return d.wet(d.band(x, 58, 6900), .021, .17)


def tile():
    x = d.zero(.46)
    for at, strength in parts():
        weight(x, at, .52*strength, 104, 33)
        t = d.ticks(.07)
        hard = d.noise(t, 700, 5200)*np.exp(-t*130) + .7*d.modes(t, [640, 1180, 2060, 3270], .010, .03, .35)
        d.add(x, hard*d.ramp(t, .0006, .02), at, .34*strength)
    if d.random() < .4:
        t = d.ticks(.09)
        rub = d.wave(t, d.random(980, 1420)*(1 + .1*t/.09))*d.contour(t, 40, .2, 1.)
        d.add(x, rub*d.ramp(t, .02, .05), .17, .035)
    return d.wet(d.band(x, 58, 7000), .019, .20)


def carpet():
    x = d.zero(.42)
    for at, strength in parts():
        weight(x, at, .8*strength, 76, 31)
        t = d.ticks(.15)
        pile = d.noise(t, 240, 1500)*np.exp(-t*31) + .22*d.noise(t, 1500, 4300)*np.exp(-t*40)
        d.add(x, pile*d.ramp(t, .008, .06), at, .22*strength)
    return d.band(x, 46, 3400)


def mud():
    x = d.zero(.62)
    for at, strength in parts():
        weight(x, at, .62*strength, 74, 25)
        t = d.ticks(.2)
        press = d.noise(t, 150, 900)*np.exp(-t*24) + .4*d.noise(t, 700, 2700)*d.contour(t, 70, .0, 1.)*np.exp(-t*19)
        d.add(x, press*d.ramp(t, .006, .07), at, .30*strength)
        t = d.ticks(.05)
        for _ in range(24):
            rise = d.wave(t, d.random(300, 1100)*(1 + d.random(4., 14.)*t))
            d.add(x, rise*np.exp(-t*d.random(90, 170))*d.ramp(t, .001, .015), at + d.random(.02, .20), d.random(.02, .09)*strength)
    # It does not want to let go of the boot.
    t = d.ticks(.15)
    pull = d.wave(t, 168*(1 + 1.5*(t/.15)**2))*np.exp(-((t - .10)/.040)**2)
    pull += .8*d.noise(t, 300, 1500)*np.exp(-((t - .115)/.026)**2)
    d.add(x, pull*d.ramp(t, .01, .02), .31 + d.random(0., .05), .20)
    return d.band(x, 46, 5200)


SURFACES = {"gravel": (gravel, -22.), "asphalt": (asphalt, -23.), "wood": (wood, -21.5), "iron": (iron, -22.),
            "tile": (tile, -22.), "carpet": (carpet, -25.), "mud": (mud, -22.), "water": (equipment.wet_step, -21.)}


def clack(index):
    """The minute hand of a clock that hangs on the master: a coil pulls, a pawl drops, the case answers."""
    x = d.zero(.50)
    t = d.ticks(.10)
    coil = d.modes(t, [310, 655, 1130, 1900], .011, .01, .3) + .8*d.noise(t, 400, 3600)*np.exp(-t*220)
    d.add(x, coil*d.ramp(t, .0006, .02), .004, .55)
    for at, strength in ((.052 + .003*index, 1.), (.071, .34), (.118, .16)):
        t = d.ticks(.16)
        pawl = d.modes(t, np.array([874, 1420, 2330, 3480, 5150])*d.random(.985, 1.015), .015, .008, .28)
        pawl += 1.1*d.noise(t, 900, 8200)*np.exp(-t*310)
        d.add(x, pawl*d.ramp(t, .0005, .03), at, strength)
        d.add(x, field.tap(d.ticks(.24), 151, .052, .3), at + .001, .75*strength)
    t = d.ticks(.4)
    case = d.modes(t, [193, 287, 446, 702], .074, .006, .4)
    d.add(x, case*d.ramp(t, .002, .1), .055, .24)
    return d.wet(d.band(x, 90, 8600), .017, .13)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("only", nargs="*")
    opts = parser.parse_args()
    out = d.RES / "town"
    for kind, (build, rms) in SURFACES.items():
        if opts.only and kind not in opts.only:
            continue
        for i in range(TAKES):
            d.seed(f"town_{kind}{i}")
            d.write(out / "step" / f"{kind}{i}.ogg", d.master(build(), rms, peak=-5.))
        print(kind, flush=True)
    if not opts.only or "clack" in opts.only:
        for i in range(3):
            d.seed(f"town_clack{i}")
            d.write(out / f"clack{i}.ogg", d.master(clack(i), -20.5, peak=-3.))
        print("clack", flush=True)
