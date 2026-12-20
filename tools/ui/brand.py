"""Draw a two-colour dispatch stamp. Rebuild with Python, Pillow and Numpy."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
ROOT = Path(__file__).resolve().parents[2]/'game'
def mark():
    m=Image.new('RGBA',(512,512),'#191f20')
    d=ImageDraw.Draw(m)
    d.rounded_rectangle((20,20,492,492),60,fill='#cd3626')
    ivory='#ffedd1'
    # handset silhouette, circular arcs of an old G-type receiver 
    d.ellipse((63,110,449,380),fill=ivory)
    d.ellipse((116,191,396,410),fill='#cd3626')
    d.rectangle((55,233,462,450),fill='#cd3626')
    for x in [62,330]:
        d.rounded_rectangle((x,191,x+120,252),20,fill=ivory)
        d.rounded_rectangle((x,264,x+120,284),8,fill=ivory)
    for h in [337,383]:
        for x in range(56,456,100):
            d.line([(x,h),(x+25,h-11),(x+75,h+11),(x+100,h)],fill=ivory,width=14,joint='curve')
    m.resize((256,256),Image.Resampling.LANCZOS).save(ROOT/'icon.png')
def title():
    rng=np.random.default_rng(1997)
    m=Image.new('RGBA',(1500,830))
    d=ImageDraw.Draw(m)
    for text,top,hue in [('HIGH WATER',6,'#f4e5cb'),('HOTLINE',360,'#ee4232')]:
        font=ImageFont.truetype(str(ROOT/'ui/fonts/BarlowCondensed-ExtraBold.ttf'),580)
        bbox=font.getbbox(text)
        im=Image.new('RGBA',(bbox[2]-bbox[0],bbox[3]-bbox[1]))
        ImageDraw.Draw(im).text((-bbox[0],-bbox[1]),text,fill=hue,font=font)
        im=im.crop(im.getbbox()).resize((1476,332 if top==6 else 452),Image.Resampling.LANCZOS)
        m.paste(im,(12,top))
    # toner islands, wispy pressure bands and a high-water stain
    a=np.array(m).astype(float)
    n=rng.normal(0,1,a.shape[:2])
    fine=np.array(Image.fromarray(rng.normal(0,1,(285,498)).astype('f')).resize(m.size,Image.Resampling.BICUBIC))
    coarse=np.array(Image.fromarray(rng.normal(0,1,(32,58)).astype('f')).resize(m.size,Image.Resampling.BICUBIC))
    grain=n*.52+fine*.72+coarse*.47
    a[:,:,3] = np.where(grain>2.14, 0,a[:,:,3])
    a[:,:,:3] *= np.clip(1 + (grain*.083)[:,:,None],.3,1.08)
    Image.fromarray(a.clip(0,255).astype('uint8')).save(ROOT/'ui/title.png')
mark()
title()
