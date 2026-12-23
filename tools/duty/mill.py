"""Generate the table's seven slip-matched oak strips and worn varnish.

All distances are metres. The first plate is the pigment: rings with their
rows of pores, medullary rays, knots, caster knocks and mug marks. Its alpha is
the dust that has settled since anybody wiped there. The second plate belongs
to the varnish, which lies over all of that like a sheet of glass: red is how
open the place is (it falls towards 0 at the foot of what stands there), green
the slope of the film across the grain, blue its roughness. Both are worked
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
        age=np.sqrt(((y-heart)*.97)**2+radius**2*.16)*[.112,.094,.126,.088,.118,.100,.108][i]
        # Dry years and wet ones: a ring takes from 4 to 12 mm of the face.
        phase=age+.31*np.sin(age*.83+i)+.17*np.sin(age*2.47)+.10*f(8,11)
        ring=(phase%1.)
        # A spring begins from one day to the next and fades into the summer.
        early=np.clip(ring/.055,0,1)*np.exp(-np.maximum(0,ring-.055)/.21)
        early*=sat(.80+.24*f(5,23))
        pore=sat((f(h//2+1,820)-.10)*1.7)*early+.42*sat((f(h//2+1,640)-1.15)*1.7)
        late=.57*np.sin(phase*math.tau+.84)+.36*np.sin(phase*1.71)+.18*f(h,29)
        fells=f(2*h,198)
        bleed=map_coordinates(fells,[np.clip((y+54)*(h-1)/(h+108),0,h-2),x],order=1)
        # Split rays are short and pale and appear in narrow streaks.
        splits=sat((f(72,482)+.43*f(99,27)-1.70)*1.54)
        cracks=sat((f(h,108)-2.02)*2.)
        strip=1.+[.10,-.13,-.03,.12,-.01,-.11,.07][i]
        bedge=np.minimum(z,h-1-z)
        joint=sat(1.3-bedge*.89)*(.42+.13*f(2,71))
        timber[a:b]=strip+.10-.34*early+.050*late+.055*bleed+.045*f(7,14)+.030*f(28,39)+.050*f(h,82)-.36*pore-.58*knots_here-.13*cracks+.15*splits-joint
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
    (1.084,-.398,-.32,.26,.1,0),(1.174,-.044,0,.073,.073,1),(1.058,.207,-.117,.202,.268,0),
    (.012,.142,.225,.224,.286,0),(-.456,.369,.164,.760,.5067,0)]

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
    for foot in FIXTURES[:-3]:
        near=np.maximum(near,np.exp(-np.maximum(0,outline(x,z,*foot))/.020))
    dust+=.55*near
    for at in [(.386,-.159,-.128,.270,.228,0),(.703,-.128,0,.206,.206,1),(-.040,-.305,-.048,.392,.281,0),
               (.802,.318,.27,.226,.292,0),(-.676,-.066,.851,.15,.176,0),(.300,.372,-.60,.198,.25,0)]:
        gap=outline(x,z,*at)+.0011*n2
        # A line of fluff is pushed up along the edge of it.
        dust=dust*(.16+.84*sat(gap/.0035))+.34*np.exp(-((gap-.0035)/.0030)**2)*sat(.6+.5*n1)
    return sat(dust)

def shade(x,z):
    """How open the wood is at the foot of the fixed items: next to nothing in
    the first millimetres, all of it three centimetres out. The cords of the
    handsets, the cup and torn forms have contact meshes of their own."""
    output=np.ones_like(x)
    for xi,zi,yaw,w,d,round_base in FIXTURES:
        # Sheets lie flat. They keep the light from the wood at their rim only.
        flat=w>.7 or (w,d)==(.224,.286) or (w,d)==(.202,.268)
        bounds=(np.abs(x-xi)<w*.7+.135)&(np.abs(z-zi)<d*.7+.135)
        q=np.maximum(0.,outline(x[bounds],z[bounds],xi,zi,yaw,w,d,round_base))
        near=.50*np.exp(-q/.0028) if flat else .52*np.exp(-q/.0045)+.36*np.exp(-(q/.0165)**1.35)
        output[bounds]*=1.-near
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
    chips=sat((mottling-2.55+worn*.22)*1.32)*(worn+.285)
    # A narrow feathered line where a sleeve has polished the edge to bare wood.
    feather=sat(1.7-edge*167.+.75*flake+.6*chip+.35*raw)
    chips=sat(chips+.9*feather)
    ripple=field(38,68)
    polish=sat(worn*.72+motion*.18+.18*ripple)
    oxidized=sat(.92-motion+.14*n1+.1*n2)
    busyness=field(31,79)
    base=oak*(1.+.016*n1+.018*n2+.030*raw+.022*ripple+.030*busyness)
    base*=1.-.30*ring
    base=blend(base,1.12+.137*n2,sat(.71*chips+.40*scars))
    base*=1.-.91*sat(scorched)
    base=np.clip(base,.05,1.6)
    # Old varnish is amber. What lies deep in a pore is browner than the face.
    honey=2.6*motion+3.*polish+24*chips+9*scars
    png("grain.png",[base**.92*131+honey*.49,base**1.06*78+honey*.74,base**1.18*43+honey*.82,255*settle(x,z,motion,n1,n2)])
    # The film bridges the grain. It dips over the glue lines, stands up in a
    # ridge now and then where it lifts, and every strip has cupped a little.
    level=.050*ridge+.030*ripple+.020*n2-.40*chips-.30*scars-1.1*pits+.10*ring
    level=gaussian_filter(level,1.1)
    tilt=np.gradient(level,axis=0)
    seams=np.array([0,246,423,678,886,1148,1346,1600])
    row=np.arange(H)
    i=np.clip(np.searchsorted(seams,row,side='right')-1,0,6)
    across=(row-seams[i])/(seams[i+1]-seams[i])*2-1
    lay=np.array([.10,-.22,.16,-.08,.24,-.17,.12])[i]+np.array([.30,-.22,.26,.34,-.18,.24,.30])[i]*across*.55
    lay+=.9*np.exp(-(row-seams[i])/2.6)-.9*np.exp(-(seams[i+1]-1-row)/2.6)
    rough=sat(.335+.050*oxidized-.075*polish+.012*raw+.018*ridge+.014*n1+.020*busyness+.12*ring+.05*scars+.26*chips+.20*np.clip(scorched,0,1))
    png("planes.png",[255*shade(x,z),127.5+127.5*np.clip(tilt*1.1+lay[:,None]*.42,-1,1),255*rough])
    print("Calibrated oak",W,H,"roughness",np.percentile(rough,[5,50,95]),"figure",np.percentile(base,[5,50,95]))
if __name__=="__main__":make()
