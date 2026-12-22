"""Bellwether equipment. Drawn from sections in millimetres, exported in metres.

Run from the root with python3 tools/fixtures/lamp.py. Uses the console modeller
and Blender BVH for contact dirt. +Z faces the seated operator.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'desk'))
from model import *
import aging
import model
import unseen
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw

DEST=ROOT/'game'/'fixtures'
# Exposed brass, clear-coated cast zinc, blued steel, lacquer and rubber.
BR=('c89b5b','Brass')
EDGE=('dfb779','Edge')
SHELL=('bca475','Bronze')
STEEL=('a89577','Steel')
BACK=('60533f','Steel')
CAST=('786c54','Bronze')
NICKEL=('b9af98','Edge')
BOLT=('645441','Steel')
BLACK=('181813','Rubber')
LACQUER=('211f1a','Japan')
CABLE=('191814','Rubber')
POLISH=('494338','Steel')
VOID=('0d0c0a','Rubber')
Z=rot_x(pi/2)
X=rot_z(-pi/2)
UP=np.array([0.,1.,0.])

def mm(x):
    return np.asarray(x,dtype=float)*.001

def box(center,size,mat,bevel=.4,r=None,rot=I,**kw):
    solid(mm(center),mm(size),mat,bevel*.001,None if r is None else r*.001,rot,**kw)

def disc(center,r,length,mat,b=.35,rot=I,sides=28,**kw):
    cylinder(mm(center),r*.001,length*.001,mat,b*.001,rot,sides,**kw)

def line(points,r,mat,sides=8,sub=1):
    rope(mm(points),r*.001,mat,sides,sub)

def ring(center,r,t,mat,rot=I,n=48,m=6):
    arc(mm(center),r*.001,(0,2*pi),t*.001,mat,rot@Z,n,m)

def axis(v,hint=(0.,0.,1.)):
    y=unit(np.asarray(v))
    x=unit(np.cross(y,np.asarray(hint)))
    return np.column_stack((x,y,np.cross(x,y)))

def section(profile,mat,n=64,laps=1,distort=0.):
    """Spun surface around Y. Separate seam for continuous tool marks."""
    p=mm(profile)
    if model.fine: p=thinned(p,.35*model.fine,.2)
    n=turns(p[:,0].max(),n,2*pi,8)
    theta=np.linspace(0,2*pi,n+1)[None,:]
    r=p[:,0:1]
    h=p[:,1:2]
    if distort:
        r=r+distort*.001*(.22*np.sin(theta*5+h*64)+.16*np.sin(theta*7-h*47)+.08*np.sin(theta*19+h*69))
    xyz=np.stack((r*np.cos(theta),h+0*theta,r*np.sin(theta)),-1)
    rot=np.stack((-np.sin(theta),0*theta,np.cos(theta)),-1)
    normals=unit(np.cross(np.gradient(xyz,axis=0),rot))
    uv=np.empty(xyz.shape[:2]+(2,))
    uv[:,:,0]=theta*laps/(2*pi)
    uv[:,:,1]=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))][:,None]/.252
    surface(xyz,normals,joins(len(p),n+1,False),mat,uv)

def screw(at,r=3.4,rot=Z,index=0):
    """Recessed fastener and driver kerf on the visible face."""
    with frame(mm(at),rot):
        disc((0,0,0),r*1.19,.8,VOID,.13,sides=14,fillets=1)
        disc((0,.6,0),r,1.4,NICKEL,.56,sides=18,fillets=2)
        with frame(rot=rot_y(1.173*index+.3)):
            box((0,1.3,0),(r*1.6,.1,r*.23),VOID,.04,r*.09,segments=1,fillets=1)
            box((0,1.32,r*.123),(r*1.45,.07,.12),EDGE,.025,segments=1,fillets=1)

def pivot(center,r,index):
    with frame(mm(center)):
        disc((0,0,0),r,32,CAST,1.1,Z,32)
        for sign in [-1,1]:
            side=rot_x(sign*pi/2)
            with frame((0,0,sign*.0150),side):
                disc((0,.7,0),r+1.15,2.4,BACK,.5)
                disc((0,2.25,0),r-.4,2.5,BR,.8)
                ring((0,3.35,0),r-2.0,.41,EDGE)
                disc((0,3.75,0),r*.54,1.6,BOLT,.34)
                disc((0,4.7,0),r*.48,2.2,NICKEL,.36,rot_y(index*.36),sides=6)
                screw((0,5.75,0),r*.26,I,index*3+1)

def arm(start,end,index):
    d=np.array(end)-np.array(start)
    L=np.linalg.norm(d)
    with frame(mm(start),axis(d)):
        # Two hollow pressings, not a solid beam. Oxidation remains at the
        # folded seams, where the thin raised lips have worn bright.
        for sign in [-1,1]:
            x=sign*11.4
            box((x,L*.5,0),(7.4,L-9,26),STEEL,1.05,1.8)
            box((x,L*.5,12.89),(5.55,L-29,1.65),CAST,.55,.8)
            box((x+sign*2.83,L*.5,13.15),(1.15,L-32,1.26),EDGE,.38)
            box((x-sign*2.69,L*.5,13.1),(.68,L-33,1.1),BOLT,.28)
            box((x,L*.5,-12.95),(2.8,L-28,1),BR,.3)
            for y in (17,L-17):
                box((x,y,0),(8.7,7.7,27),BACK,.72)
                screw((x,y,13.56),1.85,Z,index+int(y))
        # The sliding tensioner and protective braid sit behind the rails.
        disc((0,L*.33,-5),4.3,L*.48,LACQUER,1.2,sides=14)
        disc((0,L*.724,-5),2.45,L*.415,NICKEL,.35,sides=14)
        for y in [L*.18,L*.546]:
            disc((0,y,-5),5.0,4.5,BR,.66,sides=16)
        theta=np.linspace(0,2*pi*23,23*6+1)
        line(np.column_stack((5*np.cos(theta),np.linspace(L*.185,L*.53,len(theta)),5*np.sin(theta)-5)),.85,POLISH,3)
        line([(-4,0,1),(-3,L*.15,3),(-1,L*.77,5),(-2,L,3)],2.8,CABLE,9,4)

def vented_barrel():
    """Circular array of actual rounded slots in a drawn sheet shroud."""
    n=14
    radius=34.8
    step=2*pi/n
    width=2.52
    a=np.linspace(0,pi/2,5)
    margin=np.r_[0,width*np.sin(a),width*np.sin(a)[::-1],0]
    y=np.r_[87.,104.-width*np.cos(a),126.+width*np.cos(a)[::-1],137.]
    # Each strip joins both half bridges around a cut end.
    for j in range(n):
        start=step*j+.14
        angles=start+np.linspace(margin/radius,step-margin/radius,7).T
        normal=np.stack((np.cos(angles),angles*0,np.sin(angles)),-1)
        p=radius*normal
        p[:,:,1]=y[:,None]
        surface(mm(p),normal,joins(len(y),7,False),SHELL)
        for sign in [-1,1]:
            theta=angles[1:-1,0 if sign<0 else -1]
            yy=y[1:-1]
            wall=np.stack([np.column_stack((r*np.cos(theta),yy,r*np.sin(theta))) for r in (radius-1.83,radius)])
            faces=joins(2,len(yy),False)
            nrm=unit(np.cross(np.gradient(wall,axis=0),np.gradient(wall,axis=1)))
            if sign<0:
                nrm=-nrm
                faces=faces[:,::-1]
            surface(mm(wall),nrm,faces,BACK)
            if sign==-1:
                line(wall[-1],.24,EDGE,5)
    disc((0,111,0),31.8,53.5,VOID,.72,sides=52)
    ring((0,89,0),34.8,1.16,BR,n=72)
    ring((0,91.5,0),34.6,.53,BOLT,n=72)
    disc((0,136.8,0),35.0,5.3,CAST,2.1,sides=64)
    disc((0,139.4,0),31.5,2.6,BR,1.2,sides=56)
    for i in range(3):
        t=i*2*pi/3+.5
        screw((21*cos(t),140.6,21*sin(t)),2.3,I,i)
    disc((0,142,0),10.7,4.8,BOLT,.7,sides=10)
    disc((0,146.8,0),8.4,7.6,LACQUER,1.5)

def shade():
    theta=np.linspace(.05,1.2,31)
    p=np.column_stack((102*np.cos(theta),84.5*np.sin(theta)))
    # A rolled lip, a separate vitreous reflector, and minor irregularities
    # from spinning the steel keep the silhouette from looking injection moulded.
    section(np.vstack(([(100.6,-1),(102,.5)],p,[(35,81),(34.9,84)])),SHELL,104,3,.55)
    inner=p[::-1]-[1.9,.5]
    section(np.vstack(([(33.,81.)],inner,[(100,.8),(100.8,-1.0)])),('f0ddb5','Reflector'),88,3,.35)
    ring((0,0,0),101.3,1.8,EDGE,n=104,m=8)
    ring((0,3.1,0),101.96,.51,BR,n=104,m=6)
    ring((0,79.2,0),36.65,1.8,BR,n=80,m=8)
    disc((0,84,0),36.5,8.6,CAST,1.74,sides=64)
    ring((0,83,0),36.4,.66,EDGE,n=64)
    vented_barrel()
    # Ceramic socket and opaque opal A-19 bulb.
    disc((0,73,0),21.,22.,LACQUER,2.1)
    disc((0,63,0),18.2,17.,('aaa18b','Ceramic'),1.9)
    for y in (56.,59.,62.):
        ring((0,y,0),18.,.95,('bab195','Ceramic'),n=32)
    section([(.01,-2.7),(5,-2.5),(10,-1.5),(15,.4),(20,3),(24,6.2),(27,10),(29,16),
             (30,22),(29.4,28),(27.6,34),(24,40),(19,46),(16,51),(15,56)],('fff3cc','Opal'),56)
    # Clamping boss, hinge axle and rubber insulated top loop.
    for x,length,r,metal in [(36.,15.,12.,CAST),(46.,6.,14.,BR),(54.,15.,10.,BACK),(62.,6.,12.,BR),(72.,18.,12.,STEEL)]:
        disc((x,105.,0),r,length,metal,.72,X)
    line([(0,148,0),(3,154,-1),(15,155,-2),(31,151,-3),(45,139,-4),(54,119,-4),(62,112,-3),(77,110,-4)],3.1,CABLE,10,5)

def lamp():
    # Counterweight, felt foot and knurled push switch.
    disc((0,3.65,0),99,7.3,BLACK,1.7,sides=68)
    section([(96,4),(100,4.5),(101.8,6),(102,10),(100,22),(98,26.5),(94,29),(87,30),
             (59,34),(32,35.5),(.1,36)],CAST,80,3,.21)
    ring((0,6.8,0),101.6,.76,EDGE,n=84)
    ring((0,27.1,0),96.9,.53,BR,n=84)
    disc((-14,34,0),31,6.3,BOLT,1.)
    disc((-14,46,0),19.,21.,CAST,1.6)
    ring((-14,37.4,0),19.2,.86,EDGE)
    ring((-14,55.1,0),18.8,.93,BR)
    disc((-14,61,0),16.8,17.,BR,1.2)
    for i in range(3):
        theta=pi*(2*i/3+.4)
        screw((72*cos(theta),32.2,72*sin(theta)),3.6,I,i)
    with frame(mm((49.,30.,44.)),rot_y(.7)@rot_x(.104)):
        disc((0,3,0),11.6,3.5,BR,.8,sides=10)
        disc((0,5.,0),8.8,4.4,BOLT,.4,sides=20)
        with node("PushCap",(0,.009,0)):
            disc((0,10.,0),6.7,11.,LACQUER,1.1,sides=32)
            ring((0,12.,0),6.66,.27,POLISH,n=28,m=5)
    rot=rot_z(-.252)@rot_x(-.035)
    origin=np.array((-206,343,-9))-rot@np.array([0,24,0])
    with frame(mm(origin),rot):
        shade()
    a=np.array([-14,75,0])
    b=np.array([76,298,-14])
    c=origin+rot@np.array([81.0,105,0])
    arm(a,b,0)
    arm(b,c,1)
    for i,(pt,r) in enumerate(zip((a,b,c),(16,17,18))):
        pivot(pt,r,i)
    line([(-4,88,-9),(10,98,-14),(29,83,-20),(44,54,-22),(46,30,-22)],3.1,CABLE,9,6)
    disc((46,32,-22),5.2,6,LACQUER,.84)
    line([(0,14,-93),(0,12,-109),(4,4,-127),(23,3.25,-165),(49,3.25,-231),
          (42,3.25,-299),(39,3.25,-358),(39,3.25,-377),(39,3.25,-384.5),
          (39,1.4,-389.1),(39,-3.,-391),(39,-10.,-391),(39,-30.,-391),
          (39,-75.,-391),(39,-132.,-391)],3.2,CABLE,10,8)
    disc((0,14,-100),5.6,17,LACQUER,1.2,Z)

def mic_basket():
    """The windscreen has two woven layers above a black cloth capsule."""
    count=30
    a=np.linspace(0,pi/2,9)
    h=np.r_[np.linspace(28,43,8)[:-1],43+12*np.sin(a)]
    r=np.r_[np.full(7,16.25),16.25*np.cos(a)]
    core=np.column_stack((np.maximum(r-.68,.01),h-.33))
    section(core,('151210','Rubber'),44)
    phi=2*pi*np.arange(count)/count
    k=np.arange(len(r))
    for i,t in enumerate(phi):
        # Basket weave is crossed over and under on alternating strands.
        shim=.22*np.cos(pi*(k+i))
        bend=t+.35*(h-28)/27
        radial=r+shim
        line(np.column_stack((radial*np.cos(bend),h,radial*np.sin(bend))),.35,POLISH,5)
    for j in range(len(h)-1):
        phi=2*pi*np.arange(17)/16
        line(np.column_stack((r[j]*np.cos(phi),0*phi+h[j],r[j]*np.sin(phi))),.32,BACK,5)
    disc((0,54.42,0),3.2,1.1,BOLT,.42,sides=12)

def corrugation(points):
    """An interlocked spiral strip along the centre of a sprung microphone neck."""
    from scipy.interpolate import CubicSpline
    p=mm(points)
    stations=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    curve=CubicSpline(stations,p)
    laps=round(stations[-1]/.00245)
    s=np.linspace(0,stations[-1],laps*4+1)
    tangent=unit(curve(s,1))
    u=unit(np.cross(tangent,[0,0,1]))
    v=np.cross(u,tangent)
    a=np.linspace(0,2*pi,9)
    radial=np.cos(a)[None,:,None]*u[:,None,:]+np.sin(a)[None,:,None]*v[:,None,:]
    angle=laps*2*pi*(s[:,None]/s[-1])+a[None,:]
    radius=.00495+.000213*np.cos(angle)
    xyz=curve(s)[:,None,:]+radius[:,:,None]*radial
    n=unit(np.cross(np.gradient(xyz,axis=0),np.cross(radial,tangent[:,None,:])))
    surface(xyz,n,joins(len(s),len(a),False),('35332e','Japan'))

def mic():
    disc((0,1.9,0),59.,3.8,BLACK,1.3,sides=68)
    section([(56.,2.8),(59.3,3.4),(60.8,4.7),(61,7),(60.2,18.8),(59.7,21),
             (58.2,22.2),(56.1,23.3),(48.,24.6),(38.5,26.8),(29.,28.1),(.1,28.7)],LACQUER,72,2)
    ring((0,5.,0),60.6,.57,POLISH,n=72)
    ring((0,21.6,0),58.6,.48,POLISH,n=72)
    for i,theta in enumerate([.28,pi-.28,pi*1.5]):
        screw((48.*cos(theta),24.64,48.*sin(theta)),2.81,I,i+3)
    with frame(mm((-6.,0.,-12.))):
        section([(26.,26.),(26.,28.),(22.,29.),(21.,35.5),(19.,37.5),(15.,38.5),(.1,39.)],POLISH,48)
        ring((0,28.2,0),24.3,.55,BR)
        disc((0,38.,0),14.5,5.2,STEEL,.7,sides=16)
        disc((0,43.4,0),11.9,8.,LACQUER,1.1)
        ring((0,46.,0),11.7,.63,NICKEL)
        for i in range(4):
            disc((0,47+2.5*i,0),9.6-.72*i,2.3,LACQUER,.52,sides=22)
    # A press-to-talk paddle over a recessed switch. The PTT jewel goes
    # dark on release. The operator can see it past the tip of the capsule.
    with frame(mm((0,25.6,32.9)),rot_x(.114)):
        box((0,.4,0),(43,3.,18.),VOID,1.35,3.)
        box((0,.74,0),(40.,3.4,15.3),BACK,1.,2.6)
        with node("Paddle",(0,.0033,0)):
            box((0,3.8,0),(37.,5.6,13.1),LACQUER,1.5,2.6)
            for z in [-3.,0.,3.]:
                box((0,6.53,z),(30.,.66,.97),POLISH,.23,.43,segments=2)
    with frame(mm((24.,26.7,14.9)),rot_z(-.082)@rot_x(.05)):
        disc((0,.4,0),4.35,2.1,BR,.54,sides=24)
        disc((0,1.15,0),3.17,1.61,BLACK,.29,sides=22)
        disc((0,2.2,0),2.5,2.2,('651807','Live'),.89,sides=18)
    a=unit(np.array([.789,.391,.472]))
    root=np.array([82.,231.,-4.])-55*a
    corrugation([(-6.,53.,-12.),(-6.,94.,-14.),(-5.,131.,-19.),(-1.,165.,-26.),(11.,192.,-34.),root-13.*a,root])
    with frame(mm(root),axis(a)):
        disc((0,.5,0),6.35,8.,POLISH,.65,sides=22)
        ring((0,3.,0),6.5,.56,BR)
        section([(7.,4.),(8.,5.),(8.,7.),(11.,9.),(12.,14.),(15.,21.),(15.4,26.),(14.,28.)],LACQUER,36)
        disc((0,9.,0),10.3,2.3,BOLT,.52,sides=32)
        disc((0,18.6,0),14.3,6.6,POLISH,.48,sides=40,taper=.05)
        ring((0,15.8,0),14.14,.57,BR)
        ring((0,22.,0),15.31,.74,BR)
        disc((0,25.9,0),16.7,5.9,BOLT,.94,sides=40)
        ring((0,28.,0),16.,.85,NICKEL)
        mic_basket()
    # Cable hugs the rear lip of the base, turns left before the radio and
    # slips behind the receiver. The moving operator is on the positive Z side.
    line([(0.,13.,-56.),(-16.,7.,-66.),(-55.,3.,-68.),(-154.,3.,-65.),
          (-211.,3.,-75.),(-227.,3.,-117.),(-230.,3.,-204.),
          (-251.,3.,-307.),(-231.,3.,-373.),(-230.,3.15,-423.),(-228.,3.15,-445.),
          (-228.,3.15,-452.5),(-228.,1.3,-457.1),(-228.,-3.,-459.),(-228.,-10.,-459.),
          (-228.,-30.,-459.),(-228.,-75.,-459.),(-228.,-132.,-459.)],3.1,CABLE,10,4)
    disc((0,13.,-59.),5.4,10.,LACQUER,1.1,Z)

def finish():
    """Keep spun UVs around the shade. Project grain on rails and cast parts."""
    v,n,f,items=[],[],[],[]
    offset=0
    for name,mats in objects.items():
        for key,group in mats.items():
            for i,(pos,nrm,col,uv,faces) in enumerate(group):
                # Some narrow folds meet at a common vertex. Drop zero-area
                # triangles before evaluating the shadows and writing glTF.
                a,b,c=pos[faces].transpose(1,0,2)
                signed=np.cross(b-a,c-a)
                assert np.all(np.sum(signed*nrm[faces].mean(axis=1),axis=1)>-1.e-10)
                faces=faces[np.linalg.norm(signed,axis=1)>1.e-15]
                group[i]=pos,nrm,col,uv,faces
                v.append(pos+origins[name])
                n.append(nrm)
                f.append(faces+offset)
                items.append((name,key,group,i))
                offset+=len(pos)
    xyz,nrm,faces=map(np.vstack,(v,n,f))
    assert np.isfinite(xyz).all() and np.isfinite(nrm).all()
    assert np.allclose(np.linalg.norm(nrm,axis=-1),1.,atol=.0001)
    print("Bounds (mm)",(xyz.min(axis=0)*1000).round(1),(xyz.max(axis=0)*1000).round(1))
    occ=aging.occlusion(xyz,nrm,faces)
    offset=0
    for name,key,group,i in items:
        pos,normals,colors,uv,ff=group[i]
        factor=occ[offset:offset+len(pos),None]
        offset+=len(pos)
        if not uv.any():
            uv=(pos+origins[name])@np.array([[4.12,-.42],[.77,3.82],[1.91,-3.46]])
        # The grain pass runs in Compatibility. These values are per-vertex
        # linear glTF colors, so dark metals can retain texture under rain.
        tint=colors**.72
        if key not in ['Opal','Live']:
            tint*=1.-.61*factor
        group[i]=(pos,normals,tint,uv,ff)

def surface_map():
    """Tiling 252 mm coupon. Red oxide, green roughness, BA tangent offsets."""
    n=1024
    rng=np.random.default_rng(1386)
    def field(radius):
        a=gaussian_filter(rng.normal(size=(n,n)),sigma=radius,mode='wrap')
        return a/a.std()
    powder=field(.54)
    tarnish=field(15)*.65+field(5)*.58+field(47)*.46+field(1.3)*.52+powder*.21
    brush=field((.51,14))
    oxid=np.clip((tarnish-1.11)*1.2,0,1)
    pits=np.clip((powder*.69+tarnish*.44-1.41)*1.5,0,1)
    marks=Image.new('L',(n,n))
    d=ImageDraw.Draw(marks)
    for j in range(960):
        x,y=rng.integers(12,n-12,2)
        length=rng.exponential(11.)
        angle=rng.uniform(-.22,.22) if j%3 else rng.uniform(-pi,pi)
        x2,y2=x+length*cos(angle),y+length*sin(angle)
        if min(x2,y2)>1 and max(x2,y2)<n-2:
            d.line((x,y,x2,y2),fill=int(rng.integers(72,224)))
    cuts=np.asarray(marks)/255.
    height=field(7)*.21+field(1.04)*.105+powder*.036+brush*.043-oxid*.14-pits*.57-cuts*.43
    dh=np.gradient(height)
    oxide=.12+tarnish*.084+oxid*.49+pits*.43-cuts*.38
    finish=.39+brush*.042+tarnish*.058+powder*.052+oxid*.28+pits*.18-cuts*.29
    packed=np.stack((oxide,finish,.5-dh[1],.5-dh[0]),-1)
    Image.fromarray(np.clip(packed*255,0,255).astype(np.uint8)).save(DEST/'mill.png')

# Where desk.gd puts them.
STAND={'lamp':np.array([.691,.7602,-.14]),'mic':np.array([-.038,.7602,-.072])}

def clear():
    for table in (objects,parents,origins):
        for key in list(table):
            if key!='Stationery':
                del table[key]
    objects['Stationery'].clear()
    model.leads.clear()

if __name__=='__main__':
    DEST.mkdir(exist_ok=True,parents=True)
    for key,build in [('lamp',lamp),('mic',mic)]:
        clear()
        model.fine=.00024
        build()
        finish()
        unseen.strip(objects,ROOT,('Stationery',),lambda node,pos:pos+origins[node]+STAND[key],on_desk=True)
        write(DEST/(key+'.glb'))
    surface_map()
