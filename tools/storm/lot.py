"""Build what stands and what floats in the flooded lot.

    python tools/storm/lot.py [--keep-sheet]

Writes game/storm/lot.glb with three meshes: LotWorks for whatever is bolted
down, LotDrift for whatever the water has picked up, LotWires for what is too
thin to have sides. They share lot_sheet.png and lot_relief.png, which
lot_paint.py paints first. Places come from the scripts, so there is one
survey. Needs numpy, scipy, Pillow and embreex, and the fonts of the game.
"""
import re
import sys
import numpy as np
sys.dont_write_bytecode = True
import lot_paint
from lot_kit import FONTS,STORM,Mesh,mix,smooth,turn,unit,upright,write
from orchard import STRIP
from orchard import Mesh as Thin
from orchard import strip

ASPHALT = -.61
FOOT = lot_paint.FOOT
UP = np.array([0.,1.,0.])


def survey(script,name):
    """A Vector constant out of one of the scripts."""
    found = re.search(name+r" := Vector\d\(([^)]*)\)",(STORM/script).read_text())
    return np.array([ASPHALT if v.strip()=="ASPHALT" else float(v) for v in found[1].split(",")])


LAMP = survey("storm.gd","LAMP")
LOT_GAUGE = survey("storm.gd","LOT_GAUGE")
WEST = survey("apron.gd","WEST")
EAST = survey("apron.gd","EAST")
ROW = survey("apron.gd","ROW")


def arc(centre,radius,a,b,n,axes=(1,2)):
    """Points on part of a circle. Angles count from the first axis."""
    t = np.linspace(a,b,n)
    p = np.zeros((n,3))+centre
    p[:,axes[0]] += radius*np.cos(t)
    p[:,axes[1]] += radius*np.sin(t)
    return p


# Traffic drums.
BODY = [(.318,.172),(.3195,.186),(.318,.200),(.3105,.207),(.3092,.262),(.3125,.268),(.3125,.274),(.3075,.279),
    (.3060,.386),(.3105,.391),(.3105,.397),(.3055,.401),(.3035,.502),(.3085,.507),(.3085,.511),(.3015,.515),
    (.2990,.645),(.3040,.650),(.3040,.656),(.2985,.661),(.2965,.752),(.2950,.757),(.2925,.878),(.2960,.884),
    (.2940,.905),(.2840,.930),(.2640,.9445)]


def drum(m,base,axis,face,half,dents=(),crush=0.,footed=True,sides=26):
    """Half of the drum patch, starting at some share of it. Face is the way to
    the window, and a dent has a bearing from it, a height, a depth, a width."""
    m.pose(base,upright(axis,face))
    def shape(p):
        r = np.hypot(p[...,0],p[...,2])
        a = np.arctan2(p[...,0],p[...,2])
        k = np.zeros_like(r)
        for at,h,deep,wide,tall in dents:
            d = np.angle(np.exp(1j*(a-at)))
            k += deep*np.exp(-(d*.31/wide)**2-((p[...,1]-h)/tall)**2)
        f = 1.-k*np.minimum(1.,r/.3)/np.maximum(r,.02)
        q = p.copy()
        over = np.clip(p[...,1]/.95,0.,1.)**2*crush
        q[...,0] *= f*(1.+over)
        q[...,2] *= f*(1.-over)
        q[...,1] -= .35*k*(p[...,1]>.93)
        return q
    m.lathe(BODY,"drum",sides,(half,half+.5),[(h-.17)/.80 for _,h in BODY],shape,hard=.2)
    m.lathe([(.264,.9445),(.250,.949),(.232,.9485),(.223,.941),(.12,.9385),(.004,.937)],"poly",sides,shape=shape,across=.56)
    grip = [(-.138,.932,0.),(-.124,.957,0.),(-.106,.998,0.),(-.080,1.018,0.),(0.,1.022,0.),(.080,1.018,0.),(.106,.998,0.),(.124,.957,0.),(.138,.932,0.)]
    m.pipe(shape(np.array(grip)+[0.,0.,1e-6]),.026,"poly",8,oval=(.62,1.35),start=(0.,0.,1.))
    if footed:
        m.lathe([(.300,.0),(.384,.008),(.404,.030),(.406,.066),(.392,.094),(.340,.120),(.312,.176)],"rubber",20)
    else:
        # The inside, dark at the closed end.
        m.lathe([(.004,.915),(.225,.918),(.268,.870),(.272,.74),(.277,.62),(.282,.50),(.287,.38),(.296,.26),(.314,.173)],"poly",sides,shape=shape,
            open_=[.05,.05,.06,.08,.10,.15,.25,.5,.9])


def flasher(m):
    """A battery lamp for a barricade, bolted behind the grip. The battery has
    been flat since the ditch was dug."""
    m.slab((0.,1.050,-.062),(.180,.150,.080),"case",bevel=.009)
    m.slab((0.,1.119,-.062),(.186,.016,.086),("case",(.1,.9),(.80,.92)),bevel=.004)
    m.bolt((0.,1.022,-.020),(0.,0.,1.),.011,.009,"zinc",.019)
    old = m.within((0.,1.226,-.062),[[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]])
    m.lathe([(.094,-.030),(.104,-.032),(.108,-.024),(.1085,.024),(.104,.032),(.094,.030)],"case",24,u=(.05,.95),v=(.70,.74,.80,.86,.92,.96))
    m.frame = old
    for s in (-1.,1.): m.dome((0.,1.226,-.062+s*.027),(0.,0.,s),.096,.011,"lens",3,24)
    m.pipe([(0.,1.108,-.062),(0.,1.132,-.062)],[.060,.046],"case",12,u=(.3,.4),caps=False)
    m.slab((.060,1.090,-.018),(.026,.012,.010),"rubber",bevel=.003)


