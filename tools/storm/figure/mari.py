"""Mari Peck, telephone apprentice: a rain jacket over the hood of which she has put her hard hat, waders, gloves
and a lineman's belt. She is draped once, with her arms half bent, and moved by her bones (storm/mari.gd)."""
import numpy as np
from scipy.sparse import coo_matrix

import body
import flesh
import sew
import wardrobe as wd
from body import turn, unit

SIZE = .925             # she is smaller than the body the clothes are hung on
REST = dict(pelvis=(0., .972, 0.), hips=(0., 3., 0.), loin=(0., 2., 0.), ribs=(0., 4., 0.), neck=(0., 9., 0.), head=(0., 4., 0.),
            shrug_l=(0., 0., .010), shrug_r=(0., 0., .010), arm_l=(.34, -.86, .30), arm_r=(-.34, -.86, .30), fore_l=(-.06, -.42, .90), fore_r=(.06, -.42, .90),
            foot_l=(.108, .105, .010), foot_r=(-.108, .105, -.010), toe_l=(.16, 0., 1.), toe_r=(-.16, 0., 1.), knee_l=(.12, 0., 1.), knee_r=(-.12, 0., 1.))
JACKET = dict(wd.COAT, neck=.086, tip=.226, chest=.318, hem=.340, long=.800, pit=.280, sleeve=.650, bicep=.215, wrist=.140, hood=(.200, .318, .062))
WADERS = dict(wd.TROUSERS, waist=.250, hip=.285, thigh=.186, back=.214, knee=.146, hem=.140, long=.985)
BELT = .455             # down from the nape
BONES = ['trunk', 'head', 'upper_r', 'upper_l', 'fore_r', 'fore_l', 'hand_r', 'hand_l', 'thigh_r', 'thigh_l', 'shin_r', 'shin_l']
GRIP = dict(index=(44, 60, 34, 4), middle=(48, 64, 36, 1), ring=(52, 64, 38, -2), little=(54, 62, 36, -6), thumb=dict(out=6, down=46, bend=(24, 36), roll=20))


def halfway():
    return dict(body.between(body.SPREAD, REST, .5), arm_l=unit([.55, -.80, .18]), arm_r=unit([-.55, -.80, .18]), fore_l=unit([.30, -.72, .60]), fore_r=unit([-.30, -.72, .60]))


