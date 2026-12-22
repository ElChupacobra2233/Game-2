#!/usr/bin/env python3
"""The blanks the closing report is typed on: the desk's own copy, half a page,
and the second sheet with the page from the clipboard.

Only what the county printed is in the pictures. The time, the subject and the
narrative are struck in game by game/ui/report.gd, the names are written by
game/ui/report_names.gd. They share the places below. The rules are 38 design
pixels apart, one line of type.

    python tools/duty/report.py        then import the project
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools/map"))
from printshop import Sheet  # noqa: E402

OUT = ROOT/"game/art/report.png"
SECOND = ROOT/"game/art/report_2.png"
K = 2.4                     # picture pixels to a design pixel
W, H = 1010, 610            # the sheet in design pixels
STOCK = "#dfbfab"           # pink once
INK = "#3d4a46"
PALE = "#8d8a7c"
SPOT = "#8c4a3c"

LEFT, RIGHT = 66, 948
FIELDS = 160                # top of the row of boxes
SUBJECT = 218
RULES = [342+38*i for i in range(6)]
# On the second sheet the page from the desk covers the left half.
COLUMN = 456
REMARKS = [152+38*i for i in range(12)]
rng = np.random.default_rng(583)


def second():
    s = Sheet((round(W*K), round(H*K)), STOCK, 584)
    p = lambda *v: tuple(round(i*K) for i in v)
    say = lambda x, y, t, size, face="narrow", ink=INK, align="ls": s.label(*p(x, y), t, round(size*K), face, ink, align)
    rule = lambda x, y, u, v, ink=INK, w=.8: s.line([p(x, y), p(u, v)], ink, max(1, round(w*K)))
    say(COLUMN, 78, "INCIDENT REPORT", 34)
    say(COLUMN+272, 77, "SHEET 2", 17, "bold")
    say(RIGHT, 78, "No.  0583", 24, "rubber", SPOT, "rs")
    rule(COLUMN, 92, RIGHT, 92, INK, 3)
    say(COLUMN+8, 110, "REMARKS.   ATTACH THE DESK PAGE AT LEFT.", 13, "reg")
    for y in REMARKS:
        rule(COLUMN, y, RIGHT, y, PALE, .7)
    for x in (COLUMN, RIGHT):
        rule(x, 92, x, REMARKS[-1])
    say(RIGHT, H-14, "DESK KEEPS THIS COPY", 13, "bold", INK, "rs")
    return np.asarray(s.img, np.float32)


def printed():
    s = Sheet((round(W*K), round(H*K)), STOCK, 583)
    p = lambda *v: tuple(round(i*K) for i in v)
    say = lambda x, y, t, size, face="narrow", ink=INK, align="ls": s.label(*p(x, y), t, round(size*K), face, ink, align)
    rule = lambda x, y, u, v, ink=INK, w=.8: s.line([p(x, y), p(u, v)], ink, max(1, round(w*K)))

    s.seal(*p(108, 90), round(39*K), INK)
    say(167, 69, "BELLWETHER COUNTY   /   COMMUNICATIONS", 17, "bold")
    say(166, 125, "INCIDENT REPORT", 61)
    say(RIGHT, 69, "Form 22    REV. 3/91", 14, "type", INK, "rs")
    say(RIGHT, 122, "No.  0583", 24, "rubber", SPOT, "rs")
    rule(LEFT, 145, RIGHT, 145, INK, 3)

    # Date, desk, on watch, closed. The last box is left for the rubber stamp.
    for y in (FIELDS, SUBJECT):
        rule(LEFT, y, RIGHT, y)
    for x, name in ((LEFT, "DATE"), (212, "DESK"), (330, "ON WATCH"), (532, "CLOSED"), (668, "RECEIVED")):
        rule(x, FIELDS, x, SUBJECT)
        say(x+8, FIELDS+16, name, 13, "reg")

    say(LEFT+8, SUBJECT+17, "SUBJECT", 13, "reg")
    rule(LEFT, SUBJECT+58, RIGHT, SUBJECT+58)
    say(LEFT+8, SUBJECT+76, "NARRATIVE.   STATE ONLY WHAT WAS HEARD OR SEEN FROM THE DESK.", 13, "reg")
    for y in RULES:
        rule(LEFT, y, RIGHT, y, PALE, .7)
    for x in (LEFT, RIGHT):
        rule(x, FIELDS, x, RULES[-1])
    say(LEFT, H-27, "WHITE   RECORDS          CANARY   SHERIFF’S OFFICE          PINK   DESK", 14, "reg")
    say(RIGHT, H-27, "DESK KEEPS THIS COPY", 13, "bold", INK, "rs")
    return np.asarray(s.img, np.float32)


def cloud(size, sx=1.):
    z = nd.gaussian_filter(rng.standard_normal((round(H*K), round(W*K))), (size, size*sx))
    return z/z.std()


def sheet(ink, thumbs, glove):
    h, w = ink.shape[:2]
    y, x = np.mgrid[:h, :w].astype(np.float32)
    bare = np.array([int(STOCK[i:i+2], 16) for i in (1, 3, 5)], np.float32)
    # Offset on cheap stock: the solid parts are starved here and there.
    cover = np.clip(np.abs(ink-bare).sum(2)/300., 0, 1)
    starved = np.clip(.13+.10*cloud(2.2)+.10*cloud(24), 0, .55)*cover
    page = ink+(bare-ink)*starved[..., None]

    # The dye has gone where light reached it, and yellow at the rim.
    rim = np.minimum(np.minimum(x, w-x), np.minimum(y, h-y))/K
    faded = np.clip(.45*np.exp(-rim/16)+.16*np.exp(-rim/70)+.06*cloud(150)+.03*cloud(40), 0, 1)
    page = page*(1-faded[..., None])+np.array([205, 184, 148], np.float32)*faded[..., None]*(page/bare)
    page *= (1+.012*cloud(1.0)+.010*cloud(5)+.012*cloud(60))[..., None]

    # It was the third sheet of the set. The hand that filled in the others
    # pressed through to it, and the carbon came off on the thumb.
    for cx, cy, r, deep in thumbs:
        u, v = x/K-cx, y/K-cy
        turn = .5
        a, b = u*np.cos(turn)+v*np.sin(turn), -u*np.sin(turn)+v*np.cos(turn)
        spot = np.exp(-((a/r)**2+(b/(r*.68))**2)**1.6)
        whorl = .5+.5*np.sin(np.hypot(a*1.05, b*.72+7)*2.35+1.3*cloud(18))
        page *= (1-deep*spot*(.45+.55*whorl)*np.clip(1+.4*cloud(3), 0, 2))[..., None]*np.array([1, 1.02, 1.05])
    rubbed = np.exp(-(((x/K-glove[0])/200)**2+((y/K-glove[1])/46)**2))
    page *= (1-.06*rubbed*np.clip(1+.8*cloud(9), 0, 3))[..., None]

    # Torn from a stub along the top. Two holes for the binder it never went in.
    tear = 5.0+1.1*cloud(3)[0]+1.6*np.sin(np.arange(w)/K*2*np.pi/6.35)*(np.arange(w)/K % 6.35 < 3.4)
    fibre = np.exp(-np.clip(y/K-tear/K, 0, None)/1.4)
    page = page+(np.array([235, 218, 200], np.float32)-page)*(.55*fibre)[..., None]
    for cx in (505-139, 505+139):
        r = np.hypot(x/K-cx, y/K-24)
        inside = np.clip((9.8+.10*cloud(4)-r)*K, 0, 1)[..., None]
        lip = np.exp(-((r-10.6)/.9)**2)[..., None]
        page = page*(1+.10*lip)
        page = page*(1-inside)+np.array([12, 11, 9], np.float32)*inside
    return Image.fromarray(np.uint8(np.clip(page, 0, 255)))


if __name__ == "__main__":
    for out, ink, thumbs, glove in (
            (OUT, printed, ((25, 430, 30, .15), (984, 236, 26, .11), (966, 566, 34, .12)), (650, 596)),
            (SECOND, second, ((990, 402, 29, .14), (560, 30, 25, .09)), (720, 20))):
        picture = sheet(ink(), thumbs, glove)
        picture.save(out, optimize=True)
        print(out, picture.size, out.stat().st_size//1024, "KB")
