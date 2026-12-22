"""Five more places with a receiver off its hook, and the other line at the Grange.

Only the longer shift dials these numbers. The helpers and the band of the wire
are those of line.py. Nothing in here speaks.
"""
from __future__ import annotations

import numpy as np
import soundfile as sf
from scipy import signal

import dsp as d
import equipment
import field
import weather
from wire import around, far, grains, handled, room

# Bakelite, as in the desk's own receiver, without the weight a wire loses.
SHELL = [329, 583, 971, 1640, 2480]
CORD = [730, 1290, 2210]

# One foot on one floor. Modes of the floor, how long they last and how far one
# place differs from the next, then the thud and the skin of the contact.
FLOORS = {
    "boards": ([271, 418, 640, 1010, 1530], .017, .17, (.021, 1.1), (650, 3100, .0045, .85)),
    "stair": ([286, 470, 760, 1190], .022, .14, (.026, 1.1), (700, 3000, .0040, .70)),
    "iron": ([318, 505, 846, 1307, 1893, 2570], .052, .07, (.013, .6), (900, 3300, .0030, .85)),
    "lino": ([330, 690, 1250, 1960], .008, .12, (.012, .8), (520, 2700, .0062, 1.2)),
    "carpet": ([290, 430], .010, .15, (.024, 1.3), (300, 1100, .0110, .60)),
}


def foot(floor, weight=1., soft=0.):
    """Heel, then the ball of the foot. A soft one lands nearly at once."""
    x = d.zero(.44)
    second = d.random(.10, .155)*(1.-.45*soft)
    if floor == "gravel":
        for at, length, gain in ((.01, .11, 1.), (second, .15, .75)):
            t = d.ticks(length)
            lean = d.random(.86, 1.16)
            stones = grains(len(t), 1100, ((1240*lean, .0017, .7), (1980*lean, .0013, 1.), (2870*lean, .0010, .8)), 2.8)
            stones += .7*d.noise(t, 600, 2500)*d.contour(t, 75., .05, 1.)**2
            d.add(x, stones*d.ramp(t, .006, length*.85)**1.6, at, gain*weight)
        return x
    hz, decay, spread, (dull, heavy), (lo, hi, skin, grit) = FLOORS[floor]
    for at, gain in ((.01, 1.-.35*soft), (.01+second, .57+.2*soft)):
        t = d.ticks(.30)
        body = .62*d.modes(t, np.array(hz)*d.random(1.-spread, 1.+spread, len(hz)), decay, 0., .34)
        body += heavy*d.noise(t, 270, 900)*np.exp(-t/(dull*d.random(.8, 1.2)))
        body += grit*(1.-.5*soft)*d.noise(t, lo, hi)*np.exp(-t/(skin*(1.+soft)))
        d.add(x, body*d.ramp(t, .0011+.004*soft, .06), at, gain*weight)
    # The sole leaves the floor again.
    t = d.ticks(.17)
    d.add(x, d.noise(t, 420, 1700)*d.ramp(t, .05, .09), .16, .06*weight)
    return x


def walk(x, at, gaps, floor, near, weight=1., soft=0.):
    """Steps with a distance of their own, from the first to the last."""
    for i in range(len(gaps)+1):
        u = i/max(1, len(gaps))
        here = near[0]+(near[1]-near[0])*u
        d.add(x, far(foot(floor, d.random(.8, 1.12), soft), here), at, weight)
        if i < len(gaps):
            at += gaps[i]
    return at


def paces(count, gap, sway=.07):
    return [gap*d.random(1.-sway, 1.+sway) for _ in range(count)]


def rooms(close, away, seconds, dull=2100., near=.13, wide=.62):
    """What lies beside the receiver has hardly any room. The rest is mostly room."""
    a = room(close, seconds*.6, near, dull)
    b = room(away, seconds, wide, dull)
    x = np.zeros(max(len(a), len(b)))
    d.add(x, a)
    return d.add(x, b)


def laid(x, at, under, soft=1., cord=True):
    """A receiver goes down on wood, laminate or paint and comes to rest."""
    handled(x, at, .7)
    handled(x, at+.19, .4)
    for off, gain in ((.43, 1.), (.456, .45), (.54, .57), (.571, .2), (.622, .24)):
        equipment.hit(x, at+off, 1.8*gain*soft, SHELL, .018, .62)
        equipment.hit(x, at+off+.002, 1.2*gain, under, .034, .2)
    if cord:
        when = at+.72
        gap = .06
        level = .42
        while level > .12:
            equipment.hit(x, when, level*d.random(.6, 1.), CORD, .007, .8)
            when += gap*d.random(.8, 1.2)
            gap *= 1.16
            level *= .81
    return x


def hung_up(under, pause, gentle=0.):
    """A hand takes it, nobody says anything, and the hook goes down.

    Returns the sound. The wire dies with the hook, hook_at() says when.
    """
    x = d.zero(pause+1.05)
    for at in (.02, .061, .12):
        equipment.hit(x, at, .3, CORD, .007, .8)
    for at, gain in ((.17, .74), (.198, .31), (.262, .22)):
        equipment.hit(x, at, 1.6*gain*(1.-.4*gentle), SHELL, .016, .6)
        equipment.hit(x, at+.001, .8*gain, under, .03, .2)
    handled(x, .25, .85)
    handled(x, .49, .45)
    # Cloth, and the shell against an ear or a chin.
    at = .8
    while at < pause-.1:
        t = d.ticks(d.random(.16, .4))
        rub = d.noise(t, 300, 1300)*d.contour(t, 23., 0., 1.)**2*d.ramp(t, .06, .1)
        d.add(x, rub, at, d.random(.05, .13))
        at += d.random(.35, .7)
    handled(x, pause, .5)
    hook = hook_at(pause)
    equipment.hit(x, hook-.034, 1.3*(1.-.5*gentle), [402, 866, 1530, 2720], .011, .7)
    x[round(hook*d.SR):] = 0.
    d.add(x, field.tap(d.ticks(.09), 940, .006, .9), hook-.001, 1.2*(1.-.4*gentle))
    return x


def hook_at(pause):
    return pause+.44


# ---------------------------------------------------------------------------
# The Grange. A long timber hall under an iron roof, the telephone on a counter.

COUNTER = [251, 398, 702]


