"""A child's hands out of the one hand that all hands of this game come from (tools/desk/skin_source.npz, MakeHuman, CC0):
made seven years old, bent until every finger lies on what it holds, thinned out. ears.py lays two of them on a hood.

Hand space, as in tools/desk: a right hand, x from the wrist to the fingertips, y out of its back, z towards the
little finger, millimetres.
"""
import sys
from pathlib import Path
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/desk"))
import skin_build, skin_lean, skin_model
from skin_hand import DIGITS, SCALE, ramp, unit
from skin_pose import Pose, Skin, normals, stiffness

LONG = 129.            # millimetres from the wrist to the longest fingertip, at seven


def young(p, f):
    """the hand at rest as a child has it, still at a man's size: fingers fuller and a little shorter,
    no cords and hollows on its back. In millimetres as rest() gives them"""
    q = p / SCALE
    who, s, y, z = skin_lean.nearest(p)
    m = stiffness(f, len(q))
    rim = np.zeros(len(q), bool)            # the open end at the wrist stays where it is
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    u, k = np.unique(e, axis=0, return_counts=True); rim[u[k == 1]] = True
    hold = ramp(-52., -30., q[:, 0]) * ~rim
    soft = q.copy()
    for _ in range(60): soft = soft + (.6 * hold)[:, None] * (m @ soft)
    # The back of the hand is a small cushion. The ends of the fingers keep their form and their nails.
    along = np.where(who < 4, s, s - 30.)
    own = ramp(18., 46., along)
    move = (soft - q) * (1. - (.12 + .88 * own))[:, None]
    for i, d in enumerate(DIGITS):
        at = who == i
        a, u, w = d.local(q[at])
        t = a / d.length
        root = ramp(-.02, .22, t)
        fat = (.21 if i < 4 else .15) * root * (1. - .45 * ramp(.72, 1.02, t))
        pad = (1.6 * np.exp(-((t - .24) / .12) ** 2) + 1.2 * np.exp(-((t - .60) / .09) ** 2) + .8 * np.exp(-((t - .88) / .08) ** 2)) * root
        down = np.clip(-u / 7., 0, 1)
        move[at] += (u * fat * .92 - pad * down)[:, None] * d.d + (w * fat)[:, None] * d.b
        move[at] -= (np.clip(a, 0, None) * (.095 if i < 4 else .06) * root)[:, None] * d.a       # shorter against the palm
    x, yy, zz = q.T
    palm = ramp(2., 24., x) * ramp(98., 70., x)            # the palm is deep and round
    move[:, 1] += palm * (1.6 * np.clip(yy / 10., 0, 1) - 3.2 * np.clip(-yy / 12., 0, 1))
    # What two fingers do to the skin between them passes from one to the other.
    web = np.maximum(ramp(40., 22., along), .10)
    for _ in range(40): move = move + (.7 * web)[:, None] * (m @ move)
    return (q + move) * SCALE


def tint(rest, v, n):
    """how much more red, and how much paler, each point is than plain skin: rosy ends and knuckles, pale nails"""
    who, s, y, z = skin_lean.nearest(rest['p'])
    long = np.array([d.length for d in DIGITS])[who]
    j = np.array([d.joints[:3] for d in DIGITS])[who]
    back = ramp(-2., 5., y)
    red = .75 * ramp(.74, .97, s / long)
    for k in range(3): red = np.maximum(red, (.75 if k == 0 else .6) * back * np.exp(-((s - j[:, k]) / 6.5) ** 2) * np.exp(-(z / 9.) ** 2))
    return np.clip(red, 0, 1), skin_build.by_nails(rest['p'])


class Surface:
    """how far a point is from a hanging cloth, smoothly. Positive outside"""
    def __init__(self, q, n, wide=.009):
        self.q, self.n, self.t, self.w = q, n, cKDTree(q), wide
    def far(self, p):
        d, i = self.t.query(p, k=14)
        w = np.exp(-(d - d[:, :1]) / self.w * 1.5) + 1e-6; w /= w.sum(1, keepdims=True)
        return (w * ((p[:, None] - self.q[i]) * self.n[i]).sum(2)).sum(1)
    def out(self, p):
        d, i = self.t.query(p, k=40); w = np.exp(-(d / .02) ** 2) + 1e-6
        return unit((w[..., None] * self.n[i]).sum(1))

SPREAD = (-9., -2., 6., 15.)

