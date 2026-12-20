"""Offline modelling pass. No additional shader cost to bake mould seams and recesses."""
import subprocess
import numpy as np
from pathlib import Path
from model import objects,origins,ROOT
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter

def bake():
    work=ROOT/'build'/'desk'
    work.mkdir(exist_ok=True,parents=True)
    source=work/'radiance.npz'
    target=work/'occlusion.npy'
    groups=[]
    v,n,f=[],[],[]
    offset=0
    for node,mats in objects.items():
        for mat,items in mats.items():
            for i,(pos,normal,colors,uv,triangles) in enumerate(items):
                groups.append((node,mat,items,i))
                v.append(pos+origins[node])
                n.append(normal)
                f.append(triangles+offset)
                offset+=len(pos)
    vertices,normals,faces=map(np.vstack,(v,n,f))
    recalc=True
    if source.exists() and target.exists():
        cached=np.load(source)
        recalc=any(not np.array_equal(cached[k],a) for k,a in zip('vnf',(vertices,normals,faces)))
    if recalc:
        np.savez(source,v=vertices,n=normals,f=faces)
        script=Path(__file__).with_name('occlude.py')
        subprocess.run(['blender','--factory-startup','--background','-t','1','--python-exit-code','1','--python',str(script),'--',str(source),str(target)],check=True)
    occ=np.load(target)
    offset=0
    for node,mat,items,i in groups:
        pos,normal,colors,uv,triangles=items[i]
        factor=occ[offset:offset+len(pos),None]
        offset+=len(pos)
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