def gauge(m):
    """The staff in feet. The plate is as wide and as tall as its picture."""
    m.pose(LOT_GAUGE,turn(.054,-.018,.043))		# The plough has left it out of plumb.
    w,h = lot_paint.PLATE
    roll = .0045
    x = np.r_[-w*.5,-w*.5+roll*.4,np.linspace(-w*.5+roll,w*.5-roll,7),w*.5-roll*.4,w*.5]
    y = np.r_[0.,roll*.4,np.linspace(roll,h-roll,14),h-roll*.4,h]
    X,Y = np.meshgrid(x,y)
    rim = np.minimum(np.minimum(X+w*.5,w*.5-X),np.minimum(Y,h-Y))/roll
    Z = -.0045*np.clip(1.-rim,0.,1.)**2+.0016*np.sin(Y*5.1+X*4.)
    Z += .055*(np.clip((X-.085)/.10,0.,1.)*np.clip((.24-Y)/.24,0.,1.))**1.4	# Where the plough caught it.
    Z -= .020*(np.clip((-.09-X)/.10,0.,1.)*np.clip((Y-1.06)/.17,0.,1.))**1.3
    p = np.stack([X,Y+lot_paint.PLATE_FOOT,Z],-1)
    n = m._normals(p)
    t = np.broadcast_to([1.,0.,0.],p.shape)
    m._quads(p,n,t,m.sheet.at("gauge",X/w+.5,Y/h))
    m._quads(p-[0.,0.,.0016],-n,t,m.sheet.at("painted",X/w+.5,Y/h))
    plank = np.array([[0.,1.,0.],[-1.,0.,0.],[0.,0.,1.]])
    m.slab((0.,.463,-.101),(1.628,.132,.129),("plank",(0.,1.),(.04,.36)),axes=plank,bevel=.006)
    post_cap(m,(.003,1.279,-.101),turn(.07,.035,-.05),.074,.071)
    for y0 in (.065,.684,1.15):
        m.slab((0.,y0,-.022),(.352,.046,.028),("zinc",(.1,.5),(.1,.3)),bevel=.003)
        for s in (-1.,1.): m.bolt((.152*s,y0,.0004),(0.,0.,1.),.0098,.0085,"scale",.0155)
    # Grass from the last flood, over the end of the middle strap.
    rng = np.random.default_rng(684)
    for i in range(34):
        s = -1. if i%4 else 1.
        q = np.array([s*(.176+rng.uniform(-.006,.026)),.700+rng.uniform(-.004,.016),rng.uniform(-.060,.004)])
        long,wide = rng.uniform(.06,.30),rng.uniform(.0018,.0045)
        d = np.array([s*rng.uniform(.0,.5),rng.uniform(-.2,.7),rng.uniform(-.5,.5)])
        line = [q]
        for k in range(6):
            d = unit(d+[rng.normal()*.18,-.95,rng.normal()*.18])
            q = q+d*long/6.
            line.append(q)
        ribbon(m,line,np.array([wide,wide,wide,wide*.9,wide*.7,wide*.4,.0004]),"weed",rng.normal(size=3))


def post_cap(m,at,askew,wide,deep):
    """Pressed sheet over the end grain, a low roof and a skirt. A boat hook or
    a boy has been at the near corner."""
    old = m.within(at,askew)
    rows = ((.0,.022),(.55,.0112),(.955,.0026),(.992,.0),(1.004,-.0045),(1.012,-.026),(1.05,-.036))
    for k in range(4):
        c,s = np.cos(k*np.pi*.5),np.sin(k*np.pi*.5)
        a,b = (wide,deep) if k%2==0 else (deep,wide)
        t = np.linspace(-1.,1.,5)
        p = np.array([[(x*a*r,y,b*r) for x in t] for r,y in rows])
        hit = np.exp(-((p[...,0]*c+p[...,2]*s-wide*.8)**2+(p[...,2]*c-p[...,0]*s-deep*.9)**2)/.022**2)
        p[...,1] -= .011*hit
        n = m._normals(p)
        n = n*np.sign((n*(p+[0.,.08,0.])).sum(-1,keepdims=True)+1e-9)
        n[0] = [0.,1.,0.]
        spin = np.array([[c,0.,-s],[0.,1.,0.],[s,0.,c]])
        u = m.sheet.at("zinc",.1+.2*k+.08*(p[...,0]/a+1.),np.repeat(np.array([.1,.3,.48,.52,.56,.75,.86])[:,None],5,1))
        m._quads(p@spin,n@spin,np.broadcast_to(np.array([1.,0.,0.])@spin,p.shape),u)
    m.bolt((.0,-.017,deep*1.008),(0.,0.,1.),.0048,.0022,"scale",.0075)
    m.frame = old


def ribbon(m,line,half,name,side):
    """A flat strand. Both faces are the same."""
    q = np.asarray(line,float)
    along = unit(np.gradient(q,axis=0))
    x = unit(np.cross(along,np.asarray(side,float)))
    n = unit(np.cross(x,along))
    p = np.stack([q-x*half[:,None],q+x*half[:,None]],1)
    k = len(q)
    v = float(np.random.default_rng(int(abs(q[0,1])*1e5)).random())*.7
    uv = m.sheet.at(name,np.repeat(np.linspace(0.,1.,k)[:,None],2,1),np.tile([v,v+.25],(k,1)))
    m._quads(p,np.repeat(n[:,None],2,1),np.repeat(along[:,None],2,1),uv)


