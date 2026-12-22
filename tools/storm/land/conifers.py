"""Grow the timber of the lower valley: Douglas fir, western hemlock, red cedar
and what is left of them when they die. NumPy only, one seed per tree, metres.

grow(kind, seed, height) returns {"bark"|"needle"|"dead": (points, faces)}.
Every branch is a curve in closed form, so branchlets and twigs are placed in
one go. A twig with its needles is one narrow blade, which is all that is left
of it at two centimetres to the pixel.
"""
import numpy as np

UP = np.array([0., 1., 0.])


def unit(v):
    return v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# height of the living crown, its half width, whorl spacing, branches a whorl,
# then the curve of a branch: angle at the top and at the foot, sag, lift of the
# tip; branchlets: length share, angle, sag; twigs: length, width, all round.
KINDS = {
    # A forest grown fir: a straight pole and a ragged spire.
    "fir": dict(crown=.30, wide=.140, whorl=.40, each=6, shape=.80, high=46., low=-16., sag=.12, lift=.20,
                share=.40, fork=52., hang=.22, twig=.150, blade=.050, flat=.20, gap=.42, dead=26, sweep=.10,
                stout=.0078, step=.052, pace=.026),
    # An old one, open and lopsided, the top gone flat.
    "veteran": dict(crown=.38, wide=.155, whorl=.52, each=5, shape=.36, high=30., low=-24., sag=.18, lift=.26,
                    share=.40, fork=54., hang=.26, twig=.150, blade=.052, flat=.20, gap=.78, dead=30, sweep=.16,
                    stout=.0108, step=.052, pace=.026),
    # Hemlock: fine, dense, everything droops, the leader nods.
    "hemlock": dict(crown=.16, wide=.150, whorl=.25, each=4, shape=.72, high=28., low=-14., sag=.34, lift=.05,
                    share=.46, fork=50., hang=.36, twig=.105, blade=.040, flat=.70, gap=.34, dead=16, sweep=.14,
                    stout=.0076, step=.044, pace=.023),
    # Cedar: skirts to the ground, limbs that dip and turn up, hanging curtains.
    "cedar": dict(crown=.05, wide=.165, whorl=.31, each=4, shape=.86, high=18., low=-22., sag=.52, lift=.44,
                  share=.36, fork=42., hang=.70, twig=.125, blade=.052, flat=.80, gap=.36, dead=8, sweep=.10,
                  stout=.0110, step=.046, pace=.026),
    # Crowded out: all pole, a tuft on top.
    "pole": dict(crown=.56, wide=.085, whorl=.40, each=5, shape=.55, high=38., low=-20., sag=.16, lift=.14,
                 share=.42, fork=52., hang=.22, twig=.140, blade=.050, flat=.25, gap=.62, dead=38, sweep=.22,
                 stout=.0058, step=.052, pace=.026),
    # Young growth at the edge of the timber.
    "sapling": dict(crown=.03, wide=.200, whorl=.24, each=6, shape=.92, high=48., low=2., sag=.10, lift=.16,
                    share=.44, fork=50., hang=.12, twig=.110, blade=.036, flat=.30, gap=.22, dead=0, sweep=.05,
                    stout=.0080, step=.040, pace=.024),
    # Dead for years. A pole with stubs, the top snapped off.
    "snag": dict(crown=.25, wide=.085, whorl=.75, each=3, shape=.45, high=24., low=-18., sag=.08, lift=.02,
                 share=.24, fork=56., hang=.12, twig=.0, blade=.0, flat=0., gap=.75, dead=30, sweep=.20,
                 stout=.0100, step=.10, pace=.05),
}


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, part, points, faces):
        held = self.parts.setdefault(part, [[], [], 0])
        held[0].append(points.astype(np.float32))
        held[1].append(faces.astype(np.int64)+held[2])
        held[2] += len(points)

    def done(self):
        return {k: (np.concatenate(v[0]), np.concatenate(v[1])) for k, v in self.parts.items()}


