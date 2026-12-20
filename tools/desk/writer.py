"""Bellwether pencil grip study. Every point is original, authored in mm.

The local origin is the point of the county red wax pencil. A sculpted
tripod grip touches it with the thumb, index finger and curled middle pad.
Use the same field extraction and Blender visibility bake as the phone hand.
"""
import os
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.interpolate import CubicSpline, PchipInterpolator
import grip as g
from model import unit, node, objects, joins, write, OUT
from PIL import Image, ImageDraw

PENCIL = unit(np.array([.668, .716, .201]))
PENCIL_LENGTH = 134.
WRIST = np.array([143., 30., 46.])
MCP = np.array([100., 43., -11.])
U = unit(WRIST - MCP)
V = unit(np.array([-30., 48., 21.]))
V = unit(V - U * (V @ U))
W = unit(np.cross(V, U))
THUMB = np.array([
    (125., 28., 46., 16.5), (107., 30., 40., 17.),
    (91., 27., 35., 15.7), (76., 28., 34., 12.2),
    (64., 32., 31., 10.7), (54., 36., 27., 11.1),
    (44., 38., 23., 9.8), (34., 36., 20., 9.3)])
DIGITS = [np.array(p) for p in [
    [(109., 56., 16., 14.), (96., 62., 2., 12.8), (83., 69., -5., 11.8),
     (63., 71., -6., 10.3), (48., 67., -2., 10.1), (38., 59., .4, 8.8),
     (31., 51., 2., 8.7), (25., 42., 4., 7.8), (22., 35., 5., 7.4)],
    [(114., 53., 8., 14.), (105., 55., -7., 12.6), (95., 54., -17., 11.),
     (77., 47., -21., 10.), (58., 39., -20., 9.8), (46., 36., -13., 8.2),
     (37., 27., -3., 8.2), (33., 20., 5., 7.7), (31., 13., 16., 7.2)],
    [(119., 46., 1., 13.), (114., 44., -15., 11.), (107., 38., -26., 10.6),
     (88., 31., -31., 9.8), (70., 24., -32., 9.4), (54., 16., -22., 8.1),
     (46., 11., -9., 8.), (44., 10., 8., 7.8), (46., 10., 24., 7.)],
    [(129., 32., 3., 12.), (121., 27., -13., 11.2), (113., 22., -23., 9.4),
     (97., 17., -30., 8.3), (81., 11., -29., 7.9), (67., 9., -17., 7.1),
     (61., 8.6, -4., 7.3), (60., 8., 13., 6.6), (61., 8.2, 29., 6.2)]
]]
NAILS = [
    (THUMB, (-.41, .63, 1.), 13.5, 14.4),
    (DIGITS[0], (-1., .49, .03), 10.9, 12.1),
    (DIGITS[1], (-.61, -1., .1), 9.84, 11.4),
    (DIGITS[2], (-.18, -1., .04), 9.9, 11.2),
    (DIGITS[3], (-.29, -1., .14), 9.3, 10.7)]
rng = np.random.default_rng(781972)

