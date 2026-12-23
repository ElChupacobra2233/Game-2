"""Builds the outside of the station: 14 West Bench, one storey, 1961.

Painted concrete block to the sills, lap siding over it, a low gable along the
north and south, gutters, downspouts, what hangs on the walls, and the outer face of the
south door. Metres and axes of the world: +X east, -Z north, asphalt at -.61,
floor of the rooms at 0. The rooms stand already (game/world/station.gd), and so
do landing, awning (tools/storm/box_south.py) and the lamp over the north panes
(tools/storm/lot.py). Writes into game/town/yard,
pictures as lossless WebP

    station.glb             Station, SouthDoor, SouthPane, LoosePipe
    station_clap*.webp       siding, repeats: colour and wear, relief
    station_block*.webp      blocks, repeat
    station_board*.webp      trim, repeats
    station_sheet.webp, station_relief.webp	everything else
    station_drops.webp       beads of water, repeats
    station_light.webp       what each place of the walls sees of lamps 1, 3, 4
                            and of the one in the porch
    station_sky.webp         and of the sky, lamps 0 and 2, and the lit windows
    station_age.webp         dirt, wear, rust, wet

    python station.py [--draft] [--keep-sheets]

Needs numpy, scipy, Pillow and embreex.
"""
import sys,json
from pathlib import Path
from struct import pack,unpack
import numpy as np
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"/"storm"))
from PIL import Image
from scipy import ndimage
import lot_kit
from lot_kit import Mesh,Paint,mix,smooth,turn,unit,upright
from lot_paint import blotches
from car_shop import Shadow
import station_paint as stuff
from station_paint import BLOCK,BOARD,CELLS,CLAP,DOOR,LAP,PANE,STUD

lot_kit.SIDE,lot_kit.GUTTER = 2048,6
OUT = ROOT/"game"/"town"/"yard"
DRAFT = "--draft" in sys.argv
UP = np.array([0.,1.,0.])
ASPHALT = -.61
CAP = -.61+7*BLOCK[1]			# Top of the blocks
FIRST = .846					# Butt of the lowest board
SHEET,SIDING,MASONRY,TRIM,PALE,GLASS = range(6)
FRESH = (0.,0.)
DENSE = 64						# Places on the light maps, for one metre of wall
WEST,EAST,BUMP = -3.86,3.86,4.92
NORTH,STEP,SOUTH = -1.86,3.98,8.155
OVER = .35
ROOF = .165						# From the roofing to the soffit
rng = np.random.default_rng(1961)


def roof(x): return 3.85-np.abs(x)/6.
def soffit(x): return roof(x)-ROOF


# Walls: which axis they run along, where they stand, which way they look, from
# where to where, and their holes: low and high along, low and high up.
WALLS = dict(
    north=(0,NORTH,-1.,WEST,EAST,[(-2.105,1.185,.832,2.17)]),
    south=(0,SOUTH,1.,WEST,BUMP,[(-.55,.55,-.7,2.2)]),
    west=(2,WEST,-1.,NORTH,SOUTH,[(-1.27,1.75,.93,2.45)]),
    east=(2,EAST,1.,NORTH,STEP,[]),
    step=(0,STEP,-1.,EAST,BUMP,[]),
    bump=(2,BUMP,1.,STEP,SOUTH,[]))
LOW,HIGH = -.62,3.74
ROWS = (("north","south"),("west","east","bump","step"))
CHART = {}
for j,row in enumerate(ROWS):
    x = .06
    for name in row:
        CHART[name] = (x-WALLS[name][3],.04+j*(HIGH-LOW+.08)-LOW)
        x += WALLS[name][4]-WALLS[name][3]+.12
    assert x<=21.8
MAP = (int(21.8*DENSE),int(np.ceil((.04+2*(HIGH-LOW+.08))*DENSE/4)*4))


def on_map(name,s,y):
    a,b = CHART[name]
    return np.stack(np.broadcast_arrays((a+np.asarray(s))*DENSE/MAP[0],(b+np.asarray(y))*DENSE/MAP[1]),-1)


class Shell(Mesh):
    """Lot_kit's Mesh, that also knows a wood tile and a place on the maps."""

    def __init__(self,sheet):
        super().__init__(sheet)
        self.sheet = Lumber(sheet)
        self.made(SHEET)

    def made(self,kind,metal=0.):
        self.data = (kind,metal); self.pivot = (-1.,0.)

    def board(self,a,b,wide,thick,face,kind=TRIM,bevel=.0022,ends=0.):
        """A stick of trim from a to b. Face is the way its front looks, a and b
        run along the middle of its back."""
        self.made(kind)
        a,b,face = (np.asarray(v,float) for v in (a,b,face))
        x = unit(b-a); z = unit(face-x*(face@x)); y = np.cross(z,x)
        long = np.linalg.norm(b-a)
        u,v = rng.random(),rng.random()
        self.slab((a+b)*.5+z*thick*.5,(long+ends,wide,thick),("board",(u,u+long/BOARD[0]),(v,v+max(wide,.05)/BOARD[1])),axes=[x,y,z],bevel=bevel)
        self.made(SHEET)

    def sweep(self,line,section,name,side,closed=True,caps=False,u0=None):
        """A profile along a line that lies in a plane. Side is the way across
        that plane. Section holds across and out from the line."""
        q,c = np.asarray(line,float),np.asarray(section,float)
        side = unit(np.asarray(side,float))
        along = np.gradient(q,axis=0); d = unit(np.diff(q,axis=0))
        # Mitre where it bends.
        along = unit(np.vstack([d[:1],unit(d[:-1]+d[1:]),d[-1:]]))
        half = np.ones(len(q)); half[1:-1] = 1./np.maximum(.5,(along[1:-1]*d[1:]).sum(1))
        out = np.cross(side,along)
        p = q[:,None]+side*c[None,:,:1]+out[:,None]*c[None,:,1:]*half[:,None,None]
        n = self._normals(p)
        middle = c.mean(0); away = side*(c[None,:,:1]-middle[0])+out[:,None]*(c[None,:,1:]-middle[1])
        n = n*np.sign((n*away).sum(-1,keepdims=True)+1e-9)
        round_ = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]
        way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
        w,h = self.sheet.metres[name]
        fold = lambda t: 1.-np.abs(np.mod(t,2.)-1.)
        u = fold(way/w+(rng.random() if u0 is None else u0))
        uv = self.sheet.at(name,np.repeat(u[:,None],len(c),1),np.repeat(fold(round_/h)[None],len(q),0))
        self._quads(p,n,np.repeat(along[:,None],len(c),1),uv)
        if caps:
            for i,s in ((0,-1.),(-1,1.)):
                k = len(c); self.put(np.vstack([p[i],p[i].mean(0)[None]]),np.tile(along[i]*s,(k+1,1)),np.tile(side,(k+1,1)),
                    self.sheet.at(name,.5+.1*np.r_[c[:,0],middle[0]],.5+.1*np.r_[c[:,1],middle[1]]),[(j,(j+1)%k,k) for j in range(k)])


class Lumber:
    """The sheet, with one more name on it for the picture that repeats."""
    def __init__(self,sheet): self.sheet,self.metres = sheet,dict(sheet.metres,board=BOARD)
    def at(self,name,u,v):
        if name=="board": return np.stack(np.broadcast_arrays(np.asarray(u,float),1.-np.asarray(v,float)),-1)
        return self.sheet.at(name,u,v)


def minus(rect,holes):
    """What is left of a rectangle s0,s1,y0,y1."""
    out = [rect]
    for a,b,c,d in holes:
        next_ = []
        for s0,s1,y0,y1 in out:
            if b<=s0 or a>=s1 or d<=y0 or c>=y1: next_.append((s0,s1,y0,y1)); continue
            if a>s0: next_.append((s0,a,y0,y1))
            if b<s1: next_.append((b,s1,y0,y1))
            m0,m1 = max(a,s0),min(b,s1)
            if c>y0: next_.append((m0,m1,y0,c))
            if d<y1: next_.append((m0,m1,d,y1))
        out = [r for r in next_ if r[1]-r[0]>1e-4 and r[3]-r[2]>1e-4]
    return out


class Face:
    """Puts flat work on one wall. S runs along it, out is away from it."""
    def __init__(self,m,name):
        self.m,self.name = m,name
        self.axis,self.at,self.way,self.s0,self.s1,self.holes = WALLS[name]
        self.n = np.zeros(3); self.n[2-self.axis] = self.way
        self.t = np.zeros(3); self.t[self.axis] = 1.

    def point(self,s,y,out=0.):
        s,y,out = np.broadcast_arrays(np.asarray(s,float),np.asarray(y,float),np.asarray(out,float))
        return self.t*s[...,None]+UP*y[...,None]+self.n*(self.at*self.way+out)[...,None]

    def quad(self,s,y,out,uv,n=None):
        """Four corners, in order round."""
        self.m.pivot = on_map(self.name,s,y)
        p = self.point(s,y,out)
        self.m.put(p,np.tile(self.n if n is None else n,(4,1)),np.tile(self.t,(4,1)),uv,[(0,1,2),(0,2,3)])


def masonry(m,name):
    f = Face(m,name)
    # Tarred paper behind all of it, or the lot shows through the joints.
    m.made(SHEET)
    top = 3.60 if f.axis==0 else soffit(f.at)
    for a,b,c,d in minus((f.s0,f.s1,ASPHALT,top),f.holes):
        if f.axis or d<top: spans = [(a,b,d)]
        else: spans = [(p,q,None) for p,q in zip(np.linspace(a,b,9)[:-1],np.linspace(a,b,9)[1:])]
        for p,q,h in spans:
            hp,hq = (h,h) if h is not None else (soffit(p),soffit(q))
            P = f.point(np.array([p,q,q,p]),np.array([c,c,hq,hp]),-.004); m.put(P,np.tile(f.n,(4,1)),np.tile(f.t,(4,1)),m.sheet.at("rubber",[.2,.8,.8,.2],[.2,.2,.8,.8]),[(0,1,2),(0,2,3)])
    m.data = (MASONRY,0.)
    for row in range(7):
        y0,y1 = ASPHALT+row*BLOCK[1],ASPHALT+(row+1)*BLOCK[1]
        s = f.s0-(BLOCK[0]*.5 if (row+(f.axis==0))%2 else 0.)
        while s<f.s1-1e-3:
            for a,b,c,d in minus((max(s,f.s0),min(s+BLOCK[0],f.s1),y0,y1),f.holes):
                i,j = rng.integers(CELLS[0]),rng.integers(CELLS[1])
                S,Y = np.array([a,b,b,a]),np.array([c,c,d,d])
                u = (S-s)/BLOCK[0]
                uv = np.stack([(i+u)/CELLS[0],1.-(j+(Y-y0)/BLOCK[1])/CELLS[1]],-1)
                f.quad(S,Y,np.zeros(4),uv)
            s += BLOCK[0]


