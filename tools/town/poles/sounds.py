"""The sounds of the walk home: a flooded road under telephone wires.

    python3 tools/town/poles/sounds.py [name ...]

NumPy and ffmpeg. The helpers are those of tools/town/ride/sounds.py.
"""
from __future__ import annotations

import importlib.util
from pathlib import Path

import numpy as np

spec = importlib.util.spec_from_file_location("ride_sounds", Path(__file__).resolve().parents[1]/"ride/sounds.py")
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)
SR, TAU = r.SR, r.TAU


def valley(x, seconds, level, dull=1500., ring=True):
    """Far water and wet hills give a sound back late, dark and without shape."""
    t = r.ticks(seconds)
    tail = r.noise(len(t), 160, dull)*np.exp(-t/(seconds*.3))*np.clip(t/.03, 0, 1)
    tail /= np.sqrt(np.sum(tail**2))
    if ring:
        return x+level*r.through(x, tail)
    n = len(x)
    return x+level*r.through(np.concatenate([x, np.zeros(len(t))]), tail)[:n]


# Water. ----------------------------------------------------------------------

def water():
    n = 24*SR
    # The whole valley moves, slowly, and mostly low.
    far = r.noise(n, 90, 420)*r.slow(n, .4, .55, 1.1)
    near = r.noise(n, 260, 1100)*r.slow(n, .9, .35, 1.1)*r.slow(n, 5., .75, 1.1)
    grass = r.noise(n, 900, 3400)*np.clip(r.slow(n, .8, -.3, 1.), 0, 1)*r.slow(n, 9., .5, 1.1)
    def drop():
        s = r.burst(.05, 900, 6000, .0016, .0003)
        r.put(s, r.bubble(r.rand(1500, 3900), r.rand(4, 20), r.rand(.0022, .005)), r.rand(.002, .007), r.rand(.3, .9))
        return s
    def fat():
        s = r.burst(.12, 400, 3200, .004, .0005)
        r.put(s, r.bubble(r.rand(560, 1500), r.rand(5, 16), r.rand(.005, .012)), r.rand(.006, .016), r.rand(.6, 1.3))
        return s
    rain = r.patter(n, 1300, 26, drop, 2.6)*r.slow(n, .5, .7, 1.1)
    plop = r.patter(n, 34, 24, fat, 1.8)
    # Water that hangs on the fence wire runs off in small swallowed gulps.
    gulp = np.zeros(n)
    for _ in range(15):
        at = r.rand(0, 24)
        base = r.rand(260, 640)
        for _ in range(r.rng.integers(3, 11)):
            r.lay(gulp, r.bubble(base*r.rand(.8, 1.4), r.rand(3, 11), r.rand(.008, .022)), at, r.rand(.2, 1.))
            at += r.rand(.03, .16)
    # And laps at a post.
    for _ in range(11):
        t = r.ticks(r.rand(.35, .7))
        lap = r.noise(len(t), 170, 900)*np.sin(np.pi*t/t[-1])**2*r.slow(len(t), 18, .4, 1.)
        r.lay(gulp, lap, r.rand(0, 24), r.rand(.15, .4))
    x = .75*far+.55*near+.2*grass+.36*rain+.3*np.tanh(plop*.35)/.35+.75*gulp
    return r.band(x, 55, 6500)


# Wires. ----------------------------------------------------------------------

def whole(turns):
    """A phase that fits the ring."""
    return turns*(round(turns[-1])/turns[-1])


def hum(n, hz, wind, width):
    """One wire. The wind sheds off it a little faster when it blows harder. It
    never holds a note: it is noise as wide as `width` round a wandering middle."""
    turns = whole(np.cumsum(hz*(.8+.32*wind)*r.slow(n, .7, .955, 1.045)*r.slow(n, 6., .994, 1.006))/SR)
    i, q = (r.norm(r.band(r.rng.standard_normal(n), 0, width)) for _ in range(2))
    return i*np.sin(TAU*turns)+q*np.cos(TAU*turns)


def crowd(n, people):
    """Air shaped as mouths shape it, by many at once. Syllables without
    consonants, each voice from its own knots. There is no text in it."""
    middles = 250*(3100/250)**np.linspace(0, 1, 11)
    out = np.zeros(n)
    for _ in range(people):
        pitch = r.rand(92, 205)
        turns = whole(np.cumsum(pitch*r.slow(n, 1.1, .86, 1.17)*r.slow(n, 5., .97, 1.03))/SR)
        throat = np.zeros(n)
        for k in range(1, 15):
            throat += np.sin(TAU*k*turns+r.rand(0, TAU))/k**.7
        throat = r.norm(throat)+.8*r.noise(n, 250, 3000)
        first, second = r.slow(n, 4.3, 300, 760), r.slow(n, 3.9, 850, 2100)
        voice = np.zeros(n)
        for hz in middles:
            open_ = np.exp(-(np.log(hz/first)/.2)**2)+.5*np.exp(-(np.log(hz/second)/.17)**2)
            voice += r.band(throat, hz*.87, hz*1.15)*open_
        syllable = np.clip(r.slow(n, 6.5, -.45, 1.), 0, 1)
        phrase = np.clip(r.slow(n, .7, -.5, 1.4), 0, 1)
        out += voice*syllable*phrase
    return r.norm(out)


