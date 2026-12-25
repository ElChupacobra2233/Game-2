"""Build the walkway, both banks of the river and Fire 2.

    ~/.venv-kit/bin/python tools/town/motel_out/walkway_make.py [--keep-sheet] [--draft] [--things]

Writes into game/town/motel: walkway_sheet.webp and walkway_relief.webp (what
things are made of), walkway.glb (everything fixed, with the shade of the sky and
of the four lamps of place.gd in its corners), walkway_things.glb (plank, chain,
bottle, drift, the lamp behind the gap), walkway_ground.glb with walkway_ground_stuff,
_lie and _light.png. About a minute, or ten seconds with --things, which writes the
things alone. Then: godot --headless --path game --import
"""
import json
import subprocess
import sys
import numpy as np
from scipy import ndimage
from scipy.spatial import ConvexHull
from PIL import Image
sys.dont_write_bytecode = True
import walkway_paint as W
from walkway_paint import OUT,ROOT
from lot_kit import Mesh,Sheet,mix,smooth,turn,unit,upright,write
TMP = ROOT/"build"/"town"/"walkway"
UP = np.array([0.,1.,0.])
LAY = np.array([[0.,0.,1.],[1.,0.,0.],[0.,1.,0.]])		# A board along z, its face up.
WEST = np.array([[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]])		# A board on a wall that looks west.
WATER,NEAR,WIDE = -1.15,19.,1.1
GAP = (-2.6,-3.55)
PIPE_Y,PIPE_R = -.5,.3
GRATE = -.022		# Its top. The planks on it end at 0, where place.gd has its floor.
PIERS = [11.,1.6,-8.4]
FIR = (9.2,2.5,-21.6)
LAMPS = [(FIR,.5),((-8.4,2.5,-33.1),.08),((.4,2.5,-33.7),.3),((8.,1.4,-33.8),.3)]

# Land. -----------------------------------------------------------------------
_noise = ndimage.gaussian_filter(np.random.default_rng(5).normal(size=(256,256)),2.,mode="wrap")
_noise /= _noise.std()
def cloud(x,z,size,k=0,sharp=2):
    """Noise from 0 to 1 at places of the world, its largest feature so many metres."""
    out,sum_ = 0.,0.
    for o in range(sharp):
        a = np.stack([np.asarray(x)*2.**o/size*8.+k*37.3+o*11.,np.asarray(z)*2.**o/size*8.+k*71.7+o*5.])
        out = out+ndimage.map_coordinates(_noise,a%256,order=1,mode="grid-wrap")*.55**o
        sum_ += .55**(2*o)
    return np.clip(.5+out/np.sqrt(sum_)*.21,0.,1.)

def course(x):
    """Where the middle of the river runs: straight here, then away to both sides."""
    x = np.asarray(x,float)
    return -np.sign(x)*.0040*np.maximum(0.,np.abs(x)-26.)**2

def height(x,z):
    """The land. d is how far behind the edge of the bank a place lies."""
    x,z = np.asarray(x,float),np.asarray(z,float)
    off = z-course(x)
    d = np.abs(off)-NEAR
    wild = smooth(22.5,38.,np.abs(x))
    back = np.where(off<0.,smooth(25.,31.,d),smooth(13.5,20.,d))
    free = np.maximum(wild,back)
    low = np.where(d<0.,np.maximum(d*.66,-3.4),0.)
    low = low+np.where(d<0.,smooth(0.,-.6,d),free)*(cloud(x,z,9.,1)-.5)*(.7+.9*free)
    low = low+np.where(d<0.,smooth(0.,-1.1,d),0.)*((cloud(x,z,3.4,12)-.5)*1.1+(cloud(x,z,1.7,13)-.5)*.35)
    start = np.where(off<0.,mix(25.,6.,wild),mix(14.,6.,wild))
    hill = .20*np.maximum(0.,d-start)*(.6+.8*cloud(x,z,60.,2))
    return low+hill*smooth(0.,8.,d-start)+free*smooth(0.,6.,d)*.55

def land(x,z): return float(height(np.array([x]),np.array([z]))[0])

U_AT = ([-170.,-26.,26.,170.],[0.,.19,.81,1.])
V_AT = ([-190.,-48.,-17.,17.,37.,190.],[0.,.10,.53,.565,.90,1.])
def sheet_at(x,z): return np.interp(x,*U_AT),np.interp(z,*V_AT)

def rows_faces(r,c):
    k = np.arange(r*c).reshape(r,c)
    a,b,d,e = k[:-1,:-1],k[:-1,1:],k[1:,:-1],k[1:,1:]
    return np.concatenate([np.stack([a,b,d],-1).reshape(-1,3),np.stack([b,e,d],-1).reshape(-1,3)])

class Plain:
    """Stands in for a sheet where the coordinates are given."""
    def at(self,name,u,v): return np.stack(np.broadcast_arrays(u,v),-1)

def ground():
    """In pieces, so that what lies behind one is not worked out. The bed of the
    river ends where nobody sees it any more."""
    out = []
    far = np.r_[26.,29.,33.,38.,44.,51.,59.,68.,78.,89.,101.,114.,128.,142.,156.,170.]
    x = np.r_[-far[::-1],np.linspace(-24.3,24.3,44),far]
    d = np.r_[-3.0,-2.4,-2.,-1.6,-1.2,-.8,-.4,0.,.5,2.,5.,9.,14.,18.,23.,29.,37.,47.,60.,78.,100.]
    # Under the motel it dips: there the floors lie at nought, and two things at one height tear.
    edges = [e-NEAR for e in (34.05,34.13,39.2,41.1)]
    for side in (-1.,1.):
      d_ = np.sort(np.r_[d,edges]) if side<0. else d
      for part,(i,j) in enumerate(((0,17),(16,60),(59,76))):
        m = Mesh(Plain())
        out.append(("Ground%d%d"%(side>0.,part),m))
        X,D = np.meshgrid(x[i:j],d_)
        Z = course(X)+side*(NEAR+D)
        Y = height(X,Z)
        flat = (np.abs(X)<21.5)&(D>=0.)&(D<(24. if side<0. else 13.))
        Y = np.where(flat,0.,Y)
        if side<0.: Y = np.where((np.abs(X)<15.3)&(D>34.1-NEAR)&(D<41.-NEAR),-.35,Y)
        p = np.stack([X,Y,Z],-1)
        n = m._normals(p)
        n = np.where(n[...,1:2]<0.,-n,n)
        n = np.where(flat[...,None],UP,n)
        # The bank and the woods are darker than what boots and wheels keep clean.
        dim = mix(.62,1.,smooth(-.5,.3,D)*(1.-.35*smooth(21.,27.,np.abs(X))))
        m.tone = np.repeat(dim.reshape(-1,1),3,1)
        u,v = sheet_at(X,Z)
        m._quads(p,n,np.broadcast_to([1.,0.,0.],p.shape),np.stack([u,v],-1))
    return out

