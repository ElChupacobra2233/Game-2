"""Papers, labels, signs and dials of a place, drawn by us and kept on one atlas.

    from prints import *
    sheet = Prints("motel")                           # tools/town/motel/prints.py
    @sheet.page("rules", .127, .178)                  # width and height in metres
    def rules(c):                                     # all sizes on a page in millimetres
        c.paper("ddd2b4")
        c.text(63, 14, "PINE REST MOTOR COURT", 6, BOLD, anchor="mm")
        c.hand(12, 40, "Back at 6", 9)
        c.age(.5)
    if __name__ == "__main__": sheet.save()           # python tools/town/motel/prints.py

In set.py: `from prints import sheet` and fx.add("print", sheet.card("rules").move(...)): a
card in the XY plane that looks along +Z. sheet.wrap() lays a print round a turned part.
Writes game/town/<place>/prints.png. Colour is what the eye sees, alpha below a third is
a hole, from a half to one it runs from matt to glossy.
"""
import sys
from math import pi
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
if str(HERE) not in sys.path: sys.path.insert(0, str(HERE))
FONTS = ROOT/"game/ui/fonts"
TYPE, BOLD, SANS, HAND = "IBMPlexMono-Medium.ttf", "BarlowCondensed-ExtraBold.ttf", "Barlow-SemiBold.ttf", "Caveat.ttf"
OVER = 2			# Drawn twice as fine and brought down.


def ink(c, a=255):
    if isinstance(c, str): c = tuple(int(c[i:i+2], 16) for i in (0, 2, 4))
    return (*c[:3], a)


def cloud(w, h, size, seed, octaves=4):
    """Cloudy field from 0 to 1. size is the largest cloud in pixels."""
    rng = np.random.default_rng(seed)
    total = np.zeros((h, w), np.float32)
    for k in range(octaves):
        layer = nd.gaussian_filter(rng.standard_normal((h, w)).astype(np.float32), max(.4, size*.5**k*.35), mode="wrap")
        total += layer/max(layer.std(), 1e-6)*.62**k
    return np.clip(.5+(total-total.mean())/max(total.std(), 1e-6)*.18, 0, 1)


