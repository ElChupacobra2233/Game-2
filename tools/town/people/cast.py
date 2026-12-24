"""Who is where, and how they hold themselves. Everything that decides a figure stands here.

seat    height of what somebody sits on over the floor
"""
import numpy as np

import bodies
from bodies import PEOPLE, STAND, joints, lying, on_floor, sitting, standing, unit

# The bench of a pickup: a cushion, a little lower at the back, and a backrest that leans.
# The origin of whoever sits is on the cushion under the pelvis.
BENCH = dict(seat=.34, deep=.50, tilt=6., back=.58, lean=22., behind=.175)


def bench(b, look=48., **kw):
    """in the truck, turned to the side window on the left hand of the figure"""
    kw = dict(dict(lean=-14., bent=14., drop=18., hands='breast', apart=.09, out=.10), **kw)
    p = sitting(b, BENCH['seat'], look=look * .45, **kw)
    # the trunk turns as well, the hips a little
    p['hips'] = (look * .28, p['hips'][1], p['hips'][2])
    p['ribs'] = (look * .22, p['ribs'][1], p['ribs'][2])
    bodies.hold(b, p, kw['hands'])
    return p


SITS = {
    # who: how on the bench, how along the wall
    'owen': (dict(look=62., bent=20., drop=16., tilt=6., apart=.05), dict(on='floor', up=.75, bent=26., drop=30., tilt=5., look=10.)),
    'alice': (dict(look=34., bent=30., drop=26., lean=-6., apart=.05), dict(on='chair', bent=34., drop=30., lean=4., apart=.05, hands='lap')),
    'ora': (dict(look=40., bent=12., drop=12., lean=-12., apart=.12), dict(on='chair', bent=14., drop=14., lean=0., apart=.12, hands='lap', tilt=3.)),
    'sol': (dict(look=44., bent=24., drop=22., lean=-10., apart=.10), dict(on='chair', bent=20., drop=15., lean=8., apart=.12, hands='lap')),
    'dell': (dict(look=38., bent=14., drop=10., lean=-16., apart=.17), dict(on='chair', bent=16., drop=18., lean=6., apart=.19, hands='breast')),
    'lyle': (dict(look=52., bent=20., drop=16., lean=-10., apart=.10), dict(on='floor', up=.45, bent=24., drop=26., tilt=-6., look=-8.)),
}

# with a blanket over his head he hangs it
BOWED = {'sol': dict(on='chair', bent=30., drop=34., lean=26., apart=.14, hands='thighs')}


def seated(who, on):
    b = PEOPLE[who]
    kw = dict(SITS[who][0 if on == 'bench' else 1])
    if on == 'bench':
        return b, bench(b, **kw), BENCH['seat']
    where = kw.pop('on')
    if where == 'floor':
        return b, on_floor(b, **kw), 0.
    return b, sitting(b, .45, **kw), .45


def sol_stands():
    """the weight on the left leg, the right arm bent before him with a blanket over it"""
    b = PEOPLE['sol']
    p = standing(b, hips=(-6., 0., 3.5), loin=(0., 6., -3.), ribs=(2., 14., -2.5), neck=(3., 14., 1.), head=(4., 10., 2.),
                 arm_l=(.10, -.99, .02), fore_l=(.02, -.97, .20))
    p['foot_l'] = (.075, b.foot, .02); p['foot_r'] = (-.115, b.foot, -.03); p['toe_r'] = (-.35, 0., 1.); p['toe_l'] = (.22, 0., 1.)
    p['pelvis'] = (.030, p['pelvis'][1] - .012, 0.)
    j, f = joints(b, p)
    # the elbow a little out from his side, so that what hangs over the arm shows from behind
    p['grip_r'] = j['ribs'] + f['ribs'] @ np.array([-.275, -.075, .275]); p['pole_r'] = (-.80, -.70, -.35)
    return b, p


def lyle_stands():
    b = PEOPLE['lyle']
    p = standing(b, hips=(8., 0., -3.), loin=(0., 5., 2.5), ribs=(-3., 12., 2.), neck=(-4., 10., 0.), head=(-6., 6., -2.),
                 arm_r=(-.12, -.99, .02), fore_r=(-.02, -.97, .22))
    p['foot_l'] = (.12, b.foot, -.03); p['foot_r'] = (-.07, b.foot, .02); p['toe_l'] = (.35, 0., 1.)
    p['pelvis'] = (-.028, p['pelvis'][1] - .010, 0.)
    j, f = joints(b, p)
    p['grip_l'] = j['ribs'] + f['ribs'] @ np.array([.20, -.06, .40]); p['pole_l'] = (.6, -.8, -.3)
    return b, p


def ora_stands():
    """both hands in the pockets of her cardigan"""
    b = PEOPLE['ora']
    p = standing(b, hips=(4., -3., 2.5), loin=(0., -1., -2.), ribs=(0., 10., -1.5), neck=(0., 8., 1.), head=(5., 4., 3.5))
    p['foot_l'] = (.095, b.foot, .025); p['foot_r'] = (-.090, b.foot, -.015); p['toe_l'] = (.30, 0., 1.); p['toe_r'] = (-.22, 0., 1.)
    j, f = joints(b, p)
    for s, k in ((1, 'l'), (-1, 'r')):
        p['grip_' + k] = j['pelvis'] + f['pelvis'] @ np.array([s * .172, .040 + s * .008, .150]); p['pole_' + k] = (s * .9, -.5, -.55)
        p['hand_' + k] = (-s * .45, -.75, .30)
    return b, p


