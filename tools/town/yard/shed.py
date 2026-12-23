"""The inside of the medics' shed, in the metres of the yard.

    /opt/ven/bin/python tools/town/yard/shed.py            everything (about 10 minutes)
    /opt/ven/bin/python tools/town/yard/shed.py --draft    little light, to look at the model

Writes game/town/yard/

    shed.glb            Shed        walls, roof, floor and all that stands still
                        ShedBack    the inner side of the door, at its hinge
                        Bottle1..3  oxygen, each with its foot at the origin
                        Strap       round bottle 2, and Hanging once she is gone
                        Drop        what falls through the seam
    shed_sheet.webp     colour and roughness        shed_relief.webp    slopes, cavity, water
    shed_grain.webp     close grain                 shed_light.webp     traced light:
        light thrown back (root), the lantern as each place sees it, the same
        without bottle 2, and how open the place is

The lantern is traced once, for one lamp of brightness 1. shed.gdshader has its
colour. Then: godot --headless --path game --import
"""
import sys
from pathlib import Path
import numpy as np
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve()
sys.path[:0] = [str(HERE.parent),str(HERE.parents[2]/"storm")]
import shed_paint
from shed_paint import FLOOR,PITCH,PUDDLE,ROUND,STEEL,TALL
from box_south import EAST,FLAT,HINGE,NORTH,UNDER,UPRIGHT,WEST,rows_of,hang
import lot_kit
from lot_kit import mix,smooth,turn,unit,upright
from car_shop import Shadow,Works,fold_normals,ship,skin,thin
from box_0188 import Loose,corners,unfold
from PIL import Image

OUT = HERE.parents[3]/"game"/"town"/"yard"
DRAFT = "--draft" in sys.argv
SIZE = 1024 if DRAFT else 2048
UP = np.array([0.,1.,0.])
SOUTH = np.eye(3)
F = -.25
LOW,HIGH = np.array([-4.86,F,11.36]),np.array([-2.70,2.42,14.52])		# ground.gd
DOOR = -3.664
ROOF = 2.505
LAMP = np.array([-3.215,.690,14.080])		# Middle of the globe.
GLOBE,HALF = .031,.040
PLAIN_,LIT,WATER = 0.,.25,.5
CORNER = np.array([-4.88,0.,14.56])			# South-west corner of the floor's patch.
SEAM = CORNER+[PUDDLE[0],0.,-PUDDLE[1]]


