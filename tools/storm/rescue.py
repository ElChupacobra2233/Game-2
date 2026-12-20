"""Build a 1990s county communications wagon for the dispatch lot.

    python tools/storm/rescue.py

The simple bevel/transport primitives come from the same model shop that builds
the dispatch desk. The resulting glTF and lettering are included for offline play.
"""
from math import pi, sin, cos
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game' / 'storm'
sys.path.insert(0, str(ROOT / 'tools' / 'desk'))
from model import (solid, frame, cylinder, rope, quad, rot_x, rot_y, rot_z, surface,
                   objects, origins, parents, write)

PAINT = 'b1b9b0'
ROOF = 'bac2b9'
GREEN = '225460'
PIN = 'c6a454'
RUBBER = '14171a'
IRON = '353b3a'
TRIM = '797f7c'
CHROME = 'b1bdb6'
AMBER = 'ce6a16'
WINDOW = ('ffffff','Glass')
DECAL = ('ffffff','Stencils')
FRONT = rot_x(pi*.5)
SIDE = rot_z(-pi*.5)
UP = rot_x(-pi*.5)


def box(pos,size,color,r=.005,rot=np.eye(3),**kw):
    solid(pos,size,color,r,segments=kw.pop('segments',1),fillets=kw.pop('fillets',1),rot=rot,**kw)


def strut(a,b,width,paint,depth=None):
    x,y,z = np.subtract(b, a)
    length = np.linalg.norm((x,y,z))
    u = np.array((x,y,z)) / length
    left = np.cross(u,(.0,.0,1.)) if abs(z/length) < .9 else np.cross(u,(1.,0.,0.))
    left /= np.linalg.norm(left)
    front = np.cross(left,u)
    box(np.add(a,b)/2., (width,length,depth if depth else width), paint, .003,
        rot=np.stack((left,u,front),axis=1))


def stick(a,b,r,paint):
    rope([a,b],r,paint,6)


def printshop():
    img = Image.new('RGB',(512,512),'#b1b9b0')
    draw = ImageDraw.Draw(img)
    def letter(x,y,value,font,size,fill):
        draw.text((x,y),value,fill=fill,font=ImageFont.truetype(font,size),anchor='mm')
    bold = 'DejaVuSans-Bold.ttf'
    mono = 'DejaVuSansMono-Bold.ttf'
    # A municipal plate rather than a replica of any actual state license.
    draw.rounded_rectangle((4,4,507,247),18,fill='#b1bebc',outline='#425465',width=9)
    letter(256,39,'WASHINGTON',bold,36,'#612f28')
    letter(256,137,'C  021',mono,134,'#273c4f')
    letter(256,220,'COUNTY FLEET',bold,29,'#435065')
    for x in [45,465]:
        for y in [34,221]:
            draw.ellipse((x-8,y-8,x+8,y+8),'#44575b')
    draw.rectangle((0,256,511,380),'#225460')
    letter(256,319,'BELLWETHER',bold,68,'#d7d9c8')
    draw.rectangle((0,389,511,511),'#b1b9b0')
    letter(256,451,'RADIO  SERVICE',bold,53,'#153741')
    img.save(OUT / 'motor_pool.png', optimize=True)


def gasket(width,height,depth):
    # Leave an aperture between the four strips so the headrests really
    # move behind the front and side panes when the CCTV angle changes.
    for sign in [-1,1]:
        box((0.,sign*height*.5,0.),(width+.04,.033,depth),RUBBER,.008)
        box((sign*width*.5,0.,0.),(.033,height,depth),RUBBER,.008)


