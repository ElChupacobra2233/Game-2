"""Build all original physical and environmental sounds from analytic sources."""
from __future__ import annotations

import argparse

import numpy as np
from scipy import signal

import dsp as d
import equipment


def rain():
    """Room response to a cloudburst on the pitched roof."""
    t = d.ticks(29.75)
    front = d.contour(t, .21, .57, 1.05)
    foundation = d.noise(t, 55, 410) * .47
    channels = []
    for _ in range(2):
        air = d.noise(t, 240, 1750) * .48 + d.noise(t, 1850, 4300) * .09
        roof = d.impact(len(t), 1750, 2)
        tiles = np.zeros_like(t)
        for f in [112, 174, 225, 355, 623, 874, 1022, 1780]:
            tiles += d.norm(d.ring(roof, f * d.random(.94, 1.06), d.random(.0016, .005)))
        wood = d.ring(d.impact(len(t), 82), 226, .015)
        x = air + foundation + .24 * d.norm(tiles) + .11 * d.norm(wood)
        x += .17 * d.noise(t, 1200, 3400) * d.contour(t, 6., .22, 1.)
        channels.append(d.seam(d.band(x, 50, 5200) * front))
    return np.column_stack(channels)


def pane():
    """Raindrops hitting a loose glass pane, plus water travelling down it."""
    t = d.ticks(16.75)
    tap = d.impact(len(t), 600)
    x = .62 * d.noise(t, 710, 4130) + .34 * d.noise(t, 240, 875)
    for f in [377, 541, 775, 1180, 1685, 3040, 3870]:
        x += .34 * d.norm(d.ring(tap, f, .0024))
    drops = d.impact(len(t), 37, 4)
    x += .19 * d.norm(d.ring(drops, 411, .017) + .55 * d.ring(drops, 897, .004))
    x += .44 * d.noise(t, 1066, 3180) * d.contour(t, 8, .09, 1.)
    for _ in range(44):
        s = d.ticks(d.random(.19, 1.1))
        streak = d.noise(s, 390, 1470) * d.contour(s, 26., .0, 1.) * d.ramp(s, .014, .18)
        d.add(x, streak, d.random(0, t[-1]), d.random(.4, 1.6))
    return d.seam(x * d.contour(t, .52, .45, 1.))


def wind():
    t = d.ticks(35.75)
    pressure = d.contour(t, .14, .0, 1.)
    x = d.noise(t, 39, 196) * .75 + d.noise(t, 164, 471) * .48
    x += d.noise(t, 480, 1530) * d.contour(t, .5, .1, .54)
    # Wind blowing across the louver, not a sustained musical note.
    x += d.noise(t, 308, 347, 3) * pressure * .29
    x += d.noise(t, 860, 918, 3) * pressure * .085
    return d.seam(x * (.1 + pressure ** 1.5) * d.contour(t, 2.6, .72, 1.))


def fan():
    t = d.ticks(13.75)
    drift = 1 + d.contour(t, .8, -.011, .011)
    vane = d.contour(t, .48, .34, .76)  # swing gain follows the physical head in Godot
    x = d.wave(t, 42 * drift) * .37 + d.wave(t, 84 * drift) * .33 + d.wave(t, 120) * .18
    x += d.noise(t, 60, 320) * (.67 + .27 * d.wave(t, 42 * drift)) * (.81 + vane / 3)
    x += d.noise(t, 345, 1170) * .31 * (.63 + vane * .81)
    x += d.wave(t, 631 * drift) * .021 * (1 - vane) * d.contour(t, 14)
    return d.seam(x)


def hum():
    t = d.ticks(10.75)
    x = d.wave(t, 120) + .66*d.wave(t, 120.38) + .35*d.wave(t, 240) + .14*d.wave(t, 480)
    x += .25 * d.noise(t, 80, 410) + .22 * d.wave(t, 60)
    burr = d.noise(t, 1550, 3330) * (.72 + .28 * d.wave(t, 120))
    return d.seam(x + .065 * burr * d.contour(t, .73, .4, 1.))


def transformer():
    t = d.ticks(15.75)
    load = d.contour(t, .43, .23, 1.)
    x = d.wave(t, 60) + .72*d.wave(t, 120) + .39*d.wave(t, 180)
    x += d.noise(t, 40, 115) * .91 + .17 * d.noise(t, 600, 1030)
    x += d.noise(t, 80, 190) * .74
    return d.seam(x * (.43 + .63 * load))


def thunder():
    t = d.ticks(10.3)
    x = np.zeros_like(t)
    for j in range(28):
        delay = d.random(.0, 2.85) ** 1.5
        s = d.ticks(5.)
        travel = 1 / (1 + delay * .96)
        rumble = d.noise(s, 36, 146 + 215 * travel) + .56*d.noise(s, 27, 83)
        crack = d.noise(s, 110, 1610) * np.exp(-s * 9) * .38 * travel
        body = (rumble + crack) * np.exp(-s * d.random(.72, 2.2)) * d.ramp(s, .023, .62)
        d.add(x, body, delay, travel * d.random(.12, 1.))
    x += .43 * d.noise(t, 28, 185) * d.contour(t, 1.2, .37, 1.) * d.ramp(t, .9, 7.8)
    x += .19 * d.noise(t, 230, 1280) * d.ramp(t, .16, 9.87)
    return d.wet(d.band(x, 31, 3510), .11, .25)


def distant_siren():
    t = d.ticks(13.)
    v = np.clip((t - 3.) / 8, 0, 1)
    freq = (438 + 360 * np.sin(t * .7) ** 2) * (1.04 - .08 * v)
    x = d.wave(t, freq) + .21 * d.wave(t, freq*2)
    return d.wet(x, .24, .37) * d.contour(t, .44, .47, 1.) * d.ramp(t, 5., 7.)


