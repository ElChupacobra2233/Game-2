"""Plates, labels, cards, cable tags, pencil marks, stains, screw holes and cobwebs
of the line room on one sheet.

Run with numpy, scipy and Pillow: python3 tools/station/wing_prints.py
Writes game/world/finishes/wing_prints.png. Colour is what the eye sees, alpha
is how much of what lies behind is covered. wing_set.py lays its prints out over
the same CELLS, given in pixels as left, top, width, height.
"""
import sys
from math import cos, pi, radians, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).parent))
from hall_papers import BOLD, HAND, ROOT, SANS, TYPE, border, font, ink, noise, paper, rgb, rubbed, smooth
from wing_letters import engrave, span

OUT = ROOT/"game/world/finishes/wing_prints.png"
SIZE = (2048, 1024)
CELLS = {
    "telemetry": (0, 0, 1016, 142), "store": (0, 150, 640, 104), "line_room": (648, 150, 368, 80),
    "web_a": (0, 262, 248, 248), "web_b": (256, 262, 248, 248),
    "tag_a": (512, 262, 64, 104), "tag_b": (584, 262, 64, 104), "tag_c": (656, 262, 64, 104), "tag_d": (728, 262, 64, 104),
    "pencil_a": (800, 238, 220, 64), "pencil_b": (800, 306, 220, 64), "pencil_c": (512, 374, 220, 64), "pencil_d": (740, 374, 280, 64),
    "pencil_e": (512, 442, 220, 68), "pencil_f": (740, 442, 280, 68),
    "hole_a": (0, 516, 96, 124), "hole_b": (100, 516, 96, 124), "plug_a": (200, 516, 60, 60), "plug_b": (200, 580, 60, 60),
    "tape": (264, 516, 200, 124), "scuff_a": (468, 516, 272, 124), "scuff_b": (744, 516, 276, 124),
    "keep_clear": (1028, 202, 558, 107), "volts": (1028, 392, 150, 150), "amps": (1184, 392, 150, 150), "check": (1340, 392, 198, 374),
    "drawing": (1592, 530, 400, 110), "ring_a": (1592, 646, 120, 120), "ring_b": (1718, 646, 120, 120), "burn_a": (1844, 646, 100, 44), "burn_b": (1844, 696, 100, 44),
    "acid_a": (1592, 772, 420, 240), "acid_b": (0, 796, 420, 220), "blister": (0, 648, 600, 140), "leak": (430, 796, 300, 110),
    "rag": (606, 644, 232, 144), "tape_b": (1790, 136, 250, 60),
    "lid_a": (844, 684, 236, 330), "lid_b": (1088, 684, 236, 330), "news": (1346, 772, 236, 168),
    "keyed": (1940, 202, 104, 216), "knock": (430, 912, 404, 108), "heels": (736, 796, 104, 112),
}
for i in range(4):
    CELLS |= {f"kick_{i}": (1028+254*i, 4, 248, 56), f"bay_{i}": (1028+254*i, 66, 250, 64), f"cell_{i}": (1592, 202+82*i, 344, 76), f"strip_{i}": (1028, 548+30*i, 300, 26)}
for i in range(3): CELLS[f"door_{i}"] = (1028+254*i, 136, 250, 60)
for i in range(8): CELLS[f"digit_{i+1}"] = (1028+62*i, 316, 58, 70)
LINES = ("LINE IN - A", "EXCHANGE / B", "VALLEY TOWER", "LOCAL RADIO")


def plate(key, text, ground, letters, seed, size, rule, wear=1.):
    """Stove enamel on sheet steel: knocked at the rim, wiped, sunned and wiped again."""
    x, y, w, h = CELLS[key]
    base = np.ones((h, w, 3))*rgb(ground)
    base *= (1+.26*(noise(w, h, 130, seed)-.5)+.10*(noise(w, h, 22, seed+1)-.5))[..., None]
    zoom = 3
    mask = Image.new("L", (w*zoom, h*zoom), 0)
    d = ImageDraw.Draw(mask)
    f = font(BOLD, int(size*zoom))
    box = d.textbbox((0, 0), text, f)
    d.text(((w*zoom-box[2]-box[0])/2, (h*zoom-box[3]-box[1])/2), text, 255, f)
    a, r, t = rule
    d.rounded_rectangle((a*zoom, a*zoom, (w-a)*zoom, (h-a)*zoom), r*zoom, outline=240, width=int(t*zoom))
    m = np.asarray(mask.resize((w, h), Image.BOX), float)/255
    # The letters were screened on in one pass and have gone thin where cloths go.
    m *= 1-.62*wear*smooth(.58, .82, noise(w, h, 30, seed+2, 4))-.18*wear*noise(w, h, 5, seed+3, 2)
    page = base*(1-m[..., None])+rgb(letters)*m[..., None]
    y_, x_ = np.mgrid[0:h, 0:w]
    # Indoors enamel only goes where something hit the rim or a screw was forced.
    rim = border(w, h)
    loss = smooth(.93, .97, noise(w, h, 17, seed+4, 5)+.40*np.exp(-rim/3.6)*wear+.10*np.exp(-rim/16.)*wear)
    halo = nd.gaussian_filter(loss, 2.2)
    page = page*(1-.35*halo[..., None]*np.array([.7, .9, 1.1]))
    page = page*(1-loss[..., None])+rgb("3a2d22")*(.7+.6*noise(w, h, 9, seed+7, 3))[..., None]*loss[..., None]
    screws = np.zeros((h, w))
    for s in (12*w/{"telemetry": 864, "store": 549, "line_room": 305, "keep_clear": 465}[key], ):
        for cx in (s, w-s):
            far = np.hypot(x_-cx, y_-h/2)
            screws += np.exp(-((far-9)/5.)**2)+.7*np.exp(-(np.maximum(0, y_-h/2)/26)**2-((x_-cx)/3.2)**2)*(y_ > h/2)
    page = page*(1-.55*np.clip(screws, 0, 1)*noise(w, h, 18, seed+9))[..., None]
    # Soot along the top edge, greasy dust in the corners.
    edge = border(w, h)+10*(noise(w, h, 40, seed+5)-.5)
    page *= (1-.42*np.exp(-np.clip(edge, 0, None)/6.))[..., None]
    page *= (1-.20*np.exp(-y_/(.16*h)))[..., None]
    return rubbed(page, .30*wear, seed+6, "5c5340"), np.ones((h, w))


def tag(i):
    """Vulcanised fibre with an eyelet, stamped by the maker and inked by hand."""
    key = "tag_"+"abcd"[i]
    x, y, w, h = CELLS[key]
    page = paper(w, h, ["9c4f35", "a8a184", "a88f5a", "93897a"][i], 300+7*i, .55, 1)
    rows = [("BC", "1-26"), ("CO", "27-52"), ("T 4", "53-78"), ("BC", "sp.")][i]

    def words(d):
        d.text((w/2, 36), rows[0], 210, font(BOLD, 21), anchor="mm")
        d.line((9, 50, w-10, 50), 120, 1)
        d.text((w/2, 68), rows[1], 240, font(HAND, 25), anchor="mm")
        d.line((9, 84, w-10, 84), 120, 1)
    page = ink(page, words, "221d1a", .84, 301+i, .5, .4)
    v, u = np.mgrid[0:h, 0:w]
    hole = np.hypot(u-w/2, v-13)
    page = page*(1-smooth(9.5, 7.5, hole))[..., None]+(rgb("8a7a52")*(.6+.5*smooth(5, 8, hole))[..., None])*smooth(9.5, 7.5, hole)[..., None]
    page = page*(1-.96*smooth(5., 4., hole))[..., None]
    cut = np.minimum(u+v, (w-1-u)+v)
    return rubbed(page, .42, 310+i, "5d5342"), smooth(8, 10, cut)


