"""The noise that the finishes outdoors share: game/town/air/noise.png, 512 px, no seam.

red, green	two clouds that know nothing of each other
blue, alpha	slope of small waves on water, to the right and down, .5 is level

  python noise.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).resolve().parents[3]/"game/town/air/noise.png"


def main():
    rng = np.random.default_rng(1997)
    k = np.fft.fftfreq(SIZE)*SIZE
    x, y = np.meshgrid(k, k)
    r = np.hypot(x, y)
    r[0, 0] = 1.
    def field(weight):
        a = np.fft.fft2(rng.normal(size=(SIZE, SIZE)))*weight
        a[0, 0] = 0.
        return a
    def level(a, share):
        """A spread of .16 round the middle, and nothing cut off."""
        a = (a-a.mean())/a.std()
        return np.clip(.5+share*np.tanh(a*.36)/np.tanh(1.2), 0., 1.)
    clouds = [level(np.fft.ifft2(field(r**-1.75*np.exp(-(1.6/r)**4))).real, .47) for _ in range(2)]
    # Wind makes the waves, so most of them cross it.
    across = np.abs(np.cos(np.arctan2(y, x)-1.05))
    waves = field(r**-2.1*np.exp(-(5./r)**3)*np.exp(-(r/120.)**2)*(.35+across**2))
    slopes = [np.fft.ifft2(1j*q*waves).real for q in (x, y)]
    most = 3.1*np.std(slopes)
    out = np.dstack(clouds+[np.clip(.5+.5*s/most, 0., 1.) for s in slopes])
    Image.fromarray(np.round(out*255.).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    print(OUT.name, round(OUT.stat().st_size/1e6, 2), "MB, mean and spread", [(round(float(out[..., i].mean()), 2), round(float(out[..., i].std()), 2)) for i in range(4)])


if __name__ == "__main__": main()
