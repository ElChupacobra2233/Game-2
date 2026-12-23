#!/usr/bin/env python3
"""Has every committed file its committed note?

    python3 tools/town/qa/notes.py [COMMIT]     HEAD without a name

Godot keeps a note beside each recording, picture and model (.import) and beside each
script and shader (.uid). In the working folder it makes a missing one again by itself,
with other settings or another number, so nobody notices there that it was forgotten.
Whoever gets the commit has a recording that the game does not know. This reads the
commit and not the folder. The last line is NOTES  ok or NOTES  NOT OK, and the exit
code follows it.
"""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
IMPORTED = ("ogg", "wav", "mp3", "png", "jpg", "webp", "svg", "exr", "hdr", "glb", "ttf", "otf", "woff2")
NUMBERED = ("gd", "gdshader", "gdshaderinc")


def main():
    commit = sys.argv[1] if len(sys.argv) > 1 else "HEAD"
    listing = subprocess.run(["git", "ls-tree", "-r", "-z", "--name-only", commit, "game"], cwd=ROOT, capture_output=True, text=True, check=True)
    files = set(listing.stdout.split("\0")) - {""}
    wrong, asked = [], 0
    for name in sorted(files):
        kind = name.rpartition(".")[2]
        note = ".import" if kind in IMPORTED else ".uid" if kind in NUMBERED else ""
        if note:
            asked += 1
            if name + note not in files:
                beside = " (it lies in the folder, only the commit lacks it)" if (ROOT / (name + note)).exists() else ""
                wrong.append(f"{name} has no {note}{beside}")
        elif kind in ("import", "uid") and name.rpartition(".")[0] not in files:
            wrong.append(f"{name} belongs to nothing any more")
    for line in wrong:
        print("  " + line)
    ok = asked and not wrong
    print(f"NOTES  {'ok' if ok else 'NOT OK'}  {asked} files of {commit}, {len(wrong)} wrong")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
