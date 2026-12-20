"""Build the county video cart, 19-inch tube and its worn control lettering.
The tube is an actual curved surface, concentric stepped rings seat it into
a recessed lip. Dimensions in metres with the front of the cart on +Z.
"""
from math import sin, cos, pi, atan2
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'tools/desk'))
from model import solid, surface, cylinder, rope, frame, node, rot_x, rot_y, rot_z, quad, unit, write, objects
out = root/'game/watch'
out.mkdir(exist_ok=True)
rand = np.random.default_rng(1883)
front, side = rot_x(pi/2), rot_z(pi/2)
case = ('41413d','Case')
edge = ('313532','Case')
seal = ('181c1b','Rubber')
black = ('101415','Rubber')
vulcanite = ('292e2c','Rubber')
steel = ('5a615e','Steel')
brushed = ('a49989','Steel')
satin = ('867b6b','Case')
rack = ('494d48','Rail')
rub = ('696960','Case')
led = ('ff3823','Pilot')
GLASS = 1.463

def panel(at,w,h,d,color,r=.003,b=.001):
    solid(at,(w,d,h),color,b,r,front)

def button(at,r,d,color,detail=16):
    cylinder(at,r,d,color,min(.00068,d*.29),front,detail)

def screw(x,y,z,r=.0056):
    with frame((x,y,z),rot_z(rand.uniform(0,pi))):
        button((0,0,.0),r*1.25,.0019,seal)
        button((0,0,.001),r,.0026,steel)
        panel((0,0,.00238),r*1.6,r*.243,.0002,black,.0002,.00004)
        panel((0,0,.00239),r*.22,r*1.33,.0002,black,.0002,.00004)

def face():
    # Each section specifies tube half-width, half-height, corner exponent,
    # z offset and a small downward shift at the chin of the enclosure.
    def band(section):
        x,y,q,z,dy=section
        a=np.linspace(0,2*pi,161)[:-1]
        u,v=np.cos(a),np.sin(a)
        scale=(abs(u)**q+abs(v)**q)**(-1/q)
        return np.stack((x*u*scale,y*v*scale+dy,z+u*0),axis=-1)
    def profile(sections,paint):
        # Mesh the four quadrants continuously, retaining rolled highlights.
        rings=np.array([band(s) for s in sections])
        tangent=np.roll(rings,-1,axis=1)-np.roll(rings,1,axis=1)
        bitangent=np.gradient(rings,axis=0)
        normals=unit(np.cross(tangent,bitangent))
        count=rings.shape[1]
        i=np.arange(count)+np.arange(len(sections)-1)[:,None]*count
        j=i+1-(i%count==count-1)*count
        faces=np.stack((i,j,i+count,j,j+count,i+count),axis=-1)
        surface(rings,normals,faces,paint)
    with frame((0,GLASS,0)):
        profile([(.254,.207,27,.162,-.018),(.254,.207,27,.216,-.018),
                 (.252,.206,27,.225,-.018),(.249,.203,27,.228,-.018),
                 (.244,.200,26,.229,-.018),(.234,.176,9,.229,0),
                 (.231,.1735,8,.228,0),(.2275,.1705,8,.224,0),
                 (.226,.17,7,.218,0)],case)
        profile([(.226,.17,7,.218,0),(.225,.169,7,.215,0),(.215,.159,6,.193,0),
                 (.211,.157,6,.19,0),(.209,.155,6,.192,0),(.207,.154,6,.188,0)],edge)
        profile([(.208,.155,6,.19,0),(.204,.152,6,.19,0),(.20,.149,6,.172,0)],seal)
        # Radius of curvature is gentler vertically. Match the bell to its
        # retaining flange so highlights roll over the shoulder at an angle.
        with node('Tube',(0,0,.194)):
            u,v=np.meshgrid(np.linspace(-1,1,55),np.linspace(1,-1,43))
            x,y=.217*u,.164*v
            z=.213-.017*u*u-.013*v*v
            vel=unit(np.stack((.034*u/.217,.026*v/.164,1.+u*0),-1))
            i=np.arange(54)+np.arange(42)[:,None]*55
            f=np.stack((i,i+55,i+1,i+1,i+55,i+56),axis=-1)
            surface(np.stack((x,y,z),-1),vel,f,('ffffff','Video'),np.stack((.5+.522*u,.5-.527*v),-1))
        for s in [-1,1]:
            for b in [-1,1]: screw(s*.238,-.016+b*.185,.229,.005)
        # Slight seam around the control bay.
        panel((0,-.195,.2294),.427,.045,.002,seal,.006,.0007)
        panel((0,-.195,.2305),.423,.041,.0026,edge,.006,.00085)
        quad((0,-.194,.23192),.419,.040,('ffffff','Legends'))
        for i in range(3):
            x=-.072+.026*i
            panel((x,-.198,.232),.022,.017,.005,black)
            with node('Key'+str(i),(x,-.198,.237)):
                panel((x,-.198,.236),.019,.013,.011,satin if i==2 else rub,.0025,.0015)
        for x in [.022,.068,.114]:
            button((x,-.198,.234),.013,.005,seal)
            button((x,-.198,.243),.010,.019,vulcanite,32)
            button((x,-.198,.252),.0096,.0027,rub)
            for a in np.linspace(0,pi*2,25)[:-1]:
                panel((x+.010*cos(a),-.198+.010*sin(a),.244),.0013,.0013,.014,edge,.0006,.0005)
            with frame((x,-.198,.254),rot_z(rand.uniform(-.68,1.25))):
                panel((0,.006,0),.00141,.006,.00053,brushed)
        button((.153,-.194,.233),.0068,.004,seal)
        with node('Pilot',(.153,-.194,.237)):
            button((.153,-.194,.236),.0045,.006,led)
        panel((.183,-.196,.233),.029,.022,.005,seal)
        solid((.183,-.196,.238),(.022,.009,.015),vulcanite,.001,.002,rot_x(1.86))

