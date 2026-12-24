#!/usr/bin/env python3
"""What belongs into the download of the night in the town, and what does not?

    python3 tools/town/qa/pack_list.py             sizes of what goes in and what stays out
    python3 tools/town/qa/pack_list.py --why FILE  the chain of files that asks for this one
    python3 tools/town/qa/pack_list.py --out       every file that stays out, with the reason
    python3 tools/town/qa/pack_list.py --drop TREE deletes them in TREE, a copy that package.py
                                                   has made. Never in the checkout itself
    --first with any of them                       the same for the version that ends at the
                                                   south door (package.py --first-part)

OLD names what only the old nights can reach, each with its reason: it is loaded when
somebody opens it, and in the new night nobody can. What a script has compiled in
(preload) stays as long as main.gd still brings that script. Then it starts at the main scene, project.godot and the nine places and follows every
name of a file: whole paths, paths beside a script, and paths that a script puts
together. Of those, a file counts as asked for when the part that is put together
stands as a word somewhere in what is reached already. Where it cannot tell, the file
stays in. Sizes are those of the imported files, which are what is packed.
"""
import collections
import functools
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
GAME = ROOT / "game"
if "--drop" in sys.argv:
    GAME = pathlib.Path(sys.argv[sys.argv.index("--drop") + 1]).resolve() / "game"
PLACES = ["yard", "ride", "poles", "school", "house", "motel", "cells", "kit", "exchange"]
TEXTS = {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".cfg", ".godot"}
# Nobody goes there in the game: tests, trials and models for other builders.
NEVER = ("tests/", "town/sample/", "town/sample_road/", "town/clothtest/")
OLD = {
    "campaign/": "the longer night, which the title no longer offers",
    "sound/campaign/vo/": "speech of the longer night",
    "sound/vo/": "speech of the old night that the new one does not use",
}
# Pages that ui/documents.gd loads when they are opened. The new night opens the green
# book, the photographs and the map.
OLD.update({f"art/{page}.png": "a page that nobody can open in the new night" for page in (
    "archive", "booth", "carbon", "carbon_named", "crossings", "gates", "inquest", "pairs", "relief", "report_2",
    "roster", "routes", "sol", "sol_late", "wren", "wren_late", "coat_stub")})
# A script that stays may name one of them in full. Then somebody has looked at the line and found this:
NAMED = {
    "art/report_2.png": "ui/report_names.gd turns to this page of the old closing report, and the new night has none",
    "art/roster.png": "main.gd only asks whether it is there, and takes its absence for the short edition",
    "campaign/campaign.gd": "main.gd only asks whether it is there",
    "campaign/ticket.gd": "main.gd loads it for the longer night",
    "campaign/desk_art.gd": "main.gd loads it when it is there",
    "campaign/lines.json": "sound.gd reads it when it is there",
}
# Behind the south door. The version that ends there never opens it.
FIRST = {
    "town/finishes/": "surfaces of the rooms in the town",
    "town/air/": "the road and what stands along it",
    "town/open_air.gd": "the road and what stands along it",
    "town/motel/": "room six",
    "town/people/": "the people in the town",
    "town/relief/": "what hangs and stands in the rooms in the town",
}
if "--first" in sys.argv:
    OLD.update(FIRST)
    PLACES = []
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def files():
    return {p.relative_to(GAME).as_posix(): p for p in GAME.rglob("*")
            if p.is_file() and ".godot" not in p.parts and p.suffix not in (".import", ".uid")}


def spoken():
    """Recordings of the old night that the new one speaks: borrowed line by line, or whole scenes by name."""
    lines = json.loads((GAME / "town/lines.json").read_text(encoding="utf-8"))
    old = json.loads((GAME / "sim/lines.json").read_text(encoding="utf-8"))
    ids = {row["id"] for rows in lines.values() for row in rows}
    words = set()
    for path in (GAME / "town").rglob("*.gd"):
        if not path.relative_to(GAME).as_posix().startswith(NEVER):
            words |= set(re.findall(r'"([a-z0-9_]+)"', path.read_text(encoding="utf-8", errors="replace")))
    for scene, rows in old.items():
        if scene in words:
            ids |= {row.get("id", f"{scene}_{number}") for number, row in enumerate(rows)}
    return ids


@functools.lru_cache
def out():
    """Every file that stays out, with its reason."""
    kept, found = spoken(), {}
    for name in files():
        if name.startswith(NEVER):
            found[name] = "a test, or a trial of a builder"
        for start, why in OLD.items():
            if name.startswith(start) and not (start == "sound/vo/" and name.rpartition(".")[0][9:] in kept):
                found[name] = why
    preset = (GAME / "export_presets.cfg").read_text(encoding="utf-8")
    for part in re.search(r'exclude_filter="([^"]*)"', preset).group(1).split(","):
        if part in files():
            found[part] = "left out by export_presets.cfg for long"
    return found


def named():
    """Files that stay out although a script that stays names them, without a word about it in NAMED."""
    found = {}
    for name, path in files().items():
        if name in out() or path.suffix != ".gd":
            continue
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            for said in re.findall(r'"res://([^"%]+)"', "" if line.lstrip().startswith("#") else line):
                if said in out() and said not in NAMED:
                    found.setdefault(said, name)
    return found


def weight(path):
    note = pathlib.Path(f"{path}.import")
    if not note.exists():
        return path.stat().st_size
    kept = re.search(r"dest_files=\[(.*?)\]", note.read_text(errors="replace"), re.S)
    return sum((GAME / name).stat().st_size for name in re.findall(r'"res://([^"]+)"', kept.group(1) if kept else "") if (GAME / name).exists())