def form(step=1.27):
    g.STEP = step
    g.LOW, high = np.array([8., -7., -52.]), np.array([203., 88., 103.])
    g.SIZE = np.ceil((high - g.LOW) / step).astype(int)
    g.FIELD = np.full(tuple(g.SIZE), 64., 'f')
    g.AXES = [np.arange(s, dtype='f')*step+lo for s,lo in zip(g.SIZE,g.LOW)]
    coords = [a.reshape([-1 if i == j else 1 for j in range(3)]) for i,a in enumerate(g.AXES)]
    def axis(v, center = MCP):
        return sum((x-c)*r for x,c,r in zip(coords,center,v))
    u,v,w = [axis(a) for a in [U,V,W]]
    # Cross sections from knuckle roots to the soft edges under the cuff.
    cross = np.array([
        (-21,  1, -3,  .5, .3), (-13,  1, -2, 22., 7.),
        (-5,   2, -1, 33., 11.), (4,   1,  0, 37., 13.4),
        (21,   0, .1, 38., 16.1), (39, -1,  .2, 35., 18.2),
        (56,  -1, .1, 31., 18.8), (70,  0,  0, 28., 18.6),
        (88,   0,  0, 27.2, 18.4), (96,  0,  0, 26., 17.),
        (101,  0,  0, 16., 10.), (104,  0,  0, .4, .3)])
    q = np.linspace(cross[0,0],cross[-1,0],500)
    values = PchipInterpolator(cross[:,0],cross[:,1:])(q)
    cv,cw,rv,rw = [np.interp(u,q,series).astype('f') for series in values.T]
    shape = ((np.abs((v-cv)/rv)**2.43+np.abs((w-cw)/rw)**2.14)**.45-1.)*rw
    g.FIELD[:] = np.maximum(shape, np.maximum(-21-u,u-104))
    del u,v,w,cv,cw,rv,rw,shape
    def curve(path, start):
        points = CubicSpline(np.arange(len(path)),path,axis=0)
        g.segment(points(np.linspace(0,start,2*start+1)),4.85)
        g.segment(points(np.linspace(start,len(path)-1,23)),2.6)
    for digit in DIGITS:
        curve(digit, 2)
    curve(THUMB,3)
    # First dorsal interosseous and the pad beneath the thumb opposes the barrel.
    g.segment([(114.,48.,26.,16.),(102.,48.,20.,15.),(91.,49.,13.,11.6),
               (82.,50.,7.,9.4),(79.,58.,.8,8.6)],5.1)
    g.segment([(119.,25.,19.,17.),(106.,27.,23.,17.),(86.,31.,23.,15.),
               (73.,35.,18.,11.),(65.,39.,13.,9.8)],5.3)
    g.segment([(133.,18.,20.,13.),(116.,17.,8.,14.),
               (107.,16.,-5.,13.5),(106.,21.,-18.,10.1)],4.9)
    g.FIELD[:] = gaussian_filter(g.FIELD,.64)
    # Flatten the skin where it touches the barrel and the writing surface.
    along = axis(PENCIL,np.zeros(3))
    r = np.sqrt(np.maximum(0.,sum(x*x for x in coords)-along*along))
    g.FIELD[:] = -g.blend(-g.FIELD,r-4.08,1.45)
    g.FIELD[:] = -g.blend(-g.FIELD,coords[1]-1.15,.95)

