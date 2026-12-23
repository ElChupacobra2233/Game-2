"""The wet panes of the three high windows of the exchange.

    python3 tools/town/exchange/valley.py        ten seconds

Writes game/town/exchange/valley/pane.webp: 60 cm of glass that repeats, with the
drops that hang on it. Red and green are the slope of the water, blue is where
there is water, alpha is dirt. What runs down, the lamp and the six lights are
in glass.gdshader.
"""
import math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, '../../../game/town/exchange/valley'))
N, SS = 1024, 2

def tile(n, cells, seed):
    g = np.random.default_rng(seed).random((cells, cells))
    p = np.arange(n)/n*cells
    i = p.astype(int)
    f = p-i
    f = f*f*f*(f*(6*f-15)+10)
    j = (i+1) % cells
    fx, fy = f[None], f[:, None]
    return (g[np.ix_(i, i)]*(1-fx)+g[np.ix_(i, j)]*fx)*(1-fy)+(g[np.ix_(j, i)]*(1-fx)+g[np.ix_(j, j)]*fx)*fy

def noise(n, cells, seed, octaves, keep):
    s = sum(tile(n, cells*2**i, seed+i)*keep**i for i in range(octaves))
    lo, hi = np.percentile(s, [.5, 99.5])
    return np.clip((s-lo)/(hi-lo), 0, 1)

def main():
    n = N*SS
    r = np.random.default_rng(19651116)
    per_mm = n/600.
    high = np.zeros((n, n), np.float32)
    # Rain hits everywhere alike, but where a drop has run the glass is nearly bare.
    bare = noise(n, 6, 40, 3, .5)
    for k in range(3600):
        size = float(np.clip(r.lognormal(math.log(1.75), .58), .6, 6.5))*per_mm    # radius
        cx, cy = r.random(2)*n
        if r.random() > .25+1.1*bare[int(cy), int(cx)]: continue
        parts = 1 if size < 1.6*per_mm else r.integers(1, 4)
        for q in range(parts):      # Large ones are several that have met.
            s = size*(1 if q == 0 else r.uniform(.45, .8))
            x, y = (cx, cy) if q == 0 else (cx+r.normal(0, .55)*size, cy+r.normal(0, .8)*size)
            a = int(s*1.5)+2
            i, j = np.mgrid[-a:a+1, -a:a+1].astype(np.float32)
            ang = np.arctan2(i, j)
            edge = 1+.10*np.sin(ang*2+r.uniform(0, 6))+.07*np.sin(ang*3+r.uniform(0, 6))
            e = np.hypot(j, i*.88-.10*s)/(s*edge)
            cap = (np.clip(1-e*e, 0, 1)**.62)*s*.55
            ii, jj = (i.astype(int)+int(y)) % n, (j.astype(int)+int(x)) % n
            high[ii, jj] = np.maximum(high[ii, jj], cap)
    for _ in range(2):
        high = (high*4+np.roll(high, 1, 0)+np.roll(high, -1, 0)+np.roll(high, 1, 1)+np.roll(high, -1, 1))/8
    dy, dx = (np.roll(high, -1, 0)-np.roll(high, 1, 0))*.5, (np.roll(high, -1, 1)-np.roll(high, 1, 1))*.5
    q = lambda a: a.reshape(N, SS, N, SS).mean((1, 3))
    dirt = np.clip(.75*noise(N, 5, 500, 7, .68)+.35*noise(N, 60, 520, 3, .6), 0, 1)
    out = np.dstack([.5+.5*np.clip(q(dx)/1.6, -1, 1), .5+.5*np.clip(q(dy)/1.6, -1, 1), q(np.clip(high*2, 0, 1)), dirt])
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, 'pane.webp')
    Image.fromarray((out*255+.5).astype(np.uint8), 'RGBA').save(path, lossless=True, exact=True, quality=100, method=6)
    print('pane.webp', os.path.getsize(path)//1024, 'KB, water on', round(float(out[..., 2].mean())*100), 'percent')

if __name__ == '__main__': main()
