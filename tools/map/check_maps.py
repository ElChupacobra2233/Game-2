"""Confirm that each printed site can also be found by its large-print grid.

Run python3 tools/map/check_maps.py at the repository root. Add --pixels to
reprint the two surveys and the folding road card in temporary storage.
"""
from argparse import ArgumentParser
from collections import defaultdict
import json
from math import radians, sin
import re
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest.mock import patch

from PIL import Image, ImageChops

import crossings
import printshop
import roads
import rag
import print_marker
import survey

ART = printshop.OUT
TEXT = json.loads((ART / "transcripts.json").read_text())
# Where the printer uses a separate pin its centre determines the lookup
# square. Text often straddles a grid line or sits in the next square.
PINS = {
    "1": "Fire 1", "S": "Bellwether Elementary", "H": "County Hospital",
    "SO": "Sheriff", "D": "Dispatch", "X": "Rail crossing",
    "P": "Apple packing", "2": "Fire 2", "T": "Old telephone exchange",
    "TX": "Radio tower", "M": "Pine Rest", "E": "Grange Hall",
    "C": "Old Cemetery", "A": "Fir Bend Camp",
}
TYPE = {
    "MILL ORCHARDS": "Mill Orchards", "BELL PEAK   2,610 FT": "Bell Peak 2,610 ft",
    "WEST BENCH": "West Bench", "BELL CREEK": "Bell Creek",
    "LOWER   ORCHARDS": "Lower Orchards", "Reservoir": "Reservoir",
    "R I D G E   C U T": "Ridge Cut", "LOW ROAD": "Low Road",
    "CIDER BRIDGE": "Cider Bridge", "QUARRY BRIDGE": "Quarry Bridge",
    "EAST RIDGE": "East Ridge", "FAIRVIEW": "Fairview",
    "MASON HEIGHTS": "Mason Heights", "Orchard   Terrace": "Orchard Terrace",
    "MOUNTAIN HWY": "Mountain Highway", "EAST CUT": "East Cut",
    "FOREST SERVICE RD": "Forest Service Road",
}
CAPTIONS = [
    "E1", "North Fork", "11 ft", "One lane", "Last turn at the dam gate",
    "No shoulder beyond the gate", "No room to pass", "E2", "Main highway",
    "24 ft", "Two lanes", "Freight gate at the co-op", "Upper apron off the west road",
    "Mind the bins on the right", "E4", "South turn", "18 ft", "Load posted",
    "Loose gravel under the lip", "Swing gate on the west side", "Closed by supper",
    "D2", "Service walk", "Fire 2", "Motor court", "No vehicle access",
    "Six minutes in boots", "Ask what they drove past",
]
# The night that leaves the station names ten areas for a pin. Each has to hold
# the circle, if there is one, and the lettering a player may take for the place.
TOWN = {
    "School": ("S", "BELLWETHER", "ELEMENTARY", "Bus 7  •  Gym"),
    "Bench": ("", "WEST BENCH"), "Pine": ("M", "PINE REST", "Motor Court"),
    "Sheriff": ("SO", "SHERIFF"),
    "Exchange": ("T", "OLD EXCHANGE", "telephone   /   vacant"),
    "Kit": ("", "me"), "Fire2": ("2", "FIRE 2", "double siren"),
    "Cider": ("", "CIDER BRIDGE"), "Quarry": ("", "QUARRY BRIDGE"),
    "Ridge": ("", "HYDRO DAM", "R I D G E   C U T"),
}


def require(ok, message):
    if not ok:
        raise AssertionError(message)


def grid(x, y):
    col, row = (x - 100) // 350, (y - 260) // 390
    require(0 <= col < 8 and 0 <= row < 4, f"Site outside grid at {x}, {y}")
    return chr(65 + int(col)) + str(int(row) + 1)


def check_locations():
    refs = defaultdict(list)
    coords = {}
    for line in TEXT["map"].splitlines():
        for cell, text in re.findall(r"\b([A-H][1-4]) +(.+?)(?=\b[A-H][1-4] +|$)", line):
            refs[cell].append(text)
    original_pin, original_label = roads.pin, roads.label

    def pin(x, y, code="", *args, **kwargs):
        if code in PINS:
            coords[PINS[code]] = grid(x, y)
        return original_pin(x, y, code, *args, **kwargs)

    def label(x, y, word, *args, **kwargs):
        if word in TYPE:
            coords[TYPE[word]] = grid(x, y)
        return original_label(x, y, word, *args, **kwargs)

    with patch.object(roads, "pin", pin), patch.object(roads, "label", label):
        roads.places()
    for name in [*PINS.values(), *TYPE.values()]:
        require(name in coords, f"Missing print on the road index for {name}")
        expected = coords[name]
        actual = [
            cell for cell, lines in refs.items()
            if any(part.strip().startswith(name) for line in lines for part in line.split("•"))
        ]
        require(actual == [expected], f"{name} printed in {expected}, transcribed under {actual}")
    return len(coords)


def layout():
    """The space every line of type takes on the road index, the circles of the
    pins, and what the blue pen adds: the word at the lane and its strokes."""
    words, circles, note, strokes = {}, {}, {}, []
    original_pin = roads.pin

    def pin(x, y, code="", color=printshop.GREEN, r=28):
        circles[code] = (x-r-6, y-r-6, x+r+6, y+r+6)
        original_pin(x, y, code, color, r)

    def space(x, y, word, size=40, face="narrow", color=None, align="mm", angle=0):
        face = "ink" if face in ("kit", "orders") else face
        left, top, right, bottom = printshop.font(face, size).getbbox(word, anchor=align)
        lean = abs(sin(radians(angle)))/2
        wide, high = (bottom-top)*lean, (right-left)*lean
        return x+left-wide, y+top-high, x+right+wide, y+bottom+high

    with patch.object(roads, "pin", pin), \
            patch.object(roads, "label", lambda x, y, word, *a, **k: words.update({word: space(x, y, word, *a, **k)})):
        roads.places()
    with TemporaryDirectory() as temporary, patch.object(printshop, "OUT", Path(temporary)), \
            patch.object(printshop.Sheet, "label", lambda _, x, y, word, *a, **k: note.update({word: space(x, y, word, *a, **k)})), \
            patch.object(printshop.Sheet, "drag", lambda _, points, *a, **k: strokes.append(list(points))):
        shutil.copy(ART / "map.png", temporary)
        roads.lane()
    return words, circles, note, strokes


