# The old exchange

Mission 7. Rules in `game/town/exchange/place.gd`, building and flood in `shell.gd`, board and papers in `board.gd`,
wet windows with six lights in `valley.gd`. Measures: `PLAN.md`. Wishes to others: `WISHES.md`. What is open: `NEXT.md`.

## Make it again

Python with `tools/kit/requirements.txt`, from the root of the repository.

| what | command | time |
|---|---|---|
| rooms, board, coats, clock: `set.glb`, `set.gd`, `jacks.json` | `py tools/town/exchange/set.py` | 5 s |
| light, after every change of the model | `py tools/town/exchange/calm_light.py --draft`, `--middle`, for keeps without either | 1.5, 2 or 8 min |
| papers and prints (before set.py, which reads the cells of the atlas) | `py tools/town/exchange/papers.py [names]` | 2 min, photograph 6 to 8 |
| pane of the windows | `py tools/town/exchange/valley.py` | seconds |
| sounds | `py tools/town/exchange/sounds.py`, import, `--imports`, import | 22 s |
| fall of the coats, only for a new cut | `py tools/town/exchange/wardrobe.py fall` (needs g++) | |

Then `godot --headless --path game --import`.

`set.py` puts together `board_set.py` (board, chairs, lamp, headset), `house_set.py` (rooms, doors, clock) and
`wardrobe.py` (coats, raincoat). `board_set.py` uses the shapes of `tools/station`, `kit_shop_names.py` gives them stocks.

## Test

`tools/town/walk.sh exchange --script=../tools/town/exchange/walk.txt`: from the lot to the poles with a wrong
sentence, a right one out of turn, the cut cord and three saves. Pictures with `tools/kit/look.gd` and `views.gd`.

## Light

Group 0 is the pendant (.36 before the hour), group 1 the weak cool light of the wet windows. The coat hall is black
without the flashlight, on purpose.

## Listen

`night.txt` is one straight night at the board. `hear.gd` plays it with the real mixer and voices and leaves the sound for
`tools/town/common/hear.py FOLDER night`; the command stands at its top. It takes about five minutes.
