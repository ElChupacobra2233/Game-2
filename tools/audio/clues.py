"""Story-specific recordings for the evidence carried by individual calls."""

from __future__ import annotations

import hashlib

import numpy as np
import soundfile as sf

import campaign
import distress
import dsp as d
import field
from inventory import DEPENDENCIES, REVERSE


def write_time(x, at, digits, stretch=1., pressure=1.):
    """Four graphite gestures and a pair of dots, with a pause at the colon."""
    patterns = {"0":3,"3":2,"7":1,"2":1}
    for char,offset,scale,gain in zip(digits, (0.,.161,.423,.604),
                                     (1.13,1.04,1.15,1.22), (1.,.79,.90,.94)):
        stroke = field.graphite(patterns[char])
        step = np.arange(0.,len(stroke),1./(stretch*scale))
        lead = np.interp(step,np.arange(len(stroke)),stroke)
        point = d.norm(lead+.13*d.band(lead,451,1327))
        d.add(x,point,at+offset*stretch,.143*pressure*gain)
    for off in (.319,.365):
        s = d.ticks(.049)
        dot = d.modes(s,[478,1419,2714,4190],.0053,.031)
        dot += d.noise(s,470,5031)*np.exp(-s/.0037)
        d.add(x,dot,at+off*stretch,pressure*.082)


def desk_log():
    x = d.noise(d.ticks(2.72),314,3128)*.011
    d.add(x,field.lamp_relay(),.011,.43)
    d.add(x,field.clack("switch"),.021,.139)
    d.add(x,field.page_down(),.224,.39)
    write_time(x,.661,"0037",1.41,.94)
    d.add(x,field.slip(),1.804,.157)
    d.add(x,field.tap(d.ticks(.187),474,.013,.44),2.36,.081)
    return d.wet(x,.013,.14)


def grange():
    x = d.zero(3.36)
    d.add(x, campaign.broken_window(), 0)
    # A second effort is partly defeated by water on the far side.
    for at, force in ((1.13, 1.), (2.04, .65)):
        t = d.ticks(.54)
        squeak = d.wave(t, d.shape(t, [0, .31, .54], [742, 532, 687]))
        d.add(x, squeak * d.ramp(t, .17, .28) * d.contour(t, 50.), at, .29*force)
        d.add(x, field.tap(d.ticks(.88), 89, .145, .4), at+.394, 2.71*force)
        d.add(x, field.tap(d.ticks(.41), 173, .071, .51), at+.41, 1.31*force)
        d.add(x, field.clack("locked"), at+.43, .84*force)
    return d.wet(x, .052, .24)


def drawbars():
    t = d.ticks(3.42)
    x = d.noise(t, 62, 298) * .21
    for at in np.arange(.15, 3.13, .382):
        d.add(x, field.crossing_bell(d.ticks(.96), 0.), at, 1.31)
    for at, gain in ((.79, .43), (1.34, .71), (1.86, .87), (2.41, .61)):
        d.add(x, field.tap(d.ticks(.73), 106, .085, .83), at, 1.6*gain)
        metal = d.modes(d.ticks(.81), [268, 481, 765, 1654, 2033, 3640], .12, .02)
        d.add(x, metal, at+.024, 1.32*gain)
        d.add(x, field.tap(d.ticks(.45), 254, .081), at+.079, gain)
    return d.wet(x, .078, .24)


def runaway():
    t = d.ticks(3.18)
    speed = d.shape(t, [0, 1.21, 3.18], [1., 1.29, 1.83])
    squeal = d.wave(t, speed*514) + .52*d.wave(t, speed*1050)
    squeal += .23*d.wave(t, speed*1532)
    x = (.42*d.noise(t, 53, 456) + .24*d.noise(t, 625, 1820))
    x += .33*squeal*d.contour(t, 23., .06, 1.) * d.ramp(t, .46, .24)
    at = .06
    while at < t[-1]:
        rate = 1. + at*.26
        for shift in (0, .109):
            d.add(x, field.tap(d.ticks(.38), 126, .064, .55), at+shift/rate)
        at += .51 / rate
    return d.wet(x * d.shape(t, [0, 2.88, 3.18], [.46, 1., .91]), .071, .17)