def pencil(key, lines, seed, size):
    """Soft carpenter's pencil on gloss paint, gone over twice where it skidded."""
    x, y, w, h = CELLS[key]
    zoom = 2
    mask = Image.new("L", (w*zoom, h*zoom), 0)
    d = ImageDraw.Draw(mask)
    for text, at in lines: d.text((at[0]*zoom, at[1]*zoom), text, 255, font(HAND, size*zoom))
    rng = np.random.default_rng(seed)
    if seed % 2:
        a = [(6+k*9, h-9+1.6*sin(k*.6+seed)) for k in range(int(w/11))]
        d.line([(p[0]*zoom, p[1]*zoom) for p in a], 190, 3)
    m = np.asarray(mask.resize((w, h), Image.BOX), float)/255
    grain = nd.gaussian_filter(rng.standard_normal((h, w)), .7)
    m = np.clip(m*(.62+.30*grain/grain.std()), 0, 1)*(1-.65*smooth(.5, .8, noise(w, h, 60, seed+1)))
    smear = nd.gaussian_filter(m, (1.4, 9))*.35
    return np.ones((h, w, 3))*rgb("2e2d2f"), np.clip(m+smear, 0, .86)


def web(key, seed, busy):
    """An old web. The top of the cell is the corner it hangs in, the foot is the
    long edge, where most of it has already let go. Dust makes the threads thick."""
    x, y, w, h = CELLS[key]
    rng = np.random.default_rng(seed)
    zoom = 4
    thin, dust = Image.new("L", (w*zoom, h*zoom), 0), Image.new("L", (w*zoom, h*zoom), 0)
    a, b = ImageDraw.Draw(thin), ImageDraw.Draw(dust)

    def thread(p, q, sag, tone, width, clots):
        n = 26
        t = np.linspace(0, 1, n)
        line = np.outer(1-t, p)+np.outer(t, q)+np.outer(4*t*(1-t), [0, sag])+rng.normal(0, .35, (n, 2))
        a.line([tuple(v*zoom) for v in line], int(tone), width)
        for k in range(clots):
            i = rng.integers(1, n-1)
            r = rng.uniform(.5, 1.9)
            c = line[i]
            b.ellipse([(c[0]-r)*zoom, (c[1]-r*.7)*zoom, (c[0]+r)*zoom, (c[1]+r*1.6)*zoom], fill=int(rng.uniform(90, 230)))
    rays = np.sort(rng.uniform(.02, .98, 15+busy))
    ends = []
    for u in rays:
        reach = rng.uniform(.35, 1.) if rng.random() < .55 else 1.
        ends.append(reach)
        thread((u*w, 0), ((u+rng.normal(0, .02))*w, reach*h), 0, rng.uniform(80, 200), 2, rng.integers(2, 9))
    # Cross threads get longer and looser further out, and half of them are torn.
    for k in range(58+3*busy):
        v = rng.uniform(.03, 1.)**.8
        i = rng.integers(0, len(rays)-1)
        j = min(len(rays)-1, i+1+int(rng.integers(0, 4)))
        if min(ends[i], ends[j]) < v: continue
        thread((rays[i]*w, v*h), (rays[j]*w, (v+rng.normal(0, .03))*h), rng.uniform(2, 13), rng.uniform(55, 175), 2, rng.integers(0, 5))
    # Loose ends hang straight down, furred with soot.
    for k in range(9):
        i = rng.integers(0, len(rays))
        v = ends[i]*rng.uniform(.4, 1.)
        thread((rays[i]*w, v*h), (rays[i]*w+rng.normal(0, 9), min(1., v+rng.uniform(.08, .34))*h), 0, rng.uniform(120, 230), 3, rng.integers(4, 12))
    fine = np.asarray(thin.resize((w, h), Image.BOX), float)/255
    fur = np.asarray(dust.resize((w, h), Image.BOX), float)/255
    v, u = np.mgrid[0:h, 0:w]
    veil = smooth(.50, .86, noise(w, h, 70, seed+1, 4))*smooth(.95, .15, v/h)*.34
    a_ = np.clip(1.15*fine+.9*nd.gaussian_filter(fur, .6)+veil, 0, .93)
    a_ *= smooth(0, .03, u/w)*smooth(1, .97, u/w)*smooth(1, .93, v/h)
    tone = (.62+.34*noise(w, h, 12, seed+2))[..., None]
    return np.clip(np.ones((h, w, 3))*rgb("7d786c")*tone, 0, 1), a_


def hole(key, seed, stub):
    """Where a screw has been, 2.4 pixels to the millimetre: the paint broken out
    round it, the bore or the rusted stub, and what ran down from there."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w]
    cx, cy = w/2, 27.
    ragged = noise(w, h, 9, seed, 3)-.5
    far = np.hypot(u-cx, v-cy)
    lost = smooth(17., 13.5, far+17*ragged+5*(noise(w, h, 26, seed+1)-.5))
    bore = smooth(8.6, 7.2, far+2.2*ragged) if not stub else smooth(6.6, 5.6, far)
    down = np.clip((v-cy)/(h-cy), 0, 1)
    run = np.exp(-((u-cx+5*(noise(w, h, 60, seed+2)-.5)*down)/(4.+3.*down))**2)*(v > cy)*(1-down)**1.3
    run = np.maximum(run, .55*np.exp(-((u-cx-7)/2.2)**2)*(v > cy)*np.clip(1-1.7*down, 0, 1))
    rust = np.clip(run*(.55+.5*noise(w, h, 7, seed+3))+.7*np.exp(-(far/15.)**2)*stub, 0, 1)
    grain = (.75+.5*noise(w, h, 4, seed+4, 2))[..., None]
    page = rgb("4b3220")*np.ones((h, w, 3))
    cover = .62*rust
    page = page*(1-lost[..., None])+rgb("8c8371")*grain*lost[..., None]
    cover = np.maximum(cover, .95*lost)
    lip = np.exp(-((far+17*ragged-15.5)/2.)**2)*(v < cy+4)
    page = page*(1-.55*(lip*lost)[..., None])
    inner = rgb("3a2114")*(.6+.9*noise(w, h, 5, seed+5, 2))[..., None] if stub else rgb("0b0a08")*np.ones((h, w, 3))
    page = page*(1-bore[..., None])+inner*bore[..., None]
    cover = np.maximum(cover, bore)
    edge = smooth(0, 4, border(w, h))
    return np.clip(page, 0, 1), np.clip(cover, 0, 1)*edge


def plug(key, seed):
    """A hole that somebody filled and never painted. The filler has shrunk."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w]
    far = np.hypot((u-w/2)/1.08, v-h/2)+6*(noise(w, h, 14, seed)-.5)
    body = smooth(20., 17.5, far)
    page = rgb("a39c8a")*(.80+.34*noise(w, h, 7, seed+1, 3))[..., None]
    crack = np.exp(-((np.hypot(u-w/2, v-h/2)-9.5-1.5*noise(w, h, 12, seed+2))/.9)**2)*smooth(.35, .6, noise(w, h, 22, seed+3))
    page = page*(1-.7*crack-.35*np.exp(-((far-18)/2.2)**2))[..., None]
    halo = .30*np.exp(-((far-21)/4.)**2)
    return np.clip(page, 0, 1)*np.where(body > .3, 1., .35)[..., None], np.clip(np.maximum(.96*body, halo), 0, 1)*smooth(0, 4, border(w, h))


