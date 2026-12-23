"""Papers and signs of NAME: python tools/town/NAME/prints_of.py"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"kit"))
from prints import *

sheet = Prints("NAME")


@sheet.page("note", .102, .152)
def note(c):
    c.paper("d9d0ae")
    for y in range(16, 150, 7): c.line(0, y, 102, y, .15, "8fa0a8")
    c.hand(8, 18, "Back before the tide.\nKey is where it was.", 5.2)
    c.age(.4, folds=[("y", 76)])


if __name__ == "__main__": sheet.save()