# Lamps on posts, and the poles that feed them.
def footing(m,high=.842,coat="painted"):
    m.lathe([(.256,0.),(.252,.06),(.216,.795),(.207,.826),(.190,high),(.004,high)],"concrete",16,v=(.0,.07,.88,.92,.95,.99),hard=.7)
    flat = [[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]]
    m.slab((0.,high+.011,0.),(.270,.270,.022),"scale",axes=flat,bevel=.004)
    for i in (-1.,1.):
        for j in (-1.,1.):
            at = np.array([i*.105,high+.022,j*.105])
            m.bolt(at,UP,.017,.017,"scale",.028)
            m.pipe([at,at+UP*.042],.009,"scale",6)
    m.lathe([(.135,high+.022),(.133,high+.036),(.108,high+.046),(.100,high+.115),(.088,high+.122)],coat,14)


def swan(m,pos,angle):
    """The old one: a steel post, a bent neck, and a shop shade."""
    d = np.array([np.sin(angle),0.,np.cos(angle)])
    foot = pos-d*1.25
    m.pose((foot[0],ASPHALT,foot[2]),turn(angle))
    H = pos[1]-ASPHALT
    footing(m,.842,"zinc")
    y0 = H-.22
    m.pipe([(0.,.86,0.),(0.,2.6,0.),(0.,4.4,0.),(0.,y0-.05,0.)],[.084,.077,.069,.064],"zinc",12)
    m.pipe([(0.,y0-.16,0.),(0.,y0-.14,0.),(0.,y0-.02,0.),(0.,y0,0.)],[.066,.074,.074,.052],"zinc",12)
    neck = np.vstack([[[0.,y0-.03,0.]],arc((0.,y0,.85),.85,np.pi,np.pi*.5,9,(2,1)),arc((0.,y0+.45,.85),.40,np.pi*.5,np.pi*.04,6,(2,1))[1:]])
    m.pipe(neck,np.linspace(.044,.036,len(neck)),"zinc",9)
    # The stay under the hook, from the post to where the neck levels out.
    m.pipe([(0.,y0-.62,.062),(0.,y0-.30,.095),(0.,y0+.12,.20),(0.,y0+.48,.34),(0.,y0+.722,.46)],.013,"scale",5)
    old = m.within((0.,H,1.25),turn(.4))
    m.lathe([(.345,.040),(.341,.050),(.300,.092),(.235,.140),(.160,.180),(.108,.205),(.084,.222),(.076,.262),(.071,.290),(.046,.304),(.004,.306)],
        "enamel",18,v=np.r_[np.linspace(.53,.98,11)])
    m.lathe([(.004,.196),(.080,.190),(.150,.170),(.230,.130),(.296,.082),(.344,.040)],"enamel",18,v=np.linspace(.06,.47,6),open_=[.5,.5,.5,.6,.8,1.])
    m.frame = old


def cobra(m,pos,angle):
    """A die cast head on a bracket arm, with its eye on top."""
    d = np.array([np.sin(angle),0.,np.cos(angle)])
    foot = pos-d*1.25
    m.pose((foot[0],ASPHALT,foot[2]),turn(angle))
    H = pos[1]-ASPHALT
    footing(m)
    m.pipe([(0.,.86,0.),(0.,2.2,0.),(0.,H-.2,0.),(0.,H+.17,0.)],[.100,.083,.061,.057],"painted",12)
    m.lathe([(.060,H+.165),(.066,H+.170),(.064,H+.188),(.040,H+.206),(.004,H+.212)],"painted",12)
    for y in (H-.36,H-.24): m.pipe([(0.,y,0.),(0.,y+.034,0.)],.071,"zinc",12)
    arm = [(0.,H-.31,.03),(0.,H-.20,.16),(0.,H-.05,.38),(0.,H+.06,.62),(0.,H+.110,.86)]
    m.pipe(arm,[.034,.034,.032,.030,.029],"zinc",9)
    m.slab((0.,H-.29,.075),(.060,.155,.012),"zinc",axes=[[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]],bevel=.003)
    m.slab((-.0,1.30,-.090),(.11,.20,.010),"zinc",axes=[[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]],bevel=.003)
    # The head, from the slip fitter to the nose.
    s = np.array([-.455,-.40,-.375,-.33,-.24,-.08,.10,.22,.295,.335])
    w = np.array([.037,.039,.066,.125,.184,.212,.210,.186,.130,.052])
    top = np.array([.150,.152,.172,.196,.226,.241,.228,.198,.152,.100])
    low = np.array([.076,.076,.070,.056,.047,.046,.046,.046,.048,.060])
    a = np.linspace(0.,np.pi,13)
    ring = np.r_[np.sign(np.cos(a))*np.abs(np.cos(a))**.72,-.7,.7,1.]
    lift = np.r_[np.sin(a)**.80,.02,.02,0.]
    p = np.stack([ring[None]*w[:,None],low[:,None]+lift[None]*(top-low)[:,None]+H,np.repeat(s[:,None],16,1)+1.25],-1)
    n = m._normals(p,True)
    n = n*np.sign((n*(p-p.mean(1,keepdims=True))).sum(-1,keepdims=True)+1e-9)
    n[:,13:15] = [0.,-1.,0.]
    way = np.linspace(0.,1.,16)
    m._quads(p,n,np.broadcast_to([0.,0.,1.],p.shape),m.sheet.at("painted",np.repeat(((s+.455)/1.6+.2)[:,None],16,1),np.repeat(way[None],10,0)))
    m.lathe([(.043,H+.225),(.043,H+.284),(.038,H+.296),(.004,H+.300)],"glaze",10,shape=lambda q:q+[0.,0.,1.13])
    m.slab((0.,H+.094,1.25+.322),(.060,.030,.022),"zinc",bevel=.004)
    for i in (-1.,1.): m.bolt((i*.028,H+.158,1.25-.415),(0.,1.,0.),.008,.007,"zinc")


