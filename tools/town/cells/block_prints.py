"""Numbers, the plate over the release, the label of the talking box, the chalk
line in cell two, and the grain of paint, concrete and wool.

    build/venv/bin/python tools/town/cells/block_prints.py

Writes game/town/cells/block_prints.png, chalk.png and grain.png. Needs numpy, scipy and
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


def chalk():
    """He was told to wait. He has had time to think about it since."""
    w, h, zoom = 1536, 512, 2
    f = ImageFont.truetype(str(ROOT/"tools/map/fonts/Caveat.ttf"), 178*zoom)
    m = Image.new("L", (w*zoom, h*zoom)); d = ImageDraw.Draw(m)
    d.text((70*zoom, 26*zoom), "Wait there.", 255, f, stroke_width=3*zoom)
    d.text((170*zoom, 238*zoom), "Somebody's coming.", 255, f, stroke_width=3*zoom)
    text = np.asarray(m.rotate(1.6, Image.BICUBIC).resize((w, h), Image.LANCZOS), float)/255
    rng = np.random.default_rng(7)
    m = Image.new("L", (w*zoom, h*zoom)); d = ImageDraw.Draw(m)
    for (a, b, y0, y1), hard in (((50, 830, 100, 150), 5), ((150, 1440, 318, 372), 6)):
        for k in range(hard):
            pts = [((a+(b-a)*t+rng.normal(0, 5))*zoom, (y0+(y1-y0)*(.5+.5*(-1)**(k+j))*rng.uniform(.6, 1.)+rng.normal(0, 9))*zoom) for j, t in enumerate(np.linspace(0, 1, 9+k))]
            if k % 2: pts = pts[::-1]
            d.line(pts, 255, int(rng.uniform(8, 13)*zoom), joint="curve")
    over = np.asarray(m.resize((w, h), Image.LANCZOS), float)/255
    # Chalk catches on the pores of the paint only.
    grain = noise(w, h, 3, 5, 3)*.7+noise(w, h, 11, 6, 3)*.3
    a = np.maximum(text*.80*smooth(.30, .62, grain), over*smooth(.33, .60, noise(w, h, 3, 8, 3)*.75+.25*noise(w, h, 14, 9, 3)))
    smear = np.asarray(Image.fromarray((np.maximum(text*.4, over)*255).astype("u1")).filter(ImageFilter.GaussianBlur(14)), float)/255
    a = np.clip(a*.92+smear*.10, 0, 1)
    out = np.dstack([np.ones((h, w, 3))*rgb("d9d5c8"), a])
    Image.fromarray((out*255+.5).astype("u1"), "RGBA").save(OUT/"chalk.png")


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


prints(); chalk(); grain()
