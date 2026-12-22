"""Three-part dispatch form, fibreboard and spring clip.

The pencil is shared with the hand, including its moving shadow.

Geometry uses the station's +y up convention. Cotton bond is generated at
about 130 dpi. The last eight lines of a player's notes are applied in-engine.
"""
import json
import sys
from pathlib import Path
from math import pi,cos,sin
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
base=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(base/'tools'/'desk'))
import model
from model import solid, cylinder, quad, rope, frame, node, surface, joins, unit, rot_x,rot_y,rot_z,write,objects
out=base/'game/duty'
files=base/'game/art'
rng=np.random.default_rng(47114)
metal=('c7bb99','Chrome')
brass=('927948','Metal')
edge=('424139','Metal')
black=('35302a','Rubber')
pad=('eae2cc','Ink')
top=rot_x(-pi/2.)
horizontal=rot_z(-pi/2)

# The sheriff's duplicate was torn off at relief. Its empty call-back field
# lets the desk accept new notes without rewriting Kit's filed record.
ROWS=[
    ('21.15','Works','Low road  •  4 in. standing','watch'),
    ('22.30','Vega','Downtown cleared','10-8'),
    ('23.25','K.','Bring up the night desk','relief'),
    ('23.47','K.','Leave one line free.','')
]

def carbon_text():
    entries=[]
    for time,who,what,status in ROWS:
        row=time.replace('.',':')+'   '+who+'   /   '+what
        if status:
            row+='   •   '+status
        entries.append(row)
    return ("BELLWETHER COUNTY    /    DISPATCH DUTY LOG\n"
            "Communications, Sheriff’s Office   •   Desk BW–02\n"
            "Night shift, November 15, 1997   •   Form 14, rev. 6/89   •   No. 0582\n\n"
            +"\n\n".join(entries)
            +"\n\n“Relief” is circled. Kit underlined “Leave one line free.”\n"
            "The space for callbacks is blank on this carbon.\n\n"
            "White   Desk      /      Canary   Sheriff’s Office      /      Pink   Records")