def shell():
    with node("Cabinet"):
        # Deep return, pressed-steel chassis and two heavy bolted ears.
        panel((0,1.445,-.048),.484,.392,.407,edge,.014,.005)
        panel((0,1.445,.153),.502,.403,.022,seal,.016,.003)
        panel((0,1.445,.169),.505,.406,.026,case,.015,.0032)
        panel((0,1.445,-.249),.479,.375,.011,rack,.014,.003)
        for s in [-1,1]:
            for z in [-.166,.171]:
                solid((s*.181,1.224,z),(.071,.029,.072),seal,.006,.013)
            for j in range(16):
                z=-.192+j*.0157
                panel_at=(s*.242,1.482,z)
                solid(panel_at,(.0023,.177,.0074),seal,.001)
            for h in [1.288,1.585]:
                for z in [-.144,.121]: cylinder((s*.242,h,z),.005,.006,steel,.0005,side,12)
        for j in range(21):
            solid((-.161+j*.016,1.6414,-.078),(.007,.001,.173),seal,.0005)
        face()

def trolley():
    with node("Trolley"):
        for y in [.176,.666,1.059,1.193]:
            solid((0,y,0),(.606,.033,.51),rack,.0038,.008)
            solid((0,y+.017,0),(.589,.002,.488),vulcanite,.001)
            for s in [-1,1]:
                panel((0,y-.005,s*.253),.599,.011,.007,steel)
        for x in [-.284,.284]:
            for z in [-.226,.226]:
                with frame((x,0,z),rot_y(pi if z<0 else 0)):
                    solid((0,.922,0),(.042,1.619,.05),rack,.002)
                    solid((0,.92,.025),(.04,1.62,.003),steel,.001)
                    for n in range(34):
                        h=.174+n*.045
                        panel((0,h,.0268),.0134,.029,.0016,edge,.006,.0006)
                        panel((.00055,h-.001,.02772),.0105,.025,.0013,black,.005,.0005)
                    for h in [.177,.666,1.059,1.19,1.702]: screw(.001,h,.029,.0067)
                    solid((0,1.737,0),(.045,.012,.054),seal,.002)
                    cylinder((0,.098,0),.016,.041,steel,.001,sides=16)
                    cylinder((0,.052,0),.05,.043,seal,.004,side,24)
                    cylinder((0,.052,0),.033,.047,steel,.004,side,20)
        # Time-lapse deck, archival casings, test lead and BNC connectors.
        panel((0,1.125,-.005),.51,.088,.429,edge,.006)
        panel((0,1.125,.215),.507,.077,.023,case)
        panel((-.096,1.123,.229),.214,.043,.006,black)
        panel((-.096,1.125,.23),.206,.036,.008,edge)
        panel((.094,1.142,.231),.118,.016,.005,black)
        for j in range(7):
            panel((.04+j*.017,1.115,.23),.0156,.012,.009,rub if j<6 else satin)
        for j in range(2):
            button((.177+j*.027,1.125,.229),.011,.012,steel)
            button((.177+j*.027,1.125,.236),.006,.006,black)
        for j in range(9):
            with frame((-.208+j*.043,.699,.044),rot_y(rand.uniform(-.08,.08))):
                panel((0,.105,0),.041,.209,.149,edge if j%3 else rack)
                panel((0,.104,.075),.027,.181,.0014,satin if j%5 else rub)
                for k in range(5): panel((0,.028+.008*k,.076),.021,.003,.001,edge)
        for j in range(3):
            x=.14-.093*j
            button((x,1.366,-.26),.012,.017,steel)
            rope([(x,1.366,-.267),(x,1.349,-.287),(x+.064,1.252,-.292),
                  (.283,1.148,-.289-j*.005),(.316,.79,-.189+j*.02),
                  (.316,.594,.137),(.25,.438,.157),(.203,.39,.136),
                  (.162,.442,.109),(.150,.538,-.012),(.13,.524,-.183),
                  (.112,.19,-.288),(.163,.011,-.343),(.112,.006,-.496)],
                 .0036 if j<2 else .0054,seal,9,4)

