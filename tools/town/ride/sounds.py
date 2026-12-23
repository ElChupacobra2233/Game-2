"""The sounds of the truck, heard from the bench seat with the windows up.

    python3 tools/town/ride/sounds.py [name ...]

NumPy and ffmpeg, nothing else. A loop is made on a ring: noise, filters, slow
changes and single events all run over its end into its beginning, so there is no
seam to hide. tools/town/poles/sounds.py uses the same helpers.
"""
from __future__ import annotations

import json
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np

SR = 24000
TAU = 2*np.pi
ROOT = Path(__file__).resolve().parents[3]
rng = np.random.default_rng(0)


# Helpers. --------------------------------------------------------------------

def seed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))


def rand(lo=0., hi=1., n=None):
    return rng.uniform(lo, hi, n)


def ticks(seconds):
    return np.arange(round(SR*seconds))/SR


def norm(x):
    return x/max(1e-9, np.sqrt(np.mean(x**2)))


def ramp(t, start, end):
    return np.clip(t/start, 0, 1)*np.clip((t[-1]-t)/end, 0, 1)


def shape(t, *points):
    return np.interp(t, [p[0] for p in points], [p[1] for p in points])


def respond(x, answer, ring=True):
    """Filter with an analog response given over the frequency, causal."""
    n = len(x) if ring else len(x)+SR//2
    hz = np.fft.rfftfreq(n, 1/SR)
    return np.fft.irfft(np.fft.rfft(x, n)*answer(hz), n)[:len(x)]


def band(x, lo, hi, ring=True):
    """Two poles on either side, as the house's Butterworth. 0 leaves a side open."""
    def answer(hz):
        h = np.ones(len(hz), complex)
        if lo:
            s = 1j*hz/lo
            h *= s*s/(1+2**.5*s+s*s)
        if hi:
            s = 1j*hz/hi
            h /= 1+2**.5*s+s*s
        return h
    return respond(x, answer, ring)


def body(x, peaks, ring=True):
    """What a box of sheet metal adds and takes: (hertz, width, decibels)."""
    def answer(hz):
        h = np.ones(len(hz), complex)
        for f, q, gain in peaks:
            a = 10**(gain/40)
            s = 1j*hz/f
            h *= (1+s*a/q+s*s)/(1+s/(a*q)+s*s)
        return h
    return respond(x, answer, ring)


def noise(n, lo, hi):
    return norm(band(rng.standard_normal(n), lo, hi))


def slow(n, speed, lo=0., hi=1.):
    """Smooth change without a period, except that its end meets its start."""
    count = max(3, round(n/SR*speed))
    knots = rand(lo, hi, count)
    x = np.arange(n)*count/n
    i = x.astype(int)
    f = x-i
    return knots[i % count]+f*f*(3-2*f)*(knots[(i+1) % count]-knots[i % count])


def lay(x, part, at, gain=1.):
    """Add an event to a ring. What hangs over the end sounds at the start."""
    i = round(at*SR) % len(x)
    n = min(len(part), len(x))
    head = min(n, len(x)-i)
    x[i:i+head] += part[:head]*gain
    x[:n-head] += part[head:n]*gain
    return x


def put(x, part, at, gain=1.):
    """Add an event to a single sound. What hangs over the end is lost."""
    i = round(at*SR)
    n = min(len(part), len(x)-i)
    if n > 0:
        x[i:i+n] += part[:n]*gain
    return x


def pulses(n, times, gains):
    """Clicks between the samples, on a ring."""
    x = np.zeros(n)
    at = np.asarray(times)*SR
    i = np.floor(at).astype(int)
    f = at-i
    np.add.at(x, i % n, (1-f)*gains)
    np.add.at(x, (i+1) % n, f*gains)
    return x


def through(x, kernel):
    """Every click in x sets off the kernel, on a ring."""
    return np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(kernel, len(x)), len(x))


def struck(seconds, lo, hi, count, decay, tilt=.5, soft=.0012):
    """A thing of wood, iron or glass is hit: many uneven modes, the high ones
    shorter, set off by a rough contact and not by a clean click."""
    t = ticks(seconds)
    x = np.zeros(len(t))
    for f in lo*(hi/lo)**np.sort(rand(0., 1., count)):
        lean = (lo/f)**tilt
        x += lean*rand(.45, 1.)*np.sin(TAU*f*t+rand(0, TAU))*np.exp(-t/(decay*lean*rand(.6, 1.4)))
    touch = rng.standard_normal(max(4, round(soft*4*SR)))*np.exp(-np.arange(max(4, round(soft*4*SR)))/(soft*SR))
    n = len(x)+len(touch)
    x = np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(touch, n), n)[:len(t)]
    return x/np.max(np.abs(x))*ramp(t, .0005, seconds*.3)


