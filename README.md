# HIGH WATER HOTLINE

**November, a river out of its banks, one lit window.** You are alone in a small dispatch station on your first night. The beige telephone takes calls from the county. The red one rings nine minutes before anything has happened. A man called Kit talks you through it from the other end of the line, and he is very good at it.

A private first-person horror game for Windows and Linux. It runs offline. There is one night. The station is where it begins and where it keeps coming back to; everything else happens out in the county, alone, with a flashlight.

## Where it stands

This branch holds the new night, and it is not finished.

- The whole night can be played from the title to each of its three endings.
- The rooms and roads out in the county are plain gray stand-ins here, with the right doors, keys and distances. The real ones are built separately and will be joined to this branch.
- Everything that is said has a recording. The performances are synthetic.
- Only scripts have played it so far. No person, no real graphics card and no handheld has. Windows has only been tried under Wine.

The earlier game, with its two editions and its hours at the desk, is finished and lives on `development`.

## Play

Unpack an entire archive into its own folder and run `HighWaterHotline.exe` or `./HighWaterHotline.x86_64`. Leave the PCK file beside it. Use headphones. The story involves flooding, a child in danger, implied deaths and medical distress. Reduce flashes, in Settings under Accessibility, softens lightning and flickering lamps.

What to do next always stands in the upper left corner. The clock only moves when you have got something done, so nobody ever has to wait for it and nobody has to hurry.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Walk, look | WASD, mouse | Left stick, right stick |
| Use, pick up, put down | E or click | A |
| Give an answer | 1–4, or wheel and click | D-pad down, A |
| Ask him | T | D-pad up |
| Hear the call again | R | D-pad left |
| Flashlight | F | Y |
| Sit or stand at the desk | C | D-pad down |
| Hurry, outside | Hold Shift | Hold the left stick down |
| Bend down | Hold Ctrl | Hold the left stick down, inside |
| Look closer | Hold right click | Hold LT |
| Turn around | Mouse | Press the right stick |
| Hang up, put away, step back | Esc | B |
| Skip a line | Space | X |
| What to do next | Tab | View |
| Put a pin in the map, or take it out | Click | A |
| Drive the truck | Hold W, look where to turn | Left stick, look where to turn |
| Save the night, load it | F5, F9 | Pause menu |

Keys can be changed in Settings. On a slow computer the 3D resolution goes down by itself and comes back when there is room. The first start takes longer, because every surface is drawn once before the title; Space, or X on a controller, skips that.

## Run from source

Godot 4.7.2 is used for development and export. No Blender or Python is needed to play.

```sh
godot --headless --path game --import
godot --path game
```

`HWH_OLD_NIGHTS=1` in the environment brings back the title of the earlier game, whose code is still in the tree.

## Test and pack

```sh
python3 tools/town/qa/run.py
tools/qa/verify.sh
python3 tools/package.py --edition town --ref HEAD --draft
```

The first command runs the ten stages of the new night: the script, the recordings, the engine, two hundred simulated nights, the story's own rules, the directions on the screen, the clock, the ways, the warming up of the pictures and the map. `--list` names them. The second runs the stages of the earlier game that still apply. The packer builds a clean commit for Windows and Linux under `build/packages`; `--draft` allows gray rooms and lines without a recording. [Testing](docs/town/QA.md) explains all of it, including the bot that plays whole nights in the running game.

## Read on

These give the story away.

- [Design](docs/town/DESIGN.md): the night from beginning to end, and why
- [Every word that is spoken or shown](docs/town/night.txt)
- [Building a place](docs/town/BUILD.md) and [how the parts talk to each other](docs/town/INTERFACE.md)
- [Testing and packing](docs/town/QA.md)

[Art](ART_DIRECTION.md), [sound](AUDIO_DIRECTION.md), [known issues](KNOWN_ISSUES.md) and the other papers in this folder were written for the earlier game. What they say about the station itself still holds.

Keep the repository and builds private. Engine and font notices ship alongside the game. Do not publish or distribute without owner approval. No Steam SDK, telemetry service, online account, microphone or paid runtime service is needed.
