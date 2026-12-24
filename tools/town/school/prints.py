#!/usr/bin/env python3
"""Everything in the school that somebody drew, painted, typed or printed, on one sheet.

	python tools/town/school/prints.py        needs numpy, scipy, Pillow. 5 s.

Writes game/town/school/prints.png, 2048 square: colour as the eye sees it, alpha
is what is there. things.py lays its papers over the same CELLS (left, top, width,
height in pixels).
"""
from math import pi, sin, cos
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT/"game/town/school/prints.png"
SIZE = 2048
FONTS = {"hand": "game/ui/fonts/Caveat.ttf", "bold": "game/ui/fonts/BarlowCondensed-ExtraBold.ttf",
         "sans": "game/ui/fonts/Barlow-SemiBold.ttf", "type": "game/ui/fonts/IBMPlexMono-Medium.ttf"}
NAMES = """Amy Ben Becky Carl Dawn Danny Erin Frank Gail Greg Holly Ian Jamie Jesse Kara Kyle
Laurie Lee Mandy Mark Megan Nate Nicole Owen Pam Patrick Rachel Ricky Robin Ryan Sara Scott
Shawn Stacy Steve Tammy Teresa Tim Todd Tommy Tracy Travis Vicky Wade Wendy Will Zach Carol""".split()
CELLS = {"sun": (0, 0, 640, 640), "drawing": (648, 0, 640, 470), "back": (1296, 0, 640, 470),
         "biscuit": (648, 478, 420, 162), "exit": (1076, 478, 420, 162), "room": (1504, 478, 200, 162), "switch": (1712, 478, 200, 162)}