def current():
    t = d.ticks(9.75)
    x = d.noise(t, 300, 2920) * .36 + d.noise(t, 850, 990) * .24
    x += .28 * d.wave(t, 60) + .11 * d.wave(t, 180)
    x += d.impact(len(t), 190, 4) * 1.6
    return d.seam(d.band(x, 58, 3230))


def overtone():
    t = d.ticks(22.75)
    x = d.wave(t, 76.1) + .76 * d.wave(t, 77.3) + .4 * d.wave(t, 114.18)
    x += .3 * d.noise(t, 110, 128) * d.contour(t, .3, .3, 1.)
    x += .1 * d.wave(t, 241 * d.contour(t, .16, .987, 1.01))
    return d.seam(x * d.contour(t, .17, .11, 1.))


def gong(t, freq, length=.27):
    body = d.modes(t, np.array([1, 1.009, 1.52, 2.104, 2.75, 3.2, 4.1])*freq,
                   length, .004, .63)
    return (body * d.ramp(t, .0006, .036)
            + .64 * d.noise(t, 640, 5520) * np.exp(-t * 430))


def crossing_bell(t, shift):
    # The open rim of the cast bell rings longer than the metal dome.
    x = np.zeros_like(t)
    partials = [(739.5, .72, .271), (746.1, .42, .232), (1124, .45, .306),
                (1485, .31, .201), (1742, .49, .159), (2290, .39, .113),
                (2838, .34, .155), (3381, .29, .142), (3965, .25, .085),
                (4423, .135, .074), (5160, .13, .041)]
    bend = 1. + .007*np.exp(-t*39)
    for hz, gain, decay in partials:
        frequency = (hz + shift)*d.random(.998, 1.002)
        mode = d.wave(t, frequency*bend, d.random(-.15, .15))
        x += mode * np.exp(-t / (decay*d.random(.93, 1.12))) * gain
    x += .74*d.noise(t, 926, 7520) * np.exp(-t/.0023)
    x += .285*tap(t, 273, .028, .54)
    return x * d.ramp(t, .0006, .06)


def red():
    """Two spring bells. Nine paired strokes and a reverse bloom before contact."""
    t = d.ticks(2.43)
    x = np.zeros_like(t)
    for i in range(9):
        at = .18 + .112 * i
        freq = 702 - i * 6.3
        level = 1 - .27 * (i % 3 == 2)
        d.add(x, gong(d.ticks(1.15), freq, .205), at, level)
        d.add(x, gong(d.ticks(1.1), freq * 1.213, .21), at + .049, level * .83)
    d.add(x, gong(d.ticks(.18), 712, .047)[::-1], 0, .7)
    ring = d.wet(x, .036, .26)
    # An undertone that drifts after the last impact.
    return ring + .18*d.wave(t, 334 - 22*t) * d.ramp(t, .63, 1.5)


def beige():
    t = d.ticks(1.95)
    ring = np.zeros_like(t)
    for i in range(25):
        at = .028 + .051 * i
        d.add(ring, gong(d.ticks(.52), 914, .094), at, d.random(.63, 1.))
        d.add(ring, gong(d.ticks(.52), 1136, .077), at+.025, d.random(.73, .91))
    ring += d.noise(t, 160, 460) * (.07 + .05*d.wave(t, 20)) * d.ramp(t, .018, .64)
    return d.wet(ring, .019, .16)


def tap(t, f=130, decay=.065, texture=.38):
    freqs = f * np.array([1., 1.58, 2.42, 3.7, 6.2, 8.6])
    x = d.modes(t, freqs, decay, .033)
    x += texture * d.noise(t, f * 2, min(9600, f * 20)) * np.exp(-t * 3.3 / decay)
    return x * d.ramp(t, .00065, .02)


def knock():
    x = d.zero(2.56)
    for time, strength in [(.003, .94), (.359, .81), (.953, 1.)]:
        body = tap(d.ticks(.65), 112, .089) + .31 * tap(d.ticks(.65), 292, .035)
        d.add(x, body, time, strength)
        for delay in [.026, .069, .139]:
            bolt = tap(d.ticks(.26), 670, .025)
            d.add(x, bolt, time + delay, .11)
        d.add(x, tap(d.ticks(.65), 68, .19), time+.024, .42)
    return d.wet(x, .061, .26)


def door_contact(index, reply=False):
    """Three hand positions on one door. The far side excites more timber and loose hardware."""
    pitch, body, edge, delay = ((1., .94, 1.02, .004), (.963, 1.13, .72, .008),
                                (1.028, .93, 1.21, .006))[index-1]
    t = d.ticks(.296 if reply else .238)
    # The skin damps the thin plate on contact. Start immediately on the hand.
    pitch *= .918 if reply else 1.
    plate = d.modes(t, np.array([194, 346, 487, 824, 1336, 2015, 2948])*pitch,
                    .053, .009, .34)
    skin = d.noise(t, 232, 2760) * np.exp(-t/.0088)
    skin += .57*d.noise(t, 1360, 5910) * np.exp(-t/.0043)
    board = tap(t, 114*pitch, .069, .41) + .47*tap(t, 207*pitch, .044, .36)
    x = body*board*(1.06 if reply else .76)
    x += (.42 if reply else .82)*edge*(plate + .66*skin)
    # The exposed plate flexes around its four screws. Timber absorbs the return.
    rim = d.modes(t, np.array([708, 1054, 1622, 2425, 3315])*pitch, .061, .012, .46)
    x += rim * edge * (.052 if reply else .236)
    d.add(x, tap(t, 83*pitch, .076, .21), delay, .57 if reply else .28)
    d.add(x, tap(t, 399*pitch, .022, .83), .013+delay, .16*edge)
    # One brass fitting chatters against the backing plate. Let it die before
    # the next allowed hit, including a player tapping every quarter second.
    for at, level in ((.041, .18), (.074, .149), (.106, .109), (.132, .069), (.178, .049)):
        s = d.ticks(.083)
        bolt = d.modes(s, [482, 1014, 1833, 2836], .013, .012, .32)
        bolt += .68*d.noise(s, 410, 4970)*np.exp(-s/.0027)
        d.add(x, bolt, at+d.random(-.005, .005), level*(1.66 if reply else .49))
    if reply:
        for at, strength in ((.081, .059), (.112, .096), (.147, .064), (.163, .046)):
            d.add(x, tap(d.ticks(.096), 663*pitch, .018, .82), at, strength)
    panel = d.band(x, 49, 2180 if reply else 7160)
    return d.wet(panel, .017 if reply else .009, .163 if reply else .094)


