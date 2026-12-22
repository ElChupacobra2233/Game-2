"""The dispatcher's armless service swivel, modelled in metres.

Run python3 tools/station/task_chair.py with bpy, numpy and mitsuba installed.
Coordinates follow the Godot room. The seat points towards negative Z.
"""
from math import pi,sin,cos,sqrt,exp,copysign
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector as V, Matrix
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
from settle import settle

OUT=Path(__file__).resolve().parents[2]/"game/world/task_chair.glb"
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
paint=bpy.data.materials.new("CountySeat")
paint.use_nodes=True
paint.use_backface_culling=False
# kind 0 plastic, 1 chrome, 2 vinyl, 3 edge piping, 4 leather repair, 5 tyre.
nylon=("383938",0,.61)
panel=("3d4141",0,.45)
vent=("17191a",0,.73)
steel=("9b9d98",1,.42)
bright=("c3c1ac",1,.285)
aged=("776656",1,.46)
brass=("a9824f",1,.43)
hide=("475d5a",2,.36)
welt=("3a4843",3,.46)
seam=("142525",3,.73)
edge=("998265",3,.61)
patch=("413f37",4,.51)
rubber=("262725",5,.68)


def unit(t,power):
    return copysign(abs(t)**power,t)


def ellipse(a,roundness=.5):
    return unit(sin(a),roundness),unit(cos(a),roundness)


def rr(x,z,r):
    result=[]
    for i in range(4):
        angle=.5*pi*i
        sx=1 if i<2 else -1
        sz=1 if i in (0,3) else -1
        for j in range(4):
            a=angle+j*pi/6
            result.append(((x-r)*sx+r*sin(a),(z-r)*sz+r*cos(a)))
    return result


class Piece:
    def __init__(self,name):
        self.name=name
        self.pts=[]
        self.faces=[]
        self.finishes=[]
        self.smooth=[]

    def face(self,vertices,style,soft=True):
        self.faces.append(vertices)
        self.finishes.append(style)
        self.smooth.append(soft)

    def skin(self,rings,style,end=True):
        n=len(rings[0])
        start=len(self.pts)
        self.pts.extend(V(p) for row in rings for p in row)
        for j in range(len(rings)-1):
            for i in range(n):
                a=start+j*n+i
                b=start+j*n+(i+1)%n
                self.face((a,b,b+n,a+n),style)
        if end:
            self.face(tuple(range(start+n-1,start-1,-1)),style,False)
            self.face(tuple(range(len(self.pts)-n,len(self.pts))),style,False)

    def lathe(self,center,profile,style,n=16,axis="Y"):
        rings=[]
        for h,r in profile:
            row=[]
            for i in range(n):
                a=2*pi*i/n
                x,z=r*sin(a),r*cos(a)
                offset=(x,h,z) if axis=="Y" else ((h,x,z) if axis=="X" else (x,z,h))
                row.append(V(center)+V(offset))
            rings.append(row)
        self.skin(rings,style)

    def box(self,center,extent,style,r=.004,rotation=None):
        # Thin rounded bevels keep the hardware legible in the doorway.
        x,y,z=(e*.5 for e in extent)
        r=min(r,.83*x,.83*y,.83*z)
        rings=[]
        for h,d in [(-y,.8),(-y+.23*r,.26),(-y+r,0),(y-r,0),(y-.23*r,.26),(y,.8)]:
            row=[]
            for px,pz in rr(x-r*d,z-r*d,r*(1.-d)):
                q=V((px,h,pz))
                row.append(V(center)+(rotation@q if rotation else q))
            rings.append(row)
        self.skin(rings,style)

    def tube(self,points,thickness,style,n=6,loop=False):
        pts=[V(p) for p in points]
        rings=[]
        for i,p in enumerate(pts):
            f=pts[(i+1)%len(pts)] if loop or i+1<len(pts) else p
            b=pts[i-1] if loop or i else p
            t=(f-b).normalized()
            if i==0:
                x=t.cross(V((1,0,0)) if abs(t.x)<.73 else V((0,1,0))).normalized()
            x=(x-t*t.dot(x)).normalized()
            y=t.cross(x)
            r=thickness[i] if isinstance(thickness,list) else thickness
            rings.append([p+r*(x*cos(2*pi*k/n)+y*sin(2*pi*k/n)) for k in range(n)])
        self.skin(rings+[rings[0]] if loop else rings,style,not loop)

    def finish(self):
        m=bpy.data.meshes.new(self.name)
        m.from_pydata([(p.x,-p.z,p.y) for p in self.pts],[],self.faces)
        m.materials.append(paint)
        m.uv_layers.new(name="Finish")
        m.color_attributes.new(name="Pigment",type="FLOAT_COLOR",domain="CORNER")
        colors=m.color_attributes["Pigment"].data
        uv=m.uv_layers["Finish"].data
        for face,(hex,kind,rough),smooth in zip(m.polygons,self.finishes,self.smooth):
            tone=tuple(c/255. for c in bytes.fromhex(hex))+(1.,)
            face.use_smooth=smooth
            for loop in face.loop_indices:
                uv[loop].uv=(kind+.125,1.-rough)
                colors[loop].color=tone
        # Shells are also drawn from underneath when looking through the
        # caster arches. Make their exposed faces consistent after export.
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
        bm.to_mesh(m)
        bm.free()
        m.update()
        bpy.context.collection.objects.link(bpy.data.objects.new(self.name,m))