def siding(m,name):
    """Board by board. The butt stands off the wall, the head lies under the
    next one. A few have cupped, two have sprung."""
    f = Face(m,name); m.data = (SIDING,0.)
    row = 0
    while True:
        y0 = FIRST+row*LAP; y1 = y0+LAP
        s0,s1 = f.s0,f.s1
        if f.axis==0:
            # A gable: as far out as the soffit stays over the butt.
            edge = (3.85-ROOF-y0)*6.
            s0,s1 = max(s0,-edge),min(s1,edge)
            if s1-s0<.10: break
        elif y0>soffit(f.at): break
        # Ends of boards meet on the studs, never twice over one another.
        cuts = [s0]; k = np.ceil(s0/STUD)+rng.integers(2,8)
        while k*STUD<s1-.35: cuts.append(k*STUD); k += rng.integers(5,11)
        cuts.append(s1)
        for a,b in zip(cuts[:-1],cuts[1:]):
            r,shift = rng.integers(9),rng.integers(3)
            butt,head = .0185+rng.normal()*.0011,.0058
            drop = rng.normal(size=2)*.0010
            n_ = max(1,int(np.ceil((b-a)/1.0))); knots = np.linspace(a,b,n_+1)
            bow = rng.normal(size=n_+1)*.0009
            if rng.random()<.08: bow[-1 if rng.random()<.5 else 0] += rng.uniform(.004,.011)
            gap = .0009
            for i in range(n_):
                e0 = knots[i]+(gap if i==0 else 0.); e1 = knots[i+1]-(gap if i==n_-1 else 0.)
                for c0,c1,h0,h1 in minus((e0,e1,y0,y1),f.holes):
                    S = np.array([c0,c1,c1,c0]); g = np.clip((S-knots[i])/(knots[i+1]-knots[i]),0.,1.)
                    Y = np.array([h0,h0,h1,h1]); v = (Y-y0)/LAP
                    out = mix(butt+mix(bow[i],bow[i+1],g),head,v)
                    slip = mix(drop[0],drop[1],(S-a)/(b-a))*(1.-v)
                    uv = np.stack([(S/STUD+shift+.0)/3.,1.-(r+np.clip(v,.004,.996))/9.],-1)
                    n = unit(f.n+UP*(butt-head)/LAP)
                    f.quad(S,Y+slip,out,uv,n)
                    if h0==y0:			# The butt itself, sawn, looking down.
                        base = np.array([.0052]*2)
                        Q = np.array([c0,c1,c1,c0]); O = np.r_[base,out[1],out[0]]; H = y0+np.r_[slip[0],slip[1],slip[1],slip[0]]
                        w = np.stack([(Q/STUD+shift)/3.,1.-(r+np.array([.10,.10,.02,.02]))/9.],-1)
                        f.quad(Q,H,O,w,-UP)
                if i==n_-1 and bow[-1]>.003 or i==0 and bow[0]>.003:
                    x = e1 if i==n_-1 else e0; o = butt+(bow[-1] if i==n_-1 else bow[0])
                    if not any(q[0]<=x<=q[1] and q[2]<y1 and q[3]>y0 for q in f.holes):
                        f.quad(np.full(4,x),np.array([y0,y0,y1,y1]),np.array([0.,o,head,0.]),np.stack([np.array([.01,.02,.02,.01]),1.-(r+np.array([.2,.2,.8,.8]))/9.],-1),f.t*(1. if i==n_-1 else -1.))
        row += 1
    m.made(SHEET)


# Trim.
def corners_(m):
    """Corner boards over the siding, two to a corner, and the cap on the blocks."""
    foot = FIRST-.006
    for x,z,sx,sz in ((WEST,NORTH,-1.,-1.),(EAST,NORTH,1.,-1.),(WEST,SOUTH,-1.,1.),(BUMP,SOUTH,1.,1.),(BUMP,STEP,1.,-1.)):
        top = soffit(x)
        nx,nz = np.array([sx,0.,0.]),np.array([0.,0.,sz])
        m.board((x,foot,z-sz*.044+sz*.026),(x,top,z-sz*.044+sz*.026),.094,.026,nx)
        m.board((x-sx*.040,foot,z),(x-sx*.040,top,z),.080,.0255,nz)
    m.board((EAST+.022,foot,STEP-.0),(EAST+.022,soffit(EAST),STEP),.044,.024,(0.,0.,-1.))
    m.board((EAST,foot,STEP-.040),(EAST,soffit(EAST),STEP-.040),.034,.024,(1.,0.,0.))
    # The cap: a sloped sill on the last course, and the tin over it.
    for name,(axis,at,way,a,b,holes) in WALLS.items():
        f = Face(m,name)
        runs = [(a,b)]
        if name=="south": runs = [(a,-.645),(.645,b)]
        if name=="north": runs = [(a,-2.23),(1.31,b)]
        for s0,s1 in runs:
            e0 = s0-.030 if s0==a and name!="step" else s0
            e1 = s1+.030 if s1==b else s1
            if name=="east" and s1==b: e1 = s1
            piece = 0.; long = e1-e0; count = int(np.ceil(long/3.6))
            for i in range(count):
                c0,c1 = e0+long*i/count,e0+long*(i+1)/count-(.0012 if i<count-1 else 0.)
                m.board(f.point(c0,CAP+.004),f.point(c1,CAP+.004),.046,.034,f.n,bevel=.004)
            m.made(SHEET,.35)
            q = f.point(np.array([e0,e1]),FIRST-.004,.0)
            line = np.array([mix(q[0],q[1],t) for t in np.linspace(0.,1.,max(2,int(long/.8)))])
            m.sweep(line,[(0.,.020),(-.012,.041),(-.022,.0415)],"zinc",UP,False)
            m.made(SHEET)


def windows(m):
    """What is outside of the glass: steel sash, putty, lining, casings, sill."""
    for name,posts,bars,plane in (("north",[-1.025,.05],[(-2.105,-1.025,1.89)],-1.7),("west",[.24],[],-3.7)):
        f = Face(m,name); a,b,c,d = f.holes[0]
        deep = -(abs(f.at)-abs(plane))		# How far behind the blocks the glass is, below nought.
        # Lining, one board to a side. It covers the end of the plaster.
        t = .006
        lining = ((f.point(a+t*.0,c,deep+.012),f.point(a,d,deep+.012),f.t),(f.point(b,c,deep+.012),f.point(b,d,deep+.012),-f.t),
            (f.point(a,d,deep+.012),f.point(b,d,deep+.012),-UP))
        wide = -deep-.012+.030
        for p,q,face in lining:
            mid = f.n*wide*.5
            m.board(p+mid,q+mid,wide,t,face,PALE,.001)
        # The steel: a frame of angle, a post where the glass changes, a bar.
        def steel(p,q,w,h):
            m.made(SHEET,.15); x = unit(q-p); L = np.linalg.norm(q-p); y = np.cross(f.n,x)
            u = rng.random()*.3
            m.slab((p+q)*.5,(L,w,h),("steel",(u,min(1.,u+L/.9*.6)),(.05,.05+w/.24)),axes=[x,y,f.n],bevel=.0025); m.made(SHEET)
        mid = deep+.026
        for p,q in ((f.point(a+.020,c,mid),f.point(a+.020,d,mid)),(f.point(b-.020,c,mid),f.point(b-.020,d,mid)),(f.point(a,d-.020,mid),f.point(b,d-.020,mid)),(f.point(a,c+.020,mid),f.point(b,c+.020,mid))): steel(p,q,.030,.024)
        for x in posts:
            steel(f.point(x,c+.03,mid),f.point(x,d-.03,mid),.062,.024); steel(f.point(x,c+.03,mid+.020),f.point(x,d-.03,mid+.020),.030,.018)
            for y in (c+.12,(c+d)*.5+.03,d-.12): m.bolt(f.point(x,y,mid+.028),f.n,.0042,.003,"scale")
        for x0,x1,y in bars: steel(f.point(x0+.03,y,mid),f.point(x1-.03,y,mid),.052,.024)
        # Putty, wedge by wedge, in each light.
        lights = []
        edges = [a+.035]+[v for x in posts for v in (x-.031,x+.031)]+[b-.035]
        for i in range(0,len(edges),2):
            cut = [y for x0,x1,y in bars if x0<edges[i]+.1<x1]
            lows = [c+.035]+[v for y in cut for v in (y-.026,y+.026)]+[d-.035]
            for j in range(0,len(lows),2): lights.append((edges[i],edges[i+1],lows[j],lows[j+1]))
        g0,g1,w = deep+.013,deep+.036,.011
        for s0,s1,y0,y1 in lights:
            for S,Y,di in (([s0,s1],[y0,y0],(0,1)),([s0,s1],[y1,y1],(0,-1)),([s0,s0],[y0,y1],(1,0)),([s1,s1],[y0,y1],(-1,0))):
                n_ = max(1,int((S[1]-S[0]+Y[1]-Y[0])/.35)); k = np.linspace(0.,1.,n_+1); s_,y_ = mix(S[0],S[1],k),mix(Y[0],Y[1],k)
                outer = f.point(s_-di[0]*.001,y_-di[1]*.001,g1); inner = f.point(s_+di[0]*w,y_+di[1]*w,g0)
                p = np.stack([outer,inner],0); n = np.broadcast_to(unit(f.n*w+(f.t*di[0]+UP*di[1])*(g1-g0)),p.shape)
                long = np.linalg.norm(outer[-1]-outer[0]); u = 1.-np.abs(np.mod((k*long+rng.random())/.8,2.)-1.)
                m._quads(p,n,np.broadcast_to(f.t,p.shape),m.sheet.at("putty",np.stack([u,u]),np.stack([np.full(n_+1,.1),np.full(n_+1,.7)])))
        # Casings over the siding, a drip cap, and a sill with horns.
        face_ = .012
        for x,s in ((a,-1.),(b,1.)): m.board(f.point(x+s*.0475,c-.02,0.),f.point(x+s*.0475,d+.0,0.),.095,.036,f.n,PALE,.003)
        m.board(f.point(a-.095,d+.050,0.),f.point(b+.095,d+.050,0.),.100,.039,f.n,PALE,.003)
        m.board(f.point(a-.115,d+.108,0.),f.point(b+.115,d+.108,0.),.017,.062,f.n,PALE,.003)
        m.made(SHEET,.35); line = [f.point(x,d+.1168,0.) for x in np.linspace(a-.118,b+.118,8)]
        m.sweep(line,[(.028,.012),(.004,.030),(.0005,.064),(-.010,.0655)],"zinc",UP,False); m.made(SHEET)
        # The sill falls to the outside.
        q = [f.point(a-.125,c-.020,0.),f.point(b+.125,c-.020,0.)]
        x_ = f.t; fall = unit(f.n-UP*.13); y_ = np.cross(x_,fall); y_ *= np.sign(y_@UP)
        inner = deep+.034; outer = .072; long = b-a
        m.made(PALE)
        u = rng.random()
        for lo,hi,s0,s1 in ((inner,outer,a,b),(.0,outer-.0004,a-.125,a+.001),(.0,outer-.0004,b-.001,b+.125)):
            centre = f.point((s0+s1)*.5,c-.0185-.13*((lo+hi)*.5),(lo+hi)*.5)
            m.slab(centre,(s1-s0,(hi-lo),.040),("board",(u,u+(s1-s0)/BOARD[0]),(.1,.1+(hi-lo)/BOARD[1])),axes=[x_,np.cross(y_,x_),y_],bevel=.003)
        m.made(SHEET)


