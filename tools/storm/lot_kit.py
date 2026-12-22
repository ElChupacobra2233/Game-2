"""Tools for making the things that stand in the flooded lot.

A Sheet holds two pictures of 2048 pixels: colour with roughness in alpha, and
relief (two slopes, cavity, reflective film). A patch is painted in metres and
placed on it once. A Mesh is built in game metres and takes its coordinates
from the patches by name. Everything is seeded, so a rebuild gives the same
files.
"""
from pathlib import Path
from struct import pack
import json
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
STORM = ROOT/"game"/"storm"
FONTS = ROOT/"game"/"ui"/"fonts"
SIDE = 2048
GUTTER = 8


def unit(v):
    return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1,keepdims=True))


def smooth(a,b,x):
    t = np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def mix(a,b,t):
    return a*(1.-t)+b*t


def tint(text):
    """A display colour such as c86432, as linear light."""
    c = np.array([int(text[i:i+2],16)/255. for i in (0,2,4)])
    return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)


def display(c):
    c = np.clip(c,0.,1.)
    return np.where(c<=.0031308,c*12.92,1.055*c**(1./2.4)-.055)


class Paint:
    """One patch, in metres. Row 0 is the top. Heights are metres too."""

    def __init__(self,wide,tall,density,seed,colour="808080",rough=.6):
        self.wide, self.tall = wide,tall
        self.w, self.h = int(round(wide*density)),int(round(tall*density))
        self.density = density
        self.rng = np.random.default_rng(seed)
        shape = (self.h,self.w)
        self.colour = np.ones(shape+(3,))*tint(colour)
        self.rough = np.full(shape,float(rough))
        self.height = np.zeros(shape)
        self.cavity = np.ones(shape)
        self.film = np.zeros(shape)
        self.x = (np.arange(self.w)+.5)/density
        self.y = tall-(np.arange(self.h)+.5)/density		# Metres above the foot.
        self.X, self.Y = np.meshgrid(self.x,self.y)

    def cloud(self,size,low=None,power=1.6,stretch=(1.,1.)):
        """Noise from 0 to 1 that repeats at the edges. Size is its largest
        feature and low its smallest, in metres. Stretch above 1 draws it out
        to the right or upward, below 1 it squeezes it."""
        fy = np.fft.fftfreq(self.h,1./self.density)[:,None]*stretch[1]
        fx = np.fft.rfftfreq(self.w,1./self.density)[None,:]*stretch[0]
        f = np.hypot(fx,fy)
        band = np.where(f>0.,np.maximum(f,1./size)**-power,0.)*smooth(.35/size,1./size,f)
        if low: band = band*np.exp(-(f*low)**2)
        wave = np.fft.rfft2(self.rng.normal(size=(self.h,self.w)))*band
        a = np.fft.irfft2(wave,(self.h,self.w))
        a = a/max(1e-12,a.std())
        return np.clip(.5+a*.21,0.,1.)

    def cells(self,size,jitter=1.):
        """Distance to the nearest and the next of scattered points, and which."""
        n = max(4,int(self.wide*self.tall/size**2))
        p = self.rng.random((n,2))*[self.wide,self.tall]
        tiled = np.concatenate([p+[i*self.wide,j*self.tall] for i in (-1,0,1) for j in (-1,0,1)])
        d,i = cKDTree(tiled).query(np.stack([self.X,self.Y],-1).reshape(-1,2),k=2)
        return d[:,0].reshape(self.h,self.w),d[:,1].reshape(self.h,self.w),(i[:,0]%n).reshape(self.h,self.w)

    def brush(self,draw,soft=0.,over=3):
        """A mask drawn with Pillow at three times the size. Draw gets a pen
        and a function from metres (from the left, above the foot) to pixels."""
        im = Image.new("L",(self.w*over,self.h*over),0)
        k = self.density*over
        draw(ImageDraw.Draw(im),lambda x,y:(x*k,(self.tall-y)*k),k)
        a = np.asarray(im.resize((self.w,self.h),Image.BOX),float)/255.
        return ndimage.gaussian_filter(a,soft*self.density,mode="wrap") if soft else a

    def runs(self,starts,long,wide=.003,drift=.004,fade=1.3):
        """What water has carried down from some places. Starts are x, y and
        strength, in metres from the left and above the foot."""
        def draw(pen,at,k):
            for x,y,s in starts:
                n = 14
                reach = long*self.rng.uniform(.35,1.)*(.4+.6*s)
                w = wide*self.rng.uniform(.5,1.6)
                px,py = x,y
                for i in range(n):
                    qx,qy = px+self.rng.normal()*drift/n**.5,py-reach/n
                    level = int(255*s*(1.-(i/n))**fade)
                    for turn in (-self.wide,0.,self.wide):
                        a,b = at(px+turn,py),at(qx+turn,qy)
                        pen.line([a,b],fill=level,width=max(1,int(w*k*(1.-.4*i/n))))
                    px,py = qx,qy
        return self.brush(draw,wide*.35)

    def scratch(self,count,long,wide=.0008,angle=0.,spread=.5,level=(90,255)):
        def draw(pen,at,k):
            for _ in range(count):
                x,y = self.rng.random()*self.wide,self.rng.random()*self.tall
                a = angle+self.rng.normal()*spread
                l = long*self.rng.uniform(.15,1.)**1.5
                bow = self.rng.normal()*.25
                pts = []
                for t in np.linspace(0.,1.,6):
                    b = a+bow*t
                    pts.append(at(x+np.cos(b)*l*t,y+np.sin(b)*l*t))
                pen.line(pts,fill=int(self.rng.integers(*level)),width=max(1,int(wide*k*self.rng.uniform(.5,1.6))))
        return self.brush(draw)

    def text(self,value,x,y,tall,font="Barlow-SemiBold.ttf",wide=None,bold=0.):
        """A mask of some lettering, by the middle and the height of a capital."""
        over = 3
        k = self.density*over
        face = ImageFont.truetype(str(FONTS/font),400)
        box = face.getbbox("H")
        cap = box[3]-box[1]
        l,t,r,b = face.getbbox(value,stroke_width=int(bold*400))
        im = Image.new("L",(r-l+8,b-t+8),0)
        ImageDraw.Draw(im).text((4-l,4-t),value,fill=255,font=face,stroke_width=int(bold*400))
        s = tall*k/cap
        size = (max(1,int(im.width*s if wide is None else wide*k)),max(1,int(im.height*s)))
        im = im.resize(size,Image.LANCZOS)
        full = Image.new("L",(self.w*over,self.h*over),0)
        full.paste(im,(int(x*k-size[0]*.5),int((self.tall-y)*k-size[1]*.5)))
        return np.asarray(full.resize((self.w,self.h),Image.BOX),float)/255.

    def lay(self,mask,colour=None,rough=None,film=None,rise=None):
        """Put something over what is there. Rise is its thickness in metres."""
        m = np.clip(mask,0.,1.)
        if colour is not None:
            c = tint(colour) if isinstance(colour,str) else np.asarray(colour,float)
            self.colour = mix(self.colour,c,m[...,None])
        if rough is not None: self.rough = mix(self.rough,rough,m)
        if film is not None: self.film = mix(self.film,film,m)
        if rise is not None: self.height = self.height+m*rise

    def shade(self,mask,by):
        self.colour = self.colour*(1.-np.clip(mask,0.,1.)*(1.-by))[...,None]

    def slopes(self,gain=1.):
        """Normal in the plane of the patch, from its height."""
        dx = (np.roll(self.height,-1,1)-np.roll(self.height,1,1))*self.density*.5*gain
        dy = (np.roll(self.height,1,0)-np.roll(self.height,-1,0))*self.density*.5*gain
        dy[0] = dy[1]
        dy[-1] = dy[-2]
        n = np.stack([-dx,-dy,np.ones_like(dx)],-1)
        return unit(n)

    def hollows(self,reach=.006,gain=1.):
        """Darkness of whatever lies lower than its surroundings."""
        soft = ndimage.gaussian_filter(self.height,reach*self.density,mode="wrap")
        return np.clip(1.-np.maximum(0.,soft-self.height)/reach*2.4*gain,.25,1.)