def cruiser():
    """One sedan on the wet orchard road. It passes the listener at six seconds."""
    t = d.ticks(12.)
    along = (t-6.) * 3.4
    radial = 3.4 * along / np.hypot(along, 20.65)
    doppler = 343. / (343. + radial)
    # At a crawl, four firings per turn of the crank and a little uneven exhaust.
    rpm = d.shape(t, [0, 1.42, 3.46, 4.2, 5.46, 6.01, 7.12, 8.95, 10.8, 12.],
                     [928, 1032, 1163, 1090, 973, 985, 1145, 1294, 1089, 1020])
    firing = rpm/15. * doppler * d.contour(t, 7.2, .987, 1.015)
    exhaust = np.zeros_like(t)
    for harmonic, strength in ((.75, .24), (1, .73), (1.5, .31), (2, .58), (3, .37),
                               (4, .23), (5, .112), (6, .09), (8, .045)):
        exhaust += strength*d.wave(t, firing*harmonic, d.random(0., d.TAU))
    exhaust *= 1. + .09*d.wave(t, firing/4.) + .05*d.wave(t, firing/8.)
    exhaust += .41*d.noise(t, 56, 317) * (.78 + .24*d.wave(t, firing))
    exhaust *= d.contour(t, 4., .74, .97)
    # Tires roll slowly through shallow standing water. The back axle follows.
    tread = .87 + .09*d.wave(t, 1.67) + .04*d.wave(t, 3.34)
    tires = (.53*d.noise(t, 135, 741) + .29*d.noise(t, 574, 2298))*tread
    tires *= d.contour(t, 8., .62, 1.1)
    for at, gain in ((1.62, .439), (4.28, 1.), (6.65, .78), (8.912, .38)):
        for delay, level in ((0., gain), (.798, gain*.69)):
            s = d.ticks(.688)
            spray = .49*d.noise(s, 250, 1300) + .32*d.noise(s, 970, 3360)
            spray += .26*d.noise(s, 82, 268)
            spray *= d.ramp(s, .088, .57)*d.contour(s, 38., .36, 1.04)
            d.add(tires, spray, at+delay, level)
    x = .72*exhaust + tires
    # A distant burst of radio squelch. No words and no emergency horn.
    s = d.ticks(.247)
    carrier = .68*d.noise(s, 441, 2137) + .3*d.noise(s, 1620, 3460)
    chirp = d.wave(s, 1368. + 98.*np.exp(-s/.021))
    carrier += chirp*d.shape(s, [0, .023, .03, .104, .116], [0, 0, 1., .89, 0])
    d.add(x, carrier*d.ramp(s, .012, .093), 5.439, .58)
    distance = np.interp(t, [0, 1.6, 3.9, 5.8, 6.65, 8.2, 10.7, 12],
                         [0, .19, .68, 1., .95, .68, .21, 0])
    return d.wet(d.band(x*distance, 49, 2780), .093, .124)


def teletype():
    """A short receipt bell through a small terminal speaker and its plastic cabinet."""
    t = d.ticks(.283)
    x = np.zeros_like(t)
    # The line advances, a divided clock drives the transducer, then it releases.
    for at, level in ((.003, .29), (.016, .18), (.153, .24), (.174, .11)):
        s = d.ticks(.096)
        pawl = tap(s, 479, .008, .82) + .55*tap(s, 173, .019, .35)
        d.add(x, pawl, at, level)
    s = d.ticks(.119)
    ring = d.wave(s, 1228.8) + .126*d.wave(s, 2457.6) + .181*d.wave(s, 3686.4)
    ring += .09*d.wave(s, 6144.) + .048*d.noise(s, 1390, 3530)
    ring *= (.74 + .26*np.exp(-s/.019))*d.ramp(s, .004, .035)
    d.add(x, ring, .029, .67)
    d.add(x, d.modes(d.ticks(.185), [615, 1232, 2190], .022, .003), .131, .078)
    return d.wet(d.band(x, 170, 5510), .012, .089)