class Reach:
    def __init__(self):
        self.files = files()
        self.text, self.why, self.words = {}, {}, set()
        self.open = []		# (folder, end of the name, who asks) of paths that a script puts together
        self.unsure = {}
        self.uids = {}
        for name in self.files:
            note = GAME / f"{name}.uid"
            if note.exists():
                self.uids[note.read_text().strip()] = name
            note = GAME / f"{name}.import"
            if note.exists():
                found = re.search(r'uid="(uid://[a-z0-9]+)"', note.read_text(errors="replace"))
                if found:
                    self.uids[found.group(1)] = name

    def take(self, name, why):
        if name in self.why or name not in self.files or name in out():
            return
        self.why[name] = why
        path = self.files[name]
        if path.suffix in TEXTS:
            self.read(name, path.read_text(encoding="utf-8", errors="replace"))
        note = GAME / f"{name}.import"
        if note.exists():
            for other in re.findall(r'"res://([^"]+)"', note.read_text(errors="replace")):
                if not other.startswith(".godot"):
                    self.take(other, name)

    def read(self, name, text):
        here = pathlib.PurePosixPath(name).parent
        if name.endswith((".gd", ".gdshader", ".gdshaderinc")):
            text = "\n".join(line for line in text.splitlines() if not line.lstrip().startswith(("#", "//")) or "#include" in line)
        self.words |= set(re.findall(r"[A-Za-z0-9_]+", text))
        for uid in re.findall(r"uid://[a-z0-9]+", text):
            if uid in self.uids:
                self.take(self.uids[uid], name)
        for said in LITERAL.findall(text):
            path = said[6:] if said.startswith("res://") else None
            if path is None:
                beside = (here / said).as_posix() if said and "/" not in said[:1] and " " not in said else ""
                beside = pathlib.PurePosixPath(*[p for p in pathlib.PurePosixPath(beside).parts if p != "."]).as_posix() if beside else ""
                if beside in self.files:
                    self.take(beside, name)
                elif said in self.files and "." in said:
                    self.take(said, name)
                continue
            if path in self.files:
                self.take(path, name)
            elif "%" in path or path.endswith(("/", "_")) or (GAME / path).is_dir():
                self.open.append((path, name))

    def put_together(self):
        """One more round over the paths that are put together, until nothing new comes."""
        while True:
            before = len(self.why)
            for path, asks in list(self.open):
                if "%" in path:
                    shape = re.compile("^" + re.sub(r"%[-0-9.]*[sdf]", "(.+)", re.escape(path).replace(r"\%", "%")) + "$")
                else:
                    shape = re.compile("^" + re.escape(path.rstrip("/") + ("" if path.endswith("_") else "/")) + r"(.+?)(?:\.[a-z0-9]+)?$")
                for name in self.files:
                    if name in self.why or name in out():
                        continue
                    found = shape.match(name)
                    if not found:
                        continue
                    parts = [part for group in found.groups() for part in re.split(r"[/.]", group) if part]
                    known = [part for part in parts if part in self.words or part.rstrip("0123456789").rstrip("_") in self.words or part.isdigit()]
                    if len(known) == len(parts):
                        self.take(name, asks)
                    else:
                        self.unsure[name] = asks
            if len(self.why) == before:
                return


@functools.lru_cache
def reach():
    r = Reach()
    for name in ("project.godot", "main.tscn"):
        r.take(name, "the start")
    for place in PLACES:
        for name in r.files:
            if name.startswith((f"town/{place}/", f"sound/town/{place}/")) and name.endswith(".gd"):
                r.take(name, "a place")
    # story.gd finds a recording by the name of its line.
    r.put_together()
    return r


def folder(name):
    parts = name.split("/")
    return "/".join(parts[:2]) if len(parts) > 2 else parts[0]


def main():
    r = reach()
    if "--why" in sys.argv:
        name = sys.argv[sys.argv.index("--why") + 1].removeprefix("res://").removeprefix("game/")
        while name in r.why:
            print(name, "<-", r.why[name])
            name = r.why[name]
        return 0
    if "--out" in sys.argv:
        for name, why in sorted(out().items()):
            print(f"{name}\t{why}")
        return 0
    for name, who in named().items():
        print(f"NOT OK  {name} is left out and {who} names it. Look there, then say so in NAMED")
    if named():
        return 1
    if "--drop" in sys.argv:
        if (GAME.parent / ".git").exists() or not GAME.is_dir():
            sys.exit("This is a checkout. Files are only deleted in a copy.")
        for name in out():
            for each in (name, name + ".import", name + ".uid"):
                (GAME / each).unlink(missing_ok=True)
        print(f"{len(out())} files stay out of the download")
        return 0
    size = {name: weight(path) for name, path in r.files.items()}
    left = [name for name in r.files if name not in r.why and name not in out()]
    gone = collections.defaultdict(list)
    for name, why in out().items():
        gone[why].append(name)
    stays = list(r.why) + left
    print(f"goes in: {len(stays)} files, {sum(size[n] for n in stays) / 1e6:.1f} MB")
    print(f"stays out: {len(out())} files, {sum(size[n] for n in out()) / 1e6:.1f} MB")
    for why, names in sorted(gone.items(), key=lambda each: -sum(size[n] for n in each[1])):
        print(f"   {sum(size[n] for n in names) / 1e6:7.1f} MB {len(names):4d}  {why}")
    print("goes in, but nothing seems to ask for it:")
    per = collections.defaultdict(list)
    for name in left:
        per[folder(name)].append(name)
    for where, names in sorted(per.items(), key=lambda each: -sum(size[n] for n in each[1])):
        names.sort(key=lambda n: -size[n])
        print(f"   {sum(size[n] for n in names) / 1e6:7.1f} MB {len(names):4d}  {where}: " + " ".join(n.rpartition("/")[2] for n in names[:5]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
