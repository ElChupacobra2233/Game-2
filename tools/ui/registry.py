"""Print the four stranded records of the closing shots, and what the wet floor
of the hall has done to a sheet that lies on it.

The forms are second copies: the press gave them their rules, somebody else's
typewriter and pen only came through the carbon. The feed holes are left to
game/epilogue/record.gdshader, which has the same HOLE."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/"tools/map"))
import hands
import stock
from printshop import Sheet, font

out = root/"game"/"epilogue"
W, H = 1640, 1160
INK = (62, 66, 63)
CARBON = np.array([44, 46, 82], "f")
RED = "#a5382b"
STOCK = "#dcd8c9"
BROWN = "#d3c39c"    # What thirty-two years have made of the same paper.
HOLE = 27, 52       # The first one from the top, and the next.


class Record(Sheet):
    def __init__(self, seed, paper=STOCK):
        super().__init__((W, H), paper, seed)
        # What the pen and the typewriter pressed through from the copy on top.
        self.under = Sheet((W, H), "#ffffff", seed+1)

    def header(self, title, subtitle, copy):
        # The strips for the feed come off along a row of small cuts.
        for x in (36, W-36):
            for y in range(4, H, 9):
                self.line([(x, y), (x, y+4)], (171, 165, 148), 2)
        self.label(83, 78, "BELLWETHER  /  WASHINGTON", 35, "reg", INK, "lm")
        self.label(W-84, 80, copy, 37, "narrow", RED, "rm")
        # Capitals in an old roman, set a little open.
        x = 80
        face = font("serif", 71)
        for c in title:
            self.draw.text((x, 172), c, font=face, fill=INK, anchor="lm")
            x += face.getlength(c)+(3 if c != " " else -2)
        self.label(83, 257, subtitle, 35, "reg", INK, "lm")
        self.line([(80, 311), (1560, 311)], INK, 7)
        self.line([(80, 323), (1560, 323)], INK, 2)
        for i in range(4):
            y = 331+160*i
            self.line([(80, y+160), (1560, y+160)], INK, 2)
            self.line([(432, y), (432, y+160)], INK, 2)
        self.label(84, 1071, "FORM 04–B      •      KEEP BOTH COPIES TOGETHER", 31, "reg", INK, "lm")
        self.label(1558, 1071, "DUPLICATE", 34, "narrow", INK, "rm")

    def row(self, n, field, words, face="struck", size=62, x=468, room=1060):
        y = 398+n*160
        self.label(95, y-28, field, 34, "reg", INK, "lm")
        if face == "struck":
            self.under.label(x, y+14, words, size, "struck", "#000000", "lm")
        else:
            self.under.label(x, y+16, words, size, face, "#000000", "lm", room=min(room, .62*size*len(words)))

    def through(self):
        """The carbon was not new. It is soft, uneven and has rubbed off a bit."""
        rng = np.random.default_rng(self.seed+5)
        ink = 1-np.asarray(self.under.img.convert("L"), "f")/255
        soft = gaussian_filter(ink, 1.9)
        tooth = stock.soft(rng, H, W, 1)*.10+stock.soft(rng, H, W, 4)*.09+stock.soft(rng, H, W, 90)*.12
        force = np.clip((soft-.10)*1.42, 0, 1)*np.clip(.86+tooth, .35, 1)
        halo = .13*gaussian_filter(ink, 7.)
        slip = .16*np.roll(np.roll(gaussian_filter(ink, 2.6), 5, 0), 4, 1)
        # Where a hand leaned on the pad.
        rub = np.zeros((H, W), "f")
        for _ in range(7):
            x, y, r = rng.uniform(200, W-200), rng.uniform(300, H-60), rng.uniform(60, 190)
            yy, xx = np.ogrid[:H, :W]
            rub = np.maximum(rub, np.exp(-(((xx-x)/r)**2+((yy-y)/(r*.45))**2)))
        rub *= .085*np.clip(.6+.5*stock.soft(rng, H, W, 3), 0, 1.4)
        a = np.clip(np.maximum(np.maximum(force, halo+rub), slip+rub), 0, .93)[..., None]
        page = np.asarray(self.img, "f")
        self.img = Image.fromarray(np.uint8(np.clip(page*(1-a)+CARBON*a, 0, 255)))
        self.draw = ImageDraw.Draw(self.img)

    def worn(self, name):
        rng = np.random.default_rng(self.seed+9)
        page = np.asarray(self.img, "f")
        y, x = np.mgrid[:H, :W].astype("f")
        edge = np.minimum(np.minimum(x, W-x), np.minimum(y, H-y))
        tone = 1.7*stock.soft(rng, H, W, 1)+1.2*stock.soft(rng, H, W, 6)+2.2*stock.soft(rng, H, W, 120)
        tone -= 6*np.exp(-edge/11.)*np.clip(1+.4*stock.soft(rng, H, W, 90), .2, 2)
        # Folded once each way to go into a pocket. The coat of the paper broke.
        for off in (x-W*.501+.006*(y-H/2), y-H*.5-.004*(x-W/2)):
            tone += 5*np.exp(-np.abs(off-3)/4)-9*np.exp(-np.abs(off+3)/4)
            bare = np.exp(-np.abs(off)/1.3)*np.clip(.35+.6*stock.soft(rng, H, W, 5), 0, 1)*.5
            page += (np.array([226, 222, 210], "f")-page)*bare[..., None]
        page = page+tone[..., None]*np.array([.9, 1., 1.12], "f")
        Image.fromarray(np.uint8(np.clip(page, 0, 255))).save(out/(name+".jpg"), quality=92, subsampling=0)
        print("Printed", name, flush=True)


def soaked():
    """Red: how far the water has come up into the sheet. Green: how it has
    cockled in drying. Blue: the dirt that the water left where it stopped."""
    w, h = W//2, H//2
    rng = np.random.default_rng(1116)
    y, x = np.mgrid[:h, :w].astype("f")/h
    wide = w/h
    lie = np.full((h, w), -9., "f")
    # It lies in the damp by its edges, and on a puddle under one corner.
    for cx, cy, r, long in [(.02, .10, .30, 1.6), (.00, .98, .34, .8), (.62, -.02, .17, 2.6), (wide, .30, .13, .8), (.74, 1.02, .13, 2.4), (1.12, .56, .055, 1.5)]:
        lie = np.maximum(lie, r-np.hypot((x-cx)/long, y-cy))
    # Water creeps on in lobes. A sheet has no coastline.
    lie += .036*stock.soft(rng, h, w, 58)+.015*stock.soft(rng, h, w, 20)+.0022*stock.soft(rng, h, w, 7)
    wet = stock.step(-.014, .018, lie)*(.80+.20*stock.step(.02, .12, lie))
    line = np.exp(-np.abs(lie+.018)/.0055)*np.clip(.50+.40*stock.soft(rng, h, w, 34), 0, 1.1)
    # Damp paper swells and has nowhere to go: it buckles, most where dry meets
    # wet, and lies flat again where the water holds it down.
    near = np.exp(-np.clip(-lie, 0, 9)/.10)
    along = .5*np.sin(x*24+2.1*np.sin(y*3.1)+.7*stock.soft(rng, h, w, 120))
    across = np.sin(y*33+2.6*np.sin(x*2.7+.6)+1.3*stock.soft(rng, h, w, 84))*(.5+.5*stock.soft(rng, h, w, 90))
    buckle = 1.1-2.2*np.abs(stock.soft(rng, h, w, 46))
    rise = (along+.62*across)*(.20+.70*near)*(1-.85*wet)+.26*buckle*near*(1-.75*wet)+.03*stock.soft(rng, h, w, 13)*(1-.7*wet)
    # The two folds stand up as ridges where they are still dry.
    for off in (x-wide*.501, y-.5):
        rise += .50*np.exp(-np.abs(off)/.024)*(1-.85*wet)
    rise = gaussian_filter(rise, 2.4)
    rise = (rise-rise.min())/(rise.max()-rise.min())
    picture = np.stack([wet, rise, np.clip(line, 0, 1)*(1-.6*wet)], -1)
    Image.fromarray(np.uint8(np.clip(picture, 0, 1)*255+.5)).save(out/"soaked.png", optimize=True)
    print("Soaked", flush=True)


def main():
    for who, name, hand in [("Amos Bell", "amos", "other"), ("Tess", "tess", "tess")]:
        s = Record(971116+len(who))
        s.header("CERTIFICATE OF DEATH", "OFFICE OF THE COUNTY CORONER     /     16 NOV 1997", "97-1116   /   COPY 2")
        s.row(0, "DECEDENT", "NIGHT DISPATCHER", size=75)
        s.row(1, "PLACE", "BELLWETHER   •   DESK 02")
        s.row(2, "TIME", "00:37   /   16 NOV 1997")
        s.row(3, "INFORMANT", who, hand, 124)
        s.through()
        s.stamp(1225, 888, "RECEIVED", 76, 8, RED, "serif")
        s.worn(name)
    s = Record(651115, BROWN)
    s.header("NIGHT RELIEF REGISTER", "BELLWETHER TELEPHONE EXCHANGE   /   RETURN CIRCUIT", "B-64   /   SHEET 01")
    s.row(0, "DATE", "15 NOVEMBER 1965", size=80)
    s.row(1, "TIME IN", "23:47")
    s.row(2, "NAME", "NIGHT DISPATCHER")
    s.row(3, "REMARKS", "She came in wet.", "rowe", 104)
    s.through()
    s.stamp(1280, 964, "FIRST ENTRY", 70, -7, RED, "serif")
    s.worn("first")
    s = Record(651116, BROWN)
    s.header("FIR BEND   /   RECOVERED NAMES", "EXCHANGE FIRE     /     INQUEST 16 NOV 1965     /     ATTACHMENT", "EXHIBIT C")
    for i, (one, two) in enumerate([("Tomas Rios", "Pete Ames"), ("Wesley Du", "Joe Lim"), ("Manny Romero", "Glen Yates")]):
        s.row(i, "0%d   /   0%d" % (i*2+1, i*2+2), one, "clerk", 74+i*2, room=480)
        s.row(i, "", two, "clerk", 72+i*2, 1000, 520)
    s.row(3, "REPEAT", "Tomás Ríos", "clerk", 97)
    s.through()
    s.stamp(1311, 940, "RESTORED", 70, -6, RED, "serif")
    s.worn("six")
    soaked()


if __name__ == "__main__":
    main()