def clack(kind):
    config = {
        "switch": [(0, 297, .025, .74), (.054, 530, .026, 1.), (.063, 375, .02, .5)],
        "pickup": [(0, 167, .043, .73), (.047, 373, .032, 1), (.107, 526, .032, .64), (.21, 294, .042, .24)],
        "hangup": [(0, 188, .072, 1), (.019, 297, .044, .73), (.062, 410, .037, .66), (.127, 320, .078, .32)],
        "key": [(0, 430, .017, 1.), (.016, 213, .028, .78), (.067, 560, .018, .58)],
        "radio_preset": [(0, 473, .014, .67), (.025, 169, .032, .85),
                         (.048, 692, .017, .64), (.087, 384, .019, .48)],
        "dial_key": [(0, 349, .014, .61), (.016, 182, .020, 1.), (.091, 581, .011, .31)],
        "click": [(0, 768, .011, 1.), (.022, 553, .018, .87)],
        "locked": [(0, 192, .08, .74), (.09, 618, .037, .43), (.19, 129, .088, 1.), (.32, 341, .064, .55)],
    }
    events = config[kind]
    out = d.zero(events[-1][0]+.26)
    for at, freq, decay, volume in events:
        d.add(out, tap(d.ticks(.21), freq, decay, .72), at+.007, volume)
    return out


def radio_knob():
    t = d.ticks(.153)
    x = .049*d.noise(t, 415, 1660) * d.ramp(t, .012, .098)
    d.add(x, tap(d.ticks(.086), 720, .012, .21), .006, .31)
    d.add(x, tap(d.ticks(.089), 396, .018, .55), .021, .48)
    d.add(x, tap(d.ticks(.074), 269, .012, .49), .033, .27)
    return x


def drawer():
    x = d.zero(.83)
    d.add(x, tap(d.ticks(.26), 117, .065), .016, .94)
    t = d.ticks(.45)
    wood = d.noise(t, 120, 620) + .28 * d.noise(t, 1630, 3840)
    friction = d.ramp(t, .06, .11) * (.82 + d.wave(t, 28 + 10*d.wave(t, 1.2)) * .18)
    d.add(x, wood * friction, .061, .3)
    d.add(x, tap(d.ticks(.34), 145, .071), .433, 1.)
    d.add(x, tap(d.ticks(.27), 262, .039), .49, .38)
    return x


def filing_cabinet(closing):
    """Steel runners stop after 31 cm of travel. The paper settles a beat later."""
    t = d.ticks(.74)
    x = .073*d.noise(t, 161, 720)*d.ramp(t, .034, .412)
    contacts = d.impact(len(t), 352, 2.)
    rails = d.ring(contacts, 345, .009) + .61*d.ring(contacts, 811, .006)
    x += .18*rails*d.ramp(t, .068, .414)
    for at in (.027, .084, .17, .27):
        d.add(x, tap(d.ticks(.20), 470, .024), at, .21)
    d.add(x, clack("click"), .02 if not closing else .356, .47)
    d.add(x, tap(d.ticks(.37), 144, .077), .326, 1.09 if closing else .69)
    d.add(x, tap(d.ticks(.28), 296, .047), .334)
    d.add(x, d.modes(d.ticks(.34), [175, 363, 549, 709], .082, .01), .364, .47)
    d.add(x, paper()[:round(.32*d.SR)], .271, .18)
    return d.wet(x, .031, .12)


def paper():
    t = d.ticks(.68)
    x = d.noise(t, 2600, 7840) * d.contour(t, 46) * d.ramp(t, .056, .37)
    x += .33 * d.noise(t, 380, 2400) * d.contour(t, 22) * d.ramp(t, .043, .13)
    x += d.band(d.impact(len(t), 208, 3), 1250, 7100) * 4 * d.ramp(t, .07, .32)
    d.add(x, tap(d.ticks(.2), 244, .028), .48, .59)
    return x


def chair(rising=False, empty=False):
    """Rubber rollers under a padded seat and a dry swivel bushing."""
    t = d.ticks(.614 if rising else .661)
    x = np.zeros_like(t)
    # The pin drags on its socket in short bursts. This is also the only
    # sound of an empty seat turning on the spindle, without feet or fabric.
    profile = d.shape(t,[0.,.019,.087,.125,.189,.261,.295,.398,.445,.524,.590],
                     [0.,.42,.34,.82,.47,.63,.79,.26,.39,.19,0.])
    speed = (210+profile*172)*d.contour(t,76,.88,1.08)
    pin = d.wave(t,speed)+.31*d.wave(t,speed*1.927)+.15*d.wave(t,speed*3.99)
    pin *= d.contour(t,87.,.0,1.)*d.contour(t,156.,.3,.9)
    rub = d.impact(len(t),789,2.)
    pin += .32*d.norm(d.ring(rub,463,.0058)+.58*d.ring(rub,1817,.0024))
    grit = d.noise(t,610,1920)*.27+d.noise(t,169,521)*.37
    x += (pin+grit)*d.contour(t,42.,.17,1.)*profile*.11
    for at,level in ((.011,.131),(.026,.083),(.123,.048),(.318,.101),(.462,.076),(.501,.094)):
        s = d.ticks(.112)
        cap = d.modes(s,[171,378,619,1697,2563],.011,.032,.32)
        cap += .61*d.noise(s,590,3832)*np.exp(-s/.0038)
        d.add(x,cap,at,level)
    if not empty:
        roll_at = .221 if rising else .008
        slide = d.shape(t, [0.,.028,.064,.129,.19,.241,.282,.354,.473,.590],
                        [0.,.19,.56,.39,.81,1.,.67,.29,.13,0.] if rising else
                        [0.,.34,.22,.85,1.,.54,.28,.08,.37,0.])
        # Sleeve sweeps past the corded surface at changing speed.
        thread = d.rng.standard_normal(len(t)*2)
        distance = np.cumsum(.071 + .64*slide*d.contour(t,27.,.413,.93))
        pile = d.band(np.interp(distance,np.arange(len(thread)),thread),612,4970)
        weave = .71*pile + .18*d.noise(t,245,1250)+.072*d.noise(t,2120,6560)
        x += weave*d.contour(t,97.,.32,1.)*slide*.31
        # The wheels start under load and shudder lightly over the tile join.
        s = d.ticks(.354)
        tread = d.impact(len(s),283,1.26)
        bump = d.ring(tread,126.,.0124)+.63*d.ring(tread,341.,.0031)
        roll = .73*d.norm(d.band(bump,57,686))+.39*d.noise(s,55,258)
        roll += .23*d.noise(s,274,1137)*d.contour(s,39.,.1,1.)
        d.add(x,roll*d.ramp(s,.088,.156)*d.contour(s,49.,.22,.95),roll_at,.139)
        for at,level in ((.013,.17),(.040,.071),(.129,.09),(.250,.13),(.274,.124)):
            s = d.ticks(.117)
            wheel = d.modes(s,[94,149,381,657,902],.019,.055)
            wheel += .59*d.noise(s,269,1448)*np.exp(-s/.009)
            d.add(x,wheel,roll_at+at,level)
        s = d.ticks(.12)
        pitch = d.shape(s,[0.,.016,.043,.064,.105,.120],[579,688,621,646,543,362])
        catch = d.wave(s,pitch*d.contour(s,162.,.88,1.086))
        d.add(x,catch*d.ramp(s,.022,.067)*d.contour(s,105.,.03,.72),roll_at+.119,.073)
        # Only sitting has a full weight-bearing stop.
        s = d.ticks(.271)
        weight = .57*d.noise(s,57,314)*np.exp(-s/.054)+.35*tap(s,87,.064,.21)
        d.add(x,weight*d.ramp(s,.007,.093),.413 if rising else .266,.18 if rising else .347)
    return d.wet(d.band(x,55,6100),.017,.095)