def print_legends():
    im=Image.new('RGB',(1676,160),'#323331')
    d=ImageDraw.Draw(im)
    def word(x,y,text,font='Barlow-SemiBold',size=18,color='#c4c0ac'):
        f=ImageFont.truetype(str(root/'game/ui/fonts'/(font+'.ttf')),size)
        d.text((838+4*x,80-4*y),text,anchor='mm',font=f,fill=color)
    word(-149,3,'W A T E R S H E D','BarlowCondensed-ExtraBold',27)
    word(-149,-6.8,'CV–197   •   VIDEO  RECEIVER','IBMPlexMono-Medium',15)
    for x,t in [(-72,'1'),(-46,'2'),(-20,'3'),(22,'V-HOLD'),(68,'BRIGHT'),(114,'CONTR'),(183,'POWER')]:
        word(x,13.3,t,size=17)
    a=np.asarray(im,dtype=float)+rand.normal(0,5,(160,1676,1))
    a[rand.random(a.shape[:2])<.012]*=.42
    Image.fromarray(a.clip(0,255).astype('uint8')).save(out/'legends.png')
    im=Image.new('L',(276,74))
    d=ImageDraw.Draw(im)
    font=ImageFont.truetype(str(root/'game/ui/fonts/IBMPlexMono-Medium.ttf'),62)
    d.text((138,36),'CAM 03',fill=251,font=font,anchor='mm')
    im.filter(ImageFilter.GaussianBlur(1.36)).save(out/'cam03.png')

def finish():
    n=768
    def layer(s):
        x=gaussian_filter(rand.standard_normal((n,n)),s,mode='wrap')
        return x/x.std()
    chips=layer(7)*.56+layer(1.5)*.75+layer(.3)*.68
    grime=layer(21)*.38+layer(4)*.55+layer(.72)*.66+layer(.1)*.69
    cuts=Image.new('L',(n,n))
    d=ImageDraw.Draw(cuts)
    for j in range(300):
        x,y=rand.integers(n,size=2)
        d.line((x,y,x+rand.normal(0,12),y+rand.normal(0,5)),int(rand.integers(38,234)))
    f=np.stack((126+grime*34,104+chips*41,30+np.asarray(cuts,dtype=float)*.92+layer(.1)*14),-1)
    Image.fromarray(f.clip(0,255).astype('uint8')).save(out/'patina.png')

if __name__=='__main__':
    shell()
    trolley()
    objects.pop('Stationery',None)
    write(out/'watch.glb')
    print_legends()
    finish()
