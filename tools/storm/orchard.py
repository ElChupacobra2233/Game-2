"""Grow the two old apple trees outside dispatch. Rebuild with Python, NumPy and SciPy.

    python tools/storm/orchard.py

They were planted before the county bought the lot, last pruned about 1980 and
have had one November gale after another since. The scaffold of each tree is set
by hand, because that is what an orchardman did. The crown grows into the space
it is given (space colonisation, Runions 2007), sags under its own weight, and
then puts up water sprouts, fruiting spurs and lichen. orchard_bark.png is a
tile of their bark: two slopes, tone, and where lichen has taken hold.
orchard_twigs.png holds six sprays and two beards of lichen: the way the wood
runs, the drops on it, and how much of the pixel it covers.

orchard.glb holds two meshes. AppleRow is wood thicker than a thumb, leaves and
fruit. AppleTwigs is everything thinner: strips one joint wide that the shader
turns to the eye, so a twig is never thinner than the picture can show, and at
their ends whole sprays of last year's growth out of orchard_twigs.png.

    UV      bark u and v, or the side of a strip (0 or 1) and the way along it
    UV2     what it is, and the radius or the half width of a strip in mm
    COLOR   sway, flutter, phase of the flutter, how open to the sky it is
    NORMAL  of the surface, or the way a strip runs
"""
from pathlib import Path
from struct import pack
import json
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2]/"game"/"storm"/"orchard.glb"
BARK, STRIP, LEAF, FRUIT, DROP, LICHEN, TORN, HOLLOW, SPRAY = range(9)
STEP = .045			# Metres between joints.
THIN = .0078		# Wood below this radius is a strip.
GROUND = -.72
UP = np.array([0.,1.,0.])
# Which way is right and which way is nearer in the picture from the panes.
WINDOW = np.array([-.3,0.,-1.7])


def unit(v):
    return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1,keepdims=True))


def smooth(a,b,x):
    t = np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def mix(a,b,t):
    return a*(1.-t)+b*t


def curve(points,step=STEP,taut=.45):
    """A line through the points, at an even step. Radius goes with it. Taut
    lines run nearly straight and turn at the points, as pruned wood does."""
    p = np.asarray(points,float)
    p = np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]])
    fine = []
    for i in range(1,len(p)-2):
        t = np.linspace(0.,1.,24,endpoint=False)[:,None]
        a,b,c,d = p[i-1:i+3]
        m,n = (c-a)*(1.-taut)*.5*1.15,(d-b)*(1.-taut)*.5*1.15
        fine.append((2*t**3-3*t*t+1)*b+(t**3-2*t*t+t)*m+(3*t*t-2*t**3)*c+(t**3-t*t)*n)
    fine = np.vstack(fine+[p[-2:-1]])
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(fine[:,:3],axis=0),axis=1))]
    at = np.linspace(0.,way[-1],max(2,int(way[-1]/step)+1))
    return np.stack([np.interp(at,way,fine[:,k]) for k in range(fine.shape[1])],1)


def wander(rng,n,wave,dims=3):
    """Smooth noise along a limb, about one swing every wave joints."""
    knots = rng.normal(size=(int(n/wave)+4,dims))
    t = np.arange(n)/wave+1.
    i = t.astype(int)
    f = (t-i)[:,None]
    f = f*f*(3.-2.*f)
    return knots[i]*(1.-f)+knots[i+1]*f


