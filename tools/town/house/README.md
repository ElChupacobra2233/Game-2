# Alice Dunn's house

The last house on West Bench. Everything the player hears on the red call is made by the player here, in the same order: screen door, platter, fifth stair, door handle.

**State: gray.** Boxes, plain lamps, no finishes. Sounds are made. The task can be solved from start to end.

## Plan (metres, local, +x east, -z north, the road is south)

| Part | Where |
|---|---|
| Truck and way out `house>ride` | 0, 0, 14.8. The player arrives at 0, 0, 13.6 looking north |
| Path | east side of the house, x 3.6 |
| Front porch | z .15 to 1.9, floor .36. The front door is never opened |
| Back porch, screen door | z -9.7 to -7.9, door at x .92 |
| Kitchen 3.4 x 3.8 | x -1.7 to 1.7, z -7.8 to -4 |
| Parlor 3.6 x 4 | x -1.8 to 1.8, z -4 to 0, curtains at x +.85 (left, seen from inside) and -.85 |
| Stair, 12 risers of 21.5 cm | x -2.41, from z -4.6 up to the south. The floor above is at 2.94 |
| Landing, her door | z -1.96 to 0, door in the east wall at z -1.1 |

## The six minutes

screen door slaps, platter breaks, fifth stair cries, handle turns, half a tablet with water, she opens.

- The slap shakes the drainboard: that is why the platter rolls. Nothing starts it but the player.
- Half a tablet without water comes back out from under the door without a word.
- After the curtain is drawn the fifth stair cries once with nobody on it.
- Alice only walks while nobody looks at her. Whoever turns round sees her standing.
- The boots go when the player is down the stairs with her. The wet marks stay.

## Check

    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/walk.txt
    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/look.txt

## Sounds

    python tools/town/house/sounds.py [name ...]      # numpy, scipy, soundfile. 4 seconds

Synthesized, mono, 24 kHz. Levels and spectra are measured. **Nobody has listened to them yet.**

## Not done

Light, finishes, models, the house before its call and after it, his voice from the kitchen phone and the radio at once.
