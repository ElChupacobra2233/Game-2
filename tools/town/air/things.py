"""The sheets of what stands beside a county road: signs, boards, wood, steel, tin.

  python things.py [--look=DIR] [--to=DIR]

Writes game/town/air/things_sheet.png (colour, roughness) and things_relief.png
(slope to the right and up, cavity, film that throws light back), as air/solid.gdshader
reads them, and things_patches.json with the place of every patch. 448 pixels to a
metre, 1024 for the mailbox. air/things.gd builds the things from it.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = next(d for d in (*Path(__file__).resolve().parents, Path.cwd()) if (d/"game/project.godot").exists())
AIR = Path(next((a[5:] for a in sys.argv[1:] if a.startswith("--to=")), ROOT/"game/town/air"))
FONT = str(ROOT/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf")
WIDE, TALL = 2048, 2048
rng = np.random.default_rng(19971115)

YELLOW, GREEN, WHITE, BLACK, BLUE, RED = (214, 150, 22), (22, 78, 48), (206, 204, 192), (18, 18, 17), (26, 48, 98), (132, 20, 18)
# name: metres, shape, board, ink, lines of text with their height in metres and where they stand (0 is the middle)
SIGNS = {
    "school": ((1.52, .62), "board", GREEN, WHITE, [("BELLWETHER", .17, .115), ("ELEMENTARY", .17, -.115)]),
    "school_ahead": ((1.07, 1.07), "diamond", YELLOW, BLACK, [("SCHOOL", .125, .20), ("BUS STOP", .15, .0), ("AHEAD", .125, -.20)]),
    "west_bench": ((1.22, .30), "board", GREEN, WHITE, [("WEST BENCH", .16, .0)]),
    "cider_bridge": ((1.32, .30), "board", GREEN, WHITE, [("CIDER BRIDGE", .16, .0)]),
    "quarry_road": ((1.27, .30), "board", GREEN, WHITE, [("QUARRY ROAD", .16, .0)]),
    "sheriff": ((1.32, .62), "board", BLUE, WHITE, [("SHERIFF", .20, .11), ("BELLWETHER CO.", .13, -.14)]),
    "pine_rest": ((1.22, .62), "board", BLUE, WHITE, [("PINE REST", .19, .11), ("MOTEL", .15, -.14)]),
    "road_closed": ((1.52, .76), "board", WHITE, BLACK, [("ROAD", .24, .15), ("CLOSED", .24, -.15)]),
    "high_water": ((1.07, 1.07), "diamond", YELLOW, BLACK, [("WATER", .118, .175), ("OVER", .135, .0), ("ROAD", .118, -.175)]),
    "speed_35": ((.61, .76), "board", WHITE, BLACK, [("SPEED", .115, .27), ("LIMIT", .115, .125), ("35", .33, -.135)]),
    "stop": ((.76, .76), "stop", RED, WHITE, [("STOP", .215, .0)]),
}
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&-"


def cloud(h, w, size, stretch=(1., 1.)):
    a = ndimage.gaussian_filter(rng.normal(size=(h, w)), (size*stretch[0], size*stretch[1]), mode="wrap")
    return a/max(1e-6, a.std())


def soft(a, lo, hi):
    t = np.clip((a-lo)/(hi-lo), 0., 1.)
    return t*t*(3.-2.*t)


def shape(kind, w, h, inset=0., round_=.045):
    """Signed distance in metres to the edge of a board, less than 0 inside."""
    def at(x, y):
        if kind == "diamond":
            u, v, a, b = (x+y)*.7071, (x-y)*.7071, w*.3535, w*.3535
        else: u, v, a, b = x, y, w*.5, h*.5
        r = round_
        q = np.hypot(np.maximum(np.abs(u)-a+r, 0.), np.maximum(np.abs(v)-b+r, 0.))+np.minimum(np.maximum(np.abs(u)-a+r, np.abs(v)-b+r), 0.)-r
        if kind == "stop": q = np.maximum(q, (np.abs(x)+np.abs(y))*.7071-w*.5)
        return q+inset
    return at


class Patch:
    def __init__(self, w, h, scale=448):
        self.scale, self.w, self.h = scale, w, h
        self.px = (int(round(h*scale)), int(round(w*scale)))
        y, x = np.mgrid[:self.px[0], :self.px[1]]
        self.x, self.y = (x+.5)/scale-w*.5, h*.5-(y+.5)/scale
        self.colour = np.zeros(self.px+(3,))
        self.rough = np.full(self.px, .5)
        self.high = np.zeros(self.px)       # Millimetres.
        self.film = np.zeros(self.px)

    def lay(self, mask, colour, rough=None, film=None):
        m = np.clip(mask, 0., 1.)
        self.colour += (np.asarray(colour, float)/255.-self.colour)*m[..., None]
        if rough is not None: self.rough += (rough-self.rough)*m
        if film is not None: self.film += (film-self.film)*m

    def words(self, text, tall, up, across=0., like=None):
        k = 4
        font = ImageFont.truetype(FONT, 400)
        l, t, r, b = font.getbbox(like or text)
        size = tall*self.scale*k
        font = ImageFont.truetype(FONT, int(400*size/(b-t)))
        l, t, r, b = font.getbbox(text)
        im = Image.new("L", (self.px[1]*k, self.px[0]*k))
        room = self.w*self.scale*k
        ImageDraw.Draw(im).text(((room-(r-l))*.5-l+across*self.scale*k, (self.h*.5-up)*self.scale*k-(b-t)*.5-t), text, 255, font)
        return np.asarray(im.resize((self.px[1], self.px[0]), Image.BOX))/255.

    def age(self, dirt=1., green=1., edge=None):
        """Years of rain and sun."""
        h, w = self.px
        s = self.scale/512.
        fade = soft(cloud(h, w, 40*s), -1.5, 2.)
        grey = self.colour.mean(-1, keepdims=True)
        self.colour += ((grey*.35+self.colour*.65)*1.06-self.colour)*(.55*fade[..., None])
        self.colour *= (1.+.018*rng.normal(size=self.px)+.03*cloud(h, w, 3*s))[..., None]
        runs = soft(cloud(1, w, 3.2*s)*.8+cloud(h, w, 3*s, (22., 1.)), .4, 2.6)*np.linspace(.35, 1., h)[:, None]
        self.lay(runs*.34*dirt, (52, 46, 36), .75)
        self.film *= 1.-.45*runs*dirt
        if edge is not None:
            moss = np.exp(np.minimum(0., edge)/.022)*soft(cloud(h, w, 9*s), -.4, 1.8)
            self.lay(moss*.62*green, (44, 50, 26), .9)
            self.film *= 1.-.8*np.clip(moss*green, 0., 1.)

    def scratch(self, count, long_=.12):
        im = Image.new("L", (self.px[1]*2, self.px[0]*2))
        pen = ImageDraw.Draw(im)
        for _ in range(count):
            x, y, a = rng.uniform(0, self.px[1]*2), rng.uniform(0, self.px[0]*2), rng.normal(0., .7)
            l = rng.exponential(long_)*self.scale*2
            pen.line([(x, y), (x+l*np.cos(a), y+l*np.sin(a))], int(rng.uniform(70, 230)), int(rng.integers(1, 3)))
        m = np.asarray(im.resize((self.px[1], self.px[0]), Image.BOX))/255.
        self.lay(m*.6, (134, 134, 130), .6)
        self.film *= 1.-m
        self.high -= m*.12

    def bolt(self, x, y, r=.0075, rust=1.):
        d = np.hypot(self.x-x, self.y-y)
        a = np.arctan2(self.y-y, self.x-x)
        hexa = d*np.cos((a % (np.pi/3.))-np.pi/6.)
        washer = 1.-soft(d, r*1.9, r*2.1)
        head = 1.-soft(hexa, r*.9, r*1.05)
        self.lay((1.-soft(d, r*2., r*3.2))*.55, (40, 34, 26), .8)
        self.lay(washer, (118, 112, 102), .5, 0.)
        self.lay(head, (134, 126, 112), .42, 0.)
        self.high += washer*1.2+head*4.
        below = np.exp(-((self.x-x)/(r*.9))**2)*np.where(self.y < y, np.exp((self.y-y)/.11), 0.)*(1.-washer)
        self.lay(below*soft(cloud(*self.px, 3, (6., 1.)), -1.4, .8)*.62*rust, (92, 46, 20), .8)

    def shot(self, x, y, r=.0036):
        """A hole of a small rifle: paint gone in a ring, bare rim, rust below."""
        d = np.hypot(self.x-x, self.y-y)
        ring = r*(2.3+.5*np.sin(np.arctan2(self.y-y, self.x-x)*5.+x*90.))
        self.lay(1.-soft(d, ring, ring*1.25), (118, 114, 108), .5, 0.)
        self.lay((1.-soft(d, ring*1.1, ring*1.9))*.5, (74, 42, 24), .8)
        self.lay(1.-soft(d, r*.95, r*1.1), (3, 3, 3), .9, 0.)
        self.high -= 3.*np.exp(-(d/(r*2.4))**2)
        below = np.exp(-((self.x-x)/(r*1.1))**2)*np.where(self.y < y, np.exp((self.y-y)/.09), 0.)
        self.lay(below*.5*(d > r), (88, 44, 20), .8)

    def done(self):
        s = self.scale/1000.
        dx = np.gradient(self.high, axis=1)*s
        dy = -np.gradient(self.high, axis=0)*s
        cavity = np.clip(1.-.35*np.maximum(0., ndimage.gaussian_filter(self.high, 5.*self.scale/512.)-self.high), .25, 1.)
        return np.dstack([np.clip(self.colour, 0., 1.), np.clip(self.rough, .05, 1.)]), \
            np.dstack([np.clip(.5-.5*dx, 0., 1.), np.clip(.5-.5*dy, 0., 1.), cavity, np.clip(self.film, 0., 1.)])


def sign(name):
    (w, h), kind, board, ink, lines = SIGNS[name]
    p = Patch(w, h)
    edge = shape(kind, w, h)(p.x, p.y)
    p.lay(np.ones(p.px), board, .42, .92)
    line = 1.-soft(np.abs(edge+.024), .0065, .0085)
    dark = ink == BLACK
    p.lay(line, ink, .5, 0. if dark else 1.)
    for text, tall, up in lines: p.lay(p.words(text, tall, up), ink, .5, 0. if dark else 1.)
    # Beads under the film, and the strips it was laid on in.
    p.high += .015*rng.normal(size=p.px)
    p.age(1., 1., edge)
    p.scratch(int(26*w*h/.5))
    at = [(-.3*w, 0.), (.3*w, 0.)] if w > 1.1 and kind == "board" else [(0., 0.)]
    for x, _ in at:
        for y in (h*.36, -h*.36) if h > .4 else (h*.30, -h*.30): p.bolt(x, y)
    for _ in range({"speed_35": 3, "high_water": 2, "cider_bridge": 1, "quarry_road": 2}.get(name, 0)):
        p.shot(rng.uniform(-.33, .33)*w, rng.uniform(-.28, .28)*h)
    # What the outline cuts away still counts in the small mip levels of the sheet.
    p.lay(soft(edge, .001, .004), board, .42, .92)
    return p


def wood(w=.25, h=1.5, dark=1.):
    p = Patch(w, h)
    n = p.px
    grain = cloud(*n, 1.1, (34., 1.))+.6*cloud(*n, 3., (30., 1.))
    p.lay(np.ones(n), np.array((104, 92, 76))*dark, .84)
    p.colour *= (1.+.13*grain+.05*cloud(*n, 30.))[..., None]
    p.lay(soft(grain, 1.1, 2.2)*.7, np.array((44, 37, 30))*dark, .9)
    p.high += .22*grain
    im = Image.new("L", (n[1]*2, n[0]*2))
    pen = ImageDraw.Draw(im)
    for _ in range(int(26*w*h/.37)):
        x, y, l = rng.uniform(0, n[1]*2), rng.uniform(-100, n[0]*2), rng.exponential(.13)*1024+30
        pen.line([(x+rng.normal(0, 1.5)*k*.2, y+l*k/8.) for k in range(9)], 255, int(rng.integers(1, 4)))
    crack = np.asarray(im.resize((n[1], n[0]), Image.BOX))/255.
    p.lay(crack*.9, (13, 11, 9), .95)
    p.high -= crack*2.2
    for _ in range(3):
        x, y = rng.uniform(-.4, .4)*w, rng.uniform(-.45, .45)*h
        d = np.hypot((p.x-x)*1.5, (p.y-y)*.8)
        p.lay((1.-soft(d, .008, .020))*.8, (50, 38, 26), .8)
        p.high += .5*np.sin(d*900.)*np.exp(-d/.018)
    p.lay(soft(cloud(*n, 16., (2.5, 1.)), .6, 2.)*.40, (56, 64, 38), .92)
    return p


def steel(w=.5, h=.5, rust=.5):
    """Hot-dip zinc after twenty winters."""
    p = Patch(w, h)
    n = p.px
    seeds = rng.uniform(0, 1, (int(1500*w*h/.25), 2))*np.array(n)
    from scipy.spatial import cKDTree
    yy, xx = np.mgrid[:n[0], :n[1]]
    _, which = cKDTree(seeds, boxsize=n).query(np.c_[yy.ravel()+.01, xx.ravel()+.01])
    tone = rng.normal(0., 1., len(seeds))[which].reshape(n)
    p.lay(np.ones(n), (122, 125, 124), .48)
    p.colour *= (1.+.055*tone+.06*cloud(*n, 24.))[..., None]
    p.rough += .05*tone
    p.lay(soft(cloud(*n, 14., (1.6, 1.)), .3, 2.)*.45, (150, 150, 143), .72)
    p.lay(soft(cloud(*n, 7., (3., 1.))+.5*cloud(*n, 30.), 1.5, 2.6)*rust, (86, 50, 28), .85)
    p.high += .10*cloud(*n, 26.)
    return p


def back():
    p = steel(1.0, .62, .15)
    p.colour *= .82
    p.lay(1.-soft(np.maximum(np.abs(p.x+.30)-.075, np.abs(p.y+.22)-.028), -.001, .001), (150, 146, 132), .7)
    p.lay(p.words("BELLWETHER CO. ROADS", .013, -.211, -.30)+p.words("5-91", .013, -.232, -.30), (28, 28, 28), .7)
    p.age(1.2, .4)
    return p


def stripes(w=2.44, h=.203):
    """A rail of a barricade: orange and white, falling to where the way is closed."""
    p = Patch(w, h)
    s = (p.x+p.y) % .305
    p.lay(np.ones(p.px), WHITE, .45, .85)
    p.lay(soft(np.minimum(s, .1525-s), -.001, .001), (206, 78, 14), .45, .9)
    p.high += .05*cloud(*p.px, 2., (1., 20.))
    p.age(1.3, .7, np.maximum(np.abs(p.x)-w*.5, np.abs(p.y)-h*.5))
    p.scratch(90, .07)
    for x in (-w*.40, w*.40): p.bolt(x, .0, .0065)
    chips = soft(cloud(*p.px, 2.2)+.8*cloud(*p.px, 14.), 2.0, 2.5)*soft(np.abs(p.y), .02, .10)
    p.lay(chips, (112, 98, 78), .85, 0.)
    p.high -= chips*.5
    return p


def tin(front=False):
    """The mailbox: grey enamel over sheet iron, 1024 pixels to the metre."""
    w, h = (.17, .23) if front else (.50, .42)
    p = Patch(w, h, 1024)
    n = p.px
    p.lay(np.ones(n), (128, 131, 130), .38)
    p.high += .9*cloud(*n, 46.)
    if front:
        for r, up in ((.060, .5), (.052, -.5)): p.high += up*1.4*np.exp(-((np.hypot(p.x, np.maximum(0., p.y-.03))-r)/.003)**2)*(p.y > -.09)
        tab = 1.-soft(np.maximum(np.abs(p.x)-.014, np.abs(p.y-.098)-.010), -.001, .001)
        p.high += tab*4.
        p.lay(p.words("U.S. MAIL", .020, -.045), (40, 41, 41), .5)
        p.lay(p.words("APPROVED BY THE POSTMASTER GENERAL", .0045, -.066), (52, 53, 53), .5)
        edge = np.maximum(np.abs(p.x)-w*.5, np.abs(p.y)-h*.5)
    else:
        for x in (-w*.47, w*.47): p.high += 1.2*np.exp(-((p.x-x)/.004)**2)
        edge = np.minimum(np.abs(p.y)-h*.5, 0.)
    p.age(1.2, .7, edge)
    p.scratch(40, .03)
    rust = soft(cloud(*n, 5.)*.7+cloud(*n, 26.)*.6+2.2*np.exp(edge/.012), 1.7, 2.7)
    p.lay(rust*.9, (92, 48, 24), .88)
    p.high -= rust*.25*(1.+.5*cloud(*n, 1.6))
    return p


def letter(c):
    """One tag of a set from the hardware store: a black letter on silver film."""
    p = Patch(.034, .052, 1536)
    n = p.px
    p.lay(np.ones(n), np.array((188, 184, 166))*rng.uniform(.88, 1.04), .40, .80)
    p.lay(p.words(c, .037, 0., 0., "H"), (17, 17, 17), .45, 0.)
    edge = np.maximum(np.abs(p.x)-p.w*.5, np.abs(p.y)-p.h*.5)
    # Sun takes the black first, and rain leaves its dirt where the film ends.
    p.lay(soft(cloud(*n, 9.)+.5*cloud(*n, 2.), .5, 2.4)*.34, (120, 116, 100), .6)
    grime = np.clip(np.exp(edge/.0021)*soft(cloud(*n, 5.), -1.3, 1.)*1.1+.55*soft(cloud(*n, 8., (2.4, 1.)), .5, 2.2), 0., 1.)
    p.lay(grime*.86, (45, 38, 27), .86)
    p.film *= 1.-.9*grime
    chips = soft(cloud(*n, 2.4)+.9*cloud(*n, 11.)+2.6*np.exp(edge/.0020)-1.2, 2.1, 2.5)
    p.lay(chips, (112, 113, 110), .55, 0.)
    p.scratch(4, .008)
    p.high += .16*soft(-edge, 0., .0009)-chips*.12+.05*cloud(*n, 7.)
    return p


def mile(text):
    """A mile marker is put together from a head and one plate to a digit."""
    p = Patch(.25, .155 if text == "MILE" else .225)
    p.lay(np.ones(p.px), GREEN, .42, .92)
    p.lay(p.words(text, .082 if text == "MILE" else .175, 0., 0., "H"), WHITE, .5, 1.)
    p.high += .015*rng.normal(size=p.px)
    p.age(1., 1., np.abs(p.x)-p.w*.5)
    p.scratch(5)
    if text == "MILE": p.bolt(0., .056, .006)
    return p


def cloth():
    p = Patch(.25, .25)
    weave = np.sin(p.x*2.*np.pi*320.)*np.sin(p.y*2.*np.pi*320.)
    p.lay(np.ones(p.px), (112, 102, 78), .92)
    p.colour *= (1.+.10*weave+.10*cloud(*p.px, 10.))[..., None]
    p.lay(soft(cloud(*p.px, 18.), .2, 2.)*.6, (50, 42, 30), .92)
    p.high += .25*weave+.8*cloud(*p.px, 12.)
    return p


def main():
    look = [Path(a[7:]) for a in sys.argv[1:] if a.startswith("--look=")]
    made = {name: sign(name) for name in SIGNS}
    made |= {"back": back(), "stripes": stripes(), "wood": wood(), "pole": wood(.5, 1.6, .62), "steel": steel(), "mail_side": tin(), "mail_front": tin(True), "cloth": cloth()}
    made |= {f"tag_{c}": letter(c) for c in LETTERS}
    made |= {f"mile_{c}": mile(c) for c in ("MILE", *"0123456789")}
    sheet, relief = np.zeros((TALL, WIDE, 4)), np.zeros((TALL, WIDE, 4))
    sheet[..., :3], sheet[..., 3], relief[...] = .4, .6, (.5, .5, 1., 0.)
    places, taken, step = {}, np.zeros((TALL//8, WIDE//8), int), 8
    for name, p in sorted(made.items(), key=lambda q: -q[1].px[0]):
        h, w = p.px
        gap = 6 if name.startswith("tag_") else 16
        # The highest free place, and there the one farthest to the left.
        a, b = -(-(h+2*gap)//step), -(-(w+2*gap)//step)
        full = np.pad(taken, ((1, 0), (1, 0))).cumsum(0).cumsum(1)
        free = np.argwhere(full[a:, b:]-full[:-a, b:]-full[a:, :-b]+full[:-a, :-b] == 0)
        if not len(free): raise SystemExit(f"no room for {name}")
        y, x = free[0]*step
        taken[y//step:y//step+a, x//step:x//step+b] = 1
        for to, a in zip((sheet, relief), p.done()):
            to[y:y+h+2*gap, x:x+w+2*gap] = np.pad(a, ((gap, gap), (gap, gap), (0, 0)), "edge")
            if name not in SIGNS and name != "stripes": continue
            # Far away a pixel sees the rim as well: it is as bright as the board.
            rim = np.ones((h+2*gap, w+2*gap), bool)
            rim[gap-2:gap+h+2, gap-2:gap+w+2] = False
            own = a.mean((0, 1)) if name == "stripes" else (*np.array(SIGNS[name][2])/255., .42) if to is sheet else (.5, .5, 1., .92)
            to[y:y+h+2*gap, x:x+w+2*gap][rim] = own
        places[name] = [round(v, 6) for v in ((x+gap)/WIDE, (y+gap)/TALL, w/WIDE, h/TALL, p.w, p.h)]
    print("filled to", int(np.flatnonzero(taken.any(1))[-1]+1)*step, "of", TALL)
    for name, a in (("sheet", sheet), ("relief", relief)):
        out = AIR/f"things_{name}.png"
        Image.fromarray(np.round(a*255.).astype(np.uint8), "RGBA").save(out, optimize=True)
        print(out.name, round(out.stat().st_size/1e6, 1), "MB")
    (AIR/"things_patches.json").write_text(json.dumps(places, indent="\t")+"\n")
    for d in look:
        d.mkdir(parents=True, exist_ok=True)
        Image.fromarray(np.round(sheet[..., :3]*255.).astype(np.uint8)).save(d/"things.png")


if __name__ == "__main__": main()