def hall_roof():
    """Rain on the whole length of the roof, and what the gutter lets go."""
    t = d.ticks(27.75)
    gust = d.contour(t, .23, .22, 1.15)*d.contour(t, .9, .8, 1.1)
    x = d.noise(t, 330, 980) + .52*d.noise(t, 900, 2100)
    x = .8*x*gust + .5*weather.shower(t, 150., False, True)*d.contour(t, 1.3, .3, 1.1)
    tail = d.ticks(1.1)
    hall = d.noise(tail, 200, 1500)*np.exp(-tail/.21)
    x = d.norm(x) + .9*d.norm(signal.oaconvolve(x, hall)[:len(x)])
    x = d.norm(d.seam(x))
    at = .7
    while at < len(x)/d.SR:
        around(x, far(field.drip(), .47), at, d.random(1.5, 2.9))
        at += d.random(.9, 3.4)
    return x


def _tubes(seconds, loose):
    """Old ballasts. The hum has no pitch of its own, only its edge."""
    t = d.ticks(seconds)
    cycles = 120.+d.contour(t, .3, -.03, .03)
    x = np.zeros_like(t)
    for k, gain in ((3, 1.), (4, .5), (5, .74), (6, .3), (8, .37), (10, .2), (13, .16), (17, .08)):
        x += gain*d.wave(t, cycles*k, 1.3*k)*d.contour(t, .8, .7, 1.05)
    edge = np.maximum(d.wave(t, cycles), 0.)**17
    x += loose*d.norm(d.ring(edge, 1130, .0016) + .6*d.ring(edge, 2210, .0011))*d.contour(t, 2.1, .1, 1.)
    x += .3*d.noise(t, 500, 2600)
    return d.seam(x)


def hall_tubes():
    return _tubes(17.75, .9)


def hall_kettle():
    """The one with the whistle in the lid. It never quite holds a note."""
    t = d.ticks(12.75)
    hz = 1486*d.contour(t, 2.2, .985, 1.012)*d.contour(t, 9., .994, 1.006)
    breathy = d.noise(t, 900, 2900)
    x = np.sin(d.TAU*np.cumsum(hz)/d.SR)
    x += .34*np.sin(d.TAU*np.cumsum(hz*1.503)/d.SR + .7)*d.contour(t, 1.7, .2, 1.)
    x *= d.contour(t, 6.5, .55, 1.08)
    x += .27*breathy*d.contour(t, 11., .4, 1.)
    # A kitchen with its door open, at the other end of the hall.
    lid = d.norm(d.ring(d.impact(len(t), 17, 2.), 830, .012) + .6*d.ring(d.impact(len(t), 17, 2.), 1390, .008))
    x += .16*lid
    tail = d.ticks(.9)
    hall = d.noise(tail, 300, 2300)*np.exp(-tail/.16)
    x = .55*d.norm(x) + .8*d.norm(signal.oaconvolve(x, hall)[:len(x)])
    return d.seam(d.band(x, 420, 2500))


def _chain(seconds):
    """Steel links over a steel tube. Slow, then all of it, then a heap."""
    x = d.zero(seconds+.6)
    at = .01
    while at < seconds:
        rate = d.shape(at/seconds, [0., .18, .32, .7, .93, 1.], [9., 15., 6., 27., 44., 40.])
        gain = d.random(.3, 1.)
        t = d.ticks(.06)
        # Every link turns another edge to the tube.
        link = d.modes(t, d.random(1150, 3350, 3), .0055, 0., .2) + .7*d.noise(t, 1100, 3400)*np.exp(-t/.0014)
        d.add(x, link, at, gain)
        if d.random() < .3:
            t = d.ticks(.3)
            d.add(x, d.modes(t, np.array([412, 793, 1310])*d.random(.93, 1.07), .033, .01), at, .55*gain)
        at += d.random(.55, 1.5)/rate
    for off, gain in ((-.04, 1.), (.03, .6), (.09, .35), (.17, .2)):
        t = d.ticks(.4)
        heap = d.modes(t, d.random(330, 2300, 5), .024, 0., .1) + d.noise(t, 500, 2600)*np.exp(-t/.012)
        d.add(x, heap, seconds+off, 1.7*gain)
    return x


def panels(t, rate, modes, count=5):
    """Rain on sheet metal. Every sheet has its own pitch, and the wind has to
    get from one to the next."""
    x = np.zeros_like(t)
    for _ in range(count):
        lean = d.random(.78, 1.27)
        sheet = grains(len(t), rate, [(hz*lean*d.random(.94, 1.06), decay, gain) for hz, decay, gain in modes], 2.2)
        x += sheet*d.contour(t, .31, .0, 1.)**1.5
    return d.norm(x)


def _creak(seconds, rate):
    """Dry wood lets go in jumps, and no jump is like the last."""
    x = d.zero(seconds+.05)
    at = .01
    while at < seconds:
        u = at/seconds
        t = d.ticks(.05)
        jump = d.modes(t, np.array([470, 890, 1420])*(1.+.25*np.sin(np.pi*u))*d.random(.93, 1.07), .007, 0., .3)
        d.add(x, jump, at, d.random(.2, 1.)*np.sin(np.pi*u))
        at += d.random(.6, 1.5)/(rate[0]+(rate[1]-rate[0])*np.sin(np.pi*u))
    return d.norm(x)


def _shoes_away(x, at, count):
    return walk(x, at, paces(count, .45), "boards", (.93, .28), 1.25)


def hall_laid():
    """Maris leaves it on the counter and crosses the hall. A chain comes off."""
    close = laid(d.zero(1.5), .02, COUNTER)
    away = d.zero(9.1)
    at = _shoes_away(away, 1.05, 10)
    # The south door is on a spring.
    for off, gain in ((.55, .5), (1.32, 1.), (1.46, .35)):
        d.add(away, far(field.tap(d.ticks(.4), 262, .055, .5), .33), at+off, 3.1*gain)
    d.add(away, far(_chain(1.75), .47), 6.95, .74)
    return rooms(close, away, 1.05)


def hall_laid_2():
    """The last time. She does not hurry."""
    close = laid(d.zero(1.5), .02, COUNTER, .9)
    away = d.zero(5.6)
    walk(away, 1.2, paces(7, .55), "boards", (.93, .45), 1.25)
    return rooms(close, away, 1.05)


