"""Print the remote radio chassis and supply instruments at 0.52 mm/pixel.

Run python tools/station/equipment.py with Pillow, Numpy, SciPy and DejaVu.
Original dials, serialized stencils, perforated grilles and wear. Opaque
maps store roughness in alpha. Runtime moving parts share the print axes.
"""
from pathlib import Path
from math import radians, cos, sin, pi
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

ROOT=Path(__file__).resolve().parents[2]
FINISHES=ROOT/'game/world/finishes'
FONT=Path('/usr/share/fonts/truetype/dejavu/')
PALE='#d4cfad'
INK='#272920'
FADE='#958f74'
RED='#a4371f'
DARK='#131612'
EARS=(48,976)
DIALS=(275,718)
PIVOT=819
RADIUS=189
FREQ=('162.4','155.7','154.3','150.9')


def font(size, style='SansCondensed-Bold'):
    path = ROOT/'tools/map/fonts/Caveat.ttf' if style=='pen' else FONT/f'DejaVu{style}.ttf'
    return ImageFont.truetype(str(path),size)


def text(d,x,y,msg,size=22,fill=PALE,style='SansCondensed-Bold',anchor='mm'):
    d.text((x,y),msg,font=font(size,style),fill=fill,anchor=anchor)


def circle(d,x,y,r,fill,edge=None,width=1):
    d.ellipse((x-r,y-r,x+r,y+r),fill,edge,width)


def weather(image,name,seed,paint=.52,scratches=842):
    """Punch chips through the oxide layers. Keep the printed scales legible."""
    base=np.array(image).astype('float32')
    h,w,_=base.shape
    rng=np.random.default_rng(seed)
    def texture(x,y):
        a=gaussian_filter(rng.standard_normal((h,w),dtype='float32'),(y,x))
        return a/max(a.std(),.0001)
    fleck=texture(.41,.41)
    rolled=texture(9.,.31)
    oil=texture(8.6,13.)
    damp=texture(24.,59.)
    scuff=Image.new('L',(w,h))
    d=ImageDraw.Draw(scuff)
    for _ in range(scratches):
        x,y=rng.uniform(0,w),rng.uniform(0,h)
        length=rng.exponential(7.)
        d.line((x,y,x+rng.normal(1.,length),y+rng.normal(.0,3.5)),int(rng.integers(21,224)))
    scrape=np.array(scuff).astype('float32')/255.
    rub=.83*scrape+.055*oil+.097*fleck
    pit=np.maximum(fleck+.52*oil+.61*damp-2.12,0.)
    grain=2.64*rolled+2.04*oil+3.41*fleck+4.5*damp-23.*pit
    tint=base+grain[...,None]
    for k,n in enumerate((131.,117.,91.)):
        tint[:,:,k]+=(n-tint[:,:,k])*np.clip(rub-.19,.0,.63)
    gloss=255.*paint-58.*rub+21.*pit-11.9*oil-6.4*damp-78.*scrape
    packed=np.dstack((np.clip(tint,4.,255.),np.clip(gloss,34.,222.))).astype('uint8')&252
    Image.fromarray(packed).save(FINISHES/(name+'.png'),compress_level=7)


def dial(d,x,caption,labels,warning):
    y=PIVOT
    # Brushed steel trims and impact-resistant perspex over an ivory card.
    for a,b,base in ((0,0,'#171c19'),(6,5,'#5d5a47'),(14,11,'#2b3029'),(22,22,'#c7bc97')):
        d.rounded_rectangle((x-179+a,y-233+b,x+179-a,y+57-b),11,base)
    d.rounded_rectangle((x-152,y-204,x+152,y+31),4,'#ded3ae')
    divisions=(len(labels)-1)*20
    for i in range(divisions+1):
        q=i/divisions
        t=radians(-48.+96.*q)
        X=lambda r:x+sin(t)*r
        Y=lambda r:y-cos(t)*r
        if i%5==0:
            width=3 if i%10==0 else 2
            length=17 if i%10==0 else 9
            d.line((X(RADIUS),Y(RADIUS),X(RADIUS-length),Y(RADIUS-length)),fill=RED if warning(q) else INK,width=width)
        d.line((X(RADIUS+3),Y(RADIUS+3),x+sin(t+.019)*(RADIUS+3),y-cos(t+.019)*(RADIUS+3)),fill=RED if warning(q) else INK,width=3)
    for j,label in enumerate(labels):
        t=radians(-48+96*j/(len(labels)-1))
        text(d,x+sin(t)*149,y-cos(t)*149,label,19,INK)
    text(d,x,y-82,caption,17,INK)
    text(d,x,y-48,'DC  •  +    −',13,'#696451','SansMono-Bold')
    circle(d,x,y,24,'#746c58')
    for sign in [-1,1]:
        circle(d,x+sign*131,y+8,5,'#6b6148')
        d.line((x+sign*131-4,y+11,x+sign*131+4,y+5),INK,2)


