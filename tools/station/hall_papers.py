"""Printed and written stock of the south hall, aged on one sheet.

Run with numpy, scipy and Pillow: python3 tools/station/hall_papers.py
Writes game/world/finishes/hall_papers.png, 2048 square. Colour is what the eye
sees, alpha is roughness. hall_set.py lays its papers out over the same CELLS,
given in pixels as left, top, width, height.
"""
from math import pi, sin, cos
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"game/world/finishes/hall_papers.png"
SIZE = 2048
CELLS = {
    "order": (0, 0, 640, 832), "map": (648, 0, 640, 832),
    "page_a": (1296, 0, 368, 476), "page_b": (1672, 0, 368, 476),
    "sign": (1296, 484, 744, 121), "plate": (1296, 612, 360, 168),
    "tag": (1664, 612, 256, 64), "badge": (1664, 684, 112, 56),
    "tape": (1296, 788, 480, 44), "maker": (1784, 684, 256, 148),
    "kraft": (0, 1304, 1120, 560), "lid": (0, 1872, 1120, 168),
    "sheet": (1128, 1304, 440, 560), "folder": (1576, 1304, 464, 560),
    "leaves": (1128, 1872, 912, 168),
    "gauge": (1416, 1008, 160, 160),
    "check": (1592, 1008, 136, 272), "powder": (1744, 1008, 224, 286),
}
CELLS |= {"badge_0": (0, 1184, 600, 100), "badge_1": (608, 1184, 480, 76), "badge_2": (1096, 1184, 304, 50)}
for i in range(8): CELLS[f"spine_{i}"] = (128*i, 848, 120, 324)
for i in range(4): CELLS[f"card_{i}"] = (1032+184*(i % 2), 848+104*(i//2), 176, 96)
for i in range(4): CELLS[f"label_{i}"] = (1408+160*i, 848, 152, 92)
for i in range(4): CELLS[f"tab_{i}"] = (1408+160*i, 948, 152, 48)

TYPE = "game/ui/fonts/IBMPlexMono-Medium.ttf"
BOLD = "game/ui/fonts/BarlowCondensed-ExtraBold.ttf"
SANS = "game/ui/fonts/Barlow-SemiBold.ttf"
HAND = "game/ui/fonts/Caveat.ttf"


def font(name, size):
    return ImageFont.truetype(str(ROOT/name), size)


def noise(w, h, scale, seed, octaves=4):
    """Cloudy field from 0 to 1. Scale is the size of the largest cloud in pixels."""
    rng = np.random.default_rng(seed)
    total = np.zeros((h, w))
    for k in range(octaves):
        sigma = max(.4, scale*.5**k*.35)
        layer = nd.gaussian_filter(rng.standard_normal((h, w)), sigma, mode="wrap")
        total += layer/layer.std()*.62**k
    total -= total.mean()
    return np.clip(.5+total/total.std()*.18, 0, 1)


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def rgb(text):
    return np.array([int(text[i:i+2], 16) for i in (0, 2, 4)])/255


def pulp(text, grey=.34):
    """Paper goes brown before it goes yellow. Pull its tint towards its own grey."""
    c = rgb(text)
    return c*(1-grey)+c@np.array([.30, .55, .15])*grey


def border(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return np.minimum(np.minimum(x, w-1-x), np.minimum(y, h-1-y)).astype(float)


def paper(w, h, tint, seed, browned=.5, stains=2, creases=0):
    """Sheet that has hung or lain in the damp: fibres, foxing, tide marks."""
    rng = np.random.default_rng(seed)
    fibre = nd.gaussian_filter(rng.standard_normal((h, w)), (.5, 1.1))
    page = np.ones((h, w, 3))*pulp(tint)
    page *= (1+.028*fibre/fibre.std()+.13*(noise(w, h, 210, seed+1)-.5))[..., None]
    edge = border(w, h)+16*(noise(w, h, 60, seed+2)-.5)
    burn = np.exp(-np.clip(edge, 0, None)/(.055*w))*browned
    page *= 1-burn[..., None]*np.array([.42, .50, .60])
    spots = smooth(.80, .95, noise(w, h, 13, seed+3, 2))*smooth(.45, .75, noise(w, h, 150, seed+4))
    page *= 1-spots[..., None]*np.array([.16, .30, .46])
    y, x = np.mgrid[0:h, 0:w]
    for k in range(stains):
        cx, cy = rng.uniform(-.1, 1.1)*w, rng.uniform(.25, 1.1)*h
        r = np.hypot(x-cx, y-cy)/(rng.uniform(.16, .4)*w)+.7*(noise(w, h, 130, seed+10+k)-.5)
        page *= 1-(smooth(1.0, .93, r)*.10+.22*np.exp(-((r-.97)/.022)**2))[..., None]*np.array([.6, .85, 1.2])
    for k in range(creases):
        a = rng.uniform(-.09, .09)+(pi/2 if k % 2 else 0)
        at = (.5+rng.uniform(-.03, .03))*(w if k % 2 else h)
        d = (x-at if k % 2 else y-at)+a*0+2.2*(noise(w, h, 90, seed+20+k)-.5)
        page *= (1-.18*np.exp(-(d/1.3)**2)+.07*np.exp(-((d-3)/2.)**2))[..., None]
    return np.clip(page, 0, 1)


def ink(page, draw, tint, strength=.86, seed=0, bleed=.5, patchy=.35):
    """Print a mask through a worn ribbon."""
    h, w = page.shape[:2]
    mask = Image.new("L", (w, h), 0)
    draw(ImageDraw.Draw(mask))
    m = nd.gaussian_filter(np.asarray(mask, float)/255, bleed)
    m *= 1-patchy*smooth(.42, .72, noise(w, h, 34, seed+70, 3))
    return page*(1-strength*m[..., None]*(1-rgb(tint)))


def rubbed(page, amount, seed, tint="8c7d5c"):
    """Dust and handling: broad smears, then scuffs along the sheet."""
    h, w = page.shape[:2]
    rng = np.random.default_rng(seed)
    dust = smooth(.42, .8, noise(w, h, 170, seed+1))*amount
    scuff = nd.gaussian_filter(rng.standard_normal((h, w)), (.7, 26))
    dust = dust+amount*.9*smooth(1.4, 3.2, scuff/scuff.std())
    return page*(1-dust[..., None])+rgb(tint)*.62*dust[..., None]


def order():
    x, y, w, h = CELLS["order"]
    page = paper(w, h, "c9ba93", 11, .62, 3)
    small, body, head = font(SANS, 17), font(TYPE, 23), font(BOLD, 41)

    def form(d):
        d.text((46, 74), "BELLWETHER COUNTY  /  FACILITIES", 200, small)
        d.text((46, 96), "MAINTENANCE ORDER", 235, head)
        d.text((w-108, 74), "FORM 12", 170, small)
        for k in range(4): d.line((44, 158+37*k, w-40, 158+37*k), 205, 2)
        for k, word in enumerate(["TO", "FROM", "RE"]): d.text((50, 166+37*k), word, 170, small)
        d.line((132, 158, 132, 269), 160, 1)
        for k in range(6): d.line((44, 303+35*k, w-40, 303+35*k), 80, 1)
        # Work log below: nobody has filled in the last eight rows.
        d.rectangle((44, 512, w-40, 786), outline=205, width=2)
        for k in range(1, 10): d.line((44, 512+k*27.4, w-40, 512+k*27.4), 150, 1)
        for c in (126, 356, 446, 528): d.line((c, 512, c, 786), 150, 1)
        for c, word in zip((52, 134, 364, 454, 536), ("DATE", "UNIT / FAULT", "PART", "BY", "OK")):
            d.text((c, 516), word, 185, font(SANS, 14))
    page = ink(page, form, "2c3140", .74, 2, .5, .3)

    def typed(d):
        d.text((w-208, 96), "#276", 245, font(TYPE, 34))
        for k, line in enumerate(["ALL COUNTY EMPLOYEES", "FACILITIES", "EMERGENCY BACKUP"]):
            d.text((146, 162+37*k), line, 240, body)
        lines = ["The line panel runs on battery in", "the event of a mains failure.", "Please do not test breakers during",
                 "an active incident.", "Parts on order. Call Facilities."]
        for k, line in enumerate(lines): d.text((52+(k % 2), 275+35*k), line, 240, body)
    page = ink(page, typed, "1b1a1c", .9, 5, .55, .28)

    def written(d):
        pen = font(HAND, 25)
        rows = [("8-14", "Line panel, relay 3", "A-6", "DW", "x"), ("9-02", "South lamp, new glass", "-", "DW", "x"),
                ("10-20", "Batt. rack  2.11 v", "ord.", "RH", ""), ("11-09", "Door bolt sticks", "", "RH", "")]
        for k, row in enumerate(rows):
            for c, word in zip((52, 134, 364, 456, 540), row): d.text((c, 533+27.4*k), word, 230, pen)
    page = ink(page, written, "28304e", .82, 9, .5, .2)
    return rubbed(page, .16, 21), .82


def quadrangle():
    """Survey sheet of the valley. Contours, creek and roads, no place names a caller would use."""
    x, y, w, h = CELLS["map"]
    page = paper(w, h, "cdbd95", 31, .66, 3, 3)
    m = 34
    iw, ih = w-2*m, h-2*m-34
    v, u = np.mgrid[0:ih, 0:iw]
    river = iw*(.52+.10*np.sin(v/ih*6.6+.5)+.045*np.sin(v/ih*15.))
    away = np.abs(u-river)/iw
    height = 1.25*away+.62*noise(iw, ih, 330, 41, 5)+.17*noise(iw, ih, 90, 43, 4)
    height = nd.gaussian_filter(height, 1.6)
    grad = np.hypot(*np.gradient(height))+1e-5

    def lines(step, width):
        d = np.abs((height/step+.5) % 1-.5)*step/grad
        return np.clip(width+.5-d, 0, 1)
    body = np.ones((ih, iw, 3))
    wood = smooth(.50, .60, noise(iw, ih, 120, 47, 5)+.42*away-.05)
    body *= 1-wood[..., None]*np.array([.19, .10, .23])
    body *= 1-lines(.0245, .32)[..., None]*np.array([.30, .46, .62])*.78
    body *= 1-lines(.1225, .75)[..., None]*np.array([.36, .55, .72])*.78
    water = np.clip(9.5+2.5*np.sin(v/60.)-np.abs(u-river), 0, 1)
    body = body*(1-water[..., None])+water[..., None]*np.array([.50, .67, .70])
    bank = np.clip(1.2-np.abs(np.abs(u-river)-10.5-2.5*np.sin(v/60.)), 0, 1)
    body *= 1-bank[..., None]*np.array([.72, .5, .35])
    page[m+34:m+34+ih, m:m+iw] *= body

    def frame(d):
        d.rectangle((m, m+34, w-m, h-m), outline=235, width=2)
        d.rectangle((m-6, m+28, w-m+6, h-m+6), outline=170, width=1)
        for k in range(1, 6):
            d.line((m+k*iw/6, m+34, m+k*iw/6, h-m), 58, 1)
            d.line((m, m+34+k*ih/6, w-m, m+34+k*ih/6), 58, 1)
        d.text((m, 20), "BELLWETHER QUADRANGLE", 235, font(BOLD, 31))
        d.text((w-m-196, 20), "WASHINGTON", 200, font(SANS, 15))
        d.text((w-m-196, 38), "7.5 MINUTE SERIES     1958", 190, font(SANS, 13))
        d.text((m, h-27), "CONTOUR INTERVAL 40 FEET", 190, font(SANS, 12))
        d.line((w-m-180, h-19, w-m, h-19), 200, 3)
    page = ink(page, frame, "2b2a28", .82, 3, .5, .3)

    def road(points, wide, core):
        def path(d):
            d.line([(m+a*iw, m+34+b*ih) for a, b in points], 255, wide, joint="curve")
        case = ink(np.ones((h, w, 3)), path, "3a332b", .9, 7, .5, 0)
        nonlocal page
        page = page*case

        def inner(d):
            d.line([(m+a*iw, m+34+b*ih) for a, b in points], 255, wide-3, joint="curve")
        fill = Image.new("L", (w, h), 0)
        inner(ImageDraw.Draw(fill))
        f = nd.gaussian_filter(np.asarray(fill, float)/255, .5)[..., None]*core[1]
        page = page*(1-f)+rgb(core[0])*f
    rng = np.random.default_rng(5)

    def lane(a, b, sway, seed, n=26):
        r = np.random.default_rng(seed)
        phase = r.uniform(0, 6, 3)
        side = np.array([b[1]-a[1], a[0]-b[0]])
        return [tuple(np.array(a)*(1-t)+np.array(b)*t+side*sway*sin(pi*t)*(sin(5*t+phase[0])+.5*sin(11*t+phase[1])))
                for t in np.linspace(0, 1, n)]
    for a, b, s, k in [((.05, .93), (.30, .50), .12, 3), ((.30, .50), (.17, .02), .10, 4), ((.78, .50), (.93, .97), .13, 5),
                       ((.78, .50), (.70, .02), .13, 6), ((.05, .24), (.28, .27), .12, 7), ((.62, .86), (.98, .72), .10, 8)]:
        road(lane(a, b, s, k), 5, ("c9ba94", .8))
    road(lane((-.0, .515), (1., .49), .03, 9), 8, ("b06a45", .75))
    y0, x0 = np.mgrid[0:h, 0:w]
    for k in range(46):
        a, b = rng.uniform(.30, .44), rng.uniform(.36, .66)
        px, py = int(m+a*iw), int(m+34+b*ih)
        page[py:py+4, px:px+rng.integers(3, 7)] *= .42

    def notes(d):
        pen = font(HAND, 27)
        d.text((m+.07*iw, m+34+.62*ih), "gauge 2", 215, pen)
        d.ellipse((m+.44*iw, m+34+.335*ih, m+.60*iw, m+34+.425*ih), outline=205, width=2)
        d.text((m+.61*iw, m+34+.30*ih), "over '64", 215, pen)
        d.text((m+.61*iw, m+34+.335*ih), "again '86", 200, pen)
    page = ink(page, notes, "5e2a20", .8, 17, .5, .25)
    grey = page.mean(2, keepdims=True)
    page = (grey*.30+page*.70)*np.array([1., .985, .93])
    # Three folds, and the drip that came off the lantern conduit.
    drip = np.exp(-((x0-.71*w-7*np.sin(y0/90.))/9.)**2)*smooth(0, 60, y0)*smooth(.62*h, .3*h, y0)
    page *= 1-.24*drip[..., None]*np.array([.6, .9, 1.2])
    return rubbed(page, .13, 63), .74


def typed_page(seed, ruled):
    x, y, w, h = CELLS["page_a"]
    page = paper(w, h, "c3b48e" if ruled else "cdc09c", seed, .58, 2)
    rng = np.random.default_rng(seed)

    def text(d):
        f = font(TYPE, 10)
        d.text((30, 26), "BELLWETHER COUNTY ROADS" if ruled else "STATION 2   NIGHT LOG", 235, font(TYPE, 13))
        top = 58
        while top < h-40:
            if ruled:
                d.line((28, top+13, w-28, top+13), 110, 1)
            if rng.random() > .16:
                line, length = "", int(rng.integers(18, 49))
                while len(line) < length:
                    line += "".join(rng.choice(list("aeiorstnlcdmhu"), int(rng.integers(2, 9))))+" "
                d.text((30+(8 if ruled else 0), top), line[:50], int(rng.integers(150, 230)), f)
            top += 15
    page = ink(page, text, "24211f", .8, seed, .55, .45)
    if ruled:
        page = ink(page, lambda d: [d.line((c, 50, c, h-34), 150, 1) for c in (92, 226, 292)], "3b4458", .6, seed+1)
    return rubbed(page, .2, seed+2), .86


def sign():
    """Enamelled door plate. The white has gone the colour of tea."""
    x, y, w, h = CELLS["sign"]
    base = np.ones((h, w, 3))*rgb("3f443c")
    base *= (1+.35*(noise(w, h, 120, 81)-.5))[..., None]

    def words(d):
        f = font(BOLD, 70)
        text = "COMMUNICATIONS  •  2"
        box = d.textbbox((0, 0), text, f)
        d.text(((w-box[2]-box[0])/2, (h-box[3]-box[1])/2), text, 255, f)
        d.rounded_rectangle((9, 9, w-10, h-10), 9, outline=235, width=3)
    mask = Image.new("L", (w, h), 0)
    words(ImageDraw.Draw(mask))
    m = nd.gaussian_filter(np.asarray(mask, float)/255, .6)
    m *= 1-.50*smooth(.60, .80, noise(w, h, 26, 83, 4))
    page = base*(1-m[..., None])+rgb("8d8467")*m[..., None]
    page = chipped(page, 85, .8)
    return rubbed(page, .22, 87, "6d6450"), .44


def chipped(page, seed, amount=1., rust="36281d"):
    """Enamel off the rim, and rust that ran from under it."""
    h, w = page.shape[:2]
    edge = border(w, h)
    loss = smooth(.74, .80, noise(w, h, 22, seed, 5)+.27*np.exp(-edge/(.022*w))*amount)
    halo = nd.gaussian_filter(loss, 3)
    page = page*(1-.45*halo[..., None]*np.array([.6, .9, 1.1]))
    page = page*(1-loss[..., None])+rgb(rust)*(.7+.6*noise(w, h, 9, seed+1, 3))[..., None]*loss[..., None]
    run = nd.uniform_filter1d(loss, 40, axis=0, origin=-18)
    return np.clip(page*(1-.30*run[..., None]*np.array([.5, .8, 1.])), 0, 1)


def county_plate():
    x, y, w, h = CELLS["plate"]
    base = np.ones((h, w, 3))*rgb("4a4a3a")*(1+.3*(noise(w, h, 90, 91)-.5))[..., None]
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle((8, 8, w-9, h-9), 8, outline=215, width=3)
    d.line((20, 98, w-20, 98), 200, 3)
    for text, size, at in (("BELLWETHER", 60, 22), ("COUNTY  ROADS", 40, 108)):
        f = font(BOLD, size)
        box = d.textbbox((0, 0), text, f)
        d.text(((w-box[2])/2, at-box[1]*.6), text, 235, f)
    m = nd.gaussian_filter(np.asarray(mask, float)/255, .7)
    m *= 1-.76*smooth(.42, .68, noise(w, h, 40, 93, 4))
    page = base*(1-m[..., None])+rgb("6f6951")*m[..., None]
    return rubbed(chipped(page, 95, 1.1), .32, 97, "5d543f"), .52


def tag():
    x, y, w, h = CELLS["tag"]
    page = paper(w, h, "8d8163", 101, .7, 1)

    def words(d):
        f = font(BOLD, 34)
        box = d.textbbox((0, 0), "LOCK  •  CHECK", f)
        d.text(((w-box[2])/2, (h-box[3]-box[1])/2), "LOCK  •  CHECK", 240, f)
        d.rectangle((5, 5, w-6, h-6), outline=170, width=2)
    return rubbed(ink(page, words, "2d1712", .82, 103, .6, .5), .3, 105, "5c503a"), .6


def stamped(key, word, seed):
    x, y, w, h = CELLS[key]
    page = np.ones((h, w, 3))*rgb("8a887c")*(1+.3*(noise(w, h, 40, seed)-.5))[..., None]

    def words(d):
        size = int(h*.42)
        f = font(BOLD, size)
        box = d.textbbox((0, 0), word, f)
        d.text(((w-box[2])/2, (h-box[3]-box[1])/2), word, 235, f)
        d.rounded_rectangle((4, 4, w-5, h-5), 6, outline=200, width=2)
    return rubbed(ink(page, words, "1d1c18", .85, seed+1, .6, .3), .25, seed+2, "4a4336"), .36


def spine(i):
    """Lever-arch label: a printed rule, a typed line and whatever the clerk wrote over it."""
    x, y, w, h = CELLS[f"spine_{i}"]
    tint = ["b9a67a", "ad9a70", "bfae84", "a3916b", "b3a27c", "ac9b74", "b8a880", "9e8d68"][i]
    page = paper(w, h, tint, 120+7*i, .85, 1)
    rows = [("ROADS", "CULVERTS", "1994-96"), ("PAYROLL", "NIGHT", "1996"), ("GAUGES", "R. BELL", "1961-79"),
            ("PLANT", "KEYS", "1992"), ("BRIDGES", "INSPECT.", "1987-95"), ("PERMITS", "OVERSIZE", "1995"),
            ("CLAIMS", "WATER", "1986"), ("RADIO", "LICENCES", "1990-97")][i]

    def ruled(d):
        d.rectangle((7, 7, w-8, h-8), outline=170, width=2)
        d.rectangle((7, 7, w-8, 44), fill=205)
        for k in range(5): d.line((15, 86+36*k, w-16, 86+36*k), 105, 1)
        d.line((15, h-48, w-16, h-48), 160, 2)
    page = ink(page, ruled, "2a2723", .72, 121+i, .6, .5)

    def words(d):
        f = font(TYPE, 19)
        for k, word in enumerate(rows):
            box = d.textbbox((0, 0), word, f)
            d.text(((w-box[2])/2, [62, 98, h-39][k]), word, 235, f)
        pen = font(HAND, 30)
        note = ["to Aug.", "see box 4", "", "do not lend", "", "w/ photos", "OPEN", ""][i]
        d.text((15, 160+9*(i % 3)), note, 220, pen)
    page = ink(page, words, "23201d", .8, 131+i, .6, .5)
    return rubbed(page, .34, 141+i, "6d5f45"), .72


def card(i):
    """Drawer cards. The typing has faded to a shadow."""
    x, y, w, h = CELLS[f"card_{i}"]
    page = paper(w, h, ["8d8672", "958e79", "857f6b", "918a75"][i], 160+5*i, .5, 0)
    word = ["A - F", "G - M", "N - R", "S - Z"][i]
    page = ink(page, lambda d: d.text((w*.5-34, h*.5-13), word, 220, font(TYPE, 22)), "3a3227", .34, 161+i, .9, .8)
    return rubbed(page, .16, 171+i, "655d4b"), .55


def carton_label(i):
    x, y, w, h = CELLS[f"label_{i}"]
    page = paper(w, h, ["c9bb99", "bfb18f", "ccbf9d", "c2b38c"][i], 180+3*i, .7, 1)

    def words(d):
        d.rectangle((5, 5, w-6, h-6), outline=190, width=2)
        d.text((12, 9), "BELLWETHER CO.", 190, font(SANS, 12))
        for k in range(2): d.line((12, 50+20*k, w-13, 50+20*k), 120, 1)
        d.text((14, 26), ["STUBS", "TIMESHEETS", "RECEIPTS", "FLOOD CLAIMS"][i], 235, font(TYPE, 17))
        d.text((16, 48), ["'93 - '94", "Jan-Jun", "1995", "hold - R.H."][i], 220, font(HAND, 26))
    return rubbed(ink(page, words, "26221f", .8, 181+i, .5, .4), .25, 191+i, "6f6147"), .8


def folder_tab(i):
    x, y, w, h = CELLS[f"tab_{i}"]
    page = paper(w, h, ["a5905f", "9c8a60", "a9966a", "97855a"][i], 200+3*i, .5, 0)
    word = ["Culvert 14", "Hwy 9 slide", "Overtime", "Gravel"][i]
    page = ink(page, lambda d: d.text((14, 7), word, 225, font(HAND, 30)), "2b2a33", .75, 201+i, .5, .3)
    return rubbed(page, .25, 211+i, "6d5e40"), .8


def gauge():
    """Dial of the extinguisher, needle a hair short of green."""
    x, y, w, h = CELLS["gauge"]
    k = 4
    big = Image.new("RGB", (w*k, h*k), "#b7ad90")
    d = ImageDraw.Draw(big)
    c, r = w*k/2, w*k*.40
    ring = (c-r, c-r, c+r, c+r)
    for a, b, tint in ((150, 243, "#6d3326"), (243, 300, "#3f5a3a"), (300, 390, "#6d3326")):
        d.arc(ring, a, b, tint, 15*k)
    for a in range(150, 391, 15):
        s, t = cos(a*pi/180), sin(a*pi/180)
        d.line((c+s*r*.72, c+t*r*.72, c+s*r*.82, c+t*r*.82), "#24221d", 2*k if a % 30 else 3*k)
    for word, a, b, size in (("PSI", c, c*1.38, 15), ("DRY CHEMICAL", c, c*1.60, 9)):
        d.text((a, b), word, "#2a2721", font(SANS, size*k), anchor="mm")
    a = 236*pi/180
    d.line((c-cos(a)*r*.22, c-sin(a)*r*.22, c+cos(a)*r*.84, c+sin(a)*r*.84), "#1b1916", 3*k)
    d.ellipse((c-6*k, c-6*k, c+6*k, c+6*k), "#1b1916")
    page = np.asarray(big.resize((w, h), Image.LANCZOS), float)/255
    page = page*(1-.35*smooth(.42, .5, np.hypot(*(np.mgrid[0:h, 0:w]-w/2))/w))[..., None]
    return rubbed(page*(1+.2*(noise(w, h, 50, 263)-.5))[..., None], .25, 265, "6e6249"), .34


def handled(key, source, seed, tint, under, colour=.62, wear=1., part=None):
    """A sign of the station's own, wiped, sunned and picked at down to what it was printed on."""
    x, y, w, h = CELLS[key]
    sign = Image.open(ROOT/"game/world/finishes"/source).convert("RGB")
    if part: sign = sign.crop(part)
    page = np.asarray(sign.resize((w, h), Image.LANCZOS), float)/255
    grey = page.mean(2, keepdims=True)
    page = np.clip(grey+(page-grey)*colour, 0, 1)*rgb(tint)
    page = page*(1+.5*(noise(w, h, 90, seed)-.5))[..., None]
    rng = np.random.default_rng(seed+1)
    edge = border(w, h)+13*(noise(w, h, 40, seed+2)-.5)
    page *= (1-.45*np.exp(-np.clip(edge, 0, None)/7))[..., None]
    scratch = nd.gaussian_filter(rng.standard_normal((h, w)), (5, .55))
    bare = smooth(2.3, 3.4, scratch/scratch.std())*.7+smooth(.80, .90, noise(w, h, 34, seed+3, 3))*.75
    bare = np.maximum(bare, smooth(2.5, -1.5, edge-9*smooth(.6, .9, noise(w, h, 70, seed+4))))*wear
    page = page*(1-bare[..., None])+rgb(under)*bare[..., None]
    return rubbed(page, .3*wear, seed+5, "75684c"), .46


def check():
    """Inspection tag, punched once a month until somebody stopped."""
    x, y, w, h = CELLS["check"]
    page = paper(w, h, "a4966f", 267, .7, 1, 1)

    def form(d):
        d.ellipse((w/2-9, 10, w/2+9, 28), outline=230, width=3)
        d.text((w/2, 44), "INSPECTION", 220, font(BOLD, 21), anchor="mm")
        d.text((w/2, 62), "do not remove", 170, font(SANS, 11), anchor="mm")
        for k in range(4): d.text((18+33*k, 74), str(94+k), 190, font(SANS, 11))
        for k in range(5): d.line((12+28*k, 88, 12+28*k, 256), 170, 1)
        for k in range(13): d.line((12, 88+14*k, 124, 88+14*k), 170, 1)
    page = ink(page, form, "33302b", .7, 268, .45, .4)
    rng = np.random.default_rng(269)

    def marks(d):
        for k in range(48):
            if k > 33 or rng.random() < .12: continue
            a, b = 16+28*(k//12)+rng.uniform(0, 3), 90+14*(k % 12)+rng.uniform(-1, 1)
            pen = [(a+rng.uniform(0, 19), b+rng.uniform(0, 10)) for _ in range(4)]
            d.line(pen, 215, 1)
    return rubbed(ink(page, marks, "2a2c40", .8, 270, .4, .2), .3, 271, "6d5f43"), .82


def board(key, seed, wet):
    """White-lined carton board gone grey: flutes, long fibres, handling, and a flood line."""
    x, y, w, h = CELLS[key]
    rng = np.random.default_rng(seed)
    page = np.ones((h, w, 3))*rgb("d0bda0")
    flute = .5+.5*np.cos(np.arange(w)*2*pi/14.3)
    page *= (1-.030*flute)[None, :, None]
    fibre = nd.gaussian_filter(rng.standard_normal((h, w)), (.6, 3.4))
    page *= (1+.040*fibre/fibre.std())[..., None]
    page *= (1+.32*(noise(w, h, 260, seed+1, 5)-.5))[..., None]
    fleck = nd.gaussian_filter(rng.standard_normal((h, w)), (.7, 1.6))
    page *= 1-.30*smooth(2.6, 3.6, fleck/fleck.std())[..., None]
    yy, xx = np.mgrid[0:h, 0:w]
    if wet:
        line = h*(.80+.16*(noise(w, 1, 320, seed+2)[0]-.5))+10*(noise(w, h, 40, seed+3)-.5)
        d = yy-line
        page *= 1-(smooth(-2, 14, d)*.27+.24*np.exp(-(d/2.6)**2))[..., None]*np.array([.75, .95, 1.1])
        mould = smooth(.72, .90, noise(w, h, 15, seed+4, 4))*smooth(-10, 90, d)
        page *= 1-.55*mould[..., None]
    crack = nd.gaussian_filter(rng.standard_normal((h, w)), (14, .9))
    page *= 1-.17*smooth(2.4, 3.4, crack/crack.std())[..., None]
    rub = smooth(.60, .82, noise(w, h, 46, seed+6, 4))
    page = page*(1-.35*rub[..., None])+rgb("bfae90")*.35*rub[..., None]
    return rubbed(page, .26, seed+7, "5f4f38"), .9


def tape():
    x, y, w, h = CELLS["tape"]
    page = np.ones((h, w, 3))*rgb("7b6747")*(1+.3*(noise(w, h, 70, 231)-.5))[..., None]
    rng = np.random.default_rng(233)
    wrinkle = nd.gaussian_filter(rng.standard_normal((h, w)), (6, 1.1))
    page *= 1-.22*smooth(1.2, 2.6, wrinkle/wrinkle.std())[..., None]
    page *= (.82+.18*smooth(0, 7, np.minimum(np.arange(h), np.arange(h)[::-1])))[:, None, None]
    return rubbed(page, .3, 235, "6a5636"), .38


def leaves():
    """Edges of a paper block, seen side on. Rows are sheets."""
    x, y, w, h = CELLS["leaves"]
    rng = np.random.default_rng(241)
    page = np.ones((h, w, 3))*rgb("a89f8d")
    # Single sheets are too thin to see. What shows is where a quire ends.
    drift = nd.gaussian_filter1d(rng.standard_normal((h, w)), 26, axis=1)
    quire = nd.gaussian_filter1d(rng.standard_normal(h), 5)
    gap = np.zeros(h)
    gap[rng.integers(0, h, 16)] = rng.uniform(.25, 1., 16)
    gap = nd.gaussian_filter1d(gap, .7)*1.5
    page *= (1+.045*drift/drift.std()+.05*(quire/quire.std())[:, None]-.34*np.clip(gap, 0, 1)[:, None])[..., None]
    page *= (1+.32*(noise(w, h, 110, 243)-.5))[..., None]
    # Edges of a block are never quite straight.
    sway = nd.gaussian_filter1d(rng.standard_normal(w), 60)
    rows = np.arange(h)[:, None]+2.6*sway/sway.std()
    page = np.dstack([nd.map_coordinates(page[..., k], [rows, np.broadcast_to(np.arange(w), (h, w))], order=1, mode="nearest") for k in range(3)])
    return rubbed(np.clip(page, 0, 1), .22, 245, "5d5440"), .92


def build():
    sheet = np.ones((SIZE, SIZE, 4))*np.array([.40, .35, .26, .85])
    pieces = {"order": order(), "map": quadrangle(), "page_a": typed_page(51, True), "page_b": typed_page(57, False),
              "sign": sign(), "plate": county_plate(), "tag": tag(), "badge": stamped("badge", "SHAW", 111),
              "maker": stamped("maker", "NO. 2", 115), "tape": tape(), "kraft": board("kraft", 221, True),
              "lid": board("lid", 227, False), "leaves": leaves(), "gauge": gauge(), "check": check(),
              "powder": handled("powder", "abc.png", 273, "c9c0a6", "55483a")}
    x, y, w, h = CELLS["sheet"]
    pieces["sheet"] = rubbed(paper(w, h, "c2b38c", 251, .55, 2), .22, 253), .88
    x, y, w, h = CELLS["folder"]
    pieces["folder"] = rubbed(paper(w, h, "91866c", 257, .4, 1, 1), .26, 259, "665a42"), .84
    for i in range(8): pieces[f"spine_{i}"] = spine(i)
    for i in range(3):
        pieces[f"badge_{i}"] = handled(f"badge_{i}", "payroll_badges.png", 281+7*i, "b8ab8b", ("6d5a37", "5f4b35", "7a6f58")[i], .55, .55, (12, 128*i+3, 884, 128*i+125))
    for i in range(4):
        pieces[f"card_{i}"] = card(i)
        pieces[f"label_{i}"] = carton_label(i)
        pieces[f"tab_{i}"] = folder_tab(i)
    for key, (page, rough) in pieces.items():
        x, y, w, h = CELLS[key]
        tone = np.clip(page, 0, 1)
        grime = noise(w, h, 60, 300+len(key)+x, 4)
        # Bleed three pixels outwards so that smaller mip levels stay clean.
        cell = np.dstack([tone, np.clip(rough+.22*(grime-.5), .2, 1.)])
        pad = np.pad(cell, ((3, 3), (3, 3), (0, 0)), mode="edge")
        y0, x0 = max(0, y-3), max(0, x-3)
        y1, x1 = min(SIZE, y+h+3), min(SIZE, x+w+3)
        sheet[y0:y1, x0:x1] = pad[y0-y+3:y1-y+3, x0-x+3:x1-x+3]
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype("uint8"), "RGBA").save(OUT, optimize=True)
    print(OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    build()
