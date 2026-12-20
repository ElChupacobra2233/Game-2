"""Bake a shared contact and directional visibility volume in room space.

Run godot --headless --path game --script ../tools/station/trace.gd first.
The hardware and triplanar shaders read the same packed, linear RGBA field.
"""
from pathlib import Path
import json
from time import monotonic
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

HOME = Path(__file__).resolve().parents[2]
VOLUMES = HOME/'build/station/volumes.json'
FINISHES = HOME/'game/world/finishes'
ORIGIN = np.array([-4.,-.0625,-1.875])
RESOLUTION = np.array([288,96,320])
SCALE = 32.
# Point in metres, useful range, relative energy on duty and on standby.
# The overhead key casts its own dynamic shadows in Godot. Here it only
# contributes an estimate of the much broader indirect spill.
LAMPS = [
    ((.52,2.37,.72),4.65,.13,0.),
    ((3.17,2.25,.46),2.21,.36,0.),
    ((2.33,1.94,2.24),2.58,.279,.051),
    ((-1.72,2.37,2.46),3.97,.46,0.),
    ((.632,1.863,7.075),3.11,.368,0.),
    ((-.313,1.815,5.247),1.752,.084,0.),
    ((.0,1.617,7.461),2.678,.309,.309),
    ((2.99,2.21,2.44),3.5,0.,.46),
    ((.018,2.31,3.437),2.98,.35,.48),
    ((-.083,.097,7.708),1.89,.136,.136),
    ((.481,1.074,-.143),1.69,.28,0.),
    ((.523,.923,-.084),.751,.079,0.),
    ((1.096,1.133,-.912),1.69,.138,0.),
    ((2.36,2.311,5.067),3.08,.78,.22),
    ((3.389,2.04,6.004),3.271,.84,.69),
    ((2.534,1.97,7.165),2.36,.11,.44),
]


def obstruction():
    solid=np.zeros(RESOLUTION,dtype='float32')
    for limits in json.loads(VOLUMES.read_text()):
        lo,hi=(np.array(limits).reshape((2,3))-ORIGIN)*SCALE
        low=np.clip(np.round(lo).astype(int),0,RESOLUTION)
        high=np.clip(np.round(hi).astype(int),0,RESOLUTION)
        solid[tuple(slice(a,b) for a,b in zip(low,high))]=1.
    return solid


def ambient(solid):
    # Thin hardware shadows live near the surface. Shelving, alcoves and
    # larger structural detail remove indirect light over a wider range.
    occupied=np.zeros_like(solid)
    for sigma,weight in [(8.,.24),(3.,.41),(1.25,.35)]:
        occupied+=weight*gaussian_filter(solid,sigma,mode='nearest')
    return 1.-np.clip((occupied-.222)*1.45,0,.65)


def bilinear(plane,u,v):
    u0=np.minimum(u.astype('int32'),plane.shape[0]-1)
    u1=np.minimum(u0+1,plane.shape[0]-1)
    v0=np.minimum(v.astype('int32'),plane.shape[1]-1)
    v1=np.minimum(v0+1,plane.shape[1]-1)
    du=(u-u0).astype('float32')[:,None]
    dv=(v-v0).astype('float32')[None,:]
    horizontal=plane[u0]*(1.-du)+plane[u1]*du
    return horizontal[:,v0]*(1.-dv)+horizontal[:,v1]*dv


def transport(solid,source):
    # Sweep the six cube faces outward from the lamp. Each cell samples the
    # previous front along its line of sight to the source. The interpolation
    # widens the penumbra as the distance from the obstruction increases.
    visible=np.zeros_like(solid)
    visible[tuple(source)]=1.
    for axis in range(3):
        occupancy=np.moveaxis(solid,axis,0)
        mask=np.moveaxis(visible,axis,0)
        a,b=np.delete(source,axis)
        x=source[axis]
        for sign in [-1,1]:
            last=np.ones((1,1),dtype='float32')
            before_u,before_v=a,b
            length=x if sign<0 else mask.shape[0]-x-1
            for d in range(1,length+1):
                u0,u1=max(0,a-d),min(a+d+1,mask.shape[1])
                v0,v1=max(0,b-d),min(b+d+1,mask.shape[2])
                u=np.arange(u0-a,u1-a,dtype='float32')*((d-1)/d)+(a-before_u)
                v=np.arange(v0-b,v1-b,dtype='float32')*((d-1)/d)+(b-before_v)
                incoming=bilinear(last,u,v)
                region=np.s_[x+sign*d,u0:u1,v0:v1]
                np.maximum(mask[region],incoming,out=mask[region])
                last=incoming*(1.-.91*occupancy[region])
                before_u,before_v=u0,v0
    return visible


