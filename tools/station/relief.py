"""Model the night relief in Blender, all dimensions in metres.
Regenerate with blender -b --factory-startup -t 2 --python tools/station/relief.py

Geometry is authored with +Y forward. glTF converts this to Godot's -Z forward.
The vertex groups are separate rigid meshes because their pivots and the
two-bone solve follow the clock in game/world/relief.gd, including after load.
"""
from math import cos,sin,pi,exp,sqrt,asin,ceil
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

finishes={}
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
    # Godot stores vertex colours without a colour-space conversion. Pack
    # sRGB so the darkest fabrics have the full available tonal resolution.
    def display(c):
        return c*12.92 if c<=.0031308 else 1.055*c**(1./2.4)-.055
    finishes[mat]=(tuple(display(c) for c in rgb[:3])+(1.,),rough,metal)
    mat.use_backface_culling = False
    return mat

skin = paint("Wax","af967f",.7)
pallor = paint("Clay","c4b297",.65)
cavity = paint("Hollow","675450",.71)
eye = paint("Carbon","090b0b",.38)
lens = paint("Return","cdceae",.22)
red = paint("BloodlessLip","77504b",.62)
root = paint("Root","221913",.86)
gap = paint("Seam","211615",.83)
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

body=paint("Relief","ffffff")

def finish_key(material,node):
    if material in (navy,knit,trim,teal,mint,linen,coal,webbing):
        return 0
    if material in (hair,hair2,hair3,root):
        return 1
    if material in (skin,pallor):
        return 2 if node=="Head" else 3
    if material in (black,foam,gap):
        return 4
    if material==red:
        return 5
    return 6