def page_down():
    """One pad leaf turns, bows under a fingertip and lands on the stack."""
    t = d.ticks(.442)
    air = d.noise(t,163,873)*.34+d.noise(t,421,2157)*.30
    tooth = d.noise(t,1650,6200)*.25 + d.noise(t,3580,8900)*.16
    width = d.shape(t,[0.,.021,.059,.081,.115,.198,.241,.262,.318,.441],
                   [0.,.27,.31,.04,.24,.91,.37,.07,.31,0.])
    x = width*(air*d.contour(t,28.,.38,1.)+tooth*d.contour(t,97.,.38,1.))
    # The dry corner chatters, then the far edge taps the sheet beneath.
    tear = d.impact(len(t),1415,1.8)
    fibres = d.ring(tear,1625,.0013)+d.ring(tear,4338,.00074)
    x += d.norm(d.band(fibres,920,8060))*np.sqrt(width)*.108
    for at,gain in ((.019,.28),(.063,.20),(.134,.37),(.166,.43),(.217,.65),
                    (.262,.50),(.271,.31),(.306,.42),(.363,.18)):
        s = d.ticks(.087)
        leaf = d.noise(s,1459,7887)*np.exp(-s/.0041)
        leaf += .54*d.noise(s,436,2497)*np.exp(-s/.008)
        d.add(x,leaf,at,gain)
    s = d.ticks(.166)
    pad = d.noise(s,91,630)*np.exp(-s/.026)+.42*tap(s,215,.032,.44)
    d.add(x,pad,.259,.49)
    return d.wet(d.band(x,82,7610),.012,.084)


def graphite(index):
    """Short strokes of a freshly sharpened pencil across a rough jotter."""
    length,frequency,pressure,contact = (
        (.121,1768,[0.,.31,.88,1.,.76,.64,.54,.23,.08,0.],.165),
        (.104,2170,[0.,.28,.62,.35,.18,.55,.93,.79,.16,0.],.046),
        (.119,1517,[0.,.35,.75,.47,.14,.56,.57,.21,.12,0.],.069),
    )[index-1]
    t = d.ticks(length)
    speed = d.shape(t,np.linspace(0,length,10),pressure)
    # Read varying lengths of the paper grain as the point accelerates.
    tooth = d.rng.standard_normal(len(t)*2)
    line = np.cumsum(.067+.71*speed*d.contour(t,58.,.81,1.18))
    grain = np.interp(line,np.arange(len(tooth)),tooth)
    scratch = d.norm(d.band(grain,1670,8510))
    pressure = d.contour(t,186.,.27,.96)
    fibres = d.impact(len(t),4880,1.44)
    tone = d.ring(fibres,frequency,.0011) + .41*d.ring(fibres,frequency*1.67,.00065)
    tip = scratch*pressure*.58 + d.norm(d.band(tone,963,5930))*.22
    x = tip*speed
    x += .17*d.noise(t,850,1950)*np.sqrt(speed)+.098*d.noise(t,433,959)*speed
    x += .142*d.noise(t,4170,9360)*speed*d.contour(t,170,.36,.92)
    s = d.ticks(.049)
    lead = d.modes(s,[473,1447,2808,4410],.005,.043)
    d.add(x,lead + d.noise(s,589,5090)*np.exp(-s/.0029),.003,contact)
    return d.band(x,357,8880)


