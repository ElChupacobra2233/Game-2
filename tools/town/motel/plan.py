"""The light of room six: python tools/kit/light.py motel --state night [--draft]

Groups: 0 the lantern, the pilot flame of the heater and the gray night in the window, always on;
1 the green fir through the window, 2 through the open door, 3 through the door with Ora in it.
"""
import numpy as np
from light import ball, pane, through, outline
from shop import other, ROOT

STATE = "night"
BOX = ((-.93, -.06, -5.62), (2.97, 2.50, .12))
ROOM = ((-.83, 0, -3.90), (2.87, 2.44, -.08))
VIEW = (.9, 1.35, -2.2)
CELL = .085

DOOR = ((-.45, 0, 0), (.90, 0, 0), (0, 2.05, 0))
WINDOW = ((1.14, .94, .015), (1.41, 0, 0), (0, 1.09, 0))
FIR = pane((-2.7, .8, 12.5), (-2.0, 0, 0), (0, 3.0, 0), (.75, 8.4, 2.3), samples=48)
# The white boards over the gallery catch the fir too, and light the first steps inside.
SOFFIT = pane((-1.5, 2.45, .11), (3.0, 0, 0), (0, 0, 1.45), (.32, 2.9, .85), samples=48)
GRAY = pane((2.55, .94, .06), (-1.41, 0, 0), (0, 1.09, 0), (.60, .65, .68), group=0, samples=48)


def lamps(state):
    ora = other(ROOT/"game/town/people/outline_ora.glb").move(.02, 0, 0)
    fir = lambda group, gate, mask=None: dict(through(FIR, *gate, mask), group=group)
    return [ball((-.71, 1.150, -4.69), .013, (.80, .455, .195), group=0),
            ball((1.64, .53, -.46), .020, (.050, .0175, .0050), group=0),
            GRAY, fir(1, WINDOW), fir(2, DOOR), fir(3, DOOR, outline(ora, *DOOR)),
            dict(through(SOFFIT, *DOOR), group=2), dict(through(SOFFIT, *DOOR, outline(ora, *DOOR)), group=3)]


def wear(p, n, contact):
    """Grime, damp, worn and dust."""
    x, y, z = p.T
    up, side = n[:, 1] > .9, np.abs(n[:, 1]) < .5
    grime = np.clip((.64-contact)*1.25, 0, 1)+.30*np.exp(-y/.16)*side*(z > -4.0)
    # Hands: round the latch of the bathroom and the switch.
    grime += .55*np.exp(-((x+.665)/.10)**2-((y-1.18)/.13)**2)*(z > -.2)+.4*np.exp(-((x-1.62)/.07)**2-((y-1.02)/.2)**2)
    # Damp comes down behind the window and up through the front wall.
    wave = .5+.5*np.sin(x*5.3+1.2)*np.sin(x*2.1+z*3.7)
    damp = np.clip(1.15-y/(.30+.32*wave), 0, 1)*side*(z > -.3)*.8
    damp += .75*np.clip(1-np.hypot((x-1.05)/.5, (y-2.44)/.45), 0, 1)*(z > -.3)
    # The roof has leaked twice. Each time the water left a brown edge where it dried last,
    # strong on one side, and a little of its colour within.
    for r, much, ox, oz, s, soft in ((1., .78, 0, 0, .0, .30), (.60, .66, -.12, .06, 3.7, .24)):
        dx, dz = x-2.05-ox, z+3.05-oz
        a = np.arctan2(dz, dx)
        inside = r-np.hypot(dx/.64, dz/.40)/(1+.12*np.sin(2*a+.7+s)+.08*np.sin(3*a+2.1+2*s)+.05*np.sin(5*a+4+s)+.03*np.sin(9*a+1+3*s)+.022*np.sin(16*a+2*s)+.014*np.sin(27*a+s))
        edge = np.where(inside > 0, .34+.66*np.exp(-np.maximum(inside, 0)/soft), np.exp(-(inside/.030)**2))
        grime = np.maximum(grime, (y > 2.4)*much*edge*(.66+.34*np.sin(a+1.9*s+.6)))
    floor = up*(y < .02)
    # What boots and the rain carried in, and drops on the way to the chair.
    door = np.hypot(x/.72, (z+.18)/.86)*(1+.12*np.sin(np.arctan2(z+.2, x)*4+1))
    damp += floor*np.clip(1.5-1.25*door, 0, 1)
    # Two wet soles, left and right, that stop at the chair and do not come back.
    a, b = np.array([-.05, -.62]), np.array([.24, -3.30])
    way = (b-a)/np.linalg.norm(b-a); side = np.array([-way[1], way[0]])
    print_ = np.zeros_like(x)
    for i in range(6):
        m = a+(b-a)*i/5+side*(.085 if i % 2 else -.085)
        u, v = (x-m[0])*way[0]+(z-m[1])*way[1], (x-m[0])*side[0]+(z-m[1])*side[1]
        v = v-(.012 if i % 2 else -.012)*np.sign(u)
        sole = np.maximum(1.2-np.hypot((u-.060)/.098, v/.046), 1.2-np.hypot((u+.108)/.040, v/.033))
        sole = np.maximum(sole, 1.1-np.maximum(np.abs(u+.05)/.075, np.abs(v-(.014 if i % 2 else -.014))/.018))
        print_ = np.maximum(print_, np.clip(sole*2.2, 0, 1)*(.95-.07*i))
    damp = np.maximum(damp, floor*print_)
    rng = np.random.default_rng(6)
    for i in range(9):
        cx, cz = (a+(b-a)*rng.random()+side*rng.normal(0, .17)).tolist()
        damp = np.maximum(damp, floor*.7*np.exp(-(((x-cx)**2+(z-cz)**2)/rng.uniform(.007, .014)**2)**2))
    if STATE == "gone":
        # Where she sat, what ran off to the carpet, and where her arm lay on the bed.
        seat = (np.abs(y-.452) < .012)*np.clip(2.3-2.*np.hypot((x-.125)/.185, (z+3.80)/.165)*(1+.10*np.sin(np.arctan2(z+3.80, x-.125)*3)), 0, 1)
        arm = (np.abs(y-.60) < .16)*np.clip(1.7-1.3*np.hypot((x+.03)/.15, (z+4.23)/.13), 0, 1)
        damp = np.maximum(np.maximum(damp, .95*seat), arm)+floor*np.clip(1.6-1.5*np.hypot((x-.19)/.36, (z+3.68)/.30), 0, 1)
    path = np.exp(-((x-.28-.10*np.sin(z*2))/.52)**2)*(z > -3.6)+.7*np.exp(-((x-1.9)/.42)**2-((z+3.1)/.9)**2)
    return grime, damp, .38*path*floor, .7*(y > .5)*up
