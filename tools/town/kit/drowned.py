"""What the car in the river needs beyond the county sedan of the yard:

    game/town/kit/phone.glb   handset of a car phone on its coiled cord

    python tools/town/kit/drowned.py
"""
import sys
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"/"station"))
sys.path.insert(0,str(ROOT/"tools"/"storm"))
OUT = ROOT/"game"/"town"/"kit"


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
    phone()


if __name__=="__main__": main()
