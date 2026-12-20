"""County uniform. A washed twill overshirt with a fraying turned-back cuff.
Coordinates in millimetres. The partial roll of fabric follows the wrist,
with the side facing the light folded once against the sleeve seam.
"""
import numpy as np
import grip as g
from model import node, objects, unit, joins


def loft(key, profile, tint, sides):
    a=np.linspace(0.,2.*np.pi,sides+1)[None,:]
    z,rx,ry=np.array(profile).T[:,:,None]
    # A cloth band wrapped round the wrist. Turn the folded edge so the
    # old seam follows the metacarpal rather than a geometric cylinder.
    angle=a+.056*np.sin(z*.087+a*2.)+.0031*z
    s=a-.53
    high=np.exp(-((z-79.)/68.)**2)
    soft=np.sin(3.*s-.021*z)
    bias=np.cos(s+.17)+.352*np.sin(2.*a-.1)
    jitter=.16*np.cos(a*27.+.13*z)+.26*np.sin(a*17.+.06*z)
    turn=2.95*bias+2.1*soft
    if key=='Wool':
        turn+=np.sin(a*4.+z*.064)*2.29+np.cos(2.*a+1.1)*4.71*high
        r=1.68*np.cos(6.*a-.054*z)+1.11*np.cos(11.*a+.016*z)
        r+=2.19*np.cos(a*2.-.038*z)
        r+=3.32*np.sin(.149*z+1.83*np.sin(3.*a+.022*z))*high
        r+=1.21*np.cos(.362*z+1.91*np.sin(4.*a-.039*z))*high
        r+=1.11*np.sin(.091*z+3.*a)+jitter
    elif key=='Cuff':
        turn+=-1.53*np.cos(4.*a+.021*z)+.41*np.sin(8.*a-.062*z)
        r=.61*np.cos(6.*a+.083*z)+.87*np.sin(3.*a-.132*z)
        r+=.78*np.sin(7.*a+.11*z)+.43*np.cos(12.*a-.068*z)+jitter
        r+=1.31*np.sin(.182*z+1.38*np.sin(4.*a+.041*z))
    else:
        r=.58*np.sin(a*9.-z*.066)+jitter
        turn*=.53
    if key=="Wool":
        r*=.51
        turn*=.73
    if key=="Cuff":
        r*=.52
        turn*=.59
    x=(rx+r)*np.cos(angle)
    y=(ry+r)*np.sin(angle)
    zz=z+turn
    p=np.stack((x,y,zz),axis=-1)
    tangent=np.gradient(p,axis=1)
    tangent[:,0]=tangent[:,-1]=(p[:,1]-p[:,-2])*.5
    n=unit(np.cross(tangent,np.gradient(p,axis=0)))
    # Edge-to-edge check alignment across the longitudinal seam.
    u=np.broadcast_to(a*7./(2.*np.pi),x.shape)+np.sin(3.*a+.03*z)*.013
    v=zz*.027+np.sin(2.*a+.13*z)*.024
    uv=np.stack((u,v),axis=-1)
    row=sides+1
    i=np.arange(len(z)-1)[:,None]*row+np.arange(sides)
    triangles=np.stack([i,i+1,i+row,i+row,i+1,i+row+1],axis=-1).reshape(-1,3)
    shade=np.clip(.947+.061*r,.36,1.16)
    if key=='Cuff':
        shade*=np.clip(.64+(rx-32.)*.068,.27,1.)
        shade*=np.clip(1.-(z-34.)*.024,.22,1.)
        shade*=1.-.31*np.exp(-((z-12.91)/.8)**2)-.19*np.exp(-((z-37.3)/.78)**2)
    elif key=='Wool':
        shade*=np.clip(.78+(z-55.)*.012,.26,1.)
    else:
        shade*=np.clip(.69-(z-5.)*.021,.25,.82)
    g.mesh('Sleeve',key,p.reshape(-1,3),n.reshape(-1,3),triangles,
           shade.reshape(-1,1)*np.array(tint),uv.reshape(-1,2))


def fiber(key, center, up, radius, color, taper=True):
    d=unit(np.gradient(center,axis=0))
    across=unit(np.cross(d,up))
    normal=unit(np.cross(across,d))
    arc=np.arange(4)*np.pi/2.
    radial=normal[:,None]*np.cos(arc[:,None])+across[:,None]*np.sin(arc[:,None])
    tapering=(1.-.92*np.linspace(.0,1.,len(d))**1.43) if taper else np.ones(len(d))
    p=center[:,None]+radial*radius*tapering[:,None,None]
    tint=np.broadcast_to(color,(len(d)*4,3))
    # Negative first coordinate marks the worn threads without a new
    # material. Direction and reach stay in sync with the parent cloth.
    u=np.zeros((len(d)*4,2))
    u[:,0]=-1.
    g.mesh('Sleeve',key,p.reshape(-1,3),radial.reshape(-1,3),joins(len(d),4)[:,::-1],tint,u)


