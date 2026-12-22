"""Everything printed, typed or written that stands along the walls of the
dispatch room, aged on one sheet.

Run with numpy, scipy and Pillow: python3 tools/station/room_papers.py
Writes game/world/finishes/room_set.png, 2048 square. Colour is what the eye
sees, alpha is roughness. room_set.py lays its papers out over the same CELLS,
given in pixels as left, top, width, height. The words are the station's own:
they were on the drawers, cartons and notices before and have to stay legible.
"""
from math import pi, sin, cos
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).parent))
import hall_papers as shop
from hall_papers import (BOLD, HAND, SANS, TYPE, border, chipped, font, ink, leaves, noise, paper, rgb, rubbed, smooth, tape, typed_page)

ROOT = Path(__file__).resolve().parents[2]
LENS = ROOT/"game/world/finishes/troffer.png"
OUT = ROOT/"game/world/finishes/room_set.png"
SIZE = 2048
GAP = 6

WANT = {
    # Pinned, hung and screwed to the walls.
    "storm_card": (380, 495), "notice": (380, 495), "fax": (380, 495), "calendar": (380, 502), "pie": (290, 370),
    "call": (261, 352), "overtime": (261, 352), "burner": (228, 214), "topcopy": (201, 148), "receipt": (135, 273),
    "register": (463, 178), "hold": (183, 83), "exchange": (309, 70),
    "breaker": (367, 104), "panel_card": (328, 69), "supply": (241, 321), "map_title": (811, 69), "district": (988, 131),
    # Board, paper and cloth, for wrapping round a shape.
    "front_0": (463, 323), "front_1": (463, 323), "side": (556, 323), "kraft": (772, 367), "lid": (772, 116), "leaves": (579, 116),
    "folder": (270, 270), "sheet": (222, 288), "page_a": (222, 288), "page_b": (222, 288), "tape": (386, 42), "cork": (386, 386), "cloth": (193, 193),
}
WANT |= {f"card_{i}": (300, 74) for i in range(12)}
WANT |= {f"box_{i}": (290, 60) for i in (12, 13, 14, 15, 19)}
WANT |= {f"feed_{i}": (220, 46) for i in range(3)}
WANT |= {f"spine_{i}": (84, 226) for i in range(7)}
WANT |= {f"tab_{i}": (150, 30) for i in range(12)}
WANT |= {f"asset_{i}": (104, 44) for i in range(4)}


