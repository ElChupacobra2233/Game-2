"""Builds the county's radio truck, a full-size utility of the late eighties.

She stands in front of the north window in the flood with her lamps dead, so her
nose gets most of the metal and most of the sheet. The formulas come from
car_shop.py. Run it with a Python that has numpy, scipy, Pillow, embreex and bpy.
"""
import sys
import numpy as np
sys.dont_write_bytecode = True
from scipy import ndimage
import lot_kit
from lot_kit import STORM,Paint,Sheet,tint,turn,upright
from lot_paint import blotches,drips,rust
from car_shop import *

lot_kit.SIDE = 2048
AXLES = (1.425,-1.425)
HUB = .383
ENDS = (-2.42,2.42)
FOOT = .36
PALE,TEAL = (.655,.690,.650),(.150,.300,.335)
WASTE = np.random.default_rng(1961)

WAIST = curve((2.32,.900),(2.12,.926),(1.6,.944),(.9,.948),(-1.9,.946),(-2.2,.936),(-2.34,.918))
FLANK = curve((.38,-.075),(.46,-.044),(.56,-.022),(.70,-.004),(.86,.0),(.955,-.002),(.975,-.013),(1.00,-.017),(1.08,-.026),(1.13,-.048),(1.18,-.09))
BONNET = curve((2.33,1.030),(2.27,1.078),(2.16,1.102),(1.9,1.118),(1.5,1.136),(1.10,1.150),(.8,1.146),(-2.4,1.146))
ROOF = curve((.70,1.742),(.50,1.785),(.2,1.803),(-.8,1.812),(-1.9,1.802),(-2.2,1.782),(-2.32,1.75))
GLASS = curve((1.05,.902),(1.20,.880),(1.45,.838),(1.65,.800),(1.80,.765))
SCREEN = (np.array([0.,1.140,1.075]),unit(np.array([0.,.616,.788])),.075)
FRONT_CUT = [(.758,1.196),(.672,1.690),(-.672,1.690),(-.758,1.196)]
TAIL_CUT = [(.745,1.225),(.690,1.655),(-.690,1.655),(-.745,1.225)]
PANES = ([(.838,1.198),(.700,1.420),(.520,1.672),(.480,1.678),(.480,1.198)],[(.440,1.198),(.440,1.680),(-.140,1.684),(-.140,1.198)],
    [(-.262,1.198),(-.262,1.684),(-2.08,1.676),(-2.145,1.198)])
DOOR = [(.985,1.170),(.985,.640),(.905,.480),(-.200,.480),(-.200,1.170)]
LAMPS_AT = ((.620,.930),(.797,.930))


def bends(p,scale,seed):
    """Thirty years of small knocks: a slow wobble, a few millimetres at most."""
    rng = np.random.default_rng(seed)
    s = 0.
    for _ in range(9):
        k = rng.normal(size=3)*scale
        s = s+np.sin(p@k+rng.uniform(0.,6.28))
    return s/9.**.5


