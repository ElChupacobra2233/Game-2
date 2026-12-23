"""Six people and a few more as skeletons under rounded cones.

Metres, y up, +z the way the person looks, +x the person's left. Only cloth ever
touches these shapes, so there are no hands and no faces, only the weight and the
size of somebody. The bones and their order come from tools/storm/figure/body.py;
here every person has a stature and a girth of their own.
"""
import numpy as np

# What a grown man of 1.785 m is made of.
TALL = 1.785
HIP = np.array([.088, -.052, .004])         # from the middle of the pelvis
THIGH, SHIN, FOOT = .428, .398, .105
LOIN, RIBS, NAPE, NECK = .100, .165, .250, .112
SHOULDER = np.array([.176, .182, -.012])    # from the middle of the ribs
UPPER, FORE = .300, .258


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def turn(yaw=0., pitch=0., roll=0.):
    """yaw to the left, pitch forward, roll to the left, in degrees"""
    a, b, c = np.radians([yaw, pitch, -roll])
    y = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    p = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    r = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return y @ p @ r


def bow(a, b, first, second, pole):
    """the joint between two bones that reach from a to b"""
    d = b - a
    l = min(np.linalg.norm(d), (first + second) * .9995)
    d = unit(d)
    along = (first ** 2 - second ** 2 + l * l) / (2 * l)
    side = unit(np.asarray(pole, float) - d * (d @ np.asarray(pole, float)))
    return a + d * along + side * np.sqrt(max(first ** 2 - along ** 2, 0.))


class Build:
    """tall in metres. The rest are factors on what a grown man of that size has: legs and
    trunk in length, wide the shoulders, chest belly seat limbs in girth, head in size."""

    def __init__(s, tall, legs=1., trunk=1., wide=1., chest=1., belly=1., seat=1., limbs=1., head=1., neck=1., cap=False):
        s.k = tall / TALL
        s.tall, s.legs, s.trunk, s.wide, s.chest, s.belly, s.seat, s.limbs, s.cap = tall, legs, trunk, wide, chest, belly, seat, limbs, cap
        s.head = head           # against a grown man's, not against the stature
        s.neck = neck
        s.thigh, s.shin, s.foot = THIGH * s.k * legs, SHIN * s.k * legs, FOOT * s.k
        s.upper, s.fore = UPPER * s.k, FORE * s.k


PEOPLE = {
    # a boy of seven
    'owen': Build(1.22, legs=.93, trunk=1.0, wide=.96, chest=.94, belly=.98, seat=.92, limbs=.88, head=.93, neck=.80),
    # eighty-one, small, a bent back
    'alice': Build(1.52, legs=.98, trunk=.95, wide=.90, chest=.90, belly=1.02, seat=1.00, limbs=.80, head=.95, neck=.9),
    # old and round
    'ora': Build(1.58, legs=.96, trunk=.98, wide=1.02, chest=1.22, belly=1.42, seat=1.32, limbs=1.16, head=.98, neck=1.),
    # tall, thin, old
    'sol': Build(1.87, legs=1.03, trunk=.99, wide=.95, chest=.86, belly=.84, seat=.84, limbs=.80, head=1.0, neck=1.),
    # big
    'dell': Build(1.91, legs=.99, trunk=1.02, wide=1.13, chest=1.26, belly=1.36, seat=1.20, limbs=1.22, head=1.04, neck=1.1),
    # old, of ordinary size, a cap
    'lyle': Build(1.73, legs=.98, trunk=.98, wide=.97, chest=.98, belly=1.08, seat=.98, limbs=.90, head=1.0, neck=1., cap=True),
    # an old man who cannot get his breath
    'amos': Build(1.75, legs=1., trunk=.98, wide=.95, chest=.98, belly=.95, seat=.88, limbs=.80, head=1.0, neck=1.),
    # the woman in the cardigan
    'woman': Build(1.66, legs=.99, trunk=.98, wide=.92, chest=.93, belly=1.06, seat=1.10, limbs=.90, head=.96, neck=.88),
}

