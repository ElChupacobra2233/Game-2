"""An adult of ordinary build as a skeleton under rounded cones.

Metres, y up from the ground, +z the way the feet point, +x the person's left.
Only cloth ever touches these shapes. A pose is a set of numbers, so the way
from one to the next is a straight line between them.
"""
import numpy as np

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


# Arms out, feet apart, as a coat is put on.
SPREAD = dict(pelvis=(0., .975, 0.), hips=(0., 0., 0.), loin=(0., 0., 0.), ribs=(0., 0., 0.), neck=(0., 0., 0.), head=(0., 0., 0.),
              shrug_l=(0., 0., 0.), shrug_r=(0., 0., 0.), arm_l=(.74, -.67, .02), arm_r=(-.74, -.67, .02), fore_l=(.70, -.70, .14), fore_r=(-.70, -.70, .14),
              foot_l=(.105, .105, 0.), foot_r=(-.105, .105, 0.), toe_l=(.12, 0., 1.), toe_r=(-.12, 0., 1.), knee_l=(.1, 0., 1.), knee_r=(-.1, 0., 1.))


def between(a, b, t):
    out = {}
    for k in a:
        p, q = np.asarray(a[k], float), np.asarray(b.get(k, a[k]), float)
        m = p + (q - p) * t
        out[k] = unit(m) if k[:4] in ('arm_', 'fore', 'hand', 'toe_', 'knee') else m
    return out


def joints(p):
    """every joint of a pose and the frame of the bones between them"""
    j, f = {}, {}
    pelvis = np.asarray(p['pelvis'], float)
    f['pelvis'] = turn(*p['hips'])
    j['pelvis'] = pelvis
    j['loin'] = pelvis + f['pelvis'] @ [0, LOIN, -.004]
    f['loin'] = f['pelvis'] @ turn(*p['loin'])
    j['ribs'] = j['loin'] + f['loin'] @ [0, RIBS, -.010]
    f['ribs'] = f['loin'] @ turn(*p['ribs'])
    j['nape'] = j['ribs'] + f['ribs'] @ [0, NAPE, -.030]
    f['neck'] = f['ribs'] @ turn(*p['neck'])
    j['atlas'] = j['nape'] + f['neck'] @ [0, NECK, .026]
    f['head'] = f['neck'] @ turn(*p['head'])
    for s, side in ((1, 'l'), (-1, 'r')):
        m = np.array([s, 1, 1.])
        j['shoulder_' + side] = j['ribs'] + f['ribs'] @ (SHOULDER * m + np.asarray(p['shrug_' + side]) * m)
        j['elbow_' + side] = j['shoulder_' + side] + unit(p['arm_' + side]) * UPPER
        j['wrist_' + side] = j['elbow_' + side] + unit(p['fore_' + side]) * FORE
        j['hip_' + side] = pelvis + f['pelvis'] @ (HIP * m)
        j['ankle_' + side] = np.asarray(p['foot_' + side], float)
        j['knee_' + side] = bow(j['hip_' + side], j['ankle_' + side], THIGH, SHIN, p['knee_' + side])
    return j, f


