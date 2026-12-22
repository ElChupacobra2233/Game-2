"""The body shop: how the vehicles in the flood get their sheet metal.

A panel is a formula. f(p) is the distance of points to it in metres, negative
inside. Formulas are cut, joined and rounded like clay, then skin() lays a mesh
over them, and every normal is taken from the formula and not from the mesh.
cut() parts a mesh along any other formula: windows, lenses, doors, livery.
thin() takes out the triangles a panel does not need.

Axes of a vehicle: +Z to the grille, +Y up, +X to the driver's side, metres
over the road. Needs numpy, scipy, Pillow, embreex and bpy.
"""
from pathlib import Path
from struct import pack
import json
import sys
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
sys.dont_write_bytecode = True
from lot_kit import STORM,Mesh,mix,smooth,unit


# Clay.
def hyp(*a):
    return np.sqrt(sum(b*b for b in a))


def both(a,b,r=0.):
    """What two shapes have in common. The edge between them gets a radius."""
    if np.ndim(r)==0 and r<=0.: return np.maximum(a,b)
    return np.minimum(np.maximum(a,b),-r)+hyp(np.maximum(a+r,0.),np.maximum(b+r,0.))


def either(a,b,r=0.):
    return -both(-a,-b,r)


def less(a,b,r=0.):
    return both(a,-b,r)


def box(p,centre,half,r=.01):
    q = np.abs(p-np.asarray(centre,float))-np.asarray(half,float)+r
    return hyp(*np.maximum(q,0.).T)+np.minimum(q.max(-1),0.)-r


def bar(p,a,b,r):
    """A rod with round ends."""
    a,b = np.asarray(a,float),np.asarray(b,float)
    t = np.clip((p-a)@(b-a)/max(1e-12,(b-a)@(b-a)),0.,1.)
    return np.linalg.norm(p-a-t[...,None]*(b-a),axis=-1)-r


def curve(*points):
    """A smooth line through pairs of place and value that never overshoots."""
    q = np.array(sorted(points),float)
    line = PchipInterpolator(q[:,0],q[:,1],extrapolate=False)
    low,high = q[0],q[-1]
    return lambda x: np.where(x<=low[0],low[1],np.where(x>=high[0],high[1],np.nan_to_num(line(x))))


def outline(x,y,points,r=0.):
    """Distance to a flat polygon with rounded corners."""
    v = np.asarray(points,float)
    if r: v = shrink(v,r)
    d = np.full(np.shape(x),np.inf)
    side = np.ones(np.shape(x))
    n = len(v)
    for i in range(n):
        a,b = v[i],v[i-1]
        ex,ey = b-a
        wx,wy = x-a[0],y-a[1]
        t = np.clip((wx*ex+wy*ey)/max(1e-12,ex*ex+ey*ey),0.,1.)
        d = np.minimum(d,(wx-ex*t)**2+(wy-ey*t)**2)
        c = np.stack([y>=a[1],y<b[1],ex*wy>ey*wx])
        side = np.where(c.all(0)|(~c).all(0),-side,side)
    return side*np.sqrt(d)-r


def shrink(v,r):
    """The polygon moved in by r on every side."""
    area = np.sum(v[:,0]*np.roll(v[:,1],-1)-np.roll(v[:,0],-1)*v[:,1])
    e = unit(np.roll(v,-1,0)-v)
    n = np.c_[-e[:,1],e[:,0]]*np.sign(area)
    out = []
    for i in range(len(v)):
        a,b = n[i-1],n[i]
        out.append(v[i]+(a+b)*r/max(.2,1.+a@b))
    return np.array(out)


def slope(f,p,h=.0015):
    """The way out of a formula."""
    g = np.stack([f(p+d)-f(p-d) for d in np.eye(3)*h],-1)
    return g/np.maximum(1e-12,np.linalg.norm(g,axis=-1,keepdims=True))


def settle(f,p,steps=4,most=.02):
    """Move points on to the surface."""
    for _ in range(steps):
        h = .001
        g = np.stack([f(p+d)-f(p-d) for d in np.eye(3)*h],-1)/(2.*h)
        move = f(p)[...,None]*g/np.maximum(.04,(g*g).sum(-1,keepdims=True))
        far = np.linalg.norm(move,axis=-1,keepdims=True)
        p = p-move*np.minimum(1.,most/np.maximum(far,1e-9))
    return p