class Tree:
    """Joints with their parents. Limb by limb, then twig by twig."""

    def __init__(self,root,seed):
        self.rng = np.random.default_rng(seed)
        self.seed = seed
        self.root = np.array([root[0],0.,root[1]])
        near = unit(WINDOW-self.root)
        self.near = near
        self.right = np.cross(UP,near)
        self.p, self.parent, self.r, self.bud = [],[],[],[]
        self.limbs = []
        self.cards = []		# Sprays: a joint, a way, a length.

    def world(self,q):
        q = np.asarray(q,float)
        return q[...,0:1]*self.right+q[...,1:2]*UP+q[...,2:3]*self.near

    def add(self,p,parent,r,bud):
        self.p.append(np.asarray(p,float))
        self.parent.append(parent)
        self.r.append(r)
        self.bud.append(bud)
        return len(self.p)-1

    def limb(self,knots,on=None,at=1.,gnarl=.05,bud=True):
        """Right, up, nearer and radius of a hand-set limb. It leaves another
        limb at a share of its length and takes the first knot from there."""
        k = np.asarray(knots,float)
        body = np.c_[self.world(k[:,:3]),k[:,3]]
        parent = -1
        if on is not None:
            joints = self.limbs[on]
            parent = joints[min(len(joints)-1,int(at*(len(joints)-1)))]
            body = np.vstack([np.r_[self.p[parent],min(self.r[parent]*.9,body[0,3]*1.25)],body])
        line = curve(body)
        n = len(line)
        ease = smooth(0.,min(8.,n*.3),np.arange(n))[:,None]
        # Old cuts made it turn. Every turn is a knee and not a bow.
        line[:,:3] += ease*(wander(self.rng,n,8.5)*gnarl*.55+wander(self.rng,n,3.2)*gnarl*.22)
        joints = []
        for i,row in enumerate(line):
            if i==0 and parent>=0:
                joints.append(parent)
                continue
            parent = self.add(row[:3],parent,max(.0022,row[3]),bud and i>.18*n)
            joints.append(parent)
        self.limbs.append(joints)
        return len(self.limbs)-1

    def fill(self,rooms,passes,lift=.07):
        """Grow into the rooms, each a centre, three half sizes and a share.
        Every pass is a few hungry years: first long wood, then the gaps."""
        rng = self.rng
        rooms = np.array(rooms,float)
        self.way = {}
        middle = np.array([0.,1.9,0.])
        for count,reach,crowd,rounds in passes:
            pick = rng.choice(len(rooms),size=count,p=rooms[:,6]/rooms[:,6].sum())
            ball = unit(rng.normal(size=(count,3)))*(rng.random((count,1))**(1./3.8))
            food = self.world(rooms[pick,:3]+ball*rooms[pick,3:6])
            food = food[food[:,1]>-.38]
            for _ in range(rounds):
                if len(food)<4: break
                joints = np.array(self.p)
                live = np.flatnonzero(self.bud)
                tree = cKDTree(joints[live])
                far,who = tree.query(food,distance_upper_bound=reach)
                hit = np.flatnonzero(np.isfinite(far))
                if not len(hit): break
                kids = np.bincount(np.maximum(0,self.parent),minlength=len(self.p))
                # A tip only sees what lies ahead of it. Without that it curls.
                seen = unit(food[hit]-joints[live][who[hit]])
                heading = np.array([self.way[live[k]][0] if live[k] in self.way and kids[live[k]]==0 else UP*0. for k in who[hit]])
                keep = (np.abs(heading).sum(1)==0.)|((heading*seen).sum(1)>.52)
                hit, seen = hit[keep],seen[keep]
                if not len(hit): break
                pull = np.zeros((len(live),3))
                np.add.at(pull,who[hit],seen)
                born = 0
                for g in np.unique(who[hit]):
                    i = live[g]
                    old,drift = self.way.get(i,(np.zeros(3),np.zeros(3)))
                    drift = drift*.72+rng.normal(size=3)*.20
                    away = joints[i]-middle
                    away = away/max(.4,np.linalg.norm(away))
                    # New wood carries on the way it was going. A side bud does not.
                    way = unit(unit(pull[g])*.62+old*(1.05 if kids[i]==0 else .12)+drift+away*.16+UP*lift)
                    q = joints[i]+way*STEP
                    if tree.query(q)[0]<STEP*.62: continue
                    self.way[self.add(q,i,0.,True)] = (way,drift)
                    born += 1
                if not born: break
                food = food[cKDTree(np.array(self.p)).query(food)[0]>crowd]

    def shoot(self,start,way,length,r0,r1,turn=.3,rise=0.,joints=None):
        """One straight year of growth, with a slight zigzag from bud to bud."""
        n = joints or max(2,int(round(length/.055)))
        way = unit(np.asarray(way,float))
        i, p = start, self.p[start].copy()
        side = unit(np.cross(way,self.rng.normal(size=3)))
        for k in range(n):
            flip = side*(turn if k%2 else -turn)+self.rng.normal(size=3)*turn*.35
            way = unit(way+UP*rise)
            p = p+unit(way+flip)*length/n
            i = self.add(p,i,r0+(r1-r0)*(k+1)/n,False)
        return i

    def children(self):
        kids = [[] for _ in self.p]
        for i,j in enumerate(self.parent):
            if j>=0: kids[j].append(i)
        return kids

    def ease(self,rounds=5):
        """Wood grown towards one gap after another wriggles. Let it settle."""
        p = np.array(self.p)
        main = np.full(len(p),-1)
        deep = np.zeros(len(p),int)
        for i in range(len(p)-1,0,-1):
            j = self.parent[i]
            if j>=0 and deep[i]+1>deep[j]:
                deep[j] = deep[i]+1
                main[j] = i
        grown = np.array([not h and self.parent[i]>=0 and main[i]>=0 for i,h in enumerate(self.hand)])
        up = np.array(self.parent)
        for _ in range(rounds):
            p[grown] = .5*p[grown]+.25*p[up[grown]]+.25*p[main[grown]]
        self.p = list(p)

    def thicken(self,tip=.0019,power=2.08,taper=.0108):
        """What a joint carries sets how thick it is, and how far it still has
        to go. The hand-set limbs keep the thickness they were given."""
        load = np.zeros(len(self.p))
        left = np.zeros(len(self.p))
        for i in range(len(self.p)-1,-1,-1):
            own = max(load[i]**(1./power),tip+taper*left[i])
            self.r[i] = max(self.r[i],own) if not self.hand[i] else max(self.r[i],min(own,self.r[i]*1.25))
            j = self.parent[i]
            if j<0 or self.hand[i]: continue
            load[j] += own**power
            left[j] = max(left[j],left[i]+STEP)

    def sag(self,weight=.030):
        """Long level wood hangs. Its tips turn up again."""
        out = np.zeros(len(self.p))
        for i,j in enumerate(self.parent):
            if j<0 or self.hand[i]: continue
            out[i] = out[j]+STEP
        drop = weight*out**1.7
        for i in range(len(self.p)): self.p[i] = self.p[i]-UP*drop[i]

    def dress(self,spurs,sprouts,stubs):
        """Fruiting spurs on old wood, new growth at the tips, dead stubs, and
        the water sprouts that nobody has cut."""
        rng = self.rng
        kids = self.children()
        old = len(self.p)
        # It was pruned to an open middle once, and the wind has done the rest.
        at = np.array(self.p)
        airy = noise(at*[1.7,1.9,1.7],self.seed)+rng.normal(size=old)*.08<.06
        # The growth is where the light was, on the outside of the crown.
        high = at[at[:,1]>1.6]
        outer = smooth(.55,1.15,np.linalg.norm((at-high.mean(0))/(high.std(0)*1.7),axis=1))
        way = lambda i: unit(self.p[i]-self.p[self.parent[i]]) if self.parent[i]>=0 else UP
        for i in range(old):
            if kids[i] or self.hand[i]: continue
            a = way(i)
            many = rng.integers(1,4) if airy[i] else int(rng.random()<.40)
            if rng.random()>.40+.60*outer[i]: many = min(1,many)
            for k in range(many):
                side = unit(np.cross(a,rng.normal(size=3)))
                self.cards.append((i,a*(1.5 if k==0 else .6)+side*rng.uniform(.1,.8)+UP*.12,rng.uniform(.20,.36) if k else rng.uniform(.28,.46)))
        side_wood = [i for i in range(old) if kids[i] and not self.hand[i] and self.r[i]<.0090 and airy[i] and rng.random()<.35+.65*outer[i]]
        rng.shuffle(side_wood)
        for i in side_wood[:int(len(side_wood)*.24)]:
            a = way(i)
            side = unit(np.cross(a,rng.normal(size=3)))
            self.cards.append((i,a*rng.uniform(.3,1.)+side+UP*.2,rng.uniform(.14,.34)))
        thin = [i for i in range(old) if kids[i] and .0030<self.r[i]<.034 and self.p[i][1]>.8]
        rng.shuffle(thin)
        for i in thin[:spurs]:
            a = way(i)
            side = unit(np.cross(a,rng.normal(size=3)))
            if side[1]<-.35: side = -side
            # Knuckled and thick for their length. Some fork like antlers.
            base = self.shoot(i,side+a*rng.uniform(-.1,.5),rng.uniform(.03,.11),.0036,.0029,.55,.12,rng.integers(2,4))
            if rng.random()<.45:
                self.shoot(base,side+a*rng.uniform(.3,1.),rng.uniform(.03,.10),.0029,.0024,.5,.15,2)
            if rng.random()<.35:
                self.shoot(base,side-a*rng.uniform(.2,.9),rng.uniform(.05,.20),.0024,.0014,.3,.2)
        stout = [i for i in range(old) if .011<self.r[i]<.075 and self.p[i][1]>1.]
        rng.shuffle(stout)
        for i in stout[:stubs]:
            a = way(i)
            side = unit(np.cross(a,rng.normal(size=3)))
            r = min(self.r[i]*.55,.013)*rng.uniform(.6,1.)
            self.shoot(i,side+a*rng.uniform(.2,.8),rng.uniform(.05,.21)+self.r[i],r,r*.72,.25,.0,3)
        level = [i for i in range(old) if self.hand[i] and self.r[i]>.012 and self.p[i][1]>1.25 and way(i)[1]<.80]
        level += [i for i in range(old) if not self.hand[i] and self.r[i]>.0085 and way(i)[1]<.6]
        rng.shuffle(level)
        for i in level[:sprouts]:
            a = way(i)
            lean = UP+unit(self.p[i]-self.p[0]*np.array([1.,0.,1.]))*.16+a*.16+rng.normal(size=3)*.13
            tall = rng.uniform(.24,.92)
            top = self.shoot(i,lean,tall,.0056*tall**.5,.0015,.10,rng.uniform(-.03,.09),int(3+tall*8))
            j = top
            self.cards.append((top,lean+rng.normal(size=3)*.1,rng.uniform(.16,.30)))
            for _ in range(rng.integers(0,3)):
                j = self.parent[j]
                if j<=i: break
                self.cards.append((j,UP*.8+unit(rng.normal(size=3))*.7,rng.uniform(.10,.22)))

    def suckers(self,count):
        """What comes up round the foot when nobody mows."""
        rng = self.rng
        for _ in range(count):
            a = rng.uniform(0.,2*np.pi)
            out = np.array([np.cos(a),0.,np.sin(a)])
            i = self.shoot(int(rng.integers(1,6)),out+UP*.15,rng.uniform(.24,.42),.0075,.0065,.05,.05,2)
            tall = rng.uniform(.5,1.25)
            top = self.shoot(i,UP+out*rng.uniform(.02,.30)+rng.normal(size=3)*.05,tall,.0062*tall**.5,.0018,.05,.02,int(4+tall*7))
            j = top
            for _ in range(rng.integers(1,4)):
                j = self.parent[j]
                if j<=i: break
                self.cards.append((j,UP*.7+unit(rng.normal(size=3))*.8,rng.uniform(.10,.24)))

    def finish(self):
        self.p = np.array(self.p)
        self.r = np.array(self.r)
        self.parent = np.array(self.parent)


