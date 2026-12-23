# Kit's house and the car in the river

Place `kit`, `game/town/kit/place.gd`. The player does here what she has heard herself do on the red telephone.

## What happens

1. The truck stops at z 31. One head lamp behind her, forty metres of lane, a gate at x -2.4, z .95 that squeaks.
2. Beside the gate six steps go down to a landing (-.93 m). The county car stands nose down in the river: lights, wipers, 10:52, two coffees with their lids on at the windshield, the receiver out of the window with its green lamp. Nobody speaks here, and `hints()` returns `[""]`.
3. The house key is under the third pot. The lamp in the kitchen is dead, the stove (`use stove`) is the only light.
4. The pad lies on the table in the player's hand. `use pad` lifts it, a second use or a step away lays it down. Then the wall phone rings, whose cord ends in the air.
5. Lifted, it has one answer, `say:kit_sit`. That plays `kitchen_you`, and when it is over the second chair is pushed back behind her. Once. It stays there.
6. The cup is poured out, the exchange key is in it. At the gate `kitchen_out`.
7. When all is done a slip hangs at the mailbox: "10:52. Stand by the mailbox. One good headlight."

Flags it waits for: `kit_called`, and `kit_home` (the battery of the car is dead, only the green lamp is left). Flags it sets: `kit_gate pot key door stove pad rings answered chair cup exchange_key car done`, each with `kit_` in front, and `exchange_key`. Everything is saved and restored, half-way as well.

## Making it again

With numpy, scipy, Pillow and soundfile, from the root of the project:

| | |
|---|---|
| `kitchen.py` | `kitchen.glb`, its colour and relief sheet |
| `yard.py` (25 s) | `yard.glb`, its two sheets. `--mesh` keeps the sheets |
| `lane.py` | the three sheets of the ground. Its heights are `_high()` in place.gd |
| `drowned.py` | the car phone `phone.glb` |
| `pad.py` | the page in the player's hand, and the paper it is on |
| `sounds.py [names]`, `--check` | every sound in `game/sound/town/kit/` |

Nothing is downloaded, all of it is original. The sedan and the truck are the ones of `game/storm/`.

## Trying it

    tools/town/walk.sh kit --script=tools/town/kit/walk.txt

goes through the whole of it with the checks. Pictures land in `build/town/kit/`.

## Finishes

`stuff.gdshader` is for the kitchen and its door, lit by the flame and the flashlight. The yard has `air.solid` and the ground `air.ground` of the outdoor kit. `river.gdshader` is the place's own, because one looks through it at the car: it bends what lies below, marches through the silt for the head lamps, and mirrors the wood across. `drowned.gdshader` draws the car, and behind its glass a cabin that is worked out in the shader: seats, clock, the bulb in the water, the cups.
