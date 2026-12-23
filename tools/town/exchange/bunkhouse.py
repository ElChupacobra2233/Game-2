"""The bunkhouse at Fir Bend as the county's man found it, three days after: built as
geometry in metres, lit by the flash beside the lens, traced, then developed.

x runs to the right, y up, z into the room. The six bunks stand with their heads
to the left wall. light() gives the traced picture, develop() the print.
"""
from math import cos, pi, sin

import numpy as np
import trimesh
from pathlib import Path
import sys
from PIL import Image
from scipy import ndimage as nd
import mitsuba as mi

mi.set_variant("llvm_ad_rgb")
import drjit as dr
dr.set_thread_count(2)
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"kit"))
import relief                   # The blanket and the cup of the whole night.

T = mi.ScalarTransform4f
SIZE = (1200, 900)
INNER = (42, 40, 1116, 768)     # Picture inside the white border: left, top, width, height.
LEFT, RIGHT, FAR, NEAR, ROOF = -2.35, 1.95, 8.2, -1.6, 2.55
BEDS = [2.45+.97*i for i in range(6)]
EYE, FOCUS, SHIFT = (.90, 1.70, .05), .86, (.225, .205)
FLASH = (.40, 2.10, .02)
rng = np.random.default_rng(1119)


def field(p, seed, scale, n=9):
    """Smooth value between about -1 and 1 for points, made of a few waves."""
    r = np.random.default_rng(seed)
    k = r.normal(0, 1, (n, 3)); k /= np.linalg.norm(k, axis=1)[:, None]
    k *= 2*pi/scale*r.uniform(.6, 1.7, (n, 1))
    return np.sin(p@k.T+r.uniform(0, 2*pi, n)).sum(1)/n**.5*.8


def mesh(name, v, f, uv=None, smooth=True, normals=None):
    v, f = np.asarray(v, np.float32), np.asarray(f, np.uint32)
    m = mi.Mesh(name, len(v), len(f), has_vertex_normals=smooth, has_vertex_texcoords=uv is not None)
    q = mi.traverse(m)
    q["vertex_positions"], q["faces"] = v.ravel(), f.ravel()
    if uv is not None: q["vertex_texcoords"] = np.asarray(uv, np.float32).ravel()
    if smooth:
        own = np.asarray(trimesh.Trimesh(v, f, process=False).vertex_normals, np.float32)
        if normals is not None: own = np.where(np.isnan(normals), own, normals).astype(np.float32)
        q["vertex_normals"] = own.ravel()
    q.update()
    return m


class Pile:
    """Meshes of one finish, put together before they go to the tracer."""
    def __init__(self): self.v, self.f, self.t, self.w, self.n = [], [], [], [], 0

    def add(self, v, f, uv=None, normals=None):
        self.v.append(np.asarray(v, float)); self.f.append(np.asarray(f)+self.n)
        self.t.append(np.zeros((len(v), 2)) if uv is None else uv)
        self.w.append(np.full((len(v), 3), np.nan) if normals is None else normals); self.n += len(v)

    def shape(self, name, bsdf, smooth=True):
        m = mesh(name, np.vstack(self.v), np.vstack(self.f), np.vstack(self.t), smooth, np.vstack(self.w))
        path = f"{WORK}/{name}.ply"
        m.write_ply(path)
        return {"type": "ply", "filename": path, "face_normals": not smooth, "bsdf": bsdf}


def grid(a, b, wrap=False):
    """Triangles of a sheet of a by b points."""
    i, j = np.meshgrid(np.arange(a-1), np.arange(b if wrap else b-1), indexing="ij")
    p, q = i*b+j, i*b+(j+1) % b
    return np.vstack([np.stack([p, q, p+b], -1).reshape(-1, 3), np.stack([q, q+b, p+b], -1).reshape(-1, 3)])


