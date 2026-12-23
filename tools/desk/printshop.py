"""Paint original in-world paper, phone decals, instrument markings and wood grain."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter
import numpy as np
import random, math
from model import OUT
from keycaps import keyboard
rng = np.random.default_rng(1997)
rand = random.Random(1997)
base='/usr/share/fonts/truetype/'
sans=base+'dejavu/DejaVuSansCondensed-Bold.ttf'
reg=base+'dejavu/DejaVuSansCondensed.ttf'
mono=base+'liberation/LiberationMono-Regular.ttf'
title=base+'liberation/LiberationSans-Bold.ttf'
serif=base+'dejavu/DejaVuSerif-Bold.ttf'
script=base+'liberation/LiberationSerif-Italic.ttf'
atlas=Image.new('RGB',(2048,2048),'#55524b')
uv={}

def rgb(a):
    return Image.fromarray(np.clip(a,0,255).astype('uint8'))

def normal_noise(shape,scale):
    n=rng.normal(size=shape).astype('f')
    if scale:
        n=gaussian_filter(n,scale,mode='reflect')
    return n/max(.001,n.std())

def print_on(im,pos,code,age=0):
    w,h=im.size
    x,y=pos
    if age:
        grime=normal_noise((h,w),0)*4+normal_noise((h,w),5)*2+normal_noise((h,w),16)*4
        u,v=np.mgrid[0:h,0:w]
        grime-=np.exp(-np.minimum(np.minimum(u,h-u),np.minimum(v,w-v))/14)*24
        im=rgb(np.asarray(im)+grime[:,:,None]*age)
    atlas.paste(im.resize((w+8,h+8)),(x-4,y-4))
    atlas.paste(im,(x,y))
    uv[code]=(x/2048,y/2048,(x+w)/2048,(y+h)/2048)

def txt(d,pos,text,size,font=sans,color='#152c27',anchor='mm'):
    d.text(pos,text,font=ImageFont.truetype(font,size),fill=color,anchor=anchor)

def slab(code,x,y,w,h,text,bg,fg,size,font=sans,border=False):
    im=Image.new('RGB',(w,h),bg)
    d=ImageDraw.Draw(im)
    if border:
        d.rectangle((6,6,w-6,h-6),outline=fg,width=2)
    txt(d,(w/2,h/2),text,size,font,fg)
    print_on(im,(x,y),code,.55)

def mountains(d,x,y,w,h,ink):
    ridges=[(0,1),(.09,.7),(.12,.74),(.27,.38),(.38,.59),(.52,.1),
            (.59,.28),(.61,.25),(.77,.6),(.87,.38),(1,1)]
    d.polygon([(x+a*w,y+b*h) for a,b in ridges],fill=ink)

def make_directory():
    im=Image.new('RGB',(640,840),'#ece2b8')
    d=ImageDraw.Draw(im)
    green='#285248'
    cream='#e2dbb8'
    d.rectangle((0,0,640,233),fill=green)
    d.rectangle((0,240,640,245),fill=green)
    d.ellipse((68,42,214,188),outline=cream,width=3)
    d.arc((77,51,205,179),180,360,fill=cream,width=2)
    mountains(d,82,64,118,61,cream)
    for i in range(4):
        d.line((88+7*i,133+9*i,192-7*i,133+9*i),fill=cream,width=3)
    txt(d,(243,67),'BELLWETHER',43,sans,cream,'lm')
    txt(d,(244,121),'Emergency Services',32,reg,cream,'lm')
    txt(d,(244,166),'WASHINGTON     •     509',22,sans,cream,'lm')
    txt(d,(339,315),'NIGHT DISPATCH',43,sans,green)
    txt(d,(335,385),'DIRECTORY',79,sans,green)
    d.line((85,450,584,450),fill=green,width=2)
    for j,item in enumerate(['PATROL   /   MEDICAL  /  FIRE','PUBLIC WORKS & POWER','SCHOOLS & TRANSPORTATION','PRIVATE LINES • EVACUATION']):
        txt(d,(91,496+j*49),item,25,mono,green,'lm')
        txt(d,(565,496+j*49),'0'+str(1+j),24,mono,green,'rm')
    d.rectangle((39,700,640,840),fill=green)
    txt(d,(87,770),'KEEP AT CONSOLE',30,sans,cream,'lm')
    txt(d,(571,765),'1997',64,script,cream,'rm')
    d.rectangle((0,0,37,840),fill='#466557')
    d.line((29,0,29,840),fill='#69816a',width=3)
    d.line((38,0,38,840),fill='#17312a',width=4)
    print_on(im,(8,8),'directory',1.2)

def make_notes():
    im=Image.new('RGB',(560,760),'#fee8a3')
    d=ImageDraw.Draw(im)
    d.rectangle((0,0,560,53),fill='#644332')
    d.line((0,46,560,46),fill='#aa7a4c',width=3)
    for i in range(15):
        y=128+i*43
        d.line((0,y,560,y),fill='#a2a980',width=2)
    d.line((63,54,63,760),fill='#db9a79',width=2)
    d.line((69,54,69,760),fill='#db9a79',width=1)
    txt(d,(78,100),'SHIFT  /  11-15-97',29,mono,'#494c4d','lm')
    for j,line in enumerate(['Time  •  Name  •  Location','Call back number','Repeat directions','Log changes']):
        y=146+j*43
        txt(d,(86,y),line,31,script,'#2a405e','lm')
    for j in range(3):
        x=29
        y=183+221*j
        d.ellipse((x-12,y-12,x+12,y+12),fill='#946449',outline='#dfc77a',width=4)
    print_on(im,(660,8),'notes',.65)

def by_hand(im,at,text,size,ink,seed,slant=0.,wide=1.,track=0.):
    """A line in ballpoint, letter by letter. Nobody writes two of them alike."""
    own=np.random.default_rng(seed)
    k=4
    font=ImageFont.truetype(str(OUT/'DeskPencil.ttf'),size*k)
    line=Image.new('L',(im.width*k*3//2,im.height*k),0)
    d=ImageDraw.Draw(line)
    x,y=at[0]*k,at[1]*k
    for j,c in enumerate(text):
        dx,dy=own.normal(0,.35*k,2)
        d.text((x+dx,y+dy+.9*k*math.sin(j*.55)),c,font=font,fill=int(own.uniform(205,255)),anchor='ls')
        x+=font.getlength(c)+track*k+own.normal(0,.3*k)
    line=line.transform(line.size,Image.AFFINE,(1./wide,slant,at[0]*k*(1.-1./wide)-slant*y,0.,1.,0.),Image.BICUBIC)
    # The ball skips on gum and digs in where the pen turns.
    line=line.crop((0,0,im.width*k,im.height*k))
    a=np.asarray(line.resize(im.size,Image.LANCZOS)).astype(float)/255.
    a=np.clip(a*1.5,0.,1.)*(.86+.14*gaussian_filter(own.normal(size=a.shape),2.)/.14)
    a=np.clip(a,0.,1.)[:,:,None]
    c=np.array([int(ink[k:k+2],16) for k in (1,3,5)])
    return rgb(np.asarray(im)*(1.-a)+c*a)

def make_tape(words='KIT / SAT / HANDOVER',hand=4471,wide=.84,pos=(1236,554),code='tape'):
    """The card of the cassette, 136 by 80 mm. Its window is cut out of it."""
    im=Image.new('RGB',(512,290),'#c3b796')
    d=ImageDraw.Draw(im)
    # Printed in two inks, a hair out of register.
    d.rectangle((0,112,512,130),fill='#8d3b26')
    d.rectangle((0,133,512,140),fill='#a97e3c')
    for y in (36,66): d.line((78,y,486,y),fill='#8f9488',width=1)
    d.rounded_rectangle((20,16,62,60),5,outline='#8d3b26',width=3)
    txt(d,(41,38),'A',34,title,'#8d3b26')
    txt(d,(10,246),'C-90',17,title,'#3b3932','lm')
    im=by_hand(im,(80,62),words,43,'#1d2338',hand,.20,wide,-1.6)
    # The gum has gone brown along the edge and a corner has come up.
    a=np.asarray(im).astype(float)
    v,u=np.mgrid[0:290,0:512]
    edge=np.minimum(np.minimum(u,511-u),np.minimum(v,289-v))
    a*=1.-.20*np.exp(-edge/5.)[:,:,None]*np.array([.6,1.,1.35])
    thumb=np.exp(-(((u-438)/66.)**2+((v-206)/40.)**2)**1.5)
    a*=1.-.13*thumb[:,:,None]*np.array([.7,1.,1.3])
    im=rgb(a)
    d=ImageDraw.Draw(im)
    d.polygon([(484,0),(512,0),(512,22)],fill='#6d6044')
    d.polygon([(484,0),(512,22),(494,16)],fill='#dacfb0')
    print_on(im,pos,code,.5)

# The deck listens in on the red phone. In the new night that is all it does, and it
# has a label and a card of its own. They lie this far below the old ones, and
# fitting.gdshaderinc reads them there.
INSTEAD=545
def make_town():
    slab('night_town',1226,475+INSTEAD,475,60,'RED LINE','#b7ad96','#311c19',43,sans)
    make_tape('LAST CALL / LEAVE IN',2252,.84,(1236,554+INSTEAD),'tape_town')

def make_blanks():
    im=Image.new('RGB',(484,289),'#e2bb68')
    d=ImageDraw.Draw(im)
    ink='#2d3226'
    d.rectangle((8,8,476,281),outline=ink,width=3)
    d.rectangle((14,13,469,68),fill=ink)
    txt(d,(241,39),'LINE TEST     /     WEST LOT',27,sans,'#f8d690')
    txt(d,(241,110),'PUBLIC PHONE',31,sans,ink)
    txt(d,(240,191),'0188',99,mono,ink)
    txt(d,(241,259),'RING FROM CONSOLE',21,sans,ink)
    print_on(im,(1532,1400),'payphone',1.2)
    im=Image.new('RGB',(408,520),'#dbd4bd')
    d=ImageDraw.Draw(im)
    txt(d,(22,31),'INCIDENT RECORD',26,sans,'#40443f','lm')
    txt(d,(384,36),'97-B',21,mono,'#974035','rm')
    d.rectangle((19,58,389,484),outline='#676e5a',width=2)
    for j,t in enumerate(['UNIT','PRIORITY','ADDRESS','CALL BACK','DETAILS','','','RESPONSE','','TIME','STATUS']):
        y=60+j*38
        txt(d,(24,y+12),t,11,sans,'#445850','lm')
        d.line((19,y+38,389,y+38),fill='#878776',width=1)
    d.line((92,57,92,484),fill='#777c64',width=1)
    print_on(im,(8,868),'form',.7)

def make_glue():
    im=Image.new('RGB',(418,334),'#f4c194')
    d=ImageDraw.Draw(im)
    txt(d,(212,80),'PINE REST',49,script,'#592620')
    txt(d,(209,170),'6211',73,script,'#592620')
    txt(d,(209,257),'dry rooms?',44,script,'#592620')
    print_on(im,(1236,8),'motel',.55)
    im=Image.new('RGB',(266,278),'#efe587')
    d=ImageDraw.Draw(im)
    txt(d,(132,55),'CHECK IN',38,script,'#243a52')
    txt(d,(134,112),'VEGA',43,script,'#243a52')
    txt(d,(133,173),'155.7',47,script,'#243a52')
    d.line((43,209,221,195),fill='#415573',width=3)
    d.line((60,218,205,200),fill='#415573',width=2)
    print_on(im,(1766,8),'post',.75)
    slab('county',1770,300,268,79,'BELLWETHER','#d7cba8','#31382e',31,sans,True)
    slab('evidence',1770,390,268,79,'REC  •  02','#e9dfbd','#7d2c20',34,mono,True)
    slab('monitor',1770,482,268,71,'Cascade  14','#918d7c','#181c17',36,script)
    slab('task',1770,565,268,71,'Night shift','#e4d7bb','#16304b',36,script)
    slab('tuner',1770,650,268,74,'VHF   /   FM','#403e39','#eddfbc',30,sans)
    slab('button',1770,736,268,64,'PLAY    ►','#1c211b','#eee5d6',28,sans)
    slab('band',1770,812,268,61,'SCAN   •   TX','#262a29','#e6dece',29,sans)
    slab('channel',1226,370,475,40,'B E L L W E T H E R     •    BASE   2','#54554d','#ece1c4',21,sans)
    slab('keypad',1226,422,475,40,'SCAN       SQL       WX       CALL       TX','#54554d','#ece1c4',21,sans)
    slab('night',1226,475,475,60,'NIGHT BRIEFING','#b7ad96','#311c19',43,sans)
    slab('brief',1770,1228,268,63,'ON CALL','#e7c46c','#44333a',26,sans)
    slab('fan',1770,888,268,68,'Zephyr','#574940','#eddeca',45,script)
    slab('desk',1770,970,268,70,'NIGHT   02','#363128','#f7e1aa',31,mono,True)
    slab('record',1770,1056,268,70,'RELAY','#c12e18','#fff4d6',40,sans)
    slab('power',1770,1140,268,70,'POWER','#c5b7a4','#443931',28,mono)

def make_keys():
    for n,theme in enumerate(['b','r']):
        for j,s in enumerate('123456789*0#'):
            i=j%3
            y=j//3
            im=Image.new('RGB',(112,90),['#e6d8bd','#d5bf99'][n])
            d=ImageDraw.Draw(im)
            fg=['#261f17','#2a2014'][n]
            letters=['','ABC','DEF','GHI','JKL','MNO','PRS','TUV','WXY','','OPER',''][j]
            if theme=='r':
                # Each cap has its own pattern of polished oxide and rubbed ink.
                grain=np.random.default_rng(2009+j)
                tint=grain.uniform(-6,7)
                # From the chair a cap is ten pixels wide. The figures are cut
                # heavy enough to be read there.
                face=ImageFont.truetype(base+'liberation/LiberationSans-Regular.ttf',66 if s!='*' else 87)
                d.text((55+int(grain.integers(-1,2)),45 if s!='*' else 57),s,font=face,fill=fg,anchor='mm',stroke_width=1,stroke_fill=fg)
                fine=grain.normal(size=(90,112))
                spots=gaussian_filter(fine,1.41)
                y0,x0=np.mgrid[:90,:112]
                rim=np.minimum(np.minimum(x0,112-x0),np.minimum(y0,90-y0))
                shading=tint+5.*fine+19.*spots+np.minimum(spots+.33,0.)*170.-np.exp(-rim/12.)*15.
                im=rgb(np.asarray(im)+shading[:,:,None]+np.array([4.,-2.,-9.]))
            else:
                txt(d,(55,35),s,56,title,fg)
                txt(d,(55,72),letters,16,sans,fg)
            print_on(im,(440+i*124+n*391,862+y*102),'key'+theme+s)
    for x,y,w,h,key,mod,col in keyboard():
        if key.strip():
            dark=mod and not key.startswith('F')
            size=[22,19,14,12,11,10][min(5,len(key)-1)]
            im=Image.new('RGB',(58,45),'#ae9e81' if dark else '#d8c39d')
            d=ImageDraw.Draw(im)
            if key=='ESC':
                d.rectangle((0,0,57,44),fill='#835741')
                txt(d,(29,22),key,16,sans,'#f0d9ac')
            elif len(key)==1 and key.isalnum() and x<15.35:
                txt(d,(17,17),key,size,mono,'#42372e')
            else:
                txt(d,(29,21),key,size,sans,'#42372e')
            print_on(im,(14+col*66,1402+int(y)*55),'kbd%d_%d'%(int(y),col),.44)
    print_on(Image.new('RGB',(38,38),'#ccba96'),(1443,1610),'blank_cap')
    slab('terminal_badge',1520,1724,235,54,'NORTH COAST  /  82','#40392e','#c5af7f',21,sans,True)
    slab('city_badge',1520,1794,206,64,'COUNTY     0186','#b3a07a','#332c20',19,mono,True)
    im=Image.new('RGB',(477,119),'#ebdcb3')
    d=ImageDraw.Draw(im)
    for i in range(61):
        x=17+i*7.3
        d.line((x,14,x,58 if i%10==0 else 39 if i%2==0 else 26),fill='#ab3526' if i>45 else '#292821',width=2)
    for i in range(7):
        txt(d,(19+i*73,85),str(i*2),23,mono,'#4a4039')
    print_on(im,(1226,890),'meter')

def fonts():
    chars=Image.new('L',(16*24,8*36))
    d=ImageDraw.Draw(chars)
    for i in range(32,128):
        txt(d,(i%16*24+12,i//16*36+16),chr(i),32,mono,255)
    chars.save(OUT/'phosphor.png')

def wood():
    h,w=1024,2048
    a=(h,w)
    y,x=np.mgrid[0:h,0:w]
    u=normal_noise(a,(12,102))
    n1=normal_noise(a,(.3,26))
    n2=normal_noise(a,(1,77))
    n3=normal_noise(a,(4,136))
    n4=normal_noise(a,(20,136))
    v=y+.57*u+1.5*np.sin(.009*x+.009*y)+2.3*np.sin(.005*x+.045*y)+.5*np.sin(.002*x+.16*y)
    for cx,cy in [(180,331),(411,978),(1860,605),(1311,301),(949,120)]:
        v+=18*np.tanh((y-cy)*.042)*np.exp(-((x-cx)/143)**2-((y-cy)/46)**2)
    v=((v+h)%h).astype('i')
    grime=normal_noise(a,0)*3+normal_noise(a,1)*2+normal_noise(a,34)*4
    light=grime+2*np.sin(.2*y+u)
    grain=5*n1+4*n2+6*n3+3*n4
    light+=grain[v,x]
    tint=np.stack([light*1.13+123,light*.85+78,light*.61+48],axis=-1)
    for cx,cy,r in [(1459,845,44),(1464,849,46),(1864,856,43),(1827,826,47),(502,548,35),(228,811,42)]:
        f=np.sqrt((x-cx)**2/1.66+(y-cy)**2)
        edge=np.exp(-((f-r)/2.0)**2)
        tint-=(edge*np.maximum(2,23+grime*4)+3*(f<r))[:,:,None]
    for cx,cy,r in [(742,939,5),(717,966,3),(1559,913,6),(245,897,4),(892,953,4),(930,991,4)]:
        f=np.sqrt((x-cx)**2*1.4+(y-cy)**2)+grime*.07
        tint-=(np.exp(-(f/r)**2)*87+np.exp(-(f/r*.55)**2)*31)[:,:,None]
    wear=np.exp(-np.minimum(np.minimum(x,w-x),np.minimum(y,h-y))/8)*(grime*2+15)
    # A fresh deposit under Kit's cup. The cup and its soft contact shadow
    # can move, leaving these broken rings behind on the laminate.
    sx=(x/w-.5)*2.633-1.13
    sz=(y/h-.5)*1.034-.208
    angle=np.arctan2(sz,sx)
    distance=np.hypot(sx,sz)
    ring=distance-.041-.00052*np.cos(angle*5.)-.000058*grime
    trail=np.exp(-(ring/.00215)**2)+.42*np.exp(-((ring-.0037)/.0014)**2)
    wet=.45+.44*np.cos(angle*3.1)+.22*np.sin(angle*7.)+.06*grime
    tint-=(trail*np.clip(wet,.18,1.)*51.+(distance<.042)*8.)[:,:,None]*[.98,.91,.73]
    for dx,dz,r in [(.031,.039,.004),(.039,.037,.0019),(.047,.052,.0031),(-.036,.013,.008)]:
        spot=np.hypot(sx-dx,sz-dz)+.000036*grime
        tint-=(np.exp(-(spot/r)**4)*32.+np.exp(-((spot-r)/.0012)**2)*26.)[:,:,None]*[.88,.89,.86]
    # Short, soft contact shadows stay grounded when mains are lost.
    contact=Image.new('L',(w,h),0)
    shade=ImageDraw.Draw(contact)
    for cx,cz,dx,dz,a in [(-.484,.271,.222,.249,.244),(.484,.271,.222,.249,-.244),
                         (-.806,.233,.219,.294,.154),(.831,.266,.214,.282,-.169),
                         (-.50,-.142,.272,.226,.128),(.724,-.203,.382,.286,-.188),
                         (0,-.225,.459,.412,0),(0,.262,.641,.405,0),
                         (-.816,-.103,.25,.09,.201),(-1.101,.188,.194,.259,-.117)]:
        corners=[]
        for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            xw=cx+.5*i*dx*math.cos(a)+.5*j*dz*math.sin(a)
            zw=cz-.5*i*dx*math.sin(a)+.5*j*dz*math.cos(a)
            corners.append(((xw/2.633+.5)*w,(zw/1.034+.5)*h))
        shade.polygon(corners,fill=255)
    for xw,zw,r in [(-1.146,-.285,.119),(1.121,-.228,.110),(-1.174,-.044,.04)]:
        cx=(xw/2.633+.5)*w
        cy=(zw/1.034+.5)*h
        rx=r/2.633*w
        ry=r/1.034*h
        shade.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),fill=255)
    close=np.asarray(contact.filter(ImageFilter.GaussianBlur(6.5)))/255.
    far=np.asarray(contact.filter(ImageFilter.GaussianBlur(32)))/255.
    im=rgb((tint+wear[:,:,None])*(1.-.27*close-.23*far)[:,:,None])
    d=ImageDraw.Draw(im,'RGBA')
    for j in range(2400):
        px=rand.randrange(w)
        py=rand.randrange(h)
        d.line((px,py,px+rand.randint(2,55),py+rand.randint(-4,5)),fill=rand.choice([(183,126,76,48),(40,31,17,36)]))
    for j in range(200):
        px=rand.randrange(w)
        py=rand.randrange(h)
        d.line((px,py,px+rand.randint(-69,83),py+rand.randint(-34,64)),fill=rand.choice([(251,200,146,24),(57,38,31,43)]))
    im.save(OUT/'walnut.jpg',quality=93)

def make(save=False):
    make_directory()
    make_notes()
    make_tape()
    make_blanks()
    make_glue()
    make_keys()
    if save:
        fonts()
        wood()
        # Last of all, so that no older print gets other fibers.
        make_town()
        atlas.save(OUT/'printshop.png')

if __name__=='__main__':
    make(True)
