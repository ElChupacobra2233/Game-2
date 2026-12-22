"""Cured resin, pressed sheet-metal returns and double-shot moulded keys.

The contact coordinate on each phone face is in metres from the middle
of its key array. The moving BeigePad carries the same grid ID in its UVs
as the original switches. All details are authored offline.
"""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from model import OUT, frame, surface, unit, joins, solid
import model


def cap(center, width, depth, height, material, artwork, tint, radius=.00142,
        slope=0., taper=.105, dish=.00036):
    """Raised, drafted walls with an eased shoulder and shallow finger cup."""
    w, d = width*.5, depth*.5
    radius = min(radius,w*.41,d*.41)
    # Distinct normal rings catch a highlight along the bevel even after
    # the camera has moved close enough to see the profile of a single key.
    shoulders = [(1.,.0,-.99),(1.,.058,-.24),(.982,.17,.026),
                 (1.-taper*.84,.843,.092),(1.-taper,.936,.387),
                 (1.-taper-.037,.982,.853),(1.-taper-.080,1.,.996)]
    # At a metre a bevel of half a millimetre needs no more than its two ends,
    # and the two boards at the back no more than a wall, a shoulder and a top.
    if model.fine: shoulders = [(1.,.0,-.10),(.982,.17,.026),(1.-taper*.84,.843,.092),(1.-taper-.012,.955,.55),(1.-taper-.080,1.,.996)]
    plain=model.fine and material!="RedKeys"
    if plain: shoulders=shoulders[::2]
    turn=4 if not model.fine else 2 if material=="Keytops" else 3
    theta=np.linspace(0.,math.pi*.5,turn)[None,:]+np.arange(4)[:,None]*math.pi*.5
    # Add one midpoint to each straight side of the top to give it a real
    # concavity. Along an elongated key, the centre of each edge must not
    # emerge as a narrow, pointed ridge.
    a=theta.flatten()
    nx,nz=np.cos(a),np.sin(a)
    dx=np.repeat([1,-1,-1,1],turn)*(w-radius)+radius*nx
    dz=np.repeat([1,1,-1,-1],turn)*(d-radius)+radius*nz
    def split(s):
        ends=np.arange(1,5)*turn
        return np.insert(s,ends,[(s[i-1]+s[i%(4*turn)])*.5 for i in ends])
    if not plain: dx,dz,nx,nz=map(split,(dx,dz,nx,nz))
    m=len(dx)
    vertices=[]; normals=[]; coords=[]
    x0,y0,x1,y1=artwork
    def ring(x,y,z,bx,by,bz,uvscale):
        vertices.append(np.column_stack([x,y,z]))
        normals.append(unit(np.column_stack([bx,by,bz])))
        u=(np.clip(dx/w*uvscale,-.992,.992)+1.)*.5
        v=(np.clip(dz/d*uvscale,-.992,.992)+1.)*.5
        coords.append(np.column_stack([x0+(x1-x0)*u,y0+(y1-y0)*v]))
    for scale,h,top in shoulders:
        side=math.sqrt(max(.0,1.-top**2))
        x,z=dx*scale,dz*scale
        y=np.full(m,(h-.5)*height)
        ring(x,y,z,nx*side,np.full(m,top),nz*side,1.)
    crown=1.-taper-.080
    for fraction in [] if plain else [.55] if model.fine else [.71,.29]:
        x=dx*crown*fraction
        z=dz*crown*fraction
        y=np.full(m,height*.5-dish*(1.-fraction*fraction))
        ring(x,y,z,-2.*dish*x/(w*crown)**2,np.ones(m),-2.*dish*z/(d*crown)**2,fraction)
    v=np.vstack(vertices)
    n=np.vstack(normals)
    f=joins(len(vertices),m)
    v=np.vstack([v,[0.,height*.5-dish,0.],[0.,-height*.5,0.]])
    n=np.vstack([n,[0.,1.,0.],[0.,-1.,0.]])
    uv=np.vstack([*coords,[(x0+x1)*.5,(y0+y1)*.5],[x0,y0]])
    first=np.arange(m)
    last=first+(len(vertices)-1)*m
    f=np.vstack([f,np.column_stack([first,np.roll(first,-1),np.full(m,len(v)-1)]),
                 np.column_stack([np.roll(last,-1),last,np.full(m,len(v)-2)])])
    with frame(center,model.rot_x(slope)):
        surface(v,n,f,('ffffff',material),uv)
    parts=model.objects[model.current][material]
    pos,norm,color,uv,f=parts[-1]
    # The colour channel is the key contact occlusion. Brass dye is
    # protected below the cap shoulder, polished to a satin on the pad.
    shade=np.clip(.392+.77*(v[:,1]/height+.5),.33,1.)
    parts[-1]=(pos,norm,np.clip(color*shade[:,None]*tint,.0,1.),uv,f)


