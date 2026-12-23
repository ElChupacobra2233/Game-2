"""The shirt. Its cloth is let fall over the hanger: threads that do not
stretch, a wall behind it, and gravity. Collar, placket, pockets, buttons and
the metal are laid on the cloth afterwards.

Here x runs to the right of whoever looks at it, y up, z out of the wall.
"""
import numpy as np
from kitchen_shapes import *

WALL = .010


def link(P,free,a,b,rest,stiff):
    """Keep pairs of points at their distance. The slices share no point."""
    d = P[b]-P[a]
    l = np.linalg.norm(d,axis=-1,keepdims=True)
    wa,wb = free[a],free[b]
    s = np.maximum(wa+wb,1e-9)
    c = d*(1.-rest/np.maximum(l,1e-9))/s*stiff
    P[a] += c*wa
    P[b] -= c*wb


def fall(P,free,ring,down,steps,push,rng,gravity=4.5):
    """A closed tube of rows by columns. Ring and down are the lengths of its
    threads for each row."""
    m,n = P.shape[:2]
    V = np.zeros_like(P)
    dt = .009
    ring = ring[:,None,None]; down = down[...,None] if down.ndim==2 else np.repeat(down[:,None,None],n,1)
    S = slice
    for step in range(steps):
        Q = P.copy()
        V *= .965
        V[...,1] -= gravity*dt
        P += V*dt*(free>0)
        for _ in range(16):
            for o in (0,1):		# Round. The number of columns is even.
                i = np.arange(o,n,2); j = (i+1)%n
                link(P,free,(S(None),i),(S(None),j),ring,1.)
                a = np.arange(o,m-1,2)
                link(P,free,(a,),(a+1,),down[a],1.)
            for o in (0,1):
                a = np.arange(o,m-1,2); c = np.arange(n)
                r = np.hypot(ring[a],down[a])
                A = P[a]; 
                for sh in (1,-1):
                    b = np.roll(P[a+1],-sh,1); fb = np.roll(free[a+1],-sh,1); fa = free[a]
                    d = b-P[a]; l = np.linalg.norm(d,axis=-1,keepdims=True)
                    k = d*(1-r/np.maximum(l,1e-9))/np.maximum(fa+fb,1e-9)*.22
                    P[a] += k*fa; P[a+1] = np.roll(b-k*fb,sh,1)
            # It does not like to be bent sharply.
            for o in range(4):
                i = np.arange(o,n,4) if n%4==0 else np.arange(o,n-3,4)
                j = (i+2)%n
                d = P[:,j]-P[:,i]; l = np.linalg.norm(d,axis=-1,keepdims=True)
                k = d*np.minimum(0.,1-2*ring*.96/np.maximum(l,1e-9))/2*.30
                P[:,i] += k*free[:,i]; P[:,j] -= k*free[:,j]
            for o in range(4):
                a = np.arange(o,m-2,4)
                if not len(a): continue
                d = P[a+2]-P[a]; l = np.linalg.norm(d,axis=-1,keepdims=True)
                k = d*np.minimum(0.,1-2*down[a]*.98/np.maximum(l,1e-9))/2*.35
                P[a] += k*free[a]; P[a+2] -= k*free[a+2]
            push(P)
        V = (P-Q)/dt
    return P


def halves(P,gap):
    """Front and back do not pass through one another."""
    n = P.shape[1]
    h = n//2
    f = np.arange(1,h); b = n-f
    d = P[:,f,2]-P[:,b,2]
    k = np.maximum(0.,gap-d)*.5
    P[:,f,2] += k; P[:,b,2] -= k


def behind(P):
    """The wall, and the chair rail that stands out of it, below the hem's last hand."""
    P[...,2] = np.maximum(P[...,2],np.interp(P[...,1],[-0.730,-0.665],[.038,WALL]))