def burst(seconds, lo, hi, decay, attack=.001):
    """Air, dirt or water, one short breath of it."""
    t = ticks(seconds)
    x = noise(len(t)+2400, lo, hi)[2400:]*(1-np.exp(-t/attack))*np.exp(-t/decay)
    return x/np.max(np.abs(x))*np.clip((t[-1]-t)/(seconds*.3), 0, 1)


def creak(seconds, rate, modes, decay=.006, rough=.55):
    """Two dry things stick and slip. Rate is slips a second over the time."""
    t = ticks(seconds)
    x = np.zeros(len(t)+SR//5)
    at = .004
    while at < seconds:
        u = at/seconds
        s = ticks(.06)
        slip = np.zeros(len(s))
        for f, gain in modes:
            slip += gain*np.sin(TAU*f*rand(.965, 1.035)*s+rand(0, .6))*np.exp(-s/(decay*rand(.6, 1.4)))
        slip += .5*burst(.06, modes[0][0]*1.5, 5000, .0015)
        put(x, slip*ramp(s, .0004, .02), at, rand(1-rough, 1.)*np.sin(np.pi*min(1., u*.96+.03))**.6)
        at += rand(1-rough, 1+rough)/np.interp(u, np.linspace(0, 1, len(rate)), rate)
    return x/np.max(np.abs(x))


def bubble(hz, rise, decay):
    """Air closed in by water. The note climbs as the hole shuts."""
    t = ticks(decay*6)
    return np.sin(TAU*hz*(t+rise*t*t/2))*np.exp(-t/decay)*ramp(t, .0007, decay*2)


def box(x, ring=True, level=.3):
    """The cab is small: its walls answer within a few milliseconds."""
    out = x.copy()
    for ms, gain in ((2.9, .8), (4.3, -.55), (6.1, .5), (8.3, .33), (11.7, -.24)):
        k = round(ms*SR/1000)
        back = np.roll(x, k)
        if not ring:
            back[:k] = 0
        out += level*gain*back
    return out


def finish(x, rms, peak=-3., loop=False):
    """House levels: the mean, and a round knee well below full scale."""
    if not loop:
        t = np.arange(len(x))/SR
        x = band(x, 28, 0, False)*ramp(t, .003, .05)
    x = norm(x-np.mean(x))*10**(rms/20)
    top = 10**(peak/20)
    return np.tanh(x/top)*top


def write(folder, name, x, quality):
    folder.mkdir(parents=True, exist_ok=True)
    path = folder/(name+".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis",
        "-q:a", str(quality), str(path)], input=x.astype("<f4").tobytes(), check=True)


def build(folder, script, sounds):
    """Sounds: name -> (maker, loop, mean level, quality, how it was made)."""
    wanted = sys.argv[1:] or list(sounds)
    for name in wanted:
        make, loop, rms, quality, _ = sounds[name]
        seed(name)
        write(folder, name, finish(make(), rms, loop=loop), quality)
    register = {"made_by": script, "format": "mono, 24000 Hz, Ogg Vorbis, synthesized, no recordings", "files": {
        name+".ogg": ("Loop. " if s[1] else "")+s[4] for name, s in sounds.items()}}
    (folder/"register.json").write_text(json.dumps(register, indent="\t")+"\n")


# The engine: a six of five litres, tired, in front of a thin firewall. -------

