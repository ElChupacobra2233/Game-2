# Wishes to the owners of shared files

- Voices (whoever records): the four sounds of `alice_red` lie ready in `game/sound/town/house/`: `call_screen.ogg`, `call_platter.ogg`, `call_stair.ogg`, `call_handle.ogg`. They are the strokes of `screen`, `platter`, `stair` and `handle` through a room, a carbon capsule and the wire. Please take these for the cues `screen`, `platter`, `stair`, `handle`. `stair` is also the sound of `tape_house` (`stair_up`: the same again, 4 % higher).
- `tools/audio/inventory.py`: `game/sound/town/house/register.json` lists every file with its source and licence.
- `tools/kit/means.json`: `sheets_of.py` notes the mean colours of two finishes there, as the kit intends. Please take them in, or run the script: `"bead": [0.3879, 0.4227, 0.3139]`, `"boards": [0.1473, 0.0621, 0.0196]`. Without them the tracer takes a gray-brown mean.
- `tools/kit/stock.py`: `laid()` has `worn="base"` by default, and `place_light.gd` `_colour()` cannot read that: "Invalid color name: base" for every stock that names no `worn` (upholstery, bedlinen, blanket, chenille, curtain, knit, leather). A colour as default, such as `"8a7c60"`, ends it.
- `tools/kit/shapes.py`: a long board from `box()` has 124 triangles, with `inner=0` 44, but then its faces count as worn all over (`e` is 0). Good to know for everybody who has much trim; see `trim()` in `set.py`.
- `tools/kit/light.py`: both states of a place write into the same `build/town/<place>/writing`. Two traces at the same time destroy each other (FileNotFoundError, and perhaps mixed files without one). A folder for each state would do.
- `tools/town/host/bot.gd`: `whole.py` walks in and out of a real house for ever, because `open_steps()` is only there in gray rooms.
- `game/sound/town/common/line/breath_old.ogg` is softened by `tools/town/house/breath.py` (its sharpest peaks, 8 ms fades). `make.py` does not know that: whoever makes the sound anew runs `breath.py` afterwards, or takes its loop into `line_breath()`.
