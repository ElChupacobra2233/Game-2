"""The rooms of the old exchange for the room kit, in the metres of PLAN.md.

	python tools/town/exchange/set.py	# game/town/exchange/set.glb and jacks.json
	python tools/kit/light.py exchange --draft

The board comes from board_set.py, whose shapes are of the same kind as the kit's.
"""
import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
# board_set.py has a workshop called shop too, so the one of the kit goes by another name.
_spec = importlib.util.spec_from_file_location("kit_shop", ROOT/"tools/kit/shop.py")
kit = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(kit)
sys.path.insert(0, str(HERE))
import numpy as np  # noqa: E402
import board_set as board  # noqa: E402
import hall_set as hall  # noqa: E402
from kit_shop_names import MAP, add_stocks  # noqa: E402

shop = kit.Shop("exchange")
add_stocks(shop, kit)

ATLAS = json.loads((ROOT/"game/town/exchange/papers/prints.json").read_text())


def cell(name):
    """Left, top, width and height of a print, as shares of the atlas."""
    from PIL import Image
    wide, high = Image.open(ROOT/"game/town/exchange/papers/prints.png").size
    x, y, w, h = ATLAS[name]
    return (x+.5)/wide, (y+.5)/high, (w-1)/wide, (h-1)/high


def label(name, wide):
    """A flat print that looks along z, with its middle at the origin."""
    x, y, w, h = cell(name)
    high = wide*ATLAS[name][3]/ATLAS[name][2]
    a, b = wide/2, high/2
    return kit.Mesh([(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0)], [(0, 0, 1.)]*4, [(0, 1, 2), (0, 2, 3)], 1., [(x, y+h), (x+w, y+h), (x+w, y), (x, y)])


def whole(mesh):
    return kit.Mesh(mesh.p, mesh.n, mesh.t, mesh.e, mesh.uv, mesh.tone)


def put(title, name, at, yaw=0., moves=False, corner=.16, casts=True):
    """A fixture of board_set.py as one of the kit."""
    fx = shop.fixture(name, at, yaw, moves, corner=corner, casts=casts)
    for stock, parts in hall.fixtures[title].parts.items(): fx.add(MAP.get(stock, stock), *[whole(m) for m in parts])


BESIDE = 5		# The chair at her left hand. It does not stay where it is (board.gd).


def switchboard():
    board.bays(); board.fittings(); board.headset(); board.chair(); board.leavings(); board.cut_cord()
    for i in range(12): put("lit" if i == board.LIT else f"bay{(i*2+i//3) % 3}", f"position{i}", board.at(i), corner=.16 if i == board.LIT else .45)
    for title in ("ends", "backdoor", "rose", "lamp", "bulb", "leavings"): put(title, title, hall.fixtures[title].at)
    # The headset is on her head for most of the hour. Its shade goes with it (headset_shade.py).
    for title in ("headset", "key", "cut"): put(title, title, hall.fixtures[title].at, moves=True, casts=title != "headset")
    plug = hall.Fixture("plug", (board.at(board.LIT)[0]+.024, board.SHELF+.004, board.FACE+.068))
    shell, tip = board.plug(12)
    plug.add("jacketed", shell); plug.add("brass", tip)
    put("plug", "plug", plug.at, moves=True)
    # Eleven stand where eleven women have pushed them. One was pushed back.
    rng = np.random.default_rng(1965)
    chairs = []
    for i in range(12):
        at, yaw = (board.WEST+board.POSITION*(i+.5)+rng.uniform(-.02, .02), 0., -4.12+rng.uniform(-.015, .02)), rng.uniform(-7, 7)
        if i == board.LIT: at, yaw = (6.72, 0., -3.30), -128.
        elif i in (0, 9): continue
        put("chair", f"chair{i}", at, yaw, corner=.5, moves=i == BESIDE)
        chairs.append([round(at[0], 4), round(at[2], 4)])
    x, _, z = board.at(board.LIT)
    prints = shop.fixture("prints")
    prints.add("print", label("key_plate", .100).move(x+.130, 1.262, z+.0165))
    strips = [("dispatch", 10, 4), ("fir_bend", 0, 4), ("mill_orchards", 5, 4), ("packing_co", 15, 4), ("school", 0, 0), ("sheriff", 5, 0), ("county_hospital", 10, 0), ("grange_hall", 15, 0)]
    for name, i, row in strips:
        prints.add("print", label("strip_"+name, .078).move(x+board.LINE[i]+(.045 if name == "dispatch" else .033), board.ROWS[row]+.0318, z+.0006))
    # In the player's own hand, there as soon as a man has given his name. In the order of CALLERS.
    for k, man in enumerate((3, 6, 1, 5, 2, 4)):
        i, row = board.CALLS[k]
        side = -.125 if i < 10 else .125
        at = (x+float(np.clip(board.LINE[i], side-.088, side+.088)), board.ROWS[row]+.0318, z+.0010)
        shop.fixture(f"pencil{k}", at, moves=True, casts=False).add("print", label(f"pencil_{man}", .042))
    shop.fixtures["cut"].add("print", label("tag_0009", .030).turn("z", 4).move(.001, -.066, .0335))
    (shop.out/"jacks.json").write_text(json.dumps({"jacks": [[round(x+board.LINE[i], 5), round(board.ROWS[r], 5), round(z+.0015, 5)] for i, r in board.CALLS], "chairs": chairs})+"\n")


if __name__ == "__main__":
    import house_set
    import wardrobe
    everyone = [f"name_{n}" for n in ("koski", "oakes", "tveit", "halvorsen", "pruitt", "stroud", "lindgren", "parr", "rowe", "brandt", "severn", "mccabe")]
    given = {house_set.cards: lambda: house_set.cards(shop, lambda i: cell(everyone[i])), house_set.clock: lambda: house_set.clock(shop, cell("dial"), cell("clock_plate"))}
    for make in house_set.ALL: given.get(make, lambda: make(shop))()
    wardrobe.coats(shop); wardrobe.raincoat(shop)
    switchboard()
    shop.export()
