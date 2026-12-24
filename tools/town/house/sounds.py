"""Every sound of Alice Dunn's house, from nothing but numbers.

    python tools/town/house/sounds.py [name ...]

The four sounds of her call are built once. The room gets them as they are,
the red phone gets the very same strokes through carbon and wire (call_*.ogg).
"""
import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve()
sys.path.insert(0, str(HERE.parents[2]/"audio"))
import dsp as d
import wire

OUT = HERE.parents[3]/"game/sound/town/house"
WOOD = (92, 187, 305, 518, 840)


def thump(x, at, gain=1., low=70., wood=WOOD, decay=.045, click=.3):
    """Something stopped by timber."""
    s = d.ticks(.4)
    b = d.modes(s, wood, decay, .06)+.8*d.wave(s, low)*np.exp(-s/.05)
    b += click*d.noise(s, 700, 4200)*np.exp(-s/.004)
    return d.add(x, b*d.ramp(s, .0008, .05), at, gain)


def chatter(x, at, count, gap, gain, freqs, decay=.03, tighten=.8):
    for k in range(count):
        s = d.ticks(.16)
        d.add(x, d.modes(s, freqs, decay, .05), at, gain*.72**k)
        at += gap*tighten**k*d.random(.85, 1.15)
    return x


def spring(t, start, end, rate=34.):
    """A long door spring: its coils tick over one another and sing."""
    n = len(t)
    speed = d.shape(t, [0, start, (start+end)/2, end, t[-1]], [0, .3, 1., .5, 0])
    hits = d.impact(n, rate*9, 2.)*speed
    return sum(g*d.ring(hits, f, .05) for f, g in ((640, 1.), (1130, .7), (1890, .5), (3120, .3)))


# The four sounds of her call --------------------------------------------------

def screen():
    t = d.ticks(1.5)
    x = np.zeros_like(t)
    thump(x, .012, 1.6, 84, (118, 243, 402, 655, 1020), .04, .8)
    thump(x, .115, .62, 84, (118, 243, 402, 655), .035, .6)
    thump(x, .19, .27, 84, (118, 243, 402), .03, .5)
    chatter(x, .016, 9, .05, .3, (1420, 2310, 3380, 4700), .024)        # hook against its eye
    mesh = d.noise(t, 900, 5200)*np.exp(-t/.09)*(.5+.5*d.wave(t, 41))    # the wire cloth
    sing = d.modes(t, (212, 638, 1130), .33, .02)*.16
    return d.wet(x+.16*mesh+sing, .013, .22), -16


def platter():
    t = d.ticks(2.3)
    x = np.zeros_like(t)
    s = d.ticks(.5)
    d.add(x, d.noise(s, 420, 9800)*np.exp(-s/.011)+.9*d.modes(s, (163, 340), .03), .01, 1.5)
    for k in range(34):                                                  # each piece rings for itself
        at = .012+d.random()**2.4*.85
        size = d.random(.25, 1.)
        base = 1350/size**.55*d.random(.8, 1.25)
        q = d.ticks(.28)
        piece = d.modes(q, (base, base*1.58, base*2.41, base*3.17), .016+.05*size, .03)
        d.add(x, piece*d.ramp(q, .0004, .04), at, .62*size*np.exp(-at*2.3))
    q = d.ticks(1.3)                                                     # the rim goes round and lies down
    rate = np.interp(q, [0, 1.15], [8., 31.])
    beat = np.maximum(0, d.wave(q, rate))**7
    d.add(x, beat*d.modes(q % .05, (1710, 2790, 4080), .1)*np.exp(-q*1.6), .55, .30)
    return d.wet(x, .017, .2), -17


def stair():
    """Dry fir over a loose nail: it sticks and slips, first low, then it cries."""
    t = d.ticks(1.25)
    pitch = d.shape(t, [0, .10, .34, .62, .95, 1.25], [148, 205, 402, 463, 338, 290])*(1+.02*d.contour(t, 19, -1, 1))
    phase = np.cumsum(pitch)/d.SR
    slip = np.diff(np.floor(phase+.09*d.contour(t, 60, -1, 1)), prepend=0) > 0
    pulse = slip*d.random(.55, 1., len(t))*d.ramp(t, .07, .45)*d.contour(t, 13, .45, 1.)
    x = sum(g*d.norm(d.ring(pulse, f, r)) for f, r, g in ((412, .011, .8), (873, .008, 1.), (1490, .006, .62), (2350, .004, .3)))
    x += .22*d.norm(d.ring(pulse, 176, .03))
    thump(x, .02, 1.5, 58, (88, 171, 290), .05, .1)
    return d.wet(x, .021, .24), -17