def lay(q, n, hood, j, f, say=print, press=.0040, ear=dict(l=(.098, .046, -.008), r=(.092, .046, -.032)), way=dict(l=(-.10, .50, -.86), r=(-.24, .52, -.82)), sides='lr'):
    """q, n: points and outward normals of the coat, hood: which of them are the hood's"""
    if not (skin_model.CACHE/'lean.npz').exists(): skin_model.build()
    rest = skin_model.rest(); P, F = rest['p'], rest['f']
    who, s, y, z = skin_lean.nearest(P)
    k = LONG / 189. * .001
    child = young(P, F) / SCALE
    part = skin_build.webbing(P, F)
    pick = np.arange(0, len(P), 9)
    few = Skin(P[pick]); few.part = part[pick]; few.p = child[pick]
    where = who[pick]; along = s[pick] / np.array([d.length for d in DIGITS])[where]; under = y[pick] < -1.5
    H = f['head']; at = j['atlas']; hull = Surface(q[hood], n[hood])
    out = []
    for side in sides:
        m = 1 if side == 'l' else -1
        d0 = H @ unit(np.array(way[side]) * [m, 1, 1]); ear_ = at + H @ (np.array(ear[side]) * [m, 1, 1])
        up0 = hull.out(ear_[None])[0]
        def frame(turns):
            """d along the hand, u out of its back, w to the little finger"""
            u = unit(up0 - d0 * (up0 @ d0)); w = np.cross(d0, u) * (-m)       # a left hand is a right one in the mirror
            a, b = np.radians(turns[:2])
            d = d0 * np.cos(a) + u * np.sin(a); u = u * np.cos(a) - d0 * np.sin(a)
            u2 = u * np.cos(b) + w * np.sin(b); w = w * np.cos(b) - u * np.sin(b)
            return d, u2, w
        def put(v, turns, off):
            d, u, w = frame(turns)
            o = ear_ + up0 * off - d * .046
            return o + k * (v[:, :1] * d + v[:, 1:2] * u + v[:, 2:] * w)
        def pose(x):
            fingers = [(x[3 + 3 * i], SPREAD[i], 0., x[4 + 3 * i], x[5 + 3 * i]) for i in range(4)]
            return Pose(fingers, (x[15], x[16], 0., x[17], x[18]), 5.)
        base = np.array([0., 0., .012] + [10., 18., 10.] * 4 + [16., -6., 14., 12.])
        size = np.array([8., 8., .004] + [14., 16., 12.] * 4 + [14., 10., 12., 12.])
        def miss(t):
            x = base + t * size
            v = put(few.bend(pose(x)), x[:2], x[2]); e = []
            far = hull.far(v)
            for i in range(4):
                for lo, hi, w in ((.18, .36, .7), (.50, .70, 1.), (.84, .97, 1.4)):
                    g = far[(where == i) & under & (along > lo) & (along < hi)]
                    e.append(w * (np.sort(g)[:4].mean() + press) / .0016)
            for lo, hi, w in ((.62, .78, .7), (.88, .98, 1.2)):
                g = far[(where == 4) & (along > lo) & (along < hi)]
                e.append(w * (np.sort(g)[:4].mean() + press) / .0016)
            g = far[(P[pick][:, 0] > 14.) & (P[pick][:, 0] < 70.) & under & (where < 4)]
            e += [1.2 * (np.sort(g)[:10].mean() + press) / .0016]
            # Nowhere deeper than the cloth can give.
            e.append(np.sqrt(np.mean(np.minimum(far + .005, 0.) ** 2)) / .0006)
            return np.concatenate([e, .55 * t, 2. * np.minimum(x[4:15:3], 0.) / 10., 2. * np.minimum(x[5:15:3] + 4., 0.) / 10., 1.6 * np.minimum(x[3:15:3] + 4., 0.) / 10.])
        r = least_squares(miss, np.zeros(19), method='trf', diff_step=.02, max_nfev=26, loss='soft_l1')
        x = base + r.x * size
        skin = Skin(P); skin.part = part; skin.p = child
        v = skin.bend(pose(x)); v = skin_build.eased(v, P, F, own=.5)
        w = put(v, x[:2], x[2]); g = F if m < 0 else F[:, ::-1]
        nn = normals(w, g)
        if ((w - w.mean(0)) * nn).sum() < 0: nn = -nn; g = g[:, ::-1]
        far = hull.far(w[::25])
        say(side, 'left over %.2f' % r.cost, 'angles', x[3:15].round(0).reshape(4, 3).tolist(), 'thumb', x[15:].round(0).tolist(), 'turned', x[:2].round(1).tolist(), 'off %.4f' % x[2], 'deepest %.4f' % far.min())
        red, nail = tint(rest, v, nn)
        out.append(dict(p=w, f=g, n=nn, red=red, nail=nail, x=P[:, 0], frame=frame(x[:2])))
    return out
