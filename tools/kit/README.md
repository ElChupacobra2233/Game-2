# The room kit

From boxes to a lit room. Everything runs from the root of the repository; `py` is a Python 3.13 with
`tools/kit/requirements.txt` (`python3 -m venv venv && venv/bin/pip install -r tools/kit/requirements.txt`).

| | what | command | time |
|---|---|---|---|
| 1 | begin: a plain room with table, note and lantern that runs as it is | `py tools/kit/start.py school` | 0 |
| 2 | papers, labels, signs: `tools/town/school/prints_of.py` | `py tools/town/school/prints_of.py` | seconds |
| 3 | the model: `tools/town/school/set.py` | `py tools/town/school/set.py` | 1 to 20 s |
| 4 | the light: `tools/town/school/plan.py` | `py tools/kit/light.py school --draft` | 15 to 60 s |
| 5 | bring it into the game | `godot --headless --path game --import` | 20 to 60 s |
| 6 | look: `tools/town/school/views.gd` | `godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 --resolution 1600x900 -s ../tools/kit/look.gd -- school /tmp/shots [view ...]` | 1 to 2 min |
| 7 | light for keeps, once, before the last commit | `py tools/kit/light.py school` | 3 to 10 min |

Between 3 and 4, `py tools/kit/peek.py school 1,1.5,2 0,.8,0 out.png [--state= --fov=]` shows the bare model
in seconds: eye, point looked at, picture. What is red there is seen from behind and has to be turned round.

Change the model, and steps 3 to 6 follow again: the light belongs to exactly that model. `--middle` lies
between draft and keeps (room six: 1 min for each state on a quiet machine, 5 on a busy one). If only `wear()` in the plan
has changed, `py tools/kit/light.py school --wear` renews grime, damp and wear in seconds. Commit `.import`
and `.uid` files, never `build/` or `.godot/`.

Model and light always go into a shared tree together. While others work there, build and trace in a copy of
your own (tools, `game/`, `build/town/school`), import it there, and copy everything over at the end.

In `place.gd`:

```gdscript
const PlaceLight := preload("res://town/place_light.gd")
var light
func build() -> void:
	light = PlaceLight.new(self,"res://town/school")
	var set_: Node3D = (load("res://town/school/set.glb") as PackedScene).instantiate()
	add_child(set_)
	light.dress(set_)             # finishes on everything; colliders are yours, _hit() and _soft()
func leave() -> void: light.close()
```

`light.level(0,.5)` dims lamp group 0. `light.loose(set_.get_node("lantern"),1.)` tells a part that it no
longer stands where it was traced, so it takes the light of the place where it is now; use 0 to 1 while it
moves off. The model may have several states: `shop.fixture(..., states="b")` stands there only in b, and
`light.py school --state b` traces it. `light.ready("b")` in `build()` loads it, `light.turn_to("b",set_)`
changes light and things within one frame. `light.swell(node,middle,reach,by)` lifts cloth for a breath. The
place may stand turned: whatever `PlaceLight.new()` gets carries the numbers of the model. `light.dress()`
also takes the path of a finish table of another place. The flashlight works on everything by itself; its returned glow needs
colliders on walls, floor and large things.

## How it works

`Shop.fixture(name, at, yaw, moves=False)` is a thing, `.add(stock, shapes...)` gives it matter. What stands
still becomes one mesh; with `moves=True` it is a node with its pivot at `at`. Nobody unwraps anything: flat
faces from about 5 by 5 cm get a place on the light sheet, everything else keeps its light in its corners.
Walls must look into the room (`wall`, `quad`, `panel`), solid things outwards (`outwards(mesh)` turns them),
and nothing may stand with its back to the player: cloth and paper are seen from both sides, the rest is not.

`corner=` of a fixture sets the metres between two corners that keep light (.16; .5 for plain furniture saves
half the triangles). `Shop("school", density=72.)` sets the pixels of light for each metre (128 without it):
where all shadows are soft 72 looks the same and takes a third of the memory. Wear has half of that: a
floor with footprints is a fixture of its own with `density=144.`. `casts=False` is for things that are
carried off, `seen=False` for somebody whose model comes later: they only shade the traced light.
`other(path)` reads the shapes of any GLB. Without a script a picture shows the model as it is; with
`const STAGE := "res://town/school/hall.gd"` in `views.gd` it shows a room with a script of its own, and
`"do":[["open",true,0.]]` of a view calls it. `tools/town/motel/check.gd` shows how to run through everything
that such a room can do, without a window, in a few seconds.

Cloth: `curtain(wide, high, full, pleats)` of `cloth.py` hangs one, `piece()` and `drape(cloth, pins, solid)`
lay any other. The solver takes 5 to 20 s once and is kept in `build/town/cloth`.

`stock.py` lists the stocks: `laid` finishes lie in metres by position (walls, floors) or by texture place
(wood, cloth), `part` is a colour with a grain for small things. Your own: `shop.stock("locker", laid("enamel",
(.8,.8), tint=(.5,.62,.55), by="uv"))` or `shop.stock("chalk", part("d8d4c8", .9))`. A sheet of your own: see
the end of `sheets.py`, `save(ROOT/"game/town/school/floor", s, colour, rough, height)`, then
`laid("res://town/school/floor", (metres, metres))`. All sheets at a glance: `py tools/kit/sheets.py --look`.

`plan.py`: `BOX` and `VIEW`, up to eight lamps (`ball rod pane sky`) in up to four groups, and `wear(p, n,
contact)`: grime, damp and wear as a function of the place in metres. That is where a room gets its history.
`through(lamp, corner, a, b, mask)` lets a lamp count only through one opening, so that the game can shut a
door: give it a group of its own and turn that down. `outline(mesh, corner, a, b)` makes the mask of somebody
who stands in it. `STATE` holds the state that is being traced, for `wear`.
White paper under a good desk lamp has a brightness of 1; a weak lamp in a dark house gives .1 to .4 at 1 m.

`relief.put(shop, at, yaw)` lays the folded gray blanket with the cup.

## Fixed from now on

Names and meaning of: everything used above; `Shop fixture add stock export`; the shapes in `shapes.py`; the
fasteners, `conduit cable coil outlet switchplate strap fix put` in `shop.py`; the stock names in `stock.py`
(colours may still improve); `Prints page card wrap`; `BOX ROOM VIEW CELL LAMPS wear` (or `lamps(state)`);
`PlaceLight` `dress level level_all loose ready turn_to swell make close`; `curtain piece drape`; `other`; `through outline`; for own shaders `PLACE_VERTEX` and
`PLACE_SURFACE(colour, rough, metal, cavity, glow)` from `place_light.gdshaderinc`; the globals `place_*`.

## Budget of a place

160,000 triangles, 45 MB of files, 60 MB of pictures in memory (one finish of `sheets.py` takes 3 to 7),
500 draws, at most 13 pictures in a solid finish and 9 in a blended one (light and flashlight take 7).
`py tools/kit/weigh.py school` counts pictures, files and triangles. What helps: a lower `density`, no finish
of its own for a floor behind a half-shut door (`part` colours will do), one plain cloth for two things in two tints.

## Known rough edges

- Draft light is blotchy on large walls. `--middle` and the final dose are not.
- Things that move throw no shadow of traced light where they go, only that of the flashlight.
- One picture for reflections per place, taken at `VIEW`: in a second room polished things mirror the first.
- `clear` is a pale solid plastic. What one looks through is `glass()`: lenses, tumblers, panes.
- The haze of the game lies on solid finishes only. A blended one needs `fog_disabled`, or it turns blue.