def handle():
    t = d.ticks(1.7)
    x = np.zeros_like(t)
    turn = d.noise(t, 900, 4100)*d.contour(t, 26, .02, 1.)**2*d.shape(t, [0, .06, .5, .72, 1., 1.3, 1.7], [0, .5, .8, 0, .5, 0, 0])
    x += .12*turn
    for at, gain in ((.09, .3), (.31, .42), (.55, .9), (1.02, .35), (1.27, .6)):
        s = d.ticks(.22)
        d.add(x, d.modes(s, (1240, 2180, 3390, 4720), .022, .06)+.5*d.modes(s, (310, 620), .02), at, gain)
    thump(x, .6, 1.2, 64, (97, 199, 330), .05, .1)                       # against the bolt
    thump(x, .74, .5, 64, (97, 199, 330), .04, .1)
    return d.wet(x, .019, .2), -20


# Doors ------------------------------------------------------------------------

def screen_open():
    t = d.ticks(1.35)
    x = .6*d.norm(spring(t, .1, 1.05))*d.ramp(t, .06, .3)
    creak = d.impact(len(t), 260, 1.)*d.shape(t, [0, .2, .6, 1., 1.35], [0, .7, 1, .3, 0])
    x += .4*d.norm(d.ring(creak, 720, .012))+.2*d.norm(d.ring(creak, 1510, .008))
    chatter(x, .015, 3, .05, 1.6, (1420, 2310, 3380), .02)
    return d.wet(x, .016, .14), -23


def latch():
    x = d.zero(.8)
    chatter(x, .02, 4, .09, 1., (1420, 2310, 3380), .02, .9)
    thump(x, .03, .8, 90)
    return d.wet(x, .015, .18), -24


def rattle():
    x = d.zero(1.1)
    for at in (.03, .19, .33, .61):
        thump(x, at, d.random(.6, 1.), 74)
        chatter(x, at+.01, 2, .03, .35, (1240, 2180, 3390), .02)
    return d.wet(x, .018, .2), -20


def bolt():
    t = d.ticks(1.2)
    x = .5*d.noise(t, 500, 3300)*d.contour(t, 48, .1, 1.)*d.shape(t, [0, .08, .3, .44, .5, 1.2], [0, .6, .7, .9, 0, 0])
    thump(x, .47, 2.6, 78, (134, 302, 611, 1190, 2050), .05, .9)
    return d.wet(x, .017, .22), -19


def door():
    t = d.ticks(2.3)
    slip = d.impact(len(t), 75, 1.)*d.shape(t, [0, .15, .8, 1.6, 2.3], [0, 1, .5, .8, 0])
    x = d.norm(d.ring(slip, 288, .016))+.7*d.norm(d.ring(slip, 655, .01))+.35*d.norm(d.ring(slip, 1340, .006))
    x += .25*d.noise(t, 60, 400)*d.ramp(t, .2, .8)
    return d.wet(x*d.ramp(t, .1, .6), .022, .2), -25


# Things -----------------------------------------------------------------------

def paper():
    t = d.ticks(.75)
    x = d.noise(t, 900, 8200)*d.contour(t, 47, 0, 1)**2.4*d.shape(t, [0, .05, .3, .6, .75], [0, 1, .5, .6, 0])
    s = d.ticks(.05)
    return d.add(x, d.noise(s, 900, 5000)*np.exp(-s/.004), .62, 1.6), -27


def water(t, rate, low, high):
    hits = d.impact(len(t), rate, 4.)
    return sum(d.norm(d.ring(hits*(d.random(0, 1, len(t)) < .4), f, .006+4/f)) for f in np.geomspace(low, high, 7))/3