def six(seconds, rpm, wander, rough, misfire):
    """Firings one by one. Returns the sound under the floor and how hard the
    engine shakes the cab at each moment."""
    n = round(seconds*SR)
    speed = rpm/120*slow(n, 1.1, 1-wander, 1+wander)*slow(n, .35, 1-wander*.7, 1+wander*.7)
    turns = np.cumsum(speed)/SR
    whole = round(turns[-1])
    turns *= whole/turns[-1]
    # Each cylinder has its own strength, moment and length of pipe, and keeps it.
    strength = 1+rough*np.array([.5, -.7, .25, -.35, .9, -.6])
    late = rough*np.array([0., .017, -.011, .02, -.016, .008])
    x = np.zeros(n)
    shake = np.zeros(n)
    t = ticks(.16)
    weak = 0.
    fire = np.arange(whole*6)
    force = np.empty(len(fire))
    for i in fire:
        force[i] = strength[i % 6]*rand(.8, 1.16)+.35*weak
        weak = 0.
        if rand() < misfire:
            weak = .7
            force[i] *= rand(.12, .4)
    when = np.interp(fire/6+late[fire % 6]/6*6+rand(-.006, .006, len(fire))+.02, turns, np.arange(n)/SR)
    for c in range(6):
        mine = fire % 6 == c
        clicks = pulses(n, when[mine], force[mine])
        width = .0024*rand(.85, 1.25)
        blow = t/width*np.exp(1-t/width)
        # The same push comes back from the muffler and from the open end.
        kernel = blow.copy()
        for delay, gain in ((.0071, -.62), (.0133, .4), (.0207, -.3), (.031, .16)):
            put(kernel, blow, delay*rand(.93, 1.07), gain)
        x += through(clicks, kernel*np.exp(-t/.03))
        shake += through(clicks, t/.004*np.exp(1-t/.004)*(t < .1))
    return norm(x), shake/np.mean(shake), when, force


CAB = [(52, 2.2, 2), (68, 2, -8), (131, 2.5, 6), (173, 3, 6), (246, 3, 6), (330, 4, 3), (415, 5, 4), (690, 3, -4)]


def rattle(n, when, comes, modes, gain=1.):
    """A loose sheet answers the firings, but only while it comes loose."""
    kinds = []
    for _ in range(9):
        s = ticks(.05)
        k = sum(rand(.3, 1.)*np.sin(TAU*f*rand(.97, 1.03)*s+rand(0, TAU))*np.exp(-s/rand(.002, .007)) for f in modes)
        kinds.append(k*ramp(s, .0004, .02)+.6*burst(.05, 1400, 6000, .002))
    x = np.zeros(n)
    for at in when:
        push = comes[int(at*SR) % n]
        if push > .05 and rand() < .35+push:
            for _ in range(rng.integers(1, 4)):
                lay(x, kinds[rng.integers(9)], at+rand(0., .013), push*rand(.25, 1.)*gain)
    return x


def engine():
    n = 15*SR
    x, shake, when, force = six(15, 1370, .05, .34, .02)
    gas = noise(n, 85, 700)*np.minimum(shake, 3.)**3.5
    breath = noise(n, 190, 480)*np.roll(shake, round(.006*SR))**2.5
    pull = slow(n, .8, .8, 1.12)
    x = x*pull+.42*norm(gas)+.22*norm(breath)*slow(n, .6, .5, 1.1)
    boom = norm(band(x*slow(n, 7., .5, 1.3), 45, 105))*slow(n, .5, 0., .6)
    x = norm(body(x, CAB))+boom*.45
    x = band(x, 42, 760)
    iron = noise(n, 700, 3600)*(.6+.4*np.minimum(shake, 3.))
    comes = np.clip(slow(n, .9, -.9, 1.)*slow(n, 3., .5, 1.1), 0, 1)
    panel = rattle(n, when, comes, (870, 1310, 1960, 2740, 3300))
    return box(norm(x)+.075*norm(iron)+1.1*panel)


def engine_idle():
    n = 16*SR
    x, shake, when, force = six(16, 615, .05, .3, .05)
    gas = noise(n, 70, 560)*np.minimum(shake, 5)**1.2
    x = x*slow(n, 1.4, .75, 1.15)+.6*norm(gas)
    x = band(norm(body(x, CAB)), 38, 700)
    iron = noise(n, 500, 3000)*(.5+.25*np.minimum(shake, 4.))
    # One tappet of twelve has too much play. It ticks once in two turns.
    tappet = np.zeros(n)
    for i, at in enumerate(when):
        if i % 6 == 2:
            lay(tappet, struck(.04, 1500, 5200, 7, .0035, .3, .0005), at+.011+rand(-.002, .002), rand(.45, 1.))
        elif i % 6 == 5:
            lay(tappet, struck(.04, 1100, 4200, 6, .003, .4, .0006), at+.012, rand(.05, .22))
    comes = np.clip(slow(n, .7, -.7, 1.)*slow(n, 2.6, .4, 1.1), 0, 1)
    dash = rattle(n, when, comes, (540, 910, 1480, 2230))
    return box(norm(x)+.08*norm(iron)+.6*tappet+1.0*dash)