def keyface(center, size, material, radius, array_center):
    """Give a plate metric UVs, letting the wells shade the shoulder around it."""
    solid(center,size,('ffffff',material),.00165,radius,segments=6,fillets=3)
    parts=model.objects[model.current][material]
    v,n,c,uv,f=parts[-1]
    local=(v-(model.T-model.origins[model.current]))@model.R
    uv=local[:,[0,2]]-np.asarray(array_center)
    parts[-1]=(v,n,c,uv,f)


def bevel_wear(vertices,normals,faces):
    """Estimate convex exposure from the change of normal over each edge."""
    a=faces.ravel()
    b=np.roll(faces,-1,axis=1).ravel()
    d=vertices[b]-vertices[a]
    steps=np.sum(d*d,axis=1)
    curve=np.sum((normals[b]-normals[a])*d,axis=1)/np.maximum(steps,1e-11)
    exposure=np.zeros(len(vertices))
    np.maximum.at(exposure,a,curve)
    np.maximum.at(exposure,b,curve)
    # Broad panels are protected. Proud edges with a 1–7 mm casting radius
    # feel the operator's wrist, the telephone cord and the cleaning cloth.
    return np.clip((exposure-39.)/343.,0.,1.)**.64


def worn_lacquer():
    """Tileable material sample, 206 mm across. Lifting paint, tint, gloss, relief."""
    rng=np.random.default_rng(96511)
    width=1024
    def noise(radius):
        # Accumulate the low-frequency component on a coarser octave grid.
        scale=max(1,2**int(np.log2(max(1.,radius/3.))))
        field=rng.standard_normal((width//scale,width//scale)).astype('f')
        field=gaussian_filter(field,radius/scale,mode='wrap')
        if scale>1:
            from scipy.ndimage import zoom
            field=zoom(field,scale,order=3,mode='grid-wrap',grid_mode=True)
        return field/field.std()
    pores,grain,body,traffic,age=[noise(r) for r in [.61,1.72,4.43,13.,44.]]
    chips=Image.new('L',(width,width))
    furrows=Image.new('L',(width,width))
    flake=ImageDraw.Draw(chips)
    scratch=ImageDraw.Draw(furrows)
    # A small number of scars, each with a cluster of flakes beside the
    # main loss. Long cleaned arcs have a faint double lip.
    for _ in range(52):
        cx,cy=rng.integers(32,width-32,2)
        angle=rng.uniform(-math.pi,math.pi)
        tangent=np.array([math.cos(angle),math.sin(angle)])
        side=tangent[::-1]*[-1.,1.]
        for j in range(int(rng.integers(2,8))):
            center=np.array([cx,cy])+tangent*rng.normal(0.,10.)+side*rng.normal(0.,4.)
            major=rng.uniform(1.4,5.8)*(1.68 if j==0 else 1.)
            minor=rng.uniform(.44,1.81)
            radius=rng.uniform(.41,1.42,13)
            t=np.linspace(.0,2.*math.pi,13,endpoint=False)
            points=center+radius[:,None]*(major*np.cos(t)[:,None]*tangent+minor*np.sin(t)[:,None]*side)
            flake.polygon([tuple(p) for p in points],int(rng.integers(107,243)))
    for _ in range(54):
        x,y=rng.integers(110,width-110,2)
        angle=rng.uniform(-.37,.72)+rng.choice([.0,.0,1.57])
        tangent=np.array([math.cos(angle),math.sin(angle)])
        side=tangent[::-1]*[-1.,1.]
        length=rng.uniform(17.,94.)
        bend=rng.uniform(-7.,7.)
        for j in range(int(rng.integers(1,5))):
            t=np.linspace(-.8,rng.uniform(.02,1.),18)
            path=np.array([x,y])+t[:,None]*tangent*length+side*(bend*t*t+.72*t+j*3.16)[:,None]
            scratch.line([tuple(p) for p in path],fill=int(rng.integers(66,213)),width=1)
    loss=gaussian_filter(np.asarray(chips,dtype='f'),.53,mode='wrap')
    cut=gaussian_filter(np.asarray(furrows,dtype='f'),.65,mode='wrap')
    oil=np.maximum(.0,body*.57+traffic*.83+age*.77-.16)
    wear=57.+pores*5.+grain*12.+body*13.+traffic*8.+age*7.+loss*.96+cut*.66
    tone=180.+pores*4.+grain*3.+body*3.94+traffic*6.+age*15.-cut*.17-loss*.12
    rough=128.+pores*6.+grain*7.+body*9.+traffic*11.+age*12.+cut*.59+loss*.34-oil*28.
    height=150.+pores*5.+grain*6.+body*3.+traffic*3.-cut*.44-loss*.57
    packed=np.dstack([wear,tone,rough,height])
    Image.fromarray(np.clip(packed,0,255).astype('uint8')).save(OUT/'lacquer.png')


def reveal(coat,rim,seal):
    """Radiused, continuous ABS return around the actual phosphor surface."""
    # Half-extents on the XY plane, radius, depth, normal inclination in degrees.
    profile=[(.1477,.1222,.0093,.1701,89.),(.1477,.1222,.0093,.1923,89.),
             (.1471,.1216,.0091,.1956,66.),(.1456,.1201,.0087,.1983,47.),
             (.1431,.1176,.0081,.2002,21.),(.1414,.1159,.008,.2009,9.),
             (.1293,.1030,.012,.2010,2.),(.1265,.1002,.012,.2005,-18.),
             (.1232,.0971,.010,.1989,-31.),(.1204,.0942,.009,.1970,-36.),
             (.1195,.0930,.008,.1962,-39.),(.1186,.0925,.007,.1953,-55.),
             (.1173,.0916,.006,.1939,-54.),(.1166,.0909,.005,.1932,-46.)]
    angles=(np.linspace(0,math.pi*.5,9)[None,:]+np.arange(4)[:,None]*math.pi*.5).flatten()
    cx,cy=np.repeat([1.,-1.,-1.,1.],9),np.repeat([1.,1.,-1.,-1.],9)
    x,y=np.cos(angles),np.sin(angles)
    v,n=[],[]
    for w,h,r,d,angle in profile:
        t=math.radians(angle)
        v.append(np.column_stack([cx*(w-r)+x*r,cy*(h-r)+y*r,np.full(len(x),d)]))
        n.append(np.column_stack([x*math.sin(t),y*math.sin(t),np.full(len(x),math.cos(t))]))
    for i,j,mat in [(0,7,coat),(7,10,rim),(10,len(v)-1,seal)]:
        surface(np.vstack(v[i:j+1]),np.vstack(n[i:j+1]),joins(j-i+1,len(x))[:,::-1],mat)


def vents(width,height,coat,seal):
    """An overlapping stamped louvre above the shadowed depth of a vent."""
    model.quad((0.,0.,.00114),width,height,seal)
    slope=model.rot_x(-.549)
    model.slab((0.,height*.461,.00148),(width-.00126,.0013,.00335),coat,slope)
    # Two short returns support the outer lip.
    for side in (-1.,1.):
        model.slab((side*(width*.5-.0012),height*.32,.00142),(.00127,.0013,.0031),coat,slope)


def service_screw(c,rotation=0.,radius=.0028):
    """Machined and slotted fastener with two countersunk rings."""
    with frame(c,model.rot_z(rotation)):
        front=model.rot_x(math.pi*.5)
        model.cylinder((0.,0.,.00018),radius*1.22,.00064,('241e16','Rubber'),.00022,front,sides=16,fillets=1)
        model.cylinder((0.,0.,.00067),radius,.0012,('958669','Metal'),.00045,front,sides=16,fillets=1)
        for r,h in ((1.5,.35),(.39,1.37)):
            solid((0.,0.,.0013),(r*radius,.00041,h*radius),('271e14','Rubber'),.00012,.0002,front,segments=1,fillets=1)