def hall_ramp():
    """Four chairs go down a plank ramp, each over the same loose board."""
    x = d.zero(7.6)
    for i in range(4):
        at = .05+i*1.62+d.random(-.1, .12)
        t = d.ticks(1.45)
        roll = grains(len(t), 120, ((271, .02, 1.), (486, .012, .7), (930, .006, .4)), 1.6)
        roll *= d.ramp(t, .3, .5)*d.contour(t, 7., .5, 1.)
        d.add(x, far(roll, .42), at, .5)
        gap = .34
        when = at+.12
        for _ in range(5):
            for off, gain in ((0., 1.), (gap*.42, .72)):
                t = d.ticks(.3)
                plank = .6*d.modes(t, np.array([287, 455, 720, 1180])*d.random(.84, 1.18, 4), .024, 0., .3)
                plank += d.noise(t, 270, 1000)*np.exp(-t/.017) + .5*d.noise(t, 900, 2600)*np.exp(-t/.005)
                d.add(x, far(plank, .45), when+off, 1.2*gain*d.random(.7, 1.1))
            when += gap
            gap *= .87
        # The loose one speaks under every chair.
        for off, gain in ((.71, 1.), (.79, .6)):
            d.add(x, far(d.modes(d.ticks(.4), [337, 612, 1190], .055, .008), .5), at+off, 2.3*gain)
    return rooms(d.zero(.1), x, 1.05)


def hall_back():
    """The kettle first, then the telephone."""
    x = d.zero(5.7)
    at = walk(x, .05, paces(3, .43), "boards", (.32, .33), 1.25)
    for off, gain in ((.36, 1.), (.41, .5), (.62, .6)):
        d.add(x, far(d.modes(d.ticks(.4), [611, 1240, 1810, 2390], .038, .01), .42), at+off, 1.6*gain)
    walk(x, at+.95, paces(6, .42), "boards", (.36, .95), 1.25)
    return rooms(d.zero(.1), x, 1.05)


def hall_up():
    return room(hung_up(COUNTER, 1.32), .3, .12, 2300.)


def hall_folding():
    """Four folding chairs. Seat up, frame shut, and against the others."""
    x = d.zero(8.3)
    at = .1
    for i in range(4):
        for off, gain, hz in ((0., .7, [366, 711, 1247, 1882]), (.24, 1., [331, 655, 1190, 2050]),
                              (.262, .55, [823, 1604, 2480]), (.88, .8, [295, 577, 1010, 1730])):
            t = d.ticks(.4)
            clap = d.modes(t, np.array(hz)*d.random(.96, 1.04), .035, .02, .25)
            clap += .7*d.noise(t, 700, 3000)*np.exp(-t/.006)
            d.add(x, far(clap, .52), at+off*d.random(.9, 1.15), 1.5*gain)
        slide = d.ticks(.3)
        d.add(x, far(d.noise(slide, 400, 1900)*d.contour(slide, 40., .1, 1.)*d.ramp(slide, .05, .1), .5), at+.55, .3)
        at += 1.85+d.random(-.2, .25)
    return rooms(d.zero(.1), x, 1.05)


LAMPS = [.32, 1.62, 2.93]


def hall_dark():
    """Three switches on one plate per row of lamps, and then the big door."""
    x = d.zero(8.6)
    walk(x, .75, paces(1, .43), "boards", (.55, .52), 1.1)
    walk(x, 2.05, paces(1, .43), "boards", (.47, .43), 1.1)
    for i, at in enumerate(LAMPS):
        for off, gain in ((0., 1.), (.019, .5)):
            t = d.ticks(.2)
            snap = d.modes(t, [402, 733, 1390, 2210], .016, .02, .2) + .9*d.noise(t, 900, 3200)*np.exp(-t/.003)
            d.add(x, far(snap, .62-.06*i), at+off, 1.9*gain)
    walk(x, 3.5, paces(4, .47), "boards", (.4, .25), 1.2)
    # Wheels and a cane are outside already. Nobody comes back for anything.
    d.add(x, far(_creak(.9, (17., 41.)), .4), 5.95, .17)
    for off, gain in ((0., 1.), (.07, .45), (.31, .3)):
        slam = field.tap(d.ticks(.9), 243, .11, .5) + .5*d.modes(d.ticks(.9), [331, 517, 874], .09, .01)
        d.add(x, far(slam, .42), 7.05+off, 3.4*gain)
    return rooms(d.zero(.1), x, 1.25, wide=.8)


def hall_small():
    """Light feet on boards. They stop twice and then come all the way."""
    x = d.zero(6.75)
    at = .05
    beats = [.41, .39, 1.02, .37, .40, .38, .36, .97, .35, .34]
    for i in range(len(beats)+1):
        u = i/len(beats)
        d.add(x, far(foot("boards", d.random(.8, 1.05), .85), .27+.67*u**1.2), at, .82)
        if i < len(beats):
            at += beats[i]*d.random(.95, 1.05)
    # One of the boards has been waiting for it.
    d.add(x, far(_creak(.6, (22., 55.)), .45), 1.1, .13)
    return rooms(d.zero(.1), x, 1.05)


def hall_small_up():
    """Two hands. The same breath as on the other line, once. Then the hook."""
    x = hung_up(COUNTER, 2.5, .8)
    d.add(x, _breath(2, .62, .0), 1.05, .21)
    x[round(hook_at(2.5)*d.SR)+200:] = 0.
    return x


# ---------------------------------------------------------------------------
# East Ridge Market. The telephone is by the till, the door at the far end.

LAMINATE = [307, 512, 1130]


def store_cooler():
    """The compressor under the drinks, and the bottles on top of it."""
    t = d.ticks(18.75)
    turn = 29.1*d.contour(t, .3, .995, 1.005)
    phase = np.cumsum(turn)/d.SR
    x = np.zeros_like(t)
    for k, gain in ((12, 1.), (14, .5), (16, .8), (20, .55), (24, .6), (28, .3), (36, .24), (48, .12)):
        x += gain*np.sin(d.TAU*phase*k + 1.9*k)*d.contour(t, .9, .6, 1.05)
    stroke = np.diff(np.floor(phase), prepend=0.).clip(0., 1.)*d.random(.6, 1., len(t))
    glass = np.zeros_like(t)
    for hz, decay, gain in ((1630, .010, 1.), (2140, .008, .8), (2760, .007, .5)):
        glass += gain*d.norm(d.ring(stroke, hz, decay))
    x = d.norm(x) + .34*glass*d.contour(t, 1.1, .05, 1.)**2 + .4*d.noise(t, 340, 1300)
    return d.seam(x)


