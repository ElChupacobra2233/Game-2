"""Original Bellwether engineering drawings and utility-room finishes."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from scipy.ndimage import gaussian_filter
OUT=Path(__file__).resolve().parents[2]/'game/world/finishes'
rng=np.random.default_rng(19971116)
ivory='#f0e9cb'
base='#48605d'
gold='#d1a661'
ink='#17211e'
muted='#abbab0'
red='#9a3524'
lines=['DAM','SPUR','GRANGE','EAST','DESK','OLD']
sinks=['SHERIFF','FIRE','TOWER','MEDIC','TAPE','SHUNT']
cords=['#d7452a','#d79e31','#60ad74','#4f9fcb','#ddd2aa','#9a5377']

def font(px,variant='SansCondensed-Bold'):
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+variant+'.ttf',px)

def save(name,im,wear=1.):
    rgb=np.array(im,dtype=float)
    noise = rng.normal(size=rgb.shape[:2])
    grain=gaussian_filter(noise,1.2)
    scuff=gaussian_filter(rng.normal(size=noise.shape),(1.3,7))
    patina=gaussian_filter(rng.normal(size=noise.shape),7)
    rgb+=((noise*3.+grain*6.+scuff*18+patina*79)*wear)[:,:,None]
    Image.fromarray(np.clip(rgb,0,255).astype(np.uint8)).save(OUT/(name+'.png'),optimize=True)

def faceplate():
    im=Image.new('RGB',(2080,1200),base)
    d=ImageDraw.Draw(im)
    def text(x,y,string,size,color=ivory,f='SansCondensed-Bold',origin='mm'):
        d.text((x+1040,600-y),string,font=font(size,f),fill=color,anchor=origin)
    def box(x,y,w,h,color,edge=None,radius=0,weight=2):
        d.rounded_rectangle((1040+x-w*.5,600-y-h*.5,1040+x+w*.5,600-y+h*.5),radius,fill=color,outline=edge,width=weight)
    def circle(x,y,r,color,edge=None,weight=2):
        d.ellipse((1040+x-r,600-y-r,1040+x+r,600-y+r),fill=color,outline=edge,width=weight)
    box(0,0,2064,1184,None,ink,13,7)
    box(0,0,2044,1164,None,muted,11)
    box(0,487,1986,133,ink,'#8d9b8c',8)
    text(-950,491,'BELLWETHER',53,ivory,origin='lm')
    box(-522,486,3,76,gold)
    text(-474,490,'EMERGENCY TIE LINES',46,ivory,origin='lm')
    text(911,510,'STANDBY  DC',27,gold,origin='rm')
    text(911,465,'SWITCHBOARD   •   02',20,muted,'SansMono-Bold','rm')
    text(-911,368,'TEST',28)
    text(-765,368,'CUT',28)
    text(-479,368,'INCOMING',30)
    text(559,368,'DESTINATION',30)
    text(917,368,'FROM',25)
    box(0,-26,596,676,'#202b2b','#9b9e86',14,3)
    box(0,-26,572,652,None,'#555d52',12)
    for i in range(6):
        y=255-113*i
        box(-651,y,671,105,'#2c3e3a',ink,5)
        box(651,y,671,105,'#2c3e3a',ink,5)
        box(-526,y,245,81,ivory,ink,3)
        box(621,y,427,81,ivory,ink,3)
        box(-617,y,52,70,cords[i],ink,3)
        text(-617,y,str(i+1),34,ink)
        text(-579,y,lines[i],37,ink,origin='lm')
        text(442,y,'%02d'%(i+1),31,red)
        box(481,y,2,54,ink)
        text(498,y,sinks[i],37,ink,origin='lm')
        box(910,y,108,72,'#101916','#687063',3)
        for x in [-911,-765]:
            box(x,y,130,85,ink,'#5d6a5d',5)
        for x in [-354,354]:
            circle(x,y,44,'#18221f',gold,2)
        box(0,y,516,2,'#43534d')
        for x in [-253,253]:
            circle(x,y,6,'#6d7972')
    text(0,365,'SELECT LINE     ▸     ROUTE',26,gold)
    box(0,-465,1986,161,ink,'#8d9b8c',8)
    box(-161,-448,1569,87,'#0a1512','#89998d',4)
    text(-158,-518,'TEST to listen     /     CUT to disconnect     /     New routes replace existing connections',24,muted)
    box(827,-465,244,104,'#414943','#b6b8a2',4)
    text(827,-532,'RELEASE',16,gold)
    # Rubbed paint and rivet shadows.
    for _ in range(1230):
        x,y=rng.integers(2080),rng.integers(1200)
        if 46<x<2030 and 47<y<1150 and rng.random()>.08: continue
        d.line((x,y,x+rng.normal()*9,y+rng.normal()*3),fill='#6d6652' if rng.random()<.7 else '#44362b',width=1)
    save('tie_lines',im,.38)

def plate(name,title,w,h,fg,bg,px):
    im=Image.new('RGB',(w,h),bg)
    d=ImageDraw.Draw(im)
    d.rectangle((5,5,w-6,h-6),outline=fg,width=3)
    d.text((w//2,h//2),title,fill=fg,font=font(px),anchor='mm')
    save(name,im,.51)

def manual():
    im=Image.new('RGB',(720,926),'#34524c')
    d=ImageDraw.Draw(im)
    d.rectangle((24,24,696,902),outline=ivory,width=6)
    d.rectangle((36,36,684,890),outline=ivory,width=2)
    d.text((360,119),'BELLWETHER   /   1997',font=font(42),fill=ivory,anchor='mm')
    d.rectangle((55,198,664,426),fill=ivory)
    d.text((360,263),'FIELD',font=font(106),fill=ink,anchor='mm')
    d.text((360,365),'MANUAL',font=font(106),fill=ink,anchor='mm')
    for i,name in enumerate(['LINE PAIRS','FIELD RECORDS','EMERGENCY POWER']):
        y=514+i*88
        d.text((360,y),name,font=font(42),fill=ivory,anchor='mm')
    d.rectangle((108,778,612,842),fill='#cda54d')
    d.text((360,811),'DESK COPY   /   6 SHEETS',font=font(32),fill=ink,anchor='mm')
    save('manual',im,1.)

def wall():
    im=Image.new('RGB',(512,512),'#7e8679')
    d=ImageDraw.Draw(im)
    for row in range(8):
        for col in range(-1,4):
            x=128*col+64*(row%2)
            y=64*row
            c=rng.integers(-6,7)
            d.rectangle((x,y,x+127,y+63),fill='#666a5d')
            d.rectangle((x+1,y+1,x+126,y+62),fill='#a3a595')
            d.rectangle((x+3,y+3,x+126,y+62),fill=tuple(np.array((144,146,133))+c))
            for n in range(45):
                p=x+rng.integers(4,126),y+rng.integers(4,62)
                d.point(p,fill='#63665a')
    save('blockwall',im,1.48)
    im=Image.new('RGB',(512,512),'#414644')
    d=ImageDraw.Draw(im)
    for n in range(64):
        d.line((0,n*8,512,n*8),fill='#242724',width=3)
        d.line((0,n*8+2,512,n*8+2),fill='#686858',width=1)
    save('runner',im,1.)

faceplate()
manual()
wall()
plate('relay_room','LINE ROOM',630,132,ivory,ink,82)
plate('control','PATCH   /   TELEMETRY',876,126,ink,'#d2ab56',61)
plate('keep_clear','KEEP CLEAR',586,115,ivory,red,66)
plate('battery','EMERGENCY   DC',644,126,ivory,ink,55)
plate('test_key','TEST',344,158,ink,'#d7e6d5',100)
plate('cut_key','CUT',344,158,ivory,'#773929',100)
plate('exit_key','STEP BACK',520,178,ink,'#d3a04c',72)