class Sheet:
    def __init__(self):
        self.patches = []
        self.spots = {}
        self.metres = {}

    def place(self,name,paint,gain=1.,wrap=False):
        """Hand in a finished patch. Wrapped ones repeat to the left and right."""
        n = paint.slopes(gain)
        self.metres[name] = (paint.wide,paint.tall)
        self.patches.append((name,np.dstack([display(paint.colour),paint.rough]),
            np.dstack([n[...,:2]*.5+.5,paint.cavity*paint.hollows(),paint.film]),wrap))

    def pack(self):
        """Lay the patches out, tallest first, each as high up as it will go."""
        self.colour = np.full((SIDE,SIDE,4),(.2,.2,.2,.6))
        self.relief = np.full((SIDE,SIDE,4),(.5,.5,1.,0.))
        filled = np.zeros(SIDE,int)
        for name,a,b,wrap in sorted(self.patches,key=lambda p:-p[1].shape[0]):
            h,w = a.shape[0]+2*GUTTER,a.shape[1]+2*GUTTER
            assert w<=SIDE,name+" is too wide"
            free = np.array([filled[x:x+w].max() for x in range(0,SIDE-w+1,4)])
            x = int(free.argmin())*4
            y = int(free.min())
            assert y+h<=SIDE,"the sheet is full at "+name
            filled[x:x+w] = y+h
            for image,v in ((self.colour,a),(self.relief,b)):
                v = np.pad(v,((GUTTER,GUTTER),(0,0),(0,0)),mode="edge")
                image[y:y+h,x:x+w] = np.pad(v,((0,0),(GUTTER,GUTTER),(0,0)),mode="wrap" if wrap else "edge")
            self.spots[name] = (x+GUTTER,y+GUTTER,a.shape[1],a.shape[0])
        self.top = filled.max()

    def at(self,name,u,v):
        """Place on the sheet of a share of a patch, across and up from its foot."""
        x,y,w,h = self.spots[name]
        return np.stack(np.broadcast_arrays((x+np.asarray(u)*w)/SIDE,(y+(1.-np.asarray(v))*h)/SIDE),-1)

    def save(self,label,folder=STORM):
        def bits(a,steps=255):
            return np.round(np.clip(a,0.,1.)*steps)*(255./steps)
        rows = min(SIDE,int(np.ceil(self.top/64.)*64))
        a = np.dstack([bits(self.colour[...,:3]),bits(self.colour[...,3],63)]).astype(np.uint8)
        b = np.dstack([bits(self.relief[...,:2]),bits(self.relief[...,2],63),bits(self.relief[...,3],15)]).astype(np.uint8)
        Image.fromarray(a,"RGBA").save(folder/(label+"_sheet.png"),optimize=True)
        Image.fromarray(b,"RGBA").save(folder/(label+"_relief.png"),optimize=True)
        print(label,"sheet filled to",self.top,"of",SIDE)


