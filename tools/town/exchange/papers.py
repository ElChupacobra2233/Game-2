"""Printed matter of the old exchange: the night sheet of 1965, the empty form, the
photograph of the bunkhouse, the small prints on one sheet and the painted sign.

Run with numpy, scipy, Pillow and mitsuba: python3 tools/town/exchange/papers.py
Names may follow, to make only some: sheet65 blank_form bunkhouse prints sign.
Writes to game/town/exchange/papers. blank_form(width) gives the same form, empty
and new, to anybody who imports this file.

sign.png covers 1.23 by .62 m of the wall, with its middle at x 1.49, y 1.88 of
PLAN.md. Its alpha is the paint. In prints.png alpha is the outline of each thing.
"""
import json
from math import cos, pi, sin
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path[:0] = [str(HERE), str(ROOT/"tools/station")]
from hall_papers import border, ink, noise, paper, rgb, rubbed, smooth
from room_papers import middle, struck
from wing_letters import engrave, span
from hand import graphite, write

OUT = ROOT/"game/town/exchange/papers"
LIB, URW = "/usr/share/fonts/truetype/liberation/", "/usr/share/fonts/opentype/urw-base35/"
SERIF, SANS, TYPE = LIB+"LiberationSerif-Bold.ttf", LIB+"LiberationSans-Bold.ttf", LIB+"LiberationMono-Regular.ttf"
ITALIC, NARROW = LIB+"LiberationSerif-Italic.ttf", URW+"NimbusSansNarrow-Bold.otf"
face = ImageFont.truetype

# ---- the form. All its measures are for a page of 1700 by 2200, 200 dots to the inch.
PAGE = (1700, 2200)
LEFT, RIGHT, TOP, HEAD, ROW = 86, 1614, 566, 74, 196
COLUMNS = [LEFT, 186, 436, 926, 1248, RIGHT]
HEADS = ["NO.", "TIME", "NAME", "WHERE", "HANDED OVER TO"]
FOOT = TOP+HEAD+6*ROW
BLACK, RED = "2a2420", "6d261c"


def spaced(d, x, y, text, f, by, fill=255):
    """A line set around x with extra room between its letters."""
    wide = sum(f.getlength(c)+by for c in text)-by
    x -= wide/2
    for c in text:
        d.text((x, y), c, fill, f, anchor="ls")
        x += f.getlength(c)+by


def form(k=1.):
    """The two plates of the form, black and red, as masks from 0 to 1."""
    w, h, z = round(PAGE[0]*k), round(PAGE[1]*k), 2
    out = []
    for plate in ("black", "red"):
        page = Image.new("L", (w*z, h*z), 0)
        d, s = ImageDraw.Draw(page), k*z
        line = lambda a, b, c, e, t, tone=255: d.rectangle(((a-t/2)*s, (b-t/2)*s, (c+t/2)*s, (e+t/2)*s), fill=tone)
        f = lambda name, size: face(name, round(size*s))
        mid = (LEFT+RIGHT)/2*s
        if plate == "red":
            spaced(d, mid, 158*s, "BELLWETHER TELEPHONE EXCHANGE", f(SANS, 47), 15*s)
            spaced(d, mid, 2100*s, "ENTER EACH CALL IN ORDER RECEIVED.  CLEAR IN THE SAME ORDER.", f(SANS, 27), 5.2*s)
        else:
            spaced(d, mid, 290*s, "NIGHT SHEET", f(SERIF, 124), 7*s)
            line(LEFT, 338, RIGHT, 338, 6); line(LEFT, 348, RIGHT, 348, 2)
            for x, word, a, b in ((LEFT+4, "DATE", 200, 900), (926, "OPERATOR", 1132, RIGHT)):
                d.text((x*s, 480*s), word, 255, f(NARROW, 38), anchor="ls")
                line(a, 484, b, 484, 2, 230)
            line(LEFT, TOP, RIGHT, FOOT, 5)
            d.rectangle(((LEFT+2.5)*s, (TOP+2.5)*s, (RIGHT-2.5)*s, (FOOT-2.5)*s), fill=0)
            for x in COLUMNS[1:-1]: line(x, TOP, x, FOOT, 2.4, 240)
            line(LEFT, TOP+HEAD, RIGHT, TOP+HEAD, 4)
            for i in range(1, 6): line(LEFT, TOP+HEAD+i*ROW, RIGHT, TOP+HEAD+i*ROW, 2.4, 240)
            for i, word in enumerate(HEADS):
                spaced(d, (COLUMNS[i]+COLUMNS[i+1])/2*s, (TOP+52)*s, word, f(NARROW, 39), 2.2*s)
            for i in range(6):
                d.text(((COLUMNS[0]+COLUMNS[1])/2*s, (TOP+HEAD+i*ROW+128)*s), str(i+1), 255, f(SERIF, 78), anchor="ms")
            y = FOOT+96
            for x, word, a, b in ((LEFT+4, "RELIEVED BY", 322, 1060), (1100, "TIME", 1196, RIGHT)):
                d.text((x*s, y*s), word, 255, f(NARROW, 38), anchor="ls")
                line(a, y+4, b, y+4, 2, 230)
            d.text((LEFT*s, 2150*s), "B.T.E.   6-N", 235, f(NARROW, 24), anchor="ls")
            d.text((RIGHT*s, 2150*s), "3 / 61", 235, f(NARROW, 24), anchor="rs")
        out.append(np.asarray(page.resize((w, h), Image.BOX), float)/255)
    return out