# Road and weather. -----------------------------------------------------------

def seam_hit(hard=1.):
    """One axle over the edge of a patch: rubber, springs, a bit of everything."""
    x = np.zeros(round(.42*SR))
    put(x, struck(.32, 58, 260, 9, .045, .6, .004), .0, 1.)
    put(x, burst(.2, 90, 700, .022, .002), .0, .5)
    put(x, struck(.2, 420, 2600, 9, .012, .7, .001), .012, .11*hard)
    put(x, struck(.2, 420, 2600, 9, .012, .7, .001), .047, .06*hard)
    return x


def tyres():
    n = 21*SR
    road = noise(n, 60, 330)*slow(n, 2.2, .7, 1.15)
    grain = noise(n, 330, 1300)*slow(n, 3.5, .72, 1.12)
    hiss = noise(n, 1100, 5200)*slow(n, .55, .62, 1.12)*slow(n, 4.2, .82, 1.1)
    film = slow(n, .5, .15, 1.)*slow(n, 1.7, .4, 1.1)
    # Drops and strings of water beat the inside of the wheel arch.
    drops = np.zeros(n)
    for _ in range(12):
        s = burst(.07, rand(260, 520), rand(1500, 3400), rand(.003, .011), .0007)+.5*struck(.07, 230, 1100, 5, .009)
        count = 21*30
        drops += through(pulses(n, rand(0, 21, count), rand(0, 1, count)**2.5), s)
    arch = norm(drops)*film
    sheet = noise(n, 420, 2600)*np.clip(slow(n, 2.4, -.55, 1.), 0, 1)**1.5*film
    x = .8*road+.36*grain+.44*hiss+.5*arch+.75*sheet
    x = body(x, [(92, 2, 4), (185, 3, 4), (340, 3, 3), (3000, .8, -5)])
    x = norm(box(x))
    # Fourteen metres a second and 3.3 metres between the axles.
    for at in (1.9, 5.35, 6.6, 11.8, 16.9):
        hard = rand(.55, 1.)
        lay(x, seam_hit(hard), at, 5.*hard)
        lay(x, seam_hit(hard), at+rand(.228, .243), 5.4*hard)
    return band(x, 38, 6500)


def patter(n, rate, kinds, make, power=2.2):
    """Drops, dense or few. Each kind falls on another part of the sheet and
    has its own coming and going, as the wind sweeps the rain."""
    x = np.zeros(n)
    for _ in range(kinds):
        count = round(n/SR*rate/kinds)
        hits = pulses(n, rand(0, n/SR, count), rand(0, 1, count)**power*np.where(rng.random(count) < .5, -1, 1))
        x += through(hits, make())*slow(n, .8, .45, 1.15)
    return norm(x)


def rain_roof():
    n = 19*SR
    def tin():
        k = struck(.09, 210, 1900, 14, .011*rand(.7, 1.3), .55, .0007)
        return k+.5*burst(.09, 500, 4200, .0022, .0003)
    def fat():
        k = struck(.16, 145, 1300, 14, .024*rand(.7, 1.3), .6, .0014)
        return k+.55*burst(.16, 350, 3000, .005, .0005)
    def pane():
        return struck(.05, 900, 4600, 9, .0035, .3, .0005)+.8*burst(.05, 1300, 6500, .0016, .0003)
    gust = slow(n, .33, .66, 1.12)*slow(n, 1.3, .85, 1.1)
    fine = patter(n, 1500, 14, tin)
    heavy = patter(n, 75, 15, fat, 1.5)
    glass = patter(n, 520, 10, pane)
    wash = noise(n, 230, 2400)
    x = .8*fine+.42*np.tanh(heavy*.4)/.4+.27*glass*slow(n, .7, .5, 1.2)+.4*wash
    # A few runs of water off the gutter over the door.
    for _ in range(9):
        at = rand(0, 19)
        for _ in range(rng.integers(3, 8)):
            lay(x, fat(), at, rand(.3, 1.1))
            at += rand(.04, .16)
    x = body(x*gust, [(118, 2.5, 4), (215, 3, 4), (390, 3, 4), (640, 3, 2), (2600, .7, -5)])
    return band(box(x, level=.45), 85, 5600)


