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
| shade under the headset | `py tools/town/exchange/headset_shade.py` | seconds |
| pane of the windows | `py tools/town/exchange/valley.py` | seconds |
| sounds | `py tools/town/exchange/sounds.py`, import, `--imports`, import | 22 s |
| fall of the coats, only for a new cut | `py tools/town/exchange/wardrobe.py fall` (needs g++) | |

Then `godot --headless --path game --import`.

`set.py` puts together `board_set.py` (board, chairs, lamp, headset), `house_set.py` (rooms, doors, clock) and
`wardrobe.py` (coats, and the raincoat out of `tools/station/coat`). `board_set.py` uses the shapes of `tools/station`, `kit_shop_names.py` gives them stocks.

## Test

`tools/town/walk.sh exchange --script=../tools/town/exchange/walk.txt`: from the lot to the poles with a wrong
sentence, a right one out of turn, the cut cord and three saves. Pictures with `tools/kit/look.gd` and `views.gd`.

## Light

Group 0 is the pendant (.36 before the hour, 1 at the board, more for eyes in the coat hall, .34 for the last lamp, .22 after the key), group 1 the weak cool light of the wet windows. The coat hall is black
without the flashlight, on purpose.

## Listen

`night.txt` is one straight night at the board. `hear.gd` plays it with the real mixer and voices and leaves the sound for
`tools/town/common/hear.py FOLDER night`; the command stands at its top. It takes about five minutes.

`real.gd` plays the exchange inside the real night (`town/night.gd`), without a picture: the desk of tools/town/qa brings somebody
to the turnout, `real.txt` is walked in the real place with that story, then the desk plays on to the ending. Eight seconds each:

    godot --headless --path game --fixed-fps 60 -s ../tools/town/exchange/real.gd -- exchange \
        --script=../tools/town/exchange/real.txt --order=kit --ending=shut

`saved.txt` is the second walk for `real.gd`: saves in the middle of a call and between the sirens, and what the board says about letting
go. It also looks at answers, voices, names, hints and slips (`_board`).

`--order` is who is fetched last, `cells` or `kit`. `--ending` is `shut`, `open` or `out`.

`drowned_truck.py` cuts `truck.glb` out of `storm/car_truck.glb`: what shows over the water, 3,400 of 33,400 triangles. It borrows
the sheets of the truck. After it: import, no light to trace.

`solve.gd` tells the bot of the whole game (tools/town/host/bot.gd) what to do here.
