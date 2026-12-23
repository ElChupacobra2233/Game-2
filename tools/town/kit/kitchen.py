"""Kit's kitchen: game/town/kit/kitchen.glb with its two sheets.

    python tools/town/kit/kitchen.py [--draft] [--look [view ...]]

Metres, y up, in the coordinates of game/town/kit/place.gd. What moves is made
about its own pivot (see PLACED). Colour: sRGB with roughness in alpha. Relief:
normal x and y, openness, metal. Vertex colour: a linear tint, and in its alpha
how open a point lies. UV2.x is 1 on an arris that hands have rubbed.
"""
import sys,time
from math import pi
import numpy as np
from kitchen_shapes import *
import kitchen_paint
from car_shop import Shadow,ship

OUT = ROOT/"game"/"town"/"kit"
BUILD = ROOT/"build"/"town"/"kit"/"models"
F = .40
DECK = .36
W0,W1,Z0,Z1 = -12.65,-8.46,-1.70,1.70       # The room, inside.
TOP = F+2.45
TABLE = np.array([-10.9,F,.55])
STOVE = np.array([-9.42,F,-1.36])
WORN = (.80,.72,.60)        # What paint leaves at an arris.
PLACED = dict(ChairOne=(-9.98,F,.52),ChairTwo=(-11.62,F,.55),Blanket=(-11.62,F,.55),CupTwo=(-11.62,F,.55),
    Cup=(TABLE[0]+.31,F+.75,TABLE[2]-.16),Tea=(TABLE[0]+.31,F+.75,TABLE[2]-.16),Pencil=(TABLE[0]+.10,F+.7665,TABLE[2]+.19),
    KeyExchange=(TABLE[0]+.17,F+.756,TABLE[2]-.07),KeyHouse=(-7.99,DECK+.006,-.86))
flat = lambda m: m.turn("x",-90)        # From the XY plane on to the table.


def ease(m,f): return m.like(m.p+f(m.p),m.n)


# The room. ---------------------------------------------------------------------
WALK = [((-8.5,.95),(-9.2,.30)),((-9.2,.30),(-9.42,-.80)),((-9.42,-.85),(-11.1,-.80)),((-9.3,.2),(-9.95,.15))]


def walked(x,z):
    p = np.stack([x,z],-1)
    best = np.zeros(np.shape(x))
    for (a,b),s in zip(WALK,(1.,1.,.85,.7)):
        a,b = np.array(a),np.array(b)
        t = np.clip(((p-a)@(b-a))/((b-a)@(b-a)),0,1)
        d = np.linalg.norm(p-a-t[...,None]*(b-a),axis=-1)
        best = np.maximum(best,s*smooth(.46,.12,d))
    return best


def floor(s):
    t = .2286
    rng = np.random.default_rng(4)
    slow = lumps(8,.9)
    for i in range(int(np.ceil((W1-W0)/t))):
        for j in range(int(np.ceil((Z1-Z0)/t))):
            x0,z0 = W0+i*t,Z0+j*t
            x1,z1 = min(x0+t,W1),min(z0+t,Z1)
            if x1-x0<.004 or z1-z0<.004: continue
            if z1<-1.12 and x1<-10.2: continue
            w = float(walked(np.array(x0+t/2),np.array(z0+t/2)))
            col = int(rng.integers(4)); row = 2*((i+j)%2)+(1 if w+rng.normal()*.16>.52 else 0)
            u,v = np.meshgrid(np.linspace(0,1,3),np.linspace(0,1,3),indexing="ij")
            x,z = x0+(x1-x0)*u,z0+(z1-z0)*v
            q = np.stack([x,np.full(x.shape,F),z],-1)
            ww = walked(x,z)
            edge = np.minimum.reduce([x-W0,W1-x,z-Z0,Z1-z])
            dirt = .52+.48*smooth(-.02,.26,edge)
            k = (.86+.10*slow(q))*dirt*(1.-.20*ww*(row%2==1))
            tone = k[...,None]*np.array([1.,.97,.90])**(1.+1.5*(1-dirt))[...,None]
            a,b = u*(x1-x0)/t,v*(z1-z0)/t
            if rng.random()<.5: a,b = 1-a,1-b
            m = skin(q,np.broadcast_to([0,1.,0],q.shape),np.ones(u.shape),np.stack([(col+.004+.992*a)/4,(row+.004+.992*b)/4],-1))
            m.tone = np.clip(tone.reshape(-1,3),0,1)
            s.add("Room",m,"floor","unit")


def plane(s,node,patch,rects,world,at,tone=None,step=.42):
    """Rectangles of a wall in its own plane. World turns them into the room."""
    for x0,x1,y0,y1 in rects:
        nx,ny = max(1,int(np.ceil((x1-x0)/step))),max(1,int(np.ceil((y1-y0)/step)))
        u,v = np.meshgrid(np.linspace(x0,x1,nx+1),np.linspace(y0,y1,ny+1),indexing="ij")
        q = np.stack([u,v,np.zeros(u.shape)],-1)
        m = skin(q,np.broadcast_to([0,0,1.],q.shape),np.ones(u.shape),np.stack([u,v],-1))
        m = world(m)
        if tone is not None: m.tone = np.clip(tone(m.p),0,1)
        s.add(node,m,patch,"uv",at=at)


def holes(x0,x1,y0,y1,cuts):
    """What is left of a wall round its openings."""
    xs = sorted({x0,x1,*[c for h in cuts for c in h[:2]]}); ys = sorted({y0,y1,*[min(y1,max(y0,c)) for h in cuts for c in h[2:]]})
    out = []
    for a,b in zip(xs[:-1],xs[1:]):
        for c,d in zip(ys[:-1],ys[1:]):
            if d-c>1e-6 and not any(h[0]<(a+b)/2<h[1] and h[2]<(c+d)/2<h[3] for h in cuts): out.append((a,b,c,d))
    return out


WALLS = dict(
    north=(lambda m: m.move(z=Z0),W0,W1,[]),
    south=(lambda m: m.turn("y",180).move(z=Z1),-W1,-W0,[(10.5,11.4,1.40,2.37)]),
    west=(lambda m: m.turn("y",90).move(x=W0),-Z1,-Z0,[]),
    east=(lambda m: m.turn("y",-90).move(x=W1),Z0,Z1,[(-1.,-.1,DECK+1.,DECK+2.1),(.5,1.4,F-.05,DECK+2.1)]))


def grease(p):
    """What frying and smoke have left, and the damp of the corners."""
    d = np.hypot(p[:,0]-STOVE[0],(p[:,1]-F-1.35)*.7)
    k = .42*np.exp(-(d/.62)**2)*smooth(-.9,-1.6,p[:,2])
    low = lumps(21,1.3)(p)
    corner = np.minimum.reduce([p[:,0]-W0,W1-p[:,0],p[:,2]-Z0,Z1-p[:,2]]) if False else 0.
    up = .16*smooth(TOP-.5,TOP,p[:,1])
    k = 1.-np.clip(k+up+.05*low+.04,0,.7)
    return np.c_[k,k**1.12,k**1.45]


def mould(s,points,x0,x1,world,patch="gloss",r=.0015,wear=WORN,tint=(1,1,1),node="Room",y=0.,caps="both"):
    m = world(H.run(points,x0,x1,r,caps=caps,inner=9.).move(y=y))
    s.add(node,m,patch,"box",grain="x" if np.ptp(m.p[:,0])>np.ptp(m.p[:,2]) else "z",wear=wear,tint=tint)


SKIRT = [(0,0),(.018,0),(.018,.105),(.011,.122),(.010,.135),(0,.138)]
CAP = [(0,-.034),(.012,-.032),(.014,-.006),(.031,-.002),(.032,.012),(.014,.016),(0,.018)]
CORNICE = [(0,-.055),(.010,-.052),(.016,-.030),(.038,-.012),(.044,0),(0,0)]


def room(s):
    floor(s)
    shift = dict(north=.13,south=.77,west=1.21,east=.45)
    for name,(world,x0,x1,cuts) in WALLS.items():
        plane(s,"Room","bead",holes(x0,x1,F,F+.98,cuts),world,(shift[name]*1.3,F),grease)
        plane(s,"Room","paper",holes(x0,x1,F+.98,TOP,cuts),world,(shift[name],F+.98),grease)
        a = [x0,x1]
        door = [c for c in cuts if c[2]<F]
        win = [c for c in cuts if c[2]>=F]
        spans = [(x0,door[0][0]-.09),(door[0][1]+.09,x1)] if door else [(x0,x1)]
        for b,c in spans:
            if name=="north": parts = [(-10.13,-9.80),(-9.04,W1)]
            else: parts = [(b,c)]
            for d,e in parts: mould(s,SKIRT,d,e,world,y=F,caps="both")
            w = [q for q in win if b<q[0]<c]
            rail = [(b,w[0][0]-.09),(w[0][1]+.09,c)] if w and w[0][2]<F+1.05 else [(b,c)]
            for d,e in rail: mould(s,CAP,d,e,world,y=F+.985)
        mould(s,CORNICE,x0,x1,world,y=TOP,caps="")
    # Ceiling, nine sheets of plaster, one of them wet.
    for i in range(3):
        for j in range(3):
            x0,z0 = W0+i*(W1-W0)/3,Z0+j*(Z1-Z0)/3
            u,v = np.meshgrid(np.linspace(0,1,4),np.linspace(0,1,4),indexing="ij")
            q = np.stack([x0+u*(W1-W0)/3,np.full(u.shape,TOP),z0+v*(Z1-Z0)/3],-1)
            m = skin(q,np.broadcast_to([0,-1.,0],q.shape),np.ones(u.shape),np.stack([u,v],-1))
            d = np.hypot(q[...,0]-STOVE[0],q[...,2]-STOVE[2]).reshape(-1)
            k = .95-.42*np.exp(-(d/.9)**2)-.10*smooth(.4,0.,np.minimum.reduce([q[...,0]-W0,W1-q[...,0],q[...,2]-Z0,Z1-q[...,2]]).reshape(-1))
            m.tone = np.c_[k,k**1.1,k**1.35]
            s.add("Room",m,"stain" if (i,j)==(0,1) else "ceiling","unit")
    window(s,.90,1.10,lambda m: WALLS["east"][0](m.move(x=-.55,y=DECK+1.55)))
    window(s,.90,.97,lambda m: WALLS["south"][0](m.move(x=10.95,y=1.885)),shade=.30)
    doorframe(s)
    # A strip of the paper has come loose beside the south window.
    def curl(u,v):
        t = np.maximum(0.,1.-v)*.26
        b = np.maximum(0.,t-.05)/.045
        return ((u-.5)*.17+.012*(1-v)*np.sin(u*3),TOP-.06-np.where(b>0,.05+.045*np.sin(np.minimum(b,3.6)),t),.0015+np.where(b>0,.045*(1-np.cos(np.minimum(b,3.6))),0)+.004*np.sin(u*5)*(1-v))
    for flip in (False,True):
        g = grid(curl,4,14,flip,uv=lambda u,v:(u*.17+.4,v*.26+1.1))
        s.add("Room",g.like(g.p+g.n*(.0004),g.n).turn("y",90).move(x=W0,z=.98),"paper","uv",at=(0,0),tint=(.9,.86,.75) if not flip else (.78,.70,.55))