POLES = np.array([(-36.,-.65,4.),(-17.,-.65,-10.7),(-20.8,-.65,-20.7),(22.12,-.65,-20.5),(29.,-.65,-17.1)])


def insulator(m,at,sides=9):
    old = m.within(at)
    m.lathe([(.046,-.046),(.056,-.030),(.037,-.010),(.047,.004),(.045,.016),(.025,.030),(.026,.044),(.004,.054)],"glaze",sides)
    m.pipe([(0.,-.125,0.),(0.,-.03,0.)],.010,"scale",5,caps=False)
    m.frame = old


def line(m,thin):
    """Cedar poles, twelve hundred volts, the telephone, and what holds it up."""
    rng = np.random.default_rng(1951)
    tall = 6.38
    before = None
    for i,foot in enumerate(POLES):
        near = i in (1,2)
        h = np.linspace(0.,1.,9)
        lean = np.sin(np.pi*h)*rng.uniform(.03,.07)
        way = rng.uniform(0.,6.28)
        q = foot+np.c_[lean*np.cos(way),h*tall,lean*np.sin(way)]
        m.pose()
        m.pipe(q,mix(.168,.106,h),"cedar",13 if near else 9,v=(0.,2.))
        top = foot+UP*tall
        x = .106+.046
        m.slab(top+[x,-.33,0.],(1.82,.114,.090),("plank",(0.,1.),(.5,.78)),axes=[[0.,0.,-1.],[0.,1.,0.],[1.,0.,0.]],bevel=.006)
        m.bolt(top+[x+.046,-.33,0.],(1.,0.,0.),.018,.014,"scale",.034)
        for s in (-1.,1.):
            a,b = np.array([x+.050,-.345,s*.52]),np.array([.118,-.90,0.])
            m.slab(top+(a+b)*.5,(np.linalg.norm(a-b),.034,.007),"zinc",axes=upright(np.cross([1.,0.,0.],unit(a-b)),(1.,0.,0.)),bevel=.002)
            insulator(m,top+[x,-.33+.057+.125,s*.76],9 if near else 6)
        m.slab(top+[-.02,.0,.0],(.30,.040,.012),"zinc",axes=[[0.,1.,0.],[0.,0.,1.],[1.,0.,0.]],bevel=.003)
        insulator(m,top+[0.,.13+.125,0.],9 if near else 6)
        m.slab(foot+[.160,2.45,.0],(.075,.150,.003),"zinc",axes=[[0.,0.,-1.],[0.,1.,0.],[1.,0.,0.]],bevel=.001)
        for y in (1.31,1.50): m.pipe([foot+[0.,tall-y,0.],foot+[.145,tall-y,0.]],.011,"scale",5)
        if near:
            for k in range(9):
                y = 2.75+k*.36
                s = 1. if k%2 else -1.
                r = mix(.168,.106,y/tall)
                a = foot+[lean[4]*np.cos(way)*np.sin(np.pi*y/tall),y,lean[4]*np.sin(way)*np.sin(np.pi*y/tall)+s*(r-.01)]
                m.pipe([a,a+[0.,.008,s*.13],a+[0.,.034,s*.136]],.0085,"scale",5)
            m.slab(foot+[.02,1.6,.158],(2.6,.034,.018),"plank",axes=[[0.,1.,0.],[-1.,0.,0.],[0.,0.,1.]],bevel=.004)
        wires = [(x,-.33+.057+.125+.010,-.76),(0.,.265,0.),(x,-.33+.057+.125+.010,.76)]
        if before is not None and before[0]*foot[0]>0.:
            last = before+UP*tall
            for d in wires: wire(thin,last+d,top+d,.57+rng.uniform(-.03,.03),.0062)
            wire(thin,last+[.145,-1.31,0.],top+[.145,-1.31,0.],.83,.013)
            wire(thin,last+[.145,-1.50,0.],top+[.145,-1.50,0.],1.12,.0085)
        if top[0]>-10.: transformer(m,thin,top,rng)
        before = foot
    # A dead end and a corner each need a guy, or the wire pulls the pole over.
    for foot,way,out in ((POLES[1],(.963,.0,.268),3.1),(POLES[2],(-.36,0.,-.93),2.6),(POLES[3],(-.90,0.,-.44),2.7)):
        way = unit(np.array(way))
        a,b = foot+UP*(tall-.62)+way*.12,foot+way*out+UP*.05
        wire(thin,a,b,.012,.0055,4)
        m.pose()
        c = b+(a-b)*(1.75/np.linalg.norm(a-b))
        m.pipe([b,mix(b,c,.5)+UP*.01,c],[.019,.018,.018],"case",6)


def transformer(m,thin,top,rng):
    p = top+[0.,-1.03,.42]
    m.pose(p,turn(.3))
    m.lathe([(.004,-.500),(.232,-.500),(.252,-.488),(.256,-.470),(.256,.330),(.268,.334),(.268,.356),(.255,.362),(.190,.396),(.004,.412)],"painted",16,
        v=(.0,.10,.12,.14,.80,.82,.85,.87,.94,1.))
    for s in (-1.,1.):
        old = m.within((s*.10,.40,0.),turn(0.,0.,-s*.30))
        m.lathe([(.030,-.02),(.036,.02),(.026,.03),(.034,.05),(.024,.06),(.031,.08),(.018,.095),(.012,.13),(.004,.135)],"glaze",7)
        m.frame = old
        m.slab((0.,s*.24,-.285),(.10,.07,.06),"zinc",bevel=.004)
    for k in (-1.,0.,1.): m.pipe([(.255,.20,k*.10),(.305,.20,k*.10)],[.022,.016],"glaze",6)
    m.pose()
    wire(thin,p+[.10,.52,0.],top+[.152,-.20,.76],-.06,.004,6)
    for k in (-1.,1.): wire(thin,p+[.30,.20,k*.10],top+[.145,-1.31-.1*k,0.],.16,.006,6)


