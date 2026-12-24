# Alice Dunn's house

The last house on West Bench. Everything the player hears on the red call is made by the player here, in the same order: screen door, platter, fifth stair, door handle.

**State: plays from the truck to the truck with the closed script. Rooms, outside and things are real, the light is a draft.** What comes next is in `NEXT.md`.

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
| Opening onto the stair | wall at x -1.86, z -3.8 to -3.0, height 1.30 to 1.83, five spindles |
| Landing, her door | z -1.96 to 0, door in the east wall at z -1.1 |

## The minutes

Screen door slaps, platter breaks, fifth stair cries, handle turns, half a tablet, the curtain, she comes.

- The order of her call holds at any pace: whoever runs ahead makes the door fall shut and the platter drop sooner, and the stair counts only after the china.
- `hints()` is `[""]` from the screen door until she has asked for proof.
- A wrong pill comes back out from under the door without a word.
- After the curtain is drawn the fifth stair cries once with nobody on it.
- The kitchen receiver hangs on its cord and mutters: the same take as behind her door, at the same moment. Lifted, it plays `house_extension`, and 1.1 s later he answers out of the receiver and the player's own radio at once (`voice` and `say` in one frame). Once only. After `house_open` it only hums.
- `house_down`: light out, bolt, the door stands a hand's width open onto black. She comes when the player is down, one stair in .95 s. The fifth cries and there she stops. Through the opening one sees a hem and two slippers. Whoever goes back to the stair finds nobody on it, and she waits.
- The boots change places as soon as the player starts down, out of sight. They stand on the mat by the kitchen door, heels to the wall. `house_parlor` waits until the player looks at the hem or at the mat, at most nine seconds.
- On a return visit the river stands in the house over the lowest stair (`_rise()`, height from `night.water`), the sofa lifts at one end, her window is dark, the boots are gone. The receiver still hangs and hums.

## The knife

Only while `town.held.knows("knife")` is true (`_knows()` in `place.gd`). While it is false the house is the one of the first edition: same pictures, words and saves.

- Model `knife.glb` from `knife.py`: breadboard, crumbs, a drawer under the drainboard and what lies in it, settled there by a physics solver and pulled forward with a jerk. It is in no trace. It takes its light from the volume, its shelter and the shade of the board on the table are worked out with rays.
- `_without_cutter()` takes the plastic cutter out of the mesh of the kitchen, and the part of the skirt that would hang through the drawer. The back of the skirt, which nobody sees, pays for the new triangles.
- `knife` says where hers is: `""` in the drawer, `"hand"`, `"board"`, `"landing"`. `did.drawer`: it has been pulled open. `did.asked`: Alice has asked for the knife. In the save none of these stands before it has happened.
- Laid down without a cut it can be taken up from the landing again, or the night would have a dead end. Once half a tablet is cut nobody takes it up there any more.
- At her door a click is a blow only after she has asked. Until then, and while she speaks, it is the hand.
- Tray, cutlery and knife are drawn only from less than 2.6 m, and the parlor is not drawn while they are and its opening is out of the picture.

## Check

    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/walk.txt
    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/look.txt
    ... close.txt      # every thing from near
    ... alice.txt      # her door, the hem on the stair
    ... yard.txt       # outside
    ... wrong.txt      # somebody who does everything wrong, with loads on the stair
    ... ninth.txt      # her empty room, after three mistakes. --flags=house_called,house_done,house_lost
    ... cost.txt       # triangles from the seven worst spots outside
    ... moments.txt    # platter, receiver, toes, boots; WALK_SIZE=1600x900. The hem is in alice.txt
    tools/town/house/real.sh       # the house in the real night, both orders, one minute
    godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/house/knife.gd   # stage "knife" of qa/run.py
    tools/town/house/hear.sh       # every line in the rain, then what is wrong with it

`WALK_SIZE=640x360 LP_NUM_THREADS=4` in front makes them finish in about half a minute.

`survey` has two halves. With the screen door shut nothing indoors can be reached. With it open everything can, only the door itself cannot be used. Both are right.

## Sounds

    python tools/town/house/sounds.py [name ...]      # numpy, scipy, soundfile. 4 seconds

Synthesized, mono, 24 kHz. Levels and spectra are measured. **Nobody has listened to them yet.**

## Making it

    python tools/town/house/knife.py [--sheet] [--settle]   # knife.glb, knife.gd; breadboard.webp; drawer.json. 15 seconds
    python tools/town/house/prints_of.py      # papers.py draws chart, labels, platter, photographs
    python tools/town/house/sheets_of.py      # beaded boards, floor boards. Notes two colours in tools/kit/means.json
    python tools/town/house/set.py            # the rooms, with the furniture of things.py; wants embreex, scipy and bpy too, for the telephone
    python tools/kit/light.py house --draft               # curtain closed
    python tools/kit/light.py house --draft --state b     # curtain drawn: the headlight comes in. NOT at the same time, they share a folder
    python tools/town/house/outside.py        # outside.glb on the open-air kit

Each room is a node of its own (`kitchen`, `kitchen_trim`, ...). `_sort()` in `place.gd` draws only what can be seen.

What it costs is in `NEXT.md`. Nobody has seen it on a real graphics card yet.
