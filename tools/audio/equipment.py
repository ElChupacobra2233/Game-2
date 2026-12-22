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


def dial_key():
    """Plastic cap, leaf switch and spring return at the end of the 88 ms hold."""
    t = d.ticks(.164)
    shell = [228, 414, 903, 1572]
    contact = [773, 1671, 2936, 5301]
    # A fingertip meets the cap, then the foot bottoms on the chassis.
    x = d.noise(t, 527, 2803) * np.exp(-t/.011) * .081
    hit(x, .002, .28, [552, 1073, 2355], .006, .69)
    hit(x, .010, .67, contact, .005, .92)
    hit(x, .014, .83, shell, .016, .56)
    hit(x, .018, .19, contact, .005, .6)
    hit(x, .021, .24, [146, 304, 529], .027, .2)
    # Much quieter upward tick, with the travel stopped against the top plate.
    hit(x, .089, .18, contact, .005, .58)
    hit(x, .096, .36, [494, 981, 2234, 3368], .011, .73)
    hit(x, .103, .094, shell, .014, .41)
    return d.wet(d.band(x, 90, 7190), .008, .077)


def squelch(variant):
    """A VHF receiver opens briefly as the carrier changes, then gates shut."""
    # Let the faceplate detent speak first. Each channel change has a
    # slightly different lock time, RF hiss and bit of oscillator bleed.
    stop = [.112, .151, .188][variant]
    t = d.ticks(stop + .061)
    gate = d.shape(t, [0., .023, .043, .079, stop-.017, stop, stop+.014],
                   [0., 0., .63, 1., .69, .97, 0.])
    hiss = d.noise(t, 385, 3280) + .34*d.noise(t, 1461, 2660)
    x = gate * hiss * d.contour(t, 89, .44, 1.)
    birdie = d.shape(t, [0., .031, .064, .148], [2100, 2010, d.random(667, 1275), 316])
    x += .15*d.wave(t, birdie) * gate * np.exp(-t/.085)
    hit(x, stop+.002, .55, [273, 612, 1302], .008, .51)
    return d.band(x, 206, 3670)


def cassette(rewind=False):
    """The play lever catches at 35 ms. A second spring settles at 78 ms."""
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


def cassette_stop():
    """The stop key trips a spring. The moving play lever meets its upper stop."""
    t = d.ticks(.271)
    body = [245, 504, 991, 1918]
    x = d.noise(t, 364, 1850)*d.ramp(t, .003, .204)*.037
    wheel = d.wave(t, d.shape(t, [0., .018, .097, .145], [408., 411., 171., 75.]))
    x += .043*wheel*d.ramp(t, .008, .15)*np.exp(-t*23)
    hit(x, .003, .47, body, .012, .66)
    hit(x, .023, .37, [278, 919, 1677], .008, .58)
    for at, level in ((.041,.14), (.049,.16), (.061,.20), (.072,.14)):
        hit(x, at, level, [827, 1638, 3276], .0054, .45)
    hit(x, .078, .94, body, .017, .88)
    hit(x, .079, .52, [135, 256, 343], .026, .31)
    hit(x, .095, .25, [269, 818, 1442], .009, .53)
    hit(x, .141, .092, [167, 263, 458], .018, .37)
    return d.wet(d.band(x, 80, 6420), .010, .097)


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