def eaves(m):
    """Soffit, fascia, rake, frieze, vents. The roofing on top is never seen
    from the lot, only its edge is."""
    ends_ = (NORTH-OVER,SOUTH+OVER); split = STEP-OVER
    W,E,B = WEST-OVER,EAST+OVER,BUMP+OVER
    def sheet_(x0,x1,z0,z1):
        nx,nz = max(1,int(np.ceil(abs(x1-x0)/.36))),max(1,int(np.ceil((z1-z0)/.55)))
        x,z = np.meshgrid(np.linspace(x0,x1,nx+1),np.linspace(z0,z1,nz+1))
        p = np.stack([x,soffit(x)+.0015*np.sin(z*5.1)*np.sin(x*9.),z],-1); s = -np.sign((x0+x1)*.5)
        n = np.broadcast_to(unit(np.array([s/6.*-1.*-1.,-1.,0.])),p.shape)
        m.made(PALE); long_x = (x1-x0)>(z1-z0)
        uv = np.stack([x if long_x else z,z if long_x else x],-1)/np.array(BOARD)
        m._quads(p,n,np.broadcast_to([1.,0.,0.] if long_x else [0.,0.,1.],p.shape),uv); m.made(SHEET)
    sheet_(W,WEST+.03,ends_[0],ends_[1]); sheet_(EAST-.03,E,ends_[0],split+.0); sheet_(EAST-.03,B,split,STEP+.03); sheet_(BUMP-.03,B,STEP,ends_[1])
    for z0,z1,x1 in ((ends_[0],NORTH+.03,EAST-.03),(SOUTH-.03,ends_[1],BUMP-.03)): sheet_(WEST+.03,0.,z0,z1); sheet_(0.,x1,z0,z1)
    # Roofing: two sheets with their edges turned down.
    m.made(SHEET)
    for x0,x1,z0,z1 in ((W-.02,0.,ends_[0]-.02,ends_[1]+.02),(0.,E+.02,ends_[0]-.02,ends_[1]+.02),(E+.02,B+.02,split-.02,ends_[1]+.02)):
        nx,nz = 6,10; x,z = np.meshgrid(np.linspace(x0,x1,nx+1),np.linspace(z0,z1,nz+1)); s = np.sign(x0+x1)
        p = np.stack([x,roof(x)+.006,z],-1); fold = lambda t: 1.-np.abs(np.mod(t,2.)-1.)
        m._quads(p,np.broadcast_to(unit(np.array([s/6.,1.,0.])),p.shape),np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("roofing",fold(x/.9),fold(z/.5)))
    # Fascia under the gutters, barge boards on the gables.
    hgt = .150
    for x,z0,z1,s in ((W,ends_[0],ends_[1],-1.),(E,ends_[0],split,1.),(B,split,ends_[1],1.)):
        y = roof(x)-.008-hgt*.5; cut = np.arange(z0,z1+.01,(z1-z0)/np.ceil((z1-z0)/4.))
        for a,b in zip(cut[:-1],cut[1:]): m.board((x,y,a),(x,y,b-.0012),hgt+.016,.022,(s,0.,0.))
    def rake(xa,xb,z,way):
        a,b = np.array([xa,roof(xa)-.010-hgt*.5,z]),np.array([xb,roof(xb)-.010-hgt*.5,z])
        m.board(a,b,hgt+.018,.022,(0.,0.,way))
        # Drip edge: tin, a finger wide.
        m.made(SHEET,.3); d = unit(b-a); up = np.cross([0.,0.,way],d); up *= np.sign(up@UP)
        line = [mix(a,b,t)+up*(hgt*.5+.010) for t in np.linspace(0.,1.,7)]
        m.sweep(line,[(.006,-.02*way),(.006,.030*way),(-.030,.030*way),(-.034,.036*way)],"spout",up,False); m.made(SHEET)
    for z,way,x1 in ((ends_[0],-1.,E),(ends_[1],1.,B)): rake(W-.02,0.,z,way); rake(0.,x1+.02,z,way)
    rake(E-.03,B+.02,split,-1.)
    # Frieze where wall and soffit meet.
    m.board((WEST,soffit(WEST)-.030,NORTH),(WEST,soffit(WEST)-.030,SOUTH),.066,.030,(-1.,0.,0.),PALE)
    m.board((EAST,soffit(EAST)-.030,NORTH),(EAST,soffit(EAST)-.030,STEP),.066,.030,(1.,0.,0.),PALE)
    m.board((BUMP,soffit(BUMP)-.030,STEP),(BUMP,soffit(BUMP)-.030,SOUTH),.066,.030,(1.,0.,0.),PALE)
    for z,way,x0,x1 in ((NORTH,-1.,WEST,EAST),(SOUTH,1.,WEST,BUMP),(STEP,-1.,EAST,None)):
        for a,b in (((x0,0.),(0.,x1)) if x1 else ((EAST,BUMP),)):
            m.board((a,soffit(a)-.030,z),(b,soffit(b)-.030,z),.070,.030,(0.,0.,way),PALE)
    # Battens over the joints of the plywood, and tin vents between them.
    def vent(x,z):
        s = -np.sign(x); n = unit(np.array([s/6.,-1.,0.])); at = np.array([x,soffit(x),z])
        m.made(SHEET,.2); m.dome(at+n*.004,n,.043,.0012,"mesh",2,18,(0.,0.,1.))
        a = np.linspace(0.,2*np.pi,19); ax = unit(np.cross(n,[0.,0.,1.])); az = np.cross(n,ax)
        r = at+np.cos(a)[:,None]*ax*.043+np.sin(a)[:,None]*az*.043
        m._quads(np.stack([r,r+n*.004]),np.repeat(unit(r-at)[None],2,0),np.repeat(unit(np.gradient(r,axis=0))[None],2,0),m.sheet.at("zinc",np.repeat((a/12.)[None],2,0),np.array([[.3]*19,[.35]*19]))); m.made(SHEET)
    for i,z in enumerate(np.arange(ends_[0]+1.22,ends_[1]-.3,1.22)):
        for x0,x1,on in ((W,WEST,True),(EAST,E,z<split),(BUMP,B,z>STEP)):
            if not on: continue
            m.board((x0,soffit(x0),z),(x1,soffit(x1),z),.042,.009,(0.,-1.,0.),PALE,.0015)
            if i%2: vent((x0+x1)*.5,z-.61)
    for z0,z1,x_ in ((ends_[0],NORTH,EAST),(SOUTH,ends_[1],BUMP)):
        for x in np.arange(-3.05,x_-.2,1.22): m.board((x,soffit(x),z0),(x,soffit(x),z1),.042,.009,(0.,-1.,0.),PALE,.0015)


# Tin.
K = np.array([(.000,.000),(.074,.000),(.078,.006),(.079,.022),(.088,.034),(.104,.046),(.112,.060),(.114,.084),(.116,.100),(.106,.104),(.104,.096)])
def gutters(m):
    """Five inches of baked enamel. The outside of a K, sections lapped, held by
    straps. It sags a little between them."""
    W,E,B = WEST-OVER-.022,EAST+OVER+.022,BUMP+OVER+.022
    for x,s,z0,z1 in ((W,-1.,NORTH-OVER-.01,SOUTH+OVER+.01),(E,1.,NORTH-OVER-.01,STEP-OVER-.03),(B,1.,STEP-OVER-.01,SOUTH+OVER+.01)):
        top = roof(abs(x))-.030; foot = top-.100
        zs = np.arange(z0,z1,.40); zs = np.r_[zs[zs<z1-.15],z1]
        sag = -.0045*np.abs(np.sin((zs-z0)*np.pi/.81))-.0025*np.sin((zs-z0)*.9)
        def strip_(q0,grow,name,lift=0.):
            p = np.stack([np.repeat((x+s*(K[:,0]+grow))[None],len(q0),0),foot+K[None,:,1]*1.+np.interp(q0,zs,sag)[:,None]-grow*.6+lift,np.repeat(q0[:,None],len(K),1)],-1)
            n = m._normals(p); c = np.array([x+s*.05,foot+.07,0.]); n *= np.sign((n*((p-c)*[1.,1.,0.])).sum(-1,keepdims=True)+1e-9)
            way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(K,axis=0),axis=1))]; w,h = m.sheet.metres[name]; fold = lambda t: 1.-np.abs(np.mod(t,2.)-1.)
            m._quads(p,n,np.broadcast_to([0.,0.,1.],p.shape),m.sheet.at(name,fold(np.repeat(((q0-z0)/w)[:,None],len(K),1)),fold(np.repeat((way/h+.05)[None],len(q0),0))))
            return p
        m.made(SHEET,.25); p = strip_(zs,0.,"spout")
        for i,w in ((0,-1.),(-1,1.)):		# Ends
            q = np.vstack([p[i],[[x,foot+.10,p[i][0,2]]]])+[0.,0.,w*.001]; c = q.mean(0); k = len(q)
            m.put(np.vstack([q,c[None]]),np.tile([0.,0.,w],(k+1,1)),np.tile([1.,0.,0.],(k+1,1)),m.sheet.at("spout",.2+np.r_[(q[:,0]-x)*s,.05]/1.5,.3+np.r_[q[:,1]-foot,.05]/.34),[(j,(j+1)%k,k) for j in range(k)])
        for z in np.arange(z0+3.05,z1-.4,3.05): strip_(np.array([z-.016,z,z+.016]),.0016,"spout")
        m.made(SHEET,.45)
        for z in np.arange(z0+.30,z1-.1,.81): strip_(np.array([z-.0125,z+.0125]),.0024,"zinc"); 
        m.made(SHEET)