class Mesh:
    """Triangles with a normal, the direction in which the patch runs to the
    right, the place on the sheet, a tint and four numbers for the shader."""

    def __init__(self,sheet):
        self.sheet = sheet
        self.cols = [[] for _ in range(7)]
        self.faces = []
        self.count = 0
        self.frame = (np.eye(3),np.zeros(3))
        self.tone = (1.,1.,1.)
        self.data = (0.,0.)
        self.pivot = (0.,0.)

    def pose(self,origin=(0.,0.,0.),turn=None):
        self.frame = (np.eye(3) if turn is None else np.asarray(turn,float),np.asarray(origin,float))

    def put(self,p,n,t,uv,faces,open_=1.):
        """Points as rows, in the frame of the pose. Turn holds its axes as rows."""
        turn,origin = self.frame
        p,n,t = (np.asarray(a,float).reshape(-1,3) for a in (p,n,t))
        k = len(p)
        f = np.asarray(faces,int).reshape(-1,3)
        side = np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
        keep = np.linalg.norm(side,axis=1)>1e-11
        f,side = f[keep],side[keep]
        wrong = (side*n[f].sum(1)).sum(1)<0.
        f[wrong] = f[wrong][:,::-1]
        cols = (p@turn+origin,unit(n@turn),unit(t@turn),np.asarray(uv,float).reshape(-1,2),
            np.c_[np.broadcast_to(self.tone,(k,3)),np.broadcast_to(open_,(k,))],np.broadcast_to(self.data,(k,2)),
            np.broadcast_to(self.pivot,(k,2)))
        for col,v in zip(self.cols,cols): col.append(np.array(v,float))
        self.faces.append(f+self.count)
        self.count += k

    def lathe(self,profile,name,sides=24,u=(0.,1.),v=None,shape=None,arc=1.,hard=.5,open_=None,across=0.):
        """Turn a profile of radius and height about the upright axis. Where it
        folds sharply the two sides keep their own normals. Shape may push the
        points about. V gives the patch height of each point of the profile.
        Across lays the patch over it from above instead, so many metres wide."""
        q = np.asarray(profile,float)
        a = np.linspace(0.,2*np.pi*arc,sides+1)
        way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
        v = way/way[-1] if v is None else np.asarray(v,float)
        d = unit(np.diff(q,axis=0))
        runs,start = [],0
        for i in range(1,len(q)-1):
            if d[i-1]@d[i]<hard:
                runs.append((start,i))
                start = i
        runs.append((start,len(q)-1))
        for s,e in runs:
            k = np.arange(s,e+1)
            r,h = q[k,0],q[k,1]
            p = np.stack([np.cos(a)[None]*r[:,None],np.repeat(h[:,None],len(a),1),-np.sin(a)[None]*r[:,None]],-1)
            if shape is not None: p = shape(p)
            f = np.gradient(q[k],axis=0) if len(k)>1 else d[s:s+1]
            f = unit(f)
            n = np.stack([np.cos(a)[None]*f[:,1:2],np.repeat(-f[:,:1],len(a),1),-np.sin(a)[None]*f[:,1:2]],-1)
            if shape is not None:
                m = self._normals(p,True)
                flat = np.linalg.norm(m,axis=-1,keepdims=True)<1e-9
                n = np.where(flat,n,m*np.sign((m*n).sum(-1,keepdims=True)+1e-12))
            uv = self.sheet.at(name,u[0]+(u[1]-u[0])*np.repeat((a/(2*np.pi*arc))[None],len(k),0),np.repeat(v[k][:,None],len(a),1))
            t = np.stack([-np.sin(a)[None].repeat(len(k),0),np.zeros((len(k),len(a))),-np.cos(a)[None].repeat(len(k),0)],-1)
            if across: uv = self.sheet.at(name,.5+p[...,0]/across,.5-p[...,2]/across)
            self._quads(p,n,t,uv,1. if open_ is None else np.asarray(open_)[k][:,None])

    @staticmethod
    def _normals(p,close=False):
        if close:
            q = np.concatenate([p[:,-2:-1],p,p[:,1:2]],1)
            du = q[:,2:]-q[:,:-2]
        else: du = np.gradient(p,axis=1)
        dv = np.gradient(p,axis=0) if len(p)>1 else np.zeros_like(p)
        n = np.cross(du,dv)
        return n/np.maximum(1e-9,np.linalg.norm(n,axis=-1,keepdims=True))

    def _quads(self,p,n,t,uv,open_=1.):
        r,c = p.shape[:2]
        k = np.arange(r*c).reshape(r,c)
        a,b,d,e = k[:-1,:-1],k[:-1,1:],k[1:,:-1],k[1:,1:]
        faces = np.concatenate([np.stack([a,b,d],-1).reshape(-1,3),np.stack([b,e,d],-1).reshape(-1,3)])
        P = p.reshape(-1,3)
        area = np.linalg.norm(np.cross(P[faces[:,1]]-P[faces[:,0]],P[faces[:,2]]-P[faces[:,0]]),axis=1)
        self.put(P,n.reshape(-1,3),t.reshape(-1,3),uv.reshape(-1,2),faces[area>1e-10],np.broadcast_to(open_,(r,c)).reshape(-1))

    def slab(self,centre,size,front,back=None,axes=None,bevel=.003,bow=0.):
        """A board: long, tall, thick, along the rows of axes. Front and back
        are a patch, or a patch with the shares of it that are used. The edges
        are broken and take the margin of the front."""
        l,w,t = np.asarray(size,float)*.5
        b = min(bevel,min(l,w,t)*.7)
        axes = np.eye(3) if axes is None else np.asarray(axes,float)
        def part(f):
            return (f,(0.,1.),(0.,1.)) if isinstance(f,str) else f
        front = part(front)
        back = part(back) if back else front
        P,N,U = [],[],[]
        half = np.array([l,w,t])
        for axis in range(3):
            for sign in (-1.,1.):
                n = np.zeros(3); n[axis] = sign
                others = [i for i in range(3) if i!=axis]
                for i in (-1.,1.):
                    for j in (-1.,1.):
                        q = n*half
                        q[others[0]] = i*(half[others[0]]-b)
                        q[others[1]] = j*(half[others[1]]-b)
                        name,us,vs = back if axis==2 and sign<0 else front
                        u,v = .5+.5*q[0]/l,.5+.5*q[1]/w
                        if axis==0: u = np.clip(.5+.5*sign*(1.-(1.-q[2]/t)*min(.4,t/l)),.004,.996)
                        if axis==1: v = np.clip(.5+.5*sign*(1.-(1.-q[2]/t)*min(.4,t/w)),.03,.97)
                        if axis==2 and sign<0: u = 1.-u
                        q[2] += bow*(1.-(q[0]/l)**2)
                        P.append(q); N.append(n)
                        U.append(self.sheet.at(name,mix(us[0],us[1],u),mix(vs[0],vs[1],v)))
        P,N,U = np.array(P),np.array(N),np.array(U)
        k = lambda axis,s,i,j: axis*8+(4 if s>0 else 0)+(2 if i>0 else 0)+(1 if j>0 else 0)
        f = []
        def quad(a,b,c,d): f.extend([(a,b,c),(a,c,d)])
        for axis in range(3):
            for s in (-1,1): quad(k(axis,s,-1,-1),k(axis,s,1,-1),k(axis,s,1,1),k(axis,s,-1,1))
        for i in (-1,1):
            for j in (-1,1):
                quad(k(0,i,j,-1),k(0,i,j,1),k(1,j,i,1),k(1,j,i,-1))		# along z
                quad(k(0,i,-1,j),k(0,i,1,j),k(2,j,i,1),k(2,j,i,-1))		# along y
                quad(k(1,i,-1,j),k(1,i,1,j),k(2,j,1,i),k(2,j,-1,i))		# along x
                for m in (-1,1): f.append((k(0,i,j,m),k(1,j,i,m),k(2,m,i,j)))
        self.put(P@axes+np.asarray(centre,float),N@axes,np.broadcast_to(axes[0],P.shape),U,f)

    def dome(self,centre,axis,radius,bulge,name,rings=4,sides=20,face=(0.,1.,0.),open_=1.):
        """A round face that carries a whole patch, such as a lens."""
        w = unit(np.asarray(axis,float))
        y = unit(np.asarray(face,float)-w*(np.asarray(face,float)@w))
        x = np.cross(y,w)
        r = np.linspace(0.,1.,rings+1)[:,None]
        a = np.linspace(0.,2*np.pi,sides+1)[None]
        X,Y = r*np.cos(a),r*np.sin(a)
        p = np.asarray(centre,float)+(X*radius)[...,None]*x+(Y*radius)[...,None]*y+(bulge*(1.-r*r)*np.ones_like(a))[...,None]*w
        n = unit(w*radius+2.*bulge*(X[...,None]*x+Y[...,None]*y))
        self._quads(p,n,np.broadcast_to(x,p.shape),self.sheet.at(name,.5+.496*X,.5+.496*Y),open_)

    def pipe(self,line,radius,name,sides=10,u=None,v=(0.,1.),caps=True,oval=None,start=None,open_=1.):
        """Round stock along a line. The patch lies along it in metres, turned
        back at its ends when the stock is longer, and v says how much of its
        height goes round. More than one time round folds in the same way."""
        q = np.asarray(line,float)
        r = np.broadcast_to(np.asarray(radius,float),(len(q),)).copy()
        way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
        uu = way/self.sheet.metres[name][0] if u is None else mix(u[0],u[1],way/max(1e-9,way[-1]))
        for k in range(int(np.floor(uu[0]))+1,int(np.ceil(uu[-1]))):
            if np.abs(uu-k).min()<1e-6: continue
            i = int(np.searchsorted(uu,k))
            t = (k-uu[i-1])/(uu[i]-uu[i-1])
            q = np.insert(q,i,mix(q[i-1],q[i],t),axis=0)
            r = np.insert(r,i,mix(r[i-1],r[i],t))
            way = np.insert(way,i,mix(way[i-1],way[i],t))
            uu = np.insert(uu,i,float(k))
        fold = lambda t: 1.-np.abs(np.mod(t,2.)-1.)
        along = unit(np.gradient(q,axis=0) if len(q)>2 else np.repeat(q[1:]-q[:1],len(q),0))
        x = np.cross(along[0],[0.,0.,1.] if start is None else start)
        if np.linalg.norm(x)<1e-3: x = np.cross(along[0],[1.,0.,0.])
        frames = []
        for a in along:
            x = unit(x-a*(x@a))
            frames.append(x)
        x = np.array(frames)
        z = np.cross(x,along)
        a = np.linspace(0.,2*np.pi,sides+1)
        ox,oz = oval or (1.,1.)
        out = np.cos(a)[None,:,None]*x[:,None]*ox+np.sin(a)[None,:,None]*z[:,None]*oz
        nrm = np.cos(a)[None,:,None]*x[:,None]/ox+np.sin(a)[None,:,None]*z[:,None]/oz
        p = q[:,None]+out*r[:,None,None]
        slope = np.gradient(r,np.maximum.accumulate(way+np.arange(len(r))*1e-7)) if len(r)>1 else r*0.
        n = unit(unit(nrm)-along[:,None]*np.clip(slope,-3.,3.)[:,None,None])
        uv = self.sheet.at(name,np.repeat(fold(uu)[:,None],sides+1,1),np.repeat(fold(mix(v[0],v[1],a/(2*np.pi)))[None],len(q),0))
        self._quads(p,n,np.repeat(along[:,None],sides+1,1),uv,np.broadcast_to(open_,(len(q),))[:,None])
        if not caps: return
        for i,sign in ((0,-1.),(len(q)-1,1.)):
            if r[i]<.0025: continue
            c = np.vstack([p[i,:-1],q[i:i+1]])
            w = np.r_[a[:-1],0.]
            l = np.r_[np.ones(sides),0.]*min(.4,r[i]/self.sheet.metres[name][1])
            here = min(.94,max(.06,fold(uu[i])))
            uv = self.sheet.at(name,here+.05*l*np.cos(w),.5+l*np.sin(w))
            self.put(c,np.repeat((along[i]*sign)[None],sides+1,0),np.repeat(x[i:i+1],sides+1,0),uv,
                [(sides,j,(j+1)%sides) for j in range(sides)],np.broadcast_to(open_,(len(q),))[i])

    def bolt(self,at,way,radius=.011,rise=.007,name="scale",washer=0.):
        """A hexagon head, and a washer under it."""
        w = unit(np.asarray(way,float))
        at = np.asarray(at,float)
        if washer:
            self.pipe([at,at+w*.0022],washer,name,10,u=(.30,.31),v=(.2,.6))
            at = at+w*.0022
        self.pipe([at-w*.002,at+w*rise*.72,at+w*rise],[radius,radius,radius*.80],name,6,u=(.1,.12),v=(.2,.5))

    def within(self,at,axes=None):
        """Work in a frame inside the present one. Gives back the old frame."""
        old = self.frame
        self.frame = (old[0] if axes is None else np.asarray(axes,float)@old[0],np.asarray(at,float)@old[0]+old[1])
        return old

    def arrays(self):
        """All of it. The tangent runs to the right on the sheet, and its fourth
        number tells whether up on the sheet lies on its left."""
        cols,faces = [np.vstack(c) for c in self.cols],np.vstack(self.faces)
        p,n,t,uv = cols[:4]
        a,b,c = (faces[:,i] for i in range(3))
        e,f = p[b]-p[a],p[c]-p[a]
        d,g = (uv[b]-uv[a])*[1,-1],(uv[c]-uv[a])*[1,-1]
        area = d[:,0]*g[:,1]-g[:,0]*d[:,1]
        s = np.sign(area)[:,None]
        right,up = (e*g[:,1:]-f*d[:,1:])*s,(f*d[:,:1]-e*g[:,:1])*s
        R,U = np.zeros_like(p),np.zeros_like(p)
        for i in (a,b,c):
            np.add.at(R,i,unit(right)*np.linalg.norm(np.cross(e,f),axis=1)[:,None]**.5)
            np.add.at(U,i,unit(up)*np.linalg.norm(np.cross(e,f),axis=1)[:,None]**.5)
        flat = R-n*(R*n).sum(1,keepdims=True)
        good = np.linalg.norm(flat,axis=1)>1e-6
        t = np.where(good[:,None],unit(flat),unit(t-n*(t*n).sum(1,keepdims=True)))
        hand = np.where((np.cross(n,t)*U).sum(1)<0.,-1.,1.)
        cols[2] = np.c_[t,hand]
        return cols,faces

    def drown(self,level):
        """Forget the triangles that are always under the water."""
        p,faces = np.vstack(self.cols[0]),np.vstack(self.faces)
        faces = faces[p[faces][...,1].max(1)>level]
        keep = np.zeros(len(p),bool)
        keep[faces] = True
        rank = np.cumsum(keep)-1
        self.cols = [[np.vstack(c)[keep]] for c in self.cols]
        self.faces = [rank[faces]]
        self.count = int(keep.sum())

    def shade(self,reach=.9,rays=48,floor=None,seed=5,others=()):
        """Vertex light: how much of the sky each point can see."""
        from embreex import rtcore_scene
        from embreex.mesh_construction import TriangleMesh
        (p,n,*_),faces = self.arrays()
        scene = rtcore_scene.EmbreeScene()
        TriangleMesh(scene,p.astype(np.float32),faces.astype(np.int32))
        for q,f in others: TriangleMesh(scene,q.astype(np.float32),f.astype(np.int32))
        if floor is not None:
            a = np.array([[-80,floor,-80],[80,floor,-80],[80,floor,80],[-80,floor,80]],np.float32)
            TriangleMesh(scene,a,np.array([[0,1,2],[0,2,3]],np.int32))
        rng = np.random.default_rng(seed)
        total = np.zeros(len(p))
        for _ in range(rays):
            d = unit(n+unit(rng.normal(size=n.shape))*.999)
            far = scene.run((p+n*.0035+d*.0015).astype(np.float32),d.astype(np.float32),query="DISTANCE")
            total += np.clip(far/reach,0.,1.)**.7
        light = total/rays
        at = 0
        for c in self.cols[4]:
            c[:,3] *= light[at:at+len(c)]
            at += len(c)


