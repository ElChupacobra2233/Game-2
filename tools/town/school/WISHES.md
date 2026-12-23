# Wishes of the school

For core:
- `cue(sound_id)` is written in the school's place.gd. It plays `here_far`, `here_right`, `here_up`, `here_left`, `here_last` from `game/sound/town/school/<id>.ogg` as soon as the lead has put the recordings there, and answers false until then.
- While Owen is carried (`town.place.carried`) the player should walk at about .8 of her speed. A place has no way to say so.

For core, in `tools/town/walk.gd`:
- The stand-in `Stub` has no `board()`. Please add `func board(who: String) -> void: print("BOARD ",who)`.
- `--script=` is read relative to `game/`, the README shows a path from the root of the checkout.
- `load` brings the player back about .34 m aside, the first time in a run. It is the same on `blank`: `walk.sh blank "go 0,3" save load` gives 0.34,0.18,2.97 instead of 0,0,2.97.
