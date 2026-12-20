"""One 1990s analogue box camera, service loop and slotted ceiling clamp.

Build after changing MOUNT or AIM in game/watch/monitor.gd. The capture
pupil is at the mesh origin, looking down local -Z. Mounting hardware
is measured against the metal ceiling strip running across z=3.43 m.
"""
from math import pi, sin, cos
from pathlib import Path
import re
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'tools/desk'))
from model import cylinder, frame, node, objects, quad, rope, rot_x, rot_y, rot_z, solid, unit, write

WATCH=ROOT/'game/watch'
source=(WATCH/'monitor.gd').read_text()

def datum(key):
    match=re.search(rf'const {key}\s*:?=\s*Vector3\(([^)]+)\)', source)
    if not match:
        raise RuntimeError('Camera vector missing for '+key)
    return np.array([float(x) for x in match[1].split(',')])

eye=datum('MOUNT')
back=unit(eye-datum('AIM'))
right=unit(np.cross(np.array([0.,1.,0.]),back))
bearing=np.stack([right,np.cross(back,right),back],axis=1)
front=rot_x(-pi*.5)
side=rot_z(pi*.5)
skin='dddcca'
lid='c1c3ad'
metal='818780'
bright='b1b6a8'
worn='77766e'
glass='172326'
seal='2a302f'
black='151916'
lead='363330'

def box(at,span,tone,r=.0005,rotation=np.eye(3)):
    if r>.0006:
        solid(at,span,tone,r,rot=rotation,segments=1,fillets=1)
        return
    # Keep louvers and small print flat at their real thickness.
    w,h,d=span
    with frame(at,rotation):
        for sign in (-1.,1.):
            quad((.5*sign*w,0.,0.),d,h,tone,rot=rot_y(sign*pi/2))
            quad((0.,.5*sign*h,0.),w,d,tone,rot=rot_x(-sign*pi/2))
            quad((0.,0.,.5*sign*d),w,h,tone,rot=rot_y(.5*(sign-1.)*pi))

def stud(at,r,length,tone,axis=front,n=14):
    segments=min(n,18 if r>=.017 else 12 if r>=.009 else 9 if r>=.004 else 6)
    cylinder(at,r,length,tone,min(.00063,length*.4),axis,segments,fillets=1)

def objective():
    # C-mount shoulder, two focus rings, aperture stop and a recessed
    # blue filter. There is no light source inside the lens.
    for depth,length,radius,tone in [
        (.043,.006,.019,metal),(.038,.004,.0196,black),
        (.032,.009,.0209,seal),(.027,.001,.0207,lid),
        (.024,.006,.0193,black),(.015,.014,.022,seal),
        (.006,.005,.0221,black),(.003,.002,.0211,metal),
        (.0018,.0028,.0207,black),(.00098,.0016,.0175,seal),
        (.00062,.001,.0159,glass),(.00036,.00064,.011,'233c44'),
        (.00019,.00036,.009,'36454a'),(.00008,.00016,.0074,'0d1412')]:
        stud((0.,0.,depth),radius,length,tone,front,24)
    for angle in np.arange(18)*pi/9:
        tilt=rot_z(angle)
        box(tilt@np.array([.02195,0.,.015]),(.0013,.0024,.0118),'464943',.00036,tilt)
    # Fixed cold glint on the filter, two tiny witness marks on top.
    stud((-.0046,.0079,.00003),.00232,.00029,'a8bcc2',front,8)
    box((0.,.021,.032),(.0015,.00062,.0061),'efe3b7',.00019)
    box((0.,.022,.017),(.0013,.00064,.0061),'efe3b7',.00019)