class Room:
    def __init__(self,sheet):
        self.sheet = sheet
        self.nodes = {}
        self.weight = {}
        self.use("Shed")

    def use(self,name,at=(0.,0.,0.)):
        if name not in self.nodes: self.nodes[name] = (Works(self.sheet),np.asarray(at,float)); self.weight[name] = []
        self.name = name; self.m = self.nodes[name][0]
        return self.m

    def lit(self,much):
        """How finely everything since the last call is lit."""
        w = self.weight[self.name]; done = sum(map(len,w)); w.append(np.full(self.m.count-done,much))

    def kind(self,what=PLAIN_,metal=0.,tone=(1.,1.,1.)): self.m.data,self.m.tone = (what,metal),tone

    # Shapes that the shop does not have.
    def sheeting(self,start,along,out,wide,name="steel",up=UP,tall=2.75,hole=None,shift=0.):
        """Ribbed steel from behind. Out is where the ribs go, away from the eye."""
        m = self.m
        start,along,out,up = (np.asarray(a,float) for a in (start,along,out,up))
        cut = [(0.,0.)]
        for k in np.arange(.06,wide-.05,PITCH): cut += [(k-.034,0.),(k-.018,.030),(k+.018,.030),(k+.034,0.),(k+.108,0.),(k+.118,.006),(k+.128,0.)]
        cut = np.array([c for c in cut if c[0]<wide]+[(wide,0.)])
        more = [k for k in ([*hole[:2]] if hole else [])+[(i*STEEL[0]-shift) for i in range(1,4)] if 0.<k<wide and np.abs(cut[:,0]-k).min()>1e-4]
        if more: cut = np.vstack([cut,np.c_[more,np.interp(more,cut[:,0],cut[:,1])]]); cut = cut[np.argsort(cut[:,0],kind="stable")]
        for (a,h),(b,g) in zip(cut[:-1],cut[1:]):
            n = -unit(out*(b-a)-along*(g-h)); mid = (a+b)*.5
            for foot,head in ((0.,hole[2]),(hole[3],tall)) if hole and hole[0]<mid<hole[1] else ((0.,tall),):
                rows = np.linspace(foot,head,2)
                p = np.stack([np.stack([start+along*x+out*y+up*r for r in rows]) for x,y in ((a,h),(b,g))])
                base = np.floor((mid+shift)/STEEL[0]); u = np.array([a,b])+shift-base*STEEL[0]
                u = np.clip(u/STEEL[0],.001,.999); u = u if base%2==0 else 1.-u
                uv = m.sheet.at(name,np.repeat(u[:,None],2,1),np.repeat(rows[None]/2.75,2,0).clip(.002,.998))
                m._quads(p,np.broadcast_to(n,p.shape),np.broadcast_to(along,p.shape),uv)

    def plank(self,a,b,wide,thick,face,name="stud",shift=None,bevel=.003):
        """Lumber from a to b. Face is where its broad side looks."""
        a,b = np.asarray(a,float),np.asarray(b,float); far = np.linalg.norm(b-a); d = (b-a)/far; n = unit(np.asarray(face,float))
        rng = np.random.default_rng(int(abs(a@[131.,57.,977.]+b@[13.,71.,29.])*100))
        room = max(0.,1.-far/2.72); u0 = rng.random()*room if shift is None else shift; v0 = rng.random()*max(0.,1.-wide/.20)
        self.m.slab((a+b)*.5,(far,wide,thick),(name,(u0,min(1.,u0+far/2.72)),(v0,min(1.,v0+wide/.20))),axes=[d,np.cross(n,d),n],bevel=bevel)

    def ribbon(self,line,out,wide,name="webbing",thick=.0018,side=UP):
        """A strap along a line, with two faces. Out is its outer side at each point."""
        m = self.m
        q,o = np.asarray(line,float),unit(np.asarray(out,float)); side = np.asarray(side,float)
        way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; u = np.clip(way/.62,0.,.999)
        t = unit(np.gradient(q,axis=0)); across = unit(np.cross(o,t)); across *= np.sign((across@side))[:,None]+1e-9
        across = unit(across)
        for s in (1.,-1.):
            p = np.stack([q-across*wide*.5+o*s*thick*.5,q+across*wide*.5+o*s*thick*.5])
            m._quads(p,np.repeat((o*s)[None],2,0),np.repeat(t[None],2,0),m.sheet.at(name,np.repeat(u[None],2,0),np.array([[.02],[.98]])*np.ones(len(q))))

    def clay(self,f,low,high,step,want,name,place):
        p,k = skin(f,low,high,step); p,k = thin(p,k,want,f)
        self.m.lay(p,k,fold_normals(p,k,f),name,place)

    def carton(self,at,size,yaw,name,back="plain"):
        w,h,d = size; m = self.m
        axes = turn(yaw); at = np.asarray(at,float)+UP*h*.5
        m.slab(at,(w,h,d),name,back,axes=axes,bevel=.0025)
        # The side and top of a slab stretch the margin of its front: skins of plain board over them.
        for n,(l,t) in ((axes[0],(d,h)),(-axes[0],(d,h))): m.slab(at+n*w*.5,(l-.004,t-.004,.0012),(back,(.05,.05+min(.9,l/.30)),(.05,.05+min(.9,t/.20))),axes=[np.cross(UP,n),UP,n],bevel=.0004)
        m.slab(at+UP*h*.5,(w-.004,d-.004,.0012),(back,(.02,.02+min(.95,w/.30)),(.1,.1+min(.9,d/.20))),axes=[axes[0],-axes[2],UP],bevel=.0004)
        self.m.slab(at+UP*(h*.5+.0010),(w-.002,.048,.0006),("webbing",(.1,.5),(.3,.7)),axes=[axes[0],-axes[2],UP],bevel=.0002)

    # The room.
    def shell(self):
        m = self.m
        self.kind(metal=.55)
        x0,x1,z0,z1 = -4.945,-2.617,11.2850,14.605
        y0 = F-.02; tall = ROOF-y0
        a = 2.6115
        hole = (-a-(DOOR+.505),-a-(DOOR-.505),-.225-y0,1.985-y0)
        self.sheeting((-a,y0,z0),(-1.,0.,0.),(0.,0.,-1.),-a-x0,hole=hole,tall=tall)
        self.sheeting((x1,y0,14.9005),(0.,0.,-1.),(1.,0.,0.),14.9005-z0,tall=tall,shift=.9)
        self.sheeting((x0,y0,z1),(1.,0.,0.),(0.,0.,1.),x1-x0,tall=tall,shift=.45)
        self.sheeting((x0,y0,z0),(0.,0.,1.),(-1.,0.,0.),z1-z0,tall=tall,shift=1.3)
        # The roof runs from north to south. Its lap lies over the puddle.
        lap = 5*PITCH+.012; start = SEAM[0]-lap+STEEL[0]
        self.sheeting((x0,ROOF,z0-.02),(1.,0.,0.),UP,x1-x0+.02,up=(0.,0.,1.),tall=z1-z0+.04,shift=(x0-(SEAM[0]-lap))%(2*STEEL[0]))
        self.lit(1.)
        self.kind()
        # Studs, girts between them, plates, and rafters under the roof.
        for x in (-4.835,-4.205,DOOR+.541,-2.724): self.plank((x,F,11.330),(x,ROOF,11.330),.038,.060,(0.,0.,1.))
        for x in (-4.835,-4.23,-3.62,-3.01,-2.724): self.plank((x,F,14.552),(x,ROOF,14.552),.038,.064,(0.,0.,-1.))
        for z in (11.98,12.59,13.20,13.81,14.42):
            self.plank((-2.668,F,z),(-2.668,ROOF,z),.038,.064,(-1.,0.,0.)); self.plank((-4.894,F,z),(-4.894,ROOF,z),.038,.068,(1.,0.,0.))
        zs = [11.36,11.98,12.59,13.20,13.81,14.42]
        for y in (.37,1.37):
            for k,(a_,b_) in enumerate(zip(zs[:-1],zs[1:])):
                self.plank((-2.655,y+.02*(k%2),a_+.02),(-2.655,y+.02*(k%2),b_-.02),.064,.036,(-1.,0.,0.)); self.plank((-4.915,y-.015*(k%2),a_+.02),(-4.915,y-.015*(k%2),b_-.02),.064,.036,(1.,0.,0.))
            xs = [-4.835,-4.23,-3.62,-3.01,-2.724]
            for a_,b_ in zip(xs[:-1],xs[1:]): self.plank((a_+.019,y,14.572),(b_-.019,y,14.572),.064,.036,(0.,0.,-1.))
            self.plank((-4.816,y,11.312),(-4.224,y,11.312),.064,.036,(0.,0.,1.)); self.plank((DOOR+.56,y,11.312),(-2.743,y,11.312),.064,.036,(0.,0.,1.))
        self.plank((-4.186,2.045,11.325),(DOOR+.522,2.045,11.325),.089,.060,(0.,0.,1.))
        self.plank((DOOR,2.09,11.325),(DOOR,ROOF,11.325),.038,.060,(0.,0.,1.))
        for a_,b_,n in (((-2.668,F+.019,11.36),(-2.668,F+.019,14.52),(-1.,0.,0.)),((-4.894,F+.019,11.36),(-4.894,F+.019,14.52),(1.,0.,0.)),((-4.86,F+.019,14.552),(-2.70,F+.019,14.552),(0.,0.,-1.)),((-4.86,F+.019,11.330),(-4.224,F+.019,11.330),(0.,0.,1.)),((DOOR+.56,F+.019,11.330),(-2.70,F+.019,11.330),(0.,0.,1.))): self.plank(a_,b_,.038,.072,n,"rafter")
        for z in (11.62,12.23,12.84,13.45,14.06): self.plank((x0+.02,2.4625,z),(x1-.02,2.4625,z),.085,.038,(0.,0.,-1.),"rafter")
        # The box of the door and the plate that is trodden on.
        for s in (-1.,1.): self.plank((DOOR+s*.5105,F,11.311),(DOOR+s*.5105,2.0,11.311),.098,.019,(-s,0.,0.),bevel=.002)
        self.plank((DOOR-.50,1.9905,11.311),(DOOR+.50,1.9905,11.311),.098,.019,(0.,-1.,0.),bevel=.002)
        self.lit(1.)
        self.kind(metal=.6); m.slab((DOOR,-.2375,11.313),(.998,.110,.024),("zinc",(.02,.98),(.1,.6)),axes=FLAT,bevel=.005)
        for x in (-.42,0.,.42): m.pipe([(DOOR+x,-.226,11.313),(DOOR+x,-.2245,11.313)],.006,"iron",8)
        # Screws that came through between the studs.
        rng = np.random.default_rng(5)
        self.kind(metal=.4)
        for y in (.37,1.37):
            for k in np.arange(.06,3.2,PITCH*2): z = 14.9005-k; m.pipe([(-2.638,y+rng.normal()*.01+.045,z),(-2.638-.016,y+.045,z)],.0022,"iron",4) if 11.4<z<14.5 else None
        self.lit(1.)
        # The louvre outside is blanked off with a plate. It would show between the ribs.
        self.kind(metal=.5); m.slab((-2.6285,.945,12.55),(1.19,1.56,.005),("zinc",(.02,.98),(.02,.98)),axes=WEST,bevel=.001)
        for y in np.linspace(.20,1.69,5):
            for z in (11.985,13.115): m.bolt((-2.6312,y,z),(-1.,0.,0.),.0075,.005,"iron",.010)
        self.lit(1.); self.kind()
        # The floor lies on its own patch.
        self.kind()
        a,b,c,d = CORNER[0]+.02,-2.69,11.27,14.585
        x,z = np.array([[a,b],[a,b]]),np.array([[d,d],[c,c]]); p = np.stack([x,np.full((2,2),F),z],-1)
        m._quads(p,np.broadcast_to(UP,p.shape),np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("floor",(x-CORNER[0])/FLOOR[0],((CORNER[2]-z)/FLOOR[1]).clip(.003,1.)))
        self.lit(1.7)

    def rack(self):
        m = self.m
        # A back of ply, two boards that are cut out for the bottles, posts, and a kerb.
        m.slab((-3.78,F+.51,14.505),(1.46,.94,.014),("ply",(0.,1.),(0.,1.)),axes=NORTH,bevel=.002)
        def scallop(y,thick,front):
            xs = np.unique(np.r_[np.linspace(-4.50,-3.36,3),*[c+np.sin(np.linspace(-1.35,1.35,15))*.0605 for c in (-4.30,-3.94,-3.58)]])
            z = np.full(len(xs),front)
            for c in (-4.30,-3.94,-3.58): k = np.abs(xs-c)<.0604; z[k] = np.maximum(front,14.28+np.sqrt(np.maximum(0.,.0605**2-(xs[k]-c)**2)))
            for s in (1.,-1.):
                p = np.stack([np.stack([xs,np.full_like(xs,y+s*thick*.5),z],-1),np.stack([xs,np.full_like(xs,y+s*thick*.5),np.full_like(xs,14.499)],-1)])
                m._quads(p,np.broadcast_to(UP*s,p.shape),np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("ply",np.clip((p[...,0]+4.52)/1.42,0.,1.),np.clip((14.52-p[...,2])/.38,0.,1.)))
            for i in range(len(xs)-1):
                a,b = np.array([xs[i],0.,z[i]]),np.array([xs[i+1],0.,z[i+1]]); d = unit(b-a); n = np.cross(UP,d); n *= -1. if n[2]>0. else 1.
                p = np.stack([np.stack([a,b])+UP*(y-thick*.5),np.stack([a,b])+UP*(y+thick*.5)])
                m._quads(p,np.broadcast_to(n,p.shape),np.broadcast_to(d,p.shape),m.sheet.at("stud",np.clip((p[...,0]+4.52)/2.72+.3,0.,1.),np.array([[.3,.3],[.4,.4]])))
        scallop(F+.215,.019,14.262); scallop(F+.560,.019,14.262)
        for x in (-4.52,-3.342): self.plank((x,F,14.375),(x,F+.70 if x<-4. else F+1.16,14.375),.228 if x<-4. else .080,.036,(1. if x<-4. else 1.,0.,0.))
        self.plank((-4.50,F+.0195,14.150),(-3.36,F+.0195,14.150),.038,.036,(0.,0.,-1.),"rafter")
        # The bay beside it: a deck with the bag, and an arm with the lantern.
        self.plank((-3.05,F,14.375),(-3.05,F+.46,14.375),.228,.036,(1.,0.,0.))
        m.slab((-3.19,F+.468,14.36),(.33,.28,.019),("ply",(.2,.44),(.05,.8)),axes=FLAT,bevel=.002)
        self.plank((-3.342,F+1.115,14.46),(-3.342,F+1.115,14.00),.060,.034,(1.,0.,0.))
        self.lit(1.4)
        self.kind(metal=.4)
        hook = np.array([-3.215,F+1.105,LAMP[2]])
        m.pipe([(-3.36,F+1.105,LAMP[2]),(-3.24,F+1.105,LAMP[2]),hook+[.012,-.006,0.],hook+[.020,-.024,0.],hook+[.008,-.036,0.],hook+[-.008,-.030,0.]],.0036,"iron",7)
        # Bolts at the front of the upper board, where the straps are held.
        for c in (-4.30,-3.94,-3.58):
            for s in (-1.,1.): m.pipe([(c+s*.092,F+.560,14.266),(c+s*.092,F+.560,14.248)],.008,"zinc",8); m.pipe([(c+s*.092,F+.560,14.2495),(c+s*.092,F+.560,14.247)],.013,"zinc",10)
        self.lit(1.2); self.kind()
        for k in (1,3): self.strap(k)
        # A plate over it all.
        m.slab((-3.93,F+1.075,14.516),(.62,.115,.0018),"sign","iron",axes=turn(0.,0.,.008)@NORTH,bevel=.0005)
        self.lit(1.6)

    def strap(self,which):
        c = -4.30+.36*(which-1); y = F+.560; r = .0568
        a = np.linspace(-1.32,1.32,17)
        arc = np.stack([c+np.sin(a)*r,np.full(17,y),14.28-np.cos(a)*r],-1); n = np.stack([np.sin(a),0.*a,-np.cos(a)],-1)
        line = np.vstack([[c-.092,y,14.2475],[c-.070,y,14.2530],arc,[c+.070,y,14.2530],[c+.092,y,14.2475]])
        out = np.vstack([[0.,0.,-1.],[-.5,0.,-1.],n,[.5,0.,-1.],[0.,0.,-1.]])
        line[:,1] += np.linspace(.004,-.006,len(line))
        self.ribbon(line,out,.038)
        self.kind(metal=.6); q = np.array([c+.030,y-.002,14.28-.0535]); d = unit(np.array([np.cos(.55),0.,np.sin(.55)])); o = np.array([np.sin(.55),0.,-np.cos(.55)])
        self.m.slab(q+o*.004,(.030,.048,.0034),"chrome",axes=[-d,UP,o],bevel=.001); self.kind()
        self.lit(2.)

    def hanging(self):
        """The strap of the one she took, on its left bolt."""
        c = -3.94; y = F+.560
        t = np.linspace(0.,1.,18)
        line = np.stack([c-.092+.012*np.sin(t*5.)*t,y-.41*t+.010*(1.-t),14.2465-.010*np.sin(t*3.1)-.018*np.sin(t*7.)*t],-1)
        out = np.stack([.75*np.sin(t*2.6),0.*t,-np.cos(t*1.9)],-1)
        self.ribbon(line,out,.038,side=(1.,0.,0.))
        self.kind(metal=.6); self.m.slab(line[-1]+[0.,.006,-.003],(.048,.030,.0034),"chrome",axes=turn(-.9)@NORTH,bevel=.001); self.kind()
        self.lit(1.6)

    def bottle(self,k):
        at = np.array([-4.30+.36*(k-1),F,14.28])
        m = self.use("Bottle%d" % k,at)
        name = "bottle%d" % k
        yaw = (.16,-.10,.34)[k-1]
        m.pose(at,turn(yaw))
        self.kind(metal=.12)
        r = .0555
        body = [(.030,.010),(.043,.0035),(.0505,.004),(.0540,.0085),(r,.018),(r,.30),(r,.560),(.0548,.585),(.0520,.612),(.0465,.637),(.0385,.657),(.0290,.671),(.0215,.678)]
        m.lathe(body,name,30,v=[.0,.0,.004,.012,.026,.43,.80,.836,.874,.91,.94,.965,.985],hard=.2)
        m.lathe([(.001,.012),(.030,.010)],"iron",14)
        # Neck ring, valve body, the flat post with its two pin holes, key stem on top.
        self.kind(metal=.55); m.lathe([(.0235,.672),(.0245,.676),(.0245,.692),(.0225,.696),(.015,.697)],"iron",18)
        self.kind(metal=.85)
        m.lathe([(.0150,.694),(.0165,.700),(.0165,.712),(.0125,.716)],"brass",16)
        m.slab((0.,.753,0.),(.0245,.076,.0290),("chrome",(.1,.5),(.1,.9)),axes=NORTH,bevel=.0028)
        m.lathe([(.0110,.789),(.0112,.797),(.0075,.801),(.0060,.803)],"chrome",12)
        m.slab((0.,.8125,0.),(.0068,.022,.0068),("chrome",(.1,.2),(.1,.3)),bevel=.0012)
        for y,s in ((.768,.0036),(.738,.0018),(.731,.0018)): self.kind(tone=(.12,.12,.12)); m.pipe([(0.,y,-.0143),(0.,y,-.01475)],s,"black",9); self.kind(metal=.85)
        m.pipe([(0.,.768,-.0140),(0.,.768,-.0155)],.0072,"brass",12,caps=False)
        m.pipe([(.0122,.750,0.),(.0175,.750,0.)],.0058,"brass",6); m.pipe([(-.0122,.742,0.),(-.0150,.742,0.)],.0042,"brass",8)
        self.kind()
        if k!=2:		# The plastic cap somebody has put back on, and the key on its chain.
            m.lathe([(.0085,.812),(.0092,.818),(.0088,.836),(.0050,.840),(.001,.8405)],"red" if k==3 else "white",12)
        else:
            self.kind(metal=.7); m.slab((.004,.826,.012),(.010,.0050,.060),"chrome",bevel=.0012); m.pipe([(.004,.826,.040),(.004,.829,.040)],.009,"chrome",10)
        # A paper tag on a wire round the neck.
        self.kind(metal=.4); a = np.linspace(0.,2*np.pi,17); m.pipe(np.stack([np.cos(a)*.0190,.700+.003*np.sin(a*2.),np.sin(a)*.0190],-1),.0008,"iron",3,caps=False)
        self.kind(); m.slab((.018,.664,-.0465),(.034,.058,.0006),("roller",(.05,.40),(.18,.98)) if k==2 else ("gauze",(.02,.30),(.05,.55)),"plain",axes=turn(.18,-.70 if k==2 else -.62,.10*k-.2)@NORTH,bevel=.0002)
        m.pose()
        self.lit(2.6 if k==2 else 2.3)
        self.use("Shed")

    def lantern(self):
        """A globe lantern with four dry cells, on its bail."""
        m = self.m
        m.pose(LAMP,turn(.45))
        self.kind(metal=.0)
        m.lathe([(.001,-.178),(.040,-.178),(.046,-.174),(.047,-.165),(.047,-.078),(.045,-.070),(.040,-.064),(.036,-.050),(.034,-.044),(.020,-.043)],"lantern",28,v=[0.,.02,.05,.10,.90,.95,.97,.98,.99,1.],hard=.55)
        m.pipe([(0.,-.120,-.046),(0.,-.120,-.052)],.0085,"black",12)
        m.lathe([(.020,.043),(.034,.044),(.037,.050),(.038,.058),(.034,.070),(.022,.082),(.010,.087),(.001,.088)],"lantern",26,v=[.8,.82,.85,.88,.92,.95,.98,1.],hard=.4)
        # Four wires guard the globe, and the bail goes over the cap.
        self.kind(metal=.7)
        for a in np.arange(4)*np.pi*.5+.5: c,s = np.cos(a),np.sin(a); m.pipe([(c*.036,-.048,s*.036),(c*.0375,0.,s*.0375),(c*.036,.050,s*.036)],.0014,"chrome",5,caps=False)
        m.pipe([(.039,.052,0.),(.044,.060,0.),(.040,.105,0.),(.018,.140,0.),(0.,.146,0.),(-.018,.140,0.),(-.040,.105,0.),(-.044,.060,0.),(-.039,.052,0.)],.0017,"chrome",6)
        self.kind(); self.lit(1.4)
        self.start = m.count
        self.kind(LIT); m.lathe([(.019,-.043),(GLOBE-.002,-.040),(GLOBE,-.034),(GLOBE,.034),(GLOBE-.002,.040),(.019,.043)],"glass",24,hard=.3)
        self.kind(); m.pose(); self.lit(.3)

    def shelves(self):
        """Slotted angle and four decks against the west wall."""
        m = self.m
        x0,x1,za,zb = -4.852,-4.560,12.42,13.72
        self.kind(metal=.15)
        for x,sx in ((x0,1.),(x1,-1.)):
            for z,sz in ((za,1.),(zb,-1.)):
                m.slab((x+sx*.019,F+.81,z),(1.62,.038,.0025),("angle",(0.,1.),(.5,1.)),axes=[UP,[-sz*1.,0.,0.],[0.,0.,-sz]] if sz>0 else [UP,[1.,0.,0.],[0.,0.,1.]],bevel=.0006)
                m.slab((x,F+.81,z+sz*.019),(1.62,.038,.0025),("angle",(0.,1.),(.0,.5)),axes=[UP,[0.,0.,-sx],[-sx,0.,0.]],bevel=.0006)
        self.decks = [F+y for y in (.10,.52,.94,1.40)]
        for y in self.decks:
            self.kind(); m.slab(((x0+x1)*.5,y,(za+zb)*.5),(zb-za-.01,x1-x0-.008,.015),("ply",(.02,.93),(.1,.85)),axes=[[0.,0.,-1.],[-1.,0.,0.],UP],bevel=.0015)
            self.kind(metal=.15)
            for x,n in ((x1+.0015,EAST),): m.slab((x,y-.004,(za+zb)*.5),(zb-za,.036,.0022),("angle",(.05,.85),(.0,.5)),axes=n,bevel=.0006)
            for z in (za+.02,zb-.02): self.kind(metal=.5); m.bolt((x1+.0026,y-.004,z),(1.,0.,0.),.0070,.005,"zinc",.010); self.kind(metal=.15)
        self.lit(1.3); self.kind()
        d = [y+.0078 for y in self.decks]
        # What stands on them. The front of a carton looks east.
        e = np.pi*.5
        for y,z,s,yaw,name in ((d[3],13.52,(.30,.17,.22),e+.07,"sling"),(d[3],13.17,(.30,.17,.22),e-.05,"sling"),(d[2],13.57,(.26,.15,.20),e+.03,"gauze"),(d[2],13.28,(.26,.15,.20),e-.09,"gauze"),(d[2]+.1525,13.545,(.26,.15,.20),e+.14,"gauze"),
            (d[2],12.98,(.24,.13,.18),e+.05,"roller"),(d[2]+.1325,12.99,(.24,.13,.18),e-.06,"roller"),(d[1],13.50,(.34,.24,.26),e+.02,"plain"),(d[0],12.68,(.38,.26,.27),e-.04,"plain")):
            self.carton((-4.715,y,z),s,yaw,name)
        self.lit(1.9)
        # Splints in two sizes, laid like firewood and tied.
        rng = np.random.default_rng(9)
        for i in range(11):
            col,row = i%4,i//4; long = .52 if i%3 else .60
            m.slab((-4.785+col*.068+(row%2)*.030,d[1]+.010+row*.0205,12.86+rng.normal()*.012),(long,.064,.0185),"splint",axes=np.array([[0.,0.,-1.],[-1.,0.,0.],[0.,1.,0.]])@turn(rng.normal()*.03),bevel=.005)
        for z in (12.70,13.02):
            pts = [(-4.60+.012,d[1]+.002),(-4.548,d[1]+.030),(-4.560,d[1]+.052),(-4.62,d[1]+.066),(-4.75,d[1]+.066),(-4.82,d[1]+.055)]
            self.ribbon([(x,y,z) for x,y in pts],[(.3,-1.,0.),(1.,.0,0.),(.8,.6,0.),(.2,1.,0.),(0.,1.,0.),(-.6,1.,0.)],.030,side=(0.,0.,1.))
        self.lit(1.4)
        # Hard hat on the top deck, brim to the room.
        old = m.within((-4.690,d[3]+.004,12.76),turn(np.pi*.5+.35))
        dome = lambda q: q*np.array([.92,1.,1.16])
        m.lathe([(.108,.05),(.113,.006),(.128,.004),(.131,.007),(.128,.010),(.117,.016),(.115,.050),(.108,.088),(.090,.119),(.062,.139),(.030,.1485),(.001,.150)],"hat",30,shape=dome,hard=.2,across=.30)
        for s in (-.030,0.,.030): a = np.linspace(-1.05,1.05,11); m.pipe(np.stack([np.full(11,s),.032+np.cos(a)*(.119-abs(s)*.22),np.sin(a)*.122],-1),np.sin(np.linspace(.15,np.pi-.15,11))*.0065,"hat",7,caps=False)
        th = np.linspace(-.85,.85,9)		# Peak
        P = np.stack([np.stack([np.sin(th)*r*.92,np.full(9,y),np.cos(th)*r*1.16],-1) for r,y in ((.116,.014),(.150,.004))]); m._quads(P,np.broadcast_to([0.,1.,.2],P.shape),np.broadcast_to([1.,0.,0.],P.shape),m.sheet.at("hat",.5+P[...,0]/.34,.5-P[...,2]/.36)); P2 = P-[0.,.003,0.]; m._quads(P2,np.broadcast_to([0.,-1.,0.],P.shape),np.broadcast_to([1.,0.,0.],P.shape),m.sheet.at("hat",.5+P[...,0]/.34,.5-P[...,2]/.36))
        m.frame = old; self.lit(1.6)

    def bag(self):
        c = np.array([-3.195,F+.478+.118,14.370])
        def f(p):
            q = np.abs(p-c)/[.150,.118,.112]; e = 5.
            return ((q**e).sum(-1)**(1./e)-1.)*.112-.004*np.sin(p[:,0]*31.+1.)*np.sin(p[:,1]*27.+p[:,2]*19.)
        def place(q):
            q3 = q.reshape(-1,3,3); n = np.abs(np.cross(q3[:,1]-q3[:,0],q3[:,2]-q3[:,0])); side = n.argmax(1)
            u,v = .5-(q3[...,0]-c[0])/.60,.02+(q3[...,1]-c[1]+.125)/.27
            u = np.where(side[:,None]==0,.80+(q3[...,2]-c[2])/.60,u); v = np.where(side[:,None]==1,.78+(q3[...,2]-c[2])/.60*.5-.02,v)
            return u.reshape(-1),np.clip(v,0.,.99).reshape(-1)
        self.clay(f,c-.17,c+.17,.010,1100,"bag",place)
        for s in (-1.,1.):
            t = np.linspace(-1.,1.,13); arc = np.stack([c[0]+t*.075,c[1]+.105+.050*(1.-t**4),c[2]+s*(.060-.030*(1.-t*t))],-1)
            o = np.stack([t*1.6,1.-t*t+.15,s*(.5+0.*t)],-1); self.ribbon(arc,o,.028,side=(0.,0.,1.))
        self.lit(1.6)

    def stretcher(self):
        """Army pattern: two poles, duck between them, folded and strapped. It
        leans in the corner by the rack."""
        m = self.m
        foot,head = np.array([-2.840,F+.004,13.86]),np.array([-2.755,F+2.10,13.93]); d = unit(head-foot); s = unit(np.cross(d,[-1.,0.,0.])); n = np.cross(s,d)
        far = np.linalg.norm(head-foot)
        for k in (-1.,1.): m.slab((foot+head)*.5+s*k*.047,(far,.034,.034),("stud",(.0,.77),(.3+.2*k,.47+.2*k)),axes=[d,np.cross(n,d),n],bevel=.008)
        t = np.linspace(.13,.87,15); rng = np.random.default_rng(3)
        for k,(w,h,o) in enumerate(((.050,.030,.030),(.040,.026,.055))):
            line = foot+np.outer(t*far,d)+n*o+s*(rng.normal(size=15)*.004)[:,None]; self.fold(line,s,n,w,h,t,k)
        for q in (.24,.52,.79):
            c = foot+d*q*far+n*.026; a = np.linspace(0.,2*np.pi,25); line = c+np.outer(np.sign(np.cos(a))*np.abs(np.cos(a))**.6*.071,s)+np.outer(np.sign(np.sin(a))*np.abs(np.sin(a))**.6*.058,n)
            self.ribbon(line,np.outer(np.cos(a)/.071,s)+np.outer(np.sin(a)/.058,n),.030,side=d)
            self.kind(metal=.6); m.slab(c+n*.0600,(.040,.036,.003),"iron",axes=np.array([s,d,np.cross(s,d)]),bevel=.001); self.kind()
        self.kind(metal=.4)
        for q in (.10,.90):
            for k in (-1.,1.): c = foot+d*q*far+s*k*.047; m.pipe([c-n*.020,c-n*.045+d*.03,c-n*.045-d*.03,c-n*.020-d*.005],.004,"iron",6)
        self.kind(); self.lit(1.3)

    def fold(self,line,s,n,w,h,t,k):
        a = np.linspace(0.,2*np.pi,21); m = self.m
        end = np.minimum(1.,np.sin(np.pi*np.linspace(.04,.96,len(t)))*2.6)
        wave = 1.+.05*np.sin(a*5.+k)+.04*np.sin(a*3.+2.)
        r = (end*(1.+.07*np.sin(t*37.+k*2.)))[:,None]*wave[None]
        p = line[:,None]+(r*np.cos(a)*w)[...,None]*s+(r*np.sin(a)*h)[...,None]*n
        N = m._normals(p,True); mid = (np.cos(a)/w)[:,None]*s+(np.sin(a)/h)[:,None]*n; N = N*np.sign((N*mid[None]).sum(-1,keepdims=True)+1e-9)
        m._quads(p,N,np.broadcast_to(unit(line[-1]-line[0]),p.shape),m.sheet.at("duck",np.repeat(np.linspace(.02,.98,len(t))[:,None],21,1),np.repeat((1.-np.abs(a/np.pi-1.))[None],len(t),0)))

    def things(self):
        m = self.m
        # The board leans on the east wall, letters to the room.
        foot = np.array([-2.862,F,13.02]); head = np.array([-2.722,F+1.815,13.05]); d = unit(head-foot); s = unit(np.cross(d,[-1.,0.,0.])); n = np.cross(d,s)*-1.; n = n if n[0]<0. else -n
        m.slab((foot+head)*.5,(1.83,.41,.018),"board",axes=[d,np.cross(n,d),n],bevel=.005)
        for q in (.17,.62):		# Two belts rolled round it
            c = foot+d*q*1.83; line = [c+s*x+n*y for x,y in ((-.212,-.010),(-.212,.0115),(-.1,.0122),(.0,.0126),(.1,.0122),(.212,.0115),(.212,-.010))]; self.ribbon(line,[-s,-s+n,n,n,n,s+n,s],.046,side=d)
            self.kind(metal=.6); m.slab(c+n*.016+s*(.05-.1*q),(.052,.056,.004),"iron",axes=np.array([s,np.cross(n,s),n]),bevel=.0012); self.kind()
        self.lit(1.5)
        # Extension cord on a hook, wound by hand.
        rng = np.random.default_rng(21); c = np.array([-2.735,1.03,12.33]); turns = 8
        self.kind()
        a = np.linspace(0.,2*np.pi*turns,turns*22+1); k = a/(2*np.pi); wob = lambda f,s_: np.interp(k,np.arange(turns+1),rng.normal(size=turns+1)*s_)
        rz,ry = .118+wob(1,.012),.190+wob(1,.014)
        line = np.stack([-.004-.030*(np.mod(k*.618,1.)),np.cos(a)*ry-.165+wob(1,.006),np.sin(a)*rz+wob(1,.008)],-1)+c
        m.pipe(line,.0050,"cord",6,caps=False)
        tail = np.array([line[-1],line[-1]+[-.012,-.10,.03],line[-1]+[-.020,-.34,.045],line[-1]+[-.012,-.58,.030]]); m.pipe(tail,.0050,"cord",6)
        m.lathe([(.001,.0),(.012,.0),(.015,.006),(.0155,.034),(.010,.050),(.0052,.056)],"black",12,shape=lambda q,o=tail[-1]:q+o-[0.,.052,0.])
        self.kind(metal=.4)
        for x in (-.004,.004): m.slab(tail[-1]+[x,-.062,0.],(.0014,.022,.006),"brass",bevel=.0004)
        m.pipe([c+[.03,.012,0.],c+[-.045,.012,0.],c+[-.056,.024,0.],c+[-.056,.040,0.]],.0045,"iron",7)
        self.kind(); m.pipe([c+[-.030,.02,-.012],c+[-.046,-.03,-.004],c+[-.030,-.06,.006]],.0032,"cord",5)
        self.lit(1.2)
        # Two cones in each other by the door, and a third that has been driven over.
        for x,z,y,lean,yaw in ((-2.905,11.66,0.,(0.,1.,0.),.12),(-2.905,11.66,.052,(.010,1.,-.012),.42)):
            m.pose((x,F+y,z),upright(lean,(np.sin(yaw),0.,np.cos(yaw))))
            m.slab((0.,.0125,0.),(.275,.275,.025),("boot",(.2,.8),(.5,.8)),axes=FLAT,bevel=.010)
            m.lathe([(.108,.024),(.102,.034),(.094,.060),(.032,.440),(.028,.452),(.022,.455),(.020,.440)],"cone",22,v=[.0,.02,.07,.93,.96,.98,1.],hard=.3)
            m.pose()
        self.lit(1.3)
        # Rubber boots, as somebody has stepped out of them.
        for x,z,yaw,fall in ((-4.715,11.60,2.75,0.),(-4.555,11.655,3.42,0.)): self.boot(np.array([x,F,z]),yaw)
        self.lit(1.4)
        # The check sheet on its board, on a nail in the stud by the door.
        c = np.array([-4.345,1.12,11.364+.006]); old = m.within(c,turn(0.,-.012,.022))
        self.kind(); m.slab((0.,0.,0.),(.230,.315,.0035),("rafter",(.2,.42),(.1,.95)),axes=SOUTH,bevel=.0012)
        m.slab((.002,-.012,.0026),(.216,.279,.0008),"check","plain",axes=turn(0.,0.,-.012),bevel=.0002)
        self.lit(3.2)
        self.kind(metal=.8); m.slab((0.,.140,.0060),(.120,.030,.0050),"chrome",axes=SOUTH,bevel=.002); m.pipe([(-.052,.128,.0085),(.052,.128,.0085)],.0042,"chrome",8); m.pipe([(-.018,.152,.007),(-.014,.170,.009),(.014,.170,.009),(.018,.152,.007)],.0016,"chrome",5)
        m.pipe([(0.,.172,-.02),(0.,.170,.016)],.0018,"iron",6); m.pipe([(0.,.170,.0155),(0.,.170,.0165)],.0040,"iron",8)
        self.kind(); m.pipe([(.050,.140,.009),(.080,.060,.011),(.090,-.060,.010),(.094,-.120,.010)],.0009,"webbing",4); m.pipe([(.094,-.118,.010),(.098,-.250,.009)],.0036,("cord"),6); m.pipe([(.098,-.250,.009),(.0985,-.262,.009)],[.0036,.0008],"stud",6)
        m.frame = old; self.lit(2.)

    def boot(self,at,yaw):
        shaft = np.array([[0.,.36,-.055],[0.,.24,-.052],[0.,.12,-.045],[0.,.07,-.040]])
        def f(p):
            q = p-0.; x,y,z = q.T
            lean = -.045-.03*np.clip(y-.1,0.,1.)
            top = np.sqrt((x/.92)**2+(z-lean)**2)-(.050+.030*smooth(.08,.33,y)-.006*np.exp(-((y-.13)/.035)**2)); top = np.maximum(top,y-.360); top = np.maximum(top,.05-y)
            zz = np.clip(z,-.060,.125); high = .062-.020*smooth(-.03,.13,zz); wide = .037+.012*smooth(-.03,.08,zz)
            foot = np.sqrt((x/wide)**2+((y-.036)/high)**2+((z-zz)/.052)**2); foot = (foot-1.)*.038
            foot = np.maximum(foot,.004-y)
            k = .030; h = np.clip(.5+.5*(foot-top)/k,0.,1.); d = foot*(1.-h)+top*h-k*h*(1.-h)
            sole = np.maximum(np.sqrt((x/(wide*1.10))**2+((z-zz)/.058)**2)-1.,0.)*.04; sole = np.maximum(sole-.0004,np.maximum(y-.022,-y))
            well = np.maximum(np.sqrt((x/.92)**2+(z-lean)**2)-(.040+.030*smooth(.08,.33,y)),.27-y)
            return np.maximum(np.minimum(d,sole),-well)
        p,k = skin(f,(-.09,-.01,-.15),(.09,.37,.20),.0055); p,k = thin(p,k,1500,f)
        n = fold_normals(p,k,f); c,s = np.cos(yaw),np.sin(yaw); R = np.array([[c,0.,-s],[0.,1.,0.],[s,0.,c]])
        q = p[k].reshape(-1,3); side = np.abs(np.repeat(n.mean(1),3,0)[:,0])>.5
        u = np.where(side,.40+q[:,2]/.46,.5+q[:,0]/.46); v = q[:,1]/.42
        self.m.put(q@R+at,n.reshape(-1,3)@R,np.broadcast_to([0.,0.,1.],q.shape),self.sheet.at("boot",np.clip(u,.01,.99),np.clip(v,.01,.99)),np.arange(len(q)).reshape(-1,3))

    def back(self):
        """The inner side of the leaf, a skin with hat sections, in the axes of the yard."""
        m = self.use("ShedBack",HINGE)
        z = HINGE[2]+.0425; x = HINGE[0]-.515; y = .885
        self.kind(metal=.15)
        m.slab((x,y,z),(.985,2.200,.003),"leaf",axes=SOUTH,bevel=.0006)
        for yy in (-.96,-.28,.40,1.02): m.slab((x,y+yy,z+.0105),(.965,.070,.020),("leaf",(.01,.99),(.55+.1*yy,.58+.1*yy)),axes=SOUTH,bevel=.005)
        for s in (-1.,1.): m.slab((x+s*.462,y,z+.0085),(.045,2.17,.016),("leaf",(.02+.4*(s>0),.065+.4*(s>0)),(.01,.99)),axes=SOUTH,bevel=.004)
        self.lit(1.3)
        self.kind(metal=.6); k = np.array([x-.430,y-.085,z])
        m.slab(k+[0.,0.,.018],(.052,.190,.004),"zinc",axes=SOUTH,bevel=.0015); m.pipe([k+[0.,.02,.018],k+[0.,.02,.052],k+[.030,.018,.064],k+[.118,.010,.062]],.0092,"zinc",8)
        for s in (-1.,1.): m.pipe([k+[0.,s*.078,.019],k+[0.,s*.078,.0225]],.0055,"iron",8)
        self.kind(); self.lit(1.6); self.use("Shed")

    def build(self):
        self.shell(); self.rack(); self.lantern(); self.shelves(); self.bag(); self.stretcher(); self.things()
        for k in (1,2,3): self.bottle(k)
        self.use("Strap"); self.strap(2)
        self.use("Hanging"); self.hanging()
        self.back()
        m = self.use("Drop"); self.kind(WATER); m.lathe([(.0002,.0095),(.0008,.0060),(.0019,.0022),(.0025,-.0006),(.0021,-.0026),(.0010,-.0037),(.0001,-.0040)],"glass",10); self.lit(.3)
        return self