def ceiling():
    """A loaded joist shifts against a nail. The ceiling channel moves last."""
    t = d.ticks(2.72)
    load = d.shape(t, [0., .078, .301, .511, .702, .922, 1.073, 1.262, 1.572, 1.763, 2.19, 2.72],
                   [0., .13, .62, .42, .34, .09, .44, .94, .61, .34, .07, 0.])
    x = .159*d.noise(t, 54, 126)*load + .067*d.noise(t, 114, 336)*load
    # Surface friction holds and releases in bursts as the wood bends.
    speed = d.shape(t, [0., .231, .36, .473, .678, .744, .937, 1.113, 1.24, 1.33, 1.56, 1.711, 1.87, 2.08],
                    [17., 34., 51., 42., 23., 16., 4., 46., 89., 93., 54., 31., 17., 8.])
    slip = d.wave(t, speed*d.contour(t, 62., .68, 1.33))
    shifts = np.maximum(0., np.diff((slip > .73).astype(float), prepend=0.))
    shifts *= d.contour(t, 63., .23, 1.16)*load
    snap = d.ring(shifts, 123., .028)+.81*d.ring(shifts, 181., .023)
    snap += .54*d.ring(shifts, 266., .016)+.46*d.ring(shifts, 361., .021)
    snap += .23*d.ring(shifts, 533., .011)+.18*d.ring(shifts, 821., .008)
    grain = d.noise(t, 471, 1844)*.56 + .62*d.noise(t, 241, 666)
    x += d.norm(snap)*.08829 + .071*grain*load*d.contour(t, 36., .03, .81)
    # The nail squeaks first at its head, then where the shaft bites into the beam.
    for at, duration, pitches, level in ((.286, .494, [297, 416, 368, 268, 306], .082),
                                       (1.16, .68, [229, 336, 246, 277, 309], .101),
                                       (1.743, .42, [216, 203, 293, 318, 219], .059)):
        u = d.ticks(duration)
        hz = d.shape(u, np.linspace(0., duration, len(pitches)), pitches)
        hz *= d.contour(u, 77., .91, 1.13)
        squeak = d.wave(u, hz)+.26*d.wave(u, hz*1.973)+.18*d.wave(u, hz*3.067)
        gate = d.contour(u, 23., .12, 1.19)*d.contour(u, 87., .21, 1.12)
        d.add(x, squeak*gate*d.ramp(u, .053, .156), at, level)
    for at, level, decay in ((.132, .21, .032), (.207, .48, .061), (.267, .133, .024),
                             (.511, .163, .021), (.989, .187, .022), (1.112, .34, .042),
                             (1.181, .17, .028), (1.322, .51, .061), (1.503, .19, .024),
                             (1.721, .15, .041), (2.184, .098, .028)):
        hit(x, at, level, [86, 134, 211, 324], decay, .061)
    hit(x, 2.256, .031, [483, 874, 1418], .032, .31)
    return d.wet(d.band(x, 49, 2470), .023, .173)


def bleed():
    """The base set catches an indistinct carrier. There is no spoken message."""
    t = d.ticks(1.733)
    fade = d.shape(t,[0.,.033,.072,.106,.215,.26,.45,.516,.71,.84,1.07,1.18,1.37,1.43,1.733],
                   [0.,.09,.61,.31,.49,.18,.35,.22,.42,.065,.16,.37,.23,.61,0.])
    leak = d.noise(t, 482, 2833)*.61 + d.noise(t, 996, 1541)*.36
    leak += d.noise(t, 2650, 3824)*.18
    leak += .19*d.wave(t, 120) + .17*d.wave(t, 240)
    leak *= d.contour(t, 39., .31, 1.)
    fringe = d.wave(t, d.contour(t, 4., 929, 1250))*d.contour(t, 15, .01, .14)
    x = (leak+fringe)*fade
    hit(x, .066, .087, [254, 314, 976], .012, .55)
    hit(x, 1.469, .169, [187, 312, 621], .026, .58)
    return d.band(d.wet(x, .009, .13), 237, 3260)


def bearing():
    """The fan bushing chatters on one end of its sweep."""
    t = d.ticks(1.62)
    arc = d.shape(t,[0.,.13,.29,.48,.66,.97,1.10,1.286,1.43,1.62],
                  [0.,.17,.22,.8,.36,.16,.58,.31,.12,0.])
    drag = d.noise(t, 146, 502) + .36*d.noise(t, 411, 1081)
    crossings = np.diff((d.wave(t, 42.*d.contour(t, 4,.97,1.028))>.88).astype(float), prepend=0.).clip(0.)
    lash = d.ring(crossings, 374, .0087) + .49*d.ring(crossings, 791, .0049)
    squeal = d.wave(t, d.contour(t, 11., 561, 623))*d.contour(t, 65., .025, .19)
    x = (.14*drag + .36*lash + squeal)*arc
    hit(x, .497, .14, [232, 716, 1008], .025, .23)
    hit(x, 1.121, .079, [232, 737, 1004], .021, .23)
    return d.wet(d.band(x, 96, 2539), .014, .116)


