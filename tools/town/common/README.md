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
| silence, but for one thing | `town.sound.only("rain", 4.)`, `town.sound.back(6.)` |
| the wipers of the truck | `town.sound.beat()` at every stroke, or `play("wiper...")` |
| the pipe to run along a wall | `town.sound.pipe.along(points)`, for the hub |

Surfaces: asphalt, gravel, concrete (wet), stairs (wood), wood, boards (old, they creak), planks
(loose, over water), iron, grating, tile, lino, carpet, mud, water (ankle), deep (knee).

Rain: rain_open, rain_forest, rain_porch, rain_gallery, rain_car, rain_in_kitchen,
rain_in_school, rain_in_cells. Water: gutter, spout.

Doors: door_wood_open, door_wood_shut, door_iron_open, door_iron_shut, door_screen_open,
door_screen_shut, door_push, door_school_shut, bolt, gate, lock_turn.

Truck, for the dark between two places: door, engine_start, engine_off. A file of the same
name in `game/sound/town/ride/` wins. Small things: radio_key, radio_off, blanket_unfold,
blanket_lay, cup_down, pipe_run0 to pipe_run3. Far off: bridge_bell, siren_rise, bridge_crash.

**Voices.** Nobody has to say where a channel is, unless a thing in your place speaks.
`phone` and `red` are at her ear, and on the red line every word is there very softly a third
of a second before it is said. `headset` sits on her left. `radio` hangs on her left shoulder;
in the truck it is the loudspeaker in the dash, right of her, and it must not be given a
`mouth()` there. `speaker` is on the desk, `door` behind the glass at the end of the hall.
`house_both` comes out of the receiver and out of her radio in the same instant. The pipe
always takes the same way as his voice. It waits a little when the wipers turn, so that the
two are never one beat (at least .2 s apart).

**Silence.** `only(what, seconds)`: "rain", "clock", "pipe", the number that `loop()` gave
you, or "" for nothing at all. What she does herself and what is said is heard as always.
The last scene does it by itself: when the hands run to ten to seven only the clock is left,
and in the black nothing.

**In the dark.** `sound.travel("station>ride")` plays the way and returns the seconds that the
screen has to stay black for it, 1 to 4.5.

Names that stand here stay. If you need another one, ask the builder of sound.

## Tests

    godot --headless --path game -s ../tools/town/common/test_sound.gd

counts out the rules without a clock. `listen.gd` records a scene in real time and `measure.py`
reads the recording: when the pipe is heard and how far the speech stands above the rain.