def ground_sheets(n=1024):
    px = (np.arange(n)+.5)/n
    X,Z = np.meshgrid(np.interp(px,U_AT[1],U_AT[0]),np.interp(px,V_AT[1],V_AT[0]))
    off = Z-course(X)
    d = np.abs(off)-NEAR
    south = off>0.
    ax = np.abs(X)
    a,b,c = cloud(X,Z,7.,3,3),cloud(X,Z,2.2,4,3),cloud(X,Z,18.,5)
    # Broken asphalt in the yard, whole but old asphalt in the court.
    paved_s = smooth(15.5,13.,d+3.*(b-.5))*smooth(-13.5,-10.5,X+3.*(b-.5))*smooth(19.,16.,X)
    paved_n = smooth(20.5,18.6,ax+1.4*(b-.5))*smooth(24.,21.,d)
    edge = smooth(.15,1.3,d+1.1*(b-.5))
    paved = np.where(south,paved_s,paved_n)*edge
    crumb = np.where(south,smooth(.46,.66,.6*a+.4*b),smooth(.56,.80,.6*a+.4*b)*.30)		# Under half: ground_at lifts the water where two stand equal.
    crack = np.where(south,smooth(.36,.55,cloud(X,Z,5.,6,3)),smooth(.48,.62,cloud(X,Z,5.,7,3)))
    # The way in from the road: out of the south, over the yard, into the bay.
    way = np.exp(-((X+3.+.018*np.maximum(0.,Z-33.)**2)/3.)**4)*smooth(29.,33.,Z)*south
    tracks = np.zeros_like(X)
    for bend,at in ((.0,-3.4),(.55,-2.2)):		# To the bay, and round to where one waits.
        path = at-.018*np.maximum(0.,Z-33.)**2+bend*np.maximum(0.,31.-Z)**1.5*.6
        for s in (-.8,.8): tracks = np.maximum(tracks,np.exp(-((X-path-s+.35*(b-.5))/.17)**4)*smooth(22.,25.,Z)*south)
    tracks *= smooth(.25,.5,cloud(X,Z,3.,8))
    gravel = np.maximum(paved*crumb*.95,(1.-paved)*np.maximum(way,smooth(.75,.25,b)*.62*smooth(4.,1.,np.abs(d))*(ax<24.)))
    grass = (1.-paved)*(1.-way)*smooth(.33,.55,.5*a+.5*c)*smooth(-1.1,.2,d)
    grass *= 1.-.8*smooth(16.,30.,d)
    mud = np.clip((1.-paved)*(1.-gravel)*(1.-grass),0.,1.)
    leaves = np.clip((1.-paved)*smooth(9.,22.,d)*.8+paved*(smooth(.60,.74,b)*.75*np.where(south,smooth(3.,9.,-X)+.3*smooth(.62,.7,a),smooth(13.5,18.,ax)+.25*smooth(.62,.7,a))),0.,1.)
    grass,mud = grass*(1.-leaves),mud*(1.-leaves)
    slab = (ax<1.72)*(d<1.0)*(d>-.6)+((X>4.2+.5*(b-.5))&(X<14.2)&(Z>20.5)&(Z<32.3))*1.
    keep = 1.-slab
    crack = np.clip(paved*crack*(1.-gravel)*keep,0.,1.)
    # Water in whatever is low.
    low = .55*cloud(X,Z,6.5,9,2)+.30*cloud(X,Z,2.6,10,2)+.15*c
    # In the court broad ones. Finer hollows run together.
    low = np.where(south,low,.90*cloud(X,Z,6.5,9,1)+.10*cloud(X,Z,2.6,10,1))
    high = np.interp(low,[.30,.46,.56,.64,.74],[.36,.450,.492,.520,.545])
    high = np.where(south,high+.05*tracks+.012,high)
    # Two that are meant: at the foot of the fir, and before the ice machine.
    for x,z,w,l in ((7.4,-22.3,2.4,1.5),(1.6,-27.6,2.6,1.3)):
        off = np.hypot((X-x)/w,(Z-z)/l)+.9*(low-.5)+.5*(b-.5)
        high = np.maximum(high,np.interp(off,[0.,.75,1.,1.5],[.56,.53,.49,.40]))
    # Whoever arrives stands on the crown of the yard.
    high = mix(high,np.minimum(high,.455),south*np.exp(-((X-.4)/2.6)**4-((Z-24.6)/3.4)**4))
    high = high*paved+(1.-paved)*(.25+.30*tracks*way+.22*way*smooth(.5,.62,low))
    high = np.where(slab>0.,.44,high)
    high = np.where(d<.5,np.minimum(high,.42),high)
    high = np.where(d<0.,.2,high)
    # Round every puddle the stones are soaked before the water covers them.
    rim = np.exp(-((high-.468)/.034)**2)*paved*keep*np.where(south,1.,.45)
    lie = np.dstack([high,np.clip(tracks*.95+paved*.25*smooth(.4,.7,c)+np.where(south,0.,paved*smooth(6.,2.,np.abs(d-7.))*.5)+.95*rim,0.,1.),leaves*keep,slab])
    gravel,mud,grass = gravel*keep,np.clip(mud+tracks*(1.-paved)*.6+.30*smooth(.47,.54,high)*paved,0.,1.)*keep,grass*keep*(1.-tracks)
    for label,sheet in (("stuff",np.dstack([crack,gravel*(1.-leaves),mud,grass])),("lie",lie)):
        Image.fromarray(np.round(np.clip(sheet,0.,1.)*255.).astype(np.uint8),"RGBA").save(OUT/f"walkway_ground_{label}.png",optimize=True)

# Small parts. ----------------------------------------------------------------
def run(m,line,radius,name,sides=6,piece=None,open_=1.):
    """Round stock whose patch repeats without being turned back: cable, pipe."""
    q = np.asarray(line,float)
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    piece = piece or m.sheet.metres[name][0]
    k = max(1,int(round(way[-1]/piece)))
    s = np.linspace(0.,way[-1],k+1)
    q = np.stack([np.interp(s,way,q[:,i]) for i in range(3)],1)
    along = unit(np.gradient(q,axis=0) if k>1 else np.repeat(q[1:]-q[:1],2,0))
    x = unit(np.cross(along,UP))
    y = np.cross(x,along)
    a = np.linspace(0.,2.*np.pi,sides+1)
    # Half round from the foot, so that the top is at the middle of the patch.
    out = -np.cos(a)[None,:,None]*y[:,None]+np.sin(a)[None,:,None]*x[:,None]
    p = q[:,None]+out*radius
    for i in range(k):
        uv = m.sheet.at(name,np.repeat([[0.],[1.]],sides+1,1),np.repeat((a/(2.*np.pi))[None],2,0))
        m._quads(p[i:i+2],out[i:i+2],np.repeat(along[i:i+2,None],sides+1,1),uv,open_)

def strip(m,line,wide,deep,name,vs,flat=(1.,0.,0.),u0=0.):
    """A flat bar on edge along a line: its top and both sides."""
    q = np.asarray(line,float)
    k = len(q)
    x = np.asarray(flat,float)*wide*.5
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    u = np.clip(u0+way/m.sheet.metres[name][0],0.,1.)
    along = unit(np.gradient(q,axis=0))
    up = unit(np.cross(along,np.asarray(flat,float)))
    up = np.where(up[:,1:2]<0.,-up,up)
    low = q-up*deep
    t = np.repeat(along[:,None],2,1)
    U = np.repeat(u[:,None],2,1)
    for a,b,n,v in ((q-x,q+x,up,vs[1]),(low-x,q-x,-np.broadcast_to(x,q.shape),vs[0]),(low+x,q+x,np.broadcast_to(x,q.shape),vs[0])):
        m._quads(np.stack([a,b],1),np.repeat(unit(n)[:,None],2,1),t,m.sheet.at(name,U,np.broadcast_to(v,(k,2))))

def box(m,c,size,name,us,vs,axes):
    """A bar without broken edges, for what is too thin to show them."""
    c,h,axes = np.asarray(c,float),np.asarray(size,float)*.5,np.asarray(axes,float)
    for a,b,k in ((0,1,2),(0,2,1)):
        for s in (-1.,1.):
            p = np.array([[c+axes[a]*h[a]*i+axes[b]*h[b]*j+axes[k]*h[k]*s for i in (-1.,1.)] for j in (-1.,1.)])
            v = np.array([[vs[0]]*2,[vs[1]]*2]) if k==2 else np.array([[vs[1]-.03]*2,[vs[1]]*2])
            m._quads(p,np.broadcast_to(axes[k]*s,p.shape),np.broadcast_to(axes[0],p.shape),m.sheet.at(name,[us,us],v))

def tiles(m,o,ux,uy,long,tall,name,start=(0.,0.)):
    """A wall covered with a patch over and over. Its face is ux cross uy."""
    o,ux,uy = (np.asarray(a,float) for a in (o,ux,uy))
    w,h = m.sheet.metres[name]
    def cuts(l,s,size):
        edge = np.r_[0.,np.arange(np.ceil((s+1e-6)/size)*size-s,l-1e-6,size),l]
        return [(a,b,((a+s)%size)/size,((a+s)%size+(b-a))/size) for a,b in zip(edge[:-1],edge[1:]) if b-a>1e-5]
    n = np.cross(ux,uy)
    for a,b,u0,u1 in cuts(long,start[0],w):
        for c,d,v0,v1 in cuts(tall,start[1],h):
            g,f = np.meshgrid([0.,1.],[0.,1.])
            p = o+(a+(b-a)*g)[...,None]*ux+(c+(d-c)*f)[...,None]*uy
            m._quads(p,np.broadcast_to(n,p.shape),np.broadcast_to(ux,p.shape),m.sheet.at(name,u0+(u1-u0)*g,v0+(v1-v0)*f))

def leaf(m,at,long,rng,tilt=.25):
    """A wet leaf: two halves along its rib."""
    a = rng.random()*6.283
    d = np.array([np.cos(a),rng.normal()*tilt,np.sin(a)])
    s = unit(np.cross(UP,d))
    w = long*.29
    t = np.array([0.,.3,.7,1.])
    wide = np.array([.05,.95,.8,.04])*w
    rib = np.asarray(at,float)+(t-.5)[:,None]*d*long
    curl = rng.uniform(.0,.35)
    p = np.stack([rib-s*wide[:,None]+UP*wide[:,None]*curl,rib,rib+s*wide[:,None]+UP*wide[:,None]*curl],1)
    n = m._normals(p)
    n = np.where(n[...,1:2]<0.,-n,n)
    v = np.stack([.5-wide/w*.5,np.full(4,.5),.5+wide/w*.5],1)
    m._quads(p,n,np.broadcast_to(d,p.shape),m.sheet.at("leaf%d"%rng.integers(4),np.repeat(t[:,None],3,1),v))

def weed(m,at,rng,long,way=(0.,-1.,0.),name="weed",wide=.006,bend=.35):
    q = np.asarray(at,float)
    d = unit(np.asarray(way,float)+rng.normal(size=3)*.25)
    line = [q]
    for _ in range(4):
        d = unit(d+rng.normal(size=3)*bend+np.asarray(way,float)*.4)
        q = q+d*long/4.
        line.append(q)
    q = np.array(line)
    x = unit(np.cross(np.gradient(q,axis=0),rng.normal(size=3)))
    half = wide*np.array([1.,.95,.8,.5,.08])*.5
    p = np.stack([q-x*half[:,None],q+x*half[:,None]],1)
    v = rng.random()*.8
    m._quads(p,m._normals(p),np.repeat(unit(np.gradient(q,axis=0))[:,None],2,1),m.sheet.at(name,np.repeat(np.linspace(0.,1.,5)[:,None],2,1),np.tile([v,v+.15],(5,1))))