def wet_step():
    """A hard heel and the front of a boot in a flooded corridor."""
    x = d.zero(.48)
    heel = d.random(.011, .021)
    toe = d.random(.124, .187)
    for at, strength, center in [(heel, 1., 94.), (toe, d.random(.54, .78), 133.)]:
        # Low heel pressure and shorter front tread on the hard floor.
        t = d.ticks(.19)
        heel_boost = d.random(.96, 1.13)
        weight = d.wave(t, center*heel_boost*(1+.52*np.exp(-95*t))) * np.exp(-t*29)
        weight += .63*d.noise(t, 57, 244)*np.exp(-t*23) + .27*d.noise(t, 171, 453)*np.exp(-t*31)
        hit(x, at, .33*strength, [center, 317, 719], .036, .44)
        d.add(x, weight*d.ramp(t, .0035, .041), at, strength*1.09)
        # Water leaves both sides of the sole in two short, broken sheets.
        for delta, level in [(-.007, .75), (.013, 1.), (d.random(.038, .060), .67)]:
            t = d.ticks(.15)
            slap = .42*d.noise(t, 426, 2078) + .28*d.noise(t, 1350, 5610)
            slap += .23*d.noise(t, 170, 512)
            slap *= d.contour(t, d.random(55, 106), .1, 1.) * np.exp(-t*d.random(19, 41))
            d.add(x, slap*d.ramp(t, .002, .055), at+delta, strength*level*.55)
        # Minnaert resonance for bubbles released as the water moves back.
        t = d.ticks(.052)
        for _ in range(112):
            radius = d.random(.62, 4.66)  # mm
            base = 3260/radius
            start = at+d.random(.019, .219)**1.32
            chirp = d.wave(t, base*(1+d.random(1.5, 14.)*t))
            pop = chirp*np.exp(-t*d.random(90, 211))*d.ramp(t, .0006, .015)
            d.add(x, pop, start, 2.1*d.random(.018, .122)*strength*(.41+radius/5))
    # The last edge unsticks before water drips off the tread.
    peel = d.random(.264, .319)
    t = d.ticks(.104)
    pull = d.wave(t, 248*(1+.69*(1-np.exp(-t*61))))*np.exp(-t*67)
    pull += .66*d.noise(t, 486, 1341)*np.exp(-t*47) + .26*d.noise(t, 1370, 4437)*np.exp(-t*32)
    d.add(x, pull*d.ramp(t, .003, .054), peel, .19)
    for at in [peel+d.random(.013, .028), d.random(.363, .401), d.random(.396, .444)]:
        drop = d.wave(t, d.random(535, 1388)*(1+8*t))*np.exp(-t*d.random(66, 123))
        d.add(x, drop*d.ramp(t, .0008, .019), at, d.random(.044, .12))
    return d.wet(d.band(x, 49, 6630), .017, .143)