def board(pile, a, b, thick, up, r, tone_row, wide):
    """One plank from a to b. Its picture is a strip of the wood sheet, never the same twice."""
    a, b, up = np.array(a, float), np.array(b, float), np.array(up, float)
    along = b-a; long = np.linalg.norm(along); along /= long
    side = np.cross(up, along)
    n = 24
    s = np.linspace(0, 1, n)
    # Planks cup, warp and end where somebody's saw ended them.
    bend = r.normal(0, .0025)*np.sin(pi*s)+r.normal(0, .0018)*np.sin(2*pi*s)
    twist = r.normal(0, .006)*(s-.5)
    base = a+along*(s[:, None]*long)+up*(bend+r.normal(0, .0016))[:, None]
    u0, v0 = r.uniform(0, 1, 2)
    e = .0035
    ring = [(-.5, -1, 0), (-.5, -e/thick, 0), (-.5+e/wide, 0, 0), (.5-e/wide, 0, 0), (.5, -e/thick, 0), (.5, -1, 0)]
    v, uv = [], []
    for k, (q, h, _) in enumerate(ring):
        v.append(base+side*(q*wide)+up*((h*thick)+twist*q*2)[:, None])
        uv.append(np.stack([u0+s*long/2.4, np.full(n, v0+(q+.5)*wide/1.2)], -1))
    v, uv = np.stack(v, 1).reshape(-1, 3), np.stack(uv, 1).reshape(-1, 2)
    pile.add(v, grid(n, len(ring), False)[:, ::-1], uv)


def tube(pile, points, r, n=12):
    p = np.array(points, float)
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
    ref = np.array([.31, .22, .93]); a = np.cross(t, ref); a /= np.linalg.norm(a, axis=1)[:, None]; b = np.cross(t, a)
    q = np.linspace(0, 2*pi, n, endpoint=False)
    v = p[:, None]+r*(np.cos(q)[None, :, None]*a[:, None]+np.sin(q)[None, :, None]*b[:, None])
    pile.add(v.reshape(-1, 3), grid(len(p), n, True))


def arc(a, b, lift, n=24):
    """Bow of a bedstead from foot to foot, square with round shoulders."""
    a, b = np.array(a, float), np.array(b, float)
    s = np.linspace(0, 1, n*3)
    out = np.linalg.norm(b-a); r = .07; long = 2*(lift-r)+(out-2*r)+pi*r; d = s*long; pts = []
    for q in d:
        if q < lift-r: x, y = 0, q
        elif q < lift-r+pi*r/2: w = (q-lift+r)/r; x, y = r-r*cos(w), lift-r+r*sin(w)
        elif q < lift-r+pi*r/2+out-2*r: x, y = r+q-(lift-r+pi*r/2), lift
        elif q < long-(lift-r): w = (q-(lift-r+pi*r/2+out-2*r))/r; x, y = out-r+r*sin(w), lift-r+r*cos(w)
        else: x, y = out, long-q
        pts.append(a+(b-a)/out*x+np.array([0, y, 0]))
    return pts


def lathe(pile, profile, at, n=64, turn=(0, 0), scale=1.):
    p = np.array(profile, float)*scale
    q = np.linspace(0, 2*pi, n, endpoint=False)
    v = np.stack([p[:, None, 0]*np.cos(q), np.repeat(p[:, None, 1], n, 1), p[:, None, 0]*np.sin(q)], -1).reshape(-1, 3)
    v[:, 1] += v[:, 0]*turn[0]+v[:, 2]*turn[1]
    pile.add(v+np.array(at), grid(len(p), n, True))


def cushion(pile, at, size, r, seed, n=44):
    """Tick filled with cotton: round at its edges, tufted, hollowed by the men who slept there."""
    sx, sy, sz = size
    for axis in range(3):
        for sign in (-1, 1):
            a, b = [k for k in range(3) if k != axis]
            u = np.linspace(-1, 1, n*2 if a == 0 else n); w = np.linspace(-1, 1, n*2 if b == 0 else n)
            g = np.zeros((len(u), len(w), 3))
            g[..., a], g[..., b], g[..., axis] = u[:, None], w[None], sign
            p = (g*np.array(size)/2).reshape(-1, 3)
            core = np.clip(p, -(np.array(size)/2-r), np.array(size)/2-r)
            d = p-core
            p = core+d/np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]*r
            top = np.clip(p[:, 1]/(sy/2), 0, 1)
            crown = (1-(2*p[:, 0]/sx)**4)*(1-(2*p[:, 2]/sz)**2)
            p[:, 1] += top*(.020*crown-.034*np.exp(-((p[:, 0]+.05)/.55)**2-(p[:, 2]/.24)**2))
            for tx in np.linspace(-.72, .72, 5):
                for tz in (-.19, .19):
                    p[:, 1] -= top*.013*np.exp(-((p[:, 0]-tx-.03*(tz > 0))**2+(p[:, 2]-tz)**2)/.045**2)
            p += (.0055*field(p, seed, .30))[:, None]*np.array([.5, 1, .8])
            uv = np.stack([p[:, 0]/.8, (p[:, 2]+(p[:, 1] if axis == 2 else 0)*sign)/.8], -1)
            f = grid(len(u), len(w))
            v = p+np.array(at)
            nrm = np.cross(v[f[0, 1]]-v[f[0, 0]], v[f[0, 2]]-v[f[0, 0]])[axis]*sign
            pile.add(v, f if nrm > 0 else f[:, ::-1], uv)


