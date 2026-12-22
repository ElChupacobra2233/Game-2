"""The removable county review head, three rolling counter drums and C–2 field copy."""
from PIL import Image, ImageDraw
import numpy as np
from model import OUT, I, pi, cos, sin, node, frame, objects, surface, quad, joins, cylinder, solid, rot_y, rot_x, write
from props import top, front, block, steel, alum, shoe, grease, cream, pepper, white
from printshop import txt, mono, sans, title, script, mountains
from dial_art import texture
import aging
import model

DEST=OUT/'dub'
ATLAS=Image.new('RGB',(1536,1024),'#242421')
REGIONS={}
PALE='#f5e7cb'
BLACK='#172120'
GREEN='#214840'
RED='#9b3123'
YELLOW='#f4b34e'
BUTTONS=['STOP','REW','PLAY','F.FWD','TRACK','MARK']
COLORS=['983124','383735','28584b','383735','d6caaa','d79938']

def paste(code,im,x,y):
    w,h=im.size
    ATLAS.paste(im.resize((w+8,h+8)),(x-4,y-4))
    ATLAS.paste(im,(x,y))
    REGIONS[code]=(x/ATLAS.width,y/ATLAS.height,(x+w)/ATLAS.width,(y+h)/ATLAS.height)

def labels():
    im=Image.new('RGB',(864,504),'#272828')
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((15,16,849,381),18,fill='#e5dbc3')
    d.rectangle((15,80,849,114),fill=RED)
    d.rounded_rectangle((67,117,797,309),75,fill='#232625')
    d.rounded_rectangle((296,144,568,280),12,outline='#50514d',width=4)
    d.rounded_rectangle((310,157,554,268),9,fill='#3b2d27')
    d.rectangle((326,171,538,252),fill='#815d38')
    for k in range(13):
        d.line((334+16*k,173,334+16*k,187 if k%3 else 202),fill=PALE,width=3)
        d.line((334+16*k,251,334+16*k,238 if k%3 else 225),fill=PALE,width=3)
    txt(d,(39,51),'C–2',49,sans,RED,'lm')
    txt(d,(465,51),'FIR BEND    /    16 NOV 65',43,mono,BLACK)
    txt(d,(56,344),'A',40,sans,RED)
    txt(d,(433,344),'BELLWETHER     •     COUNTY DUB',34,sans,GREEN)
    d.polygon([(88,491),(128,406),(736,406),(776,491)],fill='#434543')
    for x in [27,837]:
        for y in [25,474]:
            d.ellipse((x-11,y-11,x+11,y+11),fill='#8d9088')
            d.line((x-9,y-2,x+9,y+2),fill='#31302d',width=4)
    for x in (171,693):
        d.ellipse((x-66,144,x+66,280),fill='#0b1011',outline='#686355',width=4)
    for x in (198,265,599,666):
        d.rounded_rectangle((x-24,431,x+24,475),13,fill='#252624')
    paste('shell',im,16,14)
    im=Image.new('RGB',(482,326),'#d8cfb0')
    d=ImageDraw.Draw(im)
    d.rectangle((4,6,478,321),outline=GREEN,width=4)
    d.rectangle((8,10,474,78),fill=GREEN)
    d.rectangle((8,241,474,316),fill=RED)
    txt(d,(27,45),'COUNTY DUB',43,sans,PALE,'lm')
    txt(d,(447,45),'C–2',49,sans,PALE,'rm')
    txt(d,(240,133),'FIR BEND',79,sans,BLACK)
    txt(d,(240,205),'16 NOV 1965',46,mono,GREEN)
    txt(d,(240,280),'PLAY ON DESK',45,sans,PALE)
    paste('case',im,897,16)
    u1,v1,u2,v2=REGIONS['case']
    REGIONS['spine']=(u1+(u2-u1)*8/482,v1+(v2-v1)*11/326,u2-(u2-u1)*8/482,v1+(v2-v1)*77/326)
    im=Image.new('RGB',(840,110),'#25332f')
    d=ImageDraw.Draw(im)
    d.line((21,9,21,101),fill=YELLOW,width=11)
    txt(d,(49,54),'RETURN   /   208',68,title,PALE,'lm')
    txt(d,(797,55),'DUPLEX',50,mono,YELLOW,'rm')
    paste('plate',im,16,535)
    im=Image.new('RGB',(433,163),'#362e24')
    d=ImageDraw.Draw(im)
    txt(d,(225,79),'COUNTER',69,sans,PALE)
    paste('meter',im,878,366)
    im=Image.new('RGB',(432,132),'#292b25')
    d=ImageDraw.Draw(im)
    txt(d,(220,61),'SHUTTLE',67,sans,PALE)
    paste('wheel',im,880,546)
    im=Image.new('RGB',(376,158),'#2f302b')
    d=ImageDraw.Draw(im)
    txt(d,(183,38),'LINE',69,sans,PALE)
    txt(d,(184,114),'DESK',69,sans,PALE)
    paste('track',im.resize((182,78),Image.Resampling.LANCZOS),18,664)
    for j,name in enumerate(BUTTONS):
        im=Image.new('RGB',(207,246),'#'+COLORS[j])
        d=ImageDraw.Draw(im)
        c=PALE if j<4 else BLACK
        if j==0:
            d.rectangle((67,27,139,99),fill=c)
        if j in (1,3):
            for xx in [56,109]:
                d.polygon([(xx,28),(xx,99),(xx+51,63)],fill=c)
            if j==1: im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if j==2:
            d.polygon([(72,20),(72,108),(144,64)],fill=c)
        if j==4:
            d.line((51,41,119,41),fill=c,width=8)
            d.polygon([(117,20),(117,63),(156,41)],fill=c)
            d.line((89,84,156,84),fill=c,width=8)
            d.polygon([(89,63),(89,105),(50,84)],fill=c)
        if j==5:
            d.polygon([(71,22),(139,22),(139,106),(105,83),(71,106)],fill=c)
        d=ImageDraw.Draw(im)
        txt(d,(103,163),name,54 if j==4 else 62 if j not in (1,2) else 69,title,c)
        paste('key'+str(j),im,16+j*220,759)
    im=Image.new('RGB',(139,960),'#131613')
    d=ImageDraw.Draw(im)
    for j in range(10):
        txt(d,(68,48+j*96),str(j),93,sans,'#f7e6c5')
    paste('drum',im,1388,32)
    slip=Image.new('RGB',(760,840),'#e5ddbf')
    d=ImageDraw.Draw(slip)
    d.line((0,432,760,431),fill='#d2c9ae',width=2)
    d.line((0,435,760,434),fill='#efe6c9',width=2)
    d.line((12,0,14,840),fill='#c6a392',width=2)
    stock=texture(slip,1965,4.,2.8,[(412,429,378,16,13),(682,27,62,34,16),(45,704,27,30,18),(707,790,43,30,17)])
    stock.save(DEST/'slip.jpg',quality=91)
    texture(ATLAS,46,3.1,2.1,[(800,375,120,15,8),(302,923,95,67,13)]).save(DEST/'ledger.png')

