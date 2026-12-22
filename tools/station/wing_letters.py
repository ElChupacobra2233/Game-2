"""Lettering of the county shop: one round cutter led along a template, the way
name plates and instrument panels were engraved.

Every letter is a few strokes on a body one unit high. engrave() returns a mask
from 0 to 1 that wing_prints.py and wing_board.py fill with paint.
"""
from math import cos, sin, pi

import numpy as np
from PIL import Image, ImageDraw


def arc(x, y, a, b, start, end, n=14):
    """Part of an ellipse, in degrees, in the direction from start to end."""
    return [(x+a*cos(t), y+b*sin(t)) for t in np.linspace(start*pi/180, end*pi/180, n)]


ring = lambda x, y, a, b: arc(x, y, a, b, 90, 450, 26)
BOWL = [[(0, 0), (0, 1), (.32, 1)]+arc(.32, .74, .25, .26, 90, -90)+[(.32, .48), (0, .48)]]
SIX = [ring(.28, .31, .28, .31), arc(.60, .33, .60, .67, 103, 180)]
FORMS = {
    "A": (.66, [[(0, 0), (.33, 1), (.66, 0)], [(.112, .34), (.548, .34)]]),
    "B": (.60, [[(.33, .53), (0, .53), (0, 1), (.33, 1)]+arc(.33, .765, .22, .235, 90, -90), [(0, .53), (0, 0), (.33, 0)]+arc(.33, .265, .27, .265, -90, 90)]),
    "C": (.66, [arc(.37, .5, .37, .5, 48, 312, 22)]),
    "D": (.64, [[(.24, 0), (0, 0), (0, 1), (.24, 1)]+arc(.24, .5, .40, .5, 90, -90, 20)]),
    "E": (.52, [[(.52, 1), (0, 1), (0, 0), (.52, 0)], [(0, .52), (.42, .52)]]),
    "F": (.50, [[(.50, 1), (0, 1), (0, 0)], [(0, .52), (.41, .52)]]),
    "G": (.72, [arc(.37, .5, .37, .5, 48, 350, 24)+[(.72, .46), (.42, .46)]]),
    "H": (.62, [[(0, 0), (0, 1)], [(.62, 0), (.62, 1)], [(0, .52), (.62, .52)]]),
    "I": (.0, [[(0, 0), (0, 1)]]),
    "J": (.40, [[(.40, 1), (.40, .24)]+arc(.20, .24, .20, .24, 0, -160)]),
    "K": (.60, [[(0, 0), (0, 1)], [(.57, 1), (0, .36)], [(.21, .60), (.60, 0)]]),
    "L": (.50, [[(0, 1), (0, 0), (.50, 0)]]),
    "M": (.76, [[(0, 0), (0, 1), (.38, .28), (.76, 1), (.76, 0)]]),
    "N": (.61, [[(0, 0), (0, 1), (.61, 0), (.61, 1)]]),
    "O": (.76, [ring(.38, .5, .38, .5)]),
    "P": (.57, BOWL),
    "Q": (.76, [ring(.38, .5, .38, .5), [(.47, .24), (.76, -.05)]]),
    "R": (.58, BOWL+[[(.29, .48), (.58, 0)]]),
    "S": (.58, [arc(.29, .75, .26, .25, 28, 270)[:-1]+arc(.29, .255, .29, .255, 90, -156)]),
    "T": (.62, [[(0, 1), (.62, 1)], [(.31, 1), (.31, 0)]]),
    "U": (.61, [[(0, 1), (0, .29)]+arc(.305, .29, .305, .29, 180, 360)+[(.61, 1)]]),
    "V": (.66, [[(0, 1), (.33, 0), (.66, 1)]]),
    "W": (.92, [[(0, 1), (.22, 0), (.46, .82), (.70, 0), (.92, 1)]]),
    "X": (.60, [[(0, 0), (.60, 1)], [(0, 1), (.60, 0)]]),
    "Y": (.62, [[(0, 1), (.31, .47), (.62, 1)], [(.31, .47), (.31, 0)]]),
    "Z": (.57, [[(0, 1), (.56, 1), (0, 0), (.57, 0)]]),
    "0": (.58, [ring(.29, .5, .29, .5)]),
    "1": (.24, [[(.02, .78), (.22, 1), (.22, 0)]]),
    "2": (.56, [arc(.28, .72, .27, .28, 165, -33)+[(0, 0), (.56, 0)]]),
    "3": (.55, [arc(.26, .765, .24, .235, 150, -90)[:-1]+arc(.265, .265, .285, .265, 90, -152)]),
    "4": (.60, [[(.44, 0), (.44, 1), (0, .29), (.60, .29)]]),
    "5": (.55, [[(.50, 1), (.08, 1), (.045, .56)]+arc(.265, .325, .285, .325, 128, -152)]),
    "6": (.56, SIX),
    "7": (.54, [[(0, 1), (.54, 1), (.17, 0)]]),
    "8": (.56, [ring(.28, .76, .235, .24), ring(.28, .265, .28, .265)]),
    "9": (.56, [[(.56-x, 1-y) for x, y in stroke] for stroke in SIX]),
    "/": (.36, [[(0, -.06), (.36, 1.06)]]), "-": (.34, [[(0, .48), (.34, .48)]]), ".": (.0, [[(0, 0), (0, .004)]]), "=": (.42, [[(0, .36), (.42, .36)], [(0, .62), (.42, .62)]]),
    "+": (.44, [[(0, .48), (.44, .48)], [(.22, .26), (.22, .70)]]), "'": (.0, [[(0, 1), (0, .80)]]), "&": (.62, [arc(.27, .79, .19, .21, -40, 220)+[(.60, 0)], arc(.25, .25, .25, .25, 118, 385)]),
    "m": (.72, [[(0, 0), (0, .66)], arc(.18, .44, .18, .20, 170, 0)+[(.36, 0)], arc(.54, .44, .18, .20, 170, 0)+[(.72, 0)]]),
    "•": (.12, [[(.06, .5), (.061, .5)]]), "▸": (.36, [[(0, .22), (0, .78), (.36, .5), (0, .22)]]), " ": (.30, []),
}


