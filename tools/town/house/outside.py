"""The outside of Alice Dunn's house: siding, porches, roofs, windows, and the
three sheets of the ground it stands on.

    python tools/town/house/outside.py       # numpy, Pillow. Some seconds

Writes game/town/house/outside.glb (nodes part__stock, COLOR_0 tone x 200, share
of the sky in alpha) and yard_stuff, yard_lie, yard_light, blind .png.
"""
from math import atan2, cos, degrees, hypot, pi, sin

import numpy as np
from PIL import Image, ImageFilter

import things
from things import FLOOR, ROOT, Mesh, block, box, dirt, lathe, lumps, smooth, tube

things.fixtures.clear()
things.OUT = ROOT/"game/town/house/outside.glb"
HERE = ROOT/"game/town/house"
W, E_, N, S, EAVE = -3.06, 1.94, -5.76, .14, 5.40
WING, WING_W = -7.945, -1.94                # north face and west side of the kitchen
rng = np.random.default_rng(1926)


def add(name, stock, *meshes, sky=1.):
    for m in meshes:
        m = Mesh(m.p, m.n, m.t, np.full(len(m.p), float(sky)) if np.isscalar(sky) else sky(m.p), m.uv, m.tone)
        things.add(name, stock, m)


def crate(a, b):
    """A slat with sharp arrises, 12 triangles. For what comes by the dozen."""
    c, h = np.add(a, b)/2, np.subtract(b, a)/2
    P, N, T = [], [], []
    for k in range(3):
        for s in (-1, 1):
            u, v = (k+1) % 3, (k+2) % 3
            p = np.zeros((4, 3)); p[:, k] = s*h[k]; p[:, u] = np.array([-1, 1, 1, -1])*h[u]; p[:, v] = np.array([-1, -1, 1, 1])*h[v]
            n = np.zeros(3); n[k] = s
            t = np.array([[0, 1, 2], [0, 2, 3]])+4*len(P)
            P.append(p+c); N.append(np.tile(n, (4, 1))); T.append(t if (s > 0) == FRONT else t[:, ::-1])
    return Mesh(np.concatenate(P), np.concatenate(N), np.concatenate(T), np.ones(24))


def _front():
    q = box(1, 1, 1); a, b, d = q.p[q.t[0]]
    return bool(np.dot(np.cross(b-a, d-a), q.n[q.t[0][0]]) > 0)


FRONT = _front()


def quads(corners, normals, tone, name="siding", stock="siding", sky=1.):
    """Loose flat faces: (n, 4, 3) corners counter-clockwise."""
    p = np.asarray(corners, float).reshape(-1, 3)
    n = np.repeat(np.asarray(normals, float), 4, 0)
    i = np.arange(len(p)).reshape(-1, 4)
    t = np.concatenate([i[:, [0, 1, 2]], i[:, [0, 2, 3]]])
    a, b, c = p[t[:, 0]], p[t[:, 1]], p[t[:, 2]]
    wrong = (np.cross(b-a, c-a)*n[t[:, 0]]).sum(1) > 0      # clockwise is the front, as in the shapes
    sample = box(1, 1, 1)
    q = sample.t[0]
    front = np.dot(np.cross(sample.p[q[1]]-sample.p[q[0]], sample.p[q[2]]-sample.p[q[0]]), sample.n[q[0]]) > 0
    flip = wrong != front
    t[flip] = t[flip][:, [0, 2, 1]]
    m = Mesh(p, n, t, np.ones(len(p)))
    add(name, stock, m.shade(np.repeat(np.asarray(tone, float), 4)), sky=sky)