def wire(thin,a,b,sag,half,joints=22):
    """A strip that turns to the eye. The middle of a span swings."""
    f = np.linspace(0.,1.,joints+1)
    hang = 4.*f*(1.-f)
    q = np.asarray(a,float)+(np.asarray(b,float)-a)*f[:,None]-UP*(sag*hang)[:,None]
    strip(thin,q,np.full(joints+1,half),hang*.9*min(1.,abs(sag)),hang*0.,0.,np.ones(joints+1),STRIP)


# The apron and the far side of the lot.
def bollards(m):
    """Eight tarred posts. Two pairs still have their chain."""
    pins = []
    for i,x in enumerate(np.r_[WEST,EAST]):
        foot = np.array([x,ASPHALT,ROW[0]+x*ROW[1]])
        high = 1.073+.018*np.cos(x*4.)
        m.pose(foot,upright((.012*np.sin(x*9.),1.,.014*np.cos(x*7.)),(np.sin(x*3.),0.,np.cos(x*3.))))
        m.lathe([(.082,0.),(.079,.05),(.077,high-.030),(.0775,high-.012)],"bollard",12,v=(.0,.05/1.1,(high-.03)/1.1,(high-.012)/1.1))
        m.lathe([(.0775,high-.012),(.074,high-.006),(.071,high+.002),(.052,high+.017),(.028,high+.024),(.003,high+.025)],"concrete",12,v=(.60,.62,.66,.78,.88,.95))
        m.pose()
        pin = foot+UP*(high-.314)
        m.pipe([pin-[.104,0.,0.],pin+[.104,0.,0.]],.0095,"scale",6)
        for s in (-1.,1.):
            eye = arc((s*.118,0.,0.),.017,0.,2*np.pi,8,(0,1))+pin
            m.pipe(eye,.0055,"scale",4,caps=False)
        pins.append(pin)
    for a,b in ((0,1),(6,7)): chain(m,pins[a]+[.122,-.012,0.],pins[b]-[.122,.012,0.],1.32)


def chain(m,a,b,sag):
    f = np.linspace(0.,1.,60)
    q = a+(b-a)*f[:,None]-UP*(sag*f*(1.-f))[:,None]
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    n = int(round(way[-1]/.047))
    at = np.stack([np.interp(np.linspace(0.,way[-1],n+1),way,q[:,k]) for k in range(3)],-1)
    rng = np.random.default_rng(36)
    for i in range(n):
        d = unit(at[i+1]-at[i])
        side = unit(np.cross(d,[0.,0.,1.]))
        other = np.cross(d,side)
        t = (i%2)*np.pi*.5+rng.normal()*.16+.35
        x = side*np.cos(t)+other*np.sin(t)
        c = (at[i]+at[i+1])*.5
        link = [c+d*l+x*w for l,w in ((-.018,.0145),(.018,.0145),(.0305,.0),(.018,-.0145),(-.018,-.0145),(-.0305,.0),(-.018,.0145))]
        m.pipe(link,.0046,"scale",3,caps=False)


def barrier(m):
    """Rail of the kind that is on every county road, seen from its back."""
    rng = np.random.default_rng(586)
    shape = np.array([(.0,.155),(.030,.140),(.034,.105),(-.036,.050),(-.040,.0),(-.036,-.050),(.034,-.105),(.030,-.140),(.0,-.155)])
    n = np.gradient(shape,axis=0)
    n = unit(np.c_[n[:,1],-n[:,0]])
    m.pose()
    x = -40.+2.21*np.arange(17)
    dip = np.where(np.arange(17)==11,-.10,0.)+rng.normal(size=17)*.012
    out = np.where(np.arange(17)==11,-.16,0.)+rng.normal(size=17)*.010
    p = np.stack([np.repeat(x[:,None],9,1),.13+shape[None,:,1]*1.+dip[:,None],-58.55+shape[None,:,0]+out[:,None]],-1)
    normal = np.broadcast_to(np.c_[np.zeros(9),-n[:,1]*0.+n[:,1],-n[:,0]][None],p.shape)
    fold = 1.-np.abs(np.mod(x/1.2,2.)-1.)
    m._quads(p,normal,np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("zinc",np.repeat(fold[:,None],9,1),np.repeat(np.linspace(0.,1.,9)[None],17,0)))
    for i in range(16):
        a = np.array([-40.+2.21*i,ASPHALT,-58.66])
        tilt = unit(np.array([rng.normal()*.03,1.,rng.normal()*.03+(-.16 if i==11 else 0.)]))
        axes = upright(tilt)
        m.slab(a+tilt*.46,(.96,.150,.100),("plank",(.1,.8),(.1,.5)),axes=np.array([axes[1],-axes[0],axes[2]]),bevel=.006)
        m.slab(a+tilt*.74+[0.,0.,.075],(.34,.150,.055),("plank",(.1,.4),(.5,.9)),axes=np.array([axes[1],-axes[0],axes[2]]),bevel=.004)
        if i%2: m.slab(a+tilt*.86+[0.,0.,.150],(.085,.105,.022),("bollard",(.1,.5),(.80,.88)),bevel=.003)