def camper():
    t = d.ticks(3.26)
    surge = d.contour(t, 1.55, .32, 1.)
    x = campaign._rushing(t) * surge
    flex = d.impact(len(t), 107, 1.32) * surge
    x += d.ring(flex, 147, .076) + .64*d.ring(flex, 291, .062)
    x += .31*d.ring(flex, 680, .027)
    for at in (.32, .71, .85, 2.28, 2.37, 2.74):
        tin = d.modes(d.ticks(.41), [171, 294, 630, 1732], .087, .012)
        d.add(x, tin, at, 1.14)
    return d.wet(x, .017, .13)


def ice():
    """Ice pellets hit a stainless tray and bounce in a diminishing series."""
    t = d.ticks(3.37)
    x = .045*d.noise(t, 106, 423) + .038*d.wave(t, 120)
    d.add(x, field.clack("switch"), .112)
    d.add(x, field.tap(d.ticks(.26), 134, .067), .413, .69)
    tray = np.zeros_like(t)
    for _ in range(18):
        at = d.random(.57, 2.34)
        interval = d.random(.054, .14)
        gain = d.random(.19, .71)
        f = d.random(870, 1520)
        for _ in range(4):
            d.add(x, field.tap(d.ticks(.064), f, .013, .61), at, gain)
            tray[round(at*d.SR)] += gain
            at += interval
            interval *= .68
            gain *= .61
    for f, decay, level in ((302, .085, .58), (650, .05, .46), (1061, .036, .26),
                            (2441, .032, .14), (3540, .021, .23)):
        x += d.ring(tray, f, decay) * level
    d.add(x, field.tap(d.ticks(.26), 382, .062), 2.97, .46)
    return d.wet(x, .016, .091)


def sag():
    t = d.ticks(3.21)
    # A smooth full octave. Keep a half second of audible tone at both ends.
    pitch = 988 * 2.**-d.shape(t, [0, .56, 2.42, 3.21], [0, 0, 1., 1.])
    carrier = .55*d.wave(t, pitch) + .051*d.wave(t, pitch*2.)
    x = carrier * d.contour(t, 13., .69, 1.)
    x += .21*d.noise(t, 290, 3210) + .13*d.noise(t, 80, 540)
    return x * d.ramp(t, .071, .22)


def lost_signal():
    t = d.ticks(2.27)
    x = .27*d.wave(t, 494) + .21*d.noise(t, 290, 3210)
    for at, strength in ((.17, .53), (.64, 1.32), (.76, .86)):
        chime = d.modes(d.ticks(.57), [297, 481, 874, 1183, 1538, 2287], .14, .028)
        d.add(x, chime, at, strength)
        d.add(x, field.tap(d.ticks(.47), 161, .081, .73), at, strength)
    x *= d.shape(t, [0, 1.31, 1.314], [1., 1., 0.])
    d.add(x, field.clack("click"), 1.31, .77)
    d.add(x, field.static(), 1.34, .26)
    return x


def elevator():
    t = d.ticks(3.37)
    speed = d.shape(t, [0, .53, 2.43, 2.55], [1., 1., .28, 0.])
    drive = sum(d.wave(t, speed*123*k) / k**.79 for k in range(1, 7))
    x = (drive + .34*d.noise(t, 64, 324)) * np.minimum(speed * 2, 1.)
    x += .14*d.noise(t, 243, 620)
    for at in [.44, 1.36, 2.28]:
        tone = d.ticks(.59)
        buzzer = d.wave(tone, 388) + .41*d.wave(tone, 1164) + .39*d.wave(tone, 776)
        d.add(x, buzzer * d.ramp(tone, .031, .094), at, .51)
    d.add(x, field.tap(d.ticks(.48), 129, .11), 2.51, 1.28)
    return d.wet(x, .023, .21)


def six_contacts():
    t = d.ticks(2.85)
    x = .051*d.noise(t, 226, 1841) + .088*d.wave(t, 350.) + .076*d.wave(t, 440.)
    for i in range(6):
        at = .103 + i*.126
        d.add(x, field.tap(d.ticks(.18), 279, .024, .56), at, .97)
        d.add(x, field.tap(d.ticks(.15), 732, .021, .39), at+.014, .87)
    d.add(x, distress.gasp(.62, .81), 1.13, .71)
    d.add(x, distress.gasp(.19, .74), 1.84, .43)
    return d.wet(x, .015, .09)


