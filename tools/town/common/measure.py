"""Reads what listen.gd has written down: when the pipe is heard, and how loud things are.

    python3 tools/town/common/measure.py FOLDER SCENE
"""
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SOUND = Path(__file__).resolve().parents[3] / "game/sound"
BANDS = [(100, 300), (300, 600), (600, 1200), (1200, 2400), (2400, 4800)]


def read(path):
    x, rate = sf.read(path)
    return (x.mean(axis=1) if x.ndim == 2 else x), rate


def level(x):
    return 20*np.log10(max(1e-7, np.sqrt(np.mean(x**2))))


def spoken(x, rate):
    """Level of the speech itself, without the pauses."""
    e = np.sqrt(np.convolve(x**2, np.ones(rate//50)/(rate//50), "same"))
    return level(x[e > .1*np.percentile(e, 95)])


def find(x, rate, take, around):
    """Second at which this recording begins in x, close to a moment."""
    y, r = read(take)
    y = signal.resample_poly(y, rate, r)[:rate]
    sos = signal.butter(3, [240, 1300], "bandpass", fs=rate, output="sos")
    a = max(0, round((around-.15)*rate))
    part = signal.sosfilt(sos, x[a:a+2*rate])
    match = signal.correlate(part, signal.sosfilt(sos, y), "valid")[:round(.6*rate)]
    return (a + int(np.argmax(match)))/rate


def main():
    folder, scene = Path(sys.argv[1]), sys.argv[2]
    told = json.loads((folder/f"{scene}.json").read_text())
    speech, rate = read(folder/f"{scene}_speech.wav")
    weather, _ = read(folder/f"{scene}_weather.wav")
    said = told["said"]
    a, b = (round(t*rate) for t in (said[0], said[-1]))
    print(f"{scene}: speech {spoken(speech[a:b], rate):.1f} dB, rain before it {level(weather[:round(2.5*rate)]):.1f}, while he speaks {level(weather[a+rate//2:b]):.1f}")
    for lo, hi in BANDS:
        sos = signal.butter(4, [lo, hi], "bandpass", fs=rate, output="sos")
        s, w = signal.sosfilt(sos, speech[a:b]), signal.sosfilt(sos, weather[a:b])
        print(f"   {lo:5d} to {hi:4d} Hz   speech {spoken(s, rate):6.1f}   rain {level(w):6.1f}   over it by {spoken(s, rate)-level(w):5.1f} dB")
    print("struck", " ".join(f"{row[0]:.2f}{row[1][0]}" for row in told["struck"]))


if __name__ == "__main__":
    main()
