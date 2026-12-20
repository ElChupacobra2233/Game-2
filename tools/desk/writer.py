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
import tailor
from closed_skin import repair
from model import unit, node, objects, joins, write, OUT
from PIL import Image, ImageDraw

PENCIL = unit(np.array([.727, .647, .227]))
PENCIL_LENGTH = 134.
WRIST = np.array([143., 30., 46.])
MCP = np.array([100., 43., -11.])
U = unit(WRIST - MCP)
V = unit(np.array([-30., 48., 21.]))
V = unit(V - U * (V @ U))
W = unit(np.cross(V, U))
THUMB = np.array([
    (126., 26., 46., 18.5), (111., 24., 51., 20.1),
    (94., 28., 52., 18.59), (77., 32., 46., 14.81),
    (62., 35.6, 40., 12.95), (48.65, 37.51, 34., 11.72),
    (42., 36., 28., 11.28), (34.34, 31.21, 20., 9.84)])
DIGITS = [np.array(p) for p in [
    [(110., 56., 16., 15.2), (95., 65., 11., 14.25), (80., 71.83, 8.2, 12.45),
     (64., 71.72, -.4, 11.67), (47., 68.85, -5., 11.89), (40., 58.11, -2., 9.37),
     (34.51, 48., 2., 9.35), (27., 38., 4., 8.1), (22.3, 29., 5., 7.2)],
    [(114., 53., 8., 14.), (105., 55., -7., 12.6), (95., 54., -17., 11.),
     (77., 47., -21., 10.), (57., 40.5, -19.3, 9.55), (45., 36., -13., 8.2),
     (35., 26., -3., 8.12), (31., 18., 7., 7.57), (28.6, 12., 18., 6.3)],
    [(119., 46., 1., 13.), (114., 44., -15., 11.), (107., 38., -26., 10.6),
     (85., 31., -31., 9.7), (67., 22., -33., 8.95), (51., 14.6, -22., 7.6),
     (45., 11., -8., 7.46), (43., 10., 10., 7.21), (40.85, 9.2, 27.45, 5.94)],
    [(129., 32., 3., 12.), (121., 27., -13., 11.2), (113., 22., -23., 9.4),
     (94., 17., -30., 8.3), (76., 11., -29., 7.9), (63., 9., -17., 7.1),
     (58., 8.6, -4., 6.89), (56.5, 8.4, 15., 6.46), (52.72, 8.2, 34.95, 5.5)]
]]
NAILS = [
    (THUMB, (-.866, .337, .756), 13.1, 12.23),
    (DIGITS[0], (-.91, .54, -.68), 10.3, 11.6),
    (DIGITS[1], (-.61, -1., .1), 9.84, 11.4),
    (DIGITS[2], (-.18, -1., .04), 9.9, 11.2),
    (DIGITS[3], (-.29, -1., .14), 9.3, 10.7)]
rng = np.random.default_rng(781972)