def store_rain():
    """An awning, a shop window and the tube in the sign."""
    t = d.ticks(24.75)
    x = .7*d.noise(t, 380, 1500)*d.contour(t, .33, .25, 1.15)
    x += .55*weather.shower(t, 620., True)*d.contour(t, .5, .2, 1.15)
    x += .33*grains(len(t), 21, ((430, .013, 1.), (870, .007, .8), (1760, .004, .5)), 2.)
    x = d.norm(x)
    buzz = np.maximum(d.wave(t, 120.), 0.)**13
    x += .2*d.norm(d.ring(buzz, 1810, .0013) + d.ring(buzz, 960, .002))*d.contour(t, 1.9, 0., 1.)**2
    return d.seam(x)


def _shop_bell(x, at, near, gain=1.):
    """A brass bell on a leaf spring over the door."""
    swing = .11
    level = 1.
    while level > .1:
        t = d.ticks(.5)
        bell = d.modes(t, [1742, 2384, 2391, 2890, 3310], .16, .001, .22)
        bell += .5*d.noise(t, 1300, 3400)*np.exp(-t/.002)
        d.add(x, far(bell*d.ramp(t, .0006, .1), near), at, 2.6*level*gain)
        at += swing*d.random(.85, 1.15)
        swing *= 1.05
        level *= .7
    return x


def store_laid():
    """Four seconds for the length of the store."""
    close = d.zero(2.3)
    # It is dropped more than laid, and rocks on its back.
    for off, gain in ((.05, 1.3), (.085, .6), (.20, .8), (.345, .5), (.455, .34), (.54, .22), (.6, .14)):
        equipment.hit(close, off, 1.9*gain, SHELL, .018, .62)
        equipment.hit(close, off+.002, 1.3*gain, LAMINATE, .03, .3)
    for i in range(7):
        equipment.hit(close, .72+.09*i*d.random(.85, 1.15), .4*.8**i, CORD, .007, .8)
    away = d.zero(6.4)
    walk(away, .32, paces(13, .285, .05), "lino", (.9, .34), 1.35)
    t = d.ticks(.13)
    squeak = d.wave(t, d.shape(t, [0., .05, .13], [890, 1230, 1050]))*d.ramp(t, .02, .05)
    d.add(away, far(squeak, .55), 1.18, .6)
    _shop_bell(away, 4.31, .5)
    d.add(away, far(field.tap(d.ticks(.4), 266, .06, .5), .36), 5.5, 2.6)
    return rooms(close, away, .55)


def store_van():
    """Behind the back wall. It catches the second time."""
    t = d.ticks(7.4)
    x = np.zeros_like(t)
    for at, seconds in ((.05, .95), (1.45, .8)):
        s = d.ticks(seconds)
        labour = .45 + .55*np.maximum(np.sin(d.TAU*np.cumsum(d.shape(s, [0., seconds], [6.4, 8.2]))/d.SR), 0.)
        whine = d.wave(s, 430*labour**.3) + .6*d.wave(s, 860*labour**.3) + .5*d.noise(s, 380, 1300)
        d.add(x, whine*labour*d.ramp(s, .03, .05), at, .55)
    speed = d.shape(t, [0., 2.2, 2.5, 3.5, 3.8, 5., 5.3, 7.4], [0., 0., 31., 21., 26., 47., 35., 55.])
    engine = _engine(t, speed*d.contour(t, 9., .97, 1.03), 2)
    leaves = d.shape(t, [0., 2.2, 2.35, 3.9, 5.2, 7.4], [0., 0., 1., 1., .62, 0.])
    x += engine*leaves*.62
    tyres = d.noise(t, 500, 2100)*d.shape(t, [0., 3.8, 4.6, 5.8, 7.4], [0., 0., .7, .5, 0.])
    x += .5*tyres
    return rooms(d.zero(.1), far(x, .52), .5, 1500.)


def _engine(t, turns, strokes):
    """Firing order and the pipe behind it. The pitch is in the orders."""
    phase = np.cumsum(turns)*strokes/d.SR
    fire = np.diff(np.floor(phase), prepend=0.).clip(0., 1.)*d.random(.6, 1.15, len(t))
    x = .5*d.norm(d.ring(fire, 390, .0022) + .7*d.ring(fire, 820, .0017) + .5*d.ring(fire, 1500, .0012))
    pipe = np.zeros_like(t)
    for k in range(3, 17):
        pipe += np.sin(d.TAU*phase*k + 1.7*k + d.contour(t, 9., -.8, .8))*d.contour(t, 6., .3, 1.)/k**.7
    return x + .8*d.norm(pipe)


def store_stops():
    """The compressor shakes on its feet and lets go of the bottles."""
    x = d.zero(1.7)
    gap = .062
    at = .03
    level = 1.
    for _ in range(9):
        equipment.hit(x, at, 1.6*level, [277, 418, 690], .035, .3)
        for hz in (1630, 2140, 2760):
            equipment.hit(x, at+d.random(0., .03), .5*level, [hz*d.random(.97, 1.03)], .012, .2)
        at += gap
        gap *= 1.18
        level *= .77
    return rooms(d.zero(.1), far(x, .66), .55)


def store_back():
    """The bell, and more feet than went out. All of them are wet."""
    x = d.zero(5.6)
    _shop_bell(x, .04, .5)
    for i in range(6):
        begin = .35+.42*i+d.random(-.08, .1)
        count = 9-i if i else 9
        gap = (.31, .47, .52, .44, .61, .5)[i]
        near = (.35, (.97, .7, .62, .66, .55, .5)[i])
        walk(x, begin, paces(min(count, int((5.1-begin)/gap)), gap, .1), "lino", near, 1.1 if i else 1.3, .2)
    for _ in range(7):
        t = d.ticks(.07)
        lo = d.random(720, 1100)
        squeak = d.wave(t, d.shape(t, [0., .07], [lo, lo*1.3]))*d.ramp(t, .015, .03)
        d.add(x, far(squeak, d.random(.4, .65)), d.random(.8, 4.9), d.random(.2, .5))
    # A blanket or a tarpaulin with water in it.
    for at in (2.9, 4.1):
        t = d.ticks(.5)
        d.add(x, far(d.noise(t, 420, 2300)*d.ramp(t, .02, .4)**2*d.contour(t, 25., .3, 1.), .5), at, .8)
    return rooms(d.zero(.1), x, .55)


def store_up():
    return room(hung_up(LAMINATE, 1.06), .22, .12, 2500.)


# ---------------------------------------------------------------------------
# The desk at Pine Rest. The long cord, a clock and one hall with twelve doors.

BLOTTER = [226, 341]


