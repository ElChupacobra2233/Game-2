"""Tiny procedural hard-surface toolkit. All dimensions in metres, +Z faces operator."""
import json, struct, math, contextlib, collections
from pathlib import Path
import numpy as np
from math import pi, sin, cos, sqrt, atan2

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'game'/'desk'
R = np.eye(3)
T = np.zeros(3)
I = np.eye(3)
objects = {}
origins = {}
parents = {}
tints = {}
fine = 0.   # Largest error of a rounding in metres. At 0 a part gets all it asked for.
panes = {'KitDoor'}   # Finishes one looks through. They neither hide nor shade.
leads = set()   # Cables that have as many rings as their bends need.

def rot_x(a):
    return np.array([[1,0,0],[0,cos(a),-sin(a)],[0,sin(a),cos(a)]])

def rot_y(a):
    return np.array([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])

def rot_z(a):
    return np.array([[cos(a),-sin(a),0],[sin(a),cos(a),0],[0,0,1]])

@contextlib.contextmanager
def frame(c=(0,0,0), rot=I):
    global R,T
    prev = R,T
    T = R @ c + T
    R = R @ rot
    yield
    R,T = prev

@contextlib.contextmanager
def node(name, pivot=(0,0,0), parent=None):
    global current
    prev = current
    objects[name] = collections.defaultdict(list)
    origins[name] = R @ pivot + T
    parents[name] = parent
    current = name
    yield
    current = prev

objects['Stationery'] = collections.defaultdict(list)
origins['Stationery'] = np.zeros(3)
parents['Stationery'] = None
current = 'Stationery'

def color(hex_color):
    if hex_color in tints:
        return tints[hex_color]
    a = np.array([int(hex_color[j:j+2],16) for j in (0,2,4)])/255
    tints[hex_color] = np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
    return tints[hex_color]

def surface(v,n,f,base,uv=None):
    tint, mat = (base if isinstance(base,tuple) else (base,'Enamel'))
    v = np.asarray(v).reshape(-1,3) @ R.T + T - origins[current]
    n = np.asarray(n).reshape(-1,3) @ R.T
    c = np.broadcast_to(color(tint),v.shape)
    uv = np.zeros((len(v),2)) if uv is None else np.asarray(uv).reshape(-1,2)
    objects[current][mat].append((v,n,c,uv,np.int32(f).reshape(-1,3)))

def joins(k,m,closed=True):
    a = np.arange(k-1)[:,None]*m + np.arange(m if closed else m-1)
    b = a + 1 - closed*(a%m==m-1)*m
    return np.stack((a,a+m,b,b,a+m,b+m),axis=-1).reshape(-1,3)

