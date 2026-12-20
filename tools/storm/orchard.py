"""Grow the two surviving apple trees outside dispatch. Rebuild with Python + NumPy.

One original glTF mesh with an angular leaf fold, bent leaders and lobed fruit.
The three bands of UV.x identify bark, foliage and fruit to the storm shader.
"""
from pathlib import Path
from math import pi, cos, sin
from struct import pack
from random import Random
import json
import numpy as np

out = Path(__file__).resolve().parents[2]/"game"/"storm"/"orchard.glb"
rng = Random(19971115)
rand = rng.uniform
vertices, normals, uv, indices = [], [], [], []
up = np.array([0.,1.,0.])


def unit(v):
    return v / max(1.e-7,float(v@v)**.5)


def point(p,n,u,v):
    vertices.append(p)
    normals.append(unit(n))
    uv.append((u,v))


def join(start,width,rings):
    for j in range(rings-1):
        for i in range(width-1):
            k = start+j*width+i
            indices.extend([k,k+width,k+1,k+1,k+width,k+1+width])


def limb(points,sides=6):
    """Turn a polyline into one continuous tapered limb."""
    start = len(vertices)
    x = np.array([1.,.0,.0])
    for i,(p,r) in enumerate(points):
        direction = unit(points[min(len(points)-1,i+1)][0] - points[max(0,i-1)][0])
        z = unit(np.cross(direction,x))
        x = unit(np.cross(z,direction))
        for j in range(sides+1):
            a = 2.*pi*j/sides
            n = cos(a)*x+sin(a)*z
            point(p+n*r*(.95+.05*cos(3.*a+i*.14)),n,j/sides,i/(len(points)-1))
    join(start,sides+1,len(points))


def fruit(p,r,fall=.0):
    """King fruit, left after the harvest. Dented crown and a short spur."""
    stalk = np.array([rand(-.33,.33),-1.,rand(-.43,.34)])*r*(.52+fall)
    stem = p+stalk
    limb([(p,r*.094),(stem,r*.083)],4)
    center = stem-up*.697*r
    profile = [(0.,.68),(.37,.81),(.74,.77),(.97,.43),(1.,.07),
               (.93,-.39),(.71,-.683),(.42,-.793),(.0,-.676)]
    phase = rand(.0,6.28)
    start = len(vertices)
    for i,(w,h) in enumerate(profile):
        a,b = profile[max(0,i-1)]
        c,d = profile[min(len(profile)-1,i+1)]
        for j in range(13):
            t = 2.*pi*j/12.
            rib = sin(5*t+phase)*(.013+.037*abs(h))
            axis = np.array([cos(t),.0,sin(t)])
            v = axis*w*(1.+rib)+up*(h+.47*rib)
            n = (b-d)*axis+(c-a)*up
            point(center+r*v,n,4.+j/12.,i/(len(profile)-1))
    join(start,13,len(profile))


def leaf(p,a,size,tilt):
    """A pointed blade on a drooping petiole. Shallow central fold."""
    along = np.array([cos(a),.0,sin(a)])
    lateral = np.array([-sin(a),.0,cos(a)])
    twist = rand(-.86,.86)
    width = rand(.247,.347)
    breadth = width*size
    arch = rand(.14,.3)
    fold = rand(.11,.33)
    start = len(vertices)
    for t,w in ((.0,.013),(.252,.79),(.553,1.),(.803,.601),(1.,.013)):
        span = unit(lateral+up*(twist-.34*t))
        center = p+size*(along*t+up*(tilt*t+arch*sin(pi*t)))
        tangent = along+up*(tilt+pi*arch*cos(pi*t))
        normal = unit(np.cross(span,tangent))
        if normal[1]<.0:
            normal = -normal
        for side in [-1.,.0,1.]:
            d = side*span+normal*(abs(side)*fold)
            n = normal-span*side*fold*1.51
            point(center+breadth*w*d,n,2.5+.5*side,t)
    join(start,3,5)


def shoot(start,tip,count,apples=False,scale=1.):
    """Alternate leaves around the woody spine of a fruiting spur."""
    delta = tip-start
    a = rand(.0,6.28)
    arc = np.array([rand(-.047,.047),rand(-.032,.117),rand(-.064,.064)])*scale
    def position(t):
        return start+delta*t+arc*sin(pi*t)
    limb([(position(t),(.013-.009*t)*scale) for t in [.0,.47,1.]],4)
    if apples:
        fruit(position(rand(.27,.78)),rand(.067,.097)*scale,rand(.03,.57))
    for i in range(count):
        t = (i+rand(.52,.99))/count
        a += rand(2.11,2.63)
        length = rand(.155,.267)*scale
        leaf(position(t),a,length,rand(-.53,.37)+.37*t)


