"""Stencilled lettering for the breast of the amber coat. R what it said, G what it says later, B the county, which
stays."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
W, H = 640, 256
SIZE = (.190, .076)


def line(text, y, size, font, track, seed):
    im = Image.new('L', (W * 4, H * 4), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(font, size * 4)
    w = [d.textlength(c, font=f) for c in text]
    x = (W * 4 - sum(w) - track * 4 * (len(text) - 1)) / 2
    r = np.random.default_rng(seed)
    for c, q in zip(text, w):
        d.text((x, y * 4 + r.uniform(-3, 3)), c, font=f, fill=255, anchor='lm')
        # the bridge that keeps the inside of a letter in the plate
        if c in 'BDOQR0684A9':
            b = x + q * .5
            d.rectangle([b - 6, (y - size * .55) * 4, b + 6, (y + size * .55) * 4], fill=0)
        x += q + track * 4
    a = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(float) / 255
    return a


def noise(seed, s):
    n = ndimage.gaussian_filter(np.random.default_rng(seed).standard_normal((H, W)), s, mode='wrap')
    return n / n.std()


def make(fonts, seed=4):
    f = fonts + '/BarlowCondensed-ExtraBold.ttf'
    top = line('BELLWETHER', 66, 64, f, 9, 1)
    a = line('ROAD CREW', 170, 112, f, 8, 2)
    b = line('EXCHANGE 02', 170, 104, f, 5, 3)
    out = []
    for k, m in enumerate((a, b, top)):
        q = seed + (0 if k < 2 else 7)
        worn = np.clip(.92 + .17 * noise(q, 5) + .15 * noise(q + 1, 1.6) + .10 * noise(q + 2, 14), 0,
                1) * (1 - .95 * np.clip(noise(q + 3, 1.1) - 1.75, 0, 1))
        crack = np.exp(-np.abs(noise(q + 4, 3.2)) / .05) * np.clip(noise(q + 5, 12) + .2, 0, 1)
        mist = ndimage.gaussian_filter(m, 2.4)
        out.append(np.clip(np.maximum(m * worn * (1 - .7 * crack), .10 * mist), 0, 1))
    return np.dstack(out)


def write(out, fonts):
    Image.fromarray((make(str(fonts)) * 255 + .5).astype('uint8')).save(out / 'coat_stencil.png', optimize=True)