def tubes(mesh, part, line, radius, sides):
    """line: (n, m, 3) points along n rods. radius: (n, m)."""
    n, m, _ = line.shape
    along = unit(np.gradient(line, axis=1))
    ref = np.where(np.abs(along[..., 1:2]) < .8, UP, np.array([1., 0., 0.]))
    a = unit(np.cross(along, ref))
    b = np.cross(along, a)
    t = np.arange(sides)*2.*np.pi/sides
    ring = line[:, :, None]+radius[:, :, None, None]*(a[:, :, None]*np.cos(t)[:, None]+b[:, :, None]*np.sin(t)[:, None])
    index = np.arange(n*m*sides).reshape(n, m, sides)
    p, q = index[:, :-1], index[:, 1:]
    p1, q1 = np.roll(p, -1, 2), np.roll(q, -1, 2)
    faces = np.concatenate([np.stack([p, q, q1], -1).reshape(-1, 3), np.stack([p, q1, p1], -1).reshape(-1, 3)])
    mesh.add(part, ring.reshape(-1, 3), faces)


def blades(mesh, part, root, way, side, length, width):
    """One narrow kite per twig."""
    n = len(root)
    if not n:
        return
    half = side*(width*.5)[:, None]
    mid = root+way*(length*.38)[:, None]
    tip = root+way*length[:, None]
    points = np.stack([root, mid-half, tip, mid+half], 1).reshape(-1, 3)
    i = np.arange(n)[:, None]*4
    mesh.add(part, points, np.concatenate([i+[0, 1, 2], i+[0, 2, 3]]))


def wave(rng, x, sizes):
    """A smooth random line."""
    return sum(a*np.sin(x*f+rng.uniform(0., 6.28)) for f, a in sizes)