def clad(origin, along, out, spans, foot, seed):
    """Clapboards 10.5 cm to the weather. spans(y) gives the stretches of wall there."""
    along, out, origin = (np.array(k, float) for k in (along, out, origin))
    r = np.random.default_rng(seed)
    faces, normals, tones = [], [], []
    y = foot
    step, lap = .105, .016
    while y < 9:
        got = spans(y+step/2)
        if got is None: break
        for a, b in got:
            cuts = [a]
            while cuts[-1] < b-.4: cuts.append(min(b, cuts[-1]+r.uniform(1.6, 3.8)))
            if len(cuts) == 1 or cuts[-1] < b: cuts.append(b)
            for u, v in zip(cuts, cuts[1:]):
                lo, hi = (origin+along*u, origin+along*v)
                up = np.array([0, 1., 0])
                sag = r.normal(0, .0012)
                p = [lo+up*(y+sag)+out*lap, hi+up*(y+sag)+out*lap, hi+up*(y+step+.004)+out*.003, lo+up*(y+step+.004)+out*.003]
                m = out+up*.12; m = m/np.linalg.norm(m)
                tone = r.normal(.97, .05)*(1 if r.random() > .05 else .80)*(1-.35*np.exp(-(y-foot)/.35))
                # Under the next board it is dark and dirty. From above that is all one sees of the lap.
                low, high = p[0]+(p[3]-p[0])*.89, p[1]+(p[2]-p[1])*.89
                faces += [[p[0], p[1], high, low], [low, high, p[2], p[3]]]; normals += [m, m]; tones += [tone, tone*.42]
                faces.append([lo+up*(y+sag), hi+up*(y+sag), hi+up*(y+sag)+out*lap, lo+up*(y+sag)+out*lap])
                normals.append([0, -1, 0]); tones.append(tone*.35)
        y += step
    return faces, normals, tones


def cut(a, b, holes):
    """The stretch a..b without the openings (u0, u1, y0, y1) that lie at this height."""
    def f(y):
        out = [(a, b)]
        for u0, u1, y0, y1 in holes:
            if y0+.03 < y < y1-.03:          # a board may end behind the casing, never short of it
                out = [q for s, e in out for q in ((s, min(e, u0)), (max(s, u1), e)) if q[1]-q[0] > .02]
        return out
    return f


RISE = .62                                                       # of the main roof, per metre
MID = (N+S)/2
RIDGE = EAVE+RISE*(S-N)/2


def shed(z): return 3.30+(2.72-3.30)*(z-N)/(WING-N)                # kitchen roof over z


