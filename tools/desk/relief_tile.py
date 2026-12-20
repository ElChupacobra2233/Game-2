"""Offline slopes for close inspection of the dispatcher, in millimetres.

Surface derivatives from a two-pixel screen quad left a ladder under the
fluorescent on the index finger. Author both directions of the slope here.
The blue channel holds correlated, finer pigment for the glossy ridges.
"""
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image
from model import OUT


def generate(size=768,width=54.):
    rng = np.random.default_rng(16111997)
    y,x = np.mgrid[:size,:size].astype('f')/size
    def field(radius):
        noise = rng.standard_normal(x.shape).astype('f')
        n = gaussian_filter(noise,radius,mode="wrap")
        return n / n.std()
    # A shallow irregular lattice of furrows. Use whole tile periods at
    # either boundary, with phase shifts to break the rows into short arcs.
    relief = .0036*field(.76)+.0037*field(1.41)+.0074*field(4.1)
    for u,v,weight in [(44,28,1.),(-27,45,.87),(13,-37,.53)]:
        phase = u*x+v*y+.21*field(14.)+.071*field(5.3)
        cracks = np.exp(-((phase-np.rint(phase))/.097)**2)
        relief -= .0214*weight*cracks*np.clip(.72+.38*field(6.),0.,1.)
    # Irregular pores. A warm edge around the follicle catches the side light.
    pores = np.zeros_like(x)
    idx = rng.integers(0,size*size,9301)
    pores.flat[idx] = rng.uniform(.33,1.14,len(idx))
    holes = gaussian_filter(pores,.94,mode="wrap")
    rings = gaussian_filter(pores,1.81,mode="wrap")
    relief += .107*rings-.194*holes
    relief = gaussian_filter(relief,.45,mode="wrap")
    def gradient(axis):
        return (np.roll(relief,-1,axis)-np.roll(relief,1,axis))*(.5*size/width)
    dx,dy = gradient(1),gradient(0)
    tint = .067*field(1.02)+.041*field(6.)+.047*field(12.)+relief*3.12-.57*holes
    # Cover +/- 0.30 slope at the sharpest pores.
    packed = .5+np.stack((dx/.6,dy/.6,tint),axis=-1)
    return np.clip(np.rint(packed*255.),0.,255.).astype('uint8')


if __name__=="__main__":
    Image.fromarray(generate()).save(OUT/"pores.png")
