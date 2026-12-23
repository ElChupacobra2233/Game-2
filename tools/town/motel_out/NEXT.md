# Where the motel stands, and what comes next

Playable from end to end, in gray, also against the real night (`night.gd` here). Not yet tried inside the whole game.

1. Look of the walkway and river (`game/town/motel/walkway*`), then of the court (`court*`): two builders are at it.
   `place.gd` takes `walkway.gd` and `court.gd` as soon as they exist and hides its own gray boxes (`LOOKS`).
2. Run after every larger step: `walk.txt`, `wrong.txt`, `shut.txt` with `tools/town/walk.sh`, and `night.gd` with the
   first two. Commands and flags stand in the head of each file.
3. `room_six.gd` replaces `six_plain.gd` by itself when it exists.
4. The run through the station as soon as there is a tool for it (`tools/town/host` was not on origin at 19:13 UTC).
5. Twenty pictures at 1600x900, a second pair of eyes, its ten worst repaired, budgets, README.md.

Known: nobody has listened to the sounds. `phone_ring` may start with up to 4 s of silence. `slipper` and
`slipper_iron` have one take each. `knock_soft` and `third_step` may vanish on small loudspeakers. In gray, the number
of door six floats when the door is open.