def rock(m,at,size,rng,flat=.7):
    pts = unit(rng.normal(size=(11,3)))*rng.uniform(.75,1.,(11,1))*[1.,flat,rng.uniform(.6,.95)]*size*.5
    pts = pts@turn(rng.random()*6.28,rng.normal()*.35,rng.normal()*.35)
    hull = ConvexHull(pts)
    m.tone = tuple(np.array([1.,.98,.95])*rng.uniform(.62,1.12))
    off = rng.random(2)*[.6,.5]
    for f,e in zip(hull.simplices,hull.equations):
        n = e[:3]
        if n[1]<-.55: continue
        x = unit(np.cross(UP,n)+[1e-4,0.,0.])
        y = np.cross(n,x)
        q = pts[f]
        uv = np.stack([q@x,q@y],1)
        uv = (uv-uv.min(0))/[1.1,.84]+off*np.clip(1.-size,0.,1.)
        soft = unit(n*1.5+unit(q))
        m.put(q+at,soft,np.broadcast_to(x,(3,3)),m.sheet.at("stone",np.clip(uv[:,0],0.,1.),np.clip(uv[:,1],0.,1.)),[(0,1,2)])
    m.tone = (1.,1.,1.)

def branch(m,at,way,long,thick,rng,twigs=7):
    q,d = np.asarray(at,float),unit(np.asarray(way,float))
    line = [q]
    for _ in range(6):
        d = unit(d+rng.normal(size=3)*[.16,.05,.16])
        q = q+d*long/6.
        line.append(q)
    r = thick*np.linspace(1.,.25,7)
    m.pipe(line,r,"bark",7)
    for _ in range(twigs):
        i = rng.integers(2,6)
        a = unit(d+rng.normal(size=3)*[.9,.45,.9]+UP*.15)
        p,l = line[i],long*rng.uniform(.10,.30)
        m.pipe([p,p+a*l*.5,p+unit(a+rng.normal(size=3)*.35)*l],[r[i]*.45,r[i]*.3,.002],"bark",4,caps=False)

# The walkway. ----------------------------------------------------------------
BEARERS = [18.75,17.3,15.75,14.25,12.8,11.2,9.75,8.3,6.75,5.2,3.75,2.3,.75,-.8,-2.28,-3.93,-5.3,-6.75,-8.25,-9.7,-11.25,-12.7,-14.25,-15.8,-17.2,-18.75]

def main_pipe(m,rng):
    run(m,[(0.,PIPE_Y,z) for z in np.arange(20.,-20.1,-2.)],PIPE_R,"pipe",22)
    for z in (16.6,11.9,7.3,.0,-5.9,-12.0,-16.9):
        old = m.within((0.,PIPE_Y,z),[[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]])
        m.lathe([(.298,-.046),(.408,-.046),(.412,-.003),(.398,0.),(.412,.003),(.408,.046),(.298,.046)],"scale",18,v=(0.,.4,.48,.5,.52,.6,1.))
        m.frame = old
        for k in range(9 if z in (.0,-5.9) else 0):
            a = 2.*np.pi*(k+.5)/9.
            c = np.array([np.cos(a)*.357,PIPE_Y+np.sin(a)*.357,z])
            for s in (-1.,1.): m.bolt(c+[0.,0.,s*.046],(0.,0.,s),.017,.016,"scale")

def bearers(m,rng):
    """Channel iron across, on a saddle bent over the pipe."""
    for z in BEARERS:
        lean = rng.normal()*.012
        ax = turn(lean,0.,rng.normal()*.004)
        old = m.within((0.,0.,z),ax)
        top = GRATE-.030
        m.slab((0.,top-.006,0.),(1.30,.055,.008),"angle",axes=[[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]],bevel=.002)
        box(m,(0.,top-.045,.024),(1.30,.082,.007),"angle",(0.,1.),(.1,.4),np.eye(3))
        # The saddle: a strap over the crown, its feet bolted under the channel.
        a = np.linspace(-1.05,1.05,11)
        line = np.stack([np.sin(a)*(PIPE_R+.008),PIPE_Y+np.cos(a)*(PIPE_R+.008),np.zeros(11)],1)
        p = np.stack([line-[0.,0.,.045],line+[0.,0.,.045]],1)
        n = np.repeat(np.stack([np.sin(a),np.cos(a),0.*a],1)[:,None],2,1)
        t = np.repeat(np.stack([np.cos(a),-np.sin(a),0.*a],1)[:,None],2,1)
        m._quads(p+n*.006,n,t,m.sheet.at("scale",np.repeat(np.linspace(0.,1.,11)[:,None],2,1),np.tile([0.,.36],(11,1))))
        for s in (-1.,1.):
            m._quads(np.stack([line+[0.,0.,s*.045],line+[0.,0.,s*.045]+n[:,0]*.006],1),np.broadcast_to([0.,0.,s],(11,2,3)),t,m.sheet.at("scale",np.repeat(np.linspace(0.,1.,11)[:,None],2,1),np.tile([.4,.45],(11,1))))
            # A leg from the saddle up to the channel, and the rod that ties it.
            foot = np.array([s*.215,PIPE_Y+.232,0.])
            head = np.array([s*.250,top-.012,0.])
            box(m,(foot+head)*.5,(np.linalg.norm(head-foot)+.02,.080,.008),"angle",(.2,.6),(.2,.45),[unit(head-foot),[0.,0.,1.],np.cross(unit(head-foot),[0.,0.,1.])])
            m.pipe([(s*.33,top-.02,-.012),(s*.335,PIPE_Y+.02,-.012),(s*.22,PIPE_Y-.24,-.012),(0.,PIPE_Y-.315,-.012)],.008,"scale",4,caps=False)
        m.frame = old

def grating(m,far,a,b,rng,x0=-.548,x1=.548):
    """One panel from z a to b (a the nearer one), a little out of level."""
    bars = int(round((x1-x0)/.0345))
    drop = [rng.normal()*.003,rng.normal()*.003,rng.normal()*.003]
    y = lambda x,z: GRATE-.001-abs(drop[0])+drop[1]*x-(0. if abs(z-(a+b)*.5)>.3 else .004)
    mid = (a+b)*.5
    for i in range(bars+1):
        x = x0+(x1-x0)*i/bars
        for f,g in ((a,b),): strip(m,[(x,y(x,f),f),(x,y(x,g),g)],.0052,.030,"grate",((.06,.62),(.72,.97)),u0=0. if i%2 else .02)
    for z in np.arange(a-.05,b+.02,-.13): strip(m,[(x0,GRATE-.002,z),(x1,GRATE-.002,z)],.0055,.009,"grate",((.1,.4),(.72,.97)),(0.,0.,1.))
    for z in (a-.003,b+.003): strip(m,[(x0,GRATE,z),(x1,GRATE,z)],.005,.030,"grate",((.06,.62),(.72,.97)),(0.,0.,1.))
    g,f = np.meshgrid([x0,x1],[a,b])
    p = np.stack([g,np.full_like(g,GRATE-.012),f],-1)
    far._quads(p,np.broadcast_to(UP,p.shape),np.broadcast_to([0.,0.,1.],p.shape),far.sheet.at("far",(f-b)/(a-b)*.98,(g-x0)/(x1-x0)*.98))

def torn(m,z,end,way,rng):
    """The rest of a panel at the gap: every bar has its own end, and most of them
    were bent down by what broke through."""
    x0,x1,bars = -.548,.548,32
    for i in range(bars+1):
        x = x0+(x1-x0)*i/bars
        k = np.exp(-((x-.10*way)/.30)**2)
        stop = end+way*(rng.uniform(-.04,.05)-.20*k*rng.random())*-1.*-1.
        line = [(x,GRATE-.001,z),(x,GRATE-.002,z+(stop-z)*.55),(x+rng.normal()*.004,GRATE-.004-.05*k*rng.random(),stop)]
        if rng.random()<.22+.5*k:
            sag = rng.uniform(.05,.30)*(.4+k)
            line.append((x+rng.normal()*.03,line[-1][1]-sag,stop+way*rng.uniform(.0,.07)))
        strip(m,line,.0052,.030,"grate",((.06,.62),(.72,.97)),u0=rng.random()*.1)
    for q in np.arange(z+way*.06,end-way*.10,way*.105):
        strip(m,[(x0,GRATE-.002,q),(x1,GRATE-.002,q)],.0055,.009,"grate",((.1,.4),(.72,.97)),(0.,0.,1.))
    # Two cross rods hang by what is left of their welds.
    for _ in range(2):
        x = rng.uniform(-.4,.1)
        strip(m,[(x,GRATE-.02,end),(x+.18,GRATE-.05,end+way*.05),(x+.36,GRATE-.16,end+way*.02)],.0055,.007,"grate",((.1,.4),(.72,.97)),(0.,0.,1.))

