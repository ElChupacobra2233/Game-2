"""Offline modelling pass. No additional shader cost to bake mould seams and recesses."""
import subprocess
from hashlib import blake2b
from tempfile import TemporaryDirectory
import numpy as np
import finishes
from pathlib import Path
from model import objects,origins,panes,ROOT
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter

def occlusion(vertices,normals,faces):
    # Each model has an independent cache. Never reuse a stale or partial bake.
    script=Path(__file__).with_name('occlude.py')
    digest=blake2b(script.read_bytes(),digest_size=16)
    for values in (vertices,normals,faces):
        digest.update(f"{values.shape} {values.dtype}".encode())
        digest.update(np.ascontiguousarray(values))
    work=ROOT/'build'/'desk'/'occlusion'
    work.mkdir(exist_ok=True,parents=True)
    target=work/(digest.hexdigest()+'.npy')
    def read(path):
        result=np.load(path,allow_pickle=False)
        if result.shape!=(len(vertices),) or not np.isfinite(result).all():
            raise ValueError("Invalid occlusion data")
        return result
    try:
        return read(target)
    except (OSError,EOFError,ValueError):
        pass
    with TemporaryDirectory(dir=work) as temporary:
        source=Path(temporary)/'radiance.npz'
        result=Path(temporary)/'result.npy'
        np.savez(source,v=vertices,n=normals,f=faces)
        subprocess.run(['blender','--factory-startup','--background','-t','1','--python-exit-code','1','--python',str(script),'--',str(source),str(result)],check=True)
        occluded=read(result)
        result.replace(target)
        return occluded

def placed(node,pos):
    """Points of a part where desk.gd puts them in the room."""
    world=pos+origins[node]
    if node.startswith("Beige"):
        pivot=origins["BeigeBody"]
        world=pivot+(world-pivot)*[.785,.85,.785]
    if node=="Keyboard":
        world=origins[node]+pos*.859
    return world

def bake():
    groups=[]
    v,n,f=[],[],[]
    offset=0
    for node,mats in objects.items():
        for mat,items in mats.items():
            if mat in panes: continue
            for i,(pos,normal,colors,uv,triangles) in enumerate(items):
                groups.append((node,mat,items,i))
                # Match the real stowed scale. Baking an unscaled receiver
                # darkens the cap where it would cut into the monitor.
                world=placed(node,pos)
                if node=="DialCard":
                    # Its open position overlaps the resting handset. The
                    # guide can be extended only once that handset is off.
                    world=world+[0.,1.5,0.]
                v.append(world)
                n.append(normal)
                f.append(triangles+offset)
                offset+=len(pos)
    vertices,normals,faces=map(np.vstack,(v,n,f))
    occ=occlusion(vertices,normals,faces)
    offset=0
    for node,mat,items,i in groups:
        pos,normal,colors,uv,triangles=items[i]
        factor=occ[offset:offset+len(pos),None]
        offset+=len(pos)
        if mat in ["RedLacquer","IvoryResin","RedCable","IvoryCable","Case","CaseDark",
                   "RedBed","IvoryBed","Iron","Rim"]:
            curve=finishes.bevel_wear(pos,normal,triangles)
            exposure=np.column_stack([1.-.77*factor[:,0],curve,np.clip(1.-factor[:,0],.0,1.)])
            if node in ("RedSet","BeigeSet") and mat in ("RedLacquer","IvoryResin"):
                # Repeated use polishes the waist and wipes dust from
                # the handle. UV is otherwise unused on the casting.
                across = np.linalg.norm(pos,axis=1)
                touch = np.clip((.084-across)/.041,0.,1.)
                uv = np.column_stack([touch*touch*(3.-2.*touch),np.ones(len(pos))])
            items[i]=(pos,normal,exposure,uv,triangles)
            continue
        if mat in ["RedKeys","Keytops","DialPad"]:
            items[i]=(pos,normal,colors*(1.-.48*factor),uv,triangles)
            continue
        if mat in ["Ceramic","Sheet"]:
            items[i]=(pos,normal,colors*(1.-.68*factor),uv,triangles)
            continue
        if mat not in ['Enamel','Metal','Rubber','Chrome','Gloss','Ink']:
            continue
        # Avoid crushed black detail in older Compatibility drivers that shade in sRGB.
        tint=colors**.646
        tint=1.08*tint-.19*tint**2
        tint*=1-.53*factor
        # Affine, tilted planar grain. Keeps thin cables and vertical surfaces in scale.
        uv=(pos+origins[node])@np.array([[2.93,-.38],[.71,2.15],[.91,-1.73]])
        items[i]=(pos,normal,tint,uv,triangles)

def grain():
    rng=np.random.default_rng(711)
    n=768
    noise=rng.normal(size=(n,n))
    def layer(size):
        t=gaussian_filter(noise,size,mode='wrap')
        return t/t.std()
    fleck=np.minimum(0,layer(.71)+1.8)
    mottling=layer(7)*2.4+layer(24)*1.6+layer(32)*1.5
    color=239+layer(1.2)*3+noise*4+fleck*27+mottling
    finish=197+noise*16+layer(1.5)*11+layer(7)*7+fleck*22
    img=Image.fromarray(np.clip(np.stack([color,color-1,color-3,finish],-1),0,255).astype('uint8'))
    d=ImageDraw.Draw(img)
    for j in range(240):
        x,y=rng.integers(0,n,2)
        delta=rng.normal(size=2)*[20,7]
        d.line([(x,y),(x+delta[0],y+delta[1])],fill=(229,228,225,214) if j%3 else (221,218,219,167))
    img.save(ROOT/'game'/'desk'/'bakelite.png')

if __name__=='__main__':
    grain()