def laid(pile, m, at, yaw, scale=1.):
    """A thing of the room kit, turned and set down. Its z runs the other way than here."""
    p, n = m.p*scale*[1, 1, -1], m.n*[1, 1, -1]
    c, s = cos(yaw), sin(yaw)
    turn = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    pile.add(p@turn.T+np.array(at), m.t[:, ::-1], m.uv/.62, n@turn.T)


# ---- what the finishes look like, as sheets of grey
def clouds(w, h, sx, sy, seed, octaves=4):
    r = np.random.default_rng(seed)
    out = np.zeros((h, w))
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)
    for k in range(octaves):
        blur = np.exp(-2*pi*pi*((fy*sy*.5**k)**2+(fx*sx*.5**k)**2))
        a = np.fft.irfft2(np.fft.rfft2(r.normal(0, 1, (h, w)))*blur, (h, w))
        out += a/a.std()*.6**k
    return out/out.std()


def timber(seed, base, streak, dirt):
    """Sawn fir, 2.4 m by 1.2: grain drawn out along the plank, knots, nails, the tread of boots."""
    w, h = 2048, 1024
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    warp = 14*clouds(w, h, 170, 60, seed+1, 3)
    for _ in range(26):
        a, b, k = r.uniform(0, w), r.uniform(0, h), r.uniform(7, 16)
        dx, dy = (x-a+w/2) % w-w/2, (y-b+h/2) % h-h/2
        warp += np.sign(dy)*26*np.exp(-(dx/(4*k))**2-np.abs(dy)/(2.4*k))
    rings = np.sin((y+warp)*2*pi/15.+2.2*clouds(w, h, 400, 40, seed+2, 2))
    fine = clouds(w, h, 60, .8, seed+3, 2)
    g = 1+streak*(.55*rings+.45*fine)+.10*clouds(w, h, 200, 20, seed+4)
    r = np.random.default_rng(seed)
    for _ in range(26):
        a, b, k = r.uniform(0, w), r.uniform(0, h), r.uniform(7, 16)
        dx, dy = (x-a+w/2) % w-w/2, (y-b+h/2) % h-h/2
        q = np.hypot(dx/1.5, dy)/(k*.55)
        g *= 1-.30*np.exp(-q**4)*(.8+.2*np.sin(q*9))
    # Each plank was cut from another tree.
    tree = nd.gaussian_filter1d(r.normal(0, 1, h), 45, mode="wrap"); g *= (1+.10*tree/tree.std())[:, None]
    stain = clouds(w, h, 120, 70, seed+7)
    g *= 1-dirt*np.clip(stain-.2, 0, 2)*.17
    scratch = clouds(w, h, 25, .6, seed+8, 1)
    g *= 1+.10*np.clip(scratch-2., 0, 1.5)
    return np.clip(base*g, .02, .85)


def wool():
    """The kit's own cloth: two dark stripes and the county's stamp, as black and white film sees them."""
    a = np.asarray(Image.open(relief.FOLDER/"wool.webp").convert("RGB"), float)/255
    return np.clip((a**2.2)@np.array([.34, .46, .20]), .012, .8)


