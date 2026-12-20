"""Nine, Then the Water. Original station title loop and optional trailer stems."""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

import dsp as d


def hz(note):
    return 440 * 2. ** ((note - 69.) / 12)


def felt(note, length=6.):
    """Two detuned wires coupled through a wooden sounding board."""
    fundamental = hz(note)
    t = d.ticks(length)
    x = np.zeros_like(t)
    bend = d.random(.0005, .00126)
    for k, gain in enumerate((1., .52, .31, .16, .1, .038, .023, .012), 1):
        f = fundamental * k * np.sqrt(1. + .00019 * k*k)
        harmonic = d.wave(t, f) + .681*d.wave(t, f*(1.+bend))
        strike = np.exp(-t * .66 * k) + .43*np.exp(-t * .37 * k)
        x += harmonic * gain * strike
    body = d.noise(t, 100, 570) * np.exp(-t*24.)
    x += body * .28
    x += d.noise(t, 3410, 5600) * np.exp(-t*51.) * .092
    return x * d.ramp(t, .011, .79)


def bowed(note, length, grit=.11):
    """An unstable bowed tone swells up from the transformer harmonics."""
    f = hz(note)
    t = d.ticks(length)
    variation = d.contour(t, 2., -.0025, .0025)
    vibrato = .0033 * d.wave(t, d.contour(t, .61, 3.35, 5.1))
    pitch = f * (1 + variation + vibrato)
    source = np.zeros_like(t)
    for k, gain in enumerate((1., .60, .34, .37, .17, .11, .065, .067, .031), 1):
        source += d.wave(t, pitch*k*d.random(.9996, 1.0004), d.random(0., d.TAU)) * gain
    bow = d.noise(t, f*.85, f*4.7) * .79 + d.noise(t, 960, 3040) * .21
    envelope = np.sin(t * np.pi / length) ** 1.41
    return (source + bow*grit) * envelope * d.contour(t, .9, .66, 1.)


def key(note, length=5.):
    """Delicate struck reeds with inharmonic partials, like relay contacts."""
    t = d.ticks(length)
    x = np.zeros_like(t)
    for part, gain, fall in [(1.,1.,.63), (1.006,.71,.57), (2.015,.29,1.08), (2.91,.14,1.38), (4.39,.078,1.89)]:
        x += d.wave(t, hz(note)*part) * gain * np.exp(-t * fall)
    return x * d.ramp(t, .05, .8)


def dip(length):
    t = d.ticks(length)
    low = d.wave(t, 54.85 + 34.*np.exp(-t*27.)) + .44*d.wave(t, 110.3)
    low += .16*d.noise(t, 64, 245)
    return low * np.exp(-t*3.8) * d.ramp(t,.013,.19)


def put(stereo, sample, at, level, pan):
    shape = (pan+1) * np.pi / 4
    d.add(stereo[:,0], sample, at, level*np.cos(shape))
    d.add(stereo[:,1], sample, at, level*np.sin(shape))


def tails(stereo):
    for c in range(2):
        t = d.ticks(4.1)
        reflections = d.noise(t, 211, 3370) + .56*d.noise(t, 65, 418)
        reflections *= np.exp(-t * 1.57) * d.ramp(t, .042, .51)
        reflections[:430] = 0.
        reflections /= np.linalg.norm(reflections)
        body = stereo[:,c]
        late = signal.fftconvolve(body, reflections)[:len(body)]
        stereo[:,c] = body + .71*late
    return stereo


