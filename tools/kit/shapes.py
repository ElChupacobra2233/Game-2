"""Shapes in metres, Y up: folded sheet, turned rod, bent wire, board and paper.

Every shape is a Mesh. Beside its normal each vertex keeps an exposure: 1 on an
open face, 0 on the arris where paint wears through first. Outlines run
counter-clockwise, so the open side of a section is on its right. Everything can
be moved, turned, bent with warp() and joined with +. Nothing in here knows any
room. shop.py puts shapes together to things.
"""
from math import pi, sin, cos, tan, atan2
import numpy as np


class Mesh:
    def __init__(self, p, n, t, e=1., uv=None, tone=None):
        self.p = np.array(p, float).reshape(-1, 3)
        self.n = np.array(n, float).reshape(-1, 3)
        self.t = np.array(t, int).reshape(-1, 3)
        count = len(self.p)
        self.e = np.array(np.broadcast_to(np.asarray(e, float), count))
        self.uv = np.zeros((count, 2)) if uv is None else np.array(uv, float).reshape(-1, 2)
        self.tone = np.ones((count, 3)) if tone is None else np.array(np.broadcast_to(tone, (count, 3)), float)
        if len(self.t):
            a, b, c = (self.p[self.t[:, k]] for k in range(3))
            face = np.cross(b-a, c-a)
            self.t = self.t[np.linalg.norm(face, axis=1) > 1e-11]
            a, b, c = (self.p[self.t[:, k]] for k in range(3))
            back = (np.cross(b-a, c-a)*self.n[self.t].sum(1)).sum(1) < 0
            self.t[back] = self.t[back][:, ::-1]

    def __add__(self, other):
        return join([self, other])

    def like(self, p, n):
        return Mesh(p, n, self.t, self.e, self.uv, self.tone)

    def move(self, x=0., y=0., z=0.):
        return self.like(self.p+[x, y, z], self.n)

    def turn(self, axis, degrees, about=(0., 0., 0.)):
        a = degrees*pi/180
        i, j = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
        m = np.eye(3)
        m[i, i] = m[j, j] = cos(a)
        m[i, j], m[j, i] = -sin(a), sin(a)
        return self.like((self.p-about)@m.T+about, self.n@m.T)

    def warp(self, f):
        """Push the points through f and carry the normals along."""
        h = 1e-4
        c = [(f(self.p+d)-f(self.p-d))/(2*h) for d in np.eye(3)*h]
        n = (self.n[:, :1]*np.cross(c[1], c[2])+self.n[:, 1:2]*np.cross(c[2], c[0])+self.n[:, 2:]*np.cross(c[0], c[1]))
        return self.like(f(self.p), n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9))

    def shade(self, tone):
        tone = tone(self.p) if callable(tone) else np.asarray(tone, float)
        tone = np.asarray(tone, float)
        if tone.ndim == 1 and len(tone) == len(self.p) and len(tone) != 3: tone = tone[:, None]
        return Mesh(self.p, self.n, self.t, self.e, self.uv, self.tone*tone)

    def kept(self, floor):
        """Parts too small to have a face of their own still keep some paint."""
        return Mesh(self.p, self.n, self.t, np.maximum(self.e, floor), self.uv, self.tone)

    def handled(self, ceiling):
        """Plating that hands or sleeves keep bright, however flat it is."""
        return Mesh(self.p, self.n, self.t, np.minimum(self.e, ceiling), self.uv, self.tone)


