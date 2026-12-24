#!/usr/bin/env python3
"""The words of the night: is everything written that is said, said that is written, and recorded?

    python3 tools/town/qa/story.py             what is wrong now, and what is still to come
    python3 tools/town/qa/story.py --release   nothing may be still to come
    python3 tools/town/qa/story.py --list      name every scene and every recording that is still to come

Wrong at any time: a script asks for a scene that nobody has written, lines.json is
older than the script, a recording speaks other words than the line has by now, or
one is committed without its .import, so that Godot does not know it. Still to come,
and only wrong for a release: a line without a recording, a scene that nobody says, a
place without a script.
The last line is STORY  ok or STORY  NOT OK, and the exit code follows it.
"""
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/town"))
import lines  # noqa: E402  the lead's maker of lines.json, which knows how a script names a scene

TOWN = ROOT / "game/town"
NEW = ROOT / "game/sound/town/vo"
OLD = ROOT / "game/sound/vo"
HEARD = ROOT / "build/qa/town/heard.json"  # What the clumsy players have heard, by night.gd here.
VOICE = re.compile(r"\[.*\] “(.+)”")
PLACES = ["yard", "ride", "poles", "school", "house", "motel", "cells", "kit", "exchange"]
NOT_OURS = ("/blank/", "/sample/", "/clothtest/", "sample_night")


def scripts():
    return [path for path in sorted(TOWN.rglob("*.gd")) if not any(word in path.as_posix() for word in NOT_OURS)]


def source(path):
    return path.read_text(encoding="utf-8") if path.exists() else "town/blank/stand_in.gd"


def said(scenes):
    """Scenes that some script can say: by name, by the beginning of a name, or because somebody has heard them."""
    words, begun = set(), set()
    for path in scripts():
        text = "\n".join(line for line in path.read_text(encoding="utf-8").splitlines() if not line.lstrip().startswith("#"))
        words |= set(re.findall(r"\"([a-z0-9_]+)\"", text))
        # Also the first half of ("walk_lost_" if lost(who) else "walk_")+who.
        begun |= set(re.findall(r"\"([a-z0-9]+_(?:[a-z0-9]+_)*)\"\s*(?:\+|%|if\b)", text))
    heard = set(json.loads(HEARD.read_text(encoding="utf-8"))) if HEARD.exists() else set()
    return {name for name in scenes if name in words or name in heard or any(name.startswith(start) for start in begun)}


def main():
    wrong, to_come = [], []
    # A gray room stands in for a place that is not built yet. It goes, and its words with it.
    gray = [place for place in PLACES if "town/blank/stand_in.gd" in source(TOWN / place / "place.gd")]
    old = json.loads(lines.OLD.read_text(encoding="utf-8"))
    scenes = lines.read(lines.SCRIPT, old, wrong)
    lines.borrow(scenes, old, wrong)
    asked, _words = lines.asked_for(scenes.keys() | old.keys())
    for name, where in asked.items():
        if any(word in where for word in ("/blank/", "sample")):
            continue
        known = any(scene.startswith(name) for scene in scenes) if name.endswith("_") else name in scenes or name in old
        if not known:
            line = f"{where} asks for {name}, which nobody has written"
            (to_come if any(f"/{place}/place.gd" in where for place in gray) else wrong).append(line)
    if not lines.OUT.exists() or lines.OUT.read_text(encoding="utf-8") != lines.write(scenes):
        wrong.append("game/town/lines.json is older than docs/town/night.txt. Run tools/town/lines.py")

    takes = NEW / "takes.json"
    takes = json.loads(takes.read_text(encoding="utf-8")) if takes.exists() else {}
    unrecorded, fresh, sounds = [], [], set()
    committed = None  # A copy that package.py has made is a commit as a whole.
    if (ROOT / ".git").exists():
        committed = set(subprocess.run(["git", "ls-files", "game/sound"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.split("\n"))
    spoken = {}
    for row in (row for rows in scenes.values() for row in rows):
        # A voice in square brackets is speech too, and recorded: [A child, to the left.] “Here.”
        words = VOICE.fullmatch(row["text"]) if not row["speaker"] else None
        if row["speaker"] or words:
            spoken[row["id"]] = {**row, "text": words[1]} if words else row
        # Any other sound may have a take of its own under the name of its row.
        elif (NEW / f"{row['id']}.ogg").exists():
            sounds.add(row["id"])
    for name, row in spoken.items():
        here = next((folder / f"{name}.ogg" for folder in (NEW, OLD) if (folder / f"{name}.ogg").exists()), None)
        if here is None:
            unrecorded.append(name)
            continue
        if not pathlib.Path(f"{here}.import").exists():
            # Fresh from the recorder it has none before the next import. Committed without one it is lost.
            if committed is None or here.relative_to(ROOT).as_posix() in committed:
                wrong.append(f"{here.relative_to(ROOT)} is committed without its .import")
            else:
                fresh.append(name)
        take = takes.get(name)
        if take and take.get("text", row["text"]) != row["text"]:
            wrong.append(f"{name} was recorded as \"{take['text']}\" and is now \"{row['text']}\"")
        if take and row["speaker"] and take.get("speaker", row["speaker"]) != row["speaker"]:
            wrong.append(f"{name} was recorded by {take['speaker']} and belongs to {row['speaker']}")
    for path in sorted(NEW.glob("*.ogg")):
        if path.stem not in spoken and path.stem not in sounds:
            to_come.append(f"{path.relative_to(ROOT)} belongs to no line any more")

    silent = [name for name in scenes if name not in said(scenes)]
    if unrecorded:
        to_come.append(f"{len(unrecorded)} of {len(spoken)} spoken lines have no recording")
    if fresh:
        to_come.append(f"{len(fresh)} fresh recordings are not imported yet")
    if silent:
        to_come.append(f"{len(silent)} of {len(scenes)} scenes are said by nobody")
    if gray:
        to_come.append("only a gray room yet: " + ", ".join(gray))
    if silent and not HEARD.exists():
        to_come.append("the clumsy players have not run yet (tools/town/qa/night.gd), so a scene may be named here that is heard")
    if "--list" in sys.argv:
        print("Without a recording:", " ".join(unrecorded) or "none")
        print("Said by nobody:", " ".join(silent) or "none")
    for line in wrong:
        print("  wrong:", line)
    for line in to_come:
        print("  to come:", line)
    bad = bool(wrong) or "--release" in sys.argv and bool(to_come)
    print(f"STORY  {'NOT OK' if bad else 'ok'}  {len(scenes)} scenes, {len(spoken)} spoken lines, {len(wrong)} wrong, {len(to_come)} kinds of things to come")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