def walls():
    skins = []
    front = [(-2.96, -1.86, 0, 2.52), (-1.36, -.34, .88, 2.47), (.34, 1.36, .88, 2.47), (-.16, .86, 3.63, 4.87)]
    skins.append(clad((0, 0, S), (1, 0, 0), (0, 0, 1), lambda y: cut(W, E_, front)(y) if y < EAVE else None, FLOOR+.02, 1))

    def gable(holes, low=None):
        def f(y):
            if y > RIDGE-.05: return None
            half = (S-N)/2 if y < EAVE else (RIDGE-y)/RISE
            got = cut(MID-half, MID+half, holes)(y)
            if low and y < shed(N): got += low(y)
            return got
        return f

    def kitchen(y):
        reach = WING if y < 2.72 else N-(3.30-y)/(3.30-2.72)*(N-WING)
        return [(reach, N)] if N-reach > .05 else []
    skins.append(clad((E_, 0, 0), (0, 0, 1), (1, 0, 0), gable([], lambda y: [(WING, -7.34), (-6.38, N)] if 1.60 < y < 2.60 else kitchen(y)), FLOOR+.02, 2))
    skins.append(clad((W, 0, 0), (0, 0, 1), (-1, 0, 0), gable([(-3.42, -2.78, 3.3, 4.3)]), FLOOR+.02, 3))
    skins.append(clad((WING_W, 0, 0), (0, 0, 1), (-1, 0, 0), lambda y: kitchen(y) if y < 3.25 else None, FLOOR+.02, 4))
    skins.append(clad((0, 0, WING), (1, 0, 0), (0, 0, -1), lambda y: cut(WING_W, E_, [(.40, 1.44, 0, 2.50)])(y) if y < 2.72 else None, FLOOR+.02, 5))
    skins.append(clad((0, 0, N), (1, 0, 0), (0, 0, -1), lambda y: ([(W, WING_W)] if y < 3.30 else [(W, E_)]) if y < EAVE else None, FLOOR+.02, 6))
    for k, (faces, normals, tones) in enumerate(skins):
        # The south wall goes with the front porch: nobody sees it from behind the house.
        quads(faces, normals, tones, "siding" if k else "porch", sky=lambda p: np.where((p[:, 1] < 2.8) & (((p[:, 2] > 0) & (p[:, 2] < 2)) | ((p[:, 2] < WING+.05) & (p[:, 0] > -.5))), .35, .8))
    # Corner boards, the foundation, and the water table over it.
    for x, z, top in ((W, S, EAVE), (E_, S, EAVE), (W, N, EAVE), (E_, WING, 2.74), (WING_W, WING, 2.74)):
        sx, sz = (-1 if x < -.5 else 1), (1 if z == S else -1)
        add("trim", "trim", block((min(x+sx*.022, x-sx*.09), FLOOR, z+sz*.0), (max(x+sx*.022, x-sx*.09), top, z+sz*.024)).shade(dirt(int(abs(x*z)*9), .5, .14, FLOOR+.5, FLOOR)), sky=.8)
        add("trim", "trim", block((x, FLOOR, min(z+sz*.024, z-sz*.09)), (x+sx*.024, top, max(z+sz*.024, z-sz*.09))).shade(.95), sky=.8)
    for a, b in (((W+.02, -.1, N+.02), (E_-.02, FLOOR-.02, S-.02)), ((WING_W+.02, -.1, WING+.02), (E_-.02, FLOOR-.02, N+.1))):
        add("trim", "stone", box(*np.subtract(b, a), .01, 1, cut=(4, 0, 4)).move(*(np.add(a, b)/2)).shade(dirt(9, .3, .3)), sky=.6)


def window(name, at, w, h, face, lit=False, plain=False):
    """Two over two, painted often, a sill that throws the water off. at: middle of its foot."""
    k = {"s": 0, "e": 90, "n": 180, "w": 270}[face]
    put = lambda m: m.turn("y", k).move(*at)
    c = .098
    tone = dirt(len(name)*3, .3, .12)
    for a, b in (((-w/2-c, -.02, 0), (-w/2, h+.02, .030)), ((w/2, -.02, 0), (w/2+c, h+.02, .030)), ((-w/2-c-.012, h, 0), (w/2+c+.012, h+.115, .034)),
                 ((-w/2-c-.02, h+.115, 0), (w/2+c+.02, h+.135, .060)), ((-w/2-c-.03, -.052, -.03), (w/2+c+.03, -.012, .062))):
        add(name, "trim", put(crate(a, b).shade(tone)), sky=.8)
    s = .042
    for y0, y1, z in ((0, h/2+.015, -.050), (h/2-.015, h, -.022)):
        for a, b in (((-w/2, y0, z), (-w/2+s, y1, z+.025)), ((w/2-s, y0, z), (w/2, y1, z+.025)), ((-w/2, y0, z), (w/2, y0+s, z+.025)), ((-w/2, y1-s, z), (w/2, y1, z+.025)),
                     ((-.010, y0, z+.004), (.010, y1, z+.022))):
            add(name, "trim", put(crate(a, b).shade(.92)), sky=.7)
        pane = Mesh(np.array([(-w/2+s, y0+s, z+.010), (w/2-s, y0+s, z+.010), (w/2-s, y1-s, z+.010), (-w/2+s, y1-s, z+.010)]), np.tile([0, 0, 1.], (4, 1)),
                    box(1, 1, 1).t[:0], np.ones(4), np.array([(0, 1-y0/h), (1, 1-y0/h), (1, 1-y1/h), (0, 1-y1/h)]))
        front = np.array([[0, 1, 2], [0, 2, 3]])
        q = box(1, 1, 1); a, b, d = q.p[q.t[0]]
        if np.dot(np.cross(b-a, d-a), q.n[q.t[0][0]]) < 0: front = front[:, ::-1]
        pane = Mesh(pane.p, pane.n, front, pane.e, pane.uv)
        add(name, "blind" if lit else "pane", put(pane))
    for a, b in (((-w/2-.004, -.02, -.10), (-w/2+.002, h, 0)), ((w/2-.002, -.02, -.10), (w/2+.004, h, 0)), ((-w/2, h-.002, -.10), (w/2, h+.004, 0))):
        add(name, "trim", put(crate(a, b).shade(.7)), sky=.3)


