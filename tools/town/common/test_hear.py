"""Whether hear.py hears what it is made for: a quiet minute first, then the same minute
with one fault each.

    python3 tools/town/common/test_hear.py
"""
import contextlib
import io
import json
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

from hear import ROOT, Scene

RATE = 44100
SECONDS = 60
chance = np.random.default_rng(7)


def noise(seconds, lo, hi):
    x = chance.standard_normal(round(seconds*RATE))
    x = signal.sosfilt(signal.butter(2, [lo, hi], "bandpass", fs=RATE, output="sos"), x)
    if hi < 12000:  # Like every file of the game.
        x = signal.sosfilt(signal.butter(10, 11600, "lowpass", fs=RATE, output="sos"), x)
    return x/np.sqrt(np.mean(x**2))


def minute():
    """Rain with slow gusts, and one real line of his over the telephone."""
    t = np.arange(SECONDS*RATE)/RATE
    gust = np.interp(t, np.arange(0, SECONDS + 1), chance.uniform(.6, 1.4, SECONDS + 1))
    rain = .022*noise(SECONDS, 200, 9000)*gust
    voice = np.zeros_like(t)
    take, rate = sf.read(ROOT/"game/sound/town/vo/t_intro_first_0.ogg")
    take = signal.resample_poly(take, 147, 80)
    voice[5*RATE:5*RATE + len(take)] = .9*take
    return voice, rain, [[5., "line", "t_intro_first_0"], [5. + len(take)/RATE, "end", "t_intro_first_0"]]


def found(voice, rain, marks, last=lambda x: x):
    with tempfile.TemporaryDirectory() as folder:
        for id, x in {"": last(voice + rain), "_speech": voice, "_weather": rain, "_room": 0*rain}.items():
            sf.write(Path(folder)/f"m{id}.wav", np.column_stack((x, x)), RATE)
        (Path(folder)/"m.json").write_text(json.dumps(marks))
        with contextlib.redirect_stdout(io.StringIO()):
            scene = Scene([folder, "m"])
            scene.all()
    return {kind for kind, bad in scene.found if bad}


def main():
    voice, rain, marks = minute()
    wrong = []

    def expect(what, got, wanted):
        print(f"{'ok  ' if got == wanted else 'FAIL'} {what}: {', '.join(sorted(got)) or 'nothing'}")
        if got != wanted:
            wrong.append(what)

    expect("a quiet minute", found(voice, rain, marks), set())
    x = rain.copy()
    x[20*RATE:round(21.5*RATE)] *= np.r_[np.linspace(1, 0, 4410), np.zeros(round(1.5*RATE) - 8820), np.linspace(0, 1, 4410)]
    expect("1.3 s of nothing", found(voice, x, marks) - {"fall"}, {"silence"})
    x = rain.copy()
    x[20*RATE:round(20.9*RATE)] *= np.r_[np.linspace(1, 0, 4410), np.zeros(round(.9*RATE) - 8820), np.linspace(0, 1, 4410)]
    expect("only .7 s of nothing", found(voice, x, marks) - {"fall"}, set())
    v = voice.copy()
    loud = 5*RATE + np.argmax(np.abs(voice[5*RATE:7*RATE]))
    v[loud:] = 0.
    expect("a voice cut off in a word", found(v, rain, marks) - {"line"}, {"click"})
    expect("a cut that only the finished mix has", found(voice, rain, marks, lambda x: np.r_[x[:30*RATE], x[30*RATE + 900:], np.zeros(900)] + .1*(np.arange(len(x)) > 40*RATE)*(np.arange(len(x)) < 40.2*RATE)), {"click"})
    t = np.arange(round(6.5*RATE))/RATE
    round_ = .022*noise(6.5, 200, 9000)*(.7 + .8*np.maximum(0, np.sin(2*np.pi*t/6.5*3))**2 + 1.1*np.exp(-((t - 2.2)/.14)**2))
    x = np.tile(round_, 10)[:len(rain)]
    expect("rain that comes round every 6.5 s", found(voice, x, marks) - {"click"}, {"loop"})
    v = voice + .004*noise(SECONDS, 9500, 16000)*(np.abs(voice) > 0)
    expect("a telephone that hisses", found(v, rain, marks) - {"click"}, {"hiss"})
    expect("rain that drowns him", found(voice*.25, rain*1.5, marks), {"line"})
    x = rain.copy()
    x[30*RATE:] *= .1
    expect("everything falls away", found(voice, x, marks) - {"click"}, {"fall"})
    print("PASS" if not wrong else f"{len(wrong)} FAILED")
    return len(wrong)


if __name__ == "__main__":
    raise SystemExit(main())