def star():
    p=Piece("Base")
    p.lathe((0,0,0),[(.062,.046),(.065,.057),(.077,.071),(.112,.074),
                        (.124,.07),(.147,.057),(.15,.05)],panel,32)
    p.lathe((0,0,0),[(.071,.048),(.076,.052),(.083,.053)],steel)
    p.lathe((0,0,0),[(.149,.044),(.248,.043),(.283,.043)],vent)
    for k in range(7):
        p.lathe((0,.156+.013*k,0),[(-.003,.043),(.002,.049),(.004,.049),(.009,.043)],nylon,22)
    p.lathe((0,0,0),[(.238,.038),(.243,.039),(.289,.039),(.295,.036)],panel,26)
    p.lathe((0,0,0),[(.294,.031),(.39,.031)],bright,26)
    p.lathe((0,0,0),[(.287,.037),(.29,.041),(.296,.041),(.299,.037)],nylon,22)
    for i in range(5):
        M=Matrix.Rotation(2*pi*i/5+.17,3,"Y")
        sections=[]
        for z,y,rx,ry in [(.034,.121,.039,.026),(.076,.114,.033,.025),(.164,.10,.026,.021),
                          (.243,.09,.021,.016),(.278,.089,.02,.017),(.296,.089,.018,.016),
                          (.307,.089,.012,.014),(.311,.089,.004,.008)]:
            sections.append([M@V((x,y+h,z)) for x,h in rr(rx,ry,min(rx,ry)*.32)])
        p.skin(sections,panel)
        for side in [-1,1]:
            p.tube([M@V((side*w,y,z)) for w,y,z in [
                (.026,.137,.077),(.021,.121,.16),(.016,.106,.241),(.013,.105,.284)]],.00165,aged,5)
        p.lathe(M@V((0,0,.287)),[(.053,.009),(.066,.009),(.073,.019),(.092,.018)],nylon)
        p.lathe(M@V((0,0,.287)),[(.056,.01),(.068,.01)],steel)
    p.finish()


def caster():
    # Trail the axle twenty-four millimetres behind the vertical pin.
    p=Piece("Caster")
    p.lathe((0,0,0),[(.038,.012),(.043,.021),(.051,.021),(.057,.017)],nylon,16)
    p.box((0,.034,.012),(.013,.042,.052),panel,.004,Matrix.Rotation(.45,3,"X"))
    for side in [-1,1]:
        p.lathe((0,.027,.024),[(side*x,r) for x,r in [(.006,.024),(.009,.027),(.022,.027),(.025,.025)]],rubber,20,"X")
        p.lathe((side*.025,.027,.024),[(0,.019),(side*.002,.017)],panel,16,"X")
        p.lathe((side*.027,.027,.024),[(0,.008),(side*.001,.007)],aged,12,"X")
        p.lathe((side*.028,.027,.024),[(0,.004),(side*.001,.004)],vent,8,"X")
    p.finish()


def bottom():
    p=Piece("Seat")
    p.box((0,.383,.031),(.164,.057,.202),nylon,.011)
    p.box((0,.406,.02),(.32,.021,.284),panel,.008)
    p.lathe((0,.371,.119),[(-.02,.029),(0,.032),(.024,.03)],vent)
    # Gas lift paddle and clearance bolts.
    p.tube([(.044,.379,.004),(.123,.378,.006),(.188,.36,.011),(.251,.36,.014)],.007,steel,10)
    p.box((.248,.36,.011),(.061,.021,.059),nylon,.009,Matrix.Rotation(-.11,3,"Y"))
    for k in range(4):
        p.box((.242,.35,-.008+k*.011),(.042,.003,.004),panel,.001)
    for x in [-.138,.138]:
        for z in [-.094,.116]:
            p.lathe((x,.398,z),[(-.008,.009),(-.006,.01),(.003,.01)],steel,10)
    pan=[]
    for y,s in [(.399,.694),(.419,.89),(.429,.949),(.441,.966),(.447,.954)]:
        pan.append([V((x*.255*s,y,z*.23*s)) for x,z in (ellipse(2*pi*i/56,.55) for i in range(56))])
    p.skin(pan,nylon)
    def pillow(s,y,a):
        u,v=ellipse(a,.575)
        x=.252*s*u*(1.-.043*v)
        z=.232*s*v-.008
        # A low saddle, two stitched valleys and worn wrinkled front.
        pleat=exp(-((abs(x)-.154)/.009)**2)
        front=exp(-((z+.211)/.027)**2)
        crease=sin(39*a+.3)+.4*sin(61*a-.5)
        y+=.012*(x/.249)**2-.008*(z/.23)**2
        y-=.0013*front*crease+.0057*pleat*min(1.,max(0.,(y-.455)/.024))
        y+=.00089*sin(14*a+y*165)*s
        return V((x,y,z))
    rings=[]
    for y,s in [(.432,.916),(.439,.977),(.448,.995),(.46,1.),(.469,.995),(.481,.977),
                (.488,.948),(.495,.893),(.499,.81),(.501,.73),(.501,.67),(.5,.616),
                (.495,.583),(.496,.551),(.492,.49),(.49,.39),(.489,.29),(.487,.17),(.487,.078)]:
        rings.append([pillow(s,y,2*pi*k/80) for k in range(80)])
    p.skin(rings,hide)
    p.tube(rings[3],.00289,welt,7,True)
    p.tube(rings[5],.0011,seam,5,True)
    p.finish()


