# Bellwether Elementary

Plan in metres and what stands where: `game/town/school/plan.gd`. Rules, state and moving things: `game/town/school/place.gd`.

    PY=/tmp/venv/bin/python        numpy scipy pillow scikit-image trimesh embreex fast-simplification
    $PY tools/town/school/prints.py      17 s   signs, names, the drawing, fish
    $PY tools/town/school/classroom.py    9 s   letters, paintings, blackboard, clock
    $PY tools/town/school/walls.py       21 s   tile, plaster, floor, ceiling
    $PY tools/town/school/stuffs.py       3 s   oak, enamel, fleece, denim
    $PY tools/town/school/yard.py         8 s   the ground outside, the name over the doors, a lighter truck
    $PY tools/town/school/things.py       6 s   things.glb: what moves
    $PY tools/town/school/bake.py        19 s   still.glb: the building, what stands still, the light on it
    python3 tools/town/school/sounds.py   5 s

    tools/town/school/check.sh           10 s   both walks with the stand-in of walk.gd, no pictures
    tools/town/school/play.sh             5 s   truck to truck with the real night.gd
    tools/town/school/sheet.sh LIST      20-60 s   pictures of LIST.txt on one sheet, imports what is new.
                                         Lists: shots_out shots_near shots_hall shots_rooms shots_owen shots_carry

After things.py or a change of STILL, WALLS or LAMP in plan.gd run bake.py as well. LAMPS, ROOMS and HOLES in bake.py must match place.gd.

## Numbers

About 137,000 triangles with yard, trees and truck (`cost`, from the truck), 158 meshes, 96 draws at the most seen. Files 21 MB.
Video memory: 235 MB together with the walking tool. The share of the place alone has not been measured.

## Limits today

- Nobody has listened to the sounds, and the moments that hang on the length of a recording (the beam that comes back after the last "Here.") are set by guess.
- The step is not heavier with Owen on her back and he does not breathe: see WISHES.md.
- Owen himself and the telephone are the school's own until `game/town/people/` has them.
- play.sh leaves the station out. It starts with the pin set.
- Pictures come from a software renderer. The frame rate on a real card has not been measured.
- The office has no window to the front, though one is seen there from outside.