def ribbed(w,d,rib=.0032,each=3):
    """Outline of a rectangular downspout, ribbed like a washboard."""
    pts = []
    corner = np.array([(-w,-d),(w,-d),(w,d),(-w,d),(-w,-d)])*.5; ins = np.array([(0,1),(-1,0),(0,-1),(1,0)])
    for i in range(4):
        a,b = corner[i],corner[i+1]; n = each if i%2==0 else max(1,each-1)
        L = np.linalg.norm(b-a); r = .005/L
        for k in range(n):
            for t,dip in ((k/n+r,0.),((k+.42)/n,0.),((k+.52)/n,rib),((k+.90)/n,rib)):
                pts.append(mix(a,b,min(t,1.-r))+ins[i]*dip)
    pts.append(pts[0])
    return np.array(pts)
SPOUT = ribbed(.080,.056,each=2)


def spout(m,line,side,joints=(),strap=(),wall=None,crimp=True):
    """A downspout along a line. Joints and straps are places on it by index of
    the leg and share of it."""
    q = np.asarray(line,float)
    # A bend is made of three short gores.
    path = [q[0]]
    for i in range(1,len(q)-1):
        a,b = unit(q[i-1]-q[i]),unit(q[i+1]-q[i]); r = .042
        for t in (0.,.33,.67,1.): path.append(q[i]+a*r*(1.-t)**1.5+b*r*t**1.5)
    path.append(q[-1])
    dense = [path[0]]
    for a,b in zip(path[:-1],path[1:]):
        n = max(1,int(np.linalg.norm(b-a)/.8)); dense += [mix(a,b,k/n) for k in range(1,n+1)]
    m.made(SHEET,.25); m.sweep(dense,SPOUT,"spout",side)
    side = unit(np.asarray(side,float))
    for i,t in joints:
        c = mix(q[i],q[i+1],t); d = unit(q[i+1]-q[i])
        m.sweep([c-d*.030,c-d*.028,c+d*.028,c+d*.030],SPOUT*[1.045,1.06],"spout",side); m.sweep([c+d*.028,c+d*.0282],SPOUT*[1.02,1.03],"black",side)
    m.made(SHEET,.45)
    for i,t in strap:
        c = mix(q[i],q[i+1],t); d = unit(q[i+1]-q[i]); wall_ = unit(np.asarray(wall,float))		# From the wall outward
        m.sweep([c-d*.013,c+d*.013],np.array([(-.0425,-.032),(-.0425,.0305),(.0425,.0305),(.0425,-.032)])*[1.,np.sign(np.cross(side,d)@wall_)],"zinc",side,False)
        for s in (-1.,1.):
            m.slab(c+side*s*.054-wall_*.0315,(.026,.026,.002),("zinc",(.2,.24),(.2,.3)),axes=[side,np.cross(wall_,side),wall_],bevel=.0004); m.bolt(c+side*s*.056-wall_*.0305,wall_,.005,.004,"scale")
    m.made(SHEET)


def spouts(m):
    out,wall = OVER+.022+.058,.054
    for x,s,z in ((WEST,-1.,-1.640),(EAST,1.,-1.640),(BUMP,1.,7.94)):
        gx,wx = x+s*out,x+s*wall; top = roof(abs(gx))-.128
        spout(m,[(gx,top,z),(gx,top-.045,z),(wx,top-.045-.30,z),(wx,-.42,z),(wx+s*.16,-.52,z)],(0.,0.,1.),[(2,.055),(2,.62)],[(2,.10),(2,.50),(2,.86)],(s,0.,0.))
        m.made(SHEET,.25); m.sweep([(gx,top+.004,z),(gx,top-.012,z)],SPOUT*1.12,"spout",(0.,0.,1.)); m.made(SHEET)
    # Somebody has led the south-west one along the wall, so that it does not
    # empty onto the way to the shed. It ends over the loose pipe.
    z,gx = 8.25,WEST-out; top = roof(abs(gx))-.128
    end = np.array([-1.843,2.893,z])
    spout(m,[(gx,top,z),(gx,top-.040,z),(gx+.13,top-.066,z),end],(0.,0.,1.),[(2,.45)],[],None)
    m.made(SHEET,.25); m.sweep([(gx,top+.004,z),(gx,top-.012,z)],SPOUT*1.12,"spout",(0.,0.,1.))
    m.sweep([end-[.030,-.0004,0.],end+[.004,-.0001,0.]],SPOUT*[1.05,1.07],"spout",(0.,0.,1.)); m.made(SHEET,.45)
    for x in (-3.60,-2.72,-1.93):
        y = np.interp(x,[gx+.13,end[0]],[top-.066,end[1]])
        m.slab((x,y+.002,z+.0315),(.026,.090,.002),("zinc",(.2,.3),(.1,.9)),bevel=.0004)
        for s in (-1.,1.):
            m.slab((x,y+.002+s*.0455,(z+.0315+SOUTH+.012)*.5),(.026,z+.032-SOUTH-.012,.002),("zinc",(.3,.4),(.1,.9)),axes=[[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]],bevel=.0004)
            m.slab((x,y+s*.062,SOUTH+.021),(.026,.036,.002),("zinc",(.4,.5),(.1,.9)),bevel=.0004); m.bolt((x,y+s*.067,SOUTH+.022),(0.,0.,1.),.005,.004,"scale")
    m.made(SHEET)


CLIP = np.array([-1.78,1.02,8.25])
HINGE = np.array([-1.78,2.86,8.25])
def clip(m):
    """A spring clip on a stand-off. It holds a pipe that is pressed into it."""
    m.made(SHEET,.5); x,y,z = CLIP; back = z-.0335
    m.slab((x,y,(SOUTH+.006+back)*.5),(.030,.034,back-SOUTH-.006),("zinc",(.1,.3),(.1,.4)),bevel=.002)
    m.sweep([(x,y-.017,z),(x,y+.017,z)],[(-.0545,.052),(-.0475,.040),(-.0445,.026),(-.0435,-.030),(-.038,-.0335),(.038,-.0335),(.0435,-.030),(.0445,.026),(.0475,.040),(.0545,.052)],"scale",(1.,0.,0.),False)
    m.sweep([(x,y+.017,z),(x,y-.017,z)],np.array([(-.0530,.0525),(-.0460,.040),(-.0430,.026),(-.0420,-.030),(-.037,-.0320),(.037,-.0320),(.0420,-.030),(.0430,.026),(.0460,.040),(.0530,.0525)])*[1.,-1.],"zinc",(1.,0.,0.),False)
    m.bolt((x,y,back+.0015),(0.,0.,1.),.0055,.003,"scale")
    m.made(SHEET)
    # The plate of the strap that tore off, higher up, with one nail left in it.
    m.made(SHEET,.3); m.slab((x+.052,2.13,SOUTH+.022),(.032,.028,.002),("scale",(.1,.4),(.1,.6)),axes=turn(0.,0.,.5),bevel=.0004); m.bolt((x+.058,2.133,SOUTH+.023),(0.,0.,1.),.005,.004,"scale"); m.made(SHEET)


def loose(sheet):
    """The pipe that knocks. Its origin is where it hangs."""
    m = Shell(sheet); z = 0.
    foot = -.545-HINGE[1]
    spout(m,[(-.066,.032,z),(-.012,.027,z),(.0,-.030,z),(.0,foot+.10,z),(.0,foot,z+.13)][:4],(0.,0.,1.),[(2,.46)])
    # Its foot turns away from the wall, so that bend lies in the other plane.
    m.made(SHEET,.25); a = foot+.10
    m.sweep([(0.,a+.05,0.),(0.,a,0.),(0.,a-.030,.012),(0.,a-.055,.040),(0.,a-.075,.085),(0.,a-.090,.150)],SPOUT*[1.05,1.07],"spout",(1.,0.,0.))
    m.sweep([(0.,a+.052,0.),(0.,a+.046,0.)],SPOUT*[1.07,1.09],"black",(1.,0.,0.))
    # Bright bands, where it has worn on the clip and on its strap.
    m.made(SHEET,.75)
    for y,h in ((CLIP[1]-HINGE[1],.019),(2.13-HINGE[1],.010)): m.sweep([(0.,y+h,0.),(0.,y-h,0.)],SPOUT*[1.004,1.006],"zinc",(0.,0.,1.))
    m.made(SHEET)
    return m


# What hangs on the walls.
def louvre(m,z,way,y=3.330,wide=.62,tall=.235):
    m.made(SHEET,.15); base = z
    f = np.array([0.,0.,way])
    for a,b,w in (((-wide*.5,y-tall*.5),(wide*.5,y-tall*.5),.034),((-wide*.5,y+tall*.5),(wide*.5,y+tall*.5),.034),((-wide*.5,y-tall*.5),(-wide*.5,y+tall*.5),.034),((wide*.5,y-tall*.5),(wide*.5,y+tall*.5),.034)):
        m.board((a[0],a[1],base),(b[0],b[1],base),w,.046,f,PALE,.003,ends=.034)
    m.made(SHEET); m.slab((0.,y,base+way*.007),(wide,tall,.010),("black",(.2,.8),(.2,.8)),axes=np.array([[1.,0.,0.],UP,f*1.])*[[way],[1.],[1.]],bevel=.001)
    for i in range(6):
        c = np.array([0.,y-tall*.5+.035+i*.034,base+way*.026]); t = unit(np.array([0.,1.,-way*.9]))
        m.board(c-[wide*.5,0.,0.],c+[wide*.5,0.,0.],.044,.007,np.cross([1.,0.,0.],t)*way*(-1. if np.cross([1.,0.,0.],t)[2]<0. else 1.)*1.,PALE,.0015)


