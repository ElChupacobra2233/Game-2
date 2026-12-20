"""Original close-up hand study, authoring dimensions in millimetres.

Each phalanx is a tapered radial field. Surface nets join the thenar and
metacarpal volumes; cuticles are fitted to the resulting individual pads.
No external meshes or textures are used.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.spatial import cKDTree
from PIL import Image
from aging import occlusion
from closed_skin import repair
from model import objects, node, write, unit, OUT

STEP=1.19
LOW=np.array([-65.,-43.,-50.])
HIGH=np.array([57.,71.,127.])
SIZE=np.ceil((HIGH-LOW)/STEP).astype(int)
FIELD=np.full(tuple(SIZE),55.,dtype=np.float32)
AXES=[np.arange(size,dtype='f')*STEP+a for size,a in zip(SIZE,LOW)]
STEMS=[]
THUMB=[]
RNG=np.random.default_rng(2184)

def mesh(part,key,vertices,normals,triangles,tint,uv=None):
    if uv is None:
        uv=vertices[:,[0,2]]*.02
    objects[part][key].append((vertices*.001,unit(normals),np.clip(tint,.001,.999),uv,triangles))

def blend(old,shape,k):
    if k<=0:
        return np.minimum(old,shape)
    h=np.maximum(0.,k-np.abs(old-shape))/k
    return np.minimum(old,shape)-h*h*k*.25

def segment(points,k=1.25):
    # Work on one small bounding volume per segment to keep authoring fast.
    former=np.array(points[0],dtype=float)
    for stop in points[1:]:
        p0=former[:3]
        p1=np.array(stop[:3],dtype=float)
        r0,r1=former[3],stop[3]
        former=np.array(stop,dtype=float)
        margin=max(r0,r1)+k+4.
        low=np.floor((np.minimum(p0,p1)-margin-LOW)/STEP).astype(int)
        high=np.ceil((np.maximum(p0,p1)+margin-LOW)/STEP).astype(int)
        box=tuple(slice(max(0,l),min(h,s)) for l,h,s in zip(low,high,SIZE))
        local=FIELD[box]
        direction=p1-p0
        v=[(axis[b]-u).reshape((-1 if i==0 else 1,-1 if i==1 else 1,-1 if i==2 else 1)) for i,(axis,b,u) in enumerate(zip(AXES,box,p0))]
        t=np.clip(sum(vi*di for vi,di in zip(v,direction))/(direction@direction),0,1)
        radial=np.sqrt(sum((vi-t*di)**2 for vi,di in zip(v,direction)))
        local[:]=blend(local,radial-r0-(r1-r0)*t,k)

def digit(curve):
    """Cross sections in the local bone frame, with a planar extensor side,
    fleshy pads, and a narrower oval at the nail bed than at the PIP."""
    spline=PchipInterpolator(np.arange(11),curve,axis=0)
    poses=np.linspace(3.,10.,29)
    for j, (start,finish) in enumerate(zip(poses,poses[1:])):
        p,q=spline(start),spline(finish)
        delta=q[:3]-p[:3]
        length=np.linalg.norm(delta)
        along=delta/length
        wide=unit(np.array([1.,.0,.0])-along*along[0])
        out=unit(np.cross(wide,along))
        # Ease from circular metacarpal into the flat dorsal surface.
        plane=np.clip((start-3.)*.46,.0,1.)
        tip=np.clip((start-8.2)*.67,.0,1.)
        width=1.-plane*.037+tip*.039
        extent=max(p[3],q[3])*1.27+4.1
        low=np.floor((np.minimum(p[:3],q[:3])-extent-LOW)/STEP).astype(int)
        high=np.ceil((np.maximum(p[:3],q[:3])+extent-LOW)/STEP).astype(int)
        box=tuple(slice(max(0,lo),min(hi,size)) for lo,hi,size in zip(low,high,SIZE))
        local=FIELD[box]
        axes=[(a[b]-u).reshape([-1 if i==k else 1 for k in range(3)]) for i,(a,b,u) in enumerate(zip(AXES,box,p[:3]))]
        def project(direction):
            return sum(x*d for x,d in zip(axes,direction))
        axial=project(along)
        t=np.clip(axial/length,.0,1.)
        radius=p[3]*(1.-t)+q[3]*t
        x=project(wide)/width
        z=project(out)
        z/=np.where(z>.0,1.-.109*plane-.031*tip,1.+.117*plane+.062*tip)
        y=axial-t*length
        exponent=2.+plane*.46+tip*.16
        # A capped oval on each section. The shell has an almost
        # flat nail side and pads rounded into the finger underneath.
        yz=z*z+y*y
        radial=(np.abs(x)**exponent+yz**(.5*exponent))**(1./exponent)
        local[:]=blend(local,radial-radius,.47)

def form():
    global THUMB
    x,y,z=[a.reshape([-1 if i==j else 1 for j in range(3)]) for i,a in enumerate(AXES)]
    # Cross section through the palm is deliberately flatter on the back.
    profile=np.array([
        (-9.,-2.,28.,1.,1.),(-3.,-1.,28.,21.,4.),(3.,-1.,29.,32.,8.),
        (10.,0.,30.,36.,11.),(21.,.2,31.,37.,12.8),(35.,.2,31.8,37.,14.2),
        (51.,-.4,32.,35.8,16.4),(66.,.6,32.,32.8,17.8),(77.,1.2,32.5,28.8,18.),
        (86.,1.0,33.,26.8,18.8),(95.,.4,34.,26.4,18.4),(107.,.3,34.5,25.7,18.8),
        (114.,0.,35.,18.,13.),(119.,0.,35.,1.,1.)])
    valid=np.clip(AXES[2],profile[0,0],profile[-1,0])
    cx,cy,rx,ry=PchipInterpolator(profile[:,0],profile[:,1:],axis=0)(valid).T
    palm=((np.abs((x-cx)/rx)**2.56+np.abs((y-cy)/ry)**2.32)**.426-1.)*ry
    palm=np.maximum(palm,np.maximum(-9-z,z-119.))
    np.minimum(FIELD,palm,out=FIELD)
    del palm
    # Measured joint arcs, from the metacarpal to the centre of
    # each pad, with unequal middle and terminal phalanges. Coordinates
    # are x across the palm, y along the finger and z through the grip.
    bones = [
        [(-23.3,32.,31.,12.1),(-26.,32.,17.,11.7),(-27.9,29.,6.,10.4),
         (-29.3,25.,-7.6,9.7),(-30.55,19.7,-18.65,8.73),(-30.84,14.65,-27.5,9.58),
         (-29.62,6.5,-30.66,8.24),(-28.76,-1.6,-31.66,7.33),(-28.75,-11.37,-30.65,8.14),
         (-28.65,-19.1,-23.68,6.79),(-27.67,-26.95,-12.46,6.33)],
        [(-7.,31.,32.,12.3),(-7.6,32.,17.,11.9),(-8.3,29.,6.,10.9),
         (-8.9,25.8,-6.,9.8),(-9.6,22.5,-18.,9.36),(-9.8,15.9,-28.25,9.95),
         (-9.41,6.18,-32.4,8.61),(-8.81,-4.7,-32.8,7.87),(-8.28,-13.64,-30.52,8.33),
         (-8.08,-21.92,-18.86,6.92),(-7.25,-26.03,-5.31,6.54)],
        [(8.8,31.,32.,11.6),(10.4,32.,17.,11.4),(10.88,29.,5.,10.2),
         (11.27,24.9,-7.,9.3),(11.43,20.1,-19.2,8.58),(11.52,14.5,-28.,9.08),
         (10.19,4.59,-31.01,7.22),(9.46,-4.56,-31.45,6.83),(8.65,-12.96,-29.99,7.58),
         (8.27,-20.22,-20.62,6.49),(8.22,-24.77,-8.63,5.97)],
        [(23.4,30.,34.,10.6),(26.9,30.,21.,10.4),(28.4,26.9,9.,9.57),
         (29.6,21.9,-2.,8.03),(30.1,17.,-15.,7.36),(30.8,11.3,-25.6,8.),
         (29.39,4.53,-29.12,6.43),(27.81,-1.85,-29.34,5.53),(26.6,-8.03,-28.91,6.31),
         (24.68,-15.8,-24.16,5.33),(22.4,-21.54,-15.6,5.22)]
    ]
    for row in bones:
        curve=np.array(row)
        segment(curve[:4],5.2)
        digit(curve)
        STEMS.append(curve)
    # Thenar pad, web and a folded thumb opposing the fingertips.
    segment([(-12.,28.,60.,13.4),(-22.,24.,48.,15.9),(-29.,22.,37.,15.),(-32.,24.,23.,11.4),(-29.,29.,13.,9.3)],4.3)
    segment([(-6.,21.,51.,11.8),(-15.,17.,41.,13.3),(-25.,14.,34.,13.6),
             (-30.,5.,31.,11.5),(-30.,-2.,30.,9.)],4.6)
    segment([(-6.,19.,24.,8.),(-16.,16.,22.,10.),(-25.,12.,22.,12.1),
             (-34.,11.,24.,10.8)],4.7)
    THUMB=np.array([
        (-17.,26.,57.,13.5),(-27.,23.,49.,14.6),(-34.,15.,43.,13.1),
        (-38.,7.,36.,11.98),(-37.,-1.,32.,10.55),(-33.5,-11.,29.,10.35),
        (-25.6,-17.4,24.,9.51),(-17.1,-21.8,15.3,8.17)])
    segment(THUMB,1.9)
    # Negative mould from the arched Bakelite spine. Establish broad contact patches.
    handle_y=-30.*(x/116.)**2
    rv=16.+1.9*(x/48.)**2
    rh=22.5+2.6*(x/48.)**2
    cut=((np.abs((y-handle_y)/rv)**3.1+np.abs(z/rh)**3.1)**(1/3.1)-1.)*rv
    FIELD[:]=-blend(-FIELD,cut+1.,1.32)
    FIELD[:]=gaussian_filter(FIELD,.53)
    repair(FIELD,LOW,STEP)

def polygonize():
    from surface_net import polygonize as extract
    return extract(FIELD,LOW,STEP)

def path_distance(v,points):
    points=np.array(points)
    fine=CubicSpline(np.arange(len(points)),points,axis=0)(np.linspace(0,len(points)-1,140))
    return cKDTree(fine).query(v)[0]

def detail(v,n):
    # Dorsal tension, tendon valleys, mottling, soft veins and flexion grooves.
    x,y,z=v.T
    dorsal=np.clip(n[:,1],0.,1.)
    tone=np.tile([.673,.492,.393],(len(v),1))
    shift=np.zeros(len(v))
    def lay(weight,delta):
        tone[:]+=weight[:,None]*delta
    lay(dorsal,[.048,.038,.03])
    lay(np.exp(-((z-12.)/16.)**2)*dorsal,[.066,-.014,-.023])
    lay(np.exp(-((z+27.)/16.)**2),[.044,-.01,-.017])
    lay(np.exp(-((x+39.)/15.)**2-((y+8.)/24.)**2),[.052,-.017,-.031])
    # Ink shadow in interdigital webs.
    for i in range(4):
        x0=STEMS[i][2,0]
        u=x-(x0*.52+x0*.5*np.clip((81.-z)/67.,0.,1.))
        back=np.exp(-((z-39.)/33.)**2)*dorsal
        muscle=np.exp(-(u/3.8)**2)*back
        shift+=muscle*.74
        lay(muscle,[.028,.024,.017])
        for k,z0 in enumerate([1.,5.,8.]):
            dist=z-z0-.11*u-.51*np.sin(u*.31+k)
            weight=np.exp(-(dist/1.)**2-(u/6.4)**4)*dorsal
            shift-=.21*weight
            lay(weight,[-.067,-.065,-.054])
        # The outer flexion creases sit in shallow pairs on each finger.
        for j,h in enumerate(STEMS[i][[5,8],1]):
            dist=y-h-.39*np.sin(u*.63+j)-.13*u-.059*u**2
            groove=np.exp(-(dist/.91)**2-((x-x0)/6.1)**4)*np.clip(-n[:,2],0.,1.)
            lay(groove,[-.051,-.048,-.034])
            shift-=groove*.22
        # Pads swell slightly across the knuckles, with a small hollow
        # between the two joints and a tendon running down each digit.
        back=np.clip(-n[:,2],0.,1.)
        finger=np.exp(-((x-x0)/6.7)**4-((y-3.)/19.)**4)*back
        knuckle=finger*(.9*np.exp(-((y-14.)/5.2)**2)+.64*np.exp(-((y+11.)/3.7)**2))
        tendon=finger*np.exp(-((u-.083*y)/2.91)**2)
        lay(tendon,[.031,.029,.025])
        lay(knuckle,[.024,-.031,-.018])
        shift+=.52*knuckle+.25*tendon-.36*finger
        # Cuticle and flexion folds on the visible finger edges.
        low=np.exp(-((x-x0)/7.6)**4)*np.clip(n[:,1],0.,1.)*np.clip(-n[:,2],0.,1.)
        for h in [23.,20.8]:
            arc=np.exp(-((y-h-u*.1-.032*u**2)/1.27)**2)*low
            lay(arc,[-.075,-.077,-.072])
            shift-=arc*.32
    for line in [
        [(-17.,44.,14.),(-21.,45.,29.),(-15.,47.,47.),(-17.,48.,59.),(-10.,49.,83.)],
        [(2.,43.,15.),(-4.,46.,27.),(-5.,48.,35.),(-14.,47.,46.)],
        [(20.,42.,17.),(22.,44.,35.),(14.,47.,46.),(8.,49.,63.),(11.,49.,83.)],
        [(-8.,49.,77.),(3.,50.,64.),(9.,49.,62.)],
        [(-30.,39.,27.),(-23.,45.,39.),(-15.,47.,45.)]]:
        r=path_distance(v,line)
        vein=np.exp(-(r/2.54)**2)
        lay(vein,[-.085,-.02,.009])
        shift+=.28*vein
    # Thumb saddle, tendon and folds visible at the base of the nail.
    for j,d in enumerate([0.,2.3,-2.6]):
        weight=np.exp(-((x+32.-(y+12.)*.94-d+.36*np.sin(z*1.4))/1.08)**2-((y+12.)/6.)**4-((z-35.)/9.)**4)
        lay(weight,[-.071,-.089,-.073])
        shift-=weight*.26
    for j in range(40):
        p=v[RNG.integers(len(v))]
        freckle=np.exp(-np.sum((v-p)**2,axis=1)/RNG.uniform(.34,1.6))
        lay(freckle,[-.093,-.109,-.102])
    # Subtle contact occlusion on the underside and at the metacarpal web.
    local=np.sqrt((y+2.)**2+z**2)
    lay(np.clip((24.-local)/5.,0.,1.),[-.16,-.13,-.105])
    lay(np.clip((z-88.)/24.,0.,1.),[-.09,-.064,-.049])
    # Skin gathers against the bend of the two projecting joints.
    for j,bone in enumerate(STEMS):
        for index in (5,8):
            center=bone[index,:3]
            axis=unit(bone[index+1,:3]-bone[index-1,:3])
            across=unit(np.cross(axis,[-.13,.09,1.]))
            q=v-center
            projection=q@axis
            sideways=q@across
            depth=np.clip(-n[:,2],.0,1.)
            joint=np.exp(-np.sum(q*q,axis=1)/(bone[index,3]*1.23)**2)
            lay(joint,[.069,-.018,-.047])
            shift+=.74*joint
            for k,phase in enumerate([-3.5,-1.2,.89,2.71]):
                edge=projection+phase+.05*sideways**2+.28*np.sin(.76*sideways+j+k)
                crease=np.exp(-(edge/.91)**2-(sideways/6.81)**4)*joint*depth
                lay(crease,[-.184,-.151,-.122])
                shift-=crease*.52
        pad=np.exp(-np.sum((v-bone[-1,:3])**2,axis=1)/134.)
        lay(pad,[.055,-.006,-.018])
    return v+n*shift[:,None],tone

def nail(path,dorsal,width,length,rounding=.105,oval=False,loaded=False):
    # Fit a small convex nail plate to the distal pad along its outward normal.
    pos=path[-1,:3]
    d=unit(pos-path[-2,:3])
    n=unit(np.array(dorsal)-d*np.dot(d,dorsal))
    u=unit(np.cross(d,n))
    x,t=np.meshgrid(np.linspace(-1.,1.,15),np.linspace(0.,1.,17))
    x=x.flatten(); t=t.flatten()
    if oval:
        # Project a soft oval at the fingertip, with the white edge
        # rolling a little further around the outside of each plate.
        cut=np.sqrt(1.-.414*(2.*t-1.)**4)
        # The pad seated against the receiver is flatter and wider. Leave
        # the more rounded, separately sculpted pencil grip unchanged.
        seat=.822 if loaded else .765
        along=((t-.5)*np.sqrt(1.-.384*x*x)+.5-seat)*length+.088*x
    else:
        cut=1.-rounding*(2*t-1)**4
        along=(t-.60)*length+(1.-t)*x**4*1.64-t*x**6*.62
    # Aim each sample radially out from the bone. Parallel rays can miss
    # the rounded tip, lifting the nail edge on shorter fingers.
    mid=pos+d*np.minimum(0.,along)[:,None]
    radial=unit(u*x[:,None]*width*cut[:,None]*.5+d*np.maximum(0.,along)[:,None]+n*path[-1,3]*.68)
    low=np.zeros(len(mid))
    high=np.full(len(mid),13.)
    for _ in range(12):
        dist=(low+high)*.5
        val=map_coordinates(FIELD,((mid+radial*dist[:,None]-LOW)/STEP).T,order=1)
        low=np.where(val<0.,dist,low)
        high=np.where(val<0.,high,dist)
    if loaded:
        ridge=.094+.234*(1.-x**2)-.311*(1.-t)**4-.202*x**8
    else:
        ridge=.077+.19*(1.-x**2)-.23*(1.-t)**4-.19*x**8
    points=mid+radial*(dist+ridge)[:,None]
    grid=points.reshape(17,15,3)
    normal=unit(np.cross(np.gradient(grid,axis=1),np.gradient(grid,axis=0))).reshape(-1,3)
    base=np.arange(16)[:,None]*15+np.arange(14)
    faces=np.stack([base,base+1,base+15,base+15,base+1,base+16],axis=-1).reshape(-1,3)
    color=np.tile([.748,.488,.415],(len(points),1))
    color+=np.clip((t-.865-.072*x*x)*29.,0.,1.)[:,None]*[.061,.15,.117]
    color+=np.clip(1.-t*5.-x**2,0.,1.)[:,None]*[.071,.14,.11]
    color-=(x**8+(1.-t)**15)[:,None]*[.115,.086,.062]
    # Return the perimeter into the pad. At a grazing angle this narrow
    # cuticle is what connects the nail to the finger, even on coarser LODs.
    grid=np.arange(17*15).reshape(17,15)
    rim=np.r_[grid[0,:-1],grid[:-1,-1],grid[-1,:0:-1],grid[:0:-1,0]]
    edge=points[rim]
    tangent=np.roll(edge,-1,axis=0)-np.roll(edge,1,axis=0)
    side=unit(.25*unit(np.cross(tangent,normal[rim]))+.75*normal[rim])
    root=mid[rim]+radial[rim]*(dist[rim,None]-1.12)
    top=np.arange(len(edge))+len(points)
    tip=np.roll(top,-1)
    wrap=np.stack((top,top+len(edge),tip,tip,top+len(edge),tip+len(edge)),axis=-1).reshape(-1,3)
    uv=np.stack((x,t),axis=-1)
    warm=np.tile([.686,.460,.376],(len(edge),1))
    mesh("Grip","Nail",np.vstack((points,edge,root)),np.vstack((normal,side,side)),
        np.vstack((faces,wrap)),np.vstack((color,warm,warm*.97)),
        np.vstack((uv,uv[rim],np.full((len(rim),2),-1.))))

def palm():
    form()
    v,n,f=polygonize()
    skin,tone=detail(v,n)
    # At narrow joins both the field normals and the area-weighted
    # normals must remain below the displaced outer surface.
    edges=np.vstack([f[:,[i,(i+1)%3]] for i in range(3)])
    outward=n[f].mean(axis=1)
    for _ in range(32):
        faces=np.cross(skin[f[:,1]]-skin[f[:,0]],skin[f[:,2]]-skin[f[:,0]])
        refined=np.zeros_like(n)
        for i in range(3):
            np.add.at(refined,f[:,i],faces)
        refined=unit(.60*n+.40*unit(refined))
        fold=np.einsum('ij,ij->i',faces,outward)<=1.e-6
        fold|=np.einsum('ij,ij->i',faces,refined[f].mean(axis=1))<=1.e-6
        if not np.any(fold):
            n=refined
            break
        ids=np.unique(f[fold])
        adjacent=edges[np.isin(edges[:,0],ids)]
        for i in ids:
            near=adjacent[adjacent[:,0]==i,1]
            skin[i]+=(skin[near].mean(axis=0)-skin[i])*.37
    else:
        raise ValueError("A crease is folded beyond the grip surface")
    # Scale the shared 68 mm bake radius to 41 mm on the hand. There
    # are no direct lights in this contribution, only contact shadows.
    ambient=occlusion(skin*.00165,n,f)
    tone*=1.-ambient[:,None]*[.443,.506,.512]
    with node('Grip'):
        mesh("Grip","Palm",skin,n,f,tone)
        nail(THUMB,[.01,-.4,1.],12.8,13.5,.165,loaded=True)
        for j,finger in enumerate(STEMS):
            width=[10.36,10.67,9.43,7.73][j]
            length=[11.86,12.05,10.55,8.54][j]
            nail(finger,[-.17+j*.091,-1.,-.56],width,length,oval=True,loaded=True)

def sleeve():
    # Share all the tailoring, down to the frayed cuff, with the pencil hand.
    from tailor import sleeve as uniform
    uniform()

def folds():
    """Dorsal skin creases following the four authored phalanx arcs in millimetres."""
    rng=np.random.default_rng(1097)
    n=768
    y,x=np.mgrid[:n,:n]*80./n-40.
    depth=np.zeros_like(x)
    flush=np.zeros_like(x)
    dry=np.zeros_like(x)
    # Paired, sometimes broken folds taper away into the sides of the joints.
    for i,digit in enumerate(STEMS):
        for j in (5,8):
            u=x-digit[j,0]
            v=y-digit[j,1]
            size=digit[j,3]
            skew=rng.uniform(-.29,.29)
            arch=rng.uniform(.019,.065)
            phase=rng.random()*np.pi*2.
            span=np.exp(-(u/(.88*size))**4-(v/(size*.875))**2)
            flush+=span*rng.uniform(.52,.85)
            dry+=span*rng.uniform(.42,.69)
            family=skew*u+v-arch*u*u+.15*np.sin(1.56*u+phase)
            for b in range(rng.integers(4,8)):
                start=rng.uniform(-2.7,2.7)
                width=rng.uniform(.123,.34)
                run=rng.uniform(2.7,size*.85)
                offset=rng.uniform(-3.1,3.1)
                weight=rng.uniform(.42,.84)
                if b==0:
                    start=offset=0.
                    run=.78*size
                    width=.39
                    weight=1.
                h=family+offset+u*rng.uniform(-.17,.18)+rng.uniform(.05,.21)*np.sin(.89*u+rng.uniform(0.,6.))
                line=span*np.exp(-((u-start)/run)**4)
                fold=line*np.exp(-(h/width)**2)*weight
                lift=line*np.exp(-((h+width*1.8)/(1.31*width))**2)*weight
                depth+=.28*lift-.84*fold
                dry+=.19*lift-.32*fold
                flush-=.45*fold
    rgb=np.stack((.5+depth*.385,.5+flush*.389,.5+dry*.398),axis=-1)
    Image.fromarray(np.uint8(np.clip(rgb*255.,0.,255.))).save(OUT/'creases.png')

def texture():
    # One packed tile. G contains alternating V stitches, R skin pores, B fine colour noise.
    n=512
    y,x=np.mgrid[:n,:n].astype('f')/n
    r=RNG.normal(size=(n,n)).astype('f')
    def layer(radius):
        s=gaussian_filter(r,radius,mode='wrap')
        return s/s.std()
    pore=.19*layer(.56)+.077*layer(1.4)+.080*layer(4.3)
    u,v=x*12.,y*17.
    zig=v-.76*np.abs(u%1.-.5)
    knit=np.sin(zig*2*np.pi)*.145+.052*np.sin(zig*7*2*np.pi)+.108*np.cos(u*2*np.pi)
    knit+=r*.061+layer(.9)*.092+layer(4.5)*.032
    grain=.15*layer(2.1)+.12*layer(9.1)+.093*r
    pixels=np.clip(127+np.stack((pore,knit,grain),axis=-1)*255,0,255)
    Image.fromarray(pixels.astype('uint8')).save(OUT/'hand_fibers.png')

if __name__=='__main__':
    del objects['Stationery']
    palm()
    sleeve()
    texture()
    folds()
    write(OUT/'grip.glb')
