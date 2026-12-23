"""The pad of room six on its own, for the corkboard: ~/.venv-kit/bin/python tools/town/motel_out/pad.py

The same page as in the room (tools/town/motel/prints_of.py), three times as fine,
102 by 152 mm, without its gloss. Writes game/town/papers/pad.png.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools"/"town"/"motel"))
from prints_of import sheet
from prints import Canvas

wide, high, _, paint = sheet.pages["pad"]
page = Canvas("pad", wide, high, 6000)
paint(page)
to = ROOT/"game"/"town"/"papers"/"pad.png"
to.parent.mkdir(exist_ok=True)
Image.fromarray(np.asarray(page.done())[..., :3].astype("u1")).save(to, optimize=True)
print(to.relative_to(ROOT), Image.open(to).size, round(to.stat().st_size/1e3), "KB")