def upholstery():
    canvas, seat = '52605b', '263233'
    box((0,1.582,-.769),(1.644,.045,2.83),RUBBER,.011)
    box((0,1.327,-2.174),(1.612,.517,.058),seat,.013)
    # Rear cargo gate, metal shelves and a canvas tool roll.
    box((0,1.29,-1.84),(1.453,.401,.57),IRON,.022)
    for x in [-.62,-.29,.04,.37]:
        box((x,1.245,-1.54),(.284,.254,.02),seat,.01)
        box((x,1.279,-1.518),(.17,.072,.03),TRIM,.008)
    cylinder((.361,1.179,-1.2),.126,.562,'735939',.025,SIDE,sides=12)
    for x in [.191,.536]:
        cylinder((x,1.179,-1.2),.132,.038,RUBBER,.004,SIDE,sides=12)
    for sign in [-1,1]:
        x = sign*.426
        # Bench, vinyl outer seam and adjustable headrest.
        box((x,1.165,-.14),(.631,.39,.181),canvas,.052,rot=rot_x(-.122),segments=4)
        box((x,1.178,-.063),(.518,.322,.093),seat,.032,rot=rot_x(-.116),segments=3)
        for dx in [-.087,.087]:
            stick((x+dx,1.284,-.148),(x+dx,1.443,-.173),.011,TRIM)
        box((x,1.416,-.167),(.291,.142,.135),seat,.048,segments=4,fillets=2)
        # Visors.
        box((x,1.539,.453),(.556,.076,.102),seat,.013,rot=rot_x(.56))
    # Rim and horn, dash paperwork and the rear-view mirror.
    with frame((.43,1.16,.443),rot_x(.42)):
        rope([(.156*cos(a),.156*sin(a),0.) for a in np.linspace(0.,2*pi,25)],.017,RUBBER,6)
        box((0.,.0,.0),(.285,.078,.034),IRON,.008)
        box((0.,.0,-.015),(.116,.113,.038),seat,.009)
    box((0,1.105,.721),(1.58,.058,.456),seat,.012)
    box((.435,1.14,.667),(.49,.112,.227),IRON,.034)
    box((-.29,1.141,.794),(.32,.014,.218),'beae87',.003,rot=rot_y(.23))
    box((-.27,1.149,.776),(.28,.006,.19),'d4cdb8',.002,rot=rot_y(.37))
    stick((0.,1.576,.581),(.0,1.45,.616),.01,IRON)
    box((0.,1.455,.605),(.231,.065,.052),RUBBER,.017,rot=rot_y(.16),segments=3)


