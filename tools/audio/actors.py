"""Bake synthetic scratch performances. No model, inference, or network in-game."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
from functools import cached_property
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "game/sim/lines.json"
MODEL = {
    "kokoro-v1.0.onnx": "beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a",
    "voices-v1.0.bin": "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d",
}

# Style blends create a distinct ensemble. Never use recordings of real people.
ACTORS = {
    "Cal": (0.965, {"am_michael": .53, "am_fenrir": .26, "am_liam": .21}),
    "Vega": (0.925, {"am_onyx": .51, "am_echo": .28, "am_adam": .21}),
    "Kit": (1.01, {"am_puck": .47, "am_eric": .33, "am_echo": .20}),
    "Ora": (0.95, {"af_kore": .58, "af_sarah": .26, "af_river": .16}),
    "Lenora": (1.005, {"af_heart": .51, "af_bella": .30, "af_sarah": .19}),
    "Ruth": (0.89, {"af_sky": .34, "af_kore": .42, "af_nicole": .24}),
    "Tess": (1.08, {"af_bella": .62, "af_jessica": .17, "af_heart": .21}),
    "You": (0.86, {"af_nicole": .62, "af_heart": .24, "af_kore": .14}),
}
ACTORS["Operator"] = ACTORS["You"]
SR = 24000


def cue_sheet():
    for scene, lines in json.loads(SCRIPT.read_text()).items():
        for i, line in enumerate(lines):
            yield scene, i, line


def performance(scene, line):
    speaker = line["speaker"]
    speed, blend = ACTORS[speaker]
    text = line.get("say") or line["text"]
    text = text.replace("’", "'").replace("…", "...").replace("—", ", ")
    text = re.sub(r"\[[^\]]*\]", "", text).strip()
    if scene == "bus_river":
        speed = 1.105 if "!" in text else .985
        text = text.replace("! ", "!\n")
        text = text.replace("Oh God", "Oh, God").replace("Please, ", "Please!\n")
        text = text.replace("Sweetheart, ", "Sweetheart... ")
    elif scene == "booth":
        speed = .934
        text = text.replace("It's Cal. ", "It's Cal... ").replace("Ridge. ", "Ridge... ")
    elif scene == "bus_saved":
        speed = 1.015
        text = text.replace("All nine. ", "All nine... ")
    elif scene == "relay_advice":
        speed = .954
    elif scene == "relay_shock":
        speed = 1.125 if "!" in text else .995
    elif scene == "relay_grief":
        speed = .85
        text = text.replace("Bellwether, ", "Bellwether... ")
    elif scene == "fire_safe":
        speed = .98
    elif scene == "bus_lost":
        speed = .88
    return text, speed, blend


class Studio:
    def __init__(self, folder):
        self.folder = folder
        (folder / "dry").mkdir(exist_ok=True)

    @cached_property
    def tts(self):
        from kokoro_onnx import Kokoro
        import onnxruntime as ort
        for name, check in MODEL.items():
            with open(self.folder / name, "rb") as f:
                if hashlib.file_digest(f, "sha256").hexdigest() != check:
                    raise ValueError(f"Unexpected model version for {name}")
        options = ort.SessionOptions()
        options.inter_op_num_threads = 1
        options.intra_op_num_threads = 2
        options.add_session_config_entry("session.intra_op.allow_spinning", "0")
        session = ort.InferenceSession(str(self.folder / "kokoro-v1.0.onnx"), options,
                                       providers=["CPUExecutionProvider"])
        return Kokoro.from_session(session, str(self.folder / "voices-v1.0.bin"))

    def take(self, scene, line):
        if not line["speaker"]:
            return None
        text, speed, blend = performance(scene, line)
        key = hashlib.sha256(json.dumps([text, speed, blend]).encode()).hexdigest()
        output = self.folder / "dry" / f"{key}.wav"
        if output.exists():
            return sf.read(output)[0]
        voice = sum(self.tts.get_voice_style(k) * v for k, v in blend.items())
        takes = []
        for phrase in text.splitlines():
            if not phrase.strip():
                continue
            raw, sr = self.tts.create(phrase, voice, speed=speed, lang="en-us")
            assert sr == SR
            if takes:
                takes.append(np.zeros(round(sr * .083)))
            takes.append(raw)
        audio = np.concatenate(takes)
        if np.std(audio) < .002 or len(audio) < .15 * SR:
            raise ValueError(f"Empty take for {text}")
        temp = output.with_suffix(f".{os.getpid()}.wav")
        sf.write(temp, audio, SR, subtype="FLOAT")
        os.replace(temp, output)
        print(f"{scene}  {len(audio) / SR:.2f}s  {line['speaker']}  {text[:50]}", flush=True)
        return audio


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("models", type=Path)
    args = p.parse_args()
    studio = Studio(args.models)
    for scene, _, line in cue_sheet():
        studio.take(scene, line)