def window(s,w,h,world,shade=0.):
    g = lambda m,grain=None,tint=(1,1,1),patch="gloss",wear=WORN: s.add("Room",world(m),patch,"box",grain=grain,tint=tint,wear=wear)
    d = .12
    # Lining of the opening.
    for x in (-1,1): g(box(.018,h,d,.001).move(x=x*(w/2-.009),z=-d/2),"y")
    g(box(w,.018,d,.001).move(y=h/2-.009,z=-d/2))
    g(box(w,.022,d,.001).move(y=-h/2+.011,z=-d/2))
    # Casing, sill, apron.
    for x in (-1,1): g(box(.088,h+.015,.019,.0025,2).move(x=x*(w/2+.040),y=-.0075,z=.0095),"y")
    g(box(w+.20,.095,.022,.0025,2).move(y=h/2+.0475,z=.011))
    g(box(w+.225,.014,.032,.003,2).move(y=h/2+.102,z=.016))
    g(box(w+.22,.024,.085,.005,2).move(y=-h/2-.004,z=.0175))
    g(box(w+.16,.070,.016,.002).move(y=-h/2-.051,z=.008))
    iw,ih = w-.036,h-.040
    mid = .012
    # Two sashes. The upper one stands behind.
    for low,z in ((True,-.042),(False,-.078)):
        y0,y1 = (-ih/2,mid+.018) if low else (mid-.018,ih/2)
        st,t = .042,.030
        H_ = y1-y0; cy = (y0+y1)/2
        for x in (-1,1): g(box(st,H_,t,.002).move(x=x*(iw/2-st/2),y=cy,z=z),"y")
        g(box(iw-2*st,.060 if low else .036,t,.002).move(y=y0+(.030 if low else .018),z=z))
        g(box(iw-2*st,.036 if low else .042,t,.002).move(y=y1-(.018 if low else .021),z=z))
        g(box(.016,H_-.08,.024,.004).move(y=cy,z=z),"y")
        b0,b1 = y0+(.060 if low else .036),y1-(.036 if low else .042)
        for x in (-1,1):
            a,b = (.008,iw/2-st) if x>0 else (-iw/2+st,-.008)
            p = np.array([[a,b0,z],[b,b0,z],[b,b1,z],[a,b1,z]])
            m = Mesh(p,np.tile([0,0,1.],(4,1)),[(0,1,2),(0,2,3)],1.,[[0,0],[1,0],[1,1],[0,1]])
            s.add("Panes",world(m),"pane","unit",surface="glass")
            # Putty and bead round each pane.
            for sx,sy,cx,yy in ((b-a,.007,(a+b)/2,b0+.0035),(b-a,.007,(a+b)/2,b1-.0035)): g(box(sx,sy,.022,.0025).move(x=cx,y=yy,z=z))
            for xx in (a+.0035,b-.0035): g(box(.007,b1-b0,.022,.0025).move(x=xx,y=(b0+b1)/2,z=z),"y")
    # Stops, and the lock on the meeting rails.
    for x in (-1,1): g(box(.013,ih,.014,.002).move(x=x*(iw/2-.0065),z=-.018),"y")
    lock = join([lathe([(0,0),(.013,0),(.013,.006),(.006,.010),(0,.010)],14,.001),tube([(0,.009,0),(.012,.012,.004),(.030,.013,.010)],[.005,.004,.0055],n=6)]).move(y=mid+.018,z=-.045)
    s.add("Room",world(lock),"brass","uv",tint=(.6,.55,.5))
    for x in (-1,1):
        lift = tube([(-.022,0,.0),(-.018,.0,.012),(.018,0,.012),(.022,0,0)],.0045,.003,6).move(x=x*iw*.26,y=-ih/2+.030,z=-.028)
        s.add("Room",world(lift),"brass","uv",tint=(.6,.55,.5))
    if shade:
        # A roller blind, stopped a hand below the lintel.
        y = h/2-.045
        roll = lathe([(0,-iw/2+.02),(.016,-iw/2+.02),(.016,iw/2-.02),(0,iw/2-.02)],14,.002,axis="x")
        s.add("Room",world(roll.move(y=y,z=.018)),"gloss","uv",tint=(.80,.70,.48))
        wave = lambda u,v:((u-.5)*(iw-.05),y+.004-v*shade,.034+.0022*np.sin(u*9+v*2)*v+.003*np.sin(u*4.)*v)
        for flip in (False,True):
            m = grid(wave,10,6,flip,uv=lambda u,v:(u*.8,v*shade))
            s.add("Room",world(m.like(m.p+m.n*.0004,m.n)),"towel","uv",tint=(.86,.74,.50),at=(.0,-.45),scale=4.)
        s.add("Room",world(box(iw-.05,.022,.007,.002).move(y=y-shade+.006,z=.036)),"gloss",tint=(.8,.7,.48))
        ring = tube([(.0,y-shade-.002,.036),(.001,y-shade-.05,.037)],.0009,n=4)
        loop = tube([(.011*np.sin(a),y-shade-.061+.011*np.cos(a),.037) for a in np.arange(12)*pi/6],.0016,n=5,closed=True)
        s.add("Room",world(join([ring,loop])),"cloth","uv",tint=(.8,.75,.6))


def doorframe(s):
    world = WALLS["east"][0]
    g = lambda m,grain=None,tint=(1,1,1),wear=WORN,patch="gloss": s.add("Room",world(m),patch,"box",grain=grain,tint=tint,wear=wear)
    y0,y1 = F,DECK+2.1
    h = y1-y0
    hand = lambda p: (1.-.45*np.exp(-((p[:,1]-F-1.0)/.30)**2))[:,None]*np.array([1.,.97,.9])
    for x,side in ((.5,-1),(1.4,1)):
        g(box(.014,h,.12,.0015).move(x=x+side*(-.007),y=(y0+y1)/2,z=-.06),"y")
        g(box(.013,h-.014,.036,.0015).move(x=x+side*(-.0205),y=(y0+y1)/2-.007,z=-.090),"y")
        m = box(.088,h+.0,.020,.003,2,cut=(0,8,0)).move(x=x+side*.040,y=(y0+y1)/2,z=.010)
        g(m.shade(hand) if side<0 else m,"y")
        g(box(.094,.15,.026,.003,2).move(x=x+side*.040,y=y0+.075,z=.013),"y")
    g(box(.90,.014,.12,.0015).move(x=.95,y=y1-.007,z=-.06))
    g(box(.872,.013,.036,.0015).move(x=.95,y=y1-.0205,z=-.090))
    g(box(1.09,.095,.022,.003,2).move(x=.95,y=y1+.0475,z=.011))
    g(box(1.115,.014,.032,.003,2).move(x=.95,y=y1+.102,z=.016))
    # The sill, hollowed by feet.
    sill = box(.90,.022,.135,.006,2,cut=(8,0,0)).move(x=.95,y=F+.002,z=-.055)
    sill = ease(sill,lambda p: np.c_[p[:,0]*0,-.006*np.exp(-((p[:,0]-.95)/.24)**2)*(p[:,1]>F),p[:,0]*0])
    s.add("Room",world(sill),"wood","box",grain="z",tint=(.72,.68,.62),wear=(1.,.95,.85))


def switch(s):
    world = lambda m: WALLS["east"][0](m.move(x=.25,y=F+1.22))
    pl = loft(.070,.115,.006,[(0,0),(0,.004,.003),(-.006,.0065),(-.012,.007)],3,.002,2)
    s.add("LightSwitch",world(pl),"plastic",tint=(.80,.70,.50),wear=(.6,.5,.4))
    s.add("LightSwitch",world(loft(.012,.025,.001,[(0,0),(0,.0072)],1,0,1).move()),"rubber")
    lever = tube([(0,0,.004),(0,-.006,.013),(0,-.009,.019)],[.0040,.0036,.0030],[.0050,.0045,.0036],8,power=.6)
    s.add("LightSwitch",world(lever),"plastic",tint=(.72,.62,.45))
    for y in (-.030,.030): s.add("LightSwitch",world(screw(.0032).move(y=y,z=.0066)),"brass",tint=(.6,.55,.5))


def screw(r=.004):
    return join([lathe([(r,0),(r*.9,r*.35),(r*.5,r*.62),(0,r*.68)],10,.0004,axis="y").turn("x",90),box(r*1.5,r*.24,r*.2,0,1).move(z=r*.68)])


# Counter. ----------------------------------------------------------------------
def leaf(w,h,world,s,node="Counter",tint=(1,1,1),flat_=False):
    """A cabinet door: a frame with a sunk panel, or a plain drawer front."""
    if flat_:
        s.add(node,world(loft(w,h,.003,[(0,0),(0,.013),(-.010,.019),(-.02,.019)],1,.002,2)),"gloss","box",wear=WORN,tint=tint); return
    st = .055
    for x in (-1,1): s.add(node,world(box(st,h,.019,.0025,2).move(x=x*(w-st)/2,z=.0095)),"gloss","box",grain="y",wear=WORN,tint=tint)
    for y in (-1,1): s.add(node,world(box(w-2*st,st,.019,.0025,2,"Xx").move(y=y*(h-st)/2,z=.0095)),"gloss","box",wear=WORN,tint=tint)
    s.add(node,world(loft(w-2*st+.002,h-2*st+.002,.001,[(0,.004),(0,.0065),(-.014,.012),(-.02,.012)],1,.001,1)),"gloss","box",grain="y",wear=WORN,tint=tint)


def pull(w=.07):
    return tube(H.curve([(-w/2,0,0),(-w/2+.004,0,.016),(-w*.2,0,.024),(w*.2,0,.024),(w/2-.004,0,.016),(w/2,0,0)],2),.0045,.0032,6,ends=False)


def counter(s):
    x0,x1 = -12.02,-10.13
    fz = -1.105
    c = lambda m,patch="gloss",mode="box",**k: s.add("Counter",m,patch,mode,**{**dict(wear=WORN if patch=="gloss" else None),**k})
    mid = (x0+x1)/2
    # Carcass: face frame, end panel, toe board.
    c(box(x1-x0,.10,.015,.001).move(mid,F+.05,-1.165),tint=(.35,.32,.28))
    c(box(.018,.765,.575,.002).move(x1-.009,F+.4825,-1.4125),grain="y")
    c(box(.018,.10,.52,.002).move(x1-.009,F+.05,-1.43),grain="y",tint=(.6,.55,.5))
    c(box(x1-x0,.765,.018,.001).move(mid,F+.4825,fz-.009))
    n = 4
    w = (x1-x0-.03)/n
    for i in range(n):
        cx = x0+.015+w*(i+.5)
        sinkside = i in (1,2)
        open_ = np.radians([0,0,2.2,0][i])
        def world(m,cx=cx,a=open_):
            hinge = np.array([-w/2,0,0])
            return m.turn("y",-np.degrees(a),hinge).move(cx,0,fz)
        tone = [(1,1,1),(.96,.95,.92),(.93,.92,.88),(1,.99,.97)][i]
        leaf(w-.022,.545,lambda m: world(m.move(y=F+.125+.2725)),s,tint=tone)
        if not sinkside or True: leaf(w-.022,.145,lambda m,cx=cx: m.move(cx,F+.775,fz),s,flat_=True,tint=tone)
        c(world(pull().turn("z",90).move((w/2-.045)*(1 if i%2==0 else -1) ,F+.575,.019)),"steel","uv",tint=(.8,.78,.74))
        if not sinkside: c(pull().move(cx,F+.775,fz+.019),"steel","uv",tint=(.8,.78,.74))
        side = -1 if i%2==0 else 1
        for y in (F+.20,F+.60): c(world(tube([(side*(w/2-.011),y-.022,.012),(side*(w/2-.011),y+.022,.012)],.0042,n=6)),"steel","uv",tint=(.7,.66,.6))
    # Dirt of hands and shoes, by hand on the doors, is in the sheet. The top:
    ty = F+.90
    sx0,sx1,sz0,sz1 = -11.36,-10.84,-1.60,-1.18
    for a,b,q,r in ((x0,sx0,Z0,-1.085),(sx1,x1+.004,Z0,-1.085),(sx0,sx1,Z0,sz0),(sx0,sx1,sz1,-1.085)):
        nx,nz = max(1,int((b-a)/.2)),max(1,int((r-q)/.2))
        u,v = np.meshgrid(np.linspace(a,b,nx+1),np.linspace(q,r,nz+1),indexing="ij")
        P = np.stack([u,np.full(u.shape,ty),v],-1)
        c(skin(P,np.broadcast_to([0,1.,0],P.shape),1.,np.stack([u,v],-1)),"counter","uv",at=(x0,Z0))
    band = [(0,-.036),(.0,-.036),(.004,-.034),(.0045,-.030),(.003,-.026),(.003,-.010),(.0045,-.006),(.004,-.001),(0,.0008),(-.006,.0008)]
    b = H.run(band,x0,x1+.004,.0008,caps="",inner=9.)
    c(b.move(y=ty,z=-1.085),"alu","box",wear=None,tint=(.85,.83,.8))
    b = H.run(band,Z0,-1.085,.0008,caps="",inner=9.).turn("y",90)
    c(b.like(b.p*[1,1,1],b.n).move(x=x1+.004,y=ty,z=0).like(np.c_[b.p[:,0]+x1+.004,b.p[:,1]+ty,b.p[:,2]+(Z0-1.085)*1.+1.085-Z0],b.n) if False else ends(b,x1+.004,ty),"alu","box",tint=(.85,.83,.8))
    # Upstand against the wall.
    c(box(x1-x0,.098,.019,.004,2).move(mid,ty+.049,Z0+.0095),"counter",wear=(.7,.65,.6))
    sink(s,sx0,sx1,sz0,sz1,ty)
    drain(s,ty)
    wireless(s,ty)
    jar(s,(-10.30,ty,-1.50))
    shelf(s)
    gapthings(s)


def ends(m,x,y):
    """The band round the end of the counter, turned to run along z."""
    p = m.p.copy()
    z = p[:,2]
    return m.move(x=x,y=y,z=(Z0-1.085)-(z.min()+z.max())+(z.min()+z.max())/2)