def punch():
    """A steel time clock stamps dry card as its solenoid hits the stop."""
    t = d.ticks(.409)
    x = np.zeros_like(t)
    # Put the platen at the point of contact. The return spring catches twice.
    for at, gain in ((.002, 1.), (.009, .56), (.031, .28), (.119, .53), (.131, .46), (.173, .14), (.209, .094)):
        s = d.ticks(.25)
        steel = d.modes(s, [174, 291, 486, 792, 1326, 2463, 3485], .021, .029, .22)
        edge = d.noise(s, 534, 8188) * np.exp(-s / .0058)
        d.add(x, steel * .49 + 1.21*edge, at, gain)
    # The casing transmits the impact to the wall. The paper muzzles the die.
    d.add(x, tap(d.ticks(.39), 85, .049, .93), .002, .86)
    d.add(x, tap(d.ticks(.26), 133, .029, .82), .121, .38)
    card = d.noise(t, 1570, 7430) * d.contour(t, 180, .32, 1.)
    x += card * d.shape(t, [0, .002, .017, .035, .099, .151, .187, .268], [0, .84, .51, .12, .02, .13, .09, 0])
    # A short 120 Hz ballast buzz ends when the relay opens.
    relay = d.wave(t, 120) + .54*d.wave(t, 240) + .31*d.wave(t, 480)
    relay += .32*d.noise(t, 831, 4400) * (.4 + .6*d.wave(t, 120))
    x += relay * d.shape(t, [0, .013, .043, .114, .123], [0, .29, .181, .164, 0])
    d.add(x, d.modes(d.ticks(.21), [767, 1543, 3157, 4672], .036, .009), .135, .189)
    # A few loose parts chatter as the die retracts.
    chatter = d.impact(len(t), 721, 1.84)
    carriage = d.ring(chatter, 938, .002) + .58*d.ring(chatter, 2198, .0013)
    carriage += d.noise(t, 504, 3128) * .32
    x += carriage * d.shape(t, [0, .013, .033, .073, .103, .128, .164, .237], [0, .6, .52, .037, .24, .58, .28, 0])
    return d.wet(d.band(x, 49, 8870), .011, .097)


def slip():
    """A sheet bows at the bottom of a door, then skates onto the linoleum."""
    t = d.ticks(.842)
    speed = d.shape(t, [0, .054, .125, .229, .308, .43, .507, .679, .764, .842],
                    [0, .26, .5, .31, .075, .87, 1., .34, .13, 0])
    # Broad floor friction, the vibrating edge and a handful of paper fibres.
    grain = d.noise(t, 244, 956) * .29 + d.noise(t, 1271, 4990) * .17
    grain += .15*d.noise(t, 123, 436)
    grain += d.band(d.impact(len(t), 1420, 2.), 826, 5370) * 2.1
    x = grain * speed * d.contour(t, 91., .48, 1.)
    for at, rate, level in ((.279, 372, .29), (.316, 438, .28), (.656, 342, .17)):
        s = d.ticks(.109)
        curl = tap(s, rate, .017, .32) + .38*d.noise(s, 1068, 5813) * np.exp(-s * 68)
        d.add(x, curl, at, level)
    crackle = d.impact(len(t), 421, 2.1)
    ripple = d.ring(crackle, 740, .0032) + .72*d.ring(crackle, 2130, .0021)
    x += ripple * np.sqrt(speed) * .29
    for at in (.061, .078, .172, .305, .408, .529, .559, .669):
        s = d.ticks(.045)
        d.add(x, d.noise(s, 1820, 6900)*np.exp(-s*128), at, d.random(.11,.22))
    return d.wet(d.band(x, 124, 5550), .027, .081)


def snip():
    """A handheld ticket plier shears card, then its spring opens the jaws."""
    t = d.ticks(.289)
    x = d.noise(t, 1480, 8180) * d.shape(t, [0, .019, .036, .052, .071, .126, .165],
                                        [0, .14, .86, .23, 0, .089, 0])
    # A small crackling tear just before the jaws meet.
    teeth = d.band(d.impact(len(t), 2850, 1.8), 1260, 8570)
    x += teeth * d.shape(t, [0, .021, .039, .047], [0, 0, 3.25, 0])
    for at, level in ((.004, .26), (.035, 1.), (.041, .76), (.053, .27), (.123, .35), (.128, .19), (.147, .12)):
        s = d.ticks(.124)
        tine = d.modes(s, [552, 1268, 2488, 3691, 6768], .008, .05, .21)
        tine = .67*tine + 1.14*d.noise(s, 1450, 8730) * np.exp(-s / .005)
        d.add(x, tine, at, level)
    d.add(x, tap(d.ticks(.121), 252, .012, .84), .037, .77)
    d.add(x, d.modes(d.ticks(.134), [1630, 3326, 5611], .012, .008), .13, .095)
    return d.band(x, 159, 9190)


def lamp_relay():
    """Desk indicator. The moving armature snaps home as the coil draws current."""
    t = d.ticks(.242)
    coil = d.wave(t, 120) + .36*d.wave(t, 240) + .22*d.wave(t, 480)
    coil += .13*d.noise(t, 1190, 3740) * (.6 + .4*d.wave(t, 120))
    x = coil * d.shape(t, [0, .006, .025, .043, .103, .171], [0, .21, .34, .12, .06, 0])
    for at, level in ((.003, .28), (.027, 1.), (.031, .49), (.037, .22), (.054, .089)):
        s = d.ticks(.119)
        core = d.modes(s, [391, 746, 1222, 1943, 3391], .012, .012, .29)
        contacts = d.noise(s, 1000, 8140) * np.exp(-s / .0027)
        d.add(x, .59*core + 1.13*contacts, at, level)
    d.add(x, tap(d.ticks(.15), 185, .026, .54), .027, .58)
    # A brief high partial carries through the glass on the reply.
    d.add(x, d.wave(t, 1943)*np.exp(-t/.035), .028, .19)
    return d.wet(d.band(x, 96, 7490), .009, .086)