def shingles(name, a, b, c, d, seed):
    """Rows over a sloping face. a, b: its lower edge, d, c: its upper one, left to right."""
    a, b, c, d = (np.array(k, float) for k in (a, b, c, d))
    r = np.random.default_rng(seed)
    n = np.cross(b-a, d-a); n /= np.linalg.norm(n)
    if n[1] < 0: n = -n
    slope = np.linalg.norm(d-a)
    rows = int(slope/.135)
    faces, normals, tones = [], [], []
    for i in range(rows):
        l0, r0 = a+(d-a)*i/rows, b+(c-b)*i/rows
        l1, r1 = a+(d-a)*(i+1.15)/rows, b+(c-b)*(i+1.15)/rows
        if i == rows-1: l1, r1 = d, c
        u = [0.]
        while u[-1] < 1: u.append(min(1., u[-1]+r.uniform(.5, 1.3)/np.linalg.norm(b-a)))
        for s, e in zip(u, u[1:]):
            lift = n*(.009+r.uniform(0, .004))
            p, q = l0+(r0-l0)*s, l0+(r0-l0)*e
            P, Q = l1+(r1-l1)*s, l1+(r1-l1)*e
            faces.append([p+lift, q+lift, Q, P]); normals.append(n); tones.append(r.normal(.95, .10))
            down = (a-d)/slope
            faces.append([p-n*.01, q-n*.01, q+lift, p+lift]); normals.append(down); tones.append(.4)
    quads(faces, normals, np.clip(tones, .2, 1.25), name, "roof")


