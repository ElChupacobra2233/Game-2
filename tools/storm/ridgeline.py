"""Render a procedural mountain range into an angular relief map.

The radial terrain occupies the horizon beyond the drive. Red stores exposed
gneiss, green holds the snow mask, blue is normalized distance to the camera,
and alpha cuts the rock against the moving cloud field. Rebuild with NumPy,
SciPy and Pillow. All bearings in radians, centre column north.
"""
from pathlib import Path

import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter1d
from PIL import Image

OUT = Path(__file__).resolve().parents[2]/"game"/"storm"/"relief.png"
rng = np.random.default_rng(199711220)
W, H, R = 7168, 640, 392
dtheta = 2*np.pi/W
a = (np.arange(W)-W*.5)*dtheta
depth = np.linspace(.54,1.05,R,dtype=np.float32)[:,None]
y,x = np.indices((R,W),dtype=np.float32)


def line(period):
    n = gaussian_filter1d(rng.standard_normal(W),period,mode="wrap")
    return n/n.std()


def field(xx, yy, sx, sy):
    n = round(W/sx)
    tile = rng.standard_normal((round(R/sy)+8,n),dtype=np.float32)
    values = map_coordinates(tile,[3+yy/sy,xx*(n/W)],mode="grid-wrap",order=3)
    return values/values.std()


def sat(v):
    return np.clip(v,0.,1.)


# Lead ridges. The central cirque and the two lower eastern shoulders frame
# the approach light. Rock spurs run diagonally off separate breaks in slope.
cut = np.array([[-1.53,.19],[-.92,.25],[-.73,.165],[-.64,.231],[-.51,.186],
                [-.381,.222],[-.338,.238],[-.278,.254],[-.232,.258],[-.187,.241],
                [-.148,.257],[-.09,.265],[-.058,.263],[-.017,.231],[.031,.206],
                [.068,.238],[.089,.234],[.133,.198],[.168,.184],[.221,.172],
                [.29,.198],[.367,.191],[.462,.163],[.578,.215],[.71,.241],[1.37,.20]])
profile = np.interp(a,cut[:,0],cut[:,1])
profile += (.014+.048*sat((abs(a)-.62)/1.))*line(73)*.46
profile += .0024*line(9)+.00089*line(1.7)
# Keep the same high point above the dispatcher's desk across bakes.
profile += np.exp(-((a+.084)/.064)**2)*(.265-profile[np.argmin(abs(a+.084))])
drift = line(47)*.282+line(119)*.251+.54*np.cos(a*39.+3.4)
curved = x+(y-283.)*drift.astype(np.float32)
curved += field(x,y,22.,41.)*3.87 + field(x,y,7.,12.)*.87
gullies = .7*field(curved,y,35.,82.) + .44*field(curved,y,17.,68.)
gullies += .218*field(curved,y,7.,32.) + .15*field(curved,y,3.1,19.)
fracture = field(x,y,2.4,5.)*.00146 + field(x,y,1.9,2.36)*.00066
scarp = (.013*field(curved,y,49.,103.)-.018*abs(gullies)+fracture)
crest = profile[None,:]-.439*abs(depth-.915)**1.09 + scarp
crest -= gaussian_filter1d(crest.max(axis=0)-profile,1.27,mode="wrap")
crest = crest.astype(np.float32)
# Surface light and snow deposition measured against physical gradients.
rock = gaussian_filter1d(crest*depth,1.28,axis=0)
du = np.gradient(gaussian_filter1d(rock,1.8,axis=1),axis=1)/(depth*dtheta)
dr = np.gradient(rock,axis=0)/(depth[1]-depth[0])
up = 1./np.sqrt(du*du+dr*dr+1.)
lit = sat((.51+.66*du+.29*dr)*up)
crust = sat((up-.31)*2.9)
dent = sat((.24+.24*lit+.43*crust)-.38*sat(gullies*.41+.5))
high = sat((crest-.172)/.056)
cover = sat((dent+.22*high-.539)*3.67)*high
shade = sat(.23+.58*lit+.16*up+.07*gullies)
cover *= (.47+.53*lit)
dist = sat((depth-.54)*1.96)
# Orthogonal angular sampling casts the first visible surface, naturally
# hiding the lower intervening valleys. Blur only the small subpixel shadow.
pixels = np.empty((H,W,4),np.uint8)
angles = np.linspace(.46,-.085,H)
skyline = np.maximum.accumulate(crest,axis=0)
for i in range(W):
    indices = np.searchsorted(skyline[:,i],angles)
    coverage = indices<R
    indices[~coverage] = R-1
    pixels[:,i,0] = np.rint(255*shade[indices,i])
    pixels[:,i,1] = np.rint(255*cover[indices,i])
    pixels[:,i,2] = np.rint(255*dist[indices,0])
    pixels[:,i,3] = 255*coverage
# Trace the edge of the hanging snow fields down either face of each
# spine. Sampling relative to the summit keeps the skyline undisturbed.
summit = gaussian_filter1d(np.argmax(pixels[...,3],axis=0).astype(float),4.,mode="wrap")
slope = .872*np.cos(19.*a+1.75)
rows,columns = np.indices((H,W),dtype=np.float32)
delta = (rows-224.).clip(-38.,42.)
cross = np.mod(columns-delta*slope, W)
head = map_coordinates(summit,[cross],order=1,mode="grid-wrap")
elevation = (rows+.21*(head-summit)).clip(0.,H-1.)
for channel in (0,1):
    warped = map_coordinates(pixels[...,channel],[elevation,cross],order=1,mode="grid-wrap")
    mix = .88*sat((rows-summit)/12.)
    pixels[...,channel] = np.rint(pixels[...,channel]*(1.-mix)+warped*mix)
Image.fromarray(pixels).save(OUT)
