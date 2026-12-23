"""The table of levels: how far every voice stands above every rain, and how high the
single sounds reach together with it.

    python3 tools/town/common/levels.py FOLDER     (FOLDER as levels.gd has left it)

A voice counts without its pauses. Band is 300 to 3000 Hz, where words are understood.
"""
import json
import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

HERE = Path(__file__).resolve()
COMMON = HERE.parents[3] / "game/sound/town/common"
OVER, TOP = 12., -3.
# How loud the game plays a file: the largest factor in sound.gd and out_there.gd.
# Everything else is played by a place, at arm's length and as recorded.
GAIN = [(r"clack_town", .13), (r"clack_far", .17), (r"clack", .42), (r"twitch", .075), (r"pipe_run", .16), (r"pipe", .085),
        (r"bolt", .62), (r"door$", .55), (r"engine", .5), (r"bridge_crash", 1.05), (r"bridge_bell", .56), (r"siren_", .60),
        (r"radio_|blanket_|cup_", .30), (r"receiver_", .5),
        (r"mains_out", .71)]  # Measured at the hook, where she stands when it falls.


def db(x):
    return 20*np.log10(max(1e-6, x))


def read(path):
    x, rate = sf.read(path, always_2d=True)
    return x, rate


def power(x):
    return float(np.mean(x**2))


def band(x, rate, lo=300, hi=3000):
    return signal.sosfiltfilt(signal.butter(4, [lo, hi], "bandpass", fs=rate, output="sos"), x, axis=0)


def spoken(x, rate):
    """Power of the speech where there is speech: 20 ms that reach a tenth of the loud ones."""
    n = rate//50
    e = (x[:len(x)//n*n]**2).mean(axis=1).reshape(-1, n).mean(axis=1)
    return float(e[e > .1*np.percentile(e, 95)].mean())


def heard(x, rate):
    """Loudness as BS.1770 weighs it, without its gates."""
    f = rate
    shelf = signal.tf2sos(*bi(f, 1681.97, .7072, 4.0))
    cut = signal.butter(2, 38., "highpass", fs=f, output="sos")
    return -.691 + 10*np.log10(max(1e-12, 2*power(signal.sosfilt(cut, signal.sosfilt(shelf, x, axis=0), axis=0))))


def bi(fs, f0, q, gain):
    a, w = 10**(gain/40), 2*np.pi*f0/fs
    c, s = np.cos(w), np.sin(w)/(2*q)
    b = [a*((a+1)+(a-1)*c+2*np.sqrt(a)*s), -2*a*((a-1)+(a+1)*c), a*((a+1)+(a-1)*c-2*np.sqrt(a)*s)]
    d = [(a+1)-(a-1)*c+2*np.sqrt(a)*s, 2*((a-1)-(a+1)*c), (a+1)-(a-1)*c-2*np.sqrt(a)*s]
    return np.array(b)/d[0], np.array(d)/d[0]


NAMES = {"desk": "the station", "open": "rain_open", "porch": "rain_porch", "school": "rain_in_school"}


def put(mark, rows):
    page = HERE.with_name("README.md")
    text = page.read_text()
    a = text.index(f"<!-- {mark} -->") + len(f"<!-- {mark} -->")
    page.write_text(text[:a] + "\n" + "\n".join(rows) + "\n" + text[text.index("<!-- end -->", a):])


def main():
    folder = Path(sys.argv[1])
    told = json.loads((folder/"levels.json").read_text())
    low, high = [], []
    beds = 0.
    voices = ["| rain | voice | voice | rain | **above it** | LUFS of the voice | peak |", "|---|---|---|---|---|---|---|"]
    for name, row in sorted(told.items(), key=lambda item: (list(NAMES).index(item[0].split("_")[0]), item[0])):
        if row["length"] <= 0.:
            print(name, "is not recorded yet")
            continue
        parts = {}
        for id in ("speech", "weather", "room", "output"):
            path = folder/f"{name}_{id}.wav"
            if path.exists():
                parts[id], rate = read(path)
        # One recorder stops a block of the mixer later than the other.
        short = min(map(len, parts.values()))
        parts = {id: x[:short] for id, x in parts.items()}
        a, b = round(1.5*rate), round((.8+row["length"]-.1)*rate)
        speech = parts["speech"][round(.8*rate):b]*row["faders"]["speech"]
        rest = sum(parts[id][a:b]*row["faders"][id] for id in ("weather", "room") if id in parts)
        beds = max(beds, np.abs(parts["weather"][:round(.75*rate)]).max())
        v, w = 10*np.log10(spoken(band(speech, rate), rate)), 10*np.log10(max(1e-12, power(band(rest, rate))))
        if v - w < OVER:
            low.append(name)
        rain, what = name.split("_", 1)
        top = db(np.abs(parts["output"]).max())
        if top > TOP:
            high.append(name)
        voices.append(f"| {NAMES[rain]} | {what.replace('_', ', ')} | {v:.1f} | {w:.1f} | **{v-w:.1f}** | {heard(speech, rate):.1f} | {top:.1f} |")
    print("\n".join(voices), f"\n\nHighest peak of a bed alone: {db(beds):.1f} dBFS\n")
    loud = []
    for path in sorted(COMMON.rglob("*.ogg")):
        x, _ = read(path)
        id = path.relative_to(COMMON).as_posix()[:-4]
        if id.startswith(("rain_", "gutter", "spout")):
            continue
        gain = next((g for pattern, g in GAIN if re.match(pattern, id)), .5 if id.startswith("step/") else 1.)
        loud.append((db(np.abs(x).max()*gain + beds), id, db(np.abs(x).max()), gain))
    loud.sort(reverse=True)
    sounds = ["| sound | peak of the file | played with | with the bed |", "|---|---|---|---|"]
    sounds += [f"| {id} | {peak:.1f} | {gain:.2f} | {top:.1f} |" for top, id, peak, gain in loud[:12]]
    print("\n".join(sounds))
    if "--write" in sys.argv:
        put("voices", voices)
        put("sounds", sounds)
    over = high + [row[1] for row in loud if row[0] > TOP]
    print("\nToo low:", ", ".join(low) or "none", "\nToo high:", ", ".join(over) or "none")
    return 1 if low or over else 0


if __name__ == "__main__":
    sys.exit(main())
