# Sound: where it stands and what comes next

For whoever goes on. How to use it as the builder of a place is in README.md beside this file.

## Files

- `game/sound/sound.gd` the mixer of the whole game; the station, voices, captions of sounds.
- `game/sound/out_there.gd` everything that is new with the town: channels, rain, steps, clocks,
  the dark between two places, silence. `town.sound` is this node, `sound.there` too.
- `game/sound/town/common/pipe.gd` the pipe behind his voice. It alone knows when it knocks.
- `tools/town/common/make.py` all sounds of `common/`. One recipe each, same noise every time.
- `test_sound.gd` the rules, about a minute. `listen.gd`, `levels.gd`, `first_word.gd` record a
  real mixer; `measure.py`, `levels.py`, `first_word.py` read the recordings.

## Done and tested

The pipe (at the desk .1 s after the real one, alone .5 s after his last word, never on a stroke
of the wipers), every channel, clocks, 15 grounds and two depths of water, rain by place, doors,
truck in the dark, bridge, silence, the bracketed sounds of the wire, table of levels.

## Not done, in the order I would do it

1. **Listen.** Nobody has. Everything was judged by spectrograms and numbers. First of all:
   his knock (`HIS_GAIN` in pipe.gd; is it missed for an hour?), the word that runs ahead on the
   red line (`AHEAD_GAIN`), the creaking steps, the engine, the crowd in `line/valley`.
2. **The places as they are built.** `echo` per room, `mouth()` of intercoms and loudspeakers,
   `clocks()`, `rain()` under each roof, `beat()` in the truck. `poles` has the rain of the
   woods, which is my guess.
3. **After `line_seven`.** `only("rain", 3.)` when Owen has asked, `back()` with the first siren.
   Nobody calls it yet, the exchange is still a stand-in. At the river landing the place itself
   should say `only(<the loop of the wipers>, 5.)` and `back()` at the gate.
4. **The real pipe in the yard** hangs where `mouth("pipe", at)` says. The yard has to say it.
   Until then it is heard from where the desk hears it.
5. The two last calls of the valley (June, Lyle) and the headset have no recording yet, so their
   levels are not in the table. `levels.gd` has the row for the headset.
6. The siren of the exchange, one farther off with every light, is not made. `siren_rise` can
   serve, softer and duller each time.
7. Thunder is still the old one everywhere, also under a roof.

## What one should know

- A recorder on a bus hears it before its fader. `levels.gd` notes the faders for that reason.
- `AudioStreamPlayer3D` gets louder than its volume inside `unit_size`, up to `max_db`. Always
  set both, or a quiet sound is loud close by.
- A 3D player begins in the next physics frame, a 2D player in the next block of the mixer. Two
  that must be together are 2D and started between `AudioServer.lock()` and `unlock()`.
- `state.context` is `shift.state`; what the night knows (pipe_fixed, box, finale, aboard) is
  there and not in `state`.
- The recordings have their filter already. `route(channel, made)` adds one only when a line is
  played through something else than it was made for.