def pack(want):
    """Largest first, each into the tightest space left. Without chance, so a cell keeps its place."""
    out, free = {}, [(0, 0, SIZE, SIZE)]
    for key in sorted(want, key=lambda k: (-max(want[k]), -min(want[k]), k)):
        w, h = want[key][0]+GAP, want[key][1]+GAP
        room = [(min(c-w, d-h), max(c-w, d-h), b, a) for a, b, c, d in free if c >= w and d >= h]
        assert room, f"no space left for {key}"
        _, _, y, x = min(room)
        out[key] = (x+GAP//2, y+GAP//2, *want[key])
        parts = []
        for a, b, c, d in free:
            if x >= a+c or x+w <= a or y >= b+d or y+h <= b:
                parts.append((a, b, c, d)); continue
            if x > a: parts.append((a, b, x-a, d))
            if x+w < a+c: parts.append((x+w, b, a+c-x-w, d))
            if y > b: parts.append((a, b, c, y-b))
            if y+h < b+d: parts.append((a, y+h, c, b+d-y-h))
        inside = lambda p, q: q[0] <= p[0] and q[1] <= p[1] and q[0]+q[2] >= p[0]+p[2] and q[1]+q[3] >= p[1]+p[3]
        parts = sorted(set(parts))
        free = [p for p in parts if not any(p != q and inside(p, q) for q in parts)]
    return out


CELLS = pack(WANT)
shop.CELLS = CELLS

BOXED = {12: ("FLOOD   CARBONS", True), 13: ("ARCHIVE   09", False), 14: ("RETURN   TO   KIT", False), 15: ("WORK   ORDERS", False), 19: ("LOCAL   RADIO", False)}
DRAWERS = [("VEHICLE  LOGS", 0), ("UNIT  CHECKS", 0), ("NIGHT     1997", 0), ("OVERTIME", 0), ("RIVER  STAGE", 0), ("FIRE   REPORTS", 0),
           ("INCIDENTS    ’97", 0), ("ROSTER", 0), ("1959    –    1964", 0), ("RETAIN    /    1965", 1), ("DEAD    FILES", 1), ("1966    –    1972", 0)]
FEED = [("COMMON  FEED", True), ("PULL    /    OFF", True), ("110 V    AC", False)]
CODES, DATES, WORDS = ("M–2", "F / 3", "Q–4"), ("II • 94", "V • 96", "III • 97"), ("PAYROLL", "JUNE 96", "TRAVEL", "OUTGOING")
RED, BLACK, PEN = "6f2419", "24221f", "26304a"


def size(key):
    return CELLS[key][2:]


def middle(d, box, text, f, fill=255):
    a = d.textbbox((0, 0), text, f)
    d.text(((box[0]+box[2]-a[2]-a[0])/2, (box[1]+box[3]-a[3]-a[1])/2), text, fill, f)


def struck(page, at, text, f, tint, seed, strength=.88, wander=1.2, spread=1.):
    """Typewriting: every letter hits a little higher, darker or fainter than the last."""
    h, w = page.shape[:2]
    rng = np.random.default_rng(seed)
    mask = np.zeros((h, w))
    x, y = at
    for letter in text:
        one = Image.new("L", (w, h), 0)
        step = f.getlength(letter)*spread
        if letter != " ":
            ImageDraw.Draw(one).text((x+rng.normal(0, .3), y+rng.normal(0, wander)), letter, 255, f)
            mask = np.maximum(mask, np.asarray(one, float)/255*rng.uniform(.80, 1.))
        x += step
    m = np.clip(1.12*nd.gaussian_filter(mask, .42), 0, 1)
    m *= 1-.24*smooth(.45, .75, noise(w, h, 22, seed+1, 3))
    return page*(1-strength*m[..., None]*(1-rgb(tint)))


def width(text, f, spread=1.):
    return sum(f.getlength(c) for c in text)*spread


def fit(text, name, room, most, spread=1.):
    k = most
    while width(text, font(name, k), spread) > room and k > 8: k -= 1
    return font(name, k)


def stamped(page, box, text, tint, seed, f, lean=0., strength=.80, thick=3):
    """Rubber stamp in its frame, inked on one side more than on the other."""
    h, w = page.shape[:2]
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rectangle(box, outline=255, width=thick)
    middle(d, box, text, f)
    if lean: mask = mask.rotate(lean, Image.BICUBIC, center=((box[0]+box[2])/2, (box[1]+box[3])/2))
    m = nd.gaussian_filter(np.asarray(mask, float)/255, .55)
    m *= 1-.52*smooth(.50, .72, noise(w, h, 40, seed, 5))
    return page*(1-strength*m[..., None]*(1-rgb(tint)))


def scored(w, h, seed, count, fine=.55, lean=.5, long=60):
    """Scratches in celluloid or lacquer, as a mask."""
    rng = np.random.default_rng(seed)
    big = Image.new("L", (w*2, h*2), 0)
    d = ImageDraw.Draw(big)
    for _ in range(count):
        x, y, a, r = rng.uniform(0, w*2), rng.uniform(0, h*2), rng.normal(0, lean), rng.uniform(.15, 1.)*long
        d.line((x-r*cos(a), y-r*sin(a), x+r*cos(a), y+r*sin(a)), int(rng.uniform(70, 255)), 1)
    return nd.gaussian_filter(np.asarray(big.resize((w, h), Image.BOX), float)/255, fine)


def celluloid(page, seed, rough=.24):
    """Window over a card: yellow, milky at the ends, scratched by thirty years of thumbs."""
    h, w = page.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    ends = np.exp(-np.minimum(x, w-1-x)/(.07*w))
    haze = np.clip(.10+.30*ends+.34*(noise(w, h, 90, seed)-.38), 0, .55)
    marks = scored(w, h, seed+1, 70, .5, .5, 46)
    page = page*np.array([.97, .93, .82])
    page = page*(1-haze[..., None])+rgb("8f8365")*haze[..., None]
    page = page*(1-.42*marks[..., None])+rgb("a99d80")*.42*marks[..., None]
    grey = np.exp(-border(w, h)/4.)
    page *= (1-.45*grey)[..., None]
    return page, np.clip(rough+.5*haze+.6*marks+.15*grey, .12, .9)


def drawer(i):
    """Typed drawer card behind its window."""
    w, h = size(f"card_{i}")
    text, red = DRAWERS[i]
    tint = ["c5b68d", "b9ac86", "cabd98", "b3a376", "bfb084", "b0a27c", "c8ba92", "aa9b70", "b5a272", "a99a74", "bda981", "ad9a69"][i]
    page = paper(w, h, tint, 1300+7*i, .55, 2 if i % 3 else 1)
    rng = np.random.default_rng(1390+i)
    if red:
        f = fit(text, BOLD, w-52, 40)
        page = stamped(page, (9, 9, w-10, h-10), text, RED, 1400+i, f, rng.uniform(-.8, .8), .84)
    else:
        spread = 1.06
        f = fit(text, TYPE, w-40, 35, spread)
        x = (w-width(text, f, spread))/2+rng.uniform(-6, 6)
        y = (h-f.size*1.3)/2+rng.uniform(-3, 2)
        page = struck(page, (x, y), text, f, BLACK, 1410+i, .96, 1.0, spread)
        # A second ribbon pass, for those who thought the first too faint.
        if i in (0, 5, 6): page = struck(page, (x+1.3, y+.6), text, f, BLACK, 1420+i, .5, 1.0, spread)
    if i == 4: page = ink(page, lambda d: d.line((14, h-15, w-20, h-13), 200, 2), PEN, .7, 1430, .7, .4)
    if i == 7: page = ink(page, lambda d: d.text((w-88, 32), "new", 210, font(HAND, 30)), PEN, .72, 1431, .5, .3)
    return celluloid(page, 1440+3*i, .22+.03*(i % 3))


def boxed(i):
    """Label on a carton's end. Printed frame, felt pen or stencil."""
    w, h = size(f"box_{i}")
    text, red = BOXED[i]
    page = paper(w, h, ["c4b68f", "b5a67e", "c9bd9b", "bdae87"][i % 4], 1500+5*i, .75, 1)
    f = fit(text, BOLD, w-44, 37)
    page = stamped(page, (6, 6, w-7, h-7), text, RED if red else BLACK, 1510+i, f, 0., .86, 2)
    page = ink(page, lambda d: d.text((13, h-25), ["", "rec’d", "kit rm", ""][i % 4], 190, font(HAND, 17)), PEN, .6, 1520+i, .5, .4)
    return rubbed(page, .24, 1530+i, "6f6147"), .80


def feed(i):
    """Engraved strip on the breaker panel. The letters are cut in and filled, so they outlast the plastic."""
    w, h = size(f"feed_{i}")
    text, red = FEED[i]
    page = np.ones((h, w, 3))*rgb("c4bb9b" if red else "b7b096")*(1+.18*(noise(w, h, 70, 1550+i)-.5))[..., None]
    mask = Image.new("L", (w*3, h*3), 0)
    d = ImageDraw.Draw(mask)
    d.rectangle((13, 13, 3*w-14, 3*h-14), outline=170, width=4)
    middle(d, (0, 0, 3*w, 3*h), text, fit(text, BOLD, 3*w-84, 84))
    cut = np.asarray(mask.resize((w, h), Image.BOX), float)/255
    page = page*(1-.94*cut[..., None]*(1-rgb("701a12" if red else "15120e")))
    page += .10*np.clip(np.roll(cut, (1, 1), (0, 1))-cut, 0, 1)[..., None]
    page *= (1-.4*np.exp(-border(w, h)/3.))[..., None]
    return rubbed(page, .16, 1570+i, "5d543f"), .42


def spine(i):
    """Binder label: the code on top, what it is, and when it was closed."""
    w, h = size(f"spine_{i}")
    page = paper(w, h, ["b9a67a", "ad9a70", "bfae84", "a3916b", "b3a27c", "ac9b74", "b8a880"][i], 1600+7*i, .85, 1)

    def ruled(d):
        d.rectangle((4, 4, w-5, h-5), outline=165, width=2)
        d.line((9, 50, w-10, 50), 230, 3)
        for k in range(4): d.line((10, 92+27*k, w-11, 92+27*k), 105, 1)
        d.line((9, h-40, w-10, h-40), 170, 2)
    page = ink(page, ruled, "4a2a22", .62, 1601+i, .5, .5)

    def printed(d):
        middle(d, (0, 10, w, 46), CODES[i % 3], fit(CODES[i % 3], BOLD, w-14, 36))
        middle(d, (0, h-38, w, h-8), DATES[i % 3], fit(DATES[i % 3], SANS, w-16, 18))
    page = ink(page, printed, BLACK, .86, 1611+i, .5, .4)

    def written(d):
        word = WORDS[i % 4].capitalize() if i % 2 else WORDS[i % 4]
        f = fit(word, HAND, w-9, 34)
        d.text((6, 58), word, 245, f)
        note = ["to Aug.", "", "w/ stubs", "", "copy", "do not\nlend", ""][i]
        d.multiline_text((9, 98), note, 205, font(HAND, 24), spacing=0)
    page = ink(page, written, PEN if i % 3 else "2b2622", .86, 1621+i, .5, .2)
    return rubbed(page, .30, 1631+i, "6d5f45"), .72


def tab(i):
    """Folder tabs of the open drawer: what the drawers' own cards say, by hand or typed."""
    w, h = size(f"tab_{i}")
    page = paper(w, h, ["b39c67", "a8966c", "bba975", "a08c5d"][i % 4], 1700+3*i, .4, 0)
    text = " ".join(DRAWERS[i][0].split())
    if i % 3 == 1:
        page = struck(page, (8, 5), text, fit(text, TYPE, w-16, 16), BLACK, 1710+i, .85, .5)
    else:
        page = ink(page, lambda d: d.text((8, 1), text.capitalize() if text.isupper() and i % 2 else text, 235, fit(text, HAND, w-16, 24)), PEN if i % 2 else "2b2620", .82, 1711+i, .45, .2)
    return rubbed(page, .22, 1720+i, "6d5e40"), .80


def asset(i):
    """Aluminium property tag of the county, riveted or glued on in the sixties."""
    w, h = size(f"asset_{i}")
    page = np.ones((h, w, 3))*rgb("7d7b70")*(1+.35*(noise(w, h, 40, 1750+i)-.5))[..., None]

    def words(d):
        d.rounded_rectangle((3, 3, w-4, h-4), 5, outline=220, width=1)
        middle(d, (0, 4, w, 17), "BELLWETHER CO.", font(SANS, 10))
        middle(d, (0, 15, w, h-3), ("0417", "0418", "1163", "0092")[i], font(BOLD, 25))
    return rubbed(ink(page, words, "1d1c18", .80, 1760+i, .5, .3), .3, 1770+i, "4a4336"), .40


def notice(key, seed, tint, colour=.62, rough=.82, creases=2, browned=.55, stains=2, part=None, source=None, dust=.16):
    """One of the station's sheets as it hangs there now: sunned, handled, damp at the foot."""
    w, h = size(key)
    sign = Image.open(ROOT/"game/world/finishes"/(source or f"{key}.png")).convert("RGB")
    if part: sign = sign.crop(part)
    a = np.asarray(sign.resize((w, h), Image.LANCZOS), float)/255
    # Take the stock of the picture out and leave its ink.
    white = np.maximum(np.percentile(a.reshape(-1, 3), 88, axis=0), .35)
    a = np.clip(a/white, 0, 1.1)
    grey = a.mean(2, keepdims=True)
    a = np.clip(grey+(a-grey)*colour, .02, 1.02)
    page = paper(w, h, tint, seed, browned, stains, creases)
    faded = .10*noise(w, h, 120, seed+31)[..., None]
    page = page*(a*(1-faded)+faded)
    return rubbed(page, dust, seed+33, "75684c"), rough


def printed(key, seed, tint, creases=1, browned=.5, stains=1, colour=.6, rough=.8):
    """A cell of the old print sheet of the room, on paper that has been about."""
    index = {"call": 8, "overtime": 9, "pie": 10, "burner": 11, "topcopy": 15, "receipt": 14, "register": 13, "hold": 3, "exchange": 12}[key]
    aspect = [1, 1, 1, 2, .25, .25, .25, .25, 1, 1, 1, 1, 4, 2, .5, 1][index]
    a, b = 512*index % 2048, 512*(index//4)
    fx, fy = min(1., aspect), min(1., 1./aspect)
    inset = 14
    w, h = 496*fx/2-inset*fx, 496*fy/2-inset*fy
    box = (a+256-w, b+256-h, a+256+w, b+256+h)
    return notice(key, seed, tint, colour, rough, creases, browned, stains, tuple(round(v) for v in box), "paperwork.png")


def carton(key, seed, wet):
    """Carton board seen from across a room: flutes under a matt skin, scuffs, and how high the water stood.
    The long fibres of hall_papers.board() are left out, because from there they read as the grain of timber."""
    w, h = size(key)
    rng = np.random.default_rng(seed)
    page = np.ones((h, w, 3))*rgb("d0bc9b")
    page *= (1-.034*(.5+.5*np.cos(np.arange(w)*2*pi/10.7+.5*noise(w, 1, 90, seed+9)[0])))[None, :, None]
    for blur, deep in ((.7, .020), (2.1, .020), (7., .016)):
        pulp = nd.gaussian_filter(rng.standard_normal((h, w)), blur)
        page *= (1+deep*pulp/pulp.std())[..., None]
    page *= (1+.30*(noise(w, h, 260, seed+1, 5)-.5))[..., None]*(1+(noise(w, h, 180, seed+12)[..., None]-.5)*np.array([.02, .07, .14]))
    fleck = nd.gaussian_filter(rng.standard_normal((h, w)), (.7, 1.1))
    page *= 1-.30*smooth(2.7, 3.6, fleck/fleck.std())[..., None]
    y, x = np.mgrid[0:h, 0:w]
    if wet:
        line = h*(.80+.16*(noise(w, 1, 320, seed+2)[0]-.5))+10*(noise(w, h, 40, seed+3)-.5)
        d = y-line
        page *= 1-(smooth(-2, 14, d)*.27+.24*np.exp(-(d/2.6)**2)+.07*np.exp(-((d+17)/2.)**2))[..., None]*np.array([.75, .95, 1.1])
        page *= 1-.55*(smooth(.72, .90, noise(w, h, 15, seed+4, 4))*smooth(-10, 90, d))[..., None]
    # Where the skin has been rubbed it is paler and torn, where hands have been it is grey.
    rub = smooth(.62, .84, noise(w, h, 46, seed+6, 4)+.16*np.exp(-border(w, h)/9.))
    page = page*(1-.42*rub[..., None])+rgb("c6b596")*.42*rub[..., None]
    grey = smooth(.45, .85, noise(w, h, 150, seed+7))*.24
    page = page*(1-grey[..., None])+rgb("5f4f38")*grey[..., None]
    page *= 1-.20*scored(w, h, seed+8, int(w*h/7000), .8, .9, 34)[..., None]
    return np.clip(page, 0, 1), .9


def carton_end(key, second):
    """End of a county record carton: its printed form, a hand hole's worth of dirt, a bar code."""
    w, h = size(key)
    page, rough = carton(key, 1800+9*second, True)
    page = page*np.array([1.0, .97, .92])

    def form(d):
        a, b, c, e = w*.16, h*.38, w*.84, h*.76
        d.rectangle((a, b, c, e), outline=230, width=2)
        middle(d, (a, b, c, b+28), "BELLWETHER    COUNTY", font(SANS, 19))
        for y in (b+30, b+65, e-27): d.line((a, y, c, y), 220, 2)
        d.text((a+8, b+34), "UNIT", 225, font(SANS, 15))
        d.text((a+8, e-23), "OPENED BY", 225, font(SANS, 15))
        d.text((c-78, e-23), "P.O.   02", 225, font(SANS, 15))
        d.text((w*.10, h*.845), "KEEP  DRY", 225, font(SANS, 20))
        for x in (w*.055, w*.32): d.polygon([(x, h*.845+19), (x+7, h*.845+5), (x+14, h*.845+19)], fill=225)
    page = ink(page, form, "2b2620", .80, 1810+second, .6, .45)
    if second:
        page = stamped(page, (w*.27, h*.265, w*.75, h*.355), "EXCHANGE   •   HOLD", RED, 1820, font(BOLD, 24), -1.6, .82, 3)

    def pen(d):
        d.text((w*.30, h*.385+27), ["West Bench", "Exch., 2 of 3"][second], 235, font(HAND, 34))
        d.text((w*.37, h*.655), ["J.", "K. 8-14"][second], 225, font(HAND, 28))
    page = ink(page, pen, "20232e", .84, 1830+second, .6, .25)
    page = coded(page, (round(w*.70), round(h*.83), 108, 46), ("B–64  /  08", "BT–99  /  02")[second], 1840+second)
    return rubbed(page, .18, 1850+second, "5f4f38"), rough


def coded(page, box, text, seed):
    """Gummed bar code label."""
    x, y, w, h = box
    slip = paper(w, h, "c3b48f", seed, .5, 0)
    rng = np.random.default_rng(seed)

    def bars(d):
        k = 8
        while k < w-12:
            t = int(rng.choice([1, 1, 2, 3]))
            d.rectangle((k, 5, k+t-1, h-17), fill=235)
            k += t+int(rng.integers(1, 4))
        middle(d, (0, h-16, w, h-3), text, font(SANS, 11))
    page[y:y+h, x:x+w] = ink(slip, bars, BLACK, .84, seed+1, .35, .3)
    return page


def carton_side():
    w, h = size("side")
    page, rough = carton("side", 1870, True)

    def words(d):
        a, c = w*.52, w*.90
        for y in (.49, .71): d.line((a, h*y, c, h*y), 225, 4)
        middle(d, (a, h*.50, c, h*.605), "COUNTY", font(BOLD, 40))
        middle(d, (a, h*.60, c, h*.70), "RECORDS", font(BOLD, 40))
        middle(d, (a, h*.725, c, h*.79), "KEEP    LEVEL", font(SANS, 17))
    page = ink(page, words, "43301f", .74, 1871, .8, .55)
    strip = slice(round(w*.36), round(w*.46))
    old = shop.noise(w, h, 40, 1873)
    page[:, strip] = page[:, strip]*.45+rgb("84704c")*(.55*(.8+.4*old[:, strip]))[..., None]
    page = coded(page, (round(w*.08), round(h*.25), 112, 46), "67   •   A 16", 1874)
    return rubbed(page, .2, 1875, "5f4f38"), rough


def typed(seed, ruled):
    """A page of the log, typed at twice the size and seen from further away."""
    w, h = size("page_a")
    shop.CELLS = {**CELLS, "page_a": (0, 0, 2*w, 2*h)}
    page, rough = typed_page(seed, ruled)
    shop.CELLS = CELLS
    return page.reshape(h, 2, w, 2, 3).mean((1, 3)), rough


def cork():
    """Pressed cork after thirty years of pins: granules, dark gaps, and holes. The sheet closes on itself all round."""
    w, h = size("cork")
    rng = np.random.default_rng(1900)
    seeds = rng.uniform(0, [w, h], (int(w*h/30), 2))
    y, x = np.mgrid[0:h, 0:w]
    at = np.column_stack([(x.ravel()+4.8*(noise(w, h, 9, 1901).ravel()-.5)) % w, (y.ravel()+4.8*(noise(w, h, 9, 1902).ravel()-.5)) % h])
    far, near = cKDTree(seeds, boxsize=[w, h]).query(at, k=2)
    own = near[:, 0].reshape(h, w)
    gap = (far[:, 1]-far[:, 0]).reshape(h, w)
    tone = rng.normal(0, 1, len(seeds))[own]
    warm = rng.uniform(0, 1, len(seeds))[own]
    page = rgb("8a6440")*(1+.17*np.clip(tone, -2, 2))[..., None]*(1+(warm[..., None]-.5)*np.array([.10, .0, -.14]))
    dark = (rng.uniform(0, 1, len(seeds)) < .09)[own]
    page = np.where(dark[..., None], page*.45, page)
    page *= (1-.42*np.exp(-gap/.9))[..., None]
    page *= (1+.18*(noise(w, h, 60, 1903)-.5))[..., None]
    for _ in range(260):
        a, b, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(.6, 1.15)
        d = np.hypot((x-a+w/2) % w-w/2, (y-b+h/2) % h-h/2)
        page *= (1-.80*np.clip(1.4-d/r, 0, 1))[..., None]
        page *= (1+.18*np.exp(-((d-2.1)/.8)**2))[..., None]
    dust = .15*smooth(.42, .8, noise(w, h, 50, 1906))[..., None]
    return np.clip(page*(1-dust)+rgb("6d5a42")*.62*dust, 0, 1), .95


def cloth():
    """Bookbinder's cloth, a shade below white: the model gives it a colour."""
    w, h = size("cloth")
    rng = np.random.default_rng(1920)
    y, x = np.mgrid[0:h, 0:w]
    weave = .5+.25*np.cos(x*pi/1.5+.6*np.sin(y*.11))+.25*np.cos(y*pi/1.5+.5*np.sin(x*.13))
    slub = nd.gaussian_filter(rng.standard_normal((h, w)), (.5, 5))+nd.gaussian_filter(rng.standard_normal((h, w)), (5, .5))
    page = np.ones((h, w, 3))*(.74+.16*weave+.05*slub/slub.std())[..., None]
    page *= (1+.40*(noise(w, h, 70, 1921)-.5))[..., None]
    grime = smooth(.62, .85, noise(w, h, 40, 1922, 5))
    return np.clip(page*(1-.45*grime[..., None]), 0, 1), np.clip(.70+.18*grime+.08*(1-weave), .3, 1)


def enamelled(key, seed, tint, under, rough=.42, colour=.75, wear=.75, keep=.5):
    """Metal sign of the station: enamel dulled by smoke, chipped at its rim and screws."""
    w, h = size(key)
    sign = Image.open(ROOT/"game/world/finishes"/f"{key}.png").convert("RGB")
    a = np.asarray(sign.resize((w, h), Image.LANCZOS), float)/255
    grey = a.mean(2, keepdims=True)
    page = np.clip(grey+(a-grey)*colour, 0, 1)*rgb(tint)*(1+.4*(noise(w, h, 100, seed)-.5))[..., None]
    # What has to be read in a hurry has kept its enamel; the rim has not.
    page += (chipped(page, seed+2, wear, under)-page)*(1-keep*smooth(3, 15, border(w, h)))[..., None]
    marks = scored(w, h, seed+4, int(w*h/2600), .5, .4, 40)
    page = page*(1-.30*marks[..., None])+rgb("8f8770")*.30*marks[..., None]
    page = rubbed(page, .24, seed+5, "6d6450")
    return page, np.clip(rough+.30*(noise(w, h, 60, seed+6)-.4)+.3*marks, .2, .9)


def lens():
    """Acrylic of a lit ceiling fixture as it looks from below: three tubes blurred by the prisms,
    a fourth that is dead, thirty years of yellowing over each, and the flies."""
    w, h = 1024, 448
    x, y = np.meshgrid((np.arange(w)+.5)/w*1.158-.579, (np.arange(h)+.5)/h*.505-.2525)
    rng = np.random.default_rng(1941)
    end = np.minimum(x+.540, .540-x)
    light, heat = np.full((h, w), .115), np.zeros((h, w))
    # The tube nearest the ballast goes first. The third is on its way: dark from both ends.
    for z, gain, black in ((-.1905, .035, .03), (-.0635, .92, .05), (.0635, .60, .21), (.1905, .86, .08)):
        across = 1/(1+((y-z)/.047)**2)**1.6
        near = across*smooth(-.02, black, end)
        light += gain*near
        heat += across*(.4 if gain < .1 else 1.)
    wave = noise(w, h, 260, 1943)
    light *= .90+.20*wave
    # Cathodes of the dying tube still glow at one end.
    ember = np.exp(-((x+.515)/.022)**2-((y-.0635)/.022)**2)*.20
    prism = np.maximum(np.abs(np.mod(x/.0048, 1)-.5), np.abs(np.mod(y/.0048, 1)-.5))*2
    light *= 1+.13*(prism-.67)
    # Dust has settled where the sheet sags, and a leak once stood on it.
    deep = np.clip(1-(x/.575)**2, 0, 1)*np.clip(1-(y/.255)**2, 0, 1)
    dust = smooth(.30, .85, noise(w, h, 120, 1945)*.6+.55*deep)
    light *= 1-.20*dust
    ring = np.hypot((x-.31)/.13, (y+.06)/.085)+.32*(noise(w, h, 90, 1947)-.5)
    tide = np.exp(-((ring-1)/.035)**2)
    light *= 1-.05*(ring < 1)-.26*tide
    rim = np.minimum(.579-abs(x), .2525-abs(y))
    light *= .42+.58*smooth(.0, .030, rim)
    flies = Image.new("L", (w*3, h*3), 0)
    d = ImageDraw.Draw(flies)
    spots = [(rng.normal(-.03, .19), rng.normal(.01, .070), 1.) for _ in range(34)]+[(rng.uniform(-.55, .55), .240*rng.choice([-1, 1]), .9) for _ in range(12)]+[(rng.normal(-.40, .03), rng.normal(.16, .03), .8) for _ in range(9)]
    for a, b, size in spots:
        if abs(a) > .565 or abs(b) > .245: continue
        size *= rng.choice([.45, .6, 1., 1.15], p=[.35, .25, .3, .1])
        t = rng.uniform(0, 2*np.pi)
        at = lambda u, v: ((a+.579+(u*np.cos(t)-v*np.sin(t))*size)/1.158*w*3, (b+.2525+(u*np.sin(t)+v*np.cos(t))*size)/.505*h*3)
        d.polygon([at(.0036*np.cos(q), .0017*np.sin(q)) for q in np.linspace(0, 6.28, 14)], 235)
        d.polygon([at(-.0036+.0014*np.cos(q), .0013*np.sin(q)) for q in np.linspace(0, 6.28, 10)], 235)
        for s in (-1, 1): d.polygon([at(-.0012, s*.0008), at(.0046, s*.0034), at(.0052, s*.0014)], 92)
        for k in range(3): d.line([at(-.0015+.0015*k, 0), at(-.0025+.0025*k, (.0036 if k % 2 else -.0036))], 120, 2)
    fly = np.asarray(flies.resize((w, h), Image.BOX).filter(ImageFilter.GaussianBlur(.8)), float)/255
    light *= 1-.80*fly
    brown = np.clip(.35+.55*heat*(.7+.6*wave)+.35*dust+.9*tide, 0, 1.5)[..., None]
    page = np.clip(light+.02*rng.normal(size=light.shape)*light, 0, None)[..., None]*(1-brown*np.array([.0, .075, .30]))
    page += ember[..., None]*np.array([1., .42, .12])
    # A film shoulder keeps the tubes from clipping to a flat white.
    page = 1-np.exp(-page*np.array([1.9, 1.9, 1.9]))
    Image.fromarray((np.clip(page*1.12, 0, 1)*255+.5).astype("uint8"), "RGB").save(LENS, optimize=True)


# Share of the light that the clean parts of a sheet give back. Manila that has
# hung for thirty years gives half of it, enamel a little more.
CLEAN = {"breaker": .60, "supply": .52, "district": .54, "map_title": .54, "panel_card": .52, "hold": .50, "exchange": .40,
         "storm_card": .58, "notice": .56, "fax": .58, "calendar": .60, "cork": .29}
CLEAN |= {f"card_{i}": v for i, v in enumerate((.56, .50, .57, .51, .54, .48, .58, .47, .52, .45, .52, .46))}
CLEAN |= {f"box_{i}": .52 for i in BOXED}
CLEAN |= {f"feed_{i}": .58 for i in range(3)}
CLEAN |= {f"spine_{i}": .46+.02*(i % 4) for i in range(7)}


def bleached(page, white):
    """Level a sheet by its clean parts. The brightest spots roll off before they turn white."""
    a = np.clip(page, 0, 1)
    a = np.where(a <= .04045, a/12.92, ((a+.055)/1.055)**2.4)
    a = a*white/np.percentile(a@np.array([.2126, .7152, .0722]), 90)
    a = a/(1+(a/.82)**6)**(1/6)
    return np.where(a <= .0031308, a*12.92, 1.055*a**(1/2.4)-.055)


def build():
    lens()
    sheet = np.ones((SIZE, SIZE, 4))*np.array([.40, .35, .26, .85])
    pieces = {
        "storm_card": notice("storm_card", 1201, "cabd9b", .62, .82, 2), "notice": notice("notice", 1211, "c4b68f", .62, .82, 1, .7),
        "fax": notice("fax", 1221, "c6bda6", .5, .62, 2, .35, 1), "calendar": notice("calendar", 1231, "cdc3a5", .6, .55, 0, .4, 1),
        "pie": printed("pie", 1241, "cbb88d", 2, .7, 2, .8), "call": printed("call", 1251, "beb58f", 1), "overtime": printed("overtime", 1261, "c69f88", 1, .5, 1, .45),
        "burner": printed("burner", 1271, "bd9f52", 1, .5, 1, .5), "topcopy": printed("topcopy", 1281, "9fae90", 0, .4, 0, .6),
        "receipt": printed("receipt", 1291, "c9c2ad", 3, .3, 1, .4, .66), "register": printed("register", 1295, "bba878", 1, .8, 2, .75),
        "hold": printed("hold", 1297, "bfae80", 0, .7, 1, .85), "exchange": printed("exchange", 1299, "b0a081", 0, .3, 0, .95),
        "breaker": enamelled("breaker", 1311, "c0b49a", "3a2a20", .40, .82, .75, .90), "panel_card": enamelled("panel_card", 1321, "c2b594", "4a3b28", .5, .7, .35, 1.),
        "supply": enamelled("supply", 1331, "c3bba4", "3d2f22", .40, .75, .75, .94), "map_title": enamelled("map_title", 1341, "b8b19c", "2f2a22", .40, .7, .7),
        "district": enamelled("district", 1351, "b8b29e", "33291f", .36, .7, .9),
        "front_0": carton_end("front_0", 0), "front_1": carton_end("front_1", 1), "side": carton_side(),
        "kraft": carton("kraft", 1861, True), "lid": carton("lid", 1865, False), "leaves": leaves(), "tape": tape(),
        "page_a": typed(1881, True), "page_b": typed(1887, False), "cork": cork(), "cloth": cloth(),
    }
    w, h = size("sheet")
    pieces["sheet"] = rubbed(paper(w, h, "c2b38c", 1891, .55, 2), .22, 1892), .88
    w, h = size("folder")
    pieces["folder"] = rubbed(paper(w, h, "9c8a63", 1894, .45, 1, 1), .24, 1895, "665a42"), .84
    for i in range(12): pieces[f"card_{i}"], pieces[f"tab_{i}"] = drawer(i), tab(i)
    for i in BOXED: pieces[f"box_{i}"] = boxed(i)
    for i in range(3): pieces[f"feed_{i}"] = feed(i)
    for i in range(7): pieces[f"spine_{i}"] = spine(i)
    for i in range(4): pieces[f"asset_{i}"] = asset(i)
    assert set(pieces) == set(CELLS), set(pieces) ^ set(CELLS)
    for key, (page, rough) in pieces.items():
        x, y, w, h = CELLS[key]
        if key in CLEAN: page = bleached(page, CLEAN[key])
        grime = noise(w, h, 60, 1100+len(key)+x, 4)
        # Bleed three pixels outwards so that smaller mip levels stay clean.
        cell = np.dstack([np.clip(page, 0, 1), np.clip(rough+.16*(grime-.5), .1, 1.)])
        pad = np.pad(cell, ((3, 3), (3, 3), (0, 0)), mode="edge")
        y0, x0 = max(0, y-3), max(0, x-3)
        y1, x1 = min(SIZE, y+h+3), min(SIZE, x+w+3)
        sheet[y0:y1, x0:x1] = pad[y0-y+3:y1-y+3, x0-x+3:x1-x+3]
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype("uint8"), "RGBA").save(OUT, optimize=True)
    print(OUT.relative_to(ROOT), OUT.stat().st_size, "rows used", max(y+h for _, y, _, h in CELLS.values()), f"{sum(w*h for w, h in WANT.values())/SIZE**2:.0%} full")


if __name__ == "__main__":
    build()
