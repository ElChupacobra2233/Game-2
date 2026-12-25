#!/usr/bin/env python3
"""The whole night in the real game, from the title to an ending, without a picture.

    python3 tools/town/qa/whole.py                      all four endings in the tree
    python3 tools/town/qa/whole.py shut --saves         one, with a save and a load at every step
    python3 tools/town/qa/whole.py open --lose school,motel --die cells
    python3 tools/town/qa/whole.py --pack FILE.zip      inside a finished download

tools/town/host/bot.gd is the player: keys, feet and eyes, nothing else. It has to come to
the ending it wants, through all the places on the way there, and neither the game nor the
player may report a fault. Inside a download this also proves that nothing was left out that
the night needs. --plain puts gray rooms in place of the nine places. The word "first" plays
the version that ends at the south door (tools/package.py --first-part).

The player makes no mistakes, unless told so: --lose makes three of them in each of these
places, and whoever waits there is lost. --die lets her die there, and she has to come back to
the desk. "lost" is the night in which she dies three times.

One ending takes about nine minutes and 1.5 GB, with --fast two; with --saves twenty five, and eight with both. They are played one after the other. The last
line is WHOLE  ok or WHOLE  NOT OK, and the exit code follows it. Logs lie in build/qa/town.
"""
import argparse
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import zipfile

from run import FAULT, ROOT, heard

ENDINGS = ("shut", "open", "out", "lost")
FIRST = "first"  # Not an ending of the night, only as far as the south door.
PLACES = {"yard", "ride", "poles", "school", "house", "motel", "cells", "kit", "exchange"}
LOSABLE = ("school", "house", "motel", "cells")  # Everywhere else three mistakes are her own death.
MISSING = re.compile(r"Failed loading resource|Resource file not found|Cannot open file")
PACK = "HighWaterHotline/HighWaterHotline.pck"


def play(ending, game, options):
    """One night. Gives what was wrong, and the player's last words."""
    log = ROOT / "build/qa/town" / f"whole_{ending}{'_pack' if options.pack else ''}.log"
    log.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="hwh-") as home:
        env = {**os.environ, "ENDING": ending}
        env.pop("HWH_OLD_NIGHTS", None)
        for kind in ("data", "config", "cache"):
            pathlib.Path(home, kind).mkdir()
            env["XDG_" + kind.upper() + "_HOME"] = str(pathlib.Path(home, kind))
        if options.saves:
            env["SAVES"] = "1"
        if ending == FIRST:
            env["HWH_FIRST_PART"] = "1"  # A finished first part knows it by itself.
        if options.plain:
            env["HWH_PLAIN_PLACES"] = "1"
        env["LOSE"], env["DIE"] = options.lose, options.die or ("school,motel,cells" if ending == "lost" else "")
        call = [os.environ.get("GODOT", "godot"), "--headless", *["--verbose"] * options.why, *["--fixed-fps", "60"] * options.fast, *game,
                "--audio-driver", "Dummy", "-s", ROOT / "tools/town/host/bot.gd"]
        with log.open("wb") as out:
            try:
                code = subprocess.run(call, cwd=ROOT if options.pack is None else home, env=env, stdout=out,
                                      stderr=subprocess.STDOUT, timeout=options.timeout).returncode
            except subprocess.TimeoutExpired:
                code = 124
    text = log.read_text(errors="replace")
    wrong = [line.strip()[:200] for line in heard(text) if line.startswith("FAIL") or FAULT.search(line) or MISSING.search(line)]
    end = re.search(r"end: list (\S*) step (\S*) place (\S*) ending (\S*) stuck (\d+) fails (\d+)", text)
    wrong += [line.strip()[:200] for line in text.splitlines() if line.startswith("Leaked instance")]
    if code:
        wrong.append("not finished in time" if code == 124 else f"exit {code}")
    if not end:
        wrong.append("the player never came to the end")
    elif end[4] != ending:
        wrong.append(f"it ended as '{end[4]}' at {end[1]}:{end[2]}")
    gone = re.search(r"lost: \[(.*?)\], deaths: (\d+)", text)
    if gone and ending != FIRST:
        wanted = [name for name in options.lose.split(",") if name]
        if len(re.findall('"', gone[1])) // 2 != len(wanted):
            wrong.append(f"{', '.join(wanted) or 'nobody'} should be lost, and it was {gone[1] or 'nobody'}")
        if int(gone[2]) != len([name for name in env["DIE"].split(",") if name]):
            wrong.append(f"{gone[2]} deaths")
    been = set(re.findall(r'"(\w+)": [\d.]+', (re.search(r"seconds each place took: (.*)", text) or [""])[0]))
    if ending == FIRST and been:
        wrong.append("it went out to " + ", ".join(sorted(been)))
    return wrong, been


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("ending", nargs="*", metavar="shut|open|out|lost|first")
    parser.add_argument("--saves", action="store_true")
    parser.add_argument("--plain", action="store_true")
    parser.add_argument("--pack", type=pathlib.Path)
    parser.add_argument("--lose", default="", metavar="PLACE,...")
    parser.add_argument("--die", default="", metavar="PLACE,...")
    parser.add_argument("--fast", action="store_true", help="as fast as the machine can, not by the clock on the wall")
    parser.add_argument("--why", action="store_true", help="name what is left over at the end")
    parser.add_argument("--timeout", type=int, help="seconds for one ending: 1200, or 2400 with --saves and without --fast")
    options = parser.parse_args()
    if wrong := [name for name in options.lose.split(",") if name and name not in LOSABLE]:
        parser.error(f"--lose {','.join(wrong)}: people can only be lost in {', '.join(LOSABLE)}")
    options.timeout = options.timeout or (2400 if options.saves and not options.fast else 1200)
    endings = options.ending or list(ENDINGS)
    if set(endings) - {*ENDINGS, FIRST}:
        parser.error("an ending is one of " + ", ".join((*ENDINGS, FIRST)))
    failed, everywhere = [], set()
    with tempfile.TemporaryDirectory(prefix="hwh-pack-") as folder:
        game = ["--path", "game"]
        if options.pack:
            pack = options.pack.resolve()
            if pack.suffix == ".zip":
                with zipfile.ZipFile(pack) as archive:
                    pack = pathlib.Path(archive.extract(PACK, folder))
            game = ["--main-pack", str(pack)]
        for ending in endings:
            start = time.monotonic()
            wrong, been = play(ending, game, options)
            everywhere |= been
            print(f"{ending:6}{'FAIL' if wrong else 'PASS'}  {time.monotonic() - start:4.0f} s   {len(been)} places: {' '.join(sorted(been))}", flush=True)
            for line in dict.fromkeys(wrong):
                print("      " + line, flush=True)
            if wrong:
                failed.append(ending)
    # A single ending may leave a place out, all of them together may not.
    unseen = PLACES - everywhere if set(endings) == set(ENDINGS) else set()
    if unseen:
        print("      nobody ever came to " + ", ".join(sorted(unseen)))
    print(f"WHOLE  {'NOT OK' if failed or unseen else 'ok'}  {len(endings) - len(failed)} of {len(endings)} endings"
          f"{' inside ' + options.pack.name if options.pack else ''}{', saved and loaded at every step' if options.saves else ''}")
    return 1 if failed or unseen else 0


if __name__ == "__main__":
    sys.exit(main())