def neon():
    t = d.ticks(2.81)
    x = .20*d.wave(t, 120) + .26*d.wave(t, 240) + .11*d.wave(t, 480)
    x += .094*d.noise(t, 118, 342)
    for at, seconds in ((.12, .42), (.67, .13), (1.16, .37), (1.78, .09), (1.94, .58)):
        s = d.ticks(seconds)
        arc = 5.1*d.impact(len(s), 1130, 2.) + .47*d.noise(s, 1380, 4620)
        arc += .6*d.wave(s, 960) * d.contour(s, 34.)
        d.add(x, arc*d.ramp(s, .006, .034), at)
    d.add(x, field.tap(d.ticks(.29), 218, .051), 2.49)
    return d.wet(x, .031, .11)


def flapping_reel():
    t = d.ticks(2.88)
    x = .053*d.noise(t, 108, 590) + .061*d.wave(t, d.contour(t, .48, 231, 256))
    for at in np.arange(.176, 2.72, .343):
        d.add(x, field.paper()[:round(.12*d.SR)], at, .37)
        d.add(x, field.tap(d.ticks(.14), 133, .029, .56), at+.084, .64)
    return x


def dead_starter():
    t = d.ticks(2.26)
    x = .066*d.noise(t, 74, 545)
    d.add(x, field.clack("switch"), .15, .57)
    d.add(x, field.tap(d.ticks(.31), 77, .11), .294, .77)
    s = d.ticks(1.12)
    cycles = d.shape(s, [0, .21, .48, .78, 1.12], [21, 65, 72, 38, 15])
    engine = sum(d.wave(s, cycles*k) / k**.51 for k in range(1, 14))
    d.add(x, (engine + .4*d.noise(s, 66, 531)) * d.ramp(s, .11, .56), .311, .67)
    d.add(x, field.tap(d.ticks(.43), 139, .094), 1.31, .91)
    return d.wet(x, .057, .24)


# A replay uses the actual source, including any replacement performance.
# Include its recording digest when deciding to skip a render.
def previous(key):
    return d.RES / "campaign/vo" / (DEPENDENCIES[key] + ".ogg")


def dependency(key):
    if key not in DEPENDENCIES:
        return None
    return hashlib.sha256(previous(key).read_bytes()).hexdigest()


def backward(key):
    voice, rate = sf.read(previous(key))
    assert rate == d.SR and voice.ndim == 1
    t = d.ticks(3.24)
    x = .058*d.noise(t, 1420, 4550) + .023*d.wave(t, 120.)
    s = d.ticks(1.94)
    speed = d.shape(s, [0, .41, 1.63, 1.94], [1., 1.3, 1.64, .31])
    source = np.interp(np.cumsum(speed), np.arange(len(voice)), voice[::-1])
    d.add(x, d.norm(source) * d.ramp(s, .036, .21), .013, .48)
    d.add(x, field.clack("click"), 2.89, .51)
    return x


BY_TAKE = {
    "c2_idle_0037_0": desk_log, "c2_grange_danger_0": grange,
    "c2_spur_danger_0": drawbars, "c2_spur_danger_2": runaway,
    "c2_camp_danger_0": camper, "c2_wren_danger_0": ice,
    "c3_tower_danger_0": sag, "c3_tower_danger_3": lost_signal,
    "c3_ward_danger_0": elevator, "c3_party_danger_0": six_contacts,
    "c3_sign_danger_0": neon, "c3_carbon_danger_0": flapping_reel,
    "c3_masons_danger_0": dead_starter,
}


def equal_signs():
    x = d.zero(2.98)
    ident = d.zero(1.07)
    for at, length, frequency in ((.08, .26, 881), (.42, .31, 656), (.79, .16, 881)):
        t = d.ticks(length)
        tone = d.wave(t, frequency) + .28*d.wave(t, frequency*2.)
        d.add(ident, tone*d.ramp(t, .032, .058), at)
    d.add(x, field.static(), .07, .33)
    d.add(x, ident, .43)
    d.add(x, ident, .91, .85)
    d.add(x, field.static(), 1.85, .23)
    d.add(x, field.clack("switch"), 2.58, .38)
    return x