def gravel():
    n = 17*SR
    def stone():
        return struck(.05, 480, 3400, 7, .004*rand(.6, 1.5), .4, .0007)+.7*burst(.05, 700, 4200, .003, .0004)
    def under():
        return struck(.2, 170, 1500, 12, .017, .6, .001)
    crunch = patter(n, 620, 14, stone, 3.)*slow(n, 5., .4, 1.15)
    mud = noise(n, 180, 1100)*slow(n, 6., .35, 1.1)
    suck = noise(n, 500, 2300)*np.clip(slow(n, 5., -.6, 1.), 0, 1)
    low = noise(n, 42, 190)*slow(n, 3.4, .35, 1.3)
    x = .6*crunch+.55*mud+.3*suck+.95*low
    for _ in range(12):
        lay(x, under(), rand(0, 17), rand(.7, 2.))
    # A hole now and then. The springs take it.
    for at in (3.1, 7.7, 9.2, 14.4):
        lay(x, struck(.35, 50, 230, 8, .06, .6, .006), at, rand(1.8, 2.8))
        lay(x, creak(.16, (45, 80), ((410, 1.), (930, .5), (1650, .3))), at+.08, rand(.12, .3))
    return band(box(body(x, [(88, 2, 3), (180, 3, 4), (340, 3, 2), (3000, .8, -4)])), 36, 5600)


# Things in the cab. ----------------------------------------------------------

def heater():
    n = 14*SR
    turns = np.cumsum(27*slow(n, .5, .985, 1.015))/SR
    turns *= round(turns[-1])/turns[-1]
    wheel = np.sin(TAU*turns)
    air = noise(n, 130, 900)+.5*noise(n, 700, 2600)
    x = air*(1+.13*wheel)*slow(n, 1.6, .85, 1.1)
    # The bearing is dry and the cage has a leaf in it.
    dry = noise(n, 900, 1900)*np.clip(wheel, 0, 1)**4*slow(n, .8, 0., 1.)
    leaf = np.zeros(n)
    flap = np.clip(slow(n, .9, -.7, 1.), 0, 1)
    for i in range(round(turns[-1])):
        at = np.interp(i+.3, turns, np.arange(n)/SR)
        if rand() < .8:
            lay(leaf, burst(.02, 700, 3000, .002, .0004), at, flap[int(at*SR) % n]*rand(.2, 1.))
    low = noise(n, 45, 130)*(1+.4*wheel)
    return box(body(x, [(240, 2, 4), (520, 2.5, 4)])+.3*dry+.7*leaf+.35*low)


def radio_bed():
    n = 16*SR
    x = noise(n, 420, 2300)*slow(n, 1.2, .6, 1.1)
    # The squelch sits on its edge: the hiss thins out and comes back.
    x *= .35+.65*np.clip(slow(n, 2.1, -.3, 1.2), 0, 1)
    carrier = noise(n, 700, 1500)*slow(n, .5, .0, .6)
    hum = sum(g*np.sin(TAU*round(f*16)/16*np.arange(n)/SR) for f, g in ((120, .03), (240, .02), (360, .012)))
    spit = np.zeros(n)
    for _ in range(26):
        lay(spit, burst(.012, 700, 2600, .0015, .0002), rand(0, 16), rand(.3, 1.6))
    return band(x+carrier+hum+spit, 300, 2600)


def wiper():
    t = ticks(1.4)
    n = len(t)
    out = shape(t, (0, 0), (.06, 1), (.52, 1), (.62, 0), (1.4, 0))
    back = shape(t, (0, 0), (.68, 0), (.76, 1), (1.22, 1), (1.31, 0), (1.4, 0))
    move = out+back
    # A worm gear with worn brushes behind the dash: buzz more than note.
    load = 1-.05*np.sin(np.pi*np.clip(t/.62, 0, 1))-.07*np.sin(np.pi*np.clip((t-.7)/.6, 0, 1))
    spin = np.cumsum(57*load*slow(n, 9, .985, 1.015))/SR
    whine = sum(g*np.sin(TAU*k*spin+k) for k, g in ((1, .5), (2, 1.), (3, .4), (4, .5), (6, .24), (9, .1)))
    motor = norm(whine)*slow(n, 30, .6, 1.1)*.4+noise(n, 180, 1300)*(1+.6*np.sin(TAU*spin))*.5
    motor *= (.3+.7*move)*ramp(t, .04, .1)
    drag = noise(n, 330, 1900)+.5*noise(n, 1500, 4800)
    drag *= slow(n, 38, .25, 1.1)*(out**1.5*shape(t, (0, .7), (.4, 1), (.6, .6), (1.4, .6))+.8*back**1.5)
    x = band(motor, 90, 1900, False)*.3+drag*.55
    # Rubber turns over at the far end, squeaks on the way back.
    put(x, burst(.09, 160, 1100, .016, .003), .625, 1.1)
    put(x, creak(.11, (330, 520, 430), ((1010, 1.), (1530, .5), (2370, .25)), .0022, .3), .9, 1.5)
    put(x, creak(.05, (380, 300), ((930, 1.), (1610, .4)), .002, .3), 1.1, .7)
    put(x, struck(.12, 120, 900, 12, .017, .6, .0016), 1.285, 1.7)
    put(x, struck(.06, 500, 2400, 8, .006, .5, .0008), 1.31, .4)
    return box(x, False)