def room(trailer=False):
    d.seed("The Last Board")
    out = np.zeros((78*d.SR,2))
    # A 72-second circular score has eight nine-second phrases. The first bell
    # arrives while the player still sees the menu. Silence swallows the answer.
    bass = [33, 29, 34, 28, 33, 32, 29, 28]
    for i, note in enumerate(bass):
        at = i * 9
        put(out, bowed(note, 11.6), at, .48, -.04)
        put(out, bowed(note+12.04, 10.3), at+.72, .29, .14)
        put(out, bowed(52.08 if i%2==0 else 51.86, 9.78), at+1.11, .12, -.31)
    for at, note, length, level, pan in [
        (.32,45,5.7,.42,-.13), (.92,57,5.,.3,.1), (2.31,64,5.,.19,.3),
        (7.17,65,4.4,.12,-.41), (10.22,53,5.9,.17,-.22), (12.6,64,5.,.13,.36),
        (18.44,46,6.1,.29,.15), (18.73,58,5.4,.18,-.27), (23.13,57,5.4,.18,.24),
        (25.91,52,5.92,.12,-.37), (27.33,40,6.9,.25,.16), (32.86,51,6.5,.16,-.33),
        (36.35,45,7.3,.29,-.24), (36.46,57,5.6,.25,.15), (37.91,64,5.7,.23,.33),
        (40.22,63,6.1,.16,-.32), (42.42,65,5.3,.18,.14), (45.84,56,5.9,.12,.38),
        (48.37,52,5.2,.16,-.36), (54.23,41,6.5,.28,-.23), (55.29,57,5.1,.24,.3),
        (59.61,53,6.8,.17,.17), (63.55,40,6.1,.27,.15), (67.71,51,5.4,.16,-.2),
    ]:
        put(out, felt(note, length), at, level, pan)
    for at, note, level in [(3.55,76,.085), (8.84,77,.096), (15.3,76,.08),
                           (26.01,69,.066), (34.11,75,.051), (42.94,76,.08),
                           (47.5,75,.096), (57.33,81,.064), (65.48,70,.081)]:
        hit = key(note)
        pan = d.random(-.54,.54)
        put(out, hit, at, level, pan)
        put(out, hit[::-1], at-4.83, level*.4, -pan)
    for at, note, length, gain, pan in [
        (8.6, 57., 13.72, .088, -.51), (19.57, 58.14, 12.39, .117, .38),
        (25.25, 57.9, 11.81, .068, -.49), (33.77, 63., 16.82, .113, .43),
        (40.68, 64.06, 15.74, .099, -.56), (48.04, 60., 18.41, .081, -.33),
        (60.05, 57.02, 10.11, .091, .37),
    ]:
        put(out, bowed(note, length), at, gain, pan)
    if trailer:
        # Additional low pulses tighten the second act. Quiet on the word 'door'.
        for i, at in enumerate(np.arange(13.5, 36., 1.5)):
            put(out, dip(1.21), at, .3 + .019*i, .03)
        for at in np.arange(36.,42.,.75):
            put(out, dip(.72), at, .68,.01)
        put(out, bowed(51, 19.46, .17), 24.5, .33,-.17)
        put(out, bowed(63.5, 14.21, .28), 30, .28,.42)
        put(out, felt(33, 7.), 53.13, .72, -.11)
        put(out, felt(45, 6.), 53.17, .49, .06)
        put(out, key(76, 6.), 53.49, .26, .23)
    out = tails(out)
    for c in range(2):
        out[:,c] = d.band(out[:,c], 35, 6600)
    if trailer:
        t = d.ticks(60.)
        env = d.shape(t,[0.,.33,12.,21.,30.,41.,42.3,42.56,52.65,53.13,56.4,59.79],
                       [0.,1.,.74,.67,.7,1.,1.,0.,0.,1.,.9,0.])
        return d.master(out[:len(t)] * env[:,None], -21.5)
    # Fold the last notes underneath the first key for a seamless reprise.
    n = 72*d.SR
    out[:len(out)-n] += out[n:]
    return d.master(out[:n], -20., loop=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trailer", type=Path, help="Render an optional stereo WAV bed instead")
    args = parser.parse_args()
    if args.trailer:
        sf.write(args.trailer, room(True), d.SR, subtype="PCM_24")
    else:
        d.write(d.RES/"field"/"title.ogg", room(), .65)