for i in range(14): CELLS[f"fish_{i}"] = (292*(i % 7), 648+212*(i//7), 284, 204)
for i in range(48): CELLS[f"name_{i}"] = (170*(i % 12), 1080+76*(i//12), 162, 68)
CELLS |= {"notice": (0, 1392, 420, 560), "bell": (428, 1392, 420, 560), "menu": (856, 1392, 420, 560), "tray": (1284, 1392, 300, 300)}
rng = np.random.default_rng(1951)


def font(name, size): return ImageFont.truetype(str(ROOT/FONTS[name]), size)

def cloud(w, h, scale, seed):
    x = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((h, w)), scale, mode="wrap")
    return x/x.std()

def paper(w, h, tint, seed, stain=.05):
    a = np.ones((h, w, 3))*np.array(tint)
    a *= (1+.02*cloud(w, h, 1., seed)+stain*.5*cloud(w, h, 40., seed+1))[..., None]
    y, x = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(x, w-1-x), np.minimum(y, h-1-y))
    a *= (1-.14*np.exp(-edge/9.))[..., None]
    # The river was in the air for a week. Paper goes brown from below.
    a *= 1-(.16*np.clip((y/h-.72)/.28, 0, 1)**2)[..., None]*np.array([.6, 1., 1.6])
    return a

class Page:
    def __init__(self, w, h, tint=None, seed=0):
        self.w, self.h, self.seed = w, h, seed
        self.a = paper(w, h, tint, seed) if tint is not None else np.zeros((h, w, 3))
        self.alpha = np.ones((h, w)) if tint is not None else np.zeros((h, w))
    def mask(self, draw):
        """Drawn three times as large and shrunk."""
        im = Image.new("L", (self.w*3, self.h*3)); draw(ImageDraw.Draw(im)); return np.asarray(im.resize((self.w, self.h), Image.LANCZOS))/255.
    def ink(self, mask, colour, share=1., opaque=False):
        m = (mask*share)[..., None]; self.a = self.a*(1-m)+np.array(colour)*m
        if opaque: self.alpha = np.maximum(self.alpha, mask)
    def crayon(self, mask, colour, seed=0, press=.8):
        """Wax stays on the grain of the paper, and a child goes to and fro."""
        g = cloud(self.w, self.h, .9, self.seed+seed+77)
        y, x = np.mgrid[0:self.h, 0:self.w]; angle = .6+seed*.7
        to = np.sin((x*cos(angle)+y*sin(angle))*.75+cloud(self.w, self.h, 9., seed+5)*1.6)
        self.ink(mask*np.clip(press+.32*g+.22*to, 0, 1), colour)
    def text(self, at, words, name, size, colour, anchor="mm", share=.92, tilt=0.):
        def d(draw): draw.multiline_text((at[0]*3, at[1]*3), words, font=font(name, size*3), fill=255, anchor=anchor, align="center", spacing=size)
        m = self.mask(d)
        if tilt: m = nd.rotate(m, tilt, reshape=False, order=1)
        self.ink(np.clip(m, 0, 1), colour, share)
    def line(self, points, width):
        def d(draw):
            p = [(x*3, y*3) for x, y in points]; draw.line(p, fill=255, width=int(width*3), joint="curve")
            for x, y in (p[0], p[-1]): draw.ellipse((x-width*1.5, y-width*1.5, x+width*1.5, y+width*1.5), fill=255)
        return self.mask(d)
    def shape(self, points): return self.mask(lambda d: d.polygon([(x*3, y*3) for x, y in points], fill=255))

def wobble(points, amount, seed):
    r = np.random.default_rng(seed); p = np.array(points, float); n = len(p)
    j = nd.gaussian_filter1d(r.standard_normal((n, 2)), max(1., n/14), axis=0, mode="wrap"); return p+j/max(j.std(), 1e-6)*amount

def oval(cx, cy, rx, ry, n=70, a=0., b=2*pi): return [(cx+rx*cos(t), cy+ry*sin(t)) for t in np.linspace(a, b, n)]

def sun():
    """Painted on plaster by a teacher, gone over by others since."""
    p = Page(640, 640); c = 320
    for turn, (tone, grow) in enumerate([((.55, .38, .10), 1.03), ((.80, .56, .13), 1.), ((.86, .64, .20), .985)]):
        rays = np.zeros((640, 640))
        for i in range(14):
            a = i*2*pi/14+.05*sin(i*2.3+turn); w = .085+.012*sin(i*1.7)
            tip = (292+14*sin(i*3.1))*grow
            rays = np.maximum(rays, p.shape(wobble([(c+206*cos(a-w), c+206*sin(a-w)), (c+tip*cos(a), c+tip*sin(a)), (c+206*cos(a+w), c+206*sin(a+w))], 1.5, i+turn*20)))
        disc = p.shape(wobble(oval(c, c, 186*grow, 186*grow), 1.6, 90+turn))
        both = np.maximum(rays, disc)
        brush = .90+.07*nd.gaussian_filter1d(cloud(640, 640, 1.2, 40+turn), 14, axis=1)
        p.ink(both, np.array(tone), 1., True); p.a *= np.where(both[..., None] > .1, brush[..., None], 1)
    dark = (.10, .085, .07)
    for x in (-74, 74):
        p.ink(p.shape(oval(c+x, 288, 58, 56)), (.86, .84, .76), .5)
        p.ink(p.line(wobble(oval(c+x, 288, 60, 58), 1., 3), 11), dark, .93)
        p.ink(p.shape(oval(c+x+6, 292, 10, 12)), dark, .95)
    p.ink(p.line(oval(c, 292, 18, 14, 20, pi, 2*pi), 10), dark, .93)
    for s in (-1, 1): p.ink(p.line([(c+s*134, 282), (c+s*178, 268)], 10), dark, .93)
    p.ink(p.line(oval(c, 352, 92, 62, 40, .25, pi-.25), 9), (.42, .16, .10), .9)
    for x in (-112, 112): p.ink(np.clip(nd.gaussian_filter(p.shape(oval(c+x, 372, 26, 18)), 6), 0, 1), (.72, .30, .16), .55)
    flakes = nd.gaussian_filter(np.random.default_rng(8).standard_normal((640, 640)), 2.2); flakes /= flakes.std()
    worn = np.clip((flakes+.5*cloud(640, 640, 30., 9)-2.55)*4, 0, 1); p.alpha *= 1-worn
    return p

FISH = [(.72, .30, .12), (.16, .34, .56), (.24, .46, .22), (.78, .58, .14), (.46, .24, .46), (.14, .44, .46), (.70, .40, .42)]
def fish(i):
    p = Page(284, 204); r = np.random.default_rng(300+i)
    rx, ry = r.uniform(76, 92), r.uniform(44, 66); cx, cy = 118, 102; tail = r.uniform(34, 56)
    body = oval(cx, cy, rx, ry, 60, .32, 2*pi-.32)
    x0 = cx+rx*.92; out = body[::-1][:]
    out = [(x0+4, cy-14), *[(min(278, x0+tail+18), cy-tail), (min(266, x0+tail), cy), (min(278, x0+tail+18), cy+tail)], (x0+4, cy+14), *body]
    m = p.shape(wobble(out, r.uniform(.8, 2.), i))
    page = paper(284, 204, [(.80, .76, .66), (.74, .76, .72), (.80, .70, .60)][i % 3], 500+i, .06)
    p.a = page; p.alpha = np.clip((m-.35)*3, 0, 1); p.seed = i*11
    a, b = FISH[i % 7], FISH[(i*3+2) % 7]
    if i % 4 == 0:
        for k in range(5): p.crayon(m*p.line([(cx-60+k*34, cy-80), (cx-70+k*34, cy+80)], 13), a if k % 2 else b, k)
    elif i % 4 == 1:
        p.crayon(m, a, i, .62)
        for k in range(16): p.crayon(m*p.line(oval(cx-44+(k % 5)*30, cy-34+(k//5)*26, 13, 12, 14, -1.3, 1.3), 3.5), b, k)
    elif i % 4 == 2:
        for k in range(18): p.crayon(m*p.shape(oval(r.uniform(50, 230), r.uniform(50, 155), 9, 9, 16)), FISH[k % 7], k)
        p.crayon(m*(1-nd.binary_erosion(m > .5, iterations=5)), a, 2)
    else:
        p.crayon(m, b, i, .55); p.crayon(m*p.line([(20, cy), (250, cy+8)], 16), a, 3)
    eye = (cx-rx*.62, cy-ry*.24)
    p.ink(p.shape(oval(*eye, 11, 11)), (.86, .84, .76)); p.ink(p.shape(oval(eye[0]-2, eye[1]+1, 5, 5)), (.06, .05, .05))
    p.ink(p.line(oval(cx-rx*.80, cy+ry*.25, 15, 10, 14, .2, 1.8), 4), (.10, .08, .08), .8)
    p.text((cx+26, cy+ry*.55), NAMES[(i*5+3) % 48], "hand", 26, (.12, .11, .14), tilt=r.uniform(-7, 7))
    p.ink(p.shape(oval(cx+4, cy-ry+9, 4, 4)), (.02, .02, .02), .8)
    return p

def drawing(axe=False):
    """With axe it is the one that lies in the cupboard when she has come in with it: drawn before, the same evening."""
    p = Page(640, 470, (.80, .77, .68), 21)
    p.crayon(p.shape([(0, 404), (160, 396), (420, 408), (640, 398), (640, 470), (0, 470)]), (.20, .36, .56), 1, .5)
    for i, (x, y) in enumerate([(66, 160), (150, 214), (232, 150), (120, 296)]):
        f = p.line(wobble(oval(x, y, 34, 17, 40), 1.4, i), 5); p.crayon(f, FISH[i], i, .95)
        p.crayon(p.line([(x+33, y), (x+56, y-16), (x+55, y+16), (x+33, y)], 5), FISH[i], i, .95); p.ink(p.shape(oval(x-18, y-4, 3, 3)), (.1, .1, .1))
        p.ink(p.line([(x, y-17), (x+2, 0)], 1.4), (.3, .3, .32), .5)
    p.crayon(p.shape(wobble(oval(352, 84, 46, 45), 1.6, 5)), (.84, .62, .12), 3, .85)
    for k in range(11):
        a = k*2*pi/11; p.crayon(p.line([(352+56*cos(a), 84+55*sin(a)), (352+(76+6*sin(k*2.))*cos(a), 84+77*sin(a))], 6), (.84, .62, .12), k, .9)
    for x in (334, 370): p.ink(p.line(oval(x, 80, 13, 13, 30), 3.5), (.08, .08, .1), .85)
    for k in range(3):
        x = 268+k*72; p.crayon(p.line(wobble([(x, 396), (x, 300), (x+56, 298), (x+57, 396), (x, 396)], .9, k), 6), (.36, .22, .13), k, .95)
        p.ink(p.shape(oval(x+46, 350, 4, 4)), (.1, .08, .08))
    p.crayon(p.shape([(414, 384), (466, 382), (468, 395), (414, 395)]), (.88, .66, .14), 5, .9)
    # He is taller than the sun is high. He has no face, only the coat and the hood.
    man = wobble([(560, 402), (556, 210), (536, 214), (524, 316), (512, 312), (528, 186), (562, 150), (566, 96), (586, 74), (606, 96), (606, 150), (634, 190), (636, 330), (624, 330), (618, 214), (610, 212), (612, 402)], 1.5, 12)
    p.crayon(p.shape(man), (.82, .64, .10), 9, .86); p.ink(p.line([*map(tuple, man), tuple(man[0])], 3), (.30, .22, .06), .55)
    p.crayon(p.shape(oval(586, 108, 13, 18)), (.07, .07, .08), 2, 1.)
    if axe:
        # He has pressed hard: the handle twice, the iron over and over, red as the one in the hall.
        p.crayon(p.line(wobble([(537, 372), (523, 330), (506, 272), (484, 206)], .8, 31), 9), (.40, .23, .11), 31, .98); p.crayon(p.line([(535, 368), (507, 280), (486, 212)], 6), (.32, .18, .09), 32, .9)
        iron = wobble([(498, 190), (478, 196), (452, 188), (437, 200), (440, 236), (452, 250), (474, 222), (503, 212), (524, 199), (520, 191)], 1.2, 33)
        for k in (34, 35): p.crayon(p.shape(iron), (.54, .13, .09), k, .84)
        p.crayon(p.line([(437, 199), (438, 222), (451, 251)], 5), (.22, .22, .25), 36, 1.); p.ink(p.line([*map(tuple, iron), tuple(iron[0])], 2.6), (.16, .06, .05), .6)
        p.crayon(p.shape(oval(518, 314, 11, 9)), (.82, .64, .10), 37, 1.)
    p.text((70, 440), "OWEN", "hand", 40, (.14, .12, .16), tilt=3)
    return p

def home():
    """The drawing for the corkboard at the station, a file of its own."""
    out = ROOT/"game/town/papers"; out.mkdir(exist_ok=True)
    for name, axe in (("drawing", False), ("drawing_axe", True)): Image.fromarray((np.clip(drawing(axe).a, 0, 1)*255+.5).astype("u1")).convert("RGB").save(out/f"{name}.png", optimize=True)

def back():
    p = Page(640, 470, (.79, .76, .68), 22)
    ghost = np.asarray(Image.fromarray((drawing().a*255).clip(0, 255).astype("u1")).transpose(Image.FLIP_LEFT_RIGHT).convert("L").filter(ImageFilter.GaussianBlur(3)))/255.
    p.a *= (1-.14*np.clip(.72-ghost, 0, 1))[..., None]
    # A black crayon, pressed hard: gone over more than once.
    for dx, dy in ((0, 0), (2.5, 1), (-2, 1.5), (.5, -2.5)):
        p.text((316+dx, 170+dy), "WAIT.", "hand", 150, (.05, .05, .08), tilt=1.5); p.text((320+dx, 310+dy), "SOMEBODY IS COMING.", "hand", 60, (.05, .05, .08), tilt=1.)
    return p

def plate(w, h, words, tint, ink, size, name="bold", seed=0, line=True):
    p = Page(w, h, tint, seed)
    if line: p.ink(p.line([(9, 9), (w-9, 9), (w-9, h-9), (9, h-9), (9, 9)], 3), ink, .8)
    p.text((w/2, h/2), words, name, size, ink); return p

def sheet_of(title, rows, seed, size=21):
    p = Page(420, 560, (.80, .78, .70), seed); p.text((210, 46), title, "bold", 34, (.10, .10, .13))
    p.ink(p.line([(34, 78), (386, 78)], 2), (.1, .1, .13), .8)
    for i, row in enumerate(rows): p.text((38, 112+i*(size+13)), row, "type", size-4, (.13, .13, .16), "lm")
    for x, y in ((14, 14), (406, 14)): p.ink(p.shape(oval(x, y, 5, 5)), (.32, .30, .26))
    return p

def tray():
    """The gravel tray of a cage, seen from above."""
    p = Page(300, 300, (.42, .36, .25), 60)
    for i in range(420):
        x, y = rng.uniform(0, 300, 2); a = rng.uniform(0, pi); l = rng.uniform(8, 34); s = rng.uniform(.5, 1.2)
        im = p.line([(x, y), (x+l*cos(a), y+l*sin(a))], 1.6); p.ink(im, np.array((.62, .54, .36))*s, .8)
    return p

def main():
    pages = {"sun": sun(), "drawing": drawing(), "back": back(),
             "biscuit": plate(420, 162, "BISCUIT", (.84, .81, .72), (.14, .13, .20), 78, "hand", 31, False),
             "exit": plate(420, 162, "EXIT", (.86, .84, .80), (.52, .03, .02), 128, "bold", 32, False),
             "room": plate(200, 162, "K", (.13, .20, .16), (.80, .78, .68), 112, "bold", 33),
             "switch": plate(200, 162, "MAIN\nWEST WING", (.55, .54, .50), (.08, .08, .08), 34, "bold", 34),
             "notice": sheet_of("HIGH WATER", ["If the river passes 21 feet:", "", "1. Stay with your class.", "2. Buses load at the front.", "3. Count at the door.", "4. Count on the bus.", "5. Last one out checks", "   every room.", "", "Mrs. Tate, Principal"], 41),
             "bell": sheet_of("BELLS", ["8:20   First bell", "8:25   Late bell", "10:10  Recess, K to 3", "10:30  Recess, 4 to 6", "11:40  Lunch, K to 3", "12:05  Lunch, 4 to 6", "1:50   Kindergarten home", "2:55   Buses"], 42),
             "menu": sheet_of("LUNCH", ["MON  Chili, cinnamon roll", "TUE  Fish sticks, peas", "WED  Grilled cheese, soup", "THU  Turkey, potatoes", "FRI  Pizza, corn", "", "Milk 25c"], 43), "tray": tray()}
    for i in range(14): pages[f"fish_{i}"] = fish(i)
    for i in range(48):
        p = Page(162, 68, [(.82, .79, .70), (.76, .78, .70), (.80, .74, .66)][i % 3], 700+i)
        p.text((81, 33), NAMES[i], "hand", 42, FISH[i % 7] if i % 5 else (.12, .12, .2), tilt=rng.uniform(-3, 3)); pages[f"name_{i}"] = p
    out = np.zeros((SIZE, SIZE, 4))
    for name, (x, y, w, h) in CELLS.items():
        p = pages[name]; assert (p.w, p.h) == (w, h), (name, p.w, p.h); assert x+w <= SIZE and y+h <= SIZE, name
        out[y:y+h, x:x+w, :3] = p.a; out[y:y+h, x:x+w, 3] = p.alpha
    # Bleed colour under what is cut away, or the edge goes black in the distance.
    hole = out[..., 3] < .5; i = nd.distance_transform_edt(hole, return_distances=False, return_indices=True)
    out[..., :3] = out[..., :3][i[0], i[1]]
    Image.fromarray((out.clip(0, 1)*255+.5).astype("u1")).save(OUT, optimize=True); print(OUT.relative_to(ROOT), OUT.stat().st_size)

if __name__ == "__main__":
    home() if sys.argv[1:] == ["home"] else main()
