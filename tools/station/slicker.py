"""County duty slicker, hanging from its collar in the vestibule.

Run python tools/station/slicker.py to sew and export the coat in Blender.
Cut panels share one atlas and one draw call. All dimensions use metres.
"""
from math import sin,cos,pi,exp,sqrt,tanh
from pathlib import Path
from importlib.util import find_spec
import subprocess

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/world'
W,H = 1024,1536
TAU = 2*pi

def canvas():
    import numpy as np
    from PIL import Image, ImageFont, ImageDraw
    from scipy.ndimage import gaussian_filter
    r = np.random.default_rng(7094)
    # Normalized height runs from shoulder to hem. The upper hood is a
    # separate bias cut, with rain collecting along the centre seam.
    im=Image.new('RGB',(W,H),'#be7726')
    d=ImageDraw.Draw(im)
    def label(x,y,words,size):
        f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',size)
        d.text((x,y),words,fill='#252c26',font=f,anchor='mm')
    def stitch(x0,x1,y):
        d.line((x0,y,x1,y),fill='#693d19',width=2)
        d.line((x0,y+2,x1,y+2),fill='#e7ac59',width=2)
        for x in range(x0+1,x1-4,9):
            d.line((x,y-2,x+5,y-2),fill='#d29749')
    def reflect(x0,x1,y,depth):
        d.rectangle((x0,y-5,x1,y+depth+5),fill='#584533')
        d.rectangle((x0,y,x1,y+depth),fill='#e6debd')
        for h in [y+3,y+depth-4]:
            d.line((x0,h,x1,h),fill='#aa9f7b',width=1)
    def stripe(x0,x1,y,color):
        d.rectangle((x0,y,x1,H),fill=color)
    # Back cape, seam piping, ironed-on identification and reflective strip.
    d.rectangle((0,0,669,440),fill='#ca8a32')
    d.rectangle((0,406,669,439),fill='#ad6c28')
    d.rectangle((0,439,669,451),fill='#623e20')
    d.rectangle((0,452,669,465),fill='#94571c')
    stitch(0,669,410)
    stitch(0,669,430)
    label(334,294,'BELLWETHER',57)
    label(334,355,'R O A D   C R E W',35)
    reflect(0,669,508,61)
    reflect(0,669,1315,86)
    stripe(0,669,1468,'#9b5920')
    stitch(0,669,1477)
    stitch(0,669,1506)
    # Sleeve rolled at the wrist, with a contrasting reinforcement.
    reflect(671,907,431,88)
    reflect(671,907,1230,105)
    stripe(671,907,1414,'#755126')
    stitch(671,907,1417)
    stitch(671,907,1504)
    # Hood stripe, reinforcement and centre dart.
    d.rectangle((910,0,1023,1462),fill='#b87626')
    for x in [960,964,971]:
        d.line((x,0,x,1462),fill='#e9a964' if x==964 else '#925923',width=2)
    # Solid piping, lining, snap and loop swatches along the foot.
    for x,color in [(934,'#594126'),(957,'#d99b45'),(983,'#271f17'),(1008,'#bfb9a0')]:
        d.rectangle((x-11,1480,x+11,1535),fill=color)
    v,u=np.mgrid[:H,:W]
    def field(height,width):
        a=gaussian_filter(r.standard_normal((H,W)).astype('float32'),(height,width),mode='wrap')
        return a/max(.0001,a.std())
    base=np.asarray(im).astype('float32')
    fabric=field(.3,.3)*3+field(6.,1.1)*2+field(14.,13.)*6
    fabric+=1.7*np.sin(u*2.1)*np.sin(v*2.57)
    mud=np.maximum(field(18.,4.)*.43+field(2.,1.)*.41-.32,0.)*np.clip((v-1020)/440.,0.,1.)
    mud+=np.clip(field(.6,.6)-2.5,0.,1.)
    # Broken rain rivulets go into roughness as well as the dark wet cloth.
    beads=np.maximum(field(1.7,.64)-2.47,0.)
    streak=np.maximum(field(46,1.1)-1.64,0.)*.63+beads
    fold=np.clip((np.abs(u-334)-220.)/105.,0.,1.)*(u<670)*16.
    shade=fold+np.exp(-((v-142.)/124.)**2-((u-334.)/164.)**2)*80.
    shade+=np.exp(-((v-453.)/23.)**2)*47.*(u<670)
    dark=shade+mud*45.+streak*23.
    rgb=np.clip(base+fabric[...,None]-dark[...,None],0,255)
    coat=np.clip(141.+field(5.,.7)*9.+mud*25.-streak*113.-beads*48.-(base[:,:,2]>148)*31.,41,222)
    image=Image.fromarray(np.dstack([rgb,coat]).astype('uint8'))
    image.save(OUT/'finishes/slicker.png',optimize=True)
    # Only the lower line changes in the surviving exchange register.
    # Crop from the very same canvas so every streak and stain stays put.
    x0,y0,x1,y1=38,322,630,391
    d.rectangle((x0,y0,x1,y1),fill='#ca8a32')
    label(334,355,'E X C H A N G E   0 2',32)
    patch=np.asarray(im)[y0:y1,x0:x1].astype('float32')
    patch+=fabric[y0:y1,x0:x1,None]-dark[y0:y1,x0:x1,None]
    Image.fromarray(np.clip(patch,0,255).astype('uint8')).save(OUT/'finishes/stencil.png',optimize=True)