def wax_mark():
    """A grease pencil describes one soft ellipse on the folded survey."""
    t = d.ticks(.50)
    # A 75 mm circle drawn slightly past its start. The grain runs across
    # the desk, so the point is louder when it cuts across those fibres.
    theta = (2*np.pi/.456)*t + d.random(.04, .22)
    east, south = 1.08*np.sin(theta), .88*np.cos(theta)
    load = d.shape(t, [0.,.024,.073,.16,.228,.274,.332,.39,.428,.467,.50],
                   [.04,.41,.80,.63,.38,.64,.76,.48,.34,.94,0.])
    approach = d.ramp(t, .051, .036)
    speed = np.hypot(east, south)*approach*d.contour(t, 23., .84, 1.08)
    # Sample a strand of laid paper in distance rather than in time.
    fibres = d.rng.standard_normal(2*len(t))
    travel = np.cumsum(.049+.71*speed)
    rough = np.interp(travel, np.arange(len(fibres)), fibres)
    cut = d.norm(d.band(rough, 1340, 6550))*(.13+.30*south**2)
    rub = d.norm(d.band(rough, 354, 1494))*(.31+.26*east**2)
    x = (cut + rub)*load*d.contour(t, 233., .47, 1.13)
    # Pressure flexes the paper wrapper. Little grains of wax stick and
    # slip free on the return, where the fresh line crosses the first one.
    tension = 685 + 186*load + 104*speed
    fleck = d.impact(len(t), 1933., 2.28)
    grain = d.ring(fleck, 1371, .00135) + .59*d.ring(fleck, 2697, .00097)
    x += d.norm(grain)*load*.22
    body = d.ring(fleck, 410, .0062) + .60*d.ring(fleck, 705, .0051)
    friction = .66*d.norm(body) + .55*d.noise(t, 357, 1244)
    x += .56*friction*load*d.contour(t, 123., .12, .86)
    skips = d.wave(t, d.contour(t, 29., 65, 144))
    scratch = d.ring(np.diff((skips>.46).astype(float), prepend=0.).clip(0.), 1168, .0013)
    x += d.norm(scratch)*d.contour(t, 38., .0,.53)*load
    squeak = d.wave(t, (742+473*east**2)*d.contour(t, 67., .95, 1.03))
    x += .18*squeak*load*d.contour(t, 87., .037,.77)
    # Drag is greatest just past the turn of the wrist.
    roll = .22 + .69*np.sin(theta+.48)**2
    x *= roll*d.contour(t, 46., .59, 1.04)
    x += .13*d.wave(t, tension*d.contour(t, 81., .89, 1.13))*load*d.contour(t, 110., .03, .93)
    edge = d.shape(t, [.398,.438,.456,.465,.487,.499], [0.,0.,.58,1.,.36,0.])
    x += edge*(.16*d.noise(t, 921, 4216)+.17*d.noise(t, 289, 948))*d.contour(t, 82., .33, 1.1)
    hit(x, .004, .65, [198, 342, 956, 1502], .0096, .42)
    hit(x, .451, .155, [307, 703, 1116], .012, .25)
    return d.wet(d.band(x, 162, 7820), .008, .075)


def wax_line():
    """The same pencil pulled along a line of writing, with the board under the page.

    It has no beginning and no end. The hand gives it both, and its pace."""
    t = d.ticks(2.45)
    fibres = d.rng.standard_normal(2*len(t))
    pace = d.contour(t, 9., .87, 1.12)
    rough = np.interp(np.cumsum(.78*pace), np.arange(len(fibres)), fibres)
    load = d.contour(t, 17., .63, 1.)
    x = d.norm(d.band(rough, 1340, 6550))*.27 + d.norm(d.band(rough, 354, 1494))*.50
    x *= load*d.contour(t, 211., .47, 1.13)
    # Wax lets go of the tooth of the paper grain by grain.
    fleck = d.impact(len(t), 1933., 2.28)
    grain = d.ring(fleck, 1371, .00135) + .59*d.ring(fleck, 2697, .00097)
    x += d.norm(grain)*load*.23
    body = d.ring(fleck, 410, .0062) + .60*d.ring(fleck, 705, .0051) + .74*d.ring(fleck, 188, .015)
    x += .58*(.66*d.norm(body) + .55*d.noise(t, 357, 1244))*load*d.contour(t, 123., .12, .86)
    skips = d.wave(t, d.contour(t, 29., 65, 144))
    scratch = d.ring(np.diff((skips>.46).astype(float), prepend=0.).clip(0.), 1168, .0013)
    x += d.norm(scratch)*d.contour(t, 38., .0, .53)*load
    return d.seam(d.band(x, 142, 7820), .35)