def motel_room():
    """Rain on a storm window, a baseboard heater and the clock over the keys."""
    t = d.ticks(24.75)
    x = .8*d.noise(t, 360, 1250)*d.contour(t, .3, .25, 1.15)
    x += .5*weather.shower(t, 330., True)*d.contour(t, .6, .2, 1.15)
    x = .37*d.norm(d.seam(x))
    for i in range(24):
        s = d.ticks(.09)
        tock = d.modes(s, np.array([912, 1580, 2470])*(1. if i % 2 else .93), .006, .004, .3)
        tock += .4*d.noise(s, 1200, 3300)*np.exp(-s/.0011)
        around(x, tock, i+.2, 4.2 if i % 2 else 3.3)
    at = 2.1
    while at < 24.:
        s = d.ticks(.25)
        fin = d.modes(s, np.array([523, 1190, 1960])*d.random(.95, 1.05), .03, .01)
        around(x, fin, at, d.random(.5, 1.2))
        at += d.random(.25, .7) if d.random() < .4 else d.random(3., 6.5)
    return x


def motel_laid():
    """Paper under it. Keys off a hook, then slippers on lino and on carpet."""
    close = laid(d.zero(1.8), .02, BLOTTER, .62)
    away = d.zero(7.)
    at = 1.5
    for i in range(11):
        s = d.ticks(.3)
        key = d.modes(s, d.random(1450, 3300, 3), .03, .01, .2) + .3*d.noise(s, 1600, 3400)*np.exp(-s/.002)
        d.add(away, far(key, .8-.02*i), at, d.random(.35, 1.)*(1.25 if i < 6 else .7))
        at += d.random(.03, .12) if i < 6 else d.random(.35, .6)
    walk(away, 2.15, paces(3, .55), "lino", (.8, .6), 1.05, .5)
    walk(away, 4.3, paces(4, .53), "carpet", (.6, .4), 1.5, .5)
    return rooms(close, away, .75)


def _ice(shell, pieces, seconds, near):
    x = d.zero(seconds+.8)
    for _ in range(pieces):
        at = .05+(seconds-.1)*d.random()**1.15
        step = d.random(.05, .11)
        gain = d.random(.3, 1.)
        hz = d.random(1050, 1900)
        for _ in range(4):
            s = d.ticks(.06)
            cube = d.modes(s, [hz, hz*1.62], .006, .02) + .7*d.noise(s, 900, 3200)*np.exp(-s/.0016)
            d.add(x, cube, at, .9*gain)
            s = d.ticks(.2)
            pail = np.zeros_like(s)
            for mode, decay, level in shell:
                pail += level*np.sin(d.TAU*mode*d.random(.9, 1.1)*s)*np.exp(-s/(decay*d.random(.6, 1.1)))
            d.add(x, pail, at, .55*gain)
            at += step
            step *= .66
            gain *= .58
    return far(x, near)


def motel_ice():
    """Behind the machine at room 6. Somebody small has the scoop."""
    x = d.zero(4.3)
    d.add(x, far(field.clack("switch"), .42), .03, 1.4)
    d.add(x, _ice(((318, .026, 1.), (571, .019, .8), (990, .012, .5)), 30, 2.3, .43), .62, 1.)
    d.add(x, far(field.tap(d.ticks(.3), 271, .05, .5), .4), 3.55, 1.5)
    return rooms(d.zero(.1), x, .95, 1700., wide=.85)


def motel_ice_2():
    """The same scoop and a smaller bucket."""
    x = d.zero(3.6)
    d.add(x, _ice(((437, .022, 1.), (792, .016, .8), (1360, .010, .5)), 21, 1.9, .43), .05, 1.)
    d.add(x, far(field.tap(d.ticks(.3), 318, .045, .5), .4), 2.75, 1.4)
    return rooms(d.zero(.1), x, .95, 1700., wide=.85)


def motel_back():
    """Slippers, and beside them somebody who takes two steps for each of hers."""
    x = d.zero(5.7)
    walk(x, .06, paces(4, .60), "carpet", (.4, .62), 1.5, .5)
    walk(x, 3.05, paces(3, .60), "lino", (.72, .97), 1.05, .5)
    walk(x, .2, paces(9, .30, .12), "carpet", (.42, .66), 1.1, .8)
    walk(x, 3.2, paces(6, .29, .12), "lino", (.74, .95), .72, .8)
    for at in (.9, 1.9, 2.7, 3.7, 4.4):
        s = d.ticks(.25)
        d.add(x, far(d.modes(s, d.random(1500, 3200, 3), .025, .01, .2), .6), at+d.random(-.1, .1), .3)
    # One bucket is full.
    for at in (1.3, 2.4, 3.9, 4.7):
        d.add(x, _ice(((437, .022, .6), (792, .016, .5)), 2, .2, .6), at, .5)
    return rooms(d.zero(.1), x, .75)


def motel_up():
    return room(hung_up(BLOTTER, 1.55, .2), .3, .12, 2300.)


# ---------------------------------------------------------------------------
# The window phone at the co-op, over the packing floor and the yard.

SILL = [283, 447, 860]


def mill_line():
    """Rollers, a drive chain and apples going past. Down on the floor."""
    t = d.ticks(20.75)
    pull = d.contour(t, .5, .97, 1.03)
    phase = np.cumsum(pull)/d.SR
    rollers = np.diff(np.floor(phase*13.), prepend=0.).clip(0., 1.)*d.random(.5, 1., len(t))
    links = np.diff(np.floor(phase*41.), prepend=0.).clip(0., 1.)*d.random(.4, 1., len(t))
    x = d.norm(d.ring(rollers, 362, .012)) + .7*d.norm(d.ring(rollers, 790, .008))
    x += .5*d.norm(d.ring(links, 1510, .004)) + .4*d.norm(d.ring(links, 2380, .003))
    for k, gain in ((7, .6), (8, .8), (11, .5), (16, .25)):
        x += gain*d.wave(t, 58.3*k*pull, 1.1*k)*d.contour(t, 1.1, .6, 1.)
    fruit = d.ring(d.impact(len(t), 9, 2.), 334, .017)
    x += .5*d.norm(fruit) + .5*d.noise(t, 350, 1200)
    tail = d.ticks(1.2)
    shed = d.noise(tail, 240, 1500)*np.exp(-tail/.2)
    x = .6*d.norm(x) + .9*d.norm(signal.oaconvolve(x, shed)[:len(x)])
    return d.seam(far(x, .7))


