"""Bake synthetic scratch performances. No model, inference, or network in-game."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
from functools import cached_property
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "game/sim/lines.json"
CAMPAIGN = ROOT / "game/campaign/lines.json"
CODA = ROOT / "game/sound/coda.json"
MANIFEST = Path(__file__).parent / "takes.json"
CODA_MANIFEST = Path(__file__).parent / "coda_takes.json"
LONG_MANIFEST = Path(__file__).parent / "campaign_takes.json"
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
    "June": (1.015, {"af_alloy": .42, "af_sarah": .28, "af_kore": .22, "af_heart": .08}),
    "Lyle": (.908, {"am_liam": .51, "am_eric": .18, "am_santa": .14, "am_michael": .17}),
    "Bea": (1.073, {"af_jessica": .41, "af_sarah": .29, "af_bella": .19, "af_nova": .11}),
    "Maris": (.938, {"af_heart": .37, "af_nova": .31, "af_river": .23, "af_nicole": .09}),
    "Ira": (.978, {"am_michael": .24, "am_onyx": .31, "am_fenrir": .28, "am_puck": .17}),
    # The 1965 recording has three callers and the supervisor at the other desk.
    "Pete": (.984, {"am_echo": .53, "am_fenrir": .29, "am_liam": .18}),
    "Wesley": (1.043, {"am_eric": .50, "am_puck": .27, "am_adam": .23}),
    "Glen": (.909, {"am_santa": .42, "am_onyx": .36, "am_michael": .22}),
    "Parr": (.941, {"af_aoede": .46, "af_river": .30, "af_kore": .24}),
}
ACTORS["Operator"] = ACTORS["You"]
SR = 24000


def route(scene, line):
    """Share monitoring and script directions with the recording sheets."""
    if line.get("channel"):
        return line["channel"]
    if scene in ("handover", "archive"):
        return "tape"
    if scene == "behind":
        return "local"
    if line["speaker"] in ("Tess", "Vega", "Lenora", "June", "Ira") or scene == "weather":
        return "radio"
    return "phone"


def cue_sheet(campaign=False, coda=False):
    script = CODA if coda else (CAMPAIGN if campaign else SCRIPT)
    demo = json.loads(SCRIPT.read_text()) if campaign else {}
    for scene, lines in json.loads(script.read_text()).items():
        if scene in demo:
            if lines != demo[scene]:
                raise ValueError(f"Campaign disagrees with the demo about {scene}")
            continue
        prefix = "coda_" if coda else ("c[2-6]_" if campaign else "")
        if not re.fullmatch(prefix + r"[a-z0-9_]+", scene):
            raise ValueError(f"Invalid scene identifier {scene}")
        for i, line in enumerate(lines):
            if not line["text"].strip() or not (line["speaker"] or line.get("cue")):
                raise ValueError(f"Missing caption or sound at {scene}_{i}")
            if line["speaker"] and line["speaker"] not in ACTORS:
                raise ValueError(f"Unknown speaker at {scene}_{i}")
            if line.get("delivery", "") not in ("","urgent","panic","tired","grief","relief","whisper"):
                raise ValueError(f"Unknown delivery at {scene}_{i}")
            if line.get("channel", "") not in ("","radio","tape","local","phone"):
                raise ValueError(f"Unknown channel at {scene}_{i}")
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
    elif scene == "ridge_access":
        # Lenora remembers the joke, then sets out the limits on foot.
        text = text.replace("top. We", "top... We").replace("both windows", "BOTH windows")
        text = text.replace("across. No", "across.\nNo")
    elif scene == "relay_advice":
        speed = .954
    elif scene in ("relay_guide", "relay_fire_detour"):
        # Leave time to hear the estimates against the radio carrier.
        speed = .989
    elif scene == "relay_detour_late":
        speed = 1.043
        text = text.replace("breaker. ", "breaker!\n")
    elif scene == "relay_shock":
        speed = 1.125 if "!" in text else .995
    elif scene == "relay_grief":
        speed = .85
        text = text.replace("Bellwether, ", "Bellwether... ")
    elif scene == "fire_safe":
        speed = .98
    elif scene == "bus_lost":
        speed = .88
    elif scene == "coda_vega":
        speed = .899
        text = text.replace("Listen, I", "Listen. I").replace("lot. If", "lot...\nIf")
    elif scene == "coda_ora":
        speed = .907
        # Leave a breath before Ora repeats the last thing the girl told her.
        text = text.replace("sleep. Says", "sleep.\nSays")
    elif scene == "coda_present":
        speed = 1.036
    elif scene == "c3_sign_safe":
        # The E fell off the sign. Let Bea read the three remaining letters.
        text = text.replace("AST RIDGE", "A. S. T. Ridge")
    elif scene == "c3_tower_report":
        # Separate the two counts so "gloves" survives the patrol radio filter.
        speed = .875
        text = text.replace("two gloves and", "two gloves, and")
    elif scene == "c3_tower_leads":
        # A patch cable. Keep the long vowel distinct through the line filter.
        text = text.replace("old lead", "old leed")
    elif scene == "c3_masons_safe" and "Mrs. Dunn" in text:
        # A period after the title made Lenora stop before the surname.
        text = text.replace("Mrs. Dunn", "Missus Dunn")
        speed *= .946
    elif scene == "c3_check_counter_0":
        # Let Bea finish the name before she explains the promise.
        text = text.replace("Nell took one. ", "Nell took one.\n")
    elif scene == "c3_check_counter_1":
        # Use the long final vowel in "pennies" and hold before the memory.
        text = text.replace("pennies. ", "penny's.\n")
    elif scene == "c3_dub_line2":
        # Hold the surname clear of the following sentence on the cassette.
        text = text.replace("Du. ", "Du.\n")
    elif scene == "c3_dub_desk3":
        # Answer Glen first, then turn to Ruth.
        text = text.replace("forty-six. ", "forty-six.\n")
    elif scene == "c4_check_lenora_0":
        text = text.replace("van. He", "van.\nHe")
    elif scene == "c4_ident_test":
        text = text.replace("twice. Both", "twice.\nBoth")
    elif scene == "c6_readback":
        text = text.replace("Ríos. ", "Ríos.\n")
    elif scene == "c4_return_danger" and "!" in text:
        # June must be intelligible over the actuator. Give the gate name space.
        speed = .891
        text = text.replace("South? ", "South?\n")
    elif scene == "c5_hush_danger" and "floorboards" in text:
        speed = .922
        text = text.replace("going under", "going, under")
    elif scene == "c6_live_hold":
        # Wait for the operator to check the cord. Group the time as
        # "three twenty-five", then give the seconds separately.
        text = text.replace("siren, leave", "siren... leave")
        text = text.replace("twenty-five and", "twenty-five... and")
    delivery = line.get("delivery", "")
    speed *= {"urgent": 1.065, "panic": 1.08, "whisper": .89,
              "tired": .914, "grief": .882, "relief": .987}.get(delivery, 1.)
    if delivery == "panic":
        text = text.replace("! ", "!\n")
    if scene == "c6_last_sacrifice" and "do it unless" in text:
        # Separate the T from the following vowel without changing the caption.
        text = text.replace("do it unless", "do it, unless")
        speed *= 1.04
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
        # Script and cue sheets also run on machines without the studio installed.
        import numpy as np
        import soundfile as sf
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
    bank = p.add_mutually_exclusive_group()
    bank.add_argument("--campaign", action="store_true")
    bank.add_argument("--coda", action="store_true")
    p.add_argument("--only", nargs="+", default=[])
    args = p.parse_args()
    studio = Studio(args.models)
    for scene, i, line in cue_sheet(args.campaign, args.coda):
        if args.only and not {scene, f"{scene}_{i}", scene.split("_")[0]}.intersection(args.only):
            continue
        studio.take(scene, line)
