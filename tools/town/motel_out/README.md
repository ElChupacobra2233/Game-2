# The Pine Rest

The motel mission of the open town: 38 m of walkway behind Fire 2 with an oxygen bottle and no light, the court, the
key board whose nine is a six, room six, and the way back with Ora holding the flashlight behind.

| Part | File in `game/town/motel/` | Made by |
|---|---|---|
| Mission, zones, sound, who holds the light | `place.gd` | by hand |
| River, both banks, walkway, Fire 2, ground of the court | `walkway*` | `walkway_make.py`, `walkway_paint.py` |
| Motel, gallery, keys, ice machine, neon fir | `court*` | `court_build.py`, `court_paint.py`, `court_fir.py` |
| Room six | `room_six.gd`, `set.*`, `light_*` | `tools/town/motel/` |
| Pad for the corkboard | `../papers/pad.png` | `pad.py` |
| Sounds | `game/sound/town/motel/` | `sounds.py` |

## Build and check

    ~/.venv-kit/bin/python tools/town/motel_out/walkway_make.py     # --keep-sheet leaves the painted sheets alone
    ~/.venv-kit/bin/python tools/town/motel_out/court_build.py      # --keep-sheet likewise
    ~/.venv-kit/bin/python tools/town/motel_out/sounds.py
    godot --headless --path game --import
    tools/town/motel_out/check.sh                                   # without a screen, half a minute

    tools/town/motel_out/station.sh first                           # the whole game, ALICE=1 LOADS=1 TO=end stand in host.gd

`check.sh` plays the careful way, the wrong tries and the closed place, then the mission against the real `night.gd`.
`dark.gd` presses F all the time and fails if Ora ever comes into the flashlight's beam. Closest so far: 54 degrees
from its middle, the beam ends at 48.

## Rules in the code that are easy to break

- Ora is never lit from the front. While both hands work the flashlight lies on the floor, then she has it.
- Whoever turns on the way back looks into her light. Nobody is ever seen walking.
- `ground.gdshaderinc` lifts the water where two materials stand equal: keep gravel in the court below half.
- The river is `water.gdshader` changed in `walkway.gd`, `_river()`. It stops with a message when a line it replaces
  has changed over there.
- Colour sheets are WebP with a little loss, relief sheets without any.

## Numbers

| | Is | Budget |
|---|---|---|
| Triangles from the walkway | 225,000 | 160,000 |
| Triangles at the open door of six | 324,000 | 160,000 |
| Draws | 59 to 84 | 500 |
| Files | 55 MB, 21 of them room six | 45 MB |
| Video memory | not known: 473 MB with the tool and everything it loads | 60 MB |

Triangles include rain and sky. Two budgets are missed. Room six alone holds 115,570 triangles.

## Honest limits

- Nobody has listened to the sounds. `phone_ring` may start with up to 4 s of silence, `slipper` and `slipper_iron`
  have one take each, `knock_soft` and `third_step` may vanish on small loudspeakers.
- Played inside the whole game by a bot, with gray rooms for the other places: bottle first, Alice in between, seven loads
  on the way, and on to the end of the night. Never by a person, and never on a real graphics card.
- A second pair of eyes named ten faults. Repaired: river, foam, puddles, key board, Fire 2,
  and by new figures the people. Open: the seated woman's hair is a smooth cap; Ora's shadow on the wall of six has a hard
  edge; the flashlight draws a gray oval on the clouds; the same grime on every block of the wall; nothing marks the
  way to the truck but the ruts.