def tap():
    t = d.ticks(1.9)
    run = d.shape(t, [0, .25, .4, 1.45, 1.6, 1.9], [0, 0, 1, 1, .1, 0])
    x = run*(.8*d.noise(t, 700, 6500)+.5*water(t, 320, 380, 2400)+.4*d.noise(t, 130, 420))
    squeak = d.shape(t, [0, .02, .2, .26, 1.4, 1.42, 1.62, 1.68, 1.9], [0, .4, .5, 0, 0, .4, .4, 0, 0])
    return d.wet(x+.22*squeak*d.wave(t, 1130+90*d.contour(t, 9, -1, 1)), .014, .2), -23


def fill():
    t = d.ticks(1.7)
    rise = d.shape(t, [0, 1.35, 1.7], [620, 1750, 1800])
    x = d.noise(t, 900, 5200)*.4+water(t, 260, 600, 3000)
    x = x*d.ramp(t, .1, .25)+.8*d.wave(t, rise)*d.contour(t, 42, 0, 1)**2*d.ramp(t, .1, .3)
    return d.wet(x, .012, .15), -24


def tumbler(gain=1.):
    s = d.ticks(.5)
    return gain*(d.modes(s, (1630, 2740, 4360, 6100), .07, .01)+.6*d.modes(s, (240, 520), .02)+.4*d.noise(s, 1500, 8000)*np.exp(-s/.002))


def glass():
    x = d.zero(.7)
    d.add(x, tumbler(), .01)
    d.add(x, tumbler(.35), .085)
    return d.wet(x, .013, .16), -25


def shake(count, freqs, length):
    x = d.zero(length)
    for k in range(count):
        s = d.ticks(.05)
        at = .04+d.random()*(length-.2)
        d.add(x, d.modes(s, freqs, .006, .16)+.4*d.noise(s, 2000, 9000)*np.exp(-s/.001), at, d.random(.2, 1.))
    return x


def pills():
    x = shake(36, (1900, 3300, 5200), .85)
    chatter(x, .66, 1, .1, 1.3, (820, 1700, 2900), .012)
    return x, -26


def pillbox():
    x = shake(7, (2100, 3600), .7)
    chatter(x, .05, 1, .1, 1.5, (980, 2150, 3900), .012)
    chatter(x, .5, 1, .1, 1.9, (980, 2150, 3900), .012)
    return x, -26


def cut():
    x = d.zero(.8)
    chatter(x, .06, 1, .1, .7, (900, 1900, 3100), .012)
    s = d.ticks(.09)
    d.add(x, d.noise(s, 1300, 9500)*np.exp(-s/.0045), .33, 1.7)         # the tablet gives
    chatter(x, .335, 1, .1, 1.1, (540, 1210, 2600), .016)
    return d.add(x, shake(3, (2300, 3900), .3), .42, .8), -24


def click():
    x = d.zero(.35)
    return chatter(x, .03, 2, .11, 1., (900, 1900, 3100), .012), -27


def slide():
    t = d.ticks(.85)
    x = d.noise(t, 1500, 7200)*d.contour(t, 70, 0, 1)**2*d.shape(t, [0, .1, .5, .85], [0, 1, .35, 0])
    return x+.3*d.noise(t, 300, 900)*d.ramp(t, .05, .4), -30


def curtain():
    t = d.ticks(1.05)
    x = .7*d.noise(t, 220, 2600)*d.shape(t, [0, .12, .6, 1.05], [0, 1, .6, 0])*d.contour(t, 17, .4, 1)
    for k in range(13):                                                  # brass rings on an iron rod
        s = d.ticks(.12)
        d.add(x, d.modes(s, (2150, 3480, 5120), .03, .05), .08+.055*k+d.random(0, .02), d.random(.2, .6))
    return d.wet(x, .018, .14), -23


def wood():
    x = d.zero(.6)
    thump(x, .02, 1., 76, click=.2)
    return d.wet(x, .02, .24), -25


def receiver(lift):
    x = d.zero(.6)
    order = ((.03, .5), (.14, 1.)) if not lift else ((.03, .9), (.2, .3))
    for at, gain in order:
        thump(x, at, gain, 120, (265, 610, 1130, 2020), .02, .7)
        s = d.ticks(.5)
        d.add(x, d.modes(s, (1390, 1770, 3260), .16, .004), at, .10*gain)   # the bells inside
    return x, -23


