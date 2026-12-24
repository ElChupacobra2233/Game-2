"""Every paper, tag and label of the hub on one sheet, 2048 square.

python3 tools/town/hub/papers.py    writes game/town/hub/papers.png

Colour is what the eye sees, alpha is roughness. things.py lays the papers out
over the same CELLS: left, top, width, height in pixels.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/station"))
import hall_papers as shop  # noqa: E402
from hall_papers import BOLD, SANS, TYPE, font, noise, paper, rgb, smooth  # noqa: E402

OUT = ROOT/"game/town/hub/papers.png"
SEEN = ROOT/"game/town/papers"
SIZE = 2048
CELLS = {
    "sheet": (4, 4, 990, 1281),
    "drawing": (1002, 4, 510, 390),
    "chart": (1002, 796, 380, 500), "pad": (1390, 796, 270, 420), "order": (1668, 796, 376, 500),
    "photo": (4, 1294, 520, 400), "tag": (532, 1294, 220, 110), "speaker": (760, 1294, 200, 60), "flash": (760, 1360, 200, 44),
    "charger": (532, 1410, 300, 70), "recorder": (840, 1410, 150, 100), "tape": (532, 1488, 120, 80), "stencil": (1002, 1304, 700, 90), "plate": (1002, 1400, 300, 90),
    "county": (1310, 1400, 220, 60), "note": (532, 1576, 300, 118), "tapebit": (840, 1520, 150, 50), "back": (1540, 1400, 160, 160), "dial": (1710, 1304, 160, 160),
}
PEN = ROOT/"game/ui/fonts/Caveat.ttf"
PENCIL = ROOT/"game/desk/DeskPencil.ttf"
RULE = "3a4a45"


def face(path, size):
    return ImageFont.truetype(str(path), size)


def laid(page, draw, tint, strength=.86, seed=0, bleed=.5, patchy=.35, zoom=1):
    """Ink from a drawing onto a page."""
    h, w = page.shape[:2]
    mask = Image.new("L", (w*zoom, h*zoom), 0)
    draw(ImageDraw.Draw(mask))
    if zoom > 1: mask = mask.resize((w, h), Image.BOX)
    m = nd.gaussian_filter(np.asarray(mask, float)/255, bleed)
    m = m*(1-patchy*smooth(.42, .75, noise(w, h, 30, seed+3, 4)))
    return page*(1-strength*m[..., None]*(1-rgb(tint)))


def written(page, lines, path, size, tint, seed, strength=.85, slant=0., jitter=1.2):
    """Handwriting: letters wander, lines climb."""
    rng = np.random.default_rng(seed)
    h, w = page.shape[:2]
    mask = Image.new("L", (w*2, h*2), 0)
    for x, y, text in lines:
        k = int(size*2)
        f = face(path, k)
        strip = Image.new("L", (int(f.getlength(text))+k, int(k*1.7)), 0)
        d, at = ImageDraw.Draw(strip), k*.2
        for letter in text:
            d.text((at, k*.2+rng.normal(0, jitter*2)), letter, 255, f)
            at += f.getlength(letter)*rng.normal(1, .02)
        strip = strip.rotate(rng.normal(.8, .6)+slant, Image.BICUBIC, expand=True)
        mask.paste(255, (int(x*2-k*.2), int(y*2-k*.2)), strip)
    m = np.asarray(mask.resize((w, h), Image.BOX), float)/255
    m = np.clip(m*1.25, 0, 1)*(1-.35*smooth(.45, .8, noise(w, h, 14, seed, 3)))
    return page*(1-strength*m[..., None]*(1-rgb(tint)))


def crease(page, xs=(), ys=(), seed=0):
    h, w = page.shape[:2]
    for k, at in enumerate(xs):
        page = page*(1-.13*np.exp(-((np.arange(w)-w*at-2*np.sin(np.arange(w)))/1.4)**2)+.05*np.exp(-((np.arange(w)-w*at-3)/2.)**2))[None, :, None]
    for k, at in enumerate(ys):
        page = page*(1-.13*np.exp(-((np.arange(h)-h*at)/1.4)**2)+.05*np.exp(-((np.arange(h)-h*at-3)/2.)**2))[:, None, None]
    return page


def damp(page, seed, amount=.35):
    """A tide mark: it went through the water inside a coat."""
    h, w = page.shape[:2]
    n = noise(w, h, 210, seed, 4)+.35*np.linspace(0, 1, h)[:, None]
    edge = np.exp(-((n-.72)/.018)**2)
    inside = smooth(.70, .75, n)
    return page*(1-amount*(.35*inside+.55*edge)[..., None]*np.array([.35, .55, .85]))


def middle(d, x, y, text, f, fill=255, spread=0):
    wide = sum(f.getlength(c)+spread for c in text)-spread
    at = x-wide/2
    for c in text:
        d.text((at, y), c, fill, f); at += f.getlength(c)+spread


# Where the columns of the night sheet stand, in shares of its width, and its lines in shares of the height.
COLUMNS = (.060, .115, .400, .640, .745, .945)
FIRST, PITCH = .3600, .0720


def sheet():
    w, h = CELLS["sheet"][2:]
    page = paper(w, h, "d9d0b4", 61, browned=.28, stains=0, creases=0)

    def lines(d):
        middle(d, w/2, 62, "BELLWETHER COUNTY", font(SANS, 27), spread=7)
        middle(d, w/2, 98, "NIGHT SHEET", font(BOLD, 62), spread=6)
        middle(d, w/2, 176, "PERSONS BROUGHT IN BY THE DISPATCH DESK, 14 WEST BENCH", font(SANS, 20), spread=1)
        d.text((w*.060, 262), "DATE", 255, font(BOLD, 24))
        d.line((w*.135, 290, w*.46, 290), 255, 2)
        d.text((w*.560, 262), "SHEET", 255, font(BOLD, 24))
        d.line((w*.655, 290, w*.745, 290), 255, 2)
        d.text((w*.765, 262), "OF", 255, font(BOLD, 24))
        d.line((w*.815, 290, w*.945, 290), 255, 2)
        top, foot = h*(FIRST-PITCH*.78), h*(FIRST+PITCH*6)
        for x in COLUMNS: d.line((w*x, top, w*x, foot), 255, 3 if x in (COLUMNS[0], COLUMNS[-1]) else 2)
        d.line((w*COLUMNS[0], top, w*COLUMNS[-1], top), 255, 3)
        for i in range(7): d.line((w*COLUMNS[0], h*(FIRST+PITCH*i), w*COLUMNS[-1], h*(FIRST+PITCH*i)), 255, 3 if i in (0, 6) else 2)
        for i, text in enumerate(("NO.", "NAME", "BROUGHT FROM", "TIME", "HANDED OVER TO")):
            a, b = COLUMNS[i], COLUMNS[i+1]
            k = 21
            while font(BOLD, k).getlength(text) > w*(b-a)-10: k -= 1
            middle(d, w*(a+b)/2, h*FIRST-40, text, font(BOLD, k))
        for i in range(6): middle(d, w*(COLUMNS[0]+COLUMNS[1])/2, h*(FIRST+PITCH*(i+.5))-20, str(i+1), font(SANS, 34))
        y = foot+34
        for text in ("SIX LINES TO A SHEET.  WHEN IT IS FULL THE DESK IS RELIEVED.", "LAST COLUMN TO BE COMPLETED AT THE END OF THE NIGHT."):
            d.text((w*.060, y), text, 255, font(SANS, 21)); y += 33
        d.line((w*.060, h*.930, w*.42, h*.930), 255, 2)
        d.text((w*.060, h*.936), "DISPATCHER", 255, font(SANS, 18))
        d.line((w*.58, h*.930, w*.945, h*.930), 255, 2)
        d.text((w*.58, h*.936), "RECEIVED BY", 255, font(SANS, 18))
        d.text((w*.060, h*.966), "FORM 9   REV. 5-61", 255, font(SANS, 17))
        d.text((w*.79, h*.966), "COUNTY PRINT SHOP", 255, font(SANS, 17))
    return laid(page, lines, RULE, .80, 9, .55, .45), .86


def brought(name, fit=False):
    """A paper she has seen out there, as whoever drew it for its place has left it in game/town/papers."""
    w, h = CELLS[name][2:]
    art = Image.open(SEEN/f"{name}.png").convert("RGB")
    wide = round(art.width*h/art.height) if fit else w
    page = np.asarray(art.resize((wide, h), Image.LANCZOS), float)/255
    if wide < w:  # The slip is narrower than its place here: its own bare rim goes on to both sides.
        left = (w-wide)//2
        rim = 12
        a = np.pad(page[:, :rim], ((0, 0), (left, 0), (0, 0)), "symmetric")[:, :left]
        b = np.pad(page[:, -rim:], ((0, 0), (0, w-wide-left), (0, 0)), "symmetric")[:, rim:]
        page = np.concatenate([a, page, b], 1)
    return page


def drawing():
    """Owen's. Somebody has stuck a gold star on its corner."""
    w, h = CELLS["drawing"][2:]
    page = damp(crease(brought("drawing"), (.5,), (.5,)), 4, .30)
    # The star: gummed foil, a little creased, put on when the paper had long been folded.
    y, x = np.mgrid[0:h, 0:w]
    u, v = x-(w-34), y-34
    turn, r = np.arctan2(u, -v)+.16, np.hypot(u, v)
    k = np.abs((turn/(2*pi/5)+.5) % 1-.5)*2*pi/5
    tip, notch = np.array([24., 0.]), 24*.44*np.array([cos(pi/5), sin(pi/5)])
    way = notch-tip
    away = (r*np.cos(k)-tip[0])*way[1]-(r*np.sin(k)-tip[1])*way[0]
    inside = np.clip(.5-away/np.hypot(*way), 0, 1)[..., None]
    foil = .62+.30*np.cos(5*turn)*np.sin(r*.3+turn)+.12*np.sin(u*.9+v*.5)
    page = page*(1-.35*nd.gaussian_filter(inside, (2, 2, 0)))*(1-inside)+inside*foil[..., None]*np.array([.86, .62, .20])
    return page, .80