def sink(s,x0,x1,z0,z1,ty):
    c = lambda m,patch="enamel",mode="box",**k: s.add("Counter",m,patch,mode,**k)
    w,h = x1-x0,z1-z0
    cx,cz = (x0+x1)/2,(z0+z1)/2
    line = [(.020,-.002),(.021,.006,.004),(.014,.0095,.004),(-.010,.0085,.004),(-.018,.002,.010),(-.028,-.13,.05),(-.075,-.158,.04),(-.17,-.163)]
    m = flat(loft(w,h,.055,line,6,.006,3,cap=True)).move(cx,ty,cz)
    stain = lambda p: np.clip(1.-np.array([.10,.20,.42])*smooth(.20,.02,np.hypot(p[:,0]-cx,p[:,2]-cz))[:,None]*smooth(ty-.05,ty-.16,p[:,1])[:,None]*1.6-np.array([.05,.08,.13])*smooth(ty,ty-.15,p[:,1])[:,None],0,1)
    c(m.shade(stain),wear=(.85,.8,.72))
    c(lathe([(.042,.0),(.040,.004),(.030,.002),(.027,-.004),(0,-.005)],20,.001).move(cx,ty-.1625,cz),"steel","uv",tint=(.75,.72,.66))
    for r,n in ((.010,5),(.019,9)):
        for i in range(n):
            a = i*2*pi/n
            c(lathe([(.0024,.0003),(0,.0004)],6).move(cx+r*np.sin(a),ty-.1665,cz+r*np.cos(a)),"rubber")
    # Tap on the wall: two valves, a bridge and a long swinging spout.
    y = ty+.235; z = Z0
    st = lambda m,**k: c(m,"steel","uv",**{**dict(tint=(.92,.90,.86)),**k})
    for sx in (-.075,.075):
        st(lathe([(.027,0),(.027,.004),(.020,.010),(.012,.013),(.011,.052)],20,.002,axis="z").move(cx+sx,y,z))
        st(lathe([(0,-.020),(.013,-.020),(.0165,-.012),(.0165,.014),(.012,.020),(.0095,.024),(.0095,.036),(.006,.040),(0,.040)],14,.002,1).move(cx+sx,y,z+.055))
        a = .5 if sx<0 else -.2
        for k in range(4):
            b = a+k*pi/2
            st(tube([(.004*np.cos(b),0,.004*np.sin(b)),(.018*np.cos(b),.001,.018*np.sin(b)),(.031*np.cos(b),.002,.031*np.sin(b))],[.0052,.0045,.0068],[.0045,.004,.0055],6).move(cx+sx,y+.040,z+.055))
        c(lathe([(.0075,0),(.0072,.003),(0,.0045)],12).move(cx+sx,y+.045,z+.055),"china","uv",tint=(.55,.62,.68) if sx>0 else (.72,.55,.48))
    st(tube([(cx-.075,y-.004,z+.055),(cx+.075,y-.004,z+.055)],.0095,n=10))
    st(lathe([(.015,-.018),(.0165,-.010),(.0165,.010),(.013,.018),(0,.020)],14).move(cx,y-.004,z+.055))
    sp = H.curve([(cx,y-.018,z+.060),(cx+.002,y-.055,z+.075),(cx+.008,y-.070,z+.115),(cx+.022,y-.052,z+.19),(cx+.032,y-.047,z+.235),(cx+.036,y-.062,z+.252),(cx+.037,y-.085,z+.254)],3)
    st(tube(sp,np.r_[np.linspace(.0125,.0095,len(sp)-3),.0095,.0112,.0112],n=9))
    c(lathe([(.0080,0),(0,.002)],10).move(cx+.037,y-.0945,z+.254),"rubber")
    # A bar of soap on its dish, and a cloth over the edge of the basin.
    dish = flat(loft(.115,.078,.026,[(-.012,0),(0,.012),(.002,.014),(-.004,.0145),(-.014,.006),(-.02,.006)],5,.002,2)).turn("y",8).move(cx+.33,ty+.001,Z0+.085)
    c(dish,"china",tint=(.62,.66,.58))
    soap = flat(loft(.072,.046,.018,[(-.006,0),(0,.007),(-.003,.014),(-.012,.018),(-.016,.018)],5,.006,3,bulge=-.001)).turn("y",16).move(cx+.33,ty+.0075,Z0+.085)
    c(soap,"china",tint=(.80,.72,.48))
    def rag(u,v):
        x = (u-.5)*.20*(1.-.10*v)
        t = v*.30-.10
        drop = np.maximum(0,t)
        fold = .010*np.sin(u*17+1.)*smooth(-.02,.14,t)+.006*np.sin(u*31+2*v)*smooth(0.,.15,t)
        return (x+.012*np.sin(v*5),ty+.0125+.0025*np.sin(u*19)-np.maximum(0,drop-.010),np.minimum(t,.012)+.003+fold+.010*smooth(.02,.12,t))
    for flip in (False,True):
        g = grid(rag,20,14,flip,uv=lambda u,v:(u*.24,v*.30))
        c(g.like(g.p+g.n*.0012,g.n).move(-11.55,0,-1.085),"towel","uv",at=(0,0),tint=(.95,.92,.85))


def plate_(r=.115,n=36,seg=2):
    """A thick white plate, its foot on the ground."""
    k = r/.115
    return lathe([(0,.0052),(.060*k,.0052),(.074*k,.008,.010),(.110*k,.0195,.004),(.115*k,.0205,.002),(.1148*k,.0165,.002),(.076*k,.0035,.008),(.0665*k,.0015),(.0655*k,0),(.0620*k,0),(.0610*k,.0018),(0,.0020)],n,.003,seg)


def glassy(s,node,m,**k): s.add(node,m,"pane","uv",surface="glass",**k)


def tumbler(h=.115):
    return lathe([(0,0),(.026,0,.003),(.033,h,.001),(.0315,h+.0006,.0008),(.0305,h,.0008),(.0245,.012,.006),(0,.010)],20,.002,2)


def drain(s,ty):
    c = lambda m,patch="enamel",mode="box",**k: s.add("Counter",m,patch,mode,**k)
    cx,cz = -11.69,-1.375
    w,h = .50,.40
    lean = lambda m: ease(m,lambda p: np.c_[p[:,0]*0,-.016*(p[:,0]/w+.5)+.016,p[:,0]*0])
    board = lean(flat(loft(w,h,.022,[(0,0),(0,.013,.004),(-.012,.014,.004),(-.018,.0065),(-.03,.0065)],4,.002,2)))
    c(board.move(cx,ty+.0008,cz),wear=(.8,.76,.68),tint=(.93,.92,.88))
    for i in range(9):
        z = (i-4)*.040
        r = tube([(-w/2+.035,.0068,z),(w/2-.035,.0068,z)],.0052,.0036,6)
        c(lean(r).move(cx,ty,cz),"enamel","uv",tint=(.92,.90,.86))
    # One plate leans on the wall of the board, one glass stands on its mouth.
    p = plate_().turn("x",180).move(y=.0215).turn("z",2.3).turn("x",-1.5)
    c(p.move(cx-.09,ty+.0165,cz-.02),"china","uv",wear=(.8,.76,.7))
    glassy(s,"Counter",tumbler().turn("x",180).move(y=.1155).move(cx+.13,ty+.0165,cz-.075))


def wireless(s,ty):
    at = lambda m: m.turn("y",-14).move(-10.62,ty,-1.50)
    w,h,d = .26,.145,.125
    c = lambda m,patch="plastic",mode="box",**k: s.add("Counter",at(m),patch,mode,**k)
    shell = loft(w+.016,h+.016,.022,[(-.008,0),(0,.006,.004),(0,d,.004),(-.005,d+.003,.002),(-.010,d-.003),(-.02,d-.003)],5,.003,2,cap=False).move(y=h/2+.018,z=-d/2)
    c(shell,"wood",grain="x",tint=(.62,.50,.42),wear=(1.,.95,.9))
    c(box(w+.01,h+.01,.004,.001).move(y=h/2+.018,z=-d/2+.002),"rubber")
    f = skin(np.array([[[x,y,0] for y in (0,h)] for x in (0,w)],float)-[w/2,h/2,0],np.broadcast_to([0,0,1.],(2,2,3)),1.,[[0,0],[0,1],[1,0],[1,1]])
    c(f.move(y=h/2+.018,z=d/2-.0026),"radio","unit")
    for x,r in ((.049,.0135),(.095,.0135)):
        k = lathe([(r+.002,0),(r+.0015,.003),(r-.001,.004),(r-.002,.014,.002),(r-.004,.0155),(0,.0150)],18,.0015,2,axis="z")
        c(k.move(x=x,y=.018+.040,z=d/2-.002),"plastic","uv",tint=(.34,.27,.20),wear=(1,.95,.85))
        c(box(.0016,.009,.001,0).move(x=x+.002,y=.018+.046,z=d/2+.0132),"plastic")
    for x in (-.11,.11):
        for z in (-.045,.045): c(lathe([(.007,0),(.008,.018)],8).move(x=x,z=z),"rubber","uv")
    ae = tube([(.115,h+.022,-.045),(.118,h+.035,-.047),(.20,h+.22,-.062)],[.003,.0022,.0014],n=6)
    c(ae,"steel","uv"); c(lathe([(0,-.003),(.003,0),(0,.003)],8).move(.2005,h+.222,-.0622),"steel","uv")
    c(tube(H.curve([(-.10,.05,-d/2),(-.12,.02,-d/2-.03),(-.17,.004,-.075),(-.21,.004,-.09),(-.25,.003,-.10)],4),.0026,n=5),"rubber","uv")


def jar(s,at):
    x,y,z = at
    r = .044
    glassy(s,"Counter",lathe([(0,.001),(r-.006,0,.004),(r,.008,.004),(r,.095,.012),(r-.010,.112,.004),(r-.010,.118)],24,.002,3).move(x,y,z))
    beans = lathe([(0,.004),(r-.007,.004,.004),(r-.003,.010),(r-.003,.050),(r-.010,.054),(.012,.060),(0,.061)],20,.003,2)
    s.add("Counter",beans.move(x,y,z),"mat","uv",tint=(1.,.82,.62),scale=.6)
    s.add("Counter",lathe([(r-.008,.106),(r-.004,.106),(r-.0035,.120,.002),(r-.008,.1225),(0,.1220)],24,.001,2).move(x,y,z),"alu","uv",tint=(.8,.75,.65),at=(0,-.1))
    # Matches beside it.
    b = box(.055,.013,.036,.001).turn("y",-31).move(x-.02,y+.0068,z+.10)
    s.add("Counter",b,"legal",tint=(.52,.55,.60)); s.add("Counter",box(.0555,.009,.0364,0).turn("y",-31).move(x-.02,y+.0068,z+.10),"rubber",tint=(1,.8,.7))


def tin(h,r,s,at,tint,node="Counter"):
    x,y,z = at
    m = lathe([(0,.0),(r-.002,.0),(r,.002),(r,h-.026),(r+.0022,h-.025),(r+.0022,h-.002,.002),(r-.004,h),(0,h-.001)],22,.001,2)
    s.add(node,m.move(x,y,z),"enamel","uv",tint=tint,wear=(.35,.30,.25))


def mugbody(n=32,seg=3):
    return lathe([(0,.0075),(.026,.0085,.006),(.0335,.017,.010),(.0345,.086),(.0360,.0895,.0015),(.0395,.0895,.0022),(.0405,.086),(.0412,.045),(.0400,.014,.012),(.0330,.004,.003),(.0325,0,.0008),(.0285,0,.0008),(.0275,.003),(0,.0035)],n,.003,seg)


def handle(n=8,k=3):
    q = H.curve([(.0385,.074,0),(.050,.078,0),(.064,.068,0),(.068,.050,0),(.060,.032,0),(.047,.022,0),(.0385,.021,0)],k)
    return tube(q,np.interp(np.linspace(0,1,len(q)),[0,.15,.5,.85,1],[.0085,.0068,.0062,.0068,.0090]),np.interp(np.linspace(0,1,len(q)),[0,.15,.5,.85,1],[.0060,.0045,.0040,.0045,.0060]),n,up=(0,0,1),ends=False)


def shelf(s):
    x0,x1,y = -11.95,-10.45,F+1.50
    c = lambda m,patch="gloss",mode="box",**k: s.add("Counter",m,patch,mode,**{**dict(wear=WORN if patch=="gloss" else None),**k})
    c(box(x1-x0,.020,.17,.003,2).move((x0+x1)/2,y-.010,Z0+.085))
    c(box(x1-x0-.06,.055,.018,.002).move((x0+x1)/2,y-.0475,Z0+.009))
    for x in (x0+.12,(x0+x1)/2,x1-.12):
        br = H.plate([(0,0),(0,-.13),(.016,-.13),(.030,-.085),(.075,-.040),(.135,-.022),(.140,0)],.018,.002,inner=9.).turn("y",-90)
        c(br.move(x+.009,y-.020,Z0),grain="y")
    z = Z0+.088
    tin(.155,.052,s,(-11.82,y,z),(.52,.58,.55)); tin(.125,.045,s,(-11.70,y,z+.004),(.55,.60,.56)); tin(.098,.038,s,(-11.60,y,z-.006),(.55,.60,.57))
    # Three plates on edge, bowls in one another, and hooks with room for a second cup.
    for i in range(3): c(plate_(.100,20,1).turn("x",90).turn("x",-9).move(-11.36+i*.0,y+.099,Z0+.030+i*.019),"china","uv",wear=(.8,.76,.7))
    bowl = lathe([(0,.008),(.030,.010,.01),(.062,.050,.01),(.066,.054,.001),(.064,.054,.001),(.030,.004,.01),(.028,0),(0,0)],28,.002,2) if False else lathe([(0,.010),(.030,.011,.012),(.058,.040,.02),(.066,.058),(.068,.0588,.001),(.069,.0575,.001),(.062,.036,.02),(.034,.006,.006),(.033,0,.001),(0,.001)],22,.002,1)
    for i in range(3): c(bowl.move(-11.13,y+i*.013,z),"china","uv",tint=(.9,.88,.80) if i!=1 else (.62,.68,.66),wear=(.8,.76,.7))
    jx = -10.92
    glassy(s,"Counter",lathe([(0,.001),(.032,0,.004),(.036,.008,.004),(.036,.085,.012),(.028,.100,.004),(.028,.106)],20,.002,2).move(jx,y,z))
    c(lathe([(0,.003),(.030,.003,.003),(.034,.009),(.034,.030),(.010,.036),(0,.036)],16,.003).move(jx,y,z),"counter","uv",tint=(.95,.92,.86))
    c(lathe([(.029,.096),(.0315,.096),(.0318,.108,.002),(.028,.110),(0,.1098)],20,.001).move(jx,y,z),"alu","uv",tint=(.7,.6,.5),at=(0,-.1))
    c(lathe([(.030,0),(.031,.003),(.028,.055),(.030,.062),(.012,.068),(.008,.074),(0,.076)],16,.002).move(-10.82,y,z),"china","uv",tint=(.80,.80,.74))
    for i,x in enumerate((-10.72,-10.62)):
        h = tube(H.curve([(0,.0,0),(0,-.010,0),(0,-.022,.008),(0,-.030,.020),(0,-.022,.031),(0,-.014,.032)],3),.0018,n=6)
        c(h.move(x,y-.020,Z0+.10),"brass","uv")
        if i==0:
            cup = join([mugbody(16,1),handle(6,2)]).turn("z",90)
            c(cup.turn("y",90).turn("z",0).move(0,0,0).turn("x",0).move(x,y-.020-.098,Z0+.118) if False else hang(cup).move(x,y-.052,Z0+.125),"china","uv",wear=(.8,.76,.7))