def write(path,meshes,thin=()):
    """glTF 2.0 with short integers wherever they are fine enough. The thin
    ones are packed the way orchard.py packs its twigs."""
    blob = bytearray()
    views,accessors,out = [],[],[]
    def store(a,kind,part,norm=False,box=False,target=34962):
        a = np.ascontiguousarray(a)
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=a.nbytes,target=target))
        if a.ndim==2 and a.itemsize*a.shape[1]%4: views[-1]["byteStride"] = a.strides[0]
        entry = dict(bufferView=len(views)-1,componentType=part,count=len(a),type=kind)
        if norm: entry["normalized"] = True
        if box: entry.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        accessors.append(entry)
        blob.extend(a.tobytes())
        blob.extend(b"\0"*(-len(blob)%4))
        return len(accessors)-1
    def share(a): return np.round(np.clip(a,0.,1.)*65535.).astype("<u2")
    total = 0
    for name,mesh in meshes:
        (p,n,t,uv,colour,data,pivot),faces = mesh.arrays()
        # Weld what is the same in every respect.
        key = np.c_[np.round(p*1e4),np.round(n*200),np.round(uv*8192),np.round(colour*255),np.round(data*255),t[:,3:],np.round(pivot*1e3)].astype(np.int64)
        _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True)
        back = back.reshape(-1)
        order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order))
        first = first[order]; faces = rank[back][faces]
        faces = faces[(faces[:,0]!=faces[:,1])&(faces[:,1]!=faces[:,2])&(faces[:,0]!=faces[:,2])]
        p,n,t,uv,colour,data,pivot = (a[first] for a in (p,n,t,uv,colour,data,pivot))
        attributes = dict(POSITION=store(p.astype("<f4"),"VEC3",5126,box=True),NORMAL=store(n.astype("<f4"),"VEC3",5126),
            TANGENT=store(t.astype("<f4"),"VEC4",5126),
            TEXCOORD_0=store(uv.astype("<f4"),"VEC2",5126),TEXCOORD_1=store(share(data),"VEC2",5123,True),
            COLOR_0=store(np.round(np.clip(colour,0.,1.)*255.).astype("u1"),"VEC4",5121,True))
        if np.abs(pivot).max()>0.: attributes["TEXCOORD_2"] = store(pivot.astype("<f4"),"VEC2",5126)
        wide = "<u4" if len(p)>65535 else "<u2"
        index = store(faces.astype(wide).reshape(-1),"SCALAR",5125 if wide=="<u4" else 5123,target=34963)
        out.append(dict(name=name,primitives=[dict(attributes=attributes,indices=index)]))
        total += len(faces)
        print(f"{name:14}{len(p):7} vertices{len(faces):7} triangles")
    for name,mesh in thin:
        (p,n,_,uv,uv2,c),faces = mesh.arrays()
        attributes = dict(POSITION=store(p.astype("<f4"),"VEC3",5126,box=True),NORMAL=store(n.astype("<f4"),"VEC3",5126),
            TEXCOORD_0=store(share(uv),"VEC2",5123,True),TEXCOORD_1=store(share(uv2/[8.,300.]),"VEC2",5123,True),
            COLOR_0=store(np.round(c*255.).astype("u1"),"VEC4",5121,True))
        index = store(faces.astype("<u2").reshape(-1),"SCALAR",5123,target=34963)
        out.append(dict(name=name,primitives=[dict(attributes=attributes,indices=index)]))
        total += len(faces)
        print(f"{name:14}{len(p):7} vertices{len(faces):7} triangles")
    scene = dict(asset=dict(version="2.0",generator="Bellwether lot"),scene=0,
        scenes=[dict(nodes=list(range(len(out))))],nodes=[dict(name=m["name"],mesh=i) for i,m in enumerate(out)],
        meshes=out,buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
    meta = json.dumps(scene,separators=(",",":")).encode()
    meta += b" "*(-len(meta)%4)
    Path(path).write_bytes(pack("<4sIIII",b"glTF",2,28+len(meta)+len(blob),len(meta),0x4E4F534A)+meta+pack("<II",len(blob),0x004E4942)+blob)
    print(Path(path).name,round(Path(path).stat().st_size/1e6,2),"MB,",total,"triangles")


def turn(yaw=0.,pitch=0.,roll=0.):
    """Axes as rows: turned about up by yaw, then pitch about right, then roll."""
    cy,sy,cp,sp,cr,sr = np.cos(yaw),np.sin(yaw),np.cos(pitch),np.sin(pitch),np.cos(roll),np.sin(roll)
    ry = np.array([[cy,0,-sy],[0,1,0],[sy,0,cy]])
    rx = np.array([[1,0,0],[0,cp,sp],[0,-sp,cp]])
    rz = np.array([[cr,sr,0],[-sr,cr,0],[0,0,1]])
    return rz@rx@ry


def upright(axis,face=(0.,0.,1.)):
    """Axes as rows for something whose own up points along the axis."""
    y = unit(np.asarray(axis,float))
    z = unit(np.asarray(face,float)-y*(np.asarray(face,float)@y))
    return np.array([np.cross(y,z),y,z])