def forklift():
    t = d.ticks(3.72)
    x = campaign._rushing(t) * d.shape(t, [0, .63, 2.79], [.08, .14, .57])
    for at, freq, length, gain in ((.12, 997, .29, .91), (.79, 962, .32, .95),
                                    (1.6, 885, .39, .71), (2.57, 674, .52, .44)):
        beep = d.ticks(length)
        pitch = freq * d.shape(beep, [0, length], [1., .96 if at < 1.4 else .79])
        reverse = d.wave(beep, pitch) + .27*d.wave(beep, 2.*pitch)
        d.add(x, reverse * d.ramp(beep, .016, .071), at, gain)
    x += .15*d.wave(t, 120.) * d.ramp(t, .26, 1.7)
    return d.wet(x, .051, .19)


def coin_return():
    x = .16*campaign.rain()
    d.add(x, field.tap(d.ticks(.27), 386, .046), .84)
    for at, freq, gain in ((.94, 1834, 1.), (1.11, 1723, .71), (1.42, 1280, 1.24)):
        delay = .094
        for _ in range(5):
            coin = d.modes(d.ticks(.24), [freq, freq*1.43, freq*1.87], .036, .004)
            d.add(x, coin, at, gain)
            d.add(x, field.tap(d.ticks(.12), 617, .023), at, gain*.63)
            at += delay
            delay *= .72
            gain *= .75
    d.add(x, field.tap(d.ticks(.29), 201, .067), 2.34, .58)
    return d.wet(x, .014, .12)


def two_children():
    # One performance appears twice, exactly. A relay changes where it sounds.
    x = d.zero(4.21)
    sob = d.zero(1.78)
    d.add(sob, distress.wail(.82, 399, "sob", 1.03), .04)
    d.add(sob, distress.gasp(.23, 1.35), .856, .11)
    d.add(sob, distress.wail(.61, 418, "catch", .97), 1.04)
    sob = d.band(sob, 320, 3240)
    d.add(x, sob, .21)
    d.add(x, field.clack("click"), 2.034, .28)
    d.add(x, sob, 2.21, .85)
    return x


def pencil_reply(key, delay):
    """One test on two lines. Keep both taps and the child's reply identical."""
    d.seed("grange pencil")
    t = d.ticks(3.80)
    x = .018*d.noise(t, 440, 3310) + .019*d.wave(t, 120.)
    for at, level in ((.18, 1.), (.49, .92)):
        s = d.ticks(.13)
        # The tip catches the paper, followed by the barrel rattling on wood.
        tip = d.noise(s, 820, 5430)*np.exp(-s/.0031)
        tip += .64*d.modes(s, [473., 1447., 2808., 4410.], .005, .043)
        desk = field.tap(s, 198, .019, .66)
        d.add(x, .41*desk+tip, at, level*1.91)
        d.add(x, tip, at+.017, level*.39)
        d.add(x, field.graphite(2), at+.007, level*.165)
    # The intake and first sob are on the line Maris heard. Leave the
    # switch and second sob behind. Let the child find one note afterward.
    voice, rate = sf.read(previous(key))
    if rate != d.SR or voice.ndim != 1 or len(voice) < round(.86*d.SR):
        raise ValueError("Check the two-line sob before mixing the pencil test")
    reply = .49+delay
    d.add(x, voice[round(.235*d.SR):round(.855*d.SR)], reply, 4.6)
    s = d.ticks(.741)
    note = d.shape(s, [0., .091, .194, .41, .68, .74], [284., 334., 323., 329., 302., 285.])
    note += 4.1*d.wave(s, 5.17) + d.contour(s, 34., -4., 4.)
    note *= d.contour(s, 97., .981, 1.02)
    phase = np.cumsum(note)*d.TAU/d.SR
    hum = np.sin(phase) + .32*np.sin(2*phase) + .18*np.sin(3*phase)
    hum += .12*np.sin(4*phase) + .083*np.sin(6*phase) + .061*np.sin(phase*.5)
    hum += .066*d.noise(s, 325, 1460)
    hum *= d.shape(s, [0., .067, .157, .252, .59, .74], [0., .7, .35, .98, .89, 0.])
    hum *= d.contour(s, 23., .67, 1.)
    d.add(x, hum, reply+.712, .72)
    return d.wet(x, .016, .08)


