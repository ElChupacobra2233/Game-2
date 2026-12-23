"""The light of NAME: python tools/kit/light.py NAME --draft"""
import numpy as np
from light import ball, rod, pane, sky

BOX = ((-.1, -.1, -.1), (4.1, 2.54, 5.2))	# What the volume of light fills: the place and a hand's width more.
ROOM = ((0, 0, 0), (4., 2.44, 5.))		# The walls that polished things mirror.
VIEW = (2., 1.3, 2.6)				# From where their picture is taken: free air in the middle.
CELL = .08					# Of the volume. .08 for a room, .15 for a hall, .3 for a yard.

# group: up to four, 0 to 3, each with its own level in the game. Colours are the light
# that white paper gets one metre away from a ball or rod; for a pane its own brightness.
# White paper under a good desk lamp is 1. One weak lamp in a dark house is .1 to .4.
LAMPS = [
    ball((1.05, .87, 1.5), .014, (.34, .20, .085), group=0),
]


def wear(p, n, contact):
    """Grime, damp, worn and a spare one, 0 to 1, at points p of the place with normals n.
    contact is 1 in the open and falls to 0 in corners. Tell here what happened to the room."""
    grime = np.clip((.62-contact)*1.2, 0, 1)					# Corners, and under everything.
    grime += .35*np.exp(-p[:, 1]/.12)*(np.abs(n[:, 1]) < .5)			# Splashes over the floor.
    path = np.exp(-((p[:, 0]-2.0)/.45)**2)*(n[:, 1] > .9)			# Where everybody walks.
    return grime, 0*grime, .5*path, 0*grime