class Canvas:
    """One page. Everything on it is measured in millimetres from its upper left corner."""

    def __init__(self, name, wide, high, density):
        self.name, self.wide, self.high = name, wide*1000, high*1000
        self.k = density*OVER/1000
        self.size = max(4, round(wide*density)), max(4, round(high*density))
        self.im = Image.new("RGB", (self.size[0]*OVER, self.size[1]*OVER), (200, 190, 165))
        self.alpha = Image.new("L", self.im.size, 154)
        self.d, self.a = ImageDraw.Draw(self.im), ImageDraw.Draw(self.alpha)
        self.seed = sum(map(ord, name))
        self.rng = np.random.default_rng(self.seed)

    def _p(self, *v): return [x*self.k for x in v]

    def paper(self, c="d8cdb0", gloss=.2, rough=.05):
        """Fill the page with stock: colour, how glossy 0 to 1, how cloudy."""
        w, h = self.im.size
        base = np.array(ink(c)[:3], np.float32)[None, None]*(1+rough*2*(cloud(w, h, 60*self.k/3, self.seed)-.5)[..., None])
        fibre = np.random.default_rng(self.seed+1).normal(0, 2.2, (h, w, 1))
        self.im.paste(Image.fromarray(np.clip(base+fibre, 0, 255).astype("u1")))
        self.gloss(gloss)

    def gloss(self, g): self.a.rectangle((0, 0, *self.im.size), fill=int(128+127*np.clip(g, 0, 1)))

    def font(self, name, mm): return ImageFont.truetype(str(FONTS/name), max(4, int(round(mm*self.k/.72))))

    def text(self, x, y, words, mm=4., font=TYPE, c="24201a", anchor="la", spacing=1.35, worn=0.):
        """Print. mm: height of the capitals. Several lines with \\n."""
        f = self.font(font, mm)
        for i, line in enumerate(str(words).split("\n")):
            self.d.text(self._p(x, y+i*mm*spacing/.72*.9), line, font=f, fill=ink(c), anchor=anchor)

    def width(self, words, mm=4., font=TYPE): return self.d.textlength(words, font=self.font(font, mm))/self.k

    def hand(self, x, y, words, mm=5., c="25304a", lean=0., shake=.0, weight=1, spacing=1.5):
        """Writing by hand, letter by letter, no two on one line. shake: how old the hand is."""
        r = self.rng
        for i, line in enumerate(str(words).split("\n")):
            at, up = x+r.normal(0, .3), y+i*mm*spacing/.72*.62
            for ch in line:
                f = self.font(HAND, mm*(1+r.normal(0, .03+.06*shake)))
                if ch != " ":
                    s = int(mm*self.k*2.6)
                    tile = Image.new("L", (s, s), 0)
                    ImageDraw.Draw(tile).text((s*.3, s*.62), ch, font=f, fill=int(r.uniform(195, 250)), anchor="ls", stroke_width=max(0, weight-1))
                    tile = tile.rotate(r.normal(0, 1.5+5*shake)+lean, resample=Image.BICUBIC, center=(s*.3, s*.62))
                    if shake:
                        a = np.asarray(tile, np.float32); j, q = np.mgrid[:s, :s].astype(np.float32)
                        n = 6.
                        wob = lambda k: shake*mm*self.k*.030*np.sin(q/s*2*pi*n+k)+shake*mm*self.k*.030*np.sin(j/s*2*pi*n*1.3+k*2)
                        k0 = r.uniform(0, 6)
                        tile = Image.fromarray(nd.map_coordinates(a, [j+wob(k0), q+wob(k0+2)], order=1).astype("u1"))
                    px, py = self._p(at, up+r.normal(0, .02*mm+.07*mm*shake))
                    self.im.paste(Image.new("RGB", tile.size, ink(c)[:3]), (int(px-s*.3), int(py-s*.62+mm*self.k*.9)), tile)
                at += self.d.textlength(ch, font=f)/self.k*(1+r.normal(0, .03+.05*shake))
            x += r.normal(0, .4)

    def line(self, x0, y0, x1, y1, mm=.3, c="24201a"): self.d.line(self._p(x0, y0, x1, y1), fill=ink(c), width=max(1, round(mm*self.k)))

    def box(self, x0, y0, x1, y1, fill=None, line=None, mm=.3, r=0.):
        self.d.rounded_rectangle(self._p(x0, y0, x1, y1), r*self.k, fill=ink(fill) if fill else None, outline=ink(line) if line else None, width=max(1, round(mm*self.k)))

    def disc(self, x, y, r, fill=None, line=None, mm=.3):
        self.d.ellipse(self._p(x-r, y-r, x+r, y+r), fill=ink(fill) if fill else None, outline=ink(line) if line else None, width=max(1, round(mm*self.k)))

    def shape(self, points, fill): self.d.polygon([tuple(self._p(*p)) for p in points], fill=ink(fill))

    def cut(self, *points):
        """Take a piece out of the page."""
        self.a.polygon([tuple(self._p(*p)) for p in points], fill=0)

    def hole(self, x, y, r): self.a.ellipse(self._p(x-r, y-r, x+r, y+r), fill=0)

    def round(self, r):
        """Round the corners of the page off."""
        m = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, self.im.size[0]-1, self.im.size[1]-1), r*self.k, fill=255)
        self.alpha.paste(0, mask=Image.eval(m, lambda v: 255-v))
        self.a = ImageDraw.Draw(self.alpha)

    def ring(self, x, y, r=36., c="6b4a22", strength=.4):
        """The mark of a cup."""
        w, h = self.im.size
        j, i = np.mgrid[:h, :w].astype(np.float32)
        far = np.hypot(i/self.k-x, j/self.k-y)+1.2*(cloud(w, h, 60, self.seed+9)-.5)
        a = np.exp(-((far-r)/.9)**2)*(.4+1.1*cloud(w, h, 90, self.seed+8))+.16*(far < r)
        self._stain(a*strength, c)

    def _stain(self, a, c):
        im = np.asarray(self.im, np.float32)
        a = np.clip(a, 0, 1)[..., None]
        k = np.array(ink(c)[:3], np.float32)/255
        self.im.paste(Image.fromarray(np.clip(im*(1-a+a*k), 0, 255).astype("u1")))

    def damp(self, x, y, r, c="8a6a3c", strength=.35):
        """A dried water stain with its dark rim."""
        w, h = self.im.size
        j, i = np.mgrid[:h, :w].astype(np.float32)
        far = np.hypot(i/self.k-x, j/self.k-y)/r+.55*(cloud(w, h, 40*self.k/2, self.seed+4)-.5)
        a = np.clip((1-far)*6, 0, 1)*.45+np.exp(-((far-1)/.03)**2)
        self._stain(a*strength, c)

    def age(self, amount=.5, folds=()):
        """Yellow edges, spots, thinned ink; folds at (kind "x" or "y", millimetres)."""
        w, h = self.im.size
        im = np.asarray(self.im, np.float32)
        j, i = np.mgrid[:h, :w].astype(np.float32)
        edge = np.minimum(np.minimum(i, w-1-i), np.minimum(j, h-1-j))/self.k
        rub = cloud(w, h, 9*self.k, self.seed+2, 5)
        a = amount*(.10+.45*np.exp(-edge/(3+9*rub))+.22*rub)
        im = im*(1-a[..., None]*(1-np.array([.80, .66, .42], np.float32)))
        # Ink fades: pull dark places a little towards the paper.
        paper = nd.gaussian_filter(im, (6*self.k, 6*self.k, 0))
        fade_ = np.clip(amount*(.10+.5*np.clip(rub-.55, 0, 1)*2), 0, .8)[..., None]
        im = im*(1-fade_)+paper*fade_
        self.im.paste(Image.fromarray(np.clip(im, 0, 255).astype("u1")))
        for way, at in folds:
            p = (i if way == "x" else j)/self.k-at+.5*(cloud(w, h, 30, self.seed+5)-.5)
            self._stain(np.exp(-(p/.18)**2)*.30*amount+np.exp(-((p-.5)/.5)**2)*.10*amount, "6b5a3c")
            im = np.asarray(self.im, np.float32)
            lift = np.exp(-((p+.15)/.12)**2)[..., None]*.35*amount*(rub[..., None] > .45)
            self.im.paste(Image.fromarray(np.clip(im+(235-im)*lift, 0, 255).astype("u1")))

    def done(self):
        rgb_ = self.im.resize(self.size, Image.LANCZOS)
        a = self.alpha.resize(self.size, Image.BOX)
        return np.dstack([np.asarray(rgb_), np.asarray(a)])