def hang(cup):
    """A cup by its handle: the handle's inside upon the hook, mouth forward."""
    m = cup.turn("z",-90).move(x=-.0615,y=-.05)
    return m.turn("z",90).turn("y",76)


def gapthings(s):
    """Between counter and stove: a pail and a broom, where no one can step."""
    c = lambda m,patch,mode="auto",**k: s.add("Counter",m,patch,mode,**k)
    x,z = -9.966,-1.40
    pail = lathe([(0,.004),(.092,.004),(.095,0,.001),(.098,.010),(.128,.255),(.133,.258,.002),(.133,.264,.002),(.127,.264,.002),(.124,.254),(.094,.012),(0,.010)],28,.002,2)
    c(pail.move(x,F,z),"steel","uv",tint=(.70,.71,.70),swap=True)
    bail = [(.130*np.cos(a),.245-.010-.115*np.sin(a)*.25,.133*np.sin(a)) for a in np.linspace(-.05,pi+.05,14)]
    c(tube(bail,.0026,n=5).move(x,F,z),"steel","uv",tint=(.6,.6,.58))
    st = [(x+.055,F+.06,-1.655),(x+.02,F+.7,-1.668),(x-.02,F+1.34,-1.682)]
    c(tube(st,.0115,n=8).move(z=.0),"wood","uv",tint=(.95,.85,.7))


# Icebox. -------------------------------------------------------------------------
def icebox(s):
    w,h,d = .585,1.42,.52
    cx,z0 = -12.335,-1.695
    c = lambda m,patch="enamel",mode="box",**k: s.add("Icebox",m.move(cx,F,z0),patch,mode,**k)
    low = lambda p: np.clip(1.-np.array([.18,.26,.38])*smooth(F+.35,F+.0,p[:,1])[:,None],0,1)
    body = loft(w,h-.07,.060,[(-.006,0),(0,.006,.004),(0,d,.006),(-.012,d+.004,.003),(-.04,d+.004)],6,.004,2,cap=True).move(y=h/2+.035)
    c(body,tint=(.93,.92,.89),wear=(.85,.80,.72))
    door = loft(w-.004,h-.105,.062,[(-.014,0),(-.014,.010),(0,.012,.003),(0,.030,.012),(-.022,.052,.030),(-.07,.0585)],8,.006,3,bulge=.011)
    hand = lambda p: np.clip(1.-np.array([.16,.22,.33])*np.exp(-((p[:,0]-.20)/.09)**2-((p[:,1]-h*.60)/.16)**2)[:,None],0,1)
    c(door.move(y=h/2+.018).shade(hand).move(z=d+.006),wear=(.84,.78,.70))
    c(loft(w-.03,h-.13,.05,[(0,0),(0,.014)],6,0,1,cap=False).move(y=h/2+.018,z=d+.001),"rubber",tint=(1.6,1.6,1.6))
    # Plinth, feet, a long handle, hinges, a plate that says nothing.
    c(box(w-.05,.075,.012,.002).move(y=.0375,z=d-.03),"rubber")
    for sx in (-1,1): c(lathe([(.018,0),(.018,.012),(.010,.016),(.010,.05)],10).move(sx*(w/2-.05),0,d-.05),"rubber","uv")
    hx,hy = w/2-.060,h*.60
    bar_ = H.curve([(hx,hy+.135,.066),(hx,hy+.120,.083),(hx,hy+.075,.101),(hx,hy-.02,.108),(hx,hy-.115,.100),(hx,hy-.150,.083),(hx,hy-.158,.066)],4)
    k = len(bar_)
    c(tube(bar_,np.interp(np.linspace(0,1,k),[0,.2,.5,.8,1],[.015,.011,.013,.011,.014]),np.interp(np.linspace(0,1,k),[0,.2,.8,1],[.010,.0065,.0065,.009]),10,up=(0,0,1),power=.75).move(z=d),"steel","uv",tint=(.95,.94,.9))
    for y in (hy+.138,hy-.160): c(loft(.044,.05,.012,[(0,0),(0,.010,.004),(-.008,.014),(-.012,.014)],4,.003,2).move(hx,y,d+.055),"steel",tint=(.9,.89,.86))
    for y in (.115,h-.075): c(box(.024,.062,.030,.005,2).move(-w/2+.008,y,d+.030),"steel",tint=(.85,.83,.8))
    c(loft(.090,.020,.008,[(0,0),(0,.003,.001),(-.003,.0045),(-.005,.0045)],4,.001,1).move(-w/2+.10,h-.155,d+.0665),"steel",tint=(.95,.93,.88))
    # What stands on it: a bread box and a folded paper bag.
    m = loft(.30,.17,.05,[(-.004,0),(0,.004),(0,.186,.004),(-.004,.190),(-.010,.190)],6,.002,2,foot=True).move(z=-.095)
    c(m.turn("y",4).move(-.06,h+.085,.27),"enamel",tint=(.52,.55,.50),wear=(.35,.3,.25))
    c(lathe([(.004,0),(.004,.010),(.012,.014),(.013,.020),(0,.026)],12,.001,axis="z").move(-.06,h+.10,.368),"wood","uv",tint=(.5,.4,.35))


# Stove. ----------------------------------------------------------------------------
def stove(s):
    base = STOVE
    c = lambda m,patch="enamel",mode="box",**k: s.add("Stove",m.move(*base),patch,mode,**{**dict(wear=(.80,.75,.66) if patch=="enamel" else None),**k})
    w,d = .755,.62
    zf = d/2-.01
    run_ = lambda p: np.clip(1.-np.array([.10,.18,.34])*(.9*smooth(F+.55,F+.86,p[:,1])*np.clip(lumps(5,.09)(p*[1,.12,1])+.2,0,1)+.6*smooth(F+.25,F+.02,p[:,1]))[:,None],0,1)
    # Sides and back in one, feet, then the front in its parts.
    body = loft(w,.80,.010,[(0,-d+.012),(0,-.016,.004),(-.012,-.014),(-.02,-.014)],3,.003,2).move(y=.48,z=zf)
    c(body.move(*base).shade(run_).move(*-base))
    for x in (-1,1):
        for z in (-1,1): c(lathe([(.020,0),(.022,.010),(.013,.022),(.017,.082)],12,.002).move(x*(w/2-.06),0,z*(d/2-.06)),"iron","uv")
    c(box(w-.05,.05,.01,.001).move(y=.055,z=zf-.06),"iron")
    door = [(-.003,0),(0,.004),(0,.024,.010),(-.012,.030,.004),(-.03,.030)]
    # Oven door with a pressed panel, and the drawer under it.
    oy,oh = .485,.40
    c(loft(w-.012,oh,.012,door,4,.003,3).move(y=oy,z=zf-.012).move(*base).shade(run_).move(*-base))
    c(loft(w-.17,oh-.16,.030,[(.006,-.001),(0,.004,.003),(-.007,.0045),(-.014,.001),(-.02,.001)],5,.002,2).move(y=oy-.025,z=zf+.018))
    c(loft(w-.012,.165,.012,door,4,.003,3).move(y=.190,z=zf-.012).move(*base).shade(run_).move(*-base))
    for y,l in ((oy+oh/2-.045,.27),(.228,.16)):
        for x in (-1,1): c(loft(.024,.030,.008,[(0,0),(-.002,.024),(-.004,.026),(-.008,.026)],3,.002,1).move(x*l,y,zf+.017),"steel")
        c(tube([(-l-.02,y,zf+.046),(l+.02,y,zf+.046)],.0095,.0075,10),"steel","uv",tint=(1,.99,.96))
    # The panel with the taps leans back.
    pw = w-.004
    panel = H.run([(0,-.062),(.030,-.062),(.033,-.055),(.018,.048),(.010,.056),(0,.056)],-pw/2,pw/2,.004,2,inner=9.).move(y=.785,z=zf-.004)
    c(panel.move(*base).shade(run_).move(*-base))
    for i,x in enumerate((-.29,-.17,.0,.17,.29)):
        big = i==2
        r = .024 if big else .019
        k = join([lathe([(r+.004,0),(r+.0035,.004,.001),(r,.006),(r-.0015,.018,.003),(r-.005,.0205),(0,.0205)],18,.0015,1,axis="z"),
            loft(.009,r*1.86,.004,[(0,.016),(-.0005,.031,.002),(-.003,.0325),(-.004,.0325)],2,.0015,1)])
        on = {3:-70}.get(i,0)
        mark = box(.0018,.009,.0012,0).move(y=r-.007,z=.0206)
        for m,patch,t in ((k,"plastic",(.115,.11,.10)),(mark,"plastic",(1,1,1))):
            c(m.turn("z",on).turn("x",8).move(x,.775,zf+.024),patch,"box",tint=t,wear=(1.6,1.5,1.4) if patch=="plastic" and m is k else None)
    # Cooking top: a shallow pan with a raised rim, a back that stands up.
    ty = .900
    zc = -.012
    top = flat(loft(w,d-.004,.018,[(0,-.026),(0,-.004,.005),(-.006,.0015,.004),(-.016,.001,.004),(-.022,-.005,.004),(-.03,-.005)],4,.003,2,cap=False)).move(y=ty,z=zc+.012)
    c(top)
    panelholes(s,c,w,d,ty)
    back = loft(w,.185,.030,[(-.003,0),(0,.003),(0,.030,.008),(-.010,.040,.004),(-.02,.040)],6,.003,3).move(y=ty+.075,z=-d/2-.008)
    c(back.move(*base).shade(run_).move(*-base))
    c(loft(.085,.085,.042,[(0,0),(0,.004,.002),(-.004,.006),(-.007,.003),(-.012,.003)],6,.001,2).move(y=ty+.105,z=-d/2+.031),"steel")
    c(lathe([(.034,.0045),(0,.0045)],24,axis="z").move(y=ty+.105,z=-d/2+.031),"china","box",tint=(.85,.80,.68))
    for a,l in ((2.18,.017),(-1.0,.026)):
        c(box(.0022,l,.0008,0).move(y=l/2-.003).turn("z",np.degrees(a)).move(y=ty+.105,z=-d/2+.0365),"rubber")
    # A shelf on the back for salt.
    c(tube([(-w/2+.05,ty+.178,-.285),(-w/2+.05,ty+.183,-.215),(w/2-.05,ty+.183,-.215),(w/2-.05,ty+.178,-.285)],.0045,n=6),"steel","uv") if False else None
    kettle(s,c,(-.17,.969,-.14))
    # A towel over the bar of the oven.
    yb,zb = oy+oh/2-.045,zf+.046
    def hang_(u,v):
        x = (u-.5)*.215*(1.-.05*np.abs(2*v-1))-.13
        t = (v-.42)*.56
        a = np.clip(t/.0125,-pi/2,pi/2)
        down = np.maximum(0,np.abs(t)-.0196)
        wave = (.0065*np.sin(u*15+.6)+.0035*np.sin(u*33+v*3))*smooth(0,.12,down)
        side = np.sign(t)
        return (x+.006*np.sin(v*9),yb+.0125*np.cos(a)-down,zb+.0125*np.sin(a)+np.where(t>0,wave+.004*down/.2,wave*.35+.001))
    for flip in (False,True):
        g = grid(hang_,22,np.r_[np.linspace(0,.37,6),np.linspace(.390,.450,5),np.linspace(.48,1,9)],flip,uv=lambda u,v:(u*.24,v*.60))
        c(g.like(g.p+g.n*.0009,g.n),"towel","uv",at=(0,0),wear=None)
    # The gas comes up beside it.
    pipe = H.curve([(w/2+.055,0,-.25),(w/2+.055,.20,-.25),(w/2+.055,.30,-.25),(w/2+.04,.335,-.255),(w/2-.01,.34,-.26)],3)
    c(tube(pipe,.0105,n=8),"iron","uv",tint=(1.8,1.7,1.5))
    c(lathe([(.0165,0),(.0165,.020),(.0165,.022),(.0165,.030)],6).move(w/2+.055,.155,-.25),"brass","uv"); c(box(.010,.036,.004,.001).move(w/2+.055,.170,-.232),"brass")


BURN = [(.17,.12),(-.17,.12),(.17,-.14),(-.17,-.14)]


