"""Plates of single trees and of the brush along the water, for whatever stands
near enough to the station that one sees it move against the rest.

  land_timber.webp   a dozen conifers, 1000 rows each
  land_brush.webp    alder, young growth, willow, reed, bramble, fern, stumps
  land_plates.json   where each one is: left, top, width, height in shares of
                     the sheet, then its width and height in metres and how far
                     its middle is from the trunk

Red is what a plate returns of an even sky, green of a lamp in front of it, blue
which side is the brighter one when the light comes from there (half is even),
alpha the coverage. night_timber.gdshaderinc puts them together.

  python stand.py [--draft] [--only=timber,brush] [--out DIR]
"""
import json
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

import bench
import brush
import conifers

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2]/"game"/"storm"
KEEP = Path(tempfile.gettempdir())/"bellwether-stand"

# name, maker, metres of height shown
TIMBER = [
    ("fir_a", lambda: conifers.grow("fir", 11, 25.)), ("fir_b", lambda: conifers.grow("fir", 24, 23.)),
    ("fir_c", lambda: conifers.grow("fir", 37, 27.)), ("hemlock_a", lambda: conifers.grow("hemlock", 5, 23.)),
    ("hemlock_b", lambda: conifers.grow("hemlock", 18, 21.)), ("veteran_a", lambda: conifers.grow("veteran", 9, 28.)),
    ("cedar_a", lambda: conifers.grow("cedar", 6, 22.)), ("cedar_b", lambda: conifers.grow("cedar", 15, 20.)),
    ("hemlock_c", lambda: conifers.grow("hemlock", 32, 25.)), ("pole_a", lambda: conifers.grow("pole", 8, 23.)),
    ("pole_b", lambda: conifers.grow("pole", 21, 21.)),
    ("snag_a", lambda: conifers.grow("snag", 14, 19.)),
]
# The same with rows per metre.
BRUSH = [
    ("alder_a", lambda: brush.alder(3, 14.), 33.), ("alder_b", lambda: brush.alder(8, 12., 2), 36.), ("alder_c", lambda: brush.alder(5, 10., 3), 42.),
    ("sapling_a", lambda: conifers.grow("sapling", 4, 7.5, 1.3), 54.), ("sapling_b", lambda: conifers.grow("sapling", 9, 5.5, 1.3), 70.),
    ("sapling_c", lambda: conifers.grow("sapling", 13, 9., 1.2), 46.), ("snag_b", lambda: conifers.grow("snag", 33, 11.), 40.),
    ("willow_a", lambda: brush.willow(2, 3.4), 82.), ("willow_b", lambda: brush.willow(7, 2.8), 88.), ("willow_c", lambda: brush.willow(12, 4.2, 26), 72.),
    ("reed_a", lambda: brush.reeds(4, 1.8, 2.6), 104.), ("reed_b", lambda: brush.reeds(9, 1.5, 3.2, 520), 100.), ("reed_c", lambda: brush.reeds(15, 2.1, 1.6, 300), 104.),
    ("grass_a", lambda: brush.reeds(22, .9, 2.4, 620, 0.), 118.), ("bramble_a", lambda: brush.bramble(6, 1.1, 2.6), 88.), ("bramble_b", lambda: brush.bramble(11, 1.5, 3.4, 46), 80.),
    ("fern_a", lambda: brush.fern(1, 1.05), 130.), ("fern_b", lambda: brush.fern(4, .9, 12), 136.), ("stump_a", lambda: brush.stump(2, 2.3, .22), 96.), ("stump_b", lambda: brush.stump(6, 1.5, .30), 104.),
]


def box(parts, foot):
    p = np.concatenate([v[0] for v in parts.values()])
    return p[:, 0].min(), p[:, 0].max(), foot, p[:, 1].max()


