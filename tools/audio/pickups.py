"""Re-cut the selected synthetic opening mixes on the original edit timeline.

An archival source is essential. Repeated edits to the new files would move
the words and add a generation of lossy compression. Work from the checked-in
24 kHz takes before the operation, never from a replacement human performance.
"""
from __future__ import annotations

import argparse
import io
import json
import subprocess

import numpy as np
import soundfile as sf

import dsp
from actors import ROOT, cue_sheet
from mix import DUBS, MANIFEST, digest, save_manifest

RATE = dsp.SR
ORIGINAL = "924b2113aead49ea16b6a72332bd6247f7264ff4"


def shape(t, marks):
    times, values = np.array(marks).T
    return np.interp(t, times, values)


def taper(x, marks):
    return x * 10**(shape(np.arange(len(x))/RATE, marks)/20.)


def pace(x, marks):
    """Pin words to an edit by mapping output seconds to source seconds."""
    source = shape(np.arange(len(x))/RATE, marks)
    y = np.interp(source*RATE, np.arange(len(x)), x)
    stop = round(marks[-1][0]*RATE)
    return np.concatenate((y[:stop], x[stop:]))


def join(x, y):
    n = round(.014*RATE)
    blend = .5-.5*np.cos(np.linspace(0., np.pi, n))
    return np.concatenate((x[:-n], x[-n:]*(1-blend)+y[:n]*blend, y[n:]))


def shift(x, start, stop, at):
    """Lift room tone in a pause and reuse it where the performer listens."""
    a, b, c = map(lambda t: round(RATE*t), (start, stop, at))
    n = round(.014*RATE)
    lifted = x[a-n:b+n]
    shortened = join(x[:a+n], x[b:])
    if c >= b:
        c -= b-a
    return join(join(shortened[:c], lifted), shortened[c:])


def intake(x, at, length, level, seed):
    rng = np.random.default_rng(seed)
    t = np.arange(round(length*RATE))/RATE
    hz = np.fft.rfftfreq(len(t), 1/RATE)
    partial = np.fft.rfft(rng.standard_normal(len(t)))
    cloud = sum(np.exp(-((hz-centre)/spread)**2)*gain for centre, spread, gain in
             [(480, 185, 1.), (1030, 270, .53), (1680, 330, .34), (2650, 416, .24)])
    breath = np.fft.irfft(partial*cloud, n=len(t))
    breath *= shape(t/length, [(0, 0), (.14, .32), (.34, 1.), (.42, .84), (.53, .56), (.67, .81), (.85, .24), (1., 0)])
    i = round(at*RATE)
    x[i:i+len(t)] += breath*level/breath.std()
    return x


def reaction(x):
    # Give Ora a separate breath from the report. Let the dispatcher
    # wonder about the silence before Lenora recognizes the windows.
    gap = x[round(1.899*RATE):round(2.093*RATE)]
    at = round(2.062*RATE)
    y = join(join(x[:at], gap[::-1]), join(gap, join(gap[::-1], x[at:])))
    delta = (len(y)-len(x))/RATE
    y = pace(y, [(0., 0.), (.73, .701), (.97, .958), (1.98, 1.908), (2.22, 2.206),
                (2.18+delta, 2.18+delta), (3.50+delta, 3.45+delta), (3.69+delta, 3.69+delta)])
    y = taper(y, [(0., -1.), (.34, -2.3), (.79, -2.3), (1., 0.), (1.41, 0.),
               (1.91, -1.7), (2.05, -7.3), (2.55, -7.3), (2.66, -3.2), (2.714, -.5), (3.11, -1.7),
               (3.67, -2.3), (4.24, -1.1)])
    return intake(y, 2.122, .401, .010, 716)


def request(x):
    # Let Lenora look for a shoulder first. Keep “somebody over on foot” together.
    x = shift(x, 5.527, 5.688, 4.272)
    return taper(x, [(0., 0.), (3.56, 0.), (4.023, -.9), (4.215, 0.), (5.08, 0.),
                    (5.72, .6), (6.39, -1.3), (6.64, 0.)])


def wheel(x):
    # Move just the clean engine idle after the wipe. Do not move the
    # release of the D or the scrape of Cal's hand across the wheel.
    y = shift(x, 2.246, 2.339, .598)
    return taper(y, [(0., -.8), (.59, -.8), (.71, 0.), (1.10, .39), (1.28, 0.), (1.71, 0.),
                    (2.07, -.5), (2.34, 0.), (2.54, -.8), (3., 0.)])


def bridge(x):
    # Let the second bridge break the meter of the first. Lose the end of
    # 'river' into the glass before the vowel rings out like a held note.
    y = pace(x, [(0., 0.), (1.05, 1.05), (1.337, 1.291), (1.91, 1.845),
              (2.27, 2.261), (2.91, 2.973), (3.26, 3.266), (3.91, 3.91),
              (4.13, 4.148), (4.474, 4.43), (4.586, 4.586)])
    return taper(y, [(0., 0.), (.855, .45), (1.18, .1), (1.355, -2.4), (1.777, -2.1),
                    (2., .5), (2.60, .32), (2.90, -.54), (3.10, .3), (3.86, .7),
                    (4.144, 0.), (4.30, -1.33), (4.45, -4.6), (4.59, -2.4)])


