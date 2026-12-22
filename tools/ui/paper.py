#!/usr/bin/env python3
"""The relief of a sheet that has been carried, folded and handed round.

One picture serves every page in the inspection view. Red and green hold the
slope across and down (.5 is flat): buckles, half-moon dents and tired corners.
Blue is the tooth of the stock and tiles. Alpha is what hands left behind.
The creases of a particular page are drawn by game/ui/paper.gdshader.

    python tools/ui/paper.py        then import the project
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = Path(__file__).parents[2]/"game/ui/paper_relief.png"
W, H = 1536, 1024          # worked in the proportions of a page
SIDE = 1024
STEEP = .16                # slope at full scale
rng = np.random.default_rng(1965)


def cloud(size, wrap=False):
    mode = "wrap" if wrap else "reflect"
    z = nd.gaussian_filter(rng.standard_normal((H, W)), size, mode=mode)
    return z/z.std()


def tooth():
    """Matted fibres. Short soft strokes in every direction, denser in places."""
    z = np.zeros((SIDE, SIDE), np.float32)
    for angle in np.linspace(0, np.pi, 9, endpoint=False):
        n = rng.standard_normal((SIDE, SIDE)).astype(np.float32)
        spread = np.zeros((25, 25), np.float32)
        for t in np.linspace(-11, 11, 45):
            bend = .012*t*t*(1 if rng.random() < .5 else -1)
            x = 12+t*np.cos(angle)-bend*np.sin(angle)
            y = 12+t*np.sin(angle)+bend*np.cos(angle)
            if 0 <= round(x) < 25 and 0 <= round(y) < 25:
                spread[round(y), round(x)] += 1
        spread = nd.gaussian_filter(spread, .55)
        stroke = nd.convolve(n, spread/np.sqrt((spread**2).sum()), mode="wrap")
        z += np.sign(stroke)*np.abs(stroke)**1.5
    fine = nd.gaussian_filter(rng.standard_normal((SIDE, SIDE)), .8, mode="wrap")
    z = z/z.std()+.7*fine/fine.std()
    floc = nd.gaussian_filter(rng.standard_normal((SIDE, SIDE)), 13, mode="wrap")
    z = z/z.std()+.55*floc/floc.std()
    return np.clip(.5+z/z.std()*.155, 0, 1)


def dents(height):
    """Half-moon kinks where somebody picked the sheet up by a corner."""
    y, x = np.mgrid[:H, :W].astype(np.float32)
    for _ in range(17):
        side = rng.integers(4)
        along, inside = rng.random(), abs(rng.normal(0, .13))+.03
        cx, cy = [(along*W, inside*H), (along*W, H-inside*H), (inside*W, along*H), (W-inside*W, along*H)][side]
        r, turn = rng.uniform(26, 90), rng.uniform(0, 2*np.pi)
        dx, dy = x-cx, y-cy
        dist = np.hypot(dx, dy)-r
        away = np.abs((np.arctan2(dy, dx)-turn+np.pi) % (2*np.pi)-np.pi)
        arc = np.exp(-(away/rng.uniform(.35, .8))**4)
        height += rng.uniform(.25, .75)*arc*(np.exp(-(dist/3.2)**2)-.55*np.exp(-((dist-9)/8.)**2))
    return height


def relief():
    y, x = np.mgrid[:H, :W].astype(np.float32)
    height = 7.0*cloud(150)+2.3*cloud(56)+.62*cloud(21)+.09*cloud(6)
    height = dents(height)
    # Each corner lifts a little, one of them a lot.
    for (cx, cy), lift in zip([(0, 0), (W, 0), (0, H), (W, H)], [4., 7., 15., 5.]):
        d = np.hypot((x-cx), (y-cy))
        height += lift*np.exp(-(d/86.)**1.5)
    sx, sy = nd.sobel(height, 1)/8, nd.sobel(height, 0)/8
    return sx, sy


def hands():
    y, x = np.mgrid[:H, :W].astype(np.float32)
    edge = np.minimum(np.minimum(x, W-x), np.minimum(y, H-y))
    dirt = .55*np.exp(-edge/19.)*(1+.5*cloud(30))+.16*np.exp(-edge/120.)
    for _ in range(26):
        cx = rng.choice([rng.normal(90, 60), W-rng.normal(90, 60), rng.uniform(0, W)], p=[.36, .5, .14])
        cy = rng.uniform(.06, 1.02)*H
        a, long, wide = rng.uniform(-.9, .9), rng.uniform(26, 44), rng.uniform(17, 27)
        dx, dy = x-cx, y-cy
        u, v = (dx*np.cos(a)+dy*np.sin(a))/wide, (-dx*np.sin(a)+dy*np.cos(a))/long
        r = u*u+v*v
        dirt += rng.uniform(.08, .33)*np.exp(-r**2)*(1.-.45*np.exp(-r*2.2))
    dirt *= .8+.2*cloud(5)*.6
    return np.clip(dirt, 0, 1)


def small(a):
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize((SIDE, SIDE), Image.Resampling.LANCZOS))


if __name__ == "__main__":
    sx, sy = relief()
    print("slope, 50th and 99th percentile", np.percentile(np.hypot(sx, sy), [50, 99]).round(3))
    sheet = np.stack([.5+.5*small(sx)/STEEP, .5+.5*small(sy)/STEEP, tooth(), small(hands())], -1)
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    print(OUT, OUT.stat().st_size)