def alice_steps():
    """on a stair, one foot a little before the other, her weight on the back one. Only seen up to the hip"""
    b = PEOPLE['alice']
    p = standing(b, hips=(6., 7., -4.), loin=(3., -3., 3.), ribs=(6., -2., 1.), neck=(8., 0., 0.), head=(6., 0., 0.))
    p['foot_l'] = (.070, b.foot, .035); p['foot_r'] = (-.068, b.foot, -.030); p['toe_l'] = (.16, 0., 1.); p['toe_r'] = (-.20, 0., 1.)
    return b, p


def dell_stands():
    """behind the bars, woken by a light in his face: one forearm across his eyes from the side, its shoulder drawn up, his
    head turned away behind it"""
    b = PEOPLE['dell']
    p = standing(b, hips=(-3., 2., 0.), loin=(-2., 5., 2.), ribs=(-3., 11., 3.), neck=(9., 10., 0.), head=(13., 10., 5.),
                 shrug_r=(-.012, .050, .030), shrug_l=(0., .012, .012), arm_l=(.24, -.94, .10), fore_l=(.04, -.88, .48))
    p['foot_l'] = (.17, b.foot, .05); p['foot_r'] = (-.15, b.foot, -.07)
    j, f = joints(b, p)
    p['grip_r'] = j['atlas'] + f['head'] @ np.array([.045, .195, .165]); p['pole_r'] = (-1., -.22, .28)
    p['hand_r'] = (.70, -.62, .02)
    return b, p


# Owen in the cupboard of the school. tools/town/school/ears.py dresses and writes him.
KNEELS = dict(STAND, pelvis=(0., .205, -.085), hips=(0., 9., 0.), loin=(2., 10., 2.), ribs=(3., 13., 2.), neck=(3., 20., 2.), head=(4., 22., 3.),
              thigh_l=(.30, -.52, .80), thigh_r=(-.26, -.52, .82), shin_l=(-.03, .22, -.97), shin_r=(.02, .22, -.97),
              toe_l=(.10, -1., .10), toe_r=(-.10, -1., .10), sole_l=(.05, -.12, -1.), sole_r=(-.05, -.12, -1.))


def dressed(b, p, arm, fore):
    """the pose, and how he knelt before with his arms out, to be dressed"""
    way = dict(p, pelvis=(0., .075 + b.thigh + .03, .09), hips=(0., 0., 0.), loin=(0., 0., 0.), ribs=(0., 0., 0.), neck=(0., 0., 0.), head=(0., 0., 0.), thigh_l=(.10, -1., 0.), thigh_r=(-.10, -1., 0.))
    for s, k in ((1, 'l'), (-1, 'r')):
        del way['grip_' + k], way['pole_' + k]
        way['arm_' + k] = unit(np.array(arm) * [s, 1, 1]); way['fore_' + k] = unit(np.array(fore) * [s, 1, 1]); way['hand_' + k] = way['fore_' + k]
    return b, p, way


def owen_ears():
    """his back round, his head down on his chest, both palms pressed to his ears and the fingers round the back of his
    hood. The elbows stand off. Turns are yaw, pitch and roll"""
    b = PEOPLE['owen']
    p = dict(KNEELS, shrug_l=(0., .020, .012), shrug_r=(0., .026, .012))
    j, f = joints(b, p)
    for s, k in ((1, 'l'), (-1, 'r')):
        p['hand_' + k] = f['head'] @ unit(np.array([-.10, .50, -.86] if s > 0 else [.24, .52, -.82]))
        # The sleeves are hung on the arms, and the hands lie on the hood that hangs over the head: so much further in.
        # The right hand lies further back, or whoever stands behind him would see no more of it than an edge.
        p['grip_' + k] = j['atlas'] + f['head'] @ np.array([.112, .046, -.006] if s > 0 else [-.106, .046, -.030]) - p['hand_' + k] * .046 + ((-.028, .002, .013) if s > 0 else (.007, -.001, -.004)); p['pole_' + k] = (s * 1., -.55, .10)
    return dressed(b, p, (.95, -.20, .05), (.62, .78, .05))


def owen_waits():
    """his arms folded under his chest and his face on them, leaning a little into the corner on his right. No hand is seen"""
    b = PEOPLE['owen']
    p = dict(KNEELS, pelvis=(.01, .205, -.080), hips=(-3., 11., -3.), loin=(-3., 11., -4.), ribs=(-4., 13., -4.), neck=(-4., 16., -4.), head=(-9., 18., -6.))
    j, f = joints(b, p)
    for s, k in ((1, 'l'), (-1, 'r')):
        p['grip_' + k] = j['ribs'] + f['ribs'] @ np.array([-s * .035, -.02 - s * .02, .185]) * b.k; p['pole_' + k] = (s * 1., -.55, -.15)
        p['hand_' + k] = (-s * 1., -.1, .1)
    return dressed(b, p, (.74, -.62, .06), (.66, -.66, .20))


LIES = {'amos': dict(knees=48., bend=66., drop=20., curl=22.), 'owen': dict(knees=74., bend=92., drop=26., curl=30.),
        'sol': dict(knees=40., bend=58., drop=16., curl=20.), 'ora': dict(knees=56., bend=74., drop=18., curl=20.)}


def lies(who):
    b = PEOPLE[who]
    return b, lying(b, **LIES[who])
