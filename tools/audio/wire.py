"""What a carbon capsule on a table top hears of the room around it."""
from __future__ import annotations

import numpy as np
from scipy import signal

import dsp as d


def carbon(x, drive=.34):
    """A carbon capsule on a table top. It hears no weight and no air."""
    x = d.norm(d.band(x, 236, 3480))
    return np.tanh(drive*x)/drive


def room(x, seconds, level, dull=2300., before=.012):
    """Diffuse return of a room. The receiver lies still, so the tail does too."""
    t = d.ticks(seconds*1.15)
    tail = d.noise(t, 170, dull)*np.exp(-6.9*t/seconds)
    tail /= np.sqrt(np.sum(tail**2))
    out = np.concatenate((x, np.zeros(len(tail))))
    back = signal.oaconvolve(x, tail)
    d.add(out, back, before, level)
    return out


def far(x, near):
    """Distance on a floor: 1 beside the receiver, 0 behind the last wall."""
    return d.band(x, 90., 560. + 3300.*near**1.4)*(.05 + .95*near**1.25)


def around(target, fragment, at, gain=1.):
    """Lay a fragment into a loop. What runs over the end begins the loop."""
    n = len(target)
    i = round(at*d.SR) % n
    while len(fragment):
        k = min(n-i, len(fragment))
        target[i:i+k] += fragment[:k]*gain
        fragment = fragment[k:]
        i = 0
    return target


def grains(n, rate, modes, power=3.):
    """Small hits on one material, each mode with its own weight and life."""
    hits = d.impact(n, rate, power)
    x = np.zeros(n)
    for hz, decay, gain in modes:
        x += gain*d.norm(d.ring(hits, hz, decay))
    return x


def handled(x, at, level=1.):
    """Skin on the mouthpiece. Nothing is closer to the wire than this."""
    t = d.ticks(d.random(.19, .27))
    rub = d.noise(t, 260, 1150) + .37*d.noise(t, 1200, 3300)
    rub *= d.contour(t, 61., .05, 1.)*d.ramp(t, .05, .11)
    return d.add(x, rub, at, level)