def form(step=.97):
    g.STEP = step
    g.LOW, high = np.array([8., -7., -52.]), np.array([203., 96., 103.])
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
        g.segment(points(np.linspace(start,len(path)-1,23)),1.34)
    for digit in DIGITS:
        curve(digit, 2)
    curve(THUMB,3)
    # Narrow bridge under the thenar eminence, leaving the thumb free
    # from the curled digits and a triangular web at its root.
    g.segment([(130.,26.,44.,14.),(112.,27.,45.,20.),
               (95.,26.,41.,17.),(80.,29.,39.,13.)],4.6)
    g.segment([(112.,45.,33.,12.),(102.,46.,25.,13.),
               (98.,42.,18.,11.),(88.,37.,22.,11.)],4.7)
    # Broad metacarpal heads and narrower condyles at the two joints.
    g.segment([(87.,68.,10.,9.),(78.,72.,8.46,10.34)],2.3)
    g.segment([(50.,71.,-.8,7.92),(47.,71.,-6.,9.45)],1.96)
    g.segment([(54.,38.,39.,9.),(48.,40.,36.,9.2)],1.75)
    # First dorsal interosseous and the pad beneath the thumb opposes the barrel.
    g.segment([(114.,48.,26.,16.),(102.,48.,20.,15.),(92.,54.,14.,11.6),
               (83.,52.,12.,8.8),(79.,61.,5.8,8.6)],5.1)
    g.segment([(119.,25.,19.,17.),(106.,27.,23.,17.),(86.,31.,23.,15.),
               (79.,34.,16.,9.),(73.,35.,12.,8.8)],5.3)
    g.segment([(133.,18.,20.,13.),(116.,17.,8.,14.),
               (107.,16.,-5.,13.5),(106.,21.,-18.,10.1)],4.9)
    # Broad, taut web below the writing implement. Keep the upper
    # arch recessed so a sliver of air remains behind the lacquer.
    g.segment([(125.,37.,42.,18.9),(109.,44.,37.,18.2),(101.,54.,31.,16.9),
               (97.,58.,24.,13.8),(92.,62.,17.,12.6),(84.,64.,11.,10.4)],5.6)
    g.segment([(96.,32.,34.,18.2),(88.,34.,31.,16.7),(80.,36.,26.,14.62),
               (76.,39.,21.,11.9),(72.,42.,15.,8.6)],6.7)
    g.segment([(140.,28.,46.,19.),(122.,21.,40.,19.),(104.,19.,34.,16.7),
               (90.,23.,33.,14.2),(80.,27.,30.,12.9)],6.5)
    g.FIELD[:] = gaussian_filter(g.FIELD,.78)
    # Flatten the skin where it touches the barrel and the writing surface.
    along = axis(PENCIL,np.zeros(3))
    r = np.sqrt(np.maximum(0.,sum(x*x for x in coords)-along*along))
    # Ease the saddle out towards the blunt end. Beyond the first
    # knuckle a lifted ridge should never catch the lacquer.
    exit_t=np.clip((along-109.)/23.,0.,1.)
    channel=4.08+6.3*exit_t*exit_t*(3.-2.*exit_t)
    g.FIELD[:] = -g.blend(-g.FIELD,r-channel,2.12)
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
                add(fine,[-.177,-.138,-.108],-.61)
        pad = np.exp(-np.sum((points-path[-1,:3])**2,axis=1)/179.)
        add(pad,[.047,-.012,-.022])
    # Extensor tendons running under the skin, with faint returning veins.
    for r in [29.,9.7,-9.,-27.]:
        d = v-r*(1.-.0045*u)-.74*np.sin(u*.14+r*.45)
        tendon = np.exp(-(d/4.3)**2-((u-29.)/42.)**4)*dorsal
        add(tendon,[.059,.044,.036],1.04)
    for line in [
        [(5.,14.),(17.,14.),(28.,10.),(46.,9.),(65.,4.),(81.,6.)],
        [(17.,-1.),(28.,-3.),(36.,2.),(46.,9.)],
        [(11.,-24.),(22.,-19.),(36.,-19.),(54.,-15.),(66.,-17.),(81.,-13.)],
        [(19.,-4.),(27.,-5.),(36.,-5.),(48.,-14.)]]:
        dist = g.path_distance(np.column_stack([u,v]), line)
        add(dorsal*np.exp(-(dist/2.12)**2),[-.117,-.033,.004],.61)
    # Deeper folds along the flexed thumb, merging at the joint.
    for k,offset in enumerate([-3.5,-1.,1.3,3.1]):
        t = x-47.+.031*(y-40.)**2+.41*(y-40.)+offset+.23*np.cos(z*.69+k)
        seam = np.exp(-(t/.68)**2-((y-40.)/10.)**4)*np.clip(normals[:,2]+.43*normals[:,1],.0,1.)
        add(seam,[-.089,-.068,-.045],-.39)
    for j,(cx,cy,d) in enumerate([(46.,72.,.41),(33.,54.,1.52),(85.,67.,-.03)]):
        for k,offset in enumerate([-3.2,-.9,1.7]):
            a = (x-cx)+d*(y-cy)+offset+.44*np.sin(z*.57+k)
            seam = np.exp(-(a/.96)**2-((z+2.)/12.)**4-((y-cy)/12.)**4)
            seam *= np.clip(.79*normals[:,1]+.62*normals[:,2],.0,1.)
            add(seam,[-.142,-.106,-.081],-.52)
    # The short, shifting diagonal folds across the thumb saddle.
    for i,r in enumerate([-6.,-2.,1.,4.]):
        depth = np.exp(-((x-94.)/24.)**4)*np.clip(normals[:,2],.0,1.)
        seam = y-26.+.06*(x-84.)-.016*(x-84.)**2 + .54*np.sin(.61*x+i) - r
        add(depth*np.exp(-(seam/1.31)**2),[-.107,-.094,-.071],-.58)
    for i in range(46):
        center = points[rng.integers(len(points))]
        d = np.sum((points-center)**2,axis=1)
        add(np.exp(-d/rng.uniform(.23,1.16)),[-.089,-.112,-.098])
    radius = np.linalg.norm(points - (points @ PENCIL)[:,None]*PENCIL,axis=1)
    dark = np.clip((10.-radius)/6.,0.,1.)+np.clip((9.-y)/8.,0.,1.)*.54
    add(dark,[-.221,-.156,-.125])
    # A narrow shadow traces the grip, from second pad to index knuckle.
    support = np.exp(-((radius-5.)/5.)**2-((x-74.)/13.)**2)
    add(support,[-.155,-.133,-.102])
    # Form and occlusion beneath the thumb. Each pad turns inward at an
    # individual angle, from the low arch to the end of the distal crease.
    for i, digit in enumerate(DIGITS[1:]):
        point = digit[-1,:3]
        center = digit[-2,:3]
        direction = unit(point-center)
        length = (point-points)@direction
        delta = points-point
        radial = delta + length[:,None]*direction
        width = np.linalg.norm(radial,axis=1)
        distal = np.exp(-((length-6.)/16.)**4-(width/8.35)**6)
        outside = np.clip((normals[:,0]+.12),.0,1.)
        sheltered = .56 + .35*np.clip((y-8.)/12.,.0,1.)+.52*outside
        add(distal*sheltered,[-.124,-.091,-.076])
        for k in [6.2,8.6,10.01]:
            crease = length-k+.42*np.cos(.53*x+i)
            add(distal*np.exp(-(crease/.58)**2),[-.13,-.105,-.076],-.16)
    # Amber task light cannot reach behind the barrel. The curled middle
    # and ring fingers still collect a little of the diffuse paper bounce.
    under = np.clip((.88*x+5.-y)/18.,.0,1.)
    saddle = np.exp(-((x-56.)/25.)**4-((y-36.)/23.)**4)*under
    depth = np.clip((18.-z)/15.,.0,1.)
    add(saddle*depth,[-.25,-.183,-.154])
    concave = np.exp(-((x-64.)/27.)**2-((y-43.)/14.)**2)*np.clip((31.-z)/29.,0.,1.)
    add(concave,[-.144,-.119,-.097])
    knuckle = np.exp(-((x-50.)/13.)**2-((y-68.)/18.)**2-((z-4.)/10.)**4)
    for distance in (-6.1,-3.3,-1.4,.33,4.2):
        curve = (x-51.)+.35*(y-72.)+distance+.039*(z-5.)**2+.23*np.sin(z*1.73)
        add(knuckle*np.exp(-(curve/.73)**2),[-.068,-.056,-.039],-.36)
    # Concave folds at the first bent joint, before the hall-side pad
    # rounds toward the pencil. Keep the dorsal skin stretched.
    inside = np.clip(.95*normals[:,2]-.31*normals[:,1],0.,1.)
    seat = np.exp(-((x-45.1)/8.2)**4-((y-61.)/11.71)**4-((z-6.)/9.4)**2)*inside
    arc=x-45.6 + (y-62.)*.482 + .027*(y-62.)**2 + .255*np.sin(.83*z)
    add(seat*np.exp(-(arc/1.13)**2),[-.246,-.182,-.164],-1.02)
    add(seat*np.exp(-((arc-2.52)/1.54)**2),[.056,.038,.021],.63)
    add(seat*np.exp(-((arc+2.88)/.756)**2),[-.089,-.068,-.047],-.38)
    # Compression over the metacarpophalangeal joint. These appear and
    # disappear in relief as light moves across the physical surface.
    for i,offset in enumerate((-.91,2.64,5.96)):
        q=x-74.+.236*(y-74.)-.053*(y-72.)**2 + .47*np.sin(z*.415+i) + offset
        mask=np.exp(-((y-69.)/13.)**4-((z-20.)/12.)**2)*np.clip(normals[:,2]+.47*normals[:,1],0.,1.)
        add(mask*np.exp(-(q/1.44)**2),[-.111,-.081,-.062],-.83)
        add(mask*np.exp(-((q-1.96)/1.13)**2),[.032,.027,.017],.41)
    # The thumb base has a palpable joint and a partial flexor arc at
    # its lower edge. Follow the pad as it broadens towards the palm.
    joint=np.exp(-((x-72.)/8.)**2-((y-36.)/9.)**2-((z-58.)/8.)**2)
    add(joint,[.075,-.029,-.041],1.15)
    for i,offset in enumerate((-4.23,.0,3.17,6.85)):
        q=x-73.+.75*(y-24.)-.055*(y-23.)**2+.263*np.sin(z*.51+i)+offset
        area=np.exp(-((x-74.)/15.)**4-((y-22.)/8.3)**4-((z-57.)/10.1)**2)*np.clip(normals[:,2]-.2*normals[:,1],0.,1.)
        add(area*np.exp(-(q/1.12)**2),[-.124,-.103,-.078],-.71)
    for j,distance in enumerate((-8.2,-4.2,-2.1,.08,3.,5.3,7.1)):
        # The upper side of the thumb pad folds round a raised extensor.
        arc = x-51. + (y-40.)*.68 + (z-36.)*.42 + distance + .234*np.sin(z*.83+j)
        weight = np.exp(-(arc/.69)**2-((y-43.)/11.)**2-((z-39.)/9.)**2)
        add(weight,[-.078,-.062,-.047],-.34)
    add(np.exp(-((x-82.)/12.)**2-((y-33.)/11.)**2-((z-63.)/11.)**2),[.056,.021,.001],.62)
    # The creases along the bottom of the short flexor are compressed
    # where the thumb bends back against the other fingers.
    for k in range(6):
        d=x-63.-k*3.37 + (y-27.)*.73 - .032*(y-27.)**2 + .3*np.sin(y*.78+k)
        w=np.exp(-(d/.81)**2-((y-24.+k*1.7)/9.6)**4)*np.clip((z-41.)/13.,.0,1.)
        add(w,[-.201,-.158,-.128],-.68)
    # Hollow below the extensor and metacarpal at the second knuckle.
    d = x-68.-.44*(y-55.)+.034*(y-55.)**2
    add(np.exp(-(d/6.)**2-((y-53.)/16.)**4-((z-35.)/23.)**4),[-.077,-.044,-.032],-1.39)
    vertices = points+normals*relief[:,None]
    base = (vertices@PENCIL)[:,None]*PENCIL
    delta = vertices-base
    radius = np.linalg.norm(delta,axis=1)
    return base+unit(delta)*np.maximum(radius,3.91)[:,None],tone

