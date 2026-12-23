"""The pad on Kit's kitchen table, in the player's own hand.

The letters are the centre-line strokes of tools/desk/pencil.py, out of which
the font on the dispatch desk is made. Here every letter is drawn afresh, so no
two are alike, and the lead catches on the tooth of the paper.

    python tools/town/kit/pad.py            writes game/town/kit/pad_page.png, pad_relief.png, pad.json
    python tools/town/kit/pad.py --preview  pictures in build/town/kit/models/ too

Lengths are millimetres on the sheet, seen from above with its head at y 0.
"""
from pathlib import Path
import json
import math
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'tools'/'desk'))
import pencil

OUT=ROOT/'game'/'town'/'kit'
SHOW=ROOT/'build'/'town'/'kit'/'models'
SHEET=(210.,300.)
# The ruling. The hand writes on every second rule, as people do who write big.
FIRST,PITCH,RULES,MARGIN=46.,8.7,28,31.
STEP=2
GAP=6               # Rules left empty before what is still to come.
# One line is drawn from LEFT to the paper's right edge, and round its rule.
LEFT,ABOVE,BELOW=26.,12.4,5.6
FINE=7.5            # Pixels per millimetre,
OVER=3              # and how much finer it is drawn.
UNIT=.76            # A capital is ten units high.
LINES=[
    # text, still to come, starts at, slope, pressure
    ('Rail bell. Siren twice. Apples.',False,35.5,-.004,.93),
    ('Biscuit.',False,35.2,-.006,.95),
    ('HALF the white one.',False,37.4,-.009,1.0),
    ('The nine is a six.',False,38.0,-.010,1.02),
    ('The iron from the front door,',False,36.0,-.005,1.0),
    ('square end.',False,43.5,.003,.97),
    ('The exchange. Clear the six.',True,36.4,-.003,1.2),
    ('Home.',True,37.2,-.006,1.24),
    ('Down the hall.',True,36.0,.002,1.26),
    ('Turn the bolt and pull.',True,37.5,-.005,1.36),
]
EDGE=206.5          # Where the last line stops.

def noise(shape,size,dice):
    """Smooth, about -1 to 1, with the grain size in pixels."""
    small=tuple(max(4,int(math.ceil(n/size))+4) for n in shape)
    grain=dice.normal(0,1,small)
    y=np.linspace(1,small[0]-3,shape[0]); x=np.linspace(1,small[1]-3,shape[1])
    return map_coordinates(grain,np.meshgrid(y,x,indexing='ij'),order=3)*.7

def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)

# The hand. --------------------------------------------------------------------

def strokes(text,index):
    """Every pencil stroke of a line, in units, with its share of pressure."""
    dice=np.random.default_rng([1997,index])
    x,out=0.,[]
    for place,char in enumerate(text):
        if char==' ':
            x+=(6.1 if index==len(LINES)-1 else 4.7)+dice.normal(0,.35)
            continue
        form=1000+97*index+place
        parts=pencil.another(char,form)
        # An a whose stem comes out tall would be read as a d, one whose
        # foot hangs down as a q, and a short h as an n.
        while (char=='a' and (not 2.55<parts[-1][0][1]<3.5 or max(b for _,b in parts[-1])>10.2 or abs(parts[-1][0][0]-parts[0][0][0])>.4)) or (char=='h' and parts[0][0][1]>.25):
            form+=5000
            parts=pencil.another(char,form)
        width=max(a-.13*(10-b) for part in parts for a,b in part)
        follows=text[place+1] if place+1<len(text) else ' '
        if follows.isalpha() and char in pencil.JOINED and dice.random()<.55:
            stem=parts[0 if char in 'it' else -1]
            a,b=stem[-1]
            stem+=[(a+.75,b-.25),(width+1.45+dice.uniform(-.2,.5),b-1.5-dice.uniform(0,.9))]
        force=1+dice.normal(0,.07)
        for part in parts:
            path=[(x+.63+a+.16*(10-b),b-10.) for a,b in part]
            if len(path)>2:
                rounding=.125 if char in 'AEFHIKLMNTVWXYZkltvwxz147' else .254
                for _ in range(3):
                    smooth=[path[0]]
                    for a,b in zip(path,path[1:]):
                        for beta in (rounding,1-rounding):
                            smooth.append(tuple(v*(1-beta)+w*beta for v,w in zip(a,b)))
                    path=smooth+[path[-1]]
            out.append((np.array(path,float),force))
        x+=max(3.1,width+2.05+dice.normal(0,.17))
    return out,x

