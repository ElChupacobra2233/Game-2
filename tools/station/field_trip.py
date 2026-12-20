"""Crayon thank-you note taped below the station clock. Run from repository root.
The second impression reuses the first sheet down to individual wax and fold marks.
"""
from math import cos, sin, tau
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2] / "game/world/finishes/field_trip.png"
W, H = 880, 680
rng = np.random.default_rng(111597)
paper = Image.new("RGB", (W,H), "#efe5cf")
pencil = ImageDraw.Draw(paper, "RGBA")
BROWN = "#473432"
GOLD = "#f6b30e"
RED = "#b44434"
PINE = "#397753"
BLUE = "#295796"


def stroke(ink, points, width=6, opacity=200):
    """Uneven back-and-forth passes, with a broken edge to the wax."""
    rgb = bytes.fromhex(ink[1:])
    start = points[0]
    for end in points[1:]:
        n = max(2,round(np.hypot(end[0]-start[0], end[1]-start[1])/12))
        base = np.linspace(start,end,n)
        for i in range(3):
            marks = base+rng.normal(0,width*.128,base.shape)
            color = (*rgb, opacity if i==0 else opacity//3)
            pencil.line([tuple(q) for q in marks],fill=color,width=width, joint="curve")
        start = end


def loop(x,y,w,h,ink,width=6):
    stroke(ink, [(x+w*cos(i)+.064*w*sin(3*i+x),y+h*sin(i)+.054*h*sin(4*i+y))
                 for i in np.linspace(0,tau+.26,18)],width)


def tree(x,y,h):
    stroke(BROWN, [(x,y),(x+3,y-h*.64)],8)
    for k in range(4):
        top = y-h+h*k*.172
        spread = h*(.12+.039*k)
        for j in range(8):
            base = top+h*.32
            s = (1.-j/9)*spread
            stroke(PINE,[(x-s,base),(x,top),(x+s,base-5)],5,140)


def thank_you():
    # A different baseline for every letter.
    letters = {
        "T": [[(0,0),(44,4)],[(24,2),(20,70)]],
        "H": [[(1,0),(1,69)],[(44,3),(43,72)],[(1,35),(43,31)]],
        "A": [[(0,69),(21,0),(46,67)],[(13,45),(33,46)]],
        "N": [[(0,67),(0,1),(42,66),(44,0)]],
        "K": [[(3,0),(2,69)],[(42,0),(4,36),(44,66)]],
        "Y": [[(1,4),(21,32),(42,2)],[(21,32),(17,71)]],
        "O": [[(25,1),(10,4),(3,22),(5,52),(18,66),(33,65),(42,43),(37,12),(23,1)]],
        "U": [[(1,0),(1,49),(9,64),(29,66),(39,54),(42,0)]],
        "I": [[(8,0),(35,2)],[(21,1),(18,63)],[(5,64),(33,64)]],
        "!": [[(25,2),(19,49)],[(19,63),(18,71)]]
    }
    x = 48
    for c in "THANK YOU KIT!":
        if c==" ":
            x+=29
            continue
        high = rng.uniform(.74,1.1)
        top = rng.uniform(47,71)
        slant = rng.uniform(-.095,.14)
        for path in letters[c]:
            stroke(BLUE,[(x+u+slant*v,top+high*v) for u,v in path],8)
        x+=56


def landscape():
    thank_you()
    for x,y,h in [(84,532,201),(36,504,147),(804,523,219),(852,538,150)]:
        tree(x,y,h)
    stroke(PINE,[(32,340),(178,173),(329,302),(472,155),(596,268),(680,213),(855,359)],8,170)
    for i in range(6):
        stroke(BLUE,[(136+i*20,226),(182,176),(213+i*6,218)],4,62)
    for i in range(14):
        a=i*tau/14+rng.uniform(-.072,.072)
        length=rng.uniform(72,96)
        stroke(GOLD,[(768+56*cos(a),164+58*sin(a)),(770+length*cos(a),164+length*sin(a))],7,192)
    for r in range(1,54,5):
        loop(769,165,r,r*.95,GOLD,9)
    stroke(RED,[(756,179),(768,185),(784,172)],5)
    for x in [751,785]:
        stroke(BROWN,[(x,147),(x-3,159)],6)
    stroke(BROWN,[(40,535),(362,542),(667,539),(843,527)],13,204)
    for x in [200,650]:
        stroke(BROWN,[(x,537),(x+7,629),(x+19,624),(x+13,538)],10)
    for j in range(6):
        stroke(BLUE,[(i*20+47+rng.uniform(-6,6),597+10*j+6*sin(i*1.48+j*.14)+rng.uniform(-4,4))
                     for i in range(40)],5,134)


def bus():
    edge = [(159,282),(217,257),(622,253),(693,286),(702,362),(773,380),
            (790,460),(140,462),(143,285),(163,278)]
    for x in range(153,772,6):
        top = 273 if x<666 else (288 if x<694 else 383)
        stroke(GOLD,[(x,top+rng.uniform(-8,10)),(x-6+rng.uniform(-7,7),451+rng.uniform(-7,7))],13,200)
    stroke(BROWN,edge,9)
    stroke(BROWN,[(153,380),(677,377)],8)
    stroke(BROWN,[(138,443),(363,438),(507,443),(777,439)],6)
    stroke(RED,[(393,395),(437,391),(405,437)],11)
    stroke(RED,[(134,388),(134,419)],15)
    stroke("#efa731",[(782,398),(782,424)],14)
    for x,radius,y in [(248,54,469),(677,51,478)]:
        for r in range(17,radius,6):
            loop(x,y,r,r*1.08,BROWN,10)
        loop(x,y,9,10,BLUE,8)
    # Nine passengers. One rabbit is peering out between two of them.
    passengers = [(177,326,15,17),(221,336,14,16),(269,321,17,17),
            (323,330,15,19),(367,338,17,16),(413,323,15,18),
            (469,331,16,15),(520,336,15,16),(567,323,16,18)]
    for x in [177,222,270,321,368,444,518,569]:
        top = 290+rng.integers(-6,6)
        w = 49 if x==444 else 23
        frame = [(x-w,top),(x+w,top+4),(x+w,368),(x-w,365),(x-w,top)]
        pencil.polygon(frame,fill=(243,236,216,244))
        stroke(BROWN,frame,5)
    for k,(x,y,w,h) in enumerate(passengers):
        loop(x,y,w,h,BROWN,4)
        if k==7:
            stroke(BROWN,[(x-10,y-6),(x-4,y-3),(x+1,y-6)],3)
            stroke(BROWN,[(x+3,y-7),(x+7,y-4),(x+12,y-7)],3)
        else:
            stroke(BROWN,[(x-6,y-6),(x-6,y-2)],4)
            stroke(BROWN,[(x+7,y-6),(x+7,y-2)],4)
        stroke(BROWN,[(x-7,y+4),(x-1,y+8),(x+8,y+4)],3)
        shirt=[PINE,BLUE,RED,GOLD,RED,BLUE,PINE,BLUE,RED][k]
        stroke(shirt,[(x-13,363),(x,y+h+4),(x+16,363)],8)
        if k in (0,3,6,8):
            stroke(BROWN,[(x-19,y+13),(x-17,y-15),(x-9,y-19),(x+11,y-20),(x+18,y-14),(x+19,y+9)],6)
    stroke(RED,[(202,327),(210,312),(222,310),(235,316),(238,323),(204,321)],8)
    for x in [262,276]:
        loop(x,318,7,6,BLUE,3)
    stroke(RED,[(300,306),(308,313),(321,301),(318,313),(302,303)],5)
    stroke(GOLD,[(349,331),(351,326),(364,321),(382,324),(385,340)],8)
    stroke(BROWN,[(402,312),(400,301),(409,309),(412,299),(417,307),(425,301),(423,314)],4)
    stroke(BROWN,[(504,333),(511,321),(522,318),(534,323)],6)
    for x in [543,590]:
        loop(x,312,5,9,BROWN,5)
    for dx in (-1,1):
        loop(441+6*dx,330,4,13,RED,4)
    loop(441,355,12,11,RED,4)
    for x in [436,446]:
        stroke(BROWN,[(x,350),(x,354)],3)
    stroke(RED,[(438,357),(443,358)],3)
    # The driver wears a cap and needs his own, larger window.
    frame = [(598,286),(664,291),(680,368),(600,366),(598,286)]
    pencil.polygon(frame,fill=(243,236,216,244))
    stroke(BROWN,frame,6)
    loop(631,319,20,22,BROWN,5)
    stroke(BLUE,[(609,310),(614,296),(640,296),(648,309),(661,310),(610,307)],7)
    for x in [628,643]:
        stroke(BROWN,[(x,317),(x,321)],5)
    stroke(BROWN,[(629,329),(638,332),(644,327)],4)
    stroke(BLUE,[(628,344),(623,363),(631,345),(645,357),(665,349)],9)
    stroke(BROWN,[(658,336),(674,362)],6)
    stroke(BROWN,[(694,338),(717,317),(716,354)],5)
    loop(718,353,8,13,BROWN,5)


def flood():
    # Leave the original strokes visible beneath a child's correction.
    for j in range(35):
        marks = [(i*20+24+rng.uniform(-6,4),
                  307+j*9+sin(i*.51+j*.19)*12+cos(i*1.17)*6+rng.uniform(-4,4))
                 for i in range(42)]
        stroke(["#387591","#23426a","#33638b","#1b4884"][j%4],marks,11,136)
    for j in range(17):
        x,y=rng.uniform(27,728),rng.uniform(339,558)
        stroke("#8baab2",[(x,y),(x+32,y-9),(x+56,y+1),(x+96,y-4)],6,115)


def field(sigma):
    f=gaussian_filter(rng.standard_normal((H,W),dtype="float32"),sigma)
    return f/f.std()


if __name__=="__main__":
    landscape()
    bus()
    dry = np.array(paper,dtype="float32")
    flood()
    wet = np.array(paper,dtype="float32")
    y,x = np.mgrid[:H,:W]
    edge = np.minimum.reduce([x,y,W-1-x,H-1-y])
    grain = field(.35)
    tooth = np.clip(.07+.07*field(.6)+.04*grain,0,.75)
    shadow = 3*field(12)+4*grain+1.1*field(64)-26*np.maximum(0,1-edge/49)
    # Two impressions folded into the same envelope.
    for d in [np.abs(y-H*.5+.007*x),np.abs(x-W*.5+.004*y)]:
        shadow+= np.exp(-d/3.)*14 - np.exp(-np.abs(d-4)/4.)*11
    atlas=Image.new("RGB",(2*W,H))
    for index,img in enumerate((dry,wet)):
        img+=(np.array([239,228,205])-img)*tooth[...,None]
        img+=shadow[...,None]
        atlas.paste(Image.fromarray(np.clip(img,0,255).astype("uint8")), (index*W,0))
    atlas.save(OUT)