def selvedge(key, sides, row, count, tint, loose, seed):
    v,n,c,uv,f=objects['Sleeve'][key][0]
    p=v.reshape(-1,sides+1,3)[row]*1000.
    normals=n.reshape(-1,sides+1,3)[row]
    def at(q):
        i=int(q%sides)
        b=q%1.
        return p[i]*(1.-b)+p[i+1]*b,unit(normals[i]*(1.-b)+normals[i+1]*b)
    for a in np.arange(count)*sides/count:
        p0,n0=at(a-.073)
        p1,n1=at(a+sides/count+.063)
        forward=unit(p1-p0)
        normal=unit(n0+n1)
        side=unit(np.cross(forward,normal))
        t=np.linspace(.0,1.,7)[:,None]
        height=seed.uniform(.59,.98)
        center=p0+(p1-p0)*t+normal*(np.sin(np.pi*t)*height-.29)
        center+=side*np.cos(np.pi*t*1.5+seed.uniform(.0,5.1))*seed.uniform(.04,.28)
        color=np.array(tint)*seed.uniform(.83,1.21)
        fiber(key,center,normal,seed.uniform(.17,.26),color,False)
        # Strands escape predominantly at the exposed edge, often in pairs.
        if seed.random()>=loose: continue
        length=seed.uniform(1.79,7.4)
        direction=unit(normal*.245+side*seed.choice([-1.,1.])+forward*seed.uniform(-1.4,1.4))
        for i in range(seed.integers(1,5)):
            t=np.linspace(.0,1.,9)[:,None]
            center=p0+t*direction*length*seed.uniform(.77,1.36)+normal*(seed.uniform(.49,1.31)*np.sin(np.pi*t)-.02)
            center+=forward*((.23+t*.57)*np.sin(np.pi*1.32*t+seed.uniform(1.,4.)))
            fiber(key,center,normal,seed.uniform(.093,.159),color*seed.uniform(1.1,1.52))


def sleeve():
    seed=np.random.default_rng(7650)
    with node('Sleeve'):
        loft('Shirt',[(17,21,14),(7,25,19),(4,28,21),(3,29,22),(4,30,23),(7,31,24),
                      (10,31,24.5),(17,32,25),(28,33,26),(35,33,26)],(.204,.183,.161),88)
        loft('Cuff',[(31,27,18),(15,28,20),(10,30,22.4),(7,31.4,24),(6,33,25.6),(6.4,35,27.1),
                     (7.6,36,28.3),(9,36.4,28.9),(11.75,36.7,29.1),(12.8,36.3,28.7),(14,36.8,29.3),
                     (16,37.4,29.7),(19,37.5,30),(23,37.6,30.4),(27,38.1,30.7),(31,38.2,31.4),
                     (35.5,38.8,32.4),(37.3,38.4,31.9),(38.8,39.3,32.9),(40,40,33.6),
                     (42.3,40.1,33.8),(44.1,39.5,33.4),(46,38.8,32.5),(49,38.2,32.6),
                     (53,37.6,31.6),(58,35.4,30.)],(.182,.178,.165),144)
        loft('Wool',[(63,29,23),(52,34,28),(47,37,31),(44,39,33),(43,41,35.3),(43.3,43,37.6),
                     (45,44.7,39),(47,45.4,39.9),(49,45.2,40.3),(52,46.1,41.6),(56,47.4,42.3),
                     (60,47,42),(64,45.3,40.6),(68,45.1,40.4),(72,46.6,41.1),(76,49,43.3),
                     (82,51.6,45.2),(87,50.4,45),(91,48.8,43.3),(96,48.3,42.7),(101,49.6,44.1),
                     (106,51.6,45.3),(112,52,45.6),(120,50,44),(129,48,42),(138,51,46),(149,52,46),
                     (166,51,46),(191,53,47),(220,55,49),(250,56,51),(310,58,54),(360,54,49),
                     (390,53,48)],(.197,.193,.182),112)
        selvedge('Cuff',144,7,82,(.338,.285,.208),.36,seed)
        selvedge('Cuff',144,17,69,(.268,.239,.196),.084,seed)
        selvedge('Wool',112,5,88,(.521,.439,.317),.81,seed)
        selvedge('Wool',112,7,87,(.301,.228,.163),.19,seed)
