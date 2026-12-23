"""Every paper, label, tag, face and stain of the sheriff's office on one sheet.

Run with build/venv/bin/python tools/town/cells/office_prints.py
Writes game/town/cells/office_prints.png, 2048 square. Colour is what the eye
sees, alpha is how much of what lies behind is covered. office.py lays its
prints out over the same CELLS, in pixels as left, top, width, height.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"station"))
from hall_papers import BOLD, HAND, ROOT, SANS, TYPE, border, font, ink, noise, paper, pulp, rgb, rubbed, smooth

OUT = ROOT/"game/town/cells/office_prints.png"
SIZE = 2048
MEDIUM = "game/ui/fonts/Barlow-Medium.ttf"
KEYS = ("FRONT", "CAR 2", "EVIDENCE", "CELLS", "", "BOILER ROOM")
WANT = {
    "duty": (440, 570), "map": (740, 550), "calendar": (380, 570), "signout": (330, 430), "book": (500, 360), "blotter": (520, 256),
    "notice_road": (290, 370), "notice_bags": (270, 350), "memo": (290, 370), "notice_burn": (250, 330), "notice_hunt": (250, 330),
    "notice_dog": (210, 280), "notice_supper": (230, 300), "phones": (200, 282),
    "form_a": (240, 310), "form_b": (240, 310), "typed": (290, 280), "pad": (190, 260), "page_a": (200, 270), "page_b": (200, 270), "sheet": (200, 260),
    "folder": (200, 170), "leaves": (420, 80), "cork": (240, 240), "clock": (270, 270), "radio": (480, 168), "keyboard": (420, 150),
    "keypad": (116, 150), "number": (90, 44), "speaker": (110, 110), "sign_in": (400, 96), "bell": (190, 110), "top": (260, 44),
    "worn": (560, 100), "ring_a": (130, 130), "ring_b": (130, 130), "burn": (70, 40), "grime": (130, 160), "scratch": (200, 140), "towel": (180, 180),
    "mug": (260, 100), "sugar": (260, 160), "crumple": (120, 120), "badge": (150, 50), "maker": (130, 44), "creamer": (150, 120),
    "ash": (120, 120), "drip": (60, 180), "nails": (120, 60),
}
WANT |= {f"leaflet_{i}": (128, 270) for i in range(4)}
WANT |= {f"key_{i}": (190, 52) for i in range(6)} | {f"tag_{i}": (84, 130) for i in range(4)}
WANT |= {f"card_{i}": (130, 66) for i in range(8)} | {f"spine_{i}": (64, 240) for i in range(4)} | {f"slip_{i}": (110, 80) for i in range(4)}


def packed(want, gap=4):
    """Tallest first, each as high up as it goes. The same list always gives the same places."""
    line = np.zeros(SIZE+gap, int)
    cells = {}
    for k in sorted(want, key=lambda k: (-want[k][1], -want[k][0], k)):
        w, h = want[k]
        tops = [(line[x:x+w+gap].max(), x) for x in range(0, SIZE-w+1, 2)]
        y, x = min(tops)
        if y+h > SIZE: raise SystemExit(f"The sheet is full at {k}: {y+h}")
        cells[k] = (x, int(y), w, h)
        line[x:x+w+gap] = y+h+gap
    return cells


CELLS = packed(WANT)
BLACK, BLUE, RED, PENCIL = "23221f", "243a6b", "7c2a22", "3c3b3d"


def put(d, x, y, text, size, face=SANS, tone=225, anchor="la"):
    d.text((x, y), text, tone, font(face, size), anchor=anchor)


def written(page, items, seed, tint=BLUE, strength=.86):
    """Ballpoint. Every word sits a little off its line and leans its own way."""
    h, w = page.shape[:2]
    rng = np.random.default_rng(seed)
    z = 2
    mask = Image.new("L", (w*z, h*z), 0)
    for x, y, text, size in items:
        at = x
        f = font(HAND, int(size*z))
        for word in str(text).split(" "):
            if word:
                box = f.getbbox(word)
                tile = Image.new("L", (box[2]+int(14*z), int(size*z*1.7)), 0)
                ImageDraw.Draw(tile).text((5*z, 2*z), word, int(rng.uniform(205, 255)), f)
                tile = tile.rotate(rng.normal(.4, 1.5), Image.BICUBIC)
                spot = (int((at-5)*z), int((y-2+rng.normal(0, size*.025))*z))
                old = mask.crop((*spot, spot[0]+tile.width, spot[1]+tile.height))
                mask.paste(Image.fromarray(np.maximum(np.asarray(old), np.asarray(tile))), spot)
            at += f.getlength(word+" ")/z
    m = np.asarray(mask.resize((w, h), Image.BOX), float)/255
    m = np.clip(m*1.35, 0, 1)*(1-.30*smooth(.5, .8, noise(w, h, 26, seed+1, 3)))
    dent = np.clip(m-nd.shift(m, (1, 1)), 0, 1)
    return page*(1-strength*m[..., None]*(1-rgb(tint)))*(1+.05*dent)[..., None]


def folded(page, across=(), down=(), depth=.16):
    """Folds that have been opened again: a dark line, a bright shoulder, a change of tone."""
    h, w = page.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    for spots, axis, wide in ((across, y, w), (down, x, h)):
        for k, at in enumerate(spots):
            d = axis-at*axis.max()+1.2*(noise(w, h, 80, int(at*977)+k)-.5)
            page = page*(1-depth*np.exp(-(d/1.0)**2)+.06*np.exp(-((d-2.6)/2.2)**2)-.035*smooth(0, 26, d)*smooth(90, 26, d)*(d > 0))[..., None]
    return page


def ring(page, cx, cy, r, seed, much=.30, open_=.25):
    """Foot of a wet mug: a thin dark line, broken on one side, and a run inside it."""
    h, w = page.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    a = np.arctan2(y-cy, x-cx)
    far = np.hypot(x-cx, y-cy)-r-1.3*np.sin(2*a+seed)
    gone = smooth(open_, open_+.35, .5+.5*np.cos(a-seed*1.7)+.25*(noise(w, h, 40, seed)-.5))
    line = np.exp(-(far/1.7)**2)*gone+.32*np.exp(-((far+3.2)/3.4)**2)*gone+.12*smooth(2, -4, far)*noise(w, h, 60, seed+1)
    return page*(1-much*line[..., None]*np.array([.75, 1.15, 1.5]))


def pinned(page, spots):
    h, w = page.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    for sx, sy in spots:
        d = np.hypot(x-sx*w, y-sy*h)
        page = page*(1-.9*smooth(2.4, 1.2, d)-.18*np.exp(-(d/6)**2)*(d > 2))[..., None]
    return page


def solid(page): return np.clip(page, 0, 1), np.ones(page.shape[:2])


def seal(d, cx, cy, r):
    """The county's: two hills, a bell and water."""
    for k, wide in ((1., 3), (.80, 1)): d.ellipse((cx-r*k, cy-r*k, cx+r*k, cy+r*k), outline=225, width=wide)
    d.polygon([(cx-.6*r, cy+.12*r), (cx-.18*r, cy-.5*r), (cx+.05*r, cy-.12*r), (cx+.24*r, cy-.36*r), (cx+.6*r, cy+.12*r)], fill=200)
    for k in range(3): d.line((cx-(.62-.13*k)*r, cy+(.24+.14*k)*r, cx+(.62-.13*k)*r, cy+(.24+.14*k)*r), 215, 2)


# --- Papers ---------------------------------------------------------------