def tape(key, seed):
    """Sticky tape gone amber, and the corners of the sheet that it held."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    page, cover = np.ones((h, w, 3))*rgb("77592a"), np.zeros((h, w))
    # The sheet was torn off. A corner of it is still under the tape.
    left = smooth(1.5, -1.5, (u-104)+.35*(v-40)+16*(noise(w, h, 18, seed, 3)-.5))*smooth(36, 39, v+2*(noise(w, h, 9, seed+1)-.5))*smooth(46, 49, u)*smooth(1.5, -1.5, (v-88)+.5*(u-70)+14*(noise(w, h, 15, seed+2, 3)-.5))
    sheet_ = rgb("a89c7c")*(.86+.22*noise(w, h, 20, seed+3))[..., None]
    page = page*(1-left[..., None])+sheet_*left[..., None]
    cover = np.maximum(cover, .97*left)
    for cx, cy, turn, long_, seed_ in ((66, 44, -38., 46, 1), (158, 60, 21., 38, 2)):
        a = np.radians(turn)
        s, t = (u-cx)*np.cos(a)+(v-cy)*np.sin(a), -(u-cx)*np.sin(a)+(v-cy)*np.cos(a)
        torn = long_+9*(noise(w, h, 7, seed+10*seed_, 3)-.5)
        on = smooth(torn+1, torn-1, np.abs(s))*smooth(15.6, 14.4, np.abs(t))
        lift = noise(w, h, 24, seed+11*seed_)
        tone = rgb("8a6526")*(.70+.55*lift)[..., None]*(1-.30*np.exp(-((15-np.abs(t))/2.)**2))[..., None]
        much = (.50+.30*lift)*on
        page = page*(1-much[..., None])+tone*much[..., None]
        cover = np.maximum(cover, on*(.52+.30*lift))
    return np.clip(page, 0, 1), cover*smooth(0, 3, border(w, h))


def scuff(key, seed, pale):
    """What shoes, ladders and the corners of cabinets have left on the gloss."""
    x, y, w, h = CELLS[key]
    rng = np.random.default_rng(seed)
    zoom = 2
    dark, light = (Image.new("L", (w*zoom, h*zoom), 0) for _ in range(2))
    a, b = ImageDraw.Draw(dark), ImageDraw.Draw(light)
    for k in range(26):
        cx, cy = rng.normal(.5, .18)*w, rng.normal(.5, .16)*h
        size, lean = rng.uniform(10, 74), rng.normal(-.12, .22)
        t = np.linspace(-.5, .5, 9)
        line = [((cx+q*size)*zoom, (cy+q*size*lean+9*(q*q)*np.sign(lean))*zoom) for q in t]
        (b if rng.random() < pale else a).line(line, int(rng.uniform(60, 235)), int(rng.choice([1, 2, 2, 3, 5])))
    broken = lambda m, s: np.asarray(m.resize((w, h), Image.BOX), float)/255*smooth(.30, .62, noise(w, h, 8, s, 3))
    d, l = broken(dark, seed+1), broken(light, seed+2)
    smear = nd.gaussian_filter(d, (1.2, 7))*.8
    page = np.ones((h, w, 3))*rgb("191714")
    share = (l/np.maximum(l+d+smear, 1e-3))[..., None]
    page = page*(1-share)+rgb("8f8874")*share
    return page, np.clip(np.maximum(.85*d+.5*smear, .75*l), 0, .9)*smooth(0, 6, border(w, h))


def scored(key, strokes, seed, chips=(), clear=None):
    """Stoved enamel that something hard went over. A light stroke only powders the
    paint. A deep one goes to the steel, which has browned since, with the powder
    left standing along it. Strokes are points in pixels, width and depth."""
    x, y, w, h = CELLS[key]
    zoom, rng = 4, np.random.default_rng(seed)
    pale, deep = (Image.new("L", (w*zoom, h*zoom), 0) for _ in range(2))
    a, b = ImageDraw.Draw(pale), ImageDraw.Draw(deep)

    def band(d, p, wide, value):
        p = np.asarray(p, float)*zoom
        run = np.gradient(p, axis=0)
        side = np.stack([-run[:, 1], run[:, 0]], 1)/np.maximum(np.linalg.norm(run, axis=1), 1e-6)[:, None]
        t = np.linspace(0, 1, len(p))
        half = (.5*zoom*wide*np.sin(pi*np.clip(t, .02, .98))**.45*rng.uniform(.65, 1.2, len(p)))[:, None]
        d.polygon([tuple(q) for q in np.concatenate([p+side*half, (p-side*half)[::-1]])], fill=int(value))
    for path, wide, depth in strokes:
        band(a, path, wide+.7*depth, 120+110*min(1, .45+depth))
        if depth > .35: band(b, path, wide*depth, 235)
    for cx, cy, r in chips:
        k = np.sort(rng.uniform(0, 2*pi, rng.integers(5, 10)))
        q = np.stack([cx+r*np.cos(k)*rng.uniform(.5, 1.2, len(k)), cy+1.2*r*np.sin(k)*rng.uniform(.5, 1.2, len(k))], 1)
        c = q.mean(0)
        a.polygon([tuple(zoom*(c+(e-c)*(1+.9/r))) for e in q], fill=200)
        b.polygon([tuple(zoom*e) for e in q], fill=255)
    pale, deep = (np.asarray(m.resize((w, h), Image.BOX), float)/255 for m in (pale, deep))
    # The steel is rough and the paint not evenly thick, so nothing is scored in one go.
    pale = pale*smooth(.30, .62, noise(w, h, 7, seed+1, 3))
    deep = deep*smooth(.22, .46, noise(w, h, 9, seed+2, 3))
    rust = nd.gaussian_filter(deep, (3.2, 1.1))*smooth(.35, .8, noise(w, h, 26, seed+3, 3))
    page = np.ones((h, w, 3))*rgb("8d8a78")
    page = page*(1-smooth(0, .35, rust)[..., None])+rgb("6b4a30")*smooth(0, .35, rust)[..., None]
    page = page*(1-deep[..., None])+(rgb("33281f")*(.7+.7*noise(w, h, 6, seed+4, 3))[..., None])*deep[..., None]
    cover = np.maximum(np.maximum(.62*pale, .92*deep), .55*rust)
    if clear: cover[clear[1]:clear[3], clear[0]:clear[2]] = 0
    return np.clip(page, 0, 1), cover*smooth(0, 4, border(w, h))


def arc(cx, cy, r, a, b, n=9):
    t = np.radians(np.linspace(a, b, n))
    return np.stack([cx+r*np.cos(t), cy+r*np.sin(t)], 1)


def keyed():
    """Round the handles of the meter cabinet, 770 pixels to the metre. A bunch of keys
    hangs from the lock and swings: it has worn a fan below the keyhole."""
    rng = np.random.default_rng(1201)
    w, h = CELLS["keyed"][2:]
    cx, cy = w/2, 97
    lock = cy+31
    out = []
    for _ in range(120):
        r, mid = rng.normal(56, 11), 90+rng.normal(0, 15)
        long = rng.gamma(2., 6.)
        out.append((arc(cx+rng.normal(0, 2), lock, r, mid-long, mid+long*rng.uniform(.3, 1), 7), rng.choice([.45, .6, .8, 1.3], p=[.4, .3, .2, .1]), rng.choice([0, .2, .7], p=[.6, .28, .12])))
    # Rings and nails beside the plate, where the hand comes in from the right.
    for _ in range(46):
        px, py = cx+rng.choice([-1, 1], p=[.25, .75])*rng.uniform(22, 46), cy+rng.normal(-6, 34)
        lean, long = radians(rng.normal(68, 22)), rng.gamma(2., 5.)
        t = np.linspace(-.5, .5, 6)[:, None]*long
        out.append((np.array([px, py])+t*[cos(lean), sin(lean)]+(t*t)*rng.normal(0, .012), rng.choice([.45, .7, 1.1], p=[.5, .35, .15]), rng.choice([0, .3, .8], p=[.62, .25, .13])))
    chips = [(cx+rng.normal(0, 9), lock+rng.normal(56, 8), rng.uniform(.8, 3.)) for _ in range(26)]
    chips += [(cx+s*rng.uniform(21, 25), cy+rng.uniform(-48, 48), rng.uniform(.9, 2.2)) for s in (-1, 1, 1) for _ in range(3)]
    return scored("keyed", out, 1202, chips, (int(cx-20), int(cy-48), int(cx+20), int(cy+48)))


def knock():
    """The corner of a trolley, twice, and the times it only just touched."""
    rng = np.random.default_rng(1221)
    w, h = CELLS["knock"][2:]
    out, chips = [], []

    def drag(x0, x1, y0, y1, wide, depth, shake=1.):
        n = max(8, int((x1-x0)/7))
        t = np.linspace(0, 1, n)
        walk = np.cumsum(rng.normal(0, .32*shake, n))
        out.append((np.stack([x0+(x1-x0)*t, y0+(y1-y0)*t+walk-walk.mean()], 1), wide, depth))
    for x0, x1, y0, y1, wide, depth in ((26, 344, 46, 58, 3.4, .95), (60, 300, 55, 66, 1.6, .8), (118, 388, 34, 40, 2.2, .75), (150, 262, 74, 78, 1.2, .5)):
        drag(x0, x1, y0, y1, wide, depth)
        for _ in range(7): chips.append((rng.uniform(x0, x1), y0+(y1-y0)*.5+rng.normal(0, 4), rng.uniform(.8, 2.6)))
    for _ in range(40):
        x0, y0 = rng.uniform(10, w-90), rng.normal(56, 15)
        drag(x0, x0+rng.gamma(2., 20.), y0, y0+rng.normal(1.5, 3), rng.choice([.45, .7, 1.1]), rng.choice([0, .2, .6], p=[.6, .28, .12]), .5)
    return scored("knock", out, 1222, chips)


def heels():
    """Black rubber off soles, dragged on in one sweep each and never scrubbed."""
    x, y, w, h = CELLS["heels"]
    rng, k = np.random.default_rng(1241), 4
    v, u = (np.mgrid[0:h*k, 0:w*k]+.5)/k
    cover = np.zeros((h*k, w*k))
    for cx, cy, turn, long, wide, much in ((38, 32, -11, 27, 3.6, .85), (64, 58, 7, 30, 2.3, .75), (32, 82, -21, 17, 4.2, .75), (78, 22, 27, 13, 1.8, .7), (70, 90, -4, 21, 1.5, .8), (52, 74, 13, 10, 1.2, .7)):
        a = radians(turn)
        s, t = (u-cx)*cos(a)+(v-cy)*sin(a), -(u-cx)*sin(a)+(v-cy)*cos(a)
        t = t+.0022*s*s*np.sign(turn)
        # Threads along the sweep, and rubber that gave out towards the end of it.
        comb = nd.map_coordinates(nd.gaussian_filter(rng.random((64, 9)), (.6, .5)), [(t*1.5+32) % 64, (s/long*3.+4) % 9], order=1, mode="wrap")
        rim = wide*(.72+.5*np.interp(s/long, np.linspace(-1, 1, 12), rng.random(12)))
        body = smooth(rim+.5, rim-.5, np.abs(t))*smooth(long, .30*long, np.abs(s+.18*long))
        cover = np.maximum(cover, much*body*smooth(.36, .56, comb+.16*(1-np.abs(s)/long)))
    cover = cover.reshape(h, k, w, k).mean((1, 3))*(.55+.6*smooth(.3, .65, noise(w, h, 8, 1242, 3)))
    return np.ones((h, w, 3))*rgb("14120f"), np.clip(cover, 0, .88)*smooth(0, 4, border(w, h))


# --- Equipment ----------------------------------------------------------

def engraved(key, text, seed, ground="191a18", core="b9ae92", size=.50, holes=True, wear=1.):
    """Black laminate with a cream core. The cutter has opened the letters down to
    it, dirt has gone into them since, and hands have dulled the face."""
    x, y, w, h = CELLS[key]
    fit = min(size*h, (w-(2.3*h if holes else .6*h))/span(text))
    m = engrave(w, h, [(text, w/2, h/2+fit/2, fit, fit*.155, "m")], .25, seed)
    page = np.ones((h, w, 3))*rgb(ground)*(1+.35*(noise(w, h, 60, seed+1)-.5))[..., None]
    rng = np.random.default_rng(seed)
    hair = nd.gaussian_filter(rng.standard_normal((h, w)), (.5, 14))
    page += (.055*wear*smooth(1.6, 3.4, hair/hair.std()))[..., None]
    filled = rgb(core)*(.60+.55*noise(w, h, 13, seed+2, 3))[..., None]*(1-.30*wear*smooth(.5, .8, noise(w, h, 40, seed+3)))[..., None]
    page = page*(1-m[..., None])+filled*m[..., None]
    edge = border(w, h)
    # The bevel is cut through to the core all round.
    page = page*(1-smooth(2.6, 1.2, edge))[..., None]+rgb(core)*.62*(.6+.6*noise(w, h, 24, seed+4))[..., None]*smooth(2.6, 1.2, edge)[..., None]
    if holes:
        v, u = np.mgrid[0:h, 0:w]
        for cx in (.42*h, w-.42*h):
            far = np.hypot(u-cx, v-h/2)
            page *= (1-.75*smooth(.118*h, .095*h, far))[..., None]
    dust = smooth(.55, .9, noise(w, h, 30, seed+5, 4))*.16+.18*np.exp(-edge/5.)
    return np.clip(page*(1-dust[..., None])+rgb("6d6453")*.75*dust[..., None], 0, 1), np.ones((h, w))


def typed(key, text, seed, tint="cfc3a0", note=None, foot=None):
    """A card under celluloid, typed on the station's own machine and corrected by hand."""
    x, y, w, h = CELLS[key]
    page = paper(w, h, tint, seed, .55, 1)

    def words(d):
        f = font(TYPE, int(.40*h))
        d.text((.11*w, (.33 if note else .46)*h), text, 235, f, anchor="lm")
        if foot: d.text((.11*w, .84*h), foot, 150, font(TYPE, int(.17*h)), anchor="lm")
    page = ink(page, words, "1f1d1c", .88, seed+1, .55, .5)
    if note: page = ink(page, lambda d: d.text((.13*w, .74*h), note, 235, font(HAND, int(.42*h)), anchor="lm"), "2c2b34", .72, seed+2, .45, .3)
    return rubbed(page, .30, seed+3, "6f6248"), np.ones((h, w))