def quad(c,w,h,base,rect=(0,0,1,1),rot=I,sub=1,bulge=0.):
    u,v=np.meshgrid(np.linspace(0,1,sub+1),np.linspace(0,1,sub+1))
    x,y=(u-.5)*w,(.5-v)*h
    z=bulge*(1-(x/(w*.5))**2)*(1-(y/(h*.5))**2)
    n=np.stack((8*bulge*x/w**2*(1-(2*y/h)**2),8*bulge*y/h**2*(1-(2*x/w)**2),np.ones_like(x)),axis=-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    with frame(c,rot):
        surface(np.stack((x,y,z),-1),n,joins(sub+1,sub+1,False),base,np.stack((u*(rect[2]-rect[0])+rect[0],v*(rect[3]-rect[1])+rect[1]),-1))

def turns(r,most,sweep=pi*.5,least=1):
    """Steps that a sweep of radius r needs to look round."""
    if not fine or r<=0.: return most
    return min(most,max(least,int(np.ceil(sweep/(2.*np.arccos(max(-1.,1.-fine/r)))))))

def solid(c,size,base,bevel=.002,radius=None,rot=I,segments=3,fillets=2,nside=None,taper=0):
    """Extrude a rounded rectangle with a variable footprint and soft edge blends."""
    w,h,d = size
    r = min(w*.5,d*.5,max(radius if radius is not None else bevel,.000005))
    b = min(h*.49999,r*.99999,max(bevel,.000001))
    plain = b<fine
    if plain and r<2.*fine and not nside and not taper:
        return slab(c,size,base,rot)
    segments,fillets = turns(r,segments),turns(b,fillets)
    if nside:
        nside = turns(r,nside,2*pi,min(nside,10))
        angles = np.arange(nside)*2*pi/nside
        dx=dz=np.zeros(nside)
    else:
        angles = (np.linspace(0,pi*.5,segments+1)[None,:]+np.arange(4)[:,None]*pi*.5).flatten()
        dx = np.repeat([1,-1,-1,1],segments+1)*(w*.5-r)
        dz = np.repeat([1,1,-1,-1],segments+1)*(d*.5-r)
    m=len(angles)
    cap=np.stack([np.zeros(m-2,dtype=int),np.arange(1,m-1),np.arange(2,m)],axis=-1)
    if plain:
        # An edge too fine to show: a wall and two ends, each with its own light.
        y=np.array([-.5,.5,-.5,.5])[:,None]*h+0*angles
        s=1+(y/h+.5)*taper
        flat=np.array([0,0,1,1])[:,None]+0*angles
        normal=np.stack(((1-flat)*np.cos(angles),flat*np.sign(y),(1-flat)*np.sin(angles)),-1)
        with frame(c,rot):
            surface(np.stack(((dx+r*np.cos(angles))*s,y,(dz+r*np.sin(angles))*s),-1),normal,np.vstack((joins(2,m),2*m+cap,3*m+cap[:,::-1])),base)
        return
    a=np.linspace(-pi/2,0.,fillets+1)
    a=np.r_[a,-a[::-1]][:,None]
    k=len(a)
    rr=r-b*(1-np.cos(a))
    y=np.sign(np.arange(k)[:,None]-(k-1)*.5)*(h*.5-b)+b*np.sin(a)
    x=dx+rr*np.cos(angles)
    z=dz+rr*np.sin(angles)
    s=1+(y/h+.5)*taper
    xyz=np.stack((x*s,y+0*x,z*s),-1)
    ny=np.sin(a)+0*x
    normal=np.stack((np.cos(a)*np.cos(angles),ny,np.cos(a)*np.sin(angles)),axis=-1)
    if taper:
        normal[:,:,1]-=taper*(x*normal[:,:,0]+z*normal[:,:,2])/h
        normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    faces=np.vstack((joins(k,m),cap,(k-1)*m+cap[:,::-1]))
    with frame(c,rot):
        surface(xyz,normal,faces,base)

def cylinder(c,r,h,base,b=.001,rot=I,sides=32,**kw):
    solid(c,(2*r,h,2*r),base,b,r,rot,nside=sides,**kw)

def dot(c,r,base,rot=I,sides=8):
    """The mouth of a hole that is too small to look into. Faces up."""
    a=np.arange(sides)*2*pi/sides
    with frame(c,rot):
        surface(np.stack((r*np.cos(a),0*a,r*np.sin(a)),-1),np.tile([0.,1.,0.],(sides,1)),[[0,k+1,k] for k in range(1,sides-1)],base)

def slab(c,size,base,rot=I):
    """Six plain faces, for what is too small to show an edge."""
    w,h,d=size
    with frame(c,rot):
        for turn,wide,high,deep in [(I,w,h,d),(rot_y(pi),w,h,d),(rot_y(pi/2),d,h,w),(rot_y(-pi/2),d,h,w),(rot_x(-pi/2),w,d,h),(rot_x(pi/2),w,d,h)]:
            quad(turn@np.array([0,0,deep*.5]),wide,high,base,rot=turn)

def unit(vec):
    return vec/np.maximum(1e-9,np.linalg.norm(vec,axis=-1,keepdims=True))

def lathe(profile,base,sides=36):
    """Turn a profile around Y. Input is radius-height points, bottom to top."""
    p=np.asarray(profile)
    sides=turns(p[:,0].max(),sides,2*pi,min(sides,10))
    a=np.arange(sides)*2*pi/sides
    x=p[:,0:1]*np.cos(a)
    z=p[:,0:1]*np.sin(a)
    y=p[:,1:]+0*x
    xyz=np.stack((x,y,z),-1)
    n=unit(np.cross(np.gradient(xyz,axis=0), np.roll(xyz,-1,axis=1)-np.roll(xyz,1,axis=1)))
    surface(xyz,n,joins(len(p),sides),base)

def thinned(p,error,bend):
    """Leave out what a run of points does not need. bend is the most a cable
    may turn in one ring, in radians."""
    way=unit(np.diff(p,axis=0))
    keep=[0]
    while keep[-1]<len(p)-1:
        i=keep[-1]
        j=i+1
        while j<len(p)-1:
            chord=p[j+1]-p[i]
            off=p[i+1:j+1]-p[i]
            off=off-np.outer(off@chord/max(chord@chord,1e-18),chord)
            if np.linalg.norm(off,axis=1).max()>error or np.arccos(np.clip(way[i]@way[j],-1.,1.))>bend: break
            j+=1
        keep.append(j)
    return p[keep]

def rope(points,radius,base,sides=8,sub=1,loose=0.,along=None):
    """Parallel transport keeps the cable mesh smooth through bends. loose is how
    far a laid cable may cut a corner, in metres. along is a number for each of
    the points, which the mesh keeps in the first texture coordinate."""
    p = np.array(points)
    sides = turns(radius,sides,2*pi,3 if radius<1.47*fine else 4)
    lead = fine and sub>1
    if lead: sides = min(sides,6)
    if sub>1:
        q=np.vstack([2*p[0]-p[1],p,p[-1]*2-p[-2]])
        a,b,c,d=[q[j:j+len(p)-1,None,:] for j in range(4)]
        t=np.arange(sub)[None,:,None]/sub
        p=np.vstack([(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)).reshape(-1,3),p[-1]])
    if lead: p = thinned(p,max(loose,.35*fine),.24)
    tangent=unit(np.vstack([p[1]-p[0],p[2:]-p[:-2],p[-1]-p[-2]]))
    u=np.zeros_like(tangent)
    hint=np.eye(3)[np.argmin(np.abs(tangent[0]))]
    for j,axis in enumerate(tangent):
        u[j]=unit(hint-axis*hint.dot(axis))
        hint=u[j]
    v=np.cross(u,tangent)
    a = 2*pi*np.arange(sides)/sides
    n=u[:,None,:]*np.cos(a)[None,:,None]+v[:,None,:]*np.sin(a)[None,:,None]
    uv = None if along is None else np.stack((np.repeat(along,sides),np.zeros(len(p)*sides)),axis=1)
    surface(p[:,None,:]+radius*n,n,joins(len(p),sides),base,uv)
    if lead:
        mat = base[1] if isinstance(base,tuple) else 'Enamel'
        leads.add((current,mat,len(objects[current][mat])-1))

