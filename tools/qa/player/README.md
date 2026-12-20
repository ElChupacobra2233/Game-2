# First-person input tests

Run from the repository root with the project’s Godot 4 executable.

```sh
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/play.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/play.gd -- --pad --size=1280x800
```

Use a 60 Hz simulation for the scripted stick, mouse, collision and walking timings. Add `--verbose` after `--` to see each assertion. The script exits nonzero on failed checks. Check the log for engine errors too.

## Coverage

Both paths set the optional flat keypad and radio controls in an isolated QA save folder before the scene starts. They open on the title, press actual menu controls, walk between objects and finish the night twice by retrying the last decision. They send native Godot input events through `Input.parse_input_event`. The script reads the camera, player location and UI focus to steer. It never teleports the player, injects a selected object, emits button signals directly or calls a gameplay action. The shift clock only advances through regular gameplay and the terminal’s standby command.

- Keyboard and mouse exercise WASD, desk collisions, aiming, zoom, flashlight, crouch, controls, settings, notes, document drag and keypad entry.
- Controller exercises both sticks, analog and D-pad navigation, triggers, menu focus, setting toggles, map cursor, document reader, numeric keypad and all incident choices used on the route.
- Shared checks include the locked entrance, windows, filing cabinet, physical report and photo, lights, switchgear, map markers, accessible transcripts, CCTV, handover, radio, time changes, conversations, original and revised recordings, active call and partial number restoration, retry, final warning, both door decisions and a return to title.

Camera and recovery checks repeat turns across the ±π boundary, resume from pause, restore a scrolled transcript and peephole, and test Continue after canceling a request to overwrite the shift.

The scripted route knows puzzle solutions, skips most speech and uses the terminal to wait. It measures reachability and input behavior. It cannot establish human comprehension, emotional impact, duration of a first playthrough, device pairing, voice quality or real-time rendering performance.

## Rendered regression captures

For isolated X11 testing, install Xvfb and run on a private display. The `--native-pointer` option moves the actual window pointer so the OS and Godot agree during paper dragging. Use it only on the isolated display.

```sh
xvfb-run -a -s '-screen 0 1600x900x24' godot --audio-driver Dummy \
  --disable-render-loop --path game --fixed-fps 60 -s ../tools/qa/player/play.gd \
  -- --native-pointer --capture="$PWD/build/qa/player-images"
```

The script forces draws at named inspection points only. Inspect these captures manually. For controller captures, replace `--native-pointer` with `--pad`.

## Extended shift equipment

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/campaign.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/campaign.gd -- --pad --size=1280x800
```

The campaign smoke test begins with the Extended shift menu and checks the binder’s six sheets, accessible transcripts, notebook references, physical line room and spillway lock before the transfer. It explicitly accepts the terminal’s warnings about unresolved incidents to reach Chapter 2. It tests all four remote cameras, switching cameras while dialogue plays, the physical gate selector and patchboard, lost connections when a destination is reused, and the Grange evacuation. Both modes save and restore occupied equipment, move between campaign and demo profiles and confirm independent auto and manual saves.

The campaign tests use the same keyboard, controller and render flags as the demo. They need a complete imported project including the line room and remote cameras.