def height_bars(m):
    """Nothing over eight feet gets into the lot. Something has tried."""
    top = 2.45
    posts = (-14.4,-12.6,-8.,-6.2,-4.4)
    for i,x in enumerate(posts):
        m.pose((x,ASPHALT,-49.28),upright((.010*np.sin(i*2.1),1.,.016*np.cos(i*3.7))))
        m.pipe([(0.,0.,0.),(0.,1.2,0.),(0.,top,0.)],[.079,.077,.076],"zinc",9)
        m.pipe([(0.,top-.21,0.),(0.,top+.004,0.)],[.080,.081],("bollard"),9,u=(.70,.90))
        for h in (0.,.51): m.pipe([(0.,top-h-.075,0.),(0.,top-h+.010,0.)],.088,"scale",9)
        for h in (0.,.51):
            a,b = np.array([.07,top-h-.035,0.]),np.array([1.80,top-h-.035,0.])
            if i==1 and h: b = np.array([1.70,.62,.10])		# This end has come out of its clamp.
            m.pipe([a,mix(a,b,.5)-UP*.018,b],.052,"zinc",8)
            m.pipe([mix(a,b,.42),mix(a,b,.58)],.0545,"bollard",8,u=(.62,.90),caps=False)
    m.pose()


def barricade(m,at,yaw):
    """An A-frame for the ditch, two boards, the back one plain."""
    m.pose(at,turn(yaw))
    m.slab((0.,.405,.090),(2.53,.280,.022),"barricade",("plank",(0.,1.),(.1,.5)),bevel=.003,bow=.012)
    m.slab((0.,.405,-.090),(2.44,.190,.022),("plank",(0.,1.),(.5,.9)),bevel=.003)
    for s in (-1.,1.):
        for k in (-1.,1.):
            a,b = np.array([s*.88,.640,k*.012]),np.array([s*.90,-.60,k*.345])
            d = unit(a-b)
            axes = np.array([d,unit(np.cross([1.,0.,0.],d))*k,[k,0.,0.]])
            axes[2] = np.cross(axes[0],axes[1])
            m.slab((a+b)*.5,(np.linalg.norm(a-b),.088,.038),("plank",(0.,.95),(.0,.2) if k>0. else (.7,.9)),axes=axes,bevel=.004)
        m.pipe([(s*.88-.055,.600,0.),(s*.88+.055,.600,0.)],.0075,"scale",6)
        for y in (.355,.455): m.bolt((s*.88,y,.102+.012*(1.-(.88/1.265)**2)),(0.,0.,1.),.011,.008,"scale",.018)


def wall_lamp(m):
    """An enamel shade over the panes. It points down and out."""
    aim = np.array([0.,-.78,-.626])
    m.pose((-.46,2.66,-2.02),upright(-aim,(0.,1.,0.)))
    m.lathe([(.166,.000),(.1695,.003),(.169,.008),(.164,.017),(.152,.038),(.134,.062),(.111,.085),(.086,.104),(.062,.116),(.046,.123),
        (.0425,.136),(.040,.166),(.0375,.186),(.031,.195),(.018,.199),(.003,.200)],"enamel",32,v=np.linspace(.51,.98,16))
    m.lathe([(.003,.118),(.040,.114),(.105,.080),(.144,.038),(.166,.000)],"enamel",32,v=np.linspace(.08,.47,5),open_=[.5,.5,.6,.8,1.])
    m.pose()
    top = np.array([-.46,2.66,-2.02])-aim*.19
    wall = np.array([-.46,3.02,-1.745])
    m.pipe([top,top-aim*.05+UP*.03,(-.46,2.99,-1.905),(-.46,3.022,-1.83),wall],.0125,"painted",8)
    m.pipe([wall-[0.,0.,.012],wall+[0.,0.,.03]],.052,"zinc",12)


# What floats. The origin is the waterline.
def float_(m,x,z,rng,weight):
    """Everything from here on moves together, about a point on the water."""
    m.pivot = (x,z)
    m.data = (rng.random(),weight)


def sawn(m,at,axes,size,row,rng,broken=None):
    """A crate board: one of the five on the sheet. A broken one ends in teeth."""
    v = (row/5.+.004,(row+1)/5.-.004)
    back = (3,4,0,4,3)[row]		# Nobody prints the inside.
    if broken is None:
        m.slab(at,size,("boards",(0.,1.),v),("boards",(0.,1.),(back/5.+.004,(back+1)/5.-.004)),axes=axes,bevel=.0018)
        return
    n = 7
    ends = np.clip(broken+np.cumsum(rng.normal(size=n))*.045+rng.uniform(-.03,.07,n),.12,.93)
    teeth = ends+rng.uniform(.012,.075,n)
    old = m.within(at,axes)
    L,W,T = size
    def face(p,normal,edge=0.):
        """A flat piece, by its corners as shares of the length and the height."""
        p = np.array(p,float)
        r = v if normal[2]>=0. else (back/5.+.004,(back+1)/5.-.004)
        m.put((p-[.5,.5,0.])*[L,W,T*.5],np.repeat([normal],len(p),0),np.repeat([[1.,0.,0.]],len(p),0),
            m.sheet.at("boards",p[:,0],mix(r[0],r[1],p[:,1]+edge*p[:,2])),[(0,i,i+1) for i in range(1,len(p)-1)])
    for i,(e,t) in enumerate(zip(ends,teeth)):
        a,b,c = i/n,(i+1)/n,(i+.3+.4*rng.random())/n
        for z in (-1.,1.): face([(0.,a,z),(e*.5,a,z),(e,a,z),(t,c,z),(e,b,z),(e*.5,b,z),(0.,b,z)],(0.,0.,z))
        for p,q in (((e,a),(t,c)),((t,c),(e,b))):
            way = unit(np.array([(q[1]-p[1])*W,-(q[0]-p[0])*L,0.]))
            face([(*p,-1.),(*q,-1.),(*q,1.),(*p,1.)],way)
        for y,o in ((a,ends[i-1] if i else 0.),(b,ends[i+1] if i<n-1 else 0.)):
            if e>o: face([(o,y,-1.),(e,y,-1.),(e,y,1.),(o,y,1.)],(0.,-1. if y==a else 1.,0.),.02 if y==a else -.02)
    face([(0.,0.,-1.),(0.,1.,-1.),(0.,1.,1.),(0.,0.,1.)],(-1.,0.,0.))
    m.frame = old