def cabin():
    # Form the lower body around the wheel arches.
    box((0,.77,-.04),(1.73,.666,4.55),IRON,.036,segments=3,fillets=2)
    box((0,.88,-.037),(1.869,.423,4.69),PAINT,.046,segments=4,fillets=3)
    for z,d in [(-2.129,.421),(.01,1.845),(2.116,.39)]:
        box((0,.628,z),(1.84,.425,d),PAINT,.033,segments=3)
    box((0,.418,.02),(1.77,.126,4.08),RUBBER,.031,segments=2)
    # Curved fender lip, black wheelhouse and flush lower trim.
    for sign in [-1,1]:
        for z in [-1.425,1.425]:
            cylinder((sign*.886,.403,z),.452,.123,RUBBER,.002,SIDE,sides=26,fillets=1)
            arch=[(sign*.944,.42+.466*sin(a),z+.466*cos(a)) for a in np.linspace(.0,pi,25)]
            rope(arch,.052,RUBBER,8)
            rope([(sign*.959,y,z) for _,y,z in arch],.029,IRON,7)
            box((sign*.856,.312,z-.437),(.261,.224,.019),RUBBER,.005,rot=rot_x(-.12))
        box((sign*.936,.926,-.027),(.013,.167,4.524),GREEN,.002)
        box((sign*.936,1.026,-.027),(.013,.018,4.524),PIN,.002)
        box((sign*.907,.459,.0),(.127,.09,1.966),IRON,.014)
        box((sign*.943,.517,.0),(.058,.031,1.979),TRIM,.004)
        # Door seams, locks and offset handles.
        for z in [-1.094,-.193,.971]:
            high = .59 if z > -.3 else .74
            box((sign*.941,(1.073+high)/2,z),(.015,1.073-high,.011),RUBBER,.002)
        for z in [-.951,-.04]:
            box((sign*.953,.926,z),(.032,.054,.19),RUBBER,.006,segments=2)
            box((sign*.978,.933,z),(.027,.025,.181),TRIM,.004)
            cylinder((sign*.963,.93,z+.139),.017,.024,IRON,.001,SIDE,sides=9,fillets=1)
        quad((sign*.944,.928,.49),.624,.156,DECAL,(0,.5,1,.745),rot=rot_y(sign*pi*.5))
        quad((sign*.938,.744,.488),.579,.138,DECAL,(0,.76,1,1),rot=rot_y(sign*pi*.5))
    # Sloping, pressed hood with twin edge creases.
    box((0,1.089,1.589),(1.781,.135,1.386),ROOF,.037,rot=rot_x(.036),segments=3,fillets=3)
    for sign in [-1,1]:
        box((sign*.766,1.144,1.608),(.018,.019,1.282),TRIM,.006,rot=rot_x(.034))
        box((sign*.865,1.092,1.62),(.018,.039,1.281),IRON,.007,rot=rot_x(.033))
    for j in range(25):
        box((j*.056-.672,1.177,1.048),(.022,.007,.108),IRON,.002)
    # Cabin, painted pillars and rubber seals.
    upholstery()
    box((0,1.629,-.77),(1.699,.127,2.968),PAINT,.055,segments=4,fillets=2)
    box((0,1.69,-.77),(1.566,.055,2.837),ROOF,.021,segments=3)
    box((0,1.638,-.77),(1.741,.036,2.992),TRIM,.011,segments=2)
    for k in range(-2,3):
        box((k*.27,1.716,-.775),(.049,.024,2.58),ROOF,.009,segments=2)
    for sign in [-1,1]:
        box((sign*.855,1.102,-.652),(.106,.088,3.147),PAINT,.018)
        box((sign*.892,1.133,-.667),(.051,.021,3.109),TRIM,.005)
        for z in [-2.187,-1.15,-.15]:
            strut((sign*.881,1.09,z),(sign*.812,1.616,z+.016),.115,PAINT,.10)
        for lo,hi in [(-2.137,-1.205),(-1.106,-.2),(-.10,.556)]:
            length = hi-lo
            tilt = rot_z(sign*.105) @ rot_y(sign*pi*.5)
            with frame((sign*.862,1.357,(lo+hi)/2),tilt):
                gasket(length-.024,.445,.054)
            quad((sign*.884,1.359,(lo+hi)/2),length-.026,.443,WINDOW,rot=tilt)
        # Sloped front pillar, filler triangles and window divider.
        for color,width,shift in [(RUBBER,.136,-.042),(PAINT,.087,.014)]:
            strut((sign*.874,1.076,1.043+shift),(sign*.809,1.611,.641+shift),width,color)
        points = np.array([(sign*.905,1.112,.55),(sign*.901,1.119,1.029),(sign*.844,1.603,.565)])
        normal = np.array([[sign,0.,0.]]*3)
        surface(points,normal,[[0,1,2],[2,1,0]],'122a34')
        stick((sign*.917,1.117,.55),(sign*.858,1.61,.55),.019,IRON)
        # Roof basket and chrome rain channels.
        for z in [-1.76,-.36,.286]:
            box((sign*.681,1.73,z),(.119,.109,.144),IRON,.013)
        box((sign*.681,1.795,-.722),(.078,.068,2.401),TRIM,.019,segments=2)
        # Wing mirrors.
        stick((sign*.896,1.203,.744),(sign*1.034,1.238,.726),.035,IRON)
        box((sign*1.073,1.29,.726),(.225,.154,.116),RUBBER,.043,segments=3,fillets=2)
        box((sign*1.073,1.292,.661),(.194,.126,.023),TRIM,.009,segments=2)
    angle = -.628
    with frame((.0,1.353,.85),rot_x(angle)):
        gasket(1.63,.55,.104)
        quad((0,0,.052),1.626,.548,WINDOW,rot=np.eye(3),sub=6,bulge=.026)
        # Wiper arms and two blades resting just above the cowl.
        for s in [-.405,.39]:
            stick((s+.171,-.279,.092),(s-.065,-.177,.091),.014,RUBBER)
            stick((s-.341,-.197,.094),(s+.271,-.156,.094),.015,RUBBER)
    for z in [-1.75,-.34]:
        box((0,1.828,z),(1.48,.056,.091),IRON,.013)
    # Unlit amber roof bar, radio mast and receiver.
    box((0,1.853,.159),(1.476,.064,.252),IRON,.012)
    box((0,1.937,.159),(.679,.138,.227),TRIM,.01)
    for i in range(12):
        box((i*.046-.25,1.94,.278),(.022,.086,.016),RUBBER,.003)
    for sign in [-1,1]:
        box((sign*.526,1.936,.159),(.43,.142,.243),AMBER,.037,segments=4,fillets=2)
        for y in [1.91,1.938,1.966]:
            box((sign*.533,y,.278),(.36,.009,.014),'efa63e',.003)
    cylinder((-.39,1.769,-1.66),.063,.098,IRON,.016,sides=14)
    rope([(-.39,1.79,-1.66),(-.398,2.22,-1.68),(-.431,2.91,-1.788)],.009,RUBBER,6,3)
    cylinder((.771,1.199,1.266),.032,.081,IRON,.009,sides=12)
    stick((.771,1.22,1.266),(.755,2.21,1.176),.008,IRON)


