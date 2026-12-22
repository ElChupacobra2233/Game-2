"""Check take provenance, signal levels, cue coverage and exact source durations."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import soundfile as sf

from actors import cue_sheet
from campaign import UTILITY, BEDS, SURFACES
from clues import dependency
from underscore import SCORES
from dsp import RES, SR
from field import EFFECTS, LOOPS
from line import SOUNDS
from mix import digest, MANIFEST, LONG_DUBS, LONG_MANIFEST, CODA_DUBS, CODA_MANIFEST


def inspect(path: Path):
    info = sf.info(path)
    assert info.format == "OGG" and info.subtype == "VORBIS", path
    x, rate = sf.read(path)
    assert rate == SR and np.isfinite(x).all(), path
    assert .02 < np.std(x) < .22, f"Unexpected level: {path}"
    assert np.abs(x).max() < .95, f"Insufficient peak margin: {path}"
    return x


def verify(campaign=False, only=(), coda=False):
    manifest = CODA_MANIFEST if coda else (LONG_MANIFEST if campaign else MANIFEST)
    folder = CODA_DUBS if coda else (LONG_DUBS if campaign else RES / "vo")
    meta = json.loads(manifest.read_text())
    if only:
        meta = {k: v for k, v in meta.items() if k.split("_")[0] in only}
    expected = set()
    frames = 0
    peak_cps = 0.
    for scene, i, line in cue_sheet(campaign, coda):
        if only and scene.split("_")[0] not in only:
            continue
        key = f"{scene}_{i}"
        expected.add(key)
        assert line["speaker"] or line.get("cue"), f"Uncaptioned cue {key}"
        assert line["text"].strip(), f"Empty caption {key}"
        assert meta[key]["source"] == digest(line), f"Stale take {key}"
        assert meta[key].get("dependency") == dependency(key), f"Stale replay {key}"
        x = inspect(folder / f"{key}.ogg")
        assert x.ndim == 1, f"Non-mono line {key}"
        assert len(x) == meta[key]["frames"], f"Wrong duration {key}"
        frames += len(x)
        peak_cps = max(peak_cps, len(line["text"]) * SR / len(x))
    assert peak_cps <= 18.01, f"Fast caption {peak_cps:.2f} chars/s"
    assert expected, "No takes for the requested chapters"
    actual = {p.stem for p in folder.glob("*.ogg") if not only or p.stem.split("_")[0] in only}
    assert actual == expected == set(meta), f"Unexpected voice files {actual - expected}"
    unit = "Aftermath" if coda else ("Campaign" if campaign else "Demo")
    if only:
        unit += " (" + ", ".join(only) + ")"
    print(f"{unit}: {len(expected)} captioned takes ({frames / SR:.2f}s). Fastest {peak_cps:.2f} chars/s.")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--campaign", action="store_true")
    p.add_argument("--only", nargs="+", default=[], choices=[f"c{i}" for i in range(2,7)],
                   help="Limit the campaign bank to complete chapters during recording")
    args = p.parse_args()
    if args.only and not args.campaign:
        p.error("--only requires --campaign")
    verify()
    verify(coda=True)
    if args.campaign:
        verify(True, args.only)
        duration = 0.0
        equipment = {**UTILITY, **BEDS, **SURFACES}
        for folder, bank, channels in (("field", equipment, 1), ("score", SCORES, 2)):
            root = RES / "campaign" / folder
            actual = {p.stem for p in root.glob("*.ogg")}
            assert actual == set(bank), f"Missing or obsolete {folder}: {actual ^ set(bank)}"
            for name in bank:
                samples = inspect(root / f"{name}.ogg")
                assert samples.ndim == channels, f"Wrong channel count {name}"
                if channels == 2:
                    duration += len(samples) / SR
                    assert np.std(samples.mean(axis=1)) > .04, f"Weak mono fold-down {name}"
        print(f"Verified {len(equipment)} line room sounds and {len(SCORES)} stereo score cues ({duration:.2f}s).")
    field = {p.stem for p in (RES / "field").glob("*.ogg")}
    assert field == set(EFFECTS) | set(LOOPS) | {"title"}
    for name in field:
        inspect(RES / "field" / f"{name}.ogg")
    print(f"Verified {len(field)} field sounds.")
    line = {p.stem for p in (RES / "line").glob("*.ogg")}
    assert line == set(SOUNDS), f"Missing or obsolete on the line: {line ^ set(SOUNDS)}"
    for name in line:
        assert inspect(RES / "line" / f"{name}.ogg").ndim == 1, f"Wrong channel count {name}"
    print(f"Verified {len(line)} sounds at the far end of an open line.")


if __name__ == "__main__":
    main()