class Prints:
    """All pages of a place. density: pixels per metre, 2400 reads well at arm's length."""

    def __init__(self, place, density=2400, width=2048):
        self.place, self.density, self.width = place, density, width
        self.pages, self.cells, self.height = {}, None, 0

    def page(self, name, wide, high, density=None):
        def keep(f):
            self.pages[name] = (wide, high, density or self.density, f)
            self.cells = None
            return f
        return keep

    def _lay(self):
        """Shelves, highest pages first, three pixels between any two."""
        if self.cells is not None: return
        self.cells, x, y, shelf = {}, 0, 0, 0
        order = sorted(self.pages, key=lambda n: (-round(self.pages[n][1]*self.pages[n][2]), n))
        for n in order:
            wide, high, dens, _ = self.pages[n]
            w, h = max(4, round(wide*dens)), max(4, round(high*dens))
            if w+6 > self.width: raise ValueError(f"{n} is wider than the atlas")
            if x+w+6 > self.width: x, y, shelf = 0, y+shelf, 0
            self.cells[n] = (x+3, y+3, w, h)
            x += w+6; shelf = max(shelf, h+6)
        need = y+shelf
        self.height = next(s for s in (128, 256, 512, 1024, 1536, 2048, 3072, 4096) if s >= need)

    def cell(self, name, inset=.6):
        """Left, top, width and height of a page as shares of the atlas."""
        self._lay()
        x, y, w, h = self.cells[name]
        return (x+inset)/self.width, (y+inset)/self.height, (w-2*inset)/self.width, (h-2*inset)/self.height

    def card(self, name, bend=0., thick=0., cuts=(1, 1), curl=0., size=None):
        """The page as a mesh in the XY plane, its middle in the origin, looking along +Z.
        bend: metres that its middle stands out; curl: metres that its lower corner lifts."""
        from shapes import sheet
        wide, high = size or self.pages[name][:2]
        n = (max(cuts[0], 6 if bend or curl else 1), max(cuts[1], 6 if bend or curl else 1))
        def f(u, v):
            z = bend*(1-(2*u-1)**2)+curl*np.clip(u+(1-v)-1.2, 0, 1)**2/.64
            return (u-.5)*wide, (v-.5)*high, z
        return sheet(f, *n, self.cell(name), thick, back=thick > 0)

    def wrap(self, mesh, name, start=0., turn=360.):
        """Lay a page round the Y axis of a turned part, by angle and height."""
        x, y, w, h = self.cell(name)
        a = np.degrees(np.arctan2(mesh.p[:, 0], mesh.p[:, 2]))
        u = ((a-start) % 360)/turn
        v = (mesh.p[:, 1]-mesh.p[:, 1].min())/np.ptp(mesh.p[:, 1])
        out = mesh.like(mesh.p, mesh.n)
        out.uv = np.stack([x+np.clip(u, 0, 1)*w, y+(1-v)*h], 1)
        return out

    def save(self):
        self._lay()
        atlas = np.zeros((self.height, self.width, 4), "u1")
        atlas[..., :3] = 120
        for n, (x, y, w, h) in self.cells.items():
            wide, high, dens, f = self.pages[n]
            c = Canvas(n, wide, high, dens)
            f(c)
            a = c.done()[:h, :w]
            atlas[y:y+h, x:x+w] = a
            # Carry the rim on into the gap, so that a mean over it stays clean.
            for k in range(1, 4):
                atlas[y-k, x:x+w], atlas[y+h-1+k, x:x+w] = atlas[y, x:x+w], atlas[y+h-1, x:x+w]
            for k in range(1, 4):
                atlas[y-3:y+h+3, x-k], atlas[y-3:y+h+3, x+w-1+k] = atlas[y-3:y+h+3, x], atlas[y-3:y+h+3, x+w-1]
        out = ROOT/"game/town"/self.place/"prints.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(atlas).save(out, optimize=True)
        from light import picture_sidecar
        picture_sidecar(out, mode=2, mip=True)
        print(f"{out.relative_to(ROOT)}  {self.width} x {self.height}, {len(self.cells)} pages, {out.stat().st_size/1e6:.1f} MB")