def platter_roll():
    """Stoneware on its rim along enamelled iron, a turn and a bit, gaining."""
    t = d.ticks(1.62)
    turn = np.cumsum(d.shape(t, [0, 1.6], [.4, 2.1]))/d.SR
    rough = d.impact(len(t), 900, 2.)*(.35+.65*np.abs(np.sin(np.pi*turn))**3)
    x = d.norm(d.ring(rough, 690, .02))+.8*d.norm(d.ring(rough, 1480, .013))+.5*d.norm(d.ring(rough, 235, .03))
    return d.wet(x*d.shape(t, [0, .2, 1.45, 1.6, 1.62], [0, .4, 1, 1, 0]), .013, .15), -24


# Loops ------------------------------------------------------------------------

def rain():
    t = d.ticks(16.75)
    x = .55*d.noise(t, 500, 5200)*d.contour(t, .7, .7, 1.)+.35*d.noise(t, 90, 420)*d.contour(t, .5, .5, 1.)
    n = len(t)
    x += .5*wire.grains(n, 210, ((830, .006, 1.), (1710, .004, .8), (2950, .003, .6)), 5.)      # shingles
    x += .32*wire.grains(n, 14, ((410, .02, 1.), (980, .012, .6)), 3.)                          # the gutter
    return d.seam(x), -21


def drip():
    """The kitchen roof leaks into an enamel pan."""
    t = d.ticks(13.5)
    x = np.zeros_like(t)
    at = .5
    while at < 12.6:
        s = d.ticks(.5)
        f = d.random(560, 690)
        plop = d.wave(s, f*(1+.35*np.clip(s/.05, 0, 1)))*np.exp(-s/.028)
        pan = d.modes(s, (1240, 2110, 3370), .10, .01)*.28
        d.add(x, (plop+pan)*d.ramp(s, .0015, .1), at, d.random(.6, 1.))
        if d.random() < .3:
            d.add(x, pan, at+.11, .4)
        at += d.random(1.35, 1.9)
    return d.wet(d.seam(x+.004*d.noise(d.ticks(13.5), 100, 900)), .023, .3), -31


def murmur(small=False):
    """A man's voice on a telephone behind a door. There are no words in it."""
    t = d.ticks(14.75)
    n = len(t)
    speak = np.zeros(n)
    f0 = np.full(n, 104.)
    at = .4
    while at < 13.2:
        length = d.random(1.1, 2.4)
        i, j = round(at*d.SR), min(n, round((at+length)*d.SR))
        s = np.arange(j-i)/(j-i)
        beat = d.contour(np.arange(j-i)/d.SR, 5.1, 0, 1)                  # syllables
        speak[i:j] = np.sin(np.pi*s)**.35*np.clip(beat*1.7-.25, 0, 1)
        f0[i:j] = 112-19*s+5*(beat-.5)
        at += length+d.random(.7, 1.9)
    phase = np.cumsum(f0)/d.SR
    glottis = 2*(phase % 1)-1
    x = np.zeros(n)
    for low, high, rate, gain in ((280, 640, 5.3, 1.), (900, 1700, 4.7, .45)):
        centre = d.contour(t, rate, low, high)
        for f in np.linspace(low, high, 6):                              # formants that move
            x += gain*np.exp(-((centre-f)/(.13*f))**2)*d.norm(d.band(glottis, f*.9, f*1.1))
    if small:            # out of a receiver that hangs on its cord: a disc of tin the size of a coin
        x = np.tanh(2.2*d.norm(d.band(x*speak, 480, 2900, 3)))
        for f in (1150, 2100): x = x+.7*d.band(x, f*.93, f*1.07)
        return d.seam(x+.012*d.noise(t, 500, 3000)), -27
    x = d.band(x*speak, 110, 760, 3)                                     # an inch of fir
    return d.seam(x+.01*d.noise(t, 110, 500)), -27


def slipper():
    """A felt slipper set down on a tread by somebody who holds on to the rail."""
    t = d.ticks(.75)
    x = .30*d.noise(t, 700, 4200)*np.exp(-((t-.10)/.055)**2)            # felt over the edge
    thump(x, .19, .8, 62., click=.05)
    thump(x, .27, .35, 88., click=.03)
    x += .10*d.noise(t, 300, 2500)*np.exp(-((t-.40)/.07)**2)            # a sleeve along the rail
    return x, -29


