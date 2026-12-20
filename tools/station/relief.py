"""Model the night relief in Blender, all dimensions in metres.
Regenerate with blender -b --factory-startup -t 2 --python tools/station/relief.py

Geometry is authored with +Y forward. glTF converts this to Godot's -Z forward.
The vertex groups are separate rigid meshes because their pivots and the
two-bone solve follow the clock in game/world/relief.gd, including after load.
"""
from math import cos,sin,pi,exp,sqrt
from pathlib import Path
from random import Random
import bpy
from mathutils import Vector, Matrix

HOME = Path(__file__).resolve().parents[2]
OUTPUT = HOME / "game/world/relief.glb"
V = Vector
random = Random(1409)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)

def paint(name, hex, rough=.7, metal=.0):
    code = bytes.fromhex(hex)
    rgb = tuple((c/255.)**2.2 for c in code)+(1.,)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgb
    mat.use_nodes = True
    bs = mat.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value = rgb
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    mat.use_backface_culling = False
    return mat

skin = paint("Wax","af967f",.7)
pallor = paint("Clay","c4b297",.65)
cavity = paint("Hollow","675450",.71)
eye = paint("Carbon","090b0b",.38)
lens = paint("Return","cdceae",.22)
red = paint("BloodlessLip","8e605b",.53)
sub = paint("Vein","514342")
hair = paint("WetHair","302319",.86)
hair2 = paint("Streak","392e23",.81)
hair3 = paint("Grey","645044",.78)
lacquer = paint("Maroon","8f291e",.48)
navy = paint("Wool","213439",.93)
knit = paint("Ribbing","142e32",.88)
trim = paint("Piping","547174",.75)
teal = paint("Uniform","577c79",.78)
mint = paint("Collar","a5b9a6",.69)
linen = paint("Cream","efebcd",.77)
gold = paint("Badge","c49756",.39,.54)
steel = paint("Steel","9da69f",.42,.7)
iron = paint("Metal","3b4341",.47,.44)
black = paint("Bakelite","171c18",.68)
foam = paint("Foam","232826",.81)
coal = paint("Twill","292e33",.84)
leather = paint("Shoe","302b25",.48)
webbing = paint("Chair","384543",.79)
amber = paint("Slicker","905b25",.78)
hem = paint("SlickerHem","66461d",.66)
stripe = paint("Reflector","cec9a7",.56)
worn = paint("Seams","766755",.58)

