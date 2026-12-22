"""Draw County relay 4 into land_mast.webp, as the station sees it.

A lattice mast on three legs with its ladder, coax, two drums, a bay of dipoles
and whips. Bars are thinner than a pixel at that distance. Drawn here they are
filtered like everything else in the valley and do not crawl. The sheet is 7 m
wide and 28 m high, with the middle of the mast in its middle and y 4 m in the
last row.

Red is what the steel returns of an even sky, green how red its paint is, alpha
the coverage. night_valley.gdshaderinc reads it.

  python mast.py [--out DIR]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[3]/"game"/"storm"
WIDE, HIGH, LOW = 7., 28., 4.
SIZE = 256, 1024
TIMES = 6				# drawn this much larger
FOOT, TOP = 5.85, 26.01	# land.gd MAST


def main():
    out = OUT
    for i, a in enumerate(sys.argv):
        if a == "--out":
            out = Path(sys.argv[i+1])
    w, h = SIZE[0]*TIMES, SIZE[1]*TIMES
    per = w/WIDE
    items = []			# depth, kind, geometry, radius, shade, paint
    turn = np.radians(23.)

    def spin(p):
        x, y, z = p
        return np.array([x*np.cos(turn)-z*np.sin(turn), y, x*np.sin(turn)+z*np.cos(turn)])

    def rod(a, b, r, shade=.55, paint=0.):
        a, b = spin(a), spin(b)
        items.append(((a[2]+b[2])/2., a, b, r, shade, paint))

    def radius(y):
        x = (y-FOOT)/(TOP-FOOT)
        return 1.62*(1.-x)**1.15+.33

    def leg(j, y):
        a = (j+.21)*2.*np.pi/3.
        return np.array([np.cos(a)*radius(y), y, np.sin(a)*radius(y)])

    # Panels get shorter towards the top.
    level = [FOOT]
    while level[-1] < TOP-.3:
        level.append(min(TOP, level[-1]+max(.62, radius(level[-1])*.98)))
    for i, (y0, y1) in enumerate(zip(level, level[1:])):
        paint = 1. if int((y0-FOOT)/2.9) % 2 == 0 else 0.
        for j in range(3):
            k = (j+1) % 3
            rod(leg(j, y0), leg(j, y1), .056-.018*(y0-FOOT)/20., .62, paint)
            rod(leg(j, y1), leg(k, y1), .024, .5, paint)
            rod(leg(j, y0), leg(k, y1), .021, .5, paint)
            rod(leg(k, y0), leg(j, y1), .021, .5, paint)
    # Ladder and coax up one face.
    for s in (-.17, .17):
        p, q = (leg(0, FOOT)+leg(1, FOOT))/2., (leg(0, TOP)+leg(1, TOP))/2.
        rod(p+[s, 0., 0.], q+[s*.8, 0., 0.], .014, .5)
    for y in np.arange(FOOT, TOP, .33):
        p = (leg(0, y)+leg(1, y))/2.
        rod(p-[.17, 0., 0.], p+[.17, 0., 0.], .009, .45)
    for s in (.05, .085, .12):
        p, q = leg(2, FOOT), leg(2, TOP)
        rod(p*[.93, 1., .93]+[s, 0., 0.], q*[.93, 1., .93]+[s, 0., 0.], .019, .12)
    # Head frame and whips.
    ring = [np.array([np.cos(a)*.66, TOP-.10, np.sin(a)*.66]) for a in np.linspace(0., 2.*np.pi, 7)]
    for a, b in zip(ring, ring[1:]):
        rod(a, b, .028, .6)
        rod(a, [0., TOP-.10, 0.], .02, .5)
    rod([0., TOP-.6, 0.], [0., TOP+2.25, 0.], .034, .65)
    for (x, z), tall in (((.62, .1), 2.9), ((-.60, .25), 2.2), ((-.2, -.62), 3.4)):
        rod([x, TOP-.75, z], [x, TOP+.5, z], .026, .5)
        rod([x, TOP+.5, z], [x*1.02, TOP+tall, z], .013, .75)
    # Four folded dipoles on a boom beside the mast.
    boom = 1.02
    for y in (TOP-1.1, TOP-5.15):
        rod([0., y, 0.], [boom, y, .3], .026, .55)
    rod([boom, TOP-5.3, .3], [boom, TOP-.7, .3], .024, .6)
    for y in np.linspace(TOP-4.75, TOP-1.35, 4):
        for s in (0., .15):
            rod([boom+.12+s, y-.36, .3], [boom+.12+s, y+.36, .3], .013, .75)
        for t in (-.36, .36):
            rod([boom+.12, y+t, .3], [boom+.27, y+t, .3], .013, .75)
        rod([boom, y, .3], [boom+.12, y, .3], .014, .6)
    # Struts of the two microwave drums.
    drums = [((-.98, TOP-6.35, .75), .62, .42, .17), ((.98, TOP-8.7, .55), .46, .82, .12)]
    for (x, y, z), r, _, _ in drums:
        for t in (-.3, .3):
            rod([0., y+t, 0.], [x*.8, y+t*.5, z*.6], .03, .5)

    shade, paint, cover = (np.zeros((h, w), np.float32) for _ in range(3))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    def lay(mask, box, s, p):
        y0, y1, x0, x1 = box
        for a, v in ((shade, s), (paint, p)):
            a[y0:y1, x0:x1] = np.where(mask, v, a[y0:y1, x0:x1])
        cover[y0:y1, x0:x1] = np.maximum(cover[y0:y1, x0:x1], mask)

    def at(p):
        return (p[0]+WIDE/2.)*per, (LOW+HIGH-p[1])*h/HIGH

    for depth, a, b, r, s, p in sorted(items, key=lambda i: i[0]):
        (ax, ay), (bx, by) = at(a), at(b)
        rr = max(r*per, .5)
        y0, y1 = int(max(0, min(ay, by)-rr-1)), int(min(h, max(ay, by)+rr+2))
        x0, x1 = int(max(0, min(ax, bx)-rr-1)), int(min(w, max(ax, bx)+rr+2))
        if y1 <= y0 or x1 <= x0:
            continue
        x, y = xx[y0:y1, x0:x1], yy[y0:y1, x0:x1]
        dx, dy = bx-ax, by-ay
        t = np.clip(((x-ax)*dx+(y-ay)*dy)/max(dx*dx+dy*dy, 1e-6), 0., 1.)
        d = np.hypot(x-ax-t*dx, y-ay-t*dy)
        # A level bar shows its lit top, an upright one its side.
        up = abs(dx)/max(np.hypot(dx, dy), 1e-6)
        lay(d < rr, (y0, y1, x0, x1), s*(.75+.25*up), p)
    for (x, y, z), r, squash, rim in drums:
        cx, cy = at(spin((x, y, z)))
        rr = int(r*per)
        y0, y1, x0, x1 = int(cy-rr-2), int(cy+rr+2), int(cx-rr-2), int(cx+rr+2)
        X, Y = (xx[y0:y1, x0:x1]-cx)/rr, (yy[y0:y1, x0:x1]-cy)/rr
        side = 1. if x < 0. else -1.
        lay((np.abs(Y) < np.sqrt(np.clip(1.-X*X/squash**2, 0., 1.))) & (np.abs(X) < squash), (y0, y1, x0, x1), .80-.28*Y, 0.)
        lay(((X+side*rim)/squash)**2+Y*Y < .93, (y0, y1, x0, x1), .62-.20*Y, 0.)

    def small(a):
        a = gaussian_filter(a, TIMES*.36)
        return a.reshape(SIZE[1], TIMES, SIZE[0], TIMES).mean((1, 3))

    c = small(cover)
    full = np.maximum(c, 1e-3)
    s, p = small(shade*cover)/full, small(paint*cover)/full
    sheet = np.stack([np.sqrt(np.clip(s, 0., 1.)), p, np.zeros_like(s), c], -1)
    sheet = np.rint(np.clip(sheet, 0., 1.)*63.)*4.
    sheet[c < .004] *= [1., 1., 1., 0.]
    sheet[..., 3] = np.maximum(sheet[..., 3], 1.)
    Image.fromarray(sheet.astype(np.uint8)).save(out/"land_mast.webp", lossless=True, exact=True, quality=90, method=6)
    print("land_mast.webp", (out/"land_mast.webp").stat().st_size//1024, "KB")


if __name__ == "__main__":
    main()