ROWS = 4
def plank(m,z0,z1,x,kind,rng,wide=.24,y=None,yaw=None,bow=None):
    """A board of the deck. Boards longer than the patch get another part of it."""
    long = z0-z1
    v0 = kind/ROWS
    cut = 1.-wide/.24
    u = min(1.,long/1.9)
    s = 0. if rng.random()<.5 else 1.-u
    us = (s,s+u) if rng.random()<.5 else (s+u,s)
    m.tone = tuple(np.array([1.,.985,.96])*rng.uniform(.80,1.08))
    thick = .024+rng.uniform(-.001,.002)
    top = .0+rng.normal()*.002 if y is None else y
    ax = turn(rng.normal()*.0035 if yaw is None else yaw,0.,0.)
    m.slab((x,top-thick*.5,(z0+z1)*.5),(long-.006,wide,thick),("deck",us,(v0+.004+cut*.25*.5,v0+.246-cut*.25*.5)),("plank",(0.,1.),(0.,.55)),LAY@ax,.004,rng.uniform(-.002,.0035) if bow is None else bow)
    m.tone = (1.,1.,1.)

def deck(m,rng):
    """Nothing here is regular: four winters of repairs with what was at hand."""
    left,right = -.135,.135
    def lane(x,at,lengths,kinds,wide=.24):
        z = at
        for l,k in zip(lengths,kinds):
            if k>=0: plank(m,z,z-l,x+rng.normal()*.006,k,rng,wide)
            z -= l+.004+abs(rng.normal())*.006
    lane(left,18.98,(1.9,1.72,1.9,1.88,1.9,1.55),(0,1,0,3,1,2))
    lane(right,18.98,(1.35,1.9,1.9,1.62,1.9,1.9),(2,0,1,0,0,1))
    lane(.40,17.2,(1.9,1.5),(2,2),.15)
    lane(-.405,12.6,(1.9,1.9),(1,2),.14)
    # The loose board lies from 6.45 to 4.55 on bare grating.
    lane(left,4.42,(1.9,1.6,1.25),(1,0,2))
    lane(right,4.42,(1.45,1.9,1.4),(0,-1,1))
    lane(.385,3.1,(1.9,),(3,),.17)
    plank(m,-.62,-2.02,left,1,rng); plank(m,-.48,-1.98,right,0,rng)
    lane(left,-4.12,(1.6,1.9,.85),(2,0,1))
    lane(right,-4.12,(1.9,1.25,1.2),(1,2,0))
    lane(left,-11.72,(1.9,1.9,1.9,1.5),(1,0,2,0))
    lane(right,-11.72,(1.3,1.9,1.9,1.9),(0,1,1,2))
    lane(-.40,-13.4,(1.9,1.3),(2,1),.15)
    # Checker plate for three metres, in two pieces that do not meet.
    for z0,z1,tilt in ((-8.62,-10.10,.010),(-10.16,-11.66,-.014)):
        p = (z0+z1)*.5
        m.slab((.012,-.004,p),(z0-z1,1.04,.007),"plate",axes=LAY@turn(tilt,0.,tilt*.3),bevel=.0015,bow=.004)
        for x in (-.46,.46):
            for z in (z0-.07,p,z1+.07): m.bolt((x,-.0005,z),UP,.012,.007,"scale",.02)
    # Rag of old leaves in the lee of every edge.
    for _ in range(115):
        z = rng.uniform(-18.9,18.9)
        if -3.9<z<-2.2: continue
        x = rng.choice([-.27,.27,-.5,.5,.0])+rng.normal()*.025
        leaf(m,(x,(.004 if abs(x)<.25 or -11.7<z<-8.6 else GRATE+.004),z),rng.uniform(.06,.11),rng,.10)

def rails(m,rng):
    """Posts of angle iron, and a cable through their eyes. One post took a tree."""
    zs = [18.-3.*k for k in range(13)]
    tops = {}
    for s in (-1.,1.):
        for z in zs:
            lean = np.array([rng.normal()*.018,0.,rng.normal()*.03])
            if (s,z)==(1.,3.): lean = np.array([.20,0.,.13])
            if (s,z) in ((-1.,-3.),(1.,-3.)): lean += [s*.07,0.,-.05]
            foot = np.array([s*.575,-.13,z])
            def at(y,lean=lean,foot=foot): return foot+np.array([lean[0]*max(0.,y)**1.3,y+.13,lean[2]*max(0.,y)**1.3])
            line = [at(-.13),at(.5),at(1.045)]
            for i in range(len(line)-1):
                a,b = line[i],line[i+1]
                up = unit(b-a)
                for wide,face in (((.0,0.,1.),(-s,0.,0.)),((-s,0.,0.),(0.,0.,1.))):
                    w,f = np.array(wide,float),np.array(face,float)
                    f = unit(np.cross(up,w))
                    box(m,(a+b)*.5+w*.023,(np.linalg.norm(b-a)+.004,.046,.005),"angle",(i*.3,i*.3+.32),(.55,.69),[up,w,f])
            m.slab((s*.575-s*.02,-.10,z+.03),(.11,.09,.008),("scale",(.1,.4),(.1,.5)),bevel=.002)
            for dx in (.0,): m.bolt((s*.575-s*.02+dx,-.10,z+.034),(0.,0.,1.),.010,.008,"scale")
            for y in (.55,1.0):
                c = at(y)+[-s*.013,0.,0.]
                tops[s,z,y] = c
                ring = np.linspace(0.,2.*np.pi,7)
                m.pipe([c+[np.cos(a)*.015,np.sin(a)*.015,0.] for a in ring],.0042,"scale",3,caps=False)
        for y in (.55,1.0):
            pts = [np.array([s*.56,y+.02,19.15])]+[tops[s,z,y] for z in zs]+[np.array([s*.56,y+.02,-19.15])]
            for i,(a,b) in enumerate(zip(pts[:-1],pts[1:])):
                sag = rng.uniform(.030,.085)
                name,r = "cable",.0068
                if (s,y,i)==(-1.,.55,3) or (s,y,i)==(1.,.55,9): name,r = "rope",.0085
                if (s,y,i)==(1.,1.0,5): sag = .20
                if (s,y,i)==(-1.,.55,7):			# It has parted over the gap.
                    for p,q in ((a,b),(b,a)):
                        d = unit(q-p)
                        run(m,[p,p+d*.25-UP*.16,p+d*.36-UP*.42,p+d*.33-UP*.72],.0068,"cable",5,.15)
                    continue
                t = np.linspace(0.,1.,9)[:,None]
                line = a+(b-a)*t-UP*(4.*sag*t*(1.-t))
                run(m,line,r,name,4,.5)
                # Weed that the last flood left.
                for _ in range(rng.integers(0,5) if y<.6 else rng.integers(0,2)):
                    k = rng.random()
                    c = a+(b-a)*k-UP*(4.*sag*k*(1.-k))
                    for _ in range(3): weed(m,c+rng.normal(size=3)*[0.,0.,.01],rng,rng.uniform(.06,.24))
                if name=="rope":
                    for p in (a,b): m.pipe([p+rng.normal(size=3)*.012 for _ in range(6)],.0085,"rope",5)
            for q in (pts[0],pts[-1]): m.pipe([q-[0.,0.,.03],q+[0.,0.,.05]],.016,"scale",6)
    # Two more posts at each end carry the last eyes, set in the abutments.
    for s in (-1.,1.):
        for z in (19.15,-19.15): m.pipe([(s*.56,-.02,z),(s*.56,1.10,z)],.030,"angle",8)
    # A strip of cloth that somebody tied over the bad place.
    for s,z in ((-1.,-2.35),(1.,-2.4)):
        c = np.array([s*.565,.96,z])
        for k in range(3): weed(m,c+rng.normal(size=3)*.012,rng,.30,(.1,-1.,.05),"rope",.022,.2)

