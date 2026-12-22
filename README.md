# HIGH WATER HOTLINE

**November 1997.** The beige line takes calls from Bellwether. The red one takes calls from Bellwether nine minutes from now.

A private first-person horror game for Windows and Linux. Choose **Begin night shift** in the standalone demo. In the full build, choose **Play demo** for the same opening or **Extended shift** to stay at the desk for six chapters. The two modes keep separate saves and share your case files. Both run offline. Calls use temporary synthetic performances. Some photographs use generated imagery.

Allow a little over half an hour for the opening. The station clock runs from 23:47 to 03:32 over a full night. The first sixteen minutes on the clock take four minutes to play. That leaves about 3 hours and 33 minutes of play in all, before pauses, standby or sitting still. How long a first visit takes still needs a human playtest.

## Play

Extract an entire desktop archive and run `HighWaterHotline.exe` or `./HighWaterHotline.x86_64`. Leave the adjacent PCK in place. Start with the cassette behind the red telephone, next to the coffee cup. Use headphones. The story involves children in peril, flooding, implied deaths, and medical distress. A reduced-flash option is available.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Walk, look | WASD, mouse | Left stick, right stick |
| Sit or stand at the desk | C | D-pad down |
| Use, pick up, put down | E or click | A |
| Step away | Esc or right click | B |
| Inspect, lower viewpoint | Hold right click, Ctrl | LT, left stick press |
| Turn around, flashlight | R, F | Right stick press, Y |
| Log and notes | Tab | View |
| Change notebook text size | Ctrl + minus or plus | LB or RB |
| Erase digit, place call | Backspace, Enter | LB, RB |
| Radio presets | 1–4 | LB or RB |
| Change security camera | 1–3 | LB or RB |
| Stop handover while pointing at deck | Backspace | RB |
| Skip a line | Space | X |
| Pause, settings | Esc or P | Menu |
| Save, restore | F5, F9 | Pause menu |
| Paper size, pan | Wheel, drag | LB/RB, right stick |
| Pin, read transcript | Click, T | Left stick + A, Y |
| Road card, trace route | Q, left or right arrow | D-pad up, left or right |

To write with a controller, open the log with View and choose Write. Move between keys with the D-pad or left stick. Press A to type, X to erase or Y to add a space. Use the right stick to move the caret and B to return to the log. You can switch to a physical keyboard during an edit.

Movement gets you up from the chair. Look left for the directory and dial four digits, then CALL. Choose either the folded map on the desk or the map on the right wall. They share pins. Trace a route to compare the approach to each crossing. The CRT can play an old version of a call, compare it to a revision and wait for the next report. The clock runs while using equipment. Sit still at the desk while nobody is in danger and the clock on the wall runs ahead to whatever comes next. Any movement stops it. Turn this off under Settings, Accessibility. Retry restores the latest incoming incident or chapter handover. A manual save stays independent of autosave. Continue finds the newest successful save for that shift, including a manual save or retry point made just before a failed autosave. Once a night has ended, the title offers Last decision in its place, which goes back to the retry point. Starting over asks for confirmation when recoverable progress exists. Interrupted speech repeats from the start of the sentence.

For a comparison, listen through the end of two versions of the same incident. Reading and advancing the captions counts too. The timecard in the hall has the same zoom, pan and transcript controls on both impressions.

## Run from source

Godot 4.7.2 was used for development and export. Use the matching stable desktop templates to package. No Blender or Python install is required to play. Open `game/project.godot`, or run from this directory.

```sh
godot --headless --path game --import
godot --path game
tools/qa/verify.sh
python3 tools/package.py --edition demo
python3 tools/package.py --edition extended
```

The verification script audits the recording manifest, source files, script signatures and import metadata before Godot opens the project. Run `python3 tools/audio/inventory.py` for that audit alone. On a shared build computer, `export HWH_QA_TIMEOUT=14400` before running verification or packaging gives each stage the same wall-clock allowance as the cloud rehearsal. The default 600 seconds can cut off an entire night in mid-test. Each failure still blocks export. See [the director’s report](DIRECTORS_REPORT.md) for the evidence and remaining hardware checks.

The packager requires Python 3.12+, Bash, Git and a Linux build host. It builds a clean Git revision, tests it and verifies both archives under `build/packages`. Uncommitted changes are deliberately excluded. For a real-time, headless opening run `godot --headless --max-fps 30 --path game -s ../tools/qa/long_shift.gd`. Use `campaign_clock.gd` in the same directory for the longer shift. See the [input tests](tools/qa/player/README.md) for keyboard and controller routes. Use `tools/qa/capture.sh` with a private display for scripted frame captures. See [QA](PLAYTEST_RESULTS.md) and [limitations](KNOWN_ISSUES.md).

After packaging, [audit the Linux and Windows pair](docs/qa/package-audit.md) against the source commit. The host editor can check the packed scripts, timed audio and edition boundaries without running either executable. Extract the two editions in separate directories for desktop input tests. Each has a data file named `HighWaterHotline.pck`.

The Godot compatibility renderer keeps the room testable with software OpenGL. [Art](ART_DIRECTION.md), [sound](AUDIO_DIRECTION.md) and [printed evidence](tools/map/README.md) have offline source pipelines. The shipped package contains their outputs. The opening simulation lives in `game/sim`, the long shift in `game/campaign`, spatial presentation in `game/desk`, `game/world`, `game/storm` and `game/sound`. `game/main.gd` connects the player, devices and saves.

## Production

Use the [private observation sheet](docs/qa/first-watch.md) for a blind opening session. Keep the observer’s copy and the [voice direction](docs/voice/SUPERVISOR.md) away from first-time players.

[Design](GAME_DESIGN.md) · [Roadmap](ROADMAP.md) · [Writing](STORY_BIBLE.md) · [Characters](CHARACTER_BIBLE.md) · [Timeline](TIMELINE_RULES.md) · [Incidents](EMERGENCY_DATABASE.md) · [Steam research](docs/MARKET.md) · [Log](DEVELOPMENT_LOG.md) · [Handoff](NEXT_SESSION.md)

Keep the repository and builds private. Engine and font notices ship alongside the game. Do not publish or distribute without owner approval. No Steam SDK, telemetry service, online account, microphone or paid runtime service is needed.