def torso(rng):
    n,m = 72,46
    h = n//2
    long = .70
    ang = np.arange(n)*2*np.pi/n		# 0 on the right, the front half first.
    side = np.where(ang<=np.pi,1.,-1.)
    s = np.r_[np.linspace(1,-1,h+1),np.linspace(-1,1,h+1)[1:-1]]
    v = np.linspace(0,1,m)
    half = np.interp(v,[0,.05,.22,.30,1],[.222,.232,.280,.288,.292])	# Half the width, laid flat.
    P = np.zeros((m,n,3))
    for i,t in enumerate(v):
        w = np.interp(t,[0,.25,1],[.222,.228,.232])
        P[i,:,0] = w*s
        P[i,:,1] = -np.abs(s*.222)*.36*(1-smooth(.0,.35,t))-long*t*(1.-.0)
        P[i,:,2] = WALL+.028+side*np.sqrt(np.clip(1-s*s,0,1))*np.interp(t,[0,.12,.4,1],[.004,.026,.036,.040])
    P[:,:,2] += rng.normal(size=(m,n))*.0025+np.outer(v,.010*np.sin(ang*7+.8)+.008*np.sin(ang*4+2.))
    free = np.ones((m,n,1))
    free[0] = 0.; 
    # The hanger's shoulders: the seam lies on the wire, the ends hang over.
    P[0,:,0] = .222*s; P[0,:,1] = -np.abs(s)*.222*.36-.012*smooth(.80,1.,np.abs(s)); P[0,:,2] = WALL+.030+side*.004*(np.abs(s)<.999)
    ring = half*4/n; ring[0] = np.linalg.norm(P[0,1]-P[0,2])
    ring[1:4] = np.linspace(ring[0]*1.02,ring[4],5)[1:4]
    # Down the chest a buttoned placket keeps the cloth straight.
    def push(P):
        behind(P[1:])
        apart(P[1:])
        halves(P[1:],.007)
        behind(P[1:])
        P[...,2] = np.minimum(P[...,2],WALL+.115)
        # The wire holds the first hand's breadth of the shoulder up.
        y = -np.abs(P[1:6,:,0])*.36-np.arange(1,6)[:,None]*long/(m-1)*1.0
        P[1:6,:,1] = np.minimum(P[1:6,:,1],y+.006)
    P = fall(P,free,ring,np.full(m,long/(m-1)),420,push,rng)
    return P,ring,long


def apart(P,least=.0060):
    """No fold lies over its neighbour."""
    h = P.shape[1]//2
    for j0,j1 in ((np.arange(1,h-1),np.arange(2,h)),(np.arange(2*h-1,h+1,-1),np.arange(2*h-2,h,-1))):
        for o in (0,1):
            a,b = j0[o::2],j1[o::2]
            k = np.maximum(0.,least-(P[:,a,0]-P[:,b,0]))*.5
            P[:,a,0] += k; P[:,b,0] -= k


def sleeve(rng,sign,T):
    n,m = 24,32
    long = .555
    ang = np.arange(n)*2*np.pi/n
    v = np.linspace(0,1,m)
    half = np.interp(v,[0,.15,.5,.88,.90,1],[.108,.100,.084,.066,.058,.056])
    P = np.zeros((m,n,3))
    cx = np.interp(v,[0,.2,1],[.212,.240,.236])
    for i,t in enumerate(v):
        w = half[i]*np.interp(t,[0,.12,1],[.30,.42,.55]); d = half[i]*np.interp(t,[0,.2,1],[.34,.42,.45])
        P[i,:,0] = cx[i]+w*np.cos(ang)
        P[i,:,2] = WALL+.036+d*np.sin(ang)
        # The seam runs from the shoulder down to the armpit, on the inside.
        P[i,:,1] = (-.090-.100*(1-np.cos(ang)))*(1-t)+(-.078-long)*t
    # It is sewn to the body as that has come to hang.
    body = Cloth(T)
    phi = (1-np.cos(ang))/2		# 0 on the shoulder, 1 in the armpit.
    c = np.interp(phi,[0,.12,.5,.85,1],[.2,1.0,2.6,1.9,.2])*np.where(np.sin(ang)>=0,1.,-1.)
    col = c if sign>0 else T.shape[1]/2-c
    y = np.interp(phi,[0,.5,1],[.000,.085,.215])
    p,_ = body.at(y/(.70/(T.shape[0]-1)),np.mod(col,T.shape[1]),.0012)
    P[0] = p*[sign,1,1]
    P[1:,:,2] += (rng.normal(size=(m,n))*.003+.006*np.sin(v*19+1)[:,None])[1:]
    P[1:,:,0] += .004*np.sin(v*23+2*sign)[1:,None]
    top = P[0].copy()
    free = np.ones((m,n,1)); free[0] = 0.
    ring = half*4/n*.98
    def push(P):
        P[1:,:,2] = np.maximum(P[1:,:,2],WALL+.002)
        halves(P[1:],.009)
        P[1:,:,2] = np.maximum(P[1:,:,2],WALL+.002)
        lim = np.interp(v,[0,.10,.3,1],[.175,.195,.204,.206])[:,None]
        P[1:,:,0] = np.maximum(P[1:,:,0],lim[1:])
        P[1:,:,0] = np.minimum(P[1:,:,0],.292)
    P = fall(P,free,ring,(long+.012+top[None,:,1]*1.+.078)*np.ones((m,1))/(m-1)*1.045,420,push,rng)
    P[...,0] *= sign
    return P


