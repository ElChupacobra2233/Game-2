"""Generate the table's seven slip-matched oak strips and worn varnish.

All distances are metres. Earlywood pores, torn fibres, medullary rays, the
caster knocks, mug marks and shellac polish have different relief responses.
The blue channel of the second plate is microsurface roughness. The other
channels are slopes in the table's local x,z plane. The alpha of the first
plate is the dust that has settled since anybody wiped there. Both are worked
out at twice the size they are kept at; board.py adds what is finer.
"""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = Path(__file__).resolve().parents[2]/"game"/"duty"
W,H = 4096,1600
rng = np.random.default_rng(1659332)
def grain(height,width):
    return rng.standard_normal((height,width),dtype=np.float32)
def field(h,w,small=None):
    v=Image.fromarray(grain(h,w))
    return np.asarray(v.resize(small or (W,H),Image.Resampling.BICUBIC),np.float32)
def sat(v):
    return np.clip(v,0,1)
def blend(a,b,k):
    return a+(b-a)*k
def tube(x,y,rx,ry,at=0):
    return np.exp(-((x/rx)**2+(y/ry)**2-at)**2)
def half(v):
    return v.reshape(H//2,2,W//2,2).mean((1,3))
def png(name,channels):
    im=Image.fromarray(np.uint8(np.clip(np.stack([half(v) for v in channels],axis=-1),0,255)))
    im.save(OUT/name,compress_level=7)

def mill():
    timber=np.zeros((H,W),np.float32)
    relief=timber.copy()
    rays=timber.copy()
    root=timber.copy()
    seams=[0,246,423,678,886,1148,1346,1600]
    knots={0:[(.35,.52)],1:[(.84,.22)],2:[(.246,.24)],3:[(.801,.05),(.099,.71)],4:[(.393,.22)],5:[(.719,.52)],6:[(.953,.14),(.239,.77)]}
    for i,(a,b) in enumerate(zip(seams,seams[1:])):
        h=b-a
        def f(n,m):return field(n,m,(W,h))
        z,x=np.mgrid[:h,:W].astype(np.float32)
        # Model the plane passing obliquely through an undulating log.
        flex=6*f(3,6)+2*f(3,17)+1.1*f(7,75)+.21*f(59,160)+.08*grain(h,W)
        y=z+flex+.017*(i%3-1)*(x-W*.5)+.27*np.sin(x*.051+z*.021)
        knots_here=0
        for cx,cy in knots[i]:
            u=x-cx*W
            v=y-cy*h
            d=np.sqrt((u/2.7)**2+v**2)
            y+=15*np.tanh(.089*v)*np.exp(-d*.035)
            knots_here=knots_here+.92*np.exp(-d*.132)+.42*np.exp(-np.abs(d-11)*.42)
        radius=105+f(2,4)*45+f(2,13)*8.2
        # The occasional cathedral is cut through the middle of a board.
        heart=[-.43,.38,1.55,1.19,.68,-.68,.4][i]*h
        age=np.sqrt(((y-heart)*.97)**2+radius**2*.16)*.211
        phase=age+.091*np.sin(age*1.32)+.059*np.sin(age*2.47)+.15*f(8,11)
        ring=(phase%1.)
        early=np.exp(-((ring-.13)/.126)**2)
        pore=sat((f(168,960)-.23)*1.6)*early
        late=.57*np.sin(phase*math.tau+.84)+.36*np.sin(phase*1.71)+.18*f(h,29)
        fells=f(2*h,198)
        bleed=map_coordinates(fells,[np.clip((y+54)*(h-1)/(h+108),0,h-2),x],order=1)
        # Split rays are short and pale and appear in narrow streaks.
        splits=sat((f(72,482)+.43*f(99,27)-1.70)*1.54)
        cracks=sat((f(h,108)-2.02)*2.)
        strip=1.+[.042,-.051,-.017,.048,.00,-.042,.027][i]
        bedge=np.minimum(z,h-1-z)
        joint=sat(1.3-bedge*.89)*(.42+.13*f(2,71))
        timber[a:b]=strip-.132*early+.064*late+.048*bleed+.038*f(7,14)+.046*f(28,39)+.032*f(h,82)-.26*pore-.58*knots_here-.13*cracks+.166*splits-joint
        relief[a:b]=.066*bleed+.081*late-.149*early-.48*pore+.29*splits-.4*joint-.15*cracks-.5*knots_here
        rays[a:b]=splits
        root[a:b]=pore
    return timber,relief,rays,root

def scuff():
    im=Image.new("F",(W,H))
    pen=ImageDraw.Draw(im)
    for _ in range(2680):
        # Dense arcs where the metal clip, keyring and overlaid map have swung.
        x=rng.uniform(0,W)
        y=rng.triangular(0,H*.887,H)
        if rng.random()<.27:
            x=rng.normal(W*.568,402)
            y=rng.normal(H*.82,186)
        angle=rng.normal(.0,.66)
        length=rng.gamma(1.18,21.2)
        dx,dy=np.cos(angle)*length, np.sin(angle)*length
        col=rng.uniform(.1,.96)
        fat=int(rng.choice([1,1,1,1,2,3]))
        pen.line([(x,y),(x+dx*.53,y+dy*.51+rng.uniform(-1.5,1.5)),(x+dx,y+dy)],col,width=fat)
    for _ in range(250):
        x,y=rng.uniform(0,W),rng.uniform(H*.32,H)
        r=9+rng.random()*172
        angle=rng.uniform(-180,180)
        pen.arc((x-r,y-r,x+r,y+r),angle,angle+rng.uniform(5,55),float(rng.uniform(.14,.6)))
    return np.asarray(im)

# What stands on the oak: middle, turn, size, and whether the foot is round.
FIXTURES=[
    (-1.143,-.258,.188,.22,.20,1),(-.987,.214,.06,.22,.30,0),
    (-.686,-.078,.851,.145,.170,0),(-.526,-.305,.59,.321,.31,0),
    (-.393,-.033,.304,.352,.135,0),(-.035,-.318,-.048,.384,.277,0),
    (-.038,-.072,0,.121,.121,1),(.308,.357,-.632,.190,.241,0),
    (.373,-.168,-.128,.266,.222,0),(.691,-.14,0,.204,.204,1),
    (1.084,-.398,-.32,.26,.1,0),(.012,.142,.225,.224,.286,0),(-.456,.369,.164,.760,.5067,0)]

def outline(x,z,xi,zi,yaw,w,d,round_base,r=.016):
    """Distance in metres from the outline of one foot."""
    c,s=np.cos(yaw),np.sin(yaw)
    u,v=c*(x-xi)-s*(z-zi),s*(x-xi)+c*(z-zi)
    if round_base:
        return np.hypot(u/w,v/d)*min(w,d)-min(w,d)*.5
    uu,vv=np.abs(u)-w*.5+r,np.abs(v)-d*.5+r
    return np.hypot(np.maximum(uu,0),np.maximum(vv,0))+np.minimum(0,np.maximum(uu,vv))-r

def settle(x,z,motion,n1,n2):
    """Dust lies at the back and in the corners between things. Sleeves keep
    the front clean, and what was moved leaves a clean place behind."""
    dust=.30+.55*np.exp(-(z+.517)/.13)+.40*np.exp(-(1.3165-np.abs(x))/.16)
    dust+=.18*n1-.55*motion*sat((z+.20)/.35)
    near=np.zeros_like(x)
    for foot in FIXTURES[:-2]:
        near=np.maximum(near,np.exp(-np.maximum(0,outline(x,z,*foot))/.020))
    dust+=.55*near
    for at in [(.386,-.159,-.128,.270,.228,0),(.703,-.128,0,.206,.206,1),(-.040,-.305,-.048,.392,.281,0),
               (.802,.318,.27,.226,.292,0),(-.676,-.066,.851,.15,.176,0),(.300,.372,-.60,.198,.25,0)]:
        gap=outline(x,z,*at)+.0011*n2
        # A line of fluff is pushed up along the edge of it.
        dust=dust*(.16+.84*sat(gap/.0035))+.34*np.exp(-((gap-.0035)/.0030)**2)*sat(.6+.5*n1)
    return sat(dust)

def shade(x,z):
    # Dirt and close contact of the fixed items. The handset cords, cup
    # and torn forms use their individual contact meshes.
    output=np.ones_like(x)
    for xi,zi,yaw,w,d,round_base in FIXTURES:
        bounds=(np.abs(x-xi)<w*.7+.135)&(np.abs(z-zi)<d*.7+.135)
        a=outline(x[bounds],z[bounds],xi,zi,yaw,w,d,round_base)
        q=np.maximum(.0,a)
        output[bounds]*=1.-.42*np.exp(-q/.0045)-.11*np.exp(-q/.030)
    return output

def make():
    oak,height,rays,pores=mill()
    z,x=np.mgrid[:H,:W].astype(np.float32)
    x=(x/W-.5)*2.633
    z=(z/H-.5)*1.034
    edge=np.minimum(1.3165-np.abs(x),.517-np.abs(z))
    motion=sat(.56*field(7,13)+.23*field(39,70)+.09*field(270,810)+.54)
    worn=sat(.93-(.513-z)*1.54+.15*field(19,31)+.08*field(61,118))
    raw=grain(H,W)
    n1=field(173,266)
    n2=field(422,1273)
    # Varnish lets go in flakes along the grain, and lifts in long ridges.
    flake=field(150,58)
    chip=field(520,150)
    ridge=field(300,84)
    ring=np.zeros_like(x)
    scorched=ring.copy()
    pits=ring.copy()
    for cx,cz,r in [(.188,-.017,.042),(.459,.033,.036),(.629,.194,.04),(-.49,.352,.038),(.618,.233,.041),(.269,-.002,.036),(-.179,.014,.044)]:
        band=(np.hypot(x-cx,z-cz)-r+.00038*n1+.00041*n2)
        ring+=np.exp(-(band/.00193)**2)*sat(.53+field(82,217)*.36+.11*raw)
        ring+=sat(.028-2.*band)*np.exp(-np.abs(band)*31.)*.49
    for cx,cz in [(.14,.406),(.155,.401),(.657,.392),(.747,.452),(-.495,-.018),(-.233,.358),(-.645,.09),(.481,.18)]:
        d=np.hypot((x-cx)*.63,z-cz)+.00051*n2+.00021*raw
        scorched+=np.exp(-((d/.0042)**2))*.74+.25*np.exp(-((d/.009)**2))
        pits+=sat(1.-(d/.004)**2)
    scars=scuff() * sat(.63+.49*raw+.2*n1)
    mottling=.62*field(24,40)+.62*flake+.46*chip+.18*n2+.12*raw
    chips=sat((mottling-1.59+worn*.14)*1.32)*(worn+.285)
    # A narrow feathered line where a sleeve has polished the edge to bare wood.
    feather=sat(1.7-edge*167.+.75*flake+.6*chip+.35*raw)
    chips=sat(chips+.9*feather)
    ripple=field(38,68)
    polish=sat(worn*.72+motion*.18+.18*ripple)
    oxidized=sat(.92-motion+.14*n1+.1*n2)
    busyness=field(31,79)
    base=oak*(1.+.022*n1+.025*n2+.038*raw+.029*ripple+.032*busyness)
    base*=1.-.266*ring
    base=blend(base,1.15+.137*n2,sat(.71*chips+.54*scars))
    base*=1.-.91*sat(scorched)
    ao=shade(x,z)
    base*=ao
    honey=7.1*motion+11*polish+27*chips+11*scars
    png("grain.png",[base*127+honey*.49,base*74+honey*.74,base*41+honey*.82,255*settle(x,z,motion,n1,n2)])
    height=height*(.637+.45*motion)+.041*raw+.020*n2+.105*ridge+.060*chip+.060*ripple-.33*chips-.65*scars-1.41*pits+.016*ring
    height=gaussian_filter(height,.61)
    slope_z,slope_x=np.gradient(height)
    rough=sat(.424+.073*oxidized-.117*polish+.023*raw+.040*ridge+.030*n1+.066*busyness+.102*pores+.18*ring+.096*scars+.28*chips)
    png("planes.png",[127-slope_x*141,127-slope_z*141,255*rough])
    print("Calibrated oak",W,H,"roughness",np.percentile(rough,[5,50,95]))
if __name__=="__main__":make()