def arc(c,r,theta,thick,base,rot=I,steps=40,sides=6):
    steps=turns(r,steps,abs(theta[1]-theta[0]),6)
    with frame(c,rot):
        rope([(r*cos(a),r*sin(a),0) for a in np.linspace(*theta,steps+1)],thick,base,sides)

def write(path):
    """Group by material per moving part and write portable glTF 2.0."""
    doc = dict(asset={'version':'2.0','generator':'Bellwether model shop'},
        scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=[],accessors=[],bufferViews=[])
    buf = bytearray()
    def accessor(ar,kind='VEC3',dtype='<f4',bounds=False):
        ar=np.asarray(ar,dtype=dtype)
        view=dict(buffer=0,byteOffset=len(buf),byteLength=ar.nbytes,target=34963 if kind=='SCALAR' else 34962)
        info=dict(bufferView=len(doc['bufferViews']),type=kind,count=len(ar),componentType={'<f4':5126,'<u4':5125,'<u2':5123}[dtype])
        if bounds:
            info.update(min=ar.min(axis=0).tolist(),max=ar.max(axis=0).tolist())
        buf.extend(ar.tobytes())
        buf.extend(b'\0'*(-len(buf)%4))
        doc['bufferViews'].append(view)
        doc['accessors'].append(info)
        return len(doc['accessors'])-1
    mats={}
    tally=0
    for name,parts in objects.items():
        prims = []
        for key,group in parts.items():
            if key not in mats:
                metal,rough={'Chrome':(.76,.28),'Metal':(.38,.58),'Rubber':(0,.78),'Gloss':(0,.19),'Atlas':(0,.68),'Ink':(0,.65),'Wood':(0,.57)}.get(key,(0,.42))
                mats[key]=len(doc['materials'])
                doc['materials'].append(dict(name=key,pbrMetallicRoughness=dict(metallicFactor=metal,roughnessFactor=rough)))
            verts,norms,colors,uvs,faces=zip(*group)
            positions=np.vstack(verts)
            offs=np.cumsum([0]+[len(x) for x in verts[:-1]])
            indices=np.vstack([x+i for x,i in zip(faces,offs)])
            tally+=len(indices)
            attr=dict(POSITION=accessor(positions,bounds=True),NORMAL=accessor(np.vstack(norms)),COLOR_0=accessor(np.vstack(colors)),TEXCOORD_0=accessor(np.vstack(uvs),'VEC2'))
            prims.append(dict(attributes=attr,indices=accessor(indices.ravel(),'SCALAR','<u2' if len(positions)<65536 else '<u4'),material=mats[key]))
        i=len(doc['nodes'])
        origin=origins[name]
        if parents[name]:
            parent=list(objects).index(parents[name])
            doc['nodes'][parent].setdefault('children',[]).append(i)
            origin=origin-origins[parents[name]]
        else:
            doc['scenes'][0]['nodes'].append(i)
        doc['nodes'].append(dict(name=name,mesh=i,translation=origin.tolist()))
        doc['meshes'].append(dict(name=name,primitives=prims))
    doc['buffers']=[dict(byteLength=len(buf))]
    payload=json.dumps(doc,separators=(',',':')).encode('ascii')
    payload+=b' '*(-len(payload)%4)
    glb=struct.pack('<4sIIII',b'glTF',2,28+len(payload)+len(buf),len(payload),0x4e4f534a)
    path.write_bytes(glb+payload+struct.pack('<II',len(buf),0x004e4942)+buf)
    print(f'{len(objects)} nodes, {sum(map(len,objects.values()))} draw calls, {tally:,} triangles, {len(buf):,} B')