def mill_roof():
    """Corrugated iron without a ceiling under it."""
    t = d.ticks(26.75)
    gust = d.contour(t, .27, .25, 1.15)*d.contour(t, 1.3, .8, 1.1)
    x = panels(t, 160, ((620, .005, .8), (1190, .0036, 1.), (1870, .0026, .8), (2640, .002, .5)))
    x = x*gust + .8*d.noise(t, 360, 1700)*gust
    x += .3*grains(len(t), 16, ((355, .02, 1.), (710, .012, .7)), 2.)
    return d.seam(x)


def _boots(x, at, count, gap, near, floor="iron", weight=1.3):
    return walk(x, at, paces(count, gap), floor, near, weight)


def mill_laid():
    """Paint and a pane beside it. Ira's boots go down to the floor."""
    close = laid(d.zero(1.6), .02, SILL)
    for off, gain in ((.45, 1.), (.56, .5)):
        t = d.ticks(.3)
        pane = d.modes(t, [512, 1040, 1710], .03, .004)*(1.+.8*d.wave(t, 47.))
        d.add(close, pane, off, .5*gain)
    away = d.zero(6.9)
    at = walk(away, 1.05, paces(2, .47), "boards", (.92, .8), 1.3)
    _boots(away, at+.55, 9, .39, (.72, .3))
    return rooms(close, away, .95)


def mill_steps():
    """One after the other up the bank. The fourth step is not there."""
    x = d.zero(8.2)
    for man in range(5):
        at = .05+man*1.27+d.random(-.06, .06)
        pace = d.random(.37, .43)
        weight = d.random(.95, 1.25)
        lean = d.random(.0, .12)
        for i in range(7):
            if i == 3:
                # The next one is a long way up, and it takes all of him.
                at += pace*.83
                weight *= 1.45
            elif i == 4:
                weight /= 1.45
            d.add(x, far(foot("stair", weight), .5-lean+.02*i), at, 1.2)
            at += pace*d.random(.95, 1.05)
    return rooms(d.zero(.1), x, .7, 1600., wide=.42)


def mill_rails():
    """Gravel, a rail, and nothing. Then gravel again."""
    x = d.zero(7.8)
    for man, weight in enumerate((.95, .5, .42, .34)):
        walk(x, .05+man*.31, paces(5, .47), "gravel", (.56-.04*man, .5-.04*man), weight)
    for at, gain in ((2.95, 1.), (3.11, .8), (3.42, .7)):
        t = d.ticks(.9)
        rail = d.modes(t, [641, 1190, 1872, 2590], .17, .002, .15) + .6*d.noise(t, 900, 3000)*np.exp(-t/.004)
        d.add(x, far(rail, .48), at, 1.2*gain)
    for man, weight in enumerate((.95, .5, .42, .34)):
        walk(x, 5.15+man*.28, paces(4, .43), "gravel", (.46-.04*man, .33), weight)
    return rooms(d.zero(.1), x, .5, 1600., wide=.3)


def mill_whistle():
    """The yard horn. Twice is for the end of a shift."""
    x = d.zero(4.7)
    for at, seconds in ((.05, .95), (1.55, 1.25)):
        t = d.ticks(seconds)
        press = d.shape(t, [0., .09, .25, seconds-.12, seconds], [.0, .8, 1., 1., .0])
        horn = np.zeros_like(t)
        for hz, gain in ((349., 1.), (441., .8), (523., .55)):
            tone = hz*(.965+.035*press)
            horn += gain*(d.wave(t, tone) + .55*d.wave(t, 2*tone) + .35*d.wave(t, 3*tone) + .2*d.wave(t, 4*tone))
        horn += .5*d.noise(t, 500, 2600)
        d.add(x, far(horn*press*d.contour(t, 17., .85, 1.), .55), at, .5)
    # The bank across the river gives it back.
    late = d.band(x, 300, 1100)
    d.add(x, late.copy(), .62, .24)
    return rooms(d.zero(.1), x, 1.6, 1500., wide=.6)


def mill_run():
    """Boots on gravel, a tailgate and a truck that is already moving."""
    t = d.ticks(6.6)
    x = np.zeros_like(t)
    for man, weight in enumerate((1., .55, .8, .4)):
        at = .05+man*.62+d.random(0., .12)
        walk(x, at, paces(d.rng.integers(6, 9), .29, .08), "gravel", (.6-.05*man, d.random(.3, .4)), weight)
    for at, gain in ((3.55, 1.), (3.63, .5)):
        d.add(x, far(field.tap(d.ticks(.5), 274, .06, .8), .5), at, 3.*gain)
    speed = d.shape(t, [0., 3.4, 4.2, 5.4, 5.6, 6.6], [22., 22., 30., 44., 33., 41.])
    engine = _engine(t, speed, 3)
    x += far(engine, .55)*d.shape(t, [0., .8, 3.5, 5., 6.6], [0., .16, .42, .3, 0.])
    return rooms(d.zero(.1), x, .5, 1600., wide=.3)


def mill_back():
    """One pair of boots, up the iron and across the boards."""
    x = d.zero(5.6)
    at = _boots(x, .05, 8, .41, (.32, .76))
    walk(x, at+.44, paces(2, .46), "boards", (.82, .97), 1.35)
    return rooms(d.zero(.1), x, .95)


def mill_up():
    return room(hung_up(SILL, 1.4), .3, .12, 2300.)


# ---------------------------------------------------------------------------
# The booth in the west lot. Tin, glass and an armoured cord.

TIN = [297, 466, 811, 1320]


def booth_rain():
    """All of it lands within a yard of the receiver. The tube has a bad end."""
    t = d.ticks(22.75)
    gust = d.contour(t, .4, .3, 1.15)
    x = panels(t, 90, ((478, .008, 1.), (872, .006, 1.), (1430, .004, .8), (2310, .0026, .6)))
    x = x*gust + .55*weather.shower(t, 480., True)*d.contour(t, .8, .3, 1.1)
    x += .5*d.noise(t, 330, 1500)*gust
    x = d.norm(x)
    edge = np.maximum(d.wave(t, 120.), 0.)**9
    lamp = d.norm(d.ring(edge, 610, .003) + .7*d.ring(edge, 1490, .0015))
    x += .24*lamp*(.35+.65*(d.contour(t, 5., 0., 1.) > .28))
    return d.seam(x)


def _knock(level, near=1.):
    t = d.ticks(.5)
    x = d.modes(t, TIN, .047, .012, .22) + .8*d.modes(t, SHELL, .012, .02)
    x += .6*d.noise(t, 700, 3200)*np.exp(-t/.003)
    return far(x, near)*level


