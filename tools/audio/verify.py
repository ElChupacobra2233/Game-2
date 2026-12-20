"""Check take provenance, signal levels, cue coverage and exact source durations."""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import soundfile as sf

from actors import cue_sheet
from dsp import RES, SR
from field import EFFECTS, LOOPS
from mix import digest, MANIFEST


def inspect(path: Path):
    info = sf.info(path)
    assert info.format == "OGG" and info.subtype == "VORBIS", path
    x, rate = sf.read(path)
    assert rate == SR and np.isfinite(x).all(), path
    assert .02 < np.std(x) < .22, f"Unexpected level: {path}"
    assert np.abs(x).max() < .95, f"Insufficient peak margin: {path}"
    return x


def main():
    meta = json.loads(MANIFEST.read_text())
    expected = set()
    frames = 0
    peak_cps = 0.
    for scene, i, line in cue_sheet():
        key = f"{scene}_{i}"
        expected.add(key)
        assert line["speaker"] or line.get("cue"), f"Uncaptioned cue {key}"
        assert line["text"].strip(), f"Empty caption {key}"
        assert meta[key]["source"] == digest(line), f"Stale take {key}"
        x = inspect(RES / "vo" / f"{key}.ogg")
        assert x.ndim == 1, f"Non-mono line {key}"
        assert len(x) == meta[key]["frames"], f"Wrong duration {key}"
        frames += len(x)
        peak_cps = max(peak_cps, len(line["text"]) * SR / len(x))
    assert peak_cps <= 18.01, f"Fast caption {peak_cps:.2f} chars/s"
    actual = {p.stem for p in (RES / "vo").glob("*.ogg")}
    assert actual == expected == set(meta), f"Unexpected voice files {actual - expected}"
    field = {p.stem for p in (RES / "field").glob("*.ogg")}
    assert field == set(EFFECTS) | set(LOOPS) | {"title"}
    for name in field:
        inspect(RES / "field" / f"{name}.ogg")
    print(f"Verified {len(expected)} captioned takes ({frames / SR:.2f}s) and {len(field)} field sounds.")
    print(f"Fastest caption {peak_cps:.2f} characters/s")


if __name__ == "__main__":
    main()
