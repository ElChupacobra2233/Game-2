# Room six

`game/town/motel/room_six.gd` is the room, and its head says how to build and play it. Everything it shows
comes from here (`py` as in `tools/kit/README.md`):

| | |
|---|---|
| `py tools/town/motel/prints_of.py` | the papers, `prints.png` |
| `py tools/town/motel/set.py` | the model. The first run hangs four curtains, a minute |
| `py tools/kit/light.py motel --state night` and `--state gone` | the light, `light_night/` and `light_gone/` |
| `... look.gd -- motel FOLDER [view ...]` | pictures, listed in `views.gd` |
| `godot --headless --path game --fixed-fps 60 -s ../tools/town/motel/check.gd` | door, valves, collar, needle, lantern, both states, everything to be used: ends with "all well" |

Lamp groups: 0 the lantern, the pilot flame of the heater and the gray night in the window; 1 the green fir
through the window; 2 through the open door; 3 through the door with Ora in it. `room_six.gd` mixes 1 to 3.
Amos, the woman and Ora come from `game/town/people`; `set.py` lets them shade the traced light. If their
models change shape much, the light has to be traced again.

The light that lies here was traced with `--middle`. A light folder and `set.glb` belong together: whoever
changes the model, even by hand, moves the numbers of the corners and has to trace again. The spectacles,
the coat and all other small things are in `set.py`.