def vellus(points, normals):
    """Soft hair on the back of the hand, curling along the wrist."""
    seed=np.random.default_rng(7229)
    x,y,z=points.T
    light=normals@np.array([.17,.56,.81])
    inside=(x>62.) & (x<150.) & (y>21.) & (z>12.) & (light>.18)
    weights=(np.clip((x-58.)/56.,0.,1.)**1.27)*inside
    weights*=np.clip((141.-x)/22.,0.,1.)*np.clip((y-13.)/13.,0.,1.)
    count=439
    samples=seed.choice(len(x),size=count,p=weights/weights.sum(),replace=False)
    p=points[samples]
    n=normals[samples]
    direction=np.array([1.,-.14,.52])+seed.normal(0.,.385,(count,3))
    across=unit(np.cross(direction,n))
    run=unit(np.cross(n,across))
    bend=seed.normal(.06,.23,(count,1,1))
    length=seed.uniform(2.91,7.55,(count,1,1))
    t=np.linspace(0.,1.,6)[None,:,None]
    height=-.265+np.sin(t*2.01)*seed.uniform(.53,1.31,(count,1,1))
    centers=p[:,None]+length*t*(run[:,None]+bend*across[:,None]*(t-.5))+n[:,None]*height
    tangents=unit(np.gradient(centers,axis=1))
    l=unit(np.cross(tangents,n[:,None]))
    q=unit(np.cross(tangents,l))
    phase=np.arange(3)*2.*np.pi/3.
    shade=seed.uniform(.65,1.92,(count,1,1,1))
    color=np.broadcast_to(shade*np.array([.184,.134,.087]),(count,6,3,3)).reshape(-1,3)
    r=seed.uniform(.084,.144,(count,1,1))*(1.-.91*t*t)
    radial=l[:,:,None]*np.cos(phase[:,None])+q[:,:,None]*np.sin(phase[:,None])
    vertices=centers[:,:,None]+radial*r[:,:,None]
    faces=joins(6,3)[:,::-1]+np.arange(count)[:,None,None]*18
    hair_normal=unit(radial+np.broadcast_to(n[:,None,None]*.45,radial.shape))
    g.mesh('Grip','Vellus',vertices.reshape(-1,3),hair_normal.reshape(-1,3),
           faces.reshape(-1,3),color)

