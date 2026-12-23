# Sounds that all places share

Files: `game/sound/town/common/*.ogg`, one line about each in `register.json` there. Made by
`python3 tools/town/common/make.py [NAME ...]`, then imported. Mono, 24 kHz. Loops have no seam.
Everything is synthesized, nothing is recorded or downloaded.

**What happens by itself.** His voice and the pipe behind it. The rain of your place, outside
and in every `room()`, with a slow change at the door. Steps on whatever `surface()` says. The
room falls back while somebody speaks. You need none of what follows to have that.

`town.sound` is `game/sound/out_there.gd`. Points for it are in the world: `to_global(at)`.
`play()` and `loop()` of your place take local points and look for a name in your own folder
first, then here.

| You want | You say |
|---|---|
| another rain than the usual one | `town.sound.rain("rain_porch", "rain_in_kitchen")`: under the sky, in rooms. `""` is none. Again whenever she stands under something else |
| water round her legs | `town.sound.wade(depth)` in metres, 0 when she is out of it. From 4 cm the ankle, from 30 cm the knee |
| your clocks to jump with all the others | `town.sound.clocks([points])` once in `build()`. Leave `cue("clack")` alone then |
| a sound out of a thing | `play("door_iron_shut", at)`, `loop("spout", at, 14., -4.)` |
| a voice out of a thing | `mouth("intercom", at)`: from now on this channel speaks from there |
| a scene beside what is being said | `voice(scene, at, channel)` |
| the pipe to run along a wall | `town.sound.pipe.along(points)`, for the hub |

Surfaces: asphalt, gravel, concrete (wet), stairs (wood), wood, boards (old, they creak), planks
(loose, over water), iron, grating, tile, lino, carpet, mud, water (ankle), deep (knee).

Rain: rain_open, rain_forest, rain_porch, rain_gallery, rain_car, rain_in_kitchen,
rain_in_school, rain_in_cells. Water: gutter, spout.

Doors: door_wood_open, door_wood_shut, door_iron_open, door_iron_shut, door_screen_open,
door_screen_shut, door_push, door_school_shut, bolt, gate, lock_turn.

Names that stand here stay. If you need another one, ask the builder of sound.

## Tests

    godot --headless --path game -s ../tools/town/common/test_sound.gd

counts out the rules without a clock. `listen.gd` records a scene in real time and `measure.py`
reads the recording: when the pipe is heard and how far the speech stands above the rain.
