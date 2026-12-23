"""What the Pine Rest is made of, and what thirty-nine winters did to it.

Every function paints one patch of the sheet in metres, dry and in daylight, with
the tools of tools/storm/lot_kit.py. The rain comes from game/town/air/wet.
The sheet is wider than that of the lot: 4096 pixels, and as high as it fills.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools"/"storm"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import lot_paint
import court_fir as F
from lot_kit import GUTTER, Paint, Sheet, mix, smooth, tint
from lot_paint import blotches, drips, rust

COURSE = .2036      # A concrete block with its joint: this high, twice as long.
BLOCK = .4
CREAM, GREEN, DOOR, IRON = "b3a98c", "46564a", "3f5c4c", "2f3a35"
HEAVY, MONO, PLAIN = "BarlowCondensed-ExtraBold.ttf", "IBMPlexMono-Medium.ttf", "Barlow-SemiBold.ttf"


def webp(path, colour, relief):
    """Colour stands a little loss. The channels of the relief have nothing to do
    with each other, so they are kept as they are."""
    for end, v, how in (("_sheet", colour, dict(quality=96, alpha_quality=100, method=4)), ("_relief", relief, dict(lossless=True, quality=90, method=5))):
        to = Path(str(path)+end+".webp")
        Image.fromarray(v, "RGBA").save(to, exact=True, **how)
        print(to.name, round(to.stat().st_size/1e6, 2), "MB")


class Wide(Sheet):
    W, H = 4096, 2816

    def pack(self):
        W, H = self.W, self.H
        self.colour = np.full((H, W, 4), (.2, .2, .2, .6), np.float32)
        self.relief = np.full((H, W, 4), (.5, .5, 1., 0.), np.float32)
        filled = np.zeros(W, int)
        for name, a, b, wrap in sorted(self.patches, key=lambda p: -p[1].shape[0]):
            h, w = a.shape[0]+2*GUTTER, a.shape[1]+2*GUTTER
            free = np.array([filled[x:x+w].max() for x in range(0, W-w+1, 4)])
            x, y = int(free.argmin())*4, int(free.min())
            assert y+h <= H, "the sheet is full at "+name
            filled[x:x+w] = y+h
            for image, v in ((self.colour, a), (self.relief, b)):
                v = np.pad(v, ((GUTTER, GUTTER), (0, 0), (0, 0)), mode="edge")
                image[y:y+h, x:x+w] = np.pad(v, ((0, 0), (GUTTER, GUTTER), (0, 0)), mode="wrap" if wrap else "edge")
            self.spots[name] = (x+GUTTER, y+GUTTER, a.shape[1], a.shape[0])
        self.H = int(np.ceil(filled.max()/64.)*64)
        self.colour, self.relief = self.colour[:self.H], self.relief[:self.H]
        print("sheet", W, "x", self.H, "used", round(sum(p[1].shape[0]*p[1].shape[1] for p in self.patches)/W/self.H, 2))

    def at(self, name, u, v):
        x, y, w, h = self.spots[name]
        return np.stack(np.broadcast_arrays((x+np.asarray(u)*w)/self.W, (y+(1.-np.asarray(v))*h)/self.H), -1)

    def save(self, path):
        def bits(a, steps): return np.round(np.clip(a, 0., 1.)*steps)*(255./steps)
        a = np.dstack([bits(self.colour[..., :3], 127), bits(self.colour[..., 3], 31)]).astype(np.uint8)
        b = np.dstack([bits(self.relief[..., :2], 126), bits(self.relief[..., 2], 31), bits(self.relief[..., 3], 7)]).astype(np.uint8)
        webp(path, a, b)


def box(p, x0, y0, x1, y1, soft=0.):
    return p.brush(lambda pen, to, k: pen.rectangle([to(min(x0, x1), max(y0, y1)), to(max(x0, x1), min(y0, y1))], fill=255), soft)


def rim(p, inset=0.):
    return np.minimum(np.minimum(p.X, p.wide-p.X), np.minimum(p.Y, p.tall-p.Y))-inset


def blocks(s):
    """Painted concrete block, nine long and fourteen high, dark up to the sills."""
    p = Paint(3.6, 2.85, 370, 101, CREAM, .62)
    row = np.floor(p.Y/COURSE).astype(int)
    x = p.X+(row % 2)*BLOCK*.5
    fx, fy = np.mod(x, BLOCK), p.Y-row*COURSE
    joint = np.minimum(np.minimum(fx, BLOCK-fx), np.minimum(fy, COURSE-fy))+(p.cloud(.05, .004)-.5)*.0035
    which = (row*37+np.floor(np.mod(x, p.wide)/BLOCK).astype(int)*11) % 97
    tone = p.rng.uniform(.93, 1.05, 97)[which]
    tilt = p.rng.normal(size=(97, 2))[which]*.0012
    dado = smooth(-.0015, .0015, .818-p.Y+(p.cloud(.3, .02)-.5)*.010)
    old = p.cloud(.8, .01, 1.8)
    p.colour = mix(tint(CREAM), tint("8f8567"), (.75*smooth(.35, .85, old))[..., None])*tone[..., None]
    p.lay(dado, tint(GREEN)*(tone*(.8+.45*p.cloud(.5, .01)))[..., None], .5)
    p.height += smooth(.0015, .0075, joint)*.0035+(fx-BLOCK*.5)*tilt[..., 0]+(fy-COURSE*.5)*tilt[..., 1]*2.
    pits = smooth(.70, .84, p.cloud(.010, .0028, .8))*smooth(.004, .010, joint)
    p.height -= pits*.0011
    p.shade(pits, .72)
    p.shade(smooth(.006, .0, joint), .70)
    # Rain that ran down behind the gallery, and what it took along.
    top = smooth(1.5, 2.8, p.Y+(p.cloud(.5)-.5)*1.2)
    down = p.cloud(.16, .006, 1.5, (.8, 3.2))
    p.lay(smooth(.42, .85, down*.75+top*.40)*.62, "4b4432", .74)
    drips(p, [(p.rng.random()*3.6, 2.85, p.rng.uniform(.3, 1.)) for _ in range(70)], "3a3323", 1.5, .42, .012)
    drips(p, [(a, 2.82, 1.) for a in p.rng.random(9)*3.6 for _ in range(5)], "63401f", 1.1, .40, .008)
    # Paint that has let go, down to the grey block, more of it near the ground.
    let = .55*p.cloud(.09, .003, 1.1)+.45*p.cloud(.6)+.14*(1.-smooth(.0, .45, p.Y))
    p.lay(smooth(.715, .73, let), "a59d88", .8, None, -.0004)
    p.lay(smooth(.73, .745, let), tint("67645c")*(.7+.6*p.cloud(.012, .003, 1.))[..., None], .92, None, -.0006)
    salt = smooth(.60, .8, p.cloud(.25, .004, 1.1))*np.exp(-((p.Y-.34)/.15)**2)
    p.lay(salt*.55, "a7a596", .95)
    def crack(pen, to, k):      # Down the joints, in steps.
        a, r = 2.6, 13
        pts = [to(a, 2.85)]
        while r > 5:
            pts += [to(a, r*COURSE), to(a-BLOCK*.5, r*COURSE)]
            a, r = a-BLOCK*.5, r-1
        pen.line(pts, fill=255, width=max(1, int(.0022*k)))
    p.lay(p.brush(crack, .0006)*.9, "14120e", .95, None, -.003)
    # Splashes from the ground, and green where it never dries.
    foot = 1.-smooth(.03, .42, p.Y+(p.cloud(.12, .008)-.5)*.35)
    p.lay(foot*(.35+.65*p.cloud(.02, .003, 1.))*.8, "322c1f", .85)
    p.lay((1.-smooth(.0, .24, p.Y+(p.cloud(.09)-.5)*.2))*smooth(.4, .6, p.cloud(.04, .003))*.7, "28301c", .85)
    p.lay(p.scratch(60, .35, .0016, 0., .25, (50, 170))*.4*(p.Y < 1.3), "2c2a24", .7)
    p.lay(p.scratch(26, .06, .0022, .4, 1.2, (90, 220))*.7*(p.Y < 1.6), "6d6a60", .85)
    s.place("blocks", p, 1., True)


def siding(s):
    """Seven lapped boards. The laps are modelled, here is the paint on them."""
    p = Paint(3.6, 1.45, 200, 102, CREAM, .6)
    n = np.floor(p.Y/(1.45/7)).astype(int)
    f = p.Y/(1.45/7)-n
    grain = p.cloud(.10, .004, .9, (3., .06))
    p.colour = tint("aba186")*(np.array([.94, 1.03, .9, 1., .96, 1.05, .92])[np.clip(n, 0, 6)]*(.82+.36*p.cloud(.5)))[..., None]
    p.height += (grain-.5)*.0010
    p.lay(smooth(.45, .85, p.cloud(.12, .006, 1.4, (.8, 2.4)))*.55, "534a36", .75)
    p.lay(smooth(.22, .0, f)*.5, "3a3426", .8)
    let = .6*p.cloud(.07, .005, 1., (1.8, .5))+.4*p.cloud(.6)
    p.lay(smooth(.66, .69, let), tint("6f675a")*(.6+.8*grain)[..., None], .9, None, -.0005)
    for a in (.7, 2.3): p.lay(np.exp(-((p.X-a-.3*(n % 3))/.0035)**2)*.8, "1c1912", .9, None, -.002)
    nails = [(a+.01*(k % 3), (k+.12)*1.45/7) for a in np.arange(.2, 3.6, .4) for k in range(7)]
    drips(p, [(a, b, p.rng.uniform(.3, 1.)) for a, b in nails if p.rng.random() < .5], "5a3518", .22, .7, .006)
    s.place("siding", p, 1., True)


def walk(s):
    """The strip under the gallery: poured concrete, its edge at the foot."""
    p = Paint(3.6, 1.6, 300, 103, "6c675b", .8)
    p.colour = tint("6b665a")*(.60+.42*p.cloud(.7)+.36*p.cloud(.016, .0035, .9))[..., None]
    p.height += (p.cloud(.6, .05, 1.8)-.5)*.004+(p.cloud(.012, .0035, .9)-.5)*.0011
    p.height += (p.cloud(.4, .004, .5, (.02, 3.))-.5)*.0009
    stones = [(p.rng.random()*3.6, p.rng.random()*1.6, p.rng.uniform(.003, .008)) for _ in range(500)]
    worn = smooth(.42, .7, p.cloud(.5, .03)+.25*np.exp(-((p.Y-.75)/.35)**2)-.12)
    p.lay(smooth(.0, .5, blotches(p, stones, .10))*worn, tint("7d776a")*(.6+.8*p.cloud(.05))[..., None], .55)
    p.rough = p.rough-.22*worn
    p.lay((1.-smooth(.0, .30, p.tall-p.Y+(p.cloud(.12, .01)-.5)*.25))*.75, "2a271e", .85)
    p.lay(smooth(.55, .8, p.cloud(.3, .006, 1.3))*.55, "35302a", .7)
    p.lay(smooth(.0, .4, blotches(p, [(p.rng.random()*3.6, p.rng.uniform(.2, 1.4), p.rng.uniform(.01, .10)) for _ in range(12)], .22))*.55, "231f1a", .5)
    gum = blotches(p, [(p.rng.random()*3.6, p.rng.uniform(.2, 1.4), p.rng.uniform(.010, .017)) for _ in range(16)], .08)
    p.lay(smooth(.0, .15, gum)*.85, "1d1c1a", .6, None, .0008)
    # A row of small hollows under the drip of the gallery, and moss along it.
    for a in p.rng.random(60)*3.6:
        p.height -= np.exp(-(np.hypot(p.X-a, p.Y-.06-p.rng.normal()*.012)/.016)**2)*.0016
    p.lay(np.exp(-((p.Y-.05)/.05)**2)*smooth(.40, .62, p.cloud(.05, .004))*.75, "27301b", .85)
    p.lay(np.exp(-((p.Y-.06)/.03)**2)*.4, "8a8472", .6)
    for a in (.0, 1.8, 3.6): p.lay(smooth(.008, .003, np.abs(p.X-a)), "14130f", .95, None, -.006)
    def crack(pen, to, k):
        for x0, y0, t in ((.5, 1.6, -1.3), (2.6, .0, 1.9)):
            pts = [(x0, y0)]
            for _ in range(24):
                t = np.clip(t+p.rng.normal()*.35, *((-2.2, -.9) if x0 < 1. else (1., 2.4)))
                pts.append((pts[-1][0]+np.cos(t)*.07, pts[-1][1]+np.sin(t)*.07))
            pen.line([to(*q) for q in pts], fill=255, width=max(1, int(.003*k)))
    p.lay(p.brush(crack, .001), "0f0e0b", .95, None, -.004)
    drips(p, [(p.rng.random()*3.6, 1.6, p.rng.uniform(.4, 1.)) for _ in range(12)], "5c3a1e", .7, .5, .02)
    s.place("walk", p, 1., True)


def deck(s):
    """The boards of the gallery from below, once painted, wet through."""
    p = Paint(2.4, 1.5, 300, 104, "77705c", .8)
    W = .1364
    n = np.floor(p.Y/W).astype(int)
    f = p.Y-n*W
    grain = p.cloud(.09, .0035, .9, (3., .05))
    p.colour = tint("81795f")*(np.array([.85, 1.05, .95, .75, 1., .9, 1.08, .8, .97, .9, 1.02])[np.clip(n, 0, 10)]*(.7+.5*p.cloud(.3))*(.75+.5*grain))[..., None]
    p.height += (grain-.5)*.0016
    let = .5*p.cloud(.06, .004, 1., (2.2, .4))+.5*p.cloud(.5)
    p.lay(smooth(.52, .56, let), tint("4a3f30")*(.5+1.*grain)[..., None], .9, None, -.0005)
    edge = np.minimum(f, W-f)
    p.lay(smooth(.030, .0, edge+(p.cloud(.07, .005)-.5)*.03)*.75, "211c14", .8)
    p.lay(smooth(.50, .8, p.cloud(.22, .004, 1.2))*.65, "2a2418", .7)
    p.lay(smooth(.02, .004, np.abs(p.cloud(.35, .02, 2.)-.52))*.5, "8b8570", .9)
    p.lay(smooth(.58, .74, p.cloud(.06, .003, 1.))*smooth(.45, .7, p.cloud(.5))*.6, "1a1d14", .9)
    p.lay(smooth(.0035, .0015, edge), "050504", .95, None, -.006)
    s.place("deck", p, 1., True)


def door(s, name, seed, inside=False):
    """Brushed on by hand, coat over coat, over birch veneer."""
    p = Paint(.88, 2.03, 400 if inside else 520, seed, DOOR, .38)
    stroke = p.cloud(.25, .0022, .7, (.05, 3.))
    p.colour = tint("b2a98d" if inside else DOOR)*(.80+.28*p.cloud(.6, .01)+.16*(stroke-.5))[..., None]
    p.height += (stroke-.5)*.00055+(p.cloud(.05, .004)-.5)*.0003
    p.rough = .34+.16*p.cloud(.2, .004)
    p.lay(smooth(.35, .9, p.cloud(.5, .006, 1.3))*(.25 if inside else .42), "8f8567" if inside else "7e8d7c", .62)
    split = smooth(.80, .86, p.cloud(.16, .0018, .9, (.03, 2.6)))*(1.-smooth(.2, .8, p.Y))
    p.lay(split*.8, "1d1a13", .9, None, -.0008)
    e = rim(p)+(p.cloud(.03, .002)-.5)*.010
    lock_x = .805 if inside else .075
    chip = blotches(p, [(p.rng.choice([.0, .88]), p.rng.random()*2.03, p.rng.uniform(.004, .014)) for _ in range(34)]
        +[(p.rng.random()*.88, p.rng.uniform(.0, .10), p.rng.uniform(.004, .018)) for _ in range(22)]
        +[(lock_x, 1.0+p.rng.normal()*.09, p.rng.uniform(.004, .012)) for _ in range(9)], .25)
    p.lay(smooth(-.12, .0, chip), "7a725c" if inside else "8a9a88", .6, None, -.0002)
    p.lay(smooth(.03, .10, chip), tint("7a6244")*(.6+.8*p.cloud(.05, .002, .9, (.05, 2.)))[..., None], .9, None, -.0004)
    foot = 1.-smooth(.02, .5, p.Y+(p.cloud(.16, .006)-.5)*.4)
    p.lay(foot*.62*(.4+.6*p.cloud(.03, .003, 1.)), "26241a", .75)
    p.lay(np.exp(-((p.X-lock_x)/.10)**2-((p.Y-1.02)/.17)**2)*.5*(.5+.5*p.cloud(.03, .003)), "1f211a", .30)
    p.lay(p.scratch(70, .10, .0010, -.3, .8, (50, 200))*.5, "6a6350" if inside else "8c9a86", .6)
    p.lay(p.scratch(34, .16, .003, .0, .12, (60, 190))*.55*(p.Y < .24), "17170f", .7)
    if inside:      # The card every guest has read once.
        c = box(p, .30, 1.36, .58, 1.70)
        p.lay(c, "a39a7e", .7, None, .0006)
        t = p.text("PINE REST MOTEL", .44, 1.665, .016, HEAVY)
        for i, line in enumerate(("CHECK OUT 11 A.M.", "NO COOKING IN ROOMS", "NO VISITORS AFTER 10 P.M.", "QUIET, PLEASE", "", "IN CASE OF FIRE", "USE THIS DOOR")):
            if line: t = np.maximum(t, p.text(line, .44, 1.62-i*.034, .0095, PLAIN))
        p.lay(t*.85, "2a261d", .7)
        p.lay(c*smooth(.4, .8, p.cloud(.1, .004))*.5, "6a5a38", .7)
    else:
        drips(p, [(p.rng.random()*.88, 2.03*p.rng.uniform(.5, 1.), p.rng.uniform(.2, .8)) for _ in range(60)], "2a3228", .8, .4, .004)
        p.lay(smooth(.45, .85, p.cloud(.3, .004, 1.3, (.6, 1.8)))*.28, "20271f", .5)
    p.shade(smooth(.006, .0, e), .6)
    s.place(name, p, 1.)


def numbers(s):
    """Enamelled plates: 1 to 8, and 11 to 18 for upstairs."""
    for n in list(range(1, 9))+list(range(11, 19)):
        p = Paint(.095, .125, 1000 if n < 9 else 480, 300+n, "c2bda9", .14)
        p.colour = tint("bfb9a4")*(.85+.2*p.cloud(.06, .002))[..., None]
        p.lay(smooth(.0014, .0006, np.abs(rim(p)-.008)), "1e3b2c", .16)
        p.lay(p.text(str(n), .0475, .0625, .074, HEAVY), "16271f", .14, None, .0002)
        screws = [(.0475, .117, .0045), (.0475, .008, .0045)]
        chip = blotches(p, screws+[(p.rng.choice([0., .095]), p.rng.random()*.125, p.rng.uniform(.002, .007)) for _ in range(6)], .25, .008)
        p.lay(smooth(-.05, .02, chip), "111315", .4)
        rust(p, smooth(.12, .3, chip), .4)
        drips(p, [(a+p.rng.normal()*.003, b, 1.) for a, b, _ in screws for _ in range(5)], "553015", .06, .6, .0018)
        p.lay(smooth(.45, .9, p.cloud(.03, .0015))*.35, "4c4531", .5)
        s.place("no%d" % n, p, 1.)


def curtain(s):
    """Barkcloth from 1971, rotted by the sun. The folds are modelled."""
    p = Paint(1.1, 1.24, 420, 105, "8a7a58", .9)
    weave = np.sin(p.X*2600.)*np.sin(p.Y*2600.)
    p.colour = tint("8c7a55")*(.75+.4*p.cloud(.2, .004)+.08*weave)[..., None]
    for i in range(13):
        x, y, r = p.rng.random()*1.1, p.rng.random()*1.24, p.rng.uniform(.05, .10)
        for turn in (-1.1, 0., 1.1):
            d = np.hypot(p.X-x-turn, (p.Y-y)*1.3)+(p.cloud(.05, .004)-.5)*.02
            p.lay(smooth(r, r-.006, d)*.55, ("5c4a2c", "7a5a2c", "59603c")[i % 3], .9)
            p.lay(smooth(r*.55, r*.55-.006, d)*.6, ("8f6a34", "4c4a30", "93855a")[i % 3], .9)
    p.lay(p.cloud(.06, .003, 1.2, (.2, 3.))*.4, "a29472", .95)
    p.lay((1.-smooth(.0, .22, p.Y+(p.cloud(.1)-.5)*.2))*.6, "3b301f", .9)
    p.height += weave*.0002
    s.place("curtain", p, 1., True)


def metals(s):
    p = Paint(.9, .30, 420, 106, "8b8d8a", .42)         # Aluminium, gone white and pitted.
    p.colour = tint("85877f")*(.75+.3*p.cloud(.2, .003)+.14*(p.cloud(.3, .0025, .8, (3., .03))-.5))[..., None]
    p.lay(smooth(.45, .85, p.cloud(.05, .002, 1.))*.55, "a5a598", .75)
    p.lay(smooth(.5, .85, p.cloud(.15, .003))*.6, "3a372c", .7)
    p.lay(smooth(.76, .82, p.cloud(.012, .002, .9)), "2c2b26", .8, None, -.0002)
    s.place("alu", p, 1., True)
    p = Paint(.30, .12, 700, 107, "8a6a33", .3)
    p.colour = tint("8f6f35")*(.7+.4*p.cloud(.08, .002))[..., None]
    p.lay(smooth(.45, .85, p.cloud(.04, .0015))*.7, "3d3220", .55)
    p.lay(smooth(.70, .8, p.cloud(.02, .0015))*.5, "44584a", .7)
    p.lay(p.scratch(60, .03, .0004, 0., 2., (60, 200))*.5, "c0a05a", .3)
    s.place("brass", p, 1., True)
    p = Paint(1.2, .42, 420, 108, IRON, .40)            # Green enamel over red lead over rust.
    p.colour = tint("33453c")*(.75+.45*p.cloud(.3, .004))[..., None]
    p.height += (p.cloud(.010, .002, 1.)-.5)*.0002+(p.cloud(.05, .006)-.5)*.0004
    p.lay(smooth(.35, .9, p.cloud(.2, .003, 1.2))*.5, "5f6f62", .66)
    c = .60*p.cloud(.035, .0016, 1.1)+.44*p.cloud(.3)
    p.lay(smooth(.635, .65, c), "6e4a34", .7, None, -.0001)
    rust(p, smooth(.655, .685, c), .8)
    p.height -= smooth(.63, .66, c)*.0003
    drips(p, [(p.rng.random()*1.2, p.rng.random()*.42, p.rng.uniform(.2, .9)) for _ in range(90)], "5a3318", .10, .6, .003)
    p.lay(smooth(.5, .9, p.cloud(.1, .003))*.5, "1c1d18", .7)
    s.place("iron", p, 1., True)
    p = Paint(.9, .40, 420, 109, "a8a490", .3)          # Baked enamel, yellowed.
    p.colour = tint("a39d85")*(.82+.26*p.cloud(.4, .004))[..., None]
    rust(p, smooth(.71, .74, .6*p.cloud(.03, .0014, 1.)+.45*p.cloud(.4)), .6)
    p.lay(p.runs([(p.rng.random()*.9, .4, p.rng.uniform(.3, 1.)) for _ in range(34)], .4, .006)*.5, "5f4a28", .5)
    p.lay(p.scratch(60, .1, .0007, 0., 1., (60, 200))*.5, "4a4638", .5)
    s.place("cream", p, 1., True)
    p = Paint(.3, .15, 300, 110, "0b0b0a", .7)
    p.colour = tint("121211")*(.6+.8*p.cloud(.04, .003))[..., None]
    s.place("black", p, 1., True)
    p = Paint(.2, .12, 500, 111, "a9b2ae", .2)          # Milky glass, ice, white porcelain.
    p.colour = tint("aab3b0")*(.8+.3*p.cloud(.03, .002))[..., None]
    s.place("milk", p, 1., True)


def shingles(s):
    p = Paint(2.4, 1.2, 180, 112, "34332f", .9)
    n = np.floor(p.Y/.15).astype(int)
    f = p.Y-n*.15
    x = p.X+(n % 2)*.15
    tab = np.floor(np.mod(x, 2.4)/.3).astype(int)
    p.colour = tint("3b3a34")*(p.rng.uniform(.6, 1.3, 200)[(n*17+tab*5) % 200]*(.6+.8*p.cloud(.02, .006, .8)))[..., None]
    slot = np.mod(x, .3)
    p.height += smooth(.0, .02, f)*.004
    p.lay(np.maximum(smooth(.008, .003, np.minimum(slot, .3-slot)), smooth(.014, .003, f))*.8, "0d0d0b", .95)
    p.lay(smooth(.55, .75, p.cloud(.2, .008))*.7, "2c3520", .95, None, .003)
    s.place("shingles", p, 1., True)


def tread(s):
    """Checker plate, worn bright in the middle and rusted at the ends."""
    p = Paint(1.0, .28, 460, 113, "2f3532", .5)
    u, v = p.X/.034, p.Y/.034
    i, j = np.floor(u), np.floor(v)
    a, b = u-i-.5, v-j-.5
    q = np.where((i+j) % 2 == 0, np.hypot((a+b)*1.1, (a-b)*3.4), np.hypot((a-b)*1.1, (a+b)*3.4))
    bump = smooth(.62, .45, q)
    p.colour = tint("38403b")*(.7+.5*p.cloud(.2, .003))[..., None]
    p.height += bump*.0012
    worn = np.exp(-((p.X-.5)/.24)**2)
    rust(p, smooth(.50, .60, .7*p.cloud(.05, .002)+.3*p.cloud(.3)+.10*(1.-worn))*(1.-.5*bump), .5)
    p.lay(bump*worn*.75, "7b7c76", .30)
    p.lay(smooth(.035, .0, p.Y)*.6, "8a8b84", .35)
    p.lay(smooth(.5, .8, p.cloud(.08, .003))*.5, "17140f", .7)
    s.place("tread", p, 1.)


def mat(s):
    p = Paint(.72, .44, 460, 114, "1c1b19", .92)
    p.height += (np.sin(p.X*420.)*np.sin(p.Y*420.) > .0)*.0014+(p.cloud(.006, .002, .8)-.5)*.0012
    p.colour = tint("2b2823")*(.6+.8*p.cloud(.05, .002))[..., None]
    wear = 1.-.8*np.exp(-((p.X-.36)/.22)**2-((p.Y-.2)/.12)**2)
    p.lay(p.text("PINE REST", .36, .22, .092, HEAVY)*wear*.8, "7c8168", .92)
    p.lay(smooth(.003, .001, np.abs(rim(p)-.03)-.002)*.5, "7c8168", .92)
    p.lay(smooth(.45, .8, p.cloud(.12, .004))*.6, "3d3424", .95)
    s.place("mat", p, 1.)


def guests(s):
    p = Paint(.40, .22, 1100, 115, "b9b093", .35)
    p.colour = tint("b3a988")*(.82+.25*p.cloud(.1, .003))[..., None]
    t = np.maximum(p.text("UPSTAIRS", .20, .150, .050, HEAVY, .27), p.text("GUESTS ONLY", .20, .070, .046, HEAVY, .33))
    p.lay(t*smooth(.10, .3, p.cloud(.02, .0015)), "1f3a2c", .4)
    p.lay(smooth(.0022, .0012, np.abs(rim(p)-.012)), "1f3a2c", .4)
    chip = blotches(p, [(.03, .195, .009), (.37, .195, .009)]+[(p.rng.random()*.4, p.rng.choice([0., .22]), p.rng.uniform(.003, .012)) for _ in range(16)], .25, .01)
    rust(p, smooth(.05, .2, chip), .5)
    drips(p, [(a+p.rng.normal()*.004, .19, 1.) for a in (.03, .37) for _ in range(6)], "573015", .15, .6, .003)
    p.lay(smooth(.4, .9, p.cloud(.12, .003, 1.2, (.6, 1.8)))*.4, "4c442e", .6)
    s.place("guests", p, 1.)


def board(s):
    """Varnished fir, hung up in 1958 and handled every day since."""
    W, H = .62, .50
    p = Paint(W, H, 1300, 116, "6a4c30", .66)		# The varnish went dull long ago: it must not mirror the flashlight.
    y = p.Y+(p.cloud(.5, .03, 2., (1., .4))-.5)*.05
    ring = np.sin(y*520.+5.*np.sin(y*61.))*.5+.5
    fibre = p.cloud(.05, .0009, .8, (3.5, .035))
    p.colour = mix(tint("3f2917"), tint("8a6238"), np.clip(.15+.45*ring+.5*(fibre-.3), 0., 1.)[..., None])
    p.height += (fibre-.5)*.00045+(ring-.5)*.00006
    for e in (.167, .333): p.lay(smooth(.0012, .0004, np.abs(p.Y-e)), "0c0805", .9, None, -.001)
    p.lay(smooth(.45, .85, p.cloud(.16, .002, 1.2))*.5, "2a1d12", .6)
    p.lay(smooth(.42, .62, p.cloud(.2, .003, 1.2, (1.4, .6))+.15*(1.-smooth(.0, .12, rim(p))))*.55, "6f5f4a", .82)
    head = p.text("COURT  1 TO 8", W*.5, H-.055, .034, HEAVY, .40)
    p.lay(head*smooth(.12, .36, p.cloud(.02, .001)+.08), "b5a982", .55, None, .0001)
    p.lay(smooth(.0014, .0006, np.abs(p.Y-(H-.088)))*(np.abs(p.X-W*.5) < .24)*.7, "b5a982", .55)
    # Where the tags have swung for thirty-nine years.
    for k in range(8):
        x, y0 = W*.5-.225+(k % 4)*.15, H*.5+.06-.22*(k//4)
        p.lay(np.exp(-((p.X-x)/.034)**2-((p.Y-y0+.045)/.022)**2)*.55*(.5+.5*fibre), "9a7446", .55)
        for _ in range(5):
            a = p.rng.normal()*.35
            l = (p.X-x)*np.cos(a)+(p.Y-y0+.05)*np.sin(a)
            q = -(p.X-x)*np.sin(a)+(p.Y-y0+.05)*np.cos(a)
            p.lay(smooth(.0007, .0002, np.abs(q-l*l*6.+p.rng.normal()*.01))*(np.abs(l) < .028)*.7, "b08c5a", .6)
        p.lay(np.exp(-(np.hypot(p.X-x, p.Y-y0-.047)/.007)**2)*.8, "20150c", .6)
    # The typed card, on two tacks, curled and brown at the rim.
    cx, cy, w, h = W*.5+.015, .030, .215, .036
    c, sn = np.cos(.022), np.sin(.022)
    q, r = (p.X-cx)*c+(p.Y-cy)*sn, -(p.X-cx)*sn+(p.Y-cy)*c
    e = np.minimum(w*.5-np.abs(q), h*.5-np.abs(r))
    p.shade(smooth(-.005, .001, e)*.5, .3)
    card = smooth(.0, .0006, e)
    p.lay(card, mix(tint("6f5a34"), tint("b5a680"), smooth(.0, .014, e+(p.cloud(.03, .002)-.5)*.012)[..., None]), .8, None, .0005)
    p.lay(p.text("UPSTAIRS KEYS AT THE OFFICE", cx, cy, .0082, MONO, .19)*card*(.55+.5*p.cloud(.012, .001, 1.)), "15140f", .8)
    for a in (-.1, .1): p.lay(smooth(.0032, .0024, np.hypot(q-a, r-.011)), "8a7340", .3, None, .001)
    p.shade(smooth(.010, .0, rim(p)), .55)
    s.place("board", p, 1.)


TAG = (.050, .090)


def tags(s):
    """Fobs of pressed plastic. The nine is the six, read from the other end."""
    W, H = TAG
    for n in range(1, 9):
        p = Paint(W, H, 3400, 400+n, "2f5f47", .52)
        p.colour = tint("2c5a43")*(.8+.3*p.cloud(.03, .0008))[..., None]
        ink = np.maximum(p.text("PINE REST", W*.5, .0635, .0062, HEAVY, .036), p.text(str(n), W*.5, .0385, .030, HEAVY))
        small = np.maximum(p.text("DROP IN ANY MAILBOX", W*.5, .0168, .0021, PLAIN), p.text("BELLWETHER, WASH.", W*.5, .0125, .0021, PLAIN))
        ink = np.maximum(ink, small*.8)
        fill = smooth(.20, .42, p.cloud(.012, .0005, 1.)+.06)
        p.height -= ink*.00035
        p.lay(ink, mix(tint("1a3326"), tint("cdc6a8"), fill[..., None]), .5)
        line = smooth(.0005, .0002, np.abs(rim(p)-.0030))
        p.height -= line*.0002
        p.lay(line*fill, "cdc6a8", .5)
        p.lay(p.scratch(110, .02, .00012, 0., 2., (50, 220))*.65, "7fa08c", .55)
        p.lay(p.scratch(16, .02, .0003, .5, .8, (90, 220))*.6, "18241d", .6)
        p.lay(smooth(.004, .0, rim(p)+(p.cloud(.01, .0006)-.5)*.004)*.6, "7f9a88", .6)
        p.lay(smooth(.45, .85, p.cloud(.02, .0008))*.35, "1c2a20", .55)
        if n == 6:      # The new hole was made with whatever was at hand. It has bled white.
            for y in (.0065, H-.0065):
                d = np.hypot(p.X-W*.5, p.Y-y)
                p.lay(smooth(.0070, .0032, d+(p.cloud(.004, .0004)-.5)*.004)*.75, "a9c0b0", .7)
        s.place("tag%d" % n, p, 1.)


def ice(s):
    p = Paint(1.1, 1.7, 600, 117, "a39d85", .3)
    p.colour = tint("9f9981")*(.84+.24*p.cloud(.5, .004))[..., None]
    wood = p.cloud(.05, .0016, .9, (.05, 4.))
    p.lay(box(p, .0, .10, 1.1, 1.16), mix(tint("2e1e12"), tint("6b4a2a"), np.clip(.2+.8*wood, 0., 1.)[..., None]), .32)     # Vinyl walnut.
    p.lay(box(p, .0, 1.155, 1.1, 1.18)+box(p, .0, .095, 1.1, .115), "8d8f8a", .25, None, .0008)
    for x, y, t, h, w in ((.76, 1.085, "SELF SERVICE", .034, .30), (.80, .30, "FOR GUESTS OF THE COURT", .016, None), (.80, .265, "PLEASE CLOSE THE HATCH", .016, None)):
        p.lay(p.text(t, x, y, h, HEAVY, w)*smooth(.1, .3, p.cloud(.02, .0015)), "bdb496", .4)
    lift = blotches(p, [(1.1, .14, .05), (.0, .15, .04), (1.1, 1.0, .03), (.02, 1.14, .02)], .3, .03)
    p.lay(smooth(.0, .06, lift), "7a7466", .6, None, -.0003)
    p.lay(np.exp(-((p.X-.36)/.26)**2-((p.Y-.98)/.07)**2)*.5*(.4+.6*p.cloud(.03, .002)), "1c140d", .45)
    chip = blotches(p, [(p.rng.random()*1.1, p.rng.uniform(.0, .12), p.rng.uniform(.006, .025)) for _ in range(26)]
        +[(p.rng.choice([.0, 1.1]), p.rng.random()*1.7, p.rng.uniform(.004, .012)) for _ in range(18)], .25)
    rust(p, smooth(.03, .16, chip), .6)
    drips(p, [(p.rng.random()*1.1, 1.17, p.rng.uniform(.3, 1.)) for _ in range(26)], "b0a88c", .8, .35, .005)
    drips(p, [(p.rng.uniform(.1, .62), .55, p.rng.uniform(.3, 1.)) for _ in range(26)], "b7b19b", .5, .35, .006)
    drips(p, [(p.rng.random()*1.1, .13, 1.) for _ in range(20)], "5a3216", .12, .7, .005)
    p.lay((1.-smooth(.0, .22, p.Y+(p.cloud(.08)-.5)*.12))*.7, "2a2419", .8)
    p.lay(p.scratch(80, .16, .0010, 0., .5, (50, 200))*.45, "98896c", .5)
    s.place("ice", p, 1.)
    # The panel that is lit from behind. Its letters have faded, and its tube shows.
    p = Paint(1.0, .40, 640, 118, "c9dcd8", .2)
    back = .50+.50*np.exp(-((p.Y-.20)/.11)**2)
    ends = smooth(-.02, .12, p.X)*smooth(-.02, .12, 1.-p.X)
    p.colour = tint("d9e6dd")*(back*(.35+.65*ends)*(.9+.15*p.cloud(.3)))[..., None]
    t = p.text("ICE", .40, .205, .225, HEAVY, .46, .008)
    snow = smooth(.0, .02, p.Y-.255-.018*np.sin(p.X*31.)-.012*np.sin(p.X*67.+1.))
    p.lay(t, tint("2f6f86")*back[..., None]*1.1, .2)
    p.lay(t*snow, tint("e6efe8")*back[..., None], .2)
    p.lay(np.maximum(p.text("CUBES", .80, .245, .058, HEAVY), p.text("TAKE WHAT YOU NEED", .80, .165, .0175, PLAIN)), tint("2f6f86")*back[..., None], .2)
    flies = blotches(p, [(p.rng.random(), .012+abs(p.rng.normal())*.012, p.rng.uniform(.002, .006)) for _ in range(70)], .2, .006)
    p.lay(smooth(.0, .2, flies)*.9, "0e0d0a", .7)
    p.lay(smooth(.45, .9, p.cloud(.2, .003, 1.2, (.5, 2.)))*.40, "6a5f3f", .4)
    p.lay(p.scratch(5, .30, .0012, 1.2, .5, (150, 255))*.8, "3a3d38", .4)
    s.place("ice_lit", p, 1.)


def sign(s):
    """The painted fir behind the tubes, and the board below it, for both faces."""
    p = Paint(F.WIDE, F.TALL, 360, 119, "24402f", .42)
    x, y = p.X-F.WIDE*.5, p.Y+F.LOW
    p.colour = mix(tint("1d3a2a"), tint("4b6650"), (.75*smooth(.3, .85, p.cloud(.5, .006, 1.5)))[..., None])*(.85+.25*p.cloud(.06, .003))[..., None]
    p.height += (p.cloud(.5, .06, 2.)-.5)*.006          # Tinned by hand, and never flat.
    def boughs(pen, to, k):
        for top, low, w in F.TIER:
            for a in np.linspace(-1., 1., 9):
                pts = [(a*w*.16, top-.05), (a*w*.55, mix(top, low, .55)), (a*w*.94, low+.05+.05*(1.-abs(a)))]
                pen.line([to(q[0]+F.WIDE*.5, q[1]-F.LOW) for q in pts], fill=255, width=max(1, int(.011*k)))
    p.lay(p.brush(boughs, .001)*smooth(.2, .45, p.cloud(.03, .002)+.1)*.75, "7f9168", .5)
    p.lay((np.abs(x) < .14)*(y < F.TIER[3][1]+.10), "4a3623", .5)
    edge = F.inside(x, y)
    p.lay(smooth(.030, .024, edge)*.85, "a9a37f", .45)
    chip = blotches(p, [(p.rng.random()*F.WIDE, p.rng.random()*F.TALL, p.rng.uniform(.006, .03)) for _ in range(60)], .3, .03)
    chip = np.maximum(chip, -edge/.03+(p.cloud(.08, .004)-.5)*2.6)
    p.lay(smooth(-.05, .04, chip), "7d7a68", .6)
    rust(p, smooth(.06, .22, chip))
    drips(p, [(p.rng.random()*F.WIDE, p.rng.random()*F.TALL, p.rng.uniform(.3, 1.)) for _ in range(170)], "54301a", .40, .62, .006)
    for q in F.SEAMS:
        p.height += np.exp(-((y-q)/.003)**2)*.002
        p.lay(np.exp(-((y-q+.006)/.006)**2)*.6, "1c1610", .7)
    drips(p, [(p.rng.random()*F.WIDE, q-F.LOW, p.rng.uniform(.3, 1.)) for q in F.SEAMS for _ in range(26)], "3d2413", .25, .6, .005)
    p.lay(smooth(.5, .9, p.cloud(.25, .004, 1.3, (.6, 1.8)))*.45, "171c14", .6)
    s.place("fir", p, 1.)
    x0, y0, x1, y1 = F.PANEL
    W, H = x1-x0, y1-y0
    p = Paint(W, H, 540, 120, "b3a988", .4)
    p.colour = tint("ada381")*(.80+.28*p.cloud(.4, .004))[..., None]
    p.lay(smooth(.0, .003, p.Y-.205), tint("1f3b2c")*(.8+.4*p.cloud(.3, .004))[..., None], .42)
    p.lay(p.text("PINE REST", W*.5, F.NAME[1]-y0, F.NAME[2], HEAVY, 1.62)*.9, "a59d7f", .45)
    p.lay(p.text("M O T E L", W*.5, .105, .120, HEAVY, .98), "1f3b2c", .42)
    p.lay(smooth(.018, .012, rim(p)), "7a7c72", .5)
    p.height += (p.cloud(.4, .06, 2.)-.5)*.004
    screws = [(a, b, .008) for a in np.linspace(.012, W-.012, 7) for b in (.012, H-.012)]
    chip = blotches(p, screws+[(p.rng.random()*W, p.rng.random()*H, p.rng.uniform(.004, .022)) for _ in range(34)]
        +[(p.rng.random()*W, .0, p.rng.uniform(.01, .04)) for _ in range(14)], .3, .02)
    p.lay(smooth(-.05, .04, chip), "77715c", .6)
    rust(p, smooth(.06, .22, chip))
    drips(p, [(a+p.rng.normal()*.006, b, 1.) for a, b, _ in screws for _ in range(4)], "573116", .35, .6, .005)
    drips(p, [(p.rng.random()*W, H, p.rng.uniform(.2, .8)) for _ in range(60)], "2f2a1c", .5, .5, .005)
    p.lay(smooth(.45, .9, p.cloud(.3, .003, 1.2))*.4, "3c3826", .65)
    s.place("panel", p, 1.)
    p = Paint(.9, .21, 460, 121, "20241f", .45)
    p.colour = tint("20261f")*(.7+.6*p.cloud(.2, .003))[..., None]
    rust(p, smooth(.60, .68, .5*p.cloud(.03, .002)+.4*p.cloud(.3)+.25*smooth(.03, .0, rim(p))))
    p.lay(smooth(.004, .002, np.abs(rim(p)-.012)), "8a8468", .5)
    s.place("vacancy", p, 1.)


def grain(path):
    """Four close grains, 512 pixels to 42 cm: painted block, wood, iron, concrete."""
    out = []
    for k in range(4):
        p = Paint(.4167, .4167, 512/.4167, 700+k, "808080", .5)
        if k == 0: h, b = (p.cloud(.006, .0009, .9)-.5)*.0010-.0007*smooth(.68, .8, p.cloud(.005, .001, .7)), .5+(p.cloud(.02, .0009, .8)-.5)*.5
        elif k == 1: h, b = (p.cloud(.03, .0009, .7, (4., .04))-.5)*.0008, .5+(p.cloud(.03, .0009, .7, (4., .05))-.5)*.7
        elif k == 2: h, b = (p.cloud(.004, .0009, .8)-.5)*.0005, .5+(p.cloud(.012, .0009, .8)-.5)*.6
        else: h, b = (p.cloud(.004, .0009, .6)-.5)*.0011, .5+(p.cloud(.006, .0009, .5)-.5)*.8
        n = np.stack([np.roll(h, 1, 1)-np.roll(h, -1, 1), np.roll(h, -1, 0)-np.roll(h, 1, 0)], -1)*p.density*.5
        out.append(np.dstack([.5+.5*np.clip(n, -1., 1.), np.clip(b, 0., 1.), np.clip(.5+(p.cloud(.01, .0009, .7)-.5)*.7, 0., 1.)]))
    Image.fromarray(np.round(np.hstack(out)*255.).astype(np.uint8), "RGBA").save(path, optimize=True)


def sheet():
    s = Wide()
    for paint in (blocks, siding, walk, deck, numbers, curtain, metals, shingles, tread, mat, guests, board, tags, ice, sign): paint(s)
    door(s, "door_a", 201)
    door(s, "door_b", 202)
    for paint in (lot_paint.zinc, lot_paint.scale, lot_paint.plank): paint(s)
    s.pack()
    return s