# Mesh over clay.
def skin(f,low,high,step,sharp=.12):
    """Points and triangles of f = 0 in a box, one point to a cell. Where the
    surface folds, the point lies on the fold."""
    low,high = np.asarray(low,float),np.asarray(high,float)
    n = np.ceil((high-low)/step).astype(int)+1
    block = 4
    n = (np.ceil((n-1)/block)*block).astype(int)+1
    axes = [low[i]+step*np.arange(n[i]) for i in range(3)]
    # Ask far apart first, then closely where the surface can be.
    m = (n-1)//block
    centre = np.stack(np.meshgrid(*[axes[i][:-1:block]+step*block*.5 for i in range(3)],indexing="ij"),-1).reshape(-1,3)
    near = np.abs(f(centre))<step*block*1.35
    field = np.full(tuple(n),np.nan,np.float32)
    grid = np.stack(np.meshgrid(*[np.arange(block+1)]*3,indexing="ij"),-1).reshape(-1,3)
    where = np.stack(np.unravel_index(np.flatnonzero(near),tuple(m)),-1)*block
    for part in np.array_split(where,max(1,len(where)//1500)):
        k = (part[:,None]+grid[None]).reshape(-1,3)
        field[k[:,0],k[:,1],k[:,2]] = f(low+k*step)
    known = ~np.isnan(field)
    corners = np.stack(np.meshgrid([0,1],[0,1],[0,1],indexing="ij"),-1).reshape(-1,3)
    view = lambda a,c: a[c[0]:a.shape[0]-1+c[0],c[1]:a.shape[1]-1+c[1],c[2]:a.shape[2]-1+c[2]]
    ok = np.logical_and.reduce([view(known,c) for c in corners])
    inside = field<0.
    count = sum(view(inside,c).astype(np.int8) for c in corners)
    cell = np.argwhere(ok&(count>0)&(count<8))
    index = np.full(tuple(n-1),-1,np.int64)
    index[cell[:,0],cell[:,1],cell[:,2]] = np.arange(len(cell))
    # Where the edges of each cell are crossed, and which way the surface faces there.
    edges = [(a,b) for a in range(8) for b in range(a+1,8) if np.abs(corners[a]-corners[b]).sum()==1]
    total,weight = np.zeros((len(cell),3)),np.zeros(len(cell))
    A,B = np.zeros((len(cell),3,3)),np.zeros((len(cell),3))
    crossings,owner = [],[]
    for a,b in edges:
        ka,kb = cell+corners[a],cell+corners[b]
        fa,fb = field[tuple(ka.T)],field[tuple(kb.T)]
        hit = np.flatnonzero((fa<0.)!=(fb<0.))
        t = (fa[hit]/(fa[hit]-fb[hit]))[:,None]
        q = low+(ka[hit]+(kb[hit]-ka[hit])*t)*step
        crossings.append(q); owner.append(hit)
    q,o = np.vstack(crossings),np.concatenate(owner)
    normal = slope(f,q,step*.12)
    np.add.at(total,o,q); np.add.at(weight,o,1.)
    middle = total/weight[:,None]
    d = ((q-middle[o])*normal).sum(-1)
    np.add.at(A,o,normal[:,:,None]*normal[:,None,:])
    np.add.at(B,o,normal*d[:,None])
    A += np.eye(3)*sharp
    move = np.linalg.solve(A,B[...,None])[...,0]
    far = np.linalg.norm(move,axis=1,keepdims=True)
    p = middle+move*np.minimum(1.,step*.9/np.maximum(far,1e-9))
    # A face for every edge of the grid that is crossed.
    faces = []
    for axis in range(3):
        u,v = [(1,2),(2,0),(0,1)][axis]
        a = [slice(1,-1)]*3; a[axis] = slice(0,-1)
        b = [slice(1,-1)]*3; b[axis] = slice(1,None)
        turn = inside[tuple(a)]!=inside[tuple(b)]
        k = np.argwhere(turn&known[tuple(a)]&known[tuple(b)])
        if not len(k): continue
        k = k+[0 if i==axis else 1 for i in range(3)]
        first = inside[tuple(k.T)]
        eu,ev = np.eye(3,dtype=int)[u],np.eye(3,dtype=int)[v]
        ring = np.stack([index[tuple((k-du*eu-dv*ev).T)] for du,dv in ((0,0),(1,0),(1,1),(0,1))],-1)
        good = (ring>=0).all(1)
        ring,first = ring[good],first[good]
        ring[first] = ring[first][:,::-1]
        # Split along the diagonal that keeps to the surface.
        one = np.linalg.norm(p[ring[:,0]]-p[ring[:,2]],axis=1)<=np.linalg.norm(p[ring[:,1]]-p[ring[:,3]],axis=1)
        faces += [ring[one][:,[0,1,2]],ring[one][:,[0,2,3]],ring[~one][:,[0,1,3]],ring[~one][:,[1,2,3]]]
    faces = np.vstack(faces)
    # The faces look out of the clay.
    c = p[faces].mean(1)
    side = np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
    if (side*slope(f,c,step*.2)).sum()<0.: faces = faces[:,::-1]
    return p,faces


def cut(p,faces,value):
    """Part a mesh where a value at its points changes sign. Gives the piece
    below 0 and the piece above it, as two meshes over one list of points."""
    v = np.where(np.abs(value)<1e-9,1e-9,value)
    low = v[faces]<0.
    n = low.sum(1)
    out = {True:[faces[n==3]],False:[faces[n==0]]}
    points,count = [p],len(p)
    made = {}
    split = faces[(n==1)|(n==2)]
    if len(split):
        side = v[split]<0.
        lone = np.where(side.sum(1)==1,side.argmax(1),(~side).argmax(1))
        r = np.arange(len(split))
        a,b,c = split[r,lone],split[r,(lone+1)%3],split[r,(lone+2)%3]
        pairs = np.sort(np.vstack([np.c_[a,b],np.c_[a,c]]),1)
        key,back = np.unique(pairs,axis=0,return_inverse=True)
        back = back.reshape(-1)
        t = v[key[:,0]]/(v[key[:,0]]-v[key[:,1]])
        points.append(p[key[:,0]]+(p[key[:,1]]-p[key[:,0]])*t[:,None])
        ab,ac = back[:len(a)]+count,back[len(a):]+count
        below = v[a]<0.
        tip = np.c_[a,ab,ac]
        rest = np.vstack([np.c_[ab,b,c],np.c_[ab,c,ac]])
        out[True] += [tip[below],rest[np.r_[~below,~below]]]
        out[False] += [tip[~below],rest[np.r_[below,below]]]
    p = np.vstack(points)
    return p,np.vstack(out[True]),np.vstack(out[False])


def tidy(p,faces,least=1e-10):
    """Drop what no face uses, and faces without an area."""
    area = np.linalg.norm(np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]]),axis=1)
    faces = faces[area>least]
    used = np.zeros(len(p),bool)
    used[faces] = True
    rank = np.cumsum(used)-1
    return p[used],rank[faces]