def cell_label(i):
    """Maker's plate of a stationary cell, etched by what crept over it."""
    key = f"cell_{i}"
    x, y, w, h = CELLS[key]
    seed = 900+11*i
    page = np.ones((h, w, 3))*rgb("a5a08f")*(1+.22*(noise(w, h, 80, seed)-.5))[..., None]
    m = engrave(w, h, [("EMERGENCY DC", w/2, .62*h, .34*h, .058*h, "m")], .2, seed)
    small = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(small)
    d.text((w/2, .80*h), "2 V   360 AH   LEAD-ACID", 200, font(SANS, int(.17*h)), anchor="mm")
    d.rectangle((4, 4, w-5, h-5), outline=190, width=2)
    m = np.maximum(m, np.asarray(small, float)/255)*(1-.55*smooth(.55, .82, noise(w, h, 26, seed+1, 4)))
    page = page*(1-m[..., None])+rgb("1d1f1c")*m[..., None]
    page *= (1-.5*np.exp(-border(w, h)/4.))[..., None]
    eaten = smooth(.66, .80, noise(w, h, 44, seed+2, 5)+.22*np.exp(-np.mgrid[0:h, 0:w][0]/(.25*h)))
    page = page*(1-.75*eaten[..., None])+rgb("6d6e67")*(.6+.6*noise(w, h, 8, seed+3))[..., None]*.75*eaten[..., None]
    return rubbed(page, .45, seed+4, "55534a"), np.ones((h, w))


