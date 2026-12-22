"""The other end of a line on which nobody has hung up.

A receiver lies on something hard in another building and hears the room it is
in. Each place has a bed without any event in it, and one recording for every
thing that happens there. The game sets the order and the distance in time.
The band of the wire itself belongs to the mixer (game/sound/sound.gd).
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

import dsp as d
import equipment
import field
import line_county as county
import mix
from wire import around, carbon, far, grains, handled, room

FOLDER = d.RES / "line"
MANIFEST = Path(__file__).with_name("line_takes.json")
LICENCE = "Original synthesis, no recorded or third-party material"


# ---------------------------------------------------------------------------
# Bus 7 on the Ridge. A radio telephone lies on the dash with its key open.

def _diesel(t, rate):
    """Six injectors, none of them quite like the next, and the pipe under the floor."""
    phase = np.cumsum(rate)/d.SR
    fire = np.flatnonzero(np.diff(np.floor(phase), prepend=0.) > 0)
    each = [1., .72, .91, .58, 1.09, .83]
    knock = np.zeros_like(t)
    knock[fire] = [each[i % 6]*d.random(.7, 1.2) for i in range(len(fire))]
    x = np.zeros_like(t)
    for hz, decay, gain in ((402, .0024, .55), (655, .0021, .6), (1130, .0017, .55),
                            (1840, .0013, .43), (2610, .0010, .3)):
        x += gain*d.norm(d.ring(knock, hz, decay))
    # Only the upper orders of the pipe reach the wire.
    for k in range(4, 13):
        wander = d.contour(t, 11., -.9, .9)
        x += .09*np.sin(d.TAU*phase*k + 1.7*k + wander)*d.contour(t, 5., .3, 1.)
    return x, knock


def bus_cab():
    """A diesel six in second gear, the heater and a body with ten windows.

    The slope and the gears are not in here. The game leans on the pitch.
    """
    t = d.ticks(24.15)
    # No two strokes last equally long under load.
    x, knock = _diesel(t, 77.5*d.contour(t, .31, .965, 1.031)*d.contour(t, 37., .955, 1.045))
    x *= d.contour(t, .55, .5, 1.12)*d.contour(t, 9., .82, 1.12)
    # The heater blows over the dash. It is the nearest thing to the capsule.
    x += .61*d.noise(t, 330, 1420)*d.contour(t, .4, .71, 1.12)
    x += .17*d.noise(t, 1500, 3300)*d.contour(t, 2.3, .42, 1.)
    # The dash answers one speed of the engine and is quiet at the others.
    sill = d.ring(knock, 508, .012) + .54*d.ring(knock, 731, .009)
    x += .71*d.norm(sill)*d.contour(t, .7, 0., 1.)**3
    x = d.seam(x)
    # Panes in their channels, seat bolts, a buckle against a frame.
    n = len(x)
    at = .9
    while at < n/d.SR:
        body = d.zero(.9)
        hz = d.random(560, 1450)
        step = d.random(.027, .058)
        when = 0.
        for i in range(d.rng.integers(3, 13)):
            s = d.ticks(.11)
            tin = d.modes(s, np.array([1., 1.73, 2.61])*hz, .011, .021)
            tin += .6*d.noise(s, 900, 3300)*np.exp(-s/.0024)
            d.add(body, tin, when, d.random(.3, 1.)*.9**i)
            when += step*d.random(.7, 1.5)
        around(x, body, at, d.random(.7, 2.1))
        at += d.random(1.3, 5.2)
    return x


def _roof(n):
    return grains(n, 170, ((830, .0047, .7), (1390, .0033, .8), (2240, .0021, .55)))


def _wipe(x, start, count, period=1.3):
    """One arm leads the other. The blade drags on the way back."""
    for i in range(count):
        out = d.ticks(.47)
        sheet = d.noise(out, 480, 2300)*np.sin(np.pi*out/out[-1])**1.4
        around(x, sheet, start + i*period, 2.1*d.random(.8, 1.1))
        back = d.ticks(.51)
        speed = np.sin(np.pi*back/back[-1])
        stick = d.wave(back, 71 + 43*speed + d.contour(back, 21., -9., 9.))
        rubber = d.ring(np.diff((stick > .8).astype(float), prepend=0.).clip(0.), 690, .006)
        rubber = d.norm(rubber)*speed**2 + .81*d.noise(back, 420, 1900)*speed
        around(x, rubber, start + i*period + .56, 1.36*d.random(.75, 1.15))
        for at, gain in ((.50, .72), (.523, .31), (1.09, 1.), (1.118, .37)):
            around(x, field.tap(d.ticks(.13), 243, .019, .47), start + i*period + at, 2.9*gain)


def bus_road():
    """Standing water under six tyres, rain on the roof and two wipers."""
    t = d.ticks(26.75)
    # The water stands in the bends and runs off the straight.
    depth = d.contour(t, .33, .0, 1.)**1.5
    x = d.noise(t, 520, 1760)*(.27 + .73*depth)
    x += .62*d.noise(t, 1500, 3400)*(.17 + .83*depth**1.6)
    x += .3*d.noise(t, 250, 560)*d.contour(t, 1.7, .4, 1.)
    x *= d.contour(t, 7.3, .8, 1.12)
    roof = _roof(len(t))
    drops = grains(len(t), 13, ((470, .012, 1.), (910, .008, .7), (1810, .004, .5)), 2.)
    x += .37*roof*d.contour(t, .5, .3, 1.) + .27*drops
    x = d.norm(d.seam(x))*.71
    _wipe(x, 0., round(len(x)/d.SR/1.3))
    return x


def bus_laid():
    """He takes it from his ear and lays it on the vinyl, cord last."""
    x = d.zero(1.92)
    handled(x, .02, .74)
    handled(x, .21, .43)
    shell = [329, 583, 971, 1640, 2480]
    for at, gain in ((.462, 1.), (.488, .46), (.571, .62), (.602, .21), (.655, .27)):
        equipment.hit(x, at, 1.9*gain, shell, .019, .66)
        equipment.hit(x, at+.002, 1.1*gain, [262, 418], .031, .2)
    # The spring cord unwinds down the front of the dash and swings there.
    at = .74
    gap = .052
    level = .52
    while at < 1.71:
        equipment.hit(x, at, level*d.random(.6, 1.), [730, 1290, 2210], .007, .8)
        at += gap*d.random(.8, 1.2)
        gap *= 1.13
        level *= .83
    return room(x, .21, .19, 2600.)


def _ring_tap(level, rim=1.):
    """A wedding ring on the rim of the wheel. The column takes it down."""
    t = d.ticks(.34)
    x = 1.2*d.modes(t, np.array([1470, 2260, 2870, 3390])*rim, .0085, .012, .1)
    x += 1.1*d.noise(t, 1300, 3500)*np.exp(-t/.0016)
    x += .8*d.modes(t, [327, 511, 702], .017, .011, .4)
    return x*d.ramp(t, .0004, .06)*level


def _count(first):
    """Nine, one for each head in the mirror. The seats at the back take longer."""
    x = d.zero(5.1)
    at = .03
    for i in range(9):
        d.add(x, _ring_tap(d.random(.78, 1.05), d.random(.985, 1.015)), at)
        at += (.40 if first else .47) + d.random(-.045, .045)
        if first and i == 4 or not first and i in (4, 7):
            at += .21
    return room(x, .24, .22, 2500.)


def bus_nine():
    return _count(True)


def bus_nine_again():
    return _count(False)


def bus_thermos():
    """It leaves the front seat, finds the aisle and follows the slope back."""
    x = d.zero(4.62)
    t = d.ticks(3.7)
    u = t/t[-1]
    turn = d.shape(u, [0., .2, .55, .83, 1.], [1.1, 3.1, 5.8, 7.4, 2.2])
    phase = np.cumsum(turn)/d.SR
    # A handle on one side strikes the ribs of the mat once every turn.
    ribs = np.diff(np.floor(phase*11), prepend=0.).clip(0., 1.)
    lug = np.diff(np.floor(phase), prepend=0.).clip(0., 1.)
    shell = .7*d.norm(d.ring(ribs, 512, .008)) + .5*d.norm(d.ring(ribs, 1180, .005))
    shell += 1.25*d.norm(d.ring(lug, 393, .021)) + .6*d.norm(d.ring(lug, 1730, .009))
    shell += .3*d.noise(t, 300, 1300)*d.contour(t, 13., .4, 1.)
    away = 1. - .74*u
    x[:len(t)] += d.band(shell, 240, 3200)*d.ramp(t, .11, .05)*away*.8
    # The post of the last seat stops it.
    for at, gain in ((3.66, 1.), (3.82, .47), (3.93, .22), (4.01, .1)):
        s = d.ticks(.5)
        cup = d.modes(s, [521, 1012, 1590, 2410], .071, .004)
        d.add(x, far(cup + .7*field.tap(s, 262, .04, .5), .43), at, 1.9*gain)
    return room(x, .33, .34, 2000.)


def bus_seat():
    """A spring under a small weight, cloth on vinyl, and then nothing more."""
    x = d.zero(2.03)
    for at, seconds, hz, gain in ((.05, .42, 611, .8), (.34, .61, 548, 1.), (1.31, .33, 587, .5)):
        t = d.ticks(seconds)
        u = t/seconds
        # The coil sticks to its neighbour and lets go, faster as it opens.
        rub = d.wave(t, d.shape(u, [0, .3, .7, 1.], [31, 88, 64, 27])*d.contour(t, 24., .8, 1.2))
        slip = np.diff((rub > .87).astype(float), prepend=0.).clip(0.)*d.contour(t, 40., .2, 1.)
        coil = d.ring(slip, hz, .0095) + .7*d.ring(slip, 1.93*hz, .006) + .4*d.ring(slip, 3.4*hz, .003)
        d.add(x, d.norm(coil)*d.ramp(t, .05, .19), at, gain)
    t = d.ticks(.92)
    cloth = d.noise(t, 380, 1900)*d.contour(t, 9., 0., 1.)**2*d.ramp(t, .12, .4)
    d.add(x, cloth, .22, .92)
    return room(far(x, .52), .27, .3, 1900.)


def bus_gear():
    """The clutch lets the engine go. The lever finds the lower gate."""
    x = d.zero(1.31)
    for at, gain in ((.012, .54), (.031, .22), (.402, .83), (.424, .4), (.523, 1.), (.561, .37),
                     (.91, .41), (.93, .17)):
        equipment.hit(x, at, 1.7*gain, [298, 471, 822, 1390], .021, .5)
        equipment.hit(x, at+.003, .6*gain, [1710, 2540], .008, .8)
    t = d.ticks(.21)
    d.add(x, d.noise(t, 390, 1700)*d.ramp(t, .04, .13)*d.contour(t, 57., .1, 1.), .29, .34)
    return room(x, .22, .24, 2100.)


def bus_halt():
    """He stops where there is nothing, opens the door and shuts it again.

    The engine of the bed goes out in the first half second and comes back in the
    last. In between this one runs down with the wheels, idles and pulls away.
    The road of the bed goes with the tyres, so the roof and the blades are here too.
    """
    t = d.ticks(13.9)
    halt, away = 2.5, 11.4
    # In gear down to a walk, then the clutch. An idle hunts a little.
    rate = d.shape(t, [0., .45, 2.05, 2.5, 3.1, away, away+.35, 13.3], [77.5, 76., 47., 36., 33.4, 33.4, 45., 77.5])
    still = d.shape(t, [2.3, 3.1, away-.1, away+.2], [0., 1., 1., 0.])
    rate = rate*(1. + still*.034*d.contour(t, 1.6, -1., 1.))*d.contour(t, 37., .96, 1.04)
    x, knock = _diesel(t, rate)
    x *= d.shape(t, [0., .45, 1.1, halt, away, away+.5, 13.3], [1., .8, .5, .5, .5, 1.12, 1.])
    # Without a load the dash rattles with every stroke.
    x += .5*still*d.norm(d.ring(knock, 508, .012))
    x += .61*d.noise(t, 330, 1420)*d.contour(t, .4, .8, 1.05)
    x += .17*d.noise(t, 1500, 3300)*d.contour(t, 2.3, .42, 1.)
    # As far below a door as it is in the bed.
    x = d.norm(x)*d.ramp(t, .4, .6)*.29
    wet = .32*_roof(len(t))
    _wipe(wet, .7, 10)
    x += wet*d.shape(t, [.9, 2.4, 11.9, 13.4], [0., 1., 1., 0.])*.28
    # The drums sing on the last few yards and are cut off with the wheels.
    s = d.ticks(1.5)
    turn = np.cumsum(d.shape(s, [0., 1.5], [3.1, .35]))/d.SR
    hold = d.shape(s, [0., .35, 1.2, 1.44, 1.5], [0., .3, .8, 1., 0.])*(.62+.38*np.sin(d.TAU*turn))
    pitch = d.shape(s, [0., 1., 1.5], [1212., 1178., 1096.])*d.contour(s, 23., .994, 1.006)
    sing = d.wave(s, pitch) + .33*d.wave(s, 2.013*pitch) + .5*d.noise(s, 700, 2400)
    d.add(x, sing*hold, halt-1.47, .9)
    # The body goes on for another inch and comes back.
    for at, gain in ((.02, .8), (.07, .45), (.31, .55), (.36, .3), (.52, .16)):
        equipment.hit(x, halt+at, 1.5*gain, [612, 1040, 1730], .012, .5)
    county.bus_door(x, 3.45, 2.7)
    # The road outside, and what falls off the rubber onto the first step.
    s = d.ticks(6.75)
    rain = .62*d.noise(s, 500, 2300)*d.contour(s, 2.2, .75, 1.1)
    rain += .36*grains(len(s), 5.5, ((612, .012, 1.), (1190, .008, .6), (2070, .004, .4)), 2.)
    d.add(x, rain*d.ramp(s, .3, .25), 3.7, .33)
    county.bus_door(x, 10.05, 2.5)
    d.add(x, bus_gear(), away-.55, 2.1)
    return x


def bus_puddle():
    """The left wheels cross a deeper place, front axle and then the back."""
    x = d.zero(2.32)
    for at, gain in ((.03, 1.), (.71, .83)):
        t = d.ticks(1.21)
        sheet = d.noise(t, 330, 1500) + .8*d.noise(t, 1300, 3400)
        sheet *= d.ramp(t, .06, 1.05)**1.7*d.contour(t, 33., .5, 1.1)
        d.add(x, sheet, at, gain)
        d.add(x, field.tap(d.ticks(.26), 251, .043, .4), at+.02, 1.2*gain)
    return x


def bus_bell():
    """The bell that is on the red tape, stroke for stroke.

    The tape was mixed with the river under it. The same numbers are drawn
    again, the river is put aside and only the bell is written.
    """
    d.seed("bus_river_0")
    mix.flood(d.ticks(3.43))
    return mix.strokes()


def bus_lifted():
    """The cord first, then the shell off the vinyl, then a hand."""
    x = d.zero(.93)
    for at in (.02, .064, .13):
        equipment.hit(x, at, .33, [730, 1290, 2210], .007, .8)
    for at, gain in ((.187, .72), (.213, .34), (.29, .19)):
        equipment.hit(x, at, 1.7*gain, [329, 583, 971, 1640], .016, .6)
    handled(x, .27, .83)
    handled(x, .51, .4)
    return room(x, .21, .16, 2600.)


def bus_clip():
    """The telephone goes back under its spring and the key comes up."""
    x = d.zero(1.06)
    handled(x, .0, .55)
    for at, gain in ((.243, .71), (.267, .33), (.391, 1.), (.402, .57), (.447, .21)):
        equipment.hit(x, at, 2.1*gain, [402, 866, 1530, 2720], .012, .73)
        equipment.hit(x, at+.001, 1.2*gain, [291, 377], .026, .2)
    # Up to here the line is open. The key takes everything with it.
    x[round(.632*d.SR):] = 0.
    d.add(x, field.tap(d.ticks(.09), 940, .006, .9), .631, 1.3)
    return x


BUS = {
    "bus_cab": bus_cab, "bus_road": bus_road, "bus_laid": bus_laid,
    "bus_nine": bus_nine, "bus_nine_again": bus_nine_again,
    "bus_thermos": bus_thermos, "bus_seat": bus_seat, "bus_puddle": bus_puddle,
    "bus_gear": bus_gear, "bus_halt": bus_halt, "bus_bell": bus_bell, "bus_lifted": bus_lifted, "bus_clip": bus_clip,
}

PLACES = {"bus": {**BUS, **county.bus(_ring_tap)}, **county.PLACES}
SOUNDS = {name: build for place in PLACES.values() for name, build in place.items()}
BEDS = {"bus_cab", "bus_road"} | county.BEDS
# One loudness for the beds. What lies next to the receiver stands above it,
# what happens at the far end of the room does not.
LEVELS = {"bus_nine": -24., "bus_nine_again": -24.5, "bus_thermos": -25., "bus_seat": -30.,
          "bus_puddle": -25., "bus_gear": -27., "bus_halt": -28., "bus_laid": -23., "bus_lifted": -23.5, "bus_clip": -23.,
          **county.LEVELS}


def render(name):
    d.seed("line " + name)
    x = SOUNDS[name]()
    if name == "bus_bell":
        # The strip of tape and its level, as in mix.channel().
        return d.master(d.band(x, 130., 4740.), -21.5)
    return d.master(carbon(x), LEVELS.get(name, -24.), peak=-4.5, loop=name in BEDS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("only", nargs="*", help="Names or places")
    parser.add_argument("--to", type=Path, default=FOLDER)
    opts = parser.parse_args()
    takes = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    for place, bank in PLACES.items():
        for name in bank:
            if opts.only and name not in opts.only and place not in opts.only:
                continue
            x = render(name)
            path = opts.to / f"{name}.ogg"
            d.write(path, x)
            source = "line" if name in BUS else "line_county"
            takes[name] = {"place": place, "frames": len(x), "source": f"tools/audio/{source}.py",
                           "licence": LICENCE,
                           "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
            print(f"{name:16s} {len(x)/d.SR:6.2f}s  {np.std(x):.4f}", flush=True)
    if opts.to == FOLDER:
        takes = {name: takes[name] for name in SOUNDS if name in takes}
        MANIFEST.write_text(json.dumps(takes, indent=1) + "\n")


if __name__ == "__main__":
    main()
