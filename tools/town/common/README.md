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
| the sirens of the valley | `town.sound.siren(n, at)`, n from 0 to 5, each farther off |
| the wipers of the truck | `town.sound.beat()` at every stroke, or `play("wiper...")` |
| the pipe to run along a wall | `town.sound.pipe.along(points)`, for the hub |

Surfaces: asphalt, gravel, concrete (wet), stairs (wood), wood, boards (old, they creak), planks
(loose, over water), iron, grating, tile, lino, carpet, mud, water (ankle), deep (knee).

Rain: rain_open, rain_forest, rain_porch, rain_gallery, rain_car, rain_in_kitchen,
rain_in_school, rain_in_cells. Water: gutter, spout.

Doors: door_wood_open, door_wood_shut, door_iron_open, door_iron_shut, door_screen_open,
door_screen_shut, door_push, door_school_shut, bolt, gate, lock_turn.

Truck, for the dark between two places: door, engine_start, engine_off, and engine_dead for
the truck that will not start. A file of the same
name in `game/sound/town/ride/` wins. Small things: radio_key, radio_off, blanket_unfold,
blanket_lay, cup_down, pipe_run0 to pipe_run3. Far off: bridge_bell, siren_rise, bridge_crash,
valley_siren0 to valley_siren5.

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
and in the black nothing. So does the exchange: after "Is somebody coming?" only the rain is
left, until somebody else speaks. When she leaves a place, its silence ends.

**In the dark.** `sound.travel("station>ride")` plays the way and returns the seconds that the
screen has to stay black for it, 1 to 4.5.

Names that stand here stay. If you need another one, ask the builder of sound.

**What stands in square brackets** in lines.json is heard by its `cue`: over the wire out of
`common/line/<cue>.ogg`, and in the school the three chairs (chair_far, chair_right, chair_up)
round her, unless the place has made them itself with `cue()`.

## Levels

Decibels below full scale. Rain at its strongest (`rain` 1), the voice without its pauses, both
from 300 to 3000 Hz, where words are understood. While somebody speaks the weather falls back
by 5 dB, that is counted. **At least 12 dB are asked for.** The last column is the highest
sample of everything together. She stands 1.3 m from a door and 7 m from the loudspeaker.

<!-- voices -->
| rain | voice | voice | rain | **above it** | LUFS of the voice | peak |
|---|---|---|---|---|---|---|
| the station | phone | -19.2 | -35.5 | **16.3** | -16.9 | -6.7 |
| the station | red, whisper | -18.8 | -35.9 | **17.1** | -18.6 | -8.2 |
| the station | speaker | -21.0 | -35.1 | **14.1** | -19.8 | -7.7 |
| rain_open | door | -22.0 | -35.7 | **13.7** | -21.0 | -7.3 |
| rain_open | local | -21.6 | -34.3 | **12.7** | -20.4 | -6.5 |
| rain_open | loudspeaker | -21.0 | -35.2 | **14.2** | -21.0 | -8.0 |
| rain_open | phone | -19.1 | -34.8 | **15.7** | -16.9 | -6.6 |
| rain_open | radio | -19.6 | -35.2 | **15.6** | -17.4 | -7.3 |
| rain_porch | door | -22.0 | -36.1 | **14.2** | -21.0 | -7.3 |
| rain_porch | loudspeaker | -21.0 | -36.9 | **15.9** | -21.0 | -8.7 |
| rain_porch | phone | -19.1 | -36.6 | **17.5** | -16.9 | -6.9 |
| rain_porch | radio | -19.6 | -35.9 | **16.4** | -17.4 | -7.1 |
| rain_in_school | door | -22.0 | -44.7 | **22.7** | -20.0 | -6.9 |
| rain_in_school | door, whisper | -23.1 | -44.9 | **21.8** | -23.1 | -8.8 |
| rain_in_school | local | -21.6 | -45.7 | **24.0** | -19.3 | -6.8 |
| rain_in_school | loudspeaker | -19.7 | -44.6 | **24.8** | -19.6 | -4.4 |
| rain_in_school | phone | -19.1 | -45.0 | **25.9** | -16.9 | -7.2 |
| rain_in_school | radio | -19.5 | -44.6 | **25.1** | -16.4 | -4.2 |
| rain_in_school | red, whisper | -18.8 | -45.6 | **26.8** | -18.6 | -9.2 |
<!-- end -->

A voice from a point keeps its loudness up to so many metres and then loses 6 dB with every
doubling: phone 1.3, radio 2.2, local 3.2, door 3.4, speaker 4.2, loudspeaker 10. At the far
end of the hall the speaker on the desk is therefore about 8 dB above the rain, not 14.

Single sounds, the loudest twelve. **Together with the bed none may pass -3 dBFS.** A sound of
your own that you play at 0 dB should therefore have its peak at -7 or lower. `gain` is what is
heard up to 3 m, and nearer it does not get louder.

<!-- sounds -->
| sound | peak of the file | played with | with the bed |
|---|---|---|---|
| line/platter | -6.6 | 1.00 | -3.2 |
| gate | -6.9 | 1.00 | -3.4 |
| line/kitchen | -7.3 | 1.00 | -3.6 |
| door_iron_shut | -7.3 | 1.00 | -3.6 |
| door_wood_shut | -7.4 | 1.00 | -3.7 |
| line/stair_up | -7.6 | 1.00 | -3.8 |
| line/chain | -7.7 | 1.00 | -3.8 |
| door_school_shut | -7.7 | 1.00 | -3.8 |
| line/cells | -7.7 | 1.00 | -3.9 |
| line/chair | -7.7 | 1.00 | -3.9 |
| line/screen | -7.8 | 1.00 | -3.9 |
| line/spark | -7.9 | 1.00 | -4.0 |
<!-- end -->

Measured on the mixer of Godot with a dummy device, and never heard by anybody.

    godot --headless --path game --audio-driver Dummy -s ../tools/town/common/levels.gd -- FOLDER
    python3 tools/town/common/levels.py FOLDER --write      (puts the tables above)

## Tests

    godot --headless --path game -s ../tools/town/common/test_sound.gd

counts out the rules without a clock. `listen.gd` records a scene in real time and `measure.py`
reads the recording: when the pipe is heard and how far the speech stands above the rain.
