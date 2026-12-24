# Kit's house and the car in the river

Place `kit`, `game/town/kit/place.gd`. The player does here what she has heard herself do on the red telephone.

## What happens

1. The truck stops at z 31. One head lamp behind her, forty metres of lane, a gate at x -2.4, z .95 that squeaks.
2. Beside the gate six steps go down to a landing (-.93 m). The county car stands nose down in the river: lights, wipers, 10:52, two coffees with their lids on at the windshield, the receiver out of the window with its green lamp. Nobody speaks here, and `hints()` returns `[""]`.
3. The house key is under the third pot. The lamp in the kitchen is dead, the stove (`use stove`) is the only light.
4. The pad lies on the table in the player's hand. Its lines are those of `night.pad()`; each needs a strip in `pad_hand.png` (LINES in `pad.py`). `use pad` lifts it, a second use or a step away lays it down. Then the wall phone rings, whose cord ends in the air.
5. Lifted, it has one answer, `say:kit_sit`. That plays `kitchen_you`, and when it is over the second chair is pushed back behind her. Once. It stays there.
6. The cup is poured out, the exchange key is in it. At the gate `kitchen_out`.
7. When all is done Lyle stands on the lane between the head lamp and the player, a black outline (`shape.gdshader`) that no flashlight reaches. `lyle_lane` plays from 17 metres. At five metres two truck doors shut and Lyle is put aboard and `kit>ride` is taken by itself, so nobody sees more of him. His work order hangs at the mailbox from `kit_called` on and is read on the way in.

Flags it waits for: `kit_called`, and `kit_home` (the battery of the car is dead, only the green lamp is left). Flags it sets: `kit_gate pot key door stove pad rings answered chair cup exchange_key car lyle done`, each with `kit_` in front, and `exchange_key` when it falls out of the cup. Everything is saved and restored, half-way as well.

## Making it again

With numpy, scipy, Pillow and soundfile, from the root of the project:

| | |
|---|---|
| `kitchen.py` | `kitchen.glb`, its colour and relief sheet |
| `yard.py` (25 s) | `yard.glb`, its two sheets. `--mesh` keeps the sheets |
| `cars.py` | `sedan.glb` and `truck.glb`, lighter copies of the cars in `game/storm/` |
| `order.py` | `game/town/papers/order.png`, the work order for the corkboard at home |
| `lane.py` | the three sheets of the ground. Its heights are `_high()` in place.gd |
| `drowned.py` | the car phone `phone.glb` |
| `pad.py` | the paper, its relief, and a strip of handwriting for each line |
| `sounds.py [names]`, `--check` | every sound in `game/sound/town/kit/` |

Nothing is downloaded, all of it is original. 

## Trying it

    tools/town/walk.sh kit --script=tools/town/kit/walk.txt

goes through the whole of it with the checks. Pictures land in `build/town/kit/`.

## Finishes

`stuff.gdshader` is for the kitchen and its door, lit by the flame and the flashlight. The yard has `air.solid` and the ground `air.ground` of the outdoor kit. `river.gdshader` is the place's own, because one looks through it at the car: it bends what lies below, marches through the silt for the head lamps, and mirrors the wood across. `drowned.gdshader` draws the car, and behind its glass a cabin that is worked out in the shader: seats, clock, the bulb in the water, the cups.

## Numbers and limits

- 160,000 triangles at most: the drowned car is not drawn from z 12 on, where Lyle stands. 17,000 are the rain that every place shares. 148 draws of 500. Its own video memory has not been measured alone.
- Every sound was measured, none has been heard by anybody.
- Faces nobody can see from where she can stand are cut away in both models. A camera anywhere else sees holes.
- The kitchen has a finish of its own and does not use the traced light of the room kit yet.
- The wall telephone belongs to the kitchen model, not to `people.gd`.
- `solve.gd` leads the bot of the whole night (`tools/town/host/bot.gd`) through the place.
- `real.sh kit --script=tools/town/kit/real_a.txt` (and `real_b.txt`, another order of the night) plays the place with the real `night.gd`, with a load in the middle and key T at every step. `walk.txt` uses the stand-in night.

## What goes wrong here

- A minute each (`night.slip()`): every wrong flowerpot, once, until the key is found; the left burner, which has no pilot, left hissing for nine seconds. The third mistake is `die("kit")`.
- Death: through the broken rail into the river. The current brings her back to the lane once, the second time it is `die("river")` (`"water"` as long as the story has no scene `self_river`). The river gets loud at the gap. The place remembers the first time after she has left, too.

## Light in the kitchen

- The burner is a ring of five lamps (`RING`), so shadows get softer with distance. They shine only on what has the layer `FLAMES`; without that the yard is drawn five times more. With "Dynamic shadows" off (`town.casts`) it is one lamp without a shadow.
- The windows let in the gray of the sky (`sky_in`). Her eyes get used to the dark: with the flashlight out and no flame it counts for more (`_eyes`).
- `lamp(1, SKY_AT, ...)` is the thin place in the clouds over the river. It is there so that the front of the house can be found without a flashlight.
- A dead level waterline runs round the kitchen 1.66 m over the floor (`stood`), over the calendar and the shirt. Nothing says a word about it. Leave it like that.