def pressed(page, mask, tint, strength, seed, wear=.2):
    """Letterpress: even in the letters, a little fuller at their rims, starved in places."""
    h, w = mask.shape
    k = w/PAGE[0]
    m = nd.gaussian_filter(mask, .7*k)
    rim = np.clip(m-nd.gaussian_filter(m, 3.*k), 0, 1)
    m = m*(1-wear*smooth(.50, .80, noise(w, h, 60*k, seed, 5)))*(.93+.12*rim)
    return page*(1-strength*np.clip(m, 0, 1)[..., None]*(1-rgb(tint)))


def stock(w, h, tint, seed):
    """New bond: flat, with a trace of cloud when one looks for it."""
    rng = np.random.default_rng(seed)
    cloud = nd.gaussian_filter(rng.normal(0, 1, (h, w)), 7*w/1700)
    fibre = nd.gaussian_filter(rng.normal(0, 1, (h, w)), (.6, 1.6))
    page = rgb(tint)*np.ones((h, w, 3))
    return page*(1+.0025*cloud/cloud.std()+.006*fibre/fibre.std())[..., None]


def blank_form(width=1700):
    """The form as it comes off the pad."""
    k = width/PAGE[0]
    black, red = form(k)
    h, w = black.shape
    page = stock(w, h, "ece6d3", 7)
    page = pressed(page, black, BLACK, .90, 12, .10)
    page = pressed(page, red, RED, .88, 13, .10)
    return Image.fromarray(np.uint8(np.clip(page, 0, 1)*255+.5))


def stroke(page, mask, tint, strength):
    return page*(1-strength*mask[..., None]*(1-rgb(tint)))


ACCENT = (828, 706)
CALLS = [("00:38", "Tomás Ríos"), ("00:39", "Pete Ames"), ("00:41", "Wesley Du"), ("00:42", "Joe Lim"), ("00:44", "Manny Romero"), ("00:46", "Glen Yates")]
NIB = "161c33"
# The last column was filled in later, and not by one person.
SOMEBODY = [
    dict(tint="17203c", pen="nib", size=46, slant=.24, strength=.95),
    dict(tint="1f3f8c", pen="fine", size=43, slant=.10, strength=.93, other="ybd", wide=1.02, fat=1.12),
    dict(tint="3a3836", pen="pencil", size=45, slant=.30, strength=.84, other="s", wide=.94),
    dict(tint="1f5238", pen="nib", size=47, slant=.16, strength=.90, other="me", wide=.96, tall=.90),
    dict(tint="76502f", pen="nib", size=44, slant=.36, strength=.80, other="y", wide=.98, tall=1.12),
    dict(tint="191817", pen="ball", size=42, slant=.02, strength=.95, other="ysbdemo", wide=1.04, gap=.05, fat=1.05),
]


def sheet65():
    w, h = PAGE
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    rng = np.random.default_rng(1965)
    page = stock(w, h, "ddd1b0", 65)
    page *= (1+.085*(noise(w, h, 620, 66, 5)-.5))[..., None]*(1+(noise(w, h, 420, 67)[..., None]-.5)*np.array([.02, .05, .11]))
    edge = border(w, h)+26*(noise(w, h, 150, 68)-.5)
    page *= 1-(.17*np.exp(-np.clip(edge, 0, None)/12.)+.10*np.exp(-np.clip(edge, 0, None)/170.))[..., None]*np.array([.55, .78, 1.])
    # Foxing, few and small.
    for _ in range(60):
        a, b, r = rng.uniform(0, w), rng.uniform(0, h), rng.gamma(1.6, 1.3)+.9
        x0, x1, y0, y1 = [int(np.clip(v, 0, m)) for v, m in ((a-5*r, w), (a+5*r, w), (b-5*r, h), (b+5*r, h))]
        spot = np.exp(-((x[y0:y1, x0:x1]-a)**2+(y[y0:y1, x0:x1]-b)**2)/(2*r*r))*rng.uniform(.08, .26)
        page[y0:y1, x0:x1] *= 1-spot[..., None]*np.array([.45, .72, .95])

    # Water has stood in the lower left corner and drawn the brown out to its rim.
    reach = np.hypot(x*1.0+30, (h-y)*1.12+40)+70*(noise(w, h, 300, 71, 5)-.5)+16*(noise(w, h, 60, 72)-.5)
    wet = smooth(392, 380, reach)
    tide = np.exp(-np.clip(388-reach, 0, None)/13.)*(reach < 388)+np.exp(-np.clip(reach-388, 0, None)/2.4)*(reach >= 388)
    inner = np.exp(-np.abs(reach-286)/5.)*.30
    black, red = form()
    page = pressed(page, black, BLACK, .86, 81, .13)
    page = pressed(page, red, RED, .80, 82, .15)
    page *= 1-(wet*.055+tide*.24*(.55+.9*noise(w, h, 130, 73))+inner*.25)[..., None]*np.array([.42, .80, 1.15])

    shape = (h, w)
    feet = [TOP+HEAD+i*ROW+132 for i in range(6)]
    hand = lambda text, at, size, seed, **more: write(shape, text, at, size, seed=seed, **more)
    mine = hand("Nov. 16, 1965", (226, 474), 44, 3)
    mine = np.maximum(mine, hand("J.P.", (1176, 474), 45, 4, fat=1.05))
    accents = np.zeros(shape)
    for i, (time, name) in enumerate(CALLS):
        wide = COLUMNS[3]-COLUMNS[2]-44
        mine = np.maximum(mine, hand(time, (COLUMNS[1]+18, feet[i]+rng.normal(0, 4)), 46, 20+i, room=208, fat=1.02, rise=rng.normal(0, .010)))
        mine = np.maximum(mine, hand(name, (COLUMNS[2]+20, feet[i]+rng.normal(0, 4)), 50, 41+i, room=wide, fat=1.0, rise=rng.normal(.004, .008)))
    mine = np.maximum(mine, hand("Fir Bend,", (COLUMNS[3]+20, feet[0]-38), 36, 60, room=262))
    mine = np.maximum(mine, hand("bunkhouse", (COLUMNS[3]+20, feet[0]+42), 36, 61, room=270))
    # Ditto marks: pairs at first, then only a stroke on either side, then she was in a hurry.
    for i, (text, dx, size) in enumerate([('"  "', 70, 48), ('"  "', 84, 42), ('"', 140, 54), ('"  "', 60, 45), ('"', 128, 44)], 1):
        mine = np.maximum(mine, hand(text, (COLUMNS[3]+dx, feet[i]+rng.normal(12, 7)), size, 70+i, slant=.12+.05*i, fat=1.05, loose=.06))
    page = stroke(page, np.clip(mine*(1-.10*noise(w, h, 90, 85)), 0, 1), NIB, .95)
    for i, how in enumerate(SOMEBODY):
        how = dict(how); tint, strength = how.pop("tint"), how.pop("strength")
        size = how.pop("size")
        at = (COLUMNS[4]+26+rng.uniform(0, 12), feet[i]+rng.normal(0, 7))
        m = hand("somebody", at, size*.93, 90+i, room=292, rise=rng.normal(.012, .02), **how)
        if how["pen"] == "pencil": m = graphite(m, 97)
        page = stroke(page, m, tint, strength)
    # The mark on the I, asked for by the caller, in when the ink of the name was dry.
    mark = write(shape, "'", ACCENT, 50, seed=8, slant=.1, fat=1.5)
    page = stroke(page, mark, "0f1322", .97)
    return handled(page, x, y)