def detail(points, normals):
    tone = np.tile([.673,.491,.394],(len(points),1))
    relief = np.zeros(len(points))
    x,y,z = points.T
    u,v,w = [(points-MCP)@axis for axis in [U,V,W]]
    dorsal = np.clip(normals@W,0.,1.)
    def add(weight,delta,tall=0.):
        tone[:] += weight[:,None]*delta
        relief[:] += tall*weight
    add(dorsal,[.056,.039,.027])
    add(np.clip((u-56.)/27.,0.,1.),[-.095,-.077,-.064])
    # Creases follow the phalanges. Fine wrinkles gather on the joint,
    # trailing into the warm light along the sides of each finger.
    for i,path in enumerate([*DIGITS,THUMB]):
        for j in [2,4,6] if i<4 else [3,5]:
            center = path[j,:3]
            axis = unit(path[j+1,:3]-path[j-1,:3])
            side = unit(np.cross(axis,path[j+1,:3]-center))
            if i==4:
                side = unit(np.cross(axis,[0.,0.,1.]))
            q = (points-center)
            t = q@axis
            b = q@side
            weight = np.exp(-np.sum(q*q,axis=1)/(path[j,3]*1.21)**2)
            add(weight,[.073,-.013,-.041],.86)
            for k,offset in enumerate([-.66,1.7,4.12,-3.68]):
                wave = t-offset+.037*b*b-.33*np.sin(.64*b+k)-.26*np.sin(1.24*b-2*k)
                line = np.exp(-(wave/(.68+.16*(j==2)))**2-(b/7.21)**4)
                fine = line*weight*(1.-k*.14)
                add(fine,[-.134,-.121,-.093],-.56)
        pad = np.exp(-np.sum((points-path[-1,:3])**2,axis=1)/179.)
        add(pad,[.047,-.012,-.022])
    # Extensor tendons running under the skin, with faint returning veins.
    for r in [29.,9.7,-9.,-27.]:
        d = v-r*(1.-.0045*u)-.74*np.sin(u*.14+r*.45)
        tendon = np.exp(-(d/4.3)**2-((u-29.)/42.)**4)*dorsal
        add(tendon,[.052,.042,.029],.71)
    for line in [
        [(5.,14.),(17.,14.),(28.,10.),(46.,9.),(65.,4.),(81.,6.)],
        [(17.,-1.),(28.,-3.),(36.,2.),(46.,9.)],
        [(11.,-24.),(22.,-19.),(36.,-19.),(54.,-15.),(66.,-17.),(81.,-13.)],
        [(19.,-4.),(27.,-5.),(36.,-5.),(48.,-14.)]]:
        dist = g.path_distance(np.column_stack([u,v]), line)
        add(dorsal*np.exp(-(dist/2.12)**2),[-.117,-.033,.004],.61)
    # Deeper folds along the flexed thumb, merging at the joint.
    for k,offset in enumerate([-3.5,-1.,1.3,3.1]):
        t = x-53.+.027*(y-35.)**2+.24*(y-35.)+offset+.23*np.cos(z*.69+k)
        seam = np.exp(-(t/.68)**2-((y-35.)/9.)**4)*np.clip(normals[:,2]+.43*normals[:,1],.0,1.)
        add(seam,[-.133,-.122,-.104],-.66)
    for j,(cx,cy,d) in enumerate([(48.,67.,.41),(33.,54.,1.52),(85.,67.,-.03)]):
        for k,offset in enumerate([-3.2,-.9,1.7]):
            a = (x-cx)+d*(y-cy)+offset+.44*np.sin(z*.57+k)
            seam = np.exp(-(a/.96)**2-((z+.4)/11.)**4-((y-cy)/12.)**4)
            seam *= np.clip(.79*normals[:,1]+.62*normals[:,2],.0,1.)
            add(seam,[-.095,-.078,-.058],-.44)
    # The short, shifting diagonal folds across the thumb saddle.
    for i,r in enumerate([-6.,-2.,1.,4.]):
        depth = np.exp(-((x-94.)/24.)**4)*np.clip(normals[:,2],.0,1.)
        seam = y-26.+.06*(x-84.)-.016*(x-84.)**2 + .54*np.sin(.61*x+i) - r
        add(depth*np.exp(-(seam/1.31)**2),[-.107,-.094,-.071],-.48)
    for i in range(46):
        center = points[rng.integers(len(points))]
        d = np.sum((points-center)**2,axis=1)
        add(np.exp(-d/rng.uniform(.23,1.16)),[-.089,-.112,-.098])
    radius = np.linalg.norm(points - (points @ PENCIL)[:,None]*PENCIL,axis=1)
    dark = np.clip((10.-radius)/6.,0.,1.)+np.clip((9.-y)/8.,0.,1.)*.63
    add(dark,[-.221,-.156,-.125])
    return points+normals*relief[:,None], tone

