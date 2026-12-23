"""The model of NAME: python tools/town/NAME/set.py

x runs east, z south, y up, all in metres and measured from the middle of the place as it
stands in the game. A wall is flat and looks into the room.
"""
import sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1]/"kit")]
from shop import *
from prints_of import sheet

W, D, H = 4., 5., 2.44			# The room: from x 0 to W, z 0 to D.
DOOR = (1.5, 0., .864, 2.032)		# In the south wall: left, foot, width, height.
shop = Shop("NAME")


def shell():
    fx = shop.fixture("shell")
    # wall() is cut along X and looks along +Z, turn it to where it belongs.
    fx.add("plaster", wall((W, H)))								# north
    fx.add("plaster", wall((W, H), [DOOR]).turn("y", 180).move(W, 0, D))				# south
    fx.add("plaster", wall((D, H)).turn("y", 90).move(0, 0, D))						# west
    fx.add("plaster", wall((D, H)).turn("y", -90).move(W, 0, 0))						# east
    fx.add("linoleum", quad((0, 0, D), (W, 0, 0), (0, 0, -D)))
    fx.add("ceiling", quad((0, H, 0), (W, 0, 0), (0, 0, D)))
    # Behind the door it is dark. Nothing may show its back.
    x, _, w, h = DOOR
    x = W-x-w
    fx.add("seal", box(w, h, .01, .001).move(x+w/2, h/2, D+.12))
    # Skirting: a moulding swept along each wall. Its section is (out from the wall, up).
    skirt = [(0, 0), (.014, 0), (.014, .075), (.010, .088), (.004, .094), (0, .094)]
    for length, yaw, at in ((W, 0, (0, 0, 0)), (D, 90, (0, 0, D)), (D, -90, (W, 0, 0))):
        fx.add("oak", run([(a, b) for a, b in skirt], 0, length, .002).turn("y", yaw).move(*at))


def table():
    fx = shop.fixture("table", at=(1.2, 0, 1.6), yaw=12)
    fx.add("walnut", box(1.1, .028, .65, .004).move(0, .735, 0))
    for x in (-.50, .50):
        for z in (-.27, .27): fx.add("walnut", lathe([(0, 0), (.016, 0, .002), (.021, .72), (0, .72)], 16).move(x, 0, z))
    fx.add("print", sheet.card("note", curl=.012).turn("x", -90).turn("y", 20).move(.25, .7505, .1))


def lantern():
    # moves=True: a node of its own in the game, measured from its pivot.
    fx = shop.fixture("lantern", at=(1.05, .749, 1.5), moves=True)
    fx.add("enamel_green", lathe([(0, 0), (.055, 0, .004), (.055, .045, .004), (.030, .058), (0, .058)], 40), lathe([(0, .185), (.050, .185, .003), (.046, .205), (.020, .222), (0, .224)], 40))
    fx.add("glass", lathe([(.036, .058), (.040, .12), (.036, .185)], 40, .001))
    # The burning tube: round, and nowhere quite as thick as elsewhere.
    y = np.linspace(0, 1, 25)
    thick = .0108*np.sqrt(np.clip(1-(2*y-1)**8, 0, 1))*(1+.05*np.sin(9*y+1)+.03*np.sin(23*y))
    fx.add("mantle", lathe([(max(float(r), .0004), .076+.088*float(h), .004) for r, h in zip(thick, y)], 28, .004))
    fx.add("steel", tube([(-.052, .20, 0), (-.060, .27, 0), (0, .325, 0), (.060, .27, 0), (.052, .20, 0)], .0022, .0022, 8))


shop.stock("mantle", glow("ffc887", group=0, power=9.))
if __name__ == "__main__":
    shell(); table(); lantern()
    shop.export()