def leader(knots,leaves=2,density=3,scale=1.):
    """Hand-pruned framework with recurring outward fruiting spurs."""
    points = [(np.array(p[:3],float),p[3]) for p in knots]
    limb(points,8 if points[0][1]>.054 else 5)
    phase = rand(.0,6.28)
    for i in range(leaves,len(points)):
        (a,_),(b,_) = points[i-1],points[i]
        for j in range(density):
            phase += rand(2.18,2.78)
            t = (j+rand(.14,.84))/density
            base = a+(b-a)*t
            length = rand(.183,.495)*scale
            bearing = np.array([cos(phase),rand(-.41,1.16),sin(phase)])
            tip = base+bearing*length
            shoot(base,tip,rng.randint(5,11),rng.random()<.093,scale)
            if length>.358:
                stem = base+(tip-base)*.53
                twig = np.array([sin(phase),rand(.16,.85),-cos(phase)])
                shoot(stem,stem+twig*.31*scale,rng.randint(5,9),False,scale)
    # Recognizable terminal leader above each crown.
    start,tip = points[-2][0],points[-1][0]
    shoot(start,tip,10,False,scale)


def tree(root,seed,shape):
    """Knee-high forks with a few remaining winter apples on spurs."""
    rng.seed(seed)
    x,z = root
    for i,branch in enumerate(shape):
        knots = [(x+dx,y,z+dz,r) for dx,y,dz,r in branch]
        leader(knots,5 if i==0 else 2,density=3 if i<4 else 2)


tree((-8.39,-11.51),13913,[
 [(0,-.72,0,.156),(.06,.58,.025,.142),(-.043,1.12,.067,.108),(.063,1.65,.18,.089),
  (.012,2.25,.17,.067),(-.138,2.84,.125,.047),(.027,3.41,-.04,.033),
  (.194,3.96,-.071,.019),(.268,4.629,-.033,.008)],
 [(.06,1.65,.18,.074),(.41,2.09,.13,.057),(.83,2.41,.04,.043),
  (.97,2.84,-.13,.035),(1.18,3.38,-.19,.021),(1.47,3.89,-.084,.009)],
 [(-.018,1.13,.08,.077),(-.53,1.75,.27,.065),(-.72,2.56,.364,.042),
  (-.99,3.01,.27,.034),(-1.21,3.62,.09,.012)],
 [(.06,1.65,.18,.064),(.34,1.95,-.32,.049),(.29,2.32,-.81,.036),
  (.61,2.67,-1.19,.023),(.68,3.29,-1.44,.012)],
 [(.01,2.25,.17,.038),(.35,2.6,.41,.031),(.74,2.87,.47,.021),(1.16,3.06,.57,.009)],
 [(.41,2.09,.13,.041),(.96,1.96,.17,.032),(1.33,2.14,.41,.024),(1.68,2.27,.63,.013)],
 [(-.139,2.84,.127,.036),(-.41,3.18,-.18,.024),(-.51,3.61,-.37,.014),(-.79,3.87,-.28,.008)],
 [(-.043,1.12,.066,.044),(.32,1.44,-.11,.028),(.57,1.76,-.16,.017),(1.01,1.75,-.34,.011)]
])
tree((-6.79,-13.12),53171,[
 [(0,-.68,.03,.133),(-.085,.38,.07,.111),(-.017,1.03,.13,.091),
  (.19,1.76,.23,.077),(.09,2.43,.17,.056),(.32,3.01,.09,.042),
  (.24,3.68,-.03,.026),(.33,4.21,.08,.018),(.46,4.93,.02,.006)],
 [(.09,2.43,.17,.051),(-.32,2.86,.26,.042),(-.49,3.25,.22,.033),
  (-.63,3.54,.18,.022),(-.87,4.09,.041,.008)],
 [(.32,3.01,.09,.033),(.69,3.33,.27,.026),(.93,3.79,.39,.019),(1.12,4.26,.27,.008)],
 [(.18,1.76,.23,.059),(.64,2.18,.18,.042),(1.07,2.56,.034,.028),(1.39,3.19,-.13,.011)],
 [(-.01,1.03,.13,.057),(-.36,1.67,.16,.037),(-.81,2.06,.34,.023),(-1.24,2.18,.39,.011)],
 [(.09,2.43,.17,.041),(-.03,2.69,-.37,.031),(-.14,3.05,-.86,.022),(-.26,3.39,-1.03,.013)],
 [(.09,2.43,.17,.039),(-.03,2.61,.38,.027),(.11,2.81,.84,.019),(.3,3.17,1.14,.011)]
])

