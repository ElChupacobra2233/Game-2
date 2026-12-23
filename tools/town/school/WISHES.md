# Wishes of the school

For core:
- A hook `func cue(id: String) -> void` in `place.gd`, called when a bracketed sound of a scene begins (`here_far`, `here_right`, `here_up`, `here_left`, `here_last`). The place then plays the voice from the spot in the building. Until then the four children cannot come from four rooms.

For the lead (`night.txt`):
- The two answers at Owen's door are "It's dispatch." and "I've come to get you." They stand in `game/town/school/place.gd`, since `night.txt` has no lines for them. Please check the wording.

For core, in `tools/town/walk.gd`:
- The stand-in `Stub` has no `board()`. Please add `func board(who: String) -> void: print("BOARD ",who)`.
- `--script=` is read relative to `game/`, the README shows a path from the root of the checkout.
- `load` brings the player back about .34 m aside, the first time in a run. It is the same on `blank`: `walk.sh blank "go 0,3" save load` gives 0.34,0.18,2.97 instead of 0,0,2.97.
