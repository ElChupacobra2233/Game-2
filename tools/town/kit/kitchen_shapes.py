"""Shapes for the kitchen: what tools/station/hall_shapes.py has, with a place
on the material for each point, and a shop that lays them on the sheet.

A mesh carries uv in metres of material when it was turned, bent or lofted.
Everything else is laid on from its six sides. Pieces that are longer than
their patch are cut where the patch begins again, so uv stays inside 0..1.
"""
from math import pi
from pathlib import Path
import sys
import numpy as np
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
for folder in ("station","storm"): sys.path.insert(0,str(ROOT/"tools"/folder))
import hall_shapes as H
from hall_shapes import Mesh,join,smooth,lumps,rounded,curve
from car_shop import Works


def un(v): return v/np.maximum(1e-12,np.linalg.norm(v,axis=-1,keepdims=True))


def prof(points,r=.0015,seg=2,inner=None):
    """A line with eased corners. Its outside is on the right of the way it
    runs. A point may carry its own radius. Gives points, normals, exposure."""
    xy = np.array([p[:2] for p in points],float)
    rad = [p[2] if len(p)>2 else r for p in points]
    Q,N,E = [],[],[]
    right = lambda d: np.array([d[1],-d[0]])
    for i in range(len(xy)):
        if i in (0,len(xy)-1):
            d = un(xy[1]-xy[0]) if i==0 else un(xy[-1]-xy[-2])
            Q.append(xy[i]); N.append(right(d)); E.append(1.); continue
        a,b = xy[i]-xy[i-1],xy[i+1]-xy[i]
        la,lb = np.linalg.norm(a),np.linalg.norm(b)
        a,b = a/la,b/lb
        bend = np.arctan2(a[0]*b[1]-a[1]*b[0],a@b)
        if abs(bend)<.05 or rad[i]==0:
            Q.append(xy[i]); N.append(un(right(a)+right(b))); E.append(1.); continue
        back = min(rad[i]*abs(np.tan(bend/2)),.48*la,.48*lb)
        s,e = xy[i]-a*back,xy[i]+b*back
        n = max(1,int(round(seg*abs(bend)/(pi/2))))
        for k in range(n+1):
            t = k/n
            Q.append((1-t)**2*s+2*t*(1-t)*xy[i]+t*t*e)
            N.append(un(right(a)*(1-t)+right(b)*t)); E.append(0. if bend>0 else 1.)
    if inner:
        q,n,e = [Q[0]],[N[0]],[E[0]]
        for i in range(1,len(Q)):
            gap = np.linalg.norm(Q[i]-Q[i-1])
            if gap>2.5*inner:
                w = (Q[i]-Q[i-1])/gap
                if E[i-1]==0: q.append(Q[i-1]+w*inner); n.append(N[i-1]); e.append(1.)
                if E[i]==0: q.append(Q[i]-w*inner); n.append(N[i]); e.append(1.)
            q.append(Q[i]); n.append(N[i]); e.append(E[i])
        Q,N,E = q,n,e
    return np.array(Q),np.array(N),np.array(E)


def _long(q): return np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=-1))]


def skin(rows,normals,e,uv):
    m = H.strip(rows,normals,e)
    m.uv = np.asarray(uv,float).reshape(-1,2)
    return m


def lathe(points,n=24,r=.0015,seg=2,axis="y",inner=None,arc=1.,smooth_=False):
    """Turned from (radius, height)."""
    if points[0][0]==0. and points[-1][0]==0.:
        # Closed on its axis: then it is clear which side is the outside.
        x,y = np.array([p[0] for p in points]),np.array([p[1] for p in points])
        if (x*np.roll(y,-1)-np.roll(x,-1)*y).sum()<0: points = points[::-1]
    q,m,e = prof(points,0. if smooth_ else r,seg,inner)
    a = np.linspace(0.,2*pi*arc,n+1)
    rows = np.stack([np.stack([q[:,0]*np.sin(b),q[:,1],q[:,0]*np.cos(b)],1) for b in a])
    nor = np.stack([np.stack([m[:,0]*np.sin(b),m[:,1],m[:,0]*np.cos(b)],1) for b in a])
    big = q[:,0].max()
    uv = np.stack(np.broadcast_arrays(a[:,None]*big,_long(q)[None]),-1)
    mesh = skin(rows,nor,np.broadcast_to(e,rows.shape[:2]),uv)
    if axis=="z": mesh = mesh.turn("x",90)
    if axis=="x": mesh = mesh.turn("z",-90)
    return mesh


def spun(points,n=24,count=5,**k):
    """Turned from a soft line through a few points."""
    return lathe(H.curve([(*p,0.) for p in points],count)[:,:2],n,smooth_=True,**k)


