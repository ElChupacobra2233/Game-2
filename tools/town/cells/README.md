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
| start, outside the front door | 154,147 | 292 |
| office by the door | 97,176 | 216 |
| key board, front door open | 96,640 | 278 |
| corridor, flashlight on | 158,230 | 446 |
| before cell three | 158,230 | 343 |
| office on the way out, flashlight on | 153,611 | 386 |
| top of the stairs on the way out | **165,249** | 497 |
| yard on the way in, flashlight on | 154,147 | **596** |
| in the front door, looking in | **222,756** | **527** |

20,200 of them are the rain of the open-air kit, about 34,000 the truck. `_hide` in `place.gd` takes away what stands round two corners.

## What goes wrong here
- A minute each: a key that does not fit in the gate (each key only the first time; an empty hand costs nothing), and Dell's lock tried again after he has said that they bent it. The third loses Dell.
- Death: once the cells are open and she is up at the landing, the river follows to just below it. Down the steps again: the first time the water takes the light and carries her back up, the second time `night.die("water")`. Going out of doors takes the warning back.
- `ninth()` leaves three open doors, a folded blanket and boots on his bunk, the iron in the wall and the water below the bunks.
- `wrong.txt` and `lock.txt` play it with `real.gd`; `solve.gd` has `wrong` and `deadly` for the bot of the whole night.

## Light that is not a shadow map
- The cage of the corridor lamp and the pipe on the wall are computed in `light()` of `finish.gdshader` (`caged`, `past_the_pipe`): a shadow map drew their edges as stairs. Their stocks `cage` and `pipe` therefore throw none.
- The corridor lamp keeps its shadow all the way: in this renderer a lamp with a shadow comes out brighter than one without, and the light behind the bars used to jump by a fifth on the way to the gate. From the street it lights only what stands behind the gate (`BEHIND_GATE`), from z -.2 on everything. With Dynamic shadows off no lamp has a shadow, and it stays behind the gate everywhere. The blue lamp draws the small things only once she is inside (`NEAR_FRONT`).
- Dell wears `soaked.gdshader`, a copy of `town/people/cloth_air.gdshader` with less gloss. If that changes, change this too.
- The dead lamp at the far end burns in the river, and only there: fixture `untrue`, drawn for the camera of the mirror alone. Nobody mentions it.

`real.gd` with `ONLY=_06_,_07_` takes only those pictures; its command `weigh` lists the heaviest things in the picture.

With `mirrors` or `casts` false in `town.gd` (Window reflections, Dynamic shadows) the river shows nothing and neither lamp throws a shadow; with `calm` no lamp dips. `real.gd` has `setting casts off` and the like for it, once `town.gd` knows the names.
