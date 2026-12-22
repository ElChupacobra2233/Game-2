"""Check the archived cue banks *before* Godot can regenerate missing imports.

Only the Python standard library is needed on the packaging host. The deeper
signal tests in verify.py and Godot's resource/playback checks still apply.
"""
from __future__ import annotations

import argparse
import configparser
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
REVERSE = {"c3_carbon_danger_3": "c3_carbon_danger_2"}
DEPENDENCIES = {
    **REVERSE,
    "c4_ident_kitchen_0": "c4_ident_danger_0",
    "c4_ident_stockyard_0": "c4_ident_danger_0",
}


def digest(line):
    """Sign all script fields, including pronunciation, channel and delivery."""
    return hashlib.sha256(json.dumps(line, sort_keys=True).encode()).hexdigest()


def recording_frames(audio):
    """Read the last Vorbis sample position from a complete, single-stream file."""
    data = audio.read_bytes()
    page = sequence = 0
    while page + 27 <= len(data):
        header = data[page:page + 27]
        if (not header.startswith(b"OggS\0") or header[14:18] != data[14:18]
                or int.from_bytes(header[18:22], "little") != sequence):
            break
        # Each lacing byte is the size of one segment of the page payload.
        table = page + 27
        payload = table + header[26]
        end = payload + sum(data[table:payload])
        if end > len(data):
            break
        if page == 0:
            identification = data[payload:payload + 16]
            if not (end >= payload + 16 and header[5] & 2 and identification.startswith(b"\x01vorbis")
                    and identification[11:12] == b"\x01"
                    and int.from_bytes(identification[12:16], "little") == 24000):
                break
        if header[5] & 4:
            # A truncated last page can still contain a plausible duration.
            if end == len(data):
                return int.from_bytes(header[6:14], "little", signed=True)
            break
        sequence += 1
        page = end
    return 0


def check_import(path, resource):
    if not path.is_file():
        return "missing .ogg.import"
    settings = configparser.ConfigParser(interpolation=None)
    try:
        settings.read_string(path.read_text(encoding="utf-8"))
        remap = settings["remap"]
        deps = settings["deps"]
        if (remap["importer"] != '"oggvorbisstr"' or remap["type"] != '"AudioStreamOggVorbis"'
                or settings["params"]["loop"] != "false"):
            return "incorrect or looping Vorbis import"
        if (deps["source_file"] != json.dumps(resource)
                or deps["dest_files"] != "[" + remap["path"] + "]"
                or not remap["path"].startswith('"res://.godot/imported/' + Path(resource).name + "-")):
            return "import points to the wrong recording"
    except (configparser.Error, KeyError, UnicodeError):
        return "invalid .ogg.import"
    return None


def check_bank(root, folder, manifest, scenes, errors):
    bank = root / "game/sound" / folder
    takes = json.loads((root / "tools/audio" / manifest).read_text(encoding="utf-8"))
    expected = set()
    for scene, lines in scenes.items():
        if not re.fullmatch("[a-z0-9_]+", scene) or not lines:
            errors.append(f"{folder}: invalid or empty scene {scene}")
            continue
        for index, line in enumerate(lines):
            key = f"{scene}_{index}"
            expected.add(key)
            audio = bank / (key + ".ogg")
            entry = takes.get(key)
            if not audio.is_file():
                errors.append(f"{folder}/{key}: missing .ogg")
            elif (frames := recording_frames(audio)) <= 0:
                errors.append(f"{folder}/{key}: invalid Ogg Vorbis recording, expected complete 24 kHz mono")
            elif entry and frames != entry.get("frames"):
                errors.append(f"{folder}/{key}: wrong frame count for {manifest}")
            reason = check_import(audio.with_suffix(".ogg.import"), f"res://sound/{folder}/{key}.ogg")
            if reason:
                errors.append(f"{folder}/{key}: {reason}")
            if not entry:
                errors.append(f"{folder}/{key}: missing from {manifest}")
                continue
            if entry.get("source") != digest(line) or entry.get("speaker") != line["speaker"]:
                errors.append(f"{folder}/{key}: stale script signature in {manifest}")
            if key in DEPENDENCIES:
                source = bank / (DEPENDENCIES[key] + ".ogg")
                if source.is_file() and entry.get("dependency") != hashlib.sha256(source.read_bytes()).hexdigest():
                    errors.append(f"{folder}/{key}: stale replay of {DEPENDENCIES[key]}")
    for extra in sorted(takes.keys() - expected):
        errors.append(f"{folder}/{extra}: obsolete entry in {manifest}")
    for suffix in (".ogg", ".ogg.import"):
        for item in sorted(bank.glob("*" + suffix)):
            if item.name.removesuffix(suffix) not in expected:
                errors.append(f"{folder}/{item.name}: no matching script entry")
    return len(expected)


