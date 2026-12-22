"""Right index contact pose. Distances in millimetres from the pad on the key.

The distal pad meets the switch at the origin. Positive X runs back towards
the wrist, positive Z is the thumb side. The thumb hangs free of the palm.
Run skin_build.py afterwards. It keeps the sleeve and exchanges the hand.
"""
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter
import grip as g
import tailor
from closed_skin import refine, repair
from model import unit, node, objects, write, OUT

DIGITS = [np.array(points, float) for points in [
    [(102, 47, -6, 14.1), (83, 48, -3, 13.0), (67, 47, -2, 11.1),
     (51, 43, -.7, 9.85), (31, 36, .1, 10.19), (23, 31, .25, 8.65),
     (12.21, 20.71, .09, 8.65), (7.29, 13.31, -.19, 7.59), (0, 7.25, 0, 7.8)],
    [(106, 48, -22, 14.3), (89, 47, -24, 13.35), (73, 46, -23, 11.89),
     (61, 38, -22.1, 10.36), (47, 24.6, -21.2, 10.15), (51, 15.8, -21., 8.72),
     (63.6, 14, -20.9, 8.63), (73, 14.4, -21, 7.86), (82, 15.34, -20.9, 7.4)],
    [(113, 44, -38, 13.8), (96, 44, -41, 12.35), (80, 43, -43.34, 11.21),
     (70, 35, -42.9, 9.9), (60, 20.7, -41.7, 9.45), (66.3, 13.8, -40.7, 8.1),
     (78, 14, -39.7, 8.), (87.5, 14.46, -39, 7.4), (94, 15.16, -37.4, 7.06)],
    [(122, 40, -49, 12.63), (104, 40, -56., 10.64), (90, 39.7, -60.8, 9.4),
     (81, 31.2, -61., 8.61), (74.5, 19.3, -60., 8.5), (80., 13.3, -58., 7.36),
     (91., 13.6, -56.6, 7.06), (99.1, 13.32, -55.7, 6.76), (104.1, 13.25, -55.1, 6.1)],
    [(140, 40, -14, 16.2), (124, 37, -3, 19.2), (110, 33, 10, 18.6),
     (96, 28, 20, 14.12), (80, 24, 25.1, 12.39), (68, 21.9, 28, 11.5),
     (58, 21, 27.35, 11.6), (51, 20.2, 25.71, 10.82), (43.7, 20., 22.32, 9.5)]
]]
PLATES = [
    ((-.88, .751, -.026), 10.76, 12.3),
    ((.31, -1., .027), 10.1, 11.82),
    ((.37, -1., -.071), 9.81, 11.53),
    ((.33, -1., -.165), 8.84, 10.6),
    ((-.28, .414, 1.), 13., 12.34)]
# The knuckles are staggered. The plane through them slopes to the little finger.
MCP = np.array([78., 43., -26.])
WRIST = np.array([155., 44., -22.])
U = unit(WRIST - MCP)
V = unit(np.cross(U, [.0, 1., -.118]))
W = np.cross(V, U)

def form(step=.99, *,digits=DIGITS, pinching=False):
    g.STEP = step
    g.LOW, high = np.array([-15., -6., -77.]), np.array([197., 82., 50.])
    if pinching:
        g.LOW,high = np.array([-24.,-26.,-77.]),np.array([197.,94.,53.])
    g.SIZE = np.ceil((high - g.LOW)/step).astype(int)
    g.AXES = [np.arange(k, dtype='f')*step+lo for k,lo in zip(g.SIZE,g.LOW)]
    coords = [a.reshape([-1 if i==j else 1 for j in range(3)]) for i,a in enumerate(g.AXES)]
    def axis(d):
        return sum((x-c)*s for x,c,s in zip(coords,MCP,d))
    u,v,w = [axis(d) for d in (U,V,W)]
    # Superellipse sections from the metacarpals to the sleeve opening.
    cross = np.array([
        (-19., .5, .5), (-12., 23., 6.6), (0., 37., 12.83),
        (20., 40., 15.44), (42., 36., 17.1), (56., 32.7, 18.4),
        (75., 28.5, 18.61), (91., 26., 17.2), (99., 22., 14.2),
        (105., .5, .5)])
    q = np.linspace(-19.,105.,512)
    values = PchipInterpolator(cross[:,0],cross[:,1:])(q)
    rv,rw = [np.interp(u+v*.259,q,series).astype('f') for series in values.T]
    shape = ((np.abs(v/rv)**2.47+np.abs(w/rw)**2.28)**.43-1.)*rw
    g.FIELD = np.maximum(shape,np.maximum(-19.-u-.259*v,u+.259*v-105.)).astype('f')
    del rv,rw,shape,u,v,w
    for digit in digits:
        spline = CubicSpline(np.arange(len(digit)),digit)
        g.segment(spline(np.linspace(0,2,5)),4.16)
        g.segment(spline(np.linspace(2,8,26)),1.41)
    # First dorsal interosseous and the web. The gap below the web
    # opens towards the index finger and never touches the other pads.
    g.segment([(115,46,2,14.2),(97,42,4,14.7),(81,37,4,13.6),
               (72,35,6.8,9.9)],5.8)
    g.segment([(118,33,-9,16.),(97,31,2,15.9),(85,30,7.8,11.6),
               (75,31,6,7.4)],5.34)
    g.segment([(138,36,-37,16.8),(117,36,-44,12.94),(98,35,-53,9.1)],4.2)
    g.segment([(131,38,-14,17.62),(114,29,-2,17.11),(100,29,9,14.1)],5.1)
    if pinching:
        # The open thumb web and the side of the first metacarpal.
        g.segment([(108,37,7,14.),(91,31,14,11.),(78,24,16,8.8)],4.5)
        g.segment([(88,39,8,10.),(77,36,10,7.8),(71,32,11,7.1)],4.)
        g.FIELD[:] = gaussian_filter(g.FIELD,.76)
    else:
        # Narrow the index at the flexor tendons and square the distal joint.
        g.segment([(34.,35.7,-2.,8.85),(29.,35.,2.2,8.72)],1.54)
        g.segment([(12.86,21.4,-2.,7.47),(11.67,20.82,2.04,7.39)],1.28)
        g.FIELD[:] = gaussian_filter(g.FIELD,.76)
        g.FIELD[:] = -g.blend(-g.FIELD,coords[1],1.12)
    repair(g.FIELD,g.LOW,g.STEP)


