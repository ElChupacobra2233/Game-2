# Wishes of the school

For the script:
- `school_everybody`: the last line, Owen's "That's not anybody.", has the channel `loudspeaker` like the rest of its scene. He sits on her back. Please give that line the channel `local`. Until then the school moves the mouth of the loudspeaker to her left ear 3.4 s after "Here." begins, which is the length of the recording today.

For core, while Owen is carried (`town.place.carried` is true from `use owen` until `school_done`):
- The step, in the place where the speed is set: `if town.place and town.place.get("carried"): speed *= .8`
- The breath: `town.sound.breath(true)` in `_lift()` and `town.sound.breath(false)` in `_farewell()` of `game/town/school/place.gd`. The two calls are not written there yet, because `breath` does not exist. What it should be: a child's breath through the nose, 26 a minute, 14 cm behind the left ear, barely louder than the rain, held for the three seconds after "Here.".

For core, in `tools/town/walk.gd`:
- `load` brings the player back about .34 m aside, the first time in a run. It is the same on `blank`: `walk.sh blank "go 0,3" save load` gives 0.34,0.18,2.97 instead of 0,0,2.97.

For the open-air kit:
- `air_torch` is for a road. In a room it lights a hall to its end. The school overrides it (`inside_torch` in `inside.gdshaderinc`, with `AIR_OWN_LIGHT`). A switch in `night_air.gdshaderinc` would spare the copy of `light()`.

For the people, `crouched owen`:
- The bay behind the third door, inside: 1.21 m wide (z 11.11 to 12.33), .445 deep (x -15.166 to -14.72, the door closes there), .93 high, floor at y -.016. A figure .60 deep does not fit; .42 is the most.
- He leans into the back corner at x -15.166, z 11.112, away from his flashlight, which lies at the other end. The door is towards +x; the player looks down on him from 1.3 m, from +x and a little from +z.
- The light that fitted the seated one: `{"solid":false,"light":"air","sky":0.,"seen":Vector4(0.,1.,0.,0.)}`.
- By the player's flashlight the jacket has to be nearly black red. A lighter red looked like skin.
