"""What grows below the timber: bare alders and willow along the river, reeds,
dead grass, fern, bramble and the wood the flood has left. November, so nothing
that sheds its leaves has kept many. Same conventions as conifers.py.
"""
import numpy as np

from conifers import Mesh, UP, blades, tubes, unit


def bend(rng, root, way, length, radius, gnarl, lift, steps=9):
    """n crooked rods. gnarl is the turn along the way, lift the pull to the light."""
    n = len(root)
    line = np.zeros((n, steps, 3))
    line[:, 0] = root
    d = unit(way)
    turn = rng.normal(0., gnarl, (n, 3))
    for i in range(1, steps):
        turn = .55*turn+rng.normal(0., gnarl, (n, 3))
        d = unit(d+turn/steps*2.2+UP*(lift/steps))
        line[:, i] = line[:, i-1]+d*(length/(steps-1))[:, None]
    s = np.linspace(0., 1., steps)
    return line, radius[:, None]*(1.-.82*s)


def along(line, i, s):
    """Points and headings on the rods i at s, 0 to 1."""
    n = line.shape[1]-1
    f = np.clip(s*n, 0., n-1e-4)
    j = f.astype(int)
    a, b = line[i, j], line[i, j+1]
    return a+(b-a)*(f-j)[:, None], unit(b-a)


def aside(rng, d, angle):
    """Turn a heading away by an angle, to any side."""
    r = unit(np.cross(d, rng.normal(0., 1., d.shape)))
    return unit(d*np.cos(angle)[:, None]+r*np.sin(angle)[:, None])


def alder(seed, height, stems=1, leaves=.02):
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    a = rng.uniform(0., 6.28, stems)
    root = np.stack([np.cos(a), np.zeros(stems), np.sin(a)], 1)*(.25 if stems > 1 else 0.)*rng.uniform(.4, 1., stems)[:, None]
    way = np.stack([np.cos(a)*.12, np.ones(stems), np.sin(a)*.12], 1)
    h = height*rng.uniform(.82, 1., stems)
    root[:, 1] = -.4
    trunk, r = bend(rng, root, way, h, .0085*h+.02, .16, .35, 16)
    tubes(mesh, "bark", trunk, r, 8)
    levels = [(trunk, r, h)]
    # Boughs, branches, then the fine stuff that greys the crown.
    for share, count, angle, low, gnarl, lift, sides in ((.36, 17, .78, .34, .30, .55, 5), (.42, 9, .70, .22, .42, .30, 4), (.46, 8, .66, .15, .5, .15, 3)):
        line, r, length = levels[-1]
        n = len(line)
        i = np.repeat(np.arange(n), count)
        s = low+(1.-low)*(np.tile(np.arange(count), n)+rng.uniform(0., 1., n*count))/count
        s = np.minimum(s, .985)
        at, d = along(line, i, s)
        l = share*length[i]*(1.08-s)**.6*rng.uniform(.5, 1.2, len(i))
        thick = np.minimum(.55*np.array([np.interp(q, np.linspace(0., 1., r.shape[1]), r[k]) for k, q in zip(i, s)]), .011*l+.003)
        keep = l > .12
        child, cr = bend(rng, at[keep], aside(rng, d[keep], rng.normal(angle, .16, keep.sum())), l[keep], thick[keep], gnarl, lift, 7)
        tubes(mesh, "bark", child, np.maximum(cr, .003), sides)
        levels.append((child, cr, l[keep]))
    line, _, length = levels[-1]
    k = max(3, int(7*np.clip(height/14., .6, 1.2)))
    i = np.repeat(np.arange(len(line)), k)
    s = rng.uniform(.1, 1., len(i))
    at, d = along(line, i, s)
    w = aside(rng, d, rng.normal(.6, .2, len(i)))
    blades(mesh, "bark", at, w, unit(np.cross(w, rng.normal(0., 1., w.shape))), rng.uniform(.12, .42, len(i)), np.full(len(i), .010))
    # Cones and the last leaves.
    c = rng.random(len(i)) < .10+leaves
    tip = at[c]+w[c]*.2
    blades(mesh, "leaf", tip, unit(rng.normal(0., 1., tip.shape)-UP*.8), unit(rng.normal(0., 1., tip.shape)), rng.uniform(.03, .08, len(tip)), rng.uniform(.02, .05, len(tip)))
    return mesh.done()


