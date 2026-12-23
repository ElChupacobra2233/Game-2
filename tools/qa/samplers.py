#!/usr/bin/env python3
"""Count the pictures each spatial shader reads.

Many cards have sixteen texture units for one program. The renderer keeps the
upper ones: the live shadow has unit 13, the copy of the screen 10 and the depth
9. A material fills them from 0, so an opaque one may read 13 pictures and one
that is drawn in the blended pass 9. The screen and the depth do not count.
"""
import pathlib
import re
import sys

OPAQUE = 13
BLENDED = 9
OWN_UNIT = ("hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture")
ROOT = pathlib.Path(__file__).resolve().parents[2] / "game"


def bare(text):
    return re.sub(r"(?<!:)//[^\n]*|/\*.*?\*/", "", text, flags=re.S)


def true(rest, defined, path):
    """Whether a condition made of defined(), !, && and || holds."""
    text = re.sub(r"defined\s*\(\s*(\w+)\s*\)|defined\s+(\w+)", lambda m: str(int((m[1] or m[2]) in defined)), rest)
    if not re.fullmatch(r"[01!&|()\s]+", text):
        raise SystemExit(f"{path}: tools/qa/samplers.py cannot read #if {rest}")
    return bool(eval(text.replace("!", " not ").replace("&&", " and ").replace("||", " or ")))


def lines(path, defined):
    """The lines the compiler sees, with includes and conditions followed."""
    open_ = []  # For each condition: whether this branch counts, and whether one did.
    for line in bare(path.read_text(encoding="utf-8")).splitlines():
        word = re.match(r"\s*#\s*(\w+)\s*(.*)", line)
        if not word:
            if all(state[0] for state in open_):
                yield line
            continue
        kind, rest = word[1], word[2].strip()
        if kind in ("ifdef", "ifndef"):
            holds = (rest in defined) == (kind == "ifdef")
            open_.append([holds, holds])
        elif kind == "else":
            open_[-1] = [not open_[-1][1], True]
        elif kind == "endif":
            open_.pop()
        elif kind == "if":
            holds = true(rest, defined, path)
            open_.append([holds, holds])
        elif kind == "elif":
            before = open_[-1][1]
            holds = not before and true(rest, defined, path)
            open_[-1] = [holds, before or holds]
        elif not all(state[0] for state in open_):
            continue
        elif kind == "define":
            defined.add(re.match(r"\w+", rest)[0])
        elif kind == "undef":
            defined.discard(rest)
        elif kind == "include":
            name = rest.strip('"')
            target = ROOT / name[6:] if name.startswith("res://") else path.parent / name
            yield from lines(target, defined)


def count(path):
    text = "\n".join(lines(path, set()))
    if not re.search(r"shader_type\s+spatial", text):
        return None
    names, own = [], False
    for name, size, hints in re.findall(r"\buniform\s+(?:\w+\s+)*?[iu]?sampler\w+\s+(\w+)\s*(?:\[\s*(\w+)\s*\])?([^;]*);", text):
        if any(hint in hints for hint in OWN_UNIT):
            own = True
        elif size:
            names += [f"{name}[{i}]" for i in range(int(size))]
        else:
            names.append(name)
    modes = " ".join(re.findall(r"render_mode([^;]*);", text))
    clear = re.search(r"\bALPHA\b", text) and not re.search(r"\bALPHA_SCISSOR_THRESHOLD\b", text)
    blended = own or bool(clear) or bool(re.search(r"blend_(?!mix)", modes))
    return names, BLENDED if blended else OPAQUE


def main():
    seen, most, failed = 0, {OPAQUE: 0, BLENDED: 0}, 0
    for path in sorted(ROOT.rglob("*.gdshader")):
        if ".godot" in path.parts:
            continue
        found = count(path)
        if found is None:
            continue
        seen += 1
        names, limit = found
        most[limit] = max(most[limit], len(names))
        if len(names) > limit:
            failed += 1
            print(f"{path.relative_to(ROOT)} reads {len(names)} pictures, {limit} fit: {', '.join(names)}", file=sys.stderr)
    if not seen:
        sys.exit("No spatial shader found")
    print(f"Samplers: {seen} spatial shaders, opaque at most {most[OPAQUE]} of {OPAQUE}, blended {most[BLENDED]} of {BLENDED}, {failed} failed")
    sys.exit(failed > 0)


main()