def nose():
    box((0,.872,2.286),(1.841,.442,.129),TRIM,.027,segments=4)
    box((0,.869,2.35),(1.776,.38,.044),RUBBER,.018,segments=2)
    # Vertical and horizontal fluting behind the louvres.
    for i in range(15):
        box((.0675*(i-7),.878,2.382),(.015,.324,.034),IRON,.002)
    for i in range(7):
        box((0,.702+i*.055,2.401),(1.05,.019,.032),CHROME,.004)
    for sign in [-1,1]:
        for dx in [.623,.789]:
            box((sign*dx,.912,2.382),(.16,.169,.083),IRON,.013)
            box((sign*dx,.912,2.423),(.143,.152,.049),CHROME,.014,segments=2)
            box((sign*dx,.912,2.449),(.127,.128,.014),'c4c6ad',.006)
        box((sign*.699,.745,2.401),(.324,.079,.072),AMBER,.012,segments=2)
        box((sign*.925,.883,2.19),(.035,.157,.161),AMBER,.009,segments=2)
        box((sign*.925,.899,-2.244),(.048,.287,.161),'952719',.018,segments=2)
    # Chrome square and unbranded chevron badge.
    box((0,.891,2.429),(.174,.109,.035),TRIM,.013,segments=2)
    box((0,.891,2.449),(.148,.084,.016),GREEN,.006)
    for x in [-1,1]:
        strut((x*.061,.87,2.463),(0,.913,2.463),.013,PIN)
    box((0,.534,2.296),(1.973,.211,.294),TRIM,.032,segments=3,fillets=2)
    box((0,.519,2.434),(1.933,.077,.068),RUBBER,.019,segments=3)
    box((0,.379,2.252),(1.764,.135,.138),IRON,.026,segments=2)
    for sign in [-1,1]:
        box((sign*.602,.391,2.331),(.243,.102,.052),RUBBER,.014)
        box((sign*.602,.397,2.361),(.177,.057,.024),'a69268',.008)
        # Bolt-on steel push bar.
        rope([(sign*.425,.43,2.419),(sign*.425,.485,2.563),
              (sign*.425,.976,2.559),(sign*.425,1.083,2.42)],.035,IRON,8,3)
        box((sign*.425,.807,2.59),(.093,.418,.067),RUBBER,.018)
    stick((-.417,1.071,2.476),(.417,1.071,2.476),.028,IRON)
    box((0,.541,2.489),(.358,.184,.043),IRON,.009)
    quad((0,.541,2.512),.328,.164,DECAL,(0.,0.,1.,.493))


def wheel(sign,z):
    x = sign*.888
    y = .383
    with frame((x,y,z),SIDE if sign>0 else rot_z(pi*.5)):
        cylinder((0,0,0),.383,.226,RUBBER,.042,sides=29,fillets=3)
        cylinder((0,.113,0),.228,.036,IRON,.013,sides=23)
        cylinder((0,.134,0),.21,.014,TRIM,.005,sides=23)
        cylinder((0,.146,0),.108,.038,IRON,.007,sides=20)
        cylinder((0,.169,0),.061,.025,CHROME,.01,sides=16)
        for k in range(8):
            a = k*2*pi/8
            cylinder((.157*cos(a),.142,.157*sin(a)),.031,.012,RUBBER,.003,sides=7,fillets=1)
            cylinder((.079*cos(a),.168,.079*sin(a)),.012,.015,TRIM,.003,sides=6,fillets=1)


def build():
    printshop()
    cabin()
    nose()
    for sign in [-1,1]:
        for z in [-1.425,1.425]:
            wheel(sign,z)
    # A single static node keeps the vehicle at three draw calls.
    for table in (objects,origins,parents):
        table['RadioTruck'] = table.pop('Stationery')
    write(OUT / 'rescue.glb')


if __name__ == '__main__':
    build()