def crate(m,rng):
    at = np.array([-1.04,.010,-6.8])
    float_(m,at[0],at[2],rng,1.)
    m.pose(at,turn(-.36,.155,.115))
    L,W,H,T = .80,.50,.345,.013
    eye = np.eye(3)
    back = np.array([[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]])
    ends = {1.:np.array([[0.,0.,-1.],[0.,1.,0.],[1.,0.,0.]]),-1.:np.array([[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]])}
    rows = (-.118,.0,.118)
    # Front. The top board with the name on it is cracked through.
    sawn(m,(0.,rows[0],W*.5),eye,(L,.098,T),0,rng)
    sawn(m,(0.,rows[1],W*.5),eye,(L,.098,T),1,rng)
    sawn(m,(0.,rows[2],W*.5),eye,(L,.098,T),2,rng,.66)
    a = turn(.18,.10,-.62)
    sawn(m,np.array([L*.5-.075,rows[2]-.075,W*.5+.024]),-np.array([[1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]])@a,(.30,.098,T),4,rng,.8)
    for k,y in enumerate(rows): sawn(m,(0.,y,-W*.5),back,(L,.098,T),(3,4,0)[k],rng)
    for s in (-1.,1.):
        for k,y in enumerate(rows):
            if s<0. and k==2: continue
            m.slab((s*(L*.5-.022),y,0.),(W-T,.098,.019),("boards",(.1,.72),((k+3)%5/5.+.004,((k+3)%5+1)/5.-.004)),axes=ends[s],bevel=.002)
        for d in (-1.,1.):
            m.slab((s*(L*.5-.050),0.,d*(W*.5-.026)),(H,.036,.036),("plank",(.1,.4),(.3,.4)),axes=[[0.,1.,0.],[-1.,0.,0.],[0.,0.,1.]],bevel=.003)
        m.slab((s*(L*.5-.014),rows[2]+.030,0.),(W+.004,.030,.011),("plank",(.3,.7),(.6,.7)),axes=ends[s],bevel=.002)
    for z in (-.18,-.06,.06,.18): sawn(m,(0.,-.172,z),[[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]],(L,.098,.010),3,rng)
    m.slab((L*.5-.022+.0112,rows[1]+.020,.060),(.190,.132,.0008),"paper",axes=ends[1.]@turn(0.,0.,0.),bevel=.0002,bow=.004)
    # Two hoops of flat wire that rusted through.
    m.pipe([(-.30,rows[2]+.050,W*.5+.008),(-.30,rows[0]-.05,W*.5+.008)],.0016,"scale",3,caps=False)
    m.pipe([(.30,rows[1]+.050,W*.5+.008),(.30,rows[0]-.05,W*.5+.008),(.302,rows[0]-.09,W*.5+.03)],.0016,"scale",3,caps=False)


def apples(m,rng):
    """Four parts of an apple in five are under the water."""
    shape = [(.004,-.66),(.30,-.88),(.62,-.80),(.90,-.44),(1.,.02),(.90,.52),(.62,.86),(.34,.86),(.16,.66),(.004,.60)]
    for i in range(18):
        x,z = rng.uniform(-.30,.30),rng.uniform(-.17,.17)
        if i>6:
            trail = (i-6)*.19
            x += rng.uniform(-.16,.24)-trail*.58
            z += .35+trail
        c,s = np.cos(-.36),np.sin(-.36)
        x,z = -1.04+x*(c if i<=6 else 1.)+z*(s if i<=6 else 0.),-6.8+z
        float_(m,x,z,rng,.25)
        r = rng.uniform(.036,.046)
        up = unit(np.array([rng.normal()*.8,rng.uniform(-.2,1.),rng.normal()*.8]))
        m.pose((x,r*rng.uniform(-.52,-.18),z),upright(up,rng.normal(size=3)))
        lobes = rng.uniform(0.,6.28)
        def dented(p):
            a = np.arctan2(p[...,2],p[...,0])
            return p*(1.+.035*np.cos(5*a+lobes)+.05*np.cos(a+lobes*3.))[...,None]*[1.,1.,1.]
        m.lathe([(a*r,b*r*.92) for a,b in shape],"fruit",12,shape=dented,hard=-1.)
        m.pipe([(0.,r*.52,0.),(.003,r*.80,.001),(.008,r*1.12,.002)],[.0016,.0013,.0017],"bark",3,caps=False)


def leaf_mats(m,rng):
    """Leaves lie flat on the water. Their edges have curled up a little, and
    the water climbs to meet them."""
    for x0,z0 in ((-3.1,-5.7),(-4.88,-8.1),(1.94,-6.92),(-6.55,-.16),(-6.95,1.99),(.03,11.86),(.75,13.88),(-4.591,-21.027),(2.537,-20.419)):
        wide = 1. if z0>-20. else .7
        for k in range(27):
            far = rng.uniform(.30,1.40)*wide
            x,z = x0+rng.uniform(-.68,.68)*far,z0+rng.uniform(-.24,.24)*far*1.3
            float_(m,x,z,rng,.05)
            leaf(m,(x,rng.uniform(.0015,.0045),z),rng.uniform(.075,.128),rng,rng.uniform(.002,.013))