def bus_pin():
    """Rubber wheels land on paper. The loose axle taps a cast zinc body."""
    t = d.ticks(.272)
    x = d.zero(.272)
    # Front and back wheels take the weight slightly out of phase.
    for at, level in ((.002,.74), (.008,.28), (.019,1.), (.03,.27)):
        hit(x, at, level, [127, 231, 393, 610], .018, .22)
        hit(x, at+.001, .39*level, [465, 1186, 2372, 3827], .0088, .61)
    # The survey shifts half a millimetre on the oak.
    paper = d.noise(t, 242, 959) + .66*d.noise(t, 1791, 5625)
    contact = d.shape(t, [0.,.019,.041,.064,.122,.146,.28], [0.,.1,.63,.51,.78,0.,0.])
    x += .205*paper*contact*d.contour(t, 67., .28, .97)
    # Rims hit the bosses twice. The thin roof holds a faint metallic edge.
    for at, level in ((.022,.77), (.069,.51), (.089,.31), (.127,.17), (.165,.091)):
        hit(x, at, level, [910, 1602, 3107, 4986, 7120], .0068, .73)
        hit(x, at+.0008, .38*level, [877, 1722, 2124], .034, .15)
    return d.wet(d.band(x, 81, 8430), .0086, .09)


def single_ring():
    """The day set rung once, by somebody and not by the exchange. The pairs gather
    speed, run down, and the last stroke only reaches the lower gong."""
    t = d.ticks(2.86)
    bells, base = np.zeros_like(t), np.zeros_like(t)
    cup_t, hit_t = d.ticks(.86), d.ticks(.092)
    gaps = [.090, .079, .069, .061, .056, .053] + [.051]*11
    gaps += [.053, .057, .063, .072, .084, .101, .125, .158, .203, .0]
    at = .028
    for i, gap in enumerate(gaps):
        left = len(gaps)-1-i
        level = min(1., .52+.12*i)*min(1., .30+.095*left)
        for high in (0, 1):
            if high and not left:
                break
            when = at + high*.49*gap + d.random(-.0006, .0006)
            energy = level*d.random(.84, 1.)*(.88 if high else 1.)
            # Nothing stops the rim any more once the clapper slows down.
            decay = (.091 if gap and gap<.06 else .148)*[1., .87][high]
            d.add(bells, _cup(cup_t, [914, 1136][high], decay, high), when, energy)
            d.add(bells, _striker(hit_t, high), when-.0006, .74*energy)
            latch = d.modes(hit_t, [142,303,419,679], .013, .031)*d.ramp(hit_t, .0024, .035)
            d.add(base, latch, when+.0049, .46*energy)
        at += gap
    crank = d.shape(t, [0., .3, 1.05, at, at+.05], [.4, 1., 1., .12, 0.])
    base += (d.wave(t, 100.) + .71*d.wave(t, 200.) + .37*d.noise(t, 78, 477))*.034*crank
    bells = .48*bells + .52*d.band(bells, 220, 4210)
    return d.wet(bells+.78*base, .016, .15)


def _cup(t, base, decay, high):
    # Two very close flexural modes beat against one another as the rim
    # vibrates. A stamped shoulder carries the brighter, shorter contacts.
    haze = d.random(-.3,.3)
    x = np.zeros_like(t)
    groups = [(1., .48,1.00,1.), (1.0116,.36,.87,1.), (1.755,.30,.60,1.26),
              (2.254,.35,.47,1.34), (2.273,.24,.43,1.17), (3.418,.33,.25,2.33),
              (3.835,.31,.226,1.88), (4.347,.32,.134,2.24), (5.638,.23,.111,1.98), (7.388,.13,.07,2.19)]
    bend = 1 + .011*np.exp(-t*227)
    for harmonic, level, life, edge in groups:
        freq = harmonic*base
        freq *= (1.0+high*.00033*harmonic)
        brightness = 1 + haze*(edge-1)
        mode = d.wave(t, freq*bend, d.random(-.13,.13))*np.exp(-t/(life*decay*d.random(.93,1.07)))
        x += mode*level*brightness
    return x * d.ramp(t,.00044,.048)


