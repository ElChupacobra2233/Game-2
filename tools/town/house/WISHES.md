# Wishes to the owners of shared files

- Host: while the kitchen receiver is up (`did.lifted`) and `house_both` is spoken over the radio, the same recording should also come from the receiver at (-1.7, 1.63, -6.15), through the telephone filter, about 60 ms later. A place cannot start a second copy of a spoken line. `town.voice_from(scene, at, "phone")` would do.
- `tools/town/walk.gd`: the small night has no `board()`. In class Stub: `func board(id: String) -> void: print("ABOARD ",id)`. The place asks `has_method` until then.
- Voices (whoever records): the four sounds of `alice_red` lie ready in `game/sound/town/house/`: `call_screen.ogg`, `call_platter.ogg`, `call_stair.ogg`, `call_handle.ogg`. They are the strokes of `screen`, `platter`, `stair` and `handle` through a room, a carbon capsule and the wire. Please take these for the cues `screen`, `platter`, `stair`, `handle`. `stair` is also the sound of `tape_house` (`stair_up`: the same again, 4 % higher).
- `tools/audio/inventory.py`: `game/sound/town/house/register.json` lists every file with its source and licence.
- Host: a hook `spoken(scene: String)` in `place.gd`, called when a scene begins (like `heard` when it ends). Then the house can start `voice("house_both", RECEIVER, "phone")` at the same moment as the radio says it. The place already has the function; it only needs to be called.
