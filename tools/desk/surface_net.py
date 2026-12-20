"""Closed zero-isosurface extraction for palms and moulded handsets."""
import numpy as np
from scipy.ndimage import map_coordinates
from model import unit

def polygonize(FIELD,LOW,STEP):
    SIZE=np.asarray(FIELD.shape)
    inside=FIELD<0.
    base=inside[:-1,:-1,:-1]
    crosses=np.zeros_like(base)
    for x,y,z in np.ndindex(2,2,2):
        crosses|=base^inside[x:x+SIZE[0]-1,y:y+SIZE[1]-1,z:z+SIZE[2]-1]
    ijk=np.argwhere(crosses)
    lookup=np.full(base.shape,-1,dtype=int)
    lookup[tuple(ijk.T)]=np.arange(len(ijk))
    sums=np.zeros_like(ijk,dtype='f')
    tally=np.zeros(len(ijk),dtype='f')
    faces=[]
    eye=np.eye(3,dtype=int)
    for i in range(3):
        axis,u,v=eye[i],eye[(i+1)%3],eye[(i+2)%3]
        for a in [np.zeros(3,dtype=int),u,v,u+v]:
            start=ijk+a
            p=FIELD[tuple(start.T)]
            q=FIELD[tuple((start+axis).T)]
            ids=np.flatnonzero((p<0.)^(q<0.))
            t=p[ids]/(p[ids]-q[ids])
            sums[ids]+=a+t[:,None]*axis
            tally[ids]+=1.
            if np.any(a):
                continue
            origins=ijk[ids]
            quads=np.stack([lookup[tuple((origins-offset).T)] for offset in (u+v,v,np.zeros(3,dtype=int),u)],axis=-1)
            quads[p[ids]>=0]=quads[p[ids]>=0,::-1]
            quads=quads[(quads>=0).all(axis=1)]
            faces.extend([quads[:,[0,1,2]],quads[:,[2,3,0]]])
    vertices=ijk+sums/tally[:,None]
    normals=unit(np.stack([map_coordinates(g,vertices.T,order=1) for g in np.gradient(FIELD)],axis=1))
    return LOW+vertices*STEP,normals,np.vstack(faces)