def lamp_glass():
    """A single sympathetic tick excites the loose pane in its timber frame."""
    t = d.ticks(.387)
    x = .42*d.noise(t, 842, 7130) * np.exp(-t / .0039)
    x += .32*tap(t, 224, .027, .41)
    # Inharmonic modes of the thin pane. A close pair beats as it dies away.
    for hz, level, decay in ((523, .21, .026), (1092, .23, .042), (1943, .16, .064),
                             (1954, .082, .054), (3181, .17, .021), (5589, .14, .009)):
        x += level * d.wave(t, hz) * np.exp(-t / decay)
    d.add(x, tap(d.ticks(.139), 125, .036, .52), .008, .135)
    return d.wet(d.band(x, 142, 6860), .019, .104)


def step(wet=False, lino=False):
    t = d.ticks(.48)
    x = np.zeros_like(t)
    for delay, strength in [(d.random(.012,.032), 1), (d.random(.108,.181), .67)]:
        s = d.ticks(.28)
        sole = tap(s, d.random(72, 103), .047, .26) + .75*d.noise(s, 61, 263)*np.exp(-s*18)
        sole += d.noise(s, 620, 2470) * np.exp(-s * 15.) * .31
        d.add(x, sole*d.ramp(s,.006,.1), delay, strength)
    x += d.noise(t, 450, 1840) * d.ramp(t,.17,.28) * .15
    if lino:
        # A hard corridor return and short rubber squeak over the uneven tile.
        d.add(x, tap(d.ticks(.23), 178, .061, .46), .023, .59)
        d.add(x, tap(d.ticks(.12), 455, .027, .72), .137, .39)
        squeak = d.ticks(.084)
        f = d.random(588, 971) + 177*d.wave(squeak, 4.41)
        d.add(x, d.wave(squeak, f)*d.ramp(squeak,.018,.052), .21, d.random(.037,.16))
        x = d.wet(x, .028, .215)
    if wet:
        x += .62 * d.noise(t, 1170, 3680) * d.ramp(t, .065, .34) * d.contour(t, 35)
        for _ in range(16):
            s = d.ticks(.045)
            splash = d.wave(s, d.random(270.,1000.) * (1 + s*13)) * np.exp(-s * 140.)
            d.add(x, splash, d.random(.014,.36), d.random(.13,.56))
    return x


def drip():
    x = d.zero(.69)
    t = d.ticks(.32)
    for at, f, scale in [(.032, 474, .94), (.044, 938, .42), (.148, 642, .33)]:
        tone = d.wave(t, f * (1 + 11 * t)) * np.exp(-t * 68)
        d.add(x, tone, at, scale)
    d.add(x, tap(t, 222, .074), .038, .32)
    return d.wet(x, .053, .24)


def creak():
    t = d.ticks(1.46)
    rate = d.contour(t, 7., 8., 41.)
    impulse = np.diff((d.wave(t, rate) > .953).astype(float), prepend=0).clip(0)
    x = d.ring(impulse, 204, .025) + .43 * d.ring(impulse, 632, .02)
    x += .34 * d.ring(impulse, 348, .014) + .23 * d.noise(t, 155, 874)
    x *= d.contour(t, 6., .08, 1.) * d.ramp(t, .22, .48)
    return x


def dtmf(key):
    row, col = divmod("123456789*0#".index(key), 3)
    t = d.ticks(.164)
    x = d.wave(t, [697,770,852,941][row]) + 1.15 * d.wave(t, [1209,1336,1477][col])
    x *= d.ramp(t,.013,.05)
    d.add(x, clack("key"), 0., .94)
    return x


def dial():
    t = d.ticks(1.)
    return d.wave(t, 350.) + d.wave(t, 440.)


def tick():
    out = d.zero(.116)
    d.add(out, tap(d.ticks(.066), 864, .009, .45), .006)
    d.add(out, tap(d.ticks(.074), 648, .015, .49), .026,.46)
    return out


def breaker():
    out = d.zero(.827)
    d.add(out, clack("switch"), .03, .71)
    d.add(out, tap(d.ticks(.411), 77, .09), .078)
    d.add(out, tap(d.ticks(.248), 134, .047), .125, .5)
    d.add(out, clack("click"), .224, .37)
    return d.wet(out,.041,.14)


def reel():
    t = d.ticks(9.75)
    x = d.noise(t, 110, 380)*.4 + d.noise(t, 1080, 2680)*.14
    x += .2*d.wave(t, 152 * d.contour(t, .62, .98, 1.02))
    x += d.ring(d.impact(len(t), 31, 2.), 613, .0023)*.35
    return d.seam(x*(.84 + .16*d.wave(t, .862)))


def beep():
    t = d.ticks(.31)
    return (d.wave(t, 912) + .18*d.wave(t, 1824)) * d.ramp(t,.013,.08)


def static():
    t = d.ticks(.88)
    x = d.noise(t, 288, 3160) + .4 * d.noise(t, 1070, 1620)
    x *= d.contour(t, 39, .16, 1.)
    x += d.impact(len(t), 890, 1.) * 3.
    return d.band(x, 184, 3910) * d.ramp(t,.036,.26)


def clear():
    x = d.zero(.45)
    d.add(x, clack("click"), .013)
    d.add(x, static() * d.ramp(d.ticks(.88), .033, .79), .022, 1.21)
    d.add(x, beep(), .16, .34)
    return x


def disconnect():
    x = d.zero(1.34)
    t = d.ticks(.28)
    tone = (d.wave(t, 480) + d.wave(t, 620)) * d.ramp(t, .012, .044)
    for at in [.068, .56, 1.04]:
        d.add(x, tone, at, .61)
    d.add(x, clack("hangup"), 0., .86)
    return x


