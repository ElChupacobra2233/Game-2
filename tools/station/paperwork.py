"""Make a shared 4 × 4 print sheet for the archive and coffee counter.

Run from a checkout with the bundled Caveat font (see tools/map/fonts/OFL.txt),
NumPy, Pillow, SciPy and DejaVu. All days and props belong to the overnight shift.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw, ImageFont

HOME=Path(__file__).resolve().parents[2]
OUT=HOME/'game/world/finishes'
R=np.random.default_rng(151197)
SHEET=Image.new('RGB',(2048,2048))
SCARLET='#872d20'
INK='#343630'
PEN='#1d3349'

def face(px,kind='Sans-Bold'):
    if kind=='script':
        return ImageFont.truetype(str(HOME/'tools/map/fonts/Caveat.ttf'),px)
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+kind+'.ttf',px)

def heading(draw,position,text,px,fill=INK,kind='Sans-Bold',anchor='mm'):
    draw.text(position,text,font=face(px,kind),fill=fill,anchor=anchor)

def stain(image,amount):
    a=np.asarray(image).astype('float32')
    h,w,_=a.shape
    y,x=np.mgrid[:h,:w]
    edge=np.minimum.reduce([x,y,w-1-x,h-1-y]).astype('float32')
    def weather(sx,sy):
        f=gaussian_filter(R.standard_normal((h,w)),(sy,sx))
        return f/max(.0001,f.std())
    grain=weather(.36,.4)
    grainy=weather(.7,7.4)
    macro=weather(17.,13.)
    field=weather(2.3,4.8)
    damage=np.maximum(0.,1.-edge/37.+field*.24)
    side=np.exp(-np.abs(edge-8+field*2.)/4.)
    tone=grain*4.2+macro*5.7+grainy*2.8+field*2.
    a+=tone[...,None]*amount
    a-=(damage+side*.61)[...,None]*np.array([12.,17.,21.])*amount
    worn=(damage+grain*.36>1.17)
    a[worn]*=R.uniform(.72,.9,size=(np.count_nonzero(worn),1))
    return Image.fromarray(np.clip(a,0,255).astype('uint8'))

def place(index,image,amount=1.):
    # Match the physical proportions in fixtures.gd so the distant mip
    # does not average the narrow print across the entire cabinet label.
    aspect=[1,1,1,2,.25,.25,.25,.25,1,1,1,1,4,2,.5,1][index]
    w,h=int(496*min(1.,aspect)),int(496*min(1.,1./aspect))
    surface=stain(image,amount).resize((w,h),Image.Resampling.LANCZOS)
    panel=Image.fromarray(np.pad(np.asarray(surface),((256-h//2,)*2,(256-w//2,)*2,(0,0)),mode='edge'))
    SHEET.paste(panel,(512*(index%4),512*(index//4)))

def barcode(draw,x,y,width,height):
    k=x
    while k<x+width-3:
        w=int(R.choice([1,1,2,3,4,6]))
        draw.rectangle((k,y,k+w,y+height),fill=INK)
        k+=w+int(R.integers(1,5))

def bracket(draw,w,h):
    draw.rectangle((9,8,w-10,h-11),outline=INK,width=3)
    for x in [22,w-34]:
        for y in [21,h-37]:
            draw.ellipse((x,y,x+11,y+11),fill='#725d37')
            draw.ellipse((x+2,y+2,x+9,y+9),fill='#342719')

# The banker's carton has die-cut handles and two taped repairs.
for index,bg in enumerate(['#aa865b','#977651']):
    carton=Image.new('RGB',(812,632),bg)
    d=ImageDraw.Draw(carton)
    for x in [18,25,782,790]:
        d.line((x,0,x,632),fill='#69462d')
    for y in [600,608]:
        d.line((0,y,812,y),fill='#63422b')
    d.rounded_rectangle((276,108,536,183),radius=24,fill='#69442c')
    d.rounded_rectangle((285,117,528,171),radius=22,fill='#241a12')
    d.line((302,162,515,162),fill='#966745',width=5)
    d.rectangle((132,239,680,475),outline=INK,width=3)
    heading(d,(407,268),'B E L L W E T H E R    C O U N T Y',23)
    for y in [290,353,429]:
        d.line((135,y,675,y),fill=INK,width=2)
    heading(d,(152,314),'UNIT',20,anchor='lm')
    heading(d,(148,444),'OPENED BY',20,anchor='lm')
    heading(d,(650,444),'P.O.     02',20,anchor='rm')
    d.rectangle((575,516,742,581),fill='#bb9f72')
    barcode(d,589,523,137,31)
    heading(d,(653,570),'B–64    /    08' if not index else 'BT–99    /    02',15)
    heading(d,(188,551),'▲    KEEP  DRY    ▲',23,INK)
    for i in range(28):
        x,y=R.integers(32,775),R.integers(18,570)
        d.line((x,y,x+R.uniform(-16,24),y+R.uniform(4,47)),fill=R.choice(['#a47854','#705131','#b69978']))
    if index:
        heading(d,(414,204),'EXCHANGE   •   HOLD',27,SCARLET,'SansMono-Bold')
        d.rectangle((218,178,596,230),outline=SCARLET,width=4)
    place(index,carton,1.35)

side=Image.new('RGB',(832,586),'#9e794f')
d=ImageDraw.Draw(side)
for x in [23,33,774,789]:
    d.line((x,0,x,586),fill='#68452c',width=2)
for y in [538,547]:
    d.line((0,y,832,y),fill='#65442e',width=3)
d.rectangle((293,0,384,586),fill='#b69c6e')
for x in range(310,380,18):
    d.line((x,0,x+1,586),fill='#c1a578',width=3)
heading(d,(592,333),'COUNTY',48,'#624529')
heading(d,(590,387),'RECORDS',48,'#624529')
heading(d,(604,444),'KEEP   LEVEL',20,'#624529')
d.line((444,292,746,292),fill='#654429',width=5)
d.line((444,416,746,416),fill='#654429',width=5)
d.rectangle((66,148,230,227),fill='#c4af83')
barcode(d,74,156,141,46)
heading(d,(145,217),'67   •   A  1 6',16)
place(2,side,1.44)

stamp=Image.new('RGB',(614,248),'#d4c69a')
d=ImageDraw.Draw(stamp)
d.rounded_rectangle((8,8,605,240),16,outline=SCARLET,width=9)
heading(d,(310,81),'H O L D',90,SCARLET)
heading(d,(311,180),'1965   •   B – 64',38,INK,'SansMono-Bold')
place(3,stamp,1.38)

for i,shade in enumerate(['#45453c','#6f352f','#293d42']):
    spine=Image.new('RGB',(185,912),shade)
    d=ImageDraw.Draw(spine)
    for x in [6,16,172,178]:
        d.line((x,0,x,912),fill='#181d19',width=2)
    for y in [12,21,524,829,861,885]:
        d.line((4,y,183,y),fill='#181d19',width=3)
    d.rectangle((15,116,171,516),fill='#bab08f')
    d.rectangle((21,121,167,506),fill='#d9cb9d')
    heading(d,(91,163),['M–2','F / 3','Q–4'][i],40)
    d.line((25,207,161,207),fill=SCARLET,width=4)
    d.ellipse((26,624,159,761),fill='#231e19')
    d.ellipse((32,630,153,755),fill='#898066')
    d.ellipse((45,641,138,744),fill='#1b1c19')
    heading(d,(92,787),['II • 94','V • 96','III • 97'][i],23,'#c1b89b')
    place(4+i,spine,1.)
page_edge=Image.new('RGB',(335,822),'#c8c3a8')
d=ImageDraw.Draw(page_edge)
for i in range(170):
    x=R.integers(0,333)
    d.line((x,8,x+R.integers(-3,2),814),fill=R.choice(['#a49983','#eaebcf','#c5b18b','#d0d0ae']))
place(7,page_edge,.72)

for i,shade in enumerate(['#dbd4ae','#dcad97']):
    form=Image.new('RGB',(595,818),shade)
    d=ImageDraw.Draw(form)
    heading(d,(38,52),'BELLWETHER    /    COUNTY SERVICES',25,anchor='lm')
    heading(d,(38,95),['INCOMING   •   RECORD OF CALL','WEEKLY   •   OVERTIME'][i],23,PEN,'SansMono-Bold','lm')
    d.rectangle((36,127,564,730),outline=INK,width=2)
    for y in range(171,722,43):
        d.line((36,y,564,y),fill='#796e5e')
    for x in [124,387,453]:
        d.line((x,127,x,730),fill=INK,width=2)
    heading(d,(76,148),'TIME',16)
    heading(d,(255,148),'DESCRIPTION',16)
    heading(d,(421,148),'BY',16)
    heading(d,(507,148),'CODE',16)
    for j in range(6+i*4):
        heading(d,(76,194+j*43),'%02d.%02d'%(12+j,R.integers(0,58)),24,PEN,'script')
        heading(d,(138,191+j*43),['Base check','Clean recorder','Change over','Fuel stock','East reserve','Double watch'][j%6],27,PEN,'script','lm')
        heading(d,(419,192+j*43),'K.' if j%3 else 'G.',28,PEN,'script')
        heading(d,(518,192+j*43),'%03d'%R.integers(0,170),22,PEN,'script')
    d.rectangle((297,548,497,607),outline=SCARLET,width=3)
    heading(d,(396,576),['ON FILE','CARBON'][i],35,SCARLET)
    heading(d,(37,771),'BW–09     REV  91',17,INK,'SansMono','lm')
    for x in [158,299,437]:
        d.ellipse((x,6,x+15,21),fill='#927c60')
    place(i+8,form,.78)

poster=Image.new('RGB',(582,752),'#e0c998')
d=ImageDraw.Draw(poster)
d.rectangle((12,12,569,737),outline=SCARLET,width=9)
d.rectangle((25,25,553,723),outline=SCARLET,width=3)
heading(d,(290,71),'BELLWETHER     •     VOLUNTEERS',25,SCARLET)
heading(d,(290,133),'Baked at home',56,INK,'Serif-Bold')
heading(d,(290,237),'PIE SALE',102,SCARLET,'SansCondensed-Bold')
for i in [0.,1.]:
    x0=109+i*33
    d.ellipse((x0,342,x0+319,451),fill='#99502c')
    d.ellipse((x0,324,x0+319,421),fill='#c38d4f')
d.ellipse((143,312,460,408),fill='#b96e34',outline='#7a4324',width=6)
for i in range(4):
    d.arc((203+i*45,305,255+i*45,394),start=76,end=136,fill='#714725',width=8)
heading(d,(292,491),'FRIDAY  •  NOVEMBER 21',30)
heading(d,(294,547),'GRANGE  HALL',55,SCARLET)
heading(d,(292,618),'5pm   till   the   last   slice',44,INK,'script')
heading(d,(286,676),'BENEFITS   THE   FIRE   FUND',25)
place(10,poster,.85)

note=Image.new('RGB',(426,408),'#e5cd79')
d=ImageDraw.Draw(note)
for y in range(47,389,63):
    d.line((10,y,413,y),fill='#baaf8a',width=2)
for j,line in enumerate(['Last one out,','empty the pot.','The burner','sticks.','— Kit']):
    heading(d,(33+4*j,81+j*62),line,61,PEN,'script','lm')
place(11,note,.64)

label=Image.new('RGB',(718,182),'#8b3020')
d=ImageDraw.Draw(label)
d.rectangle((10,8,708,173),outline='#e0be94',width=4)
heading(d,(359,88),'EXCHANGE    •    1965',53,'#ead6ad','SansCondensed-Bold')
place(12,label,1.18)

register=Image.new('RGB',(812,370),'#d5c296')
d=ImageDraw.Draw(register)
for x in [14,784]:
    for y in range(10,365,37):
        d.ellipse((x,y,x+13,y+13),fill='#37261a')
heading(d,(49,50),'BELLWETHER     •     TELEPHONE   EXCHANGE',24,INK,'Serif-Bold','lm')
heading(d,(47,99),'RELIEF  REGISTER     /     BOARD  NO. 2',23,INK,'SansMono-Bold','lm')
d.line((46,132,760,132),fill=INK,width=4)
heading(d,(80,190),'1 6    N O V    1 9 6 5',25,PEN,'SansMono','lm')
d.rectangle((522,166,721,228),outline=SCARLET,width=5)
heading(d,(622,193),'FILE COPY',30,SCARLET)
for y in [245,297,349]:
    d.line((48,y,754,y),fill='#806542',width=2)
place(13,register,1.1)

invoice=Image.new('RGB',(332,682),'#e4dbc0')
d=ImageDraw.Draw(invoice)
heading(d,(166,45),'MILL   STORES',32)
heading(d,(166,86),'BELLWETHER    WA',23,INK,'SansMono-Bold')
for j,line in enumerate(['QUART  MILK    0.89','SUGAR          1.30','COFFEE         3.49','CUPS           1.10','                   ','TOTAL          6.78','CASH          10.00','CHANGE         3.22']):
    heading(d,(31,162+j*42),line,22,INK,'SansMono','lm')
d.line((30,119,302,119),fill='#37352c',width=3)
heading(d,(169,524),'THANK   YOU',26,INK,'SansMono-Bold')
barcode(d,64,568,202,51)
heading(d,(165,653),'11–14–97     18.08',22,INK,'SansMono')
place(14,invoice,.63)

scrap=Image.new('RGB',(360,265),'#c4d2b6')
d=ImageDraw.Draw(scrap)
heading(d,(173,65),'Only the',55,PEN,'script')
heading(d,(171,131),'top copy',57,PEN,'script')
heading(d,(175,198),'goes in back',52,PEN,'script')
d.line((79,169,264,169),fill=PEN,width=4)
place(15,scrap,.77)
SHEET.save(OUT/'paperwork.png',optimize=True)

# A dried ring on varnish is discontinuous and deepest at the outer edge.
y,x=np.mgrid[:384,:384]
dx,dy=x-188,y-205
radius=np.sqrt(dx**2+(dy*1.02)**2)
angle=np.arctan2(dy,dx)
warp=2.*np.sin(angle*6.)+.74*np.cos(angle*12.)
arc=radius-108+warp
field=gaussian_filter(R.normal(size=x.shape),5)
edge=np.exp(-np.abs(arc)*.29)
mark=28.*np.exp(-np.abs(arc+9.)*.043)+edge*184.
mark*=np.clip(.83+np.cos(angle*3.1)*.37+field*4.,.04,.99)
for n in range(37):
    cx,cy=R.uniform(51,287),R.uniform(22,348)
    if (cx-188)**2+(cy-205)**2<111**2: continue
    radius=R.uniform(1.2,9.4)
    mark+=np.exp(-((x-cx)**2+(y-cy)**2)/radius**2)*R.uniform(53.,204.)
rgba=np.zeros((384,384,4))
rgba[:,:,:3]=[42,21,8]
rgba[:,:,3]=mark
Image.fromarray(np.clip(rgba,0,255).astype('uint8')).save(OUT/'coffee_ring.png',optimize=True)
