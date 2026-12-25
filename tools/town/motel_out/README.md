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

    ~/.venv-kit/bin/python tools/town/motel_out/walkway_make.py     # --keep-sheet leaves the painted sheets alone, --things makes only walkway_things.glb
    ~/.venv-kit/bin/python tools/town/motel_out/court_build.py      # --keep-sheet likewise
    ~/.venv-kit/bin/python tools/town/motel_out/sounds.py
    godot --headless --path game --import
    tools/town/motel_out/check.sh                                   # without a screen, half a minute

    tools/town/motel_out/station.sh first                           # the whole game, ALICE=1 LOADS=1 TO=end stand in host.gd
    ENDING=out FPS=30 tools/town/host/run.sh bot.gd 400              # the same by the common bot, with tools/town/motel/solve.gd
    FPS=0 HEAR=$PWD/build/town/hear tools/town/motel_out/station.sh hear        # five minutes, with nothing else running
    ~/.venv-kit/bin/python tools/town/common/hear.py build/town/hear motel      # levels, gaps, clicks from door six to the truck

Import before taking pictures. Without it Godot shows the old models and says nothing.

`check.sh` plays the careful way, the wrong tries and the closed place, then the mission against the real `night.gd`.
`dark.gd` presses F all the time and fails if Ora ever comes into the flashlight's beam. Closest so far: 54 degrees
from its middle, the beam ends at 48.

## Rules in the code that are easy to break

- Ora is never lit from the front. While both hands work the flashlight lies on the floor, then she has it.
- Whoever turns on the way back looks into her light. Nobody is ever seen walking.
- `ground.gdshaderinc` lifts the water where two materials stand equal: keep gravel in the court below half.
- The river is `water.gdshader` changed in `walkway.gd`, `_river()`. It stops with a message when a line it replaces
  has changed over there.
- Before door six, with the key in hand, things only go away: `_before_six()` in place.gd. First the fir, then the ice
  machine and the tube, then the hiss behind the door, then the lamp in the window. Opening the door ends it.
- Losing: a wrong key tried in door six and the new valve before the old one cost a minute each. The gap kills whoever
  walks at it in the dark a second time, after he has stopped her once. `ninth()` leaves the bed made and the hose on it.
- The ground dips under the building. At the height of the carpet it tore through it.
- Rain out there comes from the game (`rain_gallery`). The place adds only a little of its own, or nobody
  understands Ora.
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

- Losing was played by the bot only (`whole.py shut --lose motel`, `--die motel`).
- By numbers the sound from door six to the truck has no gap, click, hiss or audible loop. One line stays under the
  measure: Ora's whisper at the walkway is 9 dB above the rain, 12 are asked. What is left there is the rain of the game.
  The bot does not wait before door six, so the last two seconds there are tested but not on the tape.
- Nobody has listened to the sounds. `phone_ring` may start with up to 4 s of silence, `slipper` and `slipper_iron`
  have one take each, `knock_soft` and `third_step` may vanish on small loudspeakers.
- Played inside the whole game by a bot, with gray rooms for the other places: bottle first, Alice in between, seven loads
  on the way, and on to the end of the night. Never by a person, and never on a real graphics card.
- A second pair of eyes named ten faults. Repaired: river, foam, puddles, key board, Fire 2,
  and by new figures the people. Open: the seated woman's hair is a smooth cap; Ora's shadow on the wall of six has a hard
  edge; the flashlight draws a gray oval on the clouds; the same grime on every block of the wall; nothing marks the
  way to the truck but the ruts.

## Second round, 24 December

- The way back: the flashlight in Ora's hand is weak and almost goes out every five seconds (`FAINT`, `FAILS`, `_weak()`).
  It holds back `_heat` of the shared flashlight and nothing else. The player's own shadow lies on the planks ahead,
  and between two failings over the middle of the river a second one beside it (`_shades`). Nobody mentions it.
- One bulb over the walkway behind the gap (`GUIDE`), to see the planks by with the bottle. It is out on the way back.
  It hangs under a tin shade on a bent conduit pipe beside a post (`lamp()`, `shade()`, `pear()` in `walkway_make.py`;
  Lamp, Shade and Pear in `walkway_things.glb`). No lamp of the place reaches the inside of its own shade, so what falls
  on it lies in the tint and `glow` lights it.
- The river mirrors woods far away only as painted, no longer in torn pieces of the screen (`walkway.gd`, `_river`).
- Door six has light under it, which goes with the lamp of the room (`under.gdshader`: the worn crack, and what it lays on
  the concrete). While she stands there with the key two feet step into it from the inside, one and then the other. Then
  the lamp goes out. Nobody stands there when she opens. The loose board lies askew.
- The lost room: a second cup, and the mask at the end of the hose.
- The third mistake with the bottle in her arms is played by `solve.gd`, `wrong()`.
- Now and then `check.sh` reports `Parameter "m" is null` or a leaked mesh when the truck ride is taken down. The state
  before this round does it as well (1 of 18 runs). Only headless; run it again.
- In front of door six the rain and the river fade as well, the old bottle is left alone and then stops too. Walking away,
  opening, losing and loading give it all back.
- From the hunt (`docs/town/HUNT.md`): "Stay with him." stands there until Ora is out of the room; at the gap the goal names
  the key that puts the bottle down; the hints follow the work; a load in the middle of Ora's call lets the telephone ring
  and nothing else (tried by `night.gd` in `check.sh`); with Reduce flashes the fir swells (1 fall of the light in a second instead of 7) and the flashlight
  in Ora's hand sinks slowly.
- Three more testers played it in odd orders, with saves and with the mixer. Nothing stopped them. Repaired: thunder in the
  stillness before door six (it goes with the rain now, `left("rain")` in `sound.gd`, and stays in the exchange, where the
  rain does), a riddle about the key board said into that stillness, no
  sound from Ora behind a player who goes on looking at the bed (a slipper every 45 s), the cup at the empty bed not written
  for whoever cannot hear it, and her voice without a place after a load while she stands in the doorway or walks behind.
