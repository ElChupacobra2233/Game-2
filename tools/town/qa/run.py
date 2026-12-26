#!/usr/bin/env python3
"""All stages of the night in the town that need no picture, one after the other.

    python3 tools/town/qa/run.py              all of them, five to ten minutes
    python3 tools/town/qa/run.py NAME ...     these
    python3 tools/town/qa/run.py --list       names and commands

A stage passes with exit code 0 and no error text in its log, as in tools/qa/stages.py.
Each has a profile of its own and leaves its log in build/qa/town. Import the project
first. The stage with a picture is tools/town/qa/first_look.sh.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[3]
GODOT = [os.environ.get("GODOT", "godot"), "--headless", "--path", "game", "-s"]
FAULT = re.compile(r"SCRIPT ERROR:|ERROR:|[Ll]eaked at exit|Missing station sound|No recorded take|Unknown station effect")
# The engine's test makes these mistakes on purpose and counts that all four are reported.
PROVOKED = {"engine": ("There is no scene called nowhere", "There is no phone called green", "cross out: never written",
                       "Nobody can hear red, the line is not open")}
# Without a picture the engine puts something in the place of the renderer whose lists are not made for two threads. When a
# place is loaded behind the running game, a material, a mesh or a texture gets lost there now and then: one line, or a chain of them
# that begins in the engine's own lists, or nothing but a few left over at the end. The real renderer locks its lists;
# stand_in.gd shows both. Up to LOST of them say nothing about the game.
LOST = 3
LISTS, STAND_IN = "(./core/templates/rid_owner.h:", re.compile(r"\((\./)?servers/rendering/dummy/")
ALONE = re.compile(r'Parameter "(material|t)" is null\.')  # "t" is a texture.
TRACE = re.compile(r"\s+(at: |GDScript backtrace|\[\d+\] )")
LEFT = re.compile(r"ERROR: (\d+) RID allocations of type '\w*RendererDummy\w*Dummy(?:Material|Mesh|Texture)\w*' were leaked at exit")
# A program that is gone before its test has come to the end leaves with 0 as well. So every stage has to say how it went.
VERDICT = re.compile(r"  ok\b|\b0 (faults|failures|wrong|empty)\b|^\d+ shaders$")


def heard(text):
    """The lines of a log that are not empty, without what only the stand-in for the renderer has lost."""
    lines = [line for line in text.splitlines() if line.strip()]

    def error(i):
        """Where in the engine the error in line i comes from, from where in the game, and the line after all that."""
        end = i + 1
        while end < len(lines) and TRACE.match(lines[end]):
            end += 1
        known = i < len(lines) and lines[i].startswith("ERROR: ") and end > i + 1
        return lines[i + 1] if known else "", lines[i + 2:end], end

    lost, gone, i = 0, set(), 0
    while i < len(lines):
        where, trace, end = error(i)
        if LISTS in where or STAND_IN.search(where) and ALONE.search(lines[i]):
            lost += 1
            gone.add(i)
            while LISTS in where:  # What follows at once from the same place in the game is about the same thing.
                there, again, after = error(end)
                if again != trace or LISTS not in there and not STAND_IN.search(there):
                    break
                gone.add(end)
                end = after
        i = end
    if lost > LOST:
        return lines
    gone |= {i for i, line in enumerate(lines) if (left := LEFT.match(line)) and int(left[1]) <= LOST}
    return [line for i, line in enumerate(lines) if i not in gone]


STAGES = {
    "notes": [sys.executable, "tools/town/qa/notes.py"],
    "pictures": [sys.executable, "tools/town/qa/pictures.py"],
    "lines": [sys.executable, "tools/town/lines.py", "--check"],
    "shaders": [*GODOT, "../tools/town/qa/shaders.gd"],
    "engine": [*GODOT, "../tools/town/test_story.gd"],
    "night": [*GODOT, "../tools/town/qa/night.gd"],
    "story": [sys.executable, "tools/town/qa/story.py"],  # After the night, which says what is heard.
    "direction": [*GODOT, "../tools/town/qa/moments.gd", "--", "direction"],
    "time": [*GODOT, "../tools/town/qa/moments.gd", "--", "time"],
    # Sixty ticks to the second as in the game, without waiting for the clock on the wall.
    "look": [*GODOT[:2], "--fixed-fps", "60", *GODOT[2:], "../tools/town/test_look.gd"],
    "travel": [*GODOT, "../tools/town/qa/travel.gd"],
    "warm": [*GODOT, "../tools/town/qa/warm.gd"],
    # What only a real graphics card does before the title and before a place.
    "rehearse": [*GODOT[:2], "--fixed-fps", "60", "--audio-driver", "Dummy", *GODOT[2:], "../tools/town/qa/rehearse.gd", "--", "--rehearse"],
    "pins": [*GODOT, "../tools/map/town_pins.gd"],
    "held": [*GODOT, "../tools/town/test_held.gd"],
    "blows": [*GODOT[:2], "--fixed-fps", "60", "--audio-driver", "Dummy", *GODOT[2:], "../tools/town/cells/blows.gd"],
    "knife": [*GODOT[:2], "--fixed-fps", "60", "--audio-driver", "Dummy", *GODOT[2:], "../tools/town/house/knife.gd"],
    "axe": [*GODOT[:2], "--fixed-fps", "60", "--audio-driver", "Dummy", *GODOT[2:], "../tools/town/school/axe.gd"],
    "wheel": [*GODOT[:2], "--fixed-fps", "60", "--audio-driver", "Dummy", *GODOT[2:], "../tools/town/ride/faults.gd"],
}


def main():
    if "--list" in sys.argv:
        for name, call in STAGES.items():
            print(f"{name:12}{' '.join(call)}")
        return 0
    unknown = [name for name in sys.argv[1:] if name not in STAGES]
    if unknown:
        sys.exit("unknown stages: " + " ".join(unknown))
    logs = ROOT / "build/qa/town"
    logs.mkdir(parents=True, exist_ok=True)
    failed, ran = [], 0
    for name in sys.argv[1:] or STAGES:
        if name == "notes" and not (ROOT / ".git").exists():
            print(f"{name:12}only in a checkout, not run")
            continue
        ran += 1
        home, start = pathlib.Path(tempfile.mkdtemp(prefix="hwh-")), time.monotonic()
        env = dict(os.environ)
        env.pop("HWH_OLD_NIGHTS", None)
        for kind in ("data", "config", "cache"):
            (home / kind).mkdir()
            env["XDG_" + kind.upper() + "_HOME"] = str(home / kind)
        log = logs / (name + ".log")
        with log.open("wb") as out:
            try:
                code = subprocess.run(STAGES[name], cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT, timeout=900).returncode
            except subprocess.TimeoutExpired:
                code = 124
        shutil.rmtree(home, ignore_errors=True)
        lines = heard(log.read_text(errors="replace"))
        faults = [line for line in lines if FAULT.search(line) and not any(each in line for each in PROVOKED.get(name, ()))]
        said = any(VERDICT.search(line.strip()) for line in lines[-3:])
        good = code == 0 and not faults and said
        print(f"{name:12}{'PASS' if good else 'FAIL'}  {time.monotonic() - start:4.0f} s   {lines[-1].strip()[:150] if lines else ''}", flush=True)
        if not good:
            failed.append(name)
            for line in (faults[:4] or lines[-8:-1]):
                print("      " + line[:200], flush=True)
            if code == 0 and not said:
                print("      it ended before it said how it went", flush=True)
    print(f"TOWN  {'NOT OK: ' + ' '.join(failed) if failed else 'ok'}  {ran - len(failed)} of {ran} stages passed")
    return 1 if failed or not ran else 0


if __name__ == "__main__":
    sys.exit(main())
