"""Press a repeating pebble grain into cast vinyl with scuffs and splits."""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw

N=512
rng=np.random.default_rng(38511)
root=Path(__file__).resolve().parents[2]
y,x=np.mgrid[:N,:N]


def noise(sigma):
    f=gaussian_filter(rng.normal(size=(N,N)),sigma,mode="wrap")
    return f/f.std()


def pebble(count):
    points=rng.uniform(0,N,(count,2))
    query=np.dstack((x+.73*noise(1.4),y+.73*noise(1.8)))
    field,_=cKDTree(points,boxsize=N).query(query,k=2,workers=1)
    return field[...,1]-field[...,0]


grit=noise(.59)
grain=pebble(11562)
leather=134-48*np.exp(-grain/.8)+.46*noise(2)+6*grit
worn=119+24*noise(4)+17*noise(18)+13*noise(.66)
cracks=np.exp(-pebble(117)/.71)*np.clip(.4*noise(16)+.43*noise(5)+.31,0.,1.)
cuts=Image.new("L",(N,N))
d=ImageDraw.Draw(cuts)
for _ in range(119):
    x0,y0=rng.uniform(17,N-17,2)
    dx,dy=rng.normal(0,1,2)
    trail=[(x0+t*dx+rng.uniform(-.47,.47),y0+t*dy) for t in np.arange(rng.uniform(3,17))]
    d.line(trail,fill=int(rng.integers(32,210)),width=int(rng.choice([1,1,2])))
scuff=cracks*194+np.asarray(cuts)
im=Image.fromarray(np.clip(np.dstack((leather,worn,scuff)),0,255).astype('uint8'))
im.save(root/"game/world/finishes/vinyl.png")


# --- How the covers lie on their foam -----------------------------------
SPAN=.54
M=512
rnd=np.random.default_rng(40211)
v,u=(np.mgrid[:M,:M]+.5)/M*SPAN-SPAN/2


def soft(sigma):
    f=gaussian_filter(rnd.normal(size=(M,M)),sigma,mode="wrap")
    return f/f.std()


def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def crease(h,path,deep,wide,swell=.55,ends=(.25,.6)):
    """Press one fold: a sharp valley that dies out at both ends between two soft swells."""
    path=np.asarray(path,float)
    d=np.linalg.norm(np.diff(path,axis=0),axis=1)
    along=np.concatenate([[0],np.cumsum(d)])
    line=np.stack([np.interp(np.linspace(0,along[-1],64),along,path[:,k]) for k in range(2)],1)
    pad=wide*7
    x0,y0=line.min(0)-pad
    x1,y1=line.max(0)+pad
    a,b=[np.clip(int((q+SPAN/2)/SPAN*M),0,M) for q in (x0,x1)]
    c,e=[np.clip(int((q+SPAN/2)/SPAN*M),0,M) for q in (y0,y1)]
    if b-a<2 or e-c<2: return
    spots=np.stack([u[c:e,a:b],v[c:e,a:b]],-1)
    far,which=cKDTree(line).query(spots)
    t=which/63.
    taper=step(0,ends[0],t)*step(1,ends[1],t)
    w=wide*(.45+.55*taper)
    h[c:e,a:b]+=deep*taper*(swell*np.exp(-(far/(2.6*w))**2)-(1+swell)*np.exp(-far/w))


def wander(a,b,bow,n=9,shake=.0012):
    """A line from a to b that bows and does not run quite straight."""
    a,b=np.asarray(a,float),np.asarray(b,float)
    t=np.linspace(0,1,n)[:,None]
    side=np.array([-(b-a)[1],(b-a)[0]])/max(np.linalg.norm(b-a),1e-9)
    rough=gaussian_filter(rnd.normal(size=n),1.3)*shake*2
    return a+(b-a)*t+side*(bow*np.sin(t*np.pi)+(rough*np.sin(t[:,0]*np.pi))[:,None])