def drape(sizes=(.024, .0125), say=print, B=1.7e-5, wet=dict(cling=.02, reach=.004)):
    m = JACKET
    P, S = wd.coat(m), wd.coat_seams(m)
    way = [body.SPREAD, halfway(), REST]
    last = None
    for h in sizes:
        c = sew.Cloth(P, S, h, density=.62, heavy=dict(hood_l=1.1, hood_r=1.1))
        for n in ('front_l', 'front_r'):
            c.doubled(n, 'edge', .075, 2.4), c.doubled(n, 'hem', .035, 2.2)
        c.doubled('back', 'hem_l', .035, 2.2), c.doubled('back', 'hem_r', .035, 2.2)
        for n in ('sleeve_l', 'sleeve_r'):
            c.doubled(n, 'cufff', .040, 2.6), c.doubled(n, 'cuffb', .040, 2.6)
        for n in ('hood_l', 'hood_r', 'hood_m'):
            c.doubled(n, 'face', .030, 4.)
        c.gather(('back', 'front_l', 'front_r'), BELT - .030, BELT + .030, .74)
        for n in ('sleeve_l', 'sleeve_r'):
            c.gather((n,), .600, .650, .70)
        base = c.place(wd.lay_coat(m, body.SPREAD))
        c.ply[c.at('front_l', [(0, .3)])] = c.ply.max()
        ties = wd.snaps(c, m, np.linspace(.10, .70, 9), gap=.75 * h)
        kw = dict(ties=ties, B=B, drag=1.)
        cones = lambda p: body.cones(p)
        if last is None:
            a, g = cones(way[0])
            x, v, f = sew.wear(c, base, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            for p, q, n in ((way[0], way[1], 6), (way[1], way[2], 8)):
                for i in range(n):
                    x, v, f = sew.wear(c, x, v, f, body=cones(body.between(p, q, i / n))[0], then=cones(body.between(p, q, (i + 1) / n))[0], grip=g, frames=9, damp=2.5, **kw)
            a, _ = cones(way[2])
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=70, damp=1.5, **wet, **kw)
        else:
            x = c.carry(*last)
            a, g = cones(way[2])
            x, v, f = sew.wear(c, x, None, None, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, **wet, **kw)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **wet, **kw)
        say('jacket', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x


# Bones. Limbs hang down their own -y and bend about x, a hand has its fingers
# along y and its back to z.

def frames():
    """bone -> its place and turn while she is draped"""
    j, f = body.joints(REST)
    out = {'trunk': (np.zeros(3), np.eye(3)), 'head': (np.zeros(3), np.eye(3))}
    for k in 'rl':
        s, e, w = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        x = unit(np.cross(e - s, w - e))
        for bone, a, b in (('upper_', s, e), ('fore_', e, w)):
            y = -unit(b - a)
            out[bone + k] = a, np.stack([x, y, np.cross(x, y)], 1)
        y = unit(w - e)
        z = unit(np.array([-1. if k == 'r' else 1., .25, .1]) - y * (np.array([-1. if k == 'r' else 1., .25, .1]) @ y))
        out['hand_' + k] = w + y * .010, np.stack([np.cross(y, z), y, z], 1)
        out['thigh_' + k], out['shin_' + k] = (j['hip_' + k], np.eye(3)), (j['knee_' + k], np.eye(3))
    return {k: out[k] for k in BONES}


def even(c, w, times):
    """bones share the cloth round a joint"""
    e = np.concatenate([c.face[:, [0, 1]], c.face[:, [1, 2]], c.face[:, [2, 0]]])
    a = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (c.n, c.n)).tocsr()
    a.data[:] = 1
    k = np.maximum(np.asarray(a.sum(1)).ravel(), 1)[:, None]
    for _ in range(times):
        w = .35 * w + .65 * (a @ w) / k
    return w


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def share(c, x):
    """how much of every particle of the jacket each bone carries"""
    j, _ = body.joints(REST)
    w = np.zeros((c.n, len(BONES)))
    who = c.name[c.first]
    at = c.uv[c.first]
    w[:, 0] = 1
    for k in 'rl':
        i = np.flatnonzero((who == 'sleeve_' + k) & (at[:, 1] > .030))
        s, e, h = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        past = (x[i] - e) @ unit(unit(e - s) + unit(h - e)) > 0
        w[i] = 0
        w[i, BONES.index('upper_' + k)] = ~past
        w[i, BONES.index('fore_' + k)] = past
    i = np.char.startswith(who, 'hood') & (x[:, 1] > j['nape'][1] + .050)
    w[i] = 0; w[i, 1] = 1
    w = even(c, w, round(40 * (.0125 / c.h) ** 2))
    skirt(w, x, .55)
    return w


def skirt(w, x, most):
    """below the hip the cloth goes with the legs"""
    j, _ = body.joints(REST)
    low = most * step(x[:, 1], j['hip_l'][1] - .02, j['hip_l'][1] - .24) * w[:, 0]
    left = step(x[:, 0], -.07, .07)
    w[:, 0] -= low
    w[:, BONES.index('thigh_l')] += low * left
    w[:, BONES.index('thigh_r')] += low * (1 - left)


def share_legs(c, x):
    j, _ = body.joints(REST)
    w = np.zeros((c.n, len(BONES)))
    who = c.name[c.first]
    for k in 'rl':
        i = np.char.endswith(who, k)
        up = x[:, 1] > j['hip_' + k][1] - .06
        low = x[:, 1] < j['knee_' + k][1]
        w[i & up, 0] = 1
        w[i & ~up & ~low, BONES.index('thigh_' + k)] = 1
        w[i & low, BONES.index('shin_' + k)] = 1
    return even(c, w, round(40 * (.0125 / c.h) ** 2))


# Things that are not cloth

def hand(k):
    """a glove that would hold something as thick as a broom, and where it is"""
    at, m = frames()['hand_' + k]
    shape = flesh.hand(GRIP, slim=1.16, cuff=.055)
    side = 1. if k == 'r' else -1.
    return (lambda q: shape(((q - at) @ m) * [side, 1, 1]) - .0012), at, m, shape.box


