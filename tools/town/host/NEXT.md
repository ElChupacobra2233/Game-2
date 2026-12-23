# The host side: where it stands and what comes next

The host is `game/town/host.gd` between the story (`story.gd`, `night.gd`), the places (`town.gd`,
`place.gd`) and `main.gd`, which owns screen, camera and saves. The new night is the third way to run
(`open_town`), its saves are `town_*.hwh`. `HWH_OLD_NIGHTS=1` puts the two old nights back on the title.

## What runs

- `run.sh bot.gd 900` plays the whole night from the title to the end, about four minutes without a picture:
  `ENDING=shut`, `open` or `out`, `HWH_PLAIN_PLACES=1` for gray rooms, `UNTIL=home` to stop early,
  `SAVES=1` to save and load at every step, `KEEPS=1` to keep a save of every step.
- `run.sh loads.gd` tries the first call and every way to load, also with damaged saves.
- `run.sh still.gd` tells what there is to see and hear when she stands still and does nothing.
- `SHOW=1 PICTURES=folder DATA=shut KEEP=1 run.sh shots.gd 2400` photographs the saves of a run with `KEEPS=1`.
- `godot --headless --path game -s ../tools/town/host/keys_test.gd` needs no station.

## When a real place arrives

1. Put it in, start `run.sh bot.gd` without `HWH_PLAIN_PLACES`. The bot cannot solve a real place: give the
   place a way through for it (`open_steps()` returns the ids to be used in order) or let `tools/town/qa` do it.
2. The log has an ERROR when the place leaves her without a goal for twelve seconds, and when the story waits
   for a word (`place:truck_key`) that is in no script of the place.
3. Look at `town.took`, printed at the end of every run: seconds that each place took to come up.

## Not done, not seen

- Gray stand-ins: yard, ride, poles, school, house, motel, cells, kit, exchange, and the plain things in
  `hub_plain.gd` until `town/hub/hub.gd` brings its own.
- `place.light_at`, `town.blink`, `state.barred` and `warm.gd` have never been used by a real place here.
- The old nights (integration, office walk, preferences, title, dial, restart matrix) have not been run since
  the third way to run came in, apart from one start of each.
