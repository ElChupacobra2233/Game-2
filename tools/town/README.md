# Walking through one place without the station

`walk.sh` starts one place of the town alone, with the same player as the game: the same size, steps and keys. It needs about a second to start, 0.5 GB and no lock, so it can run while others work.

```sh
tools/town/walk.sh blank "go 0,1" "go 0,-1" "go 1.6,-1.2" "use fuse" "shot fuse" \
	save "go -2,-3" "use fusebox" "expect flag blank_done" load "expect no flag blank_done"
```

The first word is the place, or the way the player comes: `"street>motel:back"`. Everything after it is done in order. Commands with a space need quotes. Long walks belong in a file with one command per line:

```sh
tools/town/walk.sh motel --script=tools/town/motel/round.txt
```

Everything that is wrong starts with `FAIL` or `ERROR LINE`. The last line says `WALK  ok` or `NOT OK`, and the exit code is 0 only when nothing failed, no line of the log said `ERROR` and nothing leaked. The whole log and the pictures lie in `build/town/<place>/`.

## Commands

All numbers are metres from the middle of the place, as in `_hit()`: +x east, -z north, y up.

| | |
|---|---|
| `go X,Z` | walk there in a straight line with the key held. Says what stands in the way, or that the floor ends |
| `run X,Z` | the same with Shift held. Only faster where the place is out of doors |
| `wall X,Z` | walk that way and expect to be stopped. For edges of the world and shut doors |
| `at X,Y,Z` | stand there without walking |
| `look X,Y,Z` | turn the eyes to a point. Also `north south east west up down` |
| `use ID` | turn to the thing, check that the eye reaches it from here, and use it. `use ID!` skips the check |
| `say ID` | choose an answer that `night.offer()` has put on the screen |
| `leave WAY` | through a way out, with the black screen. `leave station` is enough |
| `torch on`, `crouch on`, `zoom on` | and `off` |
| `wait 1.5`, `wait quiet` | seconds, or until nobody speaks |
| `shot NAME`, `shot NAME 40` | a picture, or one with that field of view in degrees |
| `around NAME` | ten pictures: eight round the compass, up and down |
| `survey` | see below |
| `save`, `load` | remember this moment, and come back to it as after a restart: the place is freed and built again |
| `flag NAME`, `flag NAME off`, `water .6`, `lights off` | what the night would have done |
| `goal`, `hint`, `where` | print them. `where` = feet and heading |
| `expect ...` | `flag NAME`, `no flag NAME`, `goal some words`, `place ID`, `at X,Z`, `target ID` (what the eye rests on) |
| `cost` | triangles, meshes, materials, draws in the picture from here, video memory |

A script may be named from where you stand or from the top of the repository. Options: `--from=WAY`, `--dir=FOLDER` for the pictures, `--flags=a,b` set before the place is built, `--kept='{"opened":true}'` what the place remembers of an earlier visit, as its `dump()` writes it, to begin in the middle of a scene, `--set=casts:off,calm:on` for the settings of the player (`casts` Dynamic shadows, `mirrors` Window reflections, `calm` Reduce flashes), `--script=FILE`, `--cell=.125` for a finer survey, `--quiet`. Outside: `WALK_SIZE=1280x800`, `WALK_LIMIT=900` seconds, `DISPLAY`.

## survey

Fills the place from where the player stands with the hull and the steps she can take, and draws it:

```
@ player   . floor   # wall   O hole or a drop of more than 60 cm   > way out   * a thing to use
```

It fails when there is a hole at the edge of the floor, when a way out cannot be walked into, and when a thing cannot be used from anywhere the player gets to. It says from where each thing is used best, which is a good place for a `go`.

## What the tool has instead of the night

A small night that remembers flags and prints what it is told (`SAY JOB PAD CLOCK TELL ASK ABOARD`). `night.say()` prints every line and takes as long as it does, 15 letters a second, and then calls `heard()`. It reads `game/town/lines.json`, or `docs/town/night.txt` as long as that is not made yet. Before a sound in square brackets it asks `cue()` of the place and says so. A scene that is not written takes 1.5 s.

Sounds are named in the log and not played. `sound not made yet` is a remark, not a failure.

A place with `grounds()` (the yard) gets the storm and stands in the middle of the world. The station itself is not there.
