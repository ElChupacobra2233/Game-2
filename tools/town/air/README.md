# Outdoors

Night, rain, road, ground, water, trees, lamps and roadside things for every place under the open sky. Everything goes through one node, `game/town/open_air.gd`. Nobody needs a shader of their own.

## From a gray ground to a wet road in the rain

`game/town/<place>/place.gd`:

```gdscript
extends "res://town/place.gd"
const OpenAir := preload("res://town/open_air.gd")
var air := OpenAir.new()
var road

func build() -> void:
	add_child(air)
	air.build(self)
	road = air.road([Vector3(0,0,30),Vector3(1,0,-10),Vector3(9,.6,-60)])
	air.pole(road.beside(24.,-7.),road.across(24.,-7.),0)        # carries lamp 0
	air.clearing(road.at(45.).origin,Vector2(100.,17.),PI/2.)    # what puddles mirror
	exit(self,road.beside(2.,0.)+Vector3.UP,Vector3(6.,2.,.6),"x>ride")

func enter(_way: String) -> Dictionary: return {"at":road.beside(6.,1.5)+Vector3.UP*.03,"yaw":0.}
```

A picture of it, with the flashlight:

```
tools/town/air/look.sh x --dir=/tmp/x "d=8,1.5:a=n" "d=20,1.5:a=n+torch" "p=2,1.51,-4:a=0,1,-12+drive" "d=20,0:a=down+torch+cost"
```

`d=20,1.5` stands 20 m along the road and 1.5 m to its right, `p=` is a point of the place, `a=` what is looked at (`n`, `s`, `up`, `down`, or a point; `a=44,-6.4:h=1.2` is 1.2 m over the ground there). After a plus: `torch`, `nobeam` (without what beams leave in the air), `drive` (head lamps of a moving car), `flash` (lightning), `dark` (lamps out), `calm` (the player has chosen Reduce flashes), `rain=.3`, `seq=5`, `cost`, `lin`; `seq=6+step=.09` walks on by 9 cm from frame to frame. `LOOK_SIZE=1120x630` is three times as fast as the full 1600 x 900. `LOOK_GAME=copy/game` takes another copy of `game/`, for something that nobody else should meet yet. If a picture never comes, a script stopped with an error: read what it printed. The place needs no story for it. `tools/town/walk.sh` walks the same place.

If your ground is made of gray boxes, give them a finish that is wet and answers the flashlight: `mesh.material_override = air.plain(Color("6b675e"),{"rough":.85})` and `mesh.layers = 1024`.

## Names that stay

These calls keep their names and arguments from now on. What they draw will get better. All points are local to the place, metres, `turn` is a bearing round y with 0 looking south (+z).

| Call | |
|---|---|
| `air.build(place, sky := true)` | first of all |
| `air.road(points, options := {})` | returns the road. Options: `left`, `right` = `"ditch"`, `"bank"`, `"flat"`, `"drop"`; `lines` 0 none, 1 broken, 2 double; `edges`; `faded` 0..1; `timber`; `walked`; `stream`; `traffic` 0..1; `open` share of the sky |
| `road.length`, `road.at(d)`, `road.beside(d, side)`, `road.near(point)` | the pose of its middle after d metres (-z ahead, x right); a point on the ground beside it, right is plus; how far along and how far to the side a point is |
| `road.facing(d)`, `road.across(d, side)` | the bearing of a sign that looks at whoever comes along; of a mailbox or pole on that side that looks at the road |
| `road.turnout(from, to, road.LEFT, wide, "gravel")`, `road.dip(from, to, deep)` | level ground beside it; a hollow in it, for water |
| `road.follow(d, ahead := 130., behind := 45.)` | with `stream`: call it in every frame, it lays the road ahead of the car and takes it up behind |
| `air.ground(mesh, path, values := {}, walked := "asphalt", pose)` | a mesh of yours with three painted sheets, see below |
| `air.paint(mesh, ground, beads := 2.2)` | lines on that ground |
| `air.pond(Rect2(x,z,wide,long), level, current := Vector2.ZERO, values := {})` | a level sheet of water, also over a road |
| `air.river(points, width, speed := 1.6, values := {})` | water along a line, a ditch as well. `values`: `murk` 1.2 clear pool, 5 river; `silt`; `rough_`; `open` |
| `air.sunk_lamp(index, at, level, colour, aim)` | a lamp that burns under water of that level. It lights the silt, and what stands in front of it is a shape |
| `air.lamp(index, at, colour := air.SODIUM, aim := DOWN, shade := Vector2(-.03,.40), wide := 1.8, haze := 1., group := -1)` | one of eight, with its halo. `lamp_level(index, 0..1)` of the place dims it. `SODIUM MERCURY HALIDE TUBE BULB LOW_BEAM AMBER` |
| `air.calm()`, `air.blink(seconds, on, shift := 0.)` | true when the player has chosen Reduce flashes; how bright something is right now that is lit for `on` of its `seconds`. With Reduce flashes it never switches, it swells between 35 and 100 per cent: `lamp_level(2,air.blink(2.4,1.6))` in every frame |
| `air.car_lamps(first, at, way, level := 1.)` | a parked car with its lights on, takes two of the eight |
| `air.headlights(at, way, level := 330.)` | the car the player drives, every frame, 0 is off. One lamp only: `apart` 0 and half the level |
| `air.haze(share := 1., mist := 0., ground := 0., depth := 1.2)` | how thick the air is, and mist on the ground |
| `air.clearing(centre, size, turn, height := 16., through := .3)` | the opening between the trees, for what wet things mirror |
| `air.roof(at, size, turn := 0.)` | no rain below this. `at` is the middle of its top |
| `air.rain_on(mesh, pose)` | rain splashes on it |
| `air.timber(line, depth := 16., density := .10, open := .5)`, `air.brush(line, depth := 3., ...)` | forest and undergrowth on the left hand of a line, for the background: they are plates |
| `air.edge(line, open := .7)` | the first row of a wood on the left hand of a line, for where the player comes up to it: whole trees, ferns between them, grass, beaten grass, leaves and sticks before them. A road with timber has it already. Put `timber()` three metres behind it |
| `air.tree(kind, at, scale := 1., open := .7)` | `fir` (24 m), `fir_middle` (9.5 m), `sapling` (3.3 m), `alder`, `fern`, `grass` are models one can touch. `hemlock cedar pole snag willow` are plates that turn to the eye: twelve metres away or more |
| `air.sign(kind, at, turn)` | `school school_ahead west_bench cider_bridge quarry_road sheriff pine_rest road_closed high_water speed_35 stop`, `mile 14` (any number) for a mile marker, or any other text on a plain green one. The boards lean a little, each in its own way |
| `air.pole(at, turn, lamp := -1, colour, tall := 8.4, reach := 1.9)`, `air.wires([pole, pole, ...])`, `air.wire(a, b, sag)` | |
| `air.fence(points)`, `air.rail(points)`, `air.mailbox(at, turn, words)`, `air.barricade(at, turn, wide := 2.44, lamp := -1)` | with something to bump into. A guard rail turns its steel to the right of its line: lay it against the way of the road on the right side, along it on the left. The amber lamp of a barricade blinks by itself, or swells with Reduce flashes |
| `air.plain(colour, values)`, `air.solid(path, baked, values)`, `air.finish(name, values, priority)` | finishes without a sheet, with `path_sheet.png` and `path_relief.png` of `tools/storm/lot_kit.py`, or any shader in `game/town/air/` |

