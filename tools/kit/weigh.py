"""What a place weighs against its budget:

    python tools/kit/weigh.py motel [--all]

Counts the pictures as the graphics card holds them (finishes of the model, light of every
state, papers and whatever else lies in the folder), the files, and the triangles of all
models. --all lists every picture.
"""
import argparse
import json
import re
import struct
from pathlib import Path

from PIL import Image

GAME = Path(__file__).resolve().parents[2]/"game"
MOST = {"pictures": 60., "files": 45., "triangles": 160000}


def picture(path):
    """Megabytes of one picture in memory, by the way it is imported."""
    side = Path(str(path)+".import")
    if not side.exists(): return 0.
    told = side.read_text()
    mode = re.search(r"compress/mode=(\d)", told)
    if not mode: return 0.
    if path.suffix == ".exr":
        head = path.read_bytes()[:4096]
        at = head.index(b"dataWindow\0box2i\0")+21
        x0, y0, x1, y1 = struct.unpack("<4i", head[at:at+16])
        wide, high, size = x1-x0+1, y1-y0+1, 8
    else:
        wide, high = Image.open(path).size
        size = {"0": 4, "1": 4, "2": 1, "3": 8}.get(mode.group(1), 4)
    limit = int((re.search(r"process/size_limit=(\d+)", told) or [0, 0])[1])
    if limit and max(wide, high) > limit: wide, high = wide*limit/max(wide, high), high*limit/max(wide, high)
    return wide*high*size*(4/3 if "mipmaps/generate=true" in told else 1)/1e6


def triangles(path):
    raw = path.read_bytes()
    told = json.loads(raw[20:20+struct.unpack("<I", raw[12:16])[0]])
    return sum(told["accessors"][p["indices"]]["count"]//3 for m in told["meshes"] for p in m["primitives"] if "indices" in p)


def weigh(place, every=False):
    folder = GAME/"town"/place
    used = {p for p in folder.rglob("*") if p.suffix in (".png", ".webp", ".exr", ".jpg")}
    for table in folder.rglob("*.gd"):
        for sheet in set(re.findall(r'"sheet": ?"([^"]+)"', table.read_text())):
            base = str(GAME/sheet[6:]) if sheet.startswith("res://") else str(GAME/"town/finishes"/sheet)
            used |= {Path(base+".webp"), Path(base+"_relief.webp")}
    rows = sorted(((picture(p), p) for p in used if p.exists()), reverse=True, key=lambda r: r[0])
    group = lambda p: "finishes" if p.suffix == ".webp" else p.parent.name if p.parent.name.startswith("light") else "own"
    sums = {}
    for size, p in rows:
        sums[group(p)] = sums.get(group(p), 0)+size
        if every: print(f"{size:7.1f} MB  {p.relative_to(GAME)}")
    total = {"pictures": sum(sums.values()), "files": sum(p.stat().st_size for p in folder.rglob("*") if p.is_file())/1e6, "triangles": sum(triangles(p) for p in folder.rglob("*.glb"))}
    print("pictures: "+", ".join(f"{k} {v:.1f}" for k, v in sorted(sums.items(), key=lambda s: -s[1])))
    for k, v in total.items(): print(f"{k:10} {v:10,.1f} of {MOST[k]:,.0f}{'' if k == 'triangles' else ' MB'}{'   TOO MUCH' if v > MOST[k] else ''}")


if __name__ == "__main__":
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("place"); ask.add_argument("--all", action="store_true")
    a = ask.parse_args()
    weigh(a.place, a.all)
