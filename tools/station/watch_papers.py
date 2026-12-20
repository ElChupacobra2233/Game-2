"""Draw the six sheets on the return by the north clock.

The carbon copy and taped notes belong to the day watch. The handwriting
uses the Caveat font shipped with tools/map under its OFL licence.
"""
from pathlib import Path
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

HOME=Path(__file__).resolve().parents[2]
OUT=HOME/'game/world/finishes/watch.png'
W,H=460,596
R=np.random.default_rng(151120)
INK="#362f2b"
RED="#863125"
PEN="#253a52"
PENCIL="#534a39"
sheet=Image.new("RGB",(W*3,H*2))


@lru_cache(None)
def font(px,family):
    path=HOME/"tools/map/fonts/Caveat.ttf" if family=="pen" else Path("/usr/share/fonts/truetype/dejavu/DejaVu"+family+".ttf")
    return ImageFont.truetype(path,px)


def begin(stock):
    global paper,d
    paper=Image.new("RGB",(W,H),stock)
    d=ImageDraw.Draw(paper)


def text(x,y,value,size,face="SansMono",ink=INK,anchor="lm"):
    d.text((x,y),value,fill=ink,font=font(size,face),anchor=anchor)


def hand(x,y,value,size=25,ink=PEN):
    text(x,y,value,size,"pen",ink)


