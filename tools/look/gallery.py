#!/usr/bin/env python3
"""Photograph the running game on a virtual display, a few views at a time.

    tools/look/gallery.py FOLDER [SET ...]      all sets by default; --list names them
    tools/look/gallery.py --size 1280x720 --tree OTHER_TREE FOLDER hall

Import the project first. Finished pictures are kept, so a stopped run can be started
again. On the software renderer one start takes one to four minutes and 4 to 7 GB, mostly
for its shaders. Errors of the engine are printed. Pictures of the endings, the title and
the line room belong to the Extended tree.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

LOOK = "../tools/look/"
HALL = "../tools/station/hall.gd"
YARD = "../tools/storm/yard.gd"
CAPTURE = "../tools/qa/capture.gd"
HANDS = "../tools/desk/skin_capture.gd"
CART = "../tools/station/cam03.gd"

def with_dir(out, shots): return [f"--dir={out}", *shots]
def with_folder(out, shots): return [str(out), *shots]
def in_build(out, shots): return list(shots)          # writes to build/frames
def on_cart(out, shots): return list(shots)           # writes to build/station/cam03
def closing(out, shots): return [f"dir={out}", "final", "kind="+",".join(shots)]

def plain(shot): return shot
def joined(shot): return shot.replace("+", "_")

def groups(script, form, name, *views):
    return [(script, form, view.split(), name) for view in views]

SETS = {
    "title": groups(LOOK+"title.gd", with_folder, plain, "met_art", "met_flash", "fresh", "known"),
    "hall": groups(HALL, with_dir, plain, "still regular", "trail sill", "payroll papers", "cage forms", "bolt landing",
        "slicker stamp", "patrol lift", "dark bright"),
    "room": groups(LOOK+"room.gd", with_folder, joined, "seat seat+flash", "north north+flash", "south east", "west corner",
        "clock breaker", "staff files", "ceiling floor", "chair desk", "seat+dark south+dark", "west+dark hallnear+dark+torch"),
    "desk": groups(LOOK+"room.gd", with_folder, joined, "phone lamp", "left mug", "cord out"),
    "hands": groups(HANDS, with_dir, joined, "red+wide reach+wide", "dial+wide wheel+wide", "pencil+wide knock+wide",
        "red+dark+wide red+torch+wide"),
    "yard": groups(YARD, with_dir, joined, "seat+bare north", "north+bare+flash west", "car+bare truck+bare",
        "water+bare far+bare", "booth+bare gauge+bare", "porch south+bare", "gate+bare south+bare+flash"),
    "line_room": groups(LOOK+"line_room.gd", with_folder, joined, "enter board", "batteries cabinet", "west ceiling",
        "south return", "enter+dark board+dark"),
    "papers": groups(LOOK+"pages.gd", with_folder, joined, "notes archive", "photo directory", "archive+dark roster"),
    "screens": groups(CAPTURE, in_build, plain, "credits settings arrival", "handover radio", "dial call", "crt ring", "red cal",
        "revised monitor0", "monitor1 monitor2", "pause peephole", "double door", "ending ending-buttons"),
    "endings": groups(LOOK+"endings.gd", closing, plain, "nine_minutes first_entry", "carbon low_water", "relief roll_call",
        "folding_chairs no_carrier", "staffed chorus", "county_line late_relief", "lost_station long_book", "low_count"),
    "people": groups(YARD, with_dir, joined, "north+fig north+fig+flash", "trees+fig+bare+flash booth+fig")
        +groups(CART, on_cart, plain, "watch"),
    "glass": groups(LOOK+"peephole.gd", with_folder, joined, "porch+late double+late", "porch+flash"),
}

def shoot(args, out, script, form, shots, name):
    wanted = [s for s in shots if not (out/(name(s)+".png")).exists()]
    if not wanted:
        return True
    for _ in range(args.tries):
        begun = time.time()
        home = Path(tempfile.mkdtemp(prefix="hwh-look-"))
        env = dict(os.environ, DISPLAY=args.display)
        env.setdefault("LP_NUM_THREADS", "2")
        for kind in ("data", "config", "cache"):
            folder = args.store/kind if kind == "cache" else home/kind
            folder.mkdir(parents=True, exist_ok=True)
            env["XDG_"+kind.upper()+"_HOME"] = str(folder)
        call = [args.engine, "--path", "game", "--audio-driver", "Dummy", "--disable-render-loop", "--fixed-fps", "60",
            "--resolution", args.size, "-s", script, "--", *form(out, wanted)]
        try:
            done = subprocess.run(call, cwd=args.tree, env=env, capture_output=True, text=True, errors="replace", timeout=args.limit)
            text, code = done.stdout+done.stderr, done.returncode
        except subprocess.TimeoutExpired as stop:
            text, code = (stop.stdout or b"").decode(errors="replace"), "limit"
        shutil.rmtree(home, ignore_errors=True)
        if form is closing:
            for shot in wanted:
                for made in out.glob(shot+"_*_90.png"):
                    made.replace(out/(shot+".png"))
        if form in (in_build, on_cart):
            for shot in wanted:
                made = args.tree/("build/frames" if form is in_build else "build/station/cam03")/(shot+".png")
                if made.exists() and made.stat().st_mtime > begun:
                    shutil.copy(made, out/made.name)
        for line in text.splitlines():
            if "ERROR" in line or "rror:" in line:
                print("   ", line.strip()[:220], flush=True)
        missing = [s for s in wanted if not (out/(name(s)+".png")).exists()]
        print(f"{out.name:10}{' '.join(wanted):42}{time.time()-begun:4.0f}s exit {code}"+
            (" missing "+" ".join(missing) if missing else ""), flush=True)
        if not missing:
            return True
        wanted = missing
    return False

def main():
    opts = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    opts.add_argument("folder", type=Path, nargs="?")
    opts.add_argument("sets", nargs="*")
    opts.add_argument("--tree", type=Path, default=Path(__file__).resolve().parents[2])
    opts.add_argument("--size", default="1600x900")
    opts.add_argument("--display", default=":9")
    opts.add_argument("--engine", default=os.environ.get("GODOT", "godot"))
    opts.add_argument("--limit", type=int, default=600, help="seconds for one start")
    opts.add_argument("--tries", type=int, default=2)
    opts.add_argument("--store", type=Path, default=Path.home()/".cache/high-water-hotline/look", help="keeps compiled shaders")
    opts.add_argument("--list", action="store_true")
    args = opts.parse_args()
    if args.list or not args.folder:
        for name, views in SETS.items():
            print(f"{name:10}", " ".join(shot for _, _, shots, _ in views for shot in shots))
        return 0
    args.tree = args.tree.resolve()
    number = args.display.lstrip(":")
    server = None
    if not Path("/tmp/.X11-unix/X"+number).exists():
        server = subprocess.Popen(["Xvfb", args.display, "-screen", "0", "2600x1440x24"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(1.5)
    good = True
    try:
        for name in args.sets or SETS:
            out = args.folder.resolve()/name
            out.mkdir(parents=True, exist_ok=True)
            for script, form, shots, called in SETS[name]:
                good = shoot(args, out, script, form, shots, called) and good
    finally:
        if server:
            server.terminate()
    return 0 if good else 1

if __name__ == "__main__":
    sys.exit(main())
