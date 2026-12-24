"""Every sound of the old exchange, made from nothing: no samples, no downloads.

    python tools/town/exchange/sounds.py              everything
    python tools/town/exchange/sounds.py relay drip   only these
    python tools/town/exchange/sounds.py --check DIR  also mixes the six sirens with their
                                                      delays and draws spectrograms into DIR
    python tools/town/exchange/sounds.py --imports    after `godot --import`: the loops loop

Seeded by name, so the same sound comes out every time. The tools are those of
tools/audio. Loops are built in a circle: noise is shaped in the frequency domain,
tones fit the length exactly, and what hangs over the end begins the start.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/audio"))
import dsp as d  # noqa: E402
import equipment  # noqa: E402
import field  # noqa: E402
import weather  # noqa: E402
from wire import around  # noqa: E402

OUT = ROOT/"game/sound/town/exchange"
SR = d.SR
hit, tap = equipment.hit, field.tap

BRASS = [1180, 2240, 3610, 5450]
OAK = [142, 233, 391, 655, 1040]


# In a circle. ----------------------------------------------------------------

def hiss(seconds, lo, hi, slope=2.):
    """Noise that has no beginning: its spectrum is written, not filtered."""
    n = round(seconds*SR)
    f = np.fft.rfftfreq(n, 1/SR)+1e-6
    gain = 1/np.sqrt((1+(lo/f)**(2*slope))*(1+(f/hi)**(2*slope)))
    return d.norm(np.fft.irfft(gain*(d.rng.standard_normal(len(f))+1j*d.rng.standard_normal(len(f))), n))


def drift(seconds, speed, low=0., high=1.):
    """A slow wandering value that comes back to where it began."""
    n = round(seconds*SR)
    knots = d.random(low, high, max(3, round(seconds*speed)))
    x = np.arange(n)*len(knots)/n
    i = x.astype(int)
    f = x-i
    return knots[i]+f*f*(3-2*f)*(knots[(i+1) % len(knots)]-knots[i])


def quiet_seam(x):
    """A circle may begin anywhere, so it begins where it is softest: whatever the
    coder does to the two ends happens there."""
    n = len(x)
    f = np.fft.rfft(x**2)*np.conj(np.fft.rfft(np.r_[np.ones(1200), np.zeros(n-2400), np.ones(1200)]))
    soft = int(np.argmin(np.fft.irfft(f, n)))
    # The next place there where the wave crosses zero slowly.
    near = (soft+np.arange(-300, 300)) % n
    return np.roll(x, -int(near[np.argmin(np.abs(x[near])+np.abs(x[near-1]))]))


def tone(seconds, hz, phase=0.):
    """The nearest pitch that fits the loop."""
    return d.wave(d.ticks(seconds), round(hz*seconds)/seconds, phase)


def turn(x, kernel):
    """Convolution in a circle."""
    n = len(x)
    folded = np.zeros(n)
    around(folded, kernel, 0.)
    return np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(folded), n)


def dull(x, hz, order=1.):
    """A low-pass without a beginning."""
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(np.fft.rfft(x)/np.sqrt(1+(f/hz)**(4*order)), len(x))


def tail(seconds, lo, hi, attack=.004):
    """The diffuse return of a room or a valley, energy one."""
    t = d.ticks(seconds*1.1)
    x = d.noise(t, lo, hi, 1)*np.exp(-6.9*t/seconds)*np.clip(t/attack, 0, 1)
    return x/np.sqrt(np.sum(x**2))


# The six sirens. -------------------------------------------------------------
#
# A drum with ports turns inside a ring with ports. The pitch is ports times turns,
# and a drum with two rows of ports always sings the same two notes, 10 to 12 a minor
# third, 4 to 6 a fifth. Turns are chosen so that the valley adds up in just thirds and
# fifths: D and F, below it D and A, above it F and C, A and C. Then the horn
# at the bridge puts a B flat under everything and the chord opens. The last one, far up,
# is an E a few cents flat, which does not belong to it. It is also the last to stop.

D4 = 293.665
SIRENS = {
    #            ports     pitch of the low row    starts  power off  up   down  km   echo  wind  bright
    "siren_near":   ((10, 12), D4,                  3.4,   49.0,  3.1, 5.0,  .30,  .34,  .64,  1.00),
    "siren_mill":   ((6, 9),   D4/2*1.0016,         8.2,   50.2,  4.6, 6.6,  .75,  .48,  .52,  1.10),
    "siren_school": ((8, 12),  D4*1.2*.9988,       13.0,   49.6,  3.4, 5.2, 1.00,  .58,  .44,   .90),
    "siren_twice":  ((10, 12), D4*1.5*1.0012,      18.4,   49.9,  2.3, 3.7, 1.30,  .66,  .40,   .85),
    "siren_bridge": ((4, 6),   D4*.4*.9992,        24.0,   51.0,  5.0, 7.4, 1.70,  .72,  .50,  1.25),
    "siren_far":    ((8, 12),  D4*2.25*.9962,      30.5,   53.5,  3.6, 8.0, 3.60, 1.05,  .30,   .70),
}


def spin(seconds, off, up, down, again=()):
    """Speed of the drum, 0 to 1. The motor pushes against the air, then only
    the air and the bearings are left. `again` is a pause in the power."""
    dt = .01
    s = 0.
    out = []
    for i in range(round(seconds/dt)+2):
        now = i*dt
        power = now < off and not (again and again[0] <= now < again[1])
        s += dt*((1.-s*s)/up if power else -(.62*s*s+.20*s+.05)/down*1.9)
        s = max(s, 0.)
        out.append(s)
    return np.interp(d.ticks(seconds), np.arange(len(out))*dt, out)


def siren(name):
    ports, low, start, off, up, down, km, echo, calm, bright = SIRENS[name]
    off -= start
    seconds = off+down*2.1
    t = d.ticks(seconds)
    s = spin(seconds, off, up, down, (7.6, 11.4) if name == "siren_twice" else ())
    # Wow: a belt, a bearing and a mains that sags each time another one starts.
    speed = s*(1+d.contour(t, .29, -.0036, .0036)+d.contour(t, 1.3, -.0012, .0012))
    for other in SIRENS.values():
        since = t-(other[2]-start)
        if other[2] > start:
            speed *= 1-.0055*np.where(since > 0, (1-np.exp(-np.maximum(since, 0)/.25))*np.exp(-np.maximum(since, 0)/1.7), 0.)
    turns = low/ports[0]*speed
    shaft = d.TAU*np.cumsum(turns)/SR
    x = np.zeros_like(t)
    chop = np.zeros_like(t)
    for row, (count, weight) in enumerate(zip(ports, (1., .8))):
        slip = d.random(0., d.TAU)
        for n in range(1, 15):
            if low*count/ports[0]*n > 5200:
                break
            # Ports a little narrower than the gaps: a trapezoid of air. The faster it
            # is cut, the sharper its edges are.
            level = abs(np.sinc(.43*n)*np.sinc(.17*n))*n**.35
            level = max(level, .035/n)
            edge = level*s**(.55*(n-1))*bright**(n-1)
            wave = np.sin(count*n*shaft+n*slip+d.random(-.3, .3))
            x += weight*edge*wave
            if n == 1:
                chop += weight*(.5+.5*wave)
    # One port is never like the other: the drum itself is faintly heard in the note.
    x *= 1+.022*np.sin(shaft)+.013*np.sin(2*shaft+1.)
    x += .075*d.noise(t, 420, 3600)*chop*s
    x *= s**2.3
    # The way through wet air, over roofs and trees.
    n = len(x)+8*SR
    f = np.fft.rfftfreq(n, 1/SR)
    lose = km*(3.2*(f/1000)**1.35+1.1*(f/1000)**2)+2.2*(f/2600)**2
    x = np.fft.irfft(np.fft.rfft(x, n)*10**(-lose/20)*(f/(f+45)), n)
    # Three slopes answer, each later and softer, and the valley as a whole.
    back = np.zeros(n)
    for delay, gain in ((.55+.5*km**.5, .62), (1.5+.55*km**.5, .5), (2.7+.6*km**.5, .36)):
        d.add(back, signal.oaconvolve(x, tail(.8, 90, 900, .09))[:n], delay*d.random(.9, 1.1), gain)
    d.add(back, signal.oaconvolve(x, tail(5.2, 80, 700, .35))[:n], .35, .75)
    # Wind takes the sound away and brings it back, the high part first.
    long = np.arange(n)/SR
    gust = d.contour(long, .17, 0., 1.)
    gust = calm+(1-calm)*gust
    # When all six are up it drops, and the chord stands clear.
    still = np.clip((long+start-29)/16, 0, 1)
    gust += (1-gust)*.85*still
    shiver = 1+(1-calm)*d.contour(long, 1.7, -.11, .11)
    veiled = d.band(x, 0, 620, 1)
    here = gust*shiver*(x*gust+veiled*(1-gust))
    out = (here+echo*back*(.8+.2*d.contour(long, .23)))*(1+.3*still)
    # Until nothing of it is left.
    keep = round((seconds+1.6)*SR)
    out = out[:keep]
    left = np.arange(keep)[::-1]/SR
    return out*np.clip(left/4.5, 0, 1)**1.5


# The house. ------------------------------------------------------------------

def creaking(t, slow, fast, wood, depth=.3):
    """Swollen timber sticks and slips."""
    rate = d.contour(t, 8., slow, fast)
    slip = np.diff((d.wave(t, rate) > .94).astype(float), prepend=0).clip(0)
    slip *= d.contour(t, 60., .4, 1.)
    x = np.zeros_like(t)
    for i, hz in enumerate(wood):
        x += d.ring(slip, hz*d.random(.97, 1.03), .021/(1+.3*i))/(1+depth*i)
    return d.norm(x)


def door_locked():
    """A brass handle goes down twice, the bolt stays, the swollen leaves knock on each other."""
    x = d.zero(1.05)
    for at, level in ((.004, 1.), (.43, .72)):
        hit(x, at, .5*level, [430, 1120, 2380, 3900], .016, .7)
        hit(x, at+.052, .7*level, [690, 1510, 2760], .012, .8)
        d.add(x, tap(d.ticks(.4), 94, .072), at+.088, 1.1*level)
        d.add(x, tap(d.ticks(.3), 187, .038), at+.103, .5*level)
        hit(x, at+.112, .42*level, [512, 1330, 2090], .021)
        hit(x, at+.139, .22*level, [540, 1290, 2170], .017)
        hit(x, at+.235, .25*level, [610, 1480, 3050], .012)
    return d.wet(d.band(x, 52, 5200), .023, .14)


def door_open():
    """The leaf lets go of its frame, groans round and drags a limb of the tree along."""
    x = d.zero(2.75)
    hit(x, .004, .6, [430, 1120, 2380], .016, .7)
    hit(x, .07, .5, [690, 1510, 2760], .012, .8)
    # The frame gives.
    d.add(x, tap(d.ticks(.5), 71, .11), .19, 1.5)
    d.add(x, tap(d.ticks(.4), 163, .05, .8), .197, .8)
    t = d.ticks(1.55)
    push = d.shape(t, [0, .12, .4, .75, 1.1, 1.38, 1.55], [0, .9, .55, 1., .62, .8, 0])
    d.add(x, creaking(t, 13., 47., [188, 317, 604, 1120])*push, .23, .5)
    # Bark on board, then twigs that spring back one by one.
    rub = d.noise(t, 330, 1500)*.6+d.noise(t, 1300, 5200)*.35
    d.add(x, rub*d.contour(t, 34., .05, 1.)**1.6*push, .3, .55)
    d.add(x, d.norm(d.band(d.impact(len(t), 260, 3.), 900, 6200))*push, .3, .28)
    for _ in range(19):
        at = .42+1.55*d.random()**.8
        hit(x, at, d.random(.06, .3), [d.random(700, 1500), d.random(1700, 3300)], .0065, 1.1)
    # Wet leaves, and the stop.
    t = d.ticks(.7)
    d.add(x, d.noise(t, 1900, 7200)*d.ramp(t, .1, .5)*d.contour(t, 26., .1, 1.), 1.5, .16)
    d.add(x, tap(d.ticks(.5), 83, .10), 1.79, 1.15)
    hit(x, 1.81, .24, [430, 1110, 2390], .03)
    return d.wet(d.band(x, 44, 6800), .031, .16)


def slosh(seconds, lo=140, hi=900):
    t = d.ticks(seconds)
    x = d.noise(t, lo, hi)*.8+d.noise(t, 700, 2600)*.22*d.contour(t, 14., .1, 1.)
    for _ in range(round(46*seconds)):
        u = d.ticks(.07)
        hz = 3260/d.random(3., 11.)
        pop = d.wave(u, hz*(1+d.random(1., 8.)*u))*np.exp(-u*d.random(50, 130))*d.ramp(u, .001, .02)
        d.add(x, pop, d.random(0, seconds-.08), d.random(.1, .75))
    return x*d.ramp(t, seconds*.28, seconds*.6)*d.contour(t, 5., .5, 1.)


def truck_flooded():
    """The handle works. The river leans on the door, and the starter says one thing."""
    x = d.zero(2.9)
    hit(x, .004, .8, [310, 760, 1490, 2650], .018, .7)
    hit(x, .09, .6, [240, 590, 1310], .024, .5)
    d.add(x, tap(d.ticks(.4), 88, .08), .13, .9)
    d.add(x, slosh(1.25), .1, .42)
    d.add(x, slosh(1.1, 110, 600), 1.05, .26)
    # Solenoid, once. No engine comes after it.
    hit(x, 1.62, .55, [205, 480, 930], .02, .5)
    d.add(x, tap(d.ticks(.2), 130, .03), 1.622, .5)
    return d.band(x, 48, 4300)


def cloth(seconds, coarse, fine, folds, speed=19.):
    t = d.ticks(seconds)
    x = coarse*d.noise(t, 170, 900)+fine*d.noise(t, 1100, 4200)
    x *= d.contour(t, speed, .04, 1.)**1.5
    for at, length, level in folds:
        u = d.ticks(length)
        flap = d.noise(u, 90, 520)+.35*d.noise(u, 600, 2400)
        d.add(x, flap*d.ramp(u, .018, length*.8)**1.5, at, level)
    return x*d.ramp(t, .04, seconds*.45)


def dry_cloth():
    """Wool that has hung since 1965: soft, thick, and one wire hanger."""
    x = cloth(1.05, .8, .16, ((.02, .2, .8), (.31, .24, .55)))
    for at, level in ((.23, .16), (.29, .07), (.41, .09), (.62, .035)):
        hit(x, at, level, [1730, 2940, 4380], .021, .15)
    return d.band(x, 70, 5200)


def wet_cloth():
    """Rubbered cotton, heavy with water, sticks to itself. Then it drips faster for a moment."""
    x = cloth(1.5, .7, .38, ((.01, .16, 1.), (.17, .12, .75), (.42, .2, .6)), 31.)
    for at in (.06, .3, .55):
        t = d.ticks(.13)
        squeak = d.wave(t, d.shape(t, [0, .05, .13], [410, 690, 520])*d.contour(t, 60., .95, 1.05))
        d.add(x, squeak*d.ramp(t, .02, .08)*d.contour(t, 80., 0., 1.), at, .11)
    x = np.concatenate((x, d.zero(.75)))
    for at in (.61, .97, 1.21, 1.38, 1.49, 1.66, 1.9):
        d.add(x, fall(d.random(.8, 1.2)), at, d.random(.5, 1.1))
    return d.band(x, 80, 6200)


def fall(size=1.):
    """A drop from a hem into a puddle on boards."""
    x = d.zero(.30)
    t = d.ticks(.2)
    d.add(x, d.noise(t, 500, 4200)*np.exp(-t/.0022), .001, .5)
    hz = 1050/size*d.random(.8, 1.3)
    d.add(x, d.wave(t, hz*(1+9*t))*np.exp(-t/(.014*size))*d.ramp(t, .0006, .05), d.random(.006, .016), 1.)
    d.add(x, d.modes(t, [172, 318, 611], .02, .02), .002, .3*size)
    for _ in range(3):
        u = d.ticks(.03)
        d.add(x, d.wave(u, d.random(1500, 3300)*(1+6*u))*np.exp(-u/.003), d.random(.05, .16), d.random(.04, .16))
    return x


def clock_case():
    """Knuckles on the oak case. The glass answers, and the gong spring behind a pendulum
    that does not move hums for a second."""
    x = d.zero(2.1)
    for at, level in ((.004, 1.), (.17, .62)):
        d.add(x, tap(d.ticks(.4), 128, .06), at, level)
        d.add(x, d.modes(d.ticks(.3), OAK, .05, .02), at, .5*level)
        hit(x, at+.006, .13*level, [1410, 2230, 3480], .02, .3)
    t = d.ticks(1.9)
    spring = d.wave(t, 219.6)+.7*d.wave(t, 221.1)+.5*d.wave(t, 603.5)+.25*d.wave(t, 1180.)
    d.add(x, spring*np.exp(-t/.52)*d.ramp(t, .02, .5), .02, .085)
    return d.band(x, 55, 5200)


# The board. ------------------------------------------------------------------

def spark(seconds, rate=420):
    """A line that opens: carbon, contacts, a little of forty miles of wire."""
    t = d.ticks(seconds)
    x = d.norm(d.band(d.impact(len(t), rate, 4.), 420, 3600))*d.contour(t, 30., 0., 1.)**2
    x += .22*d.noise(t, 300, 3100)+.10*d.wave(t, 180)+.06*d.wave(t, 300)
    return x*d.ramp(t, .004, seconds*.85)**1.4


def plug_in():
    """Brass tip over the spring, the ring, then the sleeve seats. The line comes up."""
    x = d.zero(.95)
    t = d.ticks(.09)
    d.add(x, d.noise(t, 1500, 5200)*d.ramp(t, .03, .04), .004, .10)
    hit(x, .034, .45, BRASS, .008, .9)
    hit(x, .068, .62, [980, 2010, 3300, 4900], .009, .9)
    hit(x, .108, 1., [410, 890, 1740, 3150], .015, .7)
    d.add(x, tap(d.ticks(.2), 205, .03), .109, .62)
    d.add(x, spark(.72), .115, .22)
    return d.wet(d.band(x, 110, 7200), .008, .07)


def plug_out():
    """Out with one pull. The cord weight takes it back into its hole in the shelf."""
    x = d.zero(.78)
    d.add(x, spark(.05, 900), .002, .3)
    hit(x, .008, .8, [870, 1890, 3240, 5000], .010, .9)
    hit(x, .024, .4, BRASS, .008, .9)
    t = d.ticks(.36)
    d.add(x, d.noise(t, 520, 2600)*d.contour(t, 60., .2, 1.)*d.ramp(t, .1, .1), .1, .075)
    hit(x, .47, .62, [330, 760, 1620, 2900], .016, .5)
    d.add(x, tap(d.ticks(.25), 168, .034), .472, .6)
    hit(x, .53, .17, [350, 790, 1650], .013)
    return d.wet(d.band(x, 90, 7000), .009, .08)


def click(level=1., pitch=1.):
    """One armature of a wire-spring relay."""
    x = d.zero(.13)
    hit(x, .002, .35*level, np.array([1450, 2700, 4300])*pitch, .003, 1.)
    hit(x, .006, level, np.array([640, 1380, 2470, 4100])*pitch, .0055, .8)
    hit(x, .0095, .32*level, np.array([820, 1910, 3500])*pitch, .004, .7)
    return x


def relay():
    return d.band(click(), 180, 8200)


def lamp_on():
    """A relay behind the panel, and a filament that rings a little as it takes the current."""
    x = d.zero(.62)
    d.add(x, click(1., .9))
    t = d.ticks(.55)
    d.add(x, (d.wave(t, 120)+.5*d.wave(t, 240)+.3*d.wave(t, 360))*np.exp(-t/.12)*d.ramp(t, .01, .1), .012, .10)
    d.add(x, (d.wave(t, 2790)+.6*d.wave(t, 2812))*np.exp(-t/.13)*d.ramp(t, .008, .1), .014, .045)
    return d.band(x, 90, 7600)


def buzzer():
    """An armature that strikes its core a hundred and twenty times a second, screwed to oak."""
    x = d.zero(.62)
    t = d.ticks(.41)
    rate = 120*d.shape(t, [0, .03, .41], [.93, 1.004, 1.])*d.contour(t, 25., .995, 1.005)
    beat = np.diff(np.floor(np.cumsum(rate)/SR), prepend=0)*d.contour(t, 110., .72, 1.)
    y = 1.*d.norm(d.ring(beat, 232, .012))+.8*d.norm(d.ring(beat, 415, .009))
    y += .45*d.norm(d.ring(beat, 860, .005))+.22*d.norm(d.ring(beat, 1540, .003))
    d.add(x, y*d.ramp(t, .008, .02), .006, .8)
    d.add(x, tap(d.ticks(.2), 210, .03), .002, .5)
    d.add(x, tap(d.ticks(.2), 230, .035), .418, .45)
    return d.wet(d.band(x, 95, 1750), .007, .1)


def headset(on):
    """Steel band, two leather pads, a cloth cord over the edge of the shelf."""
    x = d.zero(.98 if on else .72)
    seat = .52 if on else .3
    if on:
        hit(x, .004, .55, [470, 1240, 2610], .02, .4)
        hit(x, .05, .22, [510, 1330, 2540], .016)
    else:
        t = d.ticks(.2)
        d.add(x, d.noise(t, 240, 1500)*d.ramp(t, .02, .16), .002, .16)
    t = d.ticks(seat)
    d.add(x, d.noise(t, 420, 2300)*d.contour(t, 28., 0., 1.)**2*d.ramp(t, .06, .1), .04, .15)
    t = d.ticks(.3)
    d.add(x, d.wave(t, 611*d.shape(t, [0, .3], [1., .93]))*np.exp(-t/.05), seat-.06, .05)
    if on:
        # The pad closes over the ear.
        d.add(x, d.noise(t, 70, 420)*np.exp(-t/.035)*d.ramp(t, .008, .1), seat, 1.05)
        d.add(x, d.noise(t, 300, 1700)*np.exp(-t/.02), seat+.004, .3)
        d.add(x, spark(.36, 240), seat+.05, .1)
    else:
        for at, level in ((seat, 1.), (seat+.037, .45), (seat+.11, .2)):
            hit(x, at, .6*level, [440, 1210, 2560], .018, .5)
            d.add(x, tap(d.ticks(.2), 176, .035), at, .7*level)
    return d.band(x, 65, 5600)


def cut_cord():
    """A dead cord swings against the panel three times, always a little softer."""
    x = d.zero(1.75)
    t = d.ticks(.24)
    d.add(x, d.noise(t, 480, 2200)*d.ramp(t, .04, .16)*d.contour(t, 40., .1, 1.), .002, .22)
    for at, level in ((.27, 1.), (.31, .3), (.72, .5), (1.17, .25), (1.6, .1)):
        d.add(x, tap(d.ticks(.14), 236, .018, .5), at, .8*level)
        hit(x, at, .28*level, [540, 1190, 2150], .008, .7)
    return d.band(x, 110, 4600)


def paper_up():
    """An old, soft sheet of ledger paper leaves oak."""
    t = d.ticks(.56)
    lift = d.shape(t, [0, .05, .16, .27, .4, .56], [0, .5, 1., .4, .65, 0])
    x = (.5*d.noise(t, 900, 3600)+.32*d.noise(t, 2600, 7200))*d.contour(t, 48., .05, 1.)**1.4*lift
    x += .5*d.norm(d.band(d.impact(len(t), 240, 3.), 1100, 6800))*lift
    x += .22*d.noise(t, 180, 800)*lift**2
    return d.band(x, 130, 7800)


def paper_down():
    t = d.ticks(.48)
    slide = d.shape(t, [0, .06, .17, .24, .48], [0, .55, .3, .16, 0])
    x = (.4*d.noise(t, 700, 3000)+.3*d.noise(t, 2300, 6800))*d.contour(t, 41., .1, 1.)*slide
    u = d.ticks(.18)
    d.add(x, d.noise(u, 110, 700)*np.exp(-u/.024), .165, .5)
    d.add(x, d.noise(u, 1200, 5200)*np.exp(-u/.012), .163, .34)
    d.add(x, tap(u, 196, .024), .172, .22)
    return d.band(x, 95, 7400)


def key_free():
    """Behind the plate a bar that has been down since 1965 drops out of the lock."""
    x = d.zero(.85)
    hit(x, .003, .4, [720, 1610, 2950], .009, .8)
    d.add(x, tap(d.ticks(.4), 118, .055), .062, 1.)
    hit(x, .062, .9, [355, 812, 1490, 2630], .032, .6)
    hit(x, .105, .3, [370, 830, 1510], .024)
    hit(x, .19, .22, BRASS, .035, .3)
    hit(x, .235, .1, BRASS, .03, .2)
    return d.wet(d.band(x, 70, 7000), .013, .12)


def key_stuck():
    """A quarter of a turn, no more. Twice."""
    x = d.zero(.72)
    for at, level in ((.003, .8), (.29, 1.)):
        hit(x, at, .35*level, BRASS, .012, .7)
        hit(x, at+.055, .95*level, [530, 1160, 2230, 3700], .017, .6)
        d.add(x, tap(d.ticks(.25), 176, .03), at+.056, .7*level)
        hit(x, at+.095, .2*level, BRASS, .02, .3)
    return d.wet(d.band(x, 100, 7200), .009, .09)


def key_turn():
    """The large switch, and then the room: relays fall in one after another, away from the
    player, down the length of the racks, and the last is a contactor as big as a hand."""
    x = d.zero(2.75)
    hit(x, .003, .35, BRASS, .014, .6)
    t = d.ticks(.16)
    d.add(x, creaking(t, 60., 130., [640, 1420, 2600])*d.ramp(t, .03, .04), .02, .12)
    d.add(x, tap(d.ticks(.4), 112, .06), .185, 1.35)
    hit(x, .185, 1.25, [340, 790, 1510, 2820], .03, .6)
    hit(x, .214, .5, [520, 1190, 2310], .022, .6)
    room_ = tail(.62, 180, 2600)
    at = .40
    count = 17
    for i in range(count):
        far = i/(count-1)
        one = d.band(click(1., d.random(.82, 1.12)), 160, 7600-4600*far)
        back = signal.oaconvolve(one, room_)
        level = (.86-.42*far)*d.random(.82, 1.1)
        d.add(x, one, at, level)
        d.add(x, back, at+.012, level*(.35+.9*far))
        if i % 4 == 2:
            d.add(x, one, at+d.random(.014, .024), level*.5)
        at += (.125-.055*far)*d.random(.72, 1.25)
    big = d.zero(.5)
    d.add(big, tap(d.ticks(.5), 66, .12), .002, 1.3)
    hit(big, .004, .7, [208, 455, 930, 1720], .03, .6)
    d.add(x, d.band(big, 40, 3400), at+.09, .95)
    d.add(x, signal.oaconvolve(big, room_), at+.10, .8)
    return x


# What does not stop. ---------------------------------------------------------

_pipe = None


def pipe():
    """The loose downspout beside the south steps of the station, note for note the one of
    tools/audio/field.py, as forty miles of wire let it through."""
    global _pipe
    if _pipe is None:
        before = d.rng
        d.seed("downspout")
        x = d.norm(d.band(field.downspout(), 215, 2600))
        d.rng = before
        _pipe = x/np.max(np.abs(x))
    return _pipe


# Breaths in a minute, colour of the breath, weight, hum, ticks of the pipe in one turn.
HELD = {1: (13.0, 1.00, 1.00, 180, 2), 2: (15.5, 1.17, .85, 300, 1), 3: (12.0, .92, .90, 180, 1),
        4: (17.0, 1.08, .75, 420, 2), 5: (11.0, .84, 1.05, 300, 1), 6: (9.5, .96, .70, 180, 2)}


def held(who, seconds):
    """One line that has been held for thirty-two years: wire, and somebody who keeps still."""
    pace, colour, weight, hum_, ticks_ = HELD[who]
    x = .30*hiss(seconds, 330, 2700)*drift(seconds, .5, .75, 1.)
    x += .20*(tone(seconds, 120)+.6*tone(seconds, hum_, 1.)+.25*tone(seconds, hum_*2+60, 2.))
    count = max(2, round(seconds*pace/60))
    gap = seconds/count
    for i in range(count):
        at = i*gap+d.random(-.1, .1)*gap
        for off, share, lo, hi, level in ((0., .30, 760, 2300, .8), (.40, .42, 380, 1350, 1.)):
            length = gap*share*d.random(.88, 1.1)
            t = d.ticks(length)
            air = d.noise(t, lo*colour, hi*colour, 1)+.4*d.noise(t, 1150*colour, 1500*colour)
            air *= np.sin(np.pi*np.clip(t/length, 0, 1)**(.8 if off else 1.25))**1.7*d.contour(t, 9., .75, 1.)
            around(x, air, at+off*gap, .62*weight*level*d.random(.8, 1.1))
    for _ in range(round(seconds*2.2)):
        t = d.ticks(.012)
        around(x, d.noise(t, 700, 3200)*np.exp(-t/.0016), d.random(0, seconds), .9*d.random()**4)
    for i in range(ticks_):
        around(x, pipe(), seconds*(i+d.random(.15, .8))/ticks_, 2.4*d.random(.7, 1.))
    if who == 3:    # The dog's tag.
        for at in (.41, .418, .433):
            y = d.zero(.14)
            hit(y, .001, .6, [2150, 2890, 3240], .02, .1)
            around(x, y, at*seconds, .8)
    if who == 5:    # The lamp in the window, turned low.
        x += .16*hiss(seconds, 1500, 2700)*(.7+.3*hiss(seconds, 3, 9))
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(np.fft.rfft(x)/np.sqrt((1+(150/(f+1e-6))**6)*(1+(f/3300)**12)), len(x))


def board_hum():
    seconds = 24.
    x = sum(held(i, seconds)*d.random(.85, 1.1) for i in HELD)
    return x+.5*tone(seconds, 60)+.35*tone(seconds, 120, .7)


def hall_tone():
    """A large empty room under a flat tar roof. The rain is overhead and far away."""
    seconds = 28.
    x = 1.*hiss(seconds, 46, 190)*drift(seconds, .22, .55, 1.)
    x += .42*hiss(seconds, 150, 620)*drift(seconds, .35, .6, 1.)
    t = d.ticks(seconds+.75)
    drops = d.seam(weather.shower(t, 520, False)+.5*weather.shower(t, 24, False, True))
    drops = d.norm(dull(turn(drops, tail(.9, 120, 1500)), 900))
    x += .62*drops*drift(seconds, .3, .55, 1.)
    # The air in the room itself, hardly a note.
    x += .16*hiss(seconds, 83, 87, 4.)+.10*hiss(seconds, 131, 136, 4.)
    # The timber answers twice.
    for at, level in ((.31, .24), (.77, .16)):
        s = d.ticks(.5)
        around(x, d.band(turn(creaking(s, 9., 24., [122, 208, 391]), tail(.4, 90, 700)), 60, 800), at*seconds, level)
    return dull(x, 2400)


def drip():
    """The raincoat. Never two gaps the same, and once nearly nothing for four seconds."""
    seconds = 19.
    x = .012*hiss(seconds, 200, 1500)
    at = .4
    while at < seconds-.35:
        size = d.random(.75, 1.35)
        around(x, fall(size), at, .5+.45*size*d.random(.6, 1.))
        if d.random() < .22:
            around(x, fall(.7), at+d.random(.09, .17), .35)
        at += 4.1 if 9.2 < at < 11. else d.random(.55, 2.3)
    return turn(x, np.concatenate(([1.], .12*tail(.5, 200, 2200))))


def lamp_buzz():
    """A sixty-watt lamp in an enamel shade on a mains that is not what it was."""
    seconds = 9.
    load = drift(seconds, .9, .72, 1.)
    x = tone(seconds, 120)+.45*tone(seconds, 240, .4)+.30*tone(seconds, 360, 1.)+.16*tone(seconds, 600, 2.)+.07*tone(seconds, 1080)
    x *= load
    twice = np.maximum(tone(seconds, 120), 0)**6
    x += .5*hiss(seconds, 1400, 4200)*twice*load**3
    x += .12*tone(seconds, 1873)*twice*load
    return x+.1*hiss(seconds, 90, 500)


def rain_window():
    """Tall panes in old putty."""
    seconds = 21.
    t = d.ticks(seconds+.75)
    x = .30*d.noise(t, 300, 1700)+.13*d.noise(t, 1100, 4600)
    x += .42*weather.shower(t, 900)*d.contour(t, 1.8, .5, 1.05)
    x += .13*np.tanh(weather.shower(t, 34, heavy=True)*.27)/.27*d.contour(t, 1.5, .4, 1.1)
    x = d.seam(x)*drift(seconds, .3, .62, 1.05)
    # It runs down and drops off the frame onto the sill.
    for _ in range(26):
        u = d.ticks(d.random(.2, .6))
        around(x, d.noise(u, 430, 2100)*d.contour(u, 44., .1, 1.)*d.ramp(u, .08, .2), d.random(0, seconds), d.random(.08, .28))
    for _ in range(17):
        around(x, fall(d.random(.6, .9)), d.random(0, seconds), d.random(.15, .5))
    return dull(x, 4300)


def flood_lot():
    """Black water that has come to stay. It feels its way round the steps, the tree, the truck."""
    seconds = 26.
    x = .75*hiss(seconds, 60, 330)*drift(seconds, .4, .5, 1.)
    x += .30*hiss(seconds, 260, 1100)*drift(seconds, .9, .25, 1.)
    x += .10*hiss(seconds, 900, 3000)*drift(seconds, 1.6, .1, 1.)
    for _ in range(38):     # It laps.
        length = d.random(.5, 1.3)
        lap = slosh(length, d.random(110, 190), d.random(520, 1000))
        around(x, lap, d.random(0, seconds), d.random(.10, .55))
    for _ in range(170):    # Air comes out of the ground.
        u = d.ticks(.12)
        hz = 3260/d.random(4., 15.)
        around(x, d.wave(u, hz*(1+d.random(1., 5.)*u))*np.exp(-u*d.random(35, 90))*d.ramp(u, .001, .03),
               d.random(0, seconds), .55*d.random()**2)
    for at in (.18, .57, .82):  # A plank knocks at the wall.
        around(x, tap(d.ticks(.4), 103, .07), at*seconds, .5)
        around(x, tap(d.ticks(.4), 109, .06), at*seconds+d.random(.5, .9), .28)
    return dull(x, 3000)


def murmur(seconds, pitch):
    """A voice with everything taken out of it that could be a word."""
    t = d.ticks(seconds)
    f0 = pitch*d.contour(t, 2.6, .86, 1.2)*d.shape(t, [0, seconds], [1.08, .88])
    pulse = d.norm(np.maximum(d.wave(t, f0), 0)**5)+.08*d.noise(t, 300, 2000)
    x = np.zeros_like(t)
    for low, high, gain in ((330, 700, 1.), (850, 1500, .45)):
        a, b = d.band(pulse, low, low*1.35), d.band(pulse, high/1.35, high)
        mix = d.contour(t, 4.4, 0., 1.)
        x += gain*(d.norm(a)*mix+d.norm(b)*(1-mix))
    return x*d.contour(t, 4.8, 0., 1.)**1.3*d.ramp(t, .1, .25)


def bark(size):
    t = d.ticks(.2)
    f0 = 430/size*d.shape(t, [0, .035, .2], [.75, 1.15, .62])
    x = sum(d.wave(t, f0*n, d.random(0, 6))/n**.7 for n in range(1, 6))+.9*d.noise(t, 450, 2200)
    return x*d.ramp(t, .012, .13)


def valley_awake():
    """After the sirens. Porches, dogs, car doors, a long way down, and nothing that is a word."""
    seconds = 42.
    far = np.zeros(round(seconds*SR))
    for _ in range(21):
        at = d.random(0, seconds)
        pitch = d.random(98, 145) if d.random() < .55 else d.random(175, 250)
        for _ in range(d.rng.integers(1, 4)):
            length = d.random(.6, 1.9)
            around(far, murmur(length, pitch), at, d.random(.16, .42))
            at += length+d.random(.25, .9)
    for at, size, times, level in ((.06, 1.25, 3, .8), (.135, .8, 5, .45), (.36, 1.2, 2, .75), (.55, 1.45, 4, .5), (.78, .85, 3, .55)):
        at *= seconds
        for _ in range(times):
            around(far, bark(size*d.random(.95, 1.06)), at, .55*level*d.random(.7, 1.))
            at += d.random(.32, .75)
    for at, level in ((.11, 1.), (.13, .85), (.29, .7), (.47, 1.), (.63, .8), (.655, .9), (.9, .7)):
        y = tap(d.ticks(.4), 92, .05)+.4*tap(d.ticks(.4), 210, .03)
        hit(y, .012, .25, [420, 980], .015)
        around(far, y, at*seconds, 1.4*level)
    # Nothing in the high notes comes this far, and the slopes give it back.
    wide = np.zeros(4*SR)
    wide[0] = 1.
    for delay, gain in ((.42, .5), (.93, .4), (1.6, .28)):
        d.add(wide, tail(.5, 120, 1100, .05), delay, gain)
    d.add(wide, tail(2.4, 110, 900, .2), .2, .6)
    far = d.norm(dull(turn(far, wide), 950))*drift(seconds, .25, .55, 1.)
    bed = .7*hiss(seconds, 60, 260)*drift(seconds, .3, .6, 1.)+.2*hiss(seconds, 260, 900)*drift(seconds, .4, .5, 1.)
    return far+.62*bed


# What is written. -------------------------------------------------------------

DOOR, SHELF, KEYHOLE = "the double door", "the lit position of the board", "the key ALL VALLEY"
# builder, dB RMS, gain to play it with, what it is, where it belongs
SHOTS = {
    "door_locked": (door_locked, -21., 0, "Handle twice, bolt holds, swollen leaves knock", DOOR),
    "door_open": (door_open, -21., 0, "Swollen leaf lets go, groans round, drags a limb of the apple tree", DOOR),
    "truck_flooded": (truck_flooded, -22., 0, "Door handle under water, slosh, one dead click of the starter", "the truck in the lot"),
    "headset_on": (lambda: headset(True), -24., 0, "Steel band and leather pad over the ear, the wire opens", "the head, no place"),
    "headset_off": (lambda: headset(False), -24., 0, "Headset laid on the oak shelf", SHELF),
    "paper_up": (paper_up, -25., 0, "Old ledger sheet leaves the shelf", SHELF),
    "paper_down": (paper_down, -25., 0, "Old ledger sheet laid back", SHELF),
    "relay": (relay, -25., 0, "One dry click of a relay", SHELF),
    "plug_in": (plug_in, -23., 0, "Brass tip, ring and sleeve into the jack, crackle of the line", SHELF),
    "plug_out": (plug_out, -23., 0, "Plug pulled, its weight takes the cord home", SHELF),
    "buzzer": (buzzer, -21., -2, "Key buzzer of 1965 behind oak, 120 strikes a second", SHELF),
    "cut_cord": (cut_cord, -26., 0, "Dead cord 0009 swings against the panel", "the cord 0009"),
    "wet_cloth": (wet_cloth, -24., 0, "Rubbered raincoat, heavy with water, then drops", "the raincoat"),
    "dry_cloth": (dry_cloth, -25., 0, "Wool coats hung since 1965, one wire hanger", "the row of coats"),
    "clock_case": (clock_case, -22., 0, "Knuckles on oak, glass, the gong spring hums", "the master clock"),
    "lamp_on": (lamp_on, -25., 0, "Relay behind the panel and a filament that rings", "the seventh lamp"),
    "key_free": (key_free, -22., 0, "The lock bar drops out behind the plate", KEYHOLE),
    "key_stuck": (key_stuck, -22., 0, "Brass key against its stop, twice", KEYHOLE),
    "key_turn": (key_turn, -20.5, 2, "Large brass switch, then 17 relays down the room and a contactor", KEYHOLE),
}
VALLEY = "down the valley. Distance is in the recording: no further loss, no reverb"
SINGS = {
    "siren_near": (-21.6, "Fire hall, 10 and 12 ports, D and F"),
    "siren_mill": (-21.8, "Mill, 6 and 9 ports, D and A below it, slow"),
    "siren_school": (-22.6, "School roof, 8 and 12 ports, F and C"),
    "siren_twice": (-23.4, "Small one that is started twice, 10 and 12 ports, A and C"),
    "siren_bridge": (-20.4, "Great horn at the bridge, 4 and 6 ports, B flat and F under the chord"),
    "siren_far": (-25.0, "Last one, far up, 8 and 12 ports, E a little flat and B. Stops last"),
}
ROUND = {
    "hall_tone": (hall_tone, -21., -8, "Large empty room under a flat roof, rain overhead and far", "everywhere inside"),
    "board_hum": (board_hum, -25., -6, "All six held lines in one, for use instead of line_open_1..6", SHELF),
    "drip": (drip, -29., 0, "The raincoat drips on boards, irregular", "the raincoat"),
    "lamp_buzz": (lamp_buzz, -26., -12, "Lamp of sixty watts in an enamel shade", "the pendant lamp"),
    "rain_window": (rain_window, -21., -6, "Rain on tall panes, runs off the putty", "the valley windows and the front windows"),
    "flood_lot": (flood_lot, -21., -4, "Black water round steps, tree and truck", "the lot"),
    "valley_awake": (valley_awake, -27., -4, "Very far voices without words, dogs, car doors", "the valley, after the sirens"),
}
MEN = ("Tomas", "Pete", "Wesley", "Joe", "Manny", "Glen")
LENGTHS = (15., 13., 17., 12., 18., 19.)


def catalogue():
    every = {}
    for key, (make, rms, gain, what, where) in SHOTS.items():
        every[key] = (make, rms, gain, what, where, False)
    for key, (rms, what) in SINGS.items():
        every[key] = (lambda key=key: siren(key), rms, 0, what, VALLEY, False)
    for key, (make, rms, gain, what, where) in ROUND.items():
        every[key] = (make, rms, gain, what, where, True)
    for i, who in enumerate(MEN):
        every["line_open_%d" % (i+1)] = (lambda i=i: held(i+1, LENGTHS[i]), -33., -4,
            "One held line, %s's: wire, breath, the loose downspout" % who, SHELF, True)
    return every


def rounded(x):
    """All sounds of the game end at 12 kHz. What goes on above that is heard as a cut."""
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(np.fft.rfft(x)*(.5+.5*np.cos(np.pi*np.clip((f-7000)/4800, 0, 1))), len(x))


def build(only):
    register = {}
    listed = OUT/"register.json"
    if listed.exists():
        register = json.loads(listed.read_text(encoding="utf-8"))
    every = catalogue()
    for key in only or every:
        make, rms, gain, what, where, loop = every[key]
        d.seed("exchange/"+key)
        x = make()
        if key in SINGS:
            # Nothing may press on a siren: its level comes from its loud part only.
            loud = np.sort(np.sqrt(np.mean(x[:len(x)//2400*2400].reshape(-1, 2400)**2, 1)))
            x = x/loud[int(.8*len(loud))]*d.db(rms-.6)
        else:
            if loop:
                x = quiet_seam(x)
            x = d.master(x-np.mean(x), rms, -3. if rms > -28 else -9., loop)
        path = OUT/(key+".ogg")
        d.write(path, rounded(x), .5)
        y = sf.read(path)[0]
        register[key] = {"seconds": round(len(y)/SR, 3), "loop": loop, "peak": round(float(np.max(np.abs(y))), 3),
            "rms_db": round(float(20*np.log10(np.std(y))), 1), "gain_db": gain, "what": what, "where": where,
            "source": "tools/town/exchange/sounds.py", "licence": "Original synthesis, no recorded or third-party material"}
        print("%-14s %6.2f s  peak %.2f  rms %6.1f  %4d kB%s" % (key, len(y)/SR, register[key]["peak"],
            register[key]["rms_db"], path.stat().st_size//1024, "  loop" if loop else ""))
    register = {key: register[key] for key in every if key in register}
    listed.write_text(json.dumps(register, indent=1, ensure_ascii=False)+"\n", encoding="utf-8")
    print("%.2f MB" % (sum(p.stat().st_size for p in OUT.glob("*.ogg"))/1e6))


def imports():
    for key, each in catalogue().items():
        side = OUT/(key+".ogg.import")
        text = side.read_text(encoding="utf-8")
        side.write_text(text.replace("loop=false", "loop=true") if each[5] else text.replace("loop=true", "loop=false"), encoding="utf-8")


# Numbers and pictures, for whoever cannot listen. -------------------------------

def picture(x, path, top=6000., width=1500, height=520, floor=-85.):
    from PIL import Image
    size = 4096 if len(x) > 6*SR else 1024 if len(x) > 1.2*SR else 512
    step = max(1, (len(x)-size)//width) if len(x) > size*2 else 8
    x = np.pad(x, size//2)
    f, _, s = signal.spectrogram(x, SR, "hann", size, size-min(step, size), scaling="spectrum", mode="magnitude")
    s = 20*np.log10(s[f <= top]+1e-9)
    s = np.clip((s-floor)/(-floor-15), 0, 1)
    image = Image.fromarray((255*s[::-1]**1.1).astype(np.uint8)).resize((width, height))
    image.save(path)


def check(folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    every = catalogue()
    total = np.zeros(80*SR)
    for key, each in SIRENS.items():
        d.add(total, sf.read(OUT/(key+".ogg"))[0], each[2])
    total = total[:np.flatnonzero(np.abs(total) > 1e-5)[-1]]
    sf.write(folder/"six_sirens.wav", total, SR)
    picture(total, folder/"six_sirens.png", 2400., 1700, 900)
    print("six sirens: peak %.2f" % np.max(np.abs(total)))
    print("  s   dB RMS every 3 s:", " ".join("%d:%.1f" % (i, 20*np.log10(np.std(total[i*SR:(i+3)*SR])+1e-9)) for i in range(0, len(total)//SR-3, 3)))
    chord = total[41*SR:47*SR]
    s = np.abs(np.fft.rfft(chord*np.hanning(len(chord))))
    s = 20*np.log10(s/np.max(s)+1e-9)
    peaks = [i for i in signal.find_peaks(s, -34, distance=18)[0]]
    print("  chord at 41..47 s:", " ".join("%.1f(%.0f)" % (i/6, s[i]) for i in peaks))
    rough = [(peaks[a]/6, peaks[b]/6) for a in range(len(peaks)) for b in range(a+1, len(peaks))
             if 7 < (peaks[b]-peaks[a])/6 < .13*peaks[a]/6+12 and min(s[peaks[a]], s[peaks[b]]) > -20]
    print("  strong pairs that rub (7 Hz to a rough second):", rough)
    env = signal.decimate(np.abs(signal.hilbert(total[34*SR:47*SR])), 200, ftype="fir")
    m = np.abs(np.fft.rfft((env/np.mean(env)-1)*np.hanning(len(env))))*4/len(env)
    mf = np.fft.rfftfreq(len(env), 200/SR)
    for lo, hi in ((.1, 1), (1, 4), (4, 15), (15, 45)):
        band = (mf >= lo) & (mf < hi)
        print("  beating %4.1f..%2d Hz: strongest line %.2f at %.1f Hz" % (lo, hi, m[band].max(), mf[band][m[band].argmax()]))
    for key, each in every.items():
        x = sf.read(OUT/(key+".ogg"))[0]
        picture(x, folder/(key+".png"), 3000. if key in SIRENS else 8000., 1000, 360)
        if not each[5]:
            continue
        # The jump at the seam against every other jump, and the 100 ms round it.
        step = np.abs(np.diff(x))
        ends = np.sqrt(np.mean(np.concatenate((x[-1200:], x[:1200]))**2))
        parts = [np.sqrt(np.mean(x[i:i+2400]**2)) for i in range(0, len(x)-2400, 2400)]
        high = np.abs(signal.sosfilt(signal.butter(4, 6000, "highpass", fs=SR, output="sos"), np.tile(x, 2)))
        print("%-13s seam %.5f, median step %.5f, 99%% %.5f | level there %.1f dB, usual %.1f (%.1f..%.1f) | click %.2f of the loudest"
              % (key, abs(x[0]-x[-1]), np.median(step), np.quantile(step, .99), 20*np.log10(ends), 20*np.log10(np.median(parts)),
                 20*np.log10(min(parts)), 20*np.log10(max(parts)), high[len(x)-60:len(x)+60].max()/high[2000:].max()))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("only", nargs="*")
    parser.add_argument("--check", metavar="DIR")
    parser.add_argument("--imports", action="store_true")
    opts = parser.parse_args()
    if opts.imports:
        imports()
    else:
        if opts.only or not opts.check:
            build(opts.only)
        if opts.check:
            check(opts.check)
