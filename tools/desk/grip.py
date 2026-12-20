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
from model import objects, node, write, unit, OUT

STEP=1.53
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
    # Four independent lengths and splay angles. The central two fingers wrap deepest.
    for i,(x0,width,reach,splay) in enumerate([(-27.3,9.10,-.27,-1.22),(-8.4,9.32,4.5,-.23),(10.3,8.68,1.8,.58),(27.,7.61,-5.82,.92)]):
        curve=[
            (x0*.86,31.,32.,width+2.7),
            (x0*.98,32.,17.,width+2.2),
            (x0,29.,6.,width+1.45),
            (x0+splay*.5,25.6,-6.,width+.6),
            (x0+splay,22.,-17.4,width+.14),
            (x0+splay,16.,-26.9,width+.2),
            (x0+splay*.85,6.,-31.9,width-.7),
            (x0+splay*.69,-6.,-32.,width-1.2),
            (x0+splay*.45,-16.,-27.9,width-1.28),
            (x0+splay*.16,-23.,-19.5,width-1.9),
            (x0-splay*.3,-24.5,-10.+reach,width-2.24)]
        curve=np.array(curve)
        curve[:,1]-=(x0/30.)**2*1.3
        if i==3:
            curve[:,2]+=np.linspace(6,0,len(curve))
        # Fingers converge around the grip. A rounded path keeps the fine
        # valleys between joints without long bumps at the segment joins.
        curl=np.linspace(0.,1.,len(curve))**2
        curve[:,0]+=curl*[3.14,1.43,-.54,-2.09][i]
        curve[:,1]+=curl*[.96,-1.06,-.38,1.32][i]
        curve[5:9,3]+=[.32,-.24,-.17,.37]
        curve[4:9,2]+=np.array([-.17,-.82,-1.12,-1.48,-.75])*[.13,1.,.52,-.14][i]
        segment(curve[:4],5.6)
        smooth=CubicSpline(np.arange(11),curve,axis=0)(np.linspace(3.,10.,25))
        segment(smooth,.44)
        STEMS.append(curve)
    # Thenar pad, web and a folded thumb opposing the fingertips.
    segment([(-12.,28.,60.,13.4),(-22.,24.,48.,15.9),(-29.,22.,37.,15.),(-32.,24.,23.,11.4),(-29.,29.,13.,9.3)],4.3)
    THUMB=np.array([
        (-17.,26.,57.,13.5),(-27.,23.,49.,14.6),(-34.,15.,43.,13.1),
        (-39.,8.,37.,12.2),(-39.,-1.,33.,11.),(-34.5,-11.,30.,10.3),
        (-27.,-19.,25.,9.6),(-16.,-24.,17.,8.5)])
    segment(THUMB,1.9)
    # Negative mould from the arched Bakelite spine. Establish broad contact patches.
    handle_y=-30.*(x/116.)**2
    rv=16.+1.9*(x/48.)**2
    rh=22.5+2.6*(x/48.)**2
    cut=((np.abs((y-handle_y)/rv)**3.1+np.abs(z/rh)**3.1)**(1/3.1)-1.)*rv
    FIELD[:]=-blend(-FIELD,cut+1.,1.32)
    FIELD[:]=gaussian_filter(FIELD,.53)

def polygonize():
    inside=FIELD<0.
    base=inside[:-1,:-1,:-1]
    crosses=np.zeros_like(base)
    for x,y,z in np.ndindex(2,2,2):
        crosses|=base^inside[x:x+SIZE[0]-1,y:y+SIZE[1]-1,z:z+SIZE[2]-1]
    ijk=np.argwhere(crosses)
    lookup=np.full(base.shape,-1,dtype=int)
    lookup[tuple(ijk.T)]=np.arange(len(ijk))
    sums=np.zeros_like(ijk,dtype='f')
    tally=np.zeros(len(ijk),dtype='f')
    faces=[]
    eye=np.eye(3,dtype=int)
    for i in range(3):
        axis,u,v=eye[i],eye[(i+1)%3],eye[(i+2)%3]
        for a in [np.zeros(3,dtype=int),u,v,u+v]:
            start=ijk+a
            p=FIELD[tuple(start.T)]
            q=FIELD[tuple((start+axis).T)]
            ids=np.flatnonzero((p<0.)^(q<0.))
            t=p[ids]/(p[ids]-q[ids])
            sums[ids]+=a+t[:,None]*axis
            tally[ids]+=1.
            if np.any(a):
                continue
            origins=ijk[ids]
            quads=np.stack([lookup[tuple((origins-offset).T)] for offset in (u+v,v,np.zeros(3,dtype=int),u)],axis=-1)
            quads[p[ids]>=0]=quads[p[ids]>=0,::-1]
            quads=quads[(quads>=0).all(axis=1)]
            faces.extend([quads[:,[0,1,2]],quads[:,[2,3,0]]])
    vertices=ijk+sums/tally[:,None]
    normals=unit(np.stack([map_coordinates(g,vertices.T,order=1) for g in np.gradient(FIELD)],axis=1))
    return LOW+vertices*STEP,normals,np.vstack(faces)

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
        for j,h in enumerate([12.8,15.6,-9.6,-12.1]):
            dist=y-h-.39*np.sin(u*.63+j)-.13*u-.059*u**2
            groove=np.exp(-(dist/.91)**2-((x-x0)/6.1)**4)*np.clip(-n[:,2],0.,1.)
            lay(groove,[-.104,-.096,-.077])
            shift-=groove*.34
        # Pads swell slightly across the knuckles, with a small hollow
        # between the two joints and a tendon running down each digit.
        back=np.clip(-n[:,2],0.,1.)
        finger=np.exp(-((x-x0)/6.7)**4-((y-3.)/19.)**4)*back
        knuckle=finger*(.9*np.exp(-((y-14.)/5.2)**2)+.64*np.exp(-((y+11.)/3.7)**2))
        tendon=finger*np.exp(-((u-.083*y)/2.91)**2)
        lay(tendon,[.031,.029,.025])
        lay(knuckle,[.024,-.051,-.024])
        shift+=.69*knuckle+.24*tendon-.29*finger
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
    return v+n*shift[:,None],tone