def ticking(seed):
    """Mattress stripe: a broad dark line between two narrow ones, faded, with what old mattresses have."""
    n = 1600
    y = np.arange(n)/n*.8*1000 % 40.
    line = lambda a, b: np.clip(np.minimum(y-a, b-y)*2.+.5, 0, 1)
    dark = np.maximum.reduce([line(14, 21), line(9.5, 11), line(24, 25.5)])
    page = np.repeat((.44*(1-.50*dark))[:, None], n, 1)
    twill = clouds(n, n, 1., 1., seed, 1)
    page *= 1+.05*twill+.07*clouds(n, n, 160, 160, seed+1)
    s = clouds(n, n, 90, 90, seed+2, 5)
    page *= 1-.30*np.clip(s-.9, 0, 1)-.20*np.exp(-((s-.9)/.05)**2)
    return np.clip(page, .02, .8)


def outside(seed):
    """The last daylight over the firs across the river, seen through rain on old glass."""
    w, h = 460, 480
    y = np.arange(h)[:, None]/h
    x = np.arange(w)
    r = np.random.default_rng(seed)
    crown = np.full(w, .86)
    for _ in range(26):
        a, top, k = r.uniform(-20, w+20), r.uniform(.74, .88), r.uniform(.0011, .0020)
        crown = np.minimum(crown, top+np.abs(x-a)*k*8*(1+.35*np.sin(np.abs(x-a)*1.1+a)))
    wood = np.clip((y-crown[None])*60+.5, 0, 1)
    sky = .030*(1-.35*y)*(1+.10*clouds(w, h, 90, 40, seed+1))
    glass = clouds(w, h, 5, 26, seed+2, 3)
    return np.clip(nd.gaussian_filter(sky*(1-wood)+.0045*wood, 1.6)*(1+.10*glass), .0005, 1)


def tex(a, bump=None):
    a = np.asarray(a, np.float32)
    colour = {"type": "bitmap", "bitmap": mi.Bitmap(np.repeat(a[..., None], 3, 2)), "raw": True}
    base = {"type": "twosided", "bsdf": {"type": "diffuse", "reflectance": colour}}
    if not bump: return base
    return {"type": "twosided", "bsdf": {"type": "bumpmap", "arbitrary": {"type": "bitmap", "bitmap": mi.Bitmap(a[..., None]), "raw": True}, "scale": bump,
                                          "bsdf": {"type": "diffuse", "reflectance": colour}}}


grey = lambda v: {"type": "rgb", "value": [v, v, v]}
gloss = lambda v, a=.1: {"type": "twosided", "bsdf": {"type": "roughplastic", "diffuse_reflectance": grey(v), "alpha": a}}


