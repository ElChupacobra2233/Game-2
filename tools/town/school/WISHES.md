# Wishes of the school

For the script:
- `school_everybody`: the last line, Owen's "That's not anybody.", has the channel `loudspeaker` like the rest of its scene. He sits on her back. Please give that line the channel `local`. Until then the school moves the mouth of the loudspeaker to her left ear about 1.7 s after "Here." begins. If the recording is longer than that, its end moves with it.

For core, while Owen is carried (`town.place.carried` is true from `use owen` until `school_done`):
- The step, in the place where the speed is set: `if town.place and town.place.get("carried"): speed *= .8`
- The breath: `town.sound.breath(true)` in `_lift()` and `town.sound.breath(false)` in `_farewell()` of `game/town/school/place.gd`. The two calls are not written there yet, because `breath` does not exist. What it should be: a child's breath through the nose, 26 a minute, 14 cm behind the left ear, barely louder than the rain, held for the two seconds after "Here.".

For core, in `tools/town/walk.gd`:
- `load` brings the player back about .34 m aside, the first time in a run. It is the same on `blank`: `walk.sh blank "go 0,3" save load` gives 0.34,0.18,2.97 instead of 0,0,2.97.

For the open-air kit:
- `air_torch` is for a road. In a room it lights a hall to its end. The school overrides it (`inside_torch` in `inside.gdshaderinc`, with `AIR_OWN_LIGHT`). A switch in `night_air.gdshaderinc` would spare the copy of `light()`.
