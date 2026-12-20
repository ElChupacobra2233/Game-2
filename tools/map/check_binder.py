"""Check printed labels against their transcripts, survey grid and campaign cases.

Run from the repository root with python tools/map/check_binder.py. Optional
--pixels performs a slower, exact regeneration check for all six campaign sheets.
"""
from argparse import ArgumentParser
from collections import defaultdict
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory
from unittest.mock import patch

from PIL import Image, ImageChops

import binder
import documents
import printshop

ART = printshop.OUT
TEXT = json.loads((ART / "transcripts.json").read_text())
FACTS = {
    "roster": ["4820", "6550", "4419", "4170", "5036", "East Ridge Market", "6211"],
    "routes": ["Ice machine", "Room 6", "Pine Rest", "6211", "stock pens", "sand drag",
               "triangle", "white diamond", "through road", "cemetery", "ford", "high trail",
               "6 min east", "4 min west", "4 min local", "5 min via Ridge if clear"],
    "gates": ["10.5 m", "amber", "11.2 m", "spill", "Ridge Cut shoulder", "packing spur",
              "stop freight", "Fir Bend Camp", "confirm evacuation", "one channel at a time"],
    "pairs": ["through the incident time", "TAPE records sworn traffic", "isolates without answering",
              "flood party line", "test", "listen", "cut", "disconnect", "standby dc"],
    "inquest": ["Jean Parr", "Fir Bend Camp", "six orchard hands", "board fire at 00:51",
                "SOUTH release at 00:42", "One man made me spell his twice"],
    "relief": ["first entry", "Board No. 2", "14:06", "1406", "beige phone",
               "06 OLD", "06 SHUNT", "05 DESK", "05 TAPE"]
}


def require(ok, message):
    if not ok:
        raise AssertionError(message)


def clean(value):
    return " ".join(value.lower().split())


def survey(x, y):
    return chr(65 + int((x - 100) // 350)) + str(1 + int((y - 260) // 390))


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--pixels", action="store_true")
    args = parser.parse_args()
    labels = defaultdict(list)
    name = "map"
    draw = printshop.Sheet.label

    def trace(self, x, y, words, *args, **kwargs):
        labels[name].append((words, x, y))
        draw(self, x, y, words, *args, **kwargs)

    with TemporaryDirectory() as td, patch.object(printshop, "OUT", Path(td)), patch.object(printshop.Sheet, "label", trace):
        # Import here to observe the labels captured by the map's bound methods.
        import roads
        roads.places()
        for name in ("directory", "archive"):
            with patch.object(printshop.Sheet, "finish"):
                getattr(documents, name)()
        for name, render in binder.PAGES.items():
            sheet, transcript, folds, wear = render()
            require(TEXT[name] == transcript, f"{name} transcript differs from the generator")
            if args.pixels:
                sheet.finish(name, folds, wear)
                with Image.open(Path(td)/f"{name}.png") as fresh, Image.open(ART/f"{name}.png") as current:
                    diff = ImageChops.difference(fresh.convert("RGB"), current.convert("RGB"))
                    require(diff.getbbox() is None, f"Re-render {name}.png")

    printed = {name: clean(" ".join(word for word, _, _ in rows)) for name, rows in labels.items()}
    for name, facts in FACTS.items():
        for fact in facts:
            for medium, words in [("paper", printed[name]), ("transcript", clean(TEXT[name]))]:
                require(clean(fact) in words, f"{name} {medium} is missing {fact}")

    for i, gate in enumerate(["HOLD", "NORTH", "MILL", "SOUTH"], start=1):
        # Match physical legends and keyboard shortcuts, independent of zero-based events.
        legend = f"{i:02d} {gate}"
        require(clean(legend) in printed["gates"] and clean(legend) in clean(TEXT["gates"]),
                f"Spillway key {i} must be labelled {gate}")
    # Match each contact to the square containing its place on the original map.
    locations = {clean(text): survey(x, y) for text, x, y in labels["map"]}
    for grid, place, person, _, number in binder.NIGHT:
        site = clean(place).removesuffix(" market")
        require(locations[site] == grid, f"{person} grid mismatch at {site}")
        y = next(y for word, _, y in labels["roster"] if word == number)
        same_row = [word for word, _, row in labels["roster"] if abs(row-y) <= 25]
        require(all(w in same_row for w in (grid, place, person, number)), f"Wrong row for {person} on printed roster")

    # The relief procedure needs the register, even with a screen reader.
    first = re.search(r"\b\d\d[.:]\d\d\b", printed["archive"])[0].replace(".", "")
    require(first == "0037" and "00:37" in TEXT["archive"], "Relief register lost first entry")
    require(first not in printed["relief"] + TEXT["relief"], "Relief sheet reveals the answer")
    for key in ("roster", "directory"):
        require("0188" not in printed[key] + TEXT[key], "West phone is unlisted")

    # A dispatch option can appear independently of a phone conversation.
    # Include every offered VHF channel as well as missed ordinary messages.
    campaign = ART.parent / "campaign"
    routes = choices = callbacks = 0

    def verify_line(line, event):
        if line in (first, "0188"):
            return
        documented = any(line in printed[k] and line in TEXT[k] for k in ("roster", "directory"))
        require(documented, f"No printed contact {line} for {event}")

    if (campaign / "cases.json").exists():
        cases = json.loads((campaign / "cases.json").read_text())
        for case in cases:
            for line in case.get("calls", {}):
                verify_line(line, case["id"])
                routes += 1
            for option in case["choices"]:
                verify_line(option["via"], case["id"])
                choices += 1
        booth = next(case for case in cases if case["id"] == "booth")
        clue = next(option for option in booth["choices"] if option["id"] == "wall")
        lines = json.loads((campaign / "lines.json").read_text())
        words = clean(" ".join(row["text"] for row in lines[clue["voice"]]))
        require(clue.get("ask") and clue["via"] == "5036" and "zero one eight eight" in words,
                "Lyle must disclose the unlisted phone number before the player needs to use it")
    if (campaign / "callbacks.json").exists():
        for event in json.loads((campaign / "callbacks.json").read_text()):
            for variant in event["variants"]:
                verify_line(variant["number"], event["id"])
                callbacks += 1
    print(f"Backed {sum(map(len, FACTS.values()))} clues with print and text. Checked 5 survey locations, "
          f"{routes} case contacts, {choices} dispatch options and {callbacks} callback variants.")
    if args.pixels:
        print("All six production sheets match their regenerated RGB pixels.")


if __name__ == "__main__":
    main()
