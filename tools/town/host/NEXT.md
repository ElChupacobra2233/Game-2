# The host side: where it stands and what comes next

The host is `game/town/host.gd` between the story (`story.gd`, `night.gd`), the places (`town.gd`,
`place.gd`) and `main.gd`, which owns screen, camera and saves. The new night is the third way to run
(`open_town`), its saves are `town_*.hwh`. `HWH_OLD_NIGHTS=1` puts the two old nights back on the title.

## What runs

- `run.sh bot.gd 900` plays the whole night from the title to the end, about four minutes without a picture:
  `ENDING=shut`, `open` or `out`, `HWH_PLAIN_PLACES=1` for gray rooms, `UNTIL=home` to stop early,
  `SAVES=1` to save and load at every step, `KEEPS=1` to keep a save of every step.
- `HWH_FIRST_PART=1 ENDING=first run.sh bot.gd` plays the version that ends at the south door, up to its last page,
  back through "Continue", and into a new night. With `PAD=1` on a controller. `first.gd` photographs what can be
  looked at in it.
- `run.sh loads.gd` tries the first call with keys, mouse and controller, the keys over the maps and the keypad,
  and every way to load, also with damaged saves. A minute and a half.
- `run.sh still.gd` tells what there is to see and hear when she stands still and does nothing.
- `SHOW=1 PICTURES=folder DATA=shut KEEP=1 run.sh shots.gd 2400` photographs the saves of a run with `KEEPS=1`,
  `PLAIN=folder` once more without a word on the glass. It holds up to 4.7 GB.
- `godot --headless --path game -s ../tools/town/host/keys_test.gd` needs no station.

## The day the nine places are joined

1. Put a place in and start `run.sh bot.gd 1200` without `HWH_PLAIN_PLACES`. The bot plays every place that
   tells it how: `solve()` in the place or `tools/town/<place>/solve.gd` (INTERFACE.md, "(C) 21:10"). The school
   and the yard have whole-night bots of their own whose steps can be turned into that, the farmhouse asks for
   it in its WISHES.md. A place without it ends the run with one FAIL that names it.
2. "cannot reach owen" was the gray box itself: it lay inside the console of the spillway, which fills the
   north wall of the line room (x 1.47 to 2.89, from z 4.21 to 4.83). It lies at (2.35, .36, 6.5) now. The FAIL
   names what she looks at instead ("telemetry"), and `SLOT=step65 THING=owen run.sh why.gd` tries one thing
   from 36 spots in a kept save and says for each what the eyes meet. A cot of the hub needs the same check.
   Feet and eyes belong to the physics, sixty times a second, and without a picture the frames run faster than
   that: `settle()` waits for two steps of the physics, words for up to thirty frames. A bot that was copied
   from here before 22:00 needs both.
3. The log has an ERROR when a place leaves her without a goal for twelve seconds, and when the story waits
   for a word (`place:truck_key`) that is in no script of the place.
4. Look at `town.took`, printed at the end of every run: seconds that each place took to come up.
5. Then one run per ending (`ENDING=shut`, `open`, `out`), one with `SAVES=1`, and `run.sh loads.gd`.

## Seen

23 December, all in gray rooms: `ENDING=open` from the title to the end without a fault (251 s), `ENDING=shut`
to the end with three faults (Owen inside the console, words read too early), all three repaired since and gone
in the run with `open`. `run.sh loads.gd` without a fault (81 s). Pictures of the opening, with and without
words, looked at one by one.

## Not done, not seen

- `ENDING=out`, `SAVES=1` and `monkey.gd` have not been run from here since the last changes of the opening.
- `hub.sitter()` is called and has never been seen here, the hub is not in this tree.
- Gray stand-ins: yard, ride, poles, school, house, motel, cells, kit, exchange, and the plain things in
  `hub_plain.gd` until `town/hub/hub.gd` brings its own.
- `place.light_at`, `town.blink`, `state.barred` and `warm.gd` have never been used by a real place here.
- The old nights (integration, office walk, preferences, title, dial, restart matrix) have not been run since
  the third way to run came in, apart from one start of each.
