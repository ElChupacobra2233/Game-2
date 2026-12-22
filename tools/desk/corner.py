"""The far corner of the desk: the photograph in its frame and a can of pencils."""
from model import *

TIN='a89f8b'
RUST='4a2a16'
GILT='a5854a'
LACQUER='38220f'
RUBBED='7c5632'

def tinted(v,n,f,mat,shade):
    """A part with a colour of its own at every corner."""
    surface(v,n,f,('ffffff',mat))
    v,n,_,uv,f=objects[current][mat][-1]
    turn=np.sum(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f[:,0]],-1)<0.
    f=f.copy()
    f[turn]=f[turn][:,::-1]
    objects[current][mat][-1]=(v,n,np.asarray(shade,float).reshape(-1,3),uv,f)

def mix(a,b,t):
    a,b=(color(k) if isinstance(k,str) else k for k in (a,b))
    t=np.asarray(t,float)[...,None]
    return a*(1.-t)+b*t

def moulding(wide,high,runs,rng):
    """Four mitred lengths round an opening, given by half its sides. A run is
    a stretch of the profile without a sharp corner: outward, forward in mm."""
    for side in range(4):
        out=rot_z(side*pi*.5)@np.array([1.,0,0])
        along=rot_z(side*pi*.5)@np.array([0,1.,0])
        reach,half=(wide,high) if side%2==0 else (high,wide)
        for mat,base,profile in runs:
            p=np.array(profile)*.001
            step=np.gradient(p,axis=0)
            slope=unit(np.stack((-step[:,1],step[:,0]),-1))
            length=half+p[:,0]
            # Dirt sits in the mitre, the lacquer has gone from the crown.
            near=np.array([0.,.0008,.003,.011,.028])
            t=np.concatenate([np.stack([-1.+near/k for k in length],1),np.zeros((1,len(p))),np.stack([1.-near[::-1]/k for k in length],1)])
            clear=np.concatenate([near,[1.],near[::-1]])[:,None]+0*t
            pos=out*(reach+p[:,0])[None,:,None]+along*(t*length)[:,:,None]+np.array([0,0,1.])*p[:,1][None,:,None]
            nrm=np.broadcast_to(out*slope[:,0:1]+np.array([0,0,1.])*slope[:,1:],pos.shape)
            worn=np.clip((slope[:,1]-.90)*7.,0,1)*(p[:,1]>.0165)*rng.uniform(.15,.8,(len(t),1))
            shade=mix(base,RUBBED,worn if mat=='Gloss' else 0.*worn)
            shade=shade*(1.-.72*np.exp(-clear/.0011))[:,:,None]
            tinted(pos,nrm,joins(len(t),len(p),False),mat,shade)

def picture(photo):
    """The first night shift, 1965. The easel leg behind it is card."""
    rng=np.random.default_rng(1965)
    moulding(.1225,.082,[
        ('Gloss','1c1008',[(0,11.),(0,14.)]),
        ('Metal',GILT,[(0,14.),(.35,14.65),(1.1,15.0),(1.9,14.8),(2.5,14.)]),
        ('Gloss',LACQUER,[(2.5,14.),(2.9,13.5),(3.7,13.6),(5.0,14.7),(6.2,16.3)]),
        ('Gloss',LACQUER,[(6.2,16.3),(6.9,17.3),(8.3,18.0),(9.9,17.8),(11.2,16.8),(11.9,15.2)]),
        ('Gloss',LACQUER,[(11.9,15.2),(12.2,13.),(12.2,4.),(12.2,-5.)]),
        ('Gloss','1c1008',[(12.2,-5.),(4.,-5.)]),
    ],rng)
    solid((0,0,.0028),(.262,.181,.013),('4c4032','Ink'),.0006,.001)
    quad((0,0,.0117),.249,.168,photo)
    solid((0,-.0319,-.0343),(.048,.1182,.0032),('443630','Ink'),.0006,.001,rot=rot_x(.50))