def chart(): return crease(damp(brought("chart"), 9, .25), (.5,), ()), .84


def pad(): return damp(brought("pad"), 12, .25), .85


def order(): return crease(damp(brought("order", True), 17, .2), (), (.34, .67)), .85


def photo():
    """Police photograph, 1965. photo.jpg is a frame of the hub's own beds, taken by view.gd."""
    w, h = CELLS["photo"][2:]
    source = Path(__file__).with_name("photo.png")
    if source.exists():
        a = np.asarray(Image.open(source).convert("L").resize((w-44, h-44), Image.LANCZOS), float)/255
    else:
        a = np.full((h-44, w-44), .3)
    if not np.ptp(a): return paper(w, h, "4a463e", 111), .3
    a = np.clip((a-np.percentile(a, 1))/(np.percentile(a, 99.6)-np.percentile(a, 1)), 0, 1)
    a = nd.gaussian_filter(a, .8)
    y, x = np.mgrid[0:h-44, 0:w-44]
    flash = np.exp(-(((x/(w-44)-.5)/.55)**2+((y/(h-44)-.55)/.6)**2))
    a = a**.80*(.45+.75*flash)
    rng = np.random.default_rng(3)
    a = a+nd.gaussian_filter(rng.normal(0, 1, a.shape), .7)*.05
    tone = .10+.72*np.clip(a, 0, 1)
    page = paper(w, h, "ddd5bf", 111, browned=.2, stains=0)
    page[22:h-22, 22:w-22] = tone[..., None]*np.array([1., .955, .86])
    page = laid(page, lambda d: d.text((w-150, h-20), "NOV 17 1965", 255, font(TYPE, 15)), "3a3a3a", .7, 5, .4)
    return page, .30