def roofs():
    o, side = .36, .26
    x0, x1 = W-side, E_+side
    drop = RISE*o
    shingles("roof", (x0, EAVE-drop+.10, S+o), (x1, EAVE-drop+.10, S+o), (x1, RIDGE+.10, MID), (x0, RIDGE+.10, MID), 1)
    shingles("roof", (x1, EAVE-drop+.10, N-o), (x0, EAVE-drop+.10, N-o), (x0, RIDGE+.10, MID), (x1, RIDGE+.10, MID), 2)
    add("roof", "roof", block((x0, RIDGE+.09, MID-.07), (x1, RIDGE+.125, MID+.07), .01), sky=1)
    # Soffits, fascias, barge boards.
    for z, s in ((S, 1), (N, -1)):
        lo, hi = sorted((z+s*o, z+s*(o-.022)))
        add("roof", "trim", block((x0, EAVE-drop-.07, lo), (x1, EAVE-drop+.10, hi), .003).shade(dirt(5, .6, .2)), sky=.9)
        lo, hi = sorted((z, z+s*(o-.02)))
        add("roof", "trim", block((x0, EAVE-drop-.045, lo), (x1, EAVE-drop-.03, hi)).shade(.75), sky=.3)
    slope = hypot(1, RISE)
    for x in (x0, x1-.024):
        for s in (1, -1):
            run = (S-N)/2+o
            m = block((0, -.09, -run*slope/2), (.024, .085, run*slope/2), .003).turn("x", s*degrees(atan2(RISE, 1)))
            add("roof", "trim", m.move(x, (EAVE-drop+RIDGE)/2+.03, MID+s*run/2).shade(dirt(6+s, .6, .2)), sky=.9)
    # Kitchen, and on over the back porch, which leans the way it was built.
    far = -9.86
    y = shed(far)+.06
    shingles("roof", (E_+.2, y+.05, far), (WING_W-.2, y+.05, far), (WING_W-.2, 3.42, N), (E_+.2, 3.42, N), 3)
    add("roof", "trim", block((WING_W-.2, y-.10, far), (E_+.2, y+.05, far+.022), .003).shade(dirt(12, .5, .2)), sky=.9)
    for x in (WING_W-.2, E_+.178):
        m = block((0, -.085, -(N-far)/2*1.031), (.022, .075, (N-far)/2*1.031), .003).turn("x", -degrees(atan2(3.42-y-.05, N-far)))
        add("roof", "trim", m.move(x, (3.42+y+.05)/2-.02, (N+far)/2).shade(.9), sky=.9)
    add("roof", "boards", block((WING_W-.18, 2.58, far+.03), (E_+.18, 2.60, WING-.02)).shade(.7), sky=.2)
    # Front porch.
    shingles("roof", (W-.2, 2.78, 2.20), (E_+.2, 2.78, 2.20), (E_+.2, 3.42, S), (W-.2, 3.42, S), 4)
    add("roof", "trim", block((W-.2, 2.62, 2.178), (E_+.2, 2.79, 2.20), .003).shade(dirt(13, .5, .2)), sky=.9)
    for x in (W-.2, E_+.178):
        m = block((0, -.085, -(2.2-S)/2*1.047), (.022, .075, (2.2-S)/2*1.047), .003).turn("x", degrees(atan2(.64, 2.2-S)))
        add("roof", "trim", m.move(x, 3.08, (2.2+S)/2).shade(.9), sky=.9)
    planks("roof", (W-.18, 2.605, S+.03), (E_+.18, 2.62, 2.17), .085, "x", 41, "boards", .25)
    # Gutter along the front eave, and the chimney.
    for z0, yy in ((S+o+.05, EAVE-drop+.045), (2.25, 2.745)):
        add("roof", "iron", tube([(x0+.02, yy, z0), (x1-.02, yy-.03, z0)], .055, .045, 10, caps=True))
    add("roof", "iron", tube([(x1-.05, EAVE-drop, S+o+.05), (x1-.05, EAVE-drop-.12, S+o), (E_+.055, EAVE-drop-.42, S-.06), (E_+.055, 3.5, S-.06), (E_+.055, .16, S-.06), (E_+.16, .07, S+.10)], .036, n=7, caps=True))
    add("chimney", "brick", box(.56, 2.2, .46, .006, 1, cut=(3, 14, 3)).move(-1.5, RIDGE-.05, MID-.35).shade(lambda p: np.where((p[:, 1]*1.0/.078 % 1) < .16, .72, 1.)*(1+.12*lumps(3, .2)(p))))
    add("chimney", "brick", block((-1.83, RIDGE+1.0, MID-.63), (-1.17, RIDGE+1.10, MID-.07), .008))
    add("chimney", "iron", tube([(-1.5, RIDGE+1.1, MID-.35), (-1.5, RIDGE+1.36, MID-.35)], .10, n=14, caps=True))


def planks(name, a, b, wide, along, seed, stock="deck", sky=.35):
    r = np.random.default_rng(seed)
    axis = 2 if along == "x" else 0
    at = a[axis]
    while at < b[axis]-.02:
        lo, hi = list(a), list(b)
        lo[axis], hi[axis] = at+.003, min(at+wide-.003, b[axis])
        hi[1] = b[1]+r.uniform(-.0035, .0)
        add(name, stock, crate(lo, hi).shade(r.normal(.95, .08)), sky=sky)
        at += wide