def grow(kind, seed, height, detail=1.):
    k = KINDS[kind]
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    H = height
    stout = k["stout"]*H*rng.uniform(.88, 1.14)
    broken = kind == "snag" or (kind == "veteran" and rng.random() < .5)
    top = H*(rng.uniform(.62, .86) if kind == "snag" else (.93 if broken else 1.))
    s1, s2 = rng.uniform(0., 6.28, 2)
    lean = rng.normal(0., .012, 2)*(2.2 if kind == "snag" else 1.)
    nod = rng.uniform(0., 6.28)

    def spine(h):
        t = h/H
        bend = k["sweep"]*np.stack([np.sin(t*4.1+s1)-np.sin(s1), np.sin(t*3.3+s2)-np.sin(s2)], -1)
        droop = np.clip((t-.955)/.045, 0., 1.)**2*(.020*H if kind == "hemlock" else 0.)
        x = bend[..., 0]+lean[0]*h+np.cos(nod)*droop
        z = bend[..., 1]+lean[1]*h+np.sin(nod)*droop
        return np.stack([x, h-droop*.35, z], -1)

    def girth(h):
        t = np.clip(h/H, 0., 1.)
        flare = (1.1 if kind == "cedar" else .45)*np.exp(-h/(.05*H))
        return stout*((1.-t)**.82+.012+flare*.5)

    # Trunk, with a splintered end where the top went.
    levels = np.concatenate([np.linspace(-.6, 1.5, 6), np.linspace(2., top, 46)])
    line = spine(levels)[None]
    r = girth(np.maximum(levels, 0.))[None]
    r = r*(1.+.05*rng.normal(size=r.shape))
    tubes(mesh, "bark", line, r, 12)
    if broken:
        # The wood tore down one side. Long slivers stand there, stubs all round,
        # and each is widest where it leaves the trunk.
        a, tall = rng.uniform(0., 6.28, 5), rng.uniform(.3, 1.3, 5)
        ring = np.arange(18)*.349+a[0]
        a, tall = np.append(a, ring), np.append(tall, (.10+.80*np.clip(np.cos(ring-a[0]), 0., 1.)**2)*(.65+.35*np.sin(ring*5.+a[1])))
        way = np.stack([np.cos(a), np.zeros_like(a), np.sin(a)], -1)
        blades(mesh, "bark", spine(np.array(top))+.66*r[0, -1]*way-UP*(.61*tall)[:, None], unit(way*.03+UP),
               np.stack([-np.sin(a), np.zeros_like(a), np.cos(a)], -1), tall*1.61, np.full(len(a), .8*r[0, -1]))

    # Limbs in loose whorls.
    foot = k["crown"]*H*rng.uniform(.85, 1.2)
    count = int((top-foot)/k["whorl"])
    hs, azs = [], []
    turn = rng.uniform(0., 6.28)
    for w in range(count):
        n = max(1, k["each"]+rng.integers(-1, 2))
        turn += 2.4+rng.normal(0., .3)
        hs.append(foot+(w+rng.uniform(-.35, .35, n))*k["whorl"])
        azs.append(turn+np.arange(n)*2.*np.pi/n+rng.normal(0., .28, n))
    h, az = np.concatenate(hs), np.concatenate(azs)
    keep = (h > .2) & (h < top-.02*H)
    h, az = h[keep], az[keep]
    t = np.clip((h-foot)/(top-foot), 0., 1.)
    full = np.clip((1.-t)*(H-foot)/(H-foot), 0., 1.)
    body = full**k["shape"]*(1.-.45*np.exp(-t/.10)) if kind not in ("cedar", "sapling") else full**k["shape"]*(1.-.18*np.exp(-t/.05))
    # Whole sides of a crown are missing where a neighbour stood or a storm went through.
    lost = np.zeros_like(h)
    for f, g, a in ((1., .55, .55), (2., 1.1, .40), (3., 2.3, .30), (1., 3.7, .34)):
        lost += a*np.sin(f*az+rng.uniform(0., 6.28))*np.sin(g*h+rng.uniform(0., 6.28))
    reach = 1.+k["gap"]*.75*lost+rng.normal(0., .13+.13*k["gap"], len(h))
    alive = rng.random(len(h)) > .10+.35*k["gap"]*np.clip(-lost, 0., 1.)
    L = k["wide"]*H*body*np.clip(reach, .22, 1.7)*rng.uniform(.78, 1.12, len(h))+.10
    if kind == "sapling":
        L = np.minimum(L, .30*H)
    h, az, t, L = h[alive], az[alive], t[alive], L[alive]
    e0 = np.radians(k["low"]+(k["high"]-k["low"])*t**1.25+rng.normal(0., 6.5, len(h)))
    sag = k["sag"]*rng.uniform(.6, 1.4, len(h))*(1.15-.5*t)
    lift = k["lift"]*rng.uniform(.5, 1.5, len(h))
    swing = rng.normal(0., .10, len(h))
    out = np.stack([np.cos(az), np.zeros_like(az), np.sin(az)], -1)
    across = np.stack([-np.sin(az), np.zeros_like(az), np.cos(az)], -1)
    root = spine(h)+out*(girth(h)*.7)[:, None]

    def limb(b, s):
        l = L[b]
        rise = np.sin(e0[b])*s-sag[b]*s*s+lift[b]*s**4
        return (root[b]+out[b]*(l*s*np.cos(e0[b]))[..., None]+UP*(l*rise)[..., None]
                +across[b]*(l*swing[b]*s*s)[..., None])

    def heading(b, s):
        rise = np.sin(e0[b])-2.*sag[b]*s+4.*lift[b]*s**3
        return unit(out[b]*np.cos(e0[b])[..., None]+UP*rise[..., None]+across[b]*(2.*swing[b]*s)[..., None])

    n = len(h)
    s = np.linspace(0., 1., 8)
    b = np.repeat(np.arange(n)[:, None], 8, 1)
    line = limb(b, np.repeat(s[None], n, 0))
    thick = (.0080*L+.005)[:, None]*(1.-s[None])**.8+.004
    tubes(mesh, "bark" if kind != "snag" else "dead", line, thick, 4)

    # Branchlets either side of a limb, thinner and shorter towards the tip.
    step = k["step"]/detail
    per = np.maximum(2, (L/step).astype(int))
    b = np.repeat(np.arange(n), per)
    j = np.concatenate([np.arange(p) for p in per])
    s = np.clip((j+rng.uniform(.1, .9, len(j)))/per[b], 0., 1.)
    bare = {"cedar": .10, "hemlock": .10, "sapling": .06}.get(kind, .22)
    keep = rng.random(len(s)) < np.clip((s-bare)/.16, 0., 1.)*(.93 if kind != "snag" else .35)
    b, s = b[keep], s[keep]
    sign = np.where(rng.random(len(s)) < .5, -1., 1.)
    o = limb(b, s)
    ahead = heading(b, s)
    level = unit(np.cross(ahead, UP))*sign[:, None]
    fork = np.radians(k["fork"]*(1.-.45*s)+rng.normal(0., 9., len(s)))
    l = (k["share"]*L[b]*(1.-s)**.75+.10)*rng.uniform(.55, 1.15, len(s))
    l = np.minimum(l, .95 if kind != "cedar" else 1.15)
    rolled = rng.normal(0., .50*(1.-k["flat"])+.14, len(s))
    way = unit(ahead*np.cos(fork)[:, None]+level*np.sin(fork)[:, None]+UP*(rolled-.35*k["hang"])[:, None])
    drop = k["hang"]*rng.uniform(.6, 1.5, len(s))

    def spray(c, u):
        return o[c]+way[c]*(l[c]*u)[:, None]-UP*(l[c]*drop[c]*u*u)[:, None]

    def course(c, u):
        return unit(way[c]-UP*(2.*drop[c]*u)[:, None])

    m = len(s)
    # The wood of each branchlet, as one long blade.
    c = np.arange(m)
    blades(mesh, "dead" if kind == "snag" else "bark", o, unit(spray(c, np.full(m, .9))-o),
           unit(np.cross(way, UP)+1e-3), l*.95, np.full(m, .011))
    if kind != "snag":
        pace = k["pace"]/detail
        each = np.maximum(2, (l/pace).astype(int))
        c = np.repeat(np.arange(m), each)
        j = np.concatenate([np.arange(p) for p in each])
        u = np.clip((j+rng.uniform(0., 1., len(j)))/each[c], 0., 1.)
        keep = rng.random(len(u)) < .92
        c, u = c[keep], u[keep]
        at, on = spray(c, u), course(c, u)
        # The spray lies in the plane of limb and branchlet, or hangs in it.
        plane = unit(np.cross(on, np.cross(ahead[c], on))+1e-6)
        turn = np.where(rng.random(len(u)) < .5, 0., np.pi)+rng.normal(0., .35+1.3*(1.-k["flat"]), len(u))
        third = np.cross(on, plane)
        aside = plane*np.cos(turn)[:, None]+third*np.sin(turn)[:, None]
        spread = np.radians(rng.normal(44., 9., len(u)))*(1.-.55*u)
        tw = unit(on*np.cos(spread)[:, None]+aside*np.sin(spread)[:, None]-UP*(.25*k["hang"]))
        roll = rng.normal(0., 1., (len(u), 3))
        face = unit(np.cross(tw, roll)*(1.-k["flat"]*.8)+np.cross(tw, third)*k["flat"]+1e-6)
        length = k["twig"]*rng.uniform(.6, 1.35, len(u))*(1.-.45*u)*(.75+.5*np.minimum(1., l[c]/.5))
        blades(mesh, "needle", at, tw, face, length, np.full(len(u), k["blade"])*rng.uniform(.75, 1.25, len(u))/detail**.5)

    # Dead limbs under the crown, some with hanging moss.
    low = foot if kind != "snag" else top*.9
    d = int(k["dead"])
    if d:
        dh = rng.uniform(.10*H, max(.12*H, low*1.08), d)
        da = rng.uniform(0., 6.28, d)
        dl = rng.uniform(.25, 1.7, d)**1.2*np.clip(H/22., .5, 1.2)
        a = np.stack([np.cos(da), rng.normal(-.22, .20, d), np.sin(da)], -1)
        s = np.linspace(0., 1., 6)[None]
        q = spine(dh)[:, None]+a[:, None]*(dl[:, None]*s)[..., None]-UP*((dl*rng.uniform(.0, .35, d))[:, None]*s**2)[..., None]
        q[:, 1:] += rng.normal(0., .025, (d, 5, 3))*dl[:, None, None]
        tubes(mesh, "dead", q, (.012*dl+.006)[:, None]*(1.-.8*s), 4)
        if kind in ("fir", "veteran", "pole", "snag", "hemlock"):
            c = rng.integers(0, d, d*14)
            u = rng.uniform(.15, 1., len(c))
            at = spine(dh[c])+a[c]*(dl[c]*u)[:, None]
            blades(mesh, "dead", at, unit(np.stack([rng.normal(0., .06, len(c)), -np.ones(len(c)), rng.normal(0., .06, len(c))], -1)),
                   unit(rng.normal(0., 1., (len(c), 3))*[1., 0., 1.]), rng.uniform(.06, .42, len(c)), rng.uniform(.010, .030, len(c)))
    return mesh.done()


if __name__ == "__main__":
    import time
    for name in KINDS:
        t = time.time()
        tree = grow(name, 1, 5. if name == "sapling" else 22.)
        print(name, {k: len(f) for k, (p, f) in tree.items()}, round(time.time()-t, 2), "s",
              "width", [round(float(np.ptp(np.concatenate([p for p, _ in tree.values()])[:, i])), 1) for i in (0, 1, 2)])