def latch(x, at, gain=1.):
    """Button, pawl, and the rod inside the door."""
    for off, g, lo in ((0., .5, 700), (.026, 1., 420), (.041, .6, 900), (.083, .3, 600)):
        put(x, struck(.09, lo, 4200, 12, .008, .5, .0007), at+off+rand(0, .004), g*gain)
    put(x, struck(.16, 170, 800, 9, .02, .5, .002), at+.027, .5*gain)


def slam(x, at, gain=1., far=False):
    """Sheet steel on rubber on a frame. First air, then iron, then everything
    in the truck that is not screwed down."""
    put(x, burst(.12, 60, 420, .03, .03), at-.055, .25*gain)
    put(x, struck(.7, 46, 210, 12, .085, .5, .005), at, 1.15*gain)
    put(x, struck(.5, 160, 1300, 30, .045, .5, .0022), at+.003, 1.5*gain)
    put(x, burst(.2, 120, 1500, .017, .0012), at, .7*gain)
    put(x, struck(.12, 600, 4000, 14, .009, .5, .0008), at+.014, (.12 if far else .4)*gain)
    put(x, struck(.4, 90, 700, 14, .05, .6, .003), at+.052, .4*gain)
    # The glass in its channel, the ashtray, the springs.
    for off, g in ((.035, .3), (.071, .22), (.104, .16), (.15, .1), (.21, .06)):
        put(x, struck(.09, 750, 3600, 9, .008, .4, .0008), at+off+rand(0, .01), g*gain*(.6 if far else 1.))
    for off, g in ((.24, .14), (.47, .07), (.71, .035)):
        put(x, struck(.3, 55, 330, 7, .05, .5, .008), at+off, g*gain)


HINGE = ((310, .8), (560, 1.), (1180, .5), (1890, .25))


def door():
    x = np.zeros(round(2.5*SR))
    latch(x, .03, .4)
    put(x, creak(.52, (26, 48, 70, 52, 95), HINGE, .007), .19, .24)
    put(x, burst(.4, 90, 500, .15, .1), .5, .06)
    slam(x, .86)
    put(x, creak(.4, (34, 22, 9), ((240, 1.), (430, .6), (990, .3)), .01), 1.12, .06)
    return box(x, False, .2)


def door_far():
    x = np.zeros(round(3.3*SR))
    latch(x, .03, .3)
    put(x, creak(.45, (30, 55, 44, 80), tuple((f*.9, g) for f, g in HINGE), .007), .17, .17)
    # Somebody heavy with water sits down. Coils, then wool on vinyl.
    put(x, burst(.4, 50, 300, .09, .02), .83, .42)
    for off, seconds, rate, lean, g in ((.86, .34, (40, 85, 60), 1., .22), (1.04, .3, (75, 40, 18), 1.24, .15), (1.42, .22, (28, 40), .91, .08)):
        put(x, creak(seconds, rate, ((370*lean, 1.), (710*lean, .8), (1290*lean, .5), (2150*lean, .2)), .011), off, g)
    t = ticks(.7)
    put(x, noise(len(t), 260, 1500)*ramp(t, .2, .4)*slow(len(t), 16, .1, 1.), .9, .05)
    slam(x, 1.98, .85, True)
    return box(band(x, 0, 3800, False), False, .3)


