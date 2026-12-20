"""Desk sets for the Bellwether County office. Measurements in metres."""
from itertools import combinations
from functools import lru_cache
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw
from model import *
from surface_net import polygonize
import finishes
import polish

DIAL = math.atan(.448)
SCARLET_DIAL = math.atan(.471)
ORIGIN = (0,.0696,-.0085)
BASE = ('110e0e','Rubber')
Y_UP = rot_x(-pi/2)
X_AX = rot_z(pi/2)
WHITE = 'ffffff'
RED_JACK = (-.1045,.0145,.142)
BEIGE_JACK = (-.094,.021,.046)

def rolled(planes,r,finish):
    """Offset each plane then connect facets, rolled edges and corner fans."""
    planes=np.array(planes,dtype=float)
    planes/=np.linalg.norm(planes[:,:3],axis=1)[:,None]
    normals=planes[:,:3]
    limits=planes[:,3]-r
    corners={}
    for triple in combinations(range(len(planes)),3):
        idx=list(triple)
        n=normals[idx]
        if abs(np.linalg.det(n))<.00001:
            continue
        c=np.linalg.solve(n,limits[idx])
        if np.all(normals@c<limits+.000001):
            corners[triple]=c
    pts,norm,faces=[],[],[]
    def point(c,n):
        pts.append(c+r*n)
        norm.append(n)
        return len(pts)-1
    def face(a,b,c):
        faces.append((a,b,c))
    for j,n in enumerate(normals):
        polygon=np.array([c for key,c in corners.items() if j in key])
        if not len(polygon):
            continue
        center=polygon.mean(axis=0)
        radial=unit(polygon[0]-center)
        angles=np.arctan2((polygon-center)@np.cross(n,radial),(polygon-center)@radial)
        ring=[point(c,n) for c in polygon[np.argsort(angles)]]
        hub=point(center,n)
        for k,v in enumerate(ring):
            face(hub,ring[k-1],v)
    steps=7
    for a,b in combinations(range(len(planes)),2):
        segment=[c for triple,c in corners.items() if a in triple and b in triple]
        if len(segment)!=2:
            continue
        for j in range(steps+1):
            n=unit(normals[a]*j+normals[b]*(steps-j))
            p,q=[point(c,n) for c in segment]
            if j:
                face(p-2,p,q)
                face(p-2,q,q-2)
    for triple,c in corners.items():
        a,b,d=normals[list(triple)]
        patch={}
        for i in range(steps+1):
            for j in range(steps-i+1):
                patch[(i,j)]=point(c,unit(a*i+b*j+d*(steps-i-j)))
        for i,j in patch:
            if i+j>=steps: continue
            face(patch[i,j],patch[i+1,j],patch[i,j+1])
            if i+j<steps-1:
                face(patch[i+1,j],patch[i,j+1],patch[i+1,j+1])
    pts,norm,faces=np.array(pts),np.array(norm),np.array(faces)
    xyz=pts[faces]
    sign=np.sum(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0])*norm[faces].sum(axis=1),axis=1)
    faces[sign<0]=faces[sign<0,::-1]
    surface(pts,norm,faces,finish)

def blend(a,b,width):
    h=np.maximum(0.,width-np.abs(a-b))/width
    return np.minimum(a,b)-h*h*width*.25

@lru_cache(maxsize=1)
def crown():
    # One casting, smoothly joined above the earpiece threads. The center
    # cross section follows the original negative mould in the grip study.
    low=np.array([-.141,.130,-.047])
    step=.00146
    x,y,z=np.ogrid[-.141:.142:step,.130:.219:step,-.047:.048:step]
    s=np.abs(x)
    t=np.clip((s-.018)/.073,0.,1.)
    t=t*t*(3.-2.*t)
    arch=.194-.030*(x/.116)**2-.012*t*t
    thickness=.016+.0041*t
    depth=.022+.009*t
    band=((np.abs((y-arch)/thickness)**3.1+np.abs(z/depth)**3.1)**(1./3.1)-1.)*thickness
    band=np.maximum(band,s-.096)
    u=(s-.094)*cos(.262)-(y-.150)*sin(.262)
    v=(s-.094)*sin(.262)+(y-.150)*cos(.262)
    dome=((np.sqrt(u*u+z*z)/.0381)**2.35+(np.maximum(.0,v+.002)/.0388)**2.35)**(1./2.35)*.0381-.0381
    dome=np.maximum(dome,-v-.002)
    result=blend(band,dome,.0172)
    result=gaussian_filter(result,.74)
    return polygonize(result,low,step)