def weld(p,faces,reach=1e-5):
    key = np.round(p/reach).astype(np.int64)
    _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True)
    f = back.reshape(-1)[faces]
    f = f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
    return p[first],f


def thin(p,faces,want,f=None,keep=1.):
    """Take triangles out until so many are left. Open edges stay where they
    are. With the formula, the points that are left go back on to it."""
    if len(faces)<=want: return tidy(p,faces)
    import bpy
    p,faces = tidy(*weld(p,faces))
    mesh = bpy.data.meshes.new("panel")
    mesh.from_pydata(p.tolist(),[],faces.tolist())
    item = bpy.data.objects.new("panel",mesh)
    bpy.context.scene.collection.objects.link(item)
    m = item.modifiers.new("thin","DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = want/len(faces)
    m.use_collapse_triangulate = True
    got = item.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    q = np.empty(len(got.vertices)*3); got.vertices.foreach_get("co",q)
    got.calc_loop_triangles()
    k = np.empty(len(got.loop_triangles)*3,int); got.loop_triangles.foreach_get("vertices",k)
    bpy.data.objects.remove(item); bpy.data.meshes.remove(mesh)
    q,k = q.reshape(-1,3),k.reshape(-1,3)
    if f is not None:
        inner = np.ones(len(q),bool)
        inner[rim(k).reshape(-1)] = False
        q[inner] = settle(f,q[inner],3,.006)
    return tidy(q,k)


def rim(faces):
    """The open edges, each the way its face runs."""
    e = np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]])
    key = np.sort(e,1)
    _,first,n = np.unique(key,axis=0,return_index=True,return_counts=True)
    return e[first[n==1]]


