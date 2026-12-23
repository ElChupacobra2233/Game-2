#!/usr/bin/env python3
"""Choose which sheets are kept as BC7 in video memory.

    tools/textures/compress.py            what would change, and how much memory it saves
    tools/textures/compress.py --write    set it in the .import files; import the project afterwards
    tools/textures/compress.py --measure  measure every candidate again into loss.txt (a few minutes)

A sheet qualifies when measure.gd found at most 2 of 255 lost on average and 16 in one of a
thousand places. Left alone: relief and other data, which lose more than that; light charts and
volumes, because a shader multiplies them; sheets a script reads pixel by pixel, because it would
have to unpack them; and sheets whose sides are not multiples of four. Needs Pillow.
"""
import re
import subprocess
import sys
from pathlib import Path
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
here = Path(__file__).resolve().parent
game = here.parents[1]/"game"
LEAVE = re.compile(r"room_(field|desk|faces|shares|small|view)|wing_(field|faces|view|small)|hall_(light|shade|field|prints|water|ripple)"
    r"|box_light|contact_volume|rain_burst|pane_storm|visitor_")
# A little above the limit, and only where nobody can see it: dark stock, small print on a tree.
ALSO = {"art/desk_survey.png", "duty/grain.png", "storm/relay/signs.png", "storm/car_truck_sheet.png", "art/timecard_late.png"}
WANT = {"compress/mode": "2", "compress/high_quality": "true", "compress/normal_map": "2", "detect_3d/compress_to": "0"}

def losses():
    found = {}
    path = here/"loss.txt"
    for line in path.read_text().splitlines() if path.exists() else []:
        values = re.findall(r"[RGBA] rms ([\d.]+) p99.9 (\d+)", line)
        if len(values) == 4:
            found[line.split()[0]] = (max(float(a) for a, _ in values), max(int(b) for _, b in values))
    return found

def sheets():
    for note in sorted(game.rglob("*.import")):
        if ".godot" in note.parts:
            continue
        text = note.read_text(errors="ignore")
        art = note.with_suffix("")
        if 'importer="texture"' not in text or not art.exists() or art.suffix == ".exr":
            continue
        now = dict(re.findall(r"^([\w/]+)=(.*)$", text, re.M))
        with Image.open(art) as picture:
            (w, h), mode = picture.size, picture.mode
        levels = 4/3 if now.get("mipmaps/generate") == "true" else 1
        packed = w*h*levels/2**20
        size = packed if now["compress/mode"] == "2" else packed*(4 if mode in ("RGBA", "LA", "P") else 3)
        yield note, text, str(art.relative_to(game)), now["compress/mode"] == "2", (w, h), size, packed

def noted(text):
    """The head of the note as the importer writes it for a packed sheet, so that the tree stays clean."""
    text = re.sub(r'^path="(res://\.godot/imported/[^"]+?)(?:\.bptc)?\.ctex"$', r'path.bptc="\1.bptc.ctex"', text, count=1, flags=re.M)
    text = re.sub(r'metadata=\{\n"vram_texture": false\n\}', 'metadata={\n"imported_formats": ["s3tc_bptc"],\n"vram_texture": true\n}', text, count=1)
    return re.sub(r'^dest_files=\["(res://\.godot/imported/[^"]+?)(?:\.bptc)?\.ctex"\]$', r'dest_files=["\1.bptc.ctex"]', text, count=1, flags=re.M)

def main():
    write, loss = "--write" in sys.argv, losses()
    if "--measure" in sys.argv:
        names = [name for _, _, name, _, (w, h), size, _ in sheets() if size >= 1.2 and w%4 == 0 and h%4 == 0 and not LEAVE.search(name)]
        subprocess.run(["godot", "--headless", "--path", str(game), "-s", "../tools/textures/measure.gd", "--",
            str(here/"loss.txt"), *names], check=True)
        loss = losses()
    code = "\n".join(p.read_text(errors="ignore") for p in game.rglob("*.gd") if "tests" not in p.parts)
    read = {n for n in loss if re.search(re.escape(n.split("/")[-1])+r'"\)[^\n]*get_image', code)}
    before = after = 0
    changed, unknown = [], []
    for note, text, name, done, (w, h), size, packed in sheets():
        before += size
        good = name in ALSO or name in loss and loss[name][0] <= 2 and loss[name][1] <= 16
        if not done and size >= 2.5 and name not in loss and not LEAVE.search(name):
            unknown.append(name)
        if done or not good or LEAVE.search(name) or name in read or w%4 or h%4 or size < 1.2:
            after += size
            continue
        after += packed
        changed.append((size, name))
        if write:
            for key, value in WANT.items():
                text, count = re.subn(rf"^{re.escape(key)}=.*$", f"{key}={value}", text, flags=re.M)
                assert count == 1, (name, key)
            note.write_text(noted(text))
    for size, name in sorted(changed, reverse=True):
        print(f"{size:6.1f} MB  {name}")
    print(f"{len(changed)} sheets {'changed' if write else 'to change'}; all textures {before:.0f} MB before, {after:.0f} MB after")
    if unknown:
        print("not measured yet: "+" ".join(unknown))

if __name__ == "__main__":
    main()