def loft(w,h,r,points,corner=4,er=.0015,seg=2,cap=True,bulge=0.,inner=None,foot=False):
    """A round-cornered plate in the XY plane, its edge drawn as (out, z).
    Out is measured from the rim, so it is mostly negative."""
    q,m,e = prof(points,er,seg,inner)
    A,C = [],[]
    for k,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(corner+1):
            a = (k+i/corner)*pi/2
            A.append((np.cos(a),np.sin(a))); C.append((sx,sy))
    A,C = np.array(A+A[:1]),np.array(C+C[:1])
    rows,nor = [],[]
    for (o,z),(a,b) in zip(q,m):
        rr = r+o
        c = np.array([w/2-r,h/2-r])+min(0.,rr)
        xy = C*np.maximum(c,0.)+A*max(0.,rr)
        rows.append(np.c_[xy,np.full(len(xy),z)])
        nor.append(np.c_[A*a,np.full(len(xy),b)])
    rows,nor = np.array(rows),np.array(nor)
    mesh = H.strip(rows,nor,np.broadcast_to(e[:,None],rows.shape[:2]))
    parts = [mesh]
    for on,ring,z in ((cap,rows[-1],1.),(foot,rows[0],-1.)):
        if not on: continue
        ring = ring[:-1]
        mid = ring.mean(0)
        k = len(ring)
        if bulge and z>0:
            # A soft crown: rings towards the middle.
            P,N = [],[]
            for t in (1.,.72,.42,.14):
                p = mid+(ring-mid)*t
                P.append(p+[0,0,bulge*(1-t*t)])
                N.append(un(np.c_[(ring-mid)[:,:2]/np.array([w,h])**2*4*2*bulge*t,np.ones(k)]))
            P,N = np.array(P),np.array(N)
            P,N = np.concatenate([P,P[:,:1]],1),np.concatenate([N,N[:,:1]],1)
            parts.append(H.strip(P,N,1.))
            parts.append(Mesh(np.vstack([P[-1][:-1],mid+[0,0,bulge]]),np.tile([0,0,1.],(k+1,1)),[(k,i,(i+1)%k) for i in range(k)]))
        else:
            parts.append(Mesh(np.vstack([ring,mid]),np.tile([0,0,z],(k+1,1)),[(k,i,(i+1)%k) for i in range(k)]))
    return join(parts)


def tube(path,a,b=None,n=8,up=None,power=1.,closed=False,e=.6,ends=True):
    """Bent rod, with round ends unless it is closed."""
    p = np.array(path,float)
    a = np.array(np.broadcast_to(a,len(p)),float)
    b = a.copy() if b is None else np.array(np.broadcast_to(b,len(p)),float)
    if ends and not closed:
        def tip(q,way,ra,rb):
            t = np.array([.92,.55,0.])
            s = np.array([.38,.84,1.])
            d = min(ra,rb)*.8
            return [q+way*d*x for x in t],[ra*x for x in s],[rb*x for x in s]
        w0,w1 = un(p[0]-p[1]),un(p[-1]-p[-2])
        q0,a0,b0 = tip(p[0],w0,a[0],b[0])
        q1,a1,b1 = tip(p[-1],w1,a[-1],b[-1])
        p = np.vstack([q0[:1],p,q1[:1]])
        a = np.r_[a0[:1],a,a1[:1]]; b = np.r_[b0[:1],b,b1[:1]]
    m = H.tube(p,a,b,n,closed,up,power,e,caps=ends and not closed)
    rows = len(p)+(1 if closed else 0)
    line = _long(np.vstack([p,p[:1]]) if closed else p)
    around = np.linspace(0.,2*pi*max(a.max(),b.max()),n+1)
    uv = np.zeros((len(m.p),2))
    uv[:rows*(n+1)] = np.stack(np.broadcast_arrays(line[:,None],around[None]),-1).reshape(-1,2)
    if len(m.p)>rows*(n+1): uv[rows*(n+1):] = [line.mean(),around.mean()]
    m.uv = uv
    return m


def box(x,y,z,r=.0015,seg=1,skip="",cut=(0,0,0),inner=9.):
    return H.box(x,y,z,r,seg,cut,inner,skip)


def grid(f,nu,nv,flip=False,uv=None):
    """A free surface: f takes u and v from 0 to 1. Uv in the same shares."""
    line = lambda k: np.asarray(k,float) if hasattr(k,"__len__") else np.linspace(0.,1.,k+1)
    u,v = np.meshgrid(line(nu),line(nv),indexing="ij")
    at = lambda a,b: np.stack(np.broadcast_arrays(*f(a,b)),-1).astype(float)
    h = 1e-3
    n = np.cross(at(u+h,v)-at(u-h,v),at(u,v+h)-at(u,v-h))
    n = un(n)*(-1. if flip else 1.)
    return skin(at(u,v),n,np.ones(u.shape),np.stack([u,v],-1) if uv is None else np.stack(np.broadcast_arrays(*uv(u,v)),-1))


def cloth(P,close=False,flip=False,uv=None):
    """A surface through rows of points, normals from the points."""
    if close:
        q = np.concatenate([P[:,-2:-1],P,P[:,1:2]],1)
        dv = q[:,2:]-q[:,:-2]
    else: dv = np.gradient(P,axis=1)
    du = np.gradient(P,axis=0)
    n = un(np.cross(du,dv))*(-1. if flip else 1.)
    return skin(P,n,np.ones(P.shape[:2]),uv if uv is not None else np.zeros(P.shape[:2]+(2,)))