def piers(m,rng):
    for z in PIERS:
        # A pier with a nose against the current, and the steel seat of the pipe.
        side = [(-1.45,0.),(-1.10,.36),(-.8,.44),(1.1,.44),(1.25,.3),(1.25,-.3),(1.1,-.44),(-.8,-.44),(-1.10,-.36),(-1.45,0.)]
        way = np.r_[0.,np.cumsum([np.hypot(b[0]-a[0],b[1]-a[1]) for a,b in zip(side[:-1],side[1:])])]
        for i,(a,b) in enumerate(zip(side[:-1],side[1:])):
            q = np.array([[(a[0],y,z+a[1]),(b[0],y,z+b[1])] for y in (-2.,-1.25,-.84)])
            n = unit(np.cross([b[0]-a[0],0.,b[1]-a[1]],UP))
            n = n*np.sign(n@np.array([a[0]+b[0],0.,a[1]+b[1]])+1e-9)
            u = np.clip(way[[i,i+1]]/way[-1],0.,1.)
            m._quads(q,np.broadcast_to(n,q.shape),np.broadcast_to(unit(np.array([b[0]-a[0],0.,b[1]-a[1]])),q.shape),m.sheet.at("concrete",np.tile(u,(3,1)),np.repeat([[.0],[.52],[.95]],2,1)))
        cap = np.array([(x,-.84,z+w) for x,w in side[:-1]])
        m.put(np.vstack([cap,[[0.,-.82,z]]]),np.broadcast_to(UP,(10,3)),np.broadcast_to([1.,0.,0.],(10,3)),m.sheet.at("concrete",np.r_[(cap[:,0]+1.45)/2.8,.5],np.r_[.7+(cap[:,2]-z)*.3,.7]),[(9,i,(i+1)%9) for i in range(9)])
        a = np.linspace(np.pi+.25,2.*np.pi-.25,9)
        line = np.stack([np.cos(a)*(PIPE_R+.012),PIPE_Y+np.sin(a)*(PIPE_R+.012),0.*a],1)
        for s in (-1.,1.):
            m.slab((s*.26,-.71,z),(.34,.26,.02),("scale",(0.,.9),(0.,.9)),axes=[[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]],bevel=.002)
            m.slab((0.,-.79,z+s*.15),(.74,.10,.02),("scale",(0.,1.),(0.,.4)),bevel=.002)
        run(m,[(s*(PIPE_R+.02)*np.cos(t),PIPE_Y+(PIPE_R+.02)*np.sin(t),z) for s,t in [(1.,t) for t in np.linspace(-.3,np.pi+.3,13)]],.018,"scale",5,.2)
        # What the river has left on its nose.
        for _ in range(4): branch(m,(-1.35+rng.normal()*.2,WATER+.03+rng.uniform(0.,.16),z+rng.uniform(-1.4,.3)),(rng.normal()*.35,.03,1.),rng.uniform(1.1,2.5),rng.uniform(.018,.05),rng)
        for _ in range(16): weed(m,(-1.35+rng.normal()*.14,WATER+rng.uniform(.03,.22),z+rng.normal()*.5),rng,rng.uniform(.15,.5),(.3,-.5,.4),wide=.009)
        for _ in range(14): leaf(m,(-1.45+rng.normal()*.16,WATER+rng.uniform(.01,.03),z+rng.normal()*.5),rng.uniform(.07,.11),rng,.2)

def abutments(m,rng):
    for s in (-1.,1.):
        z = s*18.75
        w,face = 1.75,z-s*.28
        ux = np.array([s*-1.,0.,0.])*-1.*1.
        ux = np.array([1.,0.,0.]) if s<0. else np.array([-1.,0.,0.])
        # Its face to the river is upright, its top flush with the ground.
        ux = -ux
        n = np.cross(ux,UP)
        if n[2]*-s<0.: ux = -ux
        tiles(m,np.array([0.,-2.3,face])-ux*w,ux,UP,2.*w,2.308,"concrete",(0.,.05))
        for t in (-1.,1.):
            uz = np.array([0.,0.,1.])*(-t)
            tiles(m,np.array([t*w,-2.3,z+s*.55])-uz*.83,uz,UP,1.66,2.308,"concrete",(.4,.05))
        x,k = np.meshgrid([-w,-.6,.6,w],[face,face+s*1.55])
        p = np.stack([x,np.full_like(x,.008),k],-1)
        m._quads(p,np.broadcast_to(UP,p.shape),np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("concrete",(x+w)/(2.*w),.55+.4*np.abs(k-face)/1.6))
        # Broken corner, and the sleeve where the pipe goes in.
        old = m.within((0.,PIPE_Y,face),[[1.,0.,0.],[0.,0.,-s],[0.,s,0.]])
        m.lathe([(.30,.03),(.40,.03),(.43,.0),(.43,-.05)],"scale",22)
        m.frame = old
        for _ in range(3): rock(m,np.array([rng.choice([-1.,1.])*w+rng.normal()*.1,-.55-rng.random()*.5,face-s*.1]),rng.uniform(.4,.7),rng)

def fences(m,rng):
    """Two rails of pipe along the edge of both landings."""
    for s in (-1.,1.):
        z = s*19.2
        for side in (-1.,1.):
            xs = np.r_[.72,2.6,5.0,7.4,9.8,12.2,14.6,17.,19.4,21.6]*side
            pts = []
            for i,x in enumerate(xs):
                lean = np.array([rng.normal()*.03,0.,rng.normal()*.03-s*(.16 if i==4 and side<0 else 0.)])
                top = np.array([x,1.02,z])+lean
                m.pipe([(x,-.12,z),np.array([x,.45,z])+lean*.4,top],.030,"angle",7)
                m.pipe([top,top+UP*.012],[.036,.02],"scale",7)
                pts.append((np.array([x,.50,z])+lean*.45,top-UP*.03))
            for a,b in zip(pts[:-1],pts[1:]):
                for k in (0,1):
                    if k==0 and rng.random()<.14: continue
                    mid = (a[k]+b[k])*.5-UP*rng.uniform(.0,.03)
                    m.pipe([a[k],mid,b[k]],.022,"angle",6,caps=False)
            for _ in range(20): weed(m,(rng.uniform(1.,21.)*side,.0,z+rng.normal()*.12),rng,rng.uniform(.15,.42),(0.,1.,0.),wide=.008,bend=.2)

def stones(m,rng):
    for s in (-1.,1.):
        spots = []
        for _ in range(3600):
            near = rng.random()<.62
            x = rng.uniform(.35,8.) if near else rng.uniform(7.,23.5)
            x *= rng.choice([-1.,1.])
            d = -3.1+3.2*(rng.random()**.8 if rng.random()<.5 else rng.uniform(.15,.65))
            if abs(x)<2.1 and d>-1.15: continue
            size = rng.uniform(.28,.85)*(1. if d<-.6 else .75)
            if any((x-a)**2+(d-b)**2<((size+c)*.33)**2 for a,b,c in spots): continue
            spots.append((x,d,size))
            if len(spots)>=250: break
        for x,d,size in spots:
            z = s*(NEAR+d)
            y = land(x,z)
            if y+size*.35<WATER-.12: continue
            rock(m,np.array([x,y+size*.10,z]),size,rng)
        for _ in range(80):		# Drowned grass, combed down by the water.
            x,d = rng.uniform(2.,23.)*rng.choice([-1.,1.]),rng.uniform(-1.9,-.1)
            z = s*(NEAR+d)
            y = land(x,z)
            for _ in range(2): weed(m,(x+rng.normal()*.06,max(y,WATER-.03),z+rng.normal()*.06),rng,rng.uniform(.2,.55),(.55,.75 if d>-1.4 else .15,-s*.35),wide=.011,bend=.25)

# Fire 2. ---------------------------------------------------------------------
X0,X1,Z0,Z1 = 4.875,13.925,20.675,32.125
BAY = (23.,29.8,3.6)
RIDGE,EAVE = 5.95,3.95

