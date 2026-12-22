"""Where things are in the line room, in metres of the station.

wing_set.py builds the shell from these numbers, wing_finishes.py paints the
sheets that lie on its walls, and wing_light.py puts the lamps where the
fixtures hold them.
"""
import numpy as np

WEST, EAST, NORTH, SOUTH, HEIGHT = 1.056, 4.75, 4.156, 7.97, 2.85
DADO = .904					# The walls are blue-green gloss up to here.
# The passage to the hall: its near and far jamb, its height and its hall side.
NEAR, FAR, LINTEL, SILL = 5.16, 6.10, 2.15, .92

# Two T12 tubes on the strip fixture, the clean one on the north side.
FIXTURE = np.array([2.653, 2.529, 5.223])
TUBE = .0185
NEW = np.array([[1.993, 2.455, 5.137], [3.313, 2.455, 5.137]])
OLD = np.array([[1.993, 2.455, 5.309], [3.313, 2.455, 5.309]])

# Four showcase lamps in the hood over the board, along Z.
HOOD = np.array([4.107, 2.231, 6.010])
ROW = [5.33, 5.783, 6.237, 6.69]
LAMP = np.array([.0145, .068])		# Radius and half length of the glass.
LAMP_AT = np.array([4.118, 2.214])

# The emergency lens looks into the room from above the doorway.
LENS = np.array([1.112, 2.412, 5.63])

# Three things in this room are looked at from close by: the board, the sloping
# face of the console and the terminal frame. Middle, width and height of each.
BOARD, BOARD_SIZE = np.array([4.466, 1.460, 6.010]), (2.26, 1.33)
PANEL, PANEL_SIZE, PANEL_TILT = np.array([2.18, 1.148, 4.671]), (1.46, .86), .286
RACKS, RACKS_SIZE = np.array([2.813, 1.678, 7.925]), (1.89, 1.12)
PANEL_UP = np.array([0., np.cos(PANEL_TILT), -np.sin(PANEL_TILT)])
PANEL_OUT = np.array([0., np.sin(PANEL_TILT), np.cos(PANEL_TILT)])

# Where the pipes on the meter cabinet meet the slab. _racks() ends them at 2.66.
RISERS = ((3.492, 4.298), (3.777, 4.298))