def apart(a, b, gap=0.):
    return min(a[2], b[2])-max(a[0], b[0]) <= gap or min(a[3], b[3])-max(a[1], b[1]) <= gap


def check_areas():
    """The pin areas of the open night against the print, and the pen against the type."""
    source = (ART.parent / "ui/documents.gd").read_text()

    def table(name, kind):
        body = re.search(rf"const {name} := \{{(.*?)\n\}}", source, re.S)[1]
        return {key: [float(n) for n in numbers.split(",")]
                for key, numbers in re.findall(rf'"(\w+)":{kind}\(([^)]+)\)', body)}

    areas = {key: (3000*x, 2000*y, 3000*(x+w), 2000*(y+h)) for key, (x, y, w, h) in table("TOWN_AREAS", "Rect2").items()}
    spots = {key: (3000*x, 2000*y) for key, (x, y) in table("TOWN_SPOTS", "Vector2").items()}
    require(set(areas) == set(spots) == set(TOWN), "Areas, places and the list in this file differ")
    words, circles, note, strokes = layout()

    def inside(box, key, what):
        left, top, right, bottom = areas[key]
        require(left <= box[0] and top <= box[1] and box[2] <= right and box[3] <= bottom, f"{what} sticks out of the area {key}")

    for key, (code, *lettering) in TOWN.items():
        x, y = spots[key]
        inside((x-15, y-15, x+15, y+15), key, "The pin itself")
        if code:
            inside(circles[code], key, "Circle "+code)
        for word in lettering:
            inside({**words, **note}[word], key, word)
        for other in areas:
            require(other == key or apart(areas[key], areas[other], .01), f"The areas {key} and {other} overlap")
    x, y = strokes[0][-1]
    inside((x, y, x, y), "Kit", "The end of the lane")
    # The pen crosses roads, contours and the grid, but nothing anybody has to read.
    pen = list(note.values())
    for path in strokes:
        for (a, b), (c, d) in zip(path, path[1:]):
            pen += [(a+(c-a)*t/8-4, b+(d-b)*t/8-4, a+(c-a)*t/8+4, b+(d-b)*t/8+4) for t in range(9)]
    for word, box in words.items():
        require(all(apart(box, mark) for mark in pen), f"The lane runs through {word}")
    return len(areas)


def check_card():
    labels = []
    original = printshop.Sheet.label

    def printed(page, x, y, word, *args, **kwargs):
        if page.w == 3000:
            labels.append(word.lower())
        return original(page, x, y, word, *args, **kwargs)

    with patch.object(printshop.Sheet, "label", printed):
        crossings.render()
    require(TEXT["crossings"] == crossings.COPY, "Transcription stale on the road card")
    for phrase in CAPTIONS:
        term = phrase.lower()
        require(any(term in item for item in labels), "Missing card label " + phrase)
        require(term in TEXT["crossings"].lower(), "Missing readable card caption " + phrase)
    return len(CAPTIONS)


def reprint():
    with TemporaryDirectory() as temporary, patch.object(printshop, "OUT", Path(temporary)):
        # Keep the two copies of the same terrain field while printing.
        # This avoids calculating the elevation raster twice.
        field = survey.Survey()
        base = field.img.copy()
        with patch.object(field, "label", wraps=field.label) as lettering:
            field.print_plate()
        # Partial dates are easily lost under a new layer or on a reprint.
        # Both annotations are clues and have their own large-print copy.
        printed = [call.args[2] for call in lettering.call_args_list]
        for note in ["High water", "Nov. 16, 1965", "11 / 65"]:
            require(printed.count(note) == 1 and note in TEXT["map"], "Missing survey note " + note)
        with patch.object(survey, "terrain", lambda: base):
            roads.render()
        with patch("sys.argv", ["crossings.py", "--output", temporary]):
            crossings.main()
        rag.make(Path(temporary))
        print_marker.make(Path(temporary))
        # The hard-surface toolkit owns a global scene. Build it in a clean
        # interpreter so the comparison also covers the documented command.
        subprocess.run([sys.executable, str(Path(__file__).with_name("bus.py")),
                        "--output", temporary], check=True)
        require((ART / "bus7.glb").read_bytes() == (Path(temporary) / "bus7.glb").read_bytes(),
                "The miniature bus differs from its source mesh")
        print("Identical bus7.glb")
        for asset in ["desk_survey", "map", "crossings", "rag", "fleet", "print_marker"]:
            name = asset + ".png"
            with Image.open(ART / name) as first, Image.open(Path(temporary) / name) as second:
                require(first.size == second.size, f"{name} changed dimensions")
                difference = ImageChops.difference(first.convert("RGBA"), second.convert("RGBA"))
                require(not any(channel.getbbox() for channel in difference.split()),
                        f"Changed printed image {name}")
            print("Identical", name)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--pixels", action="store_true")
    if parser.parse_args().pixels:
        reprint()
    print(f"Verified {check_locations()} index locations and {check_card()} card observations.")
    print(f"The lane is clear of the type, and {check_areas()} pin areas hold what is printed there.")