# Arms out, feet apart, as a coat is put on.
STAND = dict(pelvis=(0., .975, 0.), hips=(0., 0., 0.), loin=(0., 0., 0.), ribs=(0., 0., 0.), neck=(0., 0., 0.), head=(0., 0., 0.),
             shrug_l=(0., 0., 0.), shrug_r=(0., 0., 0.), arm_l=(.16, -.98, .03), arm_r=(-.16, -.98, .03), fore_l=(.05, -.96, .22), fore_r=(-.05, -.96, .22),
             foot_l=(.105, .105, 0.), foot_r=(-.105, .105, 0.), toe_l=(.12, 0., 1.), toe_r=(-.12, 0., 1.), knee_l=(.1, 0., 1.), knee_r=(-.1, 0., 1.))
WAYS = ('arm_', 'fore', 'hand', 'toe_', 'knee')


def between(a, b, t):
    out = {}
    for k in a:
        p, q = np.asarray(a[k], float), np.asarray(b.get(k, a[k]), float)
        m = p + (q - p) * t
        out[k] = unit(m) if k[:4] in WAYS else m
    return out


def joints(b, p):
    """every joint of a pose and the frame of the bones between them. Points of a pose
    are metres, everything else follows the size of the person"""
    j, f, k, t = {}, {}, b.k, b.k * b.trunk
    pelvis = np.asarray(p['pelvis'], float)
    f['pelvis'] = turn(*p['hips'])
    j['pelvis'] = pelvis
    j['loin'] = pelvis + f['pelvis'] @ np.array([0, LOIN, -.004]) * t
    f['loin'] = f['pelvis'] @ turn(*p['loin'])
    j['ribs'] = j['loin'] + f['loin'] @ np.array([0, RIBS, -.010]) * t
    f['ribs'] = f['loin'] @ turn(*p['ribs'])
    j['nape'] = j['ribs'] + f['ribs'] @ np.array([0, NAPE, -.030]) * t
    f['neck'] = f['ribs'] @ turn(*p['neck'])
    j['atlas'] = j['nape'] + f['neck'] @ np.array([0, NECK * k, .026 * k])
    f['head'] = f['neck'] @ turn(*p['head'])
    for s, side in ((1, 'l'), (-1, 'r')):
        m = np.array([s, 1, 1.])
        j['shoulder_' + side] = j['ribs'] + f['ribs'] @ ((SHOULDER * [b.wide, 1, 1] + np.asarray(p['shrug_' + side])) * m) * t
        if 'grip_' + side in p:             # the arm goes where the hand is
            a, w = j['shoulder_' + side], np.asarray(p['grip_' + side], float)
            e = bow(a, w, b.upper, b.fore, np.asarray(p.get('pole_' + side, (s * .7, -.8, -.3)), float))
            j['elbow_' + side], j['wrist_' + side] = e, e + unit(w - e) * b.fore
        else:
            j['elbow_' + side] = j['shoulder_' + side] + unit(p['arm_' + side]) * b.upper
            j['wrist_' + side] = j['elbow_' + side] + unit(p['fore_' + side]) * b.fore
        j['hip_' + side] = pelvis + f['pelvis'] @ (HIP * m * [b.seat ** .5, 1, 1]) * k
        if 'thigh_' + side in p:            # by the way the bones go, for whoever lies
            j['knee_' + side] = j['hip_' + side] + unit(p['thigh_' + side]) * b.thigh
            j['ankle_' + side] = j['knee_' + side] + unit(p['shin_' + side]) * b.shin
            continue
        j['ankle_' + side] = np.asarray(p['foot_' + side], float)
        j['knee_' + side] = bow(j['hip_' + side], j['ankle_' + side], b.thigh, b.shin, p['knee_' + side])
        # what cannot be reached is not reached
        j['ankle_' + side] = j['knee_' + side] + unit(j['ankle_' + side] - j['knee_' + side]) * b.shin
    return j, f