Finishes by name: `solid plain ground paint road glass glow needles water rain halo beam timber thicket wire sky`. Their uniforms are explained at the top of each file.

A lamp fades in the haze and on wet asphalt by itself. What stands in its way it cannot know: that is baked, see the next part. The flashlight throws real shadows everywhere. It reaches render layer 1024 only, `dress(node)` puts a model there.

## Shade that is baked

```
python tools/kit/shade.py porch.glb steps.glb@0,0,4,90 --lamps=lamps.json --cut=.4 --to=game/town/x/
python tools/kit/shade.py yard.glb --with=house.glb --lamps=lamps.json --sheet=game/town/x/yard_light.png --size=512x768
```

`lamps.json` is `[{"at":[4.2,5.8,-3],"group":0,"size":0.2,"power":40}]`, with the `group` of `air.lamp(..., group)`. The first line writes the share of the sky into the alpha of `COLOR` and four groups of lamps into `CUSTOM0` of each corner, where `air.solid(path, true)` and `air.plain(colour, {"baked": true})` read them. The second writes the `_light` sheet of `air.ground`. `model.glb@x,y,z,degrees` says where a model stands, so everything throws its shadow on everything. 160,000 triangles take 6 s. Godot has to import the GLB with `Force Disable Compression` on, or the groups are rounded.

## A ground of your own

`air.ground(mesh, "res://town/x/yard")` looks for three sheets over the UVs of the mesh, four to ten pixels to a metre is enough, for the stones come from the tiles:

- `yard_stuff.png`: red cracked asphalt, green gravel, blue mud, alpha grass. What is left is asphalt.
- `yard_lie.png`: red how high water would stand (.5 is level with the stones, a step of .1 is 16 mm), green how much wheels have worn it, blue leaves, alpha concrete.
- `yard_light.png`: red the share of the sky, green to alpha the first three groups of lamps. All white does for a start.

Import them without VRAM compression. Water never stands on a slope.

## Budgets

160,000 triangles, 60 MB of video memory, 500 draws for a whole place. The ground stacks are 22 MB of that, and everybody shares them. A road costs about 5 draws and 900 triangles for each 24 m with its far timber. Within 23 m of the player trees are models of 2,100 to 4,600 triangles, and their sprays are drawn twice for a soft rim: 60,000 to 90,000 more in one view. Count with that when a place has a house as well. `sample_road` holds 30 MB on the card. Water is one draw, a halo one. Blended finishes may read nine sheets, solid ones thirteen.

## Making it again

`python tools/town/air/ground.py` paints the eight stuffs (45 s), `noise.py` the clouds and small waves, `things.py` signs, wood, steel and tin (15 s), `trees.py` needles, bark, trees, ferns and grass (25 s). Nothing is downloaded. What is still missing stands in NEXT.md.