def cut_grid(T):
    """Cut triangles (n,3,k), uv in the last two columns in patches, at the
    whole numbers, and bring each back into the first patch."""
    for c in (-2,-1):
        done = []
        for _ in range(40):
            v = T[:,:,c]
            low = np.floor(v.min(1)+1e-5)
            over = v.max(1)>low+1.+1e-5
            done.append(T[~over])
            T = T[over]
            if not len(T): break
            s = T[:,:,c]-(np.floor(T[:,:,c].min(1)+1e-5)+1.)[:,None]
            s = np.where(np.abs(s)<1e-7,1e-7,s)
            neg = s<0
            alone = np.where(neg.sum(1)==1,neg.argmax(1),(~neg).argmax(1))
            r = np.arange(len(T))
            a,b,d = T[r,alone],T[r,(alone+1)%3],T[r,(alone+2)%3]
            sa,sb,sd = s[r,alone],s[r,(alone+1)%3],s[r,(alone+2)%3]
            ab = a+(b-a)*(sa/(sa-sb))[:,None]
            ad = a+(d-a)*(sa/(sa-sd))[:,None]
            T = np.concatenate([np.stack([a,ab,ad],1),np.stack([ab,b,d],1),np.stack([ab,d,ad],1)])
        T = np.concatenate(done)
        T[:,:,c] -= np.floor(T[:,:,c].mean(1)+1e-6)[:,None]
    return T


class Shop:
    def __init__(self,sheet,seed=11):
        self.sheet = sheet
        self.nodes = {}
        self.give = 3.2
        self.log = []
        self.rng = np.random.default_rng(seed)

    def works(self,node,surface="sheet"):
        return self.nodes.setdefault(node,{}).setdefault(surface,Works(self.sheet))

    def add(self,node,mesh,patch,mode="auto",grain=None,tint=(1.,1.,1.),wear=None,surface="sheet",swap=False,part=(0.,0.,1.,1.),at=None,scale=1.):
        """Mode box lays the patch on in metres from six sides, uv takes the
        metres the mesh carries, unit takes shares of the whole patch. Wear is
        the tint at an arris. At fixes where the patch begins, in metres."""
        if not len(mesh.t): return
        if mode=="auto": mode = "uv" if np.ptp(mesh.uv)>0 else "box"
        t = mesh.t
        P,N = mesh.p[t],mesh.n[t]
        E = mesh.e[t][...,None]
        # A flat side is not worn because its corners are.
        E = np.where((np.ptp(N,axis=1).max(1)<.02)[:,None,None],1.,E)
        tone = np.asarray(tint,float)*mesh.tone[t]
        if wear is not None: tone = tone*(1.-(1.-E)*(1.-np.asarray(wear,float)))
        size = np.array(self.sheet.metres[patch])*scale
        if mode=="unit":
            a = mesh.uv[t]*[part[2],part[3]]+[part[0],part[1]]
            a = np.clip(a,0.,1.)
        elif mode=="uv":
            a = mesh.uv[t][...,::-1] if swap else mesh.uv[t].copy()
            a = self._settle(a,size,at)
        else:
            side = np.abs(N.mean(1)).argmax(1)
            a = np.zeros(P.shape[:2]+(2,))
            for k in range(3):
                own = side==k
                if not own.any(): continue
                i,j = {0:(2,1),1:(0,2),2:(0,1)}[k]
                if grain is not None:
                    g = "xyz".index(grain)
                    if g==j: i,j = j,i
                a[own] = self._settle(P[own][...,[i,j]],size,at)
        T = np.concatenate([P,N,tone,E,a],-1)
        if mode!="unit": T = cut_grid(T)
        k = T.reshape(-1,T.shape[-1])
        import sys
        self.log.append((node,sys._getframe(1).f_lineno,sys._getframe(2).f_lineno,sys._getframe(3).f_lineno,patch,len(t),len(T)))
        w = self.works(node,surface)
        w.tone,w.data = np.clip(k[:,6:9],0.,1.),np.c_[1.-k[:,9],np.full(len(k),(len(self.log)%50)/50.)]	# The second tells the pieces apart until they are thinned.
        w.put(k[:,:3],k[:,3:6],np.broadcast_to([1.,0.,0.],(len(k),3)),self.sheet.at(patch,np.clip(k[:,10],0,1),np.clip(k[:,11],0,1)),
            np.arange(len(k)).reshape(-1,3))

    def _settle(self,a,size,at):
        low,high = a.reshape(-1,2).min(0),a.reshape(-1,2).max(0)
        # A little too long: rather drawn out than cut.
        if at is None:
            much = (high-low)/(size*.98)
            fit = np.where((much>1.)&(much<self.give),much,1.)
            a = a/fit; low,high = low/fit,high/fit
        if at is None:
            room = size-(high-low)
            shift = np.where(room>0.,self.rng.random(2)*np.maximum(room,0.),self.rng.random(2)*size)-low
        else: shift = -np.asarray(at,float)
        return (a+shift)/size


def tris(mesh):
    """Number of triangles in the works."""
    return sum(len(f) for f in mesh.faces)
