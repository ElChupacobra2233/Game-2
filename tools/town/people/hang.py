"""Cloth on people: blankets that somebody has pulled round them, and what they wear.

The threads are solved by cloth.cpp, patterns and particles come from tools/storm/figure/sew.py.
Whatever has been hung is kept in build/people and comes back at once if nothing has changed.
"""
import ctypes
import hashlib
import inspect
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / 'storm/figure')]
import sew
from bodies import PEOPLE, between, cones, joints, turn, unit
from sew import Cloth, Params, crossings, d_, i_, line, pd, pi, stretch, untangle

KEEP = HERE.parents[2] / 'build/people'
KEEP.mkdir(parents=True, exist_ok=True)


def library():
    source, made = HERE / 'cloth.cpp', KEEP / 'cloth.so'
    if not made.exists() or made.stat().st_mtime < source.stat().st_mtime:
        subprocess.run(['g++', '-O3', '-march=x86-64-v3', '-ffp-contract=off', '-shared', '-fPIC', '-o', str(made), str(source)], check=True)
    return ctypes.CDLL(str(made))


LIB = library()


def box(at, half, pitch=0., yaw=0., round_=.03, hold=.6):
    """something the cloth lies on. pitch: the far end (+z) down, in degrees"""
    m = turn(yaw, pitch, 0.)
    return np.r_[at, m[:, 0], m[:, 1], m[:, 2], half, round_, hold]


def wear(c, x, v=None, fold=None, *, body, then=None, boxes=(), frames=30, substeps=20, B=6e-5, comply=1e-7, ties=None, pins=None,
         gravity=9.81, drag=.8, damp=1.5, visc=.08, thick=None, layer=.004, rub=.25, slip=.45, cling=0., reach=0., yield_=9.,
         creep=0., vmax=3., wind=(0, 0, 0), floor=-99., shrink=0., grip=None, regrid=5):
    """let the cloth fall for a while; body and then: the cones at the start and at the end"""
    x, v = d_(x).copy(), d_(np.zeros_like(x) if v is None else v).copy()
    k = d_(c.bend(B))
    fold = d_(np.zeros(len(k)) if fold is None else fold).copy()
    body, then = d_(body), d_(body if then is None else then)
    w = 1 / c.mass
    pin, pa, pb = (np.zeros(0), np.zeros((0, 3)), np.zeros((0, 3))) if pins is None else pins
    pin, pa, pb = i_(pin), d_(pa), d_(pb)
    w[pin] = 0
    w = d_(w)
    order = np.argsort(-x[c.edge].min(1)[:, 1], kind='stable')
    e, r, m = i_(c.edge[order]), d_(c.rest[order]), d_(np.full(len(c.edge), comply))
    tie, far = (np.zeros((0, 2)), np.zeros(0)) if ties is None else ties
    tie, far = i_(tie), d_(far)
    a, b = c.near()
    f = i_(c.face)
    g = d_(np.ones(len(body)) if grip is None else grip)
    P = Params(1 / 60, substeps, frames, gravity, drag, damp, visc, .7 * c.h if thick is None else thick, layer, rub, slip, cling, reach,
               yield_, creep, vmax, *wind, floor, shrink, regrid, 0)
    H = i_(c.hinge)
    q = d_(np.array(boxes, float).reshape(-1, 17))
    LIB.dress(c.n, pd(x), pd(v), pd(w), len(e), pi(e), pd(r), pd(m), len(H), pi(H), pd(k), pd(fold), len(tie), pi(tie), pd(far), len(body),
              pd(body), pd(then), pd(g), len(pin), pi(pin), pd(pa), pd(pb), pi(a), pi(b), len(f), pi(f), len(q), pd(q), ctypes.byref(P))
    return x, v, fold


def kept(make, also=None):
    """remember what a call has made, by its source and its arguments. also: what else it depends on"""
    def go(*a, **kw):
        said = repr(a) + repr(sorted(kw.items())) + inspect.getsource(make) + (HERE / 'cloth.cpp').read_text() + inspect.getsource(wear)
        said += also(*a, **kw) if also else ''
        at = KEEP / ('%s_%s.npz' % (make.__name__, hashlib.sha256(said.encode()).hexdigest()[:16]))
        if at.exists():
            d = np.load(at, allow_pickle=True)
            return {k: d[k] for k in d.files}
        d = make(*a, **kw)
        np.savez(at, **d)
        return d
    return go