class Part:
    def __init__(self, name):
        self.name = name
        self.v = []
        self.f = []
        self.mats = []
        self.face_material = []
        self.smooth = []
        self.uv = []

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

    def contour(self,material,cell=.00124,budget=4200):
        # Blend sculpted volumes before adding the nails and jewellery.
        # Remeshing only these small moving parts keeps the silhouette of
        # the fingers but removes seams between the palm and the knuckles.
        mesh=bpy.data.meshes.new('Contour')
        mesh.from_pydata(self.v,[],self.f)
        obj=bpy.data.objects.new('Contour',mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active=obj
        mesh.remesh_voxel_size=cell
        mesh.use_remesh_preserve_volume=True
        bpy.ops.object.voxel_remesh()
        smooth=obj.modifiers.new('Palm','SMOOTH')
        smooth.factor=.77
        smooth.iterations=6
        reduce=obj.modifiers.new('Cut','DECIMATE')
        reduce.ratio=min(1.,.5*budget/len(obj.data.polygons))
        reduce.use_collapse_triangulate=True
        final=obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        self.v=[v.co.copy() for v in final.vertices]
        self.f=[list(f.vertices) for f in final.polygons]
        self.mats=[material]
        self.face_material=[0]*len(self.f)
        self.smooth=[True]*len(self.f)
        bpy.data.objects.remove(obj,do_unlink=True)

    def finish(self):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        if self.uv:
            assert len(self.uv)==len(self.v)
            coords=mesh.uv_layers.new(name='Sewn panels')
            for loop in mesh.loops:
                x,y=self.uv[loop.vertex_index]
                coords.data[loop.index].uv=(x/1024,1.-y/1536)
            mesh.materials.append(amber)
            for row,smooth in zip(mesh.polygons,self.smooth):
                row.use_smooth=smooth
        else:
            # One draw per rigid part. A separate emissive surface keeps
            # the eyes independently controllable during the turn.
            mesh.materials.append(body)
            if lens in self.mats:
                mesh.materials.append(lens)
            # Blender reallocates loop data when a new layer is added.
            # Resolve both after allocation to avoid stale references.
            mesh.uv_layers.new(name="Finish")
            mesh.color_attributes.new(name="Pigment",type="FLOAT_COLOR",domain="CORNER")
            data=mesh.color_attributes["Pigment"]
            coords=mesh.uv_layers["Finish"]
            packed=[]
            for m in self.mats:
                tint,rough,metal=finishes[m]
                packed.append((tint,(finish_key(m,self.name)+.125+metal*.5,1.-rough)))
            for row,mi,smooth in zip(mesh.polygons,self.face_material,self.smooth):
                row.material_index=int(self.mats[mi]==lens)
                row.use_smooth=smooth
                tint,finish=packed[mi]
                for loop in row.loop_indices:
                    coords.data[loop].uv=finish
                    data.data[loop].color=tint
        mesh.update()
        obj=bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        return obj

def spin(angle,axis):
    return Matrix.Rotation(angle,3,axis)

def arc(c,r,a0,a1,count=16):
    return [(c[0]+r[0]*sin(a0+(a1-a0)*k/count),c[1]+r[1]*cos(a0+(a1-a0)*k/count),c[2]) for k in range(count+1)]

def section(rows,height):
    # Interpolate the centre and both radii without rounding over the
    # bridge of the nose or the break where the jaw meets the neck.
    for k,p in enumerate(rows[:-1]):
        q=rows[k+1]
        if height<=q[0]:
            u=max(0.,(height-p[0])/(q[0]-p[0]))
            near=rows[max(0,k-1)]
            far=rows[min(len(rows)-1,k+2)]
            def coordinate(i):
                d1=(q[i]-near[i])*(q[0]-p[0])/(q[0]-near[0])
                d2=(far[i]-p[i])*(q[0]-p[0])/(far[0]-p[0])
                return p[i]+(q[i]-p[i])*(3.-2.*u)*u*u+u*(1.-u)*((1.-u)*d1-u*d2)
            return [height]+[coordinate(i) for i in range(1,5)]
    return rows[-1]

def sample_curve(anchors,steps=3):
    points=[V(a) for a in anchors]
    line=[]
    for j,a in enumerate(points[:-1]):
        b=points[j+1]
        c=points[max(0,j-1)]
        d=points[min(j+2,len(points)-1)]
        for k in range(steps):
            t=k/steps
            line.append(a+(b-a)*t*t*(3.-2.*t)+.5*t*(1.-t)*((b-c)*(1.-t)-(d-a)*t))
    return line+[points[-1]]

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
    def shape(row,angle):
        z,cx,cy,rx,ry=row
        curve=cos(angle)
        x=cx+rx*sin(angle)
        y=cy+ry*curve
        if curve<=0:
            return V((x,y,z))
        def weight(h,v,w,d):
            return exp(-(((abs(x)-h)/w)**2+((z-v)/d)**2))
        # Malar arch, temporal hollow, orbital rim and nasal cartilage.
        y+=curve*(
            .0078*weight(.041,.106,.022,.012)
           -.0082*weight(.031,.13,.023,.013)
           -.0016*weight(.021,.115,.019,.0055)
           +.0057*weight(.03,.149,.028,.007)
           -.0041*weight(.058,.141,.011,.022)
           +.0167*weight(.0,.121,.0102,.025)
           +.0194*weight(.0,.098,.013,.0107)
           +.0071*weight(.013,.093,.0055,.0054)
           -.0026*weight(.018,.094,.0036,.0067)
           +.0056*weight(.011,.068,.019,.012)
           +.0013*weight(.004,.080,.0028,.008)
           -.0023*weight(.02+(.09-z)*.49,.076,.003,.019)
           -.0019*weight(.0,.049,.027,.0049)
           +.0028*weight(.0,.036,.023,.008)
           -.005*weight(.049,.075,.014,.026))
        y+=.0014*sin(z*46.+x*61.)*curve
        return V((x,y,z))

    def surface(x,z,offset=0.):
        row=section(jaw,z)
        angle=asin(min(.999,max(-.999,(x-row[1])/row[3])))
        return shape(row,angle)+V((0,offset,0))

    depths=[]
    for j,lo in enumerate(jaw[:-1]):
        hi=jaw[j+1][0]
        count=ceil((hi-lo[0])/(.0032 if .046<hi<.159 else .009))
        depths.extend(section(jaw,lo[0]+(hi-lo[0])*n/count) for n in range(count))
    depths.append(jaw[-1])
    angles=[i*2*pi/84 for i in range(84)]
    part.stitch([[shape(row,a-.38*sin(a)) for a in angles] for row in depths],pallor)

    for side in [-1,1]:
        # A pair of nostrils worked into the underside of the same surface.
        rim=[]
        for k in range(10):
            u=k/9.
            rim.append(surface(side*(.0052+.0089*u),.0906+.0012*sin(pi*u)+.0014*u,.00056))
        part.tube(rim,[.00021+.00117*sin(pi*k/9.) for k in range(10)],gap,5)
        part.orb((side*.071,-.002,.11),(.012,.018,.031),skin,12,9)
        part.orb((side*.079,.002,.114),(.006,.011,.019),red)
        part.orb((side*.078,.001,.085),(.0045,.0045,.0045),gold)
        # The eyes sit just proud of the orbits. The upper and lower eyelids
        # return to the skull separately, leaving a very narrow dark seam.
        lids=[]
        for j in range(9):
            v=j/4.-1.
            row=[]
            for k in range(21):
                u=k/10.-1.
                opening=max(0,1.-u*u)**.79
                x=side*(.032+.0174*u)
                z=.128+.0012*u+(.0071*v+.00145+.00053*side)*opening
                y=.0134*opening*(1.-.49*v*v)+.0005
                row.append(surface(x,z,y))
            lids.append(row)
        part.stitch(lids if side>0 else lids[::-1],eye,cap=False,close=False)
        for direction in [-1,1]:
            edge=lids[0 if direction<0 else -1]
            rings=[]
            for j in range(4):
                v=j/3.
                rim=[]
                for k,inner in enumerate(edge):
                    fullness=sin(pi*k/20.)
                    z=inner.z+direction*v*(.001+.005*fullness)
                    outer=surface(inner.x,z,.00048)
                    outer.y+=(inner.y-outer.y)*(1.-v)+.0014*fullness*sin(pi*v)
                    rim.append(outer)
                rings.append(rim)
            part.stitch(rings if side*direction>0 else rings[::-1],pallor,cap=False,close=False)
            part.tube(edge,[.00021+.00083*sin(k*pi/20) for k in range(21)],cavity if direction<0 else root,5)
        glint=lids[4][10]+V((.0002,.00053,.00025))
        part.orb(glint,(.00239,.00079,.00244),lens,10,6)
        part.orb(glint+V((-.004,.0004,.0024)),(.00054,.00029,.00056),lens,6,4)
        brow=[]
        for j in range(13):
            u=j/12.
            brow.append(surface(side*(.012+.042*u),.143+.0053*sin(pi*u)+.00079*side,.00043))
        part.tube(brow,[.00029+.00177*sin(.24+pi*k/13.) for k in range(13)],hair,7)
        for j in range(11):
            part.tube([brow[j]+V((0.,0.,-.00034)),brow[j+1]+V((side*.002,.00013,.00162))],[.00037,.00005],hair2,4)

    # Thin dried lips. Both lips share the asymmetry of the jaw and meet
    # the cheek at their outside edges instead of hanging free in profile.
    slit=[]
    for direction in [-1,1]:
        rings=[]
        for j in range(5):
            v=j/4.
            rim=[]
            for k in range(27):
                u=k/13.-1.
                full=max(.0,1.-u*u)**.77
                peak=exp(-((abs(u)-.24)/.19)**2)
                x=.0298*u
                mid=.0642+.0031*u*u+.00102*u+.00057*sin(u*7.4)
                h=(.0038+.00133*peak-.0006*cos(u*pi)) if direction>0 else .005
                z=mid+direction*full*(.0011+h*v)
                bulge=full*(.00147*(1.-v)+.00206*sin(pi*v))
                rim.append(surface(x,z,.00038+bulge))
            rings.append(rim)
        slit.append(rings[0])
        part.stitch(rings if direction>0 else rings[::-1],red,cap=False,close=False)
    part.stitch(slit,gap,cap=False,close=False)
    # Damp hair swept back under the metal band. Crown parts asymmetrically.
    def bangs(k,a,p):
        drop=max(cos(a),0.)**1.4
        p.z += ((.123+.013*sin(a*4))*drop-.012*abs(sin(a)))*(1.-k/10.)**2
        p.z -= .0017*sin(17*a+3*k/10)
        p.y += .012*drop*(1.-k/10.)**2
        return p
    cut=[
        (.073,0,-.018,.073,.092),(.102,0,-.014,.082,.094),
        (.133,0,-.012,.085,.099),(.164,0,-.011,.088,.102),
        (.187,0,-.012,.086,.098),(.21,0,-.012,.083,.092),
        (.231,0,-.013,.071,.082),(.246,0,-.014,.057,.062),
        (.255,0,-.012,.041,.043),(.26,0,-.009,.021,.024),(.262,0,-.008,.002,.004)]
    part.loft(cut,hair,68,bangs)
    style=Random(419)
    for i in range(36):
        # Alternating clusters break up the silhouette where the wet hair
        # lifts from the forehead under the padded headband.
        angle=-1.36+2.72*(i+style.uniform(-.41,.41))/35
        taper=style.uniform(.59,1.15)
        sweep=style.uniform(.61,1.53)
        relief=style.uniform(-.00022,.00093)
        strand=[]
        for j,(z,cx,cy,rx,ry) in enumerate(cut[:8]):
            a=angle+.117*sin(.46*j+i*.07)+.029*j*sweep
            point=bangs(j,a,V((cx+(rx+relief)*sin(a),cy+(ry+relief)*cos(a),z)))
            if j==0:
                point.z-=.00071+.0057*(.5+.5*sin(i*5.6))**4
            strand.append(point)
        part.tube(strand,[taper*r for r in [.00015,.00053,.00073,.0008,.0009,.0008,.0005,.0002]],hair2 if i%7 else root,4)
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
    # Double steel bow and padded vinyl headband, with stepped earcups,
    # sliding brass pivots, a strain relief and a foam-covered microphone.
    def band(angle,y,rx,rz):
        return (rx*sin(angle),y,.133+rz*cos(angle))
    for y in [-.021,-.008]:
        part.tube([band(t*pi/32.-pi/2,y,.103,.141) for t in range(33)],.002,steel,7)
    part.tube([band(2.27*t/24.-1.135,-.013,.104,.141) for t in range(25)],(.0062,.0164),black,12)
    part.tube([band(2.22*t/24.-1.11,.0016,.104,.141) for t in range(25)],.00122,iron,6)
    for side in [-1,1]:
        def drum(x0,x1,r,material):
            part.tube([(side*x0,-.013,.122),(side*x1,-.013,.122)],r,material,28)
        part.tube([(side*x,-.013,.122) for x in [.080,.083,.091,.102,.106]],[.035,.041,.043,.042,.036],foam,32)
        drum(.097,.102,.0425,iron)
        drum(.101,.108,.041,black)
        drum(.107,.11,.038,steel)
        drum(.109,.117,.0375,black)
        drum(.117,.12,.026,iron)
        drum(.12,.122,.022,black)
        for j in range(-2,3):
            part.block((side*.122,-.013,.122+.005*j),(.002,.026-.003*abs(j),.0018),iron)
        part.block((side*.103,-.014,.17),(.012,.025,.044),black)
        part.block((side*.097,-.014,.189),(.013,.027,.021),iron,spin(.225*side,'Y'))
        for j in range(3):
            part.block((side*.101,.0006,.174+.006*j),(.009,.0012,.0027),steel)
        part.tube([(side*.106,-.013,.164),(side*.11,-.013,.164)],.005,gold,12)
        part.tube([(side*.109,-.013,.164),(side*.112,-.013,.164)],.0023,iron,10)
    part.tube([(-.103,-.016,.091),(-.103,-.016,.078),(-.104,-.016,.067)],[.0056,.0056,.0038],black,10)
    part.tube([(.116,-.014,.117),(.125,-.014,.117)],.012,iron,16)
    part.tube([(.124,-.014,.117),(.128,-.014,.117)],.008,black,14)
    boom=sample_curve([(.125,-.013,.117),(.125,.023,.098),(.113,.069,.074),(.096,.094,.064),(.071,.113,.059),(.046,.12,.061)],4)
    part.tube(boom,.00267,steel,10)
    part.tube(boom[:6],.0049,black,10)
    part.tube(boom[-5:],.0053,iron,10)
    part.orb((.044,.122,.062),(.017,.011,.011),foam,18,10)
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
    garment=[(-.034,0,.022,.154,.119),(.008,0,.017,.167,.123),(.055,0,.021,.175,.122),(.084,0,.018,.167,.125),(.093,0,.018,.17,.128),(.11,0,.02,.159,.115),(.127,0,.017,.163,.12),(.151,0,.016,.151,.113),(.174,0,.018,.156,.115),(.239,0,.016,.149,.113),(.27,0,.021,.157,.112),(.316,0,.023,.165,.121),(.372,0,.031,.178,.135),(.406,0,.031,.181,.129),(.461,0,.026,.19,.116),(.48,0,.029,.207,.108),(.504,0,.033,.203,.102),(.519,0,.037,.191,.094),(.534,0,.036,.156,.085),(.552,0,.036,.10,.065),(.555,0,.036,.059,.053)]
    p.loft(garment,navy,44,knit_fold)
    p.loft([(.488,0,.042,.074,.074),(.53,0,.042,.067,.068),(.56,0,.05,.054,.059),(.58,0,.052,.046,.054),(.605,0,.054,.044,.052),(.642,0,.061,.044,.05),(.684,0,.057,.052,.05)],skin,32)
    # Curved collar lying against the knit. The dark piping continues
    # around the neck where the wearer has turned completely away.
    p.loft([(.526,0,.044,.079,.07),(.537,0,.045,.076,.069),
            (.56,0,.048,.071,.067),(.575,0,.051,.063,.061),(.576,0,.051,.056,.059)],teal,36)
    p.tube(arc((0,.051,.575),(.063,.061),0,2*pi,36),.00175,mint,6)
    p.tube(arc((0,.044,.543),(.076,.07),.41,2*pi-.41,32),.0024,trim,6)

    def surface(x,z,pad=.005,side=1):
        _,cx,cy,rx,ry=section(garment,z)
        y=cy+side*(ry*sqrt(max(0.,1.-((x-cx)/rx)**2))+pad)
        return V((x,y,z))

    rows=[]
    for i in range(17):
        depth=.337+.206*i/16
        width=.007+.077*(i/16)**.925
        rows.append([surface(width*(j/4.-1.),depth,.006) for j in range(9)])
    p.stitch(rows,teal,cap=False,close=False)
    p.tube([r[4] for r in rows],.0039,mint,8)
    for depth in [.365,.409,.453,.497]:
        p.orb(surface(.0004,depth,.011),(.0043,.0019,.0043),linen,10,5)
    # Padded shoulder tabs follow the rise of the upper back. Find the
    # surface at each point rather than projecting straight across the arm.
    def top(x,y):
        lo,hi=.478,.555
        for j in range(11):
            z=(lo+hi)/2.
            _,cx,cy,rx,ry=section(garment,z)
            if ((x-cx)/rx)**2+((y-cy)/ry)**2<1.:
                lo=z
            else:
                hi=z
        return V((x,y,lo+.0055))

    for side in [-1,1]:
        # Rolled placket, sleeve tab, brass button and two small pockets.
        p.tube([surface(.006*side,.044+.292*i/18,.006) for i in range(19)]+
               [r[-1 if side>0 else 0] for r in rows],.0075,knit,8)
        shoulder=[]
        for i in range(13):
            x=.079+.0089*i
            w=.017-.003*max(0.,3-i)
            shoulder.append([top(side*x,.043+side*w*(k/3.-1.)) for k in range(7)])
        p.stitch(shoulder,teal,cap=False,close=False)
        edge=shoulder[0]+[r[-1] for r in shoulder[1:]]+shoulder[-1][-2::-1]+[r[0] for r in shoulder[-2::-1]]
        p.tube(edge,.002,knit,6)
        for k in [1,-2]:
            p.tube([r[k]+V((0,0,.00071)) for r in shoulder[1:-1]],.00058,trim,5)
        button=top(side*.097,.043)
        p.orb(button,(.008,.008,.0038),gold,12,6)
        p.orb(button+V((0,0,.0026)),(.004,.004,.0015),iron,8,4)
        p.tube([surface(side*(.066+.059*i/8.),.175+.042*(i/8.)**1.25,.005) for i in range(9)],.006,knit)
        # Folded lapels attach to the neck band and curl out at the tips.
        lapel=[]
        for i in range(11):
            t=i/10.
            inner=V((.011,.111,.573)).lerp(V((.064,.151,.476)),t)
            outer=V((.052,.080,.563)).lerp(V((.067,.149,.481)),t)
            outer.x+=.021*sin(pi*t)
            outer.y-=.004*sin(pi*t)
            line=[]
            for j in range(7):
                u=j/6.
                pt=inner.lerp(outer,u)
                pt.x*=side
                fold=max(.0,min(1.,(.565-pt.z)/.024))
                pt.y+=fold*max(0,surface(pt.x,min(.543,pt.z),.0165).y-pt.y)
                pt.y+=.004*sin(u*pi)
                line.append(pt)
            lapel.append(line if side<0 else line[::-1])
        p.stitch(lapel,mint,cap=False,close=False)
        p.tube([r[0] for r in lapel]+[r[-1] for r in lapel[::-1]],.0015,teal,6)
    p.tube([surface(-.148+.296*i/24,.505-.012*(i/12.-1.)**2,.004,-1) for i in range(25)],.0024,trim,6)
    for i in range(5):
        z=.054+.068*i
        p.orb(surface(0,z,.014),(.008,.003,.008),gold,10,5)
    # Laminated county pin with the lettering scored through. The whole
    # fitting follows the local normal at the left breast.
    pin=surface(-.1,.415,.009)
    orient=spin(.437,'Z')@spin(.21,'X')
    def plaque(delta,size,material):
        p.block(pin+orient@V(delta),size,material,orient)
    plaque((0,0,0),(.082,.008,.031),gold)
    plaque((0,.005,0),(.074,.004,.023),linen)
    for j in range(9):
        plaque((-.0275+.0069*j,.0073,.003),(.0039+.0007*sin(j*3.1),.0011,.006),iron)
    plaque((.004,.008,-.004),(.048,.0011,.0022),iron)
    plaque((0,.0085,.003),(.062,.001,.0017),sub)
    p.tube([surface(.09+.012*sin(pi*j/10.),.453-.097*j/10.,.007) for j in range(11)],.003,black)
    loop=surface(.09,.348,.012)
    p.tube([loop+V((.0117*sin(i*pi/10),0,.0117*cos(i*pi/10))) for i in range(21)],.00144,steel,6)
    for dx in [-1.,1.]:
        pivot=loop+V((dx*.004,0.,-.011))
        angle=spin(-.12*dx,'Y')
        p.block(pivot+angle@V((0,0,-.016)),(.006,.003,.032),gold,angle)
        p.block(pivot+angle@V((dx*.003,-.0004,-.027)),(.012,.004,.01),gold,angle)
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
        p.tube([(0,.231,0),(0,.246,0)],.035,leather,18)
        p.tube([(0,.239,.032),(0,.239,.038)],.014,gold,20)
        p.tube([(0,.239,.038),(0,.239,.039)],.012,linen,20)
        for k in range(12):
            angle=k*pi/6
            p.block((.0097*sin(angle),.239+.0097*cos(angle),.0392),(.0007,.002,.0004),iron,spin(-angle,'Z'))
        p.tube([(0,.239,.0395),(-.001,.246,.0395)],.00072,iron,5)
        p.tube([(0,.239,.0395),(.009,.237,.0395)],.00049,iron,5)
    p.finish()
    p=Part('Hand'+suffix)
    p.orb((0,.011,.001),(.027,.03,.02),skin,14,10)
    p.tube([(0,.0,0),(0,.019,-.001),(0,.043,.004),(0,.065,.006),(0,.082,.007),(0,.093,.007)],
           [(.02,.026),(.02,.034),(.024,.041),(.021,.042),(.019,.04),(.012,.034)],pallor,18)
    tips=[]
    for j in range(4):
        x=side*(-.027+.018*j)
        l=[.076,.088,.082,.065][j]
        r=.0098-j*.00045
        z=.009-.002*abs(1.5-j)
        base=.089+[0,.002,-.0005,-.005][j]
        f=side*(-.006+.0037*j)
        back=V((x,base-.007,z+.006))
        p.orb(back,(.009,.016,.0096),pallor,10,7)
        points=[(x,base-.014,z),(x,base,z+.006),
                (x+f*.24,base+.24*l,z+.005),(x+f*.49,base+.44*l,z+.001),
                (x+f*.54,base+.485*l,z+.0005),(x+f*.61,base+.601*l,z-.005),
                (x+f*.81,base+.78*l,z-.011),(x+f*.88,base+.821*l,z-.014),
                (x+f,base+.94*l,z-.021),(x+f,base+.99*l,z-.025),(x+f,base+l,z-.0267)]
        p.tube(points,[r*1.18,r*1.06,r*.92,r*.966,r*.958,r*.867,r*.86,r*.815,r*.718,r*.54,r*.185],pallor,10)
        tips.append((x+f,base+.923*l,z-.01379))
        if side<0 and j==2:
            ring=[(x,base+.009,z+.006),(x,base+.015,z+.005)]
    p.orb((-side*.027,.047,-.005),(.019,.027,.018),pallor,12,7,spin(-.45*side,'Z'))
    p.tube([(-side*.017,.032,-.009),(-side*.043,.048,-.014),(-side*.054,.065,-.017),
            (-side*.055,.07,-.018),(-side*.06,.089,-.027),(-side*.059,.099,-.029),(-side*.057,.103,-.029)],
           [.014,.015,.012,.013,.011,.008,.003],pallor,10)
    p.contour(pallor)
    if side<0:
        p.tube(ring,.0099,gold,14)
    for tip in tips:
        p.orb(tip,(.005,.007,.0026),skin,10,5,spin(-.64,'X'))
    p.orb((-side*.065,.092,-.022),(.0035,.0074,.005),skin,9,5,spin(-.4,'X'))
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
    p.finish()

def drape():
    # A folded county slicker on the chair, cut from the same canvas as
    # the garment in the corridor. Only the lower back and sleeves show.
    p=Part("Drape")
    fold=[
        (0.,0.,-.181,.861,.178),(.105,0.,-.195,.961,.181),
        (.166,0.,-.237,1.003,.185),(.222,0.,-.291,1.012,.2),
        (.278,0.,-.344,.984,.213),(.356,0.,-.366,.922,.217),
        (.454,0.,-.384,.838,.224),(.578,0.,-.39,.728,.232),
        (.768,0.,-.386,.559,.237),(1.,0.,-.397,.352,.252)]
    def cloth(u,t):
        _,_,y,z,width=section(fold,t)
        x=u*width+.016*sin(5.11*t-.76)+.006*sin(11.*t+u)*u
        x+=.006*sin(13.2*t+2.8*u)*t
        side=abs(u)**2.4
        lift=sin(min(1.,t*1.4)*pi*.65)
        pleat=12.3*u+1.04*sin(t*6.+u*1.9)-.7*t
        lap=.013*sin(pleat)+.007*sin(2.14*pleat+1.07)+.004*sin(3.*pleat)
        lap+=.008*sin(17.5*t+8.7*u)+.003*sin(30.*t+12.3*u)
        y+=(.013+.059*lift)*side+lift*lap
        z-=side*(.052-.031*t)
        z+=.008*sin(5.77*u+4.2*t)*lift+.016*u+.003*sin(3*pleat)*t
        z+=.005*sin(14.*u+3*t)*exp(-((t-.224)/.112)**2)
        return V((x,y,z))

    def edge(points,radius,tint):
        p.tube(points,radius,amber,5)
        p.uv.extend([(tint,1504)]*(len(p.v)-len(p.uv)))
    rows=[]
    for j in range(38):
        t=j/37
        line=[]
        for k in range(48):
            u=2*k/47.-1.
            line.append(cloth(u,t))
            p.uv.append((334+318*u,616+901*(1.-(1.-t)**2.041)))
        rows.append(line)
    p.stitch(rows,amber,cap=False,close=False)
    edge(rows[-1],.0036,934)
    for i in [0,-1]:
        edge([r[i] for r in rows],.0031,957)

    # A dark piping seam and double-turned cape tuck in behind the seat.
    for i in [-1,1]:
        edge([cloth(.898*i,j/45.) for j in range(46)],.00165,934)
    rows=[]
    for j in range(9):
        t=.164+.22*j/8
        row=[]
        for k in range(48):
            u=2*k/47.-1.
            pt=cloth(u,t)
            pt+=V((0,-.009-.005*(j/8.)**2,.014*(1.-j/8.)))
            row.append(pt)
            p.uv.append((334+318*u,20+j/8.*206))
        rows.append(row)
    p.stitch(rows,amber,cap=False,close=False)
    edge(rows[-1],.0039,934)
    edge(rows[-2],.00187,957)

    def sleeve(a,t,s):
        kink=.0084*sin(8.7*t+3.*a)+.0041*sin(19.6*t+7.1*a)
        crease=.0051*sin(31.1*t-2.*a)*exp(-((t-.53)/.14)**2)
        r=(.068-.019*t+.006*sin(4.9*t)+kink+crease)*min(1.,.22+t*8.)
        x=s*(.14+.103*min(1.,3.64*t)+.017*sin(6.1*t+s)+.011*t)
        y=-.249-.051*t+.028*cos(4.2*t+s*.82)+.013*sin(11.4*t)
        z=.947-.701*t-.018*s*t-.012*sin(3.4*t+a)
        return V((x+r*sin(a),y-r*cos(a),z))

    for side in [-1,1]:
        rows=[]
        for j in range(33):
            line=[]
            for k in range(22):
                a=-pi+2*pi*k/22.
                line.append(sleeve(a,j/32.,side))
                p.uv.append((788+103*sin(a),16+1496*j/32.))
            rows.append(line)
        p.stitch(rows,amber)
        edge(rows[-1]+[rows[-1][0]],.0032,934)
        edge([r[7 if side<0 else -7] for r in rows],.0019,957)
    p.finish()

lower()
drape()
torso()
face()
sleeve(-1)
sleeve(1)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT),export_format='GLB',export_yup=True,
    export_animations=False,export_vertex_color="ACTIVE",export_materials='EXPORT',export_texcoords=True,
    export_normals=True,export_tangents=False,export_apply=True,export_cameras=False,export_lights=False)
print('Wrote',OUTPUT)
