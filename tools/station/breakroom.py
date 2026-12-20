"""Original upholstery and small coffee-service prints for the west counter."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'game/world/finishes'


def upholstery():
    # A short wool twill, with slightly different pick weights and a
    # two-thread broken rib. All spatial terms wrap at the swatch edges.
    n=512
    g=np.random.default_rng(2904)
    y,x=np.mgrid[:n,:n].astype('float32')
    def wear(sigma):
        f=gaussian_filter(g.standard_normal((n,n),dtype='float32'),sigma,mode='wrap')
        return f/max(f.std(),1.e-6)
    vx=x+.38*wear(5.)+.2*wear(.84)
    vy=y+.31*wear(7.)+.2*wear(.6)
    warp=np.cos(vx*np.pi/2.)
    weft=np.cos(vy*np.pi/2.)
    a=np.floor((vx+2.)/4.)
    b=np.floor((vy+2.)/4.)
    upper=np.where(np.mod(a+b,4.)>=2.,1.,-1.)
    rib=np.where(upper>0.,warp,weft)
    thin=wear((.31,2.62))
    soft=wear((6.11,.23))
    stain=wear(25.)+.31*wear(8.)
    scraps=wear(.68)+.26*wear(7.2)+.27*soft
    lint=np.clip(scraps-1.84,0.,1.)**2
    dye=111.+9.6*upper+10.4*thin+14.*soft+7.*stain+20.8*rib+35.*lint
    nap=120.+48.*rib+22.*upper+6.*warp*weft+10.*thin+14.*soft+7.*lint
    fade=113.+28.*stain+7.*wear(3.)+12.*lint
    Image.fromarray(np.clip(np.stack((dye,nap,fade),axis=-1),6.,250.).astype('uint8')).save(OUT/'twill.png')


def counter():
    from PIL import ImageFont
    fonts=Path('/usr/share/fonts/truetype/dejavu')
    def label(d,x,y,word,px,ink,name='SansCondensed-Bold'):
        font=ImageFont.truetype(str(fonts/f'DejaVu{name}.ttf'),px)
        d.text((x,y),word,anchor='mm',font=font,fill=ink)
    im=Image.new('RGB',(1024,272),'#1f221e')
    d=ImageDraw.Draw(im)
    for t,c in [(0,'#6b6c60'),(9,'#393b33'),(15,'#27291f')]:
        d.rounded_rectangle((t,t,1023-t,271-t),15-t,c)
    d.rounded_rectangle((217,39,807,220),8,'#beb494','#645947',4)
    for y in [55,204]:
        d.line((238,y,786,y),fill='#614931',width=3)
    d.rectangle((232,72,792,184),'#472719')
    label(d,512,133,'Country Roast',56,'#e4d7ac','SerifCondensed-BoldItalic')
    label(d,89,46,'HEAT',23,'#dcdabf')
    label(d,935,46,'WARM',23,'#dcdabf')
    label(d,88,231,'115 V',16,'#a6a18e','SansMono-Bold')
    label(d,933,231,'OFF',16,'#a6a18e','SansMono-Bold')
    label(d,512,239,'N O .   8 4 0      •     H A N D   W A S H   G L A S S',15,'#b8b39c')
    g=np.random.default_rng(326)
    noise=1.8*g.standard_normal((272,1024))+2.7*g.standard_normal((272,1))
    out=np.asarray(im)+noise[...,None]
    Image.fromarray(np.clip(out,0.,255.).astype('uint8')).save(OUT/'roast.png')
    scale=Image.new('L',(512,432))
    d=ImageDraw.Draw(scale)
    for step in range(9):
        y=345-step*25
        d.line((188,y,235 if step%2==0 else 215,y),fill=246,width=4 if step%2==0 else 3)
        if step%2==0:
            label(d,164,y,str(step+2),25,248,'SansCondensed-Bold')
    label(d,195,103,'CUPS',19,238)
    scale.save(OUT/'cups.png')


if __name__=='__main__':
    upholstery()
    counter()
