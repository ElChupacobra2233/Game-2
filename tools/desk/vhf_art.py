"""Field-service panel, engraved presets and a hinged frequency guide."""
import math
from PIL import Image,ImageDraw
from model import OUT
from printshop import txt, sans, mono, title
from dial_art import texture

GOLD='#efae49'
PALE='#e0ddc9'
PAPER='#ddd5b1'
TEAL='#18463f'
INK='#2b302b'
KEYS=['COUNTY','FIRE 2','WEATHER','AUX']
MHZ=['155.7','154.3','162.4','150.9']
REGIONS={}

def labels():
    # 4 px / mm, local XY origin on the body centreline at 161 mm.
    atlas=Image.new('RGB',(1536,1024),'#141b1b')
    def paste(key,im,x,y):
        w,h=im.size
        atlas.paste(im.resize((w+8,h+8)),(x-4,y-4))
        atlas.paste(im,(x,y))
        REGIONS[key]=(x/atlas.width,y/atlas.height,(x+w)/atlas.width,(y+h)/atlas.height)
    plate=Image.new('RGB',(1440,368),'#353d3b')
    d=ImageDraw.Draw(plate)
    def at(x,y):
        return (720+x*4,184-(y-161)*4)
    d.rectangle((4,3,1435,364),outline='#69716c',width=4)
    d.line((442,11,442,357),fill='#58615b',width=2)
    txt(d,at(77,192),'VHF',27,sans,PALE)
    txt(d,at(77,176),'MHz',27,sans,GOLD)
    d.rounded_rectangle((1060,18,1393,186),10,fill='#191f1d')
    for y in range(7):
        for x in range(18):
            l=1072+x*17+y%2*8; t=27+y*22
            d.ellipse((l,t+3,l+11,t+14),fill='#434943')
            d.ellipse((l,t,l+11,t+11),fill='#0d1110')
    paste('face',plate,16,12)
    for i in range(4):
        im=Image.new('RGB',(350,178),'#d7cfb6')
        d=ImageDraw.Draw(im)
        d.rounded_rectangle((7,6,342,171),12,outline='#7d7b6b',width=3)
        txt(d,(173,87),str(i+1),132,title,INK)
        for y in [61,87,113]:
            d.line((39,y,80,y),fill='#a19f8d',width=5)
            d.line((267,y,308,y),fill='#a19f8d',width=5)
        paste('preset'+str(i),im,16+i*374,401)
    im=Image.new('RGB',(500,119),'#242a28')
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((4,4,495,114),9,outline='#abac94',width=3)
    txt(d,(250,55),'BASE   02',63,mono,PALE)
    paste('badge',im,16,605)
    im=Image.new('RGB',(386,112),'#262d2a')
    d=ImageDraw.Draw(im)
    txt(d,(193,54),'DC   /   ON',55,mono,PALE)
    paste('power',im,545,605)
    im=Image.new('RGB',(867,182),'#252422')
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((6,6,860,175),14,outline='#89734f',width=4)
    txt(d,(41,88),'VOICE LOGGER',76,sans,'#bba77c','lm')
    d.line((647,28,647,153),fill='#776852',width=4)
    txt(d,(752,90),'DC  6V',47,mono,'#bba77c')
    paste('recorder',im,16,770)
    im=Image.new('RGB',(404,404),'#20302e')
    d=ImageDraw.Draw(im)
    d.ellipse((5,5,399,399),outline='#a3a797',width=4)
    d.ellipse((69,69,335,335),outline='#8f917c',width=3)
    txt(d,(202,352),'TUNE',36,sans,PALE)
    for k in range(25):
        a=1.896-k*.158
        major=k%8==0
        def point(r):
            return (202-r*math.sin(a),202-r*math.cos(a))
        d.line((point(132),point(148 if major else 142)),fill=GOLD if major else '#949d85',width=8 if major else 3)
        if major:
            txt(d,point(169),str(k//8+1),46,sans,'#ffe3a8')
    paste('ring',im,1012,602)
    texture(atlas,3103,4.,3.,[]).save(OUT/'vhf_plate.png')

def guide(mode):
    im=Image.new('RGB',(1224,488),PAPER)
    d=ImageDraw.Draw(im)
    d.rectangle((5,5,1218,482),outline=INK,width=4)
    d.rectangle((10,10,1213,106),fill=TEAL)
    txt(d,(49,55),'BELLWETHER',51,sans,'#f4e8c5','lm')
    txt(d,(1177,56),'CHANNEL  GUIDE',48,sans,'#f4e8c5','rm')
    for j,(name,mhz) in enumerate(zip(KEYS,MHZ)):
        cx=162+j*300
        if j:
            d.line((cx-150,113,cx-150,354),fill='#968e76',width=4)
        txt(d,(cx,180),name,51 if j==2 else 54,sans,INK)
        txt(d,(cx,283),mhz,83,title,TEAL)
    d.rectangle((10,358,1213,478),fill='#534739')
    if mode=="pad":
        txt(d,(611,414),'LB   PREVIOUS       /       RB   NEXT',52,sans,'#fff3d3')
    elif mode=="keyboard":
        txt(d,(611,414),'1–4   SELECT       Q / E   or   wheel   TUNE',50,sans,'#fff3d3')
    else:
        txt(d,(611,414),'DISPATCH     •     BASE  02     •     NOV  97',50,mono,'#efe3c6')
    texture(im,775,3.9,3.8,[(53,243,65,296,12),(1191,240,62,287,19),(611,13,651,25,19)]).save(OUT/('vhf_'+mode+'.png'))

def make():
    labels()
    for mode in ('pad','keyboard','closed'):
        guide(mode)

if __name__=='__main__':
    make()
