"""Workshop of the old exchange: the shapes and the exporter of the hall, with
the walls of this building. Each set is one file of models, one node for every
stock of every fixture, called fixture__stock.

	import shop
	fx = shop.Fixture("stool", at=(6.2, 0, -3.7), yaw=20)	# metres of PLAN.md
	fx.add("oak", box(.3, .03, .3))
	shop.ship("board")	# game/town/exchange/board.glb
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools/station"))
import numpy as np  # noqa: E402,F401
import hall_set as hall  # noqa: E402
from hall_shapes import *  # noqa: E402,F401,F403
from hall_set import Fixture, crush, eased, facing, fix, gleam, knuckle, rivet, rubs, screw, shy, slab  # noqa: E402,F401

FOLDER = ROOT/"game/town/exchange"
hall.fixtures.clear()


def wall(low, high):
    size = [b-a for a, b in zip(low, high)]
    return box(*size, .001).move(*[(a+b)/2 for a, b in zip(low, high)])


def walls():
    """What shades the models from their surroundings. Same numbers as shell.gd."""
    out = [wall((-1.23, -.3, -6.4), (10.4, 0, 0)), wall((-1.23, 0, -6.4), (-1.03, 3.5, 0)), wall((10.2, 0, -6.4), (10.4, 3.5, 0)),
           wall((-1.03, 0, -5.4), (2., 3.5, -5.2)), wall((-1.23, 2.07, -.2), (.78, 3.5, 0)), wall((.78, 0, -.2), (2.35, 3.5, 0)),
           wall((2.35, 0, -.2), (10.4, .92, 0)), wall((2.35, 1.97, -.2), (10.4, 3.5, 0)),
           wall((2., 0, -6.4), (10.2, 1.25, -6.2)), wall((2., 2.9, -6.4), (10.2, 3.5, -6.2)),
           wall((2., 0, -2.7), (2.2, 1., -.2)), wall((2., 2.1, -4.25), (2.2, 3.5, -.2)), wall((2., 0, -.9), (2.2, 3.5, -.2)),
           wall((2., 0, -3.3), (2.2, 3.5, -2.7)), wall((2., 0, -6.2), (2.2, 3.5, -4.25)), wall((-7.8, -1., 0), (11.4, -.72, 14.))]
    return out


def ship(name, shade=True, reach=.13, extra=()):
    """Shelter from the neighbours, then the file."""
    if shade: hall.shelter(walls=walls()+list(extra), reach=reach)
    hall.export(FOLDER/f"{name}.glb", f"tools/town/exchange/{name}_set.py")