def fittings(m):
    # Cast vents in the footing.
    for name,ss in (("west",(3.05,6.60)),("east",(1.00,)),("bump",(6.55,)),("south",(-3.10,3.30))):
        f = Face(m,name)
        for s in ss:
            y = ASPHALT+BLOCK[1]*4.5; m.made(SHEET,.2); x = np.cross(UP,f.n)
            m.slab(f.point(s,y,.003),(.392,.190,.012),"vent","case",axes=[x,UP,f.n],bevel=.003)
            for i in (-1.,1.): m.bolt(f.point(s+i*.183,y,.009),f.n,.0045,.003,"scale")
    m.made(SHEET)
    louvre(m,NORTH,-1.); louvre(m,SOUTH,1.)
    # Hose bib on the west wall, brass, its handle long gone from red.
    f = Face(m,"west"); s,y = 4.55,.330; at = f.point(s,y)
    m.made(SHEET,.75); n = f.n
    m.pipe([at-n*.02,at+n*.008,at+n*.012],[.030,.030,.022],"zinc",16); m.pipe([at,at+n*.060],.0125,"scale",10)
    m.pipe([at+n*.050,at+n*.058,at+n*.095,at+n*.108],[.015,.021,.021,.015],"brass",12)
    m.pipe([at+n*.085,at+n*.105-UP*.012,at+n*.118-UP*.034,at+n*.122-UP*.050],[.013,.0135,.0135,.013],"brass",10); m.pipe([at+n*.122-UP*.046,at+n*.123-UP*.066],.0185,"brass",12)
    m.pipe([at+n*.123-UP*.066,at+n*.1235-UP*.096],.0175,"chrome",14)		# Vacuum breaker
    m.pipe([at+n*.076+UP*.015,at+n*.094+UP*.048],.0065,"brass",8); hub = at+n*.095+UP*.050; ax = unit(n*.018+UP*.033)
    old = m.within(hub,upright(ax)); a = np.linspace(0.,2*np.pi,25); r = .029+.0025*np.cos(a*6.)
    m.pipe(np.stack([np.cos(a)*r,np.zeros(25),np.sin(a)*r],-1),.0048,"scale",7,caps=False)
    for k in range(3): m.pipe([(np.cos(k*2.09)*.028,0.,np.sin(k*2.09)*.028),(0.,.002,0.)],.0036,"scale",5,caps=False)
    m.pipe([(0.,-.004,0.),(0.,.008,0.)],.006,"brass",6); m.frame = old
    # Electricity on the line room: can, meter, pipe up through the eaves.
    f = Face(m,"bump"); s,y = 5.30,1.52; n = f.n; x = np.cross(UP,n)
    m.made(SHEET,.2)
    m.board(f.point(s,y-.33,.010),f.point(s,y+.33,.010),.300,.024,n,TRIM)		# Backing board
    m.made(SHEET,.2); m.slab(f.point(s,y,.034+.052),(.205,.330,.104),("case",(.0,.33),(.1,.85)),"case",axes=[x,UP,n],bevel=.006)
    m.slab(f.point(s,y-.118,.034+.107),(.185,.075,.004),("case",(.4,.7),(.1,.3)),axes=[x,UP,n],bevel=.001); m.bolt(f.point(s,y-.143,.034+.109),n,.006,.004,"brass")
    c = f.point(s,y+.035,.138); old = m.within(c,upright(n,UP))
    m.made(SHEET,.6); m.lathe([(.094,-.002),(.094,.016),(.0885,.0185),(.0885,.022),(.084,.024)],"chrome",32); m.frame = old
    m.made(SHEET); m.dome(c+n*.010,n,.0835,.0004,"black",2,28)
    m.made(GLASS); old = m.within(c,upright(n,UP)); m.lathe([(.0835,.018),(.0830,.070),(.079,.084),(.0725,.092)],"glaze",28); m.frame = old; m.dome(c+n*.092,n,.0725,.009,"meter",3,28)
    m.made(SHEET,.45)
    # A wire seal, the mast and its boots, two straps.
    m.pipe([f.point(s+.088,y+.03,.148),f.point(s+.099,y+.018,.158),f.point(s+.094,y-.002,.152)],.0011,"chrome",4,caps=False); m.pipe([f.point(s+.094,y-.002,.150),f.point(s+.094,y-.002,.158)],.006,"lead",8)
    m.pipe([f.point(s,y+.160,.086),f.point(s,y+.200,.086)],.034,"zinc",14); up = f.point(s,0.,.086)
    m.pipe([up+UP*(y+.19),up+UP*2.4,up+UP*3.05,up+UP*3.78],.0240,"zinc",14); m.pipe([up+UP*2.40,up+UP*2.46],.030,"zinc",12)
    old = m.within(up+UP*3.78); m.lathe([(.034,-.02),(.036,.03),(.060,.045),(.058,.085),(.030,.112),(.001,.116)],"zinc",14); m.frame = old
    m.made(SHEET,.2); m.lathe([(.125,.0),(.120,.012),(.045,.045),(.030,.060)],"lead",16,shape=lambda q: q+up+UP*(roof(up[0])-.002))
    m.made(SHEET,.45)
    for h in (2.02,2.72):
        m.slab(up+UP*h-n*.047,(.120,.028,.034),"zinc",axes=[x,UP,n],bevel=.002); m.sweep([up+UP*(h-.013),up+UP*(h+.013)],[(np.cos(a)*.0255,np.sin(a)*.0255) for a in np.linspace(0.,2*np.pi,17)],"zinc",x)
    # Pipe down into the ground, and the bare copper beside it.
    m.pipe([up+UP*(y-.165),up+UP*(y-.30),up+UP*(y-.36)-n*.028,up+UP*.55-n*.028,up+UP*-.62-n*.028],.0170,"zinc",10); m.pipe([up+UP*(y-.205),up+UP*(y-.165)],.024,"zinc",12)
    w = f.point(s+.075,0.,.0); m.made(SHEET,.6)
    m.pipe([w+n*.06+UP*(y-.165),w+n*.035+UP*(y-.33),w+n*.030+UP*.95,w+n*.044+UP*.84,w+n*.014+UP*.74,w+n*.012+UP*.2,w+n*.020-UP*.62],.0042,"brass",6)
    for h in (.62,.10): m.slab(w+n*.014+UP*h,(.034,.010,.010),"zinc",axes=[x,UP,n],bevel=.001)
    # The main switch beside it, with its lever down in a hasp.
    c = f.point(s+.47,y-.02,.0); m.made(SHEET,.2)
    m.slab(c+n*.079,(.235,.400,.122),("case",(.35,.75),(.05,.95)),"case",axes=[x,UP,n],bevel=.005); m.slab(c+n*.142,(.222,.386,.005),("case",(.05,.42),(.05,.9)),axes=[x,UP,n],bevel=.0015)
    e = c+n*.090-x*.124*1.; m.made(SHEET,.5); m.pipe([e+UP*.02,e+UP*.02-x*.018],.016,"scale",10); m.pipe([e+UP*.02-x*.016,e-UP*.075-x*.020,e-UP*.092-x*.022],[.0075,.0075,.012],"black",8)
    m.pipe([f.point(s+.100,y-.06,.080),f.point(s+.353,y-.06,.080)],.0165,"zinc",10)
    for q in (.106,.350): m.pipe([f.point(s+q-.008,y-.06,.080),f.point(s+q+.008,y-.06,.080)],.0225,"zinc",10)
    # Telephone: a grey lid, lead sheath, pipes out of the ground. All the
    # county's calls come in here.
    f = Face(m,"east"); s,y = 2.55,1.30; n = f.n; x = np.cross(UP,n); m.made(SHEET,.2)
    m.board(f.point(s,y-.27,.010),f.point(s,y+.27,.010),.330,.022,n,TRIM); m.made(SHEET,.2)
    m.slab(f.point(s,y,.032+.050),(.260,.340,.100),"case",axes=[x,UP,n],bevel=.005); m.slab(f.point(s,y,.132+.0015),(.256,.336,.004),"lid",axes=[x,UP,n],bevel=.001)
    m.made(SHEET,.45)
    for k,(o,r) in enumerate(((-.075,.0270),(.0,.0270),(.078,.0170))):
        q = f.point(s+o,0.,.078); m.pipe([q+UP*(y-.168),q+UP*(y-.33),q+UP*(y-.40)-n*.030,q+UP*.5-n*.030,q-UP*.62-n*.030],r,"zinc",12); m.pipe([q+UP*(y-.21),q+UP*(y-.168)],r+.008,"zinc",12)
    for h in (.52,-.05): m.slab(f.point(s,h,.030),(.260,.030,.050),("zinc",(.1,.4),(.1,.3)),axes=[x,UP,n],bevel=.002)
    m.made(SHEET,.1); q = f.point(s+.11,0.,.055)
    m.pipe([q+UP*(y+.165),q+UP*(y+.30),q+UP*(y+.50)-n*.020,q+UP*2.45-n*.020,q+UP*2.98-n*.018],.0085,"lead",8)
    for h in np.arange(1.95,2.95,.32): m.slab(q+UP*h-n*.013,(.034,.012,.006),"zinc",axes=[x,UP,n],bevel=.0008)
    # A hood for the fan of the room, with a flap that no longer shuts.
    f = Face(m,"east"); s,y = .55,2.18; n = f.n; x = np.cross(UP,n); m.made(SHEET,.25)
    m.slab(f.point(s,y,.022),(.30,.30,.010),("spout",(.1,.3),(.0,.9)),axes=[x,UP,n],bevel=.002)
    def side(q): return f.point(s,y)+x*q[0]+UP*q[1]+n*q[2]
    a,b,c = .112,.105,.150
    for p,nn in (([(-a,b,.026),(a,b,.026),(a,b-.045,c),(-a,b-.045,c)],unit(UP*.94+n*.34)),([(-a,b-.045,c),(a,b-.045,c),(a,-.045,c),(-a,-.045,c)],n),
            ([(a,b,.026),(a,b-.045,c),(a,-.045,c),(a,-b,.026)],x),([(-a,b,.026),(-a,b-.045,c),(-a,-.045,c),(-a,-b,.026)],-x)):
        P = np.array([side(q) for q in p]); m.put(P,np.tile(nn,(4,1)),np.tile(x,(4,1)),m.sheet.at("spout",[.4,.55,.55,.4],[.1,.1,.6,.6]),[(0,1,2),(0,2,3)])
    m.slab(side((0.,-.052,.086)),(.216,.145,.0025),("zinc",(.2,.4),(.1,.6)),axes=[x,unit(n*.93-UP*.42),unit(-UP*.93-n*.42)],bevel=.0005)
    for i in (-1.,1.):
        for j in (-1.,1.): m.bolt(f.point(s+i*.135,y+j*.135,.027),n,.005,.004,"scale")
    # Where the lamp over the north panes comes out of the wall (tools/storm/lot.py).
    m.made(SHEET,.3); q = np.array([-.46,3.012,NORTH]); n = np.array([0.,0.,-1.])
    m.pipe([q+n*.004,q+n*.044,q+n*.047],[.056,.056,.050],"zinc",20); m.pipe([q+n*.047,q+n*.060],[.020,.017],"steel",12)
    for s in (-1.,1.): m.bolt(q+n*.047+[s*.036,0.,0.],n,.005,.003,"scale")
    m.pipe([q+[.052,0.,-.026],q+[.30,0.,-.026],(1.60,3.012,NORTH-.026)],.0105,"zinc",8); m.pipe([(1.585,3.012,NORTH-.026),(1.61,3.012,NORTH-.026),(1.62,3.012,NORTH+.01)],[.014,.016,.014],"zinc",9)
    for x_ in (.10,.85,1.45): m.slab((x_,3.012,NORTH-.030),(.016,.052,.012),"zinc",bevel=.001)
    # Tin where the awning meets the wall, and plates where its rail does.
    m.made(SHEET,.3); line = [(x_,2.849,SOUTH) for x_ in np.linspace(-1.60,1.60,7)]
    m.sweep(line,[(.095,.020),(.050,.024),(.006,.030),(.0,.090),(-.004,.092)],"spout",UP,False)
    for s in (-1.,1.):
        for y_,r in ((.965,.0242),(.475,.0168)):
            z_ = SOUTH+(.020 if y_>.85 else 0.); m.pipe([(s*1.092,y_,z_-.004),(s*1.092,y_,z_+.007),(s*1.092,y_,z_+.012)],[r+.026,r+.026,r+.004],"steel",18)
            for a in (.8,2.9,5.0): m.bolt((s*1.092+np.cos(a)*(r+.016),y_+np.sin(a)*(r+.016),z_+.007),(0.,0.,1.),.004,.003,"scale")
    # A vent stack, for the outline of the roof.
    m.made(SHEET,.3); old = m.within((2.05,roof(2.05),2.4)); m.lathe([(.16,-.02),(.10,.02),(.052,.08),(.050,.36),(.046,.37),(.044,.30)],"lead",14); m.frame = old; m.made(SHEET)