def join(parts):
    parts = [m for m in parts if len(m.p)]
    start = np.cumsum([0]+[len(m.p) for m in parts])
    return Mesh(np.concatenate([m.p for m in parts]), np.concatenate([m.n for m in parts]),
                np.concatenate([m.t+s for m, s in zip(parts, start)]), np.concatenate([m.e for m in parts]),
                np.concatenate([m.uv for m in parts]), np.concatenate([m.tone for m in parts]))


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float)-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def lumps(seed, size, count=7):
    """Slow wander about zero, near 1 at most. Size is a wavelength in metres."""
    rng = np.random.default_rng(seed)
    wave = rng.normal(0, 1, (count, 3))
    wave = wave/np.linalg.norm(wave, axis=1, keepdims=True)*2*pi/(size*rng.uniform(.7, 1.8, (count, 1)))
    phase = rng.uniform(0, 2*pi, count)
    return lambda p: np.sin(np.asarray(p)@wave.T+phase).sum(-1)/count**.5*.72


def dirt(seed, size, depth, foot=0., low=0.):
    """Tone of paint that has stood here since 1961: slow stains, and a darker foot."""
    slow, fine = lumps(seed, size), lumps(seed+500, size*.31)

    def tone(p):
        f = smooth(-.55, 1.15, slow(p)+.45*fine(p))
        out = 1-depth*f
        if foot: out = out*(1-.42*smooth(foot, low, p[:, 1]+.05*slow(p*1.7)))
        return out
    return tone


def bump(p, at, radius):
    """Round dent of depth 1 at a point."""
    d = np.linalg.norm(np.asarray(p)-np.asarray(at, float), axis=-1)/radius
    return np.exp(-d*d*1.6)


def _ticks(half, r, inner, cut):
    a = half-r
    if not hasattr(cut, "__len__"):
        cut = [] if cut < 2 else list(np.linspace(-a, a, int(cut)+1)[1:-1])
    t = [-a, a]
    if a > inner*1.25: t += [-a+inner, a-inner]
    t += [c for c in cut if abs(c) < a-inner*1.1]
    return np.array(sorted(set(np.round(t, 6))))


def box(x, y, z, r=.0015, seg=1, cut=(0, 0, 0), inner=.007, skip=""):
    """Block with rounded arrises. Cut asks for extra lines to bend it along."""
    half = np.array([x, y, z])/2
    r = min(r, half.min()*.62)
    t = [_ticks(half[k], r, inner, cut[k]) for k in range(3)]
    P, N, T, E = [], [], [], []

    def grid(p, n, e):
        a, b = p.shape[:2]
        start = sum(len(q) for q in P)
        P.append(p.reshape(-1, 3)); N.append(np.broadcast_to(n, p.shape).reshape(-1, 3)); E.append(np.broadcast_to(e, (a, b)).reshape(-1))
        i = np.arange(a*b).reshape(a, b)+start
        q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
        T.append(q[:, [0, 1, 2]]); T.append(q[:, [0, 2, 3]])
    turn = [k*pi/2/seg for k in range(seg+1)]
    for a in range(3):
        u, v = (a+1) % 3, (a+2) % 3
        gu, gv = np.meshgrid(t[u], t[v], indexing="ij")
        rim = np.ones(gu.shape)
        rim[[0, -1], :] = 0; rim[:, [0, -1]] = 0
        for s in (-1, 1):
            if ("xyz"[a] if s > 0 else "XYZ"[a]) not in skip:
                p = np.zeros(gu.shape+(3,)); p[..., a] = s*half[a]; p[..., u] = gu; p[..., v] = gv
                n = np.zeros(3); n[a] = s
                grid(p, n, rim)
            # Rolled edges between faces u and v, running along a.
            for k in (-1, 1):
                ang, line = np.meshgrid(turn, t[a], indexing="ij")
                n = np.zeros(ang.shape+(3,)); n[..., u] = s*np.cos(ang); n[..., v] = k*np.sin(ang)
                p = n*r; p[..., a] = line; p[..., u] += s*(half[u]-r); p[..., v] += k*(half[v]-r)
                grid(p, n, 0.)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                a, b = np.meshgrid(turn, turn, indexing="ij")
                n = np.stack([sx*np.cos(b)*np.cos(a), sy*np.cos(b)*np.sin(a), sz*np.sin(b)], -1)
                grid(n*r+(half-r)*[sx, sy, sz], n, 0.)
    return Mesh(np.concatenate(P), np.concatenate(N), np.concatenate(T), np.concatenate(E))


