"""Rebuild the rain-on-glass moving film from asymmetric, merging rivulets."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

rng = np.random.default_rng(19971116)
n = 1024
film = np.zeros((n, n))
tails = np.zeros_like(film)
dx, dy = np.meshgrid(np.arange(-15, 16), np.arange(-18, 22))

for start_x, start_y, size, fall in rng.random((81, 4)):
    length = round(29 + fall ** 1.74 * 506)
    width = 1.16 + 3.24 * size**1.69
    y0 = round(start_y * n)
    x_path = np.cumsum(gaussian_filter(rng.normal(0., .527, length), 4.77)) + start_x*n
    sinuous = gaussian_filter(rng.normal(1., .74, length), 3.17)
    rows = np.arange(length)
    wet = (.18 + .82 * np.sin(rows/length * 1.542)) * sinuous
    streak = np.arange(-11, 12)
    x = np.floor(x_path).astype(int)[:, None] + streak
    y = y0 + rows[:, None]
    r = (x - x_path[:, None]) / (width * (.33 + .67*wet[:, None]))
    height = np.sqrt(np.clip(1.-r*r, .0, 1.)) * wet[:, None]
    indices = (y % n, x % n)
    film[indices] = np.maximum(film[indices], height*width*.69)
    tails[indices] = np.maximum(tails[indices], np.exp(-r*r*.82) * wet[:, None])
    # The heavy leading bead and stray beads that detach and trail behind.
    for j in range(1 + int(size*4)):
        step = length-1 if not j else rng.integers(0, length)
        radius = width*1.43 if not j else rng.uniform(.72, width*.83)
        p = x_path[step] + (0. if not j else rng.uniform(-8., 8.))
        shape = (dx + p % 1.)**2 + (dy*.81)**2
        bead = np.sqrt(np.clip(radius*radius - shape, 0., None))
        indices = ((dy+y0+step) % n, (dx+int(p)) % n)
        film[indices] = np.maximum(film[indices], bead)

film = gaussian_filter(film, .883, mode="wrap")
sx = np.roll(film, 1, 1)-np.roll(film, -1, 1)
sy = np.roll(film, 1, 0)-np.roll(film, -1, 0)
# The last two unsigned fields preserve very fine glints after mip filtering.
glint = np.maximum(0., .37*sx + .64*sy) + .14*abs(sx)
trace = np.clip(tails * .47 + film * .36, 0., 1.)
data = np.dstack((128 + sx*43, 128 + sy*43, glint*124, trace*241+1))
out = Path(__file__).resolve().parents[2] / "game" / "storm" / "traces.png"
Image.fromarray(np.clip(data, 1, 255).astype(np.uint8)).save(out, optimize=True)
