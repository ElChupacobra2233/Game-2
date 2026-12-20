"""Generate original period finishes and decals. Needs Pillow, SciPy, NumPy, DejaVu."""
from pathlib import Path
from math import sin, cos, pi
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from scipy.ndimage import gaussian_filter, zoom

OUT = Path(__file__).resolve().parents[2] / "game/world/finishes"
rng = np.random.default_rng(971121)
N = 512
Y, X = np.mgrid[:N,:N] / N

def save(name, pixels):
    if isinstance(pixels,np.ndarray):
        pixels = Image.fromarray(np.clip(pixels,0,255).astype('uint8'))
    pixels.save(OUT / (name+'.png'),optimize=True)

def noise(sy=1,sx=None):
    d = gaussian_filter(rng.normal(size=X.shape), (sy,sy if sx is None else sx),mode='wrap')
    return d/max(.01,d.std())

def rgb(col, value):
    return np.array(col) + value[:,:,None]

wobble = noise(4)*.003+noise(14)*.01
plaster = noise(.5)*5+noise(2)*3+noise(21)*5+noise(40,3)*2
p = rgb((188,179,144),plaster)
for cx,cy,r in [(.33,.4,.15),(.75,.74,.07)]:
    d = ((X-cx)**2+(Y-cy)**2)**.5 + wobble*2.5-r
    p -= np.exp(-abs(d)[:,:,None]/.007)*(5,9,10)
    p -= (d<0)[:,:,None]*(4,9,13)
save('plaster',p)
acoustic = rgb((193,185,165),noise(.65)*8+noise(3)*3+noise(21)*4)
acoustic[noise(1.6,.67)>1.59]-=58
acoustic[noise(.3)>2.2]-=44
for cx,cy,r in [(.33,.4,.15),(.39,.43,.3),(.75,.74,.07),(.88,.15,.053)]:
    d = ((X-cx)**2+(Y-cy)**2)**.5 + wobble*2-r
    acoustic -= np.exp(-abs(d)[:,:,None]/.012)*(13,21,28)
    acoustic -= (d<0)[:,:,None]*(8,15,24)
save('acoustic',acoustic)
grain = noise(33,.6)*7+noise(8,.3)*4+noise(3)*2+noise(23,8)*6+noise(0)*3
wood = rgb((116,76,50),grain)
for n in range(16):
    joint = (X-n/16)%1
    wood[joint<.002]-=38
    wood[(joint>=.002)&(joint<.004)]+=21
save('panel',wood)
save('oak',rgb((143,95,60),noise(.4,18)*8+noise(3,36)*7+noise(0)*3+noise(8,44)*4))
save('paint',rgb((213,213,207),noise(.2)*3+noise(5)*3+noise(12)*4+noise(27,2)*2))
save('cork',rgb((163,112,69),noise(1)*18+noise(4)*8+noise(.3)*13))
save('carpet',rgb((76,83,80),noise(.2)*15+noise(1)*8+noise(6)*4+noise(27)*5+noise(30,.46)*6+np.sin(2*pi*X*128)*4))
# Advance the original generator by the four floor layers. Keep the
# subsequent rig grain and file labels deterministic across the revision.
for _ in range(4):
    rng.normal(size=X.shape)

def font(px,kind='Sans-Bold'):
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+kind+'.ttf',px)

def sign(name, size, text, fg, bg, px):
    im=Image.new('RGB',size,bg)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((6,6,*[a-7 for a in size]), 7,outline=fg,width=3)
    d.text((size[0]/2,size[1]/2),text,font=font(px,'SansCondensed-Bold'),anchor='mm',fill=fg)
    save(name,im)

sign('store',(612,100),'COMMUNICATIONS   •   2','#202723','#d4caa9',44)
sign('door',(512,116),'PUSH TO EXIT','#e0ddd1','#3a4743',57)
sign('panel_card',(520,120),'LINE  01     /     UPS','#272723','#dece97',42)
sign('breaker',(340,98),'BREAKER','#f2e9c9','#7a2c16',59)
sign('file',(384,104),'INCIDENTS    ʼ97','#282924','#d5ccab',39)
sign('file_old',(384,104),'DEAD FILES','#371411','#c8b894',44)
sign('exit_notice',(512,120),'KEEP LOCKED','#efdbc8','#a02e24',62)
sign('map_title',(840,72),'BELLWETHER   •   ROUTE CONTROL','#ecead6','#244c47',40)
sign('district',(1024,136),'BELLWETHER    /    DISPATCH','#e4e2cf','#1b4146',61)