def boot(k):
    j, _ = body.joints(REST)
    a = j['ankle_' + k]
    toe = unit(np.asarray(REST['toe_' + k], float) * [1, 0, 1])

    def shape(p):
        foot = flesh.cone(p, a + [0, -.046, 0] + toe * .030, a + [0, -.056, 0] + toe * .150, .052, .047, ((0, 1, 0), .92))
        heel = flesh.cone(p, a + [0, -.055, 0] - toe * .030, a + [0, -.020, 0] - toe * .020, .046, .044)
        leg = flesh.cone(p, a + [0, -.010, 0], a + [0, .085, .010], .052, .056)
        d = flesh.blend(flesh.blend(foot, heel, .03), leg, .045)
        sole = np.maximum(np.minimum(foot, heel) - .005, p[..., 1] - .024)
        d = np.minimum(d, sole)
        return np.maximum(d, -p[..., 1])
    return shape, a + np.minimum(0, toe * .22) + [-.09, -.12, -.10], a + np.maximum(0, toe * .22) + [.09, .27, .10]


def hat(around=44, up=10):
    """a hard hat as a sheet of points: a dome with three ridges, a gutter at the rim and a peak in front. returns points and faces, and where it is hollow"""
    j, f = body.joints(REST)
    r = f['head'] @ turn(0, -5, 0)
    mid = j['atlas'] + f['head'] @ [0, .092, .006]
    a = np.linspace(0, 2 * np.pi, around, endpoint=False)
    sx, cz = np.sin(a), np.cos(a)
    rows = []
    oval = 1 / (np.abs(sx) ** 2.3 + np.abs(cz) ** 2.3) ** (1 / 2.3)
    ox, oz = .121 * oval * sx, .143 * oval * cz
    peak = .046 * np.clip(cz, 0, 1) ** 1.6 + .008
    # from under the rim, round its edge and over the dome
    for out, y in ((-.010, .006), (peak - .001, -.004 - peak * .22), (peak + .0006, -.001 - peak * .22), (peak - .002, .0025 - peak * .20), (peak * .45, .006 - peak * .05), (.0, .012)):
        d = np.hypot(ox, oz)
        rows.append(np.stack([ox * (1 + out / d), np.broadcast_to(y, a.shape), oz * (1 + out / d)], 1))
    for t in np.linspace(0, 1, up)[1:]:
        k = (1 - t ** 2.5) ** (1 / 2.1) if t < 1 else 0.
        y = .012 + .112 * t
        x, z = ox * k, oz * k
        ridge = .0075 * np.exp(-(x / .016) ** 4) + .0045 * np.exp(-((np.abs(x) - .046) / .009) ** 4)
        rows.append(np.stack([x, y + ridge * step(np.full_like(a, t), .30, .75), z], 1))
    p = np.concatenate(rows)
    n = len(rows)
    g = np.arange(n * around).reshape(n, around)
    q = np.roll(g, -1, 1)
    f_ = np.concatenate([np.stack([g[:-1], q[:-1], q[1:]], -1).reshape(-1, 3), np.stack([g[:-1], q[1:], g[1:]], -1).reshape(-1, 3)])
    keep = np.linalg.norm(np.cross(p[f_[:, 1]] - p[f_[:, 0]], p[f_[:, 2]] - p[f_[:, 0]]), axis=1) > 1e-9

    def press(x):
        """push what the hat sits on under its shell; returns the points and how far above the rim they are"""
        q = (x - mid) @ r
        t = np.clip((q[:, 1] - .012) / .112, 0, .98)
        k = (1 - t ** 2.5) ** (1 / 2.1)
        ang = np.arctan2(q[:, 0], q[:, 2])
        o = 1 / (np.abs(np.sin(ang)) ** 2.3 + np.abs(np.cos(ang)) ** 2.3) ** (1 / 2.3)
        most = np.hypot(.121 * o * np.sin(ang), .143 * o * np.cos(ang)) * k - .007
        d = np.hypot(q[:, 0], q[:, 2])
        near = step(q[:, 1], -.055, .004)           # it is squeezed from a hand's breadth below on
        s = np.where(d > most, 1 + (most / np.maximum(d, 1e-6) - 1) * near, 1)
        o = q * np.stack([s, np.ones_like(s), s], 1)
        o[:, 1] = np.minimum(o[:, 1], .10)
        return o @ r.T + mid, q[:, 1]
    return p @ r.T + mid, f_[keep], press