def house(m,inn,rng):
    E,N,S,Wd = np.array([1.,0.,0.]),np.array([0.,0.,-1.]),np.array([0.,0.,1.]),np.array([-1.,0.,0.])
    H = 3.2512
    tiles(m,(X0,0.,Z0),S,UP,BAY[0]-Z0,H,"block",(.9,0.))
    tiles(m,(X0,0.,BAY[1]),S,UP,Z1-BAY[1],H,"block",(.3,0.))
    tiles(m,(X1,0.,Z0),Wd,UP,X1-X0,H,"block",(1.6,0.))
    tiles(m,(X0,0.,Z1),E,UP,X1-X0,H,"block")
    tiles(m,(X1,0.,Z1),N,UP,Z1-Z0,H,"block")
    # Boards above the block, the gable over the bay.
    tiles(m,(X1,H,Z0),Wd,UP,X1-X0,EAVE-H,"siding"); tiles(m,(X0,H,Z1),E,UP,X1-X0,EAVE-H,"siding")
    mid = (Z0+Z1)*.5
    top = lambda z: EAVE+(RIDGE-EAVE)*(1.-abs(z-mid)/(mid-Z0))
    for x,ux,n in ((X0,S,Wd),(X1,N,E)):
        edge = np.r_[np.linspace(Z0,BAY[0],3),np.linspace(BAY[0],BAY[1],7)[1:],np.linspace(BAY[1],Z1,3)[1:]]
        for a,b in zip(edge[:-1],edge[1:]):
            c = (a+b)*.5
            low = BAY[2] if n is Wd and BAY[0]<c<BAY[1] else H
            for k in range(4):
                y0,y1 = low+(0. if k==0 else (1.08-.35)+1.08*(k-1)),low+(1.08-.35)+1.08*k
                ya,yb = min(y1,top(a)),min(y1,top(b))
                if max(ya,yb)<=y0: break
                ya,yb = max(ya,y0),max(yb,y0)
                v0 = .35/1.08 if k==0 else 0.
                u = np.array([a%2.4,a%2.4+(b-a)])/2.4
                if u[1]>1.: u = u-(u[1]-1.)
                p = np.array([[(x,y0,a),(x,y0,b)],[(x,ya,a),(x,yb,b)]])
                m._quads(p,np.broadcast_to(n,p.shape),np.broadcast_to(ux,p.shape),m.sheet.at("siding",[u,u],[[v0,v0],[v0+(ya-y0)/1.08,v0+(yb-y0)/1.08]]))
    m.slab((X0-.012,H+.02,(Z0+BAY[0])*.5),(BAY[0]-Z0,.09,.03),"plank",axes=WEST)
    m.slab((X0-.012,H+.02,(Z1+BAY[1])*.5),(Z1-BAY[1],.09,.03),"plank",axes=WEST)
    # Frame of the bay, bumped by thirty years of engines.
    for z,s in ((BAY[0],1.),(BAY[1],-1.)):
        m.slab((X0+.12,BAY[2]*.5,z),(BAY[2],.30,.05),("plank",(0.,1.),(.1,.8)),axes=[UP,[1.,0.,0.],np.cross(UP,[1.,0.,0.])],bevel=.006)
        m.pipe([(X0-.28,-.1,z-s*.12),(X0-.28,.92,z-s*.12)],.075,"angle",12)
        m.lathe([(.075,0.),(.06,.03),(.002,.045)],"concrete",12) if False else None
    m.slab((X0+.12,BAY[2],(BAY[0]+BAY[1])*.5),(BAY[1]-BAY[0]+.1,.30,.06),("plank",(0.,1.),(.1,.8)),axes=[[0.,0.,1.],[1.,0.,0.],[0.,1.,0.]],bevel=.006)
    m.slab((X0-.035,4.42,mid),(2.6,.56,.035),"board",axes=WEST,bevel=.004)
    # Roof: two sheets of tin over boards.
    for s in (-1.,1.):
        z1 = mid+s*(mid-Z0+.42)
        y1 = EAVE-.42*(RIDGE-EAVE)/(mid-Z0)
        ridge,eave = np.array([4.52,RIDGE+.09,mid]),np.array([4.52,y1+.09,z1])
        down = unit(eave-ridge)
        ux = np.array([-s,0.,0.])*-1.
        o = eave if np.cross(ux,-down)[1]>0. else eave+E*9.8
        ux = ux if np.cross(ux,-down)[1]>0. else -ux
        o = eave if ux[0]>0. else eave+E*9.8
        tiles(m,o,ux,-down,9.8,np.linalg.norm(eave-ridge),"tin")
        o2 = (eave if ux[0]<0. else eave+E*9.8)-UP*.05
        tiles(m,o2,-ux,-down,9.8,np.linalg.norm(eave-ridge),"plank")
        for x in (4.52,14.32): m.slab((ridge+eave)*.5+[x-4.52,-.06,0.],(np.linalg.norm(eave-ridge)+.04,.17,.03),("siding",(0.,1.),(.17,.33)),axes=[down,unit(np.cross([1.,0.,0.] if x>5. else [-1.,0.,0.],down)),[1.,0.,0.] if x>5. else [-1.,0.,0.]],bevel=.004)
        m.slab(eave+[4.9,-.07,0.],(9.8,.14,.03),("siding",(0.,1.),(.17,.33)),axes=[[1.,0.,0.] if s>0. else [-1.,0.,0.],UP,[0.,0.,s]],bevel=.004)
        m.pipe([eave+[-.02,-.03,s*.06],eave+[4.9,-.05,s*.06],eave+[9.82,-.03,s*.06]],.055,"angle",7)
        if s<0.: m.pipe([eave+[.35,-.06,-.06],(X0+.0,y1-.25,Z0-.07),(X0+.0,.35,Z0-.07),(X0-.14,.16,Z0-.12)],.038,"angle",8)
    m.pipe([(4.5,RIDGE+.10,mid),(14.34,RIDGE+.10,mid)],.05,"scale",6)
    # Two windows to the river, a meter, and the red lamp that is out.
    for x in (7.4,10.9):
        m.slab((x,1.95,Z0-.004),(1.1,.95,.03),"pane",axes=[Wd,UP,N],bevel=.002)
        for dx,dy,l,up in ((0.,.50,1.26,0),(0.,-.50,1.26,0),(.58,0.,1.,1),(-.58,0.,1.,1),(0.,0.,.95,1),(0.,0.,1.1,0)):
            m.slab((x+dx,1.95+dy,Z0-.03),(l,.075 if abs(dx)+abs(dy)>0. else .03,.05),("siding",(.1,.6),(.03,.13)),axes=[UP,E,N] if up else [Wd,UP,N],bevel=.004)
    lamp = np.array([X0-.02,3.2,22.])
    m.pipe([lamp,lamp+[-.02,0.,0.]],.075,"angle",12)
    m.pipe([lamp,lamp+[-.10,.10,0.],lamp+[-.19,.11,0.],lamp+[-.22,.04,0.]],.014,"angle",7)
    old = m.within(lamp+[-.22,-.115,0.])
    m.lathe([(.002,-.01),(.035,-.006),(.050,.02),(.052,.09),(.045,.115)],"round",14,v=(.70,.76,.80,.92,.96))
    m.lathe([(.030,.165),(.060,.150),(.066,.112),(.045,.110)],"angle",14)
    for k in range(4):
        a = k*np.pi*.5+.4
        c,s_ = np.cos(a),np.sin(a)
        m.pipe([(c*.063,.115,s_*.063),(c*.064,.02,s_*.064),(c*.03,-.030,s_*.03),(0.,-.034,0.)],.0028,"scale",4,caps=False)
    m.frame = old
    m.slab((X0-.05,1.5,21.3),(.22,.34,.10),("angle",(.3,.6),(.1,.9)),axes=WEST,bevel=.01)
    m.pipe([(X0-.03,1.67,21.3),(X0-.03,4.2,21.3)],.016,"angle",6)
    # Inside. The walls stand a hand's breadth in from the outer ones.
    a0,a1,b0,b1,h = X0+.25,X1-.25,Z0+.25,Z1-.25,3.86
    inn.tone = (.92,.90,.86)
    # Forty years of exhaust on the back wall: what hangs there is found, not shown.
    inn.tone = (.40,.38,.35)
    tiles(inn,(a1,0.,b0),S,UP,b1-b0,h,"block",(.5,0.))
    inn.tone = (.74,.71,.66)
    tiles(inn,(a0,0.,b0),E,UP,a1-a0,h,"block"); tiles(inn,(a1,0.,b1),Wd,UP,a1-a0,h,"block",(1.1,0.))
    tiles(inn,(a0,0.,BAY[0]),N,UP,BAY[0]-b0,h,"block"); tiles(inn,(a0,0.,b1),N,UP,b1-BAY[1],h,"block")
    tiles(inn,(a0,BAY[2],BAY[1]),N,UP,BAY[1]-BAY[0],h-BAY[2],"siding")
    inn.tone = (.50,.48,.45)
    tiles(inn,(a0,h,b0),E,S*1.,a1-a0,b1-b0,"plank")
    for x in np.arange(a0+.5,a1,.81): inn.slab((x,h-.10,mid),(b1-b0,.20,.045),("plank",(0.,1.),(.1,.6)),axes=[[0.,0.,1.],UP,[-1.,0.,0.]],bevel=.004)
    inn.tone = (1.,1.,1.)
    g,f = np.meshgrid(np.linspace(0.,1.,9),np.linspace(0.,1.,11))
    p = np.stack([X0+.02+g*(a1-X0),np.full_like(g,.010),b1-f*(b1-b0)],-1)
    inn._quads(p,np.broadcast_to(UP,p.shape),np.broadcast_to(E,p.shape),inn.sheet.at("floor",g,f))
    # The door, rolled up under the ceiling.
    for k in range(5):
        c = np.array([a0+.55+k*.62,3.50-(.10 if k==0 else 0.),mid])
        inn.slab(c,(BAY[1]-BAY[0],.60,.04),("siding",(0.,1.),(.17*(k%3),.17*(k%3)+.5)),axes=[[0.,0.,1.],[-1.,0.,0.],[0.,-1.,0.]],bevel=.005)
    for z in (BAY[0]-.04,BAY[1]+.04):
        inn.pipe([(a0+.06,.1,z),(a0+.06,3.05,z),(a0+.2,3.36,z),(a0+.5,3.44,z),(a0+3.4,3.46,z)],.024,"scale",5)
    # A coat rail with nothing on it, hooks for the hose, the ring of a clock.
    x = a1-.012
    inn.slab((x,1.72,23.6),(3.6,.13,.024),("plank",(0.,1.),(.2,.5)),axes=WEST,bevel=.004)
    inn.slab((x-.12,2.02,23.6),(3.6,.26,.022),("plank",(0.,1.),(.4,.95)),axes=LAY,bevel=.004)
    for z in np.arange(22.,25.3,.36):
        inn.pipe([(x-.01,1.75,z),(x-.08,1.735,z),(x-.105,1.765,z)],.006,"brass",5)
        inn.pipe([(x-.01,1.70,z),(x-.05,1.655,z),(x-.085,1.665,z),(x-.09,1.70,z)],.006,"brass",5)
    for z in np.arange(27.6,31.2,.62):
        inn.slab((x,2.15,z),(.10,.34,.02),("scale",(0.,.3),(0.,.9)),axes=WEST,bevel=.003)
        for y in (2.25,2.08): inn.pipe([(x-.01,y,z),(x-.28,y-.01,z),(x-.33,y+.02,z),(x-.34,y+.09,z)],.012,"scale",6)
    c = np.array([a1-.02,3.02,26.4])
    ring = np.linspace(0.,2.*np.pi,29)
    inn.pipe([c+[-.02,np.sin(a)*.19,np.cos(a)*.19] for a in ring],.021,"round",7,u=(0.,.99),v=(.02,.30),caps=False)
    inn.dome(c+[.012,0.,0.],(-1.,0.,0.),.18,.001,"tin",1,24)
    for k in (-1.,1.): inn.pipe([c+[-.01,.0,k*.01],c+[-.05,-.03,k*.02],c+[-.055,-.11,k*.035]],.0025,"round",4,v=(.02,.3))
    # Wheel stops, a pipe along the wall, a drain grid: what was too heavy to take.
    for z in (25.6,27.2): inn.slab((11.6,.07,z),(.75,.14,.16),("plank",(0.,.6),(0.,.4)),axes=[[0.,0.,1.],UP,[-1.,0.,0.]],bevel=.015)
    inn.pipe([(a0+.1,2.9,b0+.05),(a1-.05,2.88,b0+.05),(a1-.05,2.88,b0+2.)],.03,"angle",7)