def doorway(m):
    """Frame, casing and sill belong to the wall, whoever hangs a leaf in it."""
    m.made(SHEET,.15); y1 = 2.2
    f = np.array([0.,0.,1.]); front = SOUTH+.008; back = 8.040
    # Pressed frame, forty-five wide, with the stop it was welded with.
    for s in (-1.,1.):
        u = .02 if s<0. else .4
        m.slab((s*.5285,1.075,(back+front)*.5),(2.25,.043,front-back),("steel",(u,u+.55),(.05,.30)),axes=[UP,[-1.,0.,0.],f],bevel=.004)
    m.slab((0.,2.1725,(back+front)*.5),(1.10,.055,front-back),("steel",(.0,1.),(.4,.70)),axes=[[1.,0.,0.],UP,f],bevel=.004)
    m.made(SHEET)
    # Casing over siding and blocks.
    for s in (-1.,1.): m.board((s*.5975,-.05,SOUTH),(s*.5975,y1,SOUTH),.095,.036,(0.,0.,1.),TRIM,.003)
    m.board((-.645,y1+.050,SOUTH),(.645,y1+.050,SOUTH),.100,.039,(0.,0.,1.),TRIM,.003)
    m.board((-.665,y1+.108,SOUTH),(.665,y1+.108,SOUTH),.017,.062,(0.,0.,1.),TRIM,.003)
    m.made(SHEET,.35); m.sweep([(x,y1+.1168,SOUTH) for x in np.linspace(-.667,.667,4)],[(.028,.012),(.004,.030),(.0005,.064),(-.010,.0655)],"zinc",UP,False)
    # Sill of poured concrete with a bronze saddle, worn hollow.
    m.made(SHEET); m.slab((0.,-.075,8.085),(1.10,.130,.100),"cement",axes=[[1.,0.,0.],[0.,0.,-1.],UP],bevel=.004)
    m.made(SHEET,.7); xs = np.linspace(-.55,.55,9); wear = -.0035*np.exp(-(xs/.22)**2)
    cut = np.array([(8.050,-.012),(8.052,.003),(8.062,.0075),(8.070,.0055),(8.074,.0075),(8.082,.0055),(8.086,.0075),(8.094,.0050),(8.112,-.006),(8.113,-.014)])
    p = np.stack([np.repeat(xs[:,None],len(cut),1),cut[None,:,1]+wear[:,None],np.repeat(cut[None,:,0],9,0)],-1); n = m._normals(p); n *= np.sign(n[...,1:2]+1e-9)
    m._quads(p,n,np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("brass",.5+.45*np.sin(p[...,0]*9.),np.repeat(np.linspace(.05,.95,len(cut))[None],9,0))); m.made(SHEET)


def south_door(sheet):
    """Weather strip and leaf. Its frame belongs to the wall (doorway). The leaf in the hall (game/world/
    threshold.gd) ends at z 8.076, this is its outer skin."""
    m = Shell(sheet); m.made(SHEET,.15)
    f = np.array([0.,0.,1.])
    # The leaf, one skin with a hole for the glass.
    face = 8.0845; w,h = DOOR; foot = .013
    a,b,c = PANE
    a -= .006; b += .006; c -= .006
    def skin(x0,x1,y0,y1):
        nx,ny = max(1,int((x1-x0)/.17)),max(1,int((y1-y0)/.17))
        x,y = np.meshgrid(np.linspace(x0,x1,nx+1),np.linspace(y0,y1,ny+1)); p = np.stack([x,y,np.full_like(x,face)],-1)
        m._quads(p,np.broadcast_to(f,p.shape),np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("door",.5+x/w,(y-foot)/h))
    m.made(SHEET,.1); W = w*.5-.002
    skin(-W,W,foot,b); skin(-W,W,c,foot+h-.004); skin(-W,-a,b,c); skin(a,W,b,c)
    # Bead round the glass, screwed, with putty behind it.
    for p,q in (((-a,b),(a,b)),((a,b),(a,c)),((a,c),(-a,c)),((-a,c),(-a,b))):
        P,Q = np.array([*p,0.]),np.array([*q,0.]); x = unit(Q-P); inw = np.cross(f,x); L = np.linalg.norm(Q-P); u = rng.random()*.1
        m.made(SHEET,.15); m.slab((P+Q)*.5+f*(face+.0045)-inw*.007,(L+.034,.026,.009),("steel",(u,u+.8),(.72,.86)),axes=[x,inw,f],bevel=.0022)
        # Its inner side falls to the glass.
        o,i = np.stack([P,Q])+f*(face+.002)+inw*.004,np.stack([P+x*.012,Q-x*.012])+f*(face-.034)+inw*.012
        m.made(SHEET); k = np.linspace(0.,1.,5)[:,None]; g = np.stack([o[0]+(o[1]-o[0])*k,i[0]+(i[1]-i[0])*k])
        m._quads(g,np.broadcast_to(unit(inw+f*.25),g.shape),np.broadcast_to(x,g.shape),m.sheet.at("putty",np.stack([k[:,0]*.9+.02]*2),np.array([[.2]*5,[.85]*5])))
        m.made(SHEET,.4)
        for t in np.linspace(.07,.93,5): m.bolt(mix(P,Q,t)+f*(face+.009)-inw*.007,f,.0032,.0012,"scale")
    # Rubber in the gap, sides and head, taken out by cats and years at one end.
    m.made(SHEET)
    for s in (-1.,1.): m.pipe([(s*.5055,.03,face-.006),(s*.5058,.7,face-.004),(s*.5052,1.4,face-.006),(s*.5055,2.138,face-.005)],.0048,"rubber",7)
    m.pipe([(-.5,2.1405,face-.005),(.0,2.1410,face-.004),(.5,2.1405,face-.006)],.0048,"rubber",7)
    # A sweep and a drip along the foot, and the kick plate.
    m.made(SHEET,.5); m.slab((0.,.150,face+.0012),(.92,.24,.0024),"kick",bevel=.0008)
    for x in np.linspace(-.44,.44,8):
        for y in (.048,.252): m.bolt((x,y,face+.0022),f,.0040,.0016,"scale")
    m.made(SHEET,.2); m.slab((0.,.026,face+.010),(.992,.030,.016),("steel",(.0,1.),(.1,.25)),axes=[[1.,0.,0.],unit(UP+f*.35),unit(f-UP*.35)],bevel=.003)
    m.made(SHEET); m.slab((0.,.0125,face+.004),(.99,.012,.010),"rubber",bevel=.001)
    # Handle: a cast pull on a plate, the cylinder over it, and a guard over the
    # bolt that somebody added after a break-in.
    x = .425; m.made(SHEET,.7)
    m.slab((x,1.000,face+.0020),(.070,.290,.004),("chrome",(.1,.5),(.05,.95)),bevel=.0015)
    m.pipe([(x,.905,face+.002),(x,.908,face+.030),(x,.925,face+.046),(x,1.0,face+.050),(x,1.055,face+.046),(x,1.072,face+.030),(x,1.075,face+.002)],[.0085,.0080,.0085,.0098,.0085,.0080,.0085],"chrome",12)
    m.slab((x,1.094,face+.012),(.020,.030,.005),("chrome",(.5,.6),(.2,.4)),axes=turn(0.,-.5),bevel=.0015)		# Thumb piece
    old = m.within((x,1.168,face),upright(f,UP)); m.lathe([(.0245,-.001),(.0240,.007),(.0195,.0095),(.0150,.0095),(.0148,.0080),(.001,.0082)],"brass",22); m.frame = old
    m.made(SHEET); m.slab((x,1.168,face+.0087),(.0022,.0085,.0008),"black",bevel=.0002)
    m.made(SHEET,.55); m.slab((.4835,1.120,face+.0055),(.056,.300,.005),("scale",(.1,.4),(.05,.95)),bevel=.0015); m.slab((.5030,1.120,face+.013),(.010,.300,.018),("scale",(.5,.6),(.05,.95)),bevel=.0012)
    for y in (.995,1.080,1.160,1.245): old = m.within((.470,y,face+.0078),upright(f,UP)); m.lathe([(.0085,-.001),(.0078,.0022),(.0045,.0042),(.001,.0046)],"scale",10); m.frame = old
    m.made(SHEET)
    # The glass.
    g = Shell(sheet); g.made(GLASS); z = face-.0345; A,B,C = PANE
    X,Y = np.meshgrid(np.linspace(-A,A,5),np.linspace(B,C,5)); p = np.stack([X,Y,np.full_like(X,z)],-1)
    g._quads(p,np.broadcast_to(f,p.shape),np.broadcast_to([1.,0.,0.],p.shape),g.sheet.at("wired",.5+X/(2*A),(Y-B)/(C-B)))
    return m,g