def label(key, back, fore, texts, rough=.5, frame=False, seed=1, wear=.4):
    w, h = CELLS[key][2:]
    page = np.ones((h, w, 3))*rgb(back)*(1-.10*noise(w, h, 40, seed, 4)[..., None])

    def lines(d):
        if frame: d.rectangle((4, 4, w-5, h-5), outline=255, width=2)
        for y, size, text, spread, name in texts: middle(d, w/2, y, text, font(name, size), spread=spread)
    mask = Image.new("L", (w, h), 0); lines(ImageDraw.Draw(mask))
    m = nd.gaussian_filter(np.asarray(mask, float)/255, .45)*(1-wear*smooth(.5, .75, noise(w, h, 24, seed+9, 4)))
    return page*(1-m[..., None])+rgb(fore)*m[..., None], rough


def tag():
    """Lead, with the figures punched in one by one."""
    w, h = CELLS["tag"][2:]
    page = np.ones((h, w, 3))*rgb("7b7e7f")*(1-.22*noise(w, h, 60, 4, 5)[..., None])
    rng = np.random.default_rng(6)
    im = Image.new("L", (w, h), 0)
    f = font(BOLD, 62)
    for k, c in enumerate("0009"):
        one = Image.new("L", (80, 90), 0)
        ImageDraw.Draw(one).text((18, 6), c, 255, f)
        im.paste(255, (24+44*k, 16+int(rng.normal(0, 3))), one.rotate(rng.normal(0, 5), Image.BICUBIC))
    m = nd.gaussian_filter(np.asarray(im, float)/255, .7)
    rim = np.roll(m, (2, 2), (0, 1))-np.roll(m, (-1, -1), (0, 1))
    return np.clip(page*(1-.62*m[..., None])+.20*np.clip(rim, 0, 1)[..., None], 0, 1), .58


