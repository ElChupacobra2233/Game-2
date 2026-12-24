# Bellwether Elementary

Plan in metres and what stands where: `game/town/school/plan.gd`. Rules, state and moving things: `game/town/school/place.gd`.

    PY=/tmp/venv/bin/python        numpy scipy pillow scikit-image trimesh embreex fast-simplification
    $PY tools/town/school/prints.py      17 s   signs, names, the drawing, fish
    $PY tools/town/school/classroom.py    9 s   letters, paintings, blackboard, clock
    $PY tools/town/school/walls.py       21 s   tile, plaster, floor, ceiling
    $PY tools/town/school/stuffs.py       3 s   oak, enamel, fleece, denim
    $PY tools/town/school/cupboard.py    25 s   paint, scratches and crayon on the three little cupboards
    $PY tools/town/school/yard.py         8 s   the ground outside, the name over the doors, a lighter truck
    $PY tools/town/school/things.py       6 s   things.glb: what moves
    $PY tools/town/school/bake.py        19 s   still.glb: the building, what stands still, the light on it
    $PY tools/town/school/ears.py        2 min  Owen in the cupboard twice: crouched_owen.glb of tools/town/people as he waits, owen_ears.glb with both hands over his ears (child_hand.py)
    $PY tools/town/school/split.py       40 s   axe.glb, axe_case.webp: the fire axe's case, his door after each blow. Needs pymeshlab and libopengl0. The colour of a splinter is no colour but how it hangs askew and how dusty it is: town/school/pane.gdshader
    python3 tools/town/school/sounds.py   5 s   or only NAMES

    tools/town/school/check.sh           10 s   both walks with the stand-in of walk.gd, no pictures
    tools/town/school/play.sh             5 s   truck to truck with the real night.gd
    axe.gd                               30 s   the fire axe in the whole game, with keys and clicks. Stage "axe" of qa/run.py
    axe.gd -- --pictures=DIR             see its head: thirty pictures at 1920x1080, a minute each without a graphics card
    tools/town/school/sheet.sh LIST      20-60 s   pictures of LIST.txt on one sheet, imports what is new.
                                         Lists: shots_out shots_near shots_hall shots_rooms shots_owen shots_carry shots_gone shots_steps_a shots_steps_b
    tools/town/school/whole.sh ENDING    5 min   the whole night headless, the school real, the rest gray rooms
                                         SAVES as second word: a load at every step. EARLY=1, SECOND=1, UNTIL=house: see whole.gd
    ENDING=shut FPS=30 tools/town/host/run.sh bot.gd 900    2 min   the shared bot, with solve.gd here for the school. The rest gray
    tools/town/school/memory.sh [PLACE]  25 s    every texture that is loaded, biggest first
    tools/town/school/listen.sh OUT      5 min   walks through the school in real time, records, common/hear.py judges

`cost` depends on the size of the picture: 1600x900 takes 45 MB more than 960x540.

After things.py or a change of STILL, WALLS or LAMP in plan.gd run bake.py as well. LAMPS, ROOMS and HOLES in bake.py must match place.gd.

## Numbers

153,600 triangles with yard, trees and truck while his door is shut, 49 draws from where the walk looks, 25 MB of files, 94 MB on the graphics card where 60 are meant (`python3 tools/town/qa/places.py school`).
Video memory: 308 MB at 1600x900 together with the walking tool. memory.sh lists what it is.

## The fire axe

docs/town/HELD.md says what it is for. Everything of it hangs on `knows_axe()`; while that is false nothing is loaded, shown, said or saved, and the pictures are the same to the pixel. The words `pane axe lies blows told` stand in `dump()` only once something has happened. A night with blows in it goes on without the hands as well: then the key at his door is the blow.
With the door down and Owen in it there are 177,000 triangles, no more than axe.gd allows; on the quiet way with his door open 170,000. places.py only counts the shut door.

## Limits today

- Nobody has listened to the sounds. The beam comes back after 3.9 s, set by the length of the recording.
- The step is not heavier with Owen on her back and he does not breathe: see WISHES.md.
- The telephone is the school's own until the one of `game/town/people/` is put in.
- play.sh leaves the station out. It starts with the pin set.
- Pictures come from a software renderer. The frame rate on a real card has not been measured.
- The office has no window to the front, though one is seen there from outside.