# Light and age.
def finer(cols,faces,most,free):
    """Cuts long triangles, where the light is kept by the corner. Free are the
    ones on the maps."""
    n = len(cols[0]); cols = [np.asarray(c,float) for c in cols]
    out = [faces[free]]; f = faces[~free]
    while len(f):
        p = cols[0]; e = np.stack([np.linalg.norm(p[f[:,(i+1)%3]]-p[f[:,i]],axis=1) for i in range(3)],1)
        big = e.argmax(1); long = e.max(1)>most
        out.append(f[~long]); f = f[long]; big = big[long]
        if not len(f): break
        r = np.arange(len(f)); a,b,c = f[r,big],f[r,(big+1)%3],f[r,(big+2)%3]
        # The same edge is cut once, so nothing is torn.
        key = np.sort(np.c_[a,b],1); _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True); back = back.reshape(-1)
        new = len(cols[0])+back; i,j = key[first].T
        for k in range(len(cols)):
            v = (cols[k][i]+cols[k][j])*.5
            if k==1: v = unit(v)
            if k==2: v = np.c_[unit(v[:,:3]),np.sign(v[:,3])]
            cols[k] = np.vstack([cols[k],v])
        f = np.vstack([np.c_[a,new,c],np.c_[new,b,c]])
    return cols,np.vstack(out)


LAMPS = [((-3.98,5.262,-38.),.16),((-13.,3.76,3.65),.14),((15.6,4.16,-12.),.14),((-.79,3.65,16.408),.13),((-.46,2.66,-2.02),.05),((0.,2.60,9.859),.045)]
PANES = [(0,-1.7,-2.105,1.185,.832,2.17),(2,-3.7,-1.27,1.75,.93,2.45)]


def read_glb(path):
    """Triangles of a model of the yard, in the world."""
    b = Path(path).read_bytes(); n = unpack("<I",b[12:16])[0]; j = json.loads(b[20:20+n]); blob = b[28+n:]
    kinds = {5123:"<u2",5125:"<u4",5126:"<f4"}; out = []
    for node in j["nodes"]:
        if "mesh" not in node or any(k in node for k in ("translation","rotation","scale","matrix")): continue
        for p in j["meshes"][node["mesh"]]["primitives"]:
            def get(i):
                a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; wide = {"SCALAR":1,"VEC3":3}[a["type"]]; at = v.get("byteOffset",0)+a.get("byteOffset",0)
                t = np.dtype(kinds[a["componentType"]]); step = v.get("byteStride",t.itemsize*wide)
                return np.ndarray((a["count"],wide),t,blob,at,(step,t.itemsize)).copy()
            out.append((node["name"],get(p["attributes"]["POSITION"]).astype(float),get(p["indices"]).reshape(-1,3).astype(int)))
    return out


def scene(parts):
    """Everything that can stand in a lamp's way."""
    s = Shadow()
    for p,f in parts: s.add(p,f)
    storm = ROOT/"game"/"storm"
    for path in ("box_south.glb","lot.glb"):
        for name,p,f in read_glb(storm/path):
            if name not in ("SouthYard",) and path=="box_south.glb" or path=="lot.glb" and len(f)<200: continue
            c = p[f].mean(1); keep = np.ones(len(f),bool)
            for at,r in ((LAMPS[1][0],.7),(LAMPS[2][0],.7),(LAMPS[3][0],.7),(LAMPS[4][0],.36),(LAMPS[5][0],.13),(LAMPS[0][0],.9)): keep &= np.linalg.norm(c-at,axis=1)>r
            s.add(p,f[keep]); print("in the way:",name,keep.sum())
    s.box((-6.01,-.6,11.28),(-2.61,2.8,14.90)); s.box((-8.41,-.6,.655),(-7.05,1.85,1.785))
    # Asphalt far below the flood, so that the feet of the walls stay honest.
    a = np.array([[-60.,ASPHALT,-60.],[60.,ASPHALT,-60.],[60.,ASPHALT,60.],[-60.,ASPHALT,60.]]); s.add(a,np.array([[0,1,2],[0,2,3]]))
    # The rooms, behind their glass. Nothing outside is lit through them.
    s.box((-3.68,.0,-1.68),(3.68,2.85,7.95))
    return s


def lamps_seen(s,p,n,rays):
    return np.stack([s.lamp(p,n,at,size,rays,seed=3+i) for i,(at,size) in enumerate(LAMPS)],1)


def sky_seen(s,p,n,rays,reach=1.15):
    """How open a place is, and how much of what it sees is a lit window."""
    r = np.random.default_rng(5); open_,warm = np.zeros(len(p)),np.zeros(len(p))
    for _ in range(rays):
        d = unit(n+unit(r.normal(size=n.shape))*.999); o = p+n*.004+d*.002
        got = s.scene.run(o.astype(np.float32),d.astype(np.float32),query="DISTANCE"); open_ += np.clip(got/reach,0.,1.)**.7
        for axis,at,a,b,c,e in PANES:
            k = 2-axis; t = (at-o[:,k])/np.where(np.abs(d[:,k])<1e-6,1e-6,d[:,k]); q = o+d*t[:,None]
            warm += (t>0.)&(d[:,k]>0.)&(q[:,axis]>a)&(q[:,axis]<b)&(q[:,1]>c)&(q[:,1]<e)&(got>=t-.03)
    return open_/rays,warm/rays


def wall_maps(s):
    light = np.zeros((MAP[1],MAP[0],4)); sky = np.zeros((MAP[1],MAP[0],4)); good = np.zeros((MAP[1],MAP[0]),bool)
    age = np.zeros((MAP[1],MAP[0],4))
    for name in WALLS:
        f = Face(None,name); a,b = CHART[name]
        x0,x1 = int((a+f.s0-.05)*DENSE),int((a+f.s1+.05)*DENSE); y0,y1 = int((b+LOW-.03)*DENSE),int((b+HIGH+.03)*DENSE)
        S,Y = np.meshgrid((np.arange(x0,x1)+.5)/DENSE-a,(np.arange(y0,y1)+.5)/DENSE-b)
        p = f.point(S,Y,.021).reshape(-1,3); n = np.broadcast_to(f.n,p.shape)
        # Behind a casing the ray leaves through the back of a face.
        hit = s.scene.run(p.astype(np.float32),n.astype(np.float32),output=True)
        inside = (hit["tfar"]<.05)&((hit["Ng"]*n).sum(1)>0.) if "Ng" in hit else hit["tfar"]<.04
        out = np.zeros(len(p),bool)
        for h in f.holes: out |= (S.reshape(-1)>h[0]-.004)&(S.reshape(-1)<h[1]+.004)&(Y.reshape(-1)>h[2]-.004)&(Y.reshape(-1)<h[3]+.004)
        off = (S.reshape(-1)<f.s0)|(S.reshape(-1)>f.s1)
        ok = ~(inside|out|off)
        q,m = p[ok],n[ok]; L = lamps_seen(s,q,m,8 if DRAFT else 40); o,w = sky_seen(s,q,m,20 if DRAFT else 110)
        A,B = np.zeros((len(p),4)),np.zeros((len(p),4)); A[ok] = L[:,[1,3,4,5]]; B[ok] = np.c_[o,L[:,0],L[:,2],w]
        light[y0:y1,x0:x1] = A.reshape(*S.shape,4); sky[y0:y1,x0:x1] = B.reshape(*S.shape,4); good[y0:y1,x0:x1] = ok.reshape(S.shape)
        age[y0:y1,x0:x1] = aged(name,f,S,Y)
        print(name,ok.sum(),"places")
    j,i = ndimage.distance_transform_edt(~good,return_distances=False,return_indices=True)
    out = [ndimage.gaussian_filter(v[j,i],(.45,.45,0.)) for v in (light,sky)]
    return out+[age]