def section(points, r=.0015, closed=False, seg=1, inner=.007):
    """Ease the corners of an outline. Returns points, normals and exposure.
    A point may carry its own radius as a third value. With 0 it stays one soft line."""
    pts = [tuple(p) for p in points]
    area = sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(pts, pts[1:]+pts[:1]))
    if area < 0: pts.reverse()
    xy = np.array([p[:2] for p in pts], float)
    radius = [p[2] if len(p) > 2 else r for p in pts]
    m = len(xy)
    Q, N, E = [], [], []

    def unit(v):
        return v/max(np.linalg.norm(v), 1e-12)
    for i in range(m):
        ends = not closed and i in (0, m-1)
        d0 = unit(xy[i]-xy[i-1]) if closed or i > 0 else unit(xy[1]-xy[0])
        d1 = unit(xy[(i+1) % m]-xy[i]) if closed or i < m-1 else d0
        n0, n1 = np.array([d0[1], -d0[0]]), np.array([d1[1], -d1[0]])
        bend = atan2(d0[0]*d1[1]-d0[1]*d1[0], d0@d1)
        if ends or abs(bend) < .30 or radius[i] == 0:
            Q.append(xy[i]); N.append(unit(n0+n1)); E.append(1.)
            continue
        l0, l1 = np.linalg.norm(xy[i]-xy[i-1]), np.linalg.norm(xy[(i+1) % m]-xy[i])
        back = min(radius[i]*abs(tan(bend/2)), .46*l0, .46*l1)
        steps = max(1, round(seg*abs(bend)/(pi/2)))
        out = 0. if bend > 0 else 1.
        a, b = xy[i]-d0*back, xy[i]+d1*back
        for k in range(steps+1):
            f = k/steps
            n = unit(n0*sin((1-f)*abs(bend))+n1*sin(f*abs(bend))) if abs(sin(bend)) > 1e-4 else unit(n0*(1-f)+n1*f)
            Q.append((1-f)**2*a+2*f*(1-f)*xy[i]+f*f*b if steps > 1 else (a if k == 0 else b)); N.append(n); E.append(out)
    # Paint wears back only a little way from an arris. Keep that on the mesh.
    q, n, e = [], [], []
    m = len(Q)
    for i in range(m):
        q.append(Q[i]); n.append(N[i]); e.append(E[i])
        if i == m-1 and not closed: break
        j = (i+1) % m
        gap = np.linalg.norm(Q[j]-Q[i])
        if gap > 2.4*inner and N[i]@N[j] > .9:
            way = (Q[j]-Q[i])/gap
            if E[i] == 0: q.append(Q[i]+way*inner); n.append(N[i]); e.append(1.)
            if E[j] == 0: q.append(Q[j]-way*inner); n.append(N[j]); e.append(1.)
    return np.array(q), np.array(n), np.array(e)


def fill(outline):
    """Ear clipping for one counter-clockwise outline."""
    pts = np.asarray(outline, float)
    left = list(range(len(pts)))
    out = []

    def cross(o, a, b):
        return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    guard = 0
    while len(left) > 3 and guard < 20000:
        guard += 1
        best = None
        for k in range(len(left)):
            i, j, l = left[k-1], left[k], left[(k+1) % len(left)]
            size = cross(pts[i], pts[j], pts[l])
            if size <= 1e-13: continue
            if any(cross(pts[i], pts[j], pts[m]) > -1e-13 and cross(pts[j], pts[l], pts[m]) > -1e-13 and cross(pts[l], pts[i], pts[m]) > -1e-13
                   for m in left if m not in (i, j, l)): continue
            span = np.linalg.norm(pts[i]-pts[l])
            if best is None or span < best[0]: best = (span, k, (i, j, l))
        if best is None:
            left.pop(0); continue
        out.append(best[2]); left.pop(best[1])
    if len(left) == 3: out.append(tuple(left))
    return out