def digit(n):
    """Painted through a brass stencil, so the ring of the figure is broken."""
    x, y, w, h = CELLS[f"digit_{n}"]
    m = engrave(w, h, [(str(n), w/2, .84*h, .68*h, .15*h, "m")], 0., n)
    v, u = np.mgrid[0:h, 0:w]
    m = m*(1-.95*smooth(2.4, 1.2, abs(u-w/2)))*smooth(.30, .50, noise(w, h, 13, 940+n, 4)+.12)
    return np.ones((h, w, 3))*rgb("a49c86")*(.7+.4*noise(w, h, 9, 950+n))[..., None], np.clip(.85*m, 0, 1)


def meter(key, unit, top, reading, seed):
    """Round panel meter behind glass, with its needle."""
    x, y, w, h = CELLS[key]
    zoom = 4
    page = Image.new("RGB", (w*zoom, h*zoom), "#b9ae90")
    d = ImageDraw.Draw(page)
    c, r = w*zoom/2, w*zoom/2
    at = lambda share, far: (c+cos((225-270*share)*pi/180)*far*r, c-sin((225-270*share)*pi/180)*far*r)
    for k in range(top+1):
        big = k % 10 == 0
        if top > 60 and k % 5: continue
        d.line((*at(k/top, .80), *at(k/top, .66 if big else .74)), "#24211d", (3 if big else 1)*zoom)
        if big: d.text(at(k/top, .52), str(k), "#24211d", font(SANS, 15*zoom), anchor="mm")
    d.arc((c-.80*r, c-.80*r, c+.80*r, c+.80*r), 135, 45, "#24211d", zoom)
    d.text((c, c+.66*r), unit, "#24211d", font(SANS, int(9.5*zoom)), anchor="mm")
    a, b = at(reading/top, .74), at(reading/top, -.20)
    d.line((*b, *a), "#17150f", 2*zoom)
    d.ellipse((c-.09*r, c-.09*r, c+.09*r, c+.09*r), "#17150f")
    page = np.asarray(page.resize((w, h), Image.LANCZOS), float)/255
    v, u = np.mgrid[0:h, 0:w]
    far = np.hypot(u-w/2, v-h/2)/(w/2)
    page = page*(1-.45*smooth(.80, 1., far))[..., None]*(1+.25*(noise(w, h, 60, seed)-.5))[..., None]
    return rubbed(page, .20, seed+1, "6e6249"), smooth(1., .97, far)


def check():
    """Card on the battery rack: gravity of the cells, and who looked at them."""
    x, y, w, h = CELLS["check"]
    page = paper(w, h, "bdae86", 961, .8, 2, 1)

    def form(d):
        d.text((w/2, 34), "INSPECTION", 235, font(BOLD, 27), anchor="mm")
        d.text((w/2, 56), "STATION BATTERY", 200, font(SANS, 13), anchor="mm")
        for x_, word in ((40, "DATE"), (108, "SP. GR."), (166, "INIT.")): d.text((x_, 78), word, 200, font(SANS, 11), anchor="mm")
        for x_ in (8, 76, 138, w-9): d.line((x_, 70, x_, h-12), 150, 1)
        for k in range(15): d.line((8, 88+19.6*k, w-9, 88+19.6*k), 150, 1)
    page = ink(page, form, "33302b", .78, 962, .45, .4)
    rng = np.random.default_rng(963)
    rows = [("8 Jan 96", "1215"), ("11 Mar", "1215"), ("6 May", "1210"), ("1 Jul", "1210"), ("9 Sep", "1210"), ("4 Nov", "1205"), ("13 Jan 97", "1205"), ("10 Mar", "1205"),
            ("12 May", "1200"), ("7 Jul", "1200"), ("8 Sep", "1195"), ("3 Nov", "1195")]
    for k, (day, gravity) in enumerate(rows):
        pen = "26283c" if k not in (3, 4, 9) else "2b2826"

        def write(d):
            f = font(HAND, 19)
            j = rng.normal(0, 1., 4)
            d.text((12+j[0], 97.5+19.6*k+j[1]), day, 235, f, anchor="lm")
            d.text((90+j[2], 97.5+19.6*k+j[3]), gravity, 235, f, anchor="lm")
            if k in (3, 4, 9):
                # Somebody whose hand nobody can read.
                d.line([(142+4.5*q, 97.5+19.6*k+5*sin(2.3*q+k)*(1-.07*q)) for q in range(10)], 220, 1)
            else: d.text((144+j[0], 97.5+19.6*k), "R.H.", 235, f, anchor="lm")
        page = ink(page, write, pen, .80, 970+k, .4, .25)
    v, u = np.mgrid[0:h, 0:w]
    hole = np.hypot(u-w/2, v-12)
    corner = noise(w, h, 40, 965, 4)*.55+.55*smooth(.55, 1.45, v/h+u/w-.35)
    eaten = smooth(.66, .78, corner)
    page = page*(1-.35*np.exp(-((hole-7)/2.)**2)-.5*eaten)[..., None]
    cut = np.minimum(u+v, (w-1-u)+v)
    return rubbed(page, .40, 966, "5f543d"), smooth(9, 12, cut)*smooth(5., 6.5, hole)*(1-smooth(.79, .82, corner))