def grow(root,seed,scaffold,rooms,spurs,sprouts,stubs,suckers):
    tree = Tree(root,seed)
    for knots,kw in scaffold: tree.limb(knots,**kw)
    tree.hand = [True]*len(tree.p)
    tree.fill(rooms,[(120,1.9,.34,60),(360,1.0,.20,50),(560,.7,.14,40)])
    tree.hand += [False]*(len(tree.p)-len(tree.hand))
    tree.ease()
    tree.thicken()
    tree.sag()
    tree.dress(spurs,sprouts,stubs)
    tree.suckers(suckers)
    tree.hand += [False]*(len(tree.p)-len(tree.hand))
    tree.finish()
    tree.p += tree.root
    return tree


# Right, up, nearer, radius. Up is the station floor.
WEST = (-8.39,-11.51),13913,[
    ([(-.02,-.74,0.,.360),(.0,-.50,.0,.268),(.03,-.28,.0,.212),(.07,.02,.01,.176),(.01,.50,.03,.158),(.10,1.02,.05,.168)],dict(gnarl=.045,bud=False)),
    # The leader went in some earlier storm. What is left of it is a snag.
    ([(.03,1.34,.0,.104),(.08,1.70,-.04,.084),(-.02,2.02,-.06,.070),(-.06,2.24,-.08,.052)],dict(on=0,at=1.,gnarl=.05,bud=False)),
    ([(.42,1.24,.06,.100),(.74,1.52,.05,.086),(.98,1.96,-.04,.074),(1.40,2.20,-.08,.056),(1.76,2.16,-.02,.038),(2.02,1.90,.06,.022),(2.10,1.56,.08,.010)],dict(on=0,at=.985,gnarl=.05)),
    ([(-.28,1.42,.10,.096),(-.70,1.62,.14,.082),(-.94,2.04,.10,.068),(-1.34,2.36,.12,.050),(-1.80,2.36,.18,.034),(-2.10,2.10,.22,.018),(-2.24,1.78,.24,.009)],dict(on=0,at=.97,gnarl=.055)),
    ([(-.02,1.26,.38,.076),(-.10,1.70,.72,.062),(.14,2.12,.92,.050),(.44,2.30,1.22,.036),(.52,2.18,1.56,.022),(.62,1.86,1.76,.009)],dict(on=0,at=.93,gnarl=.05)),
    ([(.12,1.52,-.42,.070),(-.06,1.96,-.74,.058),(.18,2.52,-.96,.044),(.08,3.10,-1.12,.031),(.32,3.70,-1.08,.018),(.28,4.16,-1.12,.008)],dict(on=0,at=.97,gnarl=.05)),
    ([(-.84,2.60,.02,.052),(-1.14,3.02,-.02,.040),(-1.04,3.52,.02,.027),(-1.30,3.94,.04,.010)],dict(on=3,at=.40,gnarl=.05)),
    ([(-.52,2.98,-.02,.038),(-.36,3.44,-.06,.028),(-.56,3.92,-.02,.017),(-.46,4.34,.0,.007)],dict(on=6,at=.30,gnarl=.05)),
    ([(1.10,2.48,-.14,.050),(.90,2.98,-.20,.039),(1.18,3.40,-.18,.027),(1.08,3.92,-.20,.010)],dict(on=2,at=.40,gnarl=.05)),
    ([(1.56,2.62,.02,.034),(1.70,3.02,.06,.024),(1.98,3.24,.08,.010)],dict(on=2,at=.55,gnarl=.05)),
    # This one went last night. It hangs by its bark, and its tips are in the water.
    ([(.80,1.40,.18,.034),(.86,1.14,.24,.031),(.83,.72,.26,.026),(.90,.30,.28,.018),(.86,-.06,.30,.011),(.92,-.36,.30,.006)],dict(on=2,at=.30,gnarl=.035)),
],[(-.50,3.25,0.,1.50,1.05,1.5,1.),(1.15,3.0,0.,1.05,.95,1.35,.8),(-1.85,2.15,.2,.55,.65,.8,.26),(.2,2.7,1.3,1.0,.8,.6,.4),(.1,3.2,-1.1,1.0,.8,.6,.4),(1.95,1.85,.1,.42,.62,.6,.2),(.88,.25,.28,.36,.70,.36,.13)],270,38,26,11

EAST = (-6.79,-13.12),53171,[
    ([(-.18,-.74,0.,.300),(-.13,-.50,.0,.225),(-.06,-.24,.01,.176),(.03,.06,.02,.148),(.23,.56,.02,.134),(.27,1.02,.03,.146)],dict(gnarl=.045,bud=False)),
    ([(.16,1.40,.02,.096),(.14,1.86,.06,.084),(-.10,2.26,.02,.070),(-.06,2.78,-.04,.056),(.18,3.18,.02,.042),(.14,3.70,.06,.029),(.38,4.10,.04,.017),(.36,4.52,.02,.007)],dict(on=0,at=1.,gnarl=.05)),
    # The long arm. It has been reaching for the light over the panes for years.
    ([(.60,1.20,.10,.086),(1.02,1.32,.24,.074),(1.22,1.66,.34,.060),(1.46,1.70,.44,.046),(1.60,1.48,.52,.031),(1.55,1.12,.58,.019),(1.62,.80,.60,.008)],dict(on=0,at=.97,gnarl=.055)),
    ([(-.24,2.02,.14,.060),(-.66,2.16,.20,.050),(-.92,2.50,.16,.040),(-1.30,2.62,.12,.029),(-1.56,2.44,.10,.017),(-1.70,2.12,.10,.007)],dict(on=1,at=.27,gnarl=.05)),
    ([(.36,1.34,-.40,.064),(.26,1.80,-.74,.052),(.52,2.28,-.98,.040),(.42,2.90,-1.18,.026),(.60,3.40,-1.26,.010)],dict(on=0,at=.985,gnarl=.05)),
    ([(.12,2.52,.44,.044),(-.04,2.94,.80,.034),(.18,3.42,.96,.022),(.10,3.84,1.04,.008)],dict(on=1,at=.55,gnarl=.05)),
    ([(.54,3.30,-.04,.036),(.88,3.44,.0,.028),(1.16,3.36,.0,.017),(1.36,3.06,.02,.008)],dict(on=1,at=.62,gnarl=.05)),
    ([(1.30,2.02,.20,.044),(1.18,2.48,.14,.034),(1.42,2.90,.12,.022),(1.36,3.30,.10,.008)],dict(on=2,at=.50,gnarl=.05)),
    ([(-.86,2.96,.10,.032),(-1.06,3.34,.10,.022),(-1.00,3.74,.10,.008)],dict(on=3,at=.52,gnarl=.05)),
],[(.10,3.35,0.,1.30,1.15,1.4,1.),(-1.15,2.75,.1,.95,.80,1.2,.6),(1.25,2.75,.2,.75,.80,1.0,.6),(.2,2.7,-1.1,1.0,.9,.6,.4),(1.50,1.35,.5,.30,.60,.45,.2)],250,32,22,4

