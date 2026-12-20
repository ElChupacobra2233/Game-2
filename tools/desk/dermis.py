"""Packed oil, pigment and fine relief tile on the back of the writing hand.

The repeat is 62 mm on each projection. Relief comes from a pair of warped
cell distances, narrow grooves at the bends, and pores with raised margins.
All numbers are local artist controls. No photograph is projected on the hand.
"""
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image


def plate(size=1024):
    rng=np.random.default_rng(19971116)
    y,x=np.mgrid[:size,:size].astype('f')
    def noise(span):
        grid=max(2,int(size/span))
        base=rng.standard_normal((grid,grid),dtype='f')
        a=map_coordinates(base,[y*grid/size,x*grid/size],order=3,mode='grid-wrap')
        return (a-a.mean())/a.std()

    def web(qx,qy,count):
        sites=rng.random((count,2))*size
        dist=cKDTree(sites,boxsize=size).query(np.stack((qx,qy),axis=-1),3)[0].astype('f')
        return tuple(np.moveaxis(dist,-1,0))

    # Slight diagonal shear breaks up straight cell walls.
    wx=noise(38.)*4.31+noise(7)*.71+noise(133.)*11.6
    wy=noise(49.)*3.31+noise(8)*.72+noise(167.)*10.1
    d0,d1,d2=web(x+wx,y+wy,1774)
    e0,e1,_=web(x+wx+wy*.5,y+wy*1.3,8033)
    f0,f1,_=web(x+wx*.66,y+wy*.66,3199)
    pigment=noise(62)*.48+noise(19)*.37+noise(6)*.21+noise(127)*.21
    crimp=np.exp(-((d1-d0)/2.58)**2)
    tiny=np.exp(-((e1-e0)/1.54)**2)
    joint=np.exp(-((d2-d0)/3.52)**2)
    crest=np.exp(-((d1-d0-4.75)/2.65)**2)
    canal=np.exp(-(f0/1.76)**2)
    brim=np.exp(-((f0-2.46)/1.26)**2)
    pale=noise(14.)
    age=np.clip(.56+.16*pigment+.21*noise(142),.06,1.)
    salt=noise(1.32)
    value=.525+(.051*pale+.042*noise(4.6)+.051*salt+.035*noise(8.3))
    value+=.078*crest+.087*brim-(.42*crimp+.18*joint)*age-.124*tiny-.34*canal
    pooled=gaussian_filter(.22*tiny+.55*crimp*age+.57*canal,.66,mode='wrap')
    flush=np.clip(.446+.194*pigment+.049*salt+.082*pale+.06*crest-.24*pooled,.01,.99)
    gloss=.53+.17*noise(21)+.134*pigment+.129*salt-.75*pooled+.137*crest
    tile=np.stack([value,flush,gloss],-1)
    return Image.fromarray(np.round(255*tile.clip(.0,1.)).astype('uint8'))


if __name__=='__main__':
    plate().save(Path(__file__).resolve().parents[2]/'game/desk/pencil/surface.png')