def ink(c,w,h,label,rot=top,mat='Lettering'):
    quad(c,w,h,(white,mat),REGIONS[label],rot)

def plate():
    with node('Mount'):
        # Printed name plate above the lid.
        solid((-.03,.034,-.089),(.16,.006,.027),pepper,.002,.002)
        ink((-.03,.0372,-.089),.156,.022,'plate')
        # Keys cover the logger's original key wells when the review head is attached.
        solid((-.024,.046,.074),(.208,.01,.059),shoe,.002,.003)
        # Number wheels sit beneath a recessed latch plate.
        x=.091
        z=-.067
        solid((x,.037,-.021),(.068,.013,.141),pepper,.002,.004)
        solid((x,.0417,z),(.058,.004,.037),shoe,.001,.003)
        ink((x,.04665,z-.011),.053,.011,'meter')
        block((x,.0476,z+.016),(.055,.003,.011),grease)
        block((x,.0476,z-.004),(.055,.003,.005),grease)
        for xx in [-.0225,-.0075,.0075,.0225]:
            block((x+xx,.0476,z+.0045),(.0024,.003,.015),grease)
        # Recess around the jog dial and its engraved ticks.
        cylinder((x,.044,-.020),.031,.003,shoe,.001,sides=40)
        ink((x,.0437,.018),.053,.014,'wheel')
        ink((x+.006,.0437,.0375),.042,.0176,'track')
        for j in range(26):
            with frame((x,.0455,-.02),rot_y(j*2*pi/26)):
                block((0,.0002,.028),(.0007,.0004,.004 if j%4==0 else .002),cream)
        for xx in (-.122,.117):
            for zz in (-.101,.100):
                cylinder((xx,.032,zz),.0028,.003,steel,.0004,sides=10)
                block((xx,.0335,zz),(.003,.0006,.0009),shoe)
    with node('Shuttle',(.091,.048,-.02)):
        cylinder((.091,.049,-.02),.024,.010,alum,.002,sides=44)
        cylinder((.091,.054,-.02),.021,.007,grease,.0017,sides=44)
        for i in range(32):
            with frame((.091,.051,-.02),rot_y(2*pi*i/32)):
                block((0,0,.0239),(.0014,.006,.0012),shoe)
        cylinder((.091,.057,-.02),.013,.003,pepper,.001,sides=32)
        block((.091,.0578,-.037),(.002,.001,.006),cream)
        cylinder((.097,.0588,-.018),.004,.0009,shoe,.0002,sides=16)
    with node('HeadSelect',(.066,.043,.033)):
        solid((.066,.045,.033),(.009,.004,.006),('ffae36','Select'),.001,.001)
    for i in range(6):
        x=-.106+.033*i
        with node('Key'+str(i),(x,.052,.074)):
            solid((x,.055,.074),(.030,.014,.049),(COLORS[i],'Rubber'),.0022,.004,taper=-.047)
            ink((x,.0622,.0705),.027,.035,'key'+str(i),mat='Legend')
            for z in [.087,.090,.093]:
                block((x,.0623,z),(.024,.0007,.001),shoe)

