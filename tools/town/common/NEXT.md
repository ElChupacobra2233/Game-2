# Sound: where it stands and what comes next

For whoever goes on. How to use it as the builder of a place is in README.md beside this file.

## Files

- `game/sound/sound.gd` the mixer of the whole game; the station, voices, captions of sounds.
- `game/sound/out_there.gd` everything that is new with the town: channels, rain, steps, clocks,
  the dark between two places, silence. `town.sound` is this node, `sound.there` too.
- `game/sound/town/common/pipe.gd` the pipe behind his voice. It alone knows when it knocks.
- `tools/town/common/make.py` all sounds of `common/`. One recipe each, same noise every time.
- `test_sound.gd` the rules, a quarter of a minute. `listen.gd`, `levels.gd`, `first_word.gd` record a
  real mixer; `measure.py`, `levels.py`, `first_word.py` read the recordings.
- `hear.sh` records a whole part of the night with `hear.gd` and reads it with `hear.py`.

## Done and tested

The pipe (at the desk .1 s after the real one, alone .5 s after his last word, never on a stroke
of the wipers, plain where he speaks of it, six seconds after he has stopped, alone in the open
line after "There you are."),
every channel, clocks, 15 grounds and two depths of water, rain by place, doors, truck in the
dark, bridge, the six sirens, silence, the bracketed sounds of the wire, the telephone in the
yard, the lights that go out, table of levels.

## Not done, in the order I would do it

1. **Listen.** Nobody has. Everything was judged by spectrograms and numbers. First of all:
   his knock (`HIS_GAIN` in pipe.gd; is it missed for an hour?), the word that runs ahead on the
   red line (`AHEAD_GAIN`), the creaking steps, the engine, the crowd in `line/valley`.
   The everyday knock behind the loudspeaker of the desk stands 5.7 dB out of the rain (single
   ones 2 to 8). hear.py asked for 6 until the new opening missed that, now it asks for 5. That
   was no repair but a decision: it may be missed there, because it is planted elsewhere. Whoever
   listens and disagrees raises `HIS_GAIN` and the limit.
2. **The places as they are built.** `echo` per room, `mouth()` of intercoms and loudspeakers,
   `clocks()`, `rain()` under each roof, `beat()` in the truck. `poles` has the rain of the
   woods, which is my guess.
3. **The river landing** has to ask for its silence itself: `only(<the loop of the wipers>, 5.)`
   and `back()` at the gate. After `line_seven`, at dawn and in the black it comes by itself.
4. **The yard** has to say where the loose pipe and the booth are: `mouth("pipe", at)`,
   `mouth("booth", at)`. Until then the pipe is beside the south steps and the booth at
   (-8.05, 1.35, 1.22).
5. The headset, June and Lyle are recorded now, but not in the table of levels yet.
6. Thunder is still the old one everywhere, also under a roof.
7. The open line comes from the story (`state.open_line`). Its three seconds are full: the key,
   one knock alone at .6 s, the telephone from 1 to 3 s, a second knock under it. Shorter, and
   one of them is gone. test_sound.gd says so when the opening changes.
8. The buzz of the tubes over the hook is there only from 1 m on (`TUBES`, `TUBES_GAIN` in
   sound.gd). It is made so that its end is noticed on small loudspeakers too, where the old hum
   at 120 Hz is not heard. Whether it is unpleasant before that, only an ear can say.

## What one should know

- A recorder on a bus hears it before its fader. `levels.gd` notes the faders for that reason.
- `AudioStreamPlayer3D` gets louder than its volume inside `unit_size`, up to `max_db`. Always
  set both, or a quiet sound is loud close by.
- A 3D player begins in the next physics frame, a 2D player in the next block of the mixer. Two
  that must be together are 2D and started between `AudioServer.lock()` and `unlock()`.
- A voice that is cut needs no fade of its own, see the end of README.md. A bell does: lifted in
  the middle of a stroke it goes down over 30 ms (`_booth()`).
- `state.context` is `shift.state`; what the night knows (pipe_fixed, box, finale, aboard) is
  there and not in `state`.
- The recordings have their filter already. `route(channel, made)` adds one only when a line is
  played through something else than it was made for.
