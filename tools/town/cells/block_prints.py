"""Numbers, the plate over the release, the label of the talking box, the damp
spot in cell three, and the grain of paint, concrete and wool.

    build/venv/bin/python tools/town/cells/block_prints.py

Writes game/town/cells/block_prints.png, damp.png and grain.png. Needs numpy, scipy and
Pillow. The letters are from fonts of the repository and of the system.
"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/station"))
from hall_papers import BOLD, SANS, noise, rgb, smooth

OUT = ROOT/"game/town/cells"
Z = 1024


def words(w, h, text, size, spread=0, face=BOLD):
    zoom = 3
    m = Image.new("L", (w*zoom, h*zoom)); d = ImageDraw.Draw(m)
    f = ImageFont.truetype(str(face), size*zoom)
    wide = sum(d.textlength(c, f)+spread*zoom for c in text)-spread*zoom
    x = (w*zoom-wide)/2
    for c in text:
        d.text((x, h*zoom/2), c, 255, f, anchor="lm"); x += d.textlength(c, f)+spread*zoom
    return np.asarray(m.resize((w, h), Image.LANCZOS), float)/255


def enamel(w, h, ground, letters, mask, seed, wear=1.):
    page = np.ones((h, w, 3))*rgb(ground)*(1+.22*(noise(w, h, 90, seed)-.5)+.08*(noise(w, h, 9, seed+1)-.5))[..., None]
    m = mask*(1-.5*wear*smooth(.58, .8, noise(w, h, 26, seed+2, 4)))
    page = page*(1-m[..., None])+rgb(letters)*m[..., None]
    y, x = np.mgrid[0:h, 0:w]
    rim = np.minimum(np.minimum(x, w-1-x), np.minimum(y, h-1-y))
    loss = smooth(.90, .97, noise(w, h, 15, seed+4, 5)+.42*np.exp(-rim/6.)*wear)
    return page*(1-loss[..., None])+rgb("34251c")*(.7+.6*noise(w, h, 7, seed+7, 3))[..., None]*loss[..., None]


def prints():
    sheet = np.ones((Z, Z, 3))*.3
    for i in range(3):
        m = words(256, 256, str(i+1), 200)
        sheet[0:256, 256*i:256*i+256] = enamel(256, 256, "c9c0a4", "17191a", m, 30+10*i, .8)
    w, h = Z, 315
    m = np.maximum(np.pad(words(w, 150, "EMERGENCY RELEASE", 88, 3), ((30, h-180), (0, 0))), np.pad(words(w, 110, "ALL CELLS", 74, 10), ((168, h-278), (0, 0))))
    d = Image.new("L", (w, h)); ImageDraw.Draw(d).rounded_rectangle((16, 16, w-17, h-17), 14, outline=255, width=6)
    m = np.maximum(m, np.asarray(d, float)/255)
    sheet[256:256+h] = enamel(w, h, "c8bfa6", "7c1f18", m, 71, .8)
    w, h = 410, 76
    sheet[573:573+h, 0:w] = enamel(w, h, "17191a", "bdb7a8", words(w, h, "PRESS TO TALK", 42, 3), 91, .6)
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype("u1")).save(OUT/"block_prints.png")


def damp():
    """Where somebody's forehead rests, the paint stays wet. A thread runs down from it."""
    w, h = 256, 468
    y, x = np.mgrid[0:h, 0:w]/256.*.34
    ragged = .010*(noise(w, h, 40, 5)-.5)+.006*(noise(w, h, 11, 6)-.5)
    d = np.hypot((x-.17)/1.25, y-.17)+ragged*2
    a = smooth(.066, .046, d)*.62+smooth(.085, .05, d)*.22
    line = .17+.010*np.sin(y*19.)+.004*np.sin(y*61.)
    a = np.maximum(a, smooth(.0065, .003, np.abs(x-line)+ragged*.3)*smooth(.52, .36, y)*(y > .17)*.55)
    out = np.dstack([np.ones((h, w, 3))*rgb("1a1c15"), a])
    Image.fromarray((np.clip(out, 0, 1)*255+.5).astype("u1"), "RGBA").save(OUT/"damp.png")


def tile(size, cell, seed, octaves=1):
    """Smooth noise that repeats, mean .5."""
    rng = np.random.default_rng(seed); f = np.fft.fftfreq(size)*size
    k = np.hypot(*np.meshgrid(f, f))
    peak = size/cell
    band = np.exp(-(np.log(np.maximum(k, .5)/peak)/(.35*octaves))**2)
    n = np.fft.ifft2(np.fft.fft2(rng.normal(size=(size, size)))*band).real
    return n/n.std()


def grain():
    """Red broad stains, green the skin of rolled paint, blue pores and chips, alpha scratches."""
    n = 512
    broad = .5+.17*(tile(n, 170, 1, 2.6))
    skin = .5+.17*tile(n, 7, 2, 1.6)
    pits = smooth(2.3, 3.4, .8*tile(n, 34, 3, 2.6)+1.0*tile(n, 150, 4, 1.8)+.45*tile(n, 8, 6, 1.5))
    m = Image.new("L", (3*n, 3*n)); d = ImageDraw.Draw(m); rng = np.random.default_rng(5)
    for _ in range(90):
        x, y = rng.uniform(0, n, 2); a = rng.normal(1.57, .5); l = rng.exponential(45)
        for i in range(3):
            for j in range(3):
                x0, y0 = x+i*n, y+j*n
                d.line((x0, y0, x0+l*np.cos(a), y0+l*np.sin(a)), int(rng.uniform(60, 255)), 1)
    lines = np.asarray(m, float)[n:2*n, n:2*n]/255
    Image.fromarray((np.clip(np.dstack([broad, skin, pits, lines]), 0, 1)*255+.5).astype("u1"), "RGBA").save(OUT/"grain.png")


prints(); damp(); grain()
