"""Rain that stands on the rubber: a tile of beads and short runs. R,G slope, B coverage, A how far a bead stands out."""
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
    # where water gathers and where it has just run off
    w = np.fft.rfft2(r.standard_normal((N, N)))
    K = np.hypot(np.fft.fftfreq(N, PX)[:, None], np.fft.rfftfreq(N, PX)[None])
    crowd = np.fft.irfft2(w * np.exp(-.5 * (np.log(np.maximum(K, 1e-6) * .05) / .4) ** 2), (N, N))
    crowd = (crowd - crowd.mean()) / crowd.std()
    taken = []
    for lo, hi, count in ((.0016, .0026, 26), (.0009, .0016, 150), (.00045, .0009, 900)):
        k = 0
        for _ in range(count * 6):
            if k >= count:
                break
            x, y = r.uniform(0, N, 2)
            q = r.uniform(lo, hi) / PX
            if crowd[int(y), int(x)] + r.normal() * .6 < -.2:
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
    # runs
    for _ in range(9):
        x = r.uniform(0, N)
        y = int(r.uniform(0, N))
        L = int(r.uniform(.03, .09) / PX)
        w = r.uniform(.0006, .0011) / PX
        ph = r.uniform(0, 6.28, 2)
        for i in range(L):
            x += .22 * np.sin(i * .05 + ph[0]) + r.normal() * .10
            q = w * (.65 + .35 * np.sin(i * .09 + ph[1]) ** 2) * (1. if i < L - 9
                    else 1.7 * np.sqrt(max(0, 1 - ((i - L + 5) / 5.) ** 2)))
            a = np.arange(-6, 7)
            X = (int(x) + a) % N
            d = np.abs(int(x) + a - x) / max(q, .3)
            H[(y + i) % N, X] = np.maximum(H[(y + i) % N, X], np.sqrt(np.clip(1 - d * d, 0, 1)) * q * PX * 1000 * .42)
            M[(y + i) % N, X] = np.maximum(M[(y + i) % N, X], np.clip((1 - d) * q + .5, 0, 1))
    B = ndimage.gaussian_filter(H, .6, mode='wrap')
    gx = ndimage.sobel(B, 1, mode='wrap') / 8 / (PX * 1000)
    gy = ndimage.sobel(B, 0, mode='wrap') / 8 / (PX * 1000)
    z = 1 / np.sqrt(1 + gx * gx + gy * gy)
    return np.dstack([.5 - .5 * gx * z, .5 - .5 * gy * z, M, np.clip(B / 1.1, 0, 1)])


def write(out):
    Image.fromarray((np.clip(make(), 0, 1) * 255 + .5).astype('uint8'), 'RGBA').save(out / 'coat_rain.png',
            optimize=True)