def skin(draft):
    form()
    v,n,f = g.polygonize()
    vertices, color = detail(v,n)
    # In the narrow web between index and thumb, correct any thin slivers
    # displaced through the opposite surface by the knuckle relief.
    for _ in range(12):
        faces = np.cross(vertices[f[:,1]]-vertices[f[:,0]],vertices[f[:,2]]-vertices[f[:,0]])
        facing = np.einsum("ij,ij->i",faces,n[f].mean(axis=1))
        if facing.min() > 0.:
            break
        for i in np.unique(f[facing<=.0]):
            linked = f[np.any(f==i,axis=1)]
            neighbours = np.unique(linked)
            vertices[i] += (vertices[neighbours].mean(axis=0)-vertices[i])*.38
    faces = np.cross(vertices[f[:,1]]-vertices[f[:,0]],vertices[f[:,2]]-vertices[f[:,0]])
    refined = np.zeros_like(n)
    for i in range(3):
        np.add.at(refined,f[:,i],faces)
    n = unit(.45*n+.55*unit(refined))
    if not draft:
        shade = g.occlusion(vertices*.00155,n,f)
        color *= 1.-shade[:,None]*[.36,.45,.46]
    with node('Grip'):
        g.mesh("Grip","Palm",vertices,n,f,color)
        for args in NAILS:
            g.nail(*args)
            plate = objects["Grip"]["Nail"]
            pos,norm,tone,uv,tri = plate[-1]
            # A bright free edge sits just above the displaced pad. Keep
            # the underside tucked under the new edge at every angle.
            lip = .00053*(uv[:,1]>=0.)
            plate[-1] = (pos+norm*lip[:,None],norm,np.clip(tone*[1.09,1.17,1.23],.0,.99),uv,tri)

def wax():
    # Short hexagonal lacquered pencil with eased flats and a hand-cut point.
    left = unit(np.cross(PENCIL, [0,0,1]))
    up = np.cross(left,PENCIL)
    sections = [
        (.00,.055,'c1292b'),(.24,.56,'ac1518'),(2.95,1.42,'b31716'),
        (3.66,1.61,'7d1817'),(3.84,1.69,'9d6241'),(7.68,2.67,'d39358'),
        (12.8,4.1,'e8b17c'),(12.9,4.12,'832f23'),(13.,4.26,'b5251f'),
        (28.,4.24,'922116'),(34.,4.23,'7b150e'),(41.,4.24,'741012'),
        (49.,4.32,'b62329'),(115.5,4.27,'aa1f23'),(122.,4.26,'a32221'),
        (122.4,4.26,'d09c59'),(123.,4.26,'d19651'),(123.3,4.26,'97201b'),
        (124.,4.27,'982724'),(124.2,4.27,'d59a51'),(124.7,4.26,'d19a5c'),
        (125.,4.26,'98191b'),(133.,4.25,'a11e24'),(133.78,4.09,'b04532'),
        (134.,3.83,'b86242'),(134.,3.24,'963e2e'),(134.,.001,'962420')]
    angle = np.array([s*np.pi/3.+a for s in range(6) for a in [-.115,-.034,.034,.115]])
    n = len(angle)
    verts,uv,tint = [],[],[]
    for i,(l,r,h) in enumerate(sections):
        bead = np.array([int(h[k:k+2],16) for k in range(0,6,2)])/255.
        for j,a in enumerate(angle):
            ridge = l + ((.29*np.cos(6*a)+.52*np.sin(3*a+.25)+.87*np.sin(a-.4)) if i in range(6,9) else 0.)
            off = (j%4 in [1,2])
            width = r*(1. if off or i<6 else .97)
            p = ridge*PENCIL + (np.cos(a)*left+np.sin(a)*up)*width
            verts.append(p)
            tone = bead*(.92 if off and 8<=i<24 else 1.)
            tint.append(tone)
            uv.append([l/134.,j/n])
    grid = np.array(verts).reshape(-1,n,3)
    normal = unit(np.cross(np.gradient(grid,axis=0),np.roll(grid,-1,axis=1)-np.roll(grid,1,axis=1)))
    with node("Pencil"):
        g.mesh("Pencil","Wax",np.array(verts),normal.reshape(-1,3),joins(len(grid),n),np.array(tint),np.array(uv))