def register():
    x = d.zero(3.94)
    for at in [.081, .34, .599, .911, 1.34, 1.66]:
        d.add(x, field.tap(d.ticks(.126), 287, .022, .97), at)
        d.add(x, field.tap(d.ticks(.21), 942, .036, .61), at+.021, .71)
        d.add(x, field.tap(d.ticks(.086), 702, .014, .92), at+.063, .63)
        d.add(x, field.tap(d.ticks(.071), 138, .064, .42), at+.087, .57)
    d.add(x, field.gong(d.ticks(.8), 1478, .18), 1.865, .41)
    d.add(x, field.clack("switch"), 2.08, .85)
    for j in range(26):
        d.add(x, field.tap(d.ticks(.053), 433, .011, .82), 2.18+j*.031, .41)
    d.add(x, field.tap(d.ticks(.65), 137, .098), 2.991, 1.17)
    d.add(x, field.tap(d.ticks(.36), 426, .043), 3.021, .59)
    d.add(x, field.paper(), 3.09, .29)
    return d.wet(x, .023, .13)


def locked_actuator():
    t = d.ticks(3.91)
    x = .19*d.noise(t, 63, 345)
    for at in [.22, 1.88]:
        time = d.ticks(1.43)
        pitch = d.shape(time, [0, .31, .5, 1.23, 1.43], [58, 147, 133, 81, 46])
        hum = sum(d.wave(time, pitch*k)/k**.73 for k in range(1, 9))
        hum += .27*d.noise(time, 165, 650)
        d.add(x, field.clack("switch"), at, 1.13)
        d.add(x, hum*d.ramp(time, .11, .24), at+.06)
        for n in range(9):
            d.add(x, field.tap(d.ticks(.24), 136, .037), at+.41+n*.09, .85)
    d.add(x, field.tap(d.ticks(.56), 223, .088), 3.32, .91)
    return d.wet(x, .026, .21)


def ballast():
    # Rebuild the exact room fingerprint without perturbing this take's seed.
    original = d.rng
    d.seed("hum")
    x = field.hum()[:round(d.SR*3.13)] * .36
    d.rng = original
    for at, sec in ((.57, .28), (1.27, .51)):
        d.add(x, field.buzz()[:round(sec*d.SR)] * d.ramp(d.ticks(sec)), at, .82)
        d.add(x, field.tap(d.ticks(.25), 316, .035), at, .87)
    return x


def wipers():
    t = d.ticks(3.84)
    x = campaign._rushing(t) * .29
    for at in (.27, 1.92):
        for direction in (1, -1):
            s = d.ticks(.51)
            pitch = d.shape(s, [0, .13, .29, .47], [330, 620, 433, 714])
            rub = d.wave(s, pitch[::direction]) * d.contour(s, 31., .05, 1.)
            rub += .32*d.noise(s, 113, 590)
            d.add(x, rub*d.ramp(s, .114, .089), at, .64)
            d.add(x, field.tap(d.ticks(.21), 192, .051), at+.49, .71)
            at += .61
    for at in [.12, 1.05, 2.46, 2.81, 3.34]:
        d.add(x, field.tap(d.ticks(.51), 118, .093), at, 1.11)
    return d.wet(x, .017, .116)


def basement():
    x = d.zero(4.16)
    for at in [.18, 1.505]:
        t = d.ticks(1.01)
        f = d.shape(t, [0, .23, .68, 1.01], [368, 512, 532, 448])
        horn = d.wave(t, f) + .41*d.wave(t, f*2) + .23*d.wave(t, f*3)
        horn += .79*d.wave(t, f*1.24)
        d.add(x, horn*d.ramp(t, .104, .205), at)
    x = d.wet(x, .047, .48)
    x = d.wet(x, .101, .41)
    d.add(x, field.drip(), 3.17, .91)
    return d.band(x, 180, 1060)


def borrowed_shoes():
    original = d.rng
    x = d.zero(3.62)
    for i, at in enumerate([.081, .71, 1.35, 1.99, 2.64]):
        d.seed(f"step{[2, 0, 3, 1, 2][i]}")
        d.add(x, field.step(), at, .38 + i*.11)
    d.rng = original
    return d.wet(x, .024, .16)


def spill_mark():
    t = d.ticks(3.26)
    x = .23*campaign._rushing(t)
    for at in (.12, .581, .74, 1.42, 2.02, 2.18, 2.76):
        d.add(x, field.tap(d.ticks(.32), 172, .076), at, 1.2)
        d.add(x, field.tap(d.ticks(.41), 552, .107), at+.026, .38)
    return d.wet(x, .123, .18)


