"""Original room acoustics for the storm, the leaky ceiling and the road beyond."""
from __future__ import annotations

import numpy as np
from scipy import signal

import dsp as d


def shower(t, rate, glass=True, heavy=False):
    """A slant of droplets striking a section of the building."""
    # Spread impacts across differently loaded places on the same material.
    out = np.zeros_like(t)
    kinds = 13 if heavy else 9
    for _ in range(kinds):
        seconds = .12 if heavy else .056
        u = d.ticks(seconds)
        size = d.random(.84, 1.23)
        radius = size*(2.65 if heavy else 1.18)
        strike = d.noise(u, 470, 6010 if glass else 3310)
        contact = strike*np.exp(-u/(.0018*radius))
        # The large circular mode of the panel persists under wet contact.
        flex = [347, 542, 815, 1119, 1726, 2907] if glass else [134, 204, 321, 556, 811]
        damping = (.013 if heavy else .008)*size
        plate = d.modes(u, np.array(flex)*d.random(.95, 1.06), damping, .007)
        contact += plate*(.33 if glass else .81)
        contact += .24*d.noise(u, 207, 1622)*np.exp(-u/damping)
        # Small trapped air pockets give a few drops a liquid, climbing tail.
        if glass:
            f = 3260/(radius*d.random(.77, 1.56))
            bubble = d.wave(u, f*(1.+u*d.random(4., 21.)))*np.exp(-u/(d.random(.0025, .009)*size))
            d.add(contact, bubble, d.random(.0018, .0075), d.random(.89, 1.31))
        contact *= d.ramp(u, .00071, .015)
        grains = d.impact(len(t), rate/kinds, 1.82 if heavy else 1.39)
        # The splash breaks into smaller hits on its way down the pane.
        if glass:
            d.add(grains, grains.copy(), d.random(.012, .022), d.random(.072, .23))
        out += signal.oaconvolve(grains, contact)[:len(out)]
    return d.norm(out)


def glass(side=False):
    """A solid sheet of rain, separate impacts and a trickle along the putty."""
    t = d.ticks(19.75 if side else 16.75)
    flow = d.contour(t, .36, .41, 1.12)*d.contour(t, 1.21, .73, 1.03)
    sheet = d.noise(t, 284, 1711)*.76 + .49*d.noise(t, 1020, 4891)
    sheet += .13*d.noise(t, 3233, 7391)
    light = shower(t, 1330 if side else 1740)
    big = shower(t, 54 if side else 68, heavy=True)
    high = shower(t, 18 if side else 23, heavy=True)
    # Some drops join, carrying air from the edge of the pane into the sill.
    dribble = np.zeros_like(t)
    for _ in range(39 if side else 49):
        u = d.ticks(d.random(.19, .71))
        at = d.random(0., t[-1])
        thread = d.noise(u, 421, 2205) + .17*d.noise(u, 1680, 4155)
        thread *= d.contour(u, 47., .1, 1.) * d.ramp(u, .079, .216)
        d.add(dribble, thread, at, d.random(.18, .68))
        drop = d.ticks(.039)
        for _ in range(d.rng.integers(5, 17)):
            when = d.random(.015, u[-1])
            speed = d.random(5., 13.)
            freq = d.random(807, 1983)/(1.+when)*d.random(.86, 1.21)
            sound = d.wave(drop, freq*(1.+speed*drop))*np.exp(-drop/d.random(.0021, .0065))
            d.add(dribble, sound*d.ramp(drop, .00037, .024), at+when, d.random(.28, 1.11))
    dribble = d.norm(dribble)
    # Avoid isolated hard hits jumping out over a quiet caller.
    high = np.tanh(high*.22)*4.55
    depth = d.contour(t, 1.73, .14, 1.)*d.contour(t, 3.9, .3, 1.)
    swell = light*d.contour(t, 2.7, .52, 1.07)
    rolls = big*d.contour(t, 2.19, .36, 1.19)
    gust = d.noise(t, 137, 569)*d.contour(t, .88, .38, 1.19)
    rolls = np.tanh(rolls*.27)/.27
    light_wash = .43*gust+.32*sheet+.21*swell
    # Some droplets follow the putty around the frame and into the sill.
    drops = np.zeros_like(t)
    for _ in range(14 if side else 17):
        u = d.ticks(.049)
        at = d.random(0., t[-1])
        velocity = d.random(.66, 1.23)
        for j in range(d.rng.integers(3, 10)):
            size = d.random(.91, 1.18)
            hz = (d.random(431, 921)+j*41.)*velocity*size
            bubble = d.wave(u, hz*(1.+u*17.))*np.exp(-u/.0056)
            hit = d.noise(u, 500, 2100)*np.exp(-u/.0017)
            d.add(drops, (bubble+.41*hit)*d.ramp(u, .0005, .012), at, d.random(.41, 1.19))
            at += d.random(.017, .087)
    drops = d.norm(drops)
    x = light_wash + .139*rolls + .14*high*depth + .196*dribble + .061*drops
    return d.seam(d.band(x, 160, 3360 if side else 4260)*flow**.5772)