class Part:
    def __init__(self, name):
        self.name = name
        self.v = []
        self.f = []
        self.mats = []
        self.face_material = []
        self.smooth = []

    def poly(self, indices, paint, smooth=True):
        self.f.append(indices)
        if paint not in self.mats:
            self.mats.append(paint)
        self.face_material.append(self.mats.index(paint))
        self.smooth.append(smooth)

    def stitch(self, rings, mat, cap=True, close=True, smooth=True):
        start = len(self.v)
        size = len(rings[0])
        self.v.extend(p for ring in rings for p in ring)
        for k in range(len(rings)-1):
            base = start+k*size
            for j in range(size if close else size-1):
                a = base+j
                b = base+(j+1)%size
                self.poly([a,a+size,b+size,b], mat, smooth)
        if cap:
            end = start+size*(len(rings)-1)
            self.poly(list(range(start,start+size)),mat,False)
            self.poly(list(range(end+size-1,end-1,-1)),mat,False)

    def loft(self, specs, mat, n=24, warp=None):
        rings=[]
        for k,(z,x,y,rx,ry) in enumerate(specs):
            ring=[]
            for i in range(n):
                a=i*2*pi/n
                p=V((x+rx*sin(a),y+ry*cos(a),z))
                ring.append(warp(k,a,p) if warp else p)
            rings.append(ring)
        self.stitch(rings,mat)

    def patch(self, pts, mat):
        base = len(self.v)
        self.v.extend(pts)
        self.poly(list(range(base,base+len(pts))),mat,False)

    def orb(self, center, radius, mat, n=12, m=8, rot=None):
        rings=[]
        for j in range(m+1):
            t = -.499*pi+.998*pi*j/m
            ring=[]
            for i in range(n):
                a=i*2*pi/n
                p=V((radius[0]*sin(a)*cos(t),radius[1]*cos(a)*cos(t),radius[2]*sin(t)))
                ring.append(V(center)+(rot@p if rot else p))
            rings.append(ring)
        self.stitch(rings,mat)

    def tube(self, pts, radius, mat, sides=8, profile=None):
        pts = [V(p) for p in pts]
        rings=[]
        for i,p in enumerate(pts):
            d = (pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
            if i==0:
                x = (V((1,0,0)) if abs(d.x)<.8 else V((0,0,1))).cross(d).normalized()
            x = (x - d*x.dot(d)).normalized()
            y = d.cross(x)
            radii = radius[i] if isinstance(radius,list) else radius
            rx,ry = radii if isinstance(radii,tuple) else (radii,radii)
            ring = []
            for k in range(sides):
                a = 2*pi*k/sides
                s = profile(i,a) if profile else 1.
                ring.append(p+s*(x*(rx*sin(a)) + y*(ry*cos(a))))
            rings.append(ring)
        self.stitch(rings,mat)

    def block(self,c,size,mat,rot=None):
        rings=[]
        for z in [-1,1]:
            ring=[]
            for x,y in [(1,1),(1,-1),(-1,-1),(-1,1)]:
                p=V((x*size[0]/2,y*size[1]/2,z*size[2]/2))
                ring.append(V(c)+(rot@p if rot else p))
            rings.append(ring)
        self.stitch(rings,mat,smooth=False)

    def finish(self):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        for m in self.mats:
            mesh.materials.append(m)
        for row,mi,smooth in zip(mesh.polygons,self.face_material,self.smooth):
            row.material_index = mi
            row.use_smooth = smooth
        mesh.update()
        obj=bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        return obj

def spin(angle,axis):
    return Matrix.Rotation(angle,3,axis)

def arc(c,r,a0,a1,count=16):
    return [(c[0]+r[0]*sin(a0+(a1-a0)*k/count),c[1]+r[1]*cos(a0+(a1-a0)*k/count),c[2]) for k in range(count+1)]

def mouth_curve(z,depth,smile,lower=0):
    points=[]
    for k in range(17):
        f = k/8.-1.
        points.append((.031*f,depth-.012*f*f,z+smile*f*f+lower*abs(sin(pi*f*1.7))*(1.-f*f)+.003*f))
    return points

# The face is modelled ring by ring. Depression under the eyes, the bridge
# and the jaw are part of the same skin surface, not pasted facial features.
def face():
    part=Part("Head")
    jaw=[
        (.019,0,.049,.013,.021),(.023,0,.047,.026,.035),
        (.034,0,.034,.041,.052),(.047,0,.024,.052,.062),
        (.058,0,.017,.057,.069),(.071,0,.011,.06,.075),
        (.086,0,.006,.063,.076),(.097,0,.002,.066,.081),
        (.108,0,-.001,.071,.085),(.118,0,-.002,.072,.084),
        (.126,0,-.002,.072,.081),(.134,0,-.002,.072,.081),
        (.141,0,-.003,.073,.085),(.148,0,-.004,.074,.089),
        (.156,0,-.005,.075,.091),(.167,0,-.006,.077,.092),
        (.184,0,-.006,.078,.09),(.203,0,-.008,.077,.085),
        (.221,0,-.011,.071,.078),(.236,0,-.013,.059,.067),
        (.247,0,-.014,.039,.05),(.253,0,-.014,.016,.02),
    ]
    def carve(k,a,p):
        x,y,z=p
        if cos(a)<.1: return p
        def g(cx,cy,w,h):
            return exp(-(((abs(x)-cx)/w)**2+((z-cy)/h)**2))
        p.y += (.007*g(.039,.106,.022,.011)
              -.007*g(.031,.130,.022,.014)
              +.005*g(.031,.149,.026,.007)
              +.017*g(.000,.121,.011,.027)
              +.016*g(.0,.100,.014,.013)
              +.005*g(.011,.068,.022,.012)
              -.004*g(.049,.075,.013,.022)) * cos(a)
        p.x+=.0018*sin(z*37)*cos(a)
        return p
    part.loft(jaw,pallor,56,carve)
    part.loft([(.087,0,.092,.009,.007),(.091,0,.095,.014,.011),(.098,0,.097,.012,.012),(.104,0,.094,.010,.012),(.123,0,.086,.008,.01),(.144,0,.084,.005,.007)],pallor,18)
    for side in [-1,1]:
        part.orb((side*.012,.096,.094),(.006,.006,.005),skin)
        part.orb((side*.009,.1,.09),(.0035,.004,.002),sub)
        part.orb((side*.071,-.002,.11),(.012,.018,.031),skin,12,9)
        part.orb((side*.079,.002,.114),(.006,.011,.019),red)
        part.orb((side*.078,.001,.085),(.0045,.0045,.0045),gold)
        # Narrow, wet looking apertures with an empty orbit and a single glint.
        lids=[]
        for v in range(7):
            edge=[]
            for k in range(17):
                u=k/8.-1.
                openness=max(0,1.-u*u)**.74
                depth=.069-.007*u+.014*openness-.002*(v/3.-1.)**2
                height=.128+.001*u+(.0082*(v/3.-1.)+.001)*openness
                edge.append((side*(.032+.018*u),depth,height))
            lids.append(edge)
        part.stitch(lids,eye,cap=False,close=False)
        part.tube(lids[0],[.00021+.0011*sin(k*pi/16) for k in range(17)],cavity,5)
        part.tube(lids[-1],[.0002+.0017*sin(k*pi/16) for k in range(17)],hair,5)
        part.orb((side*.032,.0834,.1292),(.00258,.00088,.00263),lens,9,6)
        part.tube([(side*.012,.086,.141),(side*.023,.086,.145),(side*.032,.083,.148),(side*.042,.08,.148),(side*.055,.065,.143)],[.00071,.0023,.0021,.0019,.00022],hair,6)
    top=mouth_curve(.066,.092,.002,.0014)
    bot=mouth_curve(.061,.092,.007,-.0005)
    part.stitch([bot,top],eye,cap=False,close=False)
    part.tube(top,[.00038+.00145*sin(pi*i/16) for i in range(17)],red,7)
    part.tube(bot,[.00025+.00207*sin(pi*i/16) for i in range(17)],red,7)
    # Damp hair swept back under the metal band. Crown parts asymmetrically.
    def bangs(k,a,p):
        drop=max(cos(a),0.)**1.4
        p.z += ((.123+.013*sin(a*4))*drop-.012*abs(sin(a)))*(1.-k/10.)**2
        p.z -= .0017*sin(17*a+3*k/10)
        p.y += .012*drop*(1.-k/10.)**2
        return p
    part.loft([
        (.073,0,-.018,.073,.092),(.102,0,-.014,.082,.094),
        (.133,0,-.012,.085,.099),(.164,0,-.011,.088,.102),
        (.187,0,-.012,.086,.098),(.21,0,-.012,.083,.092),
        (.231,0,-.013,.071,.082),(.246,0,-.014,.057,.062),
        (.255,0,-.012,.041,.043),(.26,0,-.009,.021,.024),(.262,0,-.008,.002,.004)],hair,52,bangs)
    part.orb((0,-.1,.124),(.065,.055,.067),hair,20,12)
    part.tube([(0,-.113,.121),(0,-.128,.124)],.053,lacquer,16)
    part.orb((0,-.145,.124),(.058,.048,.056),hair,18,12)
    for k in range(16):
        a=k*2*pi/16
        strand=[]
        for j in range(8):
            t=j/7.
            strand.append((.058*sin(a+t*1.1)*sin(pi*(t*.64+.36)),-.135-.059*t,.125+.055*cos(a+t*1.1)*sin(pi*(t*.64+.36))))
        part.tube(strand,[.0017,.0016,.0014,.0015,.0013,.001,.0006,.00011],hair2 if k%5 else hair3,4)
    for s in [-1,1]:
        for j in range(12):
            k=j/11
            strand=[(s*(.018+.024*k),.061-.011*k,.236-.006*k),
                    (s*(.057+.012*k),.034-.047*k,.229+.004*k),
                    (s*(.081-.028*k),.011-.066*k,.205+.02*k),
                    (s*(.085-.026*k),-.023-.056*k,.176+.029*k),
                    (s*(.072-.019*k),-.073-.013*k,.151+.029*k),
                    (s*.033,-.138,.118+.021*k)]
            part.tube(strand,[.0005,.001,.0014,.0019,.0023,.001],hair2 if j%7 else hair3,5)
        for j in range(4):
            part.tube([(s*.049,.066,.197),(s*.071,.054,.163),(s*(.065+j*.002),.061,.122),(s*.064,.048,.081),(s*(.053+j*.002),.052,.048-.009*j)], [.0028,.0034,.0024,.0018,.00012],hair2 if j==2 else hair,5)
    # Behind the ears the wet strands catch the light in clumps.
    for j in range(49):
        sign=-1 if j%2 else 1
        x=random.uniform(.016,.07)
        low=random.uniform(.01,.079)
        line=[(sign*x,-.072,.139),(sign*x*.98,-.078,.11),
              (sign*x*1.04,-.085,.075),(sign*x*1.06,-.076,.062),
              (sign*(x+.003),-.05,low),(sign*(x-.003),-.032,low-.015)]
        part.tube(line,[.0044,.0033,.0031,.0024,.0014,.00014],hair if j%6 else hair2,5)
    # 1990s open-back mono headset. Clipped microphone has a dark foam tip.
    for y in [-.021,-.008]:
        part.tube([(.102*sin(t*pi/22-pi/2),y,.133+.14*cos(t*pi/22-pi/2)) for t in range(23)],.0025,steel,6)
    part.tube([(.105*sin(t*pi/16-.98),-.013,.134+.14*cos(t*pi/16-.98)) for t in range(11)],(.006,.016),black,8)
    for side in [-1,1]:
        part.tube([(side*.085,-.013,.122),(side*.104,-.013,.122)],.041,foam,18)
        part.tube([(side*.102,-.013,.122),(side*.114,-.013,.122)],.037,black,18)
        part.tube([(side*.115,-.013,.122),(side*.119,-.013,.122)],.021,iron,14)
        part.block((side*.102,-.014,.165),(.014,.023,.058),black)
    part.tube([(.118,-.013,.117),(.119,.035,.089),(.105,.087,.07),(.076,.119,.061),(.049,.122,.062)],.0035,steel,8)
    part.orb((.044,.122,.062),(.017,.011,.011),foam)
    part.orb((.118,.006,.135),(.004,.004,.004),lacquer)
    part.finish()

def torso():
    p=Part("Spine")
    def knit_fold(k,a,q):
        folds=.0025*sin(12*a-.4*k)+.0017*sin(31*a+k*.64)+.001*sin(7*a+1.46*k)
        q.y+=folds*cos(a)
        q.x+=folds*sin(a)
        q.z+=.0034*sin(4*a-.39*k)
        return q
    # Ribbed waist, a forest cardigan, a pressed mint collar and steel name pin.
    p.loft([(-.034,0,.022,.154,.119),(.008,0,.017,.167,.123),(.055,0,.021,.175,.122),(.084,0,.018,.167,.125),(.093,0,.018,.17,.128),(.11,0,.02,.159,.115),(.127,0,.017,.163,.12),(.151,0,.016,.151,.113),(.174,0,.018,.156,.115),(.239,0,.016,.149,.113),(.27,0,.021,.157,.112),(.316,0,.023,.165,.121),(.372,0,.031,.178,.135),(.406,0,.031,.181,.129),(.461,0,.026,.19,.116),(.48,0,.029,.207,.108),(.504,0,.033,.203,.102),(.519,0,.037,.191,.094),(.534,0,.036,.156,.085),(.552,0,.036,.10,.065),(.555,0,.036,.059,.053)],navy,38,knit_fold)
    p.loft([(.488,0,.042,.074,.074),(.53,0,.042,.067,.068),(.56,0,.05,.054,.059),(.58,0,.052,.046,.054),(.605,0,.054,.044,.052),(.642,0,.061,.044,.05),(.684,0,.057,.052,.05)],skin,18)
    p.loft([(.531,0,.044,.077,.069),(.561,0,.048,.071,.067),(.576,0,.051,.063,.061)],teal,24)
    p.patch([(-.071,.106,.551),(-.072,.156,.424),(.002,.168,.342),(.073,.155,.425),(.069,.106,.551)],teal)
    p.tube([(0,.17,.339),(0,.157,.44),(0,.117,.538)],.008,mint,6)
    for side in [-1,1]:
        p.patch([(side*.051,.095,.573),(side*.013,.127,.519),(side*.066,.148,.469),(side*.108,.116,.533)],mint)
        p.tube([(side*.101,.114,.537),(side*.066,.149,.465),(side*.007,.173,.34),(side*.005,.138,.199),(side*.005,.156,.056)],.011,knit,7)
        p.tube([(side*.172,.087,.512),(side*.111,.091,.536),(side*.085,.087,.54)],.014,teal,8)
        p.orb((side*.11,.104,.538),(.008,.008,.008),gold)
        p.tube([(side*.121,.132,.218),(side*.102,.143,.195),(side*.068,.148,.177)],.007,knit)
    p.tube([(-.144,-.026,.494),(-.09,-.058,.512),(0,-.066,.512),(.09,-.057,.511),(.147,-.027,.495)],.0037,trim)
    for i in range(5):
        z=.054+.068*i
        p.tube([(0,.147,z),(0,.153,z)],.008,gold,10)
    p.block((-.113,.142,.421),(.085,.009,.035),gold,spin(.29,'Z'))
    p.block((-.113,.15,.424),(.071,.004,.018),linen,spin(.29,'Z'))
    p.block((-.113,.153,.424),(.053,.004,.004),iron,spin(.29,'Z'))
    # Keys on a worn nylon loop.
    p.tube([(.089,.138,.453),(.101,.148,.401),(.098,.147,.361)],.003,black)
    p.tube([(.098+.012*sin(i*pi/6),.151,.351+.012*cos(i*pi/6)) for i in range(13)],.0014,steel,6)
    p.block((.095,.152,.327),(.006,.003,.036),gold)
    p.block((.102,.152,.314),(.012,.004,.01),gold)
    p.finish()

def sleeve(side):
    suffix="R" if side>0 else "L"
    def wrinkle(j,a):
        return 1.+.047*sin(9.*a+j*.49)+.021*cos(17*a-j*.7)
    p=Part('Upper'+suffix)
    p.orb((0,.012,0),(.065,.067,.066),navy,18,12)
    p.tube([(0,y,0) for y in [.012,.063,.12,.164,.182,.198,.22,.231,.246,.267,.28,.293]],
           [.066,.069,.062,.057,.059,.057,.055,.061,.059,.058,.054,.051],navy,18,wrinkle)
    p.tube([(0,.078,0),(0,.093,0)],.069,knit,16)
    p.tube([(0,.084,0),(0,.088,0)],.0695,trim,16)
    # County shield. A sun behind two mountain ridges.
    p.orb((side*.068,.112,0),(.006,.03,.028),gold,14,8)
    p.orb((side*.073,.112,0),(.004,.025,.022),knit,14,8)
    p.orb((side*.076,.103,.006),(.002,.008,.008),amber,10,6)
    p.patch([(side*.078,.105,-.012),(side*.078,.125,-.012),(side*.078,.12,.014)],mint)
    p.finish()
    p=Part('Fore'+suffix)
    p.orb((0,0,0),(.051,.054,.053),navy,16,10)
    p.tube([(0,y,0) for y in [0,.021,.046,.063,.079,.106,.127,.145,.161,.171,.194,.198,.22]],
           [.051,.053,.058,.052,.054,.048,.046,.049,.043,.047,.041,.043,.034],navy,16,wrinkle)
    p.tube([(0,.197,0),(0,.226,0)],.04,knit,14,wrinkle)
    p.tube([(0,.219,0),(0,.239,0)],.035,mint,16)
    p.tube([(0,.226,0),(0,.256,0)],.026,skin,12)
    if side<0:
        p.tube([(0,.228,0),(0,.243,0)],.034,leather,14)
        p.orb((0,.235,.032),(.014,.014,.005),gold,12,6)
        p.orb((0,.235,.036),(.012,.012,.002),linen,12,6)
    p.finish()
    p=Part('Hand'+suffix)
    p.orb((0,.011,.001),(.027,.03,.02),skin,14,10)
    p.tube([(0,.0,0),(0,.043,.004),(0,.083,.007),(0,.095,.007)],
           [(.02,.026),(.026,.041),(.021,.04),(.016,.035)],pallor,14)
    for j in range(4):
        x=side*(-.027+.018*j)
        l=[.079,.092,.083,.066][j]
        r=.0098-j*.00045
        z=.009-.002*abs(1.5-j)
        base=.091-j*.002
        f=side*(-.006+.004*j)
        p.tube([(x,base-.014,z),(x,base,z+.005),(x+f*.4,base+.4*l,z),(x+f*.61,base+.59*l,z-.007),(x+f*.81,base+.78*l,z-.012),(x+f,base+.94*l,z-.023),(x+f,base+l,z-.026)],
               [r*1.18,r,r*.94,r*.89,r*.87,r*.71,r*.43],pallor,8)
        p.orb((x+f,base+.896*l,z-.014),(.005,.008,.0027),skin,8,5,spin(-.6,'X'))
        if side<0 and j==2:
            p.tube([(x,base+.009,z+.006),(x,base+.016,z+.005)],r*1.13,gold,10)
    p.tube([(-side*.017,.032,-.009),(-side*.043,.048,-.014),(-side*.057,.067,-.017),(-side*.061,.09,-.027),(-side*.059,.103,-.029)],
           [.014,.015,.013,.009,.005],skin,9)
    p.finish()

def lower():
    p=Part("Base")
    # Weighted star base and rubbed black casters.
    p.tube([(0,0,.054),(0,0,.114),(0,0,.296)], [.057,.062,.045],iron,14)
    p.tube([(0,0,.264),(0,0,.451)],.036,steel,16)
    for i in range(5):
        a = 2*pi*i/5+.24
        p.tube([(0,0,.137),(.23*sin(a),.23*cos(a),.087),(.305*sin(a),.305*cos(a),.079)], [.035,.026,.024],iron,8)
        p.tube([(.305*sin(a),.305*cos(a),.08),(.305*sin(a),.305*cos(a),.043)],.014,black)
        p.orb((.305*sin(a),.305*cos(a),.037),(.031,.036,.036),foam)
    p.orb((0,0,.429),(.268,.249,.061),iron,20,8)
    p.orb((0,0,.469),(.267,.25,.065),webbing,24,10)
    p.tube([(0,-.21,.408),(0,-.25,.442),(0,-.275,.582),(0,-.29,.808)],.032,iron,10)
    p.orb((0,-.266,.811),(.228,.069,.177),webbing,22,12,spin(.147,'X'))
    for s in [-1,1]:
        p.tube([(s*.12,.01,.55),(s*.114,.237,.551),(s*.105,.39,.512),(s*.087,.435,.472)], [.108,.095,.081,.071],coal,14)
        p.tube([(s*.087,.435,.495),(s*.09,.42,.396),(s*.103,.4,.333),(s*.114,.38,.141),(s*.115,.38,.106)], [.08,.074,.074,.061,.063],coal,14)
        p.tube([(s*.114,.382,.104),(s*.117,.37,.087)],.064,knit,14)
        p.orb((s*.112,.424,.062),(.062,.137,.062),leather)
        p.orb((s*.112,.436,.025),(.064,.142,.024),black)
    # A damp raincoat has been thrown over the back, its empty sleeve just off the floor.
    def coat(k,a,q):
        q.x+=.013*sin(k*.51+a*4.)
        q.y+=.011*cos(k*.32+a*11.)+.0042*sin(a*23.)-.034
        q.z+=.021*cos(a*3.+k*.52)*(.7 if k<5 else .25)
        return q
    p.loft([(.466,0,-.339,.201,.028),(.512,0,-.34,.206,.031),(.582,-.006,-.337,.208,.036),(.683,0,-.333,.197,.048),(.777,0,-.321,.22,.058),(.871,0,-.30,.228,.068),(.946,.01,-.278,.225,.068),(.995,.016,-.259,.211,.051),(1.012,.009,-.25,.184,.036)],amber,32,coat)
    for i in range(3):
        a=.539+i*.208
        p.tube([(-.18,-.397,a),(-.09,-.417,a+.004),(0,-.417,a+.001),(.14,-.395,a-.007),(.192,-.364,a+.01)],.003,hem)
    for s in [-1,1]:
        p.tube([(s*.188,-.264,.955),(s*.239,-.266,.859),(s*.257,-.255,.689),(s*.274,-.245,.461),(s*.244,-.221,.295)],
               [.063,.064,.059,.056,.049],amber,14)
        p.tube([(s*.256,-.235,.369),(s*.25,-.229,.333)],.055,stripe,14)
        p.tube([(s*.244,-.221,.291),(s*.242,-.219,.273)],.049,hem,14)
    def stripe_ring(t):
        return [(-.205,-.38,.773+t),(-.155,-.418,.766+t),(-.092,-.428,.758+t),(-.024,-.427,.766+t),(.039,-.429,.76+t),(.117,-.415,.777+t),(.178,-.403,.782+t),(.206,-.377,.779+t)]
    p.stitch([stripe_ring(.014),stripe_ring(-.014)],stripe,cap=False,close=False)
    p.finish()

lower()
torso()
face()
sleeve(-1)
sleeve(1)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT),export_format='GLB',export_yup=True,
    export_animations=False,export_materials='EXPORT',export_texcoords=False,
    export_normals=True,export_tangents=False,export_apply=True,export_cameras=False,export_lights=False)
print('Wrote',OUTPUT)