def scene(spp, scale=1.):
    floor, wall, roof, trim = Pile(), Pile(), Pile(), Pile()
    iron, tick, wools, white, rim, glass, brass, wick = [Pile() for _ in range(8)]
    r = np.random.default_rng(4)
    up, ex, ez = (0, 1, 0), (1, 0, 0), (0, 0, 1)
    # Floor along the room, in two lengths, with a dark gap between the planks.
    x = LEFT-.05
    while x < RIGHT:
        w = r.choice([.135, .14, .185])
        cut = r.uniform(1.6, 6.2)
        board(floor, (x+w/2, 0, NEAR), (x+w/2, 0, cut-.0015), .02, up, r, 0, w-r.uniform(.002, .006))
        board(floor, (x+w/2, 0, cut+.0015), (x+w/2, 0, FAR), .02, up, r, 0, w-r.uniform(.002, .006))
        x += w
    # Boards on the walls lie flat between the posts, the end wall stands upright.
    for wx, face in ((LEFT, (1, 0, 0)), (RIGHT, (-1, 0, 0))):
        y = 0.
        while y < ROOF+.1:
            w = r.choice([.14, .19])
            board(wall, (wx, y+w/2, NEAR), (wx, y+w/2, FAR), .02, face, r, 0, w-r.uniform(.002, .005))
            y += w
        for z in np.arange(NEAR+.3, FAR, 1.22):
            q = .045
            s = 1 if face[0] > 0 else -1
            board(trim, (wx+s*.085, 0, z), (wx+s*.085, ROOF, z), .09, face, r, 0, .042)
            for side in (-1, 1): board(trim, (wx+s*.045, 0, z+side*.021), (wx+s*.045, ROOF, z+side*.021), .03, (0, 0, side), r, 0, .085)
    # The window in the end wall, four panes, and the sill the lamp stands on.
    wl, wr, wb, wt = -.42, .50, 1.02, 1.98
    x = LEFT
    while x < RIGHT:
        w = r.choice([.14, .165, .19])
        # Boards end at both sides of the window.
        for stop in (wl, wr):
            if x < stop-.001 and x+w > stop: w = stop-x
        a, b = x, x+w
        if a > wl-.01 and b < wr+.01:
            for y0, y1 in ((0, wb), (wt, ROOF+.1)): board(wall, (x+w/2, y0, FAR), (x+w/2, y1, FAR), .02, (0, 0, -1), r, 0, w-.004)
        else: board(wall, (x+w/2, 0, FAR), (x+w/2, ROOF+.1, FAR), .02, (0, 0, -1), r, 0, w-r.uniform(.002, .006))
        x += w
    front = (0, 0, -1)
    for a, b, w in (((wl-.045, wb-.1, FAR-.022), (wl-.045, wt+.1, FAR-.022), .10), ((wr+.045, wb-.1, FAR-.022), (wr+.045, wt+.1, FAR-.022), .10),
                    ((wl-.1, wt+.05, FAR-.026), (wr+.1, wt+.05, FAR-.026), .11), ((wl-.08, wb-.06, FAR-.022), (wr+.08, wb-.06, FAR-.022), .09)):
        board(trim, a, b, .024, front, r, 0, w)
    board(trim, (wl-.11, wb+.012, FAR-.075), (wr+.11, wb+.012, FAR-.075), .028, up, r, 0, .17)
    cx, cy = (wl+wr)/2, (wb+wt)/2
    for a, b, w in (((cx, wb, FAR+.03), (cx, wt, FAR+.03), .030), ((wl, cy, FAR+.03), (wr, cy, FAR+.03), .030),
                    ((wl+.02, wb, FAR+.026), (wl+.02, wt, FAR+.026), .045), ((wr-.02, wb, FAR+.026), (wr-.02, wt, FAR+.026), .045),
                    ((wl, wt-.02, FAR+.024), (wr, wt-.02, FAR+.024), .045), ((wl, wb+.03, FAR+.024), (wr, wb+.03, FAR+.024), .05)):
        board(trim, a, b, .03, front, r, 0, w)
    # Ceiling boards and the joists under them.
    z = NEAR
    while z < FAR:
        w = r.choice([.14, .19, .19])
        board(roof, (LEFT, ROOF+.13, z+w/2), (RIGHT, ROOF+.13, z+w/2), .02, (0, -1, 0), r, 0, w-.004)
        z += w
    for z in np.arange(NEAR+.42, FAR, .81):
        board(trim, (LEFT, ROOF, z), (RIGHT, ROOF, z), .10, (0, -1, 0), r, 0, .045)
        for side in (-1, 1): board(trim, (LEFT, ROOF+.05, z+side*.022), (RIGHT, ROOF+.05, z+side*.022), .02, (0, 0, side), r, 0, .10)
    # A rail with pegs, and nothing on them.
    board(trim, (RIGHT-.095, 1.62, 1.2), (RIGHT-.095, 1.62, 6.9), .022, (-1, 0, 0), r, 0, .095)
    for z in np.arange(1.5, 6.9, .32): tube(trim, [(RIGHT-.10, 1.625, z), (RIGHT-.13, 1.632, z), (RIGHT-.175, 1.655, z)], .010, 8)
    # The bunks.
    for i, z in enumerate(BEDS):
        q = np.random.default_rng(300+i)
        z += q.normal(0, .012); w = .36; x0, x1 = LEFT+.19, LEFT+2.08+q.normal(0, .012)
        for x, tall in ((x0, 1.02), (x1, .62)):
            tube(iron, arc((x, .0, z-w), (x, 0, z+w), tall), .0165, 14)
            tube(iron, [(x, .30, z-w), (x, .30, z), (x, .30, z+w)], .010)
            for k in np.linspace(-w, w, 7)[1:-1]: tube(iron, [(x, .30, z+k), (x, (tall+.3)/2, z+k), (x, tall, z+k)], .0055, 8)
        for side in (-1, 1):
            board(iron, (x0, .345, z+side*(w-.012)), (x1, .345, z+side*(w-.012)), .004, (0, 0, side), q, 0, .038)
            board(iron, (x0, .362, z+side*(w-.030)), (x1, .362, z+side*(w-.030)), .004, up, q, 0, .036)
        long = 1.80
        mx = (x0+x1)/2+q.normal(0, .010)
        cushion(tick, (mx, .435, z), (long, .125, .70), .038, 320+i)
        bx, yaw = x1-.40+q.normal(0, .014), q.normal(0, .035)
        top = .4985+.004
        z += q.normal(0, .010)
        # The round fold looks into the aisle, the edges of the eight layers to the camera.
        m = relief.blanket(65+7*i)
        up_ = np.clip(m.p[:, 1:2]/relief.HIGH, 0, 1)
        slack = np.stack([field(m.p*[1, 5, 1], 400+3*i+k, s) for k, s in enumerate((.21, .17, .24))], -1)
        m = m.like(m.p+slack*[.0042, .0040, .0048]*(.25+.75*up_), m.n)
        laid(wools, m, (bx, top-.004, z), yaw-pi/2)
        laid(white, relief.cup(), (bx+q.normal(0, .012), top-.004+relief.HIGH-.0066, z+.01+q.normal(0, .010)), [-.12, .22, -.30, .35, -.15, .10][i])
    # The lamp in the window: font, burner, chimney, handle. It is out.
    lx, ly, lz = cx-.18, wb+.013, FAR-.085
    lathe(brass, [(0, 0), (.078, 0), (.080, .010), (.076, .018), (.074, .055), (.060, .070), (.026, .080), (.024, .100), (.034, .104), (.036, .118), (.022, .122), (.0, .122)], (lx, ly, lz), scale=1.3)
    lathe(glass, [(.0300, .112), (.0335, .125), (.0475, .165), (.0500, .185), (.0440, .215), (.0325, .255), (.0270, .300), (.0262, .335), (.0272, .338), (.0250, .338), (.0240, .335), (.0250, .300), (.0305, .255), (.0420, .215), (.0480, .185), (.0455, .165), (.0315, .125), (.0285, .112)], (lx, ly, lz), scale=1.3)
    lathe(wick, [(0, .122), (.012, .122), (.010, .136), (0, .136)], (lx, ly, lz), scale=1.3)
    w = np.linspace(-1.2, 1.2, 18)
    tube(brass, np.stack([lx+.098+.045*np.cos(w), ly+.052+.038*np.sin(w), lz-.02+0*w], -1), .005, 8)
    # The bowl of the dog, licked clean and pushed a little under the light.
    bowl = [(.0, .012), (.060, .012), (.074, .018), (.083, .040), (.0865, .056), (.0895, .0585), (.0925, .056), (.0935, .050), (.098, .020), (.103, .004), (.104, .0)]
    lathe(white, bowl, (.36, .004, 3.35)); lathe(rim, [(.0855, .0555), (.0895, .0600), (.0940, .0560), (.0935, .0500)], (.36, .004, 3.35))
    # A drum stove against the right wall, cold.
    sx, sz = RIGHT-.52, 6.1
    lathe(iron, [(0, .74), (.20, .74), (.225, .72), (.225, .60), (.232, .59), (.225, .58), (.225, .30), (.232, .29), (.225, .28), (.225, .14), (.19, .12), (0, .12)], (sx, 0, sz), 72)
    lathe(iron, [(.062, .73), (.062, 1.5), (.066, 1.505), (.066, 1.53), (.062, 1.535), (.062, 2.75)], (sx, 0, sz+.08))
    for k in (.8, 2.9, 5.): tube(iron, [(sx+.17*cos(k), .16, sz+.17*sin(k)), (sx+.19*cos(k), .08, sz+.19*sin(k)), (sx+.22*cos(k), 0, sz+.22*sin(k))], .014, 8)

    old = timber(11, .21, .12, .9)
    white_wall = timber(12, .23, .07, .9)
    parts = {
        "type": "scene", "integrator": {"type": "path", "max_depth": 7},
        "floor": floor.shape("floor", tex(old, .010)), "wall": wall.shape("wall", tex(white_wall, .008)), "roof": roof.shape("roof", tex(timber(13, .13, .09, .6), .008)),
        "trim": trim.shape("trim", tex(timber(14, .27, .08, .5), .006)),
        "iron": iron.shape("iron", gloss(.030, .22)), "tick": tick.shape("tick", tex(ticking(21))), "wool": wools.shape("wool", tex(wool(), .0012)),
        "white": white.shape("white", gloss(.40, .06)), "rim": rim.shape("rim", gloss(.02, .08)),
        "glass": glass.shape("glass", {"type": "mask", "opacity": .42, "nested": gloss(.42, .08)}), "brass": brass.shape("brass", {"type": "twosided", "bsdf": {"type": "roughconductor", "material": "Cu", "alpha": .22}}),
        "wick": wick.shape("wick", gloss(.03, .3)),
        # What is left of the day behind the panes.
        "pane": {"type": "rectangle", "to_world": T().translate([cx, cy, FAR+.05]).rotate([0, 1, 0], 180.).scale([(wr-wl)/2, (wt-wb)/2, 1]), "bsdf": {"type": "diffuse", "reflectance": grey(.01)},
                 "emitter": {"type": "area", "radiance": {"type": "bitmap", "raw": True, "bitmap": mi.Bitmap(np.repeat(outside(61)[::-1, :, None], 3, 2).astype(np.float32))}}},
        "behind": {"type": "rectangle", "to_world": T().translate([0, 1.3, NEAR]).scale([3, 2, 1]), "bsdf": {"type": "diffuse", "reflectance": grey(.3)}},
        "under": {"type": "rectangle", "to_world": T().translate([0, -.03, 3]).rotate([1, 0, 0], -90).scale([4, 6, 1]), "bsdf": {"type": "diffuse", "reflectance": grey(.02)}},
        "flash": {"type": "disk", "to_world": T().look_at(origin=list(FLASH), target=[-.25, .55, 5.2], up=[0, 1, 0]).scale(.055), "emitter": {"type": "area", "radiance": grey(900.)}},
        "sensor": {"type": "perspective", "fov": float(2*np.degrees(np.arctan(.5/FOCUS))), "fov_axis": "x", "principal_point_offset_x": SHIFT[0], "principal_point_offset_y": SHIFT[1],
                   "to_world": T().look_at(origin=list(EYE), target=[EYE[0], EYE[1], 8], up=[.006, 1, 0]),
                   "near_clip": .05, "film": {"type": "hdrfilm", "width": round(INNER[2]*scale), "height": round(INNER[3]*scale), "pixel_format": "rgb", "rfilter": {"type": "gaussian"}},
                   "sampler": {"type": "independent", "sample_count": spp}},
    }
    return mi.load_dict(parts)