def wires():
    n = 28*SR
    wind = r.slow(n, .28, .15, 1.)*r.slow(n, 1.1, .7, 1.1)
    x = np.zeros(n)
    # Twelve wires, none in a simple ratio to another. Pairs lie close and beat.
    for hz in (171, 176.5, 233, 241, 262, 318, 327, 389, 437, 446, 557, 683):
        own = np.clip(.25+.75*wind*r.slow(n, .5, .2, 1.25), 0, 1.2)
        level = (own**2)*(230/hz)**.2*r.rand(.7, 1.1)
        x += level*(hum(n, hz, wind, hz*r.rand(.022, .04))+.22*hum(n, hz*2.02, wind, hz*.08))
    x = r.norm(x)
    # The pole is a sounding board, and the wind itself goes by the crossarm.
    air = r.noise(n, 210, 1300)*(.2+wind**1.5)
    x = r.norm(r.body(x+.6*air, [(196, 2.5, 1), (410, 2.5, 4), (905, 2, 3)]))
    # For a few seconds at a time it could be people.
    moment = np.zeros(n)
    t = np.arange(n)/SR
    for at, seconds, level in ((4.6, 5.2, .75), (14.2, 3.6, .5), (20.4, 6., 1.)):
        moment = np.maximum(moment, level*np.sin(np.pi*np.clip((t-at)/seconds, 0, 1))**2)
    voices = r.band(crowd(n, 9), 260, 1900)
    x = x*(1-.5*moment)+1.*r.norm(voices)*moment
    # Insulators tick when a wire shifts.
    for _ in range(7):
        r.lay(x, r.struck(.09, 700, 2900, 8, .009, .4, .001), r.rand(0, 28), r.rand(.15, .5))
    return r.band(valley(x, 1.1, .75), 120, 3400)


# One step through water to the shin. -----------------------------------------

def wade(seconds, lift, enter, heavy, depth, spray, trail, extra=None):
    """The foot comes out, swings, goes in, finds the road."""
    t = r.ticks(seconds)
    n = len(t)
    x = np.zeros(n)
    # The boot pulls out and water falls back off it.
    rise = np.exp(-((t-lift)/.085)**2)
    x += .42*r.noise(n, 230, 1500)*rise*r.slow(n, 30, .4, 1.1)
    for _ in range(round(16*spray)+5):
        r.put(x, r.bubble(r.rand(700, 2300), r.rand(5, 18), r.rand(.003, .008)), min(lift+.05+r.rng.exponential(.12), seconds-.1), r.rand(.05, .3))
    # The shin ploughs: a round moving push, not a slap.
    swing = np.where(t < enter, np.exp(-((t-enter)/.13)**2), np.exp(-(t-enter)/trail))
    x += .8*r.noise(n, 130, 620)*swing*r.slow(n, 17, .45, 1.1)
    x += .3*spray*r.noise(n, 700, 3800)*np.where(t < enter, np.exp(-((t-enter)/.05)**2), np.exp(-(t-enter)/(trail*.6)))*r.slow(n, 34, .3, 1.1)
    # A hole of air closes behind it.
    for off, lean, gain in ((.035, 1., 1.), (.095, 1.45, .5), (.15, 1.2, .35)):
        r.put(x, r.bubble(depth*lean, r.rand(3.5, 6), .03/lean), enter+off, .85*heavy*gain)
    for _ in range(round(24*heavy)):
        at = enter+.03+r.rng.exponential(trail*.9)
        r.put(x, r.bubble(r.rand(240, 1100), r.rand(3, 12), r.rand(.006, .018)), min(at, seconds-.12), r.rand(.05, .38))
    # The sole on asphalt, under water: only the low part arrives.
    r.put(x, r.struck(.22, 62, 300, 8, .03, .6, .006), enter+.13, .65*heavy)
    if extra:
        extra(x, enter)
    return r.band(x, 48, 5200, False)


def wade_1():
    return wade(1.35, .13, .46, 1., 235, .7, .2)


def wade_2():
    """Slower, and grass comes along on the ankle."""
    def weed(x, enter):
        t = r.ticks(.55)
        pull = r.noise(len(t), 1100, 4200)*np.clip(r.slow(len(t), 33, -.4, 1.), 0, 1)*np.sin(np.pi*t/t[-1])
        r.put(x, pull, enter-.3, .3)
    return wade(1.6, .2, .66, .75, 310, .35, .3, weed)


