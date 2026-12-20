"""Render the weathered phone, warning signs and cabinet decals in one atlas."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2] / "game" / "storm" / "yard.png"
atlas = Image.new("RGB",(1024,1024),"#736750")
d = ImageDraw.Draw(atlas)
rng = np.random.default_rng(19651116)
ivory = '#e9e5cf'
navy = '#152f43'
black = '#131b1d'
red = '#972e17'
yellow = '#efb840'
blue = '#145079'


def label(value, x, y, size, fill=black, font='DejaVuSans-Bold.ttf'):
    f = ImageFont.truetype(font,size)
    bounds = d.textbbox((0,0),value,font=f)
    d.text((x - .5 * (bounds[2]+bounds[0]), y - .5 * (bounds[3]+bounds[1])),value,fill=fill,font=f)


def screws(x,y,w,h,r=4):
    for u in (x+14,x+w-14):
        for v in (y+14,y+h-14):
            d.ellipse([u-r-2,v-r-2,u+r+2,v+r+2], '#483827')
            d.ellipse([u-r,v-r,u+r,v+r], '#979584')
            d.line([(u-r+1,v+r-1),(u+r-1,v-r+1)],black,width=2)

# Illuminated 'telephone' cap, descending to an oversized service number.
d.rectangle((0,0,511,127),blue)
label("TELEPHONE",256,65,69,'#f3f5e9')
d.rectangle((0,128,511,351),ivory)
d.rounded_rectangle((8,136,503,343),17,outline=navy,width=7)
label("0188",256,240,176,navy)
screws(7,138,497,205)
d.rectangle((0,352,511,511),ivory)
label("VALLEY TEL.",256,397,49,navy)
label("DIAL  9 • 1 • 1   FOR   HELP",256,468,30,navy)
# Equipment stencil. Danger sign on the diesel set.
d.rectangle((512,0,1023,383),ivory)
d.rectangle((525,13,1010,371),outline=black,width=8)
d.rectangle((540,28,995,153),black)
d.ellipse((562,34,975,147),red)
label("DANGER",768,88,68,ivory)
label("AUTOMATIC",768,215,62)
label("START",768,308,83)
screws(520,9,495,366)
d.rectangle((512,384,1023,511),yellow)
label("DIESEL  FUEL",768,448,60)
# Rusted trespassing notice and switch cabinet, upper yard.
d.rectangle((0,512,511,895),ivory)
d.rectangle((12,524,499,883),outline=red,width=8)
d.rectangle((24,538,487,650),red)
label("POSTED",256,593,78,ivory)
label("NO ENTRY",256,720,75)
label("COUNTY PROPERTY",256,824,41)
screws(6,517,500,373)
d.rectangle((0,896,511,1023),yellow)
label("KEEP  CLEAR",256,961,64)
d.rectangle((512,512,1023,767),navy)
label("E.M.S.",768,592,115,ivory)
label("STATION  2",768,706,59,ivory)
d.rectangle((512,768,1023,1023),ivory)
label("DO NOT",768,826,83,black)
label("BLOCK GATE",768,948,66,black)
screws(513,772,507,248)

# Ink fade, grit, edge flaking and rain staining with fixed source seed.
fade = gaussian_filter(rng.random((1024,1024)), (24.,1.0))
speck = gaussian_filter(rng.random((1024,1024)), .89)
chipped = np.clip((speck - .70) * 6.,.0,.85)
fade = np.clip(1.03 - np.abs(fade-.5)*2.4,.63,1.)
image = np.asarray(atlas) * (fade[:,:,None] + rng.normal(0,.026,(1024,1024,1)))
image = image*(1.-chipped[:,:,None]) + np.array([83,59,44])*chipped[:,:,None]
Image.fromarray(np.clip(np.round(image/4)*4,0,255).astype('uint8')).save(OUT,optimize=True)