def noise(p,seed=0):
    """Value noise in space, -1 to 1."""
    i = np.floor(p).astype(np.int64)
    f = p-i
    f = f*f*(3.-2.*f)
    total = 0.
    for k in range(8):
        c = np.array([k&1,k>>1&1,k>>2&1])
        h = (i+c)@np.array([73856093,19349663,83492791])+seed*2654435
        h = (h^(h>>13))*1274126177&0x7fffffff
        w = np.where(c,f,1.-f).prod(-1)
        total = total+w*((h^(h>>16))%65536/32768.-1.)
    return total


class Mesh:
    def __init__(self):
        self.cols = [[] for _ in range(6)]
        self.faces = []
        self.count = 0

    def put(self,p,n,t,uv,uv2,colour,faces):
        k = len(p)
        for col,v,w in zip(self.cols,(p,n,t,uv,uv2,colour),(3,3,4,2,2,4)):
            col.append(np.broadcast_to(np.asarray(v,float),(k,w)))
        self.faces.append(np.asarray(faces,int)+self.count)
        self.count += k

    def arrays(self):
        return [np.vstack(c) for c in self.cols],np.vstack(self.faces)


def frames(line):
    """A frame that is carried along a line without turning about it."""
    along = unit(np.gradient(line,axis=0) if len(line)>2 else np.repeat(line[1:]-line[:1],len(line),0))
    x = np.cross(along[0],[.31,.2,.93])
    out = []
    for a in along:
        x = unit(x-a*(x@a))
        out.append(x)
    x = np.array(out)
    return along,x,np.cross(along,x)


def thin_out(line,radius,keep):
    """Drop the joints of a line that lies straight without them."""
    n = len(line)
    held = np.zeros(n,bool)
    held[[0,-1]] = True
    stack = [(0,n-1)]
    while stack:
        a,b = stack.pop()
        if b-a<2: continue
        d = unit(line[b]-line[a])
        off = line[a+1:b]-line[a]
        gap = np.linalg.norm(off-(off@d)[:,None]*d,axis=1)/(keep+.22*radius[a+1:b])
        k = int(gap.argmax())
        if gap[k]>1.:
            held[a+1+k] = True
            stack += [(a,a+1+k),(a+1+k,b)]
    return np.flatnonzero(held)


def sides(r):
    return 18 if r>.12 else 12 if r>.055 else 8 if r>.026 else 6 if r>.013 else 4 if r>.0075 else 3


def beside(q,line,r):
    """How far points are from the skin of a limb, which way out that is, and
    how thick the limb is there."""
    a,d = line[:-1],np.diff(line,axis=0)
    t = np.clip(((q[:,None]-a)*d).sum(-1)/np.maximum(1e-12,(d*d).sum(-1)),0.,1.)
    gap = q[:,None]-a-d*t[...,None]
    long = np.linalg.norm(gap,axis=-1)
    wide = r[:-1]*(1.-t)+r[1:]*t
    k = (long-wide).argmin(1)
    i = np.arange(len(q))
    return (long-wide)[i,k],gap[i,k]/np.maximum(1e-6,long[i,k])[:,None],wide[i,k]


def melt(P,line,r,others):
    """Where limbs meet, the bark of one runs into that of the other: the skin
    is drawn out to where the two would have it if they were one."""
    way,much = np.zeros_like(P),np.zeros(len(P))
    if not others: return P,way,much
    lump = beside(P,line,r)[0]
    P = P.copy()
    hold = None
    for turn in range(5):
        da,ga,ra = beside(P,line,r)
        near = [beside(P,*o) for o in others]
        k = np.argmin([d for d,_,_ in near],0)
        i = np.arange(len(P))
        db = np.array([d for d,_,_ in near])[k,i]
        gb = np.array([g for _,g,_ in near])[k,i]
        rb = np.array([w for _,_,w in near])[k,i]
        soft = 1.25*np.minimum(ra,rb)+.004
        close = np.clip(1.-np.abs(da-lump-db)/soft,0.,1.)
        da = da-lump*(1.-close)
        t = np.clip(.5+.5*(db-da)/soft,0.,1.)
        skin = db*(1.-t)+da*t-soft*t*(1.-t)
        g = ga*t[:,None]+gb*(1.-t)[:,None]
        if hold is None:
            # What lies deep inside the other limb is never seen.
            hold = smooth(-.62,-.30,skin/soft)*(close>0.)
            much = close*hold
        size = np.maximum(.35,np.linalg.norm(g,axis=1))
        way = g/size[:,None]
        P -= way*(np.clip(skin/size,-.05,.05)*hold)[:,None]
    return P,way,much


def tube(mesh,line,r,sway,flutter,phase,open_,seed,kind=BARK,tip=False,others=()):
    """Bark over a limb. The rings carry fewer corners as it thins."""
    along,x,z = frames(line)
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))]
    turns = 2. if r[0]>.10 else 1.
    v = np.r_[0.,np.cumsum(np.diff(way)*turns/(2*np.pi*np.maximum(.045,(r[1:]+r[:-1])*.5)))]
    rings, base = [],0
    P,N,T,UV,C,R = [],[],[],[],[],[]
    for i in range(len(line)):
        n = sides(r[i])
        a = np.linspace(0.,2*np.pi,n+1)
        out = np.cos(a)[:,None]*x[i]+np.sin(a)[:,None]*z[i]
        q = line[i]+out*r[i]
        # Old wood is ribbed, and the ribs wind round it.
        lump = 1.+.13*noise(q/(r[i]*2.1+.02),seed)+.07*noise(q/(r[i]*.8+.012),seed+7)
        if r[i]>.009: lump += .75*np.maximum(0.,noise(q/(r[i]*.9+.055),seed+19)-.28)*min(1.,.05/r[i]+.25)
        if r[i]>.10:
            foot = 1.+2.6*smooth(.05,-.55,line[i][1])
            lump += (.055*np.cos(3.*a+way[i]*4.1+seed)+.035*np.cos(5.*a-way[i]*2.7+1.)+.022*np.cos(8.*a+way[i]*1.7))*foot
        q = line[i]+out*(r[i]*lump)[:,None]
        P.append(q); N.append(out); T.append(-np.sin(a)[:,None]*x[i]+np.cos(a)[:,None]*z[i])
        UV.append(np.c_[a/(2*np.pi)*turns,np.full(n+1,v[i])])
        C.append(np.tile([sway[i],flutter[i],phase,open_[i]],(n+1,1)))
        R.append(np.full(n+1,min(300.,r[i]*1000.)))
        rings.append((base,n)); base += n+1
    faces = []
    for (a,n),(b,m) in zip(rings[:-1],rings[1:]):
        i = j = 0
        while i<n or j<m:
            if j>=m or (i<n and (i+1)/n<=(j+1)/m+1e-9):
                faces.append((a+i,b+j,a+i+1)); i += 1
            else:
                faces.append((a+i,b+j,b+j+1)); j += 1
    P,N,T,UV,C,R = map(np.concatenate,(P,N,T,UV,C,R))
    P,flow,melted = melt(P,line,r,others)
    if tip:
        b,m = rings[-1]
        P = np.vstack([P,line[-1]+along[-1]*r[-1]*.35]); N = np.vstack([N,along[-1]]); T = np.vstack([T,x[-1]])
        UV = np.vstack([UV,UV[-1]]); C = np.vstack([C,C[-1]]); R = np.r_[R,R[-1]]
        faces += [(b+j,len(P)-1,b+j+1) for j in range(m)]
        flow,melted = np.vstack([flow,along[-1]]),np.r_[melted,0.]
    faces = np.array(faces)
    # The shade of a lump comes from the lump.
    f = np.cross(P[faces[:,1]]-P[faces[:,0]],P[faces[:,2]]-P[faces[:,0]])
    n = np.zeros_like(P)
    for k in range(3): np.add.at(n,faces[:,k],f)
    for a,m in rings: n[a] = n[a+m] = n[a]+n[a+m]
    n = unit(n)
    if (n*N).sum()<0.: n, faces = -n, faces[:,::-1]
    n = unit(n*(1.-melted)[:,None]+flow*melted[:,None])
    t = unit(T-n*(T*n).sum(1,keepdims=True))
    mesh.put(P,n,np.c_[t,np.ones(len(t))],UV,np.c_[np.full(len(P),kind),R],np.clip(C,0.,1.),faces)


