#!/usr/bin/env python3
"""What the things in the school are made of, as small sheets that repeat.

	/tmp/venv/bin/python tools/town/school/stuffs.py        needs numpy, scipy, Pillow. 6 s.

Writes game/town/school/{oak,enamel,fleece,denim}_{tone,shape}.webp, the shape as
an ordinary normal map (green up) with the roughness in blue. Tone is multiplied by the colour of the
fixture in COLOR_0. oak 1 m, enamel .5 m, fleece and denim .12 m square.
"""
import numpy as np
from PIL import Image
from walls import OUT, noise, rough_noise, step

def keep(name, tone, high, rough, metre):
    right = (np.roll(high, -1, 1)-np.roll(high, 1, 1))*.5*metre; up = (np.roll(high, 1, 0)-np.roll(high, -1, 0))*.5*metre
    n = np.stack([-right, -up, np.ones_like(up)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    shape = np.dstack([n[..., :2]*.5+.5, np.clip(rough, 0, 1)])
    for label, a in (("tone", tone), ("shape", shape)):
        if a.ndim == 2: a = np.dstack([a]*3)
        Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8)).save(OUT/f"{name}_{label}.webp", quality=92, method=4)

def oak():
    s = (1024, 1024); y, x = np.mgrid[0:1024, 0:1024]/1024
    # Boards of plain-sawn oak: slow arches, fine pores along them, varnish gone yellow.
    warp = x+.030*noise(s, 60, 1, 5.)+.007*noise(s, 14, 2, 14.); rings = .5+.5*np.sin(2*np.pi*(warp*22+.5*np.sin(2*np.pi*y)))
    pore = step(1.0, 2.0, noise(s, .9, 3, 16.))*(.35+.65*rings); broad = noise(s, 70, 4, 3.)
    a = np.ones(s+(3,))*[.86, .84, .82]; a *= (1-.24*rings**2-.34*pore+.05*broad)[..., None]
    a[..., 2] *= 1-.10*rings; worn = step(1.3, 2.4, rough_noise(s, 30, 6))
    a *= (1-.18*worn)[..., None]; keep("oak", a, -.00012*pore-.00003*rings+.00025*noise(s, 60, 8), .26+.22*pore+.25*worn+.04*broad, 1024)

def enamel():
    s = (512, 512); dirt = rough_noise(s, 60, 11); chip = step(2.7, 2.85, rough_noise(s, 6, 13)); brush = noise(s, 1.6, 12, 14.)
    a = np.ones(s+(3,))*(.93+.05*dirt+.012*brush)[..., None]; a = a*(1-chip[..., None])+np.array([.42, .34, .26])*chip[..., None]
    keep("enamel", a, .00002*brush+.00010*noise(s, 10, 14)-.0003*chip, .34+.10*np.abs(dirt)+.4*chip, 1024)

def fleece():
    # The right side of a sweatshirt: columns of small Vs, washed until it pills.
    N = 1024; s = (N, N); y, x = np.mgrid[0:N, 0:N]/N; c = 96; r = 72
    u = x*c+.10*noise(s, 7, 21); v = y*r+.10*noise(s, 7, 22); side = np.abs((u % 1)-.5)*2
    loop = np.sin(np.pi*np.clip(side, 0, 1))**.6*(.55+.45*np.cos(2*np.pi*(v+side*.55)))
    fuzz = noise(s, 1.2, 23); pill = step(2.9, 3.4, noise(s, 5, 24)); worn = rough_noise(s, 90, 25)
    keep("fleece", np.clip(.64+.24*loop+.045*fuzz+.10*pill+.05*worn, 0, 1), .00024*loop+.00004*fuzz+.0006*pill, np.full(s, .96), N/.12)

def denim():
    N = 1024; s = (N, N); y, x = np.mgrid[0:N, 0:N]; w = ((x+y)//4) % 4; k = 128
    twill = .5+.5*np.cos(2*np.pi*(x+y)*k/N/2); slub = noise(s, 1.3, 31, 30.); weft = step(.55, .9, twill)
    a = np.ones(s+(3,))*[.62, .66, .74]; a = a*(1+.20*slub[..., None]*.6)+(weft*.20)[..., None]*np.array([1., 1., 1.])
    keep("denim", a*(1+.06*rough_noise(s, 80, 32))[..., None], .00010*(1-weft)+.00003*slub, np.full(s, .90), N/.12)

if __name__ == "__main__":
    for make in (oak, enamel, fleece, denim): make()