def folding_chairs():
    """A row of twelve linked, folding tubular steel chairs collapses into water."""
    t = d.ticks(3.82)
    x = campaign._rushing(t)*.156
    # One rubber glide drags across lino, then the hinges take the load.
    s = d.ticks(.482)
    friction = d.shape(s,[0.,.073,.137,.192,.218,.272,.312,.367,.406,.48],
                           [0.,.38,.69,.21,.05,.56,.83,.64,.14,0.])
    slip = d.noise(s,223,881)*.51 + d.noise(s,845,2527)*.28
    pitch = d.shape(s,[0.,.107,.201,.240,.332,.480],[372,584,513,591,773,478])
    pitch *= d.contour(s,104.,.91,1.076)
    slip += .436*d.wave(s,pitch)+.16*d.wave(s,pitch*1.99)
    skids = d.impact(len(s),469,1.63)
    scrape = d.ring(skids,298,.0043)+.47*d.ring(skids,731,.0028)
    slip += d.norm(scrape)*.44
    d.add(x,slip*friction*d.contour(s,61.,.40,.99),.006,.92)
    d.add(x,d.wave(s,pitch*1.08)*friction*d.contour(s,37.,.0,.78),.068,.47)
    d.add(x,field.tap(d.ticks(.207),186,.028,.65),.014,.286)
    # The first chair catches its neighbor by one leg. After the hesitating
    # second pair, the row goes over faster than the hinges can return.
    arrivals = [.394,.802,1.027,1.414,1.687,1.873,2.141,2.307,2.532,2.706,2.841,3.027]
    for i,at in enumerate(arrivals):
        s = d.ticks(.315)
        gain = d.random(.74,1.19)*(1.-i*.023)
        # The top rail strikes its neighbor. A loose hinge rattles on steel.
        struck = d.modes(s,[366,711,1247,1882,2313,3126,4196],.029,.104,.063)
        strike = .247*struck+.67*d.noise(s,1014,4917)*np.exp(-s/.012)
        d.add(x,strike,at,gain)
        hinge = d.impact(len(s),412,2.1)
        click = d.ring(hinge,1304,.004)+.52*d.ring(hinge,2398,.0026)
        click += .76*d.ring(hinge,3678,.0019)
        d.add(x,d.norm(click)*np.exp(-s/.067),at+.009,.245*gain)
        # The folded seat lands later, its feet hitting the floor a moment apart.
        pan = d.noise(s,93,781)*np.exp(-s/.052)
        pan += .41*d.noise(s,473,2666)*np.exp(-s/.024)
        pan += .23*d.modes(s,[123,235,317,413,539,814],.044,.122)
        fall = at+d.random(.060,.123)
        d.add(x,pan*d.ramp(s,.003,.172),fall,gain*(.713 if i%3 else .957))
        for offset,strength in ((.011,.425),(.042,.234),(.079,.161)):
            leg = .42*d.modes(s,[273,560,892,1743,3087],.016,.086)
            leg += d.noise(s,371,4327)*np.exp(-s/.007)
            d.add(x,leg,fall+offset*d.random(.88,1.24),strength*gain)
        flush = d.noise(s,342,2230)*d.contour(s,71.,.12,1.)
        d.add(x,flush*d.ramp(s,.045,.243),fall,.213*gain)
        slide = d.noise(s,643,4189)*d.contour(s,113,.16,1.)
        slide += d.noise(s,231,790)*.57
        d.add(x,slide*d.ramp(s,.032,.260),at-.072,.155*gain)
    # The last backrest hits a heavy wooden cabinet. Its loose drawer
    # handles chatter once above the weight of the stack.
    s = d.ticks(.552)
    cabinet = .73*d.modes(s,[86,146,226,387,633],.099,.029)
    cabinet += d.noise(s,96,660)*np.exp(-s/.061)+.58*d.noise(s,413,2607)*np.exp(-s/.011)
    d.add(x,cabinet*d.ramp(s,.0018,.15),3.192,.984)
    for at,force in ((3.236,.537),(3.268,.297),(3.390,.362),(3.451,.189),(3.503,.139)):
        s = d.ticks(.252)
        handle = .558*d.modes(s,[517,849,1735,2757,3731],.029,.018,.17)
        handle += d.noise(s,738,4210)*np.exp(-s/.011)
        d.add(x,handle,at,force)
    return d.wet(x,.062,.204)


def siren(time, pitches, gain=1.):
    t = d.ticks(time)
    f = d.shape(t, np.linspace(0, time, len(pitches)), pitches)
    horn = d.wave(t, f) + .26*d.wave(t, 2*f) + .14*d.wave(t, 3*f)
    return gain * (horn + .61*d.wave(t, f*1.24))*d.ramp(t, .45, .83)