def nail(path,dorsal,width,length):
    # Fit a small convex nail plate to the distal pad along its outward normal.
    pos=path[-1,:3]
    d=unit(pos-path[-2,:3])
    n=unit(np.array(dorsal)-d*np.dot(d,dorsal))
    u=unit(np.cross(d,n))
    x,t=np.meshgrid(np.linspace(-1.,1.,15),np.linspace(0.,1.,17))
    x=x.flatten(); t=t.flatten()
    cut=1.-.105*(2*t-1)**4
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
    # Keep the soft gradients of the skin field while recovering the
    # displaced knuckles and the steep creases between adjacent fingers.
    faces=np.cross(skin[f[:,1]]-skin[f[:,0]],skin[f[:,2]]-skin[f[:,0]])
    refined=np.zeros_like(n)
    for i in range(3):
        np.add.at(refined,f[:,i],faces)
    n=unit(.60*n+.40*unit(refined))
    # Scale the shared 68 mm bake radius to 41 mm on the hand. There
    # are no direct lights in this contribution, only contact shadows.
    ambient=occlusion(skin*.00165,n,f)
    tone*=1.-ambient[:,None]*[.256,.343,.357]
    with node('Grip'):
        mesh("Grip","Palm",skin,n,f,tone)
        nail(THUMB,[.01,-.4,1.],12.8,13.5)
        for j,finger in enumerate(STEMS):
            nail(finger,[0.,-1.,-.4],10.8-j*.6,11.8-j*.55)

def sleeve():
    # Adjacent shirt edge, ribbed cuff and a gathered wool sleeve. Axis follows +Z.
    def loft(key,profile,tint,sides=72):
        a=np.linspace(0,2*np.pi,sides+1)[None,:]
        z,rx,ry=np.array(profile).T[:,:,None]
        r=np.zeros((len(z),sides+1))
        if key=='Cuff':
            r+=.78*np.cos(30*a+.021*z)+.38*np.cos(5*a-.15*z)+.72*np.cos(3*a+.1*z)
        elif key=='Wool':
            r+=1.35*np.cos(10*a+.03*z)+2.16*np.sin(4*a-.008*z)
            r+=2.9*np.sin(.121*z+np.sin(3*a+.02*z)*1.95)*np.exp(-((z-92.)/61.)**2)
        else:
            r+=.91*np.sin(7*a+.045*z)+.43*np.cos(17*a-.092*z)
        x=(rx+r)*np.cos(a)
        y=(ry+r)*np.sin(a)
        zz=z+np.cos(a)*(1.75 if key=="Shirt" else 3.5)+np.cos(3*a)*1.16
        verts=np.stack((x,y,zz),axis=-1)
        tangent=np.gradient(verts,axis=1)
        tangent[:,0]=tangent[:,-1]=(verts[:,1]-verts[:,-2])*.5
        n=unit(np.cross(tangent,np.gradient(verts,axis=0)))
        uv=np.stack((np.broadcast_to(a*6/(np.pi*2),x.shape),zz*.026),axis=-1)
        row=sides+1
        i=np.arange(len(z)-1)[:,None]*row+np.arange(sides)
        triangles=np.stack([i,i+1,i+row,i+row,i+1,i+row+1],axis=-1).reshape(-1,3)
        shade=np.clip(.94+.052*r,.46,1.09)
        if key=='Shirt':
            shade*=np.clip(1.-(z-10.)/29.,.4,1.)
        if key=='Wool':
            shade*=np.clip(.80+(z-50.)*.014,.64,1.)
        mesh("Sleeve",key,verts.reshape(-1,3),n.reshape(-1,3),triangles,shade.reshape(-1,1)*tint,uv.reshape(-1,2))
    with node('Sleeve'):
        loft('Shirt',[(20,22,17),(7,24,18),(4,26,20),(3,28,21),(4,30,22),(6,31,24),(9,31.3,24.7),(11,31,24.5),(14,32,25),(21,33,26),(33,34,27)],np.array([.46,.57,.48]))
        loft('Cuff',[(27,27,19),(17,30,22),(14,31.8,23.8),(14,34,26),(15,36,28),(18,36,28.5),(21,36.7,29.6),(24,36,29.2),(26,36.5,29),(33,36.9,29.6),(41,37.3,30.3),(49,39,32),(54,39.5,33.4),(60,39,34),(64,40,35),(68,34,30)],np.array([.113,.194,.20]),96)
        loft('Wool',[(65,34,28),(56,39,34),(53,41,35),(53,43,38),(56,45,40),(62,46,42),(69,45,41),(77,44,40),(82,47,41),(88,51,44),(94,52,46),(102,50,45),(111,47,43),(122,49,44),(137,52,46),(151,51,45),(179,49,44),(208,53,47),(247,56,51),(277,55,51),(320,58,54),(360,54,49),(390,52,47)],np.array([.164,.231,.245]),56)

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
    write(OUT/'grip.glb')