def post(x, z, low, top, name="porch"):
    add(name, "trim", box(.105, top-low, .105, .008, 2, cut=(0, 5, 0)).move(x, (low+top)/2, z).shade(dirt(int(x*31+z*7) % 90, .3, .2, low+.35, low)), sky=.7)
    for y0, y1, w in ((low, low+.14, .14), (top-.10, top-.03, .15), (top-.03, top, .18)):
        add(name, "trim", block((x-w/2, y0, z-w/2), (x+w/2, y1, z+w/2), .006, 2), sky=.6)


def rail(p, q, name="porch"):
    (x0, z0), (x1, z1) = p, q
    length = hypot(x1-x0, z1-z0)
    ang = degrees(atan2(-(z1-z0), x1-x0))
    put = lambda m: m.turn("y", ang).move(x0, FLOOR, z0)
    add(name, "trim", put(block((0, .78, -.035), (length, .82, .035), .008, 2).shade(dirt(5, .3, .25))), put(block((0, .10, -.02), (length, .15, .02), .004)), sky=.8)
    count = int(length/.115)
    for k in range(count):
        if (name, k) == ("porch", 9): continue                          # one is gone
        u = (k+.5)*length/count
        add(name, "trim", put(crate((u-.014, .15, -.014), (u+.014, .78, .014)).shade(rng.normal(.95, .06))), sky=.8)


def porches():
    planks("porch", (W+.02, FLOOR-.028, S+.01), (E_+.01, FLOOR+.002, 1.93), .092, "z", 51)
    add("porch", "trim", block((W+.01, .06, 1.875), (E_+.01, FLOOR-.028, 1.90)).shade(dirt(3, .3, .3)), sky=.8)
    for x in (W+.01, E_-.012): add("porch", "trim", block((x, .06, S), (x+.022, FLOOR-.028, 1.9)).shade(.85), sky=.8)
    for x in (-2.95, -.6, 1.85): post(x, 1.78, FLOOR, 2.62)
    add("porch", "trim", block((W, 2.48, 1.73), (E_, 2.62, 1.83), .004), sky=.6)
    rail((-2.9, 1.78), (-.65, 1.78)); rail((-2.95, 1.73), (-2.95, S+.02)); rail((1.85, 1.73), (1.85, S+.02))
    planks("porch", (-.42, FLOOR/2-.03, 1.9), (1.42, FLOOR/2+.002, 2.27), .125, "x", 52, sky=.9)
    add("porch", "trim", block((-.40, 0, 2.22), (1.40, FLOOR/2-.03, 2.24)).shade(.8), sky=.8)
    # The front door has not been opened for years: a chain of leaves lies along its sill.
    x0, x1 = -2.85, -1.97
    things.panel_door("front", x1-x0, 2.02, .045, "door")
    q = things.fixtures["front"].pop("door")
    for m in q: add("front", "door", m.turn("y", 90).move(x0, FLOOR+.02, S+.005), sky=.35)
    for a, b in (((x0-.11, FLOOR, S-.01), (x0, 2.40, S+.035)), ((x1, FLOOR, S-.01), (x1+.11, 2.40, S+.035)), ((x0-.13, 2.375, S-.01), (x1+.13, 2.53, S+.045))):
        add("front", "trim", block(a, b, .004), sky=.35)
    add("front", "deck", block((x0-.05, FLOOR, S-.02), (x1+.05, FLOOR+.022, S+.09), .004), sky=.35)
    add("front", "iron", lathe([(0, .06), (.020, .058), (.028, .045), (.024, .028), (.010, .018), (.022, .004), (.024, 0)], 14, axis="z").move(x1-.07, FLOOR+.96, S+.03), sky=.35)
    # Back porch.
    n = "back"
    planks(n, (-.42, FLOOR-.028, -9.72), (1.97, FLOOR+.002, WING), .092, "z", 53)
    add(n, "trim", block((-.41, .06, -9.71), (1.96, FLOOR-.028, -9.69)).shade(.8), sky=.8)
    add(n, "trim", block((-.41, .06, -9.70), (-.39, FLOOR-.028, WING)).shade(.8), sky=.8)
    add(n, "trim", block((1.94, .06, -9.70), (1.96, FLOOR-.028, WING)).shade(.8), sky=.8)
    planks(n, (1.96, FLOOR/2-.03, -9.32), (2.32, FLOOR/2+.002, -8.18), .12, "z", 54, sky=.9)
    for z in (-9.30, -8.22): add(n, "trim", block((1.97, 0, z), (2.29, FLOOR/2-.03, z+.022)).shade(.8), sky=.8)
    for x in (-.3, 1.85): post(x, -9.6, FLOOR, 2.44, n)
    rail((-.25, -9.6), (1.80, -9.6), n); rail((-.3, -9.55), (-.3, WING-.02), n)
    add(n, "trim", block((-.36, 2.42, -9.65), (1.91, 2.56, -9.55), .004), sky=.6)
    # Casing of the kitchen door.
    for a, b in (((.38, FLOOR, WING-.032), (.48, 2.42, WING+.03)), ((1.36, FLOOR, WING-.032), (1.46, 2.42, WING+.03)), ((.36, 2.42, WING-.04), (1.48, 2.53, WING+.03))):
        add(n, "trim", block(a, b, .004).shade(dirt(22, .3, .2, 1., .4)), sky=.3)
    add(n, "deck", block((.46, FLOOR-.01, WING-.05), (1.38, FLOOR+.012, WING+.15), .004).shade(.8), sky=.3)
    # What stands about on a back porch.
    add(n, "iron", lathe([(0, .012), (.12, .012), (.135, .26), (.142, .262), (.142, .268), (.13, .268), (.115, 0), (0, 0)], 18).move(-.05, FLOOR, -9.30), sky=.4)
    broom = block((-.012, .25, -.012), (.012, 1.38, .012), .005)
    add(n, "boards", broom.turn("z", -8).move(.05, FLOOR, WING-.10), block((-.15, 0, -.03), (.15, .27, .03), .01, 1).turn("z", -8).move(.05, FLOOR+.01, WING-.10).shade(.8), sky=.3)


