# Yard

The real ground round the station, at the world's origin (`grounds()` is true). The storm (`game/storm/`)
stays what is seen there; `game/town/yard/` adds what one can walk on, the outside of the station, the
shed, and what can be done.

| file | |
|---|---|
| `place.gd` | what she does and what the story is told: `box_lift`, `window_seen`, `truck_key`, `pipe`, `south_door`, flag `bottle_full` |
| `ground.gd` | every wall, step and ramp. The call box is entered: its floor is 36 cm up, and only from there one sees over the sill to the desk |
| `shell.gd` | puts together what stands there |
| `station.*` | the outside of the station, from `station.py` and `station_paint.py` |
| `sitter.gd` | her window: the chair that turns to it while she looks, somebody at her desk, the chair that is empty at the second look |
| `game/sound/town/yard/` | from `sounds.py`, needs the package `soundfile` |

In `storm.gd` for whoever is outside: `visit()` (box, door, receiver), `tread()` (rings round the legs),
`rain_round()`, `empty_lot(on)` (no other car, no cup in the box; the host calls it),
`bridge_goes(seconds)`, `far_side(on)`. `dawn(level, seconds)` exists and nobody uses it.

## Walks

	godot --headless --path game --fixed-fps 60 -s ../tools/town/yard/walk.gd -- yard ../tools/town/yard/walk.txt

`walk.txt` the introduction, `shed.txt` the bottle, `end.txt` the way home (`--from=poles>yard`), `last.txt`
the box at the very end. `STATION=1` puts the real rooms behind the windows.

## Limits

- Nobody has listened to the sounds. They were measured and looked at.
- `whole.gd` plays it inside the whole game without a picture; nobody has seen it there.
- The figure at the desk is the dispatcher of the old night.
- Truck, sedan and posts end at y -.47. The water never falls below that.

## The whole night

`ENDING=shut|open|out tools/town/yard/bot.sh` plays the new night from the first call to its end with the real
yard in it, headless, in about four minutes. `SAVES=1` saves and loads at every step. The rest is
`tools/town/host/bot.gd`; only what the real yard asks for (walk to the box, open the shed, choose the bottle) is
in `bot.gd` here.
