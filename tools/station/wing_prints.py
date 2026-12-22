"""Plates, cable tags, pencil marks, screw holes and cobwebs of the line room on
one sheet.

Run with numpy, scipy and Pillow: python3 tools/station/wing_prints.py
Writes game/world/finishes/wing_prints.png. Colour is what the eye sees, alpha
is how much of what lies behind is covered. wing_set.py lays its prints out over
the same CELLS, given in pixels as left, top, width, height.
"""
import sys
from math import sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).parent))
from hall_papers import BOLD, HAND, ROOT, border, font, ink, noise, paper, rgb, rubbed, smooth

OUT = ROOT/"game/world/finishes/wing_prints.png"
SIZE = (1024, 640)
CELLS = {
    "telemetry": (0, 0, 1016, 142), "store": (0, 150, 640, 104), "line_room": (648, 150, 368, 80),
    "web_a": (0, 262, 248, 248), "web_b": (256, 262, 248, 248),
    "tag_a": (512, 262, 64, 104), "tag_b": (584, 262, 64, 104), "tag_c": (656, 262, 64, 104), "tag_d": (728, 262, 64, 104),
    "pencil_a": (800, 238, 220, 64), "pencil_b": (800, 306, 220, 64), "pencil_c": (512, 374, 220, 64), "pencil_d": (740, 374, 280, 64),
    "pencil_e": (512, 442, 220, 68), "pencil_f": (740, 442, 280, 68),
    "hole_a": (0, 516, 96, 124), "hole_b": (100, 516, 96, 124), "plug_a": (200, 516, 60, 60), "plug_b": (200, 580, 60, 60),
    "tape": (264, 516, 200, 124), "scuff_a": (468, 516, 272, 124), "scuff_b": (744, 516, 276, 124),
}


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
    for s in (12*w/{"telemetry": 864, "store": 549, "line_room": 305}[key], ):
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
    for key, (page, cover) in drawn.items():
        x, y, w, h = CELLS[key]
        sheet[y:y+h, x:x+w, :3] = page
        sheet[y:y+h, x:x+w, 3] = cover
    rng = np.random.default_rng(7)
    Image.fromarray(np.clip(sheet*255+rng.random(sheet.shape), 0, 255).astype("u1")).save(OUT, compress_level=9)
    print(f"{OUT.name}  {SIZE[0]}x{SIZE[1]}  {OUT.stat().st_size/1e6:.2f} MB")


if __name__ == "__main__":
    build()