def sculpt(v,n,*,digits=DIGITS,plates=PLATES,pinching=False):
    x,y,z = v.T
    tint = np.tile([.674,.486,.389],(len(x),1))
    rng = np.random.default_rng(179912)
    # Vascular colour and tendon relief live in object space beneath the pores.
    relief = .026*np.sin(x*.708-.234*z)*np.sin(.87*y+.52*z)
    def tint_at(mask, rgb, height=.0):
        tint[:] += mask[:,None]*rgb
        relief[:] += mask*height
    def spot(center,radii,rgb,h):
        dist = (v-np.array(center))/radii
        tint_at(np.exp(-np.sum(dist*dist,axis=1)),rgb,h)
    top = np.clip(n@W,0.,1.)
    top *= np.clip((x-56.)/16.,0.,1.)
    depth = np.clip(-n[:,1]+.16,0.,1.)
    tint_at(depth,[.011,.012,.021])
    tint_at(top,[-.016,.004,.019])
    for i,digit in enumerate(digits):
        for j in (2,4,6):
            point = digit[j,:3]
            radius = digit[j,3]
            spot(point,[radius*1.42]*3,[.066,-.042,-.037],.51)
            bone = unit(digit[j+1,:3]-digit[j-1,:3])
            side = unit(np.cross(bone,plates[i][0] if i==4 else [0.,1.,0.]))
            across = (v-point)@side
            along = (v-point)@bone
            # Irregular arcs track each joint rather than forming rings.
            bound = np.exp(-np.sum((v-point)**2,axis=1)/(radius*1.55)**2)
            bound *= np.exp(-np.power(across/(radius*.84),4.))
            for k in range(-2,3):
                tilt = rng.uniform(-.19,.19)
                arc = rng.uniform(.012,.061)
                w = along+k*1.46+tilt*across+arc*across**2+.17*np.sin(.72*across+k)
                strength = (.9-.161*abs(k))*bound
                tint_at(strength*np.exp(-(w/.59)**2),[-.129,-.127,-.123],-.365)
                tint_at(strength*np.exp(-((w-.81)/.58)**2),[.044,.034,.031],.124)
        spot(digit[-1,:3],(10.,11.,11.),[.032,-.016,-.012],.01)
        if i==4:
            continue
        d = np.clip((x-digit[2,0])/76.,0.,1.)
        path = digit[2,2]*(1.-.5*d)-12.*d+1.47*np.sin(.041*x+i)
        arch = top*np.sin(np.pi*d)**.71
        tint_at(arch*np.exp(-((z-path)/4.87)**2),[.015,.022,.019],.89)
        tint_at(arch*np.exp(-((z-path+5.94)/6.)**2),[-.011,-.012,-.009],-.32)
    for i in range(8):
        bank = z+22.+4.61*np.cos(x*.074+i)+.33*(x-116.)*np.sin(i*2.41)-29.*np.sin(1.761*i)
        hue = top*np.exp(-((x-rng.uniform(88.,132.))/24.)**2)
        tint_at(hue*np.exp(-(bank/2.15)**2),[-.054,-.027,-.012],.34)
        tint_at(hue*np.exp(-((bank+1.6)/1.72)**2),[-.021,-.023,-.021],-.176)
    broad = np.sin(.31*x+.177*y)*np.cos(.311*z+.211*x+.049*y)
    tint += (.018*broad+rng.normal(0.,.006,len(v)))[:,None]*[1.,.77,.57]
    # Preserve the contact patch and leave each nail bed under its plate.
    pads = np.ones_like(relief)
    for digit in digits:
        d = np.linalg.norm(v-digit[-1,:3],axis=1)
        pads = np.minimum(pads,np.clip((d-12.)/6.,0.,1.))
    relief *= pads
    out = v+n*relief[:,None]
    if not pinching:
        out[:,1] -= out[:,1].min()*np.clip(1.-out[:,1]/4.,0.,1.)
    return out,tint


def skin(draft=False,*,digits=DIGITS,plates=PLATES,pinching=False):
    form(digits=digits,pinching=pinching)
    v,n,f = g.polygonize()
    vertices,tint = sculpt(v,n,digits=digits,plates=plates,pinching=pinching)
    n = refine(vertices,n,f)
    if not draft:
        shade = g.occlusion(vertices*.00153,n,f)
        tint *= 1.-shade[:,None]*[.69,.72,.76]
    with node("Grip"):
        g.mesh("Grip","Palm",vertices,n,f,tint)
        for i,(digit,plate) in enumerate(zip(digits,plates)):
            # The index pad is spread against the cap. Use the distal
            # bone axis for its cuticle rather than the flattened pulp.
            path = np.delete(digit,-2,0) if i==0 and not pinching else digit
            g.nail(path,*plate,oval=True,loaded=True)


if __name__=="__main__":
    del objects["Stationery"]
    skin()
    tailor.sleeve()
    write(OUT/"press.glb")