def back():
    p=Piece("Back")
    # Bent spring steel holding the floating back pad.
    rows=[]
    for y,z in [(.378,.124),(.38,.208),(.397,.246),(.423,.26),
                 (.504,.275),(.602,.281),(.727,.309),(.806,.321)]:
        rows.append([V((x,y,z+d)) for x,d in rr(.041,.012,.005)])
    p.skin(rows,nylon)
    for side in [-1.,1.]:
        p.tube([(side*.034,y,z) for y,z in [(.434,.273),(.507,.288),(.6,.294),(.735,.324)]],.0026,aged,6)
    p.lathe((.042,.551,.273),[(0,.008),(.022,.008),(.026,.026),(.048,.026),(.051,.021)],panel,20,"X")
    p.lathe((.093,.551,.273),[(0,.017),(.002,.016)],rubber,16,"X")
    for i in range(14):
        a=2*pi*i/14
        p.tube([(.068,.551+.026*sin(a),.273+.026*cos(a)),(.088,.551+.026*sin(a),.273+.026*cos(a))],.0015,vent,5)
    def pad(s,depth,a):
        u,v=ellipse(a,.56)
        x=.227*s*u*(1.-.024*v)
        y=.793+.153*s*v
        groove=exp(-((abs(x)-.132)/.006)**2)
        z=.268+depth+.138*(y-.793)-.051*(x/.227)**2
        z+=.00128*sin(a*23.8+depth*83.)*s+.0034*groove
        return V((x,y,z))
    plates=[]
    for z,s in [(.008,.957),(.031,.981),(.042,.966),(.051,.924),(.056,.854),(.058,.685),(.06,.51),(.062,.255),(.063,.082)]:
        plates.append([pad(s,z,k*2*pi/60) for k in range(60)])
    p.skin(plates,panel)
    rings=[]
    for z,s in [(.021,.96),(.015,.988),(.006,1.),(-.009,1.),(-.023,.978),
                 (-.031,.945),(-.038,.885),(-.042,.805),(-.044,.721),
                 (-.043,.636),(-.041,.577),(-.043,.505),(-.048,.401),(-.05,.289),
                 (-.051,.175),(-.052,.068)]:
        rings.append([pad(s,z,k*2*pi/72) for k in range(72)])
    p.skin(rings,hide)
    p.tube(rings[2],.003,welt,7,True)
    p.tube(rings[4],.0011,seam,5,True)
    for side in [-1.,1.]:
        p.lathe((side*.144,.812,.303),[(0,.011),(.007,.011),(.01,.009)],vent,12,"Z")
        p.lathe((side*.144,.812,.311),[(0,.006),(.003,.005)],steel,9,"Z")
        p.box((side*.144,.812,.314),(.007,.0012,.0012),vent,.0002)
    # Worn adhesive repair wrapping the left seam. A few bright stitches
    # survive at its ends rather than running around all the upholstery.
    for k in range(12):
        a=-1.02+.028*k
        p.tube([pad(1.011,.005,a),pad(1.011,.005,a+.013)],.00079,edge,5)
    tape=[]
    for k in range(10):
        angle=-1.281+.036*k
        tape.append([pad(s,d,angle) for s,d in [(.94,.056),(.983,.041),(1.008,.025),
                     (1.011,.006),(1.012,-.012),(.986,-.025),(.948,-.034),(.90,-.04)]])
    # One sheet, so that all of it agrees on which side is out.
    start,wide=len(p.pts),len(tape[0])
    p.pts.extend(q for row in tape for q in row)
    for j in range(len(tape)-1):
        for k in range(wide-1):
            a=start+j*wide+k
            p.face([a,a+wide,a+wide+1,a+1],patch)
    p.finish()


def export(path):
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_animations=False,export_vertex_color="ACTIVE",export_materials='EXPORT',export_texcoords=True,
        export_normals=True,export_tangents=False,export_apply=True,export_cameras=False,export_lights=False)
    print("Wrote",path)


if __name__ == "__main__":
    star()
    caster()
    bottom()
    back()
    export(OUT)
    settle(OUT,stands={"Caster":[(sin(a)*.287,0,cos(a)*.287) for a in (2*pi*i/5+.17 for i in range(5))]})
