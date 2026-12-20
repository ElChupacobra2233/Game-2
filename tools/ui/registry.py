"""Produce the printed textures for the four stranded records in the closing shots."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[2]
out = root/"game"/"epilogue"
mono = root/"game/ui/fonts/IBMPlexMono-Medium.ttf"
heavy = root/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf"
hand = root/"tools/map/fonts/Caveat.ttf"
INK = "#383a39"
BLUE = "#303660"
RED = "#a93828"
W,H=1640,1160
rng=np.random.default_rng(420691)

def label(x,y,s,sz=33,font=mono,ink=INK,align="lt"):
    face=ImageFont.truetype(str(font),sz)
    d.text((x,y),s,font=face,fill=ink,anchor=align)

def line(x,end,y,width=3,ink=INK):
    d.line((x,y,end,y),fill=ink,width=width)

def header(title,subtitle,copy):
    global page,d
    page=Image.new("RGB",(W,H),"#efe5c8")
    d=ImageDraw.Draw(page)
    for x in (36,W-36):
        d.line((x,6,x,H-6),fill="#b59c7e",width=2)
        for y in range(27,H,52):
            d.ellipse((x-26,y-7,x-12,y+7),fill="#564c41")
    label(83,63,"BELLWETHER  /  WASHINGTON",32)
    label(W-84,63,copy,30,mono,RED,"rt")
    label(80,131,title,91,heavy)
    label(83,242,subtitle,32)
    line(80,1560,311,9)
    line(80,1560,323)
    for i in range(4):
        y=331+160*i
        line(80,1560,y+160)
        d.line((432,y,432,y+160),fill=INK,width=2)
    label(84,1056,"FORM 04–B      •      KEEP BOTH COPIES TOGETHER",28)
    label(1558,1056,"DUPLICATE",28,mono,INK,"rt")

def row(n,field,amount,style=mono,size=60):
    y=398+n*160
    label(95,y,field,35)
    label(468,y+14,amount,size,style,BLUE,"lm")

def stamp(text,x=1225,y=888,angle=8):
    mark=Image.new("RGBA",(595,150))
    q=ImageDraw.Draw(mark)
    q.rounded_rectangle((5,5,589,144),radius=6,outline=RED,width=9)
    q.rectangle((19,18,574,132),outline=RED,width=3)
    q.text((297,71),text,fill=RED,font=ImageFont.truetype(str(heavy),70),anchor="mm")
    grain=np.asarray(mark).copy()
    grain[:,:,3]=(grain[:,:,3]*np.clip(rng.normal(.78,.28,grain.shape[:2]),0,1)).astype(np.uint8)
    mark=Image.fromarray(grain).rotate(angle,resample=Image.Resampling.BICUBIC,expand=True)
    page.paste(mark,(x-mark.width//2,y-mark.height//2),mark)

def save(id):
    noise=rng.normal(0,4.3,(H,W))
    u,v=np.meshgrid(np.linspace(0,1,W),np.linspace(0,1,H))
    noise-=28*np.exp(-np.minimum(np.minimum(u,1-u),np.minimum(v,1-v))*47)
    for res,levels in [(41,5),(156,1.8),(251,1.5)]:
        a=Image.fromarray(rng.normal(0,levels,(int(res*.7),res)).astype("float32"))
        noise+=np.asarray(a.resize((W,H),Image.Resampling.BILINEAR))
    fold=u-.501+v*.006
    noise+=12*np.exp(-np.square(fold/.003))-14*np.exp(-np.square((fold+.005)/.004))
    fold=v-.5+u*.006
    noise+=14*np.exp(-np.square(fold/.004))-17*np.exp(-np.square((fold+.006)/.005))
    # Water rings and uneven pressure along the edge fed into the roller.
    for _ in range(5):
        x,y=rng.choice([0,1])+rng.uniform(-.1,.1),rng.random()
        distance=np.hypot((u-x)*1.414,v-y)
        r=rng.uniform(.06,.23)
        noise-=np.clip(14*(r-distance),0,1)*15+np.exp(-np.square((r-distance)/.004))*15
    rgb=np.asarray(page).astype("float32")
    rgb+=noise[:,:,None]*np.array([.66,.82,1.14])
    Image.fromarray(np.clip(rgb,0,255).astype("uint8")).save(out/(id+".jpg"),quality=93,subsampling=0)

for who,id in [("Amos Bell","amos"),("Tess","tess")]:
    header("CERTIFICATE OF DEATH","OFFICE OF THE COUNTY CORONER     /     16 NOV 1997","97-1116   /   COPY 2")
    row(0,"DECEDENT","NIGHT DISPATCHER",size=75)
    row(1,"PLACE","BELLWETHER   •   DESK 02")
    row(2,"TIME","00:37   /   16 NOV 1997")
    row(3,"INFORMANT",who,hand,121)
    stamp("RECEIVED")
    save(id)
header("NIGHT RELIEF REGISTER","BELLWETHER TELEPHONE EXCHANGE   /   RETURN CIRCUIT","B–64   /   SHEET 01")
row(0,"DATE","15 NOVEMBER 1965",size=80)
row(1,"TIME IN","23:47")
row(2,"NAME","NIGHT DISPATCHER")
row(3,"REMARKS","She came in wet.",hand,88)
stamp("FIRST ENTRY",1280,964,-7)
save("first")
header("FIR BEND   /   RECOVERED NAMES","EXCHANGE FIRE     /     INQUEST 16 NOV 1965     /     ATTACHMENT","EXHIBIT C")
for i,(one,two) in enumerate([("Tomas Rios","Pete Ames"),("Wesley Du","Joe Lim"),("Manny Romero","Glen Yates")]):
    row(i,"0%d   /   0%d"%(i*2+1,i*2+2),one,hand,86+i*3)
    label(1000,414+160*i,two,80+i*4,hand,BLUE,"lm")
row(3,"REPEAT","Tomás Ríos",hand,95)
stamp("RESTORED",1311,940,-6)
save("six")