def cones(p, pad=.008, hands=True, wade=False):
    """rows of two ends and two radii, and how much each of them holds the cloth"""
    j, f = joints(p)
    out, grip = [], []

    def put(a, b, ra, rb, g=1.):
        out.append([*a, *b, ra, rb]); grip.append(g)

    def on(bone, a, b, ra, rb, g=1., extra=pad):
        put(j[bone] + f[{'nape': 'neck', 'atlas': 'head'}.get(bone, bone)] @ np.asarray(a, float),
            j[bone] + f[{'nape': 'neck', 'atlas': 'head'}.get(bone, bone)] @ np.asarray(b, float), ra + extra, rb + extra, g)
    on('pelvis', (-.074, .0, -.010), (.074, .0, -.010), .104, .104)
    on('loin', (-.046, -.02, .004), (.046, -.02, .004), .103, .103)
    on('loin', (-.050, .08, .004), (.050, .08, .004), .102, .102)
    for s in (1, -1):
        on('pelvis', (s * .070, -.055, -.050), (s * .078, -.10, -.032), .083, .072)
        on('ribs', (s * .058, -.02, .006), (s * .066, .115, -.002), .104, .098)
        on('ribs', (s * .062, .115, .038), (s * .108, .172, .012), .073, .054)
        on('ribs', (s * .064, .02, -.042), (s * .072, .130, -.052), .068, .066)
        on('ribs', (s * .020, .212, -.022), (s * .150, .196, -.016), .054, .050, 1.3)
        on('ribs', (s * .028, .276, -.030), (s * .140, .214, -.020), .040, .033, 1.3)
    put(j['nape'] + f['neck'] @ [0, -.02, .008], j['atlas'], .058, .054)
    on('atlas', (0, .085, -.018), (0, .100, .028), .088, .080, .9, 0.)
    on('atlas', (0, .022, .046), (0, -.012, .074), .050, .030, .9, 0.)
    for s, side in ((1, 'l'), (-1, 'r')):
        a, b, c = j['shoulder_' + side], j['elbow_' + side], j['wrist_' + side]
        # flesh gives way in the crook of a bent arm, where a sleeve has to find room
        crook = unit(unit(a - b) + unit(c - b) + 1e-6)
        bent = np.clip((unit(a - b) @ unit(c - b) + .1) / .8, 0, 1)
        b = b - crook * .010 * bent
        slack = 1 - .30 * bent
        put(a, a + (b - a) * .4, .058 + pad, (.049 + pad) * (1 - .12 * bent))
        put(a + (b - a) * .4, b, (.049 + pad) * (1 - .12 * bent), (.041 + pad) * slack)
        put(b, b + (c - b) * .28, (.041 + pad) * slack, (.043 + pad) * (1 - .2 * bent))
        put(b + (c - b) * .28, c, (.043 + pad) * (1 - .2 * bent), .029 + pad * .6)
        if hands:
            d = unit(p.get('hand_' + side, c - b))
            put(c, c + d * .085, .028, .034, .5)
        a, b, c = j['hip_' + side], j['knee_' + side], j['ankle_' + side]
        put(a, a + (b - a) * .5, .086 + pad, .074 + pad)
        put(a + (b - a) * .5, b, .074 + pad, .056 + pad)
        put(b, b + (c - b) * .3 + [0, 0, -.010], .055 + pad, .058 + pad)
        put(b + (c - b) * .3 + [0, 0, -.010], c, .058 + pad, .040 + pad)
        toe = unit(np.asarray(p['toe_' + side], float) * [1, 0, 1])
        put(c + [0, -.045, 0] - toe * .035, c + [0, -.062, 0] + toe * .150, .046, .034)
        if wade:                    # a rubber boot to under the knee
            put(c + (b - c) * .05, c + (b - c) * .72, .060, .068, .5)
    return np.array(out), np.array(grip)


def brim(p, size=1., wide=.086, high=.114, at=(0., .074, .100), lean=.014, wire=.009, open_=126., n=12):
    """The edge of a storm hood has a wire in it. It stands off the brow and the cheeks and leaves the front open."""
    j, f = joints(p)
    a = np.radians(np.linspace(-open_, open_, n + 1))
    q = np.stack([np.sin(a) * wide * size, np.cos(a) * high * size, np.cos(a) * lean - .05 * (1 - size)], 1) + at
    q = j['atlas'] + q @ f['head'].T
    return np.c_[q[:-1], q[1:], np.full((n, 2), wire)]


def reach(p, side, grip, pole, hand=.090):
    """turn an arm so that the middle of its straight hand comes to a point"""
    j, _ = joints(p)
    a, w = j['shoulder_' + side], np.asarray(grip, float)
    e = bow(a, w, UPPER, FORE + hand, pole)
    return dict(p, **{'arm_' + side: unit(e - a), 'fore_' + side: unit(w - e)})