def duty():
    w, h = WANT["duty"]
    page = paper(w, h, "d6d2bf", 11, .16, 1)
    rows = [("1", "MERRITT, L.", "SGT"), ("2", "OKAFOR, J.", "DEP"), ("3", "STROUD, W.", "DEP"), ("4", "LINDQUIST, T.", "DEP"), ("5", "PRUETT, A.", "DEP"), ("6", "TALBOT, R.", "RES"), ("7", "", "")]

    def form(d):
        put(d, w/2, 26, "BELLWETHER COUNTY SHERIFF", 26, BOLD, 240, "ma")
        put(d, w/2, 55, "DAILY DUTY SHEET", 18, SANS, 225, "ma")
        d.line((24, 82, w-24, 82), 230, 2)
        put(d, 26, 92, "DATE", 13); put(d, 236, 92, "SHIFT", 13)
        d.line((62, 110, 220, 110), 150); d.line((280, 110, w-26, 110), 150)
        d.rectangle((24, 124, w-24, 346), outline=230, width=2)
        for x in (62, 206, 252): d.line((x, 124, x, 346), 170)
        for x, t in ((29, "CAR"), (68, "DEPUTY"), (211, "RANK"), (258, "POST / WHERE")): put(d, x, 129, t, 13)
        for k in range(1, 8): d.line((24, 122+28*k, w-24, 122+28*k), 160)
        d.rectangle((24, 364, 254, 482), outline=230, width=2)
        put(d, 30, 369, "CELL", 13); put(d, 74, 369, "HELD", 13)
        d.line((68, 364, 68, 482), 170)
        for k in range(3): d.line((24, 390+31*k, 254, 390+31*k), 160)
        for k in range(3): put(d, 40, 397+31*k, str(k+1), 17, TYPE)
        put(d, 270, 369, "KEYS COUNTED", 13); d.line((270, 412, w-26, 412), 150)
        put(d, 270, 424, "COUNTY LOCKUP", 11); put(d, 270, 438, "Check each hour.", 13, MEDIUM)
        put(d, 26, 508, "SHERIFF", 13); d.line((84, 526, 246, 526), 160)
        put(d, w-26, 546, "FORM S-4   REV 6/88", 11, SANS, 190, "ra")
    page = ink(page, form, "2b3038", .84, 12, .45, .25)

    def words(d):
        for k, (_, name, rank) in enumerate(rows):
            y = 157+28*k
            if name: put(d, 34, y, str(k+1), 16, TYPE); put(d, 69, y, name, 16, TYPE); put(d, 212, y, rank, 16, TYPE)
    page = ink(page, words, "2a2a2c", .88, 13, .55, .28)
    page = written(page, [(66, 86, "Fri 14 Nov 97", 25), (290, 86, "night", 25), (74, 389, "-", 27), (74, 420, "HASKINS D.", 27), (74, 451, "-", 27), (290, 386, "6", 28), (94, 499, "Vega", 31)]
                   + [(259+(k % 3)*2, 152+28*k, "ACROSS RIVER", 25) for k in range(6)], 14)
    page = folded(page, (.5,), (.52,), .15)
    page = ring(page, 372, 520, 46, 3, .34, .3)
    return solid(pinned(rubbed(page, .10, 15), [(.5, .022)]))


def road_map():
    """Sheet of the county road department, two generations old and brown under its glass."""
    w, h = WANT["map"]
    page = paper(w, h, "cdbf98", 21, .34, 2)
    z = 2
    s = lambda pts, k=1.: [((40+x/2353*668)*z*k, (78+(y-200)/1230*420)*z*k) for x, y in pts]
    hills = noise(w, h, 210, 22, 5)
    grid = np.mgrid[0:h, 0:w].astype(float)
    inside = (grid[1] > 28) & (grid[1] < w-28) & (grid[0] > 70) & (grid[0] < h-46)
    valley = smooth(.0, 250, abs(grid[1]-430-60*np.sin(grid[0]/90)))
    lines = abs(((hills*.7+valley*.55)*17) % 1-.5)
    page = page*(1-.24*(smooth(.45, .49, lines)*inside*valley)[..., None]*np.array([.5, .75, 1.]))
    page = page*(1-.10*(inside*smooth(.45, .6, hills+.2*valley))[..., None]*np.array([1.2, .5, 1.3]))
    river = [(1180, 200), (1180, 420), (1300, 640), (1230, 780), (1180, 890), (1290, 1010), (1385, 1140), (1270, 1230), (1040, 1330), (960, 1430)]
    creek = [(90, 1340), (300, 1230), (540, 1190), (800, 1240), (1040, 1290)]
    roads = [([(80, 785), (1870, 785), (2070, 890), (2270, 890)], 7), ([(560, 785), (560, 1185), (1790, 1185), (1875, 785), (1875, 660), (1770, 570)], 4), ([(560, 1055), (380, 1055), (230, 1120), (335, 1320)], 3),
             ([(570, 1050), (1090, 1050), (1090, 610), (840, 612), (545, 655)], 4), ([(560, 785), (545, 655), (640, 540), (640, 470), (720, 415), (900, 362), (1400, 355), (1620, 440), (2000, 440), (2075, 560), (2075, 890), (2150, 1100), (2190, 1430)], 4),
             ([(720, 415), (540, 315), (380, 320), (330, 200)], 3), ([(1505, 785), (1505, 600), (1770, 570)], 3), ([(385, 785), (385, 510), (100, 510)], 3), ([(1525, 1185), (1650, 1330), (1870, 1430)], 3), ([(1740, 440), (1950, 300)], 2)]
    from hall_shapes import curve
    way = lambda pts: [tuple(p[:2]) for p in curve([(x, y, 0) for x, y in s(pts)], 10)]
    blue = Image.new("L", (w*z, h*z), 0); d = ImageDraw.Draw(blue)
    d.line(way(river), 200, 26, "curve"); d.line(way(creek), 220, 4, "curve")
    d.ellipse([*s([(1040, 190)])[0], *s([(1370, 300)])[0]], fill=200)
    m = np.asarray(blue.resize((w, h), Image.BOX), float)/255*inside
    page = page*(1-.75*m[..., None])+pulp("7d99a0", .2)*.75*m[..., None]
    for tint, extra, tone in (("3b342a", 5, 230), (None, 0, 255)):
        layer = Image.new("L", (w*z, h*z), 0); d = ImageDraw.Draw(layer)
        for pts, wide in roads: d.line(s(pts), tone, wide+extra, "curve")
        m = np.asarray(layer.resize((w, h), Image.BOX), float)/255*inside
        page = page*(1-.8*m[..., None])+(rgb(tint) if tint else rgb("d9cba2"))*.8*m[..., None]
    rng = np.random.default_rng(23)

    def form(d):
        at = lambda x, y: s([(x, y)], 1/z)[0]
        d.rectangle((28, 70, w-28, h-46), outline=230, width=2); d.rectangle((20, 14, w-20, h-14), outline=200, width=1)
        put(d, 34, 22, "BELLWETHER COUNTY", 34, BOLD, 240); put(d, 312, 26, "WASHINGTON", 15); put(d, 312, 44, "COUNTY ROADS AND BRIDGES", 14, MEDIUM)
        put(d, w-32, 26, "ROAD DEPARTMENT", 14, SANS, 220, "ra"); put(d, w-32, 44, "SHEET 1 OF 3      1962", 14, MEDIUM, 220, "ra")
        for k in range(1, 8): d.line((28+93*k, 70, 28+93*k, h-46), 60)
        for k in range(1, 5): d.line((28, 70+93*k, w-28, 70+93*k), 60)
        for x0, y0, x1, y1 in ((160, 580, 450, 770), (160, 800, 840, 1040), (1910, 580, 2230, 800), (1510, 800, 1840, 960)):
            for _ in range(int((x1-x0)*(y1-y0)/2300)):
                x, y = at(rng.uniform(x0, x1), rng.uniform(y0, y1)); d.rectangle((x, y, x+2, y+1.5), fill=185)
        for x, y, t, size, a in ((560, 1050, "Bellwether", 17, "lb"), (1290, 735, "Cider Bridge", 13, "lb"), (1370, 1165, "Quarry Bridge", 13, "lb"), (1270, 330, "Hydro Dam", 13, "lb"), (1660, 640, "Grange Hall", 12, "lm"),
                                 (2090, 700, "Fairview", 14, "lm"), (1560, 930, "Mason Heights", 13, "lm"), (1700, 1330, "Fir Bend", 13, "lm"), (180, 1130, "West Bench", 13, "lb"), (300, 640, "School", 12, "lm"),
                                 (470, 270, "Bell Peak  2610", 12, "lm"), (1960, 290, "Ridge", 12, "lm"), (2180, 1100, "Cemetery", 12, "lm"), (980, 400, "Ridge Road", 12, "la"), (840, 1200, "Quarry Road", 12, "la")):
            put(d, *at(x, y), t, size, SANS, 235, a)
        d.line((w-190, h-28, w-50, h-28), 230, 3)
        for k in range(3): d.line((w-190+70*k, h-34, w-190+70*k, h-24), 230, 2)
        put(d, w-204, h-28, "ONE MILE", 12, SANS, 220, "rm"); put(d, 34, h-30, "Corrected to July 1962. Bridge limits are posted at the bridge.", 13, MEDIUM, 215, "lm")
        x, y = w-62, 118; d.polygon([(x, y-26), (x-8, y+14), (x, y+6), (x+8, y+14)], fill=225); put(d, x, y-30, "N", 15, BOLD, 230, "mb")
    page = ink(page, form, "2f2a22", .82, 24, .45, .3)
    page = folded(page, (.34, .67), (.25, .5, .75), .22)
    page = written(page, [(330, 268, "car 2", 21), (560, 398, "washes out", 21)], 25, RED, .6)
    tide = noise(w, h, 260, 26)
    page = page*(1-.16*np.exp(-((grid[0]-(h-46-60*tide))/5)**2)-.09*smooth(h-46-60*tide, h, grid[0]))[..., None]
    return solid(rubbed(page, .14, 27))