def willow(seed, height, stems=22, leaves=.16):
    """A clump of brush: many arching stems out of one stool."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    a = rng.uniform(0., 6.28, stems)
    out = rng.uniform(.1, .75, stems)
    root = np.stack([np.cos(a)*out, np.full(stems, -.3), np.sin(a)*out], 1)*height*.10
    way = np.stack([np.cos(a)*out, np.ones(stems), np.sin(a)*out], 1)
    h = height*rng.uniform(.45, 1.1, stems)
    stem, r = bend(rng, root, way, h, .0050*h+.004, .34, -.12, 12)
    tubes(mesh, "bark", stem, r, 5)
    levels = [(stem, h)]
    for share, count, low in ((.34, 9, .25), (.36, 6, .12)):
        line, length = levels[-1]
        i = np.repeat(np.arange(len(line)), count)
        s = np.minimum(low+(1.-low)*rng.random(len(i)), .98)
        at, d = along(line, i, s)
        l = share*length[i]*(1.1-s)**.6*rng.uniform(.5, 1.3, len(i))
        child, cr = bend(rng, at, aside(rng, d, rng.normal(.55, .15, len(i))), l, .004*l+.002, .4, .1, 6)
        tubes(mesh, "bark", child, np.maximum(cr, .0018), 3)
        levels.append((child, l))
    line, _ = levels[-1]
    i = np.repeat(np.arange(len(line)), 7)
    at, d = along(line, i, rng.uniform(.1, 1., len(i)))
    w = aside(rng, d, rng.normal(.7, .25, len(i)))
    c = rng.random(len(i)) < leaves
    blades(mesh, "bark", at[~c], w[~c], unit(np.cross(w[~c], rng.normal(0., 1., w[~c].shape))), rng.uniform(.05, .20, (~c).sum()), np.full((~c).sum(), .005))
    drop = unit(w[c]-UP*rng.uniform(.2, 1.2, c.sum())[:, None])
    blades(mesh, "leaf", at[c], drop, unit(np.cross(drop, rng.normal(0., 1., drop.shape))), rng.uniform(.04, .10, c.sum()), rng.uniform(.015, .035, c.sum()))
    return mesh.done()


def reeds(seed, height, width, count=420, cattail=.10):
    """Reed and dead grass, some of it broken over. Along x."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    clump = rng.normal(0., .42, 7)*width
    x = clump[rng.integers(0, 7, count)]+rng.normal(0., .10, count)*width
    root = np.stack([x, np.full(count, -.35), rng.normal(0., .16, count)*width*.5], 1)
    h = height*rng.uniform(.35, 1.08, count)*(1.-.35*np.abs(x)/width)
    a = rng.uniform(0., 6.28, count)
    tilt = np.abs(rng.normal(0., .17, count))
    way = np.stack([np.cos(a)*tilt+.05, np.ones(count), np.sin(a)*tilt], 1)
    line, _ = bend(rng, root, way, h, np.full(count, .003), .16, -.30*1., 8)
    # A break: everything past it hangs.
    broken = rng.random(count) < .22
    at = rng.integers(3, 6, count)
    for k in np.nonzero(broken)[0]:
        d = unit(np.array([np.cos(a[k]), rng.uniform(-1.2, -.1), np.sin(a[k])]))
        n = 8-at[k]
        line[k, at[k]:] = line[k, at[k]-1]+d*(h[k]/7*np.arange(1, n+1))[:, None]
    side = unit(np.stack([np.cos(a+1.3), rng.normal(0., .1, count), np.sin(a+1.3)], 1))
    w = rng.uniform(.004, .011, count)
    s = np.linspace(0., 1., 8)
    half = (w[:, None]*(1.-s**2.5*.92))[..., None]*side[:, None]
    strip = np.stack([line-half, line+half], 2)
    idx = np.arange(count*16).reshape(count, 8, 2)
    p, q = idx[:, :-1], idx[:, 1:]
    mesh.add("straw", strip.reshape(-1, 3), np.concatenate([np.stack([p[..., 0], p[..., 1], q[..., 1]], -1).reshape(-1, 3),
                                                            np.stack([p[..., 0], q[..., 1], q[..., 0]], -1).reshape(-1, 3)]))
    c = np.nonzero((rng.random(count) < cattail) & ~broken & (h > .6*height))[0]
    if len(c):
        top = line[c, -1]
        d = unit(line[c, -1]-line[c, -3])
        head = np.stack([top-d*.05+d*t for t in np.linspace(0., .17, 5)], 1)
        tubes(mesh, "bark", head, np.repeat(np.array([[.004, .011, .012, .011, .003]]), len(c), 0), 6)
    return mesh.done()