def strip(rows, normals, e, closed=False):
    """Skin across rows of points, given as arrays (rows, points, 3)."""
    a, b = rows.shape[:2]
    i = np.arange(a*b).reshape(a, b)
    if closed: i = np.concatenate([i, i[:, :1]], 1)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    return Mesh(rows, normals, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), np.broadcast_to(e, (a, b)).reshape(-1))


def run(points, x0, x1, r=.0015, seg=1, closed=False, ticks=(), caps="both", inner=.007):
    """Moulding along X. The outline is given as (distance from the wall, height)."""
    q, n, e = section(points, r, closed, seg, inner)
    xs = np.array(sorted({x0, x1, *[t for t in ticks if x0 < t < x1]}))
    if closed: q, n, e = (np.concatenate([v, v[:1]]) for v in (q, n, e))
    rows = np.stack([np.stack([np.full(len(q), x), q[:, 1], q[:, 0]], 1) for x in xs])
    normals = np.broadcast_to(np.stack([np.zeros(len(q)), n[:, 1], n[:, 0]], 1), rows.shape)
    mesh = strip(rows, normals, e)
    for x, side in ((x0, -1), (x1, 1)):
        if caps not in ("both", "left" if side < 0 else "right"): continue
        ring = q[:-1] if closed else q
        mesh += Mesh(np.stack([np.full(len(ring), x), ring[:, 1], ring[:, 0]], 1), np.tile([side, 0, 0], (len(ring), 1)), fill(ring), .4)
    return mesh


def mitred(points, corners, closed=True, r=.0008, seg=1, inner=.006, joint=0., cuts=1):
    """Frame of one section round corners in the XY plane, counter-clockwise.
    The section is (distance outwards from the line, height towards the viewer)."""
    q, n, e = section(points, r, False, seg, inner)
    c = np.array(corners, float)
    m = len(c)
    parts = []

    def out(i):
        d = c[(i+1) % m]-c[i]
        d = d/np.linalg.norm(d)
        return np.array([d[1], -d[0]]), d
    for i in range(m if closed else m-1):
        here, way = out(i)
        ends = []
        for k, end in ((i, 0), ((i+1) % m, 1)):
            other = out((i-1) % m)[0] if end == 0 else out((i+1) % m)[0]
            if not closed and ((end == 0 and i == 0) or (end == 1 and i == m-2)): other = here
            bis = (here+other)/(1+here@other)
            at = c[k]+q[:, :1]*bis+way*joint*(1 if end == 0 else -1)
            ends.append(np.column_stack([at, q[:, 1]]))
        # Extra rows along the run let dirt and dents change on the way.
        rows = np.array([ends[0]*(1-t)+ends[1]*t for t in np.linspace(0, 1, cuts+1)])
        normal = np.column_stack([n[:, :1]*here, n[:, 1]])
        parts.append(strip(rows, np.broadcast_to(normal, rows.shape), e))
    return join(parts)


def lathe(points, n=20, r=.0008, seg=1, axis="y", inner=.006, keep=0.):
    """Turned piece. The outline is given as (radius, height)."""
    q, m, e = section(points, r, False, seg, inner)
    a = np.arange(n+1)*2*pi/n
    rows = np.stack([np.stack([q[:, 0]*sin(b), q[:, 1], q[:, 0]*cos(b)], 1) for b in a])
    normals = np.stack([np.stack([m[:, 0]*sin(b), m[:, 1], m[:, 0]*cos(b)], 1) for b in a])
    mesh = strip(rows, normals, np.maximum(e, keep))
    return {"y": lambda: mesh, "z": lambda: mesh.turn("x", 90), "x": lambda: mesh.turn("z", -90)}[axis]()


