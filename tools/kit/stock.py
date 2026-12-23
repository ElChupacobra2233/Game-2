"""What things are made of. One table for the model, for the traced light and for
the game, so that no number is kept twice.

laid(...)   a finish in metres from sheets.py: walls, floors, boards, cloth
part(...)   plain stuff of small parts: a colour, how rough, how much metal, a grain
A place adds its own with shop.stock("name", laid(...)) or part(...).
Colours are what the eye sees, 0 to 1 or "8a7c60".
"""
import json
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
MEANS = HERE/"means.json"		# Written by sheets.py: the mean colour of every finish.
GRAIN = {"plain": 0, "metal": 1, "paint": 2, "rubber": 3, "paper": 4, "cloth": 5, "wood": 6, "plastic": 7, "wax": 8}


def colour(c):
    if isinstance(c, str): c = [int(c[i:i+2], 16)/255 for i in (0, 2, 4)]
    return np.asarray(c, float)


def linear(c):
    c = colour(c)
    return np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)


def laid(sheet, size, tint=(1., 1., 1.), rough=1., relief=1., by="place", thin=0., sheen=0., worn="base", wear=1., wet=0., spin=0., cast=True, grit=.5):
    """A tiled finish. size: metres that one repeat covers (across, up). by: "place" lays it
    by where the surface is, "uv" by the texture places of the mesh in metres. thin: share
    of light that goes through. sheen: the pale rim of cloth. worn: colour under the finish
    where wear.py says it is gone. spin: quarter turns of the sheet."""
    return {"kind": "laid", "sheet": sheet, "size": size, "tint": colour(tint).tolist(), "rough": rough, "relief": relief, "by": by,
            "thin": thin, "sheen": sheen, "worn": worn, "wear": wear, "wet": wet, "spin": spin, "cast": cast, "grit": grit}


def part(c, rough=.6, metal=0., grain="plain", thin=0., cast=True):
    return {"kind": "part", "colour": colour(c).tolist(), "rough": rough, "metal": metal, "grain": grain, "thin": thin, "cast": cast}


def printed(rough=.7, thin=0., relief=1., atlas=""):
    """Whatever is cut out of the atlas of the place (prints.py), or out of another one."""
    return {"kind": "print", "rough": rough, "thin": thin, "relief": relief, "cast": True, "atlas": atlas}


def glass(tint=(.92, .97, .95), rough=.06, haze=.04):
    """Clear or dirty glass, water, a tube. Drawn last, throws no shade."""
    return {"kind": "glass", "tint": colour(tint).tolist(), "rough": rough, "haze": haze, "cast": False}


def glow(c, group=0, power=1., thin=0.):
    """Something that shines by itself. group: which level of the place drives it."""
    return {"kind": "glow", "colour": colour(c).tolist(), "group": group, "power": power, "cast": False}