def write(index):
    """One line: how much lead lies where, and how deep the paper is pressed."""
    text,_,start,slope,press=LINES[index]
    dice=np.random.default_rng([65,index])
    s=FINE*OVER
    shape=(int(round((ABOVE+BELOW)*FINE))*OVER,int(round((SHEET[0]-LEFT)*FINE))*OVER)
    parts,wide=strokes(text,index)
    unit=UNIT*(1+dice.normal(0,.012))
    last=index==len(LINES)-1
    if last:
        # It is written larger, and runs out to the edge.
        unit=min(UNIT*1.26,(EDGE-start)/wide)
        start=max(start,EDGE-wide*unit)
    unit=min(unit,(203.-start)/wide)
    wave=[(dice.uniform(.02,.05),dice.uniform(0,6.3),dice.uniform(.10,.30)) for _ in range(3)]
    force=np.zeros(shape,np.float32)
    for path,strong in parts:
        path=path*unit
        x=path[:,0]
        path[:,1]+=slope*x+sum(size*np.sin(rate*x+phase) for rate,phase,size in wave)
        path[:,0]+=start-LEFT
        path[:,1]+=ABOVE-.5
        way=np.r_[0,np.cumsum(np.hypot(*np.diff(path,axis=0).T))] if len(path)>1 else np.zeros(1)
        long=way[-1]
        at=np.linspace(0,long,max(2,int(long/.045))) if long else np.zeros(5)
        px=np.interp(at,way,path[:,0]) if long else path[0,0]+np.linspace(0,.28,5)
        py=np.interp(at,way,path[:,1]) if long else path[0,1]+np.linspace(0,.22,5)
        # The tremor of a hand that has written all night.
        if len(at)>12:
            shake=gaussian_filter(dice.normal(0,1,(2,len(at))),(0,9))*.17
            px=px+shake[0]; py=py+shake[1]
        down=np.gradient(py)/np.maximum(1e-6,np.hypot(np.gradient(px),np.gradient(py)))
        p=press*strong*(.86+.17*down)
        p=p*(1+.5*gaussian_filter(dice.normal(0,1,len(at)),14,mode='nearest'))
        if long:
            p=p*(.80+.20*step(0,.7,at))*(.52+.48*step(0,1.3,long-at))
        else: p=np.maximum(p,1.)*1.1
        for cx,cy,q in zip(px,py,np.clip(p,.25,1.6)):
            r=.29+.14*q
            x0,x1=int((cx-2*r)*s),int((cx+2*r)*s)+2
            y0,y1=int((cy-2*r)*s),int((cy+2*r)*s)+2
            x0,y0=max(0,x0),max(0,y0); x1,y1=min(shape[1],x1),min(shape[0],y1)
            if x1<=x0 or y1<=y0: continue
            gy,gx=np.mgrid[y0:y1,x0:x1]
            far=((gx/s-cx)**2+(gy/s-cy)**2)/(r*r)
            dab=q*np.clip(1.25-far,0,1)
            np.maximum(force[y0:y1,x0:x1],dab,out=force[y0:y1,x0:x1])
    # Lead stays on the hills of the paper, and reaches the valleys if pressed.
    tooth=.62*noise(shape,.17*s,dice)+.38*noise(shape,.42*s,dice)
    lead=step(-.14,.46,force-.27-.31*tooth)*np.clip(.68+.34*force,0,1)
    lead*=force>.01
    # The side of the hand has gone over what was written early.
    age=1.-index/len(LINES)
    if not LINES[index][1]:
        drag=gaussian_filter(lead,(.35*s,1.6*s))
        lead=np.maximum(lead*(1-.10*age),0)+.13*(.5+age)*drag*(1-lead)*(.8+.3*noise(shape,1.1*s,dice))
    deep=gaussian_filter(force,.10*s)
    small=lambda a:a.reshape(shape[0]//OVER,OVER,shape[1]//OVER,OVER).mean((1,3))
    lead,deep=small(lead),small(deep)
    if last: print('last line ends at %.1f mm'%(LEFT+np.nonzero((lead>.3).any(0))[0].max()/FINE))
    ny,nx=np.gradient(-deep*(1.35 if LINES[index][1] else 1.))
    return np.clip(lead,0,1),nx,ny

def writing():
    """The whole page: lead, and the slope of the groove both ways."""
    page=np.zeros((int(SHEET[1]*FINE),int(SHEET[0]*FINE),3))
    rule=0
    for index in range(len(LINES)):
        if index and LINES[index][1] and not LINES[index-1][1]: rule+=GAP
        lead,nx,ny=write(index)
        y=int(round((FIRST+PITCH*rule-ABOVE)*FINE)); x=int(LEFT*FINE)
        spot=page[y:y+lead.shape[0],x:x+lead.shape[1]]
        spot[...,0]=np.maximum(spot[...,0],lead)
        spot[...,1]+=nx
        spot[...,2]+=ny
        rule+=STEP
    return page

# The sheet. -------------------------------------------------------------------

def grid(fine):
    h,w=int(SHEET[1]*fine),int(SHEET[0]*fine)
    y,x=np.mgrid[0:h,0:w]
    return (x+.5)/fine,(y+.5)/fine,(h,w)

def wear():
    """R grease of fingers, G when the tea gets there, B how the sheet lies."""
    dice=np.random.default_rng(1128)
    x,y,shape=grid(2.)
    grease=np.zeros(shape)
    for cx,cy,a,b,turn,much in [(196,287,8,11,.5,.9),(184,292,7,9,.3,.6),(17,282,8,11,-.5,.75),(203,150,7,12,.1,.55),
            (30,291,7,9,-.2,.5),(150,262,28,17,.2,.32),(176,214,24,19,.4,.24),(199,33,8,10,-.4,.5),(12,120,7,10,.2,.35)]:
        u=(x-cx)*math.cos(turn)+(y-cy)*math.sin(turn); v=(y-cy)*math.cos(turn)-(x-cx)*math.sin(turn)
        far=np.sqrt((u/a)**2+(v/b)**2)+.10*noise(shape,12,dice)
        ridges=.86+.14*np.sin(8.5*np.hypot(u*.9+3,v*.7)+1.3*noise(shape,9,dice)) if a<13 else 1.
        grease=np.maximum(grease,much*step(1.15,.55,far)*ridges)
    # It is poured at the right upper edge and creeps along the fibres.
    cx,cy=.85*SHEET[0],.25*SHEET[1]
    far=np.hypot((x-cx)/1.12,(y-cy-3)/1.)
    angle=np.arctan2(y-cy,x-cx)
    lobes=5.5*np.sin(angle*2+.7)+3.2*np.sin(angle*3-1.1)+1.9*np.sin(angle*5+2)
    reach=far+lobes*step(4,34,far)+4.6*noise(shape,26,dice)+1.7*noise(shape,8,dice)+.55*noise(shape,3,dice)
    runs=np.hypot((x-203)/.9,(y-60)/1.7)+3.*noise(shape,20,dice)+8      # Along the edge it was poured over.
    tea=np.clip(np.minimum(reach,runs)/60.,0.,1.)
    lie=.5+.13*noise(shape,70,dice)+.05*noise(shape,24,dice)
    # The corner that has been turned back, and the crease across it.
    fold=(x-SHEET[0])+(y-SHEET[1])*.82
    lie+=.10*np.exp(-((fold+21)/1.0)**2)
    out=np.dstack([grease,tea,lie])*255
    return np.clip(gaussian_filter(out,(.6,.6,0)),0,255).astype(np.uint8)

def paper(worn):
    dice=np.random.default_rng(28)
    x,y,shape=grid(5.)
    colour=np.ones(shape+(3,))*np.array([240.,226.,166.])
    cloud=noise(shape,150,dice)*2.6+noise(shape,34,dice)*1.3
    colour+=cloud[...,None]*np.array([.8,1.,1.5])
    # Fifteen years in a drawer: the edges have gone brown.
    edge=np.minimum.reduce([x,SHEET[0]-x,SHEET[1]-y])+2.*noise(shape,60,dice)
    colour-=(np.exp(-np.clip(edge,0,99)/7.)[...,None])*np.array([13.,19.,24.])
    big=np.asarray(Image.fromarray(worn).resize(shape[::-1],Image.BICUBIC),float)/255
    colour*=1-big[...,:1]*np.array([.07,.095,.15])
    # The crease has lost its size and taken dirt.
    fold=(x-SHEET[0])+(y-SHEET[1])*.82
    colour-=(np.exp(-((fold+21+.5*noise(shape,30,dice))/.28)**2)*(20+8*noise(shape,6,dice)))[...,None]*np.array([.9,1.,1.1])
    def rule(far,half,ink,much):
        nonlocal colour
        cover=np.clip((half-np.abs(far))*5+.5,0,1)*much
        colour=colour*(1-cover[...,None])+colour*np.array(ink)*cover[...,None]
    thin=.80+.16*noise(shape,9,dice)
    sag=.10*np.sin(x*.021+.4)
    for i in range(RULES+2):
        if FIRST+PITCH*i<SHEET[1]-2: rule(y-FIRST-PITCH*i-sag,.16,(.56,.72,.93),thin)
    for at in (MARGIN,MARGIN+1.6): rule(x-at-.12*np.sin(y*.013),.15,(.93,.55,.50),thin)
    # The gummed tape at the head, and the holes the sheet would tear along.
    under=np.exp(-np.clip(y-13.,0,99)/1.5)[...,None]
    colour*=1-.24*under
    holes=np.clip((.30-np.hypot(y-16.4,(x+.9)%1.8-.9))*5+.5,0,1)[...,None]
    colour*=1-.5*holes
    tape=np.array([92.,42.,34.])*(1+.06*noise(shape,3,dice)+.05*noise(shape,40,dice))[...,None]
    tape*=(.88+.20*np.exp(-((y-2.4)/1.6)**2))[...,None]
    rub=step(.95,1.7,noise(shape,5,dice)+1.3*np.exp(-y/1.3))[...,None]
    tape=tape*(1-.5*rub)+np.array([168.,140.,112.])*.5*rub
    cover=np.clip((13.+.10*noise(shape,30,dice)-y)*5+.5,0,1)[...,None]
    colour=colour*(1-cover)+tape*cover
    # A few specks of dirt. The grain of the paper itself is made by the shader.
    for _ in range(46):
        cx,cy,r=dice.uniform(3,207),dice.uniform(17,297),dice.uniform(.10,.24)
        j0,i0=int((cy-1)*5),int((cx-1)*5)
        part=np.s_[j0:j0+11,i0:i0+11]
        colour[part]*=1-(.32*np.exp(-((x[part]-cx)**2+(y[part]-cy)**2)/(r*r)))[...,None]
    return (np.clip(colour,0,255)+.5).astype(np.uint8)

# Both together. ---------------------------------------------------------------

def large(a):
    size=(int(SHEET[0]*FINE),int(SHEET[1]*FINE))
    return np.asarray(Image.fromarray(a).resize(size,Image.BICUBIC),float)/255

def bake():
    """The colour of the page. And its relief: R and G slope to the right and to
    the reader, .5 is level, B roughness, A when the tea gets there."""
    worn=wear(); pen=writing()
    lead=pen[...,:1]
    page=large(paper(worn))**2.2
    page=page*(1-.93*lead)+.93*lead*np.array([.050,.052,.058])
    page=np.clip(page,0,1)**(1/2.2)*255
    page=np.clip(np.round(page/2)*2,0,255)
    used=large(worn)
    grease,tea,lie=used[...,0],used[...,1],gaussian_filter(used[...,2],3)
    ny,nx=np.gradient(lie)
    # In steps of two, and what is almost level is level. The files stay small.
    slope=lambda pressed,lies:np.clip(128+2*np.round((pressed*np.clip(np.abs(pressed)*60,0,1)*128-lies*2200)/2),0,255)
    y=np.mgrid[0:len(page),0:1][0]/FINE
    dull=.93-.23*grease
    dull=np.where(y<13.,.62,dull)
    dull+=(.44-dull)*.85*lead[...,0]
    # Kept off zero, so that no importer takes it for a hole in the picture.
    relief=np.dstack([slope(pen[...,1],nx),slope(pen[...,2],ny),np.round(dull*51)*5,40+2*np.round(tea*107)])
    return page.astype(np.uint8),relief.astype(np.uint8)

def preview(page,relief,wet):
    """As the shader does it, in even bluish light."""
    light=(page/255.)**2.2
    front=(wet*.96-(relief[...,3:]-40.)/215)*60.
    soak=step(-1.,1.,front)*(wet>0)
    light*=1-soak*np.array([.22,.37,.58])
    light*=1-soak*np.exp(-np.clip(front,0,99)*.55)*np.array([.15,.23,.30])
    slope=relief[...,:2]/128.-1
    light*=np.clip(1+.6*(slope[...,:1]-slope[...,1:]),.4,1.6)*np.array([.90,.97,1.])
    return Image.fromarray((np.clip(light,0,1)**(1/2.2)*255).astype(np.uint8))

def build():
    page,relief=bake()
    for name,data in (('page',page),('relief',relief)):
        path=OUT/('pad_%s.png'%name)
        Image.fromarray(data).save(path,optimize=True)
        print(path.relative_to(ROOT),data.shape,path.stat().st_size//1024,'KB')
    # As it is read out: what runs over two rules is one sentence.
    said=[]
    for text,*_ in LINES:
        if said and said[-1].endswith(','): said[-1]+=' '+text
        else: said.append(text)
    (OUT/'pad.json').write_text(json.dumps({'lines':said},indent='\t')+'\n')
    if '--preview' in sys.argv:
        SHOW.mkdir(parents=True,exist_ok=True)
        for name,wet in (('dry',0.),('half',.5),('wet',1.)): preview(page,relief,wet).save(SHOW/('pad_%s.png'%name))

if __name__=='__main__': build()
