"""Write private actor sheets with dialogue context, decisions and take names.

Run from the project root with a destination outside game/. A full script
requires --campaign. The coda and opening are always included. No actor files
are read unless a directory is supplied explicitly through --performances.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path

from actors import ROOT, SCRIPT, CAMPAIGN, CODA
from dsp import SR
from mix import MANIFEST, LONG_MANIFEST, CODA_MANIFEST, digest, dry_take, route


def context():
    """Translate choices into useful context for an actor reading alternate lines."""
    cases = json.loads((CAMPAIGN.parent / "cases.json").read_text())
    scenes = {}
    for case in cases:
        for label, moment in (("danger", "Original call from nine minutes ahead"),
                              ("safe", "Revised recording after a rescue"),
                              ("report", "Rescue reported at the deadline"),
                              ("loss", "Deadline passed without a rescue")):
            if case.get(label):
                scenes[case[label]] = (case["goal"], moment)
        for number, scene in case.get("calls", {}).items():
            scenes[scene] = (case["goal"], "The dispatcher dials " + number)
        for choice in case.get("choices", []):
            if choice.get("voice"):
                scenes[choice["voice"]] = (case["goal"], choice["label"])
    return scenes


DIRECTION = {
    "handover": "Tired. Speak as if the next dispatcher knows the job already.",
    "bus_river": "Speak over the water. Hope of rescue gives way to instructions for your daughter.",
    "bus_present": "The children are all accounted for. No reason to worry yet.",
    "bus_saved": "You keep checking the rearview mirror. Count the children again.",
    "bus_lost": "Use what is left of the connection.",
    "medic_blocked": "The patient is slipping away. Keep the message brief enough to help.",
    "relay_shock": "Warn dispatch about the live feed before the water reaches the cabinet.",
    "relay_grief": "Make the report despite what you have just seen.",
    "self": "Extremely close. Spend as little air as possible.",
    "coda_vega": "The good news lands first. Then recognize the person in the lot.",
    "coda_ora": "You keep your voice steady until you get to the word Honey.",
    "coda_present": "Answer a roll call almost under your breath.",
    "coda_old": "You have taken this exact call before. Be kind.",
}


def actor_name(speaker):
    # One performer plays both sides of the dispatcher's conversations.
    return "Dispatcher" if speaker in ("You", "Operator") else speaker


def adjacent(lines, index):
    if not 0 <= index < len(lines):
        return ""
    entry = lines[index]
    who = entry["speaker"] or "Room"
    return who + " — " + entry["text"]


def rows(campaign=False, performances=None):
    banks = [(SCRIPT, MANIFEST, "Opening"), (CODA, CODA_MANIFEST, "Aftermath")]
    scenarios = {}
    if campaign:
        scenarios = context()
        banks.append((CAMPAIGN, LONG_MANIFEST, "Campaign"))
    seen = set()
    for script, manifest, bank in banks:
        meta = json.loads(manifest.read_text()) if manifest.is_file() else {}
        for scene, lines in json.loads(script.read_text()).items():
            if scene in seen:
                continue
            seen.add(scene)
            situation, prompt = scenarios.get(scene, ("", ""))
            for index, entry in enumerate(lines):
                if not entry["speaker"]:
                    continue
                key = f"{scene}_{index}"
                record = meta.get(key, {})
                seconds = ""
                if record.get("source") == digest(entry):
                    seconds = f"{record['frames']/SR:.2f}"
                name = key + ".wav"
                status = "Recorded" if "recording" in record else "Scratch"
                if not seconds:
                    status = "Needs update" if record else "Unrecorded"
                if performances is not None:
                    wav = performances / name
                    if wav.exists():
                        dry_take(wav)
                        checksum = hashlib.sha256(wav.read_bytes()).hexdigest()
                        if checksum != record.get("recording"):
                            status = "Ready to mix"
                        elif not seconds:
                            status = "Review script change"
                        else:
                            status = "Mixed"
                    else:
                        status = "Missing dry recording"
                yield {
                    "actor": actor_name(entry["speaker"]), "character": entry["speaker"],
                    "file": name, "chapter": bank if bank != "Campaign" else scene[1],
                    "scene": scene, "situation": situation, "prompt": prompt,
                    "channel": route(scene, entry), "direction": DIRECTION.get(scene, entry.get("delivery", "")),
                    "preceding": adjacent(lines, index-1), "spoken": entry["text"],
                    "pronunciation": entry.get("say", ""), "following": adjacent(lines, index+1),
                    "reference_seconds": seconds, "status": status, "script_hash": digest(entry),
                }


def write(output, entries):
    roles = {}
    for row in entries:
        roles.setdefault(row["actor"], []).append(row)
    output.mkdir(parents=True, exist_ok=True)
    for who, lines in sorted(roles.items()):
        with (output / (who + ".csv")).open("w", newline="", encoding="utf-8-sig") as handle:
            sheet = csv.DictWriter(handle, fieldnames=lines[0])
            sheet.writeheader()
            sheet.writerows(lines)
        print(f"{who:12s} {len(lines):3d} lines")
    print(f"{len(roles)} performers, {sum(map(len, roles.values()))} distinct lines")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--campaign", action="store_true")
    parser.add_argument("--performances", type=Path)
    args = parser.parse_args()
    if args.output.resolve().is_relative_to(ROOT / "game"):
        parser.error("Keep private recording sheets out of public game exports")
    write(args.output, rows(args.campaign, args.performances))
