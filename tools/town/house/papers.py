"""Printed and written things of Alice Dunn's house: the chart on her icebox, two
labels, the platter's glaze, five photographs.

    python tools/town/house/papers.py        # Pillow, numpy

Fonts: Liberation Mono (SIL OFL) as the typewriter, Caveat (SIL OFL, already in
tools/map/fonts) as her hand. Everything else is drawn here.
"""
from math import cos, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT/"game/town/house"
TYPE = "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf"
HAND = str(ROOT/"tools/map/fonts/Caveat.ttf")
rng = np.random.default_rng(810)


def cloud(w, h, sizes=(8, 20, 60, 180)):
    out = np.zeros((h, w))
    for s in sizes:
        small = rng.normal(0, 1, (max(2, h//s+2), max(2, w//s+2)))
        im = Image.fromarray(small.astype("f4"), "F").resize((w, h), Image.BICUBIC)
        out += np.asarray(im)/len(sizes)
    return out


def paper(w, h, colour=(231, 222, 196)):
    f = np.ones((h, w, 3))*np.array(colour)
    f *= (1+.018*cloud(w, h)+.010*rng.normal(0, 1, (h, w)))[..., None]
    y, x = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(x, w-1-x), np.minimum(y, h-1-y))
    f *= (1-.13*np.exp(-edge/22.))[..., None]*np.array([1, 1-.0, 1.])
    return f


def ink(page, mask, colour, strength=.99):
    """Mask 0..1 of ink that soaks unevenly into the page."""
    a = np.clip(np.asarray(mask, float)/255*(strength+.10*cloud(page.shape[1], page.shape[0], (3, 9))), 0, 1)[..., None]
    return page*(1-a)+np.array(colour)*a


def typed(size, lines, height, seed=3):
    """A machine with a worn ribbon: every letter sits and strikes a little differently."""
    r = np.random.default_rng(seed)
    im = Image.new("L", size, 0)
    font = ImageFont.truetype(TYPE, height)
    step = font.getlength("M")
    for text, x, y in lines:
        for i, c in enumerate(text):
            if c == " ": continue
            cell = Image.new("L", (height*2, height*2), 0)
            ImageDraw.Draw(cell).text((height//2, height//3), c, 255, font=font)
            low = {"a": .8, "e": .75}.get(c, 1.)*r.uniform(.84, 1.)
            cell = cell.rotate(r.normal(0, .7), Image.BICUBIC).point(lambda v, low=low: int(v*low))
            at = (int(x+i*step+r.normal(0, .7))-height//2, int(y+r.normal(0, 1.1))-height//3)
            im.paste(ImageChops.lighter(im.crop((*at, at[0]+cell.width, at[1]+cell.height)), cell), at)
    return im.filter(ImageFilter.GaussianBlur(.4))


def written(size, lines, seed=5):
    """An old hand: larger where it matters, never quite level, trembling."""
    r = np.random.default_rng(seed)
    im = Image.new("L", size, 0)
    for text, x, y, height, slope in lines:
        font = ImageFont.truetype(HAND, height)
        try: font.set_variation_by_axes([560])
        except OSError: pass
        strip = Image.new("L", (int(font.getlength(text))+height*2, height*3), 0)
        ImageDraw.Draw(strip).text((height, height), text, 255, font=font)
        a = np.asarray(strip, float)
        n = np.arange(a.shape[1])
        shake = 1.5*np.sin(n/9.+r.uniform(0, 6))+1.0*np.sin(n/4.1+r.uniform(0, 6))+r.uniform(2, 4)*np.sin(n/140.+r.uniform(0, 6))
        out = np.stack([np.interp(np.arange(a.shape[0])+shake[k], np.arange(a.shape[0]), a[:, k]) for k in range(a.shape[1])], 1)
        strip = Image.fromarray(out.astype("u1")).rotate(slope, Image.BICUBIC)
        at = (x-height, y-height)
        im.paste(ImageChops.lighter(im.crop((*at, at[0]+strip.width, at[1]+strip.height)), strip), at)
    return im


def stroke(im, points, width, seed):
    r = np.random.default_rng(seed)
    d = ImageDraw.Draw(im)
    p = np.array(points, float)
    t = np.linspace(0, 1, 60)
    x, y = (np.interp(t, np.linspace(0, 1, len(p)), p[:, k])+np.cumsum(r.normal(0, .28, 60)) for k in (0, 1))
    d.line(list(zip(x, y)), 255, width, joint="curve")


def save(a, name, size=None):
    im = Image.fromarray(np.clip(a, 0, 255).astype("u1"))
    if size: im = im.resize(size, Image.LANCZOS)
    im.save(OUT/name, optimize=True)
    print(name, im.size, (OUT/name).stat().st_size)


W, H = 1728, 2240       # 216 x 280 mm at 8 px/mm


def chart_front():
    page = paper(W, H)
    lines = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(lines)
    left, right = 120, W-120
    rows = [560, 860, 1160, 1520, 1700]
    for y in rows: d.line((left, y, right, y), 255, 4)
    for x in (left, 560, right): d.line((x, rows[0], x, rows[3]), 255, 4)
    d.line((left, rows[3], left, rows[4]), 255, 4); d.line((right, rows[3], right, rows[4]), 255, 4)
    d.line((left, 330, right, 330), 255, 7)
    page = ink(page, lines, (70, 88, 96), .8)
    text = [("BELLWETHER COUNTY VISITING NURSE", 150, 130), ("MEDICATION CHART", 150, 210),
            ("NAME   Dunn, Alice", 150, 380), ("WEEK   Nov. 10 to 16, 1997", 150, 460),
            ("MORNING", 155, 620), ("YELLOW, one whole", 610, 620), ("with breakfast", 610, 690),
            ("NOON", 155, 920), ("nothing", 610, 920),
            ("10 P.M.", 155, 1220), ("WHITE,", 610, 1220), ("HALF", 875, 1220), ("of one", 1050, 1220), ("with a glass of water", 610, 1325),
            ("Do not give a whole white tablet.", 155, 1580)]
    page = ink(page, typed((W, H), text, 58), (20, 19, 25))
    hand = written((W, H), [("NOT a whole one!!", 640, 1405, 96, 2.), ("Kit rings at ten to remind me", 210, 1830, 108, 1.5)], 6)
    stroke(hand, [(862, 1288), (960, 1282), (1026, 1286)], 8, 1)
    stroke(hand, [(856, 1304), (950, 1299), (1032, 1301)], 8, 2)
    page = ink(page, hand, (30, 44, 110), .86)
    return page


def chart_back():
    page = paper(W, H, (226, 216, 188))
    # The typing has bruised the page: it can be felt from behind.
    front = typed((W, H), [("WHITE,", 610, 1220), ("HALF", 964, 1220), ("with a glass of water", 610, 1300), ("MEDICATION CHART", 150, 210)], 58)
    page *= (1-.05*np.asarray(front.transpose(Image.FLIP_LEFT_RIGHT), float)/255)[..., None]
    pencil = written((W, H), [("Bolt the door.", 190, 330, 215, 1.2), ("Don't open to anybody.", 180, 680, 178, -.8),
                              ("Wait there.", 210, 1060, 215, 1.6), ("Somebody's coming.", 180, 1430, 196, -1.4)], 9)
    grain = np.clip(.72+.5*rng.normal(0, 1, (H, W)), 0, 1)
    page = ink(page, np.asarray(pencil)*grain, (44, 43, 47), .95)
    return page


def label(kind):
    w, h = 640, 480
    page = paper(w, h, (236, 232, 220))
    top = {"white": "WHITE TABLET", "yellow": "YELLOW TABLET"}[kind]
    when = {"white": ("Take HALF at 10 PM", "with water"), "yellow": ("Take ONE in the", "morning")}[kind]
    text = [("BELLWETHER DRUG", 90, 40), ("DUNN, ALICE", 90, 130), (top, 90, 200), (when[0], 90, 290), (when[1], 90, 350)]
    page = ink(page, typed((w, h), text, 40, 4), (30, 30, 36))
    page[92:100, 60:580] = (120, 40, 50) if kind == "white" else (60, 80, 60)
    return page


def glaze():
    """Her good platter: ironstone, a blue transfer print of willows, crazed."""
    n = 1024
    y, x = (np.mgrid[0:n, 0:n]-n/2+.5)/(n/2)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    blue = np.zeros((n, n))
    band = (r > .70) & (r < .955)
    net = np.maximum(np.abs(np.sin(a*36+r*40)), np.abs(np.sin(a*36-r*40)))
    blue += band*(.62*(net > .93)+.30)
    flower = np.cos(a*12)
    blue = np.where(band & (np.hypot((r-.83)*9, (np.mod(a*12/pi+1, 2)-1)*1.1) < .62+.14*np.cos(5*np.arctan2((r-.83)*9, (np.mod(a*12/pi+1, 2)-1)*1.1))), .10, blue)
    for q in (.69, .71, .945, .965): blue = np.maximum(blue, np.exp(-((r-q)/.0042)**2))
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    g = np.random.default_rng(3)

    def P(u, v): return (n/2+u*n/2, n/2+v*n/2)
    d.line([P(-.52, .28), P(-.2, .22), P(.15, .27), P(.52, .20)], 200, 5)
    for k in range(9): d.arc([*P(-.5+k*.12, .33), *P(-.36+k*.12, .41)], 200, 340, 130, 3)
    d.arc([*P(-.12, .10), *P(.26, .40)], 180, 360, 230, 13)                 # the bridge
    d.rectangle([*P(.22, -.06), *P(.44, .22)], outline=230, width=5)        # the house
    for k in range(3): d.polygon([P(.17-.0*k, -.06-.09*k), P(.49, -.06-.09*k), P(.42-.03*k, -.13-.09*k), P(.24+.03*k, -.13-.09*k)], fill=205)
    for _ in range(26):                                                      # the willow
        u = g.uniform(-.34, -.02); s = g.uniform(.25, .5)
        d.line([P(-.19+(u+.19)*.3, -.42), P(u, -.36), P(u+.01, -.36+s)], 150, 4)
        for q in np.linspace(.05, 1, 12): d.line([P(u, -.36+s*q), P(u+.02*(-1)**int(q*12), -.34+s*q)], 180, 4)
    d.line([P(-.17, .24), P(-.20, -.05), P(-.16, -.42)], 240, 15)
    for u in (.02, .13): d.line([P(u, -.45), P(u+.04, -.48), P(u+.06, -.44), P(u+.09, -.47)], 220, 6)       # two birds
    blue = np.maximum(blue, np.asarray(im.filter(ImageFilter.GaussianBlur(.8)), float)/255*(r < .66))
    white = np.array([226, 226, 216.])*(1+.012*cloud(n, n))[..., None]
    out = white*(1-blue[..., None])+np.array([38, 58, 118.])*blue[..., None]
    cells = g.uniform(-1, 1, (260, 2))
    dist = np.sort(np.stack([np.hypot(x-c[0], y-c[1]) for c in cells[:160]]), 0)
    crack = np.exp(-((dist[1]-dist[0])/.0035)**2)
    return out*(1-.16*crack[..., None]*np.array([.8, 1, 1.3]))


def photographs():
    """Five prints, none of them of a face. The fourth is Walter, from behind."""
    w, h = 320, 400
    out = np.zeros((h, w*5, 3))
    yy, xx = np.mgrid[0:h, 0:w]/np.array([h, w]).reshape(2, 1, 1)
    for i in range(5):
        hill = .46+.05*np.sin(xx*5+i*2)+.03*np.sin(xx*13+i)
        g = np.where(yy < hill, 205-60*yy, 122-50*(yy-.4)+9*cloud(w, h, (3, 7, 20)))
        im = Image.fromarray(np.clip(g, 0, 255).astype("u1"))
        d = ImageDraw.Draw(im)
        if i == 0:      # the house, new
            d.polygon([(95, 160), (160, 105), (225, 160)], fill=58); d.rectangle((100, 160, 220, 245), fill=222); d.rectangle((90, 205, 230, 212), fill=80)
            for x in (118, 150, 184): d.rectangle((x, 172, x+14, 196), fill=40)
        elif i == 1:    # two people walk away down a lane
            for x, s in ((140, 1.), (178, .92)):
                d.ellipse((x-9*s, 170, x+9*s, 170+20*s), fill=48); d.polygon([(x-17*s, 262), (x-14*s, 192), (x+14*s, 192), (x+17*s, 262)], fill=44 if s == 1. else 214); d.line((x, 262, x, 296), fill=40, width=13)
        elif i == 2:    # the river with a rowing boat
            d.rectangle((0, 215, w, h), fill=98)
            for k in range(26): d.line((int(rng.integers(0, 280)), 222+k*6, int(rng.integers(60, 320)), 222+k*6), fill=int(rng.integers(108, 168)))
            d.polygon([(90, 262), (230, 258), (208, 284), (112, 286)], fill=38)
        elif i == 3:    # a man in rubber boots at the water, his back to us
            d.rectangle((0, 235, w, 300), fill=150)
            d.ellipse((149, 110, 175, 141), fill=52); d.rectangle((146, 116, 178, 123), fill=40)
            d.polygon([(136, 240), (134, 150), (150, 140), (174, 140), (190, 150), (188, 240)], fill=62)
            for x in (143, 165): d.rectangle((x, 238, x+17, 282), fill=82); d.rectangle((x-1, 280, x+19, 338), fill=20)
        else:           # an apple tree in blossom
            d.line((160, 330, 156, 200), fill=40, width=20)
            for _ in range(420):
                a, r = rng.uniform(0, 2*pi), 88*rng.uniform(0, 1)**.5
                x, y = 158+r*cos(a)*1.2, 160+r*sin(a)*.85
                d.ellipse((x-5, y-5, x+5, y+5), fill=int(rng.integers(165, 246)))
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.3)), float)+rng.normal(0, 5, (h, w))
        a = 24+(a-24)*.86*(1-.35*((xx-.5)**2+(yy-.5)**2)*1.6)
        mat = (xx < .09) | (xx > .91) | (yy < .08) | (yy > .92)
        tone = np.stack([a*1.0, a*.93, a*.80], -1)
        tone[mat] = np.array([196, 186, 160])
        out[:, i*w:(i+1)*w] = tone
    return out


if __name__ == "__main__":
    save(chart_front(), "chart_front.png", (864, 1120))
    save(chart_back(), "chart_back.png", (864, 1120))
    save(np.concatenate([label("white"), label("yellow")], 0), "labels.png", (512, 768))
    save(glaze(), "platter.png")
    save(photographs(), "photographs.png")
