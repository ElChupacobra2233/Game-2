"""Draw the dispatcher's quick pencil script from original centre-line strokes.

The stroke sheet uses a ten-unit cap height. Numbers go from top to bottom.
Rising marks are lighter, narrow downstrokes darker. Nobody writes a letter
twice the same, so each has five forms, and typeface.py lets them take turns.
The finished font is baked into the game so typed dispatch notes can use the
same handwriting.
"""
from pathlib import Path
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

import typeface

TARGET=Path(__file__).resolve().parents[2]/"game"/"desk"/"DeskPencil.ttf"
# Points are written as xy pairs. A..E means 10..14. Multiple pen lifts
# use whitespace.
STROKES={
    'A':'0A233040546A 153564',
    'B':'1A10 01305162533415 255566594A1A09',
    'C':'615030120317192A4958',
    'D':'100A 012050718385786A2909',
    'E':'70501105090A3979 153564',
    'F':'1A1110 01206080 052554',
    'G':'615030120317192A495868 25646A',
    'H':'10140A 808469 053474',
    'I':'012050 30251A 0A2959',
    'J':'3070 605639190906',
    'K':'100A 70533415 2457798A',
    'L':'20090A395969',
    'M':'0A11 112547 4781 819A',
    'N':'0A11 1135697A 7A8380',
    'O':'514020110317192A597884716040',
    'P':'100A 0130516254451505',
    'Q':'514020110317192A597884716040 46587A8B',
    'R':'100A 0130516254451505 2558697A',
    'S':'6150210213345667493A1908',
    'T':'01206080 40431A',
    'U':'1005081A49597680 80767A',
    'V':'1013273A 3A566480',
    'W':'101529 293643 437A 7A9691',
    'X':'1024386A 7045360A',
    'Y':'102435 355670 35361A',
    'Z':'01205080 7054270A 0A395979 253564',
    'a':'635323051719395964 62575A6A',
    'b':'20150A 06345466684A1A09',
    'c':'534223050819395969',
    'd':'53422506081A395964 7065585A69',
    'e':'17375554332415071A395969',
    'f':'61311324191C0E 05244454',
    'g':'53422305081A395963 62595C3E1D0C',
    'h':'20060A 08344553767A89',
    'i':'13171A29 20',
    'j':'231A1C0D 30',
    'k':'20080A 535416 26586A',
    'l':'202213071A39',
    'm':'13060A 073445474A 465473848699A9',
    'n':'131609 08345566697A89',
    'o':'534223050719395968655443',
    'p':'150B0E 163454667758391909',
    'q':'53422305071829395763 62595D6D7B',
    'r':'14170A 1734445464',
    's':'5342231415374859492A09',
    't':'30241318192A4958 05244454',
    'u':'1306081A39585763 63585A78',
    'v':'13172A 2A455463',
    'w':'130719294635 35585A798793',
    'x':'1325465A 5354250A',
    'y':'031829495863 635B4D2D0C',
    'z':'03234363 6354260A 0A2A5969',
    '0':'514021120317192A49597773615040',
    '1':'032030361A',
    '2':'021130516264564728190A 0A3A5969',
    '3':'01103052634425 245467573A1909',
    '4':'4006 06265584 6265685A',
    '5':'71501104 04244466684A291A09',
    '6':'6040120306192A4959676544240616',
    '7':'01205070 7064472A 243564',
    '8':'453323111030516254452507182A496968564433',
    '9':'6351301113042546656450 616457290A',
    '.':'1A',
    ',':'291A0C',
    ';':'14 191A0C',
    ':':'14 19',
    '-':'062654',
    '_':'0B3A6A',
    '+':'062554 3219',
    '=':'04234464 07274766',
    '(':'401304160A2C',
    ')':'002143271A0C',
    '[':'3020100B2B',
    ']':'0031201B0B',
    '{':'4121160507191B3C',
    '}':'0021343537382B0C',
    "'":'2012',
    '"':'2012 5042',
    '!':'3016 19',
    '?':'0120405162442536 19',
    '/':'70270B',
    '|':'200C',
    '<':'61523306174A',
    '>':'0112336446180A',
    '*':'2005 011444 422303',
    '&':'9577694A19080624334220011237597A9A',
    '%':'72170A 20100213332220 6848596A78665455',
    '@':'87473327193945544447586886736130321407092B5C7B',
    '#':'300A 804A 04245494 07376787',
    '$':'7251211323556748290908 50530B',
    '^':'04214063',
    '~':'061443657583',
    '\\':'00274B',
    '`':'0012',
    '•':'253526',
    '°':'10010223323110',
    '→':'053595 61739569',
    '←':'053595 31230539',
    '…':'1A 49 7A',
    '–':'063575',
    '—':'0655B5',
    '×':'13255769 6319',
    '÷':'062554 32 39',
    'ç':'534223050819395969 2A3C1D',
    'ß':'0A1110405243243546684919',
    'ñ':'131609 08345566697A89 11204150',
}
for letters in ['aáàâä','eéèêë','iíìîï','oóòôö','uúùûü']:
    base=STROKES[letters[0]]
    marks=('3150','1031','113051','11 50')
    if letters[0]=='i':
        base=base.split()[0]
        marks=('1130','0021','012041','01 30')
    for accent,mark in zip(letters[1:],marks):
        STROKES[accent]=base+' '+mark