def worn_plate():
    """Where the key was. Four letters have been there and were rubbed off."""
    w, h = CELLS["plate"][2:]
    rng = np.random.default_rng(8)
    brushed = nd.gaussian_filter(rng.normal(0, 1, (h, w)), (.5, 22)); brushed /= brushed.std()
    page = np.ones((h, w, 3))*rgb("9d9c95")*(1+.045*brushed[..., None])
    ghost = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(ghost)
    f = font(BOLD, 50)
    x = 62
    for c, part in zip("WAIT", (.42, .30, .20, .36)):
        one = Image.new("L", (w, h), 0); ImageDraw.Draw(one).text((x, 14), c, 255, f)
        a = nd.gaussian_filter(np.asarray(one, float)/255, .9)*smooth(.40, .62, noise(w, h, 17, ord(c), 3))*part
        page = page*(1-a[..., None]*.9); x += f.getlength(c)+12
    y, xx = np.mgrid[0:h, 0:w]
    rub = np.exp(-(((xx/w-.5)/.30)**2+((y/h-.5)/.42)**2)**2)
    return np.clip(page*(1+.10*rub[..., None]), 0, 1), .30


def dial():
    w, h = CELLS["dial"][2:]
    page, _ = label("dial", "171614", "bdb395", [(w/2-10, 15, "LOW    HIGH", 1, SANS)], seed=4)
    return page, .5


def build():
    page = np.zeros((SIZE, SIZE, 4))
    page[..., :3], page[..., 3] = .5, .8
    made = {
        "sheet": sheet(), "chart": chart(), "pad": pad(), "order": order(), "photo": photo(), "tag": tag(), "plate": worn_plate(), "dial": dial(),
        "speaker": label("speaker", "c4b590", "2a2620", [(13, 31, "SPEAKER", 3, BOLD)], .42, wear=.25), "flash": label("flash", "c9bd97", "2a2620", [(10, 21, "FLASHLIGHT", 2, BOLD)], .6),
        "charger": label("charger", "1c1c1a", "c9c1a6", [(8, 24, "BELLWETHER CO.", 2, BOLD), (40, 17, "CHARGER   HAND RADIO 6", 1, SANS)], .45),
        "recorder": label("recorder", "22231f", "b9b19a", [(18, 24, "POCKET", 2, BOLD), (52, 15, "MICROCASSETTE", 1, SANS)], .4), "tape": label("tape", "d1c7a8", "3a3026", [(12, 20, "RED LINE", 1, BOLD), (44, 14, "LAST CALL", 1, SANS)], .6),
        "stencil": label("stencil", "77715a", "2c2b22", [(16, 46, "BELLWETHER CO. RELIEF", 5, BOLD)], .93, wear=.8, seed=6),
        "county": label("county", "3f463f", "c2bda8", [(12, 26, "BELLWETHER", 2, BOLD)], .4), "note": label("note", "cfc69e", "2f2a22", [(16, 30, "RETURN TO HOOK", 1, BOLD), (66, 22, "NIGHT DESK ONLY", 1, SANS)], .8),
        "tapebit": (np.ones((50, 150, 3))*rgb("c9b988")*(1-.12*noise(150, 50, 18, 5, 3)[..., None]), .35), "back": (paper(160, 160, "d8d1bd", 5, browned=.3, stains=1), .88),
    }
    made["drawing"] = drawing()
    for key, (art, rough) in made.items():
        x, y, w, h = CELLS[key]
        art = np.asarray(art)[..., :3]
        # A few pixels over the rim, so that no neighbour bleeds in from afar.
        a = np.pad(art, ((4, 4), (4, 4), (0, 0)), "edge") if min(x, y) >= 4 else art
        o = 4 if min(x, y) >= 4 else 0
        cut = page[y-o:y+h+o, x-o:x+w+o]
        a = a[:cut.shape[0], :cut.shape[1]]
        cut[..., :3], cut[..., 3] = a, rough
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(page, 0, 1)*255+.5).astype("u1")).save(OUT, optimize=True)
    print(OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    build()
