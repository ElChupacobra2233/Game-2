"""Looking at the kitchen without the game: one blue burner, one flashlight.

Rays from embree, the sheets read as the game reads them, soft shadows, one
bounce. Not the picture of the game, but the same light on the same shapes.
"""
import numpy as np
from PIL import Image
from kitchen_shapes import un,smooth

LINEAR = lambda c: np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
EYE = 1.91
DEBUG = False
VIEWS = {
    "door":((-8.75,EYE,.95),(-11.2,1.35,-.35),72),
    "stove":((-9.42,EYE-.05,-.35),(-9.45,1.30,-1.4),62),
    "table":((-10.05,EYE,-.10),(-10.85,1.12,.55),60),
    "seat":((-10.0,1.62,.53),(-11.3,1.05,.50),66),
    "blanket":((-11.1,1.75,-.15),(-11.62,.95,.55),52),
    "hem":((-11.75,1.75,-.30),(-12.62,1.52,-.42),56),
    "shirt":((-11.35,EYE,-.30),(-12.65,1.76,-.42),56),
    "shirtclose":((-12.0,EYE,-.15),(-12.65,1.95,-.42),50),
    "phone":((-9.75,EYE,.75),(-9.85,1.55,1.7),62),
    "counter":((-11.0,EYE,-.30),(-11.05,1.30,-1.5),70),
    "icebox":((-11.3,EYE,.0),(-12.4,1.15,-1.45),66),
    "west":((-10.9,EYE,-.4),(-12.65,1.8,.75),66),
    "up":((-10.2,EYE,-.3),(-11.6,2.85,.35),74),
    "east":((-10.9,EYE,-.55),(-8.5,1.6,.35),76),
    "pad":((-10.35,1.80,.50),(-10.74,1.15,.52),52),
    "burner":((-9.35,1.62,-.70),(-9.28,1.33,-1.26),46),
    "key":((-10.55,1.45,.30),(-10.73,1.156,.48),40),
    "floor":((-9.3,EYE,.9),(-9.6,.4,-.3),70),
    "cutlery":((-10.25,1.55,.70),(-10.52,1.15,.62),50),
    "drain":((-11.6,EYE,-.65),(-11.62,1.32,-1.4),44),
    "shoulder":((-12.15,EYE,-.75),(-12.62,2.0,-.60),46),
    "chair":((-9.0,1.5,-.25),(-9.95,.80,.5),50),
}