ALIASES={0x2019:"'",0x2018:"'",0x201c:'"',0x201d:'"',0x00a0:' '}
SCALE=16
LEFT=43.
UNIT=68.
FORMS=5
# What gets all of them. The rest is written too seldom to notice.
OFTEN=''.join(map(chr,range(32,127)))
# Where the pencil stays down on its way to the next letter, in some of them.
JOINED='acdehiklmntu'
JOINS=(1,3,4)

def another(char,form):
    """The strokes of a letter as they come out this time."""
    parts=[[(int(part[i],16),int(part[i+1],16)) for i in range(0,len(part),2)] for part in STROKES.get(char,'').split()]
    if form==0: return parts
    dice=np.random.default_rng([ord(char),form])
    tall=1+dice.normal(0,.05)
    wide=1+dice.normal(0,.07)
    lean=dice.normal(0,.05)
    foot=dice.normal(0,.27)
    turn=dice.normal(0,.022)
    out=[]
    for part in parts:
        # The hand drifts within a stroke and lands a little beside the last one.
        drift=np.cumsum(dice.normal(0,.15,(len(part),2)),0)+dice.normal(0,.20,2)
        points=[]
        for (a,b),(x,y) in zip(part,drift):
            up=10.-b
            points.append((a*wide+lean*up+turn*up+x,10.-up*tall+foot-turn*a+y))
        if len(points)>1:
            # It lets go early or late.
            (a,b),(c,d)=points[-2:]
            late=dice.uniform(-.16,.20)
            points[-1]=(c+(c-a)*late,d+(d-b)*late*.6)
        out.append(points)
    return out

def trace(poly,channel):
    # Small width changes follow the direction of the pencil.
    draw=ImageDraw.Draw(channel)
    count=0
    for j in range(max(1,len(poly)-1)):
        first,second=poly[j],poly[min(len(poly)-1,j+1)]
        length=max(1.,math.dist(first,second))
        slope=(second[1]-first[1])/length
        steps=math.ceil(length*1.25)
        for i in range(steps):
            amount=i/steps
            x=first[0]+amount*(second[0]-first[0])
            y=first[1]+amount*(second[1]-first[1])
            pulse=.040*math.sin(.031*count+1.48)+.026*math.sin(.067*count)
            r=SCALE*(.405+.040*slope+pulse)
            if len(poly)==1:
                r=SCALE*.68
            draw.ellipse((x-r,y-r,x+r,y+r),fill=255)
            count+=1

def glyph(char,form=0):
    """How far the hand moves on, and the outlines."""
    dice=np.random.default_rng([ord(char),form,1])
    loose=dice.normal(0,11.) if form else 0.
    if char==' ': return 342+2.*loose,[]
    mask=Image.new('L',(SCALE*19,SCALE*20))
    width=0.
    parts=another(char,form)
    for part in parts:
        for a,b in part: width=max(width,a-.13*(10-b))
    if form in JOINS and char in JOINED:
        # The last stroke of an i or a t is its dot or its bar.
        stem=parts[0 if char in 'it' else -1]
        a,b=stem[-1]
        stem+=[(a+.75,b-.25),(width+1.45+dice.uniform(-.2,.5),b-1.5-dice.uniform(0,.9))]
    for part in parts:
        path=[((3.+a+.16*(10.-b))*SCALE,(3.+b)*SCALE) for a,b in part]
        if len(path)>2:
            rounding=.125 if char in "AEFHIKLMNTVWXYZkltvwxz147@$#&+<>![]/_" else .254
            for _ in range(2):
                smooth=[path[0]]
                for a,b in zip(path,path[1:]):
                    for beta in [rounding,1.-rounding]:
                        smooth.append(tuple(v*(1.-beta)+w*beta for v,w in zip(a,b)))
                path=smooth+[path[-1]]
        trace(path,mask)
    density=gaussian_filter(np.array(mask,dtype=float),SCALE*.19)
    lines=[]
    for path in typeface.outlines(density,112.):
        path=np.column_stack([LEFT+(path[:,0]/SCALE-3.)*UNIT,(13.-path[:,1]/SCALE)*UNIT])
        path=typeface.simplify(path,1.11)[:-1]
        if len(path)>2: lines.append(path[::-1])
    return max(211,int(LEFT+(width+1.73)*UNIT+loose)),lines

def build():
    glyphs=[(560,[])]
    mapping={}
    forms=[]
    for form in range(FORMS):
        forms.append([len(glyphs)+i for i in range(len(OFTEN))])
        glyphs+=[glyph(char,form) for char in OFTEN]
    for i,char in enumerate(OFTEN): mapping[ord(char)]=forms[0][i]
    for char in STROKES:
        if ord(char) in mapping: continue
        mapping[ord(char)]=len(glyphs)
        glyphs.append(glyph(char))
    for key,value in ALIASES.items(): mapping[key]=mapping[ord(value)]
    kinds=[(ord(char)*7+ord(char)//9)%3 for char in OFTEN]
    typeface.write(TARGET,glyphs,mapping,forms,kinds,family='Bellwether Pencil',version=1.1,ascent=782,descent=318,made=2962000020)

if __name__=='__main__':
    build()