def _striker(t, high):
    # Nylon-faced steel throws a sharp edge on the outward stroke before
    # the sprung arm settles into the coil.
    clack = d.noise(t,1200,8050)*np.exp(-t*642)
    clack += .71*d.noise(t,294,2360)*np.exp(-t*280)
    clack += .57*d.modes(t, [221,437,654,1061], .019,.008)
    clack += .28*d.noise(t,147,483)*np.exp(-t*91)
    if high:
        clack += .61*d.modes(t,[271,381,739,1574],.009,.01)
    return clack*d.ramp(t,.00016,.007)


def telephone(red):
    """Nine pairs on the red set. Twenty-five faster pairs on the beige set."""
    t = d.ticks(2.43 if red else 1.95)
    bells = np.zeros_like(t)
    base = np.zeros_like(t)
    cup_t = d.ticks(1.15 if red else .54)
    hit_t = d.ticks(.092)
    period = .112 if red else .051
    count = 9 if red else 25
    for i in range(count):
        at = (.18 if red else .028) + period*i + d.random(-.00074,.00074)
        level = 1-.19*(i%3==2) if red else .98-.16*(i%5==4)
        for high in (0,1):
            hz = [702,851][high] if red else [914,1136][high]
            when = at + high*((.049 if red else .025)+d.random(-.00059,.00059))
            energy = level*d.random(.86,1.)*(.86 if high and red else 1.)
            decay = (.202 if red else .091)*[1.,.87][high]
            bell = _cup(cup_t, hz*(1-i*.003 if red else 1.), decay, high)
            energy *= d.random(.76,1.04)
            if i == 0:
                energy *= .84
            if high and i == count-1:
                energy *= .81
            if red:
                # The descending note sits under two much steadier gongs.
                lower = d.wave(cup_t, (634-6.3*i)*[1.,1.211][high])
                bell += .39*lower*np.exp(-cup_t/.11)*d.ramp(cup_t,.008,.027)
            d.add(bells,bell,when,energy)
            d.add(bells,_striker(hit_t,high),when-.0006,.78*energy)
            # A return impact at the foot of the bridge, transmitted to the desk.
            latch = d.modes(hit_t,[142,303,419,679],.013,.031)*d.ramp(hit_t,.0024,.035)
            d.add(base,latch,when+.0049,.48*energy)
            d.add(base,latch,when+.014,-.14*energy)
    rising = d.ramp(t,.031,1.34 if red else .75)
    coil = d.wave(t,100.) + .71*d.wave(t,200.) + .2*d.wave(t,300.) + .37*d.noise(t,78,477)
    base += coil*.036*rising
    aw = d.ticks(.108)
    start = .161 if red else .003
    stop = 1.137 if red else 1.289
    for at in (start,stop):
        spring = d.modes(aw,[137,241,477,814,2660],.025,.002)*d.ramp(aw,.0004,.043)
        spring += .29*d.noise(aw,1216,4200)*np.exp(-aw*118)
        d.add(base,spring,at,.38)
    base *= .78
    bells = .48*bells + .52*d.band(bells,220,4210)
    # Two fainter releases of the clapper after the last full pair.
    for delay in (.017,.05):
        d.add(base,_striker(hit_t,0),stop+delay,.31 if delay < .02 else .13)
    if red:
        lead = d.ticks(.18)
        d.add(bells,_cup(lead,712,.057,0)[::-1],0,.60)
        base += .113*d.wave(t,334-22*t)*d.ramp(t,.63,1.5)
    return d.wet(bells+base,.022 if red else .016,.15)