def cones(b, p, pad=.012, hands=True, shoes=True):
    """rows of two ends and two radii, and how much each of them holds the cloth. pad: what
    is worn under the outer cloth"""
    j, f = joints(b, p)
    k, t = b.k, b.k * b.trunk
    out, grip = [], []

    def put(a, c, ra, rb, g=1.):
        out.append([*a, *c, ra, rb]); grip.append(g)

    def on(bone, a, c, ra, rb, girth=1., g=1., extra=pad, size=None):
        """girth: thicker, and as much farther out as the flesh is"""
        at = j[bone]
        m = f[{'nape': 'neck', 'atlas': 'head'}.get(bone, bone)]
        size = t if size is None else size
        a, c = np.asarray(a, float) * [girth, 1, girth], np.asarray(c, float) * [girth, 1, girth]
        put(at + m @ a * size, at + m @ c * size, ra * size * girth ** .75 + extra, rb * size * girth ** .75 + extra, g)
    on('pelvis', (-.074, .0, -.010), (.074, .0, -.010), .104, .104, b.seat)
    on('loin', (-.046, -.02, .004), (.046, -.02, .004), .103, .103, b.belly)
    on('loin', (-.050, .08, .004), (.050, .08, .004), .102, .102, b.belly)
    if b.belly > 1.15:                      # what lies in the lap
        on('loin', (-.05, .005, .050), (.05, .005, .050), .098, .098, b.belly)
    for s in (1, -1):
        on('pelvis', (s * .070, -.055, -.050), (s * .078, -.10, -.032), .083, .072, b.seat)
        on('ribs', (s * .058, -.02, .006), (s * .066, .115, -.002), .104, .098, b.chest)
        on('ribs', (s * .062, .115, .038), (s * .108 * b.wide, .172, .012), .073, .054, b.chest ** .5)
        on('ribs', (s * .064, .02, -.042), (s * .072, .130, -.052), .068, .066, b.chest ** .7)
        on('ribs', (s * .020, .212, -.022), (s * .150 * b.wide, .196, -.016), .054, .050, 1., 1.3)
        on('ribs', (s * .028, .276, -.030), (s * .140 * b.wide, .214, -.020), .040, .033, 1., 1.3)
    n = b.neck
    put(j['nape'] + f['neck'] @ np.array([0, -.02, .008]) * k, j['atlas'], .058 * k * n + pad * .4, .054 * k * n + pad * .4)
    h = b.head
    on('atlas', (0, .085, -.018), (0, .100, .028), .088, .080, 1., .9, .004, h)
    on('atlas', (0, .022, .046), (0, -.012, .074), .050, .030, 1., .9, 0., h)
    if b.cap:                               # a cap with a stiff peak, worn low
        on('atlas', (0, .112, -.020), (0, .122, .034), .087, .078, 1., 1.2, .008, h)
        for x in (-.055, 0., .055):
            on('atlas', (x, .092, .090), (x * .9, .070, .172 - abs(x) * .55), .010, .007, 1., 1.2, .003, h)
    r = k * b.limbs
    for s, side in ((1, 'l'), (-1, 'r')):
        a, m, c = j['shoulder_' + side], j['elbow_' + side], j['wrist_' + side]
        crook = unit(unit(a - m) + unit(c - m) + 1e-6)
        bent = np.clip((unit(a - m) @ unit(c - m) + .1) / .8, 0, 1)
        m = m - crook * .010 * bent
        slack = 1 - .30 * bent
        put(a, a + (m - a) * .4, .058 * r + pad, (.049 * r + pad) * (1 - .12 * bent))
        put(a + (m - a) * .4, m, (.049 * r + pad) * (1 - .12 * bent), (.041 * r + pad) * slack)
        put(m, m + (c - m) * .28, (.041 * r + pad) * slack, (.043 * r + pad) * (1 - .2 * bent))
        put(m + (c - m) * .28, c, (.043 * r + pad) * (1 - .2 * bent), .029 * r + pad * .6)
        if hands:                           # a loose fist, for the cloth only
            d = unit(p.get('hand_' + side, c - m))
            put(c, c + d * .075 * k, .030 * k ** .8, .036 * k ** .8, .8)
        a, m, c = j['hip_' + side], j['knee_' + side], j['ankle_' + side]
        q = r * (1. if b.seat < 1.1 else b.seat ** .5)
        put(a, a + (m - a) * .5, .086 * q + pad, .074 * q + pad)
        put(a + (m - a) * .5, m, .074 * q + pad, .056 * r + pad)
        put(m, m + (c - m) * .3 + unit(c - m) * 0, .055 * r + pad, .058 * r + pad)
        put(m + (c - m) * .3, c, .058 * r + pad, .040 * r + pad)
        if shoes:
            way = np.asarray(p['toe_' + side], float)
            toe = unit(way if way[1] else way * [1, 0, 1])
            down = p.get('sole_' + side)
            down = unit(down) if down is not None else np.array([0, -1., 0])
            put(c + down * .050 * k - toe * .035 * k, c + down * .066 * k + toe * .150 * k, .046 * k, .034 * k)
    return np.array(out), np.array(grip)