def hum():
    """A line with nobody on it."""
    t = d.ticks(6.75)
    x = sum(a*np.sin(2*np.pi*f*t+p) for f, a, p in ((120, .5, 0), (180, 1., 1.), (300, .55, 2.), (420, .25, .5), (540, .12, 3.)))
    return d.seam(d.band(x, 160, 3000)+.10*d.noise(t, 400, 3000)), -31


# The knife --------------------------------------------------------------------

def clink(x, at, size, gain, held=.4):
    """A piece of a table service against others. held: how much of its ring the rest of the heap takes."""
    base = 1180/size**.6*d.random(.86, 1.18)
    s = d.ticks(.42)
    ring = d.modes(s, (base, base*1.71, base*2.74, base*3.9, base*5.3), (.030+.075*size)*(1.25-held), .02, .22)
    ring += .55*d.noise(s, 2100, 10200)*np.exp(-s/.0016)
    return d.add(x, ring*d.ramp(s, .0003, .05), at, gain)


def drawer():
    """Fir on fir that has swollen in the rain: it sticks, gives, and all that lies in it goes on
    when the drawer has stopped. One heap against the front board, then it settles."""
    t = d.ticks(2.25)
    x = np.zeros_like(t)
    thump(x, .02, .75, 96, (143, 261, 432), .03, .3)                     # it gives
    way = d.shape(t, [0, .05, .16, .52, .60, 2.25], [0, .25, 1., .85, 0, 0])
    slip = d.impact(len(t), 210, 1.3)*way
    x += .26*d.norm(d.ring(slip, 214, .016))*way+.17*d.norm(d.ring(slip, 468, .010))*way
    x += .10*d.noise(t, 260, 2100)*way*d.contour(t, 38, .3, 1.)          # the runners
    for k in range(30):                                                  # everything in it begins to slide
        at = .10+.46*d.random()**.75
        clink(x, at, d.random(.35, 1.), .48*(.30+at), .7)
    x += .13*d.noise(t, 2600, 9000)*d.shape(t, [0, .12, .45, .62, .72, 2.25], [0, .2, .8, 1., 0, 0])*d.contour(t, 90, .1, 1.)**2
    thump(x, .60, 1.7, 88, (131, 246, 418, 690), .04, .5)                # the stop
    for k in range(26):                                                  # and the heap arrives
        clink(x, .605+.13*d.random()**1.8, d.random(.3, 1.), d.random(.55, 1.35), .5)
    at = .80
    while at < 1.55:                                                     # it settles
        clink(x, at, d.random(.4, 1.), .55*np.exp(-(at-.8)*3.1)*d.random(.5, 1.), .4)
        at += d.random(.035, .06)*(1+2.4*(at-.8))
    clink(x, 1.02, 1.5, .55, 0.)                                         # the long one rolls off the others
    return d.wet(x, .014, .16), -18


def creak_up():
    """Somebody upstairs in a cane chair sits up."""
    t = d.ticks(1.5)
    pitch = d.shape(t, [0, .3, .62, .9, 1.5], [236, 312, 288, 344, 300])*(1+.03*d.contour(t, 17, -1, 1))
    phase = np.cumsum(pitch)/d.SR
    slip = np.diff(np.floor(phase+.10*d.contour(t, 50, -1, 1)), prepend=0) > 0
    pulse = slip*d.shape(t, [0, .06, .34, .44, .60, .95, 1.2, 1.5], [0, .8, .5, 0, .9, .6, 0, 0])*d.contour(t, 15, .4, 1.)
    x = d.norm(d.ring(pulse, 402, .012))+.6*d.norm(d.ring(pulse, 868, .008))
    thump(x, 1.12, 1.3, 66, (96, 178, 301), .05, .05)                    # a foot comes down
    return d.wet(d.band(x, 70, 1250), .027, .3), -27                      # through a ceiling


def blade(x, at, gain, decay=.16):
    """Thin old carbon steel, held at one end: it hardly rings."""
    s = d.ticks(.7)
    b = d.modes(s, (612, 1685, 3310, 5460, 8130), decay, .01, .3)+.3*d.noise(s, 2500, 10000)*np.exp(-s/.0015)
    return d.add(x, b*d.ramp(s, .0004, .08), at, gain)


