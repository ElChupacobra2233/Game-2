"""Optional local ASR audit. Review differences by ear. Results are never a pass gate."""
from __future__ import annotations

import argparse
from difflib import SequenceMatcher
import json
from pathlib import Path
import re

import numpy as np
from scipy import signal
import soundfile as sf

from actors import cue_sheet
from dsp import RES, SR


def letters(text):
    return re.sub("[^a-z]", "", text.lower())


def audit(model_path, only):
    from faster_whisper import WhisperModel
    whisper = WhisperModel(str(model_path), device="cpu", compute_type="int8",
                           cpu_threads=1, local_files_only=True)
    for scene, i, line in cue_sheet():
        if not line["speaker"]:
            continue
        key = f"{scene}_{i}"
        if only and key not in only and scene not in only:
            continue
        x, rate = sf.read(RES / "vo" / f"{key}.ogg")
        assert rate == SR
        x = signal.resample_poly(x, 2, 3).astype(np.float32)
        parts, _ = whisper.transcribe(x, language="en", beam_size=2, condition_on_previous_text=False)
        heard = " ".join(segment.text for segment in parts).strip()
        ratio = SequenceMatcher(None, letters(line["text"]), letters(heard)).ratio()
        print(f"{ratio:.3f} {key} | {line['text']} | {heard}", flush=True)
        yield {"id": key, "caption": line["text"], "decoded": heard, "ratio": ratio}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("model", type=Path, help="Path to the local faster-whisper-base.en model")
    p.add_argument("--only", nargs="+")
    p.add_argument("--review", type=Path, help="Write differences in order of increasing similarity")
    opts = p.parse_args()
    results = list(audit(opts.model, opts.only))
    if opts.review:
        differences = [item for item in results if item["ratio"] < 1.]
        differences.sort(key=lambda r: r["ratio"])
        opts.review.write_text(json.dumps(differences, indent=2) + "\n")
