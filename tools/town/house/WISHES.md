# Wishes to the owners of shared files

- Voices (whoever records): the four sounds of `alice_red` lie ready in `game/sound/town/house/`: `call_screen.ogg`, `call_platter.ogg`, `call_stair.ogg`, `call_handle.ogg`. They are the strokes of `screen`, `platter`, `stair` and `handle` through a room, a carbon capsule and the wire. Please take these for the cues `screen`, `platter`, `stair`, `handle`. `stair` is also the sound of `tape_house` (`stair_up`: the same again, 4 % higher).
- `tools/audio/inventory.py`: `game/sound/town/house/register.json` lists every file with its source and licence.
- `voice()` is there now (a82af86) and the place uses it. What is missing for the kitchen receiver: Host: a hook `spoken(scene: String)` in `place.gd`, called when a scene begins (like `heard` when it ends). Then the house can start `voice("house_both", RECEIVER, "phone")` at the same moment as the radio says it. The place already has the function; it only needs to be called.