def stitches():
    # A raised hem and unraveled cotton loops catch the task light. Each
    # follows the original cuff vertices, including the local corrugation.
    for key,sides,row,loops,radius in [('Cuff',96,4,69,.26),('Wool',56,3,84,.33)]:
        v,n,tint,uv,tri = objects['Sleeve'][key][0]
        pos = v.reshape(-1,sides+1,3)[row]*1000.
        normals = n.reshape(-1,sides+1,3)[row]
        angle = np.arange(loops)*sides/loops
        def at(q):
            a = int(q%sides)
            d = q%1
            return pos[a]*(1.-d)+pos[a+1]*d,unit(normals[a]*(1.-d)+normals[a+1]*d)
        for i,a in enumerate(angle):
            p0,n0 = at(a-.21)
            p1,n1 = at(a+sides/loops+.19)
            axis = unit(p1-p0)
            normal = unit(n0+n1)
            other = unit(np.cross(axis,normal))
            tall = rng.uniform(.27,.96)
            loose = rng.random()<.071
            bow = rng.uniform(.74,2.9) if loose else .31
            u = np.linspace(0.,1.,7)[:,None]
            center = p0+(p1-p0)*u + normal*(np.sin(np.pi*u)*tall-.32)+other*bow*np.sin(2.*np.pi*u+.33)
            arc = np.arange(4)*np.pi/2.
            radial = normal*np.cos(arc[:,None])+other*np.sin(arc[:,None])
            vertices = center[:,None,:]+radial*radius
            color = rng.uniform(.73,1.28)*np.array([.34,.31,.245])
            # CW around the fibre axis, matching joins' axial winding.
            g.mesh('Sleeve',key,vertices.reshape(-1,3),np.tile(radial,(7,1)),joins(7,4)[:,::-1],
                   np.broadcast_to(color,(28,3)),vertices.reshape(-1,3)[:,:2]*.023)

def dermis():
    # Packed, tileable skin detail at a real scale of 48 mm. Red is dry
    # flexion grain, green sparse fine hairs, blue graphite abrasions.
    seed = np.random.default_rng(61454)
    size = 768
    channels = [Image.new('L',(size,size)) for _ in range(3)]
    pens = [ImageDraw.Draw(c) for c in channels]
    def trace(c,x,y,length,angle,bend,alpha,width):
        t = np.linspace(0.,1.,9)
        dx = length*(t*np.cos(angle)-bend*np.sin(np.pi*t)*np.sin(angle))
        dy = length*(t*np.sin(angle)+bend*np.sin(np.pi*t)*np.cos(angle))
        for sx in (0,-size if x>size/2 else size):
            for sy in (0,-size if y>size/2 else size):
                points = list(zip(x+dx+sx,y+dy+sy))
                pens[c].line(points,fill=int(alpha),width=width)
    for i in range(3600):
        x,y=seed.uniform(0,size,2)
        a = seed.normal(.48 if i%3 else -1.01,.19)+.52*np.sin(x*.014)
        trace(0,x,y,seed.uniform(2.,37.),a,seed.uniform(-.19,.19),seed.uniform(21.,204.),1+(i%8==0))
    for i in range(166):
        x,y=seed.uniform(0,size,2)
        a=seed.normal(.62,.31)+.22*np.cos(y*.023)
        trace(1,x,y,seed.uniform(8.,49.),a,seed.uniform(-.12,.12),seed.uniform(115.,255.),1+(i%7==0))
    for i in range(158):
        x,y=seed.uniform(0,size,2)
        a = seed.normal(.8,.056)
        trace(2,x,y,seed.uniform(14.,80.),a,seed.uniform(-.024,.024),seed.uniform(83.,255.),1+(i%3==0))
    packed=np.stack([gaussian_filter(np.array(c,'f'),r,mode='wrap') for c,r in zip(channels,[.61,.45,.57])],axis=-1)
    Image.fromarray(np.clip(packed,.0,255.).astype('uint8')).save(OUT/'pencil/dermis.png')

def build(draft=False):
    del objects['Stationery']
    skin(draft)
    g.sleeve()
    stitches()
    wax()
    dermis()
    write(OUT/'pencil/writing.glb')

if __name__ == "__main__":
    build(bool(os.environ.get("QUICK_HAND")))
