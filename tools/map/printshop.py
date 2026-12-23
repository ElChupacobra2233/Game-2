"""Rasterize the Bellwether county paper props with Pillow. All coordinates in printer dots."""
from functools import lru_cache
from pathlib import Path
import math
import random
import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFont
import hands
import stock

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "game/art"
URW = Path("/usr/share/fonts/opentype/urw-base35/")
LIB = Path("/usr/share/fonts/truetype/liberation/")
FACES = {
    "sans": LIB/"LiberationSans-Regular.ttf", "bold": LIB/"LiberationSans-Bold.ttf",
    "narrow": URW/"NimbusSansNarrow-Bold.otf", "reg": URW/"NimbusSansNarrow-Regular.otf",
    "type": LIB/"LiberationMono-Regular.ttf", "rubber": LIB/"LiberationMono-Bold.ttf",
    "serif": LIB/"LiberationSerif-Bold.ttf", "italic": LIB/"LiberationSerif-Italic.ttf",
    "ink": HERE/"fonts/Caveat.ttf"
}
BLACK = "#222a2b"
RED = "#a03627"
BLUE = "#1f4365"
GREEN = "#2a4c48"
PAPER = "#f3e8c9"
DARK = "#152f36"
LEAD = "#38373c"


# Struck on the typewriter, once or twice over. Written by hand: see hands.HANDS.
STRUCK = {"typed": False, "struck": True}


@lru_cache(maxsize=128)
def font(face, size):
    if face in STRUCK:
        return hands.Typewriter(size)
    f = ImageFont.truetype(str(FACES[face]), size)
    if face == "ink":
        f.set_variation_by_axes([620])
    return f


def spline(points, steps=12):
    """Interpolate all the annotated waypoints using a Catmull-Rom curve."""
    v = np.array([points[0]]+points+[points[-1]], float)
    smooth = []
    for i in range(len(v)-3):
        a,b,c,d = v[i:i+4]
        for t in np.arange(steps)/steps:
            q = (2*b + (c-a)*t + (2*a-5*b+4*c-d)*t**2 + (-a+3*b-3*c+d)*t**3) / 2
            smooth.append(tuple(q))
    return smooth + [points[-1]]


def walk(path, spacing):
    """Sample points and angles along a polyline at a fixed spacing."""
    remainder = 0
    for (x,y),(u,v) in zip(path,path[1:]):
        length = math.hypot(u-x,v-y)
        while remainder < length:
            yield (x+(u-x)*remainder/length, y+(v-y)*remainder/length, math.atan2(v-y,u-x))
            remainder += spacing
        remainder -= length


def over(name, write, tones=0):
    """Somebody goes over a finished sheet with a pen: write(page) draws it. Every
    dot beside the strokes stays as it was. The strokes take their colours from
    those of the print, and up to so many tones that the print does not have."""
    path = OUT/f"{name}.png"
    with Image.open(path) as im:
        plate = im.copy()
    page = Sheet(plate.size)
    page.img = plate.convert("RGB")
    write(page)
    if plate.mode != "P":
        page.img.save(path,compress_level=2)
        return
    dots,inks = np.array(plate),np.reshape(plate.getpalette(),(-1,3))
    after = np.asarray(page.img)
    wet = (after != np.asarray(plate.convert("RGB"))).any(2)
    if tones:
        # A palette has room for 256.
        printed = int(dots.max())+1
        strokes = Image.fromarray(after[wet][None]).quantize(min(tones,256-printed),dither=Image.Dither.NONE)
        inks = np.vstack((inks[:printed],np.reshape(strokes.getpalette(),(-1,3))[:np.asarray(strokes).max()+1]))
    dots[wet] = np.square(after[wet][:,None].astype(int)-inks).sum(2).argmin(1)
    signed = Image.frombytes("P",plate.size,dots.tobytes())
    signed.putpalette(inks.flatten().tolist())
    signed.save(path,optimize=True)