# Light.
def trace(rows,sets):
    """What each place gets of the lantern, straight and thrown back."""
    p,n,uv,albedo = rows
    at,normal,owner = rows_of(p,n,uv,SIZE); on = owner>=0
    q,m,who = at[on].astype(float),normal[on],owner[on]
    print("lit places",on.sum(),"of",on.size,flush=True)
    everything = np.arange(len(p)).reshape(-1,3)
    scenes = []
    for keep in sets:
        s = Shadow(); s.add(p,everything[keep]); scenes.append((s,np.flatnonzero(keep)))
    rng = np.random.default_rng(4)
    def see(shade,rays):
        total = np.zeros(len(q))
        for i in range(rays):
            a = rng.random(len(q))*2*np.pi; h = (2.*rng.random(len(q))-1.)*HALF*.8; r = GLOBE*.62
            to = LAMP+np.stack([np.cos(a)*r,h,np.sin(a)*r],-1); d = to-q; far = np.linalg.norm(d,axis=1); d /= far[:,None]
            total += shade.clear(q+m*.0022+d*.002,d,far-.004)*((d*m).sum(1)>0.)
        return total/rays
    rays = 10 if DRAFT else 48
    first = see(scenes[0][0],rays); second = see(scenes[1][0],rays)
    d = LAMP-q; r2 = np.maximum((d*d).sum(1),.0036); direct = first*np.maximum(0.,(d*m).sum(1)/np.sqrt(r2))/r2
    corner = uv.reshape(-1,3,2); held = np.zeros((SIZE,SIZE)); thrown = np.zeros(len(q))
    shade,index = scenes[0]
    for turn_ in range(4):
        held[on] = (direct+thrown)*albedo[who]; total = np.zeros(len(q)); far = np.zeros(len(q))
        many = (8 if DRAFT else 30) if turn_<3 else (20 if DRAFT else 110)
        for _ in range(many):
            w = unit(m+unit(rng.normal(size=m.shape))*.999)
            got = shade.scene.run((q+m*.0022+w*.0015).astype(np.float32),w.astype(np.float32),output=True)
            hit = (got["geomID"]==0)&(got["tfar"]<9.); f = index[got["primID"][hit]]; a,b = got["u"][hit],got["v"][hit]
            c = corner[f,0]*(1.-a-b)[:,None]+corner[f,1]*a[:,None]+corner[f,2]*b[:,None]
            x,y = np.clip((c*SIZE).astype(int),0,SIZE-1).T; total[hit] += np.minimum(held[y,x],3.); far += np.clip(got["tfar"]/.35,0.,1.)**.7
        thrown = total/many
        if turn_<3 and not DRAFT: thrown = quiet(on,q,m,thrown,1)
        print("  turn",turn_,"mean",thrown.mean().round(4),flush=True)
    open_ = far/many
    first,second,thrown,open_ = (quiet(on,q,m,v,k) for v,k in ((first,1),(second,1),(thrown,2),(open_,2)))
    print("thrown back: 99 of 100 below",np.quantile(thrown,.99).round(3),"brightest",thrown.max().round(3))
    out = np.zeros((SIZE,SIZE,4)); out[on] = np.c_[np.sqrt(np.clip(thrown/THROWN,0.,1.)),first,second,open_]
    from scipy import ndimage
    j,i = ndimage.distance_transform_edt(~on,return_distances=False,return_indices=True)
    return out[j,i]


