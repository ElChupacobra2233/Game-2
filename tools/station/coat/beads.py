"""Rain that stands on the rubber: a tile of beads and short runs. R,G slope, B coverage, A where the water has run."""
import numpy as np
from PIL import Image
from scipy import ndimage
N = 512
SIDE = .16
PX = SIDE / N


def make(seed=5):
    r = np.random.default_rng(seed)
    H = np.zeros((N, N))
    M = np.zeros((N, N))
    W = np.zeros((N, N))
    # Where water stands closer and where less, in drifts that follow the fall of the cloth, and the paths that runs
    # have wiped clean.
    w = np.fft.rfft2(r.standard_normal((N, N)))
    K = np.hypot(np.fft.fftfreq(N, PX)[:, None] * 2.2, np.fft.rfftfreq(N, PX)[None])
    crowd = np.fft.irfft2(w * (1 + (K * .06) ** 2) ** -.9, (N, N))
    crowd = (crowd - crowd.mean()) / crowd.std()
    runs = []
    for _ in range(11):
        x = r.uniform(0, N)
        y = int(r.uniform(0, N))
        L = int(r.uniform(.03, .11) / PX)
        w = r.uniform(.0005, .0010) / PX
        ph = r.uniform(0, 6.28, 2)
        q = []
        for i in range(L):
            x += .22 * np.sin(i * .05 + ph[0]) + r.normal() * .10
            q.append((x, y + i, w * (.65 + .35 * np.sin(i * .09 + ph[1]) ** 2) * (1. if i < L - 9
                    else 1.7 * np.sqrt(max(0, 1 - ((i - L + 5) / 5.) ** 2)))))
        runs.append(q)
    wiped = np.zeros((N, N), bool)
    for q in runs:
        for x, y, w in q:
            wiped[y % N, (int(x) + np.arange(-5, 6)) % N] = True
    taken = []
    for lo, hi, count in ((.0018, .0030, 46), (.0010, .0018, 380), (.00050, .0010, 1700)):
        k = 0
        for _ in range(count * 6):
            if k >= count:
                break
            x, y = r.uniform(0, N, 2)
            q = r.uniform(lo, hi) / PX
            if r.random() > .42 + .30 * crowd[int(y), int(x)] or wiped[int(y), int(x)]:
                continue
            if any((min(abs(x - a), N - abs(x - a)) ** 2 + min(abs(y - b), N - abs(y - b)) ** 2) < (q + c) ** 2 * 1.1
                    for a, b, c in taken):
                continue
            taken.append((x, y, q))
            k += 1
            e = 1 + r.uniform(0, .5) * (q * PX > .0012)
            R = int(np.ceil(q * e * 1.4 + 2))
            yy, xx = np.mgrid[-R:R + 1, -R:R + 1]
            dx = xx + int(x) - x
            dy = yy + int(y) - y
            an = np.arctan2(dy, dx)
            lump = 1 + .07 * np.sin(2 * an + r.uniform(0, 6)) + .05 * np.sin(3 * an + r.uniform(0, 6))
            d = np.hypot(dx, dy / np.where(dy > 0, e, 1.)) / lump / q
            h = np.sqrt(np.clip(1 - d * d, 0, 1)) * q * PX * 1000 * .55
            iy = (yy + int(y)) % N
            ix = (xx + int(x)) % N
            H[iy, ix] = np.maximum(H[iy, ix], h)
            M[iy, ix] = np.maximum(M[iy, ix], np.clip((1 - d) * q + .5, 0, 1))
    for run in runs:
        for x, y, q in run:
            a = np.arange(-6, 7)
            X = (int(x) + a) % N
            d = np.abs(int(x) + a - x) / max(q, .3)
            H[y % N, X] = np.maximum(H[y % N, X], np.sqrt(np.clip(1 - d * d, 0, 1)) * q * PX * 1000 * .42)
            M[y % N, X] = np.maximum(M[y % N, X], np.clip((1 - d) * q + .5, 0, 1))
            W[y % N, X] = np.maximum(W[y % N, X], np.clip((1.5 - d) * q + .5, 0, 1))
    B = ndimage.gaussian_filter(H, .6, mode='wrap')
    gx = ndimage.sobel(B, 1, mode='wrap') / 8 / (PX * 1000)
    gy = ndimage.sobel(B, 0, mode='wrap') / 8 / (PX * 1000)
    z = 1 / np.sqrt(1 + gx * gx + gy * gy)
    return np.dstack([.5 - .5 * gx * z, .5 - .5 * gy * z, M, W])


def write(out):
    Image.fromarray((np.clip(make(), 0, 1) * 255 + .5).astype('uint8'), 'RGBA').save(out / 'coat_rain.png',
            optimize=True)