def aged(name,f,S,Y):
    """What the years have done to one wall: dirt, wear, rust, and where water
    comes down tonight. Every run of it starts at something."""
    r = np.random.default_rng(sum(map(ord,name))); h,w = S.shape
    p = Paint(w/DENSE,h/DENSE,DENSE,sum(map(ord,name)))
    # Paint is upside down compared with the map.
    s0,y0 = S[0,0]-.5/DENSE,Y[0,0]-.5/DENSE
    put = lambda x,y,k: (x-s0,y-y0,k)
    dirt = .22*smooth(.35,.8,p.cloud(.9,.03,1.5))+.16*smooth(.4,.8,p.cloud(.25,.03,1.1,(.5,1.8)))
    wear = .30+.34*(p.cloud(.8,.03,1.4)-.5)*2.; rust_ = np.zeros((h,w)); wet = .30*p.cloud(.6,.04,1.3,(.35,3.))
    y,s = p.Y+y0,p.X+s0
    # Splash from the drip line, mud of the last high water, moss at the foot.
    dirt += .55*(1.-smooth(.05,.62,y+.16*(p.cloud(.3,.03)-.5)))+.30*np.exp(-((y-FIRST-.02)/.05)**2)
    wear += .17*(1.-smooth(FIRST+.02,FIRST+.62,y+.5*(p.cloud(.5,.03,1.3)-.5)))*(y>CAP)+.22*(1.-smooth(-.3,.35,y))
    # The gables and the west get the weather, the eaves keep a strip dry.
    wear += dict(west=.07,south=.06,north=.02,east=-.04,step=-.06,bump=.0)[name]
    if f.axis==2: wear -= .16*smooth(2.4,2.9,y); wet -= .25*smooth(2.2,2.9,y)
    def run(places,long,wide,k,to):
        if not places: return to
        return np.maximum(to,p.runs([put(*q) for q in places],long,wide)*k)
    # Under every sill, worst below its horns, where the water leaves it.
    for a,b,c,d in f.holes:
        if c<0.: 
            dirt = run([(x+r.normal()*.05,d+.12,r.uniform(.3,1.)) for x in (a-.1,b+.1) for _ in range(6)],1.4,.03,.6,dirt); continue
        spots = [(x+r.normal()*.03,c-.03,r.uniform(.6,1.)) for x in (a-.115,b+.115) for _ in range(9)]
        dirt = run(spots,1.6,.030,.85,dirt); wet = run(spots,1.7,.035,.9,wet); wear = np.maximum(wear,p.runs([put(*q) for q in spots[:6]+spots[9:14]],.8,.05)*.75)
        along = [(r.uniform(a,b),c-.03,r.uniform(.1,.7)) for _ in range(46)]; dirt = run(along,1.1,.024,.55,dirt); wet = run(along,1.3,.028,.6,wet)
        dirt = run([(r.uniform(a-.1,b+.1),d+.10,r.uniform(.3,.8)) for _ in range(10)],.10,.03,.5,dirt)
        wear += .18*np.exp(-np.maximum(0.,np.maximum(a-.12-s,s-b-.12))/.05)*np.exp(-np.abs(y-c)/.14)
    # Iron on the wall weeps.
    iron = dict(west=[(3.05,.31,.16),(6.60,.31,.16),(4.55,.30,.03),(-1.64,2.40,.05),(-1.64,1.25,.05),(-1.64,.10,.05)],
        east=[(1.0,.31,.16),(2.55,1.10,.12),(.55,2.05,.14),(-1.64,2.40,.05),(-1.64,1.25,.05)],bump=[(6.55,.31,.16),(5.30,1.32,.10),(5.77,1.28,.12),(5.30,2.70,.05),(7.94,2.3,.05)],
        north=[(-.46,2.97,.05),(1.45,2.98,.02),(.85,2.98,.02)],step=[],
        south=[(-3.1,.31,.16),(3.3,.31,.16),(-1.78,1.0,.03),(-1.728,2.12,.015),(-1.832,2.12,.01),(-3.6,2.85,.02),(-2.72,2.83,.02),(-1.092,.93,.03),(1.092,.93,.03),(-1.092,.45,.03),(1.092,.45,.03),(-1.58,2.84,.05),(1.58,2.84,.05)])[name]
    drops = [(x+r.normal()*wide,y_,r.uniform(.4,1.)) for x,y_,wide in iron for _ in range(6)]
    rust_ = run(drops,.75,.014,.9,rust_); dirt = run([(x+r.normal()*wide,y_,r.uniform(.4,1.)) for x,y_,wide in iron for _ in range(5)],1.1,.026,.55,dirt)
    if name=="south":
        # The loose pipe has rubbed and knocked its own place on the wall, and
        # water from its elbow has run beside it for years.
        x = np.abs(s+1.78); on = np.exp(-(x/.055)**4)
        wear = np.maximum(wear,on*(.62+.34*np.exp(-((y-1.02)/.30)**2))*(y<2.80)); dirt = np.maximum(dirt,.55*np.exp(-(x/.10)**2)*(y<2.85)*p.cloud(.2,.03,1.,(.4,2.)))
        wet = run([(-1.86+r.normal()*.02,2.86,r.uniform(.6,1.)) for _ in range(10)],3.6,.05,1.,wet); dirt = run([(-1.86+r.normal()*.03,2.86,r.uniform(.6,1.)) for _ in range(12)],3.2,.035,.9,dirt)
        under = (np.abs(s)<1.55)&(y<2.72); wet = np.where(under,wet*.25,wet); wear -= .10*under
    if name=="west": wet = run([(3.62+r.normal()*.03,3.0,r.uniform(.6,1.)) for _ in range(9)],3.4,.05,1.,wet); dirt = run([(3.62+r.normal()*.05,3.0,r.uniform(.5,1.)) for _ in range(12)],3.0,.04,.8,dirt)		# A seam of the gutter leaks
    if name=="north": dirt += .18*smooth(.5,.8,p.cloud(.4,.03))*(1.-smooth(.9,1.7,y))
    a = np.clip(np.dstack([dirt,wear,rust_,wet]),0.,1.)
    return a[::-1]


def ship(path,nodes):
    """glTF. Lamps 1, 3, 4 and the porch lie in the colour, kind and metal in the
    second place on a sheet when its first number is below nought, and sky,
    lamps 0 and 2 and the windows in the third and fourth, which become CUSTOM0."""
    blob = bytearray(); views,accessors,meshes = [],[],[]
    def store(a,kind,part,norm=False,box=False,target=34962):
        a = np.ascontiguousarray(a); views.append(dict(buffer=0,byteOffset=len(blob),byteLength=a.nbytes,target=target))
        entry = dict(bufferView=len(views)-1,componentType=part,count=len(a),type=kind)
        if norm: entry["normalized"] = True
        if box: entry.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        accessors.append(entry); blob.extend(a.tobytes()); blob.extend(b"\0"*(-len(blob)%4)); return len(accessors)-1
    total = 0; half = lambda a: np.round(np.clip(a,0.,1.)*65535.).astype("<u2")
    for name,(p,n,t,uv,uv2,lamps,rest),faces,at in nodes:
        attributes = dict(POSITION=store((p-at).astype("<f4"),"VEC3",5126,box=True),NORMAL=store(n.astype("<f4"),"VEC3",5126),TANGENT=store(t.astype("<f4"),"VEC4",5126),
            TEXCOORD_0=store(uv.astype("<f4"),"VEC2",5126),TEXCOORD_1=store(uv2.astype("<f4"),"VEC2",5126),
            COLOR_0=store(np.round(np.clip(lamps,0.,1.)*255.).astype("u1"),"VEC4",5121,True),TEXCOORD_2=store(half(rest[:,:2]),"VEC2",5123,True),TEXCOORD_3=store(half(rest[:,2:]),"VEC2",5123,True))
        wide = "<u4" if len(p)>65535 else "<u2"; index = store(faces.astype(wide).reshape(-1),"SCALAR",5125 if wide=="<u4" else 5123,target=34963)
        meshes.append(dict(name=name,primitives=[dict(attributes=attributes,indices=index)])); total += len(faces); print(f"{name:12}{len(p):7} vertices{len(faces):7} triangles")
    gltf = dict(asset=dict(version="2.0",generator="Bellwether station"),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],
        nodes=[dict(name=k[0],mesh=i,translation=[float(v) for v in k[3]]) for i,k in enumerate(nodes)],meshes=meshes,buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
    meta = json.dumps(gltf,separators=(",",":")).encode(); meta += b" "*(-len(meta)%4)
    path.write_bytes(pack("<4sIIII",b"glTF",2,28+len(meta)+len(blob),len(meta),0x4E4F534A)+meta+pack("<II",len(blob),0x004E4942)+blob)
    print(path.name,round(path.stat().st_size/1e6,2),"MB,",total,"triangles")


def main():
    save = lambda a,name: Image.fromarray(a,"RGBA").save(OUT/f"station_{name}.webp",lossless=True,exact=True,quality=90,method=5)
    sheet = stuff.sheets(); print("sheet filled to",sheet.top)
    if "--keep-sheets" not in sys.argv:
        for name,make in (("clap",stuff.clapboard),("block",stuff.blocks),("board",stuff.board)):
            a,b = make(); save(a,name); save(b,name+"_relief")
        save(stuff.droplets(),"drops")
        bits = lambda a,steps=255: np.round(np.clip(a,0.,1.)*steps)*(255./steps)
        rows = 1024; assert sheet.top<=rows
        save(np.dstack([bits(sheet.colour[:rows,:,:3],127),bits(sheet.colour[:rows,:,3],31)]).round().astype(np.uint8),"sheet")
        save(np.dstack([bits(sheet.relief[:rows,:,:2],127),bits(sheet.relief[:rows,:,2],15),np.full((rows,2048),255.)]).round().astype(np.uint8),"relief")
    m = Shell(sheet)
    for name in WALLS: masonry(m,name); siding(m,name)
    print("walls",sum(len(f) for f in m.faces)); last = [0]
    def told(what):
        now = sum(len(f) for f in m.faces); print("  ",what,now-last[0]); last[0] = now
    told("walls")
    for step in (corners_,windows,eaves,gutters,spouts,clip,fittings,doorway): step(m); told(step.__name__)
    door,pane = south_door(sheet); pipe = loose(sheet)
    parts = []
    for name,mesh,at in (("Station",m,np.zeros(3)),("SouthDoor",door,np.zeros(3)),("SouthPane",pane,np.zeros(3)),("LoosePipe",pipe,HINGE)):
        (p,n,t,uv,_,data,pivot),f = mesh.arrays(); p = p+at
        mapped = pivot[:,0]>=0.; kind = data[:,0]
        # On the sheet both halves of a square are used. The upper is empty.
        uv = np.where((kind==SHEET)[:,None]|(kind==GLASS)[:,None],uv*[1.,2.],uv)
        uv2 = np.where(mapped[:,None],pivot,np.c_[-1.-kind,data[:,1]])
        cols,f = finer([p,n,t,uv,uv2,np.c_[kind,mapped]],f,1.3 if name=="Station" else .60,mapped[f].all(1))
        parts.append((name,cols,f,at))
    s = scene([(c[0],f) for _,c,f,_ in parts])
    nodes = []
    for name,cols,f,at in parts:
        p,n,t,uv,uv2,extra = cols; mapped = extra[:,1]>.5; lamps,rest = np.zeros((len(p),4)),np.zeros((len(p),4))
        key = np.c_[np.round(p*2e3),np.round(n*30)].astype(np.int64); _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True); back = back.reshape(-1)
        need = ~mapped[first]; q,k = p[first][need],n[first][need]
        L = lamps_seen(s,q+k*.002,k,10 if DRAFT else 48); o,w = sky_seen(s,q+k*.002,k,24 if DRAFT else 128)
        A,B = np.zeros((len(first),4)),np.zeros((len(first),4)); A[need] = L[:,[1,3,4,5]]; B[need] = np.c_[o,L[:,0],L[:,2],w]
        lamps,rest = A[back],B[back]; rest[mapped,0] = extra[mapped,0]/8.		# What the wall is made of
        # Weld what is alike in every respect.
        key = np.c_[np.round(p*2e4),np.round(n*400),np.round(uv*8192),np.round(uv2*8192),np.round(lamps*255),np.round(rest*255),t[:,3:]].astype(np.int64)
        _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True); f = back.reshape(-1)[f]
        f = f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
        nodes.append((name,[a[first] for a in (p,n,t,uv,uv2,lamps,rest)],f,at))
    ship(OUT/"station.glb",nodes)
    light,sky,age = wall_maps(s); r = np.random.default_rng(4)
    byte = lambda a,steps: (np.round(np.clip(a+(r.random(a.shape)-.5)*.5/steps,0.,1.)*steps)*(255./steps)).round().astype(np.uint8)
    # The walls are lit thinly from the side, and dark steps show: roots.
    sky[...,3] = np.sqrt(sky[...,3])
    save(byte(light,127),"light"); save(byte(sky,127),"sky"); save((np.round(np.clip(age,0.,1.)*31)*(255./31)).round().astype(np.uint8),"age")
    size = sum(q.stat().st_size for q in OUT.glob("station*") if q.suffix in (".webp",".glb")); print("all together",round(size/1e6,2),"MB")


if __name__=="__main__": main()