def tube(path, a, b=None, n=8, closed=False, up=None, power=1., e=.55, caps=False):
    """Bent rod or strap. a and b are half widths across and along `up`."""
    p = np.array(path, float)
    m = len(p)
    b = a if b is None else b
    a, b = np.broadcast_to(a, m), np.broadcast_to(b, m)
    ahead, behind = np.roll(p, -1, 0), np.roll(p, 1, 0)
    if not closed: ahead[-1], behind[0] = p[-1], p[0]
    t = ahead-behind
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    if up is None:
        x = np.cross(t[0], [1., 0, 0] if abs(t[0, 0]) < .7 else [0, 1., 0])
        frames = []
        for k in range(m):
            x = x-t[k]*(x@t[k]); x /= np.linalg.norm(x)
            frames.append(x)
        x = np.array(frames)
    else:
        x = np.cross(np.broadcast_to(np.asarray(up, float), t.shape), t)
        x /= np.linalg.norm(x, axis=1, keepdims=True)
    y = np.cross(t, x)
    ang = np.arange(n+1)*2*pi/n
    c, s = np.cos(ang), np.sin(ang)
    pc, ps = np.sign(c)*np.abs(c)**power, np.sign(s)*np.abs(s)**power
    rows = p[:, None]+a[:, None, None]*pc[None, :, None]*x[:, None]+b[:, None, None]*ps[None, :, None]*y[:, None]
    q = 2-power
    normals = (np.sign(c)*np.abs(c)**q)[None, :, None]/a[:, None, None]*x[:, None]+(np.sign(s)*np.abs(s)**q)[None, :, None]/b[:, None, None]*y[:, None]
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    if closed: rows, normals = (np.concatenate([v, v[:1]]) for v in (rows, normals))
    mesh = strip(rows, normals, e)
    if caps and not closed:
        for k, side in ((0, -1), (m-1, 1)):
            ring = rows[k, :-1]
            mesh += Mesh(ring, np.tile(t[k]*side, (n, 1)), [(0, j, j+1) for j in range(1, n-1)], e)
    return mesh


def curve(points, count=12):
    """Smooth line through a few points."""
    p = np.array(points, float)
    p = np.concatenate([2*p[:1]-p[1:2], p, 2*p[-1:]-p[-2:-1]])
    out = []
    for i in range(1, len(p)-2):
        for t in np.linspace(0, 1, count, endpoint=False):
            out.append(.5*(2*p[i]+(p[i+1]-p[i-1])*t+(2*p[i-1]-5*p[i]+4*p[i+1]-p[i+2])*t*t+(3*p[i]-p[i-1]-3*p[i+1]+p[i+2])*t**3))
    return np.array(out+[p[-2]])


def plate(outline, thick, r=.001, inner=.005, base=0.):
    """Flat piece cut to an outline in the XY plane, face towards +Z, arrises eased."""
    pts = np.array(outline, float)
    if sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(pts, np.roll(pts, -1, 0))) < 0: pts = pts[::-1]
    m = len(pts)
    d = np.roll(pts, -1, 0)-pts
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    out = np.stack([d[:, 1], -d[:, 0]], 1)
    before = np.roll(out, 1, 0)
    bis = (out+before)/(1+(out*before).sum(1, keepdims=True))
    flat = pts-bis*r
    deep = pts-bis*(r+inner)
    P, N, T, E = [], [], [], []

    def add(p, n, t, e):
        s = sum(len(v) for v in P)
        P.append(np.array(p, float)); N.append(np.array(n, float)); E.append(np.broadcast_to(np.asarray(e, float), len(p))); T.extend([(a+s, b+s, c+s) for a, b, c in t])
    span = np.ptp(pts, axis=0).min()
    if span > 3*(r+inner):
        ring = [(k, (k+1) % m, (k+1) % m+m) for k in range(m)]+[(k, (k+1) % m+m, k+m) for k in range(m)]
        add(np.concatenate([np.column_stack([flat, np.full(m, thick)]), np.column_stack([deep, np.full(m, thick)])]),
            np.tile([0, 0, 1.], (2*m, 1)), ring+[(a+m, b+m, c+m) for a, b, c in fill(deep)], np.repeat([0., 1.], m))
    else:
        add(np.column_stack([flat, np.full(m, thick)]), np.tile([0, 0, 1.], (m, 1)), fill(flat), 0.)
    for k in range(m):
        j = (k+1) % m
        nk = out[k] if out[k]@before[k] < .8 else (out[k]+before[k])/np.linalg.norm(out[k]+before[k])
        nj = out[k] if out[j]@out[k] < .8 else (out[k]+out[j])/np.linalg.norm(out[k]+out[j])
        zero = np.array([0, 0, 1.])
        side = lambda v: np.array([v[0], v[1], 0.])
        add([[*pts[k], base], [*pts[j], base], [*pts[j], thick-r], [*pts[k], thick-r], [*flat[k], thick], [*flat[j], thick]],
            [side(nk), side(nj), side(nj), side(nk), zero, zero], [(0, 1, 2), (0, 2, 3), (3, 2, 5), (3, 5, 4)], [.7, .7, 0, 0, 0, 0])
    return Mesh(np.concatenate(P), np.concatenate(N), T, np.concatenate(E))


