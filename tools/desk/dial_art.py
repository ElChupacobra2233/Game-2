"""Worn mould legends and the pull-out quick reference under the line-one base."""
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
from model import OUT
from printshop import sans, title, mono, reg, txt, rgb, mountains
import numpy as np

IVORY='#e5d8bd'
INK='#2a261d'
TEAL='#214c41'
GREEN='#254c41'
RED='#813b2c'

def texture(image,seed,scale,blot,smears):
    rng=np.random.default_rng(seed)
    noise=rng.normal(size=(image.height,image.width)).astype('f')
    stain=gaussian_filter(noise,7.)
    grain=noise*scale+stain*(blot/stain.std())+np.minimum(0.,noise+2.1)*27
    if smears:
        y,x=np.mgrid[0:image.height,0:image.width]
        for sx,sy,width,height,opacity in smears:
            grain-=opacity*np.exp(-((x-sx)/width)**2-((y-sy)/height)**2)
    return rgb(np.asarray(image)+grain[:,:,None])

def letters():
    keys=Image.new('RGB',(864,896),IVORY)
    for j,s in enumerate('123456789*0#'):
        i=j%3
        y=j//3
        im=Image.new('RGB',(288,224),'#524940' if j not in (9,11) else '#6d3a2c' if j==9 else TEAL)
        d=ImageDraw.Draw(im)
        text='#f8dfb3' if j not in (9,11) else '#fff4d9'
        note=['','ABC','DEF','GHI','JKL','MNO','PRS','TUV','WXY','DEL','OPER','CALL'][j]
        if j in (9,11):
            txt(d,(144,94),note,65 if j==9 else 61,sans,text)
            txt(d,(144,164),s,60,title,text)
        else:
            txt(d,(144,91),s,133,reg,text)
            txt(d,(144,166),note,35,sans,text)
        d.rounded_rectangle((15,15,272,208),18,outline='#746450' if j not in (9,11) else '#a86d5a' if j==9 else '#4b6f5e',width=2)
        # Scuffs across the front edge of the keys.
        rng=np.random.default_rng(j+1)
        for _ in range(9+j%5):
            x,y0=rng.integers((15,181),(269,210))
            d.line((x,y0,x+rng.integers(-14,16),y0+rng.integers(0,10)),fill='#837463' if j not in (9,11) else '#9b6452' if j==9 else '#426051',width=2)
        keys.paste(im,(i*288,y*224))
    texture(keys,119,3.4,1.9,[]).save(OUT/'dial_keys.png')

def guide(pad):
    w,h=640,880
    paper=Image.new('RGB',(w,h),'#e5dcbb')
    d=ImageDraw.Draw(paper)
    d.rectangle((9,9,w-10,h-10),outline=TEAL,width=3)
    d.rectangle((12,12,w-13,156),fill=TEAL)
    d.ellipse((35,28,147,140),outline='#eadcba',width=3)
    mountains(d,43,49,95,50,'#eadcba')
    d.line((54,107,128,107),fill='#eadcba',width=4)
    d.line((61,115,121,115),fill='#eadcba',width=4)
    txt(d,(175,63),'BELLWETHER',50,sans,'#f2e8cc','lm')
    txt(d,(178,115),'LOCAL   •   LINE   1',30,mono,'#f2e8cc','lm')
    txt(d,(320,216),'Dial four digits',61,sans,INK)
    d.line((36,279,604,279),fill=GREEN,width=5)
    rows=[('D-pad','Select'),('A','Press'),('X   /   LB','Erase'),('Y   /   RB','Call')] if pad else [
          ('0  –  9','Dial'),('Click','Press'),('Backspace','Erase'),('Enter','Call')]
    for j,(key,action) in enumerate(rows):
        y=334+108*j
        d.line((36,y+53,604,y+53),fill='#a39c7f',width=2)
        txt(d,(42,y),key,48 if len(key)>8 else 52,sans,TEAL,'lm')
        txt(d,(596,y),action,55,reg,INK,'rm')
    d.rounded_rectangle((32,733,606,846),8,fill=RED)
    txt(d,(65,786),'B' if pad else 'Esc',56,sans,'#f3e8c8','lm')
    txt(d,(568,786),'Hang up',55,sans,'#f3e8c8','rm')
    grain=texture(paper,68,3.2,2.4,[(600,410,65,600,9),(294,816,296,66,8),(12,125,29,500,13)])
    grain.save(OUT/('dial_pad.png' if pad else 'dial_keyboard.png'))

def make():
    letters()
    guide(False)
    guide(True)

if __name__=='__main__':
    make()