def leaf(m,at,long,rng,curl,tilt=.0):
    m.pose(at,turn(rng.uniform(0.,6.28),rng.normal()*tilt,rng.normal()*tilt))
    s = np.array([0.,.20,.50,.80,1.])
    w = long*.29*np.sin(np.pi*np.clip(s*.94+.05,0.,1.))**.85*(1.12-.35*s)
    torn = np.ones((5,2))
    if rng.random()<.45: torn[rng.integers(1,4),rng.integers(0,2)] = rng.uniform(.25,.6)
    cup = curl*(.4+.6*rng.random())
    bend = rng.normal()*.10
    P,U = [],[]
    for i in range(5):
        for j,side in enumerate((-1.,0.,1.)):
            e = 1. if j==1 else torn[i,0 if j==0 else 1]
            y = cup*abs(side)*e+curl*.9*(2.*s[i]-1.)**2*rng.uniform(.6,1.2)
            P.append((long*(s[i]-.5),y,side*w[i]*e+bend*long*(s[i]-.5)**2))
            U.append((s[i],.5-.46*side*e*w[i]/(long*.29)))
    P = np.array(P).reshape(5,3,3)
    n = m._normals(P)
    n = n*np.sign(n[...,1:2]+1e-9)
    U = np.array(U).reshape(5,3,2)
    m._quads(P,n,np.broadcast_to([1.,0.,0.],P.shape),m.sheet.at("leaf%d"%rng.integers(0,4),U[...,0],U[...,1]))


def branches(m,rng):
    """Down out of the two trees tonight, spurs and all."""
    for x,z,yaw,long in ((-5.74,-8.42,-.63,1.62),(-6.99,1.72,.45,.93),(-.78,11.8,.29,1.43),(-4.284,-21.161,-.133,1.27)):
        float_(m,x,z,rng,.6)
        m.pose((x,0.,z),turn(yaw))
        q = np.array([-long*.46,.010,0.])
        d = np.array([1.,.02,0.])
        line_,r = [q],[.031*long**.5]
        for i in range(8):
            d = unit(d+[.5,-q[1]*2.5+rng.normal()*.16,-q[2]*1.6+rng.normal()*.40])
            q = q+d*long/8.
            line_.append(q); r.append(r[0]*(1.-.105*(i+1)))
        m.pipe(line_,np.array(r)*(1.+.12*rng.normal(size=9)),"bark",7)
        m.pipe([line_[0]-unit(line_[1]-line_[0])*.002,line_[0]],r[0]*.93,"boards",7,u=(.4,.41),v=(.62,.78))
        for i in range(1,8):
            for _ in range(rng.integers(1,3)):
                side = 1. if rng.random()<.5 else -1.
                a = unit(np.array([rng.uniform(.2,.9),rng.uniform(-.1,.55),side*rng.uniform(.5,1.)]))
                p = np.array(line_[i])
                far = rng.uniform(.10,.44)*(1.-.07*i)*long**.5
                twig = [p]
                for k in range(4):
                    a = unit(a+[rng.normal()*.22,-.10-p[1]*.4,rng.normal()*.22])
                    p = p+a*far/4.
                    twig.append(p)
                m.pipe(twig,np.linspace(min(r[i]*.55,.0085),.0016,5),"bark",4,caps=False)
                if rng.random()<.6:
                    spur = [twig[2],twig[2]+unit(a+rng.normal(size=3)*.8+UP*.4)*far*.30]
                    m.pipe(spur,[.0032,.0014],"bark",3,caps=False)
        for _ in range(5):
            i = rng.integers(3,8)
            keep = m.frame
            c = np.array(line_[i])+[rng.normal()*.08,.012,rng.normal()*.10]
            leaf(m,c@keep[0]+keep[1],rng.uniform(.07,.11),rng,.014,.35)
            m.frame = keep


def main():
    sheet = lot_paint.sheet()
    if "--keep-sheet" not in sys.argv: sheet.save("lot")
    works,thin,drift = Mesh(sheet),Thin(),Mesh(sheet)
    window = np.array([-.3,0.,-1.7])
    at = np.array([-7.63,ASPHALT,-7.72])
    drum(works,at,(.017,.998,-.052),window-at*[1.,0.,1.],.25,[(.55,.60,.022,.13,.16),(-1.9,.35,.030,.2,.2)],.012)
    flasher(works)
    at = np.array([-5.43,ASPHALT,-9.18])
    drum(works,at,(.146,.998,.126),window-at*[1.,0.,1.],.455,[(-.35,.83,.055,.15,.13),(.7,.42,.018,.1,.2)],.035)
    gauge(works)
    swan(works,LAMP,1.23)
    cobra(works,np.array([-13.,3.8,3.65]),2.42)
    cobra(works,np.array([15.6,4.2,-12.]),-1.27)
    cobra(works,np.array([-.79,3.697,16.408]),2.49)
    line(works,thin)
    bollards(works)
    barrier(works)
    height_bars(works)
    barricade(works,np.array([-11.,0.,-.97]),.70)
    wall_lamp(works)
    works.shade(.9,40,ASPHALT)
    works.drown(-.64)		# The yard is walked now, so its feet are seen.
    # The third drum is off its foot. The air in it holds the closed end up.
    rng = np.random.default_rng(24716)
    float_(drift,-6.62,-8.52,rng,1.)
    drum(drift,np.array([-6.99,.085,-8.23]),(.77,.215,-.61),(.10,1.,.25),.09,[(.25,.62,.075,.16,.17),(-.7,.30,.03,.12,.12)],.02,False)
    crate(drift,rng)
    apples(drift,rng)
    leaf_mats(drift,rng)
    branches(drift,rng)
    drift.pivot = (0.,0.)
    drift.shade(.35,40,-.02)
    drift.drown(-.045)
    write(STORM/"lot.glb",[("LotWorks",works),("LotDrift",drift)],[("LotWires",thin)])


if __name__=="__main__": main()
