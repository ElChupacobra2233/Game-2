#!/usr/bin/env python3
"""Press every typebar of the night desk's machine once, side by side.

The forms in the binder are struck by tools/map/hands.py when they are printed.
The closing report is typed while the game runs, on the same machine, so
game/ui/report.gd takes its letters from this picture. Alpha is how hard the
bar bites. ORDER, the size of a cell and the place of the letter in it stand in
report.gd as well.

    python tools/duty/typebars.py        then import the project
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools/map"))
import hands  # noqa: E402

OUT = ROOT/"game/art/typebars.png"
ORDER = ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    ".,:;!?-–—_/\\()+=’‘'“”\"•·°%&#*$ºáéíóúÁÉ")
SIZE = 80               # pixels for one size of type
CELL = (72, 96)         # so much of it round each letter, .9 by 1.2 sizes
BASE = (.15, .90)       # where the line begins in there, in sizes from the upper left
COLUMNS = 16
FINE = 8                # drawn so many times too large
WIDE, TALL = 1.03, 1.14 # The elite of this machine is narrower than the pica of the forms.
STEM = 82.


def bar(key):
    """One letter as it is cast."""
    k = SIZE*FINE/1000
    im = Image.new("L", (CELL[0]*FINE, CELL[1]*FINE))
    d = ImageDraw.Draw(im)
    w = STEM*k
    parts = list(hands.strokes("type", hands.ACCENTS.get(key, key)))
    if key in hands.ACCENTS:
        top = 636 if key.isupper() else 540
        parts.append(("", np.array([[250., top], [370., top+100]])))

    def dab(p, r):
        d.ellipse((p[0]-r, p[1]-r, p[0]+r, p[1]+r), fill=255)
    for kind, points in parts:
        if kind == "~":
            points = hands.bend(points)
        x = BASE[0]*1000+300+(points[:, 0]-300)*WIDE
        y = BASE[1]*1000-points[:, 1]*TALL
        at = np.stack([x, y], 1)*k
        if kind and kind in ".*":
            dab(at[0], w*(.84 if kind == "." else 1.35))
            continue
        d.line([tuple(p) for p in at], fill=255, width=max(1, round(w)), joint="curve")
        for p in at if kind == "~" else (at[0], at[-1]):
            dab(p, w*.5)
    return np.asarray(im, "f")/255


def pressed(key, seed):
    """The same on paper. Ink gathers in the corners, and no bar hits square."""
    rng = np.random.default_rng([1961, seed])
    cast = bar(key)
    high, wide = cast.shape
    unit = SIZE*FINE/1000
    grain = gaussian_filter(rng.standard_normal(cast.shape).astype("f"), 7*unit)
    grain /= grain.std()
    soft = gaussian_filter(cast, 11*unit)
    body = np.clip((soft+.045*grain-.36)/.28, 0, 1)
    rows, cols = np.mgrid[0:high, 0:wide]
    lean = 1+rng.normal(0, .11)*(cols/wide*2-1)+rng.normal(0, .15)*(rows/high*2-1)
    # The edge of the bar goes in deepest, the ribbon keeps the middle paler.
    middle = gaussian_filter(cast, 22*unit)
    hit = body*np.clip(lean*(1.03-.12*middle), .70, 1.)
    small = hit.reshape(CELL[1], FINE, CELL[0], FINE).mean((1, 3))
    return small


def main():
    lines = -(-len(ORDER)//COLUMNS)
    sheet = np.zeros((lines*CELL[1], COLUMNS*CELL[0]), "f")
    for i, key in enumerate(ORDER):
        y, x = i//COLUMNS*CELL[1], i % COLUMNS*CELL[0]
        sheet[y:y+CELL[1], x:x+CELL[0]] = pressed(key, i)
    out = np.full((*sheet.shape, 4), 255, np.uint8)
    out[..., 3] = np.clip(sheet*255+.5, 0, 255)
    Image.fromarray(out, "RGBA").save(OUT, optimize=True)
    print(OUT, out.shape, len(ORDER), OUT.stat().st_size)


if __name__ == "__main__":
    main()