def failed_warning():
    t = d.ticks(4.04)
    x = .22*d.noise(t, 120, 560) + .13*d.noise(t, 1080, 1910)
    d.add(x, siren(3.87, [164, 321, 367, 327, 270, 164, 113]), .05)
    return d.wet(x, .114, .21)


def valley_warning():
    t = d.ticks(5.3)
    x = .18*d.noise(t, 116, 560)
    for at, pitch, gain in ((0, 527, .81), (.91, 481, .63), (1.97, 563, .49)):
        d.add(x, siren(3.21, [224, pitch*.89, pitch, pitch, pitch*.94, 352], gain), at)
    return d.wet(x, .166, .31)


def many_rooms():
    t = d.ticks(3.44)
    x = d.noise(t, 194, 1802)*.065
    for i in range(12):
        at = .24+i*.044
        s = d.ticks(d.random(1.24, 2.41))
        line = .21*d.wave(s, d.random(847, 871))
        line += .17*d.noise(s, d.random(124, 560), d.random(1310, 3240))
        d.add(x, field.clack("click"), at, .76)
        d.add(x, d.wet(line, d.random(.011, .067), .21)*d.ramp(s, .008, .86), at+.02)
    return x


def near_drop():
    t = d.ticks(2.41)
    x = .036*d.noise(t, 328, 4900) + .021*d.wave(t, 120.)
    d.add(x, field.drip(), .34)
    d.add(x, field.tap(d.ticks(.184), 266, .043), .352, .41)
    return x


def written():
    # Leave two complete impressions on the carbon backing, just as the caller describes.
    t = d.ticks(2.35)
    x = .011*d.noise(t,314,2743)
    d.add(x,field.slip(),-.473,.237)
    write_time(x,.231,"0332")
    d.add(x,field.slip(),.735,.083)
    write_time(x,1.16,"0332",.965,.92)
    d.add(x,field.page_down(),1.890,.248)
    return d.wet(x,.009,.082)


BY_TAKE.update({
    "c4_badge_danger_0": equal_signs, "c4_gravel_danger_0": forklift,
    "c4_booth_danger_0": coin_return, "c4_ident_danger_0": two_children,
    "c4_ident_kitchen_0": lambda: pencil_reply("c4_ident_kitchen_0", .25),
    "c4_ident_stockyard_0": lambda: pencil_reply("c4_ident_stockyard_0", 1.15),
    "c4_register_danger_0": register, "c4_return_danger_0": locked_actuator,
    "c5_lights_danger_0": ballast, "c5_rescue_danger_0": wipers,
    "c5_hush_danger_0": basement, "c5_copy_danger_0": borrowed_shoes,
    "c6_slope_danger_0": spill_mark, "c6_roll_danger_0": folding_chairs,
    "c6_warning_danger_0": failed_warning, "c6_warning_safe_0": valley_warning,
    "c6_warning_old_0": many_rooms, "c6_last_danger_0": near_drop,
    "c6_last_safe_0": written,
})


def canoe():
    t = d.ticks(3.47)
    x = campaign._rushing(t) * d.shape(t, [0, .86, 2.59, 3.47], [.12, .82, .74, .21])
    for at, level in ((.78, .91), (1.11, .61), (1.28, .46), (2.13, 1.), (2.54, .56)):
        metal = d.modes(d.ticks(.49), [165, 281, 413, 573, 812, 1177], .099, .014)
        d.add(x, metal, at, level)
        d.add(x, field.tap(d.ticks(.37), 117, .091), at+.074, level*.91)
    return d.wet(x, .051, .19)


def shoe():
    x = d.zero(2.17)
    d.add(x, field.drip(), .174)
    d.add(x, field.tap(d.ticks(.34), 187, .041, .12), .206, .22)
    d.add(x, d.noise(d.ticks(.17), 173, 567) * d.ramp(d.ticks(.17), .032, .114), .218, .19)
    return d.band(x, 113, 1704)


BY_TAKE.update({
    "c2_camp_south_0": canoe,
    "c5_test_1_0": shoe,
    "c2_idle_0188_0": campaign.rain,
    "c2_release_danger_0": campaign.dam,
    "c2_silent_0": campaign.carrier,
})