def strip(mesh,line,r,sway,flutter,phase,open_,kind=STRIP):
    along = unit(np.gradient(line,axis=0) if len(line)>2 else np.repeat(line[1:]-line[:1],len(line),0))
    n = len(line)
    way = np.linspace(0.,1.,n)
    k = np.repeat(np.arange(n),2)
    side = np.tile([0.,1.],n)
    t = unit(np.cross(along,[.31,.2,.93]))
    faces = [(2*i+a,2*i+b,2*i+c) for i in range(n-1) for a,b,c in ((0,2,1),(1,2,3))]
    mesh.put(line[k],along[k],np.c_[t[k],np.ones(2*n)],np.c_[side,way[k]],np.c_[np.full(2*n,kind),r[k]*1000.],
             np.clip(np.c_[sway[k],flutter[k],np.full(2*n,phase),open_[k]],0.,1.),faces)


def leaf(mesh,p,way,size,rng,sway,open_):
    """A dead blade. It has curled along its rib and lost pieces of its edge."""
    along = unit(np.asarray(way,float))
    side = unit(np.cross(along,rng.normal(size=3)))
    face = np.cross(side,along)
    curl, fold, twist = rng.uniform(-1.6,1.6),rng.uniform(.5,1.5),rng.uniform(-1.2,1.2)
    P,N,UV,C = [],[],[],[]
    rows = 6
    torn = rng.uniform(.55,1.,size=(rows,2))
    if rng.random()<.35: torn[rng.integers(2,rows):,rng.integers(0,2)] *= rng.uniform(.1,.5)
    q = p+along*size*.22
    d = along
    phase = rng.random()
    for i in range(rows):
        t = i/(rows-1)
        w = size*.36*np.sin(np.pi*min(1.,.06+t*.95))**.8*(1.-.25*t)
        a = twist*t
        s = side*np.cos(a)+np.cross(d,side)*np.sin(a)
        n = np.cross(s,d)
        for k,e in ((-1,torn[i,0]),(0,1.),(1,torn[i,1])):
            P.append(q+(s*np.cos(fold*.5)*k+n*abs(k)*np.sin(fold*.5))*w*e)
            N.append(unit(n-s*k*np.sin(fold*.5)))
            UV.append((k*.5+.5,t)); C.append((sway,.55+.45*t,phase,open_))
        d = unit(d+n*curl/rows)
        q = q+d*size/rows
    faces = [f for i in range(rows-1) for k in range(2) for f in ((3*i+k,3*i+k+3,3*i+k+1),(3*i+k+1,3*i+k+3,3*i+k+4))]
    # The stalk is a sliver of the same blade.
    b = len(P)
    P += [p-side*.0012,p+side*.0012,P[1]]; N += [face,face,face]; UV += [(.5,0.)]*3
    C += [(sway,.2,phase,open_)]*2+[C[1]]
    faces.append((b,b+2,b+1))
    P,N = np.array(P),unit(np.array(N))
    t = unit(np.cross(N,along)+1e-6)
    mesh.put(P,N,np.c_[t,np.ones(len(t))],UV,np.c_[np.full(len(P),LEAF),np.zeros(len(P))],C,faces)


def fruit(mesh,p,r,rng,sway,open_):
    """What the birds left. The skin has shrunk onto the core."""
    a = np.linspace(0.,2*np.pi,11)
    phase = rng.random()
    drop = np.array([rng.normal()*.12,-1.,rng.normal()*.12])
    stalk = unit(drop)
    x = unit(np.cross(stalk,[.3,.1,.9])); z = np.cross(stalk,x)
    core = p+stalk*(r*.62+.012)
    P,N,UV = [],[],[]
    rows = [(.10,-.58),(.46,-.80),(.86,-.52),(1.,-.02),(.84,.50),(.46,.80),(.10,.66)]
    for i,(w,h) in enumerate(rows):
        pucker = 1.+.10*np.cos(5*a+phase*6.)*(.4+abs(h))+.07*np.cos(9*a+h*5.+phase*9.)
        q = core+(np.cos(a)[:,None]*x+np.sin(a)[:,None]*z)*(w*r*pucker)[:,None]+stalk*r*(h+.05*np.cos(7*a+phase*3.))[:,None]
        P.append(q); N.append(unit(q-core)); UV.append(np.c_[a/(2*np.pi),np.full(len(a),i/6.)])
    P,N,UV = map(np.concatenate,(P,N,UV))
    m = len(a)
    faces = [f for i in range(len(rows)-1) for j in range(m-1) for f in ((i*m+j,i*m+j+1,i*m+j+m),(i*m+j+1,i*m+j+m+1,i*m+j+m))]
    b = len(P)
    P = np.vstack([P,p+x*.0016,p-x*.0016,core-stalk*r*.5]); N = np.vstack([N,z,z,z]); UV = np.vstack([UV,[[.5,0.]]*3])
    faces.append((b,b+1,b+2))
    t = unit(np.cross(N,stalk)+1e-6)
    mesh.put(P,N,np.c_[t,np.ones(len(t))],UV,np.c_[np.full(len(P),FRUIT),np.full(len(P),r*1000.)],[(sway,.30,phase,open_)]*len(P),faces)


def card(mesh,p,way,long,kind,sway,flutter,phase,open_):
    """A spray out of the sheet, as wide as it is long. It turns about its stem."""
    mesh.put([p]*4,[unit(np.asarray(way,float))]*4,[[1.,0.,0.,1.]]*4,[(0,0),(1,0),(1,1),(0,1)],[(kind,long*500.)]*4,[(sway,flutter,phase,open_)]*4,[(0,1,2),(0,2,3)])


def drop(mesh,p,r,sway,flutter,phase,open_):
    """Hangs under a twig. The shader draws the bead."""
    mesh.put([p]*4,[[0.,-1.,0.]]*4,[[1.,0.,0.,1.]]*4,[(0,0),(1,0),(1,1),(0,1)],[(DROP,r*1000.)]*4,[(sway,flutter,phase,open_)]*4,[(0,1,2),(0,2,3)])


