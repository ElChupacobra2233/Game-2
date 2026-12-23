"""The sounds that all places share. Everything is made here from nothing, like the
rest of the game: no recordings, no downloads.

    python3 tools/town/common/make.py [NAME ...]     writes game/sound/town/common/*.ogg and register.json

Mono, 24 kHz, OGG Vorbis. A name draws its own chance, so one file can be made again
without touching the others. README.md beside this says what they are for.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/audio"))

import numpy as np
import soundfile as sf

import dsp as d
import wire

OUT = d.RES / "town/common"
LATE = .1  # Seconds the pipe behind him comes after the real one. It is part of the file.
SOUNDS = {}  # name: (recipe, level, peak, loop, how it is made)


def sound(name, how, rms=-24., peak=-6., loop=False):
    """Register a recipe. How is one line for register.json."""
    def keep(recipe):
        SOUNDS[name] = (recipe, rms, peak, loop, how)
        return recipe
    return keep


# The pipe -----------------------------------------------------------------------------

def line_of_his(channel, x):
    """The filters of his voice, as the recordings of his lines have them: the band, the
    cone of the desk telephone, the horn at the end of an empty hall. Without the grit,
    because the pipe is far too soft to overdrive anything."""
    low, high = {"speaker": (205, 4300), "radio": (235, 3590), "loudspeaker": (390, 3700)}.get(channel, (235, 3870))
    x = d.band(x, low, high, 3)
    if channel == "speaker":
        x = x + .22*d.band(x, 690, 1090) + .19*d.band(x, 2150, 2900)
    if channel == "loudspeaker":
        x = x + .5*d.band(x, 1100, 1900)
        x = wire.room(d.wet(x, .067, .21), 1.7, .33, 1900., .041)
    return x


def behind_him(channel):
    """The recording that knocks outside her window, once more, on his line."""
    x, rate = sf.read(d.RES / "field/downspout.ogg")
    assert rate == d.SR
    x = np.concatenate((d.zero(LATE), x, d.zero(.9 if channel == "loudspeaker" else 0.)))
    return line_of_his(channel, x)


for each in ("phone", "speaker", "radio", "loudspeaker"):
    sound(f"pipe_{each}", f"field/downspout.ogg, a tenth of a second late, through the {each} filter of his voice",
          rms=None, peak=-6.)(lambda each=each: behind_him(each))


def run():
    """One knock of the same pipe where it is clamped to the wall: the same tones, held short."""
    x = d.zero(.74)
    for at, level in [(.004, 1.), (d.random(.058, .071), .34)]:
        t = d.ticks(.66)
        tone = d.modes(t, [98, 145, 180, 271, 482, 771, 1064], .115, .012)
        tone += d.noise(t, 164, 1188)*.49*np.exp(-t*19)
        # What runs on along the iron.
        tone += .10*d.wave(t, d.random(1490, 1640))*np.exp(-t*9)*d.contour(t, 30, .3, 1.)
        d.add(x, tone*d.ramp(t, .0012, .09), at, level)
    return d.wet(x, .038, .16)


for take in range(4):
    sound(f"pipe_run{take}", "the seven tones of downspout with a short decay, as if clamped to a wall, and what runs on along the iron",
          rms=None, peak=-6.)(run)


# ---------------------------------------------------------------------------------------

def finish(x, rms, peak, loop):
    if not np.isfinite(x).all() or np.abs(x).max() < 1e-6:
        raise ValueError("Invalid or silent")
    if not loop:  # Nothing of the end that nobody could hear.
        loud = np.flatnonzero(np.abs(x) > d.db(-64)*np.abs(x).max())
        x = x[:loud[-1] + round(.03*d.SR)]
    if rms is None:  # Only the peak counts for something this short.
        t = np.arange(len(x))/d.SR
        return x*(1. if loop else d.ramp(t, .002, .03))/np.abs(x).max()*d.db(peak)
    return d.master(x, rms, peak, loop)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="Beginnings of names")
    options = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    register = OUT / "register.json"
    known = json.loads(register.read_text()) if register.exists() else {}
    for name, (recipe, rms, peak, loop, how) in SOUNDS.items():
        if options.names and not name.startswith(tuple(options.names)) and (OUT/f"{name}.ogg").exists():
            continue
        d.seed("town common " + name)
        x = finish(recipe(), rms, peak, loop)
        d.write(OUT/f"{name}.ogg", x)
        known[name] = {"made": how, "loop": loop, "seconds": round(len(x)/d.SR, 3)}
        print(f"{name:18s} {len(x)/d.SR:6.2f} s")
    known = {name: known[name] for name in sorted(known) if name in SOUNDS}
    register.write_text(json.dumps(known, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
