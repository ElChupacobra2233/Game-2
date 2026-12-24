# The sheriff's cells

`game/town/cells/place.gd` plays the place. Everything in it is modelled and painted by the scripts here.
`py` is `build/venv/bin/python` with numpy, scipy, Pillow, trimesh, embreex and mitsuba 3.7.1 (3.10 refuses the
face format of `hall_set.shelter`).

| | |
|---|---|
| `py tools/town/cells/block.py` | stair, corridor, three cells, gate, walls of the office: `block.glb` |
| `py tools/town/cells/office.py` | furniture, `office.glb` |
| `py tools/town/cells/outside.py` | front, lamp, door, iron, fence, reel, cable: `outside.glb` |
| `py tools/town/cells/bounce.py` | **always after any of these**: light that has been round the room, 15 s, into UV2 |
| `*_prints.py` | sheets for paper, plates, dirt, and `lot_*.png` for the ground |
| `py tools/town/cells/sounds.py` | the 53 sounds |

Then `godot --headless --path game --import`.

`fixture__stock` is the name of every mesh. What a stock looks like stands in `STOCKS` of `place.gd`, how it is
painted in `finish.gdshader`. Things that move are modelled round their own origin.

## Walks

`tools/town/walk.sh ride\>cells --script=tools/town/cells/NAME.txt`

`walk` the whole way with wrong tries and saves, `order` other orders, `pictures`, `late`, `late2`, `edges` for the
eye (`WALK_SIZE=960x540`), `cost` for the budget.

`real.gd` walks the same scripts with the real `night.gd`; how to start it stands at its head. Both `walk` and `order`
end there with Dell aboard and the pin on the board.

`solve.gd` tells the bot of the whole night (`tools/town/qa/whole.py out`) what to do in here.

## Budget, measured with `cost.txt` and `pictures.txt`

| from | triangles of 160,000 | draws of 500 |
|---|---|---|
| truck | 152,461 | 326 |
| office by the door | 152,461 | 419 |
| key board, front door open | 151,925 | 409 |
| corridor | 157,696 | 427 |
| office on the way out, flashlight on | 151,925 | **569** |

20,200 of them are the rain of the open-air kit, about 34,000 the truck. `_hide` in `place.gd` takes away what stands round two corners.

## What goes wrong here
- A minute each: a key that does not fit in the gate (an empty hand at the gate costs nothing), and Dell's lock tried again after he has said that they bent it. The third loses Dell.
- Death: once the cells are open and she is up at the landing, the river follows to just below it. Down the steps again: the first time the water takes the light and carries her back up, the second time `night.die("water")`. Going out of doors takes the warning back.
- `ninth()` leaves three open doors, a folded blanket and boots on his bunk, the iron in the wall and the water below the bunks.
- `wrong.txt` and `lock.txt` play it with `real.gd`; `solve.gd` has `wrong` and `deadly` for the bot of the whole night.