def wade_3():
    """The road is lower here than he thought."""
    def gulp(x, enter):
        r.put(x, r.bubble(148, 2.6, .055), enter+.1, 1.)
        r.put(x, r.bubble(205, 3.4, .04), enter+.23, .55)
    return wade(1.65, .11, .43, 1.35, 172, 1.05, .33, gulp)


def wade_4():
    """Short, a stone turns under the sole, and the wave comes back."""
    def stone(x, enter):
        r.put(x, r.creak(.13, (120, 70), ((360, 1.), (760, .6), (1250, .3)), .004), enter+.14, .28)
        r.put(x, r.struck(.1, 260, 1300, 9, .011, .5, .0015), enter+.3, .3)
        t = r.ticks(.5)
        r.put(x, r.noise(len(t), 200, 1000)*np.sin(np.pi*t/t[-1])**2*r.slow(len(t), 20, .3, 1.), enter+.42, .3)
    return wade(1.45, .08, .34, .85, 268, .5, .15, stone)


# Single things in the dark. --------------------------------------------------

def pole():
    x = np.zeros(round(3.4*SR))
    grain = ((118, .7), (187, 1.), (296, .8), (463, .5), (842, .22), (1370, .1))
    r.put(x, r.creak(1.25, (7, 13, 24, 31, 22, 12), grain, .017, .6), .12, 1.)
    r.put(x, r.creak(.62, (15, 21, 9), tuple((f*.88, g) for f, g in grain), .019, .6), 1.62, .5)
    # The foot of it moves in wet clay, and the wires take up the slack.
    t = r.ticks(1.7)
    r.put(x, r.noise(len(t), 70, 380)*np.sin(np.pi*t/t[-1])**2*r.slow(len(t), 11, .1, 1.), .3, .09)
    for at in (.9, 1.3, 2.1):
        r.put(x, r.bubble(r.rand(190, 330), 3., .02), at, .12)
    t = r.ticks(1.4)
    slack = sum(g*np.sin(TAU*f*t+4*np.exp(-t/.2))*np.exp(-t/.3) for f, g in ((213, 1.), (219.7, .8), (341, .5)))
    r.put(x, slack*r.ramp(t, .12, .6), 1.5, .035)
    return r.band(valley(x, .8, .3, 1100., False), 60, 2600, False)


def ring_far():
    """Two brass gongs and a clapper, four hundred metres of water away. The
    American cadence: two seconds of bell, four of nothing."""
    x = np.zeros(round(14.6*SR))
    gongs = []
    for base in (1016., 1283.):
        t = r.ticks(.9)
        tone = np.zeros(len(t))
        for ratio, gain, decay in ((1., 1., .15), (1.007, .6, .13), (1.51, .3, .09), (2.09, .5, .08), (2.72, .3, .07)):
            tone += gain*np.sin(TAU*base*ratio*t+r.rand(0, TAU))*np.exp(-t/decay)
        gongs.append(tone*r.ramp(t, .0015, .3))
    for start, seconds in ((.1, 2.), (6.1, 2.), (12.1, .93)):
        at, i = start, 0
        while at < start+seconds:
            r.put(x, gongs[i % 2], at, r.rand(.75, 1.)*min(1., .5+(at-start)*4))
            at += .05*r.rand(.97, 1.03)
            i += 1
    # Inside a house, through a wall, then over the water with the wind in it.
    x = r.body(x, [(1150, 1.5, 2), (430, 2, 3)], False)
    x = r.band(r.band(x, 380, 1500, False), 300, 2100, False)
    x = valley(valley(x, .3, .6, 1500., False), 1.2, .6, 1200., False)
    return x*r.slow(len(x), 2.3, .5, 1.1)


SOUNDS = {
    "water": (water, True, -23., 4, "Slow low noise for the moving flood, some thirty thousand drops with their bubbles, gulps at the fence wire, laps at a post."),
    "wires": (wires, True, -20., 4, "Twelve wires as narrow wandering noise that beats in pairs, a pole as sounding board, and three stretches in which nine throats without words come through the wind."),
    "wade_1": (wade_1, False, -23., 4, "One step in shin deep water: boot out, push of the shin, closing air, sole on asphalt."),
    "wade_2": (wade_2, False, -24., 4, "The same step slower, with grass dragging at the ankle."),
    "wade_3": (wade_3, False, -22.5, 4, "A deeper, heavier step with two low gulps of air."),
    "wade_4": (wade_4, False, -23.5, 4, "A short step on a stone that turns, and the small wave after it."),
    "pole": (pole, False, -25., 4, "Stick-slip of thick timber through low wood modes, wet clay at its foot, slack taken up by the wires."),
    "ring_far": (ring_far, False, -31., 4, "Two gongs struck twenty times a second, twice for two seconds and once cut short, dulled by a wall and a long way over water."),
}

if __name__ == "__main__":
    r.build(r.ROOT/"game/sound/town/poles", "tools/town/poles/sounds.py", SOUNDS)