def drawing():
    """Outside of a rolled whiteprint, once round. Its edge is the top of the cell."""
    x, y, w, h = CELLS["drawing"]
    page = paper(w, h, "c7c5b6", 981, .12, 1)
    v, u = np.mgrid[0:h, 0:w].astype(float)
    # Light has browned what lay outermost, up to where the next turn covered it.
    page *= 1-(.16*np.exp(-v/16)+.30*np.exp(-(v+3*noise(w, h, 18, 985))/2.4))[..., None]*np.array([.6, .85, 1.2])
    rng = np.random.default_rng(982)

    def lines(d):
        for k in range(15):
            a = 12+k*5.6
            left, right = (rng.uniform(24, 90), w-rng.uniform(30, 150)) if k < 7 else (rng.uniform(24, 60), w-rng.uniform(136, 170))
            d.line((left, a, right, a), 200, 1)
            for q in range(6):
                g = rng.uniform(left, right)
                if rng.random() < .4: d.ellipse((g-2, a-2, g+2, a+2), outline=255)
                else: d.line((g, a, g, min(h-14, a+5.6*rng.integers(1, 5))), 200, 1)
        d.rectangle((14, 6, w-10, h-6), outline=150, width=1)
        d.rectangle((w-126, 56, w-14, h-10), outline=230, width=1)
        d.line((w-126, 80, w-14, 80), 200, 1)
        d.text((w-120, 60), "BELLWETHER", 235, font(BOLD, 16)); d.text((w-120, 84), "TIE LINES", 220, font(SANS, 11))
    page = ink(page, lines, "3b3f5c", .66, 983, .45, .45)
    grime = smooth(.52, .80, noise(w, h, 44, 986, 4))
    page = page*(1-.24*grime[..., None])+rgb("5d5545")*.24*grime[..., None]
    return np.clip(page, 0, 1), np.ones((h, w))