def receiver(shell,trim,lead):
    v,n,f=crown()
    surface(v,n,f,shell)
    for j in [-1,1]:
        with frame((j*.094,.150,0),rot_z(-j*.262)):
            # Scuffed split ring and the rounded shoulder of the threaded cap.
            cylinder((0,-.0021,0),.03734,.00157,trim,.00032,sides=56)
            cylinder((0,-.00286,0),.03782,.00089,shell,.00042,sides=56)
            cylinder((0,-.0146,0),.0383,.0236,shell,.00344,sides=56,fillets=5,taper=-.005)
            cylinder((0,-.026,0),.0338,.0063,shell,.0026,sides=48)
            cylinder((0,-.0291,0),.0234,.0015,trim,.00046,sides=36)
            cylinder((0,-.0298,0),.0226,.0013,shell,.00046,sides=36)
            for count,radius in [(1,0),(8,.007),(15,.014)]:
                for a in np.arange(count)*2*pi/count:
                    c=(radius*cos(a),-.03048,radius*sin(a))
                    arc(c,.00143,(0,2*pi),.00017,trim,Y_UP,9,4)
                    cylinder(c,.00136,.00035,BASE,.00004,sides=9,fillets=1)
    cylinder((-.130,.143,0),.006,.017,lead,.0011,X_AX,sides=18)
    for k in range(4):
        cylinder((-.134-k*.00172,.143,0),.0065-k*.00045,.00115,lead,.00046,X_AX,sides=18)

def round_seam(c,w,d,r,h,tint):
    points=[]
    for i in range(4):
        for a in np.linspace(0,pi*.5,13)+.5*pi*i:
            points.append(c+np.array([(w*.5-r)*[1,-1,-1,1][i]+r*cos(a),0.,
                                      (d*.5-r)*[1,1,-1,-1][i]+r*sin(a)]))
    rope(points+[points[0]],h,tint,8)

def _spline(red):
    # A true pitched helix around a distance-resampled spline. The final turns
    # rise off the desk toward the strain relief on the left earpiece.
    if red:
        # The front corner boot aims the rubber out past the lip
        # before it starts to wind. Its final rib seats the first seal.
        route=[(.104,.0124,.421),(.053,.0124,.381),(.076,.0124,.317),
               (.135,.0124,.291),(.185,.014,.273),(.205,.034,.253),(.218,.069,.231)]
        knots=[RED_JACK,(-.113,.01286,.152),(-.119,.01238,.165)]
        knots+=[rot_y(.632)@(np.array(k)-[.314,.0,.349]) for k in route]+[(-.138,.079,-.069)]
    else:
        knots=[BEIGE_JACK,(-.115,.011,.083),(-.163,.011,.097),
               (-.194,.011,.037),(-.163,.011,-.01),(-.155,.024,-.041),
               (-.157,.063,-.058),(-.138,.079,-.069)]
    length=np.r_[0,np.cumsum(np.linalg.norm(np.diff(knots,axis=0),axis=1))]
    spline=CubicSpline(length,knots,axis=0)
    points=spline(np.linspace(0,length[-1],800))
    dist=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points,axis=0),axis=1))]
    path=CubicSpline(dist,points,axis=0)
    turns=round(dist[-1]/(.00884 if red else .00762))
    t=np.linspace(0,1,turns*16+1)
    p=path(dist[-1]*t)
    tangent=unit(path(dist[-1]*t,1))
    u=np.zeros_like(tangent)
    v=np.array([0.,1.,0.])
    for i,axis in enumerate(tangent):
        u[i]=unit(v-axis*v.dot(axis))
        v=u[i]
    return p,u,tangent,t,turns

