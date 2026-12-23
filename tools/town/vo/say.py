"""Speak new lines in the cast of High Water Hotline.

    venv/bin/python say.py lines.json out

lines.json is a list of lines as in game/campaign/lines.json, each with an id:

    [{"id": "c2_lamp_0", "speaker": "Kit", "text": "Leave the lamp on, would you?",
      "say": "Leave the lamp on, would you?", "delivery": "tired", "channel": "phone"}]

say, delivery and channel may be left out. Every line goes through the project's own actors.py
and mix.py and becomes out/<id>.ogg, levelled and with the sound of its channel. out/takes.json
has the entries for the project's manifest. Four lines are read at a time, --jobs changes that.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
import zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = Path(os.environ.get("HOTLINE") or HERE.parents[2])  # The checkout whose tools and scripts are used.
MODELS = Path("models")  # Beside you, never in the repository.
sys.dont_write_bytecode = True  # The project is only read.
sys.path.insert(0, str(PROJECT / "tools/audio"))

import actors  # noqa: E402
import mix  # noqa: E402
from parselmouth import praat  # noqa: E402
from verify import inspect  # noqa: E402

# The model that make_models.py builds. actors.py knows the hash of another export of the
# same weights, so the expected one is set here, in memory.
MODEL = "9773998debb159bccfbfa0b0f91cc233f8c463182065463afe841f3e6b8b919c"
DELIVERIES = {"", "urgent", "panic", "tired", "grief", "relief", "whisper"}
CHANNELS = {"", "phone", "radio", "tape", "local"}
FIELDS = {"id", "speaker", "text", "say", "delivery", "channel"}


def open_studio(models):
    actors.MODEL["kokoro-v1.0.onnx"] = MODEL
    studio = mix.Studio(models)
    # Load the model before several readers ask for it. The voices are a zip file that numpy
    # opens again for every name, which goes wrong when two readers do it at once.
    studio.tts.voices = dict(studio.tts.voices)
    return studio


def check(lines):
    seen = set()
    for line in lines:
        key = line.get("id", "")
        wrong = None
        if not re.fullmatch(r"[a-z0-9_]+", key) or key in seen:
            wrong = "an id of its own in small letters, digits and _"
        elif line.get("speaker") not in actors.ACTORS:
            wrong = "a speaker out of " + ", ".join(actors.ACTORS)
        elif not line.get("text", "").strip():
            wrong = "a text"
        elif line.get("delivery", "") not in DELIVERIES or line.get("channel", "") not in CHANNELS:
            wrong = f"a delivery out of {sorted(DELIVERIES - {''})} and a channel out of {sorted(CHANNELS - {''})}"
        elif set(line) - FIELDS:
            wrong = f"no {sorted(set(line) - FIELDS)}"
        if wrong:
            raise SystemExit(f"{key or line}: needs {wrong}")
        seen.add(key)


def scenes():
    """The scenes of the demo and the coda. Some of them have a treatment of their own."""
    return {scene for script in (actors.SCRIPT, actors.CODA) for scene in json.loads(script.read_text())}


def scene_of(key, known):
    """The id without its number. A scene the project does not know gets the campaign's treatment."""
    scene = re.sub(r"_\d+$", "", key)
    return scene if scene in known or scene.startswith(mix.CHAPTERS) else "c2_" + scene


def speak(studio, lines, out, jobs=4):
    """Yield the id, the manifest entry and the finished samples of each line, in order.

    A line that fails comes without an entry and with the reason instead of the samples.
    """
    mix.DUBS = mix.LONG_DUBS = mix.CODA_DUBS = out
    known = scenes()
    with ThreadPoolExecutor(jobs) as readers:
        reads, queue = {}, []
        for item in lines:
            line = {field: value for field, value in item.items() if field != "id"}
            scene = scene_of(item["id"], known)
            words = json.dumps(actors.performance(scene, line))
            if words not in reads:
                reads[words] = readers.submit(studio.take, scene, line)
            queue.append((scene, item["id"], line, reads[words]))
        # The mixer draws its noise from one shared generator, so it takes one line after the other.
        for scene, key, line, read in queue:
            try:
                read.result()
                # Praat draws random numbers of its own when it stretches unvoiced sounds.
                praat.run(f"random_initializeWithSeedUnsafelyButPredictably ({zlib.crc32(key.encode())})")
                entry = mix.mix(studio, scene, key, line)
                result = inspect(out / f"{key}.ogg")
            except Exception as error:
                entry, result = None, error
            yield key, entry, result


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("lines", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--models", type=Path, default=MODELS)
    parser.add_argument("--jobs", type=int, default=4, help="Lines read at the same time")
    options = parser.parse_args()
    lines = json.loads(options.lines.read_text())
    check(lines)
    start = time.perf_counter()
    studio = open_studio(options.models)
    ready = time.perf_counter()
    options.out.mkdir(parents=True, exist_ok=True)
    listing = options.out / "takes.json"
    takes = json.loads(listing.read_text()) if listing.exists() else {}
    seconds, failed = 0., []
    for key, entry, result in speak(studio, lines, options.out, options.jobs):
        if not entry:
            failed.append(key)
            print(f"{key} FAILED: {result!r}", flush=True)
            continue
        takes[key] = entry
        mix.save_manifest(listing, takes)
        seconds += len(result) / actors.SR
        print(f"{options.out / key}.ogg  {len(result) / actors.SR:.2f}s", flush=True)
    took = time.perf_counter() - ready
    print(f"{len(lines) - len(failed)} of {len(lines)} lines, {seconds:.1f}s of sound in {took:.1f}s, "
          f"{took / max(1, len(lines)):.2f}s a line, after {ready - start:.1f}s to load the model")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    main()