def enclosure():
    with frame((0.,0.,.114),front):
        solid((0.,0.,.0),(.077,.127,.066),skin,.0018,.0062,segments=3)
        solid((0.,.063,.0),(.078,.008,.067),seal,.001,.005,segments=2)
        solid((0.,.067,.0),(.073,.001,.062),lid,.00041,.004,segments=2,fillets=1)
        solid((0.,-.064,.0),(.076,.007,.065),worn,.001,.004,segments=2)
        solid((0.,-.068,.0),(.070,.001,.061),seal,.0004,.003,segments=2,fillets=1)
    for x in [-.029,.029]:
        for y in [-.024,.024]:
            stud((x,y,.046),.00225,.0024,seal,front,9)
            stud((x,y,.0446),.00108,.0008,bright,front,7)
    # Steel return, heat slots and a yellowing maintenance label.
    for sign in [-1.,1.]:
        x=.03861*sign
        box((x,-.018,.111),(.00076,.0042,.117),lid)
        for j in range(9):
            box((x,.012,.124+.0052*j),(.00074,.017,.0018),seal)
        box((x,-.0085,.139),(.00106,.0121,.042),worn)
        box((x+.00034*sign,-.0085,.139),(.00071,.0106,.039),'d4bc7d')
        for j in range(3):
            box((x+.00075*sign,-.0062-.00255*j,.139),(.00037,.00084,.031-.005*j),seal,.00012)
        stud((x,-.023,.163),.0025,.00184,metal,side,10)
    # A small equipment number on the flat underside.
    box((0.,-.0334,.101),(.039,.001,.029),seal)
    for x,segments in [(.008,'abcdef'),(-.008,'abcdg')]:
        for letter,z in zip('agd',[.110,.101,.092]):
            if letter in segments:
                box((x,-.034,z),(.011,.00052,.002),skin,.00017)
        for left,letters in [(-1.,'fe'),(1.,'bc')]:
            for letter,z in zip(letters,[.10555,.09645]):
                if letter in segments:
                    box((x-.0051*left,-.034,z),(.00164,.00054,.0082),skin,.00017)

def clamp():
    # Two pressed cheeks around a shared pan and tilt pivot.
    for sign in [-1.,1.]:
        box((.041*sign,.024,.091),(.004,.062,.031),worn,.0017)
        stud((.043*sign,.003,.091),.0091,.005,seal,side,12)
        stud((.0465*sign,.003,.091),.0067,.005,bright,side,6)
        box((.0491*sign,.003,.091),(.0007,.002,.009),black)
    box((0.,.055,.091),(.086,.006,.032),worn,.0014)
    anchor=bearing@np.array([0.,.057,.091])
    axle=anchor+np.array([.0,.011,.0])
    z=3.43-eye[2]
    top=2.832-eye[1]
    assert top-axle[1]>.027 and abs(axle[2]-z)<.1
    # The strip is world-horizontal while the camera itself tilts down.
    with frame((0.,0.,0.),bearing.T):
        mid=np.array([axle[0],top-.016,z])
        stud(axle,.015,.031,metal,np.eye(3),16)
        rope([axle,mid],.0093,worn,12,1)
        stud(mid,.019,.018,seal,np.eye(3),14)
        box(mid+np.array([0.,.01,0.]),(.121,.012,.052),metal,.0024)
        box(mid+np.array([0.,.015,0.]),(.142,.002,.021),seal)
        for dx in [-.043,.043]:
            stud(mid+np.array([dx,.003,0.]),.005,.004,seal,np.eye(3),8)
            stud(mid+np.array([dx,.001,0.]),.003,.004,bright,np.eye(3),6)

def cables():
    # BNC, DC barrel and strain reliefs. The loop hangs below the
    # connector before the cable turns up into an adjacent tile.
    for x,y,r in [(.0175,.012,.0066),(-.016,-.012,.0048)]:
        stud((x,y,.187),r,.011,bright)
        stud((x,y,.194),r*.83,.007,metal)
        stud((x,y,.203),r*.76,.014,seal)
        for j in range(3):
            stud((x,y,.208+.0028*j),r*(.79-.065*j),.002,black,front,10)
        start=bearing@np.array([x,y,.214])
        end=np.array([.166+.24*x,2.848-eye[1],.269+.14*x])
        guide=[start,start+.028*back,start+.046*back+np.array([.008,-.007,.005]),
               [.012,.051+y,.261],[.071,-.025+.38*y,.313+.38*x],
               [.148,.012+.37*y,.291+.34*x],[end[0],.097,end[2]-.005],end]
        with frame((0.,0.,0.),bearing.T):
            rope(guide,.00335 if x>0. else .00212,lead if x>0. else black,7,4)
    with frame((.0,.0,.0),bearing.T):
        stud((.166,2.846-eye[1],.269),.019,.009,worn,np.eye(3))
        stud((.166,2.840-eye[1],.269),.012,.005,seal,np.eye(3))

if __name__=='__main__':
    with node('Lintel'):
        objective()
        enclosure()
        clamp()
        cables()
    objects.pop('Stationery',None)
    write(WATCH/'overhead.glb')
