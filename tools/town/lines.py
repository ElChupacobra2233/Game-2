#!/usr/bin/env python3
"""Makes game/town/lines.json out of docs/town/night.txt, the script of the new night.

    python3 tools/town/lines.py            write the file
    python3 tools/town/lines.py --check    write nothing, only say what is wrong
    python3 tools/town/lines.py --unused   name the scenes that no script in game/town says

Every line gets a name, t_<scene>_<number>, and a line "= name_3" keeps the name of
the recording it borrows, from the old night or from this one. A line that comes from
elsewhere than its scene says so: "Owen (whisper) [local]: ...". It ends with 1 when a
speaker, a channel or a tone of voice is unknown, when a scene stands there twice, or
when a script in game/town asks for a scene that nobody has written.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "docs/town/night.txt"
OLD = ROOT / "game/sim/lines.json"
OUT = ROOT / "game/town/lines.json"

CHANNELS = {"phone", "red", "speaker", "radio", "local", "door", "loudspeaker", "intercom", "headset"}
TONES = {"whisper", "tired", "urgent", "panic", "relief", "grief"}
SPEAKERS = {
    "Voice", "You", "Kit", "Cal", "Owen", "Alice", "Ora", "Sol", "Dell", "Lyle", "Vega", "June", "Woman",
    "Tomas", "Pete", "Wesley", "Joe", "Manny", "Glen",
}

HEAD = re.compile(r"^== ([a-z0-9_]+) \| ([a-z]+)$")
SPOKEN = re.compile(r"^([A-Z][A-Za-z ]*?)(?: \(([a-z]+)\))?(?: \[([a-z]+)\])?: (.+)$")
SOUND = re.compile(r"^(\[.+) \| ([a-z0-9_]+)$")
SCENE = r"([a-z][a-z0-9_]*)"

# Where a script names a scene: say("x"), "heard:x", the steps of night.gd, and lists
# of hints. In the other scripts a list counts when it names a scene that is written.
CALLS = [
    re.compile(r"\bsay\(\"" + SCENE + r"\"\)"),
    re.compile(r"\"heard:" + SCENE + r"\""),
    re.compile(r"\[\"(?:say|ask)\",\"" + SCENE + r"\""),
    re.compile(r"\[\"ring\",\"(?:red|beige)\",\"" + SCENE + r"\""),
    re.compile(r"\[\"ring\",\"(?:red|beige)\",\"[a-z0-9_]+\",\"[^\"]*\",\"" + SCENE + r"\""),
]
HINTS = re.compile(r"\[((?:\"[a-z0-9_]+_[a-z0-9_]+\",\s*)+\"[a-z0-9_]+_[a-z0-9_]+\")\]")
PREFIX = re.compile(r"\bsay\(\"" + SCENE + r"_\"\s*\+")


def read(path, old, wrong):
    """The scenes as they stand in the script, borrowed lines still open."""
    scenes = {}
    now = None
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = line.strip()
        where = f"{path.name}:{number}: "
        if not line or line.startswith("#"):
            continue
        if line.startswith("=="):
            head = HEAD.match(line)
            if not head:
                wrong.append(where + "not a head like '== scene | channel': " + line)
                now = None
                continue
            name, channel = head.groups()
            if channel not in CHANNELS:
                wrong.append(where + f"unknown channel {channel}")
            if name in scenes:
                wrong.append(where + f"{name} stands there twice")
            if name in old:
                wrong.append(where + f"{name} is a scene of the old night already")
            now = scenes.setdefault(name, [])
            now.append({"channel": channel})
            continue
        if now is None:
            wrong.append(where + "belongs to no scene: " + line)
            continue
        row = {"id": f"t_{list(scenes)[-1]}_{len(now) - 1}", "channel": now[0]["channel"]}
        spoken, sound = SPOKEN.match(line), SOUND.match(line)
        if line.startswith("= "):
            row["take"] = line[2:].strip()
            row["where"] = where
        elif sound:
            row.update(speaker="", text=sound.group(1), cue=sound.group(2))
        elif line.startswith("["):
            wrong.append(where + "a sound without its word behind a | : " + line)
            continue
        elif spoken:
            speaker, tone, channel, text = spoken.groups()
            if speaker not in SPEAKERS:
                wrong.append(where + f"unknown speaker {speaker}")
            if tone and tone not in TONES:
                wrong.append(where + f"unknown tone of voice {tone}")
            if channel and channel not in CHANNELS:
                wrong.append(where + f"unknown channel {channel}")
            row["channel"] = channel or row["channel"]
            row["speaker"] = speaker
            if tone:
                row["delivery"] = tone
            row["text"] = text
        else:
            wrong.append(where + "neither spoken nor a sound: " + line)
            continue
        now.append(row)
    for name, rows in scenes.items():
        rows.pop(0)
        if not rows:
            wrong.append(f"{path.name}: {name} is empty")
    return scenes


def borrow(scenes, old, wrong):
    """Fills in the lines that use another recording."""
    for rows in scenes.values():
        for row in rows:
            take = row.pop("take", None)
            where = row.pop("where", "")
            if take is None:
                continue
            scene, _, number = take.rpartition("_")
            source = scenes.get(scene, old.get(scene, []))
            if not number.isdigit() or int(number) >= len(source) or "take" in source[int(number)]:
                wrong.append(where + "there is no line " + take)
                row.update(speaker="", text="[" + take + "]")
                continue
            lent = source[int(number)]
            row["id"] = lent.get("id", take)
            row.update({key: lent[key] for key in ("speaker", "delivery", "text", "cue") if key in lent})


def asked_for(written):
    """Scene names in the scripts of the town, with the place where each stands."""
    found, words = {}, set()
    for path in sorted((ROOT / "game/town").rglob("*.gd")):
        text = path.read_text(encoding="utf-8")
        words |= set(re.findall(r"\"([a-z0-9_]+)\"", text))
        for number, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("#"):
                continue
            names = [name for call in CALLS for name in call.findall(line)]
            for group in HINTS.findall(line):
                hints = re.findall(r"[a-z0-9_]+", group)
                if path.name == "night.gd" or written.intersection(hints):
                    names += hints
            for name in names:
                found.setdefault(name, f"{path.relative_to(ROOT)}:{number}")
            for start in PREFIX.findall(line):
                found.setdefault(start + "_", f"{path.relative_to(ROOT)}:{number}")
    return found, words


def write(scenes):
    out = []
    for name, rows in scenes.items():
        lines = ",\n".join("\t\t" + json.dumps(row, ensure_ascii=False) for row in rows)
        out.append(f"\t{json.dumps(name)}: [\n{lines}\n\t]")
    return "{\n" + ",\n".join(out) + "\n}\n"


def main():
    wrong = []
    old = json.loads(OLD.read_text(encoding="utf-8"))
    scenes = read(SCRIPT, old, wrong)
    borrow(scenes, old, wrong)
    asked, words = asked_for(scenes.keys() | old.keys())
    # The sample night brings its own words, and a stand-in may name anything.
    own = (ROOT / "game/town/sample_night.gd")
    own = own.read_text(encoding="utf-8") if own.exists() else ""
    for name, where in asked.items():
        known = name in scenes or name in old or f'"{name}"' in own and "sample_night" in where
        if name.endswith("_"):
            known = any(scene.startswith(name) for scene in scenes)
        if not known and "/blank/" not in where and "sample_night" not in where:
            wrong.append(f"{where}: nobody has written {name}")
    if "--unused" in sys.argv:
        print("\n".join(name for name in scenes if name not in words))
        return 0
    text = write(scenes)
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            wrong.append(f"{OUT.relative_to(ROOT)} is older than the script. Run tools/town/lines.py")
    else:
        OUT.write_text(text, encoding="utf-8")
    print("\n".join(wrong + [f"{len(scenes)} scenes, {sum(map(len, scenes.values()))} lines, {len(wrong)} faults"]))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
