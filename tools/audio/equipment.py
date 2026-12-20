"""Offline foley for ordinary equipment and the sounds which return later."""
import numpy as np

import dsp as d


def hit(x, at, gain, modes, decay, texture=.38):
    t = d.ticks(.126)
    contact = d.modes(t, modes, decay, .023, .36)
    contact += texture*d.noise(t, 572, 5960)*np.exp(-t*3.5/decay)
    d.add(x, contact*d.ramp(t, .00033, .018), at, gain)


def lamp():
    """Two detents on the rotating switch and a thin enamel shade."""
    x = d.zero(.275)
    for at, level in ((.002,.57),(.006,.33),(.022,1.),(.025,.54),(.038,.17),(.061,.23)):
        hit(x, at, level, [537, 1263, 2988, 5181], .0067, 1.04)
    hit(x, .021, .56, [158, 275, 827], .026, .27)
    t = d.ticks(.24)
    ring = d.modes(t, [1201, 1891, 1908, 3263], .064, .001, .47)
    d.add(x, ring, .023, .122)
    return d.wet(d.band(x, 110, 7270), .009, .08)


def handset(lift):
    """Bakelite against two plungers, fork springs, then the cord brushing wood."""
    t = d.ticks(.364 if lift else .458)
    x = np.zeros_like(t)
    stop = .161 if lift else .315
    shell = [181, 314, 683, 1161, 2854]
    pins = [590, 1230, 2574, 4730]
    # Immediate contact, then the visible lift or return, even under quick input.
    hit(x, .003, .71, shell, .024, .54)
    hit(x, .017, .34, shell, .018, .72)
    hit(x, .034, .42, pins, .009, .92)
    rub = d.noise(t, 311, 1439) + .44*d.noise(t, 2140, 3800)
    drag = d.shape(t, [0., .043, .084, stop, stop+.075, stop+.166], [0.,.52,.18,.71,.44,0.])
    x += rub*d.contour(t, 46, .12, 1.)*drag*.126
    for at, level in ((stop,.47), (stop+.014,.38), (stop+.039,.16)):
        hit(x, at, level, pins if lift else shell, .012 if lift else .028, .53)
    if lift:
        hit(x, stop+.008, .23, [188, 613, 918], .033)
        # One spring comes to rest before the other.
        hit(x, stop+.026, .095, [941, 2408], .04)
    else:
        hit(x, stop, .51, [72, 134, 220], .032, .23)
        hit(x, stop+.008, .32, pins, .005)
    for i in range(6):
        hit(x, .088+.011*i**1.34, .074-i*.007, [291, 1184], .0056, .71)
    return d.wet(d.band(x, 60, 7570), .012, .083)


def cassette(rewind=False):
    """The play lever catches at 35 ms. A second spring returns at 78 ms."""
    x = d.zero(.550 if rewind else .245)
    for at, level in ((.003,.35),(.035,1.),(.049,.29),(.078,.53),(.084,.21)):
        hit(x, at, level, [245, 504, 991, 1918], .012, .81)
    hit(x, .036, .49, [135, 256, 343], .029)
    hit(x, .078, .17, [819, 1212, 2201], .025)
    if rewind:
        t = d.ticks(.493)
        hz = d.shape(t, [0.,.078,.351,.493], [383.,812.,857.,461.])
        hz *= d.contour(t, 63., .96, 1.02)
        core = .34*d.wave(t, hz) + .21*d.wave(t, hz*1.995)
        core += .83*d.noise(t, 418, 2078)*d.contour(t, 92, .22, .86)
        roller = d.wave(t, hz*.047)
        core *= .82 + .18*roller
        core += .29*d.noise(t, 103, 826) + .33*d.noise(t, 1442, 2910)
        d.add(x, core*d.ramp(t, .076, .122), .048, .115)
        hit(x, .463, .27, [260, 772, 1262], .013)
    return d.wet(d.band(x, 80, 6610), .010, .097)


def spindle():
    """The split nylon sleeve on the operator chair bites twice under load."""
    t = d.ticks(.614)
    u = d.shape(t, [0,.031,.092,.131,.184,.257,.304,.348,.437,.506,.614],
                [0,.06,.88,.64,.17,.04,.51,.92,.37,.021,0.])
    pressure = d.shape(t, [0.,.072,.205,.252,.351,.38,.512], [0.,.79,.26,0.,1.,.68,0.])
    pitch = (253 + 139*pressure + 36*d.wave(t, 8.45))*d.contour(t, 76, .93, 1.06)
    squeal = d.wave(t, pitch) + .52*d.wave(t, 1.986*pitch) + .27*d.wave(t, 3.103*pitch)
    piston = d.impact(len(t), 178., 1.6)
    squeal += .61*d.norm(d.ring(piston, 719, .0043) + d.ring(piston, 397, .0026))
    x = (squeal + d.noise(t, 175, 983)*.57)*u*d.contour(t, 87, .28, 1.11)
    for at, level in ((.045,.29),(.141,.48),(.253,.27),(.336,.32),(.448,.63),(.515,.23)):
        hit(x, at, level, [107, 184, 477, 1551], .019, .46)
    return d.wet(d.band(x, 60, 4190), .011, .08)


def loaded_chair(body):
    # The exact squeak used in the peephole gap belongs to this chair alone.
    state = d.rng.bit_generator.state
    d.seed("spindle")
    cue = spindle()
    d.rng.bit_generator.state = state
    return d.add(body, d.norm(cue), .011, .42*body.std())
