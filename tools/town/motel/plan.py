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
GRAY = pane((2.55, .94, .06), (-1.41, 0, 0), (0, 1.09, 0), (.42, .52, .60), group=0, samples=48)


def lamps(state):
    ora = other(ROOT/"game/town/people/outline_ora.glb").move(.02, 0, 0)
    fir = lambda group, gate, mask=None: dict(through(FIR, *gate, mask), group=group)
    return [ball((-.71, 1.150, -4.69), .013, (.80, .455, .195), group=0),
            ball((1.64, .53, -.46), .020, (.050, .0175, .0050), group=0),
            GRAY, fir(1, WINDOW), fir(2, DOOR), fir(3, DOOR, outline(ora, *DOOR))]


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
    stain = np.hypot((x-2.05)/.62, (z+3.05)/.42)*(1+.16*np.sin(np.arctan2(z+3.05, x-2.05)*5))
    damp += (y > 2.4)*(.55*np.exp(-((stain-1.)/.10)**2)+.28*(stain < 1))
    floor = up*(y < .02)
    # What boots and the rain carried in, and drops on the way to the chair.
    door = np.hypot(x/.72, (z+.18)/.86)*(1+.12*np.sin(np.arctan2(z+.2, x)*4+1))
    damp += floor*np.clip(1.5-1.25*door, 0, 1)
    rng = np.random.default_rng(6)
    t = np.linspace(0, 1, 34)
    drops = np.zeros_like(x)
    ends = (.30, -3.25) if STATE == "gone" else (.72, -2.95)
    for q in t:
        cx, cz = .05+(ends[0]-.05)*q+rng.normal(0, .10), -.7+(ends[1]+.7)*q+rng.normal(0, .06)
        drops = np.maximum(drops, .85*np.exp(-(((x-cx)**2+(z-cz)**2)/rng.uniform(.025, .075)**2)**2))
    damp += floor*drops
    if STATE == "gone": damp += floor*np.clip(1.6-1.5*np.hypot((x-.19)/.36, (z+3.68)/.30), 0, 1)
    path = np.exp(-((x-.28-.10*np.sin(z*2))/.33)**2)*(z > -3.6)+.9*np.exp(-((x-1.9)/.30)**2-((z+3.1)/.8)**2)
    return grime, damp, .85*path*floor, .7*(y > .5)*up
