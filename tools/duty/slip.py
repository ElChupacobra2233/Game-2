#!/usr/bin/env python3
"""The slip that lies there after a night: a telephone message, off the pink pad.

Only the form is in the picture, with the ring round the line and the initials
that whoever took the call put on every one. The rest is written in game by
game/ui/slip.gd, which shares the places below. The ticks lie in a picture of
their own, because not every call was for the same thing.

    python tools/duty/slip.py          then import the project
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools/map"))
import stock  # noqa: E402
from printshop import Sheet  # noqa: E402

OUT = ROOT/"game/art/slip.png"
TICKS = ROOT/"game/art/slip_ticks.png"
K = 2.4                     # picture pixels to a design pixel
W, H = 560, 580             # the slip in design pixels
STOCK = "#e2b2a6"           # the county buys the pink ones
INK = "#33363a"
PALE = "#93716a"
PEN = "#24408a"

LEFT, RIGHT = 34, 526
ROWS = [112, 153, 194, 235]                 # to, date, time, of
LINES = [316+36*i for i in range(5)]        # the message
SIGNED = 514
BOXES = ("TELEPHONED", "CAME TO SEE YOU", "WANTS TO SEE YOU", "RETURNED YOUR CALL", "PLEASE CALL", "WILL CALL AGAIN")
TICK = (30, 26.7)            # one tick, with room round it
# Whoever tore it off had wet hands.
LIFE = dict(old=.10, pulp=.62, rough=.9, slant=4, tint=(.9, 1., 1.08), grime=20.,
            nicks={"t": [(.31, 13, 9), (.72, 18, 11)]},
            creases=[(.86, 1.02, 1.02, .84, .7)],
            marks=[("tide", 1.03, 1.02, 170, .8), ("drops", .80, .90, 120, .45), ("thumb", .955, .40, 50, .6),
                   ("smear", .42, .965, 220, .4)])


def printed():
    s = Sheet((round(W*K), round(H*K)), STOCK, 2174)
    p = lambda *v: tuple(round(i*K) for i in v)
    say = lambda x, y, t, size, face="narrow", ink=INK, align="ls": s.label(*p(x, y), t, round(size*K), face, ink, align)
    rule = lambda x, y, u, v, ink=INK, w=.8: s.line([p(x, y), p(u, v)], ink, max(1, round(w*K)))

    say(LEFT, 60, "TELEPHONE MESSAGE", 36)
    say(398, 59, "LINE", 13, "reg")
    for i, x in enumerate((444, 478, 512)):
        say(x, 60, str(i+1), 24, "narrow", INK, "ms")
    s.loop(*p(478.5, 51), *p(12, 14), PEN, .1, "ball", round(1.75*K))
    rule(LEFT, 74, RIGHT, 74, INK, 3)

    for y, name in zip(ROWS, ("TO", "DATE", "TIME", "OF")):
        say(LEFT, y-4, name, 13, "reg")
        rule(LEFT+42, y, 330, y, PALE)
    for i, name in enumerate(BOXES):
        y = 88+26*i
        s.box((*p(352, y), *p(366, y+14)), None, INK, round(.9*K))
        say(375, y+12.4, name, 13, "reg")

    say(LEFT, 268, "MESSAGE", 13, "reg")
    for y in LINES:
        rule(LEFT, y, RIGHT, y, PALE)
    say(LEFT, SIGNED-4, "TAKEN BY", 13, "reg")
    rule(LEFT+62, SIGNED, 268, SIGNED, PALE)
    # Initials nobody could swear to.
    s.drag([p(112, 509), p(118, 489), p(123, 507), p(130, 492), p(134, 508), p(143, 497), p(150, 506),
            p(171, 499), p(196, 503)], PEN, "ball", round(1.9*K))
    say(292, SIGNED-4, "STATION", 13, "reg")
    rule(292+54, SIGNED, RIGHT, SIGNED, PALE)
    say(LEFT, H-22, "Form 41    50 TO THE PAD", 11, "reg")
    say(RIGHT, H-22, "DO NOT KEEP CALLERS WAITING", 11, "reg", INK, "rs")
    return s


def ticks(n=4):
    """Down, and away up without looking. How much ink there is, in alpha."""
    w, h = round(TICK[0]*K), round(TICK[1]*K)
    out = np.zeros((h, w*n, 4), np.uint8)
    rng = np.random.default_rng(41)
    for i in range(n):
        s = Sheet((w, h), "#ffffff", 300+i)
        wag = lambda x, y, by=1.: (round((x+rng.normal(0, by))*K), round((y+rng.normal(0, by*.7))*K))
        s.drag([wag(5.5, 15.5), wag(9.5, 21.5, .6), wag(14, 12), wag(24.5, 3.5, 1.4)], "#000000", "ball", round(1.9*K))
        out[:, i*w:(i+1)*w, 3] = 255-np.asarray(s.img.convert("L"))
    out[..., :3] = 255
    return Image.fromarray(out)


if __name__ == "__main__":
    stock.save(*stock.live(printed(), [], LIFE, 1.), OUT)
    ticks().save(TICKS, optimize=True)
    for path in (OUT, TICKS):
        print(path, Image.open(path).size, path.stat().st_size//1024, "KB")