def letterpress():
    ratio=2
    w,h=1100*ratio,1390*ratio
    W,H=w//2,h//2
    im=Image.new("RGB",(w,h),(234,222,189))
    blue='#4e5b61'; red='#923e36'; black='#363431'
    pencil='#32435b'; faded='#858784'
    pp=ImageDraw.Draw(im)
    fonts={
        'body':base/'game/ui/fonts/Barlow-Medium.ttf',
        'display':base/'game/ui/fonts/BarlowCondensed-ExtraBold.ttf',
        'mono':base/'game/ui/fonts/IBMPlexMono-Medium.ttf',
        'pen':base/'tools/map/fonts/Caveat.ttf'}
    def text(x,y,s,pt=19,f='mono',ink=black):
        face=ImageFont.truetype(str(fonts[f]),pt*2)
        pp.text((x*2,y*2),s,fill=ink,font=face)
    def line(x,y,X,Y,ink=blue,pen=1):
        pp.line((x*2,y*2,X*2,Y*2),fill=ink,width=pen*2)
    def rect(x,y,X,Y,ink=blue,pen=1):
        pp.rectangle((x*2,y*2,X*2,Y*2),outline=ink,width=pen*2)
    # Radio components with vertical cuts and an evergreen county seal.
    cx,cy=115,183
    for r,c in [(68,blue),(64,blue),(54,blue)]:
        pp.ellipse(((cx-r)*2,(cy-r)*2,(cx+r)*2,(cy+r)*2),outline=c,width=4)
    for x,j in [(90,0),(118,-21),(139,8)]:
        for level in range(3):
            length=9+level*4; yy=j+level*10+168
            pp.polygon([(2*x,2*yy), (2*(x-length),2*(yy+25)),(2*(x+length),2*(yy+25))],fill=blue)
        line(x,j+207,x,j+214,blue,3)
    line(74,220,155,219,blue,2)
    text(208,118,"BELLWETHER COUNTY",29,'mono',blue)
    text(208,146,"DISPATCH  •  DUTY LOG",59,'display',black)
    text(211,223,"COMMUNICATIONS     /     SHERIFF'S OFFICE",17,'mono',blue)
    rect(828,134,1040,240,red,3)
    text(860,141,"NIGHT SHIFT",22,'mono',red)
    text(851,174,"11/15/97",35,'mono',red)
    text(840,70,"Form 14   REV. 6/89",17,'mono',blue)
    line(51,267,1042,267,blue,4)
    for row in [275,325,403,478,553,628]:line(51,row,1042,row,blue,2)
    for x in [51,190,455,859,1042]:line(x,274,x,628,blue,2)
    for x,s in [(65,'TIME'),(205,'REPORTING PARTY'),(476,'LOCATION  /  DETAILS'),(871,'STATUS')]:text(x,288,s,20,'mono',blue)
    # Vary the pressure and drift of the four lines with the writer's wrist.
    def note(x,y,s,pt,roll,dx=0):
        if not s:return
        face=ImageFont.truetype(str(fonts['pen']),pt*2)
        key=Image.new('L',(round(face.getlength(s))+28,pt*3))
        ImageDraw.Draw(key).text((8,0),s,font=face,fill=246,stroke_width=1)
        ink=key.rotate(roll,resample=Image.Resampling.BICUBIC)
        im.paste(pencil,(round((x+dx)*2),round(y*2),round((x+dx)*2)+key.width,round(y*2)+key.height),ink)
    for i,(t,who,what,status) in enumerate(ROWS):
        y=330+75*i
        lean=[-.6,1.2,-.4,.6][i]
        note(61,y+2,t,44,lean)
        note(202,y-1,who,48,lean-1.4,[2,5,-3,6][i])
        note(463,y+3,what,41 if i!=3 else 44,lean)
        note(879,y+3,status,43,lean-1.1)
    # Wax skips on turns. Relief and the final instruction are Kit's own marks.
    for i in range(113):
        def loop(t):
            return (round(1853+119*cos(t)+3*sin(t*3.)),
                    round(1027+56*sin(t)-8*cos(t)+2*cos(t*5.)))
        a=-.97+i*.064
        pp.line([loop(a),loop(a+.065)],fill=red,width=6+(i//5)%3)
    for first,last in [(951,1479),(1214,1451)]:
        off=0 if first==951 else 7
        pp.line([(v,1223+off+round(sin(v*.017)*1.8+(v-1270)*.009)) for v in range(first,last,4)],
                fill=pencil,width=4 if not off else 2)
    text(58,650,'NOTES   /   CALL BACK, UNIT AND TIME SENT',18,'mono',blue)
    text(850,650,'DESK  BW–02',18,'mono',blue)
    rect(51,690,1042,1285,blue,2)
    line(93,690,93,1285,red,2)
    for i in range(1,9):
        y=690+73*i
        line(51,y,1042,y,faded,2)
    text(54,1309,'WHITE   DESK        CANARY   S.O.        PINK   RECORDS',16,'mono',blue)
    text(841,1301,'No.   0582',24,'mono',red)
    im=im.resize((W,H),Image.Resampling.LANCZOS)
    stock=np.asarray(im).astype(np.float32)
    def stain(y,x):
        return np.asarray(Image.fromarray(rng.standard_normal((y,x),dtype=np.float32)).resize((W,H),Image.Resampling.BICUBIC))
    y,x=np.mgrid[:H,:W].astype(np.float32)
    # Temporary damp and graphite from the duplicate on the back.
    lip=np.minimum(np.minimum(x,W-x),np.minimum(y,H-y))
    back=Image.fromarray(np.uint8(stock)).transpose(Image.Transpose.FLIP_LEFT_RIGHT).filter(ImageFilter.GaussianBlur(1.8))
    impression=(np.asarray(back,dtype=np.float32)[:,:,0]-232)*.058
    weather=stain(17,11)
    fray=stain(157,140)
    n=weather*2.4+fray*1.7+stain(1350,1040)*3.6+stain(321,70)*1.3
    n+=impression-17*np.exp(-lip*.047)-56*np.exp(-np.maximum(y-92,0)*.03)*np.exp(-((x-548)/273)**6)
    for xx,yy,r in [(1026,330,161), (1056,291,145), (692,196,93), (92,1257,104), (1032,927,72)]:
        s=np.hypot(x-xx,y-yy)+1.7*fray+4*weather-r
        n-=np.clip(1.-s*.08,0.,1.)*2.8+np.exp(-(s*.26)**2)*7.3
    # Oil, carbon transfer at the edge of the form and one very old cup ring.
    # The eight lines inside the personal writing area stay unobstructed.
    rub=np.exp(-lip*.021)*np.clip(.82+.21*weather+.16*fray,0.,1.34)
    n-=21*rub
    corner=np.minimum(np.hypot(x-25,y-1275),np.hypot(x-1054,y-1095))
    n-=np.exp(-corner*.011)*np.clip(7.7+1.9*weather+2.1*fray,0.,15.)
    setting=np.hypot(x-1161,y-831)+1.8*weather+.61*fray
    wet=np.clip(.55+weather*.23+fray*.12,0.,1.)
    n-=wet*(11.*np.exp(-((setting-236)/9)**2)+13.*np.exp(-((setting-228)/2.)**2))
    # Keep the paper clean when the pencil is lifted.
    stock+=n[:,:,None]*np.array([.69,.91,1.16],np.float32)
    Image.fromarray(np.uint8(np.clip(stock,0,255))).save(out/'docket.png',compress_level=7)
    # The canary sheet travelled folded in half. Carbon strokes have a
    # violet cast, a pale second edge, and tiny breaks along the main crease.
    tint=np.clip(1.-((stock[:,:,0]-76.)/143.),0.,1.)
    press=np.clip(.90+.09*fray+.02*weather,.55,1.)
    ridge=y-726.-np.sin(x*.012)*1.9-fray*.21
    canary=stock*np.array([1.,.957,.806],dtype=np.float32)
    oxide=(stock[:,:,0]-stock[:,:,1]>45.) & (tint>.15)
    blue_ink=np.array([64.,54.,95.],dtype=np.float32)
    cool=blue_ink[None,None,:]+np.clip(1.-press,0.,1.)[:,:,None]*132.
    hard=(np.minimum(tint,np.clip((stock[:,:,2]-stock[:,:,0]+3.)/31.,0.,1.))
          *np.clip((y-321.)/14.,0.,1.)*np.clip((630.-y)/14.,0.,1.))
    hard=np.where(oxide,0.,hard)
    carbon=np.roll(hard,shift=(1,-2),axis=(0,1))
    canary=canary*(1.-.48*hard[:,:,None])+cool*.48*hard[:,:,None]
    grain=np.exp(-((ridge+2.)*.45)**2)*15.-14.*np.exp(-((ridge-1.)*.71)**2)-7.*np.exp(-abs(ridge)*.056)
    canary+=(grain-.14*carbon*press*112.)[:,:,None]
    Image.fromarray(np.uint8(np.clip(canary,0,255))).save(files/'duty.png',compress_level=7)
    path=files/'transcripts.json'
    captions=json.loads(path.read_text()) if path.exists() else {}
    captions["duty"]=carbon_text()
    path.write_text(json.dumps(captions,ensure_ascii=False,indent=2)+"\n")

def paper(w,d,y,curl):
    count,col=29,24
    u,v=np.meshgrid(np.linspace(0,1,col),np.linspace(0,1,count))
    x=(u-.5)*w
    z=(v-.5)*d
    # The central writing area must remain flat under the real-time marks.
    lip=(np.maximum(0.,np.abs(u-.5)-.425)/.075)**2
    wave=(.62+.23*np.sin(v*14+u*3)+.15*np.sin(v*43))
    corner=np.maximum(.0,(u-.90)*9.)*np.maximum(.0,(v-.8)*5.)
    warp=(lip*wave*.0024+corner**2*.006+np.maximum(.0,1.-v*27.)*.0008)*curl
    slope_z,slope_x=np.gradient(warp,d/(count-1),w/(col-1))
    verts=np.stack((x,y+warp,z),-1)
    normals=unit(np.stack((-slope_x,np.ones_like(u),-slope_z),-1))
    surface(verts,normals,joins(count,col,False),('ffffff','Duty'),np.stack((u,v),axis=-1))

def board():
    with node("Fibreboard"):
        solid((0,.0032,0),(.225,.0062,.288),('916337','Ink'),.0011,.010,segments=7)
        solid((0,.0035,0),(.2252,.0033,.2877),('684226','Ink'),.00053,.0093,segments=5)
        for i in range(14):
            tint=['ac7254','eecc9a','d1ac74','b7946e'][i%4]
            x=float(rng.uniform(-.09,.09))
            solid((x,.0047,.14391),(rng.uniform(.0007,.014),.00081,.00028),(tint,'Ink'),.00008,.0006,segments=1)
        # Duplicate sheets and the pale stub of a returned property tag.
        for index,(xx,zz,angle,tint) in enumerate([(-.005,.003,.049,'bc8275'),(-.001,-.001,-.02,'e7b76f'),(.003,.004,-.016,'ccbd9f'),(-.002,.008,.012,'9c927e')]):
            with frame((xx,.00684+.00104*index,zz),rot_y(angle)):
                solid((0,0,0),(.203,.00102,.263),(tint,'Ink'),.00016,.002,segments=2)
        with frame((.093,.0076,.044),rot_y(-.045)):
            solid((0,0,0),(.048,.00086,.065),('a47259','Ink'),.00016,.0011)
            for dz in [-.018,-.015,.016,.019]:solid((.014,.00049,dz),(.016,.00011,.0008),('593c34','Ink'),.00001)
        solid((0,.01078,.001),(.201,.00101,.253),pad,.00013,.0018,segments=2)
        with frame((0,.01148,.001)):paper(.202,.255,0,1.)

def clip():
    with node("Spring"):
        # Blued steel base, stamped grip, curled jaws and arched hanging ear.
        solid((0,.0122,-.124),(.086,.00365,.027),edge,.0013,.004)
        solid((0,.0144,-.131),(.076,.002,.011),brass,.00074,.002)
        for i in [-1,1]:
            for offset in [.021,.035]:
                cylinder((offset*i,.0152,-.132),.00236,.0028,metal,.0003,sides=12)
                solid((offset*i,.01665,-.132),(.0029,.00011,.00048),black,.00003,rot=rot_y(.43))
        # The bail extends above the form. It is open, not painted on.
        ring=[(.0102*cos(a),.0165+.0031*sin(a),-.139-.0098*sin(a)) for a in np.linspace(-.18,pi+.18,20)]
        rope(ring,.00131,metal,10)
        cylinder((0,.0212,-.121),.00241,.09,black,.0004,horizontal,18)
        for k in [-1,1]:
            cylinder((k*.039,.0212,-.121),.0045,.012,brass,.0007,horizontal)
            cylinder((k*.045,.0212,-.121),.0032,.00161,metal,.00035,horizontal)
            with frame((k*.037,.0171,-.119),rot_x(.162)):
                solid((0,0,0),(.010,.007,.007),brass,.0013)
            coil=[(k*(.022+.00138*t),.0212+.00336*sin(t*2*pi),-.121+.00336*cos(t*2*pi)) for t in np.linspace(0,7.6,46)]
            rope(coil,.00059,metal,3)
        with frame((0,.0193,-.111),rot_x(.433)):
            solid((0,0,0),(.088,.00247,.018),brass,.00092,.0033)
            solid((0,.0013,.007),(.086,.0007,.0018),metal,.00034,.001)
            solid((0,-.0013,.00751),(.091,.00331,.0039),black,.0005,.0009)
            for i in range(13): solid((i*.0037-.0222,.00133,-.0002),(.00094,.00045,.008),metal,.00014,segments=1,fillets=1)
        with frame((0,.0255,-.127),rot_x(.49)):
            solid((0,0,0),(.043,.0028,.014),metal,.00098,.0031)
            solid((0,.0018,-.0054),(.043,.0018,.0035),brass,.0007,.002)
        for k in [-1,1]:cylinder((.0428*k,.01287,-.104),.00228,.00356,black,.00045,horizontal,16)

if __name__=='__main__':
    letterpress()
    model.fine=.0002
    board()
    clip()
    objects.pop("Stationery",None)
    write(out/'clipboard.glb')