def model():
    import bpy
    from mathutils import Vector
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    points=[]
    tex=[]
    facets=[]

    def vertex(p,uv):
        points.append((p[0],-p[2],p[1]))
        tex.append((uv[0]/W,1-uv[1]/H))
        return len(points)-1

    def piece(profile,layout,radial=48,layers=68,cap=True):
        # Profiles start facing the wall at -pi. Front faces point into
        # the hall. Tangents and texture seams coincide at the back fold.
        rings=[]
        for j in range(layers+1):
            t=j/layers
            rings.append([])
            for i in range(radial+1):
                a=-pi+TAU*i/radial
                rings[-1].append(vertex(profile(a,t),layout(a,t)))
            if j:
                for i in range(radial):
                    facets.append((rings[-2][i],rings[-1][i],rings[-1][i+1],rings[-2][i+1]))
        if cap:
            facets.append(tuple(rings[0][:-1]))
            facets.append(tuple(reversed(rings[-1][:-1])))

    def cord(path,rad,x=934,steps=6):
        # Rounded dipped PVC seam or elastic loop. Rotation-minimizing
        # sections prevent a visible twist at the low point of the curve.
        z=Vector((1.,0.,0.))
        for j,p in enumerate(path):
            t=(Vector(path[min(j+1,len(path)-1)])-Vector(path[max(j-1,0)])).normalized()
            if abs(z.dot(t))>.99:
                z=Vector((0.,0.,1.))
            z=(z-t*t.dot(z)).normalized()
            n=t.cross(z)
            ids=[]
            for i in range(steps):
                a=TAU*i/steps
                ids.append(vertex(Vector(p)+(z*cos(a)+n*sin(a))*rad,(x,1506)))
            if j:
                for i in range(steps):
                    k=(i+1)%steps
                    facets.append((old[i],old[k],ids[k],ids[i]))
            old=ids

    def ramp(a,b,x):
        t=max(0.,min(1.,(x-a)/(b-a)))
        return t*t*(3.-2.*t)

    def gauss(x):
        return exp(-x*x)

    def silhouette(a,t):
        # Suspended from a narrow collar tab rather than a coat hanger.
        # The side seams have slid below the yoke. Most of the width is
        # taken up in folds that radiate from the single point of tension.
        u,q=sin(a),cos(a)
        end=abs(u)
        mass=1.-.71*ramp(.19,.61,t)
        shoulder=.156*end**1.89+.016*u*gauss((t-.11)/.27)
        hem=.049*u+.022*cos(7.*u+.64)+.017*sin(12.*u-.71)+.028*cos(3.*u)
        y=-(.079+1.037*t+shoulder*(1.-t)**3.2+hem*t**3.)
        y-=.012*sin(u*6.61+.61*t)*sin(t*pi)+.008*gauss((u+.31)/.51)
        x=u*(.144+.017*gauss((t-.221)/.174)+.031*ramp(.0,.61,t)+.023*t*t)
        x+=.017*sin(5.1*t+.611*u)+.013*t-.011*t*t
        # Six pleats carry most of the weight. Their crests fall clear of
        # the manufacturer's stencil, where the canvas is double-layered.
        u+=.081*sin(4.196*t-2.*u)*ramp(.172,.47,t)+.067*gauss((t-.514-.106*u)/.097)
        fold=.021*gauss((u+.817-.093*t)/.143)-.018*gauss((u+.611+.034*t)/.086)
        fold+=.019*gauss((u+.483+.077*t)/.153)-.019*gauss((u+.247+.049*t)/.107)
        fold+=.025*gauss((u-.003+.072*sin(t*4.77))/.142)-.017*gauss((u-.149-.071*t)/.064)
        fold+=.014*gauss((u-.308+.071*t)/.12)-.024*gauss((u-.483+.113*t)/.099)
        fold+=.018*gauss((u-.637-.043*t)/.17)-.009*gauss((u-.773)/.068)
        damp=1.-.93*gauss((t-.209)/.144)*gauss((u-.044)/.841)
        fold+=.0033*sin(23.7*u+7.4*t)*(.37+t)+.0027*sin(36.12*u+4.91*t)
        fold+=.0075*gauss((t-.193)/.166)*sin(14.4*u+17.57*t)
        fold+=.0057*gauss((t-.543-.182*u)/.091)*sin(26.7*t+8.97*u)
        fold*=damp
        x+=.055*fold*mass
        # Close parallel surfaces with a narrow open hem. The weight of
        # the water flattens the body against the wall below the shoulders.
        depth=(.0165+.006*mass+.004*t)*abs(q)**.49
        center=.077+.113*x+.007*cos(4.1*t)+.014*gauss((t-.679)/.108)*gauss((u+.48)/.41)
        z=center+fold*abs(q)**.39+(depth if q>0. else -depth)
        z+=(.012*q+.017)*(1.-ramp(.178,.389,t))
        return x,y,z

    def body_uv(a,t):
        u=sin(a) if cos(a)>=0 else (1 if a>0 else -1)
        return (334+321*u,16+1496*t)

    def cape_uv(a,t):
        # The right sleeve falls across the edge of the canvas. Centre the
        # stamp on the exposed yoke, keeping the seam stationary at u=±1.
        u=sin(a) if cos(a)>=0 else (1 if a>0 else -1)
        u=tanh(1.37*(u+.092*(1.-u*u)))/tanh(1.37)
        return (334+321*u,16+1496*t)

    # Upper stitching stays on the cape. On the wet shell only the lower
    # strip of reflective tape survives. Use two cuts in the same atlas
    # so the folded fabric elsewhere in the shift keeps its own markings.
    piece(lambda a,t:silhouette(a,.289*t),
          lambda a,t:cape_uv(a,.289*t),92,15,False)
    piece(lambda a,t:silhouette(a,.289+.711*t),
          lambda a,t:(body_uv(a,t)[0],598+914*t),92,36,False)
    for t,rad,color in [(.289,.0027,934),(.979,.0018,957),(.998,.0023,934)]:
        cord([silhouette(-pi/2+pi*i/86.,t) for i in range(87)],rad,color)

    def sleeve(a,t,side):
        # The empty sleeves hang nearly straight from rounded shoulder
        # seams. Their wrists fall at different heights and rotate outwards.
        u,q=sin(a),cos(a)
        v=t+.008*side*sin(pi*t)
        shoulder=.177+.078*(1.+side*u)*.5+.01*side
        fall=.753+.039*side
        along=.029*(u+.51*q)*t*t
        y=-shoulder-(fall+.026*side)*t+along
        y+=.009*u*sin(pi*t)*sin(6.*v+side)+.022*side*u*v
        edge=ramp(0.,.113,v)
        spread=(.048+.009*cos(5.78*t+.51*side))*(.46+.54*edge)
        x=side*(.118+.036*ramp(.02,.334,v)+.031*v)
        x+=u*spread-.006*sin(4.69*v+.51*side)+.009*t*t
        x+=.0048*u*gauss((v-.44)/.175)*sin(28.*v+3.*u)
        fold=gauss((u+.496+.21*t)/.191)*.014-gauss((u+.179-.17*t)/.118)*.017
        fold+=gauss((u-.376+.15*t)/.183)*.012-gauss((u-.679+.21*t)/.183)*.011
        fold+=.0073*gauss((v-.335)/.217)*sin(24.*v+7.73*u*side)
        fold+=.0056*gauss((v-.548)/.087)*sin(48.*v+6.6*u*side-1.428)
        fold+=.0027*gauss((v-.889)/.176)*sin(29.*v+4.6*u*side)
        arch=.022+.009*gauss((v-.135)/.172)+.008*gauss((v-.73)/.162)
        z=.107+.078*x+.018*sin(4.91*v+side*.69)+q*arch
        z+=ramp(.359,.785,t)*(.012+.017*side)+.013*gauss((v-.294)/.227)
        z+=abs(q)**.6*fold+.009*u*t
        return x,y,z

    for side in [-1,1]:
        piece(lambda a,t:sleeve(a,t,side),lambda a,t:(788+100*sin(a),548+964*t),34,45,False)
        for t in [.943,.998]:
            cord([sleeve(-pi+TAU*i/43,t,side) for i in range(44)],.0024)
        cord([sleeve(-1.13*side,.043+.943*i/46,side) for i in range(47)],.0017,957)
        cord([silhouette(1.394*side,.108+.89*i/48.) for i in range(49)],.0025)
        # The turned cuff reads as a dark oval from below.
        def turn(a,t):
            p=Vector(sleeve(a,1.-.057*t,side))
            p.z-=.0027*cos(a)
            p.x-=.0031*sin(a)
            return p
        piece(turn,lambda a,t:(983,1506),26,3,False)

    def hood(a,t):
        # A flattened hood caught behind the hanging loop. The left
        # corner slides down across the cape instead of holding a head.
        u,q=sin(a),cos(a)
        x=u*(.027+.077*sin(2.098*t))-.054*t+.014*sin(t*4.52)
        y=-.041-.151*t-.061*(1.-u*u)*t+.034*u*t+.003*sin(7.7*u+9.*t)
        z=.101+.039*t+q*(.012+.011*sin(pi*t))
        z+=.015*sin(7.4*u+t*2.47)*sin(2.65*t)+.005*sin(14.6*u+t*6.)
        z+=.004*q*sin(t*8.+3.*u)
        return x,y,z
    piece(hood,lambda a,t:(965+48*sin(a),15+1434*t),42,24,False)
    cord([hood(.044,i/37.) for i in range(38)],.0019,957)
    cord([hood(-pi+TAU*i/61.,.997) for i in range(62)],.0037)
    cord([(.018*cos(pi*i/18),-.052+.061*sin(pi*i/18),.091+.012*sin(pi*i/18)) for i in range(19)],.006,983)
    for side in [-1.,1.]:
        x,y,z=hood(.823*side,.997)
        cord([(x+.009*sin(i*.141+side),y-i*(.0032+.0006*side),z+.013+.0017*cos(i*.175)) for i in range(22)],.0016,983)

    mesh=bpy.data.meshes.new('Waxed canvas')
    mesh.from_pydata(points,[],facets)
    mesh.update()
    uv=mesh.uv_layers.new(name='Sewn panels')
    for poly in mesh.polygons:
        poly.use_smooth=True
        for point in poly.loop_indices:
            uv.data[point].uv=tex[mesh.loops[point].vertex_index]
    # Bake ambient and fixture visibility through the actual folded shape
    # for the hall's compatibility renderer. The second coat has its own
    # draw at a different angle, so the directions are intentionally broad.
    from mathutils.bvhtree import BVHTree
    spatial=BVHTree.FromPolygons(points,facets)
    mesh.color_attributes.new(name='Fold',type='FLOAT_COLOR',domain='POINT')
    shade=mesh.color_attributes['Fold'].data
    directions=[]
    for i in range(18):
        z=(i+.5)/9.-1.
        r=sqrt(1.-z*z)
        directions.append(Vector((r*cos(i*2.39996),r*sin(i*2.39996),z)))
    for vertex in mesh.vertices:
        p=vertex.co
        n=vertex.normal
        point=p+n*.00125
        ambient=0.
        total=0.
        for d in directions:
            dot=n.dot(d)
            if dot<=0.: continue
            _,_,_,dist=spatial.ray_cast(point,d,.107)
            ambient+=dot*(1.-dist/.107) if dist else 0.
            total+=dot
        occlusion=1.-ambient/max(.01,total)
        towards=Vector((-1.572,-1.116,-.088))-p
        lit=1.
        for off in [-.152,.0,.152]:
            ray=towards+Vector((off,.0,off*.69))
            if spatial.ray_cast(point,ray.normalized(),.28)[2] is not None:
                lit-=.284
        shade[vertex.index].color=(occlusion,lit,.0,1.)
    coat=bpy.data.objects.new('Rain shell',mesh)
    bpy.context.collection.objects.link(coat)
    # Packed vertex layout keeps the single material intact in glTF.
    bpy.ops.export_scene.gltf(filepath=str(OUT/'slicker.glb'),export_format='GLB',export_yup=True,
        export_animations=False,export_vertex_color='ACTIVE',export_materials='NONE',export_texcoords=True,
        export_normals=True,export_tangents=False,export_cameras=False,export_lights=False)
    print(len(points),'vertices in the hanging coat')


if find_spec('bpy'):
    model()
else:
    canvas()
    subprocess.run(['blender','-b','--factory-startup','-t','2','--python-exit-code','1','--python',str(Path(__file__))],check=True)
