"""Papers and prints in Alice Dunn's house: python tools/town/house/prints_of.py

The chart, the labels, the good platter and the photographs are drawn in papers.py.
"""
import sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parents[2]/"kit")]
import numpy as np
from PIL import Image
from prints import *
import papers

sheet = Prints("house")


def picture(name, wide, high, make, density=2400, gloss=.2):
    """A page that papers.py has drawn as an array."""
    @sheet.page(name, wide, high, density)
    def page(c):
        c.im.paste(Image.fromarray(np.clip(make(), 0, 255).astype("u1")).convert("RGB").resize(c.im.size, Image.LANCZOS))
        c.gloss(gloss)


picture("chart", .216, .280, papers.chart_front, 3400)
picture("label_white", .0545, .036, lambda: papers.label("white"), 7000)
picture("label_yellow", .0545, .036, lambda: papers.label("yellow"), 7000)
picture("platter", .364, .364, papers.glaze, 2200, .9)
picture("photographs", 1., .25, papers.photographs, 1500, .85)


@sheet.page("calendar", .24, .36)
def calendar(c):
    c.paper("d9d2bb")
    c.box(8, 8, 232, 172, fill="7f8b80")
    # A river between hills, printed in three tired colours.
    c.shape([(8, 96), (60, 60), (110, 88), (165, 48), (232, 84), (232, 172), (8, 172)], "5c6b5f")
    c.shape([(8, 126), (70, 104), (150, 122), (232, 106), (232, 172), (8, 172)], "49564a")
    c.shape([(96, 172), (118, 142), (112, 124), (128, 122), (138, 142), (150, 172)], "a9b0a5")
    c.text(120, 186, "BELLWETHER FEED & SEED", 6.4, BOLD, anchor="mm")
    c.text(120, 202, "NOVEMBER 1997", 8.4, BOLD, anchor="mm")
    for i, day in enumerate("SMTWTFS"): c.text(23+i*32.4, 218, day, 4.2, BOLD, anchor="mm")
    for d in range(1, 31):
        k = d+5								# The first was a Saturday.
        x, y = 23+(k % 7)*32.4, 234+(k//7)*21.
        c.text(x, y, str(d), 6., BOLD, anchor="mm")
        if d < 14: c.line(x-8, y+5, x+8, y-6, .7, "39466a")		# She crosses her days off.
    c.age(.5)


@sheet.page("clock", .21, .21)
def clock(c):
    c.paper("d8d2bd")
    c.disc(105, 105, 101, line="4d4a42", mm=1.)
    for k in range(60):
        a = np.pi*k/30
        r = 88 if k % 5 else 84
        c.line(105+r*np.sin(a), 105-r*np.cos(a), 105+95*np.sin(a), 105-95*np.cos(a), .7 if k % 5 else 1.7)
    for k in range(1, 13):
        a = np.pi*k/6
        c.text(105+70*np.sin(a), 105-70*np.cos(a), str(k), 12, BOLD, anchor="mm")
    c.text(105, 138, "ELECTRIC", 3.2, BOLD, anchor="mm")
    c.age(.4)


@sheet.page("tin", .30, .10)
def tin(c):
    c.paper("5a6b57")
    for x in (75, 225):
        c.box(x-52, 14, x+52, 86, fill="cfc6a4", line="3a4638", mm=1.2, r=6)
        c.text(x, 40, "FLOUR", 15, BOLD, anchor="mm")
        c.text(x, 66, "HARBOR MILLS", 5, BOLD, anchor="mm")
    c.age(.6)


@sheet.page("bulletin", .14, .21)
def bulletin(c):
    c.paper("d6d3c6")
    c.text(70, 24, "WEST BENCH GRANGE", 5, BOLD, anchor="mm")
    c.text(70, 40, "Potluck supper", 6.4, anchor="mm")
    c.text(70, 52, "Saturday the 22nd", 4.6, anchor="mm")
    c.line(20, 64, 120, 64, .4)
    c.hand(22, 82, "bring the good\nplatter", 9)
    c.age(.4, folds=[("y", 105)])


if __name__ == "__main__": sheet.save()
