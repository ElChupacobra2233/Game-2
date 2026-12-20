"""Resolve subvoxel seams on a clenched fist before dual contour extraction.

The contourer places one vertex in each active voxel. Four edge crossings
on one shared face would put four triangles on its dual edge. Join the two
pads at that face on the side nearest contact. Work only in a neighbourhood
of the saddle and leave the nail field and all broad contours untouched.
"""
import numpy as np


def crossings(field):
    for i in range(3):
        f=np.moveaxis(field,i,0)
        sign=f<0
        a=sign[:,:-1,:-1]
        b=sign[:,1:,:-1]
        c=sign[:,1:,1:]
        d=sign[:,:-1,1:]
        bad=(a==c)&(b==d)&(a!=b)
        if bad.any():
            p=np.argwhere(bad)
            yield p[:,np.argsort([i]+[j for j in range(3) if j!=i])]+.5*(np.arange(3)!=i)


def repair(field,low,step):
    for iteration in range(12):
        ambiguous=list(crossings(field))
        if not ambiguous:
            return field
        for center in np.vstack(ambiguous):
            base=np.floor(center).astype(int)
            sl=tuple(slice(max(0,j-3),min(n,j+5)) for j,n in zip(base,field.shape))
            q=np.ogrid[sl]
            r2=sum((q[j]-center[j])**2 for j in range(3))
            sphere=(np.sqrt(r2)-1.234-.037*iteration)*step
            k=.891*step
            local=field[sl]
            h=np.maximum(0.,k-np.abs(local-sphere))
            local[:]=np.minimum(local,sphere)-h*h*.25/k
    if list(crossings(field)):
        raise ValueError('Unresolved pad seam')
    return field


def refine(vertices,n,f):
    """Retain the orientation of every triangle after adding small wrinkles."""
    from model import unit
    # In the narrow web between index and thumb, correct any thin slivers
    # displaced through the opposite surface by the knuckle relief.
    # Limit the slope of deep wrinkles on the inside of the grip. A
    # shaded normal can cross a face before the geometry folds over.
    for _ in range(32):
        faces = np.cross(vertices[f[:,1]]-vertices[f[:,0]],vertices[f[:,2]]-vertices[f[:,0]])
        refined = np.zeros_like(n)
        for i in range(3):
            np.add.at(refined,f[:,i],faces)
        refined = unit(.48*n+.52*unit(refined))
        failing = (np.einsum('ij,ij->i',faces,n[f].mean(axis=1))<=1e-6)
        failing |= (np.einsum('ij,ij->i',faces,refined[f].mean(axis=1))<=1e-6)
        if not failing.any():
            n=refined
            break
        for i in np.unique(f[failing]):
            linked = f[np.any(f==i,axis=1)]
            neighbours = np.unique(linked)
            vertices[i] += (vertices[neighbours].mean(axis=0)-vertices[i])*.41
    else:
        raise ValueError("Creases fold through the skin")
    return n