def rounded(w, h, r, n=4, cx=0., cy=0.):
    """Outline of a rectangle with round corners."""
    out = []
    for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(n+1):
            a = (k+i/n)*pi/2
            out.append((cx+sx*(w/2-r)+r*cos(a), cy+sy*(h/2-r)+r*sin(a)))
    return out


def sheet(f, nu, nv, cell=None, thick=.0005, back=True, rim=1., part=(0., 0., 1., 1.)):
    """Paper or board: f takes arrays u to the right and v upwards, both 0 to 1.
    nu and nv count the steps, or list the lines when they are uneven.
    Cell is (left, top, width, height) of its print as shares of the atlas."""
    line = lambda k: np.asarray(k, float) if hasattr(k, "__len__") else np.linspace(0, 1, k+1)
    u, v = np.meshgrid(line(nu), line(nv), indexing="ij")
    at = lambda a, b: np.stack(np.broadcast_arrays(*f(a, b)), -1).astype(float)
    p, h = at(u, v), 1e-3
    n = np.cross(at(u+h, v)-at(u-h, v), at(u, v+h)-at(u, v-h))
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
    e = np.ones(u.shape)
    e[[0, -1], :] = rim; e[:, [0, -1]] = rim
    uv = np.zeros(u.shape+(2,))
    if cell is not None:
        a0, b0, aw, bh = part
        uv = np.stack([cell[0]+cell[2]*(a0+aw*u), cell[1]+cell[3]*(1-(b0+bh*v))], -1)
    i = np.arange(u.size).reshape(u.shape)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    front = Mesh(p, n, t, e.reshape(-1), uv)
    if not back: return front
    return front+Mesh(p-n*thick, -n, t, e.reshape(-1), uv)


# --- Added for the kit ---------------------------------------------------------

def outwards(mesh, way=None):
    """The same shape with its faces outwards, or, for an open sheet, towards way."""
    a, b, c = (mesh.p[mesh.t[:, k]] for k in range(3))
    right = (mesh.n@np.asarray(way, float)).sum() > 0 if way is not None else (a*np.cross(b, c)).sum() > 0
    return mesh if right else Mesh(mesh.p, -mesh.n, mesh.t, mesh.e, mesh.uv, mesh.tone)


def quad(corner, a, b, normal=None, cuts=(1, 1)):
    """A flat face from one corner along a and b. Without a normal it looks along a x b."""
    u, v = np.meshgrid(np.linspace(0, 1, cuts[0]+1), np.linspace(0, 1, cuts[1]+1), indexing="ij")
    a, b = np.asarray(a, float), np.asarray(b, float)
    if normal is None:
        normal = np.cross(a, b)
        normal = normal/np.linalg.norm(normal)
    rows = np.asarray(corner, float)+u[..., None]*a+v[..., None]*b
    mesh = strip(rows, np.broadcast_to(np.asarray(normal, float), rows.shape), 1.)
    mesh.uv = np.stack([u*np.linalg.norm(a), v*np.linalg.norm(b)], -1).reshape(-1, 2)
    return mesh