RADIUS=.0371
HEIGHT=.1012
def tin():
    """A soup can without its label. It has been dropped once."""
    rng=np.random.default_rng(303)
    bead=[(36.1-.42*np.cos(k*pi*.5),24.+k*2.15) for k in range(25)]
    out=[(33.2,.9),(36.3,.0),(37.6,.5),(37.8,1.5),(37.1,2.5),(36.3,3.2),(36.1,8.),(36.1,16.),*bead,(36.1,83.),(36.1,92.),(36.4,97.3),(37.3,98.1),
         (37.8,99.2),(37.5,100.5),(36.6,101.2),(35.8,100.6),(35.6,99.),(35.3,95.),(31.5,86.),(31.5,4.),(.15,4.)]
    p=np.array(out)*.001
    a=np.linspace(0,2*pi,41)[:-1]
    r=p[:,0:1]-.0031*np.exp(-((np.angle(np.exp(1j*(a-3.45)))/.30)**2+((p[:,1:]-.071)/.0125)**2))*(p[:,0:1]>.0325)
    # Not one of these stays round in a drawer full of staplers.
    r=r*(1.+.010*np.cos(2.*a+.8)*np.clip(p[:,1:]/.1,0,1))
    pos=np.stack((r*np.cos(a),p[:,1:]+0*r,r*np.sin(a)),-1)
    nrm=unit(np.cross(np.gradient(pos,axis=0),np.roll(pos,-1,axis=1)-np.roll(pos,1,axis=1)))
    k=np.arange(len(p))
    inside=np.clip((k-(len(p)-5.))*.6,0,1)[:,None]+0*r
    drift=sum(np.sin(a*m+rng.uniform(0,6))/m for m in (2,3,5,7,11))*.35
    eaten=np.clip(.62*np.exp(-p[:,1:]/.004)+.55*np.exp(-np.abs(p[:,1:]-.0995)/.0022)+.20*np.exp(-np.abs(p[:,1:]-.024)/.02)+.35*drift-.10,0,.85)
    shade=mix(mix(TIN,RUST,eaten),'0d0a07',inside*.8)*(1.+.10*rng.normal(size=(len(p),1)))[:,:,None]
    tinted(pos,nrm,joins(len(p),40),'Metal',np.clip(shade,0,1))

def hexagon(r,y0,y1,base,mat='Gloss'):
    a=(np.arange(6)+np.array([[0.],[1.]]))*pi/3
    x,z=r*np.cos(a),r*np.sin(a)
    n=np.arange(6)*pi/3+pi/6
    for k in range(6):
        pos=[(x[0,k],y0,z[0,k]),(x[1,k],y0,z[1,k]),(x[0,k],y1,z[0,k]),(x[1,k],y1,z[1,k])]
        tinted(pos,[(cos(n[k]),0,sin(n[k]))]*4,[[0,1,2],[2,1,3]],mat,np.broadcast_to(color(base),(4,3)))

def pencils():
    kinds=[('yellow','b9822c',.168),('sharp','7d2f1c',.151),('yellow','b98f52',.139),('biro','24405e',.143),('marker','b0a994',.128),('sharp','37503c',.158)]
    for i,(kind,base,length) in enumerate(kinds):
        lean=.12+i*.066
        thick=.0074 if kind=='marker' else .0037
        foot=RADIUS-.0024-thick/cos(lean)-(HEIGHT-.006)*np.tan(lean)
        with frame((0,.0062,0),rot_y(i*2.399)):
            with frame((foot,0,0),rot_z(-lean)@rot_y(i*1.3)):
                if kind in ('yellow','sharp'):
                    hexagon(.0037,0,length-(.0 if kind=='sharp' else .015),base)
                if kind=='yellow':
                    # Brass sleeve, then what is left of the rubber.
                    y=length-.015
                    lathe([(.0037,y-.0005),(.0040,y),(.0040,y+.0030),(.0037,y+.0036),(.0040,y+.0042),(.0037,y+.0050),(.0040,y+.0056),(.0039,y+.0100)],('a98a4e','Metal'),12)
                    lathe([(.0036,y+.0095),(.0036,y+.0128),(.0031,y+.0146),(.0017,y+.0152),(.00015,y+.0153)],('7c564c','Rubber'),12)
                elif kind=='sharp':
                    lathe([(.0036,length),(.0030,length+.0028),(.0011,length+.0142),(.0010,length+.0143)],('b99563','Ink'),12)
                    lathe([(.0010,length+.0142),(.0004,length+.0182),(.00015,length+.0186)],('23201d','Gloss'),8)
                elif kind=='biro':
                    lathe([(.0034,0),(.0034,length-.040),(.0042,length-.0395),(.0043,length-.002),(.0036,length-.0004),(.00015,length)],(base,'Gloss'),14)
                    solid((0,length-.024,.0054),(.0025,.034,.0009),('24405e','Gloss'),.0003,.0009)
                else:
                    lathe([(.0070,0),(.0070,length-.044)],(base,'Ink'),16)
                    lathe([(.0074,length-.0445),(.0074,length-.002),(.0066,length),(.00015,length)],('1a1a19','Gloss'),16)
                    for y in (length-.040,length-.037,length-.034):
                        arc((0,y,0),.0074,(0,2*pi),.0003,('111110','Gloss'),rot_x(pi*.5),16,4)