def lip(p,faces,push,where=None):
    """Fold the open edges over: a strip from each to where push moves it."""
    e = rim(faces)
    if where is not None: e = e[where(p[e].mean(1))]
    ends,back = np.unique(e,return_inverse=True)
    back = back.reshape(-1,2)
    q = np.vstack([p[ends],push(p[ends])])
    n = len(ends)
    return q,np.vstack([np.c_[back[:,1],back[:,0],back[:,0]+n],np.c_[back[:,1],back[:,0]+n,back[:,1]+n]])


def fold_normals(p,faces,f,step=.004,limit=.80):
    """A normal for each corner of each face, straight from the formula. Asked a
    little inside the face, so both sides of a fold keep their own."""
    c = p[faces]
    m = c.mean(1,keepdims=True)
    far = np.linalg.norm(m-c,axis=-1,keepdims=True)
    inner = slope(f,(c+(m-c)*np.minimum(.45,step/np.maximum(far,1e-9))).reshape(-1,3)).reshape(-1,3,3)
    flat = np.cross(c[:,1]-c[:,0],c[:,2]-c[:,0])
    flat = flat/np.maximum(1e-12,np.linalg.norm(flat,axis=1,keepdims=True))
    bad = (inner*flat[:,None]).sum(-1)<.25
    inner[bad] = np.repeat(flat[:,None],3,1)[bad]
    return inner