def panel(outline, holes=(), z=0.):
    """A flat face with holes in it, in the XY plane, looking along +Z. The outline
    and the holes are lists of points; walls with doors and windows are made of this."""
    def area(p): return sum(a[0]*b[1]-b[0]*a[1] for a, b in zip(p, list(p[1:])+[p[0]]))
    ring = [tuple(map(float, p[:2])) for p in outline]
    if area(ring) < 0: ring.reverse()
    todo = []
    for hole in holes:
        h = [tuple(map(float, p[:2])) for p in hole]
        if area(h) > 0: h.reverse()
        todo.append(h)
    # Cut from each hole to the ring along the shortest free line.
    for h in sorted(todo, key=lambda h: -max(p[0] for p in h)):
        best = None
        for i, a in enumerate(ring):
            for j, b in enumerate(h):
                d = (a[0]-b[0])**2+(a[1]-b[1])**2
                if best is None or d < best[0]: best = (d, i, j)
        _, i, j = best
        ring = ring[:i+1]+h[j:]+h[:j+1]+ring[i:]
    p = np.column_stack([np.array(ring), np.full(len(ring), z)])
    mesh = Mesh(p, np.tile([0., 0, 1.], (len(p), 1)), fill(ring), 1.)
    mesh.uv = p[:, :2].copy()
    return mesh


def wall(size, openings=(), cell=.6):
    """A wall of size (width, height) from the origin along +X, looking along +Z, cut
    into upright and level strips at the openings, given as (left, foot, width, height)."""
    w, h = size
    xs = sorted({0., w, *[v for x, y, a, b in openings for v in (x, x+a) if 0 < v < w]})
    ys = sorted({0., h, *[v for x, y, a, b in openings for v in (y, y+b) if 0 < v < h]})
    parts = []
    for x0, x1 in zip(xs[:-1], xs[1:]):
        for y0, y1 in zip(ys[:-1], ys[1:]):
            mx, my = (x0+x1)/2, (y0+y1)/2
            if any(x < mx < x+a and y < my < y+b for x, y, a, b in openings): continue
            parts.append(quad((x0, y0, 0), (x1-x0, 0, 0), (0, y1-y0, 0), (0, 0, 1)))
            parts[-1].uv += [x0, y0]
    return join(parts)


def along(mesh, axis):
    """Turn a piece that was made along X to lie along another axis."""
    return {"x": mesh, "z": mesh.turn("y", 90), "y": mesh.turn("z", 90)}[axis]


def point(mesh, way):
    """Turn a piece that stands along Y to stand along another direction."""
    y = np.asarray(way, float)/np.linalg.norm(way)
    x = np.cross(y, [0, 0, 1.] if abs(y[2]) < .9 else [1., 0, 0]); x /= np.linalg.norm(x)
    m = np.stack([x, y, np.cross(x, y)], 1)
    return mesh.like(mesh.p@m.T, mesh.n@m.T)


def grid(p, uv=None, e=1., closed=(False, False)):
    """Skin over an array of points (rows, columns, 3) with normals from the points."""
    p = np.asarray(p, float)
    def step(axis, wrap):
        if wrap: return np.roll(p, -1, axis)-np.roll(p, 1, axis)
        return np.gradient(p, axis=axis)
    n = np.cross(step(0, closed[0]), step(1, closed[1]))
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
    a, b = p.shape[:2]
    i = np.arange(a*b).reshape(a, b)
    if closed[0]: i = np.concatenate([i, i[:1]], 0)
    if closed[1]: i = np.concatenate([i, i[:, :1]], 1)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    return Mesh(p, n, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), np.broadcast_to(e, (a, b)).reshape(-1), uv if uv is None else np.asarray(uv, float).reshape(-1, 2))