def build(tree,wood,twigs,leaves,apples,beards,drops):
    rng = np.random.default_rng(len(tree.p))
    p,r,up = tree.p,tree.r,tree.parent
    n = len(p)
    kids = tree.children()
    size = np.ones(n)
    for i in range(n-1,0,-1):
        if up[i]>=0: size[up[i]] += size[i]
    # How far a gust moves a joint adds up along the way to it.
    sway,flutter,phase = np.zeros(n),np.zeros(n),np.zeros(n)
    for i in range(n):
        j = up[i]
        if j<0: continue
        step = np.linalg.norm(p[i]-p[j])
        sway[i] = sway[j]+step*min(1.,.0062/r[i])/1.5
        flutter[i] = min(1.,flutter[j]+step/.55) if r[i]<.0042 else 0.
        phase[i] = phase[j] if flutter[j]>0. else rng.random()
    crowd = cKDTree(p).query_ball_point(p+UP*.16,.30,return_length=True)
    open_ = np.clip(1.06-crowd/150.,.35,1.)
    done = np.zeros(n,bool)
    starts,limbs = [0],[]
    while starts:
        i = starts.pop()
        chain = [i]
        done[i] = True
        while True:
            nxt = [k for k in kids[chain[-1]] if not done[k]]
            if not nxt: break
            nxt.sort(key=lambda k:(-r[k]*(1. if r[k]>THIN else 1.),-size[k]))
            straight = unit(p[chain[-1]]-p[up[chain[-1]]]) if up[chain[-1]]>=0 else UP
            # The heaviest child carries the limb on. Near a tie the straighter one does.
            best = max(nxt,key=lambda k:r[k]+.25*r[chain[-1]]*float(unit(p[k]-p[chain[-1]])@straight))
            chain.append(best)
            done[best] = True
            starts += [k for k in nxt if k!=best]
        c = np.array(chain)
        q,s = p[c],np.minimum.accumulate(r[c]) if len(c)>1 else r[c]
        first = up[c[0]]
        c_, stout = c,s
        if first>=0:
            # Out of the middle of the parent, with a collar where it leaves.
            c_ = np.r_[first,c]
            q = np.vstack([p[first],q])
            stout = s = np.r_[s[0],s]
            far = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
            leave = max(r[first],.004)
            s = s*(1.+.16*np.exp(-((far-leave)/(leave*.75))**2))*mix(.62,1.,smooth(0.,leave*.8,far))
        if len(q)<2: continue
        limbs.append((q,s,c_,int((stout>=THIN).sum()),first))
    held = {int(k):i for i,(_,_,c,_,first) in enumerate(limbs) for k in c[int(first>=0):]}
    for i,(q,s,c,thick,first) in enumerate(limbs):
        if thick==1: thick = 0
        if thick:
            keep = [thin_out(q[:thick],s[:thick],.0050)]
            if s.max()>.03:
                # Long straight runs of old wood still need joints for their lumps.
                keep += [np.flatnonzero(s[:thick]>.105),2*np.flatnonzero(s[:thick:2]>.044),np.arange(0,thick,3)]
            # The limb it grows from, those that grow from it, and those that
            # leave from the same place.
            others = []
            for j,(q1,s1,c1,t1,f1) in enumerate(limbs):
                if j==i or t1<2 or s1.max()<.020 or s.max()<.020: continue
                child = f1>=0 and held.get(int(f1))==i
                parent = first>=0 and held.get(int(first))==j
                twin = first>=0 and f1>=0 and held.get(int(first))==held.get(int(f1)) and np.linalg.norm(p[first]-p[f1])<.45
                if not (child or parent or twin): continue
                others.append((q1[:t1],s1[:t1]))
                if child and s1.max()>.028:
                    at = int(np.flatnonzero(c==f1)[0])
                    reach = int(np.ceil((s1.max()*2.1+.02)/STEP))
                    keep.append(np.arange(max(0,at-reach),min(thick,at+reach+1)))
            if first>=0 and s.max()>.022:
                far = np.linalg.norm(q[:thick]-q[0],axis=1)
                keep.append(np.flatnonzero((far>r[first]*.6)&(far<r[first]+2.4*s.max()+.03)))
            m = np.unique(np.concatenate(keep))
            # The phase of a tube is only read where it flutters, and it does not.
            tube(wood,q[m],s[m],sway[c[m]],flutter[c[m]]*0.,0.,open_[c[m]],int(c[int(first>=0)])%997,tip=thick==len(q),others=others)
        if thick<len(q):
            a = max(0,thick-1)
            m = thin_out(q[a:],s[a:],.0046)+a
            if len(m)>=2:
                strip(twigs,q[m],np.minimum(s[m],THIN*1.1),sway[c[m]],flutter[c[m]],phase[c[-1]],open_[c[m]])
    ends = np.array([i for i in range(n) if not kids[i] and r[i]<.004 and p[i][1]>.9])
    low = np.exp(-((p[ends][:,1]-2.1)/1.0)**2)+.12
    for i in rng.choice(ends,leaves,replace=False,p=low/low.sum()):
        way = unit(p[i]-p[up[i]])*.35+np.array([rng.normal()*.35,-1.,rng.normal()*.35])
        leaf(wood,p[i],way,rng.uniform(.045,.088),rng,sway[i],open_[i])
    spur = np.array([i for i in range(n) if .0024<r[i]<.009 and 1.15<p[i][1]<3.3 and up[i]>=0])
    for i in rng.choice(spur,apples,replace=False):
        fruit(wood,p[i]-UP*r[i],rng.uniform(.023,.034),rng,sway[i],open_[i])
    # Beard lichen on the weather side of dead and slow wood.
    perch = np.array([i for i in range(n) if .0022<r[i]<.02 and p[i][1]>1. and up[i]>=0 and abs(unit(p[i]-p[up[i]])[1])<.75])
    for i in rng.choice(perch,beards,replace=False):
        card(twigs,p[i],[rng.normal()*.12,-1.,rng.normal()*.12],rng.uniform(.06,.19),LICHEN,sway[i],.7,rng.random(),open_[i])
    for i,way,long in tree.cards:
        card(twigs,p[i],way,long,SPRAY,sway[i],.6,rng.random(),open_[i])
    level = np.array([i for i in range(n) if r[i]<.02 and up[i]>=0 and abs(unit(p[i]-p[up[i]])[1])<.55])
    for i in rng.choice(level,drops,replace=False):
        a = rng.random()
        j = up[i]
        q = p[i]*(1.-a)+p[j]*a-UP*(r[i]*.9)
        drop(twigs,q,rng.uniform(.0021,.0036),sway[i]*(1.-a)+sway[j]*a,flutter[i]*(1.-a)+flutter[j]*a,phase[i],open_[i])