def drums():
    # Each numeral spans a tenth-turn. The unlit underside stays behind the housing.
    for i in range(3):
        with frame((.076+.015*i,.0268,-.0625)):
            with node('Roll'+str(i)):
                a=np.linspace(-.05,.95,81)[None,:]
                y,z=np.cos(a*2*pi),np.sin(a*2*pi)
                x=np.array([[-.00665],[.00665]])+a*0
                normals=np.stack([x*0,y+x*0,z+x*0],axis=-1)
                positions=normals*.0204
                positions[:,:,0]=x
                u1,v1,u2,v2=REGIONS['drum']
                uv=np.stack([np.linspace(u1,u2,2)[:,None]+a*0,v1+(a+.05)*(v2-v1)+x*0],axis=-1)
                surface(positions,normals,joins(2,a.size,False)[:,::-1],(white,'Numbers'),uv)

def media():
    with node('Copy',(-.033,.041,-.015)):
        solid((-.033,.04,-.015),(.172,.007,.107),shoe,.0018,.004)
        ink((-.033,.0437,-.015),.168,.104,'shell')
    for i,x in enumerate((-.081,.015)):
        with node('Spool'+str(i),(x,.044,-.018)):
            cylinder((x,.044,-.018),.012,.002,cream,.0006,sides=26)
            cylinder((x,.045,-.018),.0088,.0012,shoe,.0004,sides=20)
            for j in range(6):
                with frame((x,.045,-.018),rot_y(j*pi/3)):
                    block((0,.0006,.0086),(.0036,.001,.004),cream)

def case():
    """The box of the copy, set up like a tent to the right of the briefing player:
    the card faces the chair and the open tray behind it is the other leg. The
    origin is on the wood, out of the way of the deck while its shade is taken."""
    clear=('aeb0a4','Gloss')
    back=('121413','Gloss')
    card=('cfc6ab','Rubber')
    lean,swing=.42,.597    # Of the lid and of the tray, from upright.
    with node('Floor',(.4,0,0)):
        block((.4,-.001,0),(.4,.002,.3),shoe)
    with node('Case',(.4,0,0)):
        with frame((.4,.0643,.0084),rot_x(-lean)):
            solid((0,-.03475,-.0011),(.109,.0022,.0695),clear,.0005,.0017,front)
            solid((0,-.0007,-.0079),(.109,.0014,.0154),clear,.0005,.0012)
            ink((0,-.0352,.00012),.0985,.0666,'case',I,'CaseInk')
            ink((0,.00012,-.0079),.0985,.0136,'spine',top,'CaseInk')
            block((0,-.0352,-.0027),(.0992,.0672,.0004),card)
            for s in (-1,1):
                block((s*.0537,-.018,-.0084),(.0014,.034,.0124),clear)
                for i in range(4):
                    block((s*(.0506+.0009*i),-.0352,.0002),(.0004,.052,.0004),clear)
            # The tray hangs from two pins under the back edge.
            with frame((0,-.004,-.011),rot_x(lean+swing)):
                solid((0,-.031,-.0039),(.1055,.0012,.068),back,.0004,.0014,front)
                block((0,-.0645,-.0005),(.1055,.0012,.009),back)
                for s in (-1,1):
                    block((s*.0521,-.031,0),(.0012,.066,.008),back)
                    cylinder((s*.0213,-.031,-.0003),.0046,.006,back,.0006,front,sides=12)

if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    model.fine=.00006
    del objects['Stationery']
    labels()
    plate()
    drums()
    media()
    model.fine=.0003
    case()
    aging.bake()
    del objects['Floor']
    write(DEST/'logger.glb')