def skin(draft):
    form()
    repair(g.FIELD,g.LOW,g.STEP)
    v,n,f = g.polygonize()
    vertices, color = detail(v,n)
    # In the narrow web between index and thumb, correct any thin slivers
    # displaced through the opposite surface by the knuckle relief.
    # Limit the slope of deep wrinkles on the inside of the grip. A
    # shaded normal can cross a face before the geometry folds over.
    for _ in range(32):
        faces = np.cross(vertices[f[:,1]]-vertices[f[:,0]],vertices[f[:,2]]-vertices[f[:,0]])
        refined = np.zeros_like(n)
        for i in range(3):
            np.add.at(refined,f[:,i],faces)
        refined = unit(.48*n+.52*unit(refined))
        failing = (np.einsum('ij,ij->i',faces,n[f].mean(axis=1))<=1e-6)
        failing |= (np.einsum('ij,ij->i',faces,refined[f].mean(axis=1))<=1e-6)
        if not failing.any():
            n=refined
            break
        for i in np.unique(f[failing]):
            linked = f[np.any(f==i,axis=1)]
            neighbours = np.unique(linked)
            vertices[i] += (vertices[neighbours].mean(axis=0)-vertices[i])*.41
    else:
        raise ValueError("Creases fold through the skin")
    if not draft:
        shade = g.occlusion(vertices*.00155,n,f)
        color *= 1.-shade[:,None]*[.66,.71,.74]
    with node('Grip'):
        g.mesh("Grip","Palm",vertices,n,f,color)
        vellus(vertices,n)
        for args in NAILS:
            g.nail(*args,oval=True)
            plate = objects["Grip"]["Nail"]
            pos,norm,tone,uv,tri = plate[-1]
            # A bright free edge sits just above the displaced pad. Keep
            # the underside tucked under the new edge at every angle.
            side,along = uv.T
            lip = .00032*(along>=0.)+.000085*np.clip((along-.80)/.18,0.,1.)
            # Subtle cuticle and a cool crescent only on the trimmed free tip.
            border = np.clip(.12-along+side**4*.091,.0,.27)*3.1
            tone *= (1.-border[:,None]*[.113,.188,.162])
            plate[-1] = (pos+norm*lip[:,None],norm,np.clip(tone*[.91,.97,1.02],.0,.99),uv,tri)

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
        (125.,4.26,'98191b'),(133.,4.25,'a11e24'),(133.78,4.03,'b75237'),
        (134.,3.83,'d0996b'),(134.,3.24,'c06646'),(134.,.001,'a64335')]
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
    tailor.sleeve()
    wax()
    dermis()
    write(OUT/'pencil/writing.glb')

if __name__ == "__main__":
    build(bool(os.environ.get("QUICK_HAND")))