def handle():
    x = np.zeros(round(.8*SR))
    put(x, struck(.05, 700, 3600, 9, .005, .5, .0009), .02, .3)
    put(x, creak(.09, (90, 160), ((640, 1.), (1330, .6), (2400, .3)), .003), .05, .25)
    put(x, struck(.12, 330, 3000, 14, .012, .5, .001), .15, 1.)
    put(x, struck(.16, 150, 600, 8, .018, .5, .002), .152, .6)
    # The spring takes it back. The door has not moved.
    put(x, struck(.09, 520, 3900, 12, .009, .5, .0007), .36, .75)
    put(x, struck(.09, 700, 3300, 9, .007, .5, .0008), .392, .3)
    put(x, struck(.2, 120, 500, 8, .025, .5, .003), .365, .4)
    return box(x, False)


def signal():
    x = np.zeros(round(.72*SR))
    for at, lean, gain in ((.012, 1., 1.), (.372, .8, .72)):
        put(x, struck(.045, 900*lean, 4300*lean, 11, .0045, .5, .0005), at, gain)
        put(x, struck(.09, 260*lean, 900*lean, 8, .012, .5, .0012), at+.0006, .4*gain)
        put(x, struck(.03, 1200*lean, 4000*lean, 7, .003, .4, .0005), at+.0068, .3*gain)
    return box(x, False, .35)


def gear():
    x = np.zeros(round(1.25*SR))
    put(x, creak(.12, (60, 110), ((420, 1.), (880, .6), (1730, .3)), .004), .02, .2)
    put(x, struck(.09, 380, 3000, 12, .009, .5, .001), .15, .55)
    put(x, struck(.09, 300, 2600, 12, .011, .5, .001), .255, .85)
    # The play in the drive line is taken up, back to front.
    put(x, struck(.6, 48, 240, 12, .07, .5, .005), .385, 1.6)
    put(x, struck(.3, 210, 1100, 14, .026, .6, .002), .387, .55)
    put(x, struck(.3, 90, 420, 8, .04, .6, .005), .47, .45)
    put(x, creak(.3, (30, 18, 8), ((230, 1.), (470, .6), (950, .25)), .009), .55, .1)
    put(x, struck(.3, 52, 200, 6, .05, .5, .008), .74, .18)
    return box(x, False)


def brake():
    t = ticks(1.9)
    n = len(t)
    push = shape(t, (0, 0), (.12, .5), (.9, 1), (1.3, .75), (1.42, 0), (1.9, 0))
    # Wet lining on a drum: it wants to sing and the water does not let it.
    cry = np.zeros(n)
    for hz, gain in ((742, .8), (1127, .55), (1168, .4), (1893, .16)):
        bend = shape(t, (0, 1.05), (.7, 1.), (1.4, .9))*slow(n, 14, .985, 1.015)
        i, q = (norm(band(rng.standard_normal(n), 0, 22)) for _ in range(2))
        phase = TAU*hz*np.cumsum(bend)/SR
        cry += gain*((.55+i)*np.sin(phase)+q*np.cos(phase))*slow(n, 7, .1, 1.)
    rub = noise(n, 240, 1500)*slow(n, 24, .45, 1.1)
    x = push**1.4*(.3*norm(cry)*shape(t, (0, 0), (.3, .3), (1., 1), (1.35, .6), (1.5, 0), (1.9, 0))+.17*rub)
    put(x, struck(.2, 70, 420, 9, .03, .5, .004), .03, .35)
    # The nose goes down, stands, and comes up again.
    put(x, creak(.42, (24, 46, 30), ((205, 1.), (390, .8), (810, .4), (1420, .15)), .011), .5, .3)
    put(x, struck(.4, 48, 210, 9, .06, .5, .008), 1.38, .75)
    put(x, creak(.3, (38, 20, 9), ((230, 1.), (440, .7), (870, .3)), .01), 1.43, .22)
    return box(band(x, 0, 4200, False), False)


