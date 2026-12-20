"""Laminated paper inserts for the two supplemental cabinet rails."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter

OUTPUT=Path(__file__).resolve().parents[2]/'game/world/finishes/case_cards.png'
sheet=Image.new('RGB',(2048,160))
generator=np.random.default_rng(8916)
for i,text in enumerate(["PERSONAL EFFECTS","SUPPLEMENTAL RECORDS"]):
    card=Image.new('RGB',(1024,160),['#e7d9ad','#ebddbb'][i])
    pen=ImageDraw.Draw(card)
    pen.rectangle((14,8,1009,152),outline='#683b21',width=4)
    pen.rectangle((24,17,999,143),outline='#886243',width=2)
    face=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',[88,74][i])
    while pen.textlength(text,font=face)>943:
        face=face.font_variant(size=face.size-1)
    pen.text((512,76),text,anchor='mm',font=face,fill='#2b2a20')
    sheet.paste(card,(i*1024,0))

ink=np.asarray(sheet).astype('float32')
y,x=np.mgrid[:160,:2048]
age=gaussian_filter(generator.standard_normal(y.shape),6)*73.
scrapes=generator.standard_normal(y.shape)*5.
bruised=np.minimum.reduce([x%1024,1023-x%1024,y,159-y])
ink+=(age+scrapes)[...,None]
ink-=np.exp(-bruised[...,None]/13.)*(37,45,48)
Image.fromarray(np.clip(ink,0,255).astype('uint8')).save(OUTPUT,optimize=True)