def scar(mesh,tree,limb,share,way,r,seed,hollow=True):
    """Where a limb was sawn off. The bark has rolled in over the edge, and
    what is behind it has rotted out."""
    joints = tree.limbs[limb]
    i = joints[int(share*(len(joints)-1))]
    out = unit(tree.world(np.array(way,float)))
    along = unit(tree.p[i]-tree.p[tree.parent[i]])
    out = unit(out-along*(out@along))
    x = unit(np.cross(along,out)); y = np.cross(out,x)
    centre = tree.p[i]+out*tree.r[i]*.90
    a = np.linspace(0.,2*np.pi,17)
    rows = [(1.75,-.62),(1.40,-.10),(1.12,.20),(.86,.24),(.66,.06),(.52,-.30 if hollow else -.02),(.28,-.55 if hollow else -.04),(.02,-.60 if hollow else -.05)]
    P,UV,R = [],[],[]
    for k,(w,h) in enumerate(rows):
        off = np.cos(a)[:,None]*x+np.sin(a)[:,None]*y*1.18
        q = centre+off*(r*w)
        n = 1.+.16*noise(q/(r*.9),seed)
        q = centre+off*(r*w*n)[:,None]+out*(r*h*(1.+.25*noise(q/(r*.7),seed+3)))[:,None]
        P.append(q); UV.append(np.c_[a/(2*np.pi),np.full(17,k*.05)]); R.append(np.full(17,BARK if k<5 else HOLLOW))
    P,UV,R = map(np.concatenate,(P,UV,R))
    faces = []
    for k in range(len(rows)-1):
        for j in range(16):
            u,v = k*17+j,k*17+j+17
            faces += [(u,u+1,v),(u+1,v+1,v)]
    # The hollow is its own colour, so the row on its rim is there twice.
    rim = 5*17
    P = np.vstack([P,P[rim-17:rim]]); UV = np.vstack([UV,UV[rim-17:rim]]); R = np.r_[R,np.full(17,HOLLOW)]
    faces = np.array(faces)
    inner = np.arange(len(faces))>=4*32
    move = faces[inner]
    move = np.where((move>=rim-17)&(move<rim),move+len(P)-17-(rim-17),move)
    faces[inner] = move
    f = np.cross(P[faces[:,1]]-P[faces[:,0]],P[faces[:,2]]-P[faces[:,0]])
    n = np.zeros_like(P)
    for k in range(3): np.add.at(n,faces[:,k],f)
    n = unit(n)
    if (n@out).sum()<0.: n,faces = -n,faces[:,::-1]
    t = unit(np.cross(along,n)+1e-6)
    mesh.put(P,n,np.c_[t,np.ones(len(t))],UV,np.c_[R,np.full(len(P),r*1000.)],[(0.,0.,0.,.8)]*len(P),faces)


def bark():
    """One tile of old apple bark, about half a metre of trunk each way."""
    from lot_kit import Paint
    p = Paint(.5,.5,1024,1890)
    rng = p.rng
    n = 420
    c = rng.random((n,2))*[.5,.27]
    tiled = np.concatenate([c+[i*.5,j*.27] for i in (-1,0,1) for j in (-1,0,1)])
    wave = (p.cloud(.09,.004)-.5)*.022
    q = np.stack([p.X+wave,(p.Y+(p.cloud(.07,.004)-.5)*.02)*.54],-1).reshape(-1,2)
    d,i = cKDTree(tiled).query(q,k=2)
    gap = ((d[:,1]-d[:,0])*.5).reshape(p.h,p.w)
    who = (i[:,0]%n).reshape(p.h,p.w)
    lean = rng.normal(size=(n,2))*.16
    off = (q-tiled[i[:,0]]).reshape(p.h,p.w,2)
    plate = smooth(0.,.0030,gap+(p.cloud(.012,.001,1.)-.5)*.0022)
    lifted = (off*lean[who]).sum(-1)*plate
    fibre = p.cloud(.02,.0010,.9,(.35,1.6))-.5
    old = rng.random(n)[who]
    p.height = plate*(.0022+.0016*old)+lifted*1.1+fibre*.0016+(p.cloud(.10)-.5)*.008
    # Lichen grows in rings that meet, and stands a little proud.
    m = 74
    spots = rng.random((m,2))*.5
    size = .010+.034*rng.random(m)**2
    grown = np.full((p.h,p.w),-9.)
    ragged = (p.cloud(.02,.0012,1.)-.5)*.9
    for (x,y),r in zip(spots,size):
        dx = np.abs(p.X-x); dy = np.abs(p.Y-y)
        grown = np.maximum(grown,1.-np.hypot(np.minimum(dx,.5-dx),np.minimum(dy,.5-dy))/r+ragged)
    lichen = smooth(.0,.10,grown)*(.55+.45*smooth(.55,.05,grown))
    crumb = p.cloud(.004,.001,.7)
    p.height += lichen*(.0004+.0009*crumb)
    tone = np.clip((.40+.42*old+.9*fibre)*(.30+.70*plate)*(.75+.5*p.cloud(.12)),0.,1.)
    dx = (np.roll(p.height,-1,1)-np.roll(p.height,1,1))*p.density*.5
    dy = (np.roll(p.height,-1,0)-np.roll(p.height,1,0))*p.density*.5
    n_ = unit(np.stack([-dx,-dy,np.ones_like(dx)],-1))
    out = np.dstack([n_[...,:2]*.5+.5,np.round(tone*63.)/63.,np.round(np.clip(lichen*(.6+.5*crumb),0.,1.)*31.)/31.])
    Image.fromarray(np.round(out*255.).astype(np.uint8),"RGBA").save(OUT.with_name("orchard_bark.png"),optimize=True)