def check_line(root, errors):
    """The far end of an open line is synthesised. Its manifest names script and licence."""
    bank = root / "game/sound/line"
    takes = json.loads((root / "tools/audio/line_takes.json").read_text(encoding="utf-8"))
    for key, entry in takes.items():
        audio = bank / (key + ".ogg")
        if not audio.is_file():
            errors.append(f"line/{key}: missing .ogg")
        elif recording_frames(audio) <= 0:
            errors.append(f"line/{key}: invalid Ogg Vorbis recording, expected complete 24 kHz mono")
        elif (recording_frames(audio) != entry.get("frames")
                or hashlib.sha256(audio.read_bytes()).hexdigest() != entry.get("sha256")):
            errors.append(f"line/{key}: does not match line_takes.json")
        reason = check_import(audio.with_suffix(".ogg.import"), f"res://sound/line/{key}.ogg")
        if reason:
            errors.append(f"line/{key}: {reason}")
        if not entry.get("licence") or not (root / str(entry.get("source", "?"))).is_file():
            errors.append(f"line/{key}: no source or licence in line_takes.json")
    for suffix in (".ogg", ".ogg.import"):
        for item in sorted(bank.glob("*" + suffix)):
            if item.name.removesuffix(suffix) not in takes:
                errors.append(f"line/{item.name}: missing from line_takes.json")
    return len(takes)


def check_field(root, errors):
    """Sounds of the place with a register entry. It names their script and licence."""
    takes = json.loads((root / "tools/audio/field_takes.json").read_text(encoding="utf-8"))
    for key, entry in takes.items():
        audio = root / "game/sound/field" / (key + ".ogg")
        if not audio.is_file():
            errors.append(f"field/{key}: missing .ogg")
        elif (frames := recording_frames(audio)) <= 0:
            errors.append(f"field/{key}: invalid Ogg Vorbis recording, expected complete 24 kHz mono")
        elif frames != entry.get("frames") or hashlib.sha256(audio.read_bytes()).hexdigest() != entry.get("sha256"):
            errors.append(f"field/{key}: does not match field_takes.json")
        reason = check_import(audio.with_suffix(".ogg.import"), f"res://sound/field/{key}.ogg")
        if reason:
            errors.append(f"field/{key}: {reason}")
        if not entry.get("licence") or not (root / str(entry.get("source", "?"))).is_file():
            errors.append(f"field/{key}: no source or licence in field_takes.json")


def inventory(root, edition):
    errors = []
    check_field(root, errors)
    script = json.loads((root / "game/sim/lines.json").read_text(encoding="utf-8"))
    coda = json.loads((root / "game/sound/coda.json").read_text(encoding="utf-8"))
    total = check_bank(root, "vo", "takes.json", script, errors)
    total += check_bank(root, "coda", "coda_takes.json", coda, errors)
    total += check_line(root, errors)
    if edition == "extended":
        campaign = json.loads((root / "game/campaign/lines.json").read_text(encoding="utf-8"))
        for shared in script.keys() & campaign.keys():
            if campaign.pop(shared) != script[shared]:
                errors.append(f"campaign: conflicting script for {shared}")
        total += check_bank(root, "campaign/vo", "campaign_takes.json", campaign, errors)
    return total, errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--edition", choices=("demo", "extended"))
    args = parser.parse_args()
    full = (args.root / "game/campaign").exists() or (args.root / "game/sound/campaign/vo").exists()
    edition = args.edition or ("extended" if full else "demo")
    try:
        total, errors = inventory(args.root, edition)
    except (OSError, ValueError, KeyError) as error:
        parser.exit(1, f"Audio inventory: {error}\n")
    if errors:
        print(*errors, sep="\n", file=sys.stderr)
        parser.exit(1, f"Audio inventory: {len(errors)} problems in {edition}.\n")
    print(f"Audio inventory: {total} {edition} recordings, script signatures and imports.")


if __name__ == "__main__":
    main()
