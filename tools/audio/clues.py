"""Story-specific recordings for the evidence carried by individual calls."""

from __future__ import annotations

import hashlib

import numpy as np
import soundfile as sf

import campaign
import distress
import dsp as d
import field


def desk_log():
    x = d.zero(2.72)
    d.add(x, field.clack("switch"), .024)
    d.add(x, field.tap(d.ticks(.34), 237, .052), .046, .69)
    d.add(x, field.paper(), .23, .66)
    d.add(x, field.paper(), 2.07, .39)
    for start, end in ((.67, 1.36), (1.48, 2.05)):
        t = d.ticks(end - start)
        scratch = d.noise(t, 940, 3520) + .48*d.noise(t, 330, 630)
        strokes = np.abs(d.wave(t, d.contour(t, 5., 3.3, 5.9)))**2
        d.add(x, scratch * strokes * d.contour(t, 49., .4, 1.), start, .22)
    return d.wet(x, .013, .14)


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
        d.add(x, field.gong(d.ticks(.96), 739.5, .295), at, 1.38)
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


# The reversal must be the actual preceding voice, including any replacement
# performance. Include its recording digest when deciding to skip a render.
REVERSE = {"c3_carbon_danger_3": "c3_carbon_danger_2"}


def previous(key):
    return d.RES / "campaign/vo" / (REVERSE[key] + ".ogg")


def dependency(key):
    if key not in REVERSE:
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
    t = d.ticks(3.82)
    x = campaign._rushing(t) * .16
    at = .21
    for i in range(12):
        d.add(x, field.tap(d.ticks(.26), 203, .074), at, .91)
        tubing = d.modes(d.ticks(.52), [390, 724, 1160, 1670], .082, .056)
        d.add(x, tubing, at+.068)
        d.add(x, field.tap(d.ticks(.12), 726, .018, .72), at+.132, .53)
        at += .351 - .022*i
    return d.wet(x, .059, .221)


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
    return desk_log()[round(.37*d.SR):]


BY_TAKE.update({
    "c4_badge_danger_0": equal_signs, "c4_gravel_danger_0": forklift,
    "c4_booth_danger_0": coin_return, "c4_ident_danger_0": two_children,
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