def span(text, gap=.30):
    """Width of a line for a body height of one."""
    return sum(FORMS[c][0]+gap for c in text)-gap


def engrave(w, h, lines, wander=0., seed=0, zoom=4):
    """Mask of w by h pixels. A line is (text, x, y of the foot, height, stroke) with
    an optional anchor l, m or r. All sizes are in pixels of the mask."""
    page = Image.new("L", (w*zoom, h*zoom), 0)
    d = ImageDraw.Draw(page)
    rng = np.random.default_rng(seed)
    for text, x, y, size, stroke, *anchor in lines:
        x = x-span(text)*size*{"l": 0., "m": .5, "r": 1.}[anchor[0] if anchor else "l"]
        for c in text:
            wide, strokes = FORMS[c]
            dx, dy = rng.normal(0, wander, 2)
            fat = stroke*(2.6 if c == "•" else 1.)
            for line in strokes:
                pts = [((x+dx+px*size)*zoom, (y+dy-py*size)*zoom) for px, py in line]
                d.line(pts, 255, max(1, round(fat*zoom)), joint="curve")
                r = fat*zoom/2
                for px, py in (pts[0], pts[-1]): d.ellipse((px-r, py-r, px+r, py+r), fill=255)
            x += (wide+.30)*size
    return np.asarray(page.resize((w, h), Image.BOX), float)/255


if __name__ == "__main__":
    rows = ["ABCDEFGHIJKLM", "NOPQRSTUVWXYZ", "0123456789 /-.=+'&•▸"]
    Image.fromarray((engrave(900, 260, [(t, 20, 70+80*i, 48, 6) for i, t in enumerate(rows)])*255).astype("u1")).save("letters.png")
