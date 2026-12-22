"""Bake the cloud deck over Bellwether into two panoramas.

A torn stratus hangs 250 m over the valley, with scud under it. stratus.c
marches it from the station window, and lights it five ways: by the town behind
the ridge, and by a stroke inside the cloud at four bearings. What is stored is
the unevenness alone, about 1 on average. night_cloud.gdshaderinc multiplies it
with the light of night.gdshaderinc, so any bearing in between works too.

  land_sky.webp    red the deck's own glow, green the town, blue how much of the
                   deck the scud leaves clear, alpha the distance
  land_bolt.webp   a stroke at -.33, -.02, .21 and -1.62 radians from north

Columns go once round the horizon with north in the middle. Rows follow the
square root of the elevation, so the low sky gets most of them.

  python stratus.py [--draft] [--again] [--out DIR] [name=value ...]

The march takes some minutes. --again packs the last one a second time.
"""
import ctypes as ct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2]/"game"/"storm"
TOWN = .507
STROKES = (-.33, -.02, .21, -1.62)


class Sky(ct.Structure):
    _fields_ = [(n, ct.c_float) for n in ("base swell roll soft bite thick rag_low rag_high "
                                          "rag_cover rag_thick shear grain").split()]+[("seed", ct.c_uint32)]


def kernel():
    """Compile the loops once per version of the source."""
    source = HERE/"stratus.c"
    folder = Path(tempfile.gettempdir())/"bellwether-stratus"
    folder.mkdir(exist_ok=True)
    built = folder/f"stratus-{int(source.stat().st_mtime)}.so"
    if not built.exists():
        subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-fopenmp", "-shared", "-fPIC",
                               str(source), "-o", str(built), "-lm"])
    lib = ct.CDLL(str(built))
    lib.march.argtypes = [ct.c_void_p]+[ct.c_int]*4+[ct.c_void_p]+[ct.c_int]*5+[ct.c_float, ct.c_void_p]
    return lib


def raw(sky, size, cells, steps):
    lib = kernel()
    w, h = size
    na, ne, nr = cells
    lamps = [[np.sin(TOWN)*5200., 30., 60., -np.cos(TOWN)*5200., 900., 3000.]]
    lamps += [[np.sin(b)*1050., 250., 800., -np.cos(b)*1050., 900., 250.] for b in STROKES]
    lamps = np.array(lamps, np.float32)
    n = len(lamps)
    grid = np.zeros((ne, nr, na, n+1), np.float32)
    held = np.zeros((ne, nr, na), np.float32)
    t = time.time()
    lib.light_grid(ct.byref(sky), lamps.ctypes.data_as(ct.c_void_p), n, na, ne, nr,
                   grid.ctypes.data_as(ct.c_void_p), held.ctypes.data_as(ct.c_void_p))
    print("light", round(time.time()-t), "s", flush=True)
    out = np.zeros((h, w, n+4), np.float32)
    lib.march(ct.byref(sky), n, na, ne, nr, grid.ctypes.data_as(ct.c_void_p),
              w, h, 0, h, steps, 2200., out.ctypes.data_as(ct.c_void_p))
    print("march", round(time.time()-t), "s", flush=True)
    return out


def broad(x, turn, rise):
    """The same picture without anything smaller than these angles, in degrees."""
    h, w = x.shape
    x = gaussian_filter1d(x, turn/360.*w, axis=1, mode="wrap")
    # Rows are not even in angle. Blur over an even set of them.
    v = (np.arange(h)+.5)/h
    up = 90.*v*v
    even = np.linspace(up[0], up[-1], h)
    y = np.stack([np.interp(even, up, x[:, i]) for i in range(0, w, 8)], 1)
    y = gaussian_filter1d(y, rise/90.*h, axis=0, mode="nearest")
    y = np.stack([np.interp(up, even, y[:, i]) for i in range(y.shape[1])], 1)
    return np.stack([np.interp(np.arange(w), np.arange(0, w, 8), row, period=w) for row in y])


def even(x, turn, rise, floor):
    """How uneven the light is, about 1 on average."""
    wide = broad(x, turn, rise)
    return x/(wide+floor*wide.max())


def pack(x, top):
    return np.rint(255.*np.sqrt(np.clip(x/top, 0., 1.))).astype(np.uint8)


def main():
    args = sys.argv[1:]
    sky = Sky(250., 52., 78., 80., 44., .045, 84., 246., .04, .034, .55, 230., 1997)
    for a in args:
        if "=" in a:
            k, v = a.split("=")
            setattr(sky, k, type(getattr(sky, k))(float(v)))
    out = Path(args[args.index("--out")+1]) if "--out" in args else OUT
    keep = Path(tempfile.gettempdir())/"bellwether-stratus"/("draft.npy" if "--draft" in args else "full.npy")
    if "--again" in args:
        o = np.load(keep)
    elif "--draft" in args:
        o = raw(sky, (1536, 384), (256, 64, 40), 64)
    else:
        o = raw(sky, (4096, 1024), (640, 144, 64), 150)
    if "--again" not in args:
        np.save(keep, o)
    save(o, out)


def save(o, out):
    h, w, _ = o.shape
    v = ((np.arange(h)+.5)/h)[:, None]
    up = 90.*v*v
    town, strokes, calm = o[..., 0], [o[..., 1+k] for k in range(4)], o[..., 5]
    clear, far = o[..., 6], o[..., 7]
    # Rain hides the unevenness of what is far away.
    fade = np.exp(-far/2600.)*np.clip((up-1.)/3., 0., 1.)
    s_town = even(town, 60., 16., .02)
    s_calm = .55*even(calm, 60., 16., .02)+.45*s_town
    layers = [1.+(s_calm-1.)*fade, 1.+(s_town-1.)*fade]
    bolts = [1.+(even(x, 24., 11., .02)-1.)*fade for x in strokes]
    a = np.stack([pack(layers[0], 3.), pack(layers[1], 3.), pack(clear, 1.),
                  np.rint(1.+254.*np.exp(-far/1500.)).astype(np.uint8)], -1)[::-1]
    b = np.stack([pack(x, 3.) for x in bolts], -1)[::-1]
    b = np.maximum(b, 1)
    Image.fromarray(a).save(out/"land_sky.webp", lossless=True, exact=True, quality=80, method=4)
    small = Image.fromarray(b).resize((w//2, h//2), Image.BOX)
    small.save(out/"land_bolt.webp", lossless=True, exact=True, quality=80, method=4)
    for n in ("land_sky.webp", "land_bolt.webp"):
        print(n, (out/n).stat().st_size//1024, "KB", Image.open(out/n).size)


if __name__ == "__main__":
    main()