def splash():
    t = ticks(2.3)
    n = len(t)
    # It is heard to come: the hiss swells for a moment before the weight.
    x = noise(n, 700, 3800)*shape(t, (0, 0), (.16, .12), (.24, .5), (.42, .3), (1., .06), (2.3, 0))
    whoomp = noise(n, 42, 170)*shape(t, (0, 0), (.13, 0), (.2, 1.), (.32, .75), (.7, .16), (1.4, 0), (2.3, 0))
    sheet = noise(n, 170, 1500)*shape(t, (0, 0), (.16, 0), (.27, 1.), (.5, .72), (1.05, .2), (1.9, 0), (2.3, 0))*slow(n, 26, .45, 1.15)
    x = .5*x+1.1*whoomp+.6*sheet
    put(x, struck(.5, 50, 260, 10, .07, .5, .012), .16, 1.3)
    for _ in range(150):
        at = .2+rng.exponential(.36)
        k = struck(.1, 150, 1200, 8, .015, .6, .0014)+.7*burst(.1, 300, 2600, .006, .0006)
        put(x, k, min(at, 2.15), rand(.1, .75)*np.exp(-at/.75))
    for _ in range(26):
        at = .75+rng.exponential(.4)
        put(x, bubble(rand(320, 900), rand(3, 9), rand(.007, .016)), min(at, 2.1), rand(.03, .13))
    return box(body(x, [(105, 2, 4), (210, 3, 3), (2600, .7, -4)], False), False, .4)


def blanket():
    t = ticks(1.5)
    n = len(t)
    # Wool over wool: short pulls, no two alike, no edge anywhere.
    wool = noise(n, 230, 1500)*np.clip(slow(n, 17, -.35, 1.), 0, 1)**1.4
    wool = wool*shape(t, (0, 0), (.09, 1), (.33, .7), (.5, .12), (.78, .05), (1.2, .22), (1.32, .16), (1.5, 0))
    # Then a breath through a mouth that is cold and covered.
    air = noise(n, 260, 2300)
    breath = body(air, [(520, 3.5, 10), (1240, 5, 8), (2350, 5, 3)], False)
    breath = norm(breath)*shape(t, (0, 0), (.46, 0), (.6, .75), (.72, .9), (1., .4), (1.32, .06), (1.5, 0))*slow(n, 21, .8, 1.06)
    x = wool+.42*breath
    put(x, creak(.12, (28, 40), ((390, 1.), (820, .5)), .008), .2, .16)
    return band(x, 90, 3000, False)


SOUNDS = {
    "engine": (engine, True, -17., 4, "A worn six at about 1370 rpm, every firing laid singly with its cylinder's own strength, a misfire now and then, muffler echoes, cab resonances and a panel that buzzes in and out."),
    "engine_idle": (engine_idle, True, -20., 4, "The same six at about 615 rpm, slower, less even, one loose tappet and a dash that rattles with the firings."),
    "tyres": (tyres, True, -18., 4, "Shaped noise for wet asphalt, some thousand grains of spray in the wheel arch, five uneven patches taken by both axles."),
    "rain_roof": (rain_roof, True, -25., 4, "About forty thousand drops on modes of thin sheet steel and glass, with the short echoes of the cab."),
    "gravel": (gravel, True, -19., 4, "Grains of stone, mud noise and low rumble, four holes that the springs take."),
    "heater": (heater, True, -33., 3, "Filtered air in step with a wheel of 27 turns a second, a dry bearing and a leaf in the cage."),
    "radio_bed": (radio_bed, True, -46., 3, "Receiver hiss between 300 and 2600 Hz that thins out at the edge of the squelch, a trace of hum."),
    "wiper": (wiper, False, -24., 4, "Motor with worn brushes, rubber noise out and back in 1.4 s, stick-slip squeak on the way back, knock of the arm at rest."),
    "door": (door, False, -23., 5, "Latch, stick-slip of a dry hinge, then the slam: some sixty steel modes, air, glass in its channel, springs that settle."),
    "door_far": (door_far, False, -24.5, 5, "The passenger door, farther off: latch, hinge, a weight on the coils of the bench, wool on vinyl, slam."),
    "handle": (handle, False, -23., 5, "Lever, rod and return spring as struck metal. The door does not open."),
    "signal": (signal, False, -29., 5, "Two contacts of a relay under the dash, tick and lower tock."),
    "gear": (gear, False, -22., 5, "Column shifter through two gates, then the play in the drive line as a low struck clunk."),
    "brake": (brake, False, -24., 4, "Narrow unsteady noise for wet linings, front springs by stick-slip, the nose coming up again."),
    "splash": (splash, False, -20.5, 4, "Low push of water, a sheet of noise and 150 hits under the floor pan, bubbles as it runs off."),
    "blanket": (blanket, False, -29., 4, "Pulls of wool as gated noise, then one breath out through two soft resonances."),
}

if __name__ == "__main__":
    build(ROOT/"game/sound/town/ride", "tools/town/ride/sounds.py", SOUNDS)