def radio():
    im=Image.new('RGB',(1024,2048),'#151610')
    d=ImageDraw.Draw(im)
    def blank(y0,y1,color,highlight):
        d.rounded_rectangle((48,y0,976,y1),5,color,outline='#131412',width=5)
        d.line((55,y0+5,970,y0+5),highlight,width=4)
        d.line((55,y1-6,970,y1-6),'#14150e',width=4)
        for x in [72,952]:
            d.line((x-15,y0+14,x-15,y1-17),fill='#161513',width=2)
            for y in (y0+34,y1-33):
                circle(d,x,y,15,'#282825')
                circle(d,x,y,11,'#797569','#45423c',2)
                d.line((x-6,y-3,x+6,y+3),INK,width=3)
    blank(3,451,'#474d48','#696c5e')
    # The local monitor. The station copy identifies which base is selected.
    text(d,130,48,'L O C A L    M O N I T O R',24,PALE,'SansCondensed-Bold','lm')
    text(d,895,48,'FI–70     VHF',21,PALE,'SansMono-Bold','rm')
    d.line((113,77,915,77),PALE,width=2)
    circle(d,245,235,132,'#141714')
    circle(d,245,235,125,'#30342d','#626557',3)
    for n in range(-16,17):
        for j in range(-16,17):
            dx,dy=7*n,7*j+(3 if n%2 else 0)
            if dx*dx+dy*dy<116**2:
                circle(d,245+dx,235+dy,2,'#080a0a')
    d.rounded_rectangle((406,115,687,256),9,DARK,'#716c59',4)
    d.rectangle((417,124,676,242),'#080e0d')
    text(d,556,282,'RECEIVE    •    MHz',16)
    for x,t in [(449,'RX'),(543,'LOG'),(642,'TEL')]:
        circle(d,x,346,20,DARK)
        text(d,x,394,t,18)
    for i in range(31):
        t=pi*(-.81+1.62*i/30.)
        a=104 if i%5 else 95
        d.line((826+a*sin(t),215-a*cos(t),826+114*sin(t),215-114*cos(t)),PALE,3)
    circle(d,826,215,89,'#141612')
    text(d,827,347,'MON.  LEVEL',18)
    text(d,834,399,'M U T E',15,FADE)
    blank(457,917,'#9b9d8d','#c1bba2')
    text(d,504,512,'ROAD   DEPARTMENT     /     F L O O D   W A T C H',27,INK)
    d.line((101,545,921,545),INK,width=3)
    dial(d,DIALS[0],'SUMP  ·  IN',['0','3','6','9','12','15','18'],lambda v:v>.75)
    dial(d,DIALS[1],'BATTERY  ·  V',['0','3','6','9','12','15'],lambda v:v<.67)
    blank(923,1213,'#535747','#777864')
    text(d,120,969,'S T A T I O N     S U P P L Y',22,PALE,'SansCondensed-Bold','lm')
    text(d,903,969,'BUS  02',20,PALE,'SansMono-Bold','rm')
    d.line((113,996,915,996),PALE,width=2)
    for x,txt in ((167,'RADIO'),(289,'TEL'),(411,'REC'),(533,'DC'),(732,'SEND'),(860,'RTN')):
        circle(d,x,1081,39,DARK)
        circle(d,x,1081,36,'#777763')
        circle(d,x,1081,27,'#201e18')
        text(d,x,1162,txt,20)
    d.line((635,1027,635,1182),PALE,width=2)
    blank(1219,2043,'#3a4540','#626a5b')
    for k in [0,1]:
        x=150+k*393
        for j in range(27):
            y=1303+j*16
            d.rounded_rectangle((x,y,x+324,y+10),4,'#1b201c')
            d.line((x+7,y+11,x+316,y+11),'#636356',width=2)
    d.rectangle((137,1804,537,1953),'#ceae67','#1b221c',5)
    d.rectangle((147,1816,526,1864),'#34201b')
    text(d,337,1841,'C A U T I O N',26,'#e8ca79')
    text(d,337,1893,'STANDBY   BATTERY',22,INK)
    text(d,337,1925,'KEEP   GRILLE   CLEAR',18,INK)
    d.rectangle((608,1806,881,1955),'#d3c6a5')
    text(d,743,1835,'SERVICE  /  B.S.D.',17,INK,'SansMono-Bold')
    d.line((622,1855,865,1855),'#625541',2)
    text(d,746,1905,'checked  11–6   M',34,'#292e51','pen')
    weather(im,'substation',8272,paint=.51,scratches=1540)