def calendar():
    """Feed store calendar. The days before the fourteenth are struck out."""
    w, h = WANT["calendar"]
    page = paper(w, h, "ddd8c4", 31, .10, 0)
    top = 254
    y, x = np.mgrid[0:top-20, 0:w-32].astype(float)
    ph, pw = y.shape
    # A picture as they printed them: river, orchard hills, autumn, screened colours gone magenta.
    sky = rgb("a9b7bb")*(1-(y/ph)[..., None]*.1)+rgb("d9c8a8")*(y/ph)[..., None]*.35
    pic = sky*(1+.10*(noise(pw, ph, 90, 32)-.5))[..., None]
    for k, (base, tint, rough) in enumerate(((.42, "7f8d8c", 36), (.52, "5f6d55", 26), (.62, "8a6a3a", 18), (.74, "6c5a34", 12))):
        edge = ph*(base-.13*(noise(pw, 8, 200, 33+k, 5)[0]-.5)*2-(.10 if k == 0 else 0)*np.exp(-((x[0]-pw*.7)/60)**2))
        leaf = noise(pw, ph, rough*.5, 40+k, 5)
        over = smooth(-1.5, 1.5, y-edge-rough*.35*(leaf-.5))
        pic = pic*(1-over[..., None])+rgb(tint)*(.62+.75*leaf)[..., None]*over[..., None]
    water = smooth(-2, 2, y-ph*(.80+.03*np.sin(x/60)))
    glint = nd.gaussian_filter(np.random.default_rng(39).standard_normal((ph, pw)), (.6, 9)); glint /= glint.std()
    pic = pic*(1-water[..., None])+(rgb("73868a")*(1+.13*glint)[..., None])*water[..., None]
    screen = .5+.25*(np.sin((x+y)*2.1)+np.sin((x-y)*2.1))
    page[16:16+ph, 16:16+pw] = pic*(1-.05*screen)[..., None]*np.array([1.04, .97, .95])

    def form(d):
        put(d, w/2, top+2, "VALLEY FEED & HARDWARE", 24, BOLD, 235, "ma"); put(d, w/2, top+29, "Highway at School Turn     Bellwether, Wash.", 12, MEDIUM, 215, "ma")
        put(d, 18, top+48, "NOVEMBER", 28, BOLD, 245); put(d, w-18, top+48, "1997", 28, BOLD, 245, "ra")
        cw, ch, y0 = (w-32)/7, 35, top+98
        d.rectangle((16, top+82, w-16, y0+ch*6), outline=225, width=2)
        for k, t in enumerate("SUN MON TUE WED THU FRI SAT".split()): put(d, 16+cw*(k+.5), top+84, t, 11, SANS, 225, "ma")
        for k in range(7): d.line((16, y0+ch*k, w-16, y0+ch*k), 150); d.line((16+cw*k, y0, 16+cw*k, y0+ch*6), 150)
        for n in range(1, 31):
            c, r = (n+5) % 7, (n+5)//7
            put(d, 16+cw*c+5, y0+ch*r+2, str(n), 19, SANS, 235)
    page = ink(page, form, "2c2c30", .84, 34, .4, .15)
    cw, ch, y0 = (w-32)/7, 35, top+98
    layer = Image.new("L", (w, h), 0); d = ImageDraw.Draw(layer)
    rng = np.random.default_rng(35)
    for n in range(1, 14):
        c, r = (n+5) % 7, (n+5)//7
        a, b = 16+cw*c, y0+ch*r
        j = rng.normal(0, 2.2, 4)
        d.line((a+9+j[0], b+ch-6+j[1], a+cw-8+j[2], b+6+j[3]), 220, 2)
    m = nd.gaussian_filter(np.asarray(layer, float)/255, .5)
    page = page*(1-.8*m[..., None]*(1-rgb(BLUE)))
    cell = lambda n, x=5, y=16: (16+cw*((n+5) % 7)+x, y0+ch*((n+5)//7)+y)
    page = written(page, [(*cell(11), "holiday", 15), (*cell(18), "court", 17), (*cell(21), "tires", 17), (*cell(27), "closed", 16), (*cell(25), "range", 16)], 36)
    page = pinned(page, [(.5, .012)])
    return solid(rubbed(page, .09, 37))


def signout():
    w, h = WANT["signout"]
    page = paper(w, h, "cfc9a6", 41, .22, 1)
    names = [("11/3", "3", "Stroud", "BW", "x"), ("11/3", "4", "Pruett", "BW", "x"), ("11/9", "1", "Merritt", "RV", "x"), ("11/12", "6", "Talbot", "LM", "x"),
             ("11/14", "1", "Merritt", "RV", ""), ("11/14", "2", "Okafor", "RV", ""), ("11/14", "3", "Stroud", "RV", ""), ("11/14", "4", "Lindquist", "RV", ""), ("11/14", "5", "Pruett", "RV", ""), ("11/14", "6", "Talbot", "RV", "")]
    cols = (20, 72, 104, 206, 252, w-20)

    def form(d):
        put(d, w/2, 40, "WEAPONS SIGN-OUT", 27, BOLD, 240, "ma"); put(d, w/2, 70, "One line for each weapon. Unload before you rack it.", 13, MEDIUM, 220, "ma")
        for k in range(14): d.line((20, 92+22.5*k, w-20, 92+22.5*k), 170)
        for c in cols: d.line((c, 92, c, 92+22.5*13), 170)
        for c, t in zip(cols, ("DATE", "NO.", "DEPUTY", "OUT", "BACK")): put(d, c+4, 96, t, 12)
        put(d, 20, h-30, "FORM S-11", 11, SANS, 190)
    page = ink(page, form, "2c3436", .84, 42, .45, .3)
    for k, (a, b, c, e, f) in enumerate(names):
        y = 111+22.5*k
        page = written(page, [(cols[0]+3, y, a, 20), (cols[1]+9, y, b, 20), (cols[2]+5, y, c, 21), (cols[3]+8, y, e, 20), (cols[4]+14, y, f, 20)], 43+k, BLUE if k % 3 else "26262a", .82)
    return solid(rubbed(folded(page, (), (), .1), .16, 44))


def book():
    """Two pages of the visitors' book, ruled in blue and red."""
    w, h = WANT["book"]
    page = paper(w, h, "d5cfb6", 51, .20, 1)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    page = page*(1-.38*np.exp(-((x-w/2)/10)**2)-.10*np.exp(-((x-w/2)/46)**2))[..., None]
    page = ink(page, lambda d: [d.line((12, 50+20*k, w-12, 50+20*k), 120) for k in range(15)], "4a6a86", .55, 52, .4, .2)
    page = ink(page, lambda d: [d.line((c+o, 12, c+o, h-12), 130) for o in (0, w/2) for c in (62, 152, 200)], "8a3f3a", .5, 53, .4, .2)

    def head(d):
        for o in (0, w/2):
            for c, t in ((16, "DATE"), (68, "NAME"), (157, "IN"), (205, "OUT")): put(d, c+o, 33, t, 12)
        put(d, 16, 12, "VISITORS", 17, BOLD); put(d, w/2+16, 12, "SHERIFF", 17, BOLD)
    page = ink(page, head, "33302c", .8, 54, .4, .3)
    left = [("11/3", "H. Weller", "9:15", "9:40"), ("11/3", "Mrs. Aldine", "10:20", "10:35"), ("11/4", "Pete Rusk", "1:00", "2:10"), ("11/5", "J. Marsh", "8:30", "8:45"), ("11/5", "Co-op truck", "11:15", "11:20"),
            ("11/6", "H. Weller", "9:10", "9:50"), ("11/6", "C. Dane", "3:30", "4:00"), ("11/7", "Rev. Pell", "2:00", "2:40"), ("11/7", "B. Tully", "4:15", "4:20"), ("11/10", "Pete Rusk", "9:00", "9:25"),
            ("11/10", "D. Orr", "10:45", "11:30"), ("11/10", "M. Lusk", "1:20", "1:35"), ("11/12", "J. Marsh", "8:30", "8:40"), ("11/12", "Rev. Pell", "2:05", "3:00")]
    right = [("11/12", "Mrs. Aldine", "3:15", "3:30"), ("11/13", "H. Weller", "9:05", "9:35"), ("11/13", "Rev. Pell", "2:00", "2:50"), ("11/13", "T. Voss", "4:10", "4:30"), ("11/14", "Pete Rusk", "8:50", "9:10"), ("11/14", "B. Tully", "10:00", "10:15"), ("11/14", "H. Weller", "1:30", "")]
    for o, rows in ((0, left), (w/2, right)):
        for k, row in enumerate(rows):
            page = written(page, [(c+o+3, 50+20*k-2, t, 19 if len(t) < 11 else 17) for c, t in zip((12, 64, 152, 200), row)], 55+k+int(o), (BLUE, "2a2a2e", "31405c")[k % 3], .8)
    return solid(rubbed(page, .12, 58))


def blotter():
    """Green blotting paper in the shape of what has been leaned on it for years."""
    w, h = WANT["blotter"]
    base = np.ones((h, w, 3))*pulp("4f5f4c", .2)*(1+.18*(noise(w, h, 160, 61)-.5)+.07*(noise(w, h, 4, 62, 2)-.5))[..., None]
    for k, (cx, cy) in enumerate(((410, 90), (424, 104), (96, 214))): base = ring(base, cx, cy, 38, 5+k, .42, .2)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    pale = smooth(.45, .8, noise(w, h, 120, 63))*np.exp(-((y-h*.8)/70)**2)
    base = base*(1+.35*pale)[..., None]
    base = written(base, [(130, 40, "4471", 26), (136, 74, "call Fairview re gravel", 19), (330, 196, "Tues 10:15", 22), (34, 60, "x x x", 20)], 64, "15182a", .75)
    layer = Image.new("L", (w, h), 0); d = ImageDraw.Draw(layer)
    rng = np.random.default_rng(65)
    for k in range(5): d.rectangle((250+7*k, 60+7*k, 312-7*k, 110-5*k), outline=190)
    for k in range(26):
        a, b = rng.uniform(0, w), rng.uniform(0, h); r = rng.uniform(8, 60); t = rng.normal(.3, .4)
        d.line((a, b, a+r*cos(t), b+r*sin(t)), int(rng.uniform(40, 130)))
    m = nd.gaussian_filter(np.asarray(layer, float)/255, .5)
    return solid(base*(1-.65*m[..., None]))


def notice(key, tint, seed, draw, hand=(), colour=BLACK, folds=((.5,), ()), pins=((.5, .03),), tape=False):
    w, h = WANT[key]
    page = paper(w, h, tint, seed, .18, int(seed % 3 == 0))
    page = ink(page, lambda d: draw(d, w, h), colour, .85, seed+1, .45, .3)
    if hand: page = written(page, hand, seed+2)
    return solid(pinned(rubbed(folded(page, *folds, .13), .11, seed+3), pins))


def para(d, x, y, lines, size, step, face=MEDIUM, tone=222, anchor="la"):
    for k, t in enumerate(lines): put(d, x, y+k*step, t, size, face, tone, anchor)


def notices():
    out = {}

    def road(d, w, h):
        d.rectangle((12, 24, w-12, 92), fill=235)
        put(d, w/2, 116, "QUARRY ROAD", 38, BOLD, 245, "ma");
        para(d, w/2, 172, ["Water over the roadway between", "the bridge and the lower orchards.", "Local traffic only until the county", "road crew takes the signs down."], 17, 23, anchor="ma")
        put(d, w/2, 280, "TURN AROUND.", 27, BOLD, 240, "ma"); put(d, w/2, 310, "You cannot see the edge of the road.", 15, MEDIUM, 220, "ma"); put(d, w/2, h-22, "Bellwether County Road Department", 13, SANS, 210, "ma")
    page, cover = notice("notice_road", "cfb866", 101, road)
    w, h = WANT["notice_road"]
    m = Image.new("L", (w, h), 0); put(ImageDraw.Draw(m), w/2, 58, "ROAD CLOSED", 50, BOLD, 255, "mm")
    m = np.asarray(m, float)[..., None]/255
    out["notice_road"] = (page*(1-m)+pulp("cfb866")*.94*m, cover)

    def bags(d, w, h):
        put(d, w/2, 30, "SANDBAGS", 48, BOLD, 245, "ma"); put(d, w/2, 82, "FREE TO RESIDENTS", 20, SANS, 230, "ma"); d.line((20, 112, w-20, 112), 220, 2)
        para(d, 24, 124, ["Fire 2, behind the engine bay", "Grange Hall, north door", "Co-op warehouses, dock 3"], 18, 25, SANS)
        para(d, 24, 212, ["Bring your own shovel.", "Twenty bags to a household.", "Fill them half full and lay them", "like brick, folded end upstream."], 16, 22)
        put(d, w/2, h-24, "County Emergency Services", 13, SANS, 210, "ma")
    out["notice_bags"] = notice("notice_bags", "cfcdbc", 106, bags, folds=((), (.5,)))

    def memo(d, w, h):
        put(d, 24, 26, "MEMO", 30, BOLD, 240); put(d, w-24, 34, "SHERIFF", 15, SANS, 220, "ra"); d.line((24, 62, w-24, 62), 220, 2)
        para(d, 24, 74, ["TO:    All deputies", "RE:    Coffee"], 15, 21, TYPE)
        para(d, 24, 130, ["The pot is not county", "property. It belongs to", "Lois. Whoever burns it", "again buys the next one.", "", "Two cans are in the", "file room. That is all", "there is until December."], 15, 21, TYPE)
    out["memo"] = notice("memo", "d6d2c4", 111, memo, [(150, 312, "R. Vega", 32)], folds=((.34, .67), ()))

    def burn(d, w, h):
        put(d, w/2, 28, "BURN PERMITS", 37, BOLD, 240, "ma"); d.line((18, 74, w-18, 74), 210, 2)
        para(d, w/2, 86, ["Needed for every yard and", "orchard fire over four feet."], 17, 22, anchor="ma")
        para(d, w/2, 146, ["Ask at the counter.", "Weekdays 8 to 5"], 20, 26, SANS, anchor="ma")
        para(d, w/2, 214, ["No tires.  No treated wood.", "No fires after dark.", "Keep a hose within reach."], 16, 22, anchor="ma"); put(d, w/2, h-24, "Bellwether County", 13, SANS, 210, "ma")
    out["notice_burn"] = notice("notice_burn", "c79a7e", 116, burn, folds=((), ()))

    def hunt(d, w, h):
        put(d, w/2, 24, "HUNTER EDUCATION", 32, BOLD, 240, "ma"); put(d, w/2, 60, "Grange Hall, Mason Heights", 16, SANS, 225, "ma"); d.line((18, 86, w-18, 86), 210)
        para(d, 24, 98, ["Mondays and Thursdays", "January 12 to February 5", "7 p.m. to 9 p.m."], 18, 24)
        para(d, 24, 182, ["Ages 10 and up. A parent", "stays for the first night.", "Bring no ammunition."], 16, 21)
        for k in range(5): put(d, 24, 256+14*k, f"{k+1}", 11); d.line((38, 267+14*k, w-24, 267+14*k), 150)
    out["notice_hunt"] = notice("notice_hunt", "a9b8a4", 121, hunt, [(44, 250, "Tully x2", 17), (44, 264, "C. Orr", 17), (44, 278, "Lusk", 17)], folds=((.5,), (.5,)))

    def dog(d, w, h):
        put(d, w/2, 22, "LOST DOG", 42, BOLD, 245, "ma")
        # A photocopy of a photograph: a shepherd from the side.
        d.rectangle((30, 72, w-30, 176), fill=70)
        d.polygon([(52, 170), (56, 128), (70, 112), (120, 108), (134, 92), (138, 80), (145, 90), (152, 94), (170, 106), (166, 113), (150, 117), (144, 130), (142, 172), (133, 172), (128, 140), (84, 140), (76, 172), (66, 172), (62, 140), (58, 172)], fill=225)
        para(d, w/2, 184, ["Brown and black, answers", "to Duke. Gone since Oct 30", "from West Bench."], 15, 19, anchor="ma"); put(d, w/2, 246, "555-0163", 22, BOLD, 240, "ma")
    out["notice_dog"] = notice("notice_dog", "cfccc0", 126, dog, folds=((), ()))

    def supper(d, w, h):
        put(d, w/2, 26, "HARVEST SUPPER", 33, BOLD, 240, "ma"); put(d, w/2, 66, "Saturday, November 22", 18, SANS, 230, "ma")
        para(d, w/2, 100, ["Grange Hall, 5 to 8 p.m.", "Ham, beans, apple pie", "", "Adults  $6.00", "Under twelve  $2.50", "", "Bring a dish and", "your own coffee cup."], 17, 21, anchor="ma"); put(d, w/2, h-26, "Everybody is welcome.", 15, SANS, 220, "ma")
    out["notice_supper"] = notice("notice_supper", "cba96a", 131, supper, [(66, 133, "sold out!", 27)], "3a2620", folds=((.5,), ()))

    def phones(d, w, h):
        put(d, w/2, 10, "CALL LIST", 22, BOLD, 240, "ma"); d.line((12, 38, w-12, 38), 220)
        for k, (a, b) in enumerate((("Dispatch", "4400"), ("Hospital", "4420"), ("Fire 1", "4431"), ("Fire 2", "4432"), ("Road crew", "4450"), ("School", "4466"), ("Court clerk", "4408"), ("Jail cook", "4471"), ("Tow, Rusk", "555-0118"), ("Vet", "555-0140"))):
            put(d, 14, 45+22*k, a, 15, TYPE); put(d, w-14, 45+22*k, b, 15, TYPE, 225, "ra")
    out["phones"] = notice("phones", "d2ccb2", 136, phones, [(14, 260-2, "Lois home 555-0127", 17)], folds=((), ()), pins=())
    return out


def forms():
    out = {}

    def incident(d, w, h):
        put(d, w/2, 14, "INCIDENT REPORT", 23, BOLD, 240, "ma"); put(d, w/2, 38, "Bellwether County Sheriff", 12, SANS, 215, "ma")
        for k in range(4): d.rectangle((14, 58+22*k, w-14, 80+22*k), outline=190)
        d.line((w/2, 58, w/2, 146), 190)
        for k, (a, b) in enumerate((("DATE", "TIME"), ("NAME", "PHONE"), ("ADDRESS", "CAR NO."), ("PLACE", "DEPUTY"))): put(d, 17, 60+22*k, a, 8); put(d, w/2+4, 60+22*k, b, 8)
        put(d, 14, 152, "WHAT HAPPENED", 10)
        for k in range(9): d.line((14, 176+13*k, w-14, 176+13*k), 130)
        put(d, 14, h-16, "FORM S-1", 9)
    out["form_a"] = notice("form_a", "d6d3c6", 141, incident, folds=((), ()), pins=())

    def complaint(d, w, h):
        put(d, 14, 14, "REQUEST FOR SERVICE", 21, BOLD, 240); d.line((14, 40, w-14, 40), 220, 2)
        for k, t in enumerate(("Fence or livestock", "Noise", "Abandoned vehicle", "Road hazard", "Vacation house check", "Other")): d.rectangle((16, 51+18*k, 26, 61+18*k), outline=210); put(d, 34, 48+18*k, t, 13, MEDIUM)
        put(d, 14, 164, "TELL US WHERE", 10)
        for k in range(8): d.line((14, 188+14*k, w-14, 188+14*k), 130)
        put(d, 14, h-16, "FORM S-7", 9)
    out["form_b"] = notice("form_b", "c9c07f", 146, complaint, folds=((), ()), pins=())

    def typed(d, w, h):
        put(d, w/2, 16, "BELLWETHER COUNTY SHERIFF", 19, SANS, 220, "ma"); d.line((24, 44, w-24, 44), 200)
        para(d, 26, 62, ["Bellwether, Washington", "14 November 1997", "", "Re: Overtime, October", "", "To the Board:", "", "Hours for this office are", "listed below by car number."], 15, 21, TYPE)
    out["typed"] = notice("typed", "d9d6cb", 151, typed, folds=((), ()), pins=())
    w, h = WANT["pad"]
    page = paper(w, h, "cdb95f", 156, .06, 0)
    page = ink(page, lambda d: [d.line((0, 34+17*k, w, 34+17*k), 120) for k in range(14)], "4a6a86", .5, 157, .4, .2)
    out["pad"] = solid(written(page, [(24, 14, "oil, Car 2", 23), (24, 48, "Lois: stamps", 23), (24, 82, "gravel - ask Rusk", 22), (24, 116, "new bulb over sink", 21), (24, 150, "tires Fri 21", 23)], 158))
    rng = np.random.default_rng(160)
    for key, seed in (("page_a", 161), ("page_b", 171)):
        w, h = WANT[key]
        page = paper(w, h, "d3cfbe", seed, .14, 1)

        def lines(d):
            put(d, 18, 16, "SUPPLEMENTAL REPORT" if key == "page_a" else "VEHICLE LOG   CAR 4", 13, TYPE); d.line((18, 36, w-18, 36), 200)
            for k in range(14 if key == "page_a" else 19):
                y, x = 48+(13 if key == "page_a" else 11.5)*k, 18
                if key == "page_a" and k in (4, 9): continue
                while x < w-34:
                    a = rng.uniform(10, 34); d.rectangle((x, y, min(x+a, w-20), y+3.2), fill=150); x += a+5
        out[key] = solid(rubbed(ink(page, lines, "2c2c2c", .6, seed+1, .8, .5), .1, seed+2))
    w, h = WANT["sheet"]; out["sheet"] = solid(paper(w, h, "d8d4c6", 181, .12, 0))
    w, h = WANT["folder"]; out["folder"] = solid(rubbed(paper(w, h, "c2a468", 184, .22, 0), .14, 185))
    w, h = WANT["leaves"]
    layer = np.repeat(np.random.default_rng(187).normal(0, 1, (h, 1)), w, 1)+.4*nd.gaussian_filter1d(np.random.default_rng(188).normal(0, 1, (h, w)), 14, axis=1)*3
    out["leaves"] = solid(np.ones((h, w, 3))*pulp("cfc8b2")*(.84+.10*np.clip(layer, -2, 1.2))[..., None])
    return out


def leaflets():
    out = {}
    names = [("KNOW YOUR", "CIVIL DEFENSE", "SIREN", "39565c"), ("CHAIN UP", "IN TIME", "Winter roads", "6b4a2a"), ("LOCK IT", "OR LOSE IT", "Farm tools", "39503a"), ("A COUNTY", "FOR APPLES", "Driving tour", "7a4632")]
    for i, (a, b, c, tint) in enumerate(names):
        key = f"leaflet_{i}"; w, h = WANT[key]
        page = paper(w, h, ("cfc9b6", "d0bd8c", "bfc7b2", "d3c6a6")[i], 201+5*i, .14, 0)

        def draw(d):
            d.rectangle((0, 0, w, 92), fill=235); d.rectangle((0, h-22, w, h), fill=235)
            if i == 0:
                for r in (16, 30, 44): d.arc((w/2-r, 168-r, w/2+r, 168+r), 200, 340, 220, 4)
                d.polygon([(w/2-6, 168), (w/2+6, 168), (w/2+12, 206), (w/2-12, 206)], fill=225)
            elif i == 1:
                d.ellipse((28, 128, 100, 200), outline=230, width=13)
                for k in range(12): t = k*pi/6; d.line((64+22*cos(t), 164+22*sin(t), 64+37*cos(t+.2), 164+37*sin(t+.2)), 235, 3)
            elif i == 2: d.arc((44, 122, 84, 170), 180, 360, 230, 8); d.rounded_rectangle((34, 146, 94, 200), 6, fill=230)
            elif i == 3: d.ellipse((34, 136, 72, 196), fill=225); d.ellipse((56, 136, 94, 196), fill=225); d.line((64, 142, 74, 118), 230, 5)
            else:
                d.rectangle((38, 160, 90, 204), outline=230, width=5); d.polygon([(30, 142), (64, 116), (98, 142)], fill=225); d.line((42, 140, 42, 162), 230, 4); d.line((86, 140, 86, 162), 230, 4)
            put(d, w/2, 218, c, 16, SANS, 230, "ma")
        page = ink(page, draw, tint, .88, 202+5*i, .4, .2)
        m = Image.new("L", (w, h), 0); dd = ImageDraw.Draw(m)
        put(dd, w/2, 16, a, 23, BOLD, 255, "ma"); put(dd, w/2, 44, b, 23 if len(b) < 11 else 19, BOLD, 255, "ma"); put(dd, w/2, h-18, "Bellwether County", 11, SANS, 230, "ma")
        m = np.asarray(m, float)[..., None]/255*.92
        out[key] = solid(rubbed(page*(1-m)+pulp("d8d2be")*m, .1, 203+5*i))
    return out


# --- Labels, faces and small print ------------------------------------------

def labels():
    out = {}
    for i, text in enumerate(KEYS):
        key = f"key_{i}"; w, h = WANT[key]
        page = paper(w, h, ("cfc6a2", "d3cbaa", "c8bd96", "cdc4a0", "b29f74", "c9c09c")[i], 301+7*i, .5 if text else .9, 1)
        if text: page = ink(page, lambda d: put(d, w/2+(i-2)*1.2, h/2+1, text, 33 if len(text) < 9 else 25, TYPE, 250, "mm"), "22211f", .92, 302+7*i, .5, .2)
        else:
            # Whatever was typed here has been rubbed away by a thumb.
            page = ink(page, lambda d: put(d, w/2, h/2, "- - - -", 26, TYPE, 90, "mm"), "3a342a", .16, 330, 1.6, 1.)
            y, x = np.mgrid[0:h, 0:w]
            page = page*(1-.42*smooth(.40, .75, noise(w, h, 40, 331, 5)))[..., None]*np.array([1., .96, .88])
            page = page*(1+.16*np.exp(-((x-w*.55)/50)**2-((y-h*.5)/14)**2))[..., None]
        out[key] = solid(rubbed(page, .16, 303+7*i))
    for i, (a, b, tint) in enumerate((("FRONT", "", "7d3f2c"), ("CAR 2", "trunk", "9a8a58"), ("EVID.", "locker", "7d3f2c"), ("BOILER", "", "6d6a58"))):
        key = f"tag_{i}"; w, h = WANT[key]
        page = paper(w, h, tint, 341+5*i, .5, 0)
        fibre = nd.gaussian_filter(np.random.default_rng(342+i).standard_normal((h, w)), (.6, 2.2))
        page = page*(1+.05*fibre/fibre.std())[..., None]
        page = ink(page, lambda d: (put(d, w/2, 74, a, 27 if len(a) < 6 else 23, BOLD, 245, "mm"), put(d, w/2, 102, b, 17, SANS, 200, "mm")), "15120f", .88, 344+5*i, .5, .35)
        y, x = np.mgrid[0:h, 0:w]
        far = np.hypot(x-w/2, y-22)
        page = page*(1-.5*np.exp(-((far-11)/3)**2))[..., None]
        out[key] = solid(rubbed(page, .35, 345+5*i, "9a8c70"))
    for i, text in enumerate(("A - F", "G - M", "N - R", "S - Z", "CIVIL", "WARRANTS", "VEHICLES", "1994 - 96")):
        key = f"card_{i}"; w, h = WANT[key]
        page = paper(w, h, "cfc5a0", 361+3*i, .4, 0)
        page = ink(page, lambda d: put(d, w/2, h/2, text, 27 if len(text) < 8 else 22, TYPE, 245, "mm"), BLACK, .88, 362+3*i, .5, .3)
        out[key] = solid(rubbed(page, .15, 363+3*i))
    for i, text in enumerate(("DAILY LOG  1997", "COUNTY CODE", "RADIO LOG", "STATE FORMS")):
        key = f"spine_{i}"; w, h = WANT[key]
        page = paper(h, w, "cfc8b0", 391+3*i, .3, 0)
        page = ink(page, lambda d: put(d, h/2, w/2, text, 28, BOLD, 245, "mm"), BLACK, .86, 392+3*i, .5, .3)
        out[key] = solid(np.rot90(page).copy())
    for i, rows in enumerate((["While you were out", "Lois 2:40"], ["key to pump", "house ??"], ["CAR 2", "brakes"], ["back Mon"])):
        key = f"slip_{i}"; w, h = WANT[key]
        page = paper(w, h, ("c98f86", "d1c05a", "d1c05a", "9fb7c4")[i], 401+3*i, .08, 0)
        out[key] = solid(written(page, [(8, 8+28*k, t, 22 if len(t) < 14 else 15) for k, t in enumerate(rows)], 402+3*i))
    return out


def clock():
    w, h = WANT["clock"]
    page = np.ones((h, w, 3))*pulp("cfcbb8")*(1+.10*(noise(w, h, 130, 421)-.5))[..., None]
    c = w/2

    def draw(d):
        for k in range(60):
            t = k*pi/30; a, b = c*.93, c*(.87 if k % 5 else .82)
            d.line((c+a*sin(t), c-a*cos(t), c+b*sin(t), c-b*cos(t)), 240, 2 if k % 5 else 5)
        for k in range(1, 13): t = k*pi/6; put(d, c+c*.68*sin(t), c-c*.68*cos(t), str(k), 36, SANS, 245, "mm")
        put(d, c, c*1.38, "BELLWETHER COUNTY", 9, SANS, 190, "mm")
    page = ink(page, draw, "1d1c1a", .92, 422, .4, .06)
    y, x = np.mgrid[0:h, 0:w]
    page = page*(1-.28*smooth(.80, 1., np.hypot(x-c, y-c)/c)-.10*smooth(.4, 1, y/h))[..., None]
    return solid(page)


def radio():
    """Front of the base set: brushed panel, meter, channel buttons and engraved words."""
    w, h = WANT["radio"]
    rng = np.random.default_rng(431)
    grain = nd.gaussian_filter1d(rng.standard_normal((h, w)), 30, axis=1); grain /= grain.std()
    page = np.ones((h, w, 3))*pulp("4b4d4a", .5)*(1+.05*grain+.12*(noise(w, h, 140, 432)-.5))[..., None]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Meter window.
    inside = (abs(x-254) < 50) & (abs(y-48) < 30)
    page[inside] = (pulp("cbbd8d")*(.75+.25*np.clip((y-18)/60, 0, 1))[..., None])[inside]
    white = Image.new("L", (w*2, h*2), 0); d = ImageDraw.Draw(white)
    for t, at, size in (("BELLWETHER SO", (384, 25), 15), ("BASE 1", (384, 43), 12), ("VOLUME", (346, 150), 11), ("SQUELCH", (432, 150), 11), ("CHANNEL", (254, 92), 10), ("POWER", (178, 150), 10), ("TX", (178, 34), 11), ("RX", (178, 64), 11)):
        d.text((at[0]*2, at[1]*2), t, 235, font(SANS, size*2), anchor="mm")
    for cx in (346, 432):
        for k in range(11): t = (-135+27*k)*pi/180; d.line([(2*(cx+25*sin(t)), 2*(104-25*cos(t))), (2*(cx+29*sin(t)), 2*(104-29*cos(t)))], 210, 2)
    m = np.asarray(white.resize((w, h), Image.BOX), float)/255*(1-.4*smooth(.5, .8, noise(w, h, 24, 433)))
    page = page*(1-m[..., None])+pulp("c9c6b4")*m[..., None]
    dark = Image.new("L", (w*2, h*2), 0); d = ImageDraw.Draw(dark)
    d.arc((2*(254-52), 2*36, 2*(254+52), 2*(140)), 222, 318, 240, 2)
    for k in range(9): t = (-42+10.5*k)*pi/180; d.line([(2*(254+52*sin(t)), 2*(88-52*cos(t))), (2*(254+46*sin(t)), 2*(88-46*cos(t)))], 240, 2)
    d.line([(2*254, 2*78), (2*(254-33), 2*42)], 250, 3); d.text((508, 128), "S", 230, font(SANS, 18), anchor="mm")
    m = np.asarray(dark.resize((w, h), Image.BOX), float)/255
    page = page*(1-.9*m[..., None])
    wear = np.exp(-((x-346)/42)**2-((y-104)/42)**2)+.6*np.exp(-((x-254)/60)**2-((y-118)/20)**2)
    page = page*(1+.28*wear*noise(w, h, 40, 434))[..., None]
    out = {"radio": solid(rubbed(page, .16, 435, "7a7464"))}
    w, h = WANT["speaker"]
    y, x = np.mgrid[0:h, 0:w]
    # Punched sheet with cloth behind it.
    hole = smooth(2.9, 2.2, np.hypot((x+4*((y//8) % 2)) % 8-4, y % 8-4.))
    face = np.ones((h, w, 3))*pulp("5a5c58", .5)*(1+.12*(noise(w, h, 60, 436)-.5))[..., None]
    out["speaker"] = solid(face*(1-.90*hole)[..., None]*(1-.12*np.roll(hole, -1, 0))[..., None])
    return out


def typewriter():
    """Legends of the keys, where the keys stand: office.py cuts them apart."""
    w, h = WANT["keyboard"]
    page = np.ones((h, w, 3))*rgb("1d1d1c")*(1+.3*(noise(w, h, 40, 441)-.5))[..., None]
    rows = ["1234567890-=", "QWERTYUIOP½", "ASDFGHJKL;'", "ZXCVBNM,./"]
    m = Image.new("L", (w*2, h*2), 0); d = ImageDraw.Draw(m)
    for r, row in enumerate(rows):
        for k, c in enumerate(row): d.text((2*(35*(k+.5)), 2*(37*(r+.5))), c, 240, font(SANS, 38), anchor="mm")
    m = np.asarray(m.resize((w, h), Image.BOX), float)/255
    m = m*(1-.7*smooth(.5, .75, noise(w, h, 36, 442)))
    out = {"keyboard": solid(page*(1-m[..., None])+pulp("c9c4b0")*m[..., None])}
    w, h = WANT["keypad"]
    page = np.ones((h, w, 3))*pulp("a59f8c")*(1+.1*(noise(w, h, 50, 443)-.5))[..., None]

    def draw(d):
        for k, (a, b) in enumerate((("1", ""), ("2", "ABC"), ("3", "DEF"), ("4", "GHI"), ("5", "JKL"), ("6", "MNO"), ("7", "PRS"), ("8", "TUV"), ("9", "WXY"), ("*", ""), ("0", "OPER"), ("#", ""))):
            x, y = 19.3+38.7*(k % 3), 18.7+37.5*(k//3)
            put(d, x, y+(4 if b else 0), a, 21, SANS, 245, "mm")
            if b: put(d, x, y-11, b, 8, SANS, 235, "mm")
    out["keypad"] = solid(rubbed(ink(page, draw, "1c1c1c", .9, 444, .35, .3), .2, 445, "6b6250"))
    w, h = WANT["number"]
    out["number"] = solid(ink(paper(w, h, "cfc7ab", 446, .4, 0), lambda d: (put(d, w/2, 13, "BELLWETHER SO", 9, SANS, 230, "mm"), put(d, w/2, 29, "555-0144", 17, TYPE, 240, "mm")), BLACK, .85, 447, .4, .2))
    return out


def signs():
    out = {}
    w, h = WANT["sign_in"]
    page = np.ones((h, w, 3))*pulp("2b2c2a")*(1+.2*(noise(w, h, 90, 451)-.5))[..., None]
    m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m)
    put(d, w/2, 34, "ALL VISITORS SIGN IN", 38, BOLD, 250, "mm"); put(d, w/2, 70, "Bellwether County Sheriff", 19, SANS, 235, "mm")
    m = nd.gaussian_filter(np.asarray(m, float)/255, .5)[..., None]
    out["sign_in"] = solid(rubbed(page*(1-m)+pulp("cfc9b3")*m, .2, 452, "7f7762"))
    w, h = WANT["bell"]
    out["bell"] = solid(rubbed(ink(paper(w, h, "cfc49e", 455, .35, 1), lambda d: (put(d, w/2, 34, "RING ONCE", 34, BOLD, 245, "mm"), put(d, w/2, 72, "A deputy will come.", 18, SANS, 230, "mm")), BLACK, .88, 456, .5, .2), .12, 457))
    w, h = WANT["top"]
    out["top"] = solid(rubbed(ink(paper(w, h, "c6bc99", 461, .5, 0), lambda d: put(d, w/2, h/2, "HANG IT BACK WHERE IT WAS", 17, SANS, 245, "mm"), BLACK, .86, 462, .5, .3), .2, 463))
    w, h = WANT["maker"]
    page = np.ones((h, w, 3))*pulp("8f8c80")*(1+.1*(noise(w, h, 40, 465)-.5))[..., None]
    out["maker"] = solid(ink(page, lambda d: (d.rectangle((4, 4, w-5, h-5), outline=180), put(d, w/2, h/2, "PALOUSE", 21, BOLD, 245, "mm")), "1f1f1f", .85, 466, .4, .2))
    w, h = WANT["badge"]
    page = np.ones((h, w, 3))*pulp("6f6a5a")*(1+.2*(noise(w, h, 50, 467)-.5))[..., None]
    out["badge"] = solid(ink(page, lambda d: (put(d, w/2, 17, "PROPERTY OF", 12, SANS, 230, "mm"), put(d, w/2, 34, "BELLWETHER CO.  0318", 14, SANS, 240, "mm")), "17150f", .85, 468, .4, .3))
    w, h = WANT["mug"]
    page = np.ones((h, w, 3))*pulp("cbc6b6")
    out["mug"] = solid(ink(page, lambda d: (seal(d, 50, 50, 32), put(d, 96, 28, "BELLWETHER", 26, BOLD, 240), put(d, 96, 56, "COUNTY FAIR 1991", 17, SANS, 235)), "2c4552", .85, 470, .5, .5))
    w, h = WANT["sugar"]
    page = paper(w, h, "cfc9b2", 473, .2, 1)
    page = ink(page, lambda d: (d.rectangle((0, 20, w, 104), fill=235), put(d, w/2, 128, "PURE CANE     NET WT 16 OZ", 14, SANS, 230, "mm")), "3d5266", .85, 474, .4, .2)
    m = Image.new("L", (w, h), 0); put(ImageDraw.Draw(m), w/2, 63, "SUGAR", 66, BOLD, 255, "mm")
    m = np.asarray(m, float)[..., None]/255*.92
    out["sugar"] = solid(rubbed(page*(1-m)+pulp("d8d3bf")*m, .12, 475))
    w, h = WANT["creamer"]
    out["creamer"] = solid(rubbed(ink(paper(w, h, "c7a86a", 477, .3, 0), lambda d: (d.rectangle((0, 12, w, 20), fill=230), put(d, w/2, 52, "CREAMER", 32, BOLD, 245, "mm"), put(d, w/2, 88, "Stir. Do not boil.", 14, SANS, 225, "mm")), "4a2a1c", .88, 478, .4, .2), .12, 479))
    return out


# --- Stains and stuffs ------------------------------------------------------

def stuffs():
    out = {}
    w, h = WANT["cork"]
    a = noise(w, h, 11, 501, 4); b = noise(w, h, 6, 502, 3)
    page = pulp("8d6b45", .15)*(.60+.65*a)[..., None]
    page = page*(1-.55*smooth(.66, .78, b))[..., None]*(1+.10*(noise(w, h, 150, 503)-.5))[..., None]
    rng = np.random.default_rng(504); y, x = np.mgrid[0:h, 0:w]
    for _ in range(46): page = page*(1-.8*smooth(1.8, .8, np.hypot(x-rng.uniform(0, w), y-rng.uniform(0, h))))[..., None]
    out["cork"] = solid(page)
    w, h = WANT["worn"]
    # Linoleum gone through to its jute along the edge that people lean on.
    y, x = np.mgrid[0:h, 0:w].astype(float)
    reach = (h-y)/h*.95+.42*(noise(w, h, 120, 511, 5)-.5)*2+.50*(2*abs(x/w-.52))**2.2
    through, black = smooth(.36, .30, reach), smooth(.66, .40, reach)
    jute = .5+.25*(np.sin(x*1.35)*np.sin(y*1.35))+.35*(noise(w, h, 5, 512, 2)-.5)
    page = pulp("7d684a", .1)*(.55+.5*jute)[..., None]*through[..., None]+rgb("2b2a25")*(1-through)[..., None]
    out["worn"] = (np.clip(page, 0, 1), np.clip(.92*through+.42*black*(1-through), 0, 1)*smooth(0, 14, x)*smooth(0, 14, w-1-x)*smooth(0, 6, y))
    for key, seed, r in (("ring_a", 521, 47), ("ring_b", 527, 44)):
        w, h = WANT[key]; one = np.ones((h, w, 3)); got = ring(one, w/2, h/2, r, seed, .62, .2 if key == "ring_a" else .5)
        out[key] = (np.ones((h, w, 3))*rgb("2a1a0e"), np.clip(1.1*(1-got[..., 1]), 0, .75))
    w, h = WANT["burn"]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d = np.hypot((x-w/2)/24., (y-h/2)/8.)+.3*(noise(w, h, 12, 531)-.5)
    out["burn"] = (rgb("120d09")*np.ones((h, w, 3))+rgb("4a2e16")*smooth(.6, 1.1, d)[..., None], .92*smooth(1.35, .7, d))
    w, h = WANT["grime"]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d = np.hypot((x-w/2)/(w*.36), (y-h/2)/(h*.38))
    out["grime"] = (np.ones((h, w, 3))*rgb("2a2219"), np.clip(.42*np.exp(-d*d*1.8)*(.45+1.1*noise(w, h, 26, 536, 5)), 0, .6)*smooth(0, 14, border(w, h)))
    w, h = WANT["scratch"]
    layer = Image.new("L", (w*2, h*2), 0); d = ImageDraw.Draw(layer); rng = np.random.default_rng(541)
    for _ in range(70):
        a, b, t, r = rng.uniform(0, 2*w), rng.uniform(0, 2*h), rng.normal(.1, .5), rng.exponential(60); d.line((a, b, a+r*cos(t), b+r*sin(t)), int(rng.uniform(60, 220)), 1)
    m = np.asarray(layer.resize((w, h), Image.BOX), float)/255
    out["scratch"] = (np.ones((h, w, 3))*pulp("9a968a"), np.clip(m*.8, 0, .7)*smooth(0, 16, border(w, h)))
    w, h = WANT["towel"]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    emboss = np.exp(-((x+y) % 16-8)**2/3)+np.exp(-((x-y) % 16-8)**2/3)
    page = paper(w, h, "d6d2c6", 551, .05, 0)*(1-.07*emboss)[..., None]
    d = np.hypot(x-w*.60, y-h*.42)/(w*.25)+.55*(noise(w, h, 70, 552, 5)-.5)
    page = page*(1-(.50*smooth(1.05, .9, d)+.30*np.exp(-((d-1.)/.035)**2)+.2*smooth(.6, .1, d))[..., None]*np.array([.55, .85, 1.12]))
    page = ring(page, w*.60, h*.42, 34, 7, .4, .1)
    out["towel"] = solid(page)
    w, h = WANT["crumple"]
    page = paper(w, h, "d3cfc0", 561, .1, 0)
    folds = nd.gaussian_filter(np.random.default_rng(562).standard_normal((h, w)), 9); folds = abs(folds/folds.std())
    gy, gx = np.gradient(nd.gaussian_filter(folds, .8)*7)
    page = ink(page, lambda d: [d.line((8, 14+11*k, w-14, 14+11*k), 150) for k in range(10)], "5a6a7a", .4, 563, .5, .4)
    out["crumple"] = solid(page*(1+np.clip(gx+.7*gy, -.5, .5)*.42)[..., None])
    w, h = WANT["ash"]
    y, x = np.mgrid[0:h, 0:w].astype(float); d = np.hypot(x-w/2, y-h/2)/(w/2); f = noise(w, h, 10, 571, 4)
    out["ash"] = (pulp("77736c")*(.35+1.1*f)[..., None], np.clip(smooth(1., .5, d+.6*(noise(w, h, 40, 572)-.5))*.95, 0, 1))
    w, h = WANT["drip"]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    lane = np.zeros((h, w))
    for at, end, wide in ((.3, .9, 4), (.52, .55, 3), (.74, .7, 3)): lane = np.maximum(lane, np.exp(-((x-w*at-3*np.sin(y/30+at*9))/wide)**2)*smooth(end+.06, end-.06, y/h))
    out["drip"] = (np.ones((h, w, 3))*rgb("241509"), .55*lane*smooth(0, 10, y))
    w, h = WANT["nails"]
    y, x = np.mgrid[0:h, 0:w].astype(float); m = np.zeros((h, w)); rng = np.random.default_rng(581)
    for _ in range(9):
        d = np.hypot(x-rng.uniform(10, w-10), y-rng.uniform(8, h-8)); m = np.maximum(m, .95*smooth(2.2, 1.1, d)+.25*np.exp(-(d/5)**2))
    out["nails"] = (np.ones((h, w, 3))*rgb("17130e"), m)
    return out


def build():
    drawn = {"duty": duty(), "map": road_map(), "calendar": calendar(), "signout": signout(), "book": book(), "blotter": blotter(), "clock": clock()}
    drawn |= notices() | forms() | leaflets() | labels() | radio() | typewriter() | signs() | stuffs()
    missing = set(CELLS)-set(drawn)
    if missing: raise SystemExit(f"Not drawn: {sorted(missing)}")
    sheet = np.zeros((SIZE, SIZE, 4)); sheet[..., :3] = .3; sheet[..., 3] = 1
    for key, (page, cover) in drawn.items():
        x, y, w, h = CELLS[key]
        sheet[y:y+h, x:x+w, :3] = page
        sheet[y:y+h, x:x+w, 3] = cover
    rng = np.random.default_rng(7)
    Image.fromarray(np.clip(sheet*255+rng.random(sheet.shape), 0, 255).astype("u1")).save(OUT, compress_level=9)
    print(f"{OUT.relative_to(ROOT)}  {SIZE}x{SIZE}  {OUT.stat().st_size/1e6:.2f} MB  filled to {max(y+h for _, y, _, h in CELLS.values())}")


if __name__ == "__main__":
    build()