def fern(seed, size, fronds=15):
    """Sword fern, bedraggled."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    a = np.arange(fronds)*2.4+rng.normal(0., .3, fronds)
    way = np.stack([np.cos(a), rng.uniform(.7, 1.8, fronds), np.sin(a)], 1)
    h = size*rng.uniform(.7, 1.15, fronds)
    line, r = bend(rng, np.tile([[0., -.05, 0.]], (fronds, 1)), way, h, np.full(fronds, .005), .10, -2.1, 14)
    tubes(mesh, "leaf", line, np.maximum(r, .0015), 3)
    n = 40
    i = np.repeat(np.arange(fronds), n*2)
    s = np.tile(np.repeat(np.linspace(.08, .98, n), 2), fronds)
    at, d = along(line, i, s)
    side = unit(np.cross(d, UP))*np.tile([1., -1.], fronds*n)[:, None]
    l = .16*h[i]*np.sin(np.pi*np.clip(s*.92+.08, 0., 1.))**.7+.01
    w = unit(side+d*.25-UP*rng.uniform(.1, .7, len(i))[:, None])
    blades(mesh, "leaf", at, w, unit(d+UP*.3), l, .012*h[i]+.004)
    return mesh.done()


def bramble(seed, height, width, canes=34):
    """Blackberry over whatever stood there before."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    x = rng.uniform(-.5, .5, canes)*width
    root = np.stack([x, np.full(canes, -.2), rng.uniform(-.25, .25, canes)*width], 1)
    a = rng.uniform(0., 6.28, canes)
    way = np.stack([np.cos(a)*.8, np.full(canes, 1.5), np.sin(a)*.8], 1)
    h = height*rng.uniform(1.1, 2.5, canes)
    line, r = bend(rng, root, way, h, np.full(canes, .006), .22, -2.7, 16)
    line[..., 1] = np.maximum(line[..., 1], -.1)
    tubes(mesh, "bark", line, np.maximum(r, .002), 4)
    i = np.repeat(np.arange(canes), 60)
    at, d = along(line, i, rng.uniform(.05, 1., len(i)))
    w = unit(aside(rng, d, rng.normal(1.1, .3, len(i)))-UP*.3)
    blades(mesh, "leaf", at, w, unit(np.cross(w, rng.normal(0., 1., w.shape))), rng.uniform(.05, .13, len(i)), rng.uniform(.03, .08, len(i)))
    return mesh.done()


def stump(seed, height, radius):
    """What is left of a trunk, with its splinters."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    s = np.linspace(0., 1., 14)
    lean = rng.normal(0., .06, 2)
    line = np.stack([lean[0]*s*height, s*height-.4, lean[1]*s*height], 1)[None]
    r = (radius*(1.+.55*np.exp(-s*height/.35)-.18*s))[None]*(1.+.04*rng.normal(size=14))
    tubes(mesh, "bark", line, r, 14)
    n = 16
    a = rng.uniform(0., 6.28, n)
    rim = line[0, -1]+np.stack([np.cos(a), np.zeros(n), np.sin(a)], 1)*r[0, -1]*rng.uniform(.3, .95, n)[:, None]-UP*.05
    blades(mesh, "wood", rim, unit(np.stack([rng.normal(0., .10, n), np.ones(n), rng.normal(0., .10, n)], 1)),
           np.stack([-np.sin(a), np.zeros(n), np.cos(a)], 1), rng.uniform(.10, .75, n)*radius/.25, np.full(n, .55*radius))
    return mesh.done()
