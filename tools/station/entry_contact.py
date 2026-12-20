"""West Bench entry contact face and lathed steel plate, 4 pixels per mm."""
from pathlib import Path
from math import sin,cos,pi
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter

OUT=Path(__file__).resolve().parents[2]/"game/world/finishes"
ROOT=Path("/usr/share/fonts/truetype/dejavu")
RNG=np.random.default_rng(7114)

def face_font(size,style="SansCondensed-Bold"):
    return ImageFont.truetype(str(ROOT/("DejaVu"+style+".ttf")),size)

def paint(w,h,base,spun=False):
    y,x=np.mgrid[:h,:w].astype("float32")
    u,v=x/w-.5,y/h-.5
    def grain(a,b=None):
        data=gaussian_filter(RNG.standard_normal((h,w)).astype("float32"),(a,a if b is None else b))
        return data/max(data.std(),.001)
    fine=grain(.35)
    flecks=np.clip((grain(1.2)+fine*.45-1.97)*2.,0.,1.)
    patina=grain(8.4)*4+grain(18)*4+fine*4+grain(1.4)*2
    if spun:
        r=np.hypot(u,v)
        a=np.arctan2(u,v)
        patina+=np.cos(a*2.2+.6)*18.+np.cos(a*5.9-.13)*7.+np.sin(710*r+fine*.28)*4
        patina+=grain(.5,21.)*1.5+12*np.exp(-np.square((r-.451)/.012))
        patina-=210*np.clip((r-.462)*27.,0.,1.)
    else:
        edge=np.maximum(abs(u),abs(v))
        patina-=75*np.clip((edge-.443)*17.,0.,1.)**2
        patina+=grain(21.,.51)*1.7
    wear=np.clip(grain(6.5)+grain(2.2)*.5+fine*.3-1.2,0.,1.)
    rgb=(base+patina[...,None]).astype("float32")
    rgb+=flecks[...,None]*[24,18,14]
    rgb-=wear[...,None]*[16,23,28]
    return Image.fromarray(np.clip(rgb,0,255).astype("uint8"))

def marks(im,count):
    d=ImageDraw.Draw(im,'RGBA')
    for _ in range(count):
        x=RNG.uniform(0.,im.width)
        y=RNG.uniform(0.,im.height)
        a=RNG.uniform(-pi,pi)
        length=RNG.uniform(3,46)
        light=RNG.integers(11,96)
        d.line((x,y,x+cos(a)*length,y+sin(a)*length),(30,22,15,int(light)))
        d.line((x+1,y+1,x+1+cos(a)*length,y+1+sin(a)*length),(251,226,193,int(light*.63)))

def panel():
    im=paint(880,1456,(82,96,88))
    d=ImageDraw.Draw(im)
    def tag(p,text,size,tint="#241d17",font="SansCondensed-Bold"):
        d.text(p,text,fill=tint,font=face_font(size,font),anchor="mm")
    d.rounded_rectangle((21,24,858,1432),radius=19,outline="#202e2a",width=7)
    d.rounded_rectangle((29,34,850,1425),radius=12,outline="#91a18b",width=2)
    # The serial plate is riveted over part of the county stock number.
    d.rectangle((84,76,792,222),fill="#16211f",outline="#9d9e7e",width=5)
    tag((353,135),"WEST BENCH",68,"#e4deba")
    tag((350,191),"B E L L W E T H E R   C O .    W A",19,"#aba88d")
    d.rectangle((613,91,774,208),fill="#b28336",outline="#493a23",width=4)
    tag((693,148),"14",98)
    d.rounded_rectangle((322,271,791,529),radius=18,fill="#252623",outline="#877b64",width=6)
    for j in range(11):
        for i in range(22):
            x=346+i*20+10*(j%2)
            y=296+j*21
            d.ellipse((x-6,y-6,x+6,y+6),fill="#0e1010")
            d.arc((x-7,y-7,x+7,y+7),25,149,fill="#736652",width=2)
    tag((185,460),"TEST",40,"#e2dab5")
    tag((186,502),"CIRCUIT",25,"#c7bea7","SansMono-Bold")
    d.rectangle((66,564,814,691),fill="#e2d6ad",outline="#4a3d29",width=8)
    tag((439,628),"ENTRY  CONTACT",69)
    d.ellipse((101,690,779,1367),fill="#313831",outline="#858265",width=6)
    tag((438,1384),"TC  34-07    •    12 V    /    OCT  94",26,"#c7c2a6","SansMono-Bold")
    marks(im,1341)
    im.save(OUT/"entry_face.png",optimize=True)

def plate():
    im=paint(640,640,(174,156,119),True)
    d=ImageDraw.Draw(im)
    for r,tone,width in [(299,"#211c19",5),(282,"#433a27",4),(275,"#decca5",3),
                         (257,"#786848",2),(236,"#514832",3),(225,"#d3bf97",3)]:
        d.ellipse((320-r,320-r,320+r,320+r),outline=tone,width=width)
    for i in range(32):
        a=i*pi/16.
        d.line((320+255*sin(a),320+255*cos(a),320+275*sin(a),320+275*cos(a)),fill="#5f5440",width=3)
    for y,text,size in [(238,"TAP",98),(342,"PLATE",97)]:
        font=face_font(size)
        d.text((319,y+4),text,anchor="mm",font=font,fill="#e6d3a9")
        d.text((320,y),text,anchor="mm",font=font,fill="#332b1c")
    d.line((210,411,430,411),fill="#423823",width=5)
    d.line((237,427,403,427),fill="#725d3b",width=4)
    marks(im,856)
    im.save(OUT/"entry_disk.png",optimize=True)

if __name__=="__main__":
    panel()
    plate()