def panelholes(s,c,w,d,ty):
    """The pan with four round holes: one square of plate round each burner."""
    y = ty-.005
    xs = [-w/2+.022,0.,w/2-.022]; zs = [-d/2+.022,-.010,d/2-.022]
    R = .092
    for bx,bz in BURN:
        x0,x1 = (xs[0],0.) if bx<0 else (0.,xs[2]); z0,z1 = (zs[0],zs[1]) if bz<0 else (zs[1],zs[2])
        n = 32
        a = np.linspace(0,2*pi,n+1)
        ca,sa = np.cos(a),np.sin(a)
        t = np.minimum(np.where(ca>0,(x1-bx),(bx-x0))/np.maximum(np.abs(ca),1e-6),np.where(sa>0,(z1-bz),(bz-z0))/np.maximum(np.abs(sa),1e-6))
        inner = np.stack([bx+R*ca,np.full(n+1,y),bz+R*sa],-1); half = np.stack([bx+(R+.012)*ca,np.full(n+1,y),bz+(R+.012)*sa],-1); outer = np.stack([bx+t*ca,np.full(n+1,y),bz+t*sa],-1)
        m = skin(np.stack([inner,half,outer]),np.broadcast_to([0,1.,0],(3,n+1,3)),1.,np.zeros((3,n+1,2)))
        soil = np.r_[np.full(n+1,1.),np.full(n+1,.75),np.full(n+1,.1)]*(1.2 if bx>0 and bz>0 else .8)
        m.tone = np.clip(1.-np.array([.28,.40,.58])*soil[:,None]*(.75+.5*lumps(6,.05)(m.p))[:,None],0.05,1)
        c(m,wear=None)
        for sx,sz in ((x0,z0),(x0,z1),(x1,z0),(x1,z1)):
            # The corners that the rays leave open.
            k = np.where((np.sign(ca)==np.sign(sx-bx))&(np.sign(sa)==np.sign(sz-bz)))[0]
            gap = np.array([[sx,y,sz],*[outer[i] for i in (k[np.abs(outer[k][:,0]-sx)<1e-6])],*[outer[i] for i in (k[np.abs(outer[k][:,2]-sz)<1e-6])]])
            on_x = [outer[i] for i in range(n+1) if abs(outer[i][0]-sx)<1e-6 and np.sign(outer[i][2]-bz)==np.sign(sz-bz)]
            on_z = [outer[i] for i in range(n+1) if abs(outer[i][2]-sz)<1e-6 and np.sign(outer[i][0]-bx)==np.sign(sx-bx)]
            p1 = max(on_x,key=lambda q: abs(q[2]-bz)); p2 = max(on_z,key=lambda q: abs(q[0]-bx))
            tri = Mesh(np.array([p1,[sx,y,sz],p2]),np.tile([0,1.,0],(3,1)),[(0,1,2)])
            c(tri,wear=None,tint=(.96,.94,.9))
        # Spill bowl, gas tube, burner with real ports, and the grate.
        c(lathe([(R+.004,y+.0005),(R+.004,y+.002),(R-.003,y+.002,.002),(R-.022,y-.016,.010),(.040,y-.020),(.028,y-.020)],24,.002,1).move(bx,0,bz),"steel","uv",tint=(.62,.56,.48),at=(0,0))
        burner(c,bx,bz)
        grate(c,bx,bz)


def burner(c,bx,bz):
    """Seventy-five millimetres. Its cap stands .93 over the floor at the most."""
    c(lathe([(.020,.862),(.020,.893),(.031,.900,.004),(.0355,.906,.002),(.0355,.9105)],18,.002,1).move(bx,0,bz),"iron","uv",tint=(1.9,1.8,1.7))
    c(lathe([(.0315,.909),(.0315,.921)],16).move(bx,0,bz),"rubber","uv",tint=(.35,.3,.28))
    n = 26
    if (bx,bz)!=BURN[0]: c(lathe([(.0375,.9105),(.0370,.9182)],20).move(bx,0,bz),"iron","uv",tint=(.9,.85,.8)); n = 0
    for i in range(n):
        a = i*2*pi/n
        c(box(.0046,.0085,.0060,.0009,1,"yY").move(y=.9145,z=.0345).turn("y",np.degrees(a)).move(bx,0,bz),"iron",tint=(2.2,2.1,1.9))
    c(lathe([(.0315,.9182),(.0375,.9182),(.0375,.9215),(.0345,.9255,.003),(.012,.9285,.004),(.007,.9265),(0,.9265)],24 if (bx,bz)==BURN[0] else 18,.0012,1).move(bx,0,bz),"iron","uv",tint=(2.0,1.8,1.6))


def grate(c,bx,bz):
    t = .965
    r = .0052
    k = dict(patch="iron",mode="uv",wear=(2.2,2.1,2.0),tint=(.9,.9,.9))
    half = .118
    q = [(half*np.sign(x)*abs(x)**.34,half*np.sign(z)*abs(z)**.34) for x,z in ((np.cos(a),np.sin(a)) for a in np.arange(20)*2*pi/20)]
    c(tube([(bx+x,t-.012,bz+z) for x,z in q],.0052,.0062,5,up=(0,1,0),power=.8,closed=True),**k)
    for i in range(8):
        a = i*pi/4; x_ = 1
        o = half*1.0 if i%2==0 else half*1.25
        inn = .024 if i%2==0 else .052
        line = [(inn,t-.0045),(inn+.012,t-.0050),(o-.03,t-.0052),(o-.006,t-.011)]
        c(tube([(bx+np.cos(a)*x,y,bz+np.sin(a)*x) for x,y in line],[.0036,.0045,.0048,.0050],[.0040,.0048,.0052,.0055],5,up=(0,1,0),power=.8,ends=x_<2),**k)
    for sx in (-1,1):
        for sz in (-1,1): c(tube([(bx+sx*.098,t-.014,bz+sz*.098),(bx+sx*.103,.896,bz+sz*.103)],[.0055,.0042],n=5,ends=False),**k)


def kettle(s,c,at):
    x,y,z = at
    put = lambda m: m.turn("y",28).move(x,y,z)
    body = lathe([(0,0),(.086,0,.006),(.098,.012,.014),(.101,.030,.02),(.092,.082,.045),(.062,.116,.030),(.046,.122,.003),(.045,.126),(.043,.126)],32,.004,3)
    c(put(body),"alu","uv",at=(0,-.0))
    lid = lathe([(.049,.1255),(.0495,.128,.001),(.044,.131,.006),(.020,.139,.010),(.008,.141),(.0065,.147),(.011,.151),(.0135,.158,.004),(.010,.165,.004),(0,.166)],24,.0015,1)
    c(put(lid),"alu","uv",at=(0,-.12)) 
    c(put(lathe([(.0075,.146),(.0115,.151),(.0142,.158,.004),(.0105,.1658,.004),(0,.1668)],16,.001,2)),"rubber","uv")
    sp = H.curve([(0,.046,.086),(0,.058,.110),(0,.083,.130),(0,.112,.146),(0,.121,.156)],4)
    n = len(sp)
    c(put(tube(sp,np.linspace(.0215,.0105,n),np.linspace(.0185,.0095,n),12,ends=False)),"alu","uv",at=(0,-.1))
    c(put(lathe([(.0100,0),(.0118,.001),(.0118,.003),(.0095,.003),(.0085,-.012),(0,-.014)],14,.0005).turn("x",55).move(0,.121,.1565)),"alu","uv",at=(0,-.1))
    hoop = H.curve([(0,.095,-.082),(0,.128,-.092),(0,.182,-.066),(0,.206,0),(0,.182,.062),(0,.128,.084),(0,.100,.079)],5)
    c(put(tube(hoop,.0034,.0055,7,up=(0,0,1) if False else (1,0,0))),"steel","uv")
    grip = H.curve([(0,.193,-.044),(0,.2055,-.018),(0,.2065,.012),(0,.196,.042)],4)
    c(put(tube(grip,[.0085]+[.0105]*(len(grip)-2)+[.0085],n=10)),"wood","uv",tint=(.35,.28,.24))
    for zz in (-.083,.080): c(put(lathe([(.0075,-.004),(.0075,.004),(.004,.006),(0,.0065)],10).turn("z",-90).move(.002,.099,zz)),"alu","uv",at=(0,-.1))


# Table and chairs. -------------------------------------------------------------
def table(s):
    c = lambda m,patch="wood",mode="auto",**k: s.add("Table",m.move(*TABLE),patch,mode,**k)
    w,h = 1.04,.72
    warp = lambda m: ease(m,lambda p: np.c_[p[:,0]*0,-.0022*(np.abs(p[:,0]/.52)**3+np.abs(p[:,2]/.36)**3),p[:,0]*0])
    top = flat(loft(w,h,.022,[(-.006,0),(0,.004,.004),(0,.019,.008),(-.010,.0265,.004),(-.012,.0265)],5,.004,3)).move(y=.7235)
    face = np.abs(top.n[top.t].mean(1)[:,1])>.8
    up = Mesh(top.p,top.n,top.t[face],top.e); rim = Mesh(top.p,top.n,top.t[~face],top.e)
    s.add("Table",up.move(*TABLE),"table","box",at=(TABLE[0]-w/2,TABLE[2]-h/2))
    s.add("Table",rim.move(*TABLE),"wood","box",wear=(1.,1.,1.),tint=(.88,.86,.84))
    for z in (-1,1): c(box(w-.13,.082,.020,.002).move(y=.682,z=z*.295),grain="x",wear=(1,1,1),tint=(.8,.77,.74))
    for x in (-1,1): c(box(.020,.082,h-.14,.002).move(y=.682,x=x*.455),grain="z",tint=(.8,.77,.74))
    for x in (-1,1):
        for z in (-1,1):
            # Turned legs with a square head.
            c(box(.056,.13,.056,.003,2).move(x*.448,.658,z*.288),grain="y",tint=(.85,.82,.8))
            leg = lathe([(0,0),(.013,0),(.0145,.004),(.0165,.05),(.0225,.30),(.0255,.50),(.0235,.545,.004),(.0275,.555,.004),(.0275,.566,.004),(.0225,.575,.003),(.026,.594)],14,.003,1)
            c(leg.move(x*.448,0,z*.288),"wood","uv",swap=True,tint=(.85,.82,.8))
    # A drawer on the side of the door.
    c(loft(.32,.062,.003,[(0,0),(0,.008),(-.004,.011),(-.01,.011)],2,.002,2).move(y=.680,z=.305),grain="x")
    c(lathe([(.006,0),(.006,.010),(.013,.016),(.0135,.022,.003),(.008,.027),(0,.028)],14,.001,2,axis="z").move(y=.680,z=.316),"wood","uv",tint=(.7,.65,.6))
    settings(s)


def settings(s):
    c = lambda m,patch="steel",mode="box",**k: s.add("Table",m.move(TABLE[0],TABLE[1]+.750,TABLE[2]),patch,mode,**{**dict(tint=(.95,.94,.9)),**k})
    c(plate_(.106).move(.398,0,.236),"china","uv",wear=(.8,.76,.7),tint=(1,1,1))
    c(plate_(.118).move(-.335,0,.0),"china","uv",wear=(.8,.76,.7),tint=(1,1,1))
    # Seat one faces -x, seat two +x. Cutlery is made with its handle to -y.
    lay = lambda m,x,z,yaw: flat(m).turn("y",yaw).move(x,0,z)
    for m,x,z,yaw in ((knife(),.413,.100,91),(spoon(),.413,.066,89.),(fork(),.413,.030,92.5),
            (knife(),-.325,.150,-89),(spoon(),-.325,.186,-91.5),(fork(),-.325,-.152,-90.5)):
        c(lay(m,x,z,yaw))


def knife():
    q = [(-.0035,-.098),(.0035,-.098),(.0055,-.092),(.0045,-.03),(.0052,.0),(.0098,.012),(.0100,.070),(.0075,.092),(.0,.100),(-.0048,.096),(-.0052,.012),(-.0045,-.03),(-.0055,-.092)]
    return ease(H.plate(q,.0024,.0008,inner=9.),lambda p: np.c_[p[:,0]*0,p[:,0]*0,np.where(p[:,2]>.001,-.0010*smooth(.0,.010,p[:,0])*(p[:,1]>.005),0)])


def stem(wide=.0062):
    ys = np.linspace(-.095,.030,8)
    out = np.interp(ys,[-.095,-.080,-.03,.030],[wide*.75,wide*1.15,.0036,.0030])
    rise = np.interp(ys,[-.095,-.06,-.005,.030],[.0012,.0035,.0095,.0070])
    return tube(np.c_[np.zeros(8),ys,rise],out,np.linspace(.0010,.0016,8),6,up=(0,0,1),power=.8)


def bowl_(w,l,depth,cy,z):
    u = np.linspace(0,1,5)[:,None]; a = np.linspace(0,2*pi,17)[None]
    X = u*np.cos(a)*w; Y = u*np.sin(a)*l+cy+0*a
    parts = []
    for sign,off in ((1,.0),(-1,-.0011)):
        Z = z-depth*(1-(u**2.2))*np.ones_like(a)+off
        P = np.stack([X,Y,Z],-1)
        m = cloth(P,True)
        n = m.n*np.sign(m.n[:,2:]*sign+1e-9)
        n[:17] = [0,0,sign]
        parts.append(Mesh(m.p,n,m.t,1.))
    return join(parts)


def spoon(): return join([stem(),bowl_(.0205,.029,.0068,.057,.0085)])


def fork():
    parts = [stem()]
    # The neck spreads into a small blade, from which the four tines run.
    ys = np.linspace(.026,.058,6)
    w = np.interp(ys,[.026,.036,.046,.058],[.0032,.0075,.0118,.0122])
    z = np.interp(ys,[.026,.044,.058],[.0072,.0035,.0022])
    parts.append(tube(np.c_[np.zeros(6),ys,z],w,.0009,8,up=(0,0,1),power=.45))
    for x in (-.0103,-.0034,.0034,.0103):
        parts.append(tube([(x,.056,.0022),(x,.075,.0022),(x*.97,.092,.0045),(x*.95,.100,.0065)],[.0019,.0017,.0014,.0009],[.0011,.0010,.0009,.0007],5,up=(0,0,1)))
    return join(parts)