def cover(a,b,power,middle,pleat,seat):
    h=np.zeros((M,M))
    rim=lambda s,q: np.array([a*s*np.sign(np.sin(q))*abs(np.sin(q))**(2/power),middle+b*s*np.sign(np.cos(q))*abs(np.cos(q))**(2/power)])
    s=(abs(u/a)**power+abs((v-middle)/b)**power)**(1/power)
    # Gathers that start at the welt, deep in the corners and slight between them.
    q=0.
    while q<2*np.pi:
        corner=abs(np.sin(2*q))**1.6
        inner=rnd.uniform(.60,.90)-.10*corner*rnd.random()
        lean=q+rnd.normal(0,.05)
        crease(h,wander(rim(.995,q),rim(inner,lean),rnd.normal(0,.0025)),.0011*(.25+.85*corner)*rnd.uniform(.4,1.3),rnd.uniform(.0016,.0034),.6,(.12,.35))
        q+=rnd.uniform(.05,.17)*(1.25-.55*corner)
    # Puckers along every line of stitches, one for each second or third stitch.
    for side in (-1,1):
        y=middle-.86*b
        while y<middle+.86*b:
            long=rnd.uniform(.006,.017)
            for hand in (-1,1):
                if rnd.random()<.8: crease(h,wander((side*pleat,y),(side*pleat+hand*long,y+rnd.normal(0,.002)),0,5,.0003),.00055*rnd.uniform(.4,1.2),.0014,.7,(.05,.3))
            y+=rnd.uniform(.007,.014)
    q=0.
    while q<2*np.pi:
        crease(h,wander(rim(.583,q),rim(.583+rnd.choice([-1,1])*rnd.uniform(.03,.075),q+rnd.normal(0,.01)),0,5,.0003),.0005*rnd.uniform(.4,1.2),.0014,.7,(.05,.3))
        q+=rnd.uniform(.02,.055)
    lines=[]
    if seat:
        # Thirty-six years of thighs over the front edge, and a hollow behind them.
        for k in range(8):
            y=middle-b*(.93-.062*k)+rnd.normal(0,.002)
            x=rnd.normal(0,.05)
            w=rnd.uniform(.05,.15)
            lines.append((wander((x-w,y+rnd.normal(0,.004)),(x+w,y+rnd.normal(0,.004)),rnd.normal(0,.006),13,.0022),rnd.uniform(.4,1.)*(1.-.07*k)))
        for k in range(7):
            x,y=rnd.choice([-1,1])*rnd.uniform(.07,.13),rnd.uniform(-.06,.10)
            w=rnd.uniform(.02,.05)
            lines.append((wander((x-w,y),(x+w,y+rnd.normal(0,.012)),rnd.normal(0,.005),11,.0018),rnd.uniform(.25,.5)))
    else:
        for k in range(9):
            y=.02+.0125*k+rnd.normal(0,.003)
            x=rnd.normal(0,.045)
            w=rnd.uniform(.05,.13)
            lines.append((wander((x-w,y),(x+w,y+rnd.normal(0,.004)),rnd.normal(.004,.005),13,.0020),rnd.uniform(.35,.9)))
    worn=np.zeros((M,M))
    for path,force in lines:
        crease(h,path,.0013*force,rnd.uniform(.0022,.0040),.6,(.35,.65))
        far,_=cKDTree(np.stack([np.interp(np.linspace(0,1,80),np.linspace(0,1,len(path)),path[:,k]) for k in range(2)],1)).query(np.stack([u,v],-1))
        worn=np.maximum(worn,force*np.exp(-(far/.0060)**2))
    h+=.00022*soft(7)*step(1.,.8,s)
    h=gaussian_filter(h,.8)
    # Where a fold has worked for years the hide has split into small plates.
    points=rnd.uniform(-SPAN/2,SPAN/2,(5200,2))*[1.,.62]
    near,_=cKDTree(points).query(np.stack([u+.0011*soft(1.6),(v+.0011*soft(1.6))*.62],-1),k=2)
    plates=np.exp(-(near[...,1]-near[...,0])/.00042)
    lost=step(.62,1.05,worn*np.clip(.62+.42*soft(5)+.18*soft(1.5),0,None))
    front=step(.86,.98,s)*step(-.10,-.19,v)*step(.18,.10,abs(u)) if seat else step(.80,.97,s)*step(-.06,-.12,v)*step(.17,.08,abs(u))
    lost=np.maximum(lost,step(.60,1.05,front*np.clip(.55+.42*soft(6)+.20*soft(1.3),0,None)))
    split=np.clip(.95*plates*step(.02,.4,lost+.30*worn+.25*front)+step(.80,1.0,lost)*.9,0,1)*(s<1.03)
    dy,dx=np.gradient(h,SPAN/M)
    deep=np.clip((gaussian_filter(h,5)-h)/.0008,0,1)
    return np.dstack([.5+.5*np.clip(dx/.9,-1,1),.5+.5*np.clip(dy/.9,-1,1),split,1-.75*deep])


sheets=[cover(.252,.232,3.48,-.008,.154,True),cover(.227,.153,3.57,0.,.132,False)]
Image.fromarray((np.clip(np.hstack(sheets),0,1)*255+.5).astype('uint8'),"RGBA").save(root/"game/world/finishes/room_set_folds.png")