def _link():
    t = d.ticks(.05)
    return d.modes(t, d.random(1300, 3300, 3), .0042, 0., .1) + .5*d.noise(t, 1200, 3300)*np.exp(-t/.0012)


def _hose(seconds, count):
    x = d.zero(seconds+.06)
    for at in np.sort(seconds*d.random(0., 1., count)**1.3):
        d.add(x, _link(), at, d.random(.3, 1.))
    return x


def booth_cord():
    """It keeps swinging. The wind sees to that. Some of the swings miss."""
    x = d.zero(12.6)
    at = .3
    while at < 12.3:
        # The links of the hose turn against each other where it swings through.
        for _ in range(d.rng.integers(2, 8)):
            around(x, _link(), at-d.random(.1, .5), d.random(.05, .22))
        if d.random() < .8:
            level = d.random(.35, 1.)
            around(x, _knock(level), at)
            if level > .72:
                around(x, _knock(.3*level), at+d.random(.09, .14))
        at += .78*d.random(.94, 1.07)
    return x


def booth_drop():
    """She lets go of it."""
    x = d.zero(2.4)
    handled(x, .0, .8)
    d.add(x, _hose(.4, 23), .15, .62)
    for at, gain in ((.55, 1.25), (.67, .5), (1.18, .95), (1.29, .3), (1.83, .7)):
        d.add(x, _knock(gain), at, 1.5)
    return room(x, .1, .25, 2600.)


def booth_door():
    """The leaves fold on a dry pin. Then the shoulder of the road."""
    x = d.zero(6.4)
    t = d.ticks(.82)
    pin = np.diff((d.wave(t, d.shape(t, [0., .2, .5, .82], [38., 88., 61., 24.])) > .85).astype(float), prepend=0.).clip(0.)
    squeal = d.norm(d.ring(pin, 688, .013)) + .7*d.norm(d.ring(pin, 1390, .008))
    squeal += .5*d.wave(t, d.shape(t, [0., .3, .82], [940, 1310, 1010]))*d.contour(t, 31., 0., 1.)
    d.add(x, squeal*d.ramp(t, .1, .2), .02, .7)
    for at, gain in ((.76, 1.), (.83, .45)):
        d.add(x, _knock(gain), at, 1.9)
    walk(x, 1.25, paces(9, .43, .09), "gravel", (.86, .2), 1.05)
    return room(x, .12, .16, 2400.)


def booth_up():
    """The swinging has stopped. Nothing is said. It goes on the hook."""
    x = d.zero(2.5)
    handled(x, .05, .6)
    d.add(x, _hose(.36, 9), .22, .45)
    hook = 1.96
    equipment.hit(x, hook-.05, 1.2, [402, 866, 1530, 2720], .012, .7)
    equipment.hit(x, hook-.03, .9, TIN, .03, .4)
    x[round(hook*d.SR):] = 0.
    d.add(x, field.tap(d.ticks(.09), 940, .006, .9), hook-.001, 1.1)
    return x


# ---------------------------------------------------------------------------
# Bus 7 again, with other people in it.

def bus_one(tap):
    """He starts out of habit."""
    x = d.zero(1.2)
    d.add(x, tap(.95, 1.), .03)
    return room(x, .24, .22, 2500.)


def bus_some(tap, count):
    x = d.zero(.6+.5*count)
    at = .03
    for _ in range(count):
        d.add(x, tap(d.random(.8, 1.05), d.random(.985, 1.015)), at)
        at += .46+d.random(-.04, .05)
    return room(x, .24, .22, 2500.)


def _bus_door(x, at, gain=1.):
    """A hand lever and a rod. The leaves slap the seal."""
    for off, level in ((0., .7), (.06, .4), (.41, 1.), (.47, .5), (.55, .2)):
        d.add(x, far(field.tap(d.ticks(.4), 268, .05, .8), .8), at+off, 2.1*level*gain)
        equipment.hit(x, at+off, .9*level*gain, [612, 1190, 2070], .02, .5)
    t = d.ticks(.36)
    d.add(x, d.noise(t, 400, 1800)*d.ramp(t, .08, .16), at+.05, .5*gain)


def bus_boards():
    """Three men with nothing in their hands but a sign."""
    x = d.zero(6.9)
    _bus_door(x, .03)
    t = d.ticks(5.4)
    d.add(x, d.noise(t, 500, 2300)*d.ramp(t, .1, .5), .4, .085)
    for man, at in enumerate((.85, 1.95, 3.0)):
        near = (.82, .5+.1*man)
        end = walk(x, at, paces(2, .42), "iron", (.9, .84), 1.5)
        walk(x, end+.45, paces(4, .47), "lino", near, 1.7, .1)
    for at, gain in ((3.62, 1.), (3.77, .5), (3.86, .28), (4.95, .7), (5.06, .3)):
        s = d.ticks(.9)
        sign = d.modes(s, [318, 507, 794, 1236, 1870], .16, .003, .2)*(1.+.3*d.wave(s, 9.))
        d.add(x, far(sign + .7*d.noise(s, 800, 3200)*np.exp(-s/.004), .72), at, 1.35*gain)
    _bus_door(x, 5.75, .9)
    return room(x, .3, .3, 2200.)


def bus_doors():
    """Four people who take the steps one at a time, and a cane."""
    x = d.zero(9.)
    _bus_door(x, .03)
    t = d.ticks(7.5)
    d.add(x, d.noise(t, 500, 2300)*d.ramp(t, .1, .6), .4, .085)
    at = .9
    for i in range(4):
        end = walk(x, at, paces(2, .62), "iron", (.9, .86), 1.35, .4)
        end = walk(x, end+.6, paces(2, .6), "lino", (.8, .66-.08*i), 1.5, .5)
        if i == 1:
            for k in range(5):
                d.add(x, far(field.tap(d.ticks(.2), 690, .012, .7), .8), at+.28+.61*k, 1.5)
        # The seat takes each of them.
        s = d.ticks(.7)
        sigh = d.noise(s, 380, 1500)*d.ramp(s, .05, .6)**2
        d.add(x, far(sigh, .62-.06*i), end+.5, .85)
        at += 1.55
    _bus_door(x, 7.6, .9)
    return room(x, .3, .3, 2200.)