def soft_normals(mesh, weld=1e-5, crease=60.):
    """Normals from the faces, smoothed over edges that bend by less than so many degrees."""
    _, first, back = np.unique(np.round(mesh.p/weld).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    a, b, c = (mesh.p[mesh.t[:, k]] for k in range(3))
    face = np.cross(b-a, c-a)
    size = np.linalg.norm(face, axis=1, keepdims=True)
    unit = face/np.maximum(size, 1e-15)
    who = back[mesh.t]
    order = np.argsort(who.reshape(-1), kind="stable")
    corner = np.repeat(np.arange(len(mesh.t)), 3)
    total = np.zeros((len(mesh.t), 3, 3))
    keys = who.reshape(-1)[order]
    start = np.flatnonzero(np.r_[True, keys[1:] != keys[:-1]])
    limit = np.cos(crease*pi/180)
    for s, e in zip(start, np.r_[start[1:], len(keys)]):
        at = order[s:e]
        f = corner[at]
        near = unit[f]@unit[f].T > limit
        total.reshape(-1, 3)[at] = near@face[f]
    total /= np.maximum(np.linalg.norm(total, axis=2, keepdims=True), 1e-15)
    old = mesh.t.reshape(-1)
    key = np.concatenate([old[:, None], np.round(total.reshape(-1, 3)*500).astype(int)], 1)
    _, pick, new = np.unique(key, axis=0, return_index=True, return_inverse=True)
    new = new.reshape(-1)
    return Mesh(mesh.p[old[pick]], total.reshape(-1, 3)[pick], new.reshape(-1, 3), mesh.e[old[pick]], mesh.uv[old[pick]], mesh.tone[old[pick]])


def finer(mesh, longest):
    """Split every edge that is longer than so many metres, and leave no gaps."""
    for _ in range(12):
        t, p = mesh.t, mesh.p
        ends = np.stack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]], 1)
        long = np.linalg.norm(p[ends[..., 0]]-p[ends[..., 1]], axis=2) > longest
        if not long.any(): break
        # Only the longest edges of a triangle first, so that the pieces stay well shaped.
        edges = np.sort(ends[long], axis=1)
        unique, back = np.unique(edges, axis=0, return_inverse=True)
        mid = np.full(long.shape, -1)
        mid[long] = len(p)+back.reshape(-1)
        half = lambda v: (v[unique[:, 0]]+v[unique[:, 1]])/2
        n = half(mesh.n); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        out = []
        count = long.sum(1)
        out.append(t[count == 0])
        for k in range(3):
            i, j, l = k, (k+1) % 3, (k+2) % 3
            one = (count == 1) & long[:, k]
            m = mid[one, k]
            out += [np.stack([t[one, i], m, t[one, l]], 1), np.stack([m, t[one, j], t[one, l]], 1)]
            two = (count == 2) & ~long[:, k]          # The edge from i to j stays whole.
            a, b = mid[two, j], mid[two, l]
            out += [np.stack([t[two, l], b, a], 1), np.stack([b, t[two, i], t[two, j]], 1), np.stack([b, t[two, j], a], 1)]
        all_ = count == 3
        a, b, c = mid[all_].T
        out += [np.stack([t[all_, 0], a, c], 1), np.stack([a, t[all_, 1], b], 1), np.stack([c, b, t[all_, 2]], 1), np.stack([a, b, c], 1)]
        mesh = Mesh(np.concatenate([p, half(p)]), np.concatenate([mesh.n, n]), np.concatenate(out), np.concatenate([mesh.e, half(mesh.e)]),
                    np.concatenate([mesh.uv, half(mesh.uv)]), np.concatenate([mesh.tone, half(mesh.tone)]))
    return mesh