def news():
    """Back page of a paper, folded to the crossword. Half of it is done."""
    x, y, w, h = CELLS["news"]
    zoom, rng = 4, np.random.default_rng(1151)
    im = Image.new("L", (w*zoom, h*zoom), 0)
    d = ImageDraw.Draw(im)
    n, cell, left, top = 13, 8*zoom, 10*zoom, 34*zoom
    black = np.zeros((n, n), bool)
    for a, b in ((0, 4), (0, 9), (1, 4), (2, 7), (3, 0), (3, 1), (3, 5), (3, 11), (4, 3), (4, 8), (5, 6), (6, 6)): black[a, b] = black[n-1-a, n-1-b] = True
    for i in range(n):
        for j in range(n):
            if black[i, j]: d.rectangle((left+j*cell, top+i*cell, left+(j+1)*cell, top+(i+1)*cell), fill=235)
    for k in range(n+1):
        d.line((left+k*cell, top, left+k*cell, top+n*cell), 215, zoom//2+1)
        d.line((left, top+k*cell, left+n*cell, top+k*cell), 215, zoom//2+1)
    # Clues, a rule under the head, and what else fills a page.
    d.text((left, 9*zoom), "CROSSWORD", 235, font(BOLD, 19*zoom))
    d.line((left, 30*zoom, (w-10)*zoom, 30*zoom), 200, zoom)
    for column in (124, 178):
        v = 38
        while v < h-8:
            short = rng.random() < .35
            u, end = column, column+(rng.uniform(14, 34) if short else 46)
            while u < end:
                word = min(rng.uniform(1.6, 7.5), end-u)
                d.line((u*zoom, v*zoom, (u+word)*zoom, v*zoom), int(rng.uniform(110, 190)), int(1.7*zoom))
                u += word+1.3
            v += 4.6 if not short else 6.8
    page = paper(w, h, "b7ae95", 1152, .30, 1)
    page = page*(1-.80*(np.asarray(im.resize((w, h), Image.LANCZOS), float)/255)[..., None]*(1-rgb("23211f")))

    def pencil_(q):
        for i, j, word, down in ((0, 0, "SALT", 0), (0, 5, "OARS", 0), (1, 5, "TINSMITH", 0), (4, 4, "LAMP", 0), (0, 0, "SEE", 1), (4, 4, "LEAN", 1), (7, 0, "ROMAN", 0), (8, 5, "TENT", 0), (6, 0, "ARCH", 1)):
            for k, letter in enumerate(word):
                a, b = (i+k, j) if down else (i, j+k)
                q.text(((left+(b+.5)*cell)/zoom+rng.normal(0, .3), (top+(a+.5)*cell)/zoom+rng.normal(0, .3)), letter, 235, font(HAND, 9), anchor="mm")
    page = ink(page, pencil_, "26303f", .74, 1153, .25, .2)
    v = np.mgrid[0:h, 0:w][0]
    page *= (1-.16*np.exp(-((v-h*.52)/1.6)**2)+.05*np.exp(-((v-h*.52-4)/2.4)**2))[..., None]
    return np.clip(page, 0, 1), np.ones((h, w))


def ring_mark(key, seed, share):
    """Where a cup stood on the varnish, and stood again."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    cover = np.zeros((h, w))
    for k, (cx, cy, r, much) in enumerate(((w*.46, h*.52, 41., 1.), (w*.58, h*.45, 40., .45))):
        a = np.arctan2(v-cy, u-cx)
        far = np.hypot(u-cx, v-cy)+1.6*(noise(w, h, 30, seed+k)-.5)
        broken = smooth(.30, .62, noise(w, h, 40, seed+5+k)+share*np.cos(a-seed))
        cover = np.maximum(cover, much*broken*(np.exp(-((far-r)/1.5)**2)+.35*np.exp(-((far-r+4.5)/2.6)**2)))
    cover = np.maximum(cover, .10*smooth(46, 30, np.hypot(u-w*.46, v-h*.52)))
    return np.ones((h, w, 3))*rgb("1d130c"), np.clip(.62*cover, 0, 1)*smooth(0, 5, border(w, h))


def burn(key, seed):
    """A cigarette laid down for the length of a call."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    t = np.clip((u-.12*w)/(.76*w), 0, 1)
    wide = 2.5+6.2*np.sin(pi*np.clip(t, 0, 1))**.7*(.55+.45*t)
    off = abs(v-h/2-3*np.sin(3*t+seed)+3*(noise(w, h, 18, seed)-.5))
    inside = (u > .12*w-2) & (u < .88*w+2)
    char = smooth(wide+1.2, wide*.45, off)*inside
    halo = np.exp(-(np.maximum(off-wide, 0)/4.5)**2)*inside
    page = rgb("0f0b08")*np.ones((h, w, 3))
    page = page*char[..., None]+rgb("2c1a0d")*(1-char)[..., None]
    return page, np.clip(.92*char+.45*halo, 0, .95)*smooth(0, 5, border(w, h))


def acid(key, seed, pale):
    """Electrolyte that dried where it stood: a bleached island in a dark tide line."""
    x, y, w, h = CELLS[key]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    far = np.hypot((u-w/2)/(.40*w), (v-h/2)/(.40*h))+.95*(noise(w, h, 150, seed, 5)-.5)
    body, line = smooth(1.02, .86, far), np.exp(-((far-.97)/.035)**2)+.5*np.exp(-((far-.72)/.02)**2)*smooth(.4, .6, noise(w, h, 90, seed+1))
    salt = smooth(.58, .78, noise(w, h, 15, seed+2, 5)+.18*line)*body
    page = rgb("2a261e")*np.ones((h, w, 3))
    much = .30*body*(.5+noise(w, h, 40, seed+3))+.62*line*(.4+.9*noise(w, h, 24, seed+4))
    page = page*(1-salt[..., None])+rgb(pale)*(.65+.5*noise(w, h, 6, seed+5, 3))[..., None]*salt[..., None]
    return np.clip(page, 0, 1), np.clip(np.maximum(much, .72*salt), 0, .9)*smooth(0, 8, border(w, h))


def lid(key, seed):
    """Top of a cell between its lines of pitch, drawn as it is seen from above with
    its front edge below and laid on its side in the sheet: the grey bloom that acid
    mist raises on hard rubber, densest round the posts, dust that nobody lifts, and
    the ring that hands keep clear round the cap."""
    x, y, w, h = CELLS[key]
    w, h = h, w
    v, u = np.mgrid[0:h, 0:w].astype(float)
    px, py = (u-w/2)*.3790/w, (v-h/2)*.2590/h
    rng = np.random.default_rng(seed)
    cloud, broad, fine = noise(w, h, 74, seed+1), noise(w, h, 150, seed+6), noise(w, h, 11, seed+2, 4)
    cap = np.hypot(px, py-.0100)+.020*(noise(w, h, 60, seed+3)-.5)
    hands = smooth(.072, .036, cap)
    posts = sum(np.exp(-(np.hypot(px-s*.138, (py+.030)/1.15)/(.052+.022*cloud))**2) for s in (-1, 1))
    rim = np.minimum(.1895-abs(px), .1295-abs(py))
    bloom = (.18+.52*smooth(.34, .72, cloud)+.75*np.clip(posts, 0, 1)+.35*np.exp(-rim/.016))*(1-.80*hands)*(.62+.76*fine)
    page = np.ones((h, w, 3))*rgb("8f928c")*(.80+.36*broad)[..., None]
    dust = smooth(.40, .75, noise(w, h, 120, seed+8, 5))*(1-hands)
    page = page*(1-.45*dust[..., None])+rgb("7d786a")*.45*dust[..., None]
    cover = .58*np.clip(bloom, 0, 1)**1.25+.16*dust
    # Spray from the vent, dried where it fell. The larger drops left a ring.
    for k in range(170):
        cx, cz, far = ((0, .010, .044), (-.138, -.030, .026), (.138, -.030, .026), (0, 0, .13))[min(3, k % 5)]
        q = np.hypot(px-rng.normal(cx, far), py-rng.normal(cz, far*.8))
        r = min(.0030, .0006*np.exp(rng.normal(0, .60)))
        spot = rng.uniform(.35, .95)*smooth(r+.0006, r-.0003, q)*(1 if r < .0014 else .35+.65*smooth(.0016, .0004, abs(q-r+.0004)))
        page = page*(1-.7*spot[..., None])+rgb("b4b5ab")*.7*spot[..., None]
        cover = np.maximum(cover, .62*spot)
    # A sleeve or a rag has been across it once.
    a = rng.uniform(-.5, .5)
    across = (px*sin(a)+py*cos(a)-rng.uniform(-.05, .05))
    cover *= 1-.45*np.exp(-(across/.018)**4)*smooth(.35, .6, noise(w, h, 44, seed+9))
    return np.rot90(np.clip(page, 0, 1)), np.rot90(np.clip(cover, 0, .92))


def leak():
    """What has come out under the lid of the sixth cell for years: it runs down over
    the figure and dries on the way, white where it is old and thick. Drawn upright
    and laid on its side."""
    x, y, w, h = CELLS["leak"]
    w, h = h, w
    v, u = np.mgrid[0:h, 0:w].astype(float)
    down = v/h
    body = np.zeros((h, w))
    rng = np.random.default_rng(1201)
    for k, (at, end, wide) in enumerate(((.52, 1.05, .150), (.36, .74, .085), (.66, .92, .070), (.24, .42, .050), (.80, .55, .045), (.45, 1.05, .060))):
        lane = w*(at+.030*np.sin(down*5.+2.1*k)+.05*(noise(1, h, 70, 1210+k)-.5))
        # It is widest under the rim, thins out, and every tongue ends in a drop.
        half = w*wide*(.55+.9*np.exp(-down/.10)+.35*np.exp(-((down-end+.03)/.035)**2))
        body = np.maximum(body, smooth(1.12, .72, abs(u-lane)/half+.55*(noise(w, h, 17, 1220+k, 4)-.5))*smooth(end+.012, end-.012, down))
    body = np.maximum(body, smooth(.012, -.012, down-.085*(1-(2.1*(u/w-.5))**2)-.10*(noise(w, h, 22, 1231, 3)-.5)))
    halo = np.clip(nd.gaussian_filter(body, 5.)*1.5-body, 0, 1)
    old = smooth(.40, .66, noise(w, h, 24, 1232, 4)+.20*np.exp(-down/.2))
    page = rgb("b9bab0")*(.62+.60*noise(w, h, 6, 1233, 3))[..., None]*np.ones((h, w, 3))
    page = page*(1-.5*(1-old)[..., None])+rgb("6f746e")*.5*(1-old)[..., None]
    copper = smooth(.52, .74, noise(w, h, 32, 1234, 4))*np.exp(-((down-.10)/.22)**2)
    page = page*(1-.55*copper[..., None])+rgb("5f8f85")*(.6+.6*noise(w, h, 9, 1235))[..., None]*.55*copper[..., None]
    lip = np.clip(body-nd.shift(body, (0, 1.6)), 0, 1)
    page *= (1-.30*lip)[..., None]
    cover = np.clip(np.maximum(.95*body*(.55+.45*old), .20*halo), 0, 1)*smooth(0, 5, border(w, h))
    return np.rot90(np.clip(page, 0, 1)), np.rot90(cover)


def rag():
    """Glass cloth from the canteen, a millimetre to the pixel: blue stripes along both
    sides, washed grey, and holes with bleached lips where it has mopped up acid."""
    x, y, w, h = CELLS["rag"]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    r = np.random.default_rng(1301)
    warp = nd.gaussian_filter1d(r.standard_normal((h, w)), 5, axis=1)
    weft = nd.gaussian_filter1d(r.standard_normal((h, w)), 5, axis=0)
    weave = .5*warp/warp.std()+.5*weft/weft.std()
    plain = ((u.astype(int)+v.astype(int)) % 2)*2.-1.
    base = rgb("8c8a7e")*np.ones((h, w, 3))*(1+.05*weave+.05*plain)[..., None]
    stripe = np.zeros((h, w))
    for c, half in ((14, 4), (24, 1.6), (h-15, 4), (h-25, 1.6), (h/2, 1.4)): stripe = np.maximum(stripe, smooth(half+.8, half-.8, abs(v-c)))
    base = base*(1-.62*stripe[..., None])+rgb("44525e")*(1+.07*weave)[..., None]*.62*stripe[..., None]
    # Grease and rust from the hands it was meant for.
    dirt_ = smooth(.42, .74, noise(w, h, 62, 1302, 5))
    base = base*(1-.50*dirt_[..., None])+rgb("4a4338")*.50*dirt_[..., None]
    spots = smooth(.56, .86, noise(w, h, 19, 1303, 4))
    base = base*(1-.42*spots[..., None])+rgb("4b3a2c")*.42*spots[..., None]
    # One end has been in it: bleached, stiff and eaten.
    far = np.hypot((u-w*.94)/70., (v-h*.80)/52.)+.45*(noise(w, h, 44, 1304, 4)-.5)
    pale, tide = smooth(1.05, .72, far), np.exp(-((far-1.02)/.07)**2)
    base = base*(1-.72*pale[..., None])+rgb("b8b6a6")*(1+.05*weave)[..., None]*.72*pale[..., None]
    base = base*(1-.40*tide[..., None])+rgb("5c4a30")*.40*tide[..., None]
    eaten = smooth(.700, .715, noise(w, h, 13, 1305, 3)+.30*(pale-1))
    # Hem along the short ends, sewn twice.
    hem = smooth(9, 8, np.minimum(u, w-1-u))
    base *= (1-.10*hem-.28*np.exp(-((np.minimum(u, w-1-u)-7.5)/.7)**2)*((v.astype(int) % 4) < 2))[..., None]
    fray = np.minimum(np.minimum(v, h-1-v), np.minimum(u, w-1-u)) > 1.2+1.4*noise(w, h, 5, 1306)
    return np.clip(base, 0, 1), (1-eaten)*fray


def blister():
    """Gloss paint that the vapour of the cells has lifted and dropped in flakes."""
    x, y, w, h = CELLS["blister"]
    v, u = np.mgrid[0:h, 0:w].astype(float)
    where = np.exp(-((v/h-.62)/.34)**2)*smooth(0, .12, u/w)*smooth(1, .88, u/w)
    f = noise(w, h, 26, 991, 4)
    lost = smooth(.62, .67, f*.72+.36*where*noise(w, h, 90, 992)*1.5)
    bubble = smooth(.52, .60, noise(w, h, 9, 993, 2)*.65+.35*where)*where*(1-lost)
    lip = np.clip(nd.gaussian_filter(lost, 1.6)-lost, 0, 1)*2.
    page = rgb("7d7768")*(.72+.5*noise(w, h, 5, 994, 3))[..., None]*np.ones((h, w, 3))
    page = page*lost[..., None]+rgb("1f2522")*(1-lost)[..., None]
    rust = smooth(.6, .8, noise(w, h, 34, 995))*lost
    page = page*(1-.45*rust[..., None])+rgb("4a3322")*.45*rust[..., None]
    return np.clip(page, 0, 1), np.clip(np.maximum.reduce([.93*lost, .55*lip, .30*bubble]), 0, 1)*smooth(0, 8, border(w, h))


def strip_card(i):
    """Paper beside the terminals: pairs counted in pencil."""
    x, y, w, h = CELLS[f"strip_{i}"]
    seed = 860+9*i
    page = paper(w, h, ["b9ad8c", "a99e80", "c0b594", "b0a27c"][i], seed, .5, 1)
    first = (1, 27, 53, 79)[i]

    def marks(d):
        for k in range(13): d.line((8+k*23.6, 3, 8+k*23.6, h-4), 120, 1)
    page = ink(page, marks, "3a352c", .5, seed+1, .4, .4)
    page = ink(page, lambda d: [d.text((11+k*23.6, h/2), str(first+2*k), 235, font(HAND, 17), anchor="lm") for k in range(12)], "2b2a2c", .72, seed+2, .4, .4)
    return rubbed(page, .35, seed+3, "5f543d"), np.ones((h, w))


def masked():
    """Masking tape with a word on it."""
    x, y, w, h = CELLS["tape_b"]
    page = paper(w, h, "a8986c", 871, .3, 0)
    rng = np.random.default_rng(872)
    crepe = nd.gaussian_filter(rng.standard_normal((h, w)), (6, .8))
    page *= (1+.05*crepe/crepe.std())[..., None]
    page = ink(page, lambda d: d.text((w/2, h/2), "spares", 240, font(HAND, 44), anchor="mm"), "24242a", .85, 873, .5, .2)
    v, u = np.mgrid[0:h, 0:w]
    torn = 5*(noise(w, h, 9, 874, 3)-.5)
    return rubbed(page, .45, 875, "5a5040"), smooth(1, 3, u+torn)*smooth(1, 3, w-1-u+torn)


def equipment():
    out = {f"kick_{i}": engraved(f"kick_{i}", text, 801+7*i) for i, text in enumerate(LINES)}
    out |= {f"bay_{i}": typed(f"bay_{i}", text, 831+7*i, note=(None, "26 pr. to CO", None, "spare 14 - 26")[i], foot=("26 PR.", None, "26 PR.", None)[i]) for i, text in enumerate(LINES)}
    out |= {f"door_{i}": engraved(f"door_{i}", text, 881+7*i, "a79c80", "23241f", .46) for i, text in enumerate(LINES[:3])}
    out |= {f"cell_{i}": cell_label(i) for i in range(4)} | {f"digit_{n}": digit(n) for n in range(1, 9)} | {f"strip_{i}": strip_card(i) for i in range(4)}
    out |= {"volts": meter("volts", "VOLTS D.C.", 60, 47.5, 911), "amps": meter("amps", "AMPERES", 50, 6., 921), "check": check(), "drawing": drawing(),
            "ring_a": ring_mark("ring_a", 931, .35), "ring_b": ring_mark("ring_b", 938, .15), "burn_a": burn("burn_a", 941), "burn_b": burn("burn_b", 947),
            "acid_a": acid("acid_a", 951, "8f8b78"), "acid_b": acid("acid_b", 955, "7f9086"), "blister": blister(), "leak": leak(), "rag": rag(), "tape_b": masked(),
            "news": news(), "lid_a": lid("lid_a", 1101), "lid_b": lid("lid_b", 1130), "keyed": keyed(), "knock": knock(), "heels": heels(),
            "keep_clear": plate("keep_clear", "KEEP CLEAR", "b4a988", "1f211d", 471, 66, (7, 3, 3.4), .9)}
    return out


def build():
    sheet = np.zeros((SIZE[1], SIZE[0], 4))
    sheet[..., :3] = .3
    drawn = {
        "telemetry": plate("telemetry", "PATCH  /  TELEMETRY", "b08a3e", "1b201d", 401, 88, (9, 3, 4), 1.0),
        "store": plate("store", "COMMUNICATIONS   •   2", "b4a98a", "23241f", 421, 56, (7, 8, 3.2), 1.0),
        "line_room": plate("line_room", "LINE ROOM", "1c2421", "c9bfa2", 442, 56, (5, 2, 2.6), .8),
        "web_a": web("web_a", 501, 6), "web_b": web("web_b", 522, 0),
        "pencil_a": pencil("pencil_a", [("1 - 26", (10, 4))], 601, 46), "pencil_b": pencil("pencil_b", [("27 - 52", (10, 4))], 612, 46),
        "pencil_c": pencil("pencil_c", [("53 - 78", (10, 4))], 623, 46), "pencil_d": pencil("pencil_d", [("spare  79 - 104", (10, 6))], 634, 40),
        "pencil_e": pencil("pencil_e", [("ckt 7", (12, 6))], 645, 44), "pencil_f": pencil("pencil_f", [("x x  26 pr", (10, 6))], 656, 42),
    }
    for i in range(4): drawn["tag_"+"abcd"[i]] = tag(i)
    drawn.update(hole_a=hole("hole_a", 701, False), hole_b=hole("hole_b", 712, True), plug_a=plug("plug_a", 723), plug_b=plug("plug_b", 734),
                 tape=tape("tape", 745), scuff_a=scuff("scuff_a", 756, .25), scuff_b=scuff("scuff_b", 767, .45))
    drawn |= equipment()
    for key, (page, cover) in drawn.items():
        x, y, w, h = CELLS[key]
        sheet[y:y+h, x:x+w, :3] = page
        sheet[y:y+h, x:x+w, 3] = cover
    rng = np.random.default_rng(7)
    Image.fromarray(np.clip(sheet*255+rng.random(sheet.shape), 0, 255).astype("u1")).save(OUT, compress_level=9)
    print(f"{OUT.name}  {SIZE[0]}x{SIZE[1]}  {OUT.stat().st_size/1e6:.2f} MB")


if __name__ == "__main__":
    build()
