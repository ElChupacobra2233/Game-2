# Alice Dunn's house

The last house on West Bench. Everything the player hears on the red call is made by the player here, in the same order: screen door, platter, fifth stair, door handle.

**State: things are modelled, the shell is still gray.** Walls, floors, porches, windows and her bed are boxes. Lamps and finishes are stand-ins. The task can be solved from start to end.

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
- Alice only walks while nobody looks at her. Whoever turns round sees her standing, with her back to them. If they walk round her she turns away, at most 2.2 rad/s: a fast player may see the front of her head for a moment. There is hair in shadow and no face.
- The kitchen receiver hangs on its cord and mutters: the same take as behind her door, at the same moment. Lifted, it plays `house_extension`, and 1.1 s later he answers out of the receiver and the player's own radio at once (`voice` and `say` in one frame). Once only, and whoever has walked off by then hears it all the same.
- The boots change places as soon as the player starts down the stairs with her, out of sight. They stand on the mat by the kitchen door, heels to the wall. The wet marks behind the curtain stay. `house_parlor` waits until the player looks at the mat or comes near the door.
- On a return visit the mat is wet and empty, her window is dark, the receiver is on its hook.

## Check

    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/walk.txt
    tools/town/walk.sh house --flags=house_called --script=$PWD/tools/town/house/look.txt
    ... close.txt      # every thing from near
    ... alice.txt      # Alice from the door to the kitchen

`survey` has two halves. With the screen door shut nothing indoors can be reached. With it open everything can, only the door itself cannot be used. Both are right.

## Sounds

    python tools/town/house/sounds.py [name ...]      # numpy, scipy, soundfile. 4 seconds

Synthesized, mono, 24 kHz. Levels and spectra are measured. **Nobody has listened to them yet.**

## Things

    python tools/town/house/things.py         # numpy: things.glb, 152,951 triangles, some of them never in the same picture
    python tools/town/house/papers.py         # Pillow: chart (two sides), labels, platter, photographs

`plain.gdshader` is a stand-in until the room kit is here. Its lamps have a shoulder, because the flashlight burned the chart out from near.

Measured on the landing: 116,771 triangles in the picture, 46 draws, 96 materials. Little is left of 160,000 for walls and outdoors: Alice, the sofa and the stairs are the first to thin.

## Not done

Traced light and finishes, the shell (casings, baseboards, windows, wallpaper), outdoors, the plastic on the sofa does not mirror the flashlight yet, chrome is black without reflections, her room.