def handle(x):
    # Close up the second attack on the vowel in "please", keeping the
    # consonants intact. Give the time back to the flooded interior.
    n = round(.014*RATE)
    start = round(1.56*RATE)
    candidate = round(1.719*RATE)
    voiced = x[start:start+n]
    stop = min(range(candidate-96, candidate+96), key=lambda i: np.linalg.norm(voiced-x[i:i+n]))
    cut = join(x[:start+n], x[stop:])
    bed = x[round(1.218*RATE):round(1.218*RATE)+(stop-start+2*n)]
    i = round(1.325*RATE)
    y = join(join(cut[:i], bed), cut[i:])
    return taper(y, [(0., 0.), (1.26, 0.), (1.69, .12), (1.789, -.62),
                    (1.951, -1.33), (2.165, 0.), (2.61, .29), (3.39, .07), (3.71, -.64),
                    (3.89, -1.8), (4.24, 0.)])


def mirror(x):
    # The lights are approaching. Spend the spare moment checking the verge.
    y = shift(x, 2.939, 3.025, 3.881)
    return taper(y, [(0., 0.), (1.553, 0.), (1.924, -.7), (2.675, -.9), (3.49, 0.),
                    (4.10, .2), (4.444, .13), (4.74, -.44), (5.23, -1.2)])


def motel(x):
    # Move the pause to the last request. Preserve Ora’s pitch throughout.
    y = shift(x, 1.758, 1.872, 4.030)
    y = taper(y, [(0., -.5), (.3, 0.), (.95, .35), (1.446, -1.15), (1.802, 0.), (2.685, .1),
               (3.08, -.5), (3.857, -1.3), (4.155, 0.), (4.502, 1.3), (4.84, -.3),
               (5.112, -1.4), (5.534, -2.4)])
    return intake(y, 3.867, .255, .0047, 6)


def put_down(x):
    y = taper(x, [(0., -.4), (.414, -1.26), (.73, -.46), (1.31, .1), (1.97, -2.14),
               (2.37, -.71), (2.9, -.34), (3.186, -1.35), (3.61, -2.09), (4.22, -3.23)])
    return intake(y, 2.014, .261, .0043, 100)


def spout(x):
    # Kit lets the tape run while thinking of what comes next.
    y = shift(x, 2.561, 2.708, 4.275)
    y = taper(y, [(0., -.29), (.59, .44), (1.26, -.29), (1.597, 0.), (2.41, -.61),
               (2.69, 0.), (2.992, -.32), (3.35, -.99), (3.72, -1.43), (4.15, -.83)])
    return intake(y, 2.53, .219, .0035, 47)


def computer(x):
    y = shift(x, 1.512, 1.661, 3.64)
    return taper(y, [(0., .17), (.51, -.16), (1.28, 0.), (1.783, .18), (2.30, -.52), (3., -1.21)])


EDITS = {
    "medic_blocked_4": reaction, "medic_blocked_2": request,
    "bus_present_0": wheel, "bus_river_1": bridge,
    "bus_river_3": handle, "bus_saved_2": mirror,
    "motel_alarm_1": motel, "motel_lost_0": put_down,
    "handover_1": spout, "handover_5": computer,
}


def original(path):
    name = path.relative_to(ROOT).as_posix()
    return subprocess.check_output(["git", "show", f"{ORIGINAL}:{name}"], cwd=ROOT)


def render(apply):
    script = {f"{scene}_{i}": line for scene, i, line in cue_sheet()}
    manifest = json.loads(MANIFEST.read_text())
    sources = json.loads(original(MANIFEST))
    results = {}
    for key, edit in EDITS.items():
        target = DUBS / f"{key}.ogg"
        data = original(target)
        if ("recording" in manifest[key] or "recording" in sources[key]
                or digest(script[key]) != sources[key]["source"]
                or manifest[key]["source"] != sources[key]["source"]):
            raise ValueError(f"Script or performance changed for {key}")
        samples, rate = sf.read(io.BytesIO(data))
        if rate != RATE or samples.ndim != 1 or len(samples) != sources[key]["frames"]:
            raise ValueError(f"Unexpected source for {key}")
        result = edit(samples)
        added = round(RATE*.526) if key == "medic_blocked_4" else 0
        if len(result) != len(samples)+added or not np.max(np.abs(result)) < .9:
            raise ValueError(f"Check duration and levels on {key}")
        if apply and target.read_bytes() != data:
            raise ValueError(f"Won’t replace a newer mix of {key}. Use an unedited checkout.")
        results[key] = result
        print(f"{key:22s} {len(result):6d} frames, {len(result)/RATE:.3f}s")
    if apply:
        for key, result in results.items():
            dsp.write(DUBS / f"{key}.ogg", result, .90)
            manifest[key]["frames"] = len(result)
        save_manifest(MANIFEST, manifest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Write edits over the original scratch mixes")
    render(parser.parse_args().apply)