def channels():
    im=Image.new('RGB',(512,432),'#100d07')
    d=ImageDraw.Draw(im)
    parts={'0':'abcdef','1':'bc','2':'abged','3':'abgcd','4':'fgbc','5':'afgcd','6':'afgecd','7':'abc','8':'abcdefg','9':'abfgcd'}
    for row,channel in enumerate(FREQ):
        x=40
        y=108*row+15
        for ch in channel+'0':
            if ch=='.':
                circle(d,x-9,y+76,7,'#ffb356')
                x+=12
                continue
            start=[(5,0),(55,4),(55,43),(5,81),(0,43),(0,4),(5,40)]
            for code,(px,py) in zip('abcdefg',start):
                a,b=x+px,y+py
                d.line((a,b,a+(45 if code in 'adg' else 0),b+(0 if code in 'adg' else 32)),fill='#fbb05b' if code in parts[ch] else '#241a0f',width=7)
            x+=82
    im.save(FINISHES/'substation_vhf.png',compress_level=9)


def radiator():
    '''Porcelain enamel with an oxidized hem and old heating-season tide lines.'''
    height,width=576,1536
    im=Image.new('RGB',(width,height),'#bab195')
    d=ImageDraw.Draw(im)
    # Opposed hems, roll-formed slots and a dark seam at the lower edge.
    d.line((2,2,1534,2),'#ded1b6',4)
    d.line((0,565,1535,565),'#827563',4)
    d.line((1,571,1535,571),'#ddd3bd',3)
    for x in [38,1498]:
        d.line((x,4,x,573),'#736753',3)
        d.line((x+3,4,x+3,573),'#cec2ab',3)
    for x0,x1 in [(69,233),(260,747),(775,1262),(1290,1466)]:
        d.rounded_rectangle((x0-6,52,x1+6,258),10,'#8c7c61','#d7caae',5)
        d.rounded_rectangle((x0,56,x1,254),8,'#373533')
        for i in range(8):
            y=56+i*25
            d.rectangle((x0+2,y+8,x1-2,y+22),'#181b19')
            d.rectangle((x0+2,y+25,x1-2,y+25),'#8d806e')
    # Oxide blooms around the rivets and irregular condensation tracks.
    rng=np.random.default_rng(25933)
    rust=Image.new('L',im.size)
    marks=ImageDraw.Draw(rust)
    pivots=[(x,y) for y in (27,548) for x in (79,767,1455)]
    for x,y in pivots:
        circle(marks,x,y,15,131)
        for j in range(5):
            x0=x+rng.normal(0,5)
            marks.line((x0,y,x0+rng.normal(-2,4),y+rng.exponential(34)),int(rng.uniform(35,112)),int(rng.integers(2,5)))
    for j in range(432):
        x=rng.uniform(0,1534)
        y=rng.uniform(552,590) if j>184 else rng.uniform(249,263)
        if j>184:
            marks.line((x,y,x+rng.exponential(6.),y+rng.uniform(-2.,2.)),int(rng.uniform(86,224)),int(rng.integers(1,4)))
        else:
            marks.line((x,y,x+rng.normal(4.,3.),y+rng.exponential(42)),int(rng.uniform(17,83)),int(rng.integers(3,10)))
    stains=np.asarray(rust).astype('float32')/255.
    wide=gaussian_filter(stains,(24.,6.7))
    sharp=gaussian_filter(stains,(3.7,2.2))
    tint=np.clip(wide*.61+sharp*.33+stains*.08,0.,.83)
    dark=np.array([74.,40.,22.])
    col=np.asarray(im).astype('float32')
    im=Image.fromarray((col+(dark-col)*tint[...,None]).astype('uint8'))
    d=ImageDraw.Draw(im)
    for x,y in pivots:
        circle(d,x,y,8,'#433b30')
        circle(d,x,y,6,'#a49680')
        d.line((x-4,y+2,x+4,y-2),INK,2)
    # Cast-aluminium thermostat escutcheon and spun bakelite knob.
    x,y=1322,410
    for r,ink in [(103,'#655a4a'),(99,'#a4997d'),(93,'#d3c8ac')]:
        circle(d,x,y,r,ink)
    circle(d,x,y,45,'#28251c')
    for i in range(31):
        t=radians(-130.+260.*i/30.)
        def tick(r):
            return (x+r*sin(t),y-r*cos(t))
        d.line([tick(51),tick(64 if i%5==0 else 56)],RED if i>24 else INK,2)
        if i%5==0:
            text(d,*tick(78),str(55+i),15,INK)
    text(d,x,y+74,'° F',15,INK)
    # Manufacturer's riveted plate. Static across all cabinets by design.
    d.rounded_rectangle((81,365,331,466),5,'#716958','#95886c',3)
    d.rectangle((87,371,325,422),'#404b46')
    text(d,205,395,'NORTH  BASIN',24,'#d7cfb9','Serif-Bold')
    text(d,205,441,'CABINET HEAT   •   HC–41',13,'#eee2cd','SansMono-Bold')
    for px in [92,319]:
        circle(d,px,417,4,'#b9b29f','#1b201c')
    weather(im,'convector',345383,paint=.46,scratches=694)


