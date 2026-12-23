#!/usr/bin/env python3
"""Run some or all stages of tools/qa/verify.sh side by side on an imported tree.

    tools/qa/stages.py --list                    names and arguments
    tools/qa/stages.py --jobs 4 NAME [NAME ...]  these stages
    tools/qa/stages.py --jobs 4 --like TEXT      every stage with TEXT in its name or arguments
    tools/qa/stages.py --jobs 4 --all            every stage
    tools/qa/stages.py --all --shard 1/2         the first of two equal halves

A stage passes by the rule of verify.sh: exit code 0 and no error text in its log.
Each has a profile of its own. Stages that measure the mixer or the wall clock run
alone at the end. Logs stay in build/qa. Import the project first.
"""
import argparse
import os
from pathlib import Path
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ALONE = re.compile(r"^(playback|dispatch_audio|mixer_lag|warning_gap|visitor_audio|audio_.*|title_(skip|ready|immediate|refused|dispose|quit|demo)|deck|clock)$")
FAULT = re.compile(r"SCRIPT ERROR:|ERROR:|[Ll]eaked at exit|Missing station sound|No recorded take|Unknown station effect")

def stages(tree):
    """The table of verify.sh. The Standalone tree has no campaign stages."""
    table, skip = {}, False
    extended = (tree/"game/campaign/campaign.gd").is_file()
    for line in (tree/"tools/qa/verify.sh").read_text().splitlines():
        if line.startswith("if [[ -f game/campaign/campaign.gd") and not extended:
            skip = True
        if line == "fi":
            skip = False
        if skip:
            continue
        single = re.match(r"\s*verify (\S+) (.*)$", line)
        if single and "$" not in single[1] and single[1] != "import":
            table[single[1]] = single[2]
        scripts = re.match(r"\s*for script in (.*); do", line)
        if scripts:
            for name in scripts[1].split():
                if (tree/"tools"/(name+".gd")).is_file():
                    table[name.replace("/", "_")] = "-s ../tools/"+name+".gd"
        modes = re.match(r"\s*for mode in (.*); do", line)
        if modes:
            for name in modes[1].split():
                table["title_"+name] = "-s ../tools/qa/loading_campaign.gd -- "+name
    return table

def main():
    opts = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    opts.add_argument("names", nargs="*")
    opts.add_argument("--tree", type=Path, default=Path(__file__).resolve().parents[2])
    opts.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2)-1))
    opts.add_argument("--like", action="append", default=[])
    opts.add_argument("--all", action="store_true")
    opts.add_argument("--list", action="store_true")
    opts.add_argument("--shard", default="1/1")
    opts.add_argument("--timeout", type=int, default=600)
    opts.add_argument("--engine", default=os.environ.get("GODOT", "godot"))
    args = opts.parse_args()
    tree = args.tree.resolve()
    table = stages(tree)
    if args.list:
        for name, call in table.items():
            print(f"{name:26}{call}")
        return 0
    unknown = [n for n in args.names if n not in table]
    if unknown:
        opts.error("unknown stages: "+" ".join(unknown))
    chosen = list(table) if args.all else args.names+[
        n for n, call in table.items() if n not in args.names and any(t in n or t in call for t in args.like)]
    part, parts = (int(v) for v in args.shard.split("/"))
    chosen = chosen[part-1::parts]
    if not chosen:
        opts.error("no stage chosen")
    logs = tree/"build/qa"
    logs.mkdir(parents=True, exist_ok=True)
    failed, lock = [], threading.Lock()

    def run(name):
        home = Path(tempfile.mkdtemp(prefix="hwh-"))
        env = dict(os.environ)
        # The title offers the new night. These stages ask for the old ones, as in verify.sh.
        env.setdefault("HWH_OLD_NIGHTS", "1")
        for kind in ("data", "config", "cache"):
            (home/kind).mkdir()
            env["XDG_"+kind.upper()+"_HOME"] = str(home/kind)
        log, start = logs/(name+".log"), time.monotonic()
        with log.open("wb") as out:
            try:
                code = subprocess.run([args.engine, "--headless", "--path", "game", *table[name].split()],
                    cwd=tree, env=env, stdout=out, stderr=subprocess.STDOUT, timeout=args.timeout).returncode
            except subprocess.TimeoutExpired:
                code = 124
        shutil.rmtree(home, ignore_errors=True)
        lines = [l for l in log.read_text(errors="replace").splitlines() if l.strip()]
        faults = [l for l in lines if FAULT.search(l)]
        good = code == 0 and not faults
        with lock:
            print(f"{name:26}{'PASS' if good else 'FAIL'} ({time.monotonic()-start:.0f}s, exit {code})", flush=True)
            if not good:
                failed.append(name)
                for line in (faults[:6] or lines[-6:]):
                    print("   "+line[:220], flush=True)

    waiting = queue.Queue()
    for name in chosen:
        if not ALONE.match(name):
            waiting.put(name)
    def work():
        while True:
            try:
                name = waiting.get_nowait()
            except queue.Empty:
                return
            run(name)
    workers = [threading.Thread(target=work) for _ in range(max(1, args.jobs))]
    for worker in workers: worker.start()
    for worker in workers: worker.join()
    for name in chosen:
        if ALONE.match(name):
            run(name)
    print(f"{len(chosen)-len(failed)} of {len(chosen)} stages passed"+(": failed "+" ".join(failed) if failed else ""))
    return 1 if failed else 0

if __name__ == "__main__":
    sys.exit(main())
