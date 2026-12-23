"""Is this still the cast of the game? Speaks shipped lines again and compares them with the shipped files.

    venv/bin/python check.py                      eleven lines of Kit, June, Ora and You
    venv/bin/python check.py weather_0 motel_2    any others

The new files land in proof/. Lines that were cut by hand from a private master are left out,
because no synthesizer gives them back.
"""
import json
import sys

from pathlib import Path

sys.dont_write_bytecode = True
from say import MODELS, PROJECT, open_studio, speak  # First, it finds the project's tools.

import numpy as np
import parselmouth as pm
import soundfile as sf
from scipy import signal

import actors
import mix
from actors import SR

LINES = ("weather_0 river_report_0 river_report_1 c5_self_report_0 c5_lights_report_0 "
         "c2_idle_4820_0 c2_transfer_0 motel_2 motel_past_0 self_0 c5_self_cold_0").split()
HEAD = ("line", "speaker", "seconds", "length %", "waveform", "lag ms", "Hz then", "Hz now", "cents", "envelope dB")


def sheet():
    lines = {}
    for campaign, coda, folder in ((False, False, "vo"), (True, False, "campaign/vo"), (False, True, "coda")):
        for scene, i, line in actors.cue_sheet(campaign, coda):
            lines[f"{scene}_{i}"] = line, PROJECT / "game/sound" / folder / f"{scene}_{i}.ogg"
    return lines


def pitch(x):
    p = pm.Sound(x, SR).to_pitch_ac(time_step=.01, pitch_floor=65., pitch_ceiling=400., voicing_threshold=.5)
    return p.xs(), p.selected_array["frequency"]


def waves(old, new, window=.12, hop=.08, reach=.3):
    """Look for each short piece of the new take in the old one. How alike is the best place, and how far off?"""
    sos = signal.butter(3, [260, 3300], "bandpass", fs=SR, output="sos")
    old, new = (signal.sosfiltfilt(sos, x) for x in (old, new))
    n, found = round(window*SR), []
    for at in range(0, len(new)-n, round(hop*SR)):
        piece = new[at:at+n]
        start = max(0, at-round(reach*SR))
        near = old[start:at+n+round(reach*SR)]
        if np.std(piece) < .25*np.std(new) or len(near) <= n:
            continue
        match = signal.fftconvolve(near, piece[::-1], mode="valid")
        match /= np.sqrt(np.convolve(near*near, np.ones(n), mode="valid").clip(1e-12)*np.sum(piece*piece))
        found.append((match.max(), start+int(np.argmax(match))-at))
    return np.array(found).T


def envelope(x):
    """The average speech spectrum in thirds of an octave from 250 Hz to 3.2 kHz, without its level."""
    f, _, s = signal.stft(x, SR, nperseg=1024, noverlap=768)
    p = abs(s)**2
    level = p[(f > 200) & (f < 4000)].sum(0)
    p = p[:, level > .02*np.percentile(level, 95)].mean(1)
    bands = [10*np.log10(p[(f >= c/2**(1/6)) & (f < c*2**(1/6))].mean()) for c in 1000*2.**(np.arange(-6, 6)/3)]
    return np.array(bands) - np.mean(bands)


def compare(old, new):
    alike, lag = waves(old, new)
    (t, f), (u, g) = pitch(old), pitch(new)
    g = np.interp(t, u, np.where(g > 0, g, np.nan))
    both = (f > 0) & np.isfinite(g)
    then, now, cents = (np.median(x) if both.any() else np.nan for x in (f[both], g[both], abs(1200*np.log2(g[both]/f[both]))))
    return (len(old)/SR, 100*(len(new)/len(old)-1), alike.mean(), 1000*np.median(abs(lag))/SR, then, now, cents,
            np.sqrt(np.mean((envelope(new)-envelope(old))**2)))


def main():
    lines = sheet()
    items = [{"id": key, **lines[key][0]} for key in sys.argv[1:] or LINES if key not in mix.MASTERS]
    table = {}
    for key, entry, new in speak(open_studio(MODELS), items, Path("proof")):
        if not entry:
            raise new
        table[key] = lines[key][0]["speaker"], *map(float, compare(sf.read(lines[key][1])[0], new))
    width = max(map(len, table))
    print("\n" + f"{HEAD[0]:{width}s} {HEAD[1]:9s}" + "".join(f"{name:>12s}" for name in HEAD[2:]))
    for key, (speaker, *values) in table.items():
        print(f"{key:{width}s} {speaker:9s}" + "".join(f"{v:12.{n}f}" for v, n in zip(values, (2, 2, 3, 1, 0, 0, 0, 2))))
    Path("proof/check.json").write_text(json.dumps({k: dict(zip(HEAD[1:], v)) for k, v in table.items()}, indent=1) + "\n")


if __name__ == "__main__":
    main()