def lamps():
    """Early T12 phosphor and the diffuse aluminium return above a lit bank."""
    rng=np.random.default_rng(1933)
    # Godot CylinderMesh assigns the upper half of the sheet to the shaft.
    # In the print's working orientation X follows the length of the tube.
    py,px=np.mgrid[:128,:1024].astype('float32')
    grain=rng.normal(0.,.012,size=px.shape).astype('float32')
    edge=np.minimum(px,1023.-px)
    ring=(np.exp(-((px-39.)/12.)**2)+.87*np.exp(-((px-966.)/20.)**2))
    cold=np.clip((edge-13.)/124.,0.,1.)
    white=.27+.66*(1.-np.exp(-edge/31.))-.132*ring+grain
    white*=.94-.049*np.cos(4.*pi*py/128.)
    phosphor=np.stack((white+(.065-.062*cold),white,white-.1+.108*cold),axis=2)
    tube=Image.fromarray(np.clip(phosphor*255.,0.,255.).astype('uint8'))
    d=ImageDraw.Draw(tube)
    text(d,126,95,'F40  CW   48″',11,'#574f41','SansMono-Bold')
    text(d,126,107,'AUG  93    E',8,'#6d6054','SansMono')
    sheet=Image.new('RGB',(128,2048),'#8b8370')
    sheet.paste(tube.transpose(Image.Transpose.TRANSPOSE),(0,0))
    sheet.save(FINISHES/'phosphor.png')
    # A cold socket in the fourth bay and an uneven, silvered return.
    py,px=np.mgrid[:512,:1152].astype('float32')
    age=rng.normal(0.,.011,size=px.shape).astype('float32')
    t=np.minimum(px,1151-px)
    edge=np.clip(t/85.,0.,1.)
    y=py/128.-.5
    light=.12+age
    for index,gain in enumerate((.74,.79,.685,.028)):
        light+=gain*np.exp(-((y-index)/.443)**2)*(.39+.61*edge)
    shadow=np.abs(np.mod(px,88.6)-44.3)
    light*=1.-.085*np.exp(-((shadow-44.)/7.)**2)
    light-=.11*np.exp(-((py-254.)/19.)**2)
    gas=np.stack((light+.019,light,.935*light-.008),axis=2)
    Image.fromarray(np.clip(gas*255.,3.,255.).astype('uint8')).save(FINISHES/'troffer.png')


if __name__=='__main__':
    radio()
    channels()
    radiator()
    lamps()