def breath():
    x = d.zero(3.8)
    for at, dur, level in [(.04,1.03,.46),(1.37,2.17,1.)]:
        t = d.ticks(dur)
        pharynx = d.noise(t, 335, 638) + .42*d.noise(t, 1200, 1750) + .18*d.noise(t, 2670, 4430)
        hiss = d.noise(t, 160, 3100) * .53
        glottis = d.wave(t, d.contour(t, 12, 103, 116)) * d.contour(t, 14)
        envelope = d.ramp(t, dur*.33, dur*.46) * d.contour(t, 15, .63, 1.)
        d.add(x, (pharynx + hiss + .22*glottis) * envelope, at, level)
    return x


def buzz():
    t = d.ticks(1.03)
    x = d.wave(t, 120) + .7*d.wave(t, 240) + .46*d.wave(t, 480) + .32*d.wave(t, 960)
    x += d.noise(t, 170, 2140) * .62 + d.impact(len(t), 460, 2.) * 3.
    return d.band(x * d.contour(t, 28) ** 1.8, 90, 3930) * d.ramp(t, .024, .25)


def downspout():
    out = d.zero(1.62)
    for at, level in [(.022, 1.), (.096, .47), (.213, .28)]:
        t = d.ticks(1.24)
        pipe = d.modes(t, [98, 145, 180, 271, 482, 771, 1064], .195, .012)
        pipe += d.noise(t, 164, 1188) * .49 * np.exp(-t*12)
        d.add(out, pipe, at, level)
    return d.wet(out, .038, .19)


LOOPS = {"reel": reel, "roof": rain, "pane": pane, "wind": wind, "fan": fan, "hum": hum,
         "transformer": transformer, "line": current, "undertow": overtone}
EFFECTS = {"tick": tick, "breaker": breaker, "red": red, "beige": beige, "knock": knock, "drawer": drawer, "paper": paper,
           "drip": drip, "creak": creak, "dial": dial, "beep": beep, "static": static,
           "clear": clear, "disconnect": disconnect, "breath": breath, "buzz": buzz,
           "siren": distant_siren, "downspout": downspout, "radio_knob": radio_knob}
EFFECTS.update({f"strike_{i}": (lambda i=i: door_contact(i)) for i in range(1,4)})
EFFECTS.update({f"reply_{i}": (lambda i=i: door_contact(i, True)) for i in range(1,4)})
EFFECTS.update({"teletype": teletype, "cruiser": cruiser})
EFFECTS.update({"lamp_relay": lamp_relay, "lamp_glass": lamp_glass})
EFFECTS.update({"punch": punch, "slip": slip, "snip": snip})
EFFECTS.update({"sit": lambda: equipment.loaded_chair(chair()),
                "rise": lambda: equipment.loaded_chair(chair(True)), "page_down": page_down,
                "turn": lambda: chair(True, empty=True)})
EFFECTS.update({"lamp": equipment.lamp, "spindle": equipment.spindle, "cassette": equipment.cassette,
                "cassette_stop": equipment.cassette_stop,
                "rewind": lambda: equipment.cassette(True), "pickup": lambda: equipment.handset(True),
                "hangup": lambda: equipment.handset(False)})
EFFECTS.update({f"graphite_{i}": (lambda i=i: graphite(i)) for i in range(1,4)})
EFFECTS.update({f"wax_{i}": equipment.wax_mark for i in range(1,4)})
EFFECTS["bus_pin"] = equipment.bus_pin
FOLEY_LEVELS = {"rise": -23.5, "sit": -23.5, "turn": -29., "page_down": -24.5,
               "lamp": -24.5, "spindle": -24.5, "cassette": -23.1, "rewind": -24., "cassette_stop": -24.2,
               "pickup": -22.2, "hangup": -22.5,
               "wax_1": -25.8, "wax_2": -26.2, "wax_3": -25.5, "bus_pin": -23.4,
               "ceiling": -23., "bleed": -23.5, "bearing": -24.8,
               "graphite_1": -27.3, "graphite_2": -30.2, "graphite_3": -29.1}
EFFECTS.update({"file_open": lambda: filing_cabinet(False), "file_shut": lambda: filing_cabinet(True)})
EFFECTS.update({k: (lambda k=k: clack(k)) for k in ("switch","key","click","locked","dial_key","radio_preset")})
EFFECTS.update({f"dial_{i}": (lambda i=i: dtmf(str(i))) for i in range(10)})
EFFECTS.update({f"step{i}": step for i in range(4)})
EFFECTS.update({f"lino{i}": (lambda: step(lino=True)) for i in range(4)})
EFFECTS.update({f"wet_step{i}": equipment.wet_step for i in range(3)})
EFFECTS.update({"ceiling": equipment.ceiling, "bleed": equipment.bleed, "bearing": equipment.bearing})
EFFECTS.update({f"thunder{i}": thunder for i in range(3)})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("only", nargs="*")
    opts = parser.parse_args()
    levels = {"slip": -26.5, "snip": -22.5, "lamp_relay": -23.5, "lamp_glass": -29.,
              "teletype": -26., "cruiser": -24.5}
    for key, build in {**LOOPS, **EFFECTS}.items():
        if opts.only and key not in opts.only:
            continue
        d.seed(key)
        rms = levels.get(key, -19 if key in LOOPS else -21)
        if key in FOLEY_LEVELS:
            audio = d.master(build(), FOLEY_LEVELS[key], peak=-5.)
        elif key.startswith(("strike_", "reply_")):
            # Match the active part of the old three-beat knock, excluding the gaps.
            rms = -15.7 if key.startswith("strike_") else -16.6
            audio = d.master(build(), rms, peak=-4.)
        else:
            audio = d.master(build(), rms, loop=key in LOOPS or key == "dial")
        d.write(d.RES / "field" / f"{key}.ogg", audio)
        print(f"{key:15s} {len(audio)/d.SR:.2f}s  {np.std(audio):.3f}", flush=True)