# Pendulous fruiting wood at the wrists of the two trees. These spurs
# carry last year's unpicked fruit under the taller stem leaves.
rng.seed(101914)
for start,tip in [
    ((-8.44,1.13,-11.46),(-8.92,1.856,-10.916)),
    ((-8.33,1.65,-11.33),(-7.74,1.65,-11.134)),
    ((-8.33,1.65,-11.33),(-8.16,2.653,-10.695)),
    ((-8.38,2.25,-11.34),(-7.44,2.459,-10.991)),
    ((-8.38,2.25,-11.34),(-8.88,2.68,-11.122)),
    ((-8.43,1.13,-11.44),(-7.75,1.717,-12.116)),
    ((-8.38,2.25,-11.34),(-7.318,2.91,-12.152)),
    ((-8.53,2.84,-11.385),(-7.62,3.38,-11.079)),
    ((-6.77,1.03,-12.99),(-6.32,1.851,-12.101)),
    ((-6.60,1.76,-12.89),(-7.61,2.31,-12.004)),
    ((-6.70,2.43,-12.95),(-6.96,2.67,-12.181)),
    ((-6.47,3.01,-13.03),(-6.156,3.18,-12.30)),
]:
    a,b = np.array(start),np.array(tip)
    c = a*.4+b*.6+np.array([rand(-.09,.09),.138,.0])
    limb([(a,.029),(c,.021),(b,.011)])
    fruit(b,rand(.075,.113))
    for j in range(4):
        anchor = c+(b-c)*(.235*j)
        end = anchor+np.array([rand(-.29,.34),rand(-.2,.31),rand(-.11,.37)])
        shoot(anchor,end,rng.randint(6,11),rng.random()<.09)

# Storm-bent laterals and water shoots fill the gap between the crowns.
# Keep the tips inside the western light and clear of the tower sightline.
rng.seed(728612)
for start,end,ripe in [
    ((-8.32,1.65,-11.33),(-8.84,2.32,-11.66),True),
    ((-8.38,2.25,-11.34),(-7.91,2.11,-11.00),False),
    ((-8.53,2.84,-11.39),(-7.98,3.04,-11.09),True),
    ((-6.60,1.76,-12.89),(-7.49,1.92,-12.98),True),
    ((-6.70,2.43,-12.95),(-7.62,2.99,-12.83),False),
    ((-6.70,2.43,-12.95),(-6.06,2.37,-12.56),False),
    ((-6.47,3.01,-13.03),(-6.74,3.6,-12.78),False),
]:
    a,b = np.array(start),np.array(end)
    crotch = a*.48+b*.52+np.array([.061,.117,-.159])
    limb([(a,.026),(crotch,.018),(b,.008)])
    if ripe:
        fruit(crotch,rand(.071,.092))
    for i in range(5):
        u = .21*i
        base = crotch+(b-crotch)*u
        tip = base+np.array([rand(-.31,.28),rand(-.21,.48),rand(-.17,.39)])
        shoot(base,tip,rng.randint(6,10),False,1.14)

# glTF 2.0, indexed positions, normals and atlas coordinates.
blob = bytearray()
views, accessors = [], []
for data,dim,kind in [(vertices,3,"VEC3"),(normals,3,"VEC3"),(uv,2,"VEC2"),(indices,1,"SCALAR")]:
    a = np.asarray(data,dtype="<u2" if dim==1 else "<f4")
    if dim==1:
        assert len(vertices)<65536
    views.append(dict(buffer=0,byteOffset=len(blob),byteLength=a.nbytes,target=34963 if dim==1 else 34962))
    attr = dict(bufferView=len(views)-1,componentType=5123 if dim==1 else 5126,count=len(a),type=kind)
    if len(views)==1:
        attr.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
    accessors.append(attr)
    blob.extend(a.tobytes())
    blob.extend(b'\0'*(-len(blob)%4))

scene = dict(asset=dict(version="2.0",generator="Bellwether Orchard"),scene=0,scenes=[dict(nodes=[0])],
             nodes=[dict(name="AppleRow",mesh=0)],
             meshes=[dict(name="WinterApples",primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2),indices=3)])],
             buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=accessors)
meta = json.dumps(scene,separators=(',',':')).encode()
meta += b' '*(-len(meta)%4)
document = pack("<4sIIII",b"glTF",2,28+len(meta)+len(blob),len(meta),0x4E4F534A)
out.write_bytes(document+meta+pack("<II",len(blob),0x004E4942)+blob)
print(out.name,len(vertices),"vertices",len(indices)//3,"triangles")
