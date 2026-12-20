"""Build the operator's pressure board. Local X goes east, Z faces the operator."""
from model import *
from props import block, shoe, steel, alum, front, top, pepper, cable, rope, cord, lathe, white
import aging
import instrument_art as artwork

ORIGIN=(0,1.148,.151)
TILT=-.286
DARK=('293532','Metal')
PAINT=('63807a','Enamel')
TRIM=('919b88','Metal')
BRASS=('a58b52','Chrome')
FACE=('42625b','Metal')

def decal(key,x,y,z,w,h,mat='PanelInk',rot=I):
    quad((x,y,z),w,h,(white,mat),artwork.regions[key],rot)

def screw(x,y,z,r=.006):
    cylinder((x,y,z),r,.003,alum,.0008,front,sides=10,fillets=1)
    with frame((x,y,z+.0015),rot_z(sin(x*97+y*13))):
        block((0,0,0),(r*1.4,.0014,.0005),shoe)

def lens(x,y,z,key,r=.011):
    cylinder((x,y,z),r*1.37,.012,BRASS,.002,front,sides=16)
    cylinder((x,y,z+.006),r*1.13,.007,shoe,.001,front,sides=14)
    cylinder((x,y,z+.010),r,.01,(white,key),.004,front,sides=16)

def housing():
    # Recessed battery compartment, locking fasteners and an armoured cable gland.
    solid((0,.04,0),(1.244,.079,.49),shoe,.008,.014)
    solid((0,.424,0),(1.362,.727,.54),FACE,.011,.019)
    solid((0,.422,.269),(1.276,.594,.026),DARK,.009,.011)
    for j in [-1,1]:
        x=j*.315
        solid((x,.422,.281),(.622,.579,.04),PAINT,.008,.01)
        for q in range(12):
            block((x,.222+q*.019,.303),(.438,.008,.004),shoe)
            block((x,.226+q*.019,.306),(.441,.005,.009),TRIM)
        for y in [.161,.679]:
            for k in [-1,1]:
                screw(x+k*.276,y,.303,.008)
        cylinder((x-.237*j,.557,.306),.024,.012,steel,.002,front,sides=20)
        block((x-.237*j,.558,.315),(.005,.023,.006),shoe)
        for y in [.259,.574]:
            block((x+j*.312,y,.305),(.032,.082,.008),pepper)
            cylinder((x+j*.312,y,.309),.009,.096,alum,.001,sides=10)
    decal('tag',-.299,.54,.302,.321,.047)
    decal('standby',.308,.544,.302,.267,.046)
    decal('service',.313,.485,.302,.221,.036)
    solid((0,.762,0),(1.416,.062,.571),TRIM,.009,.018)
    solid((0,1.119,-.124),(1.332,.666,.295),DARK,.012,.022)
    for j in [-1,1]:
        # Side cheek plates and keyed maintenance latch.
        solid((j*.663,1.089,-.126),(.042,.636,.295),FACE,.009,.018)
        for k in range(9):
            block((j*.685,1.167,-.211+.023*k),(.003,.212,.011),shoe)
        cylinder((j*.615,.769,-.187),.03,.075,alum,.006)
        cord((j*.605,1.313,-.249),[(j*.643,1.318,-.297),(j*.68,1.017,-.324),
            (j*.699,.538,-.324),(j*.669,.14,-.322),(j*.57,.021,-.356)],cable,.013)

