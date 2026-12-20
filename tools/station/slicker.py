"""County duty slicker, hanging from its collar in the vestibule.

Run python tools/station/slicker.py to sew and export the coat in Blender.
Cut panels share one atlas and one draw call. All dimensions use metres.
"""
from math import sin,cos,pi,exp,sqrt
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

    def silhouette(a,t):
        u,q=sin(a),cos(a)
        side=1 if q>0 else -1
        # Long vertical tension and shorter diagonal creases share an apex
        # where the shoulders tighten against the hanger.
        yr=.112+.095*abs(u)**1.43
        hem=1.127+.016*sin(8*u+1)-.009*cos(16*u+2.3)+.024*u
        y=-(yr*(1-t)+hem*t)
        x=u*(.204+.039*t+.011*sin(7*t+u))+.013*t*t
        x+=.009*sin(15*t+2.*u)*u*(.4+t)
        z=.069+side*abs(q)**.76*(.028+.031*t+.015*sin(3.8*t))
        a1=u*5.5*pi+.71*cos(5.51*t+u*2.)+.54*t+1.4*u*u
        ridge=.012*sin(a1)+.007*sin(a1*1.88+.76)+.008*sin(10*u-5*t)
        ridge+=.012*sin(16*u+14*t)*exp(-((t-.09)/.21)**2)
        ridge+=.008*sin(43*t+12*u)*exp(-((abs(u)-.94)/.24)**2)*exp(-((t-.34)/.39)**2)
        z+=ridge*abs(q)**.5
        if t<.296:
            z+=.012*q
        y+=.015*sin(9.*u+3*t)*sin(pi*t)
        return (x,y,z)

    def body_uv(a,t):
        u=sin(a) if cos(a)>=0 else (1 if a>0 else -1)
        return (334+321*u,16+1496*t)

    piece(silhouette,body_uv,88,58)
    for t,rad,color in [(.291,.0038,934),(.342,.0014,957),(.965,.0021,934),(.998,.0031,934)]:
        band=[silhouette(-pi/2+pi*i/86.,t) for i in range(87)]
        cord(band,rad,color)

    def sleeve(a,t,side):
        u,q=sin(a),cos(a)
        v=t+.021*side*sin(pi*t)
        sleeve_top=.176+.032*(1+side*u)*.5
        y=-sleeve_top-(.766+.019*side)*t+.016*q*sin(pi*t)
        y+=.012*u*sin(8.*t+.2)*sin(pi*t)+.018*u*side*t*t
        elbow=exp(-((v-.54-.07*side)/.165)**2)
        tuck=sin(11*pi*v+3.12*u+2.78*side)+.47*cos(23*pi*v-.8*q+u)
        radius=(.064-.025*t+.004*sin(5*v+side))*(.3+.7*min(1.,9*t))
        radius+=.0056*tuck*(.32+elbow)
        radius+=.009*sin(5*a+3.*t)
        x=(.146+.082*sin(2.26*v)+.028*t+.025*min(1.,12*t))*side+radius*u
        x+=.009*sin(8.6*v+side)+.021*t*t
        z=.1+.012*t+.012*sin(5.7*v+side*1.7)+radius*q
        z+=.004*sin(6*a+7.*t)+.003*tuck*q
        return (x,y,z)

    for side in [-1,1]:
        piece(lambda a,t:sleeve(a,t,side),lambda a,t:(788+100*sin(a),16+1496*t),32,52)
        for t in [.926,.997]:
            cord([sleeve(-pi+TAU*i/43,t,side) for i in range(44)],.0027)
        cord([sleeve(-1.14*side,.055+.924*i/46,side) for i in range(47)],.0019,957)
        cord([silhouette(1.39*side,.112+.884*i/48.) for i in range(49)],.0024)

    def hood(a,t):
        u,q=sin(a),cos(a)
        x=(.042+.085*sin(t*2.46)+.013*sin(9.*t)) * u
        x+=.011*sin(8*t+q)+.008*t
        y=-.047-.178*t-.033*(1-u*u)*sin(t*pi*.64)-.013*sin(4*u+2.5*t)*t
        y+=.021*abs(u)**2*t
        z=.109+(.036+.016*sin(2.8*t))*q
        z+=.015*cos(7*u+3*t)*sin(2.89*t)+.006*sin(16*u+t*9)
        z+=.009*q*sin(t*9.+3.*u)
        return (x,y,z)
    piece(hood,lambda a,t:(965+48*sin(a),15+1434*t),44,31)
    cord([hood(0.,i/37.) for i in range(38)],.0022,957)
    cord([hood(-pi+TAU*i/61.,.995) for i in range(62)],.0038)
    # Rubber collar loop and two waxed drawstrings.
    cord([(.019*cos(pi*i/18),-.074+.079*sin(pi*i/18),.083+.019*sin(pi*i/18)) for i in range(19)],.007,983)
    for side in [-1.,1.]:
        cord([(.105*side+.009*sin(i*.27+side),-.189-i*.004,.137+.023*sin(i*.13)) for i in range(28)],.0019,983)

    mesh=bpy.data.meshes.new('Waxed canvas')
    mesh.from_pydata(points,[],facets)
    mesh.update()
    uv=mesh.uv_layers.new(name='Sewn panels')
    for poly in mesh.polygons:
        poly.use_smooth=True
        for point in poly.loop_indices:
            uv.data[point].uv=tex[mesh.loops[point].vertex_index]
    coat=bpy.data.objects.new('Rain shell',mesh)
    bpy.context.collection.objects.link(coat)
    # Packed vertex layout keeps the single material intact in glTF.
    bpy.ops.export_scene.gltf(filepath=str(OUT/'slicker.glb'),export_format='GLB',export_yup=True,
        export_animations=False,export_materials='NONE',export_texcoords=True,
        export_normals=True,export_tangents=False,export_cameras=False,export_lights=False)
    print(len(points),'vertices in the hanging coat')


if find_spec('bpy'):
    model()
else:
    canvas()
    subprocess.run(['blender','-b','--factory-startup','-t','2','--python-exit-code','1','--python',str(Path(__file__))],check=True)