STOCKS = {
    # Metal.
    "steel": part("9a9b98", .38, 1., "metal"), "chrome": part("c9ccce", .14, 1., "metal"), "brass": part("b48a45", .34, 1., "metal"),
    "zinc": part("8b8f90", .52, 1., "metal"), "nickel": part("b8b2a4", .26, 1., "metal"), "aluminium": part("b4b6b6", .42, 1., "metal"),
    "iron": part("3a3835", .62, .5, "metal"), "rust": part("5d3a22", .92, .1, "metal"), "copper": part("9c5b3a", .40, 1., "metal"),
    # Paint on metal: the arris lets the steel through.
    "enamel_white": part("cfcabb", .34, 0., "paint"), "enamel_green": part("41543f", .42, 0., "paint"), "enamel_black": part("1b1b1a", .40, 0., "paint"),
    "enamel_grey": part("6d706c", .48, 0., "paint"), "enamel_red": part("7e1f18", .40, 0., "paint"), "enamel_brown": part("4a3627", .46, 0., "paint"),
    "enamel_cream": part("c3b68f", .40, 0., "paint"),
    # Plastic, rubber, cable.
    "ivory": part("c8bb98", .46, 0., "plastic"), "bakelite": part("1f1712", .28, 0., "plastic"), "black": part("191918", .50, 0., "plastic"),
    "clear": part("b9c0b8", .30, 0., "plastic"), "rubber": part("1d1c1b", .78, 0., "rubber"), "cord": part("241f1a", .62, 0., "rubber"),
    "seal": part("0b0b0b", .95, 0., "rubber"), "beige": part("b5a582", .52, 0., "plastic"),
    # Wood, paper, cloth of small parts.
    "pine": part("a07a4c", .62, 0., "wood"), "oak": part("7c5a35", .55, 0., "wood"), "walnut": part("4a3120", .48, 0., "wood"),
    "card": part("9a835c", .88, 0., "paper"), "paper": part("d5cfbb", .84, 0., "paper", .18), "wool": part("6a6a66", .95, 0., "cloth"),
    "linen": part("c9c3b2", .92, 0., "cloth", .12), "porcelain": part("dcd8cb", .16, 0., "plastic"), "wax": part("d9cfae", .5, 0., "wax", .2),
    "print": printed(),
    "glass": glass(), "water": glass((.96, .98, .97), .02, .0),
}

STOCKS |= {
    # Tiled finishes of sheets.py. The sizes belong to the sheets.
    "plaster": laid("plaster", (2.4, 2.4), worn="b9b1a0"), "ceiling": laid("ceiling", (2.4, 2.4), worn="a89f8a"),
    "panelling": laid("panelling", (1.22, 2.44), worn="8a6a45"), "wallpaper": laid("wallpaper", (1.06, 1.06), worn="b7ab92"),
    "linoleum": laid("linoleum", (1.83, 1.83), worn="4a3a28"), "vinyl": laid("vinyl", (1.22, 1.22), worn="2e2a26"),
    "carpet": laid("carpet", (.90, .90), worn="6b5a40", sheen=.25), "concrete": laid("concrete", (2.4, 2.4), worn="77736a"),
    "concrete_paint": laid("concrete_paint", (2.4, 2.4), worn="77736a"), "block": laid("block", (1.219, 1.219), worn="8b877c"),
    "brick": laid("brick", (1.016, 1.016), worn="8b877c"), "varnish": laid("varnish", (.60, 2.40), by="uv", worn="8a6a45"),
    "woodpaint": laid("woodpaint", (.60, 2.40), by="uv", worn="9a7a52"), "enamel": laid("enamel", (.80, .80), by="uv", worn="5a4a3c"),
    "tile": laid("tile", (.864, .864), worn="8b877c"), "upholstery": laid("upholstery", (.40, .40), by="uv", sheen=.35),
    "sheet": laid("bedlinen", (.60, .60), by="uv", thin=.10, sheen=.15), "blanket": laid("blanket", (.50, .50), by="uv", sheen=.45),
    "chenille": laid("chenille", (.64, .64), by="uv", sheen=.4), "curtain": laid("curtain", (.60, .60), by="uv", thin=.16, sheen=.2),
    "knit": laid("knit", (.20, .20), by="uv", sheen=.4), "leather": laid("leather", (.50, .50), by="uv"),
}


def means():
    return json.loads(MEANS.read_text()) if MEANS.exists() else {}


def albedo(stock, known=None):
    """Linear colour that a stock gives back to the light."""
    known = means() if known is None else known
    if stock["kind"] == "laid":
        mean = known.get(stock["sheet"], known.get(stock["sheet"].split("/")[-1], [.25, .23, .2]))
        return np.clip(np.asarray(mean)*linear(stock["tint"]), .01, .9)
    if stock["kind"] == "part":
        return np.clip(linear(stock["colour"])*(1.-.35*stock["metal"]), .01, .9)
    if stock["kind"] == "print":
        return np.asarray(known.get("print", [.45, .42, .34]))
    return np.zeros(3)
