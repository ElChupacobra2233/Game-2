"""The light of Alice Dunn's house: python tools/kit/light.py house --draft [--state b]

State "a": the left curtain is closed. "b": it is drawn, and the headlight of the truck
comes in low over the boots.
"""
import numpy as np
from light import ball, rod, pane, sky

BOX = ((-3.02, .26, -8.05), (1.95, 5.46, .15))
ROOM = ((-1.80, .36, -7.80), (1.70, 2.74, -4.06))
VIEW = (-.1, 1.75, -5.9)
CELL = .10

LAMPS = [
    ball((1.30, 1.305, -5.05), .010, (.70, .41, .185), group=0),			# oil lamp, wick low
    rod((-1.932, 2.958, -1.46), (-1.932, 2.958, -.74), .004, (.15, .086, .035), group=1, samples=96),	# what comes under her door
    ball((.72, .93, 15.25), .075, (190., 165., 120.), group=2, samples=16),		# the good headlight
    sky((.010, .0112, .0122), (.019, .0212, .0230), group=3),
    pane((-2.935, 3.46, -2.92), (0, 0, -.36), (.40, .55, 0), (6.5, 7.6, 8.6), group=3, samples=32),	# the small window on the stair, down onto the steps
    pane((-1.50, 1.05, -.30), (0, 1.35, 0), (.17, 0, 0), (6., 6.8, 7.4), group=3, samples=24),	# past the edge of the right curtain, along the sofa
    pane((.59, 4.05, -1.75), (0, 0, .62), (0, .80, 0), (1.5, 1.75, 1.95), group=3, samples=24),	# her window, seen only when she is gone
    pane((-1.3, 2.70, -3.6), (2.9, 0, 0), (0, 0, 3.0), (.070, .080, .090), group=3, samples=24),	# black is not empty: what the night leaves in the parlor
]


def wear(p, n, contact):
    """Seventy years: feet, water from the roof, hands along the stair."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    up, side = n[:, 1] > .9, np.abs(n[:, 1]) < .5
    low = np.where(y > 2.9, y-2.94, y-.36)
    bell = lambda a, b, r: np.exp(-(((x-a)**2+(z-b)**2)/r**2))
    grime = np.clip((.62-contact)*1.15, 0, 1)
    grime += .30*np.exp(-np.maximum(low, 0)/.14)*side
    grime += .5*np.exp(-((x-1.4)**2+(z+5.5)**2)/.35)*side*(y > 1.2)*(y < 2.7)		# smoke and fat round the range
    grime += .35*np.exp(-((z+5.17)/.5)**2)*(np.abs(y-1.4) < .35)*side*(x < -1.7)*(x > -1.95)	# hands at the way to the stair
    grime += .4*(x < -2.85)*np.exp(-((y-(1.34+(z+4.6)*.896))/.13)**2)			# along the rail
    leak = np.clip(1.4*bell(-.55, -7.35, .42)-.35, 0, 1)
    damp = leak*((n[:, 1] < -.9)+.35*up)
    damp += .8*np.exp(-((x+.55)/.22)**2)*(z < -7.7)*side*np.clip((y-1.4)/1.3, 0, 1)		# down the wall behind it
    damp += 1.5*bell(1.0, -.30, .32)*(y < .8)*(z > -1)		# where the boots drip
    path = np.maximum.reduce([bell(.75, -7.2, .55), bell(.35, -6.3, .55), bell(-.4, -5.7, .5), bell(-1.3, -5.25, .45), bell(.1, -4.4, .55), bell(.75, -6.7, .5)*.9])
    path = np.maximum(path*(y < 1), .8*np.exp(-((x+2.41)/.22)**2)*(y > 2.8))*up
    return np.clip(grime, 0, 1), np.clip(damp, 0, 1), .7*path, 0*grime