class Sheet:
    def __init__(self, size=(3000,2000), paper=PAPER, seed=1965):
        self.img = Image.new("RGB", size, paper)
        self.draw = ImageDraw.Draw(self.img)
        self.w, self.h = size
        self.rng = random.Random(seed)
        self.seed = seed
        self.holes = []     # Punched right through. Place and radius.
        self.carbon = 0.    # 1 for the copy under the carbon paper.
        self.at = lambda x,y: (x,y)     # Where the copier has put a place on the form.

    def label(self,x,y,s,size=40,face="narrow",color=BLACK,align="mm",angle=0,halo=0,background=PAPER,room=None):
        if face in STRUCK:
            hands.typewrite(self,x,y,s,size,color,align,STRUCK[face],angle,self.carbon)
            return
        if face in hands.HANDS:
            # Nobody's words may need more room than the layout was made for.
            hands.write(self,x,y,s,size,face,color,align,angle,room or 1.06*font("ink",size).getlength(s))
            return
        if face == "kit":
            hands.kit(self,x,y,s,size,color,align,angle,font("ink",size))
            return
        f = font(face,size)
        if not angle:
            self.draw.text((x,y),s,font=f,fill=color,anchor=align,stroke_width=halo,stroke_fill=background)
            return
        minx,miny,maxx,maxy = f.getbbox(s,anchor="mm")
        w,h = (max(abs(minx),abs(maxx))+halo+4)*2,(max(abs(miny),abs(maxy))+halo+4)*2
        temp = Image.new("RGBA",(w,h))
        ImageDraw.Draw(temp).text((w/2,h/2),s,font=f,fill=color,anchor="mm",stroke_width=halo,stroke_fill=background)
        temp = temp.rotate(angle, Image.Resampling.BICUBIC, expand=True)
        self.img.paste(temp,(round(x-temp.width/2),round(y-temp.height/2)),temp)

    def line(self, points, color=BLACK, width=3):
        self.draw.line(points,fill=color,width=width,joint="curve")

    def box(self, rect, fill=None, color=None, width=2):
        self.draw.rectangle(rect,fill=fill,outline=color,width=width)

    def circle(self,x,y,r,fill=None,color=None,width=3):
        self.draw.ellipse((x-r,y-r,x+r,y+r),fill=fill,outline=color,width=width)

    def scribble(self,points,color=RED,width=5):
        path = [(x+self.rng.uniform(-1,1), y+self.rng.uniform(-1,1)) for x,y in spline(points)]
        self.line(path,color,width)

    def ring(self,x,y,w,h,color=RED,angle=0):
        points = []
        for i in range(42):
            t = i*.16
            u,v = w*math.cos(t),h*math.sin(t)
            points.append((x+u+v*angle+self.rng.uniform(-3,3), y+v-u*angle+self.rng.uniform(-3,3)))
        self.scribble(points,color)

    def loop(self,x,y,w,h,color=RED,lean=0,pen="wax",width=12,go=0):
        """Ring something in one quick turn of the pen."""
        hands.loop(self,x,y,w,h,color,lean,pen,width,go)

    def drag(self,points,color=RED,pen="wax",width=12,press=1.):
        hands.drag(self,points,color,pen,width,press)

    def photocopy(self,paper,**options):
        stock.photocopy(self,ImageColor.getrgb(paper),**options)

    def seal(self,x,y,r,color=GREEN):
        """County mountain / river emblem."""
        self.circle(x,y,r,None,color,5)
        self.circle(x,y,r-8,None,color,2)
        w = r*.76
        self.draw.polygon([(x-w,y+3),(x-w*.6,y-w*.6),(x-w*.3,y-w*.2),(x+w*.2,y-w*.9),(x+w,y+3)],fill=color)
        self.draw.polygon([(x-w*.2,y-w*.25),(x+w*.2,y-w*.8),(x+w*.62,y-w*.25),(x+w*.25,y-w*.46),(x+w*.16,y-w*.36),(x+w*.07,y-w*.52)],fill=PAPER)
        for i in range(4):
            self.line([(x-w+i*r*.11,y+r*(.16+i*.14)),(x+w-i*r*.11,y+r*(.16+i*.14))],color,5)

    def stamp(self,x,y,s,size=50,angle=3,color=RED,face="rubber"):
        w,h = round(font(face,size).getlength(s))+50,int(size*1.7)
        ink = Image.new("L",(w,h))
        draw = ImageDraw.Draw(ink)
        draw.rounded_rectangle((0,0,w-1,h-1),radius=9,outline=234,width=6)
        draw.text((w/2,h/2),s,font=font(face,size),anchor="mm",fill=240)
        if face != "rubber":
            hands.press(self,ink,(x,y),angle,color)
            return
        grit = np.random.default_rng(self.seed).integers(0,256,(h,w),dtype=np.uint8)
        worn = np.array(ink)
        worn[grit<32] = 50
        ink = Image.fromarray(worn).rotate(angle, Image.Resampling.BICUBIC,expand=True)
        self.img.paste(color, (x-ink.width//2,y-ink.height//2,x-ink.width//2+ink.width,y-ink.height//2+ink.height), ink)

    def finish(self,name,folds=(),wear=1,preview=False):
        """Aged stock, fibers, roller bands, folds and clean high-contrast ink."""
        if preview:
            self.img.save(OUT/f"{name}.png",compress_level=2)
            return
        if stock.LIVES.get(name):
            stock.save(*stock.live(self,folds,stock.LIVES[name],wear),OUT/f"{name}.png")
            return
        rng = np.random.default_rng(self.seed)
        w,h = self.w,self.h
        def noise(scale):
            z = rng.standard_normal((max(2,h//scale), max(2,w//scale)),dtype=np.float32)
            return np.asarray(Image.fromarray(z).resize((w,h),Image.Resampling.BICUBIC))
        variation = 3*noise(1)+1.2*noise(4)+2*noise(50)+3*noise(270)
        x = np.arange(w,dtype=np.float32)[None,:]
        y = np.arange(h,dtype=np.float32)[:,None]
        edge = np.minimum(np.minimum(x,w-x),np.minimum(y,h-y))
        variation -= 17*np.exp(-edge/47) + 11*np.exp(-edge/8)
        for axis,place in folds:
            p = x-place+.004*y if axis=="x" else y-place-.002*x
            variation -= 8*np.exp(-abs(p+8)/14) + 5*np.exp(-abs(p)/3)
            variation += 10*np.exp(-abs(p-4)/7)
        # Oxidation and fingerprints at the corners.
        for j in range(16):
            cx,cy = self.rng.choice([10,w-10]), self.rng.randint(10,h-10)
            variation -= self.rng.uniform(2,12)*np.exp(-((x-cx)**2+(y-cy)**2)/self.rng.randint(1600,16000))
        result = np.asarray(self.img,dtype=np.float32)
        for i,f in enumerate((.76,.93,1.13)):
            result[:,:,i] += variation*f*wear
        output = Image.fromarray(np.clip(result,0,255).astype(np.uint8))
        # Palette bins keep the artwork small enough to ship with the offline build.
        output.quantize(colors=220,dither=Image.Dither.NONE).save(OUT/f"{name}.png",optimize=True)
