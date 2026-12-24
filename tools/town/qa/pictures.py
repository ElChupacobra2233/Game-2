#!/usr/bin/env python3
"""Does every picture of the game hold something?

    python3 tools/town/qa/pictures.py [FOLDER]     game without a name

A picture that is one colour from edge to edge is a mistake of the tool that wrote it. The
light on the ground before the school was stored black like that, and no test saw it: a black
sheet loads like any other. Pillow multiplies by the alpha before it makes a picture smaller,
and the alpha of that sheet is 0. Whoever shrinks a sheet whose alpha is no alpha does it one
channel at a time. EXR sheets are left out, Pillow cannot read them. The last line is
PICTURES  ok or PICTURES  NOT OK, and the exit code follows it.
"""
import os
import pathlib
import sys
from multiprocessing import Pool

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[3]
KINDS = (".png", ".webp", ".jpg", ".jpeg")
Image.MAX_IMAGE_PIXELS = None  # The sheets are our own.


def flat(path):
    with Image.open(path) as picture:
        if picture.size[0] * picture.size[1] < 2:
            return None
        ranges = picture.getextrema()
        ranges = ranges if isinstance(ranges[0], tuple) else (ranges,)
        if all(low == high for low, high in ranges):
            return f"{path.relative_to(ROOT)} is one colour from edge to edge: {tuple(low for low, _ in ranges)}"


def main():
    folder = ROOT / (sys.argv[1] if len(sys.argv) > 1 else "game")
    paths = sorted(p for p in folder.rglob("*") if p.suffix.lower() in KINDS and ".godot" not in p.parts)
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        wrong = [line for line in pool.imap_unordered(flat, paths, 4) if line]
    for line in sorted(wrong):
        print("  " + line)
    ok = paths and not wrong
    print(f"PICTURES  {'ok' if ok else 'NOT OK'}  {len(paths)} looked at, {len(wrong)} empty")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