class Scene:
    def __init__(self,s,placed):
        from embreex import rtcore_scene
        from embreex.mesh_construction import TriangleMesh
        self.colour,self.relief = np.asarray(s.sheet.colour,np.float32),np.asarray(s.sheet.relief,np.float32)
        P,N,T,U,C,M,Ft = [],[],[],[],[],[],[]
        k = 0
        for name,parts in s.nodes.items():
            at = np.array(placed.get(name,(0,0,0)),float)
            for kind,m in parts.items():
                if kind=="glass" and name=="Panes": continue
                (p,n,t,uv,c,_,_),f = m.arrays()
                P.append(p+at); N.append(n); T.append(t); U.append(uv); C.append(c); Ft.append(f+k)
                M.append(np.full(len(f),{"sheet":0,"glass":1,"tea":2,"paper":3}[kind])); k += len(p)
        self.P,self.N,self.T,self.U,self.C,self.F,self.M = (np.concatenate(a) for a in (P,N,T,U,C,Ft,M))
        self.scene = rtcore_scene.EmbreeScene()
        TriangleMesh(self.scene,self.P.astype(np.float32),self.F.astype(np.int32))
        solid = self.F[self.M!=1]
        self.shade = rtcore_scene.EmbreeScene()
        TriangleMesh(self.shade,self.P.astype(np.float32),solid.astype(np.int32))

    def hit(self,o,d):
        r = self.scene.run(o.astype(np.float32),d.astype(np.float32),output=True)
        i = r["primID"]; ok = i>=0
        return ok,i,r["tfar"],r["u"],r["v"]

    def surface(self,i,u,v,d):
        f = self.F[i]
        w = np.stack([1-u-v,u,v],-1)[...,None]
        get = lambda a: (a[f]*w).sum(1)
        p,n,t,uv,c = get(self.P),un(get(self.N)),get(self.T),get(self.U),get(self.C)
        m = self.M[i]
        def read(im):
            x,y = np.clip(uv[:,0]*2048-.5,0,2046.99),np.clip(uv[:,1]*2048-.5,0,2046.99)
            a,b = x.astype(int),y.astype(int); fx,fy = (x-a)[:,None],(y-b)[:,None]
            return (im[b,a]*(1-fx)+im[b,a+1]*fx)*(1-fy)+(im[b+1,a]*(1-fx)+im[b+1,a+1]*fx)*fy
        A,R = read(self.colour),read(self.relief)
        base = LINEAR(np.clip(A[:,:3],0,1))*c[:,:3]; rough = A[:,3].copy(); metal = R[:,3].copy()
        nx,ny = R[:,0]*2-1,R[:,1]*2-1
        ao = c[:,3]*R[:,2]
        pa = m==3
        base[pa] = [.55,.47,.17]; rough[pa] = .85; metal[pa] = 0; nx[pa] = ny[pa] = 0; ao[pa] = 1
        te = m==2
        rough[te] = .04; metal[te] = 0; nx[te] *= .2; ny[te] *= .2
        b = np.cross(n,t[:,:3])*t[:,3:]
        nz = np.sqrt(np.clip(1-nx*nx-ny*ny,.05,1))
        q = un(t[:,:3]*nx[:,None]+b*ny[:,None]+n*nz[:,None])
        q = np.where((q*n).sum(1,keepdims=True)>0,q,n)
        g = un(np.cross(self.P[f[:,1]]-self.P[f[:,0]],self.P[f[:,2]]-self.P[f[:,0]]))
        face = (g*-d).sum(1)
        return p,n,q,base,np.clip(rough,.04,1),metal,ao,face

    def lit(self,p,n,q,v,base,rough,metal,at,size,power,rays,rng,cone=None):
        """Light of one small lamp, both diffuse and shine."""
        out = np.zeros_like(p)
        for _ in range(rays):
            a = np.asarray(at)+un(rng.normal(size=p.shape))*size*rng.random((len(p),1))**.33
            l = a-p; far = np.linalg.norm(l,axis=1); l = l/far[:,None]
            nl = np.clip((q*l).sum(1),0,1)*((n*l).sum(1)>0)
            k = nl>0
            see = np.zeros(len(p))
            if k.any():
                got = self.shade.run((p[k]+n[k]*.0012+l[k]*.0008).astype(np.float32),l[k].astype(np.float32),query="DISTANCE")
                see[k] = got>far[k]-.012
            e = power/np.maximum(far,.05)[:,None]**2*(nl*see)[:,None]
            if cone is not None:
                c = -(l@cone)
                spot = smooth(np.cos(.50),np.cos(.10),c)*.90+.10*smooth(np.cos(.62),np.cos(.52),c)
                e = e*spot[:,None]
            h = un(l+v); nh = np.clip((q*h).sum(1),0,1); vh = np.clip((v*h).sum(1),0,1); nv = np.clip((q*v).sum(1),.02,1)
            al = rough**2
            D = al**2/np.maximum(1e-7,np.pi*(nh*nh*(al**2-1)+1)**2)
            kk = (rough+1)**2/8
            G = 1/((nl*(1-kk)+kk)*(nv*(1-kk)+kk)*4)
            f0 = .04*(1-metal[:,None])+base*metal[:,None]
            Fr = f0+(1-f0)*((1-vh)**5)[:,None]
            out += e*(base*(1-metal[:,None])/np.pi+Fr*(np.minimum(D,400.)*G)[:,None])
        return out/rays


BURNER = np.array([-9.25,1.36,-1.24])