def belt(c, x, wide=.052, thick=.0045, around=64):
    """a leather belt drawn tight over the jacket: rings of points and faces, and a way to put things on it"""
    i = np.flatnonzero(np.isin(c.name, ['back', 'front_l', 'front_r']) & (np.abs(c.uv[:, 1] - BELT) < wide * .5))
    p = x[c.part[i]]
    mid = np.array([p[:, 0].mean(), 0, .5 * (p[:, 2].min() + p[:, 2].max())])
    a = np.linspace(0, 2 * np.pi, around, endpoint=False)
    ang = np.arctan2(p[:, 0] - mid[0], p[:, 2] - mid[2])
    rad = np.hypot(p[:, 0] - mid[0], p[:, 2] - mid[2])
    R, Y = np.empty(around), np.empty(around)
    for k in range(around):
        w = np.abs(np.angle(np.exp(1j * (ang - a[k]))))
        R[k] = np.quantile(rad[w < .16], .93)
        Y[k] = np.average(p[:, 1], weights=np.exp(-(w / .25) ** 2))
    for _ in range(3):              # leather goes straight from fold to fold
        R = np.maximum(R, .5 * (np.roll(R, 1) + np.roll(R, -1)))
    R += .002

    def place(ang, up=0., out=0.):
        r = np.interp(ang, np.r_[a, 2 * np.pi], np.r_[R, R[0]], period=2 * np.pi) + out
        y = np.interp(ang, np.r_[a, 2 * np.pi], np.r_[Y, Y[0]], period=2 * np.pi) + up
        return mid + np.stack([np.sin(ang) * r, y, np.cos(ang) * r], -1)
    h = wide * .5
    rows = [place(a, u, o) for u, o in ((-h, -.004), (-h, thick - .001), (-h + .003, thick), (h - .003, thick), (h, thick - .001), (h, -.004))]
    P = np.concatenate(rows)
    n = len(rows)
    g = np.arange(n * around).reshape(n, around)
    q = np.roll(g, -1, 1)
    f = np.concatenate([np.stack([g[:-1], q[:-1], q[1:]], -1).reshape(-1, 3), np.stack([g[:-1], q[1:], g[1:]], -1).reshape(-1, 3)])
    return P, f, place


def box(p, c, half, turn_, round_):
    q = np.abs((p - c) @ turn_) - (np.asarray(half) - round_)
    return np.minimum(q.max(-1), 0) + np.linalg.norm(np.maximum(q, 0), axis=-1) - round_


def tools(place):
    """what hangs on the belt: a leather pouch, a hammer loop with a wrench, and the test set. name -> distance, box, tint"""
    out = {}

    def on(ang, down):
        at = place(np.array(ang), -down)
        z = unit(np.array([np.sin(ang), 0, np.cos(ang)]))
        return at, np.stack([np.cross([0, 1., 0], z), [0, 1., 0], z], 1)
    at, m = on(np.radians(-118.), .060)
    c = at + m[:, 2] * .034
    pouch = lambda p, c=c, m=m: flesh.blend(box(p, c, (.062, .088, .030), m, .014), box(p, c + m[:, 1] * .045 + m[:, 2] * .018, (.066, .040, .018), m, .008), .004)
    out['pouch'] = pouch, c - .13, c + .13, (.24, .165, .11)
    buckle, mb = on(0., 0.)
    d = lambda p: np.maximum(box(p, buckle + mb[:, 2] * .008, (.034, .030, .004), mb, .003), -box(p, buckle + mb[:, 2] * .008, (.024, .020, .02), mb, .003))
    out['buckle'] = d, buckle - .05, buckle + .05, (.56, .53, .44)
    at, m = on(np.radians(140.), .115)
    c = at + m[:, 2] * .050
    set_ = flesh.receiver(c + m @ [.012, .076, 0], c + m @ [-.012, -.070, 0], -m[:, 2], 1.5)
    hook = lambda p, at=at, c=c, m=m: flesh.cone(p, at + m @ [.004, .125, .006], c + m @ [.010, .074, .012], .006, .006)
    out['test set'] = (lambda p: np.minimum(set_(p), hook(p))), c - .17, c + .17, (.115, .12, .135)
    return out