def knife_take():
    x = d.zero(1.0)
    t = d.ticks(.34)
    scrape = d.noise(t, 2300, 9500)*d.contour(t, 60, .1, 1.)*np.sin(np.pi*t/.34)**.8
    d.add(x, scrape, .05, .30)
    for at in (.03, .11, .20, .36): clink(x, at, d.random(.4, .9), d.random(.2, .45), .5)
    blade(x, .37, .55, .22)
    return d.wet(x, .013, .14), -25


def knife_lift():
    """Off a board where nothing else lies: the handle leaves the wood, the edge last."""
    x = d.zero(.9)
    thump(x, .02, .35, 150, (361, 702, 1180), .014, .35)
    t = d.ticks(.13)
    d.add(x, d.noise(t, 1900, 8200)*np.sin(np.pi*t/.13)**1.3*d.contour(t, 70, .3, 1.), .03, .16)
    blade(x, .15, .42, .20)
    return d.wet(x, .013, .14), -28


def knife_cut():
    """The tablet gives with a tick, the edge stops in the wood."""
    x = d.zero(.7)
    s = d.ticks(.09)
    d.add(x, d.noise(s, 1500, 9800)*np.exp(-s/.0035), .010, 1.5)
    thump(x, .026, 1.5, 128, (322, 588, 960, 1490), .022, .5)
    blade(x, .026, .16, .05)
    return d.add(x, shake(4, (2300, 3900), .3), .05, .5), -22


def knife_tap():
    """The same, and nothing lies there."""
    x = d.zero(.6)
    thump(x, .012, 1.4, 118, (286, 531, 870), .026, .25)
    blade(x, .012, .10, .04)
    return x, -25


def knife_board():
    x = d.zero(.8)
    thump(x, .02, .9, 132, (322, 588, 960, 1490), .024, .4)              # the handle first
    thump(x, .105, .5, 150, (361, 702, 1180), .018, .5)
    blade(x, .105, .34, .10)
    return d.wet(x, .012, .12), -26


def knife_down():
    """On the boards of the landing. Whoever sits behind the door knows what that is."""
    x = d.zero(1.7)
    thump(x, .015, 1.5, 82, (124, 236, 402, 688), .05, .5)
    for k, (at, gain) in enumerate(((.10, 1.), (.185, .55), (.245, .32), (.285, .18), (.312, .10))):
        thump(x, at, .55*gain, 104, (188, 362, 640), .03, .5)
        blade(x, at, .85*gain, .20)
    return wire.room(d.wet(x, .019, .24), .95, .30, 2600., .014), -19    # stair well and hall


def tick(stuff):
    """What a kitchen knife does to a house: little."""
    x = d.zero(.7)
    if stuff == "wood":
        thump(x, .01, 1.3, 104, np.array([212, 391, 683, 1120])*d.random(.94, 1.07), .026, .7)
        blade(x, .01, .30, .07)
    elif stuff == "wall":
        thump(x, .01, 1.1, 88, np.array([148, 263, 420])*d.random(.94, 1.07), .022, .4)
        s = d.ticks(.3)
        d.add(x, d.impact(len(s), 90, 3.)*np.exp(-s/.09)*3.+.5*d.noise(s, 1200, 6000)*np.exp(-s/.010), .014, .7)
        blade(x, .01, .16, .04)
    elif stuff == "china":
        s = d.ticks(.5)
        base = d.random(1540, 1760)
        d.add(x, d.modes(s, (base, base*1.62, base*2.53, base*3.4), .06, .01)+.4*d.noise(s, 2600, 9800)*np.exp(-s/.0014), .01, 1.)
        blade(x, .01, .4, .06)
    elif stuff == "cloth":
        s = d.ticks(.3)
        d.add(x, d.noise(s, 160, 1500)*np.exp(-s/.030)+.35*d.noise(s, 1500, 5200)*np.sin(np.pi*np.clip(s/.16, 0, 1))**2, .01, 1.)
        thump(x, .02, .4, 72, (96, 170), .03, .05)
    else:
        s = d.ticks(.6)
        base = d.random(395, 455)
        d.add(x, d.modes(s, (base, base*1.93, base*3.4, base*5.6), .09, .02)+.5*d.noise(s, 1900, 9000)*np.exp(-s/.0018), .01, 1.)
        blade(x, .01, .6, .12)
    return d.wet(x, .015, .16), {"cloth": -29}.get(stuff, -24)