def chair(s,node,face=1.):
    """Its back stands on the side of +x, or of -x with face -1."""
    turn_ = (lambda m: m) if face>0 else (lambda m: m.turn("y",180))
    c = lambda m,patch="wood",mode="auto",**k: s.add(node,turn_(m),patch,mode,**{**dict(tint=(.86,.84,.82),wear=(1,1,1)),**k})
    sy = .447
    seat = loft(.405,.400,.105,[(-.022,0),(-.004,.006,.006),(0,.013,.006),(-.007,.021,.005),(-.018,.0225),(-.026,.0225)],6,.004,2,bulge=-.0075,foot=True)
    seat = seat.like(seat.p*[1.+0,1,1],seat.n)
    worn = lambda p: 1.+0*p[:,:1]*np.ones(3)
    c(flat(seat).move(-.006,sy-.010,0),tint=(1.,.97,.93),grain="x")
    # Rim under the seat, bent from one stick.
    rim = [( -.006+(.178)*np.sign(np.cos(a))*abs(np.cos(a))**.72,sy-.016,.176*np.sign(np.sin(a))*abs(np.sin(a))**.72) for a in np.arange(20)*2*pi/20]
    c(tube(rim,.010,.013,6,up=(0,1,0),power=.75,closed=True),"wood","uv")
    # Back legs and back are one bent piece.
    hoop = [(.222,.004,-.172),(.196,.20,-.163),(.180,.40,-.156),(.186,.50,-.157),(.206,.64,-.166),(.226,.76,-.158),(.238,.835,-.120),(.243,.866,-.055),(.244,.872,0)]
    hoop = hoop+[(x,y,-z) for x,y,z in hoop[-2::-1]]
    q = H.curve(hoop,3)
    c(tube(q,np.interp(np.linspace(0,1,len(q)),[0,.25,.5,.75,1],[.0125,.0158,.0145,.0158,.0125]),n=8),"wood","uv")
    inner = [(.176,sy+.002,-.088),(.190,.58,-.094),(.209,.70,-.088),(.220,.775,-.060),(.224,.798,0)]
    inner = H.curve(inner+[(x,y,-z) for x,y,z in inner[-2::-1]],3)
    c(tube(inner,.0098,n=7),"wood","uv")
    for z in (-.034,.034):
        c(tube(H.curve([(.176,sy+.002,z*.9),(.192,.60,z),(.224,.797-.004,z)],3),[.0068]*6+[.006],n=6,ends=False),"wood","uv")
    # Front legs, turned and splayed, and a ring that holds all four.
    for z in (-1,1):
        leg = [(-.176,.002,z*.172),(-.166,.12,z*.163),(-.152,.30,z*.151),(-.143,sy-.006,z*.143)]
        c(tube(H.curve(leg,3),np.interp(np.linspace(0,1,10),[0,.3,.75,1],[.0115,.0150,.0172,.0150]),n=9),"wood","uv")
    y = .245
    ring = []
    for a in np.arange(22)*2*pi/22:
        ring.append((.012+.158*np.sign(np.cos(a))*abs(np.cos(a))**.8,y,.140*np.sign(np.sin(a))*abs(np.sin(a))**.8))
    c(tube(ring,.0085,n=6,closed=True),"wood","uv")
    for x,z in ((-.152,.150),(.188,.158)):
        for sg in (-1,1): c(lathe([(0,-.001),(.0042,-.001),(.0042,.0015),(0,.003)],8).turn("z",90 if x<0 else -90).move(x+(-.017 if x<0 else .015),sy-.018 if x<0 else sy-.016,sg*z),"brass","uv",tint=(.6,.55,.5),wear=None)
    for x,z in ((-.176,.172),(.222,.172)):
        for sg in (-1,1): c(lathe([(0,0),(.0125,0),(.0125,.005),(.011,.006)],10).move(x,0,sg*z),"rubber","uv",wear=None)


def mix_(a,b,t): return a+(b-a)*t


def blanket(s):
    """One long fold laid upon itself. The rounded sides look to the room."""
    t = .0092  # Half of one double layer.
    L = .146
    y0 = .4615+t
    pts = []
    n = 4
    ends_ = [(-.139,.146),(-.150,.147),(-.147,.137),(-.141,.143)]
    for k in range(n):
        y = y0+k*2*t*.98
        a,b = ends_[k]
        line = np.linspace(a,b,9)
        for x in (line if k%2==0 else line[::-1]): pts.append((x,y,k))
        if k<n-1:
            right = k%2==0
            side = 1. if right else -1.
            x0 = b if right else a; x1 = ends_[k+1][1] if right else ends_[k+1][0]
            for q in np.linspace(-pi/2,pi/2,8)[1:-1]:
                g = (q+pi/2)/pi
                pts.append((mix_(x0,x1,g)+side*t*1.25*np.cos(q),y+t*.98*(1+np.sin(q)),k+g))
    K = np.array([p[2] for p in pts])
    P = np.array([(x,y,.004*np.sin(k*2.1+.4)) for x,y,k in pts])
    m = tube(P,t*1.0,.147+.004*np.cos(K*1.7),38,up=(0,0,1),power=.34,ends=True)
    big,fine,mid = lumps(31,.21),lumps(32,.06),lumps(33,.11)
    def soft(p):
        layer = np.clip((p[:,1]-.4615)/(2*t*n),0,1.1)
        out = p.copy()
        rx,rz = np.abs(p[:,0])/.155,np.abs(p[:,2])/.150
        r = np.maximum(rx,rz)
        corner = np.clip(rx+rz-1.45,0,1)
        out[:,1] += -(smooth(.55,1.08,r)*.010+corner*.020)*layer
        out[:,1] -= .0045*np.exp(-((np.hypot(p[:,0],p[:,2])-.0)/.062)**4)*layer
        out[:,1] += (.0040*big(p*[1,2.5,1])+.0022*fine(p*[1,2,1]))*np.clip(layer*1.4,0,1)*(1-np.exp(-(np.hypot(p[:,0],p[:,2])/.055)**4))
        out[:,0] *= 1.-corner*.10; out[:,2] *= 1.-corner*.10
        out[:,0] += .0050*mid(p*[.6,4,1])+.0016*fine(p*[1,3,1])
        out[:,2] += .0060*big(p*[1,5,.6]+3)+.0018*fine(p*[1,3,1]+2)
        return out
    uv = m.uv.copy()
    m = m.warp(soft)
    # The stripe runs along the fold: across the strip decides.
    m.uv = np.c_[uv[:,0]*.9,P[0,2]*0+(m.p[:,2]+.155)]
    s.add("Blanket",m,"blanket","uv",at=(0.,-.01))


def cups(s):
    inside = lambda p: np.clip(1.-np.array([.28,.42,.62])*(smooth(.0365,.0345,np.hypot(p[:,0],p[:,2]))*smooth(.004,.010,p[:,1])*smooth(.078,.066,p[:,1]))[:,None]*.8,0,1)
    c = join([mugbody().shade(inside),handle()]).turn("y",128)
    s.add("Cup",c,"china","uv",wear=(.86,.82,.76))
    r = .0340
    tea = lathe([(r,.0672),(r-.0018,.0660,.001),(r-.006,.0655),(0,.0655)],32,.001,2)
    s.add("Tea",tea,"china","uv",surface="tea",tint=(.085,.030,.008))
    two = join([mugbody(26,2),handle(7)]).turn("x",180).turn("y",-35).move(y=.0895+.5288)
    s.add("CupTwo",two,"china","uv",wear=(.86,.82,.76))
    # What was poured out.
    n = 72
    a = np.linspace(0,2*pi,n+1)
    rng = np.random.default_rng(12)
    R = np.ones(n+1)
    for k in range(2,9): R += .30/k*np.cos(k*a+rng.uniform(0,6.28))*rng.uniform(.4,1)
    R = np.clip(R,.45,1.7)
    rows,nor = [],[]
    for t,y,ny in ((1.,.0000,.35),(.985,.0007,.70),(.95,.0012,.95),(.6,.0014,1.),(.02,.0014,1.)):
        x = .066*R*t*np.cos(a)*1.25; z = .045*R*t*np.sin(a)
        rows.append(np.stack([x,np.full(n+1,y),z],-1))
        side = un(np.stack([np.cos(a)/1.25,0*a,np.sin(a)],-1))
        nor.append(un(side*np.sqrt(1-ny*ny)+np.array([0,ny,0])))
    m = skin(np.array(rows),np.array(nor),1.,np.stack(np.broadcast_arrays(np.array([0,.01,.02,.04,.07])[:,None],a[None]*.03),-1))
    m = m.move(TABLE[0]+.17,F+.7502,TABLE[2]-.118)
    drops = [m]
    for x,z,r in ((.29,-.195,.006),(.055,-.17,.004),(.268,-.222,.003)): drops.append(lathe([(r,0),(r*.8,.0008),(0,.0011)],12,.0003).move(TABLE[0]+x,F+.7502,TABLE[2]+z))
    s.add("Spill",join(drops),"china","uv",surface="tea",tint=(.085,.030,.008))


# Paper, pencil, keys. ----------------------------------------------------------
PW,PH = .21,.30


def pad(s):
    cx,cz = TABLE[0]+.16,TABLE[2]+.05
    y = F+.750
    world = lambda x,h,up: np.stack([cx-(up-PH/2),h,cz-(x-PW/2)],-1)        # x to the reader's right, up away from her
    body = flat(loft(PH,PW,.002,[(0,0),(0,.0008),(-.0004,.0010),(-.0004,.0112),(-.002,.0114),(-.004,.0114)],1,.0002,1)).move(cx,y,cz)
    top = np.abs(body.n[body.t].mean(1)[:,1])>.8
    s.add("Pad",Mesh(body.p,body.n,body.t[~top],body.e),"legal","box",tint=(.80,.78,.70),swap=False)
    u,v = np.meshgrid([0,1.],[0,1.],indexing="ij")
    s.add("Pad",skin(world(u*PW,np.full(u.shape,y+.0115),v*PH),np.broadcast_to([0,1.,0],(2,2,3)),1.,np.stack([u,v],-1)),"legal","unit")
    def curl(u,v):
        x,up = u*PW,v*PH
        t = ((x-PW)-up)/2**.5+.052      # How far past the fold, towards the lower right corner.
        R = .034
        b = np.clip(t/R,0,None)
        back = np.where(t>0,t-R*np.sin(b),0.)
        lift = np.where(t>0,R*(1-np.cos(b)),0.)
        lift = lift+.0010*np.sin(u*4+1)*(1-v)**2+.0016*np.exp(-((x)/.02)**2-((up)/.03)**2)
        return world(x-back/2**.5,y+.0121+lift,up+back/2**.5)
    f = lambda u,v: tuple(np.moveaxis(curl(u,v),-1,0))
    nu = np.r_[np.linspace(0,.6,5),np.linspace(.66,1,9)]; nv = np.r_[np.linspace(0,.26,10),np.linspace(.34,1,6)]
    g = grid(f,nu,nv)
    if g.n[:,1].mean()<0: g = grid(f,nu,nv,True)
    w = s.works("PadFace","paper")
    t = g.t
    k = g.p[t].reshape(-1,3); n = g.n[t].reshape(-1,3); q = g.uv[t].reshape(-1,2)
    w.put(k,n,np.broadcast_to([1.,0,0],k.shape),np.c_[q[:,0],1-q[:,1]],np.arange(len(k)).reshape(-1,3))
    s.add("Pad",Mesh(g.p-g.n*.0003,-g.n,g.t,1.,g.uv),"legal","unit",tint=(.95,.93,.86))
    # Bound across the top with tape.
    tape = H.run([(-.0002,.0002),(.0140,.0002),(.0140,.0124),(-.0002,.0124)],-PW/2-.0004,PW/2+.0004,.001,1,inner=9.).turn("y",90)
    s.add("Pad",tape.move(cx-PH/2-.0006,y,cz),"cloth","box",tint=(.40,.36,.32))
    pencil(s)


def pencil(s):
    """Along x, its middle on the pivot, lying on one of its six sides."""
    r = .0037
    L = .172
    xs = np.array([0,.004,.0215,.0216,.154,.1541,.1668,.1669,.172])
    rr = np.array([.0004,.0009,.0036,1*r,1*r,.0039,.0039,.0034,.0031])
    a = np.arange(6)*pi/3+pi/6
    P,N,U,T = [],[],[],[]
    for i in range(len(xs)-1):
        if xs[i+1]-xs[i]<.0002: continue
        round_ = xs[i]>.15 or xs[i]<.0215
        m = 6 if not round_ else 12
        ang = np.arange(m+1)*2*pi/m+(pi/6)
        for k in range(m):
            p = np.array([[xs[i]-L/2,rr[i]*np.cos(ang[k]),rr[i]*np.sin(ang[k])],[xs[i+1]-L/2,rr[i+1]*np.cos(ang[k]),rr[i+1]*np.sin(ang[k])],
                [xs[i+1]-L/2,rr[i+1]*np.cos(ang[k+1]),rr[i+1]*np.sin(ang[k+1])],[xs[i]-L/2,rr[i]*np.cos(ang[k+1]),rr[i]*np.sin(ang[k+1])]])
            s_ = -(rr[i+1]-rr[i])/(xs[i+1]-xs[i])
            ns = [np.array([s_,np.cos(b),np.sin(b)]) for b in ((ang[k],ang[k],ang[k+1],ang[k+1]) if round_ else [(ang[k]+ang[k+1])/2]*4)]
            b = len(P); P += list(p); N += list(un(np.array(ns)))
            U += [[xs[i]/L,k/m],[xs[i+1]/L,k/m],[xs[i+1]/L,(k+1)/m],[xs[i]/L,(k+1)/m]]
            T += [(b,b+1,b+2),(b,b+2,b+3)]
    b = len(P)
    for k in range(12): P.append([L/2,.0031*np.cos(k*pi/6),.0031*np.sin(k*pi/6)]); N.append([1,0,0]); U.append([.995,.5])
    T += [(b,b+k,b+k+1) for k in range(1,11)]
    s.add("Pencil",Mesh(P,N,T,1.,U).turn("x",30),"pencil","unit")


def sheetcut(q,t):
    """A flat piece with both its sides."""
    a = H.plate(q,t/2,.0004,inner=9.)
    return join([a,a.like(a.p*[1,1,-1],a.n*[1,1,-1])]).turn("x",90)


