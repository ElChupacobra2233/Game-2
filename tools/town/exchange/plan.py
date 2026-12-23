"""The light of the old exchange: python tools/kit/light.py exchange --draft"""
import sys
from pathlib import Path
import numpy as np
sys.path.append(str(Path(__file__).resolve().parent))
import wardrobe
from light import ball

BOX = ((-1.15, -.1, -6.4), (10.3, 3.45, -.1))
ROOM = ((2.2, 0, -6.2), (10.2, 3.35, -.2))
VIEW = (6.24, 1.35, -3.6)
CELL = .10

# One pendant over the seventh position. Its shade is part of the model.
# The one good headlight of the truck looks at the front door. Through its glass it
# finds the coats, until the water has it: group 1.
_truck, _door = np.array((2.78, .15, 8.95)), np.array((.05, 1.45, -.1))
_way = (_door-_truck)/np.linalg.norm(_door-_truck)
LAMPS = [ball((6.24, 2.035, -4.45), .029, (2.0, 1.32, .66), group=0),
         ball(tuple(_truck), .07, (95., 78., 53.), group=1, aim=tuple(_way), shade=(.9955, .988))]


def wear(p, n, contact):
    """Nobody has cleaned here since 1965, and the roof has let water in at the east end."""
    up = n[:, 1] > .9
    grime = np.clip((.62-contact)*1.2, 0, 1)+.30*np.exp(-np.clip(p[:, 1], 0, None)/.14)*(np.abs(n[:, 1]) < .5)+.18*up*(p[:, 1] < .05)
    damp = np.exp(-((p[:, 0]-9.6)/.7)**2-((p[:, 2]+5.4)/.8)**2)*(n[:, 1] < -.5)*.7
    # Boots of eleven women: along the chairs, through the doorway and to the coats.
    path = np.exp(-((p[:, 2]+3.55)/.38)**2)*(p[:, 0] > 1.)+np.exp(-((p[:, 0]-.35)/.40)**2)*(p[:, 0] < 2.)
    cloth = wardrobe.wear(p, n)		# Sixty years of dust on the shoulders, and one coat that is wet.
    return np.maximum(grime, cloth[:, 0]), np.maximum(damp, cloth[:, 1]), np.maximum(.55*np.clip(path, 0, 1)*up, cloth[:, 2]), 0*grime
