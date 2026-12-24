#!/usr/bin/env python3
"""Is a place finished? Each of the nine alone, without the station.

    python3 tools/town/qa/places.py [PLACE ...] [--release] [--look]

For every place that is more than a gray room:
  files   no more than 45 MB, every import note and script name there, nothing big in a
          preload (it would stay in memory for the whole night), a README beside the tool
  walk    tools/town/PLACE/walk.txt runs through without a fault. It has to save and load
          on the way, and to leave the place. What the night has to know before that stands
          in one of its notes as --flags=a,b
  floor   nowhere a hole that she can fall into, every way out can be walked into
  cost    no more than 160,000 triangles, 500 draws from where the walk asks for them, and
          60 MB on the graphics card beside what the game holds there anyway (video.gd)
With --look also first_look.sh, two more minutes for each. Gray rooms are only counted, with
--release they are wrong. It needs a display (:44 if DISPLAY names none), 1.5 GB and one to
five minutes for each place. The last line is PLACES  ok or PLACES  NOT OK, and the exit code
follows it.
"""
import argparse
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[3]
PLACES = "yard ride poles school house motel cells kit exchange".split()
FILES, TRIANGLES, DRAWS, VIDEO = 45, 160000, 500, 60
BIG = re.compile(r'preload\(\s*"([^"]+\.(?:glb|gltf|png|webp|jpg|exr|hdr|ogg|wav|mp3|res|scn))"')
COST = re.compile(r"COST\s+(\d+) triangles.*?(\d+) draws")


def gray(place):
    script = ROOT / "game/town" / place / "place.gd"
    return not script.exists() or "stand_in.gd" in script.read_text(encoding="utf-8").split("\n", 1)[0]


def files(place):
    """What is wrong with the files, and how many megabytes there are."""
    wrong, size = [], 0
    for folder in (ROOT / "game/town" / place, ROOT / "game/sound/town" / place):
        for path in sorted(folder.rglob("*")) if folder.exists() else ():
            if not path.is_file():
                continue
            name = path.relative_to(ROOT / "game").as_posix()
            if path.suffix not in (".import", ".uid"):
                size += path.stat().st_size
            if path.suffix in (".glb", ".png", ".webp", ".jpg", ".exr", ".ogg", ".wav") and not pathlib.Path(str(path) + ".import").exists():
                wrong.append(f"{name} has no import note")
            if path.suffix in (".gd", ".gdshader", ".gdshaderinc") and not pathlib.Path(str(path) + ".uid").exists():
                wrong.append(f"{name} has no .uid")
            if path.suffix == ".gd":
                for big in BIG.findall(path.read_text(encoding="utf-8")):
                    wrong.append(f"{name} keeps {big} in memory for the whole night, use load() in build()")
    size /= 1e6
    if size > FILES:
        wrong.append(f"{size:.0f} MB of files, {FILES} are allowed")
    if not (ROOT / "tools/town" / place / "README.md").exists():
        wrong.append(f"there is no tools/town/{place}/README.md")
    return wrong, size


def walk(place, *commands):
    done = subprocess.run(["sh", ROOT / "tools/town/walk.sh", place, *commands], cwd=ROOT, capture_output=True, text=True,
                          env={**os.environ, "WALK_LIMIT": os.environ.get("WALK_LIMIT", "600")})
    return done.returncode, done.stdout


def video(place):
    """Megabytes on the graphics card, or -1."""
    with tempfile.TemporaryDirectory(prefix="hwh-") as home:
        env = {**os.environ, "DISPLAY": os.environ.get("DISPLAY", ":44"), "XDG_DATA_HOME": home, "XDG_CONFIG_HOME": home}
        done = subprocess.run([os.environ.get("GODOT", "godot"), "--path", "game", "--audio-driver", "Dummy", "--disable-render-loop",
                               "--resolution", "640x360", "-s", "../tools/town/qa/video.gd", "--", place],
                              cwd=ROOT, env=env, capture_output=True, text=True, timeout=600)
    found = re.search(r"^VIDEO  (\d+) MB", done.stdout, re.M)
    return int(found[1]) if found else -1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("place", nargs="*")
    parser.add_argument("--release", action="store_true", help="a gray room is wrong")
    parser.add_argument("--look", action="store_true", help="also first_look.sh")
    parser.add_argument("--walk", type=pathlib.Path, help="this walk instead of the place's own")
    options = parser.parse_args()
    bad, rooms = 0, []
    for place in options.place or PLACES:
        if gray(place):
            rooms.append(place)
            continue
        wrong, size = files(place)
        script = options.walk or ROOT / "tools/town" / place / "walk.txt"
        facts = [f"{size:.0f} MB of files"]
        if not script.exists():
            wrong.append(f"there is no {script}")
        else:
            words = [line.split()[0] for line in script.read_text(encoding="utf-8").splitlines() if line.strip()]
            wrong += [f"the walk never does '{need}'" for need in ("save", "load", "leave") if need not in words]
            known = re.search(r"^#.*(--flags=[\w,]+)", script.read_text(encoding="utf-8"), re.M)
            survey = () if "survey" in words else ("survey",)          # else the walk knows better when
            code, said = walk(place, "cost", *survey, *known.groups() if known else (), f"--script={script}")
            wrong += [line[6:] for line in said.splitlines() if line.startswith(("FAIL  ", "ERROR "))]
            if code:
                wrong.append("the walk did not finish in time" if code == 124 else f"the walk ended with {code}")
            costs = [tuple(map(int, found)) for found in COST.findall(said)]
            if costs:
                most = [max(cost[i] for cost in costs) for i in range(2)] + [video(place)]
                for value, allowed, what in zip(most, (TRIANGLES, DRAWS, VIDEO), ("triangles", "draws", "MB on the graphics card")):
                    facts.append(f"{value:,} {what}")
                    if value < 0 or value > allowed:
                        wrong.append(f"{value:,} {what}, {allowed:,} are allowed" if value >= 0 else f"nobody could measure the {what}")
            else:
                wrong.append("the walker told no cost")
        if options.look and not wrong:
            look = subprocess.run(["sh", ROOT / "tools/town/qa/first_look.sh", place], cwd=ROOT, capture_output=True, text=True)
            if look.returncode:
                wrong += look.stdout.strip().splitlines()[-3:]
        bad += bool(wrong)
        print(f"{place:12}{'NOT OK' if wrong else 'ok':8}{', '.join(facts)}", flush=True)
        for line in dict.fromkeys(wrong[:20]):
            print("      " + line[:220], flush=True)
    if rooms:
        print("only a gray room yet: " + ", ".join(rooms))
    fault = bad or options.release and rooms
    print(f"PLACES  {'NOT OK' if fault else 'ok'}  {len(options.place or PLACES) - len(rooms)} places looked at, {bad} with faults, {len(rooms)} gray rooms")
    return 1 if fault else 0


if __name__ == "__main__":
    sys.exit(main())