def direct(solid):
    denominator=np.full((*RESOLUTION,2),.087,dtype='float32')
    obstruction=np.zeros_like(denominator)
    for point,radius,duty,standby in LAMPS:
        c=np.floor((np.array(point)-ORIGIN)*SCALE).astype(int)
        reach=int(np.ceil(radius*SCALE))
        lo=np.maximum(0,c-reach)
        hi=np.minimum(RESOLUTION,c+reach+1)
        region=tuple(slice(x,y) for x,y in zip(lo,hi))
        uvw=[(np.arange(x-z,y-z,dtype='float32')/SCALE)**2 for x,y,z in zip(lo,hi,c)]
        d2=uvw[0][:,None,None]+uvw[1][None,:,None]+uvw[2][None,None,:]
        light=np.maximum(1.-d2/radius**2,0.)**2/(.54+d2)
        blocked=1.-transport(solid[region],c-lo)
        for channel,power in enumerate([duty,standby]):
            if power==0.:
                continue
            denominator[region+(channel,)]+=light*power
            obstruction[region+(channel,)]+=light*power*blocked
        print('Lamp',point,'center mask',int(solid[tuple(c)]),flush=True)
    masked=obstruction/denominator
    for channel in range(2):
        masked[...,channel]=gaussian_filter(masked[...,channel],1.23)
    return 1.-np.clip(masked*.712,0.,.53)


def window_spill(solid):
    """Envelope of light scattered by the two low banks of wet glass.

    Incoming sources sit just inside the sill and only the downward half
    of their field is used. The live exterior handles higher surfaces.
    """
    spill=np.zeros_like(solid)
    radius=.97
    reach=int(np.ceil(radius*SCALE))
    points=[(-3.449,.954,z) for z in np.linspace(-1.11,1.6,11)]
    points.extend((x,.911,-1.51) for x in np.linspace(-1.97,1.05,13))
    for point in points:
        c=np.floor((np.array(point)-ORIGIN)*SCALE).astype(int)
        lo=np.maximum(0,c-reach)
        hi=np.minimum(RESOLUTION,c+reach+1)
        region=tuple(slice(x,y) for x,y in zip(lo,hi))
        xyz=[(np.arange(x-z,y-z,dtype='float32')/SCALE)**2 for x,y,z in zip(lo,hi,c)]
        d2=xyz[0][:,None,None]+xyz[2][None,None,:]
        light=np.maximum(1.-d2/(radius**2),0.)**2/(1.+.24*xyz[1][None,:,None])
        spill[region]+=light*transport(solid[region],c-lo)
    sheen=gaussian_filter(spill,1.75)
    x,y,z=[np.arange(n,dtype='float32')/SCALE+b for b,n in zip(ORIGIN,RESOLUTION)]
    west=np.maximum(np.abs(x[:,None]+3.7),np.abs(z-.24)-1.51)
    north=np.maximum(np.abs(z+1.7),np.abs(x[:,None]+.46)-1.645)
    bank=np.clip((.91-np.minimum(west,north))/.32,0.,1.)
    height=np.clip((.95-y)/.27,0.,1.)
    visibility=bank[:,None,:]*height[None,:,None]
    return np.clip(sheen*.234*visibility,0.,.922)


def bake():
    start=monotonic()
    mask=obstruction()
    ao=ambient(mask)
    key=direct(mask)
    spill=window_spill(mask)
    values=np.concatenate([ao[...,None],key,(1.-spill)[...,None]],axis=3)
    atlas=np.round(np.clip(values,0.,1.)*255).astype('uint8').transpose(1,2,0,3)
    flat=atlas.reshape(8,12,320,288,4).transpose(0,2,1,3,4).reshape(2560,3456,4)
    Image.fromarray(flat).save(FINISHES/'contact_volume.png')
    print('Packed ambient, directional and window fields in %.1f s'%(monotonic()-start))


if __name__=='__main__':
    bake()