CALL = {"screen": .010, "platter": .012, "stair": .02, "handle": .012, "drawer": .014}
ALL = {
    "screen": (screen, "wood stopped by wood three times, hook, wire cloth and spring from damped modes"),
    "platter": (platter, "noise burst, 34 pieces with their own modes, a rim that lies down"),
    "stair": (stair, "stick and slip pulses with a rising pitch through four modes of a board"),
    "handle": (handle, "brass modes and noise of a worn knob that turns until the bolt holds"),
    "screen_open": (screen_open, "a coil spring stretched, hinge creak, hook"),
    "latch": (latch, "a hook that moves in its eye"),
    "rattle": (rattle, "a shut door shaken"),
    "bolt": (bolt, "an iron bolt drawn back"),
    "door": (door, "an old hinge"),
    "paper": (paper, "a card turned over under a magnet"),
    "tap": (tap, "water into an iron sink, squeaking washer"),
    "fill": (fill, "a tumbler filled, its tone rising"),
    "glass": (glass, "a tumbler set down"),
    "pills": (pills, "tablets in a plastic bottle and its cap"),
    "pillbox": (pillbox, "a lid of the pillbox"),
    "cut": (cut, "a tablet halved"),
    "click": (click, "the empty cutter"),
    "slide": (slide, "a tablet pushed over boards"),
    "curtain": (curtain, "cloth and brass rings"),
    "wood": (wood, "a knock in old timber"),
    "receiver_up": (lambda: receiver(True), "the wall phone taken off its hook, bells touched"),
    "receiver_down": (lambda: receiver(False), "the wall phone hung up"),
    "platter_roll": (platter_roll, "stoneware rolling on its rim"),
    "drawer": (drawer, "swollen fir that sticks and slips, 56 pieces of cutlery with five modes each: they slide, arrive after the stop, settle"),
    "creak_up": (creak_up, "stick and slip in a chair and one foot, through a ceiling"),
    "knife_take": (knife_take, "a blade drawn off other steel"),
    "knife_lift": (knife_lift, "a kitchen knife taken up from wood"),
    "knife_cut": (knife_cut, "a tablet gives, an edge stops in a board"),
    "knife_tap": (knife_tap, "an edge on an empty board"),
    "knife_board": (knife_board, "a kitchen knife laid on a breadboard"),
    "knife_down": (knife_down, "handle and blade on floor boards, five bounces, stair well"),
    **{f"tick_{stuff}{i}": (lambda stuff=stuff: tick(stuff), f"the point of a kitchen knife on {stuff}") for stuff in ("wood", "wall", "china", "cloth", "steel") for i in range(2)},
    "rain": (rain, "loop: rain on shingles and a gutter"),
    "drip": (drip, "loop: a leak into an enamel pan"),
    "murmur": (murmur, "loop: the cadence of a man on the telephone behind a door, no words"),
    "slipper": (slipper, "felt on a wooden tread"),
    "hum": (hum, "loop: mains hum on an open telephone line"),
    "mutter": (lambda: murmur(True), "loop: the same voice, the same moment, out of a receiver that hangs on its cord"),
}
LOOPS = ("rain", "drip", "murmur", "mutter", "hum")


def main():
    want = sys.argv[1:] or list(ALL)
    for name in want:
        d.seed("house "+("murmur" if name == "mutter" else name))        # he says one thing
        make, _ = ALL[name]
        x, rms = make()
        d.write(OUT/f"{name}.ogg", d.master(x, rms, loop=name in LOOPS))
        if name in CALL:
            # The same strokes, two rooms away from a receiver under a blanket.
            far = wire.room(wire.far(x, .55), .5, .5, 1900., CALL[name])
            t = np.arange(len(far))/d.SR
            line = wire.carbon(far)+.035*d.noise(t, 300, 3300)
            d.write(OUT/f"call_{name}.ogg", d.master(line, -21.5))
    # The register gives source and licence of every file.
    register = {f"{name}.ogg": text for name, (_, text) in ALL.items()}
    register |= {f"call_{name}.ogg": f"{name}.ogg through a room, a carbon capsule and the wire" for name in CALL}
    (OUT/"register.json").write_text(json.dumps({"source": "tools/town/house/sounds.py", "license": "original, made for this game",
        "files": dict(sorted(register.items()))}, indent="\t")+"\n")


if __name__ == "__main__":
    main()