def age(index):
    a=np.asarray(paper).astype("float32")
    y,x=np.mgrid[:H,:W]
    border=np.minimum.reduce([x,y,W-1-x,H-1-y])
    def field(scale):
        g=gaussian_filter(R.standard_normal((H,W),dtype="float32"),scale)
        return g/g.std()
    grain=field(.44)*3.7+field(13)*3.2+field(31)*3.3
    a+=grain[...,None]
    a-=np.maximum(0.,1.-border/33.+.24*field(3))[...,None]*(21,24,34)
    if index in [0,2]:
        ridge=np.abs(y-282+x*.041)
        a+=np.exp(-ridge/3.)[...,None]*(18,19,23)
        a-=np.exp(-np.abs(ridge-4)/3.)[...,None]*(13,17,24)
    if index==2:
        halo=np.abs(np.hypot(x-85,y-59)-97.3+field(2)*.54)
        a-=np.exp(-halo/1.9)[...,None]*(19,31,42)
    sheet.paste(Image.fromarray(np.clip(a,0,255).astype("uint8")),((index%3)*W,(index//3)*H))


def letterhead(title,code):
    text(30,42,"BELLWETHER COUNTY",16,"SansCondensed-Bold")
    text(W-29,42,code,12,"SansMono",INK,"rm")
    d.line((27,62,W-26,62),fill=INK,width=2)
    text(W*.5,85,title,20,"SansCondensed-Bold",INK,"mm")
    d.line((27,106,W-26,106),fill=INK,width=1)


def ruled(columns,names,rows,height,top=128):
    end=top+28+height*rows
    for x in columns:
        d.line((x,top,x,end),fill=PENCIL)
    for y in [top]+[top+28+i*height for i in range(rows+1)]:
        d.line((columns[0],y,columns[-1],y),fill=PENCIL)
    for x,name in zip(columns,names):
        text(x+7,top+14,name,12,"SansMono-Bold")


begin("#e4d8b9")
letterhead("BASE STATION   •   DAILY CHECK","14 WEST BENCH")
ruled([30,102,209,369,429],["LOCAL","CHANNEL","RPT / SIGNAL","BY"],10,35)
for i,row in enumerate([("07 55","155.7","Sheriff  /  clear"),("07 59","154.3","Fire   /  clear"),
                        ("08 02","162.4","WX   /  fair"),("11 56","155.7","Sheriff  /  clear"),
                        ("12 01","154.3","Fire   /  fair"),("16 02","155.7","Sheriff  /  fainter"),
                        ("16 06","154.3","Fire   /  clear"),("19 58","155.7","Heavy static"),
                        ("20 01","154.3","Fire   /  clear"),("20 06","162.4","WX   /  poor")]):
    y=173+i*35
    for n,(x,v) in enumerate(zip([38,110,215,374],row+("K" if i>=5 else "J",))):
        hand(x+R.integers(3),y+R.integers(-2,3),v,22 if n==2 else 25,PEN if i>=5 else PENCIL)
hand(36,539,"Call early.  It gets worse in the dark.",23)
text(30,569,"COMMUNICATIONS   •   NOV 15 1997",11)
age(0)

begin("#d9cfad")
letterhead("RIVER STAGE   •   WEST GAUGE","FIELD RECORD")
text(34,137,"15 NOV 97",17)
text(428,137,"ELEVATION    m",14,"SansMono",INK,"rm")
for n in range(17):
    y=175+17*n
    d.line((76,y,420,y),fill="#7b7b70",width=2 if n%4==0 else 1)
    if n%4==0:
        text(34,y,f"{2.4-n*.075:.1f}",14)
for n in range(17):
    x=76+n*21.5
    d.line((x,175,x,447),fill="#7b7b70")
    if n%2==0:
        text(x,467,str(15+n//2),14,"SansMono",INK,"mm")
points=[]
for n,value in enumerate([1.29,1.32,1.39,1.47,1.58,1.67,1.74,1.95,2.07]):
    x=76+n*43
    y=447-(value-1.2)*226.7
    points.append((x,y))
    d.ellipse((x-4,y-4,x+4,y+4),fill=RED)
d.line(points,fill=RED,width=3)
hand(42,509,"Old paint mark is under now.",31)
hand(78,548,"Read off the steel staff.   K",29)
age(1)

begin("#e5d8bb")
letterhead("NIGHT WATCH   •   CONTACTS","BASE 02")
ruled([31,228,349,430],["FACILITY","CONTACT","LOCAL"],11,32)
for i,row in enumerate([("Medic 3","Pike","3103"),("Pine Rest","Bell","6211"),("Grange","Snow","4170"),
                        ("Hydro control","Han","4820"),("Packing","Cole","6550"),
                        ("East Ridge Mkt","Levin","4419")]):
    for x,v in zip([38,235,358],row):
        hand(x,171+i*32+R.integers(-2,3),v,24)
d.ellipse((351,185,425,219),outline=RED,width=3)
hand(37,538,"She'll answer.  Give it a moment.",27)
text(31,567,"RETURN TO LOG BOOK   /   DO NOT REMOVE",11)
age(2)

begin("#e2d5bd")
letterhead("INCOMING CALL   •   INDEX","C-14")
ruled([31,110,343,427],["TIME","ORIGIN","SHEET"],12,31)
for i,row in enumerate([("1901","Campground","117"),("1949","West Bench","118"),
                        ("2012","Quarry","119"),("2039","Fire 2","120"),
                        ("2115","Bridge crew","121"),("2153","Grange Hall","122"),
                        ("2211","East Ridge Market","123"),("2249","Sheriff","124")]):
    for x,v in zip([39,117,353],row):
        hand(x+R.integers(4),172+i*31+R.integers(-2,3),v,24)
text(31,562,"BELLWETHER   •   11-15-97",14)
age(3)

begin("#ead37b")
for y in range(105,535,76):
    d.line((25,y,431,y),fill="#a79358")
for i,line in enumerate(["Leave six for", "Amos. It’s right","next to the ice", "machine, but he","likes the noise.", "           – Kit"]):
    hand(41+R.integers(16),84+i*76,line,56)
age(4)

begin("#dccfb2")
d.rectangle((26,29,434,557),outline=RED,width=4)
text(230,136,"KEEP",72,"SansCondensed-Bold",RED,"mm")
text(230,257,"LINES",88,"SansCondensed-Bold",RED,"mm")
text(230,389,"CLEAR",74,"SansCondensed-Bold",RED,"mm")
text(230,490,"DURING ALERT",32,"SansCondensed-Bold",RED,"mm")
age(5)
sheet.save(OUT)