im=Image.new('RGB',(1024,1024),'#eee6ca')
d=ImageDraw.Draw(im)
ink='#29291e'
for i in range(60):
    a=2*pi*i/60
    rr=416 if i%5 else 373
    d.line((512+rr*sin(a),512-rr*cos(a),512+455*sin(a),512-455*cos(a)),ink,width=18 if i%5==0 else 8)
    if not i%5:
        d.text((512+314*sin(a),512-314*cos(a)),str(i//5 or 12),fill=ink,anchor='mm',font=font(112,'SansCondensed-Bold'))
d.text((512,362),'NORTHERN',fill=ink,font=font(32),anchor='mm')
d.text((512,669),'Q U A R T Z',fill=ink,font=font(21),anchor='mm')
save('dial',im)

def paper(name,title,strap,lines,style=0):
    im=Image.new('RGB',(600,782),['#dad3b9','#e6d6a0','#d7cdb1','#d1ddda'][style])
    d=ImageDraw.Draw(im)
    red=['#293f38','#a43124','#2c3334','#414966'][style]
    d.rectangle((24,26,576,111),fill=red)
    d.text((300,68),title,fill='#e8e3cc',font=font(35,'SansCondensed-Bold'),anchor='mm')
    d.text((300,149),strap,fill=red,font=font(24),anchor='mm')
    for i,line in enumerate(lines):
        y=205+i*56
        d.text((40,y),line,fill='#34382e',font=font(19,'SansMono'))
        d.line((34,y+36,566,y+36),'#807f72',1)
    d.text((44,713),'BELLWETHER   /   COUNTY SERVICES',fill=red,font=font(17))
    d.text((552,713),'REV. 8-97',fill=red,font=font(16),anchor='ra')
    save(name,im)

paper('storm_card','HIGH WATER','WATCH   /   CASCADES',[
    '01   Relay all evacuation notices.',
    '02   Use a landline when possible.',
    '03   Give landmarks, never guesses.',
    '04   Never walk into floodwater.',
    '05   Stay clear of downed lines.',
    '06   Keep all crossings clear.',
    '07   Check the road log before departure.',
    '08   Report all slide activity.',
],1)
paper('notice','NIGHT DETAIL','CONTROL ROOM',[
    'Roll call       1600   2000   0000   0400',
    'Coffee duty     Eve    Sol    Vic    Lou',
    'Petty cash      $3.00',
    'Keys            Keep spare in radio room',
    'Cleaning        Monday & Thursday',
    'Breaks          Check with supervisor',
    'Car pool        West lot only',
    'Parking         Do not block services',
],0)
paper('fax','PUBLIC WORKS','MAINTENANCE ORDER  #276',[
    'TO      ALL COUNTY EMPLOYEES',
    'FROM    FACILITIES',
    'RE      EMERGENCY BACKUP',
    'The line panel runs on battery in',
    'the event of a mains failure.',
    'Please do not test breakers during',
    'an active incident.',
    'Parts on order. Call Facilities.',
],3)

im=Image.new('RGB',(600,782),'#e2d8bf')
d=ImageDraw.Draw(im)
d.rectangle((0,0,600,172),'#7a3933')
d.text((34,42),'NOVEMBER',font=font(63,'Serif-Bold'),fill='#dfdfca')
d.text((38,118),'1997   •   CASCADE VALLEY SUPPLY',font=font(20),fill='#dfdfca')
for k,day in enumerate('SMTWTFS'):
    d.text((51+k*83,227),day,font=font(30),fill=ink,anchor='mm')
for k in range(30):
    x,y=50+(k+6)%7*83,299+(k+6)//7*82
    d.text((x,y),str(k+1),font=font(35,'Serif'),fill=ink,anchor='mm')
    if k<14: d.line((x-24,y+25,x+19,y-17),fill='#912d1d',width=5)
save('calendar',im)

im=Image.new('RGB',(256,256),'#d5cab2')
d=ImageDraw.Draw(im)
for y in range(0,256,12):
    for x in range(0,256,12):
        d.ellipse((x+1,y+1,x+8,y+8),fill='#241f16')
save('vent',im)

# Contact softening where dynamic shadows cannot resolve thin geometry.
for name,power in [('contact',2.2),('bar',12)]:
    a=np.maximum(0.,1-abs(2*X-1)**power)*np.maximum(0.,1-abs(2*Y-1)**2.5)
    rgba=np.zeros((N,N,4))
    rgba[:,:,:3]=(15,9,6)
    rgba[:,:,3]=a**2*181
    save(name,rgba)

# A wet work boot impression with missing lugs and patches of diluted mud.
im=Image.new('L',(256,512))
d=ImageDraw.Draw(im)
d.rounded_rectangle((14,10,242,330),100,fill=219)
d.rounded_rectangle((26,354,214,504),50,fill=184)
for i in range(11):
    y=15+44*i
    d.line((0,y,118,y+41,256,y-13),fill=0,width=11)
for x in [45,105,168]:
    d.line((x,0,x+20,512),fill=0,width=8)
rgba=np.zeros((512,256,4))
rgba[:,:,:3]=(12,16,18)
rgba[:,:,3]=np.asarray(im)*np.clip(noise(4)[:,:256]*.36+.8+noise(1)[:,:256]*.27,0,1)
save('track',rgba)

# Packed actor grain. Red is combed hair, green is skin and blue is wool.
grain=np.zeros((N,N,3))
grain[:,:,0]=127+31*noise(14,.44)+17*noise(7,.4)+13*noise(32,3)
grain[:,:,1]=127+21*noise(.74)+14*noise(5)+12*noise(17)+16*noise(30)
grain[:,:,2]=127+15*noise(.4)+21*noise(1.2)+18*np.cos(2*pi*X*118)+18*np.sin(2*pi*Y*128)+9*noise(13)
save('grain',grain)

# Typed label inserts share one sheet. File order and gaps are intentional.
inserts = [
    'VEHICLE LOGS','UNIT CHECKS','NIGHT    1997','OVERTIME',
    'RIVER STAGE','FIRE  REPORTS','INCIDENTS   ’97','ROSTER',
    '1959   –   1964','RETAIN  /  1965','DEAD  FILES','1966   –   1972',
    'FLOOD  CARBONS','ARCHIVE  09','RETURN  TO  KIT','WORK  ORDERS',
    'LINE  IN   ·   A','EXCHANGE  /  B','VALLEY  TOWER','LOCAL  RADIO',
    'COMMON FEED','PULL    /    OFF','110 V   AC','LOCK   ·   CHECK',
    'PAYROLL','JUNE  96','TRAVEL','OUTGOING',
    'A   B   C','COUNTRY  ROAST','OCT.    1997','WATER   LEVEL',
]
sheet=Image.new('RGB',(2048,1024),'#ddd4a9')
for i,line in enumerate(inserts):
    imm=Image.new('RGB',(512,128),['#dfdbb6','#c5bda1','#e2d5b8','#c5bb90'][i%4])
    d=ImageDraw.Draw(imm)
    ink='#722616' if i in (9,10,12,20,21,23,28) else '#252527'
    face=font(47,'SansMono-Bold') if i<12 else font(49,'SansCondensed-Bold')
    x,y=rng.integers(250,262),rng.integers(59,69)
    d.text((x,y),line,fill=ink,font=face,anchor='mm')
    if i in (9,10,12,13,20,21,22,28):
        d.rectangle((9,8,503,120),outline=ink,width=4)
    for n in range(43):
        u,v=rng.integers(512),rng.integers(128)
        d.ellipse((u,v,u+2,v+2),fill='#a9a084')
    sheet.paste(imm,((i%4)*512,(i//4)*128))
save('inserts',sheet)

# Chipped enamel with metal showing through around the lock and panic bar.
def enamel(name,base,height,features):
    width=512
    yy,xx=np.mgrid[:height,:width]
    border=np.minimum.reduce((yy,xx,height-1-yy,width-1-xx))
    def weather(a,b):
        n=gaussian_filter(rng.normal(size=(height,width)),(a,b))
        return n/max(.001,n.std())
    scuff=weather(.48,2.)
    stain=weather(14,4)
    pits=weather(.2,.2)
    macro=weather(18,27)
    chips=weather(2,1.5)+.33*pits
    surface=rgb(base,macro*3.8+scuff*2.1+stain*2.7+pits*3.)
    edge=border-stain*2.3
    surface*=1.-.39*np.exp(-np.abs(edge)[:,:,None]*.054)
    worn=(border<8+chips*3)&(chips>.93)
    surface[worn]=np.array((122,96,74))+scuff[worn][:,None]*10.
    dark=np.exp(-abs(edge-6)[:,:,None]*.34)
    surface=surface*(1.-dark*.14)
    for u,v,rx,ry in features:
        d=((xx-u)/rx)**2+((yy-v)/ry)**2
        surface*=1.-.24*np.exp(-d[:,:,None])
        corrosion=(d<1.5+stain*.21)&(chips>2.34)
        surface[corrosion]=np.array((119,85,57))+macro[corrosion][:,None]*13.
    im=Image.fromarray(np.clip(surface,0,255).astype('uint8'))
    d=ImageDraw.Draw(im)
    for i in range(165):
        u,v=float(rng.uniform(8,width-8)),float(rng.uniform(6,height-6))
        if i<120 and features:
            u1,v1,wx,wy=features[i%len(features)]
            u,v=u1+rng.normal()*wx,v1+rng.normal()*wy
        c=tuple(np.clip(base+rng.uniform(-29,28),0,255).astype(int))
        d.line((u,v,u+rng.normal()*11.,v+rng.normal()*6.),fill=c,width=1)
    save(name,im)

enamel('security',np.array([95.,117.,107.]),1093,
       [(59,478,72,52),(256,583,213,64),(257,300,31,28),(372,86,61,21)])
enamel('cabinet',np.array([123.,145.,136.]),294,[(255,182,142,49),(445,48,35,31),(252,98,140,32)])
enamel('archive',np.array([119.,111.,91.]),294,[(255,182,142,49),(445,48,35,31),(252,98,140,32)])
enamel('kick',np.array([84.,86.,82.]),155,[(306,111,109,51),(138,127,81,46)])
# Detailed service manufacturer plate and safety instructions.
im=Image.new('RGB',(384,512),'#cecab7')
d=ImageDraw.Draw(im)
d.rectangle((5,5,379,506),outline='#273230',width=6)
d.text((192,56),'H I G H',font=font(34),anchor='mm',fill='#252520')
d.text((192,124),'VOLTAGE',font=font(54),anchor='mm',fill='#892e17')
d.rectangle((18,177,366,230),fill='#222c2b')
d.text((192,202),'COMMON FEED',font=font(30),anchor='mm',fill='#e5e0c6')
for k,txt in enumerate(['01   DISPATCH','02   VALLEY TOWER','03   EXCHANGE','LOCAL RADIO  =  UPS']):
    d.text((37,266+k*49),txt,font=font(25,'SansMono-Bold'),fill='#252620')
save('supply',im)
im=Image.new('RGB',(400,512),'#e1dac0')
d=ImageDraw.Draw(im)
d.rectangle((13,8,387,505),outline='#32342d',width=5)
d.rectangle((26,21,374,131),fill='#973225')
d.text((200,70),'DRY   ABC',font=font(52),anchor='mm',fill='#e4e4cc')
for i,txt in enumerate(['PULL THE PIN','AIM AT BASE','SQUEEZE','SWEEP']):
    d.ellipse((41,168+i*78,101,228+i*78),fill='#352d25')
    d.text((71,198+i*78),str(i+1),font=font(30),anchor='mm',fill='#e9e8d5')
    d.text((122,198+i*78),txt,font=font(28,'SansCondensed-Bold'),anchor='lm',fill='#272c23')
save('abc',im)
# A growing leak over the west equipment rack.
a=np.sqrt(((X-.5)*1.13)**2+(Y-.5)**2)+noise(15)*.021+noise(2)*.004
rgba=np.zeros((512,512,4))
rgba[:,:,:3]=(58,28,8)
rgba[:,:,3]=146*np.exp(-a*7.)+94*np.exp(-abs(a-.27)*68.)+52*np.exp(-abs(a-.35)*147.)+(a<.27)*(41+noise(1.1)*15)
save('leak',rgba)
# A modest radius for additive light halos in the dusty air.
r=np.sqrt((X-.5)**2+(Y-.5)**2)*2
falloff=np.power(np.clip(1-r,0,1),3.6)
save('falloff',falloff*255.)

enamel('cabinet_b',np.array([119.,140.,132.]),294,[(228,173,96,41),(445,48,26,29),(283,103,144,38)])
enamel('cabinet_c',np.array([131.,150.,143.]),294,[(290,176,129,53),(445,48,39,38),(219,95,107,24)])

from vestibule import build as build_vestibule
build_vestibule(OUT)