# Poses -----------------------------------------------------------------------

def sitting(b, seat=.45, lean=0., bent=8., drop=26., tilt=0., look=0., hands='breast', apart=.10, out=.0, back=0., side=0.):
    """upright on something `seat` high. The origin is on the floor under the middle of the pelvis.
    lean: the trunk forward from the hips, bent: the round back, drop: the head down, tilt: to its left side,
    look: the head turned to the left, side: the trunk to the left, apart: half the way between the knees,
    out: how far the feet are ahead of the knees"""
    k = b.k
    y = seat + (.104 * b.seat ** .75) * k * b.trunk * .82 + .012
    p = dict(STAND, pelvis=(0., y, back), hips=(0., -8. + lean * .3, side * .3), loin=(0., 6. + lean * .3 + bent * .3, side * .3), ribs=(0., bent * .7 + lean * .4, side * .4),
             neck=(look * .4, drop * .45, tilt * .4), head=(look * .6, drop * .55, tilt * .6))
    j, _ = joints(b, p)
    foot = b.foot * .92
    knee = np.sqrt(max(b.thigh ** 2 - (max(y - .052 * k, 0) - (foot + b.shin * .985)) ** 2, .01))
    for s, side_ in ((1, 'l'), (-1, 'r')):
        p['foot_' + side_] = (s * (apart * .9 + .02), foot, back + min(knee, b.thigh) + out)
        p['knee_' + side_] = (s * .16, .9, .6)
        p['toe_' + side_] = (s * .16, 0., 1.)
    hold(b, p, hands)
    return p


def on_floor(b, up=.62, lean=6., bent=22., drop=30., tilt=0., look=0., side=0., hands='knees'):
    """on the floor with the back to a wall and the knees drawn up. up: how near the feet are, 0 far 1 near"""
    k = b.k
    y = (.104 * b.seat ** .75) * k * b.trunk + .012
    p = dict(STAND, pelvis=(0., y, 0.), hips=(0., -16. + lean * .3, side * .3), loin=(0., 8. + lean * .3 + bent * .3, side * .3), ribs=(0., bent * .7 + lean * .4, side * .4),
             neck=(look * .4, drop * .45, tilt * .4), head=(look * .6, drop * .55, tilt * .6))
    reach = (b.thigh + b.shin) * (.86 - .36 * up)
    for s, side_ in ((1, 'l'), (-1, 'r')):
        p['foot_' + side_] = (s * .10 * k, b.foot * .9, reach)
        p['knee_' + side_] = (s * .10, 1., .2)
        p['toe_' + side_] = (s * .15, 0., 1.)
    hold(b, p, hands)
    return p


def hold(b, p, hands):
    """where the hands are, under the cloth"""
    j, f = joints(b, p)
    k = b.k
    r, m = j['ribs'], f['ribs']
    for s, side in ((1, 'l'), (-1, 'r')):
        if hands == 'breast':               # they hold the blanket shut
            p['grip_' + side] = r + m @ np.array([s * .045, .085 + s * .018, .185 + .02 * b.belly]) * k
            p['pole_' + side] = (s * .85, -.9, -.15)
        elif hands == 'lap':
            q = (j['hip_l'] + j['hip_r']) * .5
            p['grip_' + side] = q + np.array([s * .05, .13 * b.limbs + .03, .24 + .05 * b.belly]) * k
            p['pole_' + side] = (s * .9, -.5, -.5)
        elif hands == 'knees':              # arms round the shins
            q = (j['knee_l'] + j['knee_r']) * .5
            p['grip_' + side] = q + np.array([s * .05, -.10, .10]) * k
            p['pole_' + side] = (s * .9, -.5, -.2)
        elif hands == 'thighs':             # elbows on the thighs
            q = (j['knee_l'] + j['knee_r']) * .5
            p['grip_' + side] = q + np.array([s * .035, .10, -.02]) * k
            p['pole_' + side] = (s * .9, -.7, -.3)
        p['hand_' + side] = unit(m @ np.array([-s * .75, .35, .35]))