def lead_paths():
    # A six-row lookup, sampled in the cable shader. Two bytes per axis
    # retain the centre to within 0.01 mm as the handset leaves the fork.
    rows=[]
    for red in [True,False]:
        positions,up,_,t,_=_spline(red)
        sample=np.linspace(0.,1.,1024)
        xyz=CubicSpline(t,positions,axis=0)(sample)
        direction=CubicSpline(t,up,axis=0)(sample)
        packed=np.clip(np.rint((xyz/.5+.5)*65535.),0.,65535.).astype('uint16')
        rows.extend((packed >> 8,packed & 255,np.rint((direction*.5+.5)*255.)))
    return np.asarray(rows,dtype='uint8')

def spring(red,lead):
    p,u,tangent,t,turns=_spline(red)
    v=np.cross(tangent,u)
    phase=(t*turns*2*pi)[:,None]
    amount=np.clip(np.minimum((t-.036)/.077,(.90-t)/.08),0,1)[:,None]
    coil=amount*amount*(3.-2.*amount)
    p+=(.00848 if red else .0074)*coil*(np.cos(phase)*u+np.sin(phase)*v)
    # Compression where the rubber rests on the laminate.
    gauge=.00384 if red else .00346
    dy=p[:,1]-gauge
    p[:,1]=gauge+.5*(dy+np.sqrt(dy*dy+.00023**2))
    rope(p,gauge,lead,10)

def strain_boot(coat,trim):
    """Five concentric bellows moulded around the cable outlet."""
    end=np.asarray(RED_JACK)
    axis=unit(np.array([-.66,-.13,.74]))
    left=unit(np.cross(axis,[0.,0.,1.]))
    turn=np.column_stack([left,axis,np.cross(left,axis)])
    with frame(end,turn):
        cylinder((0,-.0195,0),.0088,.008,trim,.0014,sides=24)
        cylinder((0,-.0172,0),.0081,.0046,coat,.00078,sides=24)
        cylinder((0,-.0077,0),.0052,.0173,coat,.00071,sides=20,taper=-.164)
        for i in range(5):
            radius=.00712-i*.000479
            cylinder((0,-.0137+.00296*i,.0),radius,.00196,coat,.00076,sides=22)

IVORY_POSITION = (-.686,-.078)
IVORY_YAW = .851