def normals(P):
    """From the faces round each point, so that a sharp fold keeps its sides."""
    m,n = P.shape[:2]
    q = np.concatenate([P,P[:,:1]],1)
    a,b,c,d = q[:-1,:-1],q[1:,:-1],q[1:,1:],q[:-1,1:]
    one,two = un(np.cross(b-a,c-a)),un(np.cross(c-a,d-a))
    N = np.zeros_like(P); j = np.arange(n); k = (j+1)%n
    for g,corners in ((one,((0,j),(1,j),(1,k))),(two,((0,j),(1,k),(0,k)))):
        for down,col in corners: N[down:m-1+down,col] += g
    N = un(N)
    if ((P-P.mean(1,keepdims=True))*N).sum()<0: N = -N
    return N


class Cloth:
    """Points on the tube, by column and row as real numbers."""

    def __init__(self,P):
        from scipy.interpolate import RectBivariateSpline
        self.m,self.n = P.shape[:2]
        wrap = np.concatenate([P[:,-4:],P,P[:,:5]],1)
        N = normals(P); wn = np.concatenate([N[:,-4:],N,N[:,:5]],1)
        r,c = np.arange(self.m),np.arange(-4,self.n+5)
        self.f = [RectBivariateSpline(r,c,wrap[...,k]) for k in range(3)]
        self.g = [RectBivariateSpline(r,c,wn[...,k],kx=1,ky=1) for k in range(3)]

    def at(self,r,c,lift=0.):
        r,c = np.asarray(r,float),np.asarray(c,float)
        p = np.stack([f.ev(r,c) for f in self.f],-1); n = un(np.stack([g.ev(r,c) for g in self.g],-1))
        return p+n*np.asarray(lift)[...,None] if np.ndim(lift) else p+n*lift,n

    def patch(self,rows,cols,lift=.0016,nu=6,nv=8,line=None,edge=True):
        """A piece sewn on: its face, and an edge down to the shirt. Line says
        for a share across how far down it reaches, in shares."""
        u,v = np.meshgrid(np.linspace(0,1,nu+1),np.linspace(0,1,nv+1),indexing="ij")
        reach = np.ones_like(u) if line is None else line(u)
        R,C = rows[0]+(rows[1]-rows[0])*v*reach,cols[0]+(cols[1]-cols[0])*u
        rim = np.minimum(np.minimum(u,1-u)*nu,np.minimum(v,1-v)*nv)
        L = lift*(1+.35*np.clip(rim,0,1))
        p,n = self.at(R,C,L)
        g = un(np.cross(np.gradient(p,axis=0),np.gradient(p,axis=1)))
        g *= np.sign((g*n).sum(-1,keepdims=True)+1e-9)
        uv = np.stack([u*.12,1-v*.14],-1)
        parts = [skin(p,g,np.ones(u.shape),uv)]
        if edge:
            i = np.r_[[(k,0) for k in range(nu+1)],[(nu,k) for k in range(1,nv+1)],[(k,nv) for k in range(nu-1,-1,-1)],[(0,k) for k in range(nv-1,-1,-1)]]
            top = p[i[:,0],i[:,1]]; low = self.at(R[i[:,0],i[:,1]],C[i[:,0],i[:,1]],-.0004)[0]
            mid = p[nu//2,nv//2]
            out = un(np.gradient(top,axis=0)); nn = n[i[:,0],i[:,1]]
            side = np.cross(out,nn); side *= np.sign(((top-mid)*side).sum(-1,keepdims=True)+1e-9)
            parts.append(skin(np.stack([top,low]),np.stack([un(side+nn*.5),side]),np.ones((2,len(i)))*.5,np.stack([np.stack([np.arange(len(i))*.004,np.full(len(i),z)],-1) for z in (0,.004)])))
        return join(parts)


def tubes(P,scale):
    m,n = P.shape[:2]
    N = normals(P)
    q = np.concatenate([P,P[:,:1]],1); N = np.concatenate([N,N[:,:1]],1)
    c,r = np.meshgrid(np.arange(n+1),np.arange(m))
    return skin(q,N,np.ones(q.shape[:2]),np.stack([c*scale[0],-r*scale[1]],-1))


def simulate():
    """The fall takes a few seconds, so its end is kept."""
    import hashlib,inspect
    from kitchen import BUILD
    key = hashlib.sha1("".join(inspect.getsource(f) for f in (link,fall,halves,apart,behind,torso,sleeve,Cloth)).encode()).hexdigest()[:12]
    path = BUILD/"cache"/("shirt_"+key+".npz")
    if path.exists():
        z = np.load(path); return z["t"],z["l"],z["r"]
    rng = np.random.default_rng(7)
    t,_,_ = torso(rng); l,r = sleeve(rng,-1.,t),sleeve(rng,1.,t)
    path.parent.mkdir(parents=True,exist_ok=True)
    np.savez(path,t=t,l=l,r=r)
    return t,l,r


def make(s):
    from kitchen import F,W0,hanger,screw
    T,L,R = simulate()
    up = .315
    place = lambda m: m.move(y=up).turn("y",90).move(W0,F+1.42,-.42)
    grey = lumps(3,.12)
    def c(m,patch="cloth",mode="uv",**k): s.add("Shirt",place(m),patch,mode,**k)
    n,m = T.shape[1],T.shape[0]
    c(tubes(T,(.0150,.0156)),wear=None)
    # Its inside, seen at the hem and the neck.
    for P in (L,R): c(tubes(P,(.0150,.018)),tint=(.97,.96,.95))
    C = Cloth(T)
    mid = n/4		# The column in the middle of the front.
    k = .288*4/n
    inch = lambda x: mid-x/k		# Columns run from right to left.
    row = lambda y: y/(.70/(m-1))
    # Placket and buttons.
    c(C.patch((row(.045),m-1.02),(inch(-.017),inch(.017)),.0017,3,40),tint=(1.03,1.03,1.03))
    for i in range(7):
        r = row(.075+i*.094)
        p,q = C.at(np.array([r]),np.array([inch(.001)]),.0028)
        b = lathe([(0,-.0006),(.0054,-.0006),(.0057,.0006),(.0050,.0018),(.0036,.0011),(0,.0011)],12,.0004,1)
        c(turned(b,p[0],q[0]),"plastic",tint=(.42,.33,.22))
        for a in range(4):
            w = lathe([(.0006,0),(0,.0002)],5).move(.0012*np.cos(a*pi/2+.7),.00112,.0012*np.sin(a*pi/2+.7))
            c(turned(w,p[0],q[0]),"rubber")
    # Pockets with a flap that comes to a point.
    for sg in (-1,1):
        a,b = inch(sg*.052),inch(sg*.166)
        c(C.patch((row(.215),row(.345)),(a,b),.0024,8,9,lambda u: np.where((u<.04)|(u>.96),.955,1.)))
        c(C.patch((row(.205),row(.262)),(a+.06*sg*-1,b-.06*sg*-1),.0036,8,4,lambda u: .74+.26*(1-np.abs(2*u-1))),tint=(1.03,1.03,1.02))
        p,q = C.at(np.array([row(.248)]),np.array([(a+b)/2]),.0052)
        c(turned(lathe([(0,-.0006),(.0054,-.0006),(.0057,.0006),(.0050,.0018),(.0036,.0011),(0,.0011)],12,.0004,1),p[0],q[0]),"plastic",tint=(.42,.33,.22))
        # A pleat down the pocket.
        c(C.patch((row(.262),row(.343)),((a+b)/2-1.1,(a+b)/2+1.1),.0030,2,6))
    # The star, wearer's left, and the plate on the other side.
    p,q = C.at(np.array([row(.158)]),np.array([inch(.106)]),.0030)
    star(c,p[0],un(q[0]+[0,.05,.6]))
    p,q = C.at(np.array([row(.180)]),np.array([inch(-.109)]),.0058)
    pl = loft(.066,.017,.0015,[(0,0),(0,.0012,.0004),(-.0006,.0016),(-.001,.0016)],2,.0004,1)
    pl.uv = pl.p[:,:2]/[.066,.017]+.5
    c(facing(pl,p[0],un(q[0]+[0,.05,.6])),"nameplate","unit")
    # Seams where the sleeves are set in.
    for P,sg in ((L,-1),(R,1)):
        q = P[0]*1.; q = np.vstack([q])
        c(tube(q+[0,0,.0005],.0022,n=5,closed=True),tint=(.93,.92,.90))
        # Cuffs: a doubled band at the end, with one button.
        D = Cloth(P)
        i = P.shape[0]
        c(ring_(D,i-3.6,i-1.0,.0020),tint=(1.02,1.02,1.01))
    collar(c)
    # The hanger, and the nail that carries all of it.
    hook,tri = hanger(.075,.205)
    wire = join([tube(H.curve(hook,4),.00140,n=6),tube(tri[:5],.00140,n=5),tube(tri[-5:],.00140,n=5)]).move(y=.030,z=WALL+.030)
    c(wire,"steel",tint=(.62,.58,.52))
    c(tube([(.0025,.012,WALL+.030),(.001,.001,WALL+.030),(0,-.009,WALL+.030)],.0031,n=6),"steel",tint=(.55,.52,.46))
    nail = join([tube([(-.004,.056,-.002),(-.004,.0575,WALL+.040)],.0016,n=6),lathe([(0,0),(.0045,0),(.0045,.0016),(0,.0022)],10,.0004,1,axis="z").move(-.004,.0575,WALL+.039)])
    c(nail,"iron",tint=(1.8,1.6,1.4))


def ring_(C,r0,r1,lift):
    a = np.linspace(0,C.n,C.n+1)
    rows = []
    for r,l in ((r0,-.0004),(r0+.03,lift),(r1-.2,lift),(r1,lift*.9),(r1,-.001)): rows.append(C.at(np.full(len(a),r),a,l))
    p = np.array([x[0] for x in rows]); n = np.array([x[1] for x in rows])
    n[0] = un(n[0]+[0,.8,0]); n[-1] = un(n[-1]*.4+[0,-1.,0])
    return skin(p,n,np.ones(p.shape[:2]),np.stack([np.stack([a*.012,np.full(len(a),z)],-1) for z in (0,.002,.03,.05,.052)]))


def frame(way,up=(0,1,0)):
    z = un(np.asarray(way,float)); x = un(np.cross(up,z)); y = np.cross(z,x)
    return np.array([x,y,z])


def facing(m,at,way):
    """What looks along z now looks along way."""
    A = frame(way)
    return m.like(m.p@A+at,m.n@A)


def turned(m,at,way): return facing(m.turn("x",90),at,way)


def star(c,at,way):
    """Five points with a ridge down each, and little balls on their tips."""
    pts = 5
    R,r = .034,.0150
    P,N,U,T = [],[],[],[]
    ring = []
    for i in range(pts*2):
        a = pi/2+i*pi/pts
        q = R if i%2==0 else r
        ring.append((q*np.cos(a),q*np.sin(a)))
    ring = np.array(ring)
    flat_,top = .0010,.0042
    centre = np.array([0,0,top])
    for i in range(pts*2):
        a,b = ring[i],ring[(i+1)%(pts*2)]
        # The middle carries the medal, so the ridges end at its rim.
        ia,ib = a/np.linalg.norm(a)*.0128,b/np.linalg.norm(b)*.0128
        q = np.array([[*a,flat_],[*b,flat_],[*ib,.0034],[*ia,.0034]])
        # The points are higher along their middle than at their sides.
        tip = i%2==0
        (q[0] if tip else q[1])[2] = .0019
        for t in ((0,1,2),(0,2,3)):
            v = q[list(t)]; g = np.cross(v[1]-v[0],v[2]-v[0]); g = un(g*np.sign(g[2]))
            k = len(P); P += list(v); N += [g]*3; U += [x[:2]/.074+.5 for x in v]; T.append((k,k+1,k+2))
        e = np.array([[*a,-.0006],[*b,-.0006],[*q[1]],[*q[0]]]); d = b-a; o = un(np.array([d[1],-d[0],0.]))
        k = len(P); P += list(e); N += [o]*4; U += [x[:2]/.074*1.0+.5 for x in e]; T += [(k,k+1,k+2),(k,k+2,k+3)]
    U = np.clip(np.array(U),.02,.98)
    # The body keeps clear of the medal in the middle of the patch.
    U = np.where(np.linalg.norm(U-.5,axis=1,keepdims=True)<.20,.5+(U-.5)*1.28,U)
    c(facing(Mesh(P,N,T,.6,U),at,way),"badge","unit")
    disc = lathe([(.0145,.0024),(.0145,.0036),(.0134,.0046),(.0124,.0040),(0,.0044)],28,.0005,1,axis="z")
    disc.uv = disc.p[:,:2]/.074+.5
    c(facing(disc,at,way),"badge","unit")
    for i in range(0,pts*2,2):
        b = lathe([(0,-.0021),(.0021,-.0008,.001),(.0021,.0008,.001),(0,.0021)],8,.001,1,axis="z").move(*(ring[i]*1.03),.0014)
        c(facing(b,at,way),"brass")


def collar(c):
    """Stand and fall of a collar, buttoned to the last button but one."""
    z0 = WALL+.030
    # The stand: an oval open in front.
    a = np.linspace(-.40,pi+.40,25)		# From the right front round the back to the left front.
    b = np.linspace(-pi*.5+.28,1.5*pi-.28,29)
    ox = lambda q,r: np.stack([r*.070*np.cos(q),0*q,z0+.004+r*.030*np.sin(-q)],-1)
    front = lambda q: np.clip(-np.sin(q),0,1)
    base = lambda q: -.012-.050*front(q)**1.6
    rows = []
    for y,r in ((0.,1.02),(.012,1.0),(.028,.97)):
        p = ox(b,r); p[:,1] = base(b)+y; rows.append(p)
    P = np.array(rows)
    inside = cloth(P); 
    for sg in (1,-1):
        g = un(P-np.array([0,P[...,1].mean(),z0+.004])*[1,0,1]-P*[0,1,0])
        n = inside.n*np.sign((inside.n*g.reshape(-1,3)).sum(1,keepdims=True)+1e-9)*sg
        c(Mesh(P.reshape(-1,3)+n*.0007,n,inside.t,1.,np.stack(np.broadcast_arrays(np.linspace(0,.4,29)[None],np.array([0,.012,.028])[:,None]),-1).reshape(-1,2)),tint=(.98,.97,.95) if sg>0 else (.80,.77,.70))
    # The fall: over the top edge and down outside, long at the points.
    long = lambda q: .040+.036*front(q)**3.0
    rows = []
    for t,out,lift in ((0.,.97,.0000),(.03,1.00,.0035),(.12,1.06,.0030),(.30,1.13,0),(.55,1.19,0),(.80,1.24,0),(1.,1.27,0)):
        p = ox(b,out)
        f = front(b)
        p[:,1] = base(b)+.028+lift-long(b)*t
        # The points spread apart and lie on the chest.
        spread = f**4*t
        p[:,0] += np.sign(np.cos(b))*spread*.022
        p[:,2] += f**2*t*.0035+.004*t*(1-f)
        rows.append(p)
    P = np.array(rows)
    m = cloth(P)
    g = P-np.array([0,0,z0+.004]); g[...,1] = .3
    uv = np.stack(np.broadcast_arrays(np.linspace(0,.42,29)[None],np.linspace(0,.075,7)[:,None]),-1).reshape(-1,2)
    for sg in (1,-1):
        n = m.n*np.sign((m.n*g.reshape(-1,3)).sum(1,keepdims=True)+1e-9)*sg
        c(Mesh(P.reshape(-1,3)+n*.0009,n,m.t,1.,uv),tint=(1.03,1.03,1.02) if sg>0 else (.85,.82,.76))
    # Bound edge all along the fall.
    edge = np.vstack([P[1:,0],P[-1,1:-1],P[1:,-1][::-1]])
    c(tube(edge,.0013,n=5),tint=(1.,.99,.97))