# Things that are moved. ------------------------------------------------------
def loose(m,rng):
    """Origin in its middle. It rests on two cleats of 22 mm."""
    for k,s in enumerate((-1.,1.)):
        m.slab((s*.1165,.002+.002*k,0.),(1.9-.03*k,.225,.030),("loose",(0.,1.-.016*k),(.5*k+.006,.5*k+.494)),("plank",(0.,1.),(0.,.55)),LAY@turn(.0025*s),.005,-.003)
    for z in (-.72,.70): m.slab((.0,-.0245,z),(.43,.085,.021),("plank",(0.,.35),(.1,.3)),axes=[[1.,0.,0.],[0.,0.,-1.],UP],bevel=.004)
    for z in (-.72,.70):
        for x in (-.17,-.05,.06,.18): m.bolt((x+rng.normal()*.008,.016,z+rng.normal()*.012),UP+rng.normal(size=3)*.12,.0055,.006,"scale")

def chain(m,rng):
    """Across the entrance, y .8 at its ends, with the notice of the water district."""
    a,b = np.array([-.545,.86,19.12]),np.array([.545,.84,19.12])
    n = 38
    t = (np.arange(n)+.5)/n
    at = a+(b-a)*t[:,None]-UP*(4.*.17*t*(1.-t))[:,None]
    way = unit(np.gradient(at,axis=0))
    for i in range(n):
        side = np.array([0.,0.,1.]) if i%2 else unit(np.cross(way[i],[0.,0.,1.]))
        k = np.linspace(0.,2.*np.pi,7)
        m.pipe([at[i]+way[i]*np.cos(q)*.0215+side*np.sin(q)*.0095 for q in k],.0036,"scale",4,caps=False)
    for p,s in ((a,-1.),(b,1.)): m.pipe([p+[0.,0.,.02],p+[s*.02,.0,.03],p+[s*.03,0.,.0],p+[0.,0.,-.02]],.005,"scale",5)
    c = at[n//2]
    old = m.within(c+[.015,-.165,.012],turn(.05,.06,-.035))
    m.slab((0.,0.,0.),(.36,.24,.002),"notice",("tin",(0.,.27),(0.,.2)),bevel=.0005)
    for s in (-1.,1.): m.pipe([(s*.15,.095,.004),(s*.15,.14,.0),(s*.146,.165,-.012),(s*.15,.105,-.006)],.0014,"scale",4)
    m.frame = old

def bottle(m,rng):
    m.lathe([(.070,.004),(.082,.0),(.088,.010),(.0895,.03),(.0895,.66),(.0875,.685),(.080,.708),(.066,.727),(.048,.742),(.036,.752),(.033,.765)],"oxygen",30,
        v=(.0,.0,.012,.04,.917,.945,.955,.965,.975,.985,.99))
    m.lathe([(.002,.012),(.070,.004)],"scale",20)
    # Neck ring, brass valve with its outlet and the square stem under a small wheel.
    m.lathe([(.033,.757),(.036,.760),(.036,.778),(.032,.782),(.018,.784)],"scale",18)
    m.lathe([(.016,.782),(.0185,.786),(.0185,.835),(.015,.842),(.0125,.845),(.0125,.856)],"brass",10)
    m.slab((0.,.812,0.),(.032,.042,.036),"brass",axes=[[1.,0.,0.],UP,[0.,0.,1.]],bevel=.003)
    m.pipe([(0.,.812,.016),(0.,.812,.036)],.0125,"brass",10); m.pipe([(0.,.812,.036),(0.,.812,.047)],.0145,"brass",6)
    m.pipe([(0.,.806,-.016),(0.,.806,-.026)],.010,"brass",6)
    m.pipe([(0.,.856,0.),(0.,.872,0.)],.004,"scale",6)
    k = np.linspace(0.,2.*np.pi,17)
    m.pipe([(np.cos(q)*.027,.868+.001*np.cos(5.*q),np.sin(q)*.027) for q in k],.0052,"round",6,u=(0.,.99),v=(.02,.3),caps=False)
    for q in (0.,1.57,3.14,4.71): m.pipe([(0.,.868,0.),(np.cos(q)*.026,.868,np.sin(q)*.026)],.0034,"round",5,v=(.02,.3),caps=False)
    m.pipe([(0.,.866,0.),(0.,.878,0.)],[.008,.007],"brass",8)
    # The tag, on a string round the neck.
    m.pipe([(np.cos(q)*.0375,.766+.004*np.sin(q*2.),np.sin(q)*.0375) for q in k],.0011,"weed",4,caps=False)
    m.pipe([(.012,.766,.0365),(.020,.752,.054),(.024,.742,.063)],.0011,"weed",4,caps=False)
    d = unit(np.array([0.,-.80,.56]))
    n = unit(np.array([.10,.56,.80]))
    x = unit(np.cross(-d,n))
    g,f = np.meshgrid(np.linspace(-.5,.5,3),np.linspace(0.,1.,5))
    p = np.array([.024,.748,.060])+x*(g*.066)[...,None]+d*(f*.126)[...,None]+n*(.010*np.sin(f*2.6)+.004*g)[...,None]
    q = m._normals(p); q = q*np.sign(q@n)[...,None]
    m._quads(p,q,np.broadcast_to(x,p.shape),m.sheet.at("tag",g+.5,1.-f))

# The lamp behind the gap. Its origin is the light, GUIDE of place.gd. ---------
POLE = np.array([.40,0.,.30])		# From there to the pipe it hangs on, beside the rail post at z -6.
RIM = (.152,.050)					# Of the shade: how wide, and how far over the light.
def lamp(m,rng):
    """A conduit clamped to a rail post, bent over the walkway, and what hangs on it."""
    foot,neck = -2.15-.34,.175
    a = np.linspace(0.,np.pi,15)
    wide = np.linalg.norm(POLE)*.5
    bend = [POLE*(.5+.5*np.cos(q))+UP*(neck+wide*np.sin(q)) for q in a]
    m.pipe([POLE+UP*foot,POLE+UP*(foot+.9),POLE+UP*(-.95),POLE+UP*(-.3)]+bend+[UP*.142],.0135,"angle",10,v=(.60,.86))
    for y in (-.85,neck-.01): m.pipe([POLE+UP*(y-.022),POLE+UP*(y+.022)],.0185,"scale",10,v=(.1,.6))		# Couplings.
    # Two clamps round the angle iron.
    for y in (.24-2.15,.86-2.15):
        m.slab(POLE+[-.026,y,.0],(.10,.030,.006),("scale",(.1,.4),(.1,.4)),axes=[[1.,0.,0.],UP,[0.,0.,1.]],bevel=.0015)
        m.pipe([POLE+[np.cos(q)*.0165,y,np.sin(q)*.0165+.002] for q in np.linspace(-.3,np.pi+.3,9)],.004,"scale",5,caps=False)
        for x in (-.021,.019): m.bolt(POLE+[x,y,-.003],(0.,0.,-1.),.0085,.007,"scale")
    # A box with the switch, shut with two screws, and the cable that comes out of it.
    box_ = POLE+[.0,-.99,.022]
    m.slab(box_,(.078,.118,.052),("angle",(.06,.13),(.10,.43)),("angle",(.2,.27),(.10,.43)),bevel=.004)
    m.slab(box_+[0.,0.,.0275],(.070,.110,.004),("angle",(.42,.48),(.5,.80)),bevel=.0015)
    for y in (-.045,.045): m.bolt(box_+[0.,y,.0295],(0.,0.,1.),.0042,.003,"scale")
    m.pipe([box_+[.0,-.056,0.],box_+[.0,-.078,0.]],.012,"round",8,v=(.03,.3))
    hang = [box_+[0.,-.07,0.],box_+[.002,-.14,.004],box_+[.020,-.32,-.004],box_+[.022,-.60,.004],box_+[.018,-.95,-.002],box_+[.024,-1.30,.0]]
    m.pipe(hang,.0045,"round",6,v=(.03,.3))
    # The cap, the shade from outside and its rolled rim.
    m.lathe([(.034,.108),(.036,.112),(.034,.140),(.026,.152),(.0165,.158),(.0145,.170)],"scale",18,v=(.05,.12,.4,.6,.7,.9))
    r,h = RIM
    m.lathe([(r-.003,h),(r+.001,h+.0005),(r+.0022,h+.003),(r,h+.0055),(r-.006,h+.0075)],"scale",40,v=(.1,.2,.3,.4,.5))
    m.lathe([(r-.006,h+.0072),(.126,h+.0225),(.098,h+.0390),(.070,h+.0510),(.048,h+.0575),(.033,h+.0600)],"angle",40,u=(0.,.78),v=(.06,.16,.28,.40,.50,.56))
    # A cage of wire round the bulb.
    for y,q in ((-.020,.049),(.052,.040)): m.pipe([(np.cos(k)*q,y,np.sin(k)*q) for k in np.linspace(0.,2.*np.pi,25)],.0017,"scale",5,caps=False)
    for k in range(6):
        c,s = np.cos(k*np.pi/3.+.3),np.sin(k*np.pi/3.+.3)
        m.pipe([(c*x,y,s*x) for x,y in ((.032,.098),(.040,.052),(.0495,.010),(.049,-.020),(.038,-.044),(.018,-.058),(.0,-.062))],.0015,"scale",4,caps=False)

def shade(m,rng):
    """The white inside of its shade and the socket. The light hangs in the middle of
    it, so what falls on each ring is worked out here and lies in the tint."""
    r,h = RIM
    line = np.array([(.030,.1085),(.047,.1062),(.069,.0998),(.097,.0880),(.125,.0716),(.1455,.0560),(r-.003,h)])
    side = unit(np.gradient(line,axis=0))
    face = np.c_[side[:,1],-side[:,0]]		# Down and in.
    d = np.linalg.norm(line,axis=1)
    falls = np.clip(-(face*line).sum(1)/d,0.,1.)/(d*d+.0009)
    m.white = falls/falls.max()
    m.lathe(line,"round",40,v=np.linspace(.40,.62,len(line)))
    ring = np.repeat(m.white,41)
    m.cols[4][-1][:,:3] = np.where(ring<=.0031308,ring*12.92,1.055*ring**(1./2.4)-.055)[:,None]
    m.tone = (.62,.62,.62)
    m.lathe([(.0165,.036),(.0205,.038),(.0215,.050),(.0215,.092),(.024,.110)],"round",16,v=(.38,.42,.46,.56,.64))
    m.tone = (.5,.5,.5)
    m.lathe([(.0135,.022),(.0150,.024),(.0142,.027),(.0150,.030),(.0142,.033),(.0165,.036)],"brass",14)
    m.tone = (1.,1.,1.)

def pear(m,rng):
    """A bulb. Only its outline is seen."""
    m.lathe([(.0004,-.0325),(.010,-.0312),(.0190,-.0262),(.0258,-.0175),(.0293,-.0070),(.0296,.0020),(.0270,.0110),(.0220,.0190),(.0172,.0260),(.0142,.0320)],"round",20,v=np.linspace(.4,.6,10))

# Where trees stand. The meshes in the game are cards from storm/land_plates.json.
KINDS = ["fir_a","fir_b","fir_c","hemlock_a","hemlock_b","hemlock_c","cedar_a","cedar_b","veteran_a","pole_a","pole_b","snag_a",
    "alder_b","alder_c","sapling_a","sapling_b","sapling_c","willow_a","willow_b","willow_c","bramble_a","bramble_b","reed_a","reed_b","grass_a","fern_a","stump_a"]
def trees(rng):
    out = []
    def stand(x,z,kind,size,open_): out.append((x,land(x,z),z,kind,size,open_))
    def clear(x,d,south):
        if south: return d>.0 and ((-10.9<x<14.6 and d<14.2) or (d>=12. and abs(x+3.+.018*max(0.,d+19.-33.)**2)<3.6 and d<34.))
        return abs(x)<19.4 and d<24.2
    for south in (False,True):
        s = 1. if south else -1.
        for lots,kinds,lo,hi,power,size in ((330,range(0,12),2.5,34.,1.3,(.75,1.2)),(110,range(0,12),30.,62.,1.,(.8,1.2)),(150,range(12,20),.6,16.,1.6,(.7,1.3)),(170,(20,21,20,21,25,26),.2,14.,1.3,(.8,1.5)),(90,(22,23,24,24,17,18),-1.5,1.6,1.,(.55,1.1))):
            for _ in range(lots):
                x = rng.uniform(-24.,24.)*1.6 if rng.random()<(.9 if lo==30. else .45) else rng.uniform(-165.,165.)
                d = lo+(hi-lo)*rng.random()**power
                tall = min(kinds)<12
                if clear(x,d,south) or (tall and clear(x+1.5,d-1.5,south)): continue
                if abs(x)<23.6 and d<.4 and min(kinds)>=20 and rng.random()<.75: continue
                if abs(x)<23.6 and d<0.: continue
                z = float(course(x))+s*(NEAR+d)
                stand(x,z,int(rng.choice(list(kinds))),rng.uniform(*size),.9*mix(1.,.28,min(1.,max(0.,d)/26.)))
    # The corners of a mesh that is never drawn: the foot, and as its place on the
    # sheet the kind and the size. Alpha is the share of the sky.
    # Those in front first: what stands behind them is then not worked out.
    out.sort(key=lambda t: abs(t[2]-float(course(t[0]))))
    a = np.array(out[:len(out)//3*3])
    m = Mesh(Plain())
    k = len(a)
    print(k,"trees")
    m.put(a[:,:3],np.broadcast_to(UP,(k,3)),np.broadcast_to([1.,0.,0.],(k,3)),a[:,3:5],np.arange(k).reshape(-1,3),a[:,5])
    return m

def small(sheet):
    """Everything that place.gd or walkway.gd puts somewhere by itself."""
    things = [("Plank",loose),("Chain",chain),("Bottle",bottle)]
    made = []
    for name,make in things:
        m = Mesh(sheet)
        make(m,np.random.default_rng(len(name)))
        m.shade(.12,40)
        made.append((name,m))
    for k in range(3):
        m,r = Mesh(sheet),np.random.default_rng(90+k)
        branch(m,(-1.2,-.03,0.),(1.,.02,.1),[2.6,1.7,3.6][k],[.05,.03,.09][k],r,11)
        for _ in range(9): leaf(m,(r.uniform(-1.2,1.),.005,r.normal()*.25),.1,r,.1)
        made.append(("Drift%d"%k,m))
    for name,make in (("Lamp",lamp),("Shade",shade),("Pear",pear)):
        m = Mesh(sheet)
        make(m,np.random.default_rng(len(name)))
        m.shade(.12,40)
        made.append((name,m))
    write(OUT/"walkway_things.glb",made)

def main():
    rng = np.random.default_rng(1997)
    sheet = Sheet()
    for paint in W.ALL: paint(sheet)
    W.calm(sheet)
    sheet.pack()
    if "--things" in sys.argv: return small(sheet)
    if "--keep-sheet" not in sys.argv: W.save(sheet)
    TMP.mkdir(parents=True,exist_ok=True)
    works,shore,walls,inside = (Mesh(sheet) for _ in range(4))
    main_pipe(works,rng); bearers(works,rng); piers(works,rng); abutments(works,rng)
    top = Mesh(sheet)
    deck(top,rng); rails(top,rng)
    fences(shore,rng); stones(shore,rng)
    panels = []
    ends = [18.98]+[z for z in BEARERS[1:-1]]+[-18.98]
    pairs = [(a,b) for a,b in zip(ends[:-1],ends[1:]) if not (a>-3. and b<-3.)]
    for i in range(0,len(pairs),2):
        near_,far_ = Mesh(sheet),Mesh(sheet)
        for a,b in pairs[i:i+2]: grating(near_,far_,a-.004,b+.004,rng)
        panels += [("Near%02d"%(i//2),near_),("Far%02d"%(i//2),far_)]
    torn(works,-2.28,GAP[0],-1.,rng); torn(works,-3.93,GAP[1],1.,rng)
    house(walls,inside,rng)
    write(OUT/"walkway.glb",[("Works",works),("Deck",top),("Shore",shore),("House",walls),("Inside",inside)]+panels)
    small(sheet)
    write(OUT/"walkway_ground.glb",ground())
    write(OUT/"walkway_trees.glb",[("Trees",trees(np.random.default_rng(34)))])
    ground_sheets()
    # What stands in the light and is not ours: the motel, as boxes.
    boxes = Mesh(sheet)
    for c,size in (((0.,3.,-37.6),(31.2,6.,7.2)),((.9,2.85,-33.25),(33.,.16,1.5)),((.9,5.95,-35.),(33.,.2,6.))): boxes.slab(c,size,"tin")
    write(TMP/"boxes.glb",[("Boxes",boxes)])
    (TMP/"lamps.json").write_text(json.dumps([dict(at=list(at),group=i,size=size,power=1.) for i,(at,size) in enumerate(LAMPS)]))
    rays = ["--rays=60","--lamp-rays=5"] if "--draft" in sys.argv else ["--rays=160","--lamp-rays=10"]
    base = [sys.executable,str(ROOT/"tools"/"kit"/"shade.py")]
    say = ["--lamps="+str(TMP/"lamps.json"),"--with="+str(TMP/"boxes.glb")]+rays
    subprocess.run(base+[str(OUT/"walkway_ground.glb"),"--with="+str(OUT/"walkway.glb"),"--sheet="+str(OUT/"walkway_ground_light.png"),"--size=512x512"]+say,check=True)
    subprocess.run(base+[str(OUT/"walkway.glb"),"--with="+str(OUT/"walkway_ground.glb")]+say,check=True)


if __name__=="__main__": main()
