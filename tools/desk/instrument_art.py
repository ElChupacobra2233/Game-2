"""Draft the face plates of the Bellwether hydroelectric remote board at 2 mm per four pixels."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
from scipy.ndimage import gaussian_filter
from math import sin, cos, pi
from printshop import sans,title,mono,reg,txt, rgb
from model import OUT

ATLAS = Image.new('RGB',(3072,2048),'#263431')
regions={}
PANEL='#3a504e'
DARK='#1c2a2a'
EDGE='#7d948c'
WHITE='#e7e1c4'
CREAM='#e5d7ad'
INK='#172a29'
GOLD='#f5c458'
RED='#bc3622'

def paste(name,im,x,y):
    w,h=im.size
    ATLAS.paste(im.resize((w+6,h+6)),(x-3,y-3))
    ATLAS.paste(im,(x,y))
    regions[name]=(x/3072,y/2048,(x+w)/3072,(y+h)/2048)

def pt(x,y):
    return (1340+round(x*2000),730-round(y*2000))

def mark(d,x,y,text,height,font=sans,tint=WHITE,anchor='mm'):
    txt(d,pt(x,y),text,round(height*2000),font,tint,anchor)

def panel():
    im=Image.new('RGB',(2680,1460),PANEL)
    d=ImageDraw.Draw(im)
    def frame(x,y,w,h,fill,border=None,r=18,l=3):
        d.rounded_rectangle((*pt(x-w/2,y+h/2),*pt(x+w/2,y-h/2)),r,fill,border,l)
    def line(x1,y1,x2,y2,col=EDGE,w=3):
        d.line((pt(x1,y1),pt(x2,y2)),fill=col,width=w)
    # Top rail and equipment badges.
    d.rectangle((0,0,2680,171),DARK)
    line(-.655,.278,.655,.278,GOLD,5)
    mark(d,-.622,.321,'BELLWETHER',.035,sans,WHITE,'lm')
    mark(d,-.358,.321,'HYDRO',.035,sans,GOLD,'lm')
    line(-.201,.298,-.201,.344,EDGE)
    mark(d,-.187,.332,'SPILL CONTROL',.021,sans,WHITE,'lm')
    mark(d,-.187,.309,'PANEL    04',.014,mono,WHITE,'lm')
    for i,name in enumerate(['LINE','BATTERY','ALARM']):
        x=.088+.128*i
        mark(d,x,.301,name,.016,sans)
    frame(-.469,.077,.338,.365,DARK,EDGE)
    frame(-.125,.077,.305,.365,DARK,EDGE)
    frame(.344,.077,.593,.365,DARK,EDGE)
    mark(d,-.623,-.074,'HEAD   m',.021,sans,GOLD,'lm')
    mark(d,-.256,.236,'CHANGE   /   m per min',.018,sans,GOLD,'lm')
    line(-.256,.017,.007,.017,EDGE)
    frame(-.125,-.018,.253,.041,'#e1ad42',r=5)
    frame(-.125,-.068,.253,.041,'#9d2f1a',r=5)
    mark(d,-.125,-.018,'10.5 m    WATCH',.022,sans,INK)
    mark(d,-.125,-.068,'11.2 m    SPILL',.022,sans,WHITE)
    mark(d,.068,.232,'FLOW ROUTING',.024,sans,GOLD,'lm')
    mark(d,.618,.231,'WHITE = ACTIVE',.017,mono,WHITE,'rm')
    line(.064,.206,.623,.206)
    for j in range(4):
        y=.164-.072*j
        frame(.396,y,.434,.058,'#253834','#516b64',8)
        line(.071,y-.035,.622,y-.035,'#435d58',2)
        mark(d,.078,y,'%02d'%(j+1),.026,mono,'#c6cab7','lm')
    # The selector bank, tactile confirmation and lower instructions.
    frame(-.134,-.195,1.001,.146,'#21332f','#718179')
    for j in range(4):
        x=-.511+.25*j
        if j>0:
            line(x-.125,-.13,x-.125,-.259,EDGE,2)
        mark(d,x-.086,-.145,str(j+1),.021,mono,GOLD)
    frame(.511,-.195,.241,.146,'#cc9e3e','#282a22',r=7)
    for j in range(12):
        x=.4+.018*j
        for y in [-.135,-.265]:
            d.polygon([pt(x,y),pt(x+.007,y),pt(x+.013,y+.009),pt(x+.006,y+.009)],fill='#272822')
    mark(d,.51,-.153,'TRANSFER',.021,sans,'#23231f')
    frame(0,-.313,1.268,.068,'#0b1a19','#6c7b74',r=6)
    # Small rubs in the paint accumulate along the panel lip.
    rng=np.random.default_rng(9611)
    for j in range(1420):
        x=int(rng.integers(6,2670)); y=int(rng.integers(6,1450))
        if min(x,2680-x,y,1460-y)<29:
            d.line((x,y,x+int(rng.integers(-11,20)),y+int(rng.integers(-3,3))),fill='#76847b',width=2)
    paste('panel',im,12,12)

def meters():
    dial=Image.new('RGB',(512,512),'#e6dfbd')
    d=ImageDraw.Draw(dial)
    d.ellipse((10,10,502,502),outline=INK,width=3)
    def polar(value,r):
        a=(135+(value-7)*54)*pi/180
        return (256+r*cos(a),256+r*sin(a))
    for start,end,color in [(7.,10.5,'#538271'),(10.5,11.2,'#d09428'),(11.2,12.,RED)]:
        d.arc((26,26,486,486),135+(start-7)*54,135+(end-7)*54,color,16)
    for j in range(51):
        value=7+.1*j
        major=j%10==0
        d.line((polar(value,211),polar(value,177 if major else 189 if j%5==0 else 198)),fill=INK,width=6 if major else 3)
        if major:
            txt(d,polar(value,146),str(int(value)),45,sans,INK)
    for value,col in [(10.5,'#ab6818'),(11.2,RED)]:
        d.line((polar(value,232),polar(value,168)),fill=col,width=6)
    txt(d,(256,181),'HEAD',32,sans,INK)
    txt(d,(256,323),'metres',26,mono,INK)
    txt(d,(256,408),'B.H.D.',19,sans,'#465f58')
    txt(d,(256,434),'TYPE  61',18,mono,'#465f58')
    paste('head',dial,12,1500)
    trend=Image.new('RGB',(512,222),'#e7dfbd')
    d=ImageDraw.Draw(trend)
    def arc(v,r):
        a=(-90+v*82.)*pi/180
        return (256+r*cos(a),339+r*sin(a))
    for j in range(21):
        value=-.5+.05*j
        d.line((arc(value,305),arc(value,257 if j%5==0 else 278)),fill=RED if value>.19 else INK,width=6 if j%5==0 else 3)
        if j%5==0:
            text=['−.5','−.25','0','+.25','+.5'][j//5]
            txt(d,arc(value,218),text,31,sans,INK)
    d.arc((-57,26,569,652),229,270,'#417e64',8)
    d.arc((-57,26,569,652),270,311,RED,8)
    paste('trend',trend,546,1502)

def lettering():
    for j,(route,area) in enumerate([('HOLD','Pressure rises'),('NORTH','Ridge Cut'),('MILL','Packing spur'),('SOUTH','East Bank camp')]):
        im=Image.new('RGB',(814,96),'#253834')
        d=ImageDraw.Draw(im)
        txt(d,(6,48),route,49,sans,WHITE,'lm')
        d.line((268,12,268,84),EDGE,width=2)
        txt(d,(301,48),area,47,reg,WHITE,'lm')
        paste('route'+str(j),im,1082,1500+j*130)
        im=Image.new('RGB',(344,103),'#d9d1b3')
        d=ImageDraw.Draw(im)
        d.rounded_rectangle((3,3,341,100),8,outline=INK,width=3)
        txt(d,(172,52),route,63,sans,INK)
        paste('button'+str(j),im,1920,1500+j*130)
    for name,text,x,y,w,h,fg,bg,size in [
        ('return','BACK',2300,1500,324,96,WHITE,'#253331',58),
        ('transfer','SET',2300,1625,300,113,WHITE,'#a43018',74),
        ('tag','DISCONNECT  BEFORE  SERVICE',2300,1770,682,96,INK,'#d7ae53',36),
        ('service','B.H.D.    |    REMOTE   04',2300,1892,524,86,WHITE,'#1e3435',32),
        ('standby','BATT.   /   24 V   DC',546,1770,483,84,INK,'#bca688',32)]:
        im=Image.new('RGB',(w,h),bg)
        d=ImageDraw.Draw(im)
        d.rectangle((5,5,w-6,h-6),outline=fg,width=2)
        txt(d,(w/2,h/2),text,size,sans,fg)
        paste(name,im,x,y)

def build():
    panel()
    meters()
    lettering()
    rng=np.random.default_rng(202)
    shade=rng.normal(size=(2048,3072)).astype('f')
    blotch=gaussian_filter(shade,12)
    wear=shade*3.1+blotch*(2.6/blotch.std())+np.minimum(0,shade+2.28)*34
    rgb(np.asarray(ATLAS)+wear[:,:,None]).save(OUT/'instrument.png')

if __name__=='__main__':
    build()