LAID = np.array([[0., 1., 0.], [-1., 0., 0.], [0., 0., 1.]])        # stands up and is laid on the left side, the head to +x


def lying(b, knees=62., bend=78., drop=22., curl=26., top=8., sink=.045, roll=6.):
    """on the left side, turned to +z, the head to +x. The origin is on the mattress, under the hip.
    knees: how far the thighs are drawn up, bend: the knees, top: how much farther the upper leg has come,
    sink: how deep the mattress gives, roll: how far the upper shoulder has fallen forward"""
    p = dict(STAND, pelvis=(0., 0., 0.), hips=(0., -curl * .2, 0.), loin=(0., curl * .45, 3.), ribs=(roll, curl * .55, 4.), neck=(0., drop * .5, 5.), head=(0., drop * .5, 7.))
    for s, side, more in ((1, 'l', 0.), (-1, 'r', top)):
        a, c = np.radians(knees + more), np.radians(knees + more - bend - more * .3)
        p['thigh_' + side] = (-s * .06 + (s < 0) * .10, -np.cos(a), np.sin(a))
        p['shin_' + side] = ((s < 0) * .10, -np.cos(c), np.sin(c))
        p['toe_' + side] = (0., -.75, .65)
        p['sole_' + side] = (0., -.65, -.75)
    j, f = joints(b, p)
    k = b.k
    for s, side in ((1, 'l'), (-1, 'r')):       # both hands before the breast
        p['grip_' + side] = j['ribs'] + f['ribs'] @ np.array([s * .05, .15, .24 + .03 * b.belly]) * k
        p['pole_' + side] = (s * .3, -1., .1)
    return p


def laid(b, p, sink=.045, **kw):
    """the cones of somebody who lies, on a mattress at y = 0"""
    c, g = cones(b, p, **kw)
    a, e = c[:, :3] @ LAID.T, c[:, 3:6] @ LAID.T
    low = np.minimum(a[:, 1] - c[:, 6], e[:, 1] - c[:, 7])
    lift = -np.quantile(low, .06) - sink
    a[:, 1] += lift; e[:, 1] += lift
    return np.c_[a, e, c[:, 6:]], g


def standing(b, **more):
    """on both feet. The origin is between them on the ground"""
    p = dict(STAND)
    y = b.foot + b.shin * .992 + b.thigh * .992 + .052 * b.k
    p.update(pelvis=(0., y, 0.), foot_l=(.105 * b.k, b.foot, 0.), foot_r=(-.105 * b.k, b.foot, 0.))
    p.update(more)
    return p


if __name__ == '__main__':
    for n, b in PEOPLE.items():
        c, _ = cones(b, standing(b))
        lo = np.minimum(c[:, :3] - c[:, 6:7], c[:, 3:6] - c[:, 7:8]).min(0)
        hi = np.maximum(c[:, :3] + c[:, 6:7], c[:, 3:6] + c[:, 7:8]).max(0)
        s, _ = cones(b, sitting(b))
        d, _ = laid(b, lying(b))
        up = np.maximum(d[:, 1] + d[:, 6], d[:, 4] + d[:, 7]).max().round(3)
        print(n, 'stands', (hi - lo).round(3), 'sits', np.maximum(s[:, 1] + s[:, 6], s[:, 4] + s[:, 7]).max().round(3), 'lies', up, np.minimum(d[:, 0], d[:, 3]).min().round(3), np.maximum(d[:, 0], d[:, 3]).max().round(3))