def sprays():
    """Six pictures of what grew last summer and two of beard lichen, drawn as
    seen from the side of their stem, which starts at the foot of the picture."""
    from PIL import ImageDraw
    from scipy.ndimage import distance_transform_edt
    cell,fine = 256,4
    big = cell*fine
    sheet = np.zeros((cell*2,cell*4,4))
    for pic in range(8):
        rng = np.random.default_rng(700+pic)
        image = [Image.new("F",(big,big)) for _ in range(5)]		# Way in two, drops, cover, wood alone.
        pen = [ImageDraw.Draw(i) for i in image]
        def stroke(a,b,ra,rb):
            """Metres on a picture .36 wide and tall."""
            a,b = np.asarray(a),np.asarray(b)
            d = unit(b-a)
            n = np.array([-d[1],d[0]])
            put = lambda q: (float((q[0]/.36+.5)*big),float((1.-q[1]/.36)*big))
            box = [put(a+n*ra),put(b+n*rb),put(b-n*rb),put(a-n*ra)]
            x,y = put(b)
            w = rb/.36*big
            for p,v in zip(pen,(d[0]*.5+.5,d[1]*.5+.5,None,1.,1.)):
                if v is None: continue
                p.polygon(box,fill=float(v))
                p.ellipse((x-w,y-w,x+w,y+w),fill=float(v))
        def bead(q,r):
            x,y,w = (q[0]/.36+.5)*big,(1.-q[1]/.36)*big,r/.36*big
            pen[2].ellipse((x-w,y-w,x+w,y+w),fill=1.)
            pen[3].ellipse((x-w,y-w,x+w,y+w),fill=1.)
        def twig(q,way,long,r0,r1,order):
            joints = max(2,int(long/rng.uniform(.014,.021)))
            flip = 1. if rng.random()<.5 else -1.
            bow = rng.normal()*.05
            deep = 1.	# A twig that comes at the eye looks short.
            for k in range(joints):
                f = (k+1)/joints
                way += bow+flip*rng.uniform(.04,.20)*(1. if order<2 else 1.6)-.10*way*(order>0)
                flip = -flip
                r = r0+(r1-r0)*f
                e = q+np.array([np.sin(way),np.cos(way)])*long/joints*deep
                if abs(e[0])>.172 or e[1]>.352 or e[1]<.004: return
                stroke(q,e,r0+(r1-r0)*k/joints,r)
                q = e
                # A bud at every joint, a fat one at the end.
                out = way+flip*rng.uniform(.4,.8)
                b = q+np.array([np.sin(out),np.cos(out)])*rng.uniform(.0030,.0052)
                stroke(q,b,r*1.25,r*.7)
                if rng.random()<.10: bead(q+np.array([0.,-.0022]),rng.uniform(.0014,.0021))
                if order<2 and k<joints-1 and rng.random()<(.74 if order==0 else .34):
                    lean = way+flip*rng.uniform(.55,1.15)
                    share = (1.-.55*f)*(.36 if order==0 else .20)*rng.uniform(.25,1.)
                    if rng.random()<.35:
                        # A spur: short, thick for its length, ringed.
                        twig(q.copy(),lean,rng.uniform(.008,.024),r*1.05,r*1.15,2)
                    else: twig(q.copy(),lean,.34*share,r*.80,r1*.92,order+1)
        if pic<6:
            twig(np.array([0.,0.]),rng.normal()*.05,.335,.0021,.00125,0)
            # Often two or three came from one bud.
            s = rng.choice([-1.,1.])
            twig(np.array([0.,.010]),s*rng.uniform(.40,.70),rng.uniform(.17,.27),.0017,.0011,0)
            if pic%2: twig(np.array([0.,.030]),-s*rng.uniform(.35,.75),rng.uniform(.13,.24),.0016,.0011,0)
        else:
            # It hangs, so the threads come together again below.
            for _ in range(58):
                q = np.array([rng.normal()*.026,rng.uniform(0.,.016)])
                way = rng.normal()*.8
                long = .34*rng.uniform(.18,1.)*(1.-min(.7,abs(q[0])*13.))
                r = rng.uniform(.0010,.0019)
                for k in range(12):
                    way = way*.62-q[0]*2.2+rng.normal()*.30
                    e = q+np.array([np.sin(way),np.cos(way)])*long/12.
                    if abs(e[0])>.17 or e[1]>.35: break
                    stroke(q,e,r*(1.-k/16.),r*(1.-(k+1)/16.))
                    q = e
        small = [np.asarray(i).reshape(cell,fine,cell,fine).mean((1,3)) for i in image]
        cover = small[3]
        near = distance_transform_edt(small[4]<.02,return_distances=False,return_indices=True)
        run = [(small[k]/np.maximum(small[4],1e-6))[tuple(near)] for k in (0,1)]
        part = np.dstack(run+[small[2]/np.maximum(cover,.05),cover])
        part[:2],part[:,:2],part[:,-2:] = [.5,1.,0.,0.],[.5,1.,0.,0.],[.5,1.,0.,0.]
        y,x = divmod(pic,4)
        sheet[y*cell:(y+1)*cell,x*cell:(x+1)*cell] = part
    Image.fromarray(np.round(np.clip(sheet,0.,1.)*255.).astype(np.uint8),"RGBA").save(OUT.with_name("orchard_twigs.png"),optimize=True)


def torn(mesh,tree,at,r,rng,count,long,way):
    """Splinters where a limb broke off."""
    for _ in range(count):
        a = rng.uniform(0.,2*np.pi)
        side = unit(np.cross(way,[.3,.2,.9]))*np.cos(a)+unit(np.cross(way,np.cross(way,[.3,.2,.9])))*np.sin(a)
        q = at+side*r*rng.uniform(.2,.85)
        d = unit(way+side*rng.uniform(-.1,.35)+rng.normal(size=3)*.10)
        h = long*rng.uniform(.35,1.)
        line = np.array([q-d*.03,q+d*h*.45,q+d*h])
        e = np.zeros(3)
        tube(mesh,line,np.array([r*rng.uniform(.22,.42),r*.17,.003]),e,e,0.,e+.9,int(a*100),TORN,True)


def write(path,meshes):
    """glTF 2.0. Colour and both coordinates are data for the shader."""
    blob = bytearray()
    views,accessors,out = [],[],[]
    def store(a,kind,part,norm=False,box=False,target=34962):
        a = np.ascontiguousarray(a)
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=a.nbytes,target=target))
        entry = dict(bufferView=len(views)-1,componentType=part,count=len(a),type=kind)
        if norm: entry["normalized"] = True
        if box: entry.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        accessors.append(entry)
        blob.extend(a.tobytes())
        blob.extend(b"\0"*(-len(blob)%4))
        return len(accessors)-1
    def share(a,most):
        assert a.min()>=0. and (a.max(0)<=most).all()
        return np.round(a/np.asarray(most)*65535.).astype("<u2")
    for name,mesh,solid in meshes:
        (p,n,t,uv,uv2,c),faces = mesh.arrays()
        assert len(p)<65536
        attributes = dict(POSITION=store(p.astype("<f4"),"VEC3",5126,box=True),NORMAL=store(n.astype("<f4"),"VEC3",5126),
            TEXCOORD_0=store(share(uv,32. if solid else 1.),"VEC2",5123,True),
            TEXCOORD_1=store(share(uv2,[8.,300.]),"VEC2",5123,True),COLOR_0=store(np.round(np.clip(c,0.,1.)*255.).astype("u1"),"VEC4",5121,True))
        if solid: attributes["TANGENT"] = store(t.astype("<f4"),"VEC4",5126)
        index = store(faces.astype("<u2").reshape(-1),"SCALAR",5123,target=34963)
        out.append(dict(name=name,primitives=[dict(attributes=attributes,indices=index)]))
        print(f"{name:12}{len(p):7} vertices{len(faces):7} triangles")
    scene = dict(asset=dict(version="2.0",generator="Bellwether Orchard"),scene=0,
        scenes=[dict(nodes=list(range(len(out))))],nodes=[dict(name=m["name"],mesh=i) for i,m in enumerate(out)],
        meshes=out,buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
    meta = json.dumps(scene,separators=(",",":")).encode()
    meta += b" "*(-len(meta)%4)
    path.write_bytes(pack("<4sIIII",b"glTF",2,28+len(meta)+len(blob),len(meta),0x4E4F534A)+meta+pack("<II",len(blob),0x004E4942)+blob)


if __name__=="__main__":
    wood,twigs = Mesh(),Mesh()
    west,east = grow(*WEST),grow(*EAST)
    build(west,wood,twigs,leaves=34,apples=8,beards=70,drops=330)
    build(east,wood,twigs,leaves=28,apples=6,beards=60,drops=300)
    rng = np.random.default_rng(1980)
    snag = west.limbs[1][-1]
    torn(wood,west,west.p[snag],west.r[snag],rng,9,.30,unit(west.p[snag]-west.p[west.limbs[1][-3]]))
    hinge = west.limbs[-1][1]
    torn(wood,west,west.p[hinge],.034,rng,6,.16,unit(np.array([.25,.8,.2])))
    # The saw cuts of 1980, a limb share, and which way each one looks.
    for tree,limb,share,way,r,hollow in ((west,0,.80,(.45,.1,1.),.060,True),(west,0,.60,(-1.,.2,.7),.036,False),(west,2,.42,(.2,1.,.9),.030,True),
            (west,3,.40,(.1,.8,1.),.028,False),(west,6,.45,(.6,.1,1.),.019,False),(east,0,.88,(-.55,.1,1.),.046,True),(east,1,.30,(.8,0.,1.),.034,True),
            (east,2,.40,(-.1,1.,.8),.028,False),(east,3,.45,(.1,.7,1.),.022,False),(east,1,.62,(.2,0.,1.),.020,False)):
        scar(wood,tree,limb,share,way,r,int(share*97+r*1000),hollow)
    write(OUT,[("AppleRow",wood,True),("AppleTwigs",twigs,False)])
    bark()
    sprays()