def sheets():
    """The ground is 32 by 48 m, middle at (0, 0, 0). Eight pixels to the metre."""
    k, w, h = 10, 320, 480
    zz, xx = np.mgrid[0:h, 0:w]
    x, z = (xx+.5)/k-16, (zz+.5)/k-24
    n1, n2 = lumps(5, 1.7, 9), lumps(6, .55, 9)
    p = np.stack([x, 0*x, z], -1).reshape(-1, 3)
    a, b = n1(p).reshape(h, w), n2(p).reshape(h, w)
    soft = lambda d, wide=.25: smooth(wide, -wide, d+.14*a+.10*b)
    seg = lambda q: np.min([np.hypot(x-(x0+(x1-x0)*t), z-(z0+(z1-z0)*t)) for (x0, z0), (x1, z1) in zip(q, q[1:])
                            for t in [np.clip(((x-x0)*(x1-x0)+(z-z0)*(z1-z0))/((x1-x0)**2+(z1-z0)**2), 0, 1)]], 0)
    lane = np.where(z > 9.2, np.abs(x)-2.6, 9.)
    lane = np.minimum(lane, np.hypot(x*.85, z-10.6)-3.3)                   # where she lets people turn
    path = seg([(1.2, 9.), (3.2, 6.2), (3.6, 3.), (3.6, -8.6), (2.6, -8.8)])-.42
    walk = seg([(.5, 9.), (.5, 2.4)])-.55
    slabs = (np.abs(x-.5) < .43) & (z > 2.3) & (z < 8.6) & ((z-2.3) % .78 < .70)
    rut = np.exp(-((np.abs(x)-.78)/.20)**2)*smooth(8., 9.5, z)
    house = np.maximum(np.maximum(-3.3-x, x-2.2), np.maximum(-9.9-z, z-2.3))
    gravel = soft(lane)*(1-.55*rut)
    mud = np.clip(np.maximum(soft(path, .2)*.9, .75*rut*soft(lane)), 0, 1)
    mud = np.maximum(mud, .8*np.exp(-(np.abs(house-.35)/.22)**2))          # where the eaves drip
    grass = np.clip(1-np.maximum(np.maximum(gravel, mud), .5*soft(walk)), 0, 1)
    stuff = np.stack([0*x, gravel, mud, grass], -1)
    total = stuff.sum(-1, keepdims=True); stuff /= np.maximum(total, 1)
    stand = .30+.10*a+.05*b
    stand += .34*rut*(.6+.4*np.sin(z*1.3+a)) + .24*np.exp(-((path+.42)/.25)**2)*(.5+.5*np.sin(z*1.9+2*a))
    for u, v, r, q in ((3.5, -3.4, .8, .22), (3.7, .9, .6, .20), (-.9, 11.6, 1.1, .20), (1.6, 13.1, .8, .15), (2.75, -9.2, .55, .2), (-6., 4., 1.8, .15)): stand += q*np.exp(-(np.hypot((x-u)*1.25, (z-v)*.8)/r)**2)
    stand += .10*np.exp(-(np.abs(house-.35)/.2)**2)
    worn = np.clip(.8*rut*soft(lane)+.5*soft(path, .2), 0, 1)
    leaves = np.clip(.25+.35*a+.25*b+.5*smooth(8., 14., np.abs(x))+.35*np.exp(-(house/.5)**2), 0, 1)*(1-.6*worn)
    lie = np.stack([np.clip(stand, 0, 1), worn, leaves, slabs*.95], -1)
    under = smooth(.1, -.4, house)
    sky = np.clip(.92-.35*np.exp(-np.maximum(house, 0)/1.1)-.35*smooth(9., 14., np.abs(x)), .1, 1)*(1-.8*under)
    light = np.stack([sky, 1-under, 1-under, 1+0*x], -1)
    for name, s in (("stuff", stuff), ("lie", lie), ("light", light)):
        im = Image.fromarray((np.clip(s, 0, 1)*255+.5).astype("u1"), "RGBA")
        im.save(HERE/f"yard_{name}.png")
        print("yard_"+name, im.size)


