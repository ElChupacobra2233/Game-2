"""Patinated face and labels for the mechanical payroll recorder."""
from pathlib import Path
from math import pi,sin,cos

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

out = Path(__file__).resolve().parents[2]/'game/world/finishes'
typefaces = Path('/usr/share/fonts/truetype/dejavu')
rng = np.random.default_rng(19651115)


def font(size,style='SansCondensed-Bold'):
    return ImageFont.truetype(str(typefaces/('DejaVu'+style+'.ttf')),size)


def age(im,name,strength=1.,round_face=False):
    h,w=im.height,im.width
    v,u=np.mgrid[0:h,0:w]
    def field(r):
        f=gaussian_filter(rng.standard_normal((h,w)).astype('float32'),r)
        return np.clip(f/max(.0001,f.std()),-2.8,2.8)
    fleck=field(.58)
    old=field(11.5)*3.+field(3.)*2.+fleck*2.5
    stain=3.+np.maximum(0,field(7.)+fleck*.4-1.4)**2*13.
    radius=np.hypot((u-w*.5)/(.5*w),(v-h*.5)/(.5*h))
    border=radius if round_face else np.maximum(abs(2*u/w-1),abs(2*v/h-1))
    stain += np.maximum(border-.73,0.)**2*(337.+np.maximum(0.,field(4.)+fleck*.6)*191.)
    stain += np.maximum(border-.91,0.)**2*2400
    patina=old[...,None]-stain[...,None]*np.array([.77,.94,1.18])
    rgb=np.asarray(im).astype('float32')+patina*strength
    Image.fromarray(np.clip(rgb,0.,255.).astype('uint8')).save(out/(name+'.png'),optimize=True)


def dial():
    size=768
    c=size/2
    im=Image.new('RGB',(size,size),'#efe4c4')
    d=ImageDraw.Draw(im)
    def point(angle,r):
        return (c+r*sin(angle),c-r*cos(angle))
    for radius,line,color in [(356,4,'#59442d'),(336,2,'#6f593c'),(323,1,'#645039'),(199,2,'#806548')]:
        d.ellipse((c-radius,c-radius,c+radius,c+radius),outline=color,width=line)
    for i in range(60):
        angle=i*pi/30
        d.line([point(angle,327),point(angle,288 if i%5==0 else 306)],fill='#241f1b',width=10 if i%5==0 else 4)
        if i%5==0:
            d.text(point(angle,246),str(i//5 or 12),font=font(87),anchor='mm',fill='#282422',stroke_width=1)
            d.text(point(angle,172),str(12+(i//5 or 12)),font=font(31),anchor='mm',fill='#8e342a')
    d.text((c,c-111),'CASCADE',font=font(35,'SerifCondensed-BoldItalic'),anchor='mm',fill='#373327')
    d.text((c,c-79),'T I M E   R E C O R D E R',font=font(13),anchor='mm',fill='#342d26')
    d.ellipse((c-34,c-34,c+34,c+34),fill='#b38d54',outline='#4d3320',width=3)
    d.text((c,c+96),'1 5 2 0   •   S',font=font(21),anchor='mm',fill='#504832')
    d.text((c,c+119),'T A C O M A    W A',font=font(15),anchor='mm',fill='#855d42')
    age(im,'payroll_dial',1.,True)


def plaque():
    im=Image.new('RGB',(896,384),'#202d2c')
    d=ImageDraw.Draw(im)
    def panel(y,background,border):
        d.rectangle((0,y,895,y+127),fill=background)
        d.rectangle((12,y+11,882,y+116),outline=border,width=3)
    panel(0,'#233432','#b99d64')
    d.text((449,64),'TIME    RECORDER',font=font(81),anchor='mm',fill='#f5d9a7')
    panel(128,'#8c2715','#d8b997')
    d.text((450,192),'P U S H    D O W N',font=font(74),anchor='mm',fill='#fae8c9')
    panel(256,'#ded1ab','#62523a')
    d.text((452,321),'NIGHT    RELIEF',font=font(75,'SansMono-Bold'),anchor='mm',fill='#2d2620')
    age(im,'payroll_badges',.61)


def claim_ink():
    # Two impressions of the mechanical date die and eleven glyphs for
    # printing the original issue time. The hidden OUT has no digits.
    im=Image.new('L',(704,384),0)
    d=ImageDraw.Draw(im)
    for i,ch in enumerate("0123456789:"):
        d.text((i*64+32,47),ch,anchor="mm",font=font(69,'SansMono-Bold'),fill=255)
    for i,text in enumerate(["IN   15 NOV 97","IN   16 NOV 97","OUT"]):
        y=96+i*96
        d.rectangle((12,y+4,691,y+91),outline=243,width=3)
        d.text((58,y+19),text,font=font(26,'SansMono-Bold'),anchor='lm',fill=255)
    ink=np.asarray(im).astype('float32')
    grain=gaussian_filter(rng.standard_normal(ink.shape),.5)
    tone=(.904+.21*grain+.17*gaussian_filter(grain,1.4))
    Image.fromarray(np.clip(tone*ink,0,255).astype('uint8')).save(out/'claim_ink.png',optimize=True)


if __name__=='__main__':
    dial()
    plaque()
    claim_ink()