def roof():
    """Rain moves between two slopes over the same timber frame."""
    t = d.ticks(29.75)
    front = d.contour(t, .21, .39, 1.16)*d.contour(t, .79, .8, 1.)
    foundation = .69*d.noise(t, 44, 316) + .22*d.noise(t, 323, 971)
    sway = d.contour(t, .31, .1, .84)
    stereo = []
    for side in (0, 1):
        noise = d.noise(t, 132, 994) + .34*d.noise(t, 710, 2910)
        battens = shower(t, 112., False, True)
        tiles = shower(t, 1193., False, False)
        drip = shower(t, 35., False, True)
        pressure = d.contour(t, .91, .46, 1.18)
        slope = .62+.45*(sway if side else 1.-sway)
        beams = .44*battens*d.contour(t, 1.4, .26, 1.31)
        light = tiles*pressure*d.contour(t, 4.55, .63, 1.23)
        rolls = .31*np.tanh(drip*.23)*4.35*d.contour(t, .8, .12, 1.14)
        x = .51*foundation + .35*noise + slope*(.85*beams+.281*light+.54*rolls)
        stereo.append(d.seam(d.band(x, 53, 3640)*front**.77))
    return np.column_stack(stereo)


def leak():
    """One drop and the five smaller splashes visible above the water."""
    x = d.zero(.61)
    t = d.ticks(.197)
    size = d.random(.77, 1.21)
    attack = d.noise(t, 346, 3780)*np.exp(-t/(.0024*size))
    attack += .73*d.noise(t, 276, 1120)*np.exp(-t/(.0068*size))
    d.add(x, attack, .0021, .44)
    # The bottom of the splash traps a small bubble. Its resonance rises as
    # water closes over it. Heavy drops excite the wall of the iron pail.
    radius = d.random(3.1, 6.42)
    bubble = d.wave(t, 3260./radius*(1.+t*d.random(5.6, 13.1)))
    bubble *= np.exp(-t/(.011*size))*d.ramp(t, .00048, .08)
    d.add(x, bubble, d.random(.0038, .0096), d.random(.87, 1.73))
    wall = d.modes(t, [217, 364, 782, 1382], d.random(.021, .038), .021)
    d.add(x, wall, .0069, d.random(.054, .133))
    d.add(x, wall, .043, d.random(.021, .081))
    # Match the ballistic return of the five spray meshes in station.gd.
    for i in range(5):
        when = 2.*(.58+.117*i)/9.81
        u = d.ticks(.038)
        air = d.wave(u, d.random(1110., 2976.)*(1.+u*d.random(2., 11.)))
        contact = air*np.exp(-u/.0042)+.66*d.noise(u, 790, 4430)*np.exp(-u/.0038)
        d.add(x, contact*d.ramp(u, .00032, .011), when, d.random(.063, .29))
    return d.wet(d.band(x, 132, 4280), .021, .27)


def transformer():
    """Mains hum and a loose lamination behind a sheet-metal cover."""
    t = d.ticks(15.75)
    load = d.contour(t, .38, .41, 1.09)
    cycles = 60.+d.contour(t, .29, -.021, .019)
    x = .48*d.wave(t, cycles)+.74*d.wave(t, 2*cycles)
    x += .36*d.wave(t, 3*cycles, .21)+.22*d.wave(t, 4*cycles, 1.74)
    x += .133*d.wave(t, 6*cycles, .97)+.042*d.wave(t, 8*cycles, 1.66)
    # As the core loads, a loose leaf chatters briefly twice per AC cycle.
    contact = np.maximum(d.wave(t, 2*cycles), 0.)**11
    chatter = d.noise(t, 601, 1687)*.73 + .42*d.noise(t, 1772, 2810)
    chatter *= contact*d.contour(t, 13., .19, 1.19)*load**3
    frame = d.ring(contact, 313, .011)+.55*d.ring(contact, 643, .0071)
    x += .243*chatter+.096*d.norm(frame)*load
    x += .34*d.noise(t, 71, 184) + .112*d.noise(t, 210, 734)
    x += d.noise(t, 41, 89)*.44
    return d.seam(d.band(x*(.57+.49*load), 47, 2810))


def distant_siren():
    """Slow emergency wail refracted over blocks of wet road."""
    t = d.ticks(13.)
    # The car clears one block and turns away on the second rise.
    x = (t-5.41)*19.7
    path = np.hypot(x, 69.)
    delay = (path-69.)/343.
    heard = t-delay
    f = d.shape(t, [0., .91, 1.46, 2.32, 3.28, 4.13, 5.21, 5.96, 6.69, 7.51, 8.49, 9.81, 11.73, 13.],
               [624, 527, 538, 839, 1096, 1011, 739, 543, 557, 824, 1031, 839, 529, 621])
    f *= d.contour(t, 4.16, .995, 1.004)
    horn = d.wave(t, f)+.23*d.wave(t, 2.*f)+.084*d.wave(t, 3.*f)
    horn += d.noise(t, 497, 1043)*.023
    # A damp facade briefly catches a second path from the vehicle.
    reflections = np.zeros_like(t)
    for distance, level, offset in [(112., .22, 17.4), (136., -.16, -26.), (181., .098, 79.)]:
        reflected = np.hypot(x+offset, distance)
        a = t-(reflected-69.)/343.
        reflections += level*np.interp(a, t, horn)*d.contour(t, 1.53, .39, 1.)
    direct = np.interp(heard, t, horn)
    clear = d.shape(t, [0., 2.1, 3.36, 4.62, 5.72, 6.8, 7.42, 8.23, 9.71, 11.06, 13.],
                  [.12, .27, .76, .97, .71, .45, .22, .69, .47, .31, .03])
    line = d.band(direct, 401, 1417, 3)
    line = line*(1.-clear*.72) + direct*(clear*.72)
    air = d.noise(t, 171, 676)*.19+d.noise(t, 562, 2214)*.086
    sound = (line+air)*clear+reflections*.93
    return d.band(sound*(69./path)*d.ramp(t, 3.91, 5.18), 143, 2630)