def blind():
    """The lit window: a paper blind half down, a net curtain, the ceiling behind it."""
    w, h = 192, 240
    y, x = np.mgrid[0:h, 0:w]/np.array([h, w]).reshape(2, 1, 1)
    warm = np.array([1., .66, .34])
    lamp = .35+.9*np.exp(-(((x-.62)/.42)**2+((y-.78)/.40)**2))
    net = .55+.18*np.sin(x*95+2.2*np.sin(y*5))*np.sin(x*31)+.10*np.sin(x*260)
    paper = .62*(1+.05*np.sin(y*40))
    shown = np.where(y < .46, paper*(.55+.55*y/.46), net*(1.05-.25*y))*lamp
    shown = np.where(np.abs(y-.465) < .012, shown*.45, shown)
    shown *= 1-.45*smooth(.06, .0, np.minimum(x, 1-x))
    rgb = np.clip(shown[..., None]*warm*[1, 1, 1], 0, 1)**(1/2.2)
    Image.fromarray((rgb*255).astype("u1")).filter(ImageFilter.GaussianBlur(.6)).save(HERE/"blind.png")


if __name__ == "__main__":
    walls(); roofs(); porches()
    for x in (-.85, .85): window("window", (x, 1.0, S), .80, 1.35, "s")
    window("lit", (.35, 3.75, S), .80, 1.0, "s", lit=True)
    window("window", (W, 3.42, -3.1), .44, .76, "w")
    window("window", (E_, 1.68, -6.86), .72, .78, "e")
    add("window", "void", crate((E_-.008, 1.66, -7.24), (E_-.004, 2.48, -6.48)))
    add("window", "void", crate((W+.004, 3.40, -3.33), (W+.008, 4.20, -2.87)))
    things.export()
    sheets()
    blind()
