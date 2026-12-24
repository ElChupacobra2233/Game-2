# People

Everybody who is to be seen in the town, a truck and a wall telephone. Nobody has a face or hands, nobody
walks, and nobody can be walked round: their front is towards a wall, a window or a light.

```gdscript
const People := preload("res://town/people/people.gd")
People.seated(self,"sol",Vector3(1.2,.45,-3.1),PI)
```

Every call puts one of them under the first argument and returns the node. `at` is where the weight rests.
`turn` is a bearing in radians: at 0 they look south (+z) and are seen from the north. `People.away(at,eye)`
is the bearing of somebody who turns their back to an eye, `People.toward(at,point)` that of one who looks there.

| call | `at` | size and pose |
|---|---|---|
| `lying(parent,who,at,turn)` amos owen sol ora | top of the mattress, under the hip | on the left side, looks along turn, the head to the left of whoever stands behind at turn PI (towards +x at 0). Amos 1.45 m long as he lies, .42 high; Owen 1.05 |
| `seated(parent,who,at,turn)` owen alice ora sol dell lyle | the top of the seat, or the floor | a blanket round the shoulders, hair or a cap above it. `People.SEAT[who]` is the height of the seat: Owen and Lyle sit on the floor, the others on a folding chair of .45. The blanket hangs over its back, which may be .26 wide, .26 high over the seat and .16 to .22 behind `at`, or simply be left out: nobody sees it |
| `seated(...,{"hood":true})` | the same | the blanket from the crown down, for whoever could be seen from the side or from the front |
| `seated(...,{"on":"bench"})` | the cushion of the truck, under the hip | turned to the window on their left; `"mirror":true` turns them to the right. Cushion .34 over the floor, .50 deep, tilt 6 degrees, back leans 22 |
| `crouched(parent,"owen",at,turn)` | the floor under his middle | on his knees and heels, .42 wide, .46 deep, .71 high, looks along turn into a wall, leaning a little into the corner on his right. Seen from behind: hood, back, two soles. Made by `tools/town/school/ears.py` |
| `standing(parent,who,at,turn)` sol lyle | the ground between the feet; on a road ask `road.beside(d,side)`, it climbs | Sol 1.87 m, bareheaded, a blanket over his right arm. Lyle 1.73 m with a cap, a lantern in his left hand |
| `cardigan(parent,at,turn,{"on":"bed"})` | the top of the seat | the woman, bent forward, her left arm goes in under a blanket. `"desk"`: in the dispatcher's chair |
| `gap(parent,at,turn)` | the floor in the middle of the gap, in the front plane of the door | three people under blankets for a gap of .11 x 2.03 in a door 4 cm thick, seen from +z at 0. They need .40 in width and .27 in depth behind the door |
| `hem(parent,at,turn)` | the tread, between the slippers | up to 1.0 m, the toes point along turn |
| `outline(parent,at,turn)` | the floor between the feet | Ora, 1.58 m, looks along turn at whoever is inside. Only against a light behind her, never where the player's beam reaches her front: she has no face |
| `bars(parent,at,turn)` | the floor between the feet | Dell, 1.91 m, looks along turn, one forearm up. Bars about .35 before him |
| `truck(parent,at,turn,{"lamps":3})` | the ground under its middle | 2.0 x 2.6 x 4.95, the nose along turn. `lamps` is the number of a lamp of the place for its one good head lamp, `level` how bright |
| `wall_phone(parent,at,turn,{"hung":false})` | the middle of its back on the wall | .21 x .27, nodes `Receiver`, `Cord`. `phone.put("hook")`, `"dangling"`, `"taken"` |

More values: `wet` 0 to 1, `still` true for no breath, `solid` false for nothing to bump into, `light` "room" or
"air" if the light cannot be found, `"line"` in the line room of the station, whose light was traced on its own.
It is found by itself: a `PlaceLight` called `light` or an `OpenAir` called `air` in the parent or above it. Call
it after that light has been made. Outdoors `seen` (four groups of lamps) and `sky` say how much of both gets there.

Close to a lamp the shine of a cloth outweighs its colour: jeans turn lavender, a rubber sole turns to metal. `DULL` in
`people.gd` says how much of it is left. Plastic is the other way round. Its sheet has the drops, `CREASED` the hard creases,
and its red needs some green and blue in it, or the flashlight makes a neon sign of it.

The node breathes by itself: `pace` breaths a minute, `depth` 1. `hush()` stops it, `soak(.8)` wets the cloth.

## From where

Made and looked at so far: Owen in the cupboard, Lyle, Dell at the bars, Ora, the woman by the bed, Amos, Sol,
everybody who is seated. What is still plain stands in `NEXT.md`. Their good sides:

- `crouched`: from behind and from both sides, close by, in the beam.
- `standing lyle`: from behind and from the side, 3 m and farther, against a light. His front has no face.
- `standing sol`: from behind, turned away by up to 35 degrees to either side, with his head against the sky.
- `bars`: from the front and half from the side, in the beam. His face is behind the sleeve, a beard and a cap.
- `cardigan` "bed": from behind and half from behind. The left cuff is open and belongs under the blanket.
- `cardigan` "desk": from behind, best through a wet window. Both hands are before her on the desk, unseen.
- `gap`: from straight in front and up to 45 degrees aside, the flashlight as straight into the gap as possible.
- `lying`: from behind the back and from the foot. The face is towards the wall.
- `seated`: from behind and half from behind (60 degrees to both sides), slightly from above. Never from the
  front: there is a head without a face. `"hood"` can be seen from all round.
- `seated` "bench": straight from behind or half from behind (180 and 220 in the clay pictures), as from the
  driver's seat. From the front or the window one sees that nothing holds the blanket up.

## Tools

`py` is the Python of `tools/kit/requirements.txt`.

| | |
|---|---|
| `py tools/town/people/plain.py [name ...]` | plain shapes, right in size and pose |
| `py tools/town/people/make.py [name ...]` | the real ones: hangs the cloth (kept in `build/people`), puts heads, boots and seams to it, writes the GLB |
| `py tools/town/people/stuffs.py [name ...]` | the tiles of wool, hair, curls, felt, weave and creases, and two for a raincoat: plastic with some of the rain still on it, and the hard straight creases that plastic keeps (`crumple`) |
| `py tools/town/people/look.py model.glb out.png [angle ...]` | clay pictures of a model |
| `tools/town/people/shoot.sh sample_road --dir=OUT "put=standing sol 0,g,10 180" "p=0,1.5,18:a=0,1,10+drive"` | figures in a place that is there already, `g` for the height stands them on its road. `line` is the line room of the station; `chair=x,y,z degrees` puts a folding chair there, `+from=x/y/z+onto=x/y/z` holds the flashlight elsewhere |
| `godot --headless --path game -s ../tools/town/people/check.gd` | calls everything once and lists the sizes |

`bodies.py` holds the skeletons, `cast.py` who does what, `clothes.py` the patterns and what is cut for whom,
`hang.py` the blankets (threads: `cloth.cpp`), `finish.py` fewer triangles, hems and how open every corner lies,
`glb.py` the model file. `plain.py` writes over the real ones if it is called without names.

Finishes: `cloth_room.gdshader` in the rooms, `cloth_air.gdshader` out in the storm, `cloth_line.gdshader` in the
line room, all with `cloth.gdshaderinc` (the stripe of the blankets is drawn there, from the metres to their edges); `contact.gdshader` darkens the ground under somebody, `glow.gdshader` is the lantern.