def keys(s):
    # The key to the old exchange, 75 mm, lying flat. Its bow is to -x.
    over = lambda m: m.like(m.p*[1,1,-1],m.n*[1,1,-1])	# Bit and tag away from the pad.
    c = lambda m,patch="iron",mode="box",**k: s.add("KeyExchange",over(m),patch,mode,**k)
    old = dict(tint=(1.,1.,1.),wear=None)
    br = lambda m,mode="uv",**k: c(m,"brass",mode,**{**dict(tint=(.80,.74,.66)),**k})
    bow = [(-.0245+.0125*np.cos(a),0,.0105*np.sin(a)*(1+.10*np.cos(a))) for a in np.arange(28)*2*pi/28]
    br(tube(bow,.0030,.0026,8,up=(0,1,0),closed=True))
    shank = lathe([(0,0),(.0052,0),(.0055,.002),(.0042,.0035,.001),(.0042,.006),(.0052,.0072,.001),(.0036,.009),(.0033,.012),(.0032,.046),(.0036,.0465),(.0036,.049),(.0028,.050),(0,.0505)],14,.0008,2).turn("z",-90)
    br(shank.move(-.0130,0,0))
    bit = [(0,0),(.0125,0),(.0125,.0045),(.0098,.0045),(.0098,.0075),(.0125,.0075),(.0125,.0145),(.0088,.0145),(.0088,.0110),(.0066,.0110),(.0066,.0145),(.0030,.0145),(.0030,.0070),(0,.0070)]
    br(sheetcut(bit,.0024).move(.0195,0,.0024),"box",tint=(.86,.80,.70))
    # String and tag.
    st = H.curve([(-.0370,.0006,.0010),(-.0375,-.0036,.0050),(-.0345,-.0048,.012),(-.027,-.0050,.0175),(-.0190,-.0046,.0205)],4)
    c(tube(st,.0007,n=5),"cloth","uv",tint=(.95,.92,.85)); c(tube(np.array(st)*[1,1,1]+[.0008,.0004,.0016],.0007,n=5),"cloth","uv",tint=(.9,.88,.8))
    def paper_(u,v):
        return ((u*.046)-.0225,-.0048+.0018*np.sin(u*2.6)*(.4+v)+.0006*np.sin(v*3),(.5-v)*.024+.0225+.004*u)
    for flip in (False,True):
        g = grid(paper_,8,4,flip)
        if (g.n[:,1].mean()>0)==flip: continue
    for up in (1,-1):
        g = grid(paper_,8,4)
        if g.n[:,1].mean()*up<0: g = grid(paper_,8,4,True)
        c(g.like(g.p+g.n*.0002,g.n),"tag","unit")
    k = lambda m,mode="box",**q: s.add("KeyHouse",m,"brass",mode,**q)
    # House key, 50 mm: a round head with a hole, a cut blade with its groove.
    n = 26
    R,r = .0112,.0026
    a = np.linspace(0,2*pi,n+1)
    for y,sg in ((.0011,1.),(-.0011,-1.)):
        ring = np.stack([np.stack([-.0140+q*np.cos(a)*(1. if q>r*1.5 else 1.)+(-.0052 if q<=r else 0),np.full(n+1,y),q*np.sin(a)],-1) for q in (r,R-.0006)])
        k(skin(ring,np.broadcast_to([0,sg,0],ring.shape),1.,np.stack([ring[...,0],ring[...,2]],-1)),"uv")
    k(lathe([(R-.0006,-.0011),(R,-.0006),(R,.0006),(R-.0006,.0011)],n,0,1).move(-.0140),"uv",tint=(1,1,1))
    k(lathe([(r,.0011),(r,-.0011)],n//2).move(-.0192),"uv",tint=(.6,.5,.4))
    bl = [(-.0050,-.0040),(.0270,-.0040),(.0300,-.0012),(.0272,.0010),(.0252,.0030),(.0232,.0012),(.0205,.0032),(.0180,.0006),(.0155,.0028),(.0130,.0014),(.0105,.0034),(.0080,.0042),(.0040,.0044),(-.0050,.0044)]
    k(sheetcut(bl,.0020))
    k(box(.030,.0004,.0011,0).move(.010,.0010,.0016),tint=(.35,.28,.2))
    k(box(.030,.0004,.0011,0).move(.010,-.0010,.0010),tint=(.35,.28,.2))


# On the walls. -------------------------------------------------------------------
def telephone(s):
    at = lambda m: m.turn("y",180).move(-9.85,F+1.42,Z1)
    body_ = (.80,.735,.56)
    c = lambda m,patch="plastic",mode="box",**k: s.add("WallPhone",at(m),patch,mode,**{**dict(tint=body_ if patch=="plastic" else (1,1,1),wear=(.8,.75,.68) if patch=="plastic" else None),**k})
    c(loft(.205,.230,.012,[(0,0),(0,.010),(-.004,.013),(-.01,.013)],4,.002,1))
    shell = loft(.198,.222,.020,[(0,.012),(0,.040,.012),(-.016,.058,.012),(-.022,.060),(-.03,.060)],6,.005,3,bulge=.002)
    lean = lambda p: np.c_[p[:,0]*0,p[:,0]*0,np.where(p[:,2]>.03,-.016*smooth(-.02,.12,p[:,1]),0)]
    c(ease(shell,lean))
    # Dial on the right hand half, handset on the left.
    dx,dy,dz = .036,-.018,.0605
    c(lathe([(.047,0),(.047,.003,.002),(.0435,.0055),(.042,.003),(0,.003)],30,.001,1,axis="z").move(dx,dy,dz))
    face = lathe([(.0418,.0034),(0,.0034)],36,axis="z"); face.uv = face.p[:,:2]/.09+.5
    c(face.move(dx,dy,dz),"dialring","unit",tint=(1,1,1))
    wheel(c,dx,dy,dz+.0062)
    c(tube([(.034,-.024,.006),(.041,-.030,.0095),(.0415,-.031,.013),(.034,-.026,.0135),(.030,-.0235,.0125)],.0014,n=5).move(dx,dy,dz),"steel","uv")
    hx = -.066
    # Hook and handset.
    c(loft(.030,.022,.006,[(0,.03),(0,.074),(-.003,.077),(-.006,.077)],3,.002,1).move(hx,.066,0),"steel")
    for q in (-1,1): c(tube([(hx+q*.011,.066,.072),(hx+q*.0135,.064,.088),(hx+q*.0135,.078,.094)],.0030,n=6),"steel","uv")
    spine = H.curve([(hx,.086,.086),(hx,.082,.107),(hx,.055,.121),(hx,.0,.126),(hx,-.055,.121),(hx,-.088,.107),(hx,-.093,.086)],3)
    n = len(spine); t = np.linspace(0,1,n)
    c(tube(spine,np.interp(t,[0,.14,.3,.5,.7,.86,1],[.0235,.0215,.0130,.0120,.0130,.0215,.0235]),np.interp(t,[0,.14,.3,.5,.7,.86,1],[.0200,.0150,.0098,.0090,.0098,.0150,.0200]),12,up=(1,0,0) if False else (0,0,1),power=.85),"plastic","uv")
    for y,r in ((.088,.0268),(-.095,.0268)):
        cap = lathe([(0,-.001),(r*.55,-.001),(r*.93,.002,.003),(r,.007,.002),(r,.014,.002),(r*.90,.020,.004),(r*.8,.022)],18,.0015,1,axis="z")
        c(cap.move(hx,y,.066),"plastic","uv")
    # Coiled cord. It has not been connected to anything for a long time.
    start = np.array([hx,-.118,.078]); end = F+.55-(F+1.42)
    line = H.curve([(hx,-.112,.080),(hx-.001,-.130,.079),(hx+.004,-.22,.070),(hx+.012,-.40,.052),(hx+.008,-.60,.043),(hx-.004,-.76,.040),(hx-.006,end+.052,.042)],14)
    way = np.r_[0,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))]
    turns = 50; per = 7
    tt = np.linspace(0,1,turns*per+1)
    # Its own weight has pulled the upper coils apart.
    density = 1.55-1.0*(1-tt)**1.0*1.0
    w = np.cumsum(1/density); w = (w-w[0])/(w[-1]-w[0])
    mid = np.stack([np.interp(w*way[-1],way,line[:,i]) for i in range(3)],-1)
    r = .0072*np.interp(tt,[0,.02,.98,1],[.1,1,1,.1])
    a = tt*turns*2*pi
    coil = mid+np.stack([r*np.cos(a),0*a,r*np.sin(a)],-1)
    dark = (.62,.56,.42)
    c(tube(coil,.0021,n=4,ends=False),"plastic","uv",tint=dark,wear=None)
    tail = H.curve([tuple(coil[-1]),(hx-.005,end+.036,.043),(hx-.002,end+.018,.045),(hx-.001,end+.006,.046)],4)
    c(tube(tail,.0022,n=6),"plastic","uv",tint=dark,wear=None)
    c(tube([(hx,-.100,.079),(hx,-.116,.080)],[.0042,.0032],n=7),"rubber","uv")
    for i,(dxx,dzz,l,tone) in enumerate(((-.013,.006,.034,(.35,.33,.30)),(.011,.009,.028,(.75,.62,.30)),(.005,-.010,.038,(.35,.45,.36)),(-.005,-.006,.024,(.55,.32,.26)))):
        b = tail[-1]+[dxx*.10,0,dzz*.10]
        q = np.array([b,b+[dxx*.4,-l*.35,dzz*.4],b+[dxx,-l*.7,dzz],b+[dxx*1.7,-l,dzz*1.4]])
        c(tube(q[:3],.0011,n=5),"plastic","uv",tint=tone,wear=None)
        c(tube([q[2],q[3],q[3]+[dxx*.5,-.004,dzz*.2]],.0007,n=4),"brass","uv",tint=(1.,.72,.55),wear=None)


def wheel(c,dx,dy,z):
    """The finger wheel: a disc with ten holes, cut by its angles."""
    R,ri,r0,rh = .0385,.0165,.0290,.0068
    n = 72
    hole = [np.radians(60-30*i+90) for i in range(10)]
    parts = []
    # A band of plate with round holes: rows across from inside to outside.
    for i,a0 in enumerate(hole):
        m = 12
        b = np.arange(m+1)*2*pi/m
        cx,cy = r0*np.cos(a0),r0*np.sin(a0)
        inner = np.stack([cx+rh*np.cos(b),cy+rh*np.sin(b)],-1)
        # Outer line: the sector of 30 degrees round the hole.
        def sector(q):
            d = q-[cx,cy]
            d = d/np.linalg.norm(d)
            lo,hi = 0.,.05
            for _ in range(26):
                t = (lo+hi)/2
                p = [cx,cy]+d*t
                ang = (np.arctan2(p[1],p[0])-a0+pi)%(2*pi)-pi
                rr = np.hypot(*p)
                if abs(ang)<=np.radians(15) and ri<=rr<=R: lo = t
                else: hi = t
            return [cx,cy]+d*lo
        outer = np.array([sector(q) for q in inner])
        P = np.stack([np.c_[inner,np.full(m+1,.0)],np.c_[outer,np.full(m+1,.0)]])
        parts.append(skin(P,np.broadcast_to([0,0,1.],P.shape),1.,np.zeros((2,m+1,2))))
        wall_ = np.stack([np.c_[inner,np.full(m+1,0.)],np.c_[inner,np.full(m+1,-.0022)]])
        nn = -np.stack([np.cos(b),np.sin(b),0*b],-1)
        parts.append(skin(wall_,np.broadcast_to(nn,wall_.shape),.4,np.zeros((2,m+1,2))))
    # The rest of the circle is whole.
    free = np.linspace(hole[0]+np.radians(15),hole[-1]+2*pi-np.radians(15),9)
    P = np.stack([np.stack([q*np.cos(free),q*np.sin(free),0*free],-1) for q in (ri,R)])
    parts.append(skin(P,np.broadcast_to([0,0,1.],P.shape),1.,np.zeros((2,9,2))))
    parts.append(lathe([(R,-.0024),(R+.0008,-.0014),(R+.0004,-.0002),(R-.0004,0)],36,.0004,1,axis="z"))
    c(join(parts).move(dx,dy,z),"plastic","box",tint=(.78,.72,.55),wear=None)
    c(lathe([(ri+.0006,0),(ri,.0018,.001),(ri-.003,.0022),(ri-.004,.0012),(0,.0012)],28,.0008,2,axis="z").move(dx,dy,z),"steel","uv")
    f = lathe([(ri-.004,.0014),(0,.0014)],24,axis="z")
    c(f.move(dx,dy,z),"china","box",tint=(.85,.80,.68))


def hanger(low=.115,half=.205):
    """Bent from one wire, hook over a nail at the pivot of the hook."""
    hook = [(.004,-.006,0),(.013,.002,0),(.0165,.014,0),(.010,.026,0),(-.004,.029,0),(-.015,.020,0),(-.0165,.008,0),(-.010,-.006,0),(-.001,-.018,0),(0,-.040,0)]
    tri = [(0,-.040,0),(half*.5,-.040-low*.40,0),(half-.02,-.040-low*.86,0),(half,-.040-low,0),(half-.012,-.052-low,0),(0,-.050-low,0),(-half+.012,-.052-low,0),(-half,-.040-low,0),(-half+.02,-.040-low*.86,0),(-half*.5,-.040-low*.40,0),(0,-.040,0)]
    return hook,tri