def bus_brake():
    """The lever, eleven teeth. Then he turns the key."""
    x = d.zero(3.6)
    at = .08
    for i in range(11):
        equipment.hit(x, at, 1.1*d.random(.7, 1.), [512, 1130, 1980, 2740], .008, .8)
        at += .045+.004*i
    for off, gain in ((.0, 1.), (.09, .6), (.2, .35), (.34, .2), (.5, .1)):
        equipment.hit(x, 1.32+off, 2.2*gain, [268, 392, 611], .05, .3)
    # Iron that is getting cold.
    for off in (1.95, 2.33, 3.02):
        equipment.hit(x, off, .5*d.random(.6, 1.), [1490, 2310], .012, .3)
    return room(x, .24, .24, 2200.)


# ---------------------------------------------------------------------------
# The other line at the Grange. It has carried the same child all night.

TAKE = "campaign/vo/c4_ident_stockyard_0.ogg"


def _breath(which, draw, out):
    """One breath from the take that Maris played. Drawn out, never repeated.

    The catch before the sob lasts a fifth of a second there. Its grains are laid
    over each other for as long as a child needs who is trying to be quiet.
    """
    take, rate = sf.read(d.RES / TAKE)
    if rate != d.SR or take.ndim != 1:
        raise ValueError("Check the stockyard take before drawing out its breath")
    source = d.norm(d.band(take, 330, 3300)[round(1.672*d.SR):round(1.858*d.SR)])
    grain = round(.034*d.SR)
    window = np.hanning(grain)

    def spin(seconds, lo, hi):
        x = d.zero(seconds+.04)
        for i in np.arange(0, len(x)-grain, grain//4):
            j = d.rng.integers(0, len(source)-grain)
            x[i:i+grain] += source[j:j+grain]*window
        return d.norm(d.band(x, lo, hi))

    x = d.zero(draw+max(out, 0.)+.4)
    u = np.linspace(0., 1., round((draw+.04)*d.SR))
    rise = d.shape(u, [0., .16, .55, .82, 1.], [0., .35, 1., .74, 0.])
    # Two or three catches on the way in. She has been crying.
    t = np.arange(len(u))/d.SR
    rise = rise*(1.-.55*np.maximum(np.sin(d.TAU*(3.1+.4*which)*t+which), 0.)**4)
    d.add(x, spin(draw, 420, 3200)[:len(u)]*rise, .0)
    if out > 0.:
        u = np.linspace(0., 1., round((out+.04)*d.SR))
        fall = d.shape(u, [0., .12, .4, 1.], [0., .8, .5, 0.])
        d.add(x, spin(out, 330, 1700)[:len(u)]*fall, draw+.12, .5)
    return x


def other_breath(which):
    draw, out = ((.71, .93), (.58, 1.07), (.83, .88), (.64, .99))[which-1]
    return _breath(which, draw, out)


def other_wire():
    """What stands behind it on the tape, without anybody on it."""
    t = d.ticks(19.75)
    x = d.noise(t, 440, 3310)*d.contour(t, .4, .7, 1.1)
    x += .5*d.wave(t, 360.) + .3*d.wave(t, 600.)
    # A gate somewhere behind her, on a chain.
    for at in (3.1, 9.6, 16.2):
        d.add(x, far(_chain(.5), .3), at+d.random(-.8, .8), .5)
    return d.seam(x)


def other_relay():
    """Maris puts the plug across."""
    x = d.zero(.72)
    for at, gain in ((.03, 1.), (.052, .5), (.31, .8), (.33, .35)):
        equipment.hit(x, at, 1.7*gain, [512, 963, 1720, 2660], .012, .8)
    t = d.ticks(.2)
    d.add(x, d.noise(t, 500, 3000)*d.ramp(t, .004, .15), .1, .7)
    return x


HALL = {
    "hall_roof": hall_roof, "hall_tubes": hall_tubes, "hall_kettle": hall_kettle, "hall_laid": hall_laid,
    "hall_laid_2": hall_laid_2, "hall_ramp": hall_ramp, "hall_back": hall_back, "hall_up": hall_up,
    "hall_folding": hall_folding, "hall_dark": hall_dark, "hall_small": hall_small, "hall_small_up": hall_small_up,
}
STORE = {
    "store_cooler": store_cooler, "store_rain": store_rain, "store_laid": store_laid, "store_van": store_van,
    "store_stops": store_stops, "store_back": store_back, "store_up": store_up,
}
MOTEL = {
    "motel_room": motel_room, "motel_laid": motel_laid, "motel_ice": motel_ice, "motel_ice_2": motel_ice_2,
    "motel_back": motel_back, "motel_up": motel_up,
}
MILL = {
    "mill_line": mill_line, "mill_roof": mill_roof, "mill_laid": mill_laid, "mill_steps": mill_steps,
    "mill_rails": mill_rails, "mill_whistle": mill_whistle, "mill_run": mill_run, "mill_back": mill_back,
    "mill_up": mill_up,
}
BOOTH = {
    "booth_rain": booth_rain, "booth_cord": booth_cord, "booth_drop": booth_drop, "booth_door": booth_door,
    "booth_up": booth_up,
}
OTHER = {
    "other_wire": other_wire, "other_relay": other_relay,
    **{f"other_breath_{i}": (lambda i=i: other_breath(i)) for i in range(1, 5)},
}


def bus(tap):
    """What else happens on Bus 7. The ring is the one from line.py."""
    return {"bus_one": lambda: bus_one(tap), "bus_four": lambda: bus_some(tap, 4),
            "bus_five": lambda: bus_some(tap, 5), "bus_boards": bus_boards, "bus_doors": bus_doors,
            "bus_brake": bus_brake}


PLACES = {"hall": HALL, "store": STORE, "motel": MOTEL, "mill": MILL, "booth": BOOTH, "other": OTHER}
# What is a long way from the receiver stays there.
LEVELS = {
    "hall_ramp": -28., "hall_folding": -26.5, "hall_dark": -26., "hall_small": -28.5, "hall_back": -26.,
    "store_van": -28.5, "store_stops": -26., "motel_ice": -30., "motel_ice_2": -30., "motel_back": -27.5,
    "mill_steps": -28., "mill_rails": -28.5, "mill_whistle": -25.5, "mill_run": -28., "mill_back": -26.,
    "booth_up": -26., "bus_one": -28., "bus_four": -25.5, "bus_five": -25., "bus_boards": -24., "bus_brake": -25.,
    "other_breath_1": -25., "other_breath_2": -25., "other_breath_3": -25., "other_breath_4": -25.,
}
BEDS = {"hall_roof", "hall_tubes", "hall_kettle", "store_cooler", "store_rain", "motel_room", "mill_line",
        "mill_roof", "booth_rain", "booth_cord", "other_wire"}