def phone(kind,x,z,yaw,dial,indicator,legend):
    anchor = np.array([x,0.,z])
    red=kind=='Red'
    shell=(WHITE,'RedLacquer' if red else 'IvoryResin')
    lead=(WHITE,'RedCable' if red else 'IvoryCable')
    trim=('4a0c08','Rubber') if red else ('75624b','Rubber')
    with frame((x,.7605,z),rot_y(yaw)):
        with node(kind+'Body'):
            for i in [-1,1]:
                for j in [-1,1]:
                    z=j*.084+(.024 if red and j>0 else 0.)
                    cylinder((i*.070,.0035,z),.0095,.0068,BASE,.0011,sides=15)
            if red:
                # A longer skirt supports the raised four-row keypad.
                # Keep the rear face and fork anchored under the receiver.
                solid((0,.008,.0115),(.186,.01,.236),BASE,.0024,.013,segments=6)
                solid((0,.0184,.010),(.19,.0174,.241),shell,.0046,.011,segments=7,fillets=4)
                rolled([(0,-1,0,-.010),(0,1,0,.098),
                        (1,.216,.0,.096),(-1,.216,.0,.096),
                        (0,.148,1,.136),(0,.396,-1,.060),
                        (0,1,.471,.0896)],.0064,shell)
                solid((0,.029,-.064),(.18,.042,.073),shell,.007,.010,segments=5,taper=-.037)
                solid((0,.095,-.053),(.073,.013,.048),shell,.0045,.006,segments=6,fillets=4)
            else:
                solid((0,.008,.0),(.181,.01,.212),BASE,.0024,.013,segments=6)
                solid((0,.0207,-.003),(.185,.021,.215),shell,.0046,.011,segments=7,fillets=4)
                rolled([(0,-1,0,-.010),(0,1,0,.098),
                        (1,.197,.0,.094),(-1,.197,.0,.094),
                        (0,.148,1,.111),(0,.396,-1,.060),
                        (0,1,.448,.0896)],.0055,shell)
            solid((0,.058,-.061),(.111,.078,.092),shell,.007,.011,segments=6,fillets=4,taper=-.019)
            for j in [-1,1]:
                solid((j*.077,.035,-.068),(.029,.022,.066),shell,.005,.008)
                solid((j*.077,.048,-.068),(.026,.005,.048),trim,.0017,.007)
                for zz in [-.037,-.100]:
                    solid((j*.045,.106,zz),(.018,.031,.018),shell,.0023,.003,segments=5,taper=-.122)
                # The Bakelite washer stays bolted to the wells. The paired
                # plungers return by spring when the receiver clears the hook.
                cylinder((j*.045,.099,-.069),.0065,.0066,trim,.001,sides=22)
                cylinder((j*.045,.102,-.069),.0055,.0016,BASE,.0005,sides=22)
                cover=.1016 if red else .098
                cylinder((j*.026,cover,-.069),.0034,.0017,('76684e','Metal'),.00036,sides=12)
                solid((j*.026,cover+.00094,-.069),(.0046,.00045,.00074),BASE,.00012,rot=rot_y(.65*j))
            with node(kind+'Hook',(0,.099,-.069),kind+'Body'):
                for j in [-1,1]:
                    cylinder((j*.045,.095,-.069),.0037,.0195,('888576','Chrome'),.00055,sides=20)
                    cylinder((j*.045,.104,-.069),.0045,.0055,('cec3a9','Chrome'),.0012,sides=24)
                    cylinder((j*.045,.1066,-.069),.0029,.0007,('9e9278','Enamel'),.00029,sides=20)
            with frame(ORIGIN,rot_x(SCARLET_DIAL if red else DIAL)):
                if red:
                    # A polished raised return sits inside the fine dark gasket.
                    finishes.keyface((0,.021125,.058),(.148,.00325,.149),"RedBed",.008,(0.,.0695))
                    round_seam(np.array([0.,.02242,.058]),.148,.149,.008,.00031,trim)
                    round_seam(np.array([0.,.02256,.058]),.1444,.1454,.0069,.00056,shell)
                    for i,digit in enumerate("123456789*0#"):
                        xx=(i%3-1)*.024
                        zz=(i//3-1.5)*.0242+.0695
                        solid((xx,.02296,zz),(.0198,.0021,.0193),trim,.00056,.0017)
                        from printshop import uv
                        age=.942+.031*math.sin(i*7.11)
                        finishes.cap((xx,.02793,zz),.01845,.0181,.01082,"RedKeys",uv["keyr"+digit],
                                     [age,age*.972,age*.92],radius=.00152,taper=.063,dish=.00028)
                else:
                    dial(yaw,trim)
                indicator((.062,.024,-.007),.0033,kind+'Ring',I)
            if red:
                strain_boot(lead,trim)
            else:
                cylinder((-.09,.021,.046),.0053,.012,trim,.001,X_AX,sides=14)
            solid((0,.023,-.109),(.021,.016,.012),trim,.002,.002)
            if red:
                wire=[(.416,.012,.184),(.498,.004,.137),(.588,.004,.106),(.639,.004,.021),(.599,.004,-.171),(.566,.004,-.422),(.557,.004,-.533),(.552,-.077,-.546)]
                cable=[(0,.021,-.11),(.003,.012,-.132)]+[rot_y(.632)@(np.array(k)-[.314,0,.349]) for k in wire]
            else:
                wire=[(-.804,.005,-.176),(-.893,.005,-.271),(-.922,.005,-.472),(-.871,.005,-.536),(-.844,-.12,-.546)]
                cable=[(0,.021,-.11),(.003,.012,-.132)]
                for k in wire:
                    pt=rot_y(-yaw)@(np.array(k)-anchor)
                    cable.append(pt/[.785,.85,.785])
            rope(cable,.00356,('391611','Rubber') if red else ('5b5343','Rubber'),9,6)
        with frame((0,-.064,-.069)):
            with node(kind+'Set',(0,.17,0),kind+'Body'):
                receiver(shell,trim,lead)
        with node(kind+'Cord'):
            spring(red,lead)

def lacquer():
    finishes.worn_lacquer()
    polish.make()

if __name__=='__main__':
    lacquer()
    Image.fromarray(lead_paths()).save(OUT/"lead_paths.png")
