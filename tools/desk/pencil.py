"""Draw the dispatcher's quick pencil script from original centre-line strokes.

The stroke sheet uses a ten-unit cap height. Numbers go from top to bottom.
Rising marks are lighter, narrow downstrokes darker. The finished font is
baked into the game so typed dispatch notes can use the same handwriting.
"""
from pathlib import Path
import math

import contourpy
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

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
    '0':'514021120317192A49597773615040 1853',
    '1':'03122031361A 0A2959',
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
    ';':'24 291A0C',
    ':':'24 19',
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
            pulse=.066*math.sin(.031*count+1.48)+.045*math.sin(.067*count)
            r=SCALE*(.434+.055*slope+pulse)
            if len(poly)==1:
                r=SCALE*.68
            draw.ellipse((x-r,y-r,x+r,y+r),fill=255)
            count+=1

def simplify(points,tolerance=1.11):
    if len(points)<3:
        return points
    dx,dy=points[-1]-points[0]
    if dx==0 and dy==0:
        mid=len(points)//2
        return np.vstack([simplify(points[:mid+1],tolerance)[:-1],simplify(points[mid:],tolerance)])
    vectors=points-points[0]
    denominator=max(.00001,math.hypot(dx,dy))
    errors=np.abs((vectors[:,0]*dy-vectors[:,1]*dx)/denominator)
    n=errors.argmax()
    if errors[n]<tolerance:
        return points[[0,-1]]
    return np.vstack([simplify(points[:n+1],tolerance)[:-1],simplify(points[n:],tolerance)])

def glyph(char):
    pen=TTGlyphPen(None)
    if char==' ': return pen.glyph(),304
    mask=Image.new('L',(SCALE*19,SCALE*20))
    width=0.
    for part in STROKES[char].split():
        assert len(part)%2==0,char
        path=[]
        for i in range(0,len(part),2):
            a,b=int(part[i],16),int(part[i+1],16)
            width=max(width,a-.13*(10-b))
            x=3.+a+.16*(10.-b)
            y=3.+b
            path.append((x*SCALE,y*SCALE))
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
    outlines=contourpy.contour_generator(z=density).lines(112.)
    for path in outlines:
        path=np.column_stack([LEFT+(path[:,0]/SCALE-3.)*UNIT,(13.-path[:,1]/SCALE)*UNIT])
        path=simplify(path)
        if len(path)<4: continue
        pen.moveTo(tuple(np.rint(path[0]).astype(int)))
        for pt in path[1:-1]:
            pen.lineTo(tuple(np.rint(pt).astype(int)))
        pen.closePath()
    return pen.glyph(),max(211,int(LEFT+(width+1.73)*UNIT))

def build():
    chars=' '+''.join(STROKES)
    names={c:'u%04X'%ord(c) for c in chars}
    font=FontBuilder(1000,isTTF=True)
    font.setupGlyphOrder(['.notdef']+list(names.values()))
    mapping={ord(c):names[c] for c in chars}
    mapping.update({key:names[value] for key,value in ALIASES.items()})
    font.setupCharacterMap(mapping)
    glyphs={'.notdef':TTGlyphPen(None).glyph()}
    advances={'.notdef':(560,0)}
    for c,name in names.items():
        g,width=glyph(c)
        glyphs[name]=g
        advances[name]=(width,0)
    font.setupGlyf(glyphs)
    advances={name:(width,getattr(glyphs[name],'xMin',0)) for name,(width,_) in advances.items()}
    font.setupHorizontalMetrics(advances)
    font.setupHorizontalHeader(ascent=782,descent=-318)
    font.setupNameTable({'familyName':'Bellwether Pencil','styleName':'Regular',
        'uniqueFontIdentifier':'BellwetherPencil-Regular-1.0',
        'fullName':'Bellwether Pencil Regular','psName':'BellwetherPencil-Regular',
        'version':'Version 1.0'})
    font.setupOS2(sTypoAscender=782,sTypoDescender=-318,usWinAscent=782,usWinDescent=318)
    font.setupPost()
    font.setupMaxp()
    font.font.recalcTimestamp=False
    font.font['head'].created=font.font['head'].modified=2962000020
    font.save(str(TARGET))

if __name__=='__main__':
    build()