THROWN = 1.2			# Brightest value of the light thrown back that the picture holds.


def quiet(on,q,m,v,times):
    """Smooths what is noise: neighbours that lie side by side on one face."""
    P = np.full((SIZE,SIZE,3),1e3,np.float32); N = np.zeros((SIZE,SIZE,3),np.float32); V = np.zeros((SIZE,SIZE),np.float32)
    P[on],N[on],V[on] = q,m,v
    for t in range(times):
        total,weight = V.copy(),np.ones_like(V); s = 2**t
        for dx,dy in ((1,0),(0,1),(-1,0),(0,-1),(1,1),(-1,1),(1,-1),(-1,-1)):
            k = lambda a: np.roll(a,(dy*s,dx*s),(0,1))
            near = ((k(P)-P)**2).sum(-1); w = np.exp(-near/(.012*s)**2)*np.clip((k(N)*N).sum(-1)*4.-3.,0.,1.); total += k(V)*w; weight += w
        V = total/weight
    return V[on].astype(float)


def main():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = shed_paint.sheets()
    a = np.round(np.clip(s.colour,0.,1.)*255.).astype(np.uint8); b = np.round(np.clip(s.relief,0.,1.)*255.).astype(np.uint8)
    for name,image in (("sheet",a),("relief",b)): Image.fromarray(image,"RGBA").save(OUT/("shed_%s.webp" % name),quality=90,method=6,exact=True,alpha_quality=90)
    shed_paint.grain(OUT/"shed_grain.webp")
    room = Room(s).build()
    parts,cols,weight = [],[],[]
    for name,(m,at) in room.nodes.items():
        c = corners(m); (p0,*_),f0 = m.arrays(); area = np.linalg.norm(np.cross(p0[f0[:,1]]-p0[f0[:,0]],p0[f0[:,2]]-p0[f0[:,0]]),axis=1)
        w = np.concatenate(room.weight[name]); assert len(w)==m.count,name
        weight.append(w[f0[area>1e-9].reshape(-1)]); cols.append(c); parts += [name]*(len(c[0])//3)
        print(f"{name:10}{len(c[0])//3:7} triangles")
    p,n,t,uv,colour,data = (np.concatenate(k) for k in zip(*cols)); weight = np.concatenate(weight); parts = np.array(parts)
    print("triangles",len(p)//3)
    # Apart from each other for the unfolding, so that nothing is welded that only touches.
    order = {k:i for i,k in enumerate(room.nodes)}; away = np.repeat([order[k]*20. for k in parts],3)
    where = unfold((p+np.c_[away,away*0.,away*0.])*weight[:,None],.0014 if DRAFT else .0009)
    c = s.colour[...,:3]; lin = np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)@[.40,.52,.08]
    mid = (uv.reshape(-1,3,2)*np.array(lin.shape[::-1])).mean(1).astype(int); albedo = np.clip(lin[mid[:,1].clip(0,2047),mid[:,0].clip(0,2047)]*1.1,.01,.8)
    glows = data.reshape(-1,3,2)[:,0,0]
    solid = np.abs(glows)<.1
    one = solid&(parts!="Hanging")&(parts!="Drop"); two = solid&~np.isin(parts,("Bottle2","Strap","Drop"))
    light = trace((p,n,where*[1.,-1.]+[0.,1.],albedo),(one,two))
    Image.fromarray(np.round(np.clip(light,0.,1.)*255.).astype(np.uint8),"RGBA").save(OUT/"shed_light.webp",quality=92,method=6,exact=True,alpha_quality=92)
    nodes = []
    for name,(m,at) in room.nodes.items():
        on = np.repeat(parts==name,3)
        nodes.append((name,[("Shed",Loose(p[on]-at,n[on],t[on],uv[on],np.c_[colour[on,:3],np.ones(on.sum())],np.c_[where[on,0],1.-where[on,1]]),data[on])]))
    ship(OUT/"shed.glb",nodes)
    for name,(m,at) in room.nodes.items():
        if np.abs(at).max()>0.: hang(OUT/"shed.glb",name,at)
    for f in sorted(OUT.glob("shed*.*")):
        if f.suffix in (".glb",".webp"): print(f.name,round(f.stat().st_size/1e6,2),"MB")


if __name__=="__main__": main()