def picture(sc,eye,to,fov,size=(1600,900),torch=True,burner=True,rays=6,bounce=1,seed=1,over=1):
    w,h = size
    rng = np.random.default_rng(seed)
    eye,to = np.array(eye,float),np.array(to,float)
    z = un(to-eye); x = un(np.cross(z,[0,1.,0])); y = np.cross(x,z)
    total = np.zeros((h*w,3))
    hand = eye+x*.16-y*.22+z*.05
    aim = un(to-hand)
    def shine(p,n,q,v,base,rough,metal,k):
        c = np.zeros_like(p)
        if burner:
            blue = np.array([.30,.52,1.])
            c += sc.lit(p,n,q,v,base,rough,metal,BURNER,.032,blue*1.0,k,rng)
        if torch: c += sc.lit(p,n,q,v,base,rough,metal,hand,.018,np.array([1.,.80,.56])*1.7,max(2,k//2),rng,aim)
        return c
    for _ in range(over):
        px,py = np.meshgrid(np.arange(w),np.arange(h)); px,py = px+rng.random((h,w)),py+rng.random((h,w))
        s = np.tan(np.radians(fov)/2)
        d = un(z+((px.reshape(-1,1)/w-.5)*2*s)*x-((py.reshape(-1,1)/h-.5)*2*s*h/w)*y)
        o = np.broadcast_to(eye,d.shape)
        weight = np.ones((len(d),1))
        col = np.zeros_like(d)
        idx = np.arange(len(d))
        dd,oo = d,o
        for layer in range(3):  # Glass lets through and shines a little.
            ok,i,t,u,vv = sc.hit(oo,dd)
            idx,dd = idx[ok],dd[ok]
            if not len(idx): break
            p,n,q,base,rough,metal,ao,face = sc.surface(i[ok],u[ok],vv[ok],dd)
            back = face<0
            if DEBUG: base = np.where((back&(sc.M[i[ok]]!=1))[:,None],[2.,0,2.],base)
            n = np.where(back[:,None],-n,n); q = np.where(back[:,None],-q,q)
            g = sc.M[i[ok]]==1
            base = np.where(g[:,None],base*.12,base)
            c = shine(p,n,q,-dd,base,rough,metal,rays)
            amb = np.array([.0016,.0020,.0026])
            c += base*(1-metal*.6)[:,None]*amb*ao[:,None]
            if bounce:
                b = un(n+un(rng.normal(size=n.shape))*.999)
                sharp = metal>.5
                r = un(dd-2*(dd*q).sum(1,keepdims=True)*q+rng.normal(size=n.shape)*(rough**2)[:,None]*.6)
                b = np.where(sharp[:,None],r,b)
                ok2,i2,_,u2,v2 = sc.hit(p+n*.002,b)
                j = np.flatnonzero(ok2)
                p2,n2,q2,b2,r2,m2,a2,f2 = sc.surface(i2[j],u2[j],v2[j],b[j])
                s2 = np.sign(f2)[:,None]
                e2 = shine(p2,n2*s2,q2*s2,-b[j],b2,np.maximum(r2,.5),m2,1)
                c[j] += base[j]*np.minimum(e2,2.)
                gl = ~sharp
                fr = .04+.96*(1-np.clip((q*-dd).sum(1),0,1))**5
                k3 = np.flatnonzero(gl&(rough<.45))
                if len(k3):
                    r3 = un(dd[k3]-2*(dd[k3]*q[k3]).sum(1,keepdims=True)*q[k3]+rng.normal(size=(len(k3),3))*(rough[k3]**2)[:,None]*.6)
                    ok3,i3,_,u3,v3 = sc.hit(p[k3]+n[k3]*.002,r3)
                    j = np.flatnonzero(ok3)
                    p2,n2,q2,b2,rr2,m2,a2,f2 = sc.surface(i3[j],u3[j],v3[j],r3[j]); s2 = np.sign(f2)[:,None]
                    e3 = shine(p2,n2*s2,q2*s2,-r3[j],b2,np.maximum(rr2,.5),m2,1)
                    c[k3[j]] += np.minimum(e3,2.)*fr[k3[j]][:,None]
            col[idx] += weight[idx]*c
            k = g
            weight[idx[k]] *= .82
            idx,dd,oo = idx[k],dd[k],p[k]+dd[k]*.0008
            if not len(idx): break
        total += col
    c = (total/over).reshape(h,w,3)
    return c


def film(c,gain=3.2):
    c = np.maximum(c,0)*gain
    c = (c*(2.51*c+.03))/(c*(2.43*c+.59)+.14)
    return (np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,1)**(1/2.4)-.055).clip(0,1)*255).astype(np.uint8)


def look(s,placed,args,folder,size=(1600,900)):
    import time
    sc = Scene(s,placed)
    global DEBUG
    fast = "fast" in args; DEBUG = "debug" in args
    names = [a for a in args if a.split(":")[0] in VIEWS] or list(VIEWS)
    for a in names:
        name,*how = a.split(":")
        t = time.time()
        eye,to,fov = VIEWS[name]
        c = picture(sc,eye,to,fov,(800,450) if fast else size,"dark" not in how,"cold" not in how,3 if fast else 4,over=1 if fast else 2)
        Image.fromarray(film(c)).save(folder/(a.replace(":","_")+".png"))
        print(a,round(time.time()-t,1),"s")
