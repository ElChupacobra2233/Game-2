"""Stencilled lettering for the upper arm of the amber coat, where it shows on a coat that hangs. R what it said, G what
it says later, B the county, which stays."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
W, H = 512, 480
SIZE = (.136, .1275)


def line(text, y, high, wide, font, seed):
    """one row of plates: capitals `high` pixels tall, set `wide` pixels from edge to edge"""
    k = 4
    im = Image.new('L', (W * k, H * k), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(font, 400)
    b = f.getbbox('H', anchor='ls')
    f = ImageFont.truetype(font, round(400 * high * k / (b[3] - b[1])))
    q = [f.getbbox(c, anchor='ls') for c in text]
    w = [b[2] - b[0] for b in q]
    gap = (wide * k - sum(w)) / max(1, len(text) - 1)
    x = (W * k - wide * k) / 2
    r = np.random.default_rng(seed)
    base = (y + high) * k
    for c, b, a in zip(text, q, w):
        o = r.uniform(-4, 4)
        d.text((x - b[0], base + o), c, font=f, fill=255, anchor='ls')
        # the bridge that keeps the inside of a letter in the plate
        if c in 'BDOQR0684A9':
            m = x + a * .5
            t = max(5, .035 * high * k)
            d.rectangle([m - t, base - high * k * 1.1, m + t, base + high * k * .1], fill=0)
        x += a + gap
    return np.asarray(im.resize((W, H), Image.LANCZOS)).astype(float) / 255


def noise(seed, s):
    n = ndimage.gaussian_filter(np.random.default_rng(seed).standard_normal((H, W)), s, mode='wrap')
    return n / n.std()


def make(fonts, seed=4):
    f = fonts + '/BarlowCondensed-ExtraBold.ttf'
    top = line('BELLWETHER', 24, 58, 470, f, 1)
    a = np.maximum(line('ROAD', 122, 146, 440, f, 2), line('CREW', 306, 146, 452, f, 5))
    b = np.maximum(line('EXCHANGE', 122, 86, 474, f, 3), line('02', 250, 202, 262, f, 6))
    out = []
    for k, m in enumerate((a, b, top)):
        q = seed + (0 if k < 2 else 7)
        # thin where the brush was dry, rubbed through on the ridge of the arm
        worn = np.clip(1.03 + .07 * noise(q, 7) + .07 * noise(q + 1, 2.2) + .07 * noise(q + 2, 20), 0, 1)
        rub = np.clip(noise(q + 6, 34) - .7, 0, 1) * np.clip(.7 + .5 * noise(q + 7, 3.5), 0, 1)
        worn = worn * (1 - .75 * rub) * (1 - .95 * np.clip(noise(q + 3, 1.5) - 1.9, 0, 1))
        crack = np.exp(-np.abs(noise(q + 4, 4.5)) / .05) * np.clip(noise(q + 5, 17) + .2, 0, 1)
        mist = ndimage.gaussian_filter(m, 3.4)
        out.append(np.clip(np.maximum(m * worn * (1 - .7 * crack), .10 * mist), 0, 1))
    return np.dstack(out)


def write(out, fonts):
    Image.fromarray((make(str(fonts)) * 255 + .5).astype('uint8')).save(out / 'coat_stencil.png', optimize=True)