def ends_normals(p,faces,limit=.72):
    """Normals for a mesh without a formula: smooth, but not over a fold."""
    c = p[faces]
    flat = np.cross(c[:,1]-c[:,0],c[:,2]-c[:,0])
    size = np.linalg.norm(flat,axis=1,keepdims=True)
    u = flat/np.maximum(1e-12,size)
    order = np.argsort(faces.reshape(-1),kind="stable")
    corner = faces.reshape(-1)[order]
    start = np.r_[0,np.flatnonzero(np.diff(corner))+1,len(corner)]
    out = np.zeros((len(faces)*3,3))
    for a,b in zip(start[:-1],start[1:]):
        k = order[a:b]
        w = flat[k//3]
        same = (u[k//3]@u[k//3].T)>limit
        out[k] = same@w
    return unit(out).reshape(-1,3,3)


def mirror(p,faces):
    """The other half, across the middle of the vehicle."""
    return np.vstack([p,p*[-1.,1.,1.]]),np.vstack([faces,faces[:,::-1]+len(p)])


def join(*parts):
    out,faces,n = [],[],0
    for p,f in parts:
        out.append(p); faces.append(f+n); n += len(p)
    return np.vstack(out),np.vstack(faces)


def lathe(profile,sides=24,arc=(0.,1.)):
    """A turned part about the X axis, from pairs of radius and x."""
    q = np.asarray(profile,float)
    a = np.linspace(arc[0],arc[1],sides+1)*2.*np.pi
    p = np.stack([np.repeat(q[:,1:2],sides+1,1),q[:,:1]*np.cos(a)[None],q[:,:1]*np.sin(a)[None]],-1).reshape(-1,3)
    k = np.arange(len(q)*(sides+1)).reshape(len(q),sides+1)
    a,b,c,d = k[:-1,:-1],k[:-1,1:],k[1:,1:],k[1:,:-1]
    f = np.vstack([np.stack([a,b,c],-1).reshape(-1,3),np.stack([a,c,d],-1).reshape(-1,3)])
    return weld(p,f,1e-6)


# What stands in the way of a lamp.
class Shadow:
    """Everything that can take light from a vertex. Rays meet both sides."""

    def __init__(self):
        from embreex import rtcore_scene
        self.scene = rtcore_scene.EmbreeScene()

    def add(self,p,faces):
        from embreex.mesh_construction import TriangleMesh
        TriangleMesh(self.scene,np.ascontiguousarray(p,np.float32),np.ascontiguousarray(faces,np.int32))

    def box(self,low,high):
        a,b = np.asarray(low,float),np.asarray(high,float)
        c = np.array([[x,y,z] for x in (a[0],b[0]) for y in (a[1],b[1]) for z in (a[2],b[2])])
        f = [(0,1,3),(0,3,2),(4,6,7),(4,7,5),(0,4,5),(0,5,1),(2,3,7),(2,7,6),(0,2,6),(0,6,4),(1,5,7),(1,7,3)]
        self.add(c,np.array(f))

    def clear(self,p,d,far):
        """1 where nothing is met within so many metres."""
        got = self.scene.run(np.ascontiguousarray(p,np.float32),np.ascontiguousarray(d,np.float32),query="DISTANCE")
        return (got>=far).astype(float)

    def lamp(self,p,n,at,size,rays=24,seed=3):
        """Share of a round lamp that each point sees."""
        rng = np.random.default_rng(seed)
        total = np.zeros(len(p))
        for _ in range(rays):
            q = np.asarray(at,float)+unit(rng.normal(size=(len(p),3)))*size*rng.random((len(p),1))**.33
            d = q-p
            far = np.linalg.norm(d,axis=1)
            total += self.clear(p+n*.004+d/far[:,None]*.003,d/far[:,None],far-.05)
        return total/rays

    def sky(self,p,n,reach=2.5,rays=64,seed=5):
        """Share of the open half space, and the mean way to it."""
        rng = np.random.default_rng(seed)
        total,way = np.zeros(len(p)),np.zeros_like(p)
        for _ in range(rays):
            d = unit(n+unit(rng.normal(size=n.shape))*.999)
            got = self.scene.run((p+n*.004+d*.002).astype(np.float32),d.astype(np.float32),query="DISTANCE")
            open_ = np.clip(got/reach,0.,1.)**.7
            total += open_; way += d*open_[:,None]
        return total/rays,unit(way+n*1e-3)


# Pens for the sheets.
def pen_line(p,points,wide,soft=0.,close=False):
    q = list(points)+([points[0],points[1]] if close else [])
    return p.brush(lambda pen,to,k: pen.line([to(*a) for a in q],fill=255,width=max(1,int(wide*k)),joint="curve"),soft)


def pen_fill(p,points,soft=0.):
    return p.brush(lambda pen,to,k: pen.polygon([to(*a) for a in points],fill=255),soft)


def gap(p,points,wide=.0065,close=False):
    """Two sheets of metal that do not meet."""
    m = pen_line(p,points,wide,0.,close)
    p.lay(m,"060606",.8,None,-.003)
    p.cavity = p.cavity*(1.-.80*m)
    near = pen_line(p,points,wide*3.6,.004,close)
    p.lay(near*(1.-m)*.30,"5a5348",.45)


# Handing it over to the game.
class Works(Mesh):
    """A Mesh that also takes clay, by the corner."""

    def lay(self,p,faces,normals,name,place,open_=1.):
        """Faces of a panel on one patch. Place gives the share of the patch
        across and up for each point."""
        if not len(faces): return
        q,n = p[faces].reshape(-1,3),normals.reshape(-1,3)
        u,v = place(q)
        self.put(q,n,np.broadcast_to([0.,0.,1.],q.shape),self.sheet.at(name,np.clip(u,0.,1.),np.clip(v,0.,1.)),
            np.arange(len(q)).reshape(-1,3),open_)

    def turned(self,profile,name,sides=24,at=(0.,0.,0.),flip=False,across=.7,ring=None,arc=(0.,1.)):
        """A lathe job about the X axis, looking out along +X. Faces that look
        sideways take the patch from straight ahead, the others wind round it."""
        p,f = lathe(profile,sides,arc)
        if flip: p,f = p*[-1.,1.,1.],f[:,::-1]
        side = np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
        c = p[f].mean(1)
        n = ends_normals(p,f,.55)
        s = -1. if flip else 1.
        self.lay(p+np.asarray(at,float),f,n,name,lambda q: (.5-s*(q[:,2]-at[2])/across,.5+(q[:,1]-at[1])/across))

    def bake(self,shadow,lamps,rays=24,reach=2.2,skies=72):
        """Vertex light. The share of the sky goes to the tint, the share of up
        to four lamps (place and size, or None) comes back by the vertex."""
        (p,n,*_),_ = self.arrays()
        key = np.c_[np.round(p*2e3),np.round(n*40)].astype(np.int64)
        _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True)
        back = back.reshape(-1)
        q,m = p[first],n[first]
        light,_ = shadow.sky(q,m,reach,skies)
        seen = np.ones((len(q),4))
        for i,lamp in enumerate(lamps):
            if lamp is not None: seen[:,i] = shadow.lamp(q,m,lamp[0],lamp[1],rays)
        at = 0
        light = light[back]
        for c in self.cols[4]:
            c[:,3] *= light[at:at+len(c)]
            at += len(c)
        return seen[back]


def stock(size=.24):
    """Plain material by the metre, from whichever side."""
    return lambda q: (np.mod(q[:,0]*.77+q[:,2],size)/size*.98+.01,np.mod(q[:,1]+q[:,2]*.31,size)/size*.98+.01)


class Job:
    """A vehicle in the making: one mesh to a finish."""
    parts = ("Body",)

    def __init__(self,sheet,fine=1.):
        self.sheet = sheet
        self.fine = fine
        self.part = {name:Works(sheet) for name in self.parts}

    def twice(self,name,p,faces,formula,lay,tone,data=(0.,0.),turn_=None):
        """A piece of the right half and its other half."""
        n = fold_normals(p,faces,formula) if turn_ is None else turn_
        m = self.part[name]
        m.tone,m.data = tone,data
        lay(m,p,faces,n)
        lay(m,p*[-1.,1.,1.],faces[:,::-1],(n*[-1.,1.,1.])[:,::-1])

    def light(self,lamps,frame,ground):
        """Which lamps of the yard each point sees, with the car where it stands."""
        shade = Shadow()
        for name,m in self.part.items():
            if name=="Glass" or not m.count: continue
            (p,*_),f = m.arrays()
            shade.add(p,f)
        a = np.array([[-9.,ground,-9.],[9.,ground,-9.],[9.,ground,9.],[-9.,ground,9.]])
        shade.add(a,np.array([[0,1,2],[0,2,3]]))
        turn_,at = frame
        local = [None if l is None else ((np.asarray(l[0])-at)@turn_.T,l[1]) for l in lamps]
        return {name:m.bake(shade,local) if m.count else None for name,m in self.part.items()}


# The yard, as game/storm has it.
LAMPS = [((-3.98,5.262,-38.),.16),((15.6,4.16,-12.),.16),((-.46,2.66,-2.02),.12),None]


def pose(at,yaw):
    """Rows that take local axes to the world."""
    c,s = np.cos(yaw),np.sin(yaw)
    return np.array([[c,0.,-s],[0.,1.,0.],[s,0.,c]]),np.asarray(at,float)


def halve(label,meshes):
    """Cuts the lower half off a sheet that is empty there."""
    for kind in ("_sheet.png","_relief.png"):
        image = Image.open(STORM/(label+kind)); image.load()
        image.crop((0,0,image.width,image.height//2)).save(STORM/(label+kind),optimize=True)
    for m in meshes:
        m.cols[3] = [np.asarray(uv)*[1.,2.] for uv in m.cols[3]]
        assert max(uv.max() for uv in m.cols[3])<=1.


def ship(path,nodes):
    """glTF 2.0. A node is a name and its surfaces: name, mesh and, for each
    vertex, up to four lamps in TEXCOORD_2 and 3, which the game finds in CUSTOM0.
    Directions and places on a sheet are packed as KHR_mesh_quantization has it."""
    blob = bytearray()
    views,accessors,meshes,materials = [],[],[],[]
    def store(a,kind,part,norm=False,box=False,target=34962):
        a = np.ascontiguousarray(a)
        short = a.itemsize*a.shape[1]%4//a.itemsize if a.ndim==2 else 0
        if short: a = np.c_[a,np.zeros((len(a),4//a.itemsize-short),a.dtype)]
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=a.nbytes,target=target))
        if short: views[-1]["byteStride"] = a.strides[0]
        entry = dict(bufferView=len(views)-1,componentType=part,count=len(a),type=kind)
        if norm: entry["normalized"] = True
        if box: entry.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        accessors.append(entry)
        blob.extend(a.tobytes()); blob.extend(b"\0"*(-len(blob)%4))
        return len(accessors)-1
    def share(a): return np.round(np.clip(a,0.,1.)*65535.).astype("<u2")
    def way(a,to): return np.round(np.clip(a,-1.,1.)*np.iinfo(to).max).astype(to)
    total = 0
    for name,surfaces in nodes:
        made,sum_ = [],0
        for label,mesh,seen in surfaces:
            (p,n,t,uv,colour,data,_),faces = mesh.arrays()
            seen = np.zeros((len(p),0)) if seen is None else seen
            key = np.c_[np.round(p*1e4),np.round(n*120),np.round(uv*4096),np.round(colour*255),np.round(data*8192),t[:,3:]].astype(np.int64)
            _,first,back = np.unique(key,axis=0,return_index=True,return_inverse=True)
            back = back.reshape(-1)
            order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order))
            first = first[order]; faces = rank[back][faces]
            faces = faces[(faces[:,0]!=faces[:,1])&(faces[:,1]!=faces[:,2])&(faces[:,0]!=faces[:,2])]
            p,n,t,uv,colour,data,seen = (a[first] for a in (p,n,t,uv,colour,data,seen))
            whole = uv.min()<0. or uv.max()>1.
            attributes = dict(POSITION=store(p.astype("<f4"),"VEC3",5126,box=True),NORMAL=store(way(n,"<i2"),"VEC3",5122,True),
                TANGENT=store(way(t,"i1"),"VEC4",5120,True),
                TEXCOORD_0=store(uv.astype("<f4"),"VEC2",5126) if whole else store(share(uv),"VEC2",5123,True),
                TEXCOORD_1=store(share(data),"VEC2",5123,True),
                COLOR_0=store(np.round(np.clip(colour,0.,1.)*255.).astype("u1"),"VEC4",5121,True))
            for i in range(0,seen.shape[1],2): attributes["TEXCOORD_%d" % (2+i//2)] = store(share(seen[:,i:i+2]),"VEC2",5123,True)
            wide = "<u4" if len(p)>65535 else "<u2"
            index = store(faces.astype(wide).reshape(-1),"SCALAR",5125 if wide=="<u4" else 5123,target=34963)
            if label not in materials: materials.append(label)
            made.append(dict(attributes=attributes,indices=index,material=materials.index(label)))
            sum_ += len(faces)
            print(f"{name:16}{label:10}{len(p):7} vertices{len(faces):7} triangles")
        meshes.append(dict(name=name,primitives=made))
        total += sum_
    scene = dict(asset=dict(version="2.0",generator="Bellwether motor pool"),extensionsUsed=["KHR_mesh_quantization"],scene=0,
        scenes=[dict(nodes=list(range(len(meshes))))],nodes=[dict(name=m["name"],mesh=i) for i,m in enumerate(meshes)],
        materials=[dict(name=m) for m in materials],meshes=meshes,buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
    meta = json.dumps(scene,separators=(",",":")).encode()
    meta += b" "*(-len(meta)%4)
    Path(path).parent.mkdir(exist_ok=True)
    Path(path).write_bytes(pack("<4sIIII",b"glTF",2,28+len(meta)+len(blob),len(meta),0x4E4F534A)+meta+pack("<II",len(blob),0x004E4942)+blob)
    print(Path(path).name,round(Path(path).stat().st_size/1e6,2),"MB,",total,"triangles")
