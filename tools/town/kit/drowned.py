"""What the car in the river needs beyond the county sedan of the yard:

    game/town/kit/palm.png    print of a right palm on fogged glass, seen from outside
    game/town/kit/phone.glb   handset of a car phone on its coiled cord

    python tools/town/kit/drowned.py
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"/"station"))
sys.path.insert(0,str(ROOT/"tools"/"storm"))
OUT = ROOT/"game"/"town"/"kit"
rng = np.random.default_rng(1052)


def noise(size,cell,seed):
    r = np.random.default_rng(seed)
    n = r.standard_normal((size//cell+3,)*2)
    return nd.zoom(n,cell,order=3)[:size,:size]


def palm():
    """256 mm square, 2 px to a millimetre. Fingers up, thumb to the right.
    red: skin was here. green: where water ran down from it. blue: ridges."""
    S = 512
    y,x = np.mgrid[0:S,0:S].astype(float)
    x = (x-S/2)/2.+4.; y = (S-26-y)/2.	# millimetres, y up from the heel
    x += noise(S,64,3)*1.2; y += noise(S,64,4)*1.2
    print_ = np.zeros((S,S))

    def capsule(a,b,ra,rb):
        a,b = np.array(a,float),np.array(b,float)
        d = b-a
        t = np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/(d@d),0.,1.)
        return np.hypot(x-a[0]-t*d[0],y-a[1]-t*d[1])-(ra+(rb-ra)*t)

    def press(sd,share=1.,soft=2.2):
        nonlocal print_
        print_ = np.maximum(print_,share*(1./(1.+np.exp(sd/soft*2.2))))

    # The hollow of the palm hardly touches: three pads do.
    press(capsule((-24,18),(-29,58),17,14))				# side of the little finger
    press(capsule((17,22),(27,46),17,13))				# ball of the thumb
    press(capsule((-31,84),(24,90),10.5,11.5))			# under the fingers
    press(capsule((-6,24),(-2,80),18,22),.55,5.)
    # Finger: root, tip, half widths. The ring finger ends after its first joint.
    def finger(root,tip,wide,joints,share=1.):
        root,tip = np.array(root,float),np.array(tip,float)
        for a,b in joints: press(capsule(root+(tip-root)*a,root+(tip-root)*b,wide*(1.-.10*a),wide*(1.-.14*b)),share)
    three = ((.08,.29),(.42,.60),(.77,.93))
    finger((25,102),(38,178),8.6,three)
    finger((4,106),(6,192),8.9,three)
    finger((-14,102),(-19,141),8.4,((.12,.44),(.72,.90)))	# short
    finger((-33,92),(-55,149),7.2,three)
    finger((36,44),(77,92),10.2,((.30,.50),(.70,.92)))		# thumb
    # Skin leaves its pattern, and more of it where it was pressed.
    whorl = .5+.5*np.sin((np.hypot(x-2,(y-60)*.8)+noise(S,48,8)*2.5)*2.*np.pi/2.1)
    grain = np.clip(.80+.05*noise(S,3,5)+.07*noise(S,10,9)+.07*noise(S,40,6),0.,1.)
    skin = np.clip(print_*grain*1.15-.04,0.,1.)
    # Creases of the palm stay fogged.
    def crease(points,wide):
        nonlocal skin
        t = np.linspace(0,1,120)
        p = np.array(points,float)
        c = ((1-t)**2)[:,None]*p[0]+(2*t*(1-t))[:,None]*p[1]+(t**2)[:,None]*p[2]
        d = np.min(np.hypot(x[...,None]-c[:,0],y[...,None]-c[:,1]),-1)
        skin *= 1.-.75*np.exp(-(d/wide)**2)
    crease([(33,66),(4,66),(-2,14)],1.5)
    crease([(34,72),(4,74),(-38,54)],1.4)
    crease([(-44,74),(-10,72),(14,98)],1.4)
    # Drops gather along the lower edges and run.
    runs = np.zeros((S,S))
    edge = np.argwhere((skin[:-2]>.45)&(skin[2:]<=.45))
    for k in rng.choice(len(edge),26,replace=False):
        row,col = edge[k]
        length = int(rng.gamma(2.,34.))+10
        c = float(col); wide = rng.uniform(1.1,2.4)
        for r in range(row,min(S-1,row+length)):
            c += rng.normal(0.,.22)
            a = max(0,int(c)-6); b = min(S,int(c)+7)
            w = wide*(1.35 if r>row+length-7 else 1.)
            runs[r,a:b] = np.maximum(runs[r,a:b],np.exp(-((np.arange(a,b)-c)/w)**2))
    image = np.stack([nd.gaussian_filter(skin,.6),nd.gaussian_filter(runs,.5),whorl],-1)
    # The print never reaches the rim of the picture.
    rim = np.clip(np.minimum.reduce([np.arange(S)[:,None]*np.ones(S),np.arange(S)[::-1,None]*np.ones(S),np.arange(S)*np.ones((S,1)),np.arange(S)[::-1]*np.ones((S,1))])/10.,0.,1.)
    image[...,:2] *= rim[...,None]
    Image.fromarray((np.clip(image,0,1)*255).astype("u1")).save(OUT/"palm.png",optimize=True)


def phone():
    """Hangs from the origin, which is where the cord comes over the glass. y is
    down the cord. red: how far the current may move it. blue: 1 where a lamp
    burns, green: 0 for black plastic, 1 for keys."""
    from hall_shapes import tube,rounded,box,join,run
    parts = []
    # The cord: up out of the window, over its edge and down.
    t = np.linspace(0.,1.,60)
    way = np.stack([.030-.05*(1.-t)**3+.030*np.sin(t*2.6),.02*np.sin(np.minimum(t*8.,np.pi))-.43*t**1.25,.02*np.sin(t*5.)],-1)
    turns = 27; n = turns*12
    s = np.linspace(0.,1.,n)
    c = np.stack([np.interp(s,t,way[:,k]) for k in range(3)],-1)
    d = np.gradient(c,axis=0); d /= np.linalg.norm(d,axis=1,keepdims=True)
    a = np.cross(d,[0.,0.,1.]); a /= np.linalg.norm(a,axis=1,keepdims=True); b = np.cross(d,a)
    r = .0078*np.clip(np.minimum(s,1.-s)*22.,.05,1.)
    w = s*turns*2.*np.pi
    coil = c+(np.cos(w)*r)[:,None]*a+(np.sin(w)*r)[:,None]*b
    parts.append((tube(coil,.0019,n=5),0.,0.))
    foot = way[-1]
    # The handset hangs with its ear end down. 210 mm long, keys on its inside.
    def at(m,x,y,z): return m.move(foot[0]+x,foot[1]+y,foot[2]+z)
    body = box(.030,.208,.054,.009,seg=3)
    parts.append((at(body,0.,-.110,0.),0.,0.))
    parts.append((at(box(.018,.050,.056,.008,seg=3),.016,-.034,0.),0.,0.))	# mouth
    parts.append((at(box(.020,.056,.056,.009,seg=3),.017,-.184,0.),0.,0.))	# ear
    for row in range(5):
        for col in range(3): parts.append((at(box(.004,.0085,.0115,.0014),.0165,-.074-row*.0142,(col-1)*.0152),1.,0.))
    parts.append((at(box(.003,.013,.036,.001),.0160,-.150,0.),0.,.35))		# window with the number
    parts.append((at(box(.006,.0110,.0110,.0030,seg=2),.0165,-.0625,.0150),0.,1.))	# the little green lamp
    p = np.concatenate([m.p for m,_,_ in parts]); nn = np.concatenate([m.n for m,_,_ in parts])
    f,base = [],0
    for m,_,_ in parts: f.append(m.t+base); base += len(m.p)
    f = np.concatenate(f)
    colour = np.concatenate([np.stack([np.clip(-m.p[:,1]/.45,0.,1.)**1.4,np.full(len(m.p),k),np.full(len(m.p),l),np.ones(len(m.p))],-1) for m,k,l in parts])
    glb(OUT/"phone.glb","Phone",p,nn,colour,f)


def glb(path,name,p,n,c,f):
    import json
    from struct import pack
    blobs = [p.astype("<f4").tobytes(),n.astype("<f4").tobytes(),np.round(np.clip(c,0,1)*255).astype("u1").tobytes(),f.astype("<u4").reshape(-1).tobytes()]
    views,at = [],0
    for i,b in enumerate(blobs): views.append(dict(buffer=0,byteOffset=at,byteLength=len(b),target=34963 if i==3 else 34962)); at += len(b)
    kind = [("VEC3",5126),("VEC3",5126),("VEC4",5121),("SCALAR",5125)]
    acc = [dict(bufferView=i,componentType=k[1],type=k[0],count=len(p) if i<3 else f.size) for i,k in enumerate(kind)]
    acc[0].update(min=p.min(0).tolist(),max=p.max(0).tolist()); acc[2]["normalized"] = True
    j = dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(name=name,mesh=0)],meshes=[dict(name=name,primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,COLOR_0=2),indices=3)])],accessors=acc,bufferViews=views,buffers=[dict(byteLength=at)])
    m = json.dumps(j,separators=(",",":")).encode(); m += b" "*(-len(m)%4); b = b"".join(blobs)
    path.write_bytes(pack("<4sIIII",b"glTF",2,28+len(m)+len(b),len(m),0x4E4F534A)+m+pack("<II",len(b),0x004E4942)+b)
    print(path.name,len(p),"vertices",len(f),"triangles")


def main():
    palm()
    phone()


if __name__=="__main__": main()
