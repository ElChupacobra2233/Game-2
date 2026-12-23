"""Who is where, and how they hold themselves. Everything that decides a figure stands here.

seat    height of what somebody sits on over the floor
"""
import numpy as np

import bodies
from bodies import PEOPLE, joints, lying, on_floor, sitting, standing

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
    'sol': (dict(look=44., bent=24., drop=22., lean=-10., apart=.10), dict(on='chair', bent=30., drop=34., lean=26., apart=.14, hands='thighs')),
    'dell': (dict(look=38., bent=14., drop=10., lean=-16., apart=.17), dict(on='chair', bent=16., drop=18., lean=6., apart=.19, hands='breast')),
    'lyle': (dict(look=52., bent=20., drop=16., lean=-10., apart=.10), dict(on='floor', up=.45, bent=24., drop=26., tilt=-6., look=-8.)),
}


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
    p['grip_r'] = j['ribs'] + f['ribs'] @ np.array([-.10, -.03, .30]); p['pole_r'] = (-.55, -.85, -.25)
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
    b = PEOPLE['ora']
    p = standing(b, hips=(4., -2., 2.), loin=(0., -2., -2.), ribs=(0., 8., -1.), neck=(0., 6., 2.), head=(6., 4., 4.),
                 arm_l=(.30, -.95, .05), fore_l=(.05, -.95, .25), arm_r=(-.30, -.95, .05), fore_r=(-.05, -.95, .25))
    return b, p


def dell_stands():
    """behind the bars, one forearm up before his eyes"""
    b = PEOPLE['dell']
    p = standing(b, hips=(6., 2., 0.), loin=(0., 4., 0.), ribs=(6., 8., 0.), neck=(10., 6., 0.), head=(14., 6., 0.),
                 arm_l=(.22, -.97, .06), fore_l=(.02, -.95, .30))
    p['foot_l'] = (.17, b.foot, .03); p['foot_r'] = (-.15, b.foot, -.05)
    j, f = joints(b, p)
    p['grip_r'] = j['atlas'] + f['head'] @ np.array([.06, .10, .23]); p['pole_r'] = (-1., -.10, .35)
    p['hand_r'] = (.95, .25, -.05)
    return b, p


LIES = {'amos': dict(knees=48., bend=66., drop=20., curl=22.), 'owen': dict(knees=74., bend=92., drop=26., curl=30.),
        'sol': dict(knees=40., bend=58., drop=16., curl=20.), 'ora': dict(knees=56., bend=74., drop=18., curl=20.)}


def lies(who):
    b = PEOPLE[who]
    return b, lying(b, **LIES[who])