def dials():
    with frame((-.469,.106,0)):
        cylinder((0,0,.014),.153,.026,shoe,.004,front,sides=64)
        with frame((0,0,0),front):
            lathe([(.152,.019),(.152,.027),(.151,.031),(.148,.035),(.144,.038),(.139,.038),(.135,.036),(.133,.032),(.133,.017)],steel,72)
            lathe([(.134,.017),(.134,.033),(.131,.037),(.129,.036),(.129,.02)],shoe,72)
        a=np.arange(72)*2*pi/72
        x1,y1,x2,y2=artwork.regions['head']
        v=np.stack((.134*np.cos(a),.134*np.sin(a),np.full(72,.028)),axis=-1)
        uv=np.stack(((x2+x1)*.5+(x2-x1)*.5*np.cos(a),(y2+y1)*.5-(y2-y1)*.5*np.sin(a)),-1)
        f=np.stack((np.zeros(70,dtype=int),np.arange(1,71),np.arange(2,72)),-1)
        surface(v,np.tile([0,0,1],(72,1)),f,(white,'Ivory'),uv)
        with node('HeadNeedle'):
            solid((0,.053,.0315),(.0047,.126,.003),shoe,.001)
            solid((0,.095,.0335),(.0034,.049,.0017),('9b2a18','Enamel'),.0006)
            block((0,-.018,.032),(.012,.022,.003),shoe)
        cylinder((0,0,.036),.013,.011,pepper,.002,front,sides=20)
        cylinder((0,0,.042),.007,.004,BRASS,.001,front,sides=16)
    for x,y,w,mat in [(-.411,-.074,.165,'HeadReadout'),(-.125,.056,.191,'RateReadout')]:
        solid((x,y,.006),(w+.018,.06,.018),pepper,.004,.004)
        solid((x,y,.015),(w+.009,.054,.009),shoe,.003,.004)
        quad((x,y,.020),w,.043,(white,mat))
    solid((-.125,.15,.01),(.274,.137,.027),shoe,.004,.007)
    solid((-.125,.15,.022),(.253,.122,.012),alum,.004,.007)
    decal('trend',-.125,.15,.0282,.245,.106,'Ivory')
    with node('TrendNeedle',(-.125,.0409,0.)):
        block((-.125,.1541,.030),(.0027,.073,.002),shoe)
    for x in [-.252,.002]:
        for y in [.104,.195]:
            screw(x,y,.024,.003)

def controls():
    for j,key in enumerate(['Mains','Battery','Alarm']):
        lens(.088+.128*j,.333,.003,key,.0108)
    for i in range(4):
        k=str(i)
        y=.164-.072*i
        decal('route'+k,.395,y,.002,.407,.048,'RouteInk')
        lens(.149,y,.004,'Route'+k,.012)
        x=-.511+.25*i
        # Tall guards keep the actuators independent.
        solid((x,-.211,.009),(.209,.087,.024),TRIM,.006,.008)
        solid((x,-.211,.019),(.199,.082,.028),shoe,.007,.008)
        for j in [-1,1]:
            solid((x+j*.108,-.21,.024),(.012,.098,.049),TRIM,.003,.004)
        lens(x,-.146,.005,'Route'+k,.009)
        with node('Key'+k,(x,-.211,.02)):
            solid((x,-.211,.033),(.185,.071,.045),('c0b497','Enamel'),.005,.009)
            decal('button'+k,x,-.211,.0558,.169,.052,'Ivory')
    # The carriage moves independently of the currently live interlock.
    with node('Selection',(-.511,-.146,.02)):
        block((-.54,-.146,.019),(.019,.006,.005),(white,'Selected'))
        block((-.482,-.146,.019),(.019,.006,.005),(white,'Selected'))
    for name,x,y,w,h,tint,key in [('Set',.51,-.212,.159,.067,'a1301d','transfer'),('Return',.541,.321,.163,.05,'334341','return')]:
        solid((x,y,.012),(w+.027,h+.02,.024),DARK,.006,.008)
        solid((x,y,.022),(w+.018,h+.012,.024),shoe,.006,.007)
        with node(name+'Key',(x,y,.024)):
            solid((x,y,.037),(w,h,.041),(tint,'Enamel'),.005,.009)
            decal(key,x,y,.0577,w-.012,h-.01,'Ivory')
    for x in [.419,.602]:
        solid((x,-.21,.027),(.009,.091,.061),steel,.004,.004)
    lens(.436,.321,.004,'Ready',.009)
    quad((0,-.313,.002),1.248,.055,(white,'Marquee'))

def make():
    artwork.build()
    housing()
    with frame(ORIGIN,rot_x(TILT)):
        solid((0,0,-.095),(1.426,.817,.181),DARK,.016,.026)
        solid((0,0,-.025),(1.401,.793,.05),TRIM,.008,.011)
        solid((0,0,-.011),(1.362,.757,.023),PANEL_BG,.006,.008)
        decal('panel',0,0,.001,1.34,.73)
        for x in [-.689,.689]:
            for y in [-.34,0,.34]:
                screw(x,y,.003,.008)
        for x in [-.592,-.239,.239,.592]:
            for y in [-.382,.382]:
                screw(x,y,.003,.0065)
        dials()
        controls()
    write_assets()

def write_assets():
    aging.bake()
    write(OUT/'spillway.glb')

PANEL_BG=('3a504e','Metal')
if __name__=='__main__':
    make()