def wallthings(s):
    west = lambda m,z,y: m.turn("y",90).move(W0,y,z)
    c = lambda m,patch,z,y,mode="auto",node="Hooks",**k: s.add(node,west(m,z,y),patch,mode,**k)
    # A board with two coat hooks, one of them with an empty hanger.
    z,y = 1.22,F+1.72
    c(loft(.36,.082,.006,[(0,0),(0,.014,.003),(-.006,.018),(-.01,.018)],3,.002,2),"wood",z,y,"box",grain="z",tint=(.8,.76,.72))
    for dx in (-.10,.10):
        c(loft(.026,.060,.012,[(0,0),(-.001,.003),(-.004,.0045),(-.006,.0045)],4,.001,1).move(dx,0,.018),"iron",z,y,"box",tint=(1.6,1.4,1.2))
        c(tube(H.curve([(dx,-.012,.020),(dx,-.026,.030),(dx,-.030,.046),(dx,-.014,.055)],4),[.0055]*12+[.0065],n=8),"iron",z,y,tint=(1.7,1.5,1.3))
        c(tube(H.curve([(dx,.012,.020),(dx,.020,.045),(dx,.040,.068),(dx,.052,.070)],4),[.0055]*12+[.0085],n=8),"iron",z,y,tint=(1.7,1.5,1.3))
    hook,tri = hanger()
    w = join([tube(H.curve([(*p[:2],p[2]) for p in hook],4),.00135,n=6),tube(tri,.00135,n=6)])
    w = w.turn("z",3).turn("y",16).move(.10,.006,.058)
    c(w,"steel",z,y,tint=(.55,.52,.48))
    c(tube([(.10+.003,-.018,.058),(.1015,-.030,.058),(.1005,-.040,.058)],.0030,n=6),"steel",z,y,tint=(.5,.47,.44))
    # The calendar on its nail, its lower corners standing off.
    z,y = .52,F+1.52
    def page(u,v):
        x = (u-.5)*.26
        return (x,(v-.5)*.38,.0025+.012*(1-v)**2*(1+.5*np.sin(u*3))+.010*(1-v)**4*(2*u-1)**2)
    for flip in (False,True):
        g = grid(page,8,12,flip)
        c(g.like(g.p+g.n*.0004,g.n),"calendar" if g.n[:,2].mean()>0 else "legal",z,y,"unit",tint=(1,1,1) if g.n[:,2].mean()>0 else (.8,.8,.95))
    c(H.run([(0,-.010),(.0042,-.010),(.0055,0),(.0042,.008),(0,.008)],-.131,.131,.001,inner=9.),"alu",z,y+.188,"box",tint=(.6,.55,.45))
    for dz,dy in ((0,.204),(-.62,-.02),(.31,.31)):
        nail = join([tube([(0,-.0006,0),(0,.001,.014)],.0011,n=6),lathe([(0,.0125),(.0032,.0125),(.0032,.0140),(0,.0144)],10,.0003,axis="z").move(y=.001)])
        c(nail,"iron",z-dz,y+dy,tint=(1.8,1.6,1.4))
    # Where a frame has hung the paper kept its colour. Only the nail is left there.
    m = flat(loft(.68,.42,.006,[(0,0),(0,.010,.005),(-.006,.012),(-.01,.012)],3,.003,2)).turn("y",90).turn("y",3)
    face = m.n[m.t].mean(1)[:,1]>.8
    at = (-8.735,F,.95)
    # The mat has its own patch across the whole top.
    g = Mesh(m.p,m.n,m.t,m.e)
    back = g.turn("y",-93)
    g.uv = np.c_[back.p[:,0]/.70+.5,back.p[:,2]/.44+.5]
    s.add("Mat",g.move(*at),"mat","unit")


def lamp(s):
    x,z = TABLE[0],TABLE[2]
    at = lambda m: m.move(x,F,z)
    c = lambda m,patch="enamel",mode="uv",**k: s.add("Lamp",at(m),patch,mode,**k)
    H0 = TOP-F
    y = 1.72        # The rim of the shade over the floor.
    c(lathe([(.052,H0),(.052,H0-.006,.003),(.040,H0-.022,.008),(.012,H0-.030,.004),(0,H0-.031)][::-1],24,.002,2),"enamel",tint=(.85,.83,.76))
    c(tube([(0,H0-.028,0),(.0008,(H0+y)/2,0),(0,y+.165,0)],.0033,n=7),"cloth",tint=(.35,.30,.24))
    c(lathe([(0,y+.172),(.010,y+.170),(.017,y+.158,.004),(.021,y+.118,.004),(.030,y+.112)][::-1],18,.002,2),"brass",tint=(.6,.55,.48))
    out = [(.028,y+.114),(.055,y+.106,.012),(.105,y+.070,.03),(.158,y+.022,.03),(.180,y+.003),(.1835,y+.001,.0015),(.1835,y-.002,.0015),(.1795,y-.002,.001),(.156,y+.018,.03),(.103,y+.066,.03),(.054,y+.1025,.012),(.018,y+.108)]
    q = lathe(out[::-1],36,.004,2)
    inside = q.n[:,1]<0
    tone = np.where((inside&(q.p[:,1]>y-.001))[:,None],[.80,.74,.60],[.42,.52,.46])
    q.tone = tone
    c(q,"enamel",wear=(.35,.30,.26))
    c(lathe([(.0165,y+.110),(.0165,y+.078,.002),(.0145,y+.072),(.0135,y+.072)][::-1],16,.001),"china",tint=(.85,.8,.7))
    bulb = lathe([(.0130,y+.076),(.0135,y+.066),(.0190,y+.046,.02),(.0295,y+.018,.025),(.0285,y-.004,.02),(.016,y-.019,.015),(0,y-.0215)][::-1],24,.004,3)
    dead = lambda p: np.clip(np.array([.60,.56,.52])*(.10+.90*smooth(y+F-.022+.0,y+F+.040,p[:,1]+.006*lumps(3,.02)(p)))[:,None],.03,1) if False else np.interp(p[:,1],[y-.021,y-.004,y+.02,y+.05],[.055,.09,.30,.45])[:,None]*np.array([1.,.95,.86])
    c(bulb.shade(dead),"china")


def shirt(s):
    import kitchen_shirt
    kitchen_shirt.make(s)


ORDER = ["Room","Panes","Counter","Icebox","Stove","Lamp","LightSwitch","Table","ChairOne","ChairTwo","Blanket","CupTwo","Cup","Tea","Spill","Pad","PadFace","Pencil","KeyExchange","KeyHouse","WallPhone","Shirt","Hooks","Mat"]
LOOSE = {"ChairOne","ChairTwo","Blanket","CupTwo","Cup","Tea","Spill","Pencil","KeyExchange","KeyHouse"}


def openness(s,rays):
    """How much of its surroundings each point sees, within a hand and a half.
    Things that move cast no such shade upon the others."""
    fixed = Shadow()
    got = {}
    for name,parts in s.nodes.items():
        at = np.array(PLACED.get(name,(0,0,0)),float)
        for kind,m in parts.items():
            (p,n,*_),f = m.arrays()
            got[name,kind] = (p+at,n,f)
            if name not in LOOSE and kind in ("sheet","paper"): fixed.add(p+at,f)
    pair = {"ChairOne":["ChairOne"],"ChairTwo":["ChairTwo","Blanket"],"Blanket":["ChairTwo","Blanket"],"CupTwo":["CupTwo","Blanket"]}
    for (name,kind),(p,n,f) in got.items():
        m = s.nodes[name][kind]
        if kind!="sheet": continue
        shade = fixed
        if name in LOOSE:
            shade = Shadow()
            for k in pair.get(name,[name]):
                a = got.get((k,"sheet"))
                if a: shade.add(a[0],a[2])
        key = np.c_[np.round(p*1e3),np.round(n*20)].astype(np.int64)
        _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True)
        light = shade.sky(p[first],n[first],.45 if name in ("Room","Icebox","Counter","Stove","Table") else .12,rays)[0][back.reshape(-1)]
        light = np.clip(light*1.06,0,1)
        if name=="Room":
            # Corners of a wall lie far apart. What stands before it would throw long
            # splinters of shade, so a wall carries no occlusion but an even one.
            bare = np.zeros(len(p),bool)
            for axis,at_ in ((0,W0),(0,W1),(1,TOP),(2,Z0),(2,Z1)): bare |= (np.abs(p[:,axis]-at_)<2e-4)&(np.abs(n[:,axis])>.99)
            light[bare] = .92
            light = np.where((p[:,1]<F+1e-3)&(n[:,1]>.99),.45+.55*light,light)
        k = 0
        for c in m.cols[4]:
            a = light[k:k+len(c)]
            c[:,3] = a
            # Dust and grease stay where no cloth gets to.
            if name not in LOOSE or "Chair" in name: c[:,:3] *= (1.-np.array([.22,.28,.36])*smooth(.55,.12,a)[:,None])
            k += len(c)


HELD = {"Cup","Tea","Spill","Pencil","KeyExchange","KeyHouse","PadFace","Pad","CupTwo","Panes"}


def unseen(s):
    """Drop what neither the player nor the burner ever sees: the undersides,
    what stands against a wall. Whatever is taken up keeps all its sides."""
    eyes = [(x,y,z) for y in (1.91,1.62) for x in (-12.35,-11.7,-11.0,-10.3,-9.6,-8.95) for z in (-.80,-.35,.1,1.42)]
    eyes += [(-9.6,1.91,.55),(-9.6,1.3,.6),(-8.75,1.3,.2),(-10.4,1.3,-.5),(-11.6,1.3,-.5),(-8.2,1.9,.95),(-7.7,1.9,-.5),(-7.7,1.9,.4),(-7.7,1.9,1.2),(-9.42,1.75,-.85),(-9.42,1.5,-.80),(-9.1,1.75,-.85),(-9.8,1.75,-.85),(-9.30,1.62,1.2),(-10.1,1.5,1.2),(-9.7,1.2,1.0)]
    lamp = STOVE+[.17,.955,.12]
    eyes += [tuple(lamp+[.045*np.cos(a),.0,.045*np.sin(a)]) for a in np.arange(6)*pi/3]+[tuple(lamp+[0,.06,0]),tuple(lamp+[0,.14,0])]
    block = Shadow()
    all_ = []
    for name,parts in s.nodes.items():
        for kind,m in parts.items():
            p = np.vstack(m.cols[0])+np.array(PLACED.get(name,(0,0,0)),float); f = np.vstack(m.faces); n = np.vstack(m.cols[1])
            if kind!="glass" and name not in ("Cup","Tea","Spill","CupTwo","Pencil","KeyExchange","KeyHouse","Blanket"): block.add(p,f)
            if name not in HELD and kind=="sheet": all_.append((name,m,p,f,n))
    # The chairs do not stay where they are.
    for name,m,p,f,n in all_:
        moved = [np.zeros(3)]
        if name in ("ChairTwo","Blanket"): moved = [np.zeros(3),np.array([-.62,0,0])]
        c = p[f]; mid = c.mean(1)
        g = np.cross(c[:,1]-c[:,0],c[:,2]-c[:,0]); g = un(g)
        seen = np.zeros(len(f),bool)
        for e in eyes:
            for shift in moved:
                e_ = np.array(e)-shift
                left = np.flatnonzero(~seen&(((e_-mid)*g).sum(1)>-.02))
                if not len(left): continue
                for k in range(4):
                    q = mid[left] if k==0 else mid[left]*.25+c[left,k-1]*.75
                    d = e_-q; far = np.linalg.norm(d,axis=1); d = d/far[:,None]
                    ok = block.clear(q+g[left]*.0008+d*.0006,d,np.maximum(far-.02,.001))
                    seen[left[ok>0]] = True
        # A neighbour of something seen stays, so that no edge shows a gap.
        key = np.round(p*2e3).astype(np.int64)
        _,idx = np.unique(key,axis=0,return_inverse=True); idx = idx.reshape(-1)
        near = np.zeros(idx.max()+1,bool); near[idx[f[seen]].reshape(-1)] = True
        keep = seen|(near[idx[f]].sum(1)>=2) if name not in ("Room",) else seen|near[idx[f]].any(1)
        if name=="Shirt": keep |= g[:,0]>-.05  # The walls of a deep fold slip between the rays.
        print(f"{name:12} sees {seen.sum()} of {len(f)}, keeps {keep.sum()}")
        f = f[keep]
        used = np.zeros(len(p),bool); used[f] = True
        rank = np.cumsum(used)-1
        m.cols = [[np.vstack(c_)[used]] for c_ in m.cols]
        m.faces = [rank[f]]; m.count = int(used.sum())


def build(draft=False):
    t = time.time()
    sheet = kitchen_paint.sheet(BUILD/"cache")
    s = Shop(sheet)
    for f in (room,switch,counter,icebox,stove,lamp,table): f(s)
    chair(s,"ChairOne",1.); chair(s,"ChairTwo",-1.)
    for f in (blanket,cups,pad,keys,telephone,wallthings,shirt): f(s)
    openness(s,12 if draft else 96)
    unseen(s)
    if not draft:
        import kitchen_thin
        kitchen_thin.thin(s,53000)
    print("built in",round(time.time()-t,1),"s")
    return s


def main():
    draft = "--draft" in sys.argv
    BUILD.mkdir(parents=True,exist_ok=True)
    s = build(draft)
    for name in ORDER:
        parts = s.nodes.get(name)
        assert parts,name
        p = np.vstack([np.vstack(m.cols[0]) for m in parts.values()])
        print(f"{name:12}{sum(tris(m) for m in parts.values()):7}  {np.round(p.min(0),3)} {np.round(p.max(0),3)}")
    if "--count" in sys.argv:
        got = {}
        for n,*l,p,a,b in s.log:
            k = (n,p,tuple(x for x in l if x<1130)); q = got.get(k,(0,0,0)); got[k] = (q[0]+b,q[1]+a,q[2]+1)
        for k,q in sorted(got.items(),key=lambda x:-x[1][0])[:70]: print("#",*k,q)
    if "--no-ship" not in sys.argv:
        ship(OUT/"kitchen.glb",[(name,[(k,m,None) for k,m in s.nodes[name].items()]) for name in ORDER])
        s.sheet.top = 2048
        s.sheet.save("kitchen",OUT)
    if "--look" in sys.argv:
        import kitchen_look
        kitchen_look.look(s,PLACED,sys.argv[sys.argv.index("--look")+1:],BUILD)


if __name__=="__main__": main()