def plate(name, parts, per_metre, foot, spp, seed):
    x0, x1, y0, y1 = box(parts, foot)
    pad = 5./per_metre
    x0, x1, y1 = x0-pad, x1+pad, y1+pad
    w, h = int(np.ceil((x1-x0)*per_metre)), int(np.ceil((y1-y0)*per_metre))
    x1, y1 = x0+w/per_metre, y0+h/per_metre
    t = time.time()
    c, L = bench.front(parts, (x0, x1, y0, y1), (w, h), spp, seed, sides={k: bench.SIDES[k] for k in ("left", "right", "front")}, reach=24., sky=1)
    tone = L["tone"]
    side = L["right"]/np.maximum(L["left"]+L["right"], .02)
    print(name, (w, h), round(time.time()-t), "s", flush=True)
    layers = [np.sqrt(np.clip(L["dome"]*tone/1.6, 0., 1.)), np.sqrt(np.clip(L["front"]*tone/1.6, 0., 1.)), side]
    out = []
    for v in layers:
        v = bench.fill(v, c)
        out.append(np.clip(.7*v+.3*gaussian_filter(v, .7), 0., 1.))
    return np.stack(out+[c], -1), (x1-x0, y1-y0, .5*(x0+x1))


def settle(sizes, wide, gap):
    """Drop the plates into the sheet one by one, tall ones first, each to where
    it lies lowest. Returns their corners and the rows used."""
    order = sorted(range(len(sizes)), key=lambda i: (-round(sizes[i][1]/60.), -sizes[i][0]))
    skyline, at = np.full(wide, gap), [None]*len(sizes)
    for i in order:
        w, h = sizes[i]
        rest = np.array([skyline[x:x+w+gap].max() for x in range(gap, wide-w-gap+1)])
        x = gap+int(rest.argmin())
        at[i] = (x, int(rest.min()))
        # Rows that differ by a pixel or two count as one.
        skyline[max(0, x-gap):x+w+gap] = -(-(rest.min()+h+gap)//8)*8
    return at, int(skyline.max())


def sheet(name, plates, size, out, index):
    w, h = size
    at, used = settle([p.shape[1::-1] for p, _ in plates.values()], w, 8)
    print(name, "uses", used, "of", h, "rows")
    s = np.zeros((h, w, 4), np.float32)
    for (label, (p, metres)), (x, y) in zip(plates.items(), at):
        ph, pw = p.shape[:2]
        s[y:y+ph, x:x+pw] = p
        index[label] = [name, round(x/w, 6), round(y/h, 6), round(pw/w, 6), round(ph/h, 6), *(round(float(m), 4) for m in metres)]
    a = np.empty_like(s, np.uint8)
    a[..., :2] = np.rint(s[..., :2]*63.)*4.
    a[..., 2] = np.rint(s[..., 2]*31.)*8.
    a[..., 3] = np.maximum(np.rint(np.rint(s[..., 3]*63.)*255./63.), 1.)
    Image.fromarray(a).save(out/f"land_{name}.webp", lossless=True, exact=True, quality=90, method=4)
    print(f"land_{name}.webp", (out/f"land_{name}.webp").stat().st_size//1024, "KB", flush=True)


def main():
    args = sys.argv[1:]
    draft = "--draft" in args
    k = .5 if draft else 1.
    spp = 8 if draft else 32
    only = next((a[7:].split(",") for a in args if a.startswith("--only=")), ["timber", "brush"])
    out = Path(args[args.index("--out")+1]) if "--out" in args else OUT
    KEEP.mkdir(exist_ok=True)
    path = out/"land_plates.json"
    index = json.loads(path.read_text()) if path.exists() else {}
    for name, items, size in (("timber", TIMBER, (2048, 2048)), ("brush", BRUSH, (2048, 1024))):
        if name not in only:
            continue
        plates = {}
        for i, item in enumerate(items):
            parts = item[1]()
            foot = -.35
            if name == "timber":
                top = max(v[0][:, 1].max() for v in parts.values())
                per_metre = 990.*k/(top-foot)
            else:
                per_metre = .92*item[2]*k
            keep = KEEP/f"{item[0]}{'-draft' if draft else ''}.npz"
            if "--again" in args and keep.exists():
                z = np.load(keep)
                plates[item[0]] = (z["p"], tuple(z["m"]))
                continue
            plates[item[0]] = plate(item[0], parts, per_metre, foot, spp, i+1)
            np.savez(keep, p=plates[item[0]][0], m=plates[item[0]][1])
        sheet(name, plates, (int(size[0]*k), int(size[1]*k)), out, index)
    path.write_text("{\n"+",\n".join(f'"{n}":{json.dumps(v)}' for n, v in index.items())+"\n}\n")


if __name__ == "__main__":
    main()
