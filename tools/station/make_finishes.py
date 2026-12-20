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
save('linoleum',rgb((124,116,95),noise(1)*6+noise(2,10)*6+noise(8)*4+(noise(.5)>2)*18))

def font(px,kind='Sans-Bold'):
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+kind+'.ttf',px)

def sign(name, size, text, fg, bg, px):
    im=Image.new('RGB',size,bg)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((6,6,*[a-7 for a in size]), 7,outline=fg,width=3)
    d.text((size[0]/2,size[1]/2),text,font=font(px,'SansCondensed-Bold'),anchor='mm',fill=fg)
    save(name,im)

sign('exit',(384,144),'E X I T','#ff4131','#2d1410',104)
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
