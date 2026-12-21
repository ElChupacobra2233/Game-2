# What can the dispatcher do during a long pause?

Use Godot 4.7.2 with the Extended project. Run from `game/` after importing
each checkout. Give each version its own cache and save the logs outside
the checkout.

```sh
out=$(mktemp -d)
godot --headless -s ../tools/qa/known_route.gd
godot --headless -s ../tools/qa/watch_metrics.gd > "$out/rehearsal.log" 2>&1
godot --headless --max-fps 20 -s ../tools/qa/watch_metrics.gd -- --realtime > "$out/clock.log" 2>&1
```

The first command after setup exercises the campaign rules directly. The
dispatcher already knows the numbers and routes, leaves the red handset
alone, plays DISPATCH once and prepares the final connections in advance.
This checks that experienced play can still save everyone. It bypasses
physical input and playback time.

For the corresponding host rehearsal without standby, use
`godot --headless -s ../tools/qa/foreknowledge.gd`. Its `FOREKNOWLEDGE`
summary counts starts of the red bell player, seconds with an active
forecast and seconds when waiting was available. It also reports the last
action, every forecast selected on the CRT and whether the red handset
ever came off the hook. This route steps the mixer and desk at 0.2 seconds
per tick. A count of starts cannot establish how loud or intrusive the
ringer sounds at play speed.

The two longer runs use the main scene and the existing
[`optional_clock.gd`](optional_clock.gd) encounter route. They hear the
forecasts and callbacks, take the personal calls, investigate the office
and never use standby. The rehearsal advances in 200 ms steps. The last
command takes at least 3 hours 33 minutes. Leave the clock uncoupled from
rendering and omit `--fixed-fps` for that run. Only the real-time route
samples occupied audio players for the separate `UNSCORED` count. A headless
run does not test speaker output, physical targeting or a player's reaction.

Check the exit status, engine errors, campaign checks and `QUIET AUDIT`
summary before comparing logs. Compare the two `CLIPS` counts, including
the last line. An `INTERRUPTED` entry identifies a cue that was still
pending when another began. Completion here means the dialogue queue
reported the line heard, including caption skips.

The [sampler](quiet_audit.gd) excludes
dispatch work, active performances, new disturbances and a three-second
tail. Weather, ordinary room sounds and evidence already in place can
remain. A sampling jump over one play second breaks the measurement.
Each `WATCH {` line describes one ordinary stretch longer than 90 play
seconds. Totals include the full length of those stretches.

| Field | Meaning |
| --- | --- |
| `from`, `to`, `seconds` | Office clock bounds and elapsed play time. The opening clock runs at four times normal speed. |
| `after` | Last completed voice cue. Other work may have occurred since it finished. |
| `tasks`, `task_visible_seconds` | Suggested tasks in order and total time with the objective HUD visible. A task can persist after the HUD fades. |
| `standby_seconds` | Time an ordinary CRT wait was available, sampled once per play second. This excludes bypassing unresolved work. |
| `wait_label_seconds` | Time the CRT text included WAIT AVAILABLE. This says nothing about where the operator looked. |
| `followups` | Personal calls offered in the CRT follow-up list at any sample during the interval. |
| `unselected_revisions` | Recordings different from their first take at the start of the interval whose current version the operator had never selected at the CRT. Selection alone does not establish comprehension. |

For a quick review, sort the stretches by length and read the nearby
events in the original log.

```sh
python3 - "$out/rehearsal.log" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as log:
    gaps = [json.loads(line[6:]) for line in log if line.startswith("WATCH {")]
for gap in sorted(gaps, key=lambda item: item["seconds"], reverse=True):
    print(gap["from"], gap["seconds"], gap["after"], gap["tasks"], gap["followups"])
PY
```

Compare the same route, time step and question in both versions. A late
reminder can split one long interval into two shorter ones and increase
the count. Review the opportunity before and after the reminder. Use
blind sessions to tell useful reflection from losing track of the shift.