def tell(what, c, x, v):
    print(what, c.n, 'stretch', np.quantile(stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(crossings(c, x).sum()), x.min(0).round(2), x.max(0).round(2), flush=True)


# Blankets --------------------------------------------------------------------

WIDE, LONG = 1.57, 2.13         # as the county bought them


def sheet(wide, long, h, density=.55):
    a, b = wide / 2, long / 2
    P = {'sheet': [('top', line((-a, -b), (a, -b))), ('right', line((a, -b), (a, b))), ('foot', line((a, b), (-a, b))), ('left', line((-a, b), (-a, -b)))]}
    c = Cloth(P, [(('sheet', 'top'), ('sheet', 'top'), False)], h, density=density)
    for k in ('top', 'right', 'foot', 'left'):
        c.doubled('sheet', k, .020, 2.5)
    return c


def settle(c, x, v, f, sizes=None, **kw):
    x, v, f = wear(c, x, v, f, frames=16, damp=20, visc=.4, **kw)
    return x, v, f


def finer(last, make, h, say, **kw):
    """the same shape with more threads"""
    c = make(h)
    x = c.carry(*last)
    x, v, f = wear(c, x, frames=10, damp=12, visc=.3, thick=.5 * h, **kw)
    x, v, f = wear(c, x, v, f, frames=46, damp=1.6, **kw)
    x, v, f = settle(c, x, v, f, **kw)
    say('fine', c, x, v)
    return c, x


@kept
def bed(who, wide=1.57, long=2.13, near=.57, up=.36, reach=.02, h=.0135, first=.027, B=1.1e-4, seed=1, say=tell):
    """a blanket over somebody on their left side. near: how far behind the hip the mattress ends, up: how far
    beyond the shoulder the blanket is pulled, reach: how far it hangs lower on the near side"""
    import cast
    from bodies import laid
    b, p = cast.lies(who)
    body, grip = laid(b, p)
    s = body[:, [0, 3]].max()
    # the mattress: its top at 0, its near edge at z = -near
    boxes = [box((0., -.15, .70 - near), (1.15, .15, .70), round_=.045, hold=.75)]
    rng = np.random.default_rng(seed)
    j, f = joints(b, p)
    shoulder = (j['shoulder_r'][1]) + 0.              # along +x once she lies
    top = shoulder + up * b.k - .16

    def start(c):
        u = c.uv[c.first]
        # u: across, -a to a; v: along, -b (top hem) to b
        x = np.stack([top - (u[:, 1] + long / 2), np.full(c.n, .0), 0 * u[:, 0]], 1)
        # laid like a roof over the highest line of the body
        ridge = np.maximum(body[:, 1] + body[:, 6], body[:, 4] + body[:, 7]).max() + .05
        across = u[:, 0] + reach                                # + is away from whoever stands behind
        x[:, 2] = .04 + across * .93
        x[:, 1] = ridge + .03 * np.sin(u[:, 1] * 5. + across * 3.) + .02 * np.sin(across * 9 + 2. * u[:, 1])
        return x
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(body=body, grip=grip, boxes=boxes, B=B, rub=.5, slip=.8, drag=1.1, layer=.006, floor=-.60)
        if last is None:
            x = start(c)
            x, v, f = wear(c, x, frames=70, damp=1.2, visc=.05, **kw)
            # tugged up round the neck and in under the chin
            e = c.at('sheet', [(q, -long / 2 + .02) for q in np.linspace(.12, .60, 9)])
            goal = x[e] + [.03, -.01, 0]
            n = c.at('sheet', [(q, -long / 2 + .02) for q in np.linspace(-.42, .05, 9)])
            x, v, f = wear(c, x, v, f, frames=30, damp=2., pins=(np.r_[e, n], np.r_[x[e], x[n]], np.r_[goal, x[n] + [.05, .0, .03]]), **kw)
            x, v, f = wear(c, x, v, f, frames=70, damp=1.2, **kw)
            x, v, f = wear(c, x, v, f, frames=16, damp=20, visc=.4, **kw)
            say('bed ' + who, c, x, v)
        else:
            x = c.carry(*last)
            x, v, f = wear(c, x, frames=10, damp=12, visc=.3, thick=.5 * h_, **kw)
            x, v, f = wear(c, x, v, f, frames=50, damp=1.4, **kw)
            x, v, f = wear(c, x, v, f, frames=16, damp=20, visc=.4, **kw)
            say('bed ' + who, c, x, v)
        last = c, x
    return dict(x=x[c.part], uv=c.uv, f=c.tri, body=body)


def seat_boxes(on, floor):
    """what somebody sits on, with the origin on the cushion"""
    import cast
    if on == 'bench':
        B = cast.BENCH
        a, l = np.radians(B['tilt']), np.radians(B['lean'])
        cushion = box(np.array([0, 0, .5 * B['deep'] - B['behind']]) + np.array([0, -np.cos(a), np.sin(a)]) * .10 + [0, .012, 0], (.80, .10, .5 * B['deep']), pitch=-B['tilt'], round_=.04, hold=.8)
        foot = np.array([0, .0, -B['behind'] - .035])
        up = np.array([0, np.cos(l), -np.sin(l)]); back = np.array([0, -np.sin(l), -np.cos(l)])
        rest = box(foot + up * .5 * B['back'] + back * .08, (.80, .5 * B['back'], .08), pitch=-B['lean'], round_=.05, hold=.8)
        return [cushion, rest]
    if floor:
        return []
    return [box((0, -.03, .03), (.215, .03, .215), round_=.02, hold=.8)]


@kept
def hooded(who, on, wide=2.13, long=1.57, h=.0135, first=.027, B=1.0e-4, over=.075, seed=1, tuck=1., say=tell):
    """a blanket from the crown down, held shut from the inside. over: how far it stands out beyond the brow"""
    import cast
    b, p, seat = cast.seated(who, on)
    body, grip = cones(b, p)
    body[:, [1, 4]] -= seat
    floor = -seat
    j, f = joints(b, p)
    for k_ in j:
        j[k_] = j[k_] - [0, seat, 0]
    boxes = seat_boxes(on, floor > -.01)
    head = j['atlas'] + f['head'] @ np.array([0, .09, .005]) * b.head
    way = f['head'] @ np.array([0, 0, 1.]); way = unit(way * [1, 0, 1])          # where the face looks
    left = np.cross([0, 1., 0], way)
    crown = np.maximum(body[:, 1] + body[:, 6], body[:, 4] + body[:, 7]).max()
    breast = j['ribs'] + f['ribs'] @ np.array([0, .10, .235 + .03 * (b.belly - 1)]) * b.k
    lap = j['ribs'] + f['ribs'] @ np.array([0, -.16, .25 + .10 * (b.belly - 1)]) * b.k
    small = min(1., b.tall / 1.6)
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(body=body, grip=grip, boxes=boxes, B=B, rub=.5, slip=.8, drag=1.0, layer=.006, floor=floor + .003)
        hem = lambda q, d=.012: c.at('sheet', [(a, -long / 2 + d) for a in np.atleast_1d(q)])
        if last is None:
            u = c.uv[c.first]
            fore = .105 * b.head + over                      # the hem before the brow
            x = head + left * u[:, :1] + way * (fore - (u[:, 1:] + long / 2))
            x[:, 1] = crown + .035 + .012 * np.sin(u[:, 0] * 7 + 2 * u[:, 1] + seed) + .012 * np.sin(u[:, 1] * 8 + seed)
            brow = hem(np.linspace(-.10, .10, 5) * b.head)
            hold = x[brow] - [0, .055 * b.head, 0]
            x, v, f_ = wear(c, x, frames=26, damp=1.5, visc=.05, pins=(brow, x[brow], hold), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=26, damp=1.5, visc=.05, pins=(brow, hold, hold), **kw)
            # both hands take the hem and bring it together
            q = np.array([.34, .37, .40]) * small
            l, r = hem(q), hem(-q)
            goal = np.r_[breast + left * .020 + np.outer([.03, 0, -.03], [0, 1, 0]) + way * .012, breast - left * .020 + np.outer([.03, 0, -.03], [0, 1, 0])]
            both = np.r_[l, r]
            mid = x[both] + (goal - x[both]) * .5 + way * .12
            i = np.r_[brow, both]
            x, v, f_ = wear(c, x, v, f_, frames=34, damp=2.5, pins=(i, np.r_[hold, x[both]], np.r_[hold, mid]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=34, damp=2.5, pins=(i, np.r_[hold, mid], np.r_[hold, goal]), **kw)
            # and the rest of it over the knees
            q2 = np.array([.66, .72]) * small
            l2, r2 = hem(q2, .02), hem(-q2, .02)
            low = np.r_[l2, r2]
            to = np.r_[lap - left * .05 + way * .03 + np.outer([.0, -.05], [0, 1, 0]), lap + left * .05 + np.outer([.0, -.05], [0, 1, 0])]
            half = x[low] + (to - x[low]) * .5 + way * .16
            i2 = np.r_[both, low]
            x, v, f_ = wear(c, x, v, f_, frames=30, damp=2.5, pins=(i2, np.r_[goal, x[low]], np.r_[goal, half]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=30, damp=2.5, pins=(i2, np.r_[goal, half], np.r_[goal, to]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=70, damp=1.2, pins=(both, goal, goal), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=16, damp=20, visc=.4, pins=(both, goal, goal), **kw)
        else:
            x = c.carry(*last)
            q = np.array([.34, .37, .40]) * small
            both = np.r_[hem(q), hem(-q)]
            x, v, f_ = wear(c, x, frames=10, damp=12, visc=.3, thick=.5 * h_, pins=(both, x[both], x[both]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=50, damp=1.4, pins=(both, x[both], x[both]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=16, damp=20, visc=.4, pins=(both, x[both], x[both]), **kw)
        say('hooded %s %s' % (who, on), c, x, v)
        last = c, x
    return dict(x=x[c.part], uv=c.uv, f=c.tri, body=body)


@kept
def shouldered(who, on='wall', wide=2.13, long=1.57, fold=.10, shift=0., loose=.05, tight=1., h=.0135, first=.027, B=1.0e-4, seed=1, say=tell):
    """a blanket round the shoulders, held shut before the breast from the inside. fold: so much of it is turned over
    outward at the neck, shift: its middle hangs so far to his left, loose: how far the edge stands off the nape,
    tight: how much of its edge lies between the hands"""
    import cast
    b, p, seat = cast.seated(who, on)
    body, grip = cones(b, p)
    body[:, [1, 4]] -= seat
    floor = -seat
    j, f = joints(b, p)
    for k_ in j:
        j[k_] = j[k_] - [0, seat, 0]
    boxes = seat_boxes(on, floor > -.01)
    if floor < -.01:                        # a folding chair of steel: its low back stays inside, close behind them
        boxes.append(box((0, .150, -.196), (.170, .150, .020), pitch=-9., round_=.05, hold=.4))
    m = f['ribs']
    up, fore, left = m[:, 1], m[:, 2], m[:, 0]
    level = unit(fore * [1, 0, 1]); across = np.cross([0, 1., 0], level)
    size = np.linalg.norm(j['shoulder_l'] - j['shoulder_r']) / .36
    top = max(j['shoulder_l'][1], j['shoulder_r'][1], j['nape'][1]) + .15
    breast = j['ribs'] + m @ np.array([0, .10, .235 + .03 * (b.belly - 1)]) * b.k
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(body=body, grip=grip, boxes=boxes, B=B, rub=.55, slip=.8, drag=1.0, layer=.006, floor=floor + .003)
        line = lambda q: c.at('sheet', [(a - shift, -long / 2 + fold) for a in np.atleast_1d(q)])
        q_n, q_s, q_f, q_h = np.array([-.05, 0, .05]) * size, np.array([.15, .19, .23]) * size, np.array([.31, .35]) * size, np.array([.47, .50, .53]) * size * tight
        hands = np.r_[line(q_h), line(-q_h)]
        if last is None:
            u = c.uv[c.first]
            R = .50
            a = (u[:, 0] + shift) / R
            s = u[:, 1] + long / 2 - fold
            fall = np.clip(s, 0, top - floor - .04)
            r = R + np.maximum(s - fall, 0) + np.where(s < 0, .016 + .1 * -s, 0) + .012 * np.sin(u[:, 0] * 11 + seed) * np.clip(s / .5, 0, 1)
            y = np.where(s < 0, top + s, top - fall + .008 * np.sin(u[:, 0] * 17 + 5 * s) * (s > fall))
            mid = j['nape'] * [1, 0, 1] + level * .06
            x = mid + across * (r * np.sin(a))[:, None] - level * (r * np.cos(a))[:, None] + np.outer(y, [0, 1., 0])
            nape, side_l, side_r = line(q_n), line(q_s), line(-q_s)
            fr_l, fr_r = line(q_f), line(-q_f)
            g_n = j['nape'] - fore * (.048 + loose) * b.k + up * .050 + left * q_n[:, None]
            g_s = lambda k_, s_: j['nape'] + (j['shoulder_' + k_] - j['nape']) * np.linspace(.50, .78, 3)[:, None] + up * .085 * b.k - fore * np.array([.030, .010, -.010])[:, None]
            g_f = lambda k_: j['nape'] + (j['shoulder_' + k_] - j['nape']) * .74 + fore * np.array([.085, .125])[:, None] * b.k + up * np.array([.035, .0])[:, None]
            g_h = np.r_[breast + left * .020 + np.outer([.03, 0, -.03], [0, 1, 0]) + level * .012, breast - left * .020 + np.outer([.03, 0, -.03], [0, 1, 0])]
            i = np.r_[nape, side_l, side_r, fr_l, fr_r, hands]
            goal = np.r_[g_n, g_s('l', 1), g_s('r', -1), g_f('l'), g_f('r'), g_h]
            half = x[i] + (goal - x[i]) * .55 + [0, .05, 0]
            half[-6:] += level * .10
            x, v, f_ = wear(c, x, frames=20, damp=3., visc=.05, pins=(i, x[i], x[i]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=44, damp=2.5, pins=(i, x[i], half), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=44, damp=2.5, pins=(i, half, goal), **kw)
            keep = np.r_[nape, hands]; to = np.r_[g_n, g_h]
            x, v, f_ = wear(c, x, v, f_, frames=30, damp=2., pins=(keep, to, to), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=70, damp=1.2, pins=(hands, g_h, g_h), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=16, damp=20, visc=.4, pins=(hands, g_h, g_h), **kw)
        else:
            x = c.carry(*last)
            x, v, f_ = wear(c, x, frames=10, damp=12, visc=.3, thick=.5 * h_, pins=(hands, x[hands], x[hands]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=50, damp=1.4, pins=(hands, x[hands], x[hands]), **kw)
            x, v, f_ = wear(c, x, v, f_, frames=16, damp=20, visc=.4, pins=(hands, x[hands], x[hands]), **kw)
        say('shouldered %s %s' % (who, on), c, x, v)
        last = c, x
    return dict(x=x[c.part], uv=c.uv, f=c.tri, body=body)


# Who stands behind the door: x along the door, how high above the floor, how far behind its plane their foremost point
# is, turned by, the blanket (wide, long, how much of it hangs down behind the head), how far they come forward to it
CROWD = (('dell', .030, .105, .100, 9., 1.05, 1.95, .28, .11), ('ora', -.090, 0., .060, -12., 1.05, 1.85, .28, .10), ('owen', .075, 0., .050, 16., .95, 1.55, .26, .09))


@kept
def crowd(k, them=CROWD, gap=.11, leaf=.040, h=.0115, first=.023, B=9e-5, say=tell):
    """the blanket of the one numbered k, from the crown down, pressed from inside against a door that stands open by a hand"""
    from bodies import standing
    def cones_of(row, pad):
        who, x, y, front, turn, *_ = row
        b = PEOPLE[who]
        p = standing(b, ribs=(0., 5., 0.), neck=(0., 14., 0.), head=(0., 14., 0.))
        c, g = cones(b, p, pad=pad)
        t = np.radians(turn); m = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
        c[:, :3], c[:, 3:6] = c[:, :3] @ m.T, c[:, 3:6] @ m.T
        at = np.array([x, y, -front - row[-1] - max((c[:, 2] + c[:, 6]).max(), (c[:, 5] + c[:, 7]).max())])
        c[:, :3] += at; c[:, 3:6] += at
        return c, g, m, joints(b, p), b, at
    who, _, _, _, turn, wide, long, over, press = them[k]
    mine, grip, m, (j, f), b, at = cones_of(them[k], .010)
    c_, g_ = [mine], [grip]
    body, grip = np.concatenate(c_), np.concatenate(g_)
    then = body.copy(); then[:len(mine), [2, 5]] += press
    crown = np.maximum(mine[:, 1] + mine[:, 6], mine[:, 4] + mine[:, 7]).max()
    head = m @ (j['atlas'] + f['head'] @ np.array([0, .09, .005]) * b.head) + at
    way, side = m @ np.array([0, 0, 1.]), m @ np.array([1., 0, 0])
    door = [box((-gap / 2 - .45, 1.02, -leaf / 2), (.45, 1.04, leaf / 2), round_=.004, hold=.5), box((gap / 2 + .45, 1.02, -leaf / 2), (.45, 1.04, leaf / 2), round_=.004, hold=.5)]
    # it lies on the crown and on both shoulders, which hold it spread out
    out = np.array([.30, .35]) * b.k
    crest = lambda c: c.at('sheet', [(q, -long / 2 + over - .02) for q in np.r_[np.linspace(-.06, .06, 5) * b.head, out, -out]])
    on_ = lambda s_: np.stack([m @ (j['shoulder_' + s_] + np.array([(1 if s_ == 'l' else -1) * w * b.k, .085 * b.k, .045 * b.k])) + at for w in (-.015, .035)])
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(grip=grip, B=B, rub=.35, slip=.8, drag=1.0, layer=.006, floor=.003)
        if last is None:
            u = c.uv[c.first]
            v = u[:, 1] + long / 2 - over           # from the crown: behind him, down before him
            fore = .115 * b.head
            x = head + side * u[:, :1] * .93 + way * np.where(v < 0, fore + v, fore)[:, None]
            x[:, 1] = crown + .02 - np.maximum(v, 0) + .010 * np.sin(u[:, 0] * 9 + k)
            x = x + way * (.018 * np.sin(u[:, 0] * 31 + 3 * k + 1.5 * np.sin(v * 3)) * np.clip(v / .3, 0, 1))[:, None]
            a = crest(c)
            low = np.r_[x[a[:5]] - [0, .012, 0], on_('l'), on_('r')]
            x, v_, f_ = wear(c, x, body=body, frames=30, damp=6, pins=(a, x[a], low), **kw)
            x, v_, f_ = wear(c, x, v_, f_, body=body, frames=110, damp=1.3, pins=(a, low, low), **kw)
            x, v_, f_ = wear(c, x, v_, f_, body=body, then=then, boxes=door, frames=46, damp=2., pins=(a, low, low + [0, 0, press]), **kw)
            low = low + [0, 0, press]
            x, v_, f_ = wear(c, x, v_, f_, body=then, boxes=door, frames=60, damp=1.4, pins=(a, low, low), **kw)
        else:
            x = c.carry(*last)
            a = crest(c); low = x[a]
            x, v_, f_ = wear(c, x, body=then, boxes=door, frames=10, damp=12, visc=.3, thick=.5 * h_, pins=(a, low, low), **kw)
            x, v_, f_ = wear(c, x, v_, f_, body=then, boxes=door, frames=60, damp=1.5, pins=(a, low, low), **kw)
        x, v_, f_ = settle(c, x, v_, f_, body=then, boxes=door, pins=(a, low, low), **kw)
        say('behind the door %s' % who, c, x, v_)
        last = c, x
    return dict(x=x, uv=c.uv[c.first], f=c.face)


@kept
def over_arm(who, pose, wide=.54, long=1.34, h=.0125, first=.025, B=4.0e-4, pad=.042, layer=.010, out=.05, seed=4, say=tell):
    """a blanket, folded lengthwise, over the right forearm of somebody in a coat. out: so much more of it hangs on the outside"""
    import cast
    b, p, *_ = getattr(cast, pose)()
    body, grip = cones(b, p, pad=pad)
    j, f = joints(b, p)
    a, e = j['elbow_r'], j['wrist_r']
    way = unit((e - a) * [1, 0, 1]); side = np.cross([0, 1., 0], way)
    side = side * (1. if side[0] < 0 else -1.)                      # away from him
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(body=body, grip=grip, B=B, rub=.7, slip=.35, drag=1.0, layer=layer, floor=.01)
        if last is None:
            u = c.uv[c.first]
            v = u[:, 1] + out
            top = a + (e - a) * .60 + [0, .115, 0]
            x = top + np.outer(u[:, 0], way) + np.outer(np.clip(v, -.085, .085), side)
            x[:, 1] += (e - a)[1] / max(1e-6, np.linalg.norm((e - a) * [1, 0, 1])) * u[:, 0] - np.maximum(np.abs(v) - .085, 0) * .97
            x = x + np.outer(.012 * np.sin(u[:, 0] * 17 + seed) * np.clip(np.abs(v) - .1, 0, .4) / .4, side) + np.outer(.010 * np.sin(v * 9 + 2. * u[:, 0] + seed), way)
            x, v_, f_ = wear(c, x, frames=36, damp=6, **kw)
            x, v_, f_ = wear(c, x, v_, f_, frames=110, damp=1.3, **kw)
        else:
            x = c.carry(*last)
            x, v_, f_ = wear(c, x, frames=10, damp=12, visc=.3, thick=.5 * h_, **kw)
            x, v_, f_ = wear(c, x, v_, f_, frames=60, damp=1.6, **kw)
        x, v_, f_ = settle(c, x, v_, f_, **kw)
        say('over the arm of %s' % who, c, x, v_)
        last = c, x
    return dict(x=x, uv=c.uv[c.first], f=c.face)


def rest_cones(back=0.):
    """the back of the bench as a row of bolsters, so far behind its place"""
    import cast
    B = cast.BENCH
    l = np.radians(B['lean'])
    up, out_ = np.array([0, np.cos(l), -np.sin(l)]), np.array([0, -np.sin(l), -np.cos(l)])
    foot = np.array([0, .03, -B['behind'] - .030])
    r = .085
    return np.array([[*(foot + up * s + out_ * r + [-.62, 0, -back]), *(foot + up * s + out_ * r + [.62, 0, -back]), r, r] for s in np.linspace(.05, B['back'] - .05, 13)])


@kept
def benched(who, wide=2.13, long=1.57, h=.0135, first=.027, B=1.0e-4, over=.075, seed=2, say=tell):
    """the same on the bench of the truck: wrapped first, then they lean back"""
    import cast
    b, p, seat = cast.seated(who, 'bench')
    flesh_, grip = cones(b, p)
    flesh_[:, [1, 4]] -= seat
    j, f = joints(b, p)
    for k_ in j:
        j[k_] = j[k_] - [0, seat, 0]
    boxes = seat_boxes('bench', False)[:1]
    away = np.r_[flesh_, rest_cones(.60)]; there = np.r_[flesh_, rest_cones(0.)]
    grip = np.r_[grip, np.full(13, .5)]
    head = j['atlas'] + f['head'] @ np.array([0, .09, .005]) * b.head
    way = f['head'] @ np.array([0, 0, 1.]); way = unit(way * [1, 0, 1])
    left = np.cross([0, 1., 0], way)
    crown = np.maximum(flesh_[:, 1] + flesh_[:, 6], flesh_[:, 4] + flesh_[:, 7]).max()
    breast = j['ribs'] + f['ribs'] @ np.array([0, .10, .235 + .03 * (b.belly - 1)]) * b.k
    small = min(1., b.tall / 1.6)
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(grip=grip, boxes=boxes, B=B, rub=.5, slip=.7, drag=1.0, layer=.006, floor=-seat + .003)
        hem = lambda q, d=.012: c.at('sheet', [(a, -long / 2 + d) for a in np.atleast_1d(q)])
        q = np.array([.34, .37, .40]) * small
        if last is None:
            u = c.uv[c.first]
            fore = .105 * b.head + over
            x = head + left * u[:, :1] + way * (fore - (u[:, 1:] + long / 2))
            x[:, 1] = crown + .035 + .012 * np.sin(u[:, 0] * 7 + 2 * u[:, 1] + seed) + .012 * np.sin(u[:, 1] * 8 + seed)
            # what lies behind them hangs down already
            low = np.maximum(0, -(x[:, 2] - head[2]) - .30)
            x[:, 2] += low * .97; x[:, 1] -= low * .97
            brow = hem(np.linspace(-.10, .10, 5) * b.head)
            hold = x[brow] - [0, .055 * b.head, 0]
            x, v, f_ = wear(c, x, body=away, frames=26, damp=1.5, visc=.05, pins=(brow, x[brow], hold), **kw)
            both = np.r_[hem(q), hem(-q)]
            goal = np.r_[breast + left * .020 + np.outer([.03, 0, -.03], [0, 1, 0]) + way * .012, breast - left * .020 + np.outer([.03, 0, -.03], [0, 1, 0])]
            mid = x[both] + (goal - x[both]) * .5 + way * .12
            i = np.r_[brow, both]
            x, v, f_ = wear(c, x, v, f_, body=away, frames=34, damp=2.5, pins=(i, np.r_[hold, x[both]], np.r_[hold, mid]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=away, frames=34, damp=2.5, pins=(i, np.r_[hold, mid], np.r_[hold, goal]), **kw)
            # its lower corners come up into the lap, then the back of the bench is behind them
            low = np.r_[hem([.95 * small + .05], .05), hem([-.95 * small - .05], .05), c.at('sheet', [(-.75, .35), (.75, .35)])]
            lap = j['pelvis'] + (j['knee_l'] + j['knee_r'] - 2 * j['pelvis']) * .30 + [0, .16, 0]
            to = lap + np.array([left * .10, -left * .10, left * -.22 + [0, -.04, 0], left * .22 + [0, -.04, 0]])
            i2 = np.r_[both, low]
            x, v, f_ = wear(c, x, v, f_, body=away, frames=44, damp=2.5, pins=(i2, np.r_[goal, x[low]], np.r_[goal, to + [0, .10, .05]]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=away, then=there, frames=60, damp=3., pins=(i2, np.r_[goal, to + [0, .10, .05]], np.r_[goal, to]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=there, frames=70, damp=1.2, pins=(both, goal, goal), **kw)
            x, v, f_ = wear(c, x, v, f_, body=there, frames=16, damp=20, visc=.4, pins=(both, goal, goal), **kw)
        else:
            x = c.carry(*last)
            both = np.r_[hem(q), hem(-q)]
            x, v, f_ = wear(c, x, body=there, frames=10, damp=12, visc=.3, thick=.5 * h_, pins=(both, x[both], x[both]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=there, frames=50, damp=1.4, pins=(both, x[both], x[both]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=there, frames=16, damp=20, visc=.4, pins=(both, x[both], x[both]), **kw)
        say('benched ' + who, c, x, v)
        last = c, x
    return dict(x=x[c.part], uv=c.uv, f=c.tri, body=flesh_)


BEDS = {'motel': dict(x=(-.90, 1.03), z=(-.57, .65), end=-1.05, wall=.69, low=-.55, down=.10), 'cot': dict(x=(-.95, .95), z=(-.36, .36), end=-9., wall=.42, low=-.42, down=.02)}


def plain(b, p):
    """the same pose without places for hands, so that it can be reached step by step"""
    j, _ = joints(b, p)
    q = {k: v for k, v in p.items() if not k.startswith(('grip_', 'pole_'))}
    for s in 'lr':
        q['arm_' + s] = unit(j['elbow_' + s] - j['shoulder_' + s])
        q['fore_' + s] = unit(j['wrist_' + s] - j['elbow_' + s])
    return q


def pillow_cones(at, wide=.68, deep=.44, high=.115, dent=None):
    """a stuffed bag as many short rods. at: its middle on the mattress; it lies across the bed"""
    X, Z = np.linspace(-.5, .5, 9) * (deep - .07), np.linspace(-.5, .5, 12) * (wide - .07)
    r, rows = .046, []

    def top(x, z):
        e = np.clip(1 - np.abs(x / (deep * .5)) ** 3.2, 0, 1) ** .55 * np.clip(1 - np.abs(z / (wide * .5)) ** 3.6, 0, 1) ** .55
        y = .028 + (high - .028) * e
        if dent is not None:
            d2 = ((at[0] + x - dent[0]) / .135) ** 2 + ((at[2] + z - dent[2]) / .125) ** 2
            y = np.minimum(y, dent[1] + .055 * d2) if d2 < 4 else y
        return y
    for x in X:
        for a, c in zip(Z[:-1], Z[1:]):
            rows.append([at[0] + x, top(x, a) - r, at[2] + a, at[0] + x, top(x, c) - r, at[2] + c, r, r])
    return np.array(rows)


@kept
def asleep(who, bed_='motel', wide=1.57, long=2.13, h=.0135, first=.027, up=.36, B=1.1e-4, seed=1, straight=26., reach=.0, beside=(), slack=0., tuck=0., soft=0., layer=.006, say=tell):
    """a blanket over somebody on their left side who has drawn the knees up after it was laid over them.
    beside: rods (two ends, two radii) that lie under the blanket too, such as somebody's arm.
    slack: it was laid down so much too short and has folds, tuck: how far it is pushed in along the back,
    soft: how thick it is padded, layer: its own thickness
    Gives the blanket, the pillowcase and how the body lies"""
    import cast
    from bodies import LAID, laid, lying
    E = BEDS[bed_]
    b, last_ = cast.lies(who)
    knees = dict(cast.LIES[who])
    flat = lying(b, **dict(knees, knees=knees['knees'] - straight, bend=max(knees['bend'] - straight * 1.5, 8.)))
    end, grip = laid(b, last_)
    raw = cones(b, last_)[0]
    lift = end[0, 1] - (raw[0, :3] @ LAID.T)[1]

    def body(t):
        c = cones(b, between(plain(b, flat), plain(b, last_), t))[0]
        c[:, 6:] += soft
        a, e = c[:, :3] @ LAID.T, c[:, 3:6] @ LAID.T
        a[:, 1] += lift; e[:, 1] += lift
        return np.c_[a, e, c[:, 6:]]
    j, f = joints(b, last_)
    head = (j['atlas'] + f['head'] @ np.array([0, .085, .0]) * b.head) @ LAID.T + [0, lift, 0]
    low = head[1] - .083 * b.head
    pil = pillow_cones(np.array([head[0] + .035, 0, head[2] - .02]), dent=np.array([head[0], low, head[2]]))
    mid = lambda a: (a[0] + a[1]) / 2
    half = lambda a: (a[1] - a[0]) / 2
    boxes = [box((mid(E['x']), -.15, mid(E['z'])), (half(E['x']), .15, half(E['z'])), round_=.045, hold=.75), box((mid(E['x']), 0, E['wall'] + .10), (1.6, 1., .10), round_=.01, hold=.4)]
    if E['end'] > -5:
        boxes.append(box((E['end'] - .10, 0, 0), (.10, 1., 1.4), round_=.01, hold=.4))
    # the pillowcase
    cw, cl = .56, .82
    d = sheet(cw, cl, .0165, density=.20)
    u = d.uv[d.first]
    x = np.stack([head[0] + .035 + u[:, 0], .150 + .008 * np.sin(u[:, 1] * 21 + u[:, 0] * 13), head[2] - .02 + u[:, 1]], 1)
    x[:, 1] += np.where(np.hypot(x[:, 0] - head[0], x[:, 2] - head[2]) < .3, 0., .0)
    none = pil
    kw = dict(boxes=boxes, B=2.2e-5, rub=.45, slip=.5, drag=1.2, layer=.004, floor=E['low'])
    # first the bag alone, then the head sinks into it
    skull = end[(end[:, [0, 3]].max(1) > head[0] - .16)]
    away = skull + [0, .20, 0, 0, .20, 0, 0, 0]
    x, v, f_ = wear(d, x, body=np.r_[none, away], grip=np.full(len(none) + len(skull), .5), frames=50, damp=1.5, visc=.05, **kw)
    x, v, f_ = wear(d, x, v, f_, body=np.r_[none, away], then=np.r_[none, skull], grip=np.full(len(none) + len(skull), .6), frames=40, damp=2., **kw)
    x, v, f_ = wear(d, x, v, f_, body=np.r_[none, skull], grip=np.full(len(none) + len(skull), .6), frames=50, damp=3., **kw)
    say('pillow ' + who, d, x, v)
    case = dict(x=x[d.part], uv=d.uv, f=d.tri)
    # the blanket
    rng = np.random.default_rng(seed)
    shoulder = max(end[:, 0].max() - .30, j['shoulder_r'][1])
    top = j['shoulder_r'][1] + up * b.k - .16
    last = None
    for h_ in (first, h):
        c = sheet(wide, long, h_)
        kw = dict(boxes=boxes, B=B, rub=.5, slip=.8, drag=1.1, layer=layer, floor=E['low'])
        pil_ = np.r_[pil, np.array(beside, float).reshape(-1, 8)]
        g = np.r_[grip, np.full(len(pil_), .5)]
        A, Z = np.r_[body(0.), pil_], np.r_[body(1.), pil_]
        if last is None:
            u = c.uv[c.first]
            x = np.stack([top - (u[:, 1] + long / 2) * (1 - slack), 0 * u[:, 0], .02 + (u[:, 0] - E['down']) * (.95 - .6 * slack)], 1)
            ridge = np.maximum(A[:, 1] + A[:, 6], A[:, 4] + A[:, 7]).max() + .05
            over = np.maximum(0, E['end'] + .07 - x[:, 0]); x[:, 0] += over
            side = np.maximum(0, x[:, 2] - (E['wall'] - .05)); x[:, 2] -= side * 1.02
            x[:, 1] = ridge + .03 * np.sin(u[:, 1] * 5. + u[:, 0] * 3.) + .02 * np.sin(u[:, 0] * 9 + 2. * u[:, 1]) + side * .9 - over * .98 + .30 * slack * np.sin(u[:, 1] * 23 + 4 * u[:, 0] + 1.5 * np.sin(u[:, 0] * 7))
            x, v, f_ = wear(c, x, body=A, grip=g, frames=70, damp=1.2, visc=.05, **kw)
            # tugged up round the neck and in under the chin, then the knees come up
            e = c.at('sheet', [(q, -long / 2 + .02) for q in np.linspace(.10, .56, 9)])
            n = c.at('sheet', [(q, -long / 2 + .02) for q in np.linspace(-.42, .04, 9)])
            i = np.r_[e, n]
            goal = np.r_[x[e] + [.03, -.01, 0], x[n] + [.05, .0, .03]]
            x, v, f_ = wear(c, x, v, f_, body=A, grip=g, frames=30, damp=2., pins=(i, x[i], goal), **kw)
            N = 12
            for k in range(N):
                x, v, f_ = wear(c, x, v, f_, body=np.r_[body(k / N), pil_], then=np.r_[body((k + 1) / N), pil_], grip=g, frames=9, damp=2., pins=(e, x[e], x[e]), **kw)
            x, v, f_ = wear(c, x, v, f_, body=Z, grip=g, frames=70, damp=1.2, **kw)
            if tuck:                        # hands press it down behind the back
                q = x
                back = np.minimum(Z[:len(grip), 2] - Z[:len(grip), 6], Z[:len(grip), 5] - Z[:len(grip), 7])
                rear = np.interp(q[:, 0], np.sort(Z[:len(grip), 0]), ndimage.minimum_filter1d(back[np.argsort(Z[:len(grip), 0])], 5))
                near = np.flatnonzero((np.abs(q[:, 2] - (rear - .10)) < .022) & (q[:, 0] < shoulder - .02) & (q[:, 0] > .03) & (np.sin(q[:, 0] * 19 + seed) > -.55))
                to = q[near] + np.c_[np.zeros(len(near)), .016 - q[near, 1], np.full(len(near), tuck)]
                x, v, f_ = wear(c, x, v, f_, body=Z, grip=g, frames=34, damp=2.5, pins=(near, q[near], to), **kw)
                x, v, f_ = wear(c, x, v, f_, body=Z, grip=g, frames=50, damp=1.4, **kw)
        else:
            x = c.carry(*last)
            x, v, f_ = wear(c, x, body=Z, grip=g, frames=10, damp=12, visc=.3, thick=.5 * h_, **kw)
            x, v, f_ = wear(c, x, v, f_, body=Z, grip=g, frames=50, damp=1.4, **kw)
        x, v, f_ = wear(c, x, v, f_, body=Z, grip=g, frames=16, damp=20, visc=.4, **kw)
        say('asleep ' + who, c, x, v)
        last = c, x
    return dict(x=x[c.part], uv=c.uv, f=c.tri, body=end, case=case, lift=lift)
