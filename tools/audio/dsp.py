"""Small deterministic synthesis and rendering tools for the station soundscape."""
from __future__ import annotations

import os
import zlib
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

SR = 24000
TAU = 2 * np.pi
RES = Path(__file__).resolve().parents[2] / "game/sound"


def seed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))


seed("Bellwether")


def random(lo=0., hi=1., n=None):
    return rng.uniform(lo, hi, size=n)


def ticks(seconds):
    return np.arange(round(SR * seconds)) / SR


def zero(seconds):
    return np.zeros(round(seconds * SR))


def norm(x):
    return x / max(1e-9, np.sqrt(np.mean(x ** 2)))


def db(value):
    return 10 ** (value / 20)


def ramp(t, duration=.009, end=.035):
    return np.clip(t / duration, 0, 1) * np.clip((t[-1] - t) / end, 0, 1)


def shape(t, times, values):
    return np.interp(t, times, values)


def wave(t, freq, phase=0.):
    if np.isscalar(freq):
        return np.sin(TAU * freq * t + phase)
    return np.sin((TAU / SR) * np.cumsum(freq) + phase)


def band(x, lo, hi, order=2):
    if lo == 0:
        sos = signal.butter(order, hi, "lowpass", fs=SR, output="sos")
    elif hi is None:
        sos = signal.butter(order, lo, "highpass", fs=SR, output="sos")
    else:
        sos = signal.butter(order, [lo, hi], "bandpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def noise(t, lo=0., hi=10800., order=2):
    return norm(band(rng.standard_normal(len(t)), lo, hi, order))


def contour(t, speed=1., low=0., high=1.):
    """Smooth bounded aperiodic variation without sample-rate noise."""
    count = max(2, round(t[-1] * speed + 1))
    x = np.linspace(0, count - 1, len(t))
    knots = random(low, high, count + 1)
    idx = x.astype(int)
    frac = x - idx
    return knots[idx] + frac**2 * (3 - 2 * frac) * (knots[idx + 1] - knots[idx])


def impact(n, rate, power=3.):
    count = round(n * rate / SR)
    out = np.zeros(n)
    out[rng.integers(0, n, count)] = rng.random(count) ** power
    return out


def ring(x, f, decay):
    """A damped rigid mode excited by a signal or an impulse train."""
    p = np.exp(-1 / (decay * SR))
    angle = f * TAU / SR
    return signal.lfilter([0., p * np.sin(angle)], [1., -2*p*np.cos(angle), p*p], x)


def modes(t, freqs, decay, detune=.0, skew=.35):
    result = np.zeros_like(t)
    for i, f in enumerate(freqs):
        dur = decay * random(.77, 1.25) / (1 + i * .25)
        result += wave(t, f * random(1 - detune, 1 + detune)) * np.exp(-t / dur) / (1 + skew*i)
    return result


def add(target, fragment, at=0., gain=1.):
    i = round(at * SR)
    if i < 0:
        fragment = fragment[-i:]
        i = 0
    n = min(len(target) - i, len(fragment))
    if n > 0:
        target[i:i+n] += fragment[:n] * gain
    return target


def wet(x, delay=.031, level=.18):
    result = x.copy()
    for k, gain in [(1, 1), (1.41, -.6), (1.81, .42), (2.71, .3), (4., -.19)]:
        add(result, x, delay*k, level*gain)
    return result


def seam(x, seconds=.75):
    """Overlap tail into head without a gain dip in uncorrelated textures."""
    n = round(seconds * SR)
    f = np.linspace(0, np.pi / 2, n)
    return np.concatenate([x[-n:] * np.cos(f) + x[:n] * np.sin(f), x[n:-n]])


def master(x, rms=-19., peak=-2.2, loop=False):
    if not np.isfinite(x).all() or np.std(x) < 1e-6:
        raise ValueError("Invalid or silent input")
    if not loop:
        t = np.arange(len(x)) / SR
        fade = ramp(t, .002, .018)
        x = x * (fade[:, None] if x.ndim == 2 else fade)
    x = norm(x) * db(rms)
    # Smooth saturation for transients, rounded off well short of overs.
    ceil = db(peak)
    return np.tanh(x / ceil) * ceil


def write(path, samples, quality=.65):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(f".{os.getpid()}.part")
    sf.write(temp, samples, SR, format="OGG", subtype="VORBIS", compression_level=1.-quality)
    # Vorbis assigns a fresh stream serial on every encode. Preserve identical prior takes.
    if path.exists() and np.array_equal(sf.read(temp)[0], sf.read(path)[0]):
        temp.unlink()
    else:
        os.replace(temp, path)