def handled(page, x, y):
    """One fold, one cup, and the hands of some years."""
    h, w = page.shape[:2]
    # The fold: the upper half leans back from the light, the lower towards it. The crease has lost its ink.
    d = y-(1103+.004*(x-w/2)+2.2*(noise(w, h, 260, 91)-.5))
    page *= (1+np.where(d < 0, -.050*np.exp(d/70.), .034*np.exp(-np.abs(d)/110.)))[..., None]
    worn = np.exp(-(d/1.5)**2)*smooth(.38, .62, noise(w, h, 26, 92, 4))
    page = page*(1-.60*worn[..., None])+rgb("d8ceb4")*.60*worn[..., None]
    page *= (1-.20*np.exp(-((d-2.6)/1.5)**2)-.07*np.exp(-((d+3)/2.)**2))[..., None]
    # The cup stood there twice, the second time drier.
    for a, b, r, deep, seed in ((1286, 1968, 322/2, 1., 93), (1303, 1957, 322/2, .32, 94)):
        ang = np.arctan2(y-b, x-a)
        q = np.hypot(x-a, y-b)-r-2.2*np.sin(2*ang+1)-1.2*np.sin(5*ang)
        part = np.clip(.62+.46*np.sin(ang*1.+seed)+.30*np.sin(ang*3.+2.), .0, 1)*(.55+.9*noise(w, h, 90, seed))
        rim = np.exp(-np.clip(q, 0, None)/1.5)*np.exp(-np.clip(-q, 0, None)/5.5)+.30*np.exp(-((q+11)/3.)**2)
        page *= 1-(deep*(.27*rim*part+.022*(q < 0)))[..., None]*np.array([.48, .82, 1.15])
    # Thumbs at the right edge and the foot, soft dents across the sheet.
    grey = .06*np.exp(-(((x-1655)/70)**2+((y-1330)/110)**2))+.08*np.exp(-(((x-900)/170)**2+((y-2170)/60)**2))
    page *= 1-(grey*(.4+1.2*noise(w, h, 40, 95, 5)))[..., None]
    dent = nd.gaussian_filter(np.random.default_rng(96).normal(0, 1, (h//4, w//4)), (14, 30))
    dent = np.asarray(Image.fromarray((dent/dent.std()).astype("f")).resize((w, h), Image.BICUBIC))
    page *= (1+.011*dent)[..., None]
    return page


# ---- the painted sign, in the letters of the photograph
FLARE = .055


def stem(d, x, a, b, w=.185):
    """Upright from a to b with the small hollow feet of the painter's alphabet."""
    e, t, m = FLARE, .035, .09
    left = [(x-e, a), (x-e, a+t), (x-.012, a+m), (x+.004, (a+b)/2), (x-.012, b-m), (x-e, b-t), (x-e, b)]
    d(left+[(2*x+w-p, q) for p, q in left[::-1]])


def arms(d, x, wide, high, tall=1., low=0.):
    """Arm of an E, L or T that ends in a spur, pointing down (tall) or up."""
    s = -1 if tall > .6 else 1
    y = tall
    d([(x, y), (x+wide, y), (x+wide+.018, y+s*.20), (x+wide-.03, y+s*.19), (x+wide-.085, y+s*high), (x, y+s*high)])


def bowl(d, x, wide, a, b, thick=.165, thin=.095, start=-90, hollow=False):
    q = np.linspace(-pi/2, pi/2, 40)
    f = .30
    cy, ry = (a+b)/2, (b-a)/2
    out = [(x+f*wide+(1-f)*wide*np.sign(cos(t))*abs(cos(t))**.80, cy+ry*np.sign(sin(t))*abs(sin(t))**.88) for t in q]
    inn = [(x+f*wide+((1-f)*wide-thick)*np.sign(cos(t))*abs(cos(t))**.80, cy+(ry-thin)*np.sign(sin(t))*abs(sin(t))**.88) for t in q]
    d([(x, a)]+out+[(x, b), (x, b-thin)]+inn[::-1]+[(x, a+thin)])


def letter(c, d):
    """Draws into unit height, returns nothing: the widths are those of the photograph."""
    if c in "BEFLPRH": stem(d, .055, 0, 1)
    if c == "E":
        arms(d, .10, .46, .10, 1.); arms(d, .10, .48, .11, 0.)
        d([(.2, .46), (.38, .46), (.445, .40), (.445, .63), (.38, .565), (.2, .565)])
    if c == "L": arms(d, .10, .46, .115, 0.)
    if c == "H":
        stem(d, .37, 0, 1); d([(.2, .455), (.42, .455), (.42, .56), (.2, .56)])
    if c == "T":
        stem(d, .215, 0, .97)
        d([(.0, 1), (.62, 1), (.635, .80), (.585, .81), (.53, .895), (.09, .895), (.035, .81), (-.015, .80)])
    if c == "B": bowl(d, .08, .50, .47, 1., .15); bowl(d, .08, .57, 0, .565, .165)
    if c == "P": bowl(d, .08, .53, .40, 1.)
    if c == "R":
        bowl(d, .08, .52, .455, 1.)
        d([(.27, .50), (.44, .50), (.56, .16), (.60, .05), (.665, .035), (.665, -.02), (.48, -.02), (.42, .10)])
    if c == "O":
        q = np.linspace(0, 2*pi, 90)
        ring = lambda a, b, p: [(.30+a*np.sign(cos(t))*abs(cos(t))**p, .5+b*np.sign(sin(t))*abs(sin(t))**p) for t in q]
        d(ring(.30, .515, .86)); d(ring(.135, .405, .86), 0)
    if c == "N":
        d([(.045, 1), (.22, 1), (.60, .06), (.60, 0), (.46, 0), (.115, .80)])
        for x, a, b in ((.055, 0, 1), (.49, 0, 1)):
            d([(x, a), (x+.09, a), (x+.09, b), (x, b)])
        d([(.0, 0), (.20, 0), (.20, .035), (.145, .09), (.055, .09), (.0, .035)]); d([(.0, 1), (.2, 1), (.2, .9), (.055, .9), (.0, .965)])
        d([(.43, 1), (.635, 1), (.635, .965), (.58, .91), (.49, .91), (.43, .965)])
    if c == "W":
        d([(.03, 1), (.215, 1), (.385, .30), (.335, .0), (.255, 0)]); d([(.425, 1), (.60, 1), (.79, .26), (.72, 0), (.64, 0)])
        d([(.335, 0), (.255, 0), (.41, .80), (.50, .80), (.50, .72)]); d([(.72, 0), (.64, 0), (.835, 1), (.955, 1)])
        for a, b in ((-.02, .27), (.375, .655), (.775, 1.0)): d([(a, 1), (b, 1), (b, .965), (b-.055, .915), (a+.055, .915), (a, .965)])
        for a in (.215, .60): d([(a, 0), (a+.18, 0), (a+.18, .03), (a+.12, .08), (a+.05, .08), (a, .03)])


# Left edge, right edge of each letter and the two lines, measured in the photograph at six dots to its one.
SIGN = [("BELLWETHER", 97, 288, [78, 232, 378, 512, 622, 838, 975, 1125, 1270, 1397], [203, 340, 480, 612, 812, 948, 1092, 1236, 1370, 1522]),
        ("TELEPHONE", 398, 577, [168, 322, 463, 608, 750, 900, 1045, 1193, 1350], [288, 430, 568, 710, 862, 1008, 1157, 1307, 1452])]
SIGN_K, SIGN_X, SIGN_Y = 1.30, 86-78*1.30+2, 195-97*1.30


def sign():
    """Painted letters, black once. Alpha is what thirty-two years of rain have left of them."""
    w, h, z = 2048, 1024, 3
    page = Image.new("L", (w*z, h*z), 0)
    pen = ImageDraw.Draw(page)
    r = np.random.default_rng(33)
    for text, top, foot, lefts, rights in SIGN:
        for c, a, b in zip(text, lefts, rights):
            pts = []
            letter(c, lambda p, fill=255: pts.append((np.array(p, float), fill)))
            lo, hi = min(p[:, 0].min() for p, _ in pts), max(p[:, 0].max() for p, _ in pts)
            lean, dy = r.normal(0, .006), r.normal(0, 1.)
            for p, fill in pts:
                y = foot-p[:, 1]*(foot-top)+dy
                x = a+(p[:, 0]-lo)/(hi-lo)*(b-a)+lean*(foot-y)
                pen.polygon([((u*SIGN_K+SIGN_X)*z, (v*SIGN_K+SIGN_Y)*z) for u, v in zip(x, y)], fill=fill)
    m = np.asarray(page.resize((w, h), Image.BOX), float)/255
    # A brush on concrete: the edge follows the grain of the block.
    y, x = np.mgrid[0:h, 0:w].astype(float)
    grit = nd.gaussian_filter(r.normal(0, 1, (h, w)), 1.6); grit /= grit.std()
    lump = nd.gaussian_filter(r.normal(0, 1, (h, w)), 5.); lump /= lump.std()
    m = nd.map_coordinates(m, [y+.9*lump+.7*grit, x+.9*np.roll(lump, 99, 0)+.7*np.roll(grit, 50, 1)], order=1)
    m = nd.gaussian_filter(m, .8)
    inside = nd.gaussian_filter(m, 9)
    # Pores that the brush never filled, grains the rain has washed bare, flakes, and runs of rain.
    bare = smooth(1.25, 2.1, grit+.55*lump+1.1*(noise(w, h, 240, 34, 5)-.5)*2)
    flake = noise(w, h, 74, 35, 6)
    lost = smooth(.735, .80, flake+.10*(1-inside)*(m > .02)+.035*grit)
    run = nd.gaussian_filter(r.normal(0, 1, (1, w)), (0, 5))[0]; run /= run.std()
    runs = smooth(1.1, 2.6, run[None]+1.2*(noise(w, h, 320, 36)-.5))*.16
    thin = .92-.42*noise(w, h, 420, 37, 5)
    a = m*thin*(1-.72*bare)*(1-.90*lost)*(1-runs)
    # What was washed off has run down the wall below each letter.
    wash = np.zeros((h, w)); hold = np.zeros(w)
    for k in range(h):
        hold = np.maximum(hold*.9925, m[k]*np.clip(run*.3+.35, 0, 1))
        wash[k] = hold
    wash = nd.gaussian_filter(wash, (3, 2.2))*(1-m)*.085*(1-.5*bare)
    a = np.clip(a+wash, 0, 1)
    tone = rgb("2b2a28")*(1+.35*(noise(w, h, 160, 38)[..., None]-.4))+.02*grit[..., None]
    return np.dstack([np.clip(tone, 0, 1), a])


# ---- small prints, all on one sheet
STRIPS = ["FIR BEND", "DISPATCH", "MILL ORCHARDS", "LOWER ORCHARDS", "PACKING CO.", "GRANGE HALL", "COUNTY HOSPITAL", "SHERIFF", "SCHOOL", "RIDGE CUT", "QUARRY BRIDGE",
          "CIDER BRIDGE", "NORTH FORK", "SOUTH FORK", "FROST CREEK", "BELL CREEK", "HIGH PASTURES", "TIMBER CLAIM", "MASON HEIGHTS", "CEMETERY RD.", "FOREST RD.", "PINE COULEE", "HIGH BENCH", "DAM"]
NAMES = ["J. PARR", "R. ROWE", "M. LINDGREN", "D. OAKES", "E. TVEIT", "B. HALVORSEN", "L. PRUITT", "V. STROUD", "G. KOSKI", "N. BRANDT", "I. SEVERN", "H. MCCABE"]
key = lambda text: "".join(c if c.isalnum() else "_" for c in text.lower()).strip("_").replace("__", "_")
WANT = {"key_plate": (512, 288), "tag_0009": (160, 196), "card": (440, 312)}
WANT |= {"dial": (360, 360), "clock_plate": (288, 72)}
WANT |= {f"strip_{key(t)}": (330, 46) for t in STRIPS}
WANT |= {f"fir_{i}": (54, 46) for i in range(1, 7)}
WANT |= {f"name_{key(t.split()[-1])}": (290, 116) for t in NAMES}
WANT |= {f"position_{i}": (92, 72) for i in range(1, 13)}

# The six in the player's own pencil, in the order they were written down.
MEN = ["Ríos", "Ames", "Du", "Lim", "Romero", "Yates"]
WANT |= {f"pencil_{i}": (270, 72) for i in range(1, 7)}


def places(want, wide=2048, gap=6):
    """Shelves, tallest first. The same list always gives the same places."""
    out, x, y, tall = {}, gap//2, gap//2, 0
    for k in sorted(want, key=lambda k: (k.startswith("pencil"), -want[k][1])):
        w, h = want[k]
        if x+w+gap//2 > wide: x, y, tall = gap//2, y+tall+gap, 0
        out[k] = (x, y, w, h); x += w+gap; tall = max(tall, h)
    return out, y+tall+gap//2


def lit(height, strength=.5):
    """Shading of a low relief under a lamp from the upper left."""
    gy, gx = np.gradient(height)
    return 1+strength*np.clip((-gx-gy*1.4), -1.4, 1.4)*-1.


def rounded(w, h, r, inset=0.):
    z = 4
    im = Image.new("L", (w*z, h*z), 0)
    ImageDraw.Draw(im).rounded_rectangle((inset*z, inset*z, (w-inset)*z-1, (h-inset)*z-1), r*z, fill=255)
    return np.asarray(im.resize((w, h), Image.BOX), float)/255


def disc(w, h, x, y, r):
    b, a = np.mgrid[0:h, 0:w]
    return np.clip(r-np.hypot(a+.5-x, b+.5-y)+.5, 0, 1)


def key_plate():
    """Black laminate with a white core, cut through by the letters. Four slotted screws."""
    w, h = WANT["key_plate"]
    lines = [("ALL VALLEY", w/2, 121, 50, 8.6, "m"), ("NOT WHILE A LINE IS HELD.", w/2, 180, 23, 3.7, "m"), ("CLEAR IN ORDER RECEIVED.", w/2, 226, 23, 3.7, "m")]
    cut = engrave(w, h, lines, .25, 5)
    n = noise(w, h, 130, 401)
    page = np.ones((h, w, 3))*rgb("191817")*(1+.5*(n-.5))[..., None]
    page += .030*noise(w, h, 30, 402)[..., None]*np.array([1, .96, .86])
    bevel = rounded(w, h, 9)-rounded(w, h, 7, 5)
    core = np.clip(cut+bevel*.86, 0, 1)
    dirt = 1-.34*smooth(.40, .75, noise(w, h, 24, 403, 4))
    page = page*(1-core[..., None])+rgb("cfc6ab")*dirt[..., None]*core[..., None]
    deep = nd.gaussian_filter(cut, .8)
    page *= (1-.42*np.clip(deep-np.roll(deep, (2, 2), (0, 1)), 0, 1)*cut)[..., None]
    page += (.05*np.clip(np.roll(deep, (2, 2), (0, 1))-deep, 0, 1)*(1-cut))[..., None]
    r = np.random.default_rng(404)
    from room_papers import scored
    page += (.10*scored(w, h, 405, 60, .5, .7, 34)*(1-core))[..., None]
    for a, b in ((22, 22), (w-22, 22), (22, h-22), (w-22, h-22)):
        s = disc(w, h, a, b, 9.5)
        yy, xx = np.mgrid[0:h, 0:w]; q = r.uniform(0, pi)
        slot = np.clip(1.8-np.abs((xx-a)*sin(q)-(yy-b)*cos(q)), 0, 1)*disc(w, h, a, b, 8.2)
        dome = .72-.30*((xx-a)+(yy-b))/19
        metal = rgb("8d7443")*np.clip(dome, .3, 1.2)[..., None]*(1-.85*slot[..., None])
        page *= (1-.6*disc(w, h, a+1, b+1.5, 11.5))[..., None]
        page = page*(1-s[..., None])+metal*s[..., None]
    return page, rounded(w, h, 9)


def scrap(w, h, tint, seed, tide=False):
    """A slip of card that has yellowed in the dark: browned rim, a few specks, perhaps one tide mark."""
    page = stock(w, h, tint, seed)*(1+.10*(noise(w, h, 150, seed+1)-.5))[..., None]
    edge = border(w, h)+5*(noise(w, h, 30, seed+2)-.5)
    page *= 1-(.22*np.exp(-np.clip(edge, 0, None)/7.))[..., None]*np.array([.55, .78, 1.])
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    for _ in range(r.poisson(w*h/9000)):
        a, b, q = r.uniform(0, w), r.uniform(0, h), r.uniform(.7, 2.)
        page *= 1-(r.uniform(.08, .3)*np.exp(-((x-a)**2+(y-b)**2)/(2*q*q)))[..., None]*np.array([.6, .8, 1.])
    if tide:
        q = np.hypot(x-r.choice([-.05, 1.05])*w, (y-h)*1.3)/(.42*w)+.25*(noise(w, h, 110, seed+3)-.5)
        page *= 1-(.05*smooth(1., .97, q)+.15*np.exp(-np.abs(q-.99)/.012))[..., None]*np.array([.5, .8, 1.1])
    return page


def strip(text, i):
    """Typed on ledger paper, cut with scissors, slid under the glass of the jack row."""
    w, h = WANT["strip_"+key(text)]
    tint = ["cdbf97", "c6b88f", "d1c5a2", "bfae82"][i % 4]
    page = scrap(w, h, tint, 500+7*i, i % 7 == 5)
    r = np.random.default_rng(560+i)
    if i in (6, 13, 17, 20):    # Lettered with a pen by whoever was on that night.
        big = engrave(w, h, [(text, 22, 33, min(21, 284/span(text)), 2.9)], .55, 570+i)
        page = stroke(page, big*(.8+.25*noise(w, h, 30, 575+i)), "1c2440", .88)
    else:
        size = 34 if len(text) < 14 else 32
        f = face(LIB+"LiberationMono-Bold.ttf", size)
        wide = sum(f.getlength(c) for c in text)
        x = 22 if i > 1 else (w-wide)/2
        page = struck(page, (x+r.uniform(-3, 3), (h-size*1.15)/2+r.uniform(-1.5, 1)), text, f, "201d1b", 580+i, .95, .5)
    grey = smooth(.5, .8, noise(w, h, 120, 590+i))*.12
    page *= (1-grey-.25*np.exp(-border(w, h)/2.5))[..., None]
    return page, np.ones((h, w))


def dial():
    """White enamel gone yellow: a clock that others are set by, so every minute has its line."""
    w, h = WANT["dial"]
    z = 4
    im = Image.new("L", (w*z, h*z), 0); d = ImageDraw.Draw(im)
    m, r = w*z/2, w*z/2
    turn = lambda a, k: (m+k*r*sin(a), m-k*r*cos(a))
    for i in range(60):
        a = i*pi/30
        d.line([turn(a, .94), turn(a, .84 if i % 5 == 0 else .895)], 255, int(z*(3.4 if i % 5 == 0 else 1.2)))
    for k in (.945, .89): d.ellipse((m-k*r, m-k*r, m+k*r, m+k*r), outline=255, width=int(z*.9))
    f = face(SERIF, int(43*z))
    for i in range(1, 13):
        x, y = turn(i*pi/6, .685)
        d.text((x, y), str(i), 255, f, anchor="mm")
    spaced(d, m, m+.36*r, "MASTER CLOCK", face(SANS, 9*z), 2*z)
    mask = np.asarray(im.resize((w, h), Image.LANCZOS), float)/255
    n = noise(w, h, 120, 701)
    page = np.ones((h, w, 3))*rgb("d8cfb4")*(1+.10*(n-.5))[..., None]
    b, a = np.mgrid[0:h, 0:w]
    far = np.hypot(a+.5-w/2, b+.5-h/2)/(w/2)
    page *= 1-(.30*smooth(.78, 1.02, far)*(.6+.8*noise(w, h, 40, 702)))[..., None]*np.array([.7, .9, 1.2])
    page = stroke(page, mask, "1c1a18", .94)
    return page, np.ones((h, w))


def clock_plate():
    w, h = WANT["clock_plate"]
    mask = engrave(w, h, [("BELLWETHER TELEPHONE", w/2, 32, 15, 2.6, "m"), ("ALL CLOCKS FOLLOW THIS ONE", w/2, 54, 10, 1.7, "m")], .2, 711)
    page = np.ones((h, w, 3))*rgb("8f7642")*(1+.3*(noise(w, h, 60, 712)-.5))[..., None]
    return stroke(page, mask, "1c1712", .9), np.ones((h, w))


def number(i, name, size, black=False):
    """Ivorine button with a filled numeral."""
    w, h = WANT[name]
    page = np.ones((h, w, 3))*rgb("cfc3a0")*(1+.14*(noise(w, h, 50, 610+i)-.5))[..., None]
    k = size
    mask = engrave(w, h, [(str(i), w/2, h/2+k/2, k, k*.165, "m")], .2, 620+i)
    page = stroke(page, mask*(1-.25*smooth(.55, .8, noise(w, h, 14, 630+i))), "1a1816", .93)
    edge = border(w, h)
    page *= (1-.35*np.exp(-edge/2.2))[..., None]
    page *= 1-(.20*smooth(.5, .85, noise(w, h, 34, 640+i)))[..., None]*np.array([.6, .8, 1.])
    return page, rounded(w, h, 6 if h > 60 else 4)


def tag():
    """Lead, the size of a half dollar, with an ear for the wire. The figures were struck one by one."""
    w, h = WANT["tag_0009"]
    body = np.maximum(disc(w, h, w/2, 116, 76), disc(w, h, w/2, 27, 23))
    neck = np.zeros((h, w)); neck[27:60, w//2-23:w//2+23] = 1
    body = np.clip(np.maximum(body, nd.gaussian_filter(neck, .6))-disc(w, h, w/2, 25, 9.5), 0, 1)
    figures = np.zeros((h, w))
    r = np.random.default_rng(700)
    for k, c in enumerate("0009"):
        one = Image.fromarray(np.uint8(255*engrave(w, h, [(c, w/2, 136, 44, 6.4, "m")])))
        one = one.rotate(r.normal(0, 3.), Image.BICUBIC, center=(w/2, 116))
        figures = np.maximum(figures, nd.shift(np.asarray(one, float)/255, (r.normal(0, 1.8), (k-1.5)*32), order=1)*r.uniform(.85, 1.))
    low = nd.gaussian_filter(figures, 1.3)
    dents = nd.gaussian_filter(r.normal(0, 1, (h, w)), 5.); dents /= dents.std()
    fine = nd.gaussian_filter(r.normal(0, 1, (h, w)), .8); fine /= fine.std()
    height = 3.2*nd.gaussian_filter(body, 2.2)-2.7*low+.55*dents+.05*fine
    # The blow has pushed up a rim around every figure.
    height += .9*np.clip(nd.gaussian_filter(figures, 4.)-low, 0, 1)
    shade = np.clip(lit(-height, .52), .25, 1.9)
    page = rgb("6d6c67")*shade[..., None]*(1+.20*(noise(w, h, 40, 701)-.5))[..., None]
    page *= (1-.62*low)[..., None]
    white = smooth(.56, .74, noise(w, h, 26, 702, 5))*(1-low)*.34      # Bloom of old lead.
    page = page*(1-white[..., None])+rgb("a8a69b")*white[..., None]
    page *= 1-(.35*smooth(.55, .8, noise(w, h, 60, 703)))[..., None]*np.array([.6, .8, 1.])
    return np.clip(page, 0, 1), body


def name_card(text, i):
    """Card over a hook, typed or written by its owner, in a holder of thin brass."""
    w, h = WANT["name_"+key(text.split()[-1])]
    page = scrap(w, h, ["cbbd98", "c3b48c", "d0c4a3", "bcab80", "c7ba92"][i % 5], 800+11*i, i % 4 == 1)
    r = np.random.default_rng(810+i)
    if i in (3, 6, 10):
        said = {3: "D. OAKES", 6: "L. PRUITT", 10: "I. SEVERN"}[i]
        size = min(33, 205/span(said)); wide = span(said)*size
        m = engrave(w, h, [(said, (w-wide)/2+r.uniform(-6, 6), 58+size/2, size, [4.4, 3.9, 4.8][i % 3])], 1.1, 830+i)
        page = stroke(page, m*(.86+.2*noise(w, h, 40, 835+i)), ["1b2340", "23201d", "2c3a63"][i % 3], .9)
    else:
        f = face(LIB+"LiberationMono-Bold.ttf", 40 if len(text) < 11 else 34)
        wide = sum(f.getlength(c) for c in text)
        page = struck(page, ((w-wide)/2+r.uniform(-7, 7), (h-f.size*1.2)/2+r.uniform(-4, 3)), text, f, "211d1b", 820+i, .93, .8)
    brass = 1-rounded(w, h, 3, 9)
    n = noise(w, h, 60, 840+i)
    ramp = rgb("7c6638")*(.80+.26*n)[..., None]
    edge = border(w, h)
    ramp *= (1+.38*np.exp(-((edge-1.5)/1.3)**2)-.35*np.exp(-((edge-7.6)/1.2)**2))[..., None]
    shadow = np.exp(-np.clip(edge-9, 0, None)/3.2)*(edge >= 8)
    page *= (1-.42*shadow)[..., None]
    page = page*(1-brass[..., None])+ramp*brass[..., None]
    return rubbed(page, .10, 850+i, "6c5e42"), rounded(w, h, 5)


def card():
    """The supervisor's word to her girls, typed, held by one pin."""
    w, h = WANT["card"]
    page = scrap(w, h, "cfc29c", 900, True)
    page = struck(page, (132, 52), "OPERATORS", face(LIB+"LiberationMono-Bold.ttf", 33), "6b231b", 901, .90, .7)
    page = ink(page, lambda d: d.line((132, 92, 310, 92), 230, 2), "6b231b", .8, 902, .5, .3)
    for k, line in enumerate(["Never tell a caller that", "nobody answers. Say that", "you are still trying", "the line."]):
        page = struck(page, (44, 118+39*k), line, face(LIB+"LiberationMono-Bold.ttf", 25), "221e1c", 903+k, .92, .6)
    page = page*(1-.10*np.exp(-border(w, h)/3.))[..., None]
    a, b = w/2+4, 25
    yy, xx = np.mgrid[0:h, 0:w]
    page *= (1-.45*np.exp(-(((xx-a-5)/8)**2+((yy-b-7)/8)**2)))[..., None]
    pin = disc(w, h, a, b, 8.5)
    ball = np.clip(.75-.045*((xx-a)+(yy-b))+.9*np.exp(-((xx-a+3)**2+(yy-b+3)**2)/5.), .2, 1.6)
    page = page*(1-pin[..., None])+np.clip(rgb("77653c")*ball[..., None], 0, 1)*pin[..., None]
    return rubbed(page, .08, 909, "6c5e42"), np.ones((h, w))


def pencil(i):
    """A name in soft pencil, gone over twice. Only the lead: the ground is whatever it is written on."""
    w, h = WANT[f"pencil_{i}"]
    z = 3
    f = lambda size: face(str(ROOT/"game/desk/DeskPencil.ttf"), round(size*z))
    f = f(min(80, 80*250*z/f(80).getlength(MEN[i-1])))
    box = f.getbbox(MEN[i-1], anchor="ls", stroke_width=z)
    if box[3]-box[1] > 64*z:
        f = f.font_variant(size=int(f.size*64*z/(box[3]-box[1]))); box = f.getbbox(MEN[i-1], anchor="ls", stroke_width=z)
    m = np.zeros((h, w))
    r = np.random.default_rng(930+i)
    for k in range(2):
        im = Image.new("L", (w*z, h*z), 0)
        ImageDraw.Draw(im).text(((10+r.uniform(-.7, .7))*z, h*z/2-(box[1]+box[3])/2+r.uniform(-.6, .6)*z), MEN[i-1], 255, f, anchor="ls", stroke_width=round(1.05*z), stroke_fill=255)
        im = im.rotate(r.normal(0, .5), Image.BICUBIC)
        m = np.maximum(m, np.asarray(im.resize((w, h), Image.BOX), float)/255)
    m = graphite(nd.gaussian_filter(m, .5), 940+i)
    return np.ones((h, w, 3))*rgb("26262a"), np.clip(m*1.08, 0, 1)


def prints():
    cells, tall = places(WANT)
    assert tall <= 1024, tall
    sheet = np.zeros((1024, 2048, 4))
    sheet[..., :3] = rgb("8a7f64")

    def put(name, made):
        x, y, w, h = cells[name]
        page, alpha = made
        sheet[y:y+h, x:x+w] = np.dstack([np.clip(page, 0, 1), alpha])
        # Colour runs on past the edge, so that nothing shines in from beside it.
        x0, x1, y0, y1 = x-3, x+w+3, y-3, y+h+3
        sheet[y0:y1, x0:x1, :3] = np.pad(sheet[y:y+h, x:x+w, :3], ((3, 3), (3, 3), (0, 0)), "edge")
    put("key_plate", key_plate()); put("tag_0009", tag()); put("card", card())
    put("dial", dial()); put("clock_plate", clock_plate())
    for i, t in enumerate(STRIPS): put("strip_"+key(t), strip(t, i))
    for i in range(1, 7): put(f"fir_{i}", number(i, f"fir_{i}", 27))
    for i in range(1, 13): put(f"position_{i}", number(i, f"position_{i}", 40))
    for i, t in enumerate(NAMES): put("name_"+key(t.split()[-1]), name_card(t, i))
    for i in range(1, 7): put(f"pencil_{i}", pencil(i))
    return sheet, cells


def save(page, name, step=0):
    """step: how many of the 256 tones are left out, to keep a sheet small. Nobody sees two."""
    a = np.clip(page, 0, 1)*255
    if step: a = np.round(a/step)*step
    Image.fromarray(np.uint8(np.clip(a+.5, 0, 255))).save(OUT/f"{name}.png", optimize=True)
    print(name, (OUT/f"{name}.png").stat().st_size//1024, "KB")


def main(which):
    OUT.mkdir(parents=True, exist_ok=True)
    if "sheet65" in which: save(sheet65(), "sheet65", 3)
    if "blank_form" in which: save(np.asarray(blank_form(), float)/255, "blank_form", 2)
    if "sign" in which: save(sign(), "sign", 3)
    if "prints" in which:
        sheet, cells = prints()
        save(sheet, "prints", 2)
        (OUT/"prints.json").write_text("{\n"+",\n".join(f'\t"{k}": {list(v)}' for k, v in sorted(cells.items()))+"\n}\n")
    if "bunkhouse" in which:
        import tempfile
        import bunkhouse
        with tempfile.TemporaryDirectory() as work:
            save(bunkhouse.develop(bunkhouse.light(work)), "bunkhouse")


if __name__ == "__main__":
    main(sys.argv[1:] or ["sheet65", "blank_form", "sign", "prints", "bunkhouse"])
