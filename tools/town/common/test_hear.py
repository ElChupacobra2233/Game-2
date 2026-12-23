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
    # He asks for the pipe, she pushes it into its clip, he thanks her, and it goes on behind him.
    pipe, rate = sf.read(ROOT/"game/sound/town/common/pipe_radio.ogg")
    pipe = signal.resample_poly(pipe, 147, 80)
    asks = [[12., "line", "t_yard_ask_0"], [16., "end", "t_yard_ask_0"], [28., "line", "t_yard_pipe_0"], [30., "end", "t_yard_pipe_0"]]
    for what, gain, count, wanted in [("the pipe after his thanks", .17, 3, set()), ("the pipe as low as ever", .085, 3, {"knock"}),
                                      ("one knock instead of three", .17, 1, {"knock"}), ("a pipe that the rain covers", .004, 3, {"knock"})]:
        v, m = voice.copy(), marks + asks
        for at, loud in [(16.9, .085), (20.1, .085), *[(30.5 + 1.8*n, gain) for n in range(count)]]:
            v[round(at*RATE):round(at*RATE) + len(pipe)] += loud*pipe
            m = m + [[at, "pipe", "his"]]
        expect(what, found(v, rain, m) - {"line"}, wanted)
    # A telephone rings. What it covers is no fault of the pipe, and what it adds is no merit.
    t = np.arange(SECONDS*RATE)/RATE
    bell = .06*(np.sin(2*np.pi*742*t) + np.sin(2*np.pi*934*t) + np.sin(2*np.pi*371*t))*(.6 + .4*np.sign(np.sin(2*np.pi*20*t)))
    knocks = lambda gain, *at: sum((gain*np.pad(pipe, (round(a*RATE), len(t) - round(a*RATE) - len(pipe))) for a in at), np.zeros_like(t))
    for what, told, wanted in [("a telephone that rings over the pipe", [[15., "rings", "beige"], [23., "rings", ""]], set()), ("the same, and nobody says that it rings", [], {"knock"})]:
        m = marks + [[12., "line", "t_yard_ask_0"], [16., "end", "t_yard_ask_0"], [16.9, "pipe", "his"], [20.1, "pipe", "his"]] + told
        expect(what, found(voice + knocks(.085, 16.9, 20.1), rain + bell*((t > 15.) & (t < 23.)), m) - {"line", "click", "fall"}, wanted)
    for what, gain, wanted in [("the open line, and the telephone rings into it", .16, set()), ("an open line on which only the telephone is heard", .012, {"knock"})]:
        m = marks + [[38., "line", "t_intro_there_0"], [39.7, "end", "t_intro_there_0"], [39.7, "opens", "radio"], [40.2, "pipe", "his"], [40.75, "peal", "booth"], [42.05, "pipe", "his"]]
        expect(what, found(voice + knocks(gain, 40.2, 42.05), rain + bell*((t > 40.75) & (t < 42.75)), m) - {"line", "click", "fall"}, wanted)
    # "Don't mind the knocking." There has to be some.
    minds = [[12.6, "line", "t_intro_room_1"], [16., "end", "t_intro_room_1"]]
    for what, gain, wanted in [("the knock that he speaks of", .22, set()), ("a knock that nobody hears", .02, {"knock"}), ("no knock at all", 0., {"knock"})]:
        v, m = voice.copy(), marks + minds
        for at in [10.9, 12.2, 14.5, 15.8] if gain else []:
            v[round(at*RATE) - 100:round(at*RATE) + len(pipe)] *= 0.  # He makes a pause.
            v[round(at*RATE):round(at*RATE) + len(pipe)] += gain*pipe
            m = m + [[at, "pipe", "his"]]
        expect(what, found(v, rain, m) - {"line", "click"}, wanted)
    x = rain.copy()
    x[30*RATE:] *= .1
    expect("everything falls away", found(voice, x, marks) - {"click"}, {"fall"})
    print("PASS" if not wrong else f"{len(wrong)} FAILED")
    return len(wrong)


if __name__ == "__main__":
    raise SystemExit(main())