def body(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    lip = 0.
    for axle in AXLES:
        r = hyp(z-axle,y-HUB-.02)
        lip = lip+.012*np.exp(-((r-.468)/.022)**2)
    side = (x-WAIST(z)-FLANK(y)-lip+.0012*bends(p,7.,3))*.985
    hood = smooth(1.0,1.15,z)
    top = BONNET(z)-.026*(x/.9)**2+hood*.013*(1.-smooth(.545,.600,x))-.25*np.maximum(0.,x-.86)
    top = (y-top-.0014*bends(p,6.,4))*.98
    front = (z-2.318+.030*(x/.9)**4+.10*np.maximum(0.,y-1.02))*.98
    rear = -z-2.350+.020*(x/.9)**4
    f = both(side,top,.034)
    f = both(f,front,.026)
    f = both(f,rear,.040)
    return both(f,.445-y,.015)


def cabin(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    side = (x-GLASS(y))*.98
    roof = (y-ROOF(z)+.030*(x/.8)**2)*.99
    screen = (p-SCREEN[0])@SCREEN[1]+SCREEN[2]*SCREEN[1][2]*(x/.75)**2
    rear = -z-2.318-.10*(y-1.146)+.10*np.maximum(0.,y-1.146)*2.
    f = both(side,roof,.055)
    f = both(f,screen,.020)
    f = both(f,rear,.045)
    return both(f,1.0-y)


def arches(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    r = np.minimum(hyp(z-AXLES[0],y-HUB-.02),hyp(z-AXLES[1],y-HUB-.02))-.452
    return both(r,.58-x,.02)


def nose_(p):
    """What is let into the front: the pan of the grille and the lamps."""
    return box(p*[1.,1.,1.],(0.,.880,2.345),(.905,.150,.075),.014)


def shell(p):
    f = either(body(p),cabin(p),.012)
    f = less(f,arches(p),.004)
    return less(f,nose_(p),.004)


def bumper(p):
    q = p.copy()
    q[:,2] += .050*(np.abs(q[:,0])/.98)**4
    wob = .0035*bends(p,5.,9)*smooth(.2,.9,np.abs(p[:,0]))
    out = box(q,(0.,.572,2.400),(.985,.098,.105),.026)
    # Pressed with a step along the middle, and open behind.
    out = less(out,box(q,(0.,.572,2.510),(1.2,.020,.012),.006),.004)
    out = less(out,box(q,(0.,.572,2.360),(.965,.078,.085),.012),.0)
    return out+wob


def panes_side(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    f = np.minimum.reduce([outline(z,y,q,.030) for q in PANES])
    return np.where((x>.60)&(z<1.),f,.2)


def pane_front(p):
    return np.where(p[:,2]>.35,outline(p[:,0],p[:,1],FRONT_CUT,.045),.2)


def pane_back(p):
    return np.where(p[:,2]<-2.15,outline(p[:,0],p[:,1],TAIL_CUT,.045),.2)


# Sheets. Colours are the paint itself, the shop tints only plain stock.
def wash(colour):
    c = np.asarray(colour,float)
    return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)


def enamel(p,colour,chalk=.5):
    """Fleet enamel by the gallon, put on twice and never waxed."""
    n,m,o = p.cloud(.5,.02,1.6),p.cloud(.05,.004,1.2),p.cloud(.012,.001,1.)
    p.colour = np.ones_like(p.colour)*wash(colour)
    p.colour *= (.86+.22*n+.10*(m-.5)+.06*(o-.5))[...,None]
    p.lay(smooth(.45,.9,n)*chalk*.35,"a9aca4",.55)
    p.rough = np.clip(.20+.22*chalk*smooth(.3,.8,n)+.10*(m-.5),.1,.7)
    p.height += (o-.5)*.00006


def weather_(p,low,seams=(),chips=(),strength=1.):
    """Rust where the paint has let go, what ran down from it, and road film."""
    n,m = p.cloud(.22,.01,1.4),p.cloud(.05,.003,1.2)
    film = (1.-smooth(low,low+.55,p.Y+.18*(n-.5)))
    p.lay(np.clip(film*(.25+.7*m),0.,1.)*.75*strength,"4b4334",.62)
    p.lay(p.runs([(p.rng.random()*p.wide,p.tall*p.rng.uniform(.3,1.),p.rng.uniform(.2,.7)) for _ in range(int(90*p.wide))],.30,.004)*.30*strength,"4a4538",.5)
    spots = [(x,y,r) for x,y,r in chips]
    for a,b,k in seams:
        a,b = np.asarray(a,float),np.asarray(b,float)
        for _ in range(k):
            t = p.rng.random()
            q = a+(b-a)*t+p.rng.normal(size=2)*.004
            spots.append((q[0],q[1],p.rng.uniform(.003,.013)))
    if spots:
        chip = blotches(p,spots,.30)
        p.lay(smooth(-.25,.05,chip)*.55*strength,"6d4a2c",.5)
        rust(p,smooth(.05,.25,chip)*strength)
        big = [s for s in spots if s[2]>.007]
        drips(p,[(x+p.rng.normal()*.004,y-r*.4,p.rng.uniform(.4,1.)) for x,y,r in big for _ in range(3)],"5d351b",.14,.55*strength,.0030)


def flank_(sheet,name,turned):
    """A side of her. The band and the lettering read the same on both."""
    p = Paint(ENDS[1]-ENDS[0],1.50,200.,9901+turned,"808080",.3)
    X = (lambda z: z-ENDS[0]) if turned else (lambda z: ENDS[1]-z)
    q = lambda points: [(X(z),y-FOOT) for z,y in points]
    enamel(p,PALE)
    n = p.cloud(.05,.004)
    band = lambda y,h: p.brush(lambda pen,to,k: pen.rectangle([to(0.,y+h*.5-FOOT),to(p.wide,y-h*.5-FOOT)],fill=255))
    p.lay(band(.862,.170),wash(TEAL)*(.8+.4*n)[...,None],.26)
    p.lay(band(.965,.014),"a98d45",.3)
    p.lay(p.text("BELLWETHER",X(.40),.862-FOOT,.074,"Barlow-SemiBold.ttf",.660,.012),"cfd1c2",.3)
    p.lay(p.text("RADIO SERVICE",X(.40),.708-FOOT,.054,"Barlow-SemiBold.ttf",.600,.008),"17323a",.3)
    p.lay(p.text("21",X(-1.94),1.055-FOOT,.070,"BarlowCondensed-ExtraBold.ttf"),"17323a",.3)
    gap(p,q([(.985,1.17),(.985,.640),(.905,.480)]),.008)
    gap(p,q([(-.200,1.75),(-.200,.480)]),.008)
    gap(p,q([(1.0,.480),(-1.0,.480)]),.008)
    gap(p,q([(2.18,.45),(2.18,1.08)]),.006)
    gap(p,q([(2.35,1.070),(1.06,1.112)]),.008)
    p.lay(pen_line(p,q([(.86,1.176),(-2.16,1.176)]),.022),"0d0d0d",.7,None,-.002)
    c = (X(-1.72),.80-FOOT)
    if not turned: gap(p,[(c[0]+dx,c[1]+dy) for dx,dy in ((-.08,-.09),(-.08,.09),(.08,.09),(.08,-.09))],.006,True)
    arch = [((X(a)+np.cos(t)*.47),HUB+.02-FOOT+np.sin(t)*.47) for a in AXLES for t in np.linspace(.0,np.pi,20)]
    weather_(p,.05,[(q([(1.0,.50)])[0],q([(-1.0,.50)])[0],26),(q([(-2.3,.50)])[0],q([(-1.9,.50)])[0],9),(q([(.98,.52)])[0],q([(.98,.95)])[0],6)],
        [(x,y,p.rng.uniform(.003,.016)) for x,y in arch if p.rng.random()<.7])
    sheet.place(name,p,1.)


def bonnet(sheet):
    """Hood and roof from above, across and along."""
    p = Paint(1.96,1.50,300.,9911,"808080",.3)
    X,Z = (lambda x: x+.98),(lambda z: 2.42-z)		# The front edge lies at the foot.
    q = lambda points: [(X(x),Z(z)) for x,z in points]
    enamel(p,(.685,.715,.675),1.)
    # Years of sun have taken the gloss off the middle of the hood.
    n = p.cloud(.3,.01,1.5)
    p.lay(np.exp(-((p.X-.98)/.62)**2-((p.Y-.62)/.5)**2)*smooth(.35,.75,n)*.55,"b7b9b0",.62)
    for s in (-1.,1.):
        gap(p,q([(s*.885,2.40),(s*.872,1.6),(s*.850,1.055)]),.010)
    gap(p,q([(-.86,1.052),(.86,1.052)]),.010)
    # Cowl vents.
    for i in range(27):
        x = (i-13)*.052
        m = pen_line(p,q([(x,1.030),(x,.965)]),.022)
        p.lay(m,"050505",.8,None,-.004); p.cavity *= 1.-.8*m
    chips = [(X(p.rng.normal()*.45),Z(2.30-abs(p.rng.normal())*.10),p.rng.uniform(.002,.007)) for _ in range(70)]
    weather_(p,-.9,[(q([(-.88,2.28)])[0],q([(.88,2.28)])[0],26)],chips+[(X(-.63),Z(1.62),.020),(X(.31),Z(1.12),.012)],.8)
    # Needles and leaves that came down on her tonight.
    def litter(pen,to,k):
        for _ in range(150):
            x,y = p.rng.random()*p.wide,p.rng.beta(4.,1.5)*1.40
            a = p.rng.uniform(0.,3.14); l = p.rng.uniform(.008,.022)
            pen.line([to(x,y),to(x+np.cos(a)*l,y+np.sin(a)*l)],fill=230,width=max(1,int(.0015*k)))
        for _ in range(9):
            x,y,l = p.rng.random()*p.wide,p.rng.beta(4.,1.3)*1.40,p.rng.uniform(.03,.05)
            pen.ellipse([to(x-l*.5,y+l*.3),to(x+l*.5,y-l*.3)],fill=255)
    p.lay(p.brush(litter),"2e2415",.6,None,.0008)
    sheet.place("bonnet",p,1.)
    p = Paint(2.96,1.72,130.,9912,"808080",.3)
    enamel(p,(.690,.715,.680),1.)
    weather_(p,-.9,[((.02,.05),(2.94,.05),14),((.02,1.67),(2.94,1.67),14)],(),.7)
    sheet.place("roof",p,1.)


def face(sheet):
    """Her nose, square on."""
    p = Paint(2.02,.80,330.,9921,"808080",.3)
    X = lambda x: x+1.01
    enamel(p,PALE)
    gap(p,[(0.,1.047-FOOT),(2.02,1.047-FOOT)],.010)
    chips = [(p.rng.random()*2.02,p.rng.uniform(.62,.74),p.rng.uniform(.002,.010)) for _ in range(60)]
    weather_(p,.12,[((.10,.355),(1.92,.355),18)],chips)
    sheet.place("nose",p,1.)
    p = Paint(1.90,1.45,110.,9922,"808080",.3)
    enamel(p,PALE)
    p.lay(pen_line(p,[(0.,.862-FOOT),(1.9,.862-FOOT)],.170),wash(TEAL),.26)
    gap(p,[(.08,1.14-FOOT),(1.82,1.14-FOOT)],.01)
    weather_(p,.05,[((.1,.12),(1.8,.12),18)])
    sheet.place("stern",p,1.)
    # Chrome with the salt of thirty winters in it.
    p = Paint(2.02,.30,330.,9923,"b3b5b4",.12)
    n,m = p.cloud(.10,.006,1.2),p.cloud(.02,.0015,1.)
    p.lay(smooth(.40,.75,n)*.5,"8d8c86",.30)
    pits = smooth(.62,.78,p.cloud(.012,.0012,.8))*smooth(.42,.62,n)
    p.lay(pits,"5b4028",.6)
    chip = blotches(p,[(p.rng.random()*2.02,p.rng.choice([.02,.15,.28])+p.rng.normal()*.01,p.rng.uniform(.004,.020)) for _ in range(46)],.3)
    p.lay(smooth(-.3,.02,chip)*.6,"6b5138",.5)
    rust(p,smooth(.05,.25,chip))
    p.lay(p.scratch(60,.09,.0008,0.,.35,(70,200))*.5,"6e6e6a",.35)
    p.lay((1.-smooth(.0,.10,p.Y))*(.3+.6*m)*.7,"4b4334",.6)
    sheet.place("bumper",p,1.)


def small(sheet):
    # A sealed beam: a round reflector in a square glass, ribs pressed in blocks.
    p = Paint(.176,.118,1000.,9931,"9fa3a4",.10)
    x,y = p.X-.088,p.Y-.059
    ribs = .5+.5*np.cos(x*2.*np.pi/.0072)
    blocks = np.abs(np.mod(p.Y,.0265)-.01325)
    p.colour *= (.50+.50*ribs)[...,None]
    p.colour *= (1.-.55*np.exp(-(blocks-.01325)**2/.0012**2))[...,None]
    p.colour *= (1.-.80*np.exp(-(x*x+y*y)/.0085**2))[...,None]		# The bulb's own black cap.
    edge = np.minimum(np.minimum(p.X,.176-p.X),np.minimum(p.Y,.118-p.Y))
    p.colour *= smooth(.0,.008,edge)[...,None]
    p.height += ribs*.0011
    n = p.cloud(.06,.004)
    p.lay((1.-smooth(.0,.05,p.Y+.02*(n-.5)))*.5,"3a3428",.5)
    p.lay(p.text("2",.088,.108,.006,"Barlow-SemiBold.ttf"),"60646a",.2)
    sheet.place("beam",p,1.)
    p = Paint(.40,.080,560.,9932,"ffffff",.12)
    prism = np.maximum(np.abs(np.mod(p.X,.014)-.007),np.abs(np.mod(p.Y,.014)-.007))/.007
    p.colour *= (.30+.70*prism)[...,None]
    p.lay(smooth(.5,.8,p.cloud(.05,.004))*.35,"4b4334",.6)
    p.height += prism*.0012
    sheet.place("flute",p,1.,True)
    p = Paint(.305,.153,1000.,9933,"aeb6b2",.32)
    ink = lambda t,x,y,h,f,w=None: p.text(t,x,y,h,f,w)
    p.lay(ink("C",.047,.074,.066,"BarlowCondensed-ExtraBold.ttf"),"1d3040",.35,None,.0010)
    p.lay(ink("021",.185,.074,.066,"BarlowCondensed-ExtraBold.ttf",.135),"1d3040",.35,None,.0010)
    p.lay(ink("WASHINGTON",.1525,.131,.017,"Barlow-SemiBold.ttf",.150),"5a2a24",.35)
    p.lay(ink("COUNTY FLEET",.1525,.018,.013,"Barlow-SemiBold.ttf",.120),"33475a",.35)
    p.lay(p.brush(lambda pen,to,k: pen.rounded_rectangle([to(.004,.149),to(.301,.004)],int(.008*k),outline=255,width=int(.0025*k))),"7d8986",.3,None,.0012)
    chip = blotches(p,[(.030,.138,.010),(.275,.138,.012),(.030,.014,.007),(.275,.014,.008),(.302,.07,.010),(.12,.003,.009)],.3)
    rust(p,smooth(.05,.3,chip))
    drips(p,[(.030,.132,1.),(.275,.132,1.),(.279,.130,.8)],"5d351b",.10,.7,.003)
    p.lay(smooth(.45,.8,p.cloud(.08,.004))*.42,"4b4334",.6)
    p.film += .55*(1.-smooth(.0,.3,chip))
    for x in (.030,.275):
        p.lay(p.brush(lambda pen,to,k: pen.ellipse([to(x-.006,.144),to(x+.006,.132)],fill=255)),"3a332a",.5,None,.002)
    sheet.place("plate",p,1.)
    # Radiator behind the bars: fins, three broken stalks of grass.
    p = Paint(1.04,.31,330.,9934,"0a0a0a",.8)
    p.lay((.5+.5*np.cos(p.Y*2.*np.pi/.0085))*.8,"1c1b19",.7)
    p.lay(p.brush(lambda pen,to,k: [pen.line([to(x,0.),to(x,.31)],fill=255,width=int(.004*k)) for x in np.arange(.035,1.04,.069)]),"262523",.6)
    p.lay(smooth(.55,.8,p.cloud(.08,.004))*.6,"2a2419",.8)
    sheet.place("core",p,1.)
    p = Paint(.80,.80,240.,9935,"191919",.72)
    x,y = p.X-.40,p.Y-.40
    r,a = np.hypot(x,y),np.arctan2(y,x)
    lugs = np.where(np.mod(a*34./6.283,1.)<.5,1.,0.)
    p.lay(smooth(.335,.345,r)*lugs,"0a0a0a",.8,None,-.006)
    p.lay(np.exp(-((r-.300)/.004)**2),"262626",.65,None,.002)
    p.lay(1.-smooth(.226,.230,r),"3a3d3c",.45)
    holes = np.zeros_like(r)
    for i in range(8):
        b = 2.*np.pi*i/8.
        holes = np.maximum(holes,1.-smooth(.020,.024,np.hypot(x-np.cos(b)*.168,y-np.sin(b)*.168)))
    p.lay(holes,"030303",.9,None,-.01); p.cavity *= 1.-.8*holes
    p.lay(1.-smooth(.098,.102,r),"8f9293",.3,None,.003)
    for i in range(6):
        b = 2.*np.pi*i/6.+.2
        p.lay(1.-smooth(.010,.012,np.hypot(x-np.cos(b)*.125,y-np.sin(b)*.125)),"5a4836",.6,None,.007)
    p.lay(smooth(.4,.8,p.cloud(.10,.006))*.7,"3d3528",.75)
    sheet.place("wheel",p,1.)
    p = Paint(.50,.24,240.,9936,"161616",.78)
    p.lay(np.where(np.mod(p.X+.06*np.sign(p.Y-.12)*np.abs(p.Y-.12)/.12,.0625)<.022,1.,0.),"040404",.9,None,-.008)
    sheet.place("tread",p,1.,True)
    for name,colour,rough,seed in (("chrome","bcbfbf",.13,1),("rubber","181818",.70,2),("plastic","1b1c1c",.45,3),("cloth","2c3230",.85,4),("under","0c0b0a",.85,5),
            ("alloy","84888a",.40,6),("iron","2a2c2c",.50,7),("paper","b9b39c",.8,8)):
        p = Paint(.30,.30,330.,9950+seed,colour,rough)
        n,m = p.cloud(.10,.004),p.cloud(.02,.001)
        p.colour *= (.80+.36*n)[...,None]
        p.rough = np.clip(p.rough+(n-.5)*.20,.05,.95)
        if name in ("alloy","iron","chrome"):
            chip = blotches(p,[(p.rng.random()*.3,p.rng.random()*.3,p.rng.uniform(.003,.010)) for _ in range(9)],.3)
            rust(p,smooth(.05,.3,chip)*.8)
        p.height += (m-.5)*(.0004 if name=="cloth" else .00008)
        sheet.place(name,p,1.,True)


def sheets():
    s = Sheet()
    flank_(s,"port",False); flank_(s,"starboard",True)
    bonnet(s); face(s); small(s)
    s.pack()
    return s


def dress(m,p,faces,n):
    side = n.mean(1)
    c = p[faces].mean(1)
    top = side[:,1]>.70
    flat_ = ~top&(np.abs(side[:,0])>=np.abs(side[:,2])*.95)
    for s,name in ((1.,"port"),(-1.,"starboard")):
        def place(q):
            z = (q[:,2]-ENDS[0])/(ENDS[1]-ENDS[0])
            return (1.-z if s>0. else z),(q[:,1]-FOOT)/1.50
        k = flat_&(c[:,0]*s>=0.)
        m.lay(p,faces[k],n[k],name,place)
    k = top&(c[:,2]>.93)
    m.lay(p,faces[k],n[k],"bonnet",lambda q: ((q[:,0]+.98)/1.96,(2.42-q[:,2])/1.50))
    k = top&(c[:,2]<=.93)
    m.lay(p,faces[k],n[k],"roof",lambda q: ((q[:,2]+2.36)/2.96,(q[:,0]+.86)/1.72))
    k = ~top&~flat_&(c[:,2]>=0.)
    m.lay(p,faces[k],n[k],"nose",lambda q: ((q[:,0]+1.01)/2.02,(np.minimum(q[:,1],1.15)-FOOT)/.80))
    k = ~top&~flat_&(c[:,2]<0.)
    m.lay(p,faces[k],n[k],"stern",lambda q: ((.95-q[:,0])/1.90,(q[:,1]-FOOT)/1.45))


class Truck(Job):
    parts = ("Enamel","Glass","Lens","Amber")

    def metal(self):
        F = self.fine
        p,f = skin(shell,(-.012,.40,-2.42),(1.03,1.88,2.40),.0165)
        p,_,f = cut(p,f,p[:,0])
        opening = lambda q: np.minimum(np.minimum(panes_side(q),pane_front(q)),pane_back(q))
        p,void,f = cut(p,f,opening(p))
        p,seal,f = cut(p,f,opening(p)-.024)
        c = p[f].mean(1)
        n = slope(shell,c)
        pan = (np.abs(nose_(c))<.0045)
        dark = (np.abs(arches(c))<.0065)&(c[:,1]<.88)|(n[:,1]<-.6)&(c[:,1]<.47)|pan
        plain = lambda name: lambda m,q,k,n: m.lay(q,k,n,name,stock(.30))
        for faces,want,lay in ((f[~dark],5200,dress),(f[dark],560,plain("under")),(seal,900,plain("rubber"))):
            q,k = thin(p,faces,int(want*F),shell)
            self.twice("Enamel",q,k,shell,lay,(1.,1.,1.))
        q,k = thin(p,void,int(700*F),shell)
        n = slope(shell,q)
        e,g = lip(q,k,lambda a: a-slope(shell,a)*.024)
        self.twice("Enamel",e,g,shell,plain("rubber"),(1.,1.,1.),(0.,0.),ends_normals(e,g))
        self.twice("Glass",q-n*.012,k,lambda a: shell(a)+.012,self.pane,(1.,1.,1.))

    def pane(self,m,p,faces,n):
        q = p[faces].reshape(-1,3)
        m.put(q,n.reshape(-1,3),np.broadcast_to([1.,0.,0.],q.shape),np.c_[q[:,0]*.5+.5,q[:,1]-.9],np.arange(len(q)).reshape(-1,3))

    def nose(self):
        m = self.part["Enamel"]
        m.tone,m.data = (1.,1.,1.),(0.,1.)
        # The bumper.
        p,f = skin(bumper,(-1.02,.45,2.24),(1.02,.70,2.54),.0135)
        p,f = thin(p,f,int(2600*self.fine),bumper)
        m.lay(p,f,fold_normals(p,f,bumper),"bumper",lambda q: ((q[:,0]+1.01)/2.02,np.where(q[:,2]>2.45,(q[:,1]-.43)/.30,.5+(q[:,2]-2.35))))
        # Grille: a frame, six bars that catch the light on their upper lip, and
        # the fins of the radiator a hand behind them.
        m.data = (0.,0.)
        m.slab((0.,.882,2.276),(1.04,.300,.004),"core",bevel=.001)
        m.data = (0.,1.)
        for s in (-1.,1.):
            m.slab((s*.512,.880,2.312),(.022,.290,.050),("chrome",(0.,.1),(0.,.95)),bevel=.006)
            m.slab((0.,.880+s*.138,2.312),(1.04,.020,.050),("chrome",(0.,1.),(0.,.1)),bevel=.006)
        for i in range(6):
            y = .766+i*.0455
            tilt = turn(0.,.30)
            m.slab((0.,y,2.300),(1.000,.0150,.040),("chrome",(0.,1.),(.2+.1*i,.26+.1*i)),axes=tilt,bevel=.0035)
        m.data = (0.,0.)
        for x in np.linspace(-.42,.42,7): m.slab((x,.880,2.292),(.007,.262,.034),"plastic",bevel=.002)
        # Lamps: two square beams to a side in chrome frames, the turn signal below.
        for s in (-1.,1.):
            m.tone,m.data = (1.,1.,1.),(0.,.9)
            for x,y in LAMPS_AT:
                x = x*s
                for d in (-1.,1.):
                    m.slab((x+d*.0855,y,2.318),(.012,.124,.040),("chrome",(0.,.1),(0.,.4)),bevel=.004)
                    m.slab((x,y+d*.0580,2.318),(.183,.012,.040),("chrome",(0.,.6),(0.,.1)),bevel=.004)
                for dx,dy in ((-.083,.055),(.083,-.055)): m.bolt((x+dx,y+dy,2.338),(0.,0.,1.),.005,.003,"iron")
                self.beam((x,y,2.322),.0800,.0520)
            m.data = (0.,.9)
            for d in (-1.,1.):
                m.slab((s*.7085,.797+d*.036,2.316),(.360,.009,.032),("chrome",(0.,1.),(0.,.1)),bevel=.003)
                m.slab((s*.7085+d*.1755,.797,2.316),(.009,.080,.032),("chrome",(0.,.1),(0.,.3)),bevel=.003)
            a = self.part["Amber"]
            a.tone,a.data = (.86,.44,.10),(0.,0.)
            self.cushion(a,(s*.7085,.797,2.322),.170,.0320,.010,"flute")
            # A marker round the corner, and red ones behind.
            a.slab((s*.926,.905,2.150),(.115,.060,.022),("flute",(0.,.4),(0.,1.)),axes=[[0.,0.,-s],[0.,1.,0.],[s,0.,0.]],bevel=.006)
            a.tone = (.46,.045,.030)
            a.slab((s*.890,.900,-2.352),(.080,.290,.030),("flute",(0.,.5),(0.,1.)),axes=[[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]],bevel=.008)
        # Push bar. The rubber has gone at one end.
        m.tone,m.data = (1.,1.,1.),(0.,0.)
        for s in (-1.,1.):
            m.pipe([(s*.400,.440,2.430),(s*.400,.475,2.535),(s*.400,.70,2.560),(s*.400,.96,2.556),(s*.396,1.055,2.520),(s*.392,1.080,2.445)],.0240,"iron",10)
            m.slab((s*.400,.800,2.590),(.062,.330,.020),("rubber",(0.,.2),(0.,1.)),bevel=.007)
            for y in (.70,.90): m.bolt((s*.400,y,2.600),(0.,0.,1.),.008,.004,"alloy")
        for y in (.700,1.000): m.pipe([(-.400,y,2.558),(.400,y,2.558)],.0190,"iron",10,caps=False)
        # Plate on a bracket, two tow hooks, a pair of fog lamps with one glass out.
        m.data = (0.,0.)
        m.slab((.010,.612,2.590),(.305,.153,.0022),"plate",axes=turn(0.,.05,.018),bevel=.0006,bow=.003)
        m.slab((0.,.625,2.575),(.330,.028,.020),("iron",(0.,1.),(0.,.1)),bevel=.003)
        for x in (-.105,.140): m.bolt((x,.670,2.592),(0.,0.,1.),.007,.004,"iron",.011)
        for s in (-1.,1.):
            m.pipe([(s*.640,.455,2.36),(s*.640,.450,2.500),(s*.640,.485,2.532),(s*.640,.520,2.515)],.013,"iron",8)
        # Under the bumper it is only dirt.
        m.slab((0.,.440,2.300),(1.72,.120,.060),("under",(0.,1.),(0.,.4)),bevel=.02)

    def beam(self,at,w,h):
        self.part["Lens"].tone,self.part["Lens"].data = (1.,1.,1.),(0.,0.)
        self.cushion(self.part["Lens"],at,w,h,.009,"beam")

    def cushion(self,m,at,w,h,bulge,name):
        """A square glass that stands out a little in the middle."""
        a,b = np.meshgrid(np.linspace(-1.,1.,9),np.linspace(-1.,1.,7))
        z = bulge*(1.-np.abs(a)**3)*(1.-np.abs(b)**3)
        P = np.stack([at[0]+a*w,at[1]+b*h,at[2]+z],-1)
        n = np.stack([3.*bulge/w*np.sign(a)*a*a*(1.-np.abs(b)**3),3.*bulge/h*np.sign(b)*b*b*(1.-np.abs(a)**3),np.ones_like(a)],-1)
        m._quads(P,unit(n),np.broadcast_to([1.,0.,0.],P.shape),self.sheet.at(name,.5+.495*a,.5+.495*b))
        if name=="beam": m.cols[5][-1] = np.stack([a,b],-1).reshape(-1,2)*.5+.5		# Its place on the glass, for the dish.

    def wheels(self):
        m = self.part["Enamel"]
        for s in (-1.,1.):
            for axle in AXLES:
                at = (0.,HUB,axle)
                m.tone,m.data = (1.,1.,1.),(0.,0.)
                m.turned([(.232,.935),(.262,.952),(.320,.955),(.352,.938),(.372,.910)],"wheel",36,at,s<0.,across=.8)
                p,f = lathe([(.372,.910),(.383,.885),(.383,.735),(.372,.708),(.330,.690)],36)
                if s<0.: p,f = p*[-1.,1.,1.],f[:,::-1]
                m.lay(p+np.array(at),f,ends_normals(p,f,.5),"tread",lambda q: (np.mod(np.arctan2(q[:,1]-HUB,q[:,2]-axle)/(2.*np.pi)*5.,1.)*.96+.02,(np.abs(q[:,0])-.69)/.24))
                m.data = (0.,.4)
                m.turned([(.231,.936),(.222,.930),(.214,.896),(.200,.868),(.170,.866),(.130,.892),(.104,.898)],"wheel",30,at,s<0.,across=.8)
                m.turned([(.102,.897),(.074,.901),(.070,.945),(.052,.962),(.001,.964)],"wheel",18,at,s<0.,across=.8)

    def fittings(self):
        m = self.part["Enamel"]
        m.tone,m.data = (1.,1.,1.),(0.,0.)
        # Drip rails: from the cowl up the post and along the roof.
        for s in (-1.,1.):
            line = [(s*.893,1.168,1.000),(s*.855,1.420,.790),(s*.802,1.690,.575),(s*.792,1.728,.500),(s*.790,1.744,.30),(s*.790,1.750,-.90),(s*.790,1.742,-2.20),(s*.786,1.72,-2.29)]
            m.pipe(line,.0085,"iron",5)
            for z in (-.070,): m.slab((s*.953,.985,z),(.165,.026,.020),"chrome",axes=[[0.,0.,-s],[0.,1.,0.],[s,0.,0.]],bevel=.006)
        # Truck mirrors on loops of tube.
        for s in (-1.,1.):
            m.data = (0.,.8)
            m.pipe([(s*.895,1.185,.800),(s*1.030,1.200,.760),(s*1.052,1.300,.742),(s*1.052,1.500,.700),(s*1.020,1.590,.680),(s*.842,1.630,.640)],.0085,"alloy",7)
            m.pipe([(s*1.052,1.400,.722),(s*.858,1.400,.800)],.006,"alloy",6)
        head = lambda p: box(p,(1.062,1.402,.735),(.085,.128,.022),.018)
        p,f = skin(head,(.95,1.25,.69),(1.17,1.56,.78),.010)
        p,f = thin(p,f,int(260*self.fine),head)
        self.twice("Enamel",p,f,head,lambda m,q,k,n: m.lay(q,k,n,"chrome",stock(.30)),(1.,1.,1.),(0.,.9))
        # Wipers have stopped half way.
        m.data = (0.,0.)
        for x,far in ((-.42,.92),(.34,.92)):
            foot = self.on_screen(x,1.160,.030)
            tip = self.on_screen(x+.300,1.300,.026)
            m.pipe([foot,mix(foot,tip,.5)+np.array([0.,.016,.020]),tip],[.0095,.0065,.0050],"iron",6)
            a,b = self.on_screen(x+.115,1.245,.012),self.on_screen(x+.490,1.352,.012)
            m.pipe([a,mix(a,b,.5),b],.0050,"rubber",5)
            m.pipe([a+[0.,0.,.010],mix(a,b,.5)+[0.,.008,.014],b+[0.,0.,.010]],.0030,"iron",4)
        # On the roof: a rack, a ladder, the bar with two amber domes, two whips.
        m.data = (0.,.5)
        for z in (-.42,-1.86):
            m.pipe([(-.775,1.762,z),(-.760,1.870,z),(-.700,1.886,z),(.700,1.886,z),(.760,1.870,z),(.775,1.762,z)],.0150,"alloy",8)
        for x in (.115,.515): m.slab((x,1.930,-1.04),(.022,.062,2.560),("alloy",(0.,.1),(0.,.3)),axes=[[1.,0.,0.],[0.,1.,0.],[0.,0.,1.]],bevel=.005)
        for i in range(9): m.pipe([(.115,1.930,-2.20+i*.290),(.515,1.930,-2.20+i*.290)],.0140,"alloy",7,caps=False)
        for x in (-.32,-.45): m.pipe([(x,1.914,-2.30),(x,1.914,.02)],.0235,"iron",8)
        m.data = (0.,0.)
        m.slab((0.,1.856,.170),(1.300,.034,.230),("iron",(0.,1.),(0.,.4)),bevel=.010)
        m.slab((0.,1.918,.170),(.420,.092,.190),("plastic",(0.,1.),(0.,.4)),bevel=.016)
        for s in (-1.,1.):
            m.slab((s*.560,1.824,.170),(.060,.050,.190),"iron",bevel=.008)
            m.slab((s*.430,1.926,.170),(.110,.070,.016),"chrome",axes=turn(.5*s),bevel=.003)
        dome = lambda p: box(p,(.430,1.924,.170),(.208,.054,.112),.044)
        p,f = skin(dome,(.19,1.85,.03),(.67,2.,.31),.012)
        p,f = thin(p,f,int(520*self.fine),dome)
        a = self.part["Amber"]
        a.tone,a.data = (.80,.37,.075),(0.,0.)
        n = fold_normals(p,f,dome)
        place = lambda q: (np.mod(q[:,0]*1.4+q[:,2]*.9,.4)/.4,(q[:,1]-1.86)/.13)
        a.lay(p,f,n,"flute",place); a.lay(p*[-1.,1.,1.],f[:,::-1],(n*[-1.,1.,1.])[:,::-1],"flute",place)
        m.pipe([(-.52,1.790,-1.55),(-.52,1.835,-1.55)],.030,"iron",10)
        m.pipe([(-.52,1.835,-1.55),(-.522,2.20,-1.560),(-.535,2.62,-1.62)],[.0050,.0036,.0024],"iron",4,caps=False)
        m.pipe([(.775,1.110,1.240),(.775,1.165,1.236)],.022,"iron",9)
        m.pipe([(.775,1.165,1.236),(.768,1.62,1.200),(.752,2.06,1.130)],[.0046,.0034,.0024],"iron",4,caps=False)

    def on_screen(self,x,y,out):
        """A point so far off the windshield."""
        z = SCREEN[0][2]-((y-SCREEN[0][1])*SCREEN[1][1]+SCREEN[2]*SCREEN[1][2]*(x/.75)**2)/SCREEN[1][2]
        return np.array([x,y,z])+SCREEN[1]*out

    def inside(self):
        """Two seats, a wheel, papers on the dash, the dead sets behind them."""
        m = self.part["Enamel"]
        m.tone,m.data = (.75,.75,.75),(0.,0.)
        m.slab((0.,1.105,.690),(1.66,.120,.420),"plastic",bevel=.035)
        m.slab((.42,1.170,.640),(.40,.075,.140),"plastic",bevel=.028)
        axes = turn(0.,-.62)
        a = np.linspace(0.,2.*np.pi,21)
        ring = np.stack([np.cos(a)*.195,np.sin(a)*.195,0.*a],-1)@axes+[.42,1.175,.400]
        m.pipe(ring,.0135,"plastic",6,caps=False)
        m.pipe([(.42,1.175,.400),(.42,1.08,.55)],.032,"plastic",7)
        for i in (1,8,14): m.pipe([ring[i],(.42,1.165,.415)],.013,"plastic",5,caps=False)
        for s in (-1.,1.):
            lean = turn(0.,.20)
            m.slab((s*.43,1.090,-.200),(.560,.560,.150),"cloth",axes=lean,bevel=.05)
            m.slab((s*.43,1.440,-.268),(.270,.150,.100),"cloth",axes=lean,bevel=.036)
            m.slab((s*.43,1.640,.400),(.480,.150,.018),"cloth",axes=turn(0.,1.05),bevel=.006)
            for d in (-.06,.06): m.pipe([(s*.43+d,1.32,-.245),(s*.43+d,1.42,-.262)],.006,"alloy",5,caps=False)
        m.tone = (1.,1.,1.)
        m.slab((-.250,1.172,.800),(.216,.280,.006),"paper",axes=turn(.23)@np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]]),bevel=.001)
        m.slab((-.225,1.180,.790),(.216,.280,.003),"paper",axes=turn(.40)@np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]]),bevel=.0008)
        m.tone = (.75,.75,.75)
        m.slab((0.,1.560,.575),(.250,.065,.022),"plastic",axes=turn(.12,-.14),bevel=.010)
        m.pipe([(0.,1.575,.570),(0.,1.66,.52)],.007,"iron",5)
        m.pipe([(.02,.95,.28),(.02,1.30,.22)],.012,"iron",6)		# Shift lever
        # Racks behind the seats, a coil of cable, the wall to the cargo floor.
        for x in (-.42,.05,.52):
            m.slab((x,1.240,-1.300),(.40,.300,.340),"iron",bevel=.010)
            for k in range(3): m.slab((x-.12+k*.10,1.275,-1.120),(.030,.030,.016),"plastic",bevel=.004)
        m.slab((0.,1.080,-1.65),(1.60,.030,1.20),"under",bevel=.006)
        coil = np.stack([np.cos(a)*.17-.30,np.full_like(a,1.440),np.sin(a)*.17-1.28],-1)
        for k in range(3): m.pipe(coil+[0.,.028*k,0.],.014,"rubber",5,caps=False)
        m.slab((0.,.62,-.55),(1.70,.02,3.2),"under",bevel=.004)


TRUCK = ((7.81,-.61,-5.92),-.973)


def main():
    s = sheets()
    s.save("car_truck")
    truck = Truck(s)
    truck.metal(); truck.nose(); truck.wheels(); truck.fittings(); truck.inside()
    seen = truck.light(LAMPS,pose(*TRUCK),.33)
    halve("car_truck",[m for k,m in truck.part.items() if k!="Glass"])
    ship(STORM/"car_truck.glb",[("RadioTruck",[(k,m,seen[k]) for k,m in truck.part.items()])])
    return truck


if __name__=="__main__": main()