WORK = "."


def light(work, spp=160, scale=1.):
    global WORK
    WORK = str(work)
    s = scene(16, scale)
    total, passes = 0, max(1, spp//16)
    for k in range(passes):
        a = np.array(mi.render(s, spp=16, seed=k))[..., 0]
        total = total+a
    return (total/passes)[:, ::-1]      # The tracer counts x the other way.


def develop(a):
    """Film, paper and thirty-two years: from traced light to the print in the hand."""
    r = np.random.default_rng(1965)
    h, w = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Single hot grains of the tracer are not grains of film.
    calm = nd.median_filter(a, 3)
    a = np.where(a > 2.5*calm+1e-4, calm, a)
    # The reflector throws its light forward and leaves the corners to the dark.
    q = np.hypot((x-.44*w)/(.62*w), (y-.56*h)/(.60*h))
    a = a*(.10+.90*np.exp(-1.05*q**3))
    a = a+.030*nd.gaussian_filter(a, 14)+.010*nd.gaussian_filter(a, 60)
    soft = np.clip((q-.55)/.8, 0, 1)
    a = nd.gaussian_filter(a, .5)*(1-soft)+nd.gaussian_filter(a, 1.4)*soft
    # Straight middle, short toe, a shoulder that lets the near things burn.
    e = 1.28*np.log2(a/EXPOSE+1e-5)
    t = 1/(1+np.exp(-.96*(e-.25)))
    t = np.clip((t-.045)/.90, 0, 1)
    grain = nd.gaussian_filter(r.normal(0, 1, (h, w)), .72); grain /= grain.std()
    clump = nd.gaussian_filter(r.normal(0, 1, (h, w)), 1.7); clump /= clump.std()
    t = t+(.021*grain+.009*clump)*(.25+3.*t*(1-t))
    # Dust on the negative prints white, a hair, two scratches of the drying rack.
    from PIL import ImageDraw
    marks = Image.new("L", (w*2, h*2), 0); d = ImageDraw.Draw(marks)
    for _ in range(34):
        u, v, k = r.uniform(0, 2*w), r.uniform(0, 2*h), r.uniform(.6, 1.9)
        d.ellipse((u-k, v-k, u+k, v+k), fill=int(r.uniform(90, 230)))
    s = np.linspace(0, 1, 40)
    d.line([(1490+70*c+16*sin(5*c), 330+44*sin(2.6*c)) for c in s], fill=150, width=2)
    m = nd.gaussian_filter(np.asarray(marks.resize((w, h), Image.BOX), float)/255, .5)
    t = t*(1-m)+.93*m
    t = np.clip(t, 0, 1)
    # Silver on baryta paper: warm white, a black that never quite closes, browned a little.
    from papers import border, noise, rgb, smooth, stroke
    from hand import write
    W, H = SIZE
    white = rgb("ddd5bf")*(1+.045*(noise(W, H, 420, 51)-.5))[..., None]
    page = white.copy()
    dark, light_ = rgb("171412"), rgb("e2dccb")
    cx, cy, cw, ch = INNER
    picture = dark+(light_-dark)*(t**1.06)[..., None]
    # The mask in the enlarger was not quite square.
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    edge = np.minimum.reduce([xx-cx-.003*(yy-cy), cx+cw-1.5-xx, yy-cy-.0012*(xx-cx), cy+ch-1.5-yy])
    cover = np.clip(edge+.5, 0, 1)[..., None]
    full = np.pad(picture, ((cy, H-cy-ch), (cx, W-cx-cw), (0, 0)), "edge")
    page = page*(1-cover)+full*cover
    ink = write((H, W), "Fir Bend, bunkhouse.  11/19/65", (330, 866), 21, "fine", .24, seed=5, loose=.028, fat=1.15, rise=.004)
    page = stroke(page, ink, "20263c", .93)
    # Age: yellow from the rim, a bent corner, fingers, the rust of a clip.
    rim = border(W, H)+10*(noise(W, H, 90, 52)-.5)
    page *= 1-(.05*np.exp(-np.clip(rim, 0, None)/22.)*(.4+1.2*noise(W, H, 200, 58))+.045)[..., None]*np.array([.45, .8, 1.25])
    page *= (1-.30*np.exp(-border(W, H)/1.6))[..., None]
    d = (xx-W)*.62+(yy-0)*-.78+58+5*(noise(W, H, 60, 53)-.5)     # Line across the upper right corner.
    crack = np.exp(-(d/.9)**2)*(.55+.45*noise(W, H, 16, 54))
    page = page*(1+.05*smooth(0, 14, d))[..., None]
    page = page*(1-.55*crack[..., None])+rgb("d9d0ba")*.55*crack[..., None]
    page *= (1-.20*np.exp(-((d+2.4)/1.6)**2))[..., None]
    for a0, b0, long in ((548, -4, 62), (566, -4, 47)):
        run = np.exp(-(np.minimum(np.abs(xx-a0+18*(a0 > 560)*0), 99)/2.2)**2)*smooth(long+5, long-5, yy)
        page *= 1-(.15*run*(.4+noise(W, H, 14, 55)))[..., None]*np.array([.5, .8, 1.])
    thumb = np.exp(-(((xx-1150)/60)**2+((yy-560)/85)**2))*(.5+.5*np.sin(np.hypot(xx-1140, (yy-585)*.8)*1.15+3*noise(W, H, 70, 57)))
    page = page+.035*thumb[..., None]*(1-page)
    silver = smooth(.62, .95, noise(W, H, 260, 56)+.25*np.exp(-rim/60.))*(1-page.mean(2))*.10*cover[..., 0]
    page = page+silver[..., None]*np.array([.75, .85, 1.])
    return np.clip(page, 0, 1)


EXPOSE = .0105

