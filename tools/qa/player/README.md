# First-person input tests

Run from the repository root with the project’s Godot 4 executable.

```sh
godot --headless --path game --import
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/play.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/play.gd -- --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/navigation.gd -- --pad --size=1920x1080
```

Use a 60 Hz simulation for the scripted stick, mouse, collision and walking timings. Add `--verbose` after `--` to see each assertion. The script exits nonzero on failed checks. Check the log for engine errors too.

Most of these routes are stages of `tools/qa/verify.sh`. `python3 tools/qa/stages.py --list` prints the name and the arguments of each, and `python3 tools/qa/stages.py NAME` runs one.

## Coverage

Both `play.gd` paths set the optional flat keypad and radio controls in an isolated QA save folder before the scene starts. They open on the title, press actual menu controls, walk between objects and finish the night twice by retrying the last decision. They send native Godot input events through `Input.parse_input_event`. The script reads the camera, player location and UI focus to steer. It never teleports the player, injects a selected object, emits button signals directly or calls a gameplay action. The shift clock only advances through regular gameplay and the terminal’s standby command.

- Keyboard and mouse exercise WASD, desk collisions, aiming, zoom, flashlight, crouch, controls, settings, notes, document drag and keypad entry.
- Controller exercises both sticks, analog and D-pad navigation, triggers, menu focus, setting toggles, map cursor, document reader, numeric keypad and all incident choices used on the route.
- Shared checks include the locked entrance, windows, filing cabinet, physical report and photo, lights, switchgear, map markers, accessible transcripts, CCTV, handover, radio, time changes, conversations, original and revised recordings, active call and partial number restoration, retry, final warning, both door decisions and a return to title.

Camera and recovery checks repeat turns across the ±π boundary, resume from pause, restore a scrolled transcript and the view through the door glass, and test Continue after canceling a request to overwrite the shift.

`navigation.gd` starts with the default controls. It switches to larger desk controls through Settings, checks the stored preferences, follows the listed phone and radio shortcuts and resumes from pause on the selected control. A keyboard types a note across a controller pause. The route simulates a write failure by redirecting its private save directory to an existing file, then restores that directory and retries. Separate UI fixtures exercise long remapped key names. The extended save confirmation is checked when the campaign is available.

`vhf_prompt.gd` projects the radio display, lamps, tuning wheel, preset keys, duty log and photograph into the active view. It checks prompts against the actual print, objective, controls, Kit’s voice and an injected sound caption. The route stands up, walks to the breaker and returns to battery power. Use `-- --pad --contrast --size=1280x800` to set the strongest contrast, the largest captions and the 50° field of view through the menu. This adds views from the desk edge and a magnified pass on the lower parts of the prints.

The independent geometry fixture `godot --headless --path game --fixed-fps 60 -s ../tools/map/paper_prompts.gd` measures the tallest installed caption at 34 px, then tests 9,216 views in 16∶9, 16∶10, 4∶3 and 21∶9. It projects the printed areas separately from their interaction boxes. It includes non-centred aim, close crouching, remapped Insert and gamepad labels.

The scripted route knows puzzle solutions, skips most speech and uses the terminal to wait. It measures reachability and input behavior. It cannot establish human comprehension, emotional impact, duration of a first playthrough, device pairing, voice quality or real-time rendering performance.

## County survey and route card

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/field.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/field.gd -- --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/minibus.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/minibus.gd -- --pad --size=1280x720
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/pin_tin.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/pin_tin.gd -- --flat --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/roads.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/roads.gd -- --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/page_restore.gd -- --size=1280x800
```

`field.gd` starts in the chair and marks four landmarks from the folded survey. It opens the neighbouring clipboard and CRT, walks to the wall, lifts tacks, then restores the chart at the desk. It checks each position on both copies and the selected location in the shift. `roads.gd` covers the route overlays, card, transcript and zoom through a manual save.

`minibus.gd` parks Bus 7 on Cider and Pine Rest, reloads with the model at rest and in hand, and marks beneath it. It sets the pencil aside, brings it back and checks that it stays on a mark. The same save then opens with larger desk controls. The test checks both paper and transcript selection against the wall tacks and desk copy.

`pin_tin.gd` lifts marks on printed names through the transcript, places adjacent pins at high magnification and fills the tin with 24 unnamed marks. It reloads the full map, makes room and dispatches Vega. Removing the pin during and after the intercept keeps the arrival time, clues, tapes, field reports and recorded decisions intact.

`page_restore.gd` uses the gamepad to aim at Cider, zoom in and save a scrolled 36 px transcript. It starts another headless Godot process with the same private slot at 1024 × 768, uses Continue from the title and checks both the visible lines and the next pin. The second process starts with no in-memory reader preferences.

## Notebook

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/notebook.gd -- --size=1280x720
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/notebook.gd -- --extended --pad --size=1024x768
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/notes_pad.gd -- --pad --size=1280x720
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/notes_pad.gd -- --pad --extended --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/map/typewriter.gd
```

The notebook routes type a two-line personal note during handover, enlarge older testimony, follow the phone book link and save on the linked paper. Returning after load must restore the same position on the Voices page and focus the phone book link. Ctrl and plus or minus, the two shoulder buttons or the printed A− and A+ buttons adjust text. The controller route uses a keyboard for free text. Both paths open Kit’s duty carbon with the arrow keys or D-pad, save in the enlarged transcript and check that closing the reader restores the tab, note and caret. The mouse also passes over the carbon button while typing. The two routes are the stages `note_keys` and `note_links`.

`notes_pad.gd` chooses Write with a controller during Kit’s handover. It enters a number, adds a line, changes case and corrects the note without a physical keyboard. It pauses, saves and loads with the keys in use. It checks the active key, caret, paper copy and the first hardware keystroke when switching inputs. B, Escape and Done return focus to Write. The final visit appends to the note. Add `--contrast` after `--` to enable high contrast, 34 px captions and 32 px notebook text through the menu and shoulder buttons.

`typewriter.gd` checks all 55 keys, legend contrast at both ends of each key’s shading, four aspect ratios, caption clearance, movement through wrapped text and the 8,000-character limit. Tests include an oversized paste in the middle of a full notebook and a save made before the keyboard was introduced.

## First shift with default controls

`ora.gd` follows two interrupted calls. It hangs up before Ora corrects the room count, checks the callback reminder in play and on the notebook, then tries the filing form. It loads the earlier save, interrupts Ora during the correction and calls back to hear it through. No extra call is required to use the form. When Bus 7 rings, it opens the atlas before Cal speaks, hangs up, checks the replay and dispatch deadlines, then immediately diverts the bus without replaying the tape.

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/ora.gd -- --size=1280x720
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/ora.gd -- --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --verbose
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --verbose --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --details
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first.gd -- --details --pad --size=1280x800
```

`first.gd` starts with a fresh profile and keeps the physical telephone, radio and CRT. It lets the briefing, calls and survivor reports play in full. It checks that objectives wait for speech and handset return, files Ora’s occupancy count, compares both clocks, marks the crossing, verifies Cal’s readback and hears the altered call before dispatching aid. It checks the three clues on the CRT, then checks that OVERDUB stays locked through dispatch and tape selection. The completed revision includes the horn behind Seven. The script follows the archive clue through the final door decision. Verbose logs show fixed-frame seconds next to station time and individual cues. The route knows the answers and uses standby between incidents, so these times measure scripted interactions only.

`--seated` uses the folded survey, checks the crossing illustrations and traces E2 before changing the Pine Rest marker. Cal’s description of the sheds enables the direct E2 readback. This route takes it, while the wall map route names the crossing manually. The opening through Cal’s successful detour must work without taking a step. Combining `--seated` and `--details` adds the scheduled hall visits and returns to the chair with C or D-pad down.

`--details` takes two detours down the hall. The dispatcher checks the single punch, comes back after the clock stamps the card again, compares the two copies in large print and plays the two sets of four digits on the terminal. Playback must leave the receiver down and the town’s dispatch decisions unchanged.

`play.gd` also attempts the wrong room count and crossing, corrects each and saves during the driver’s readback. It interrupts automatic standby, replays a field report and restores standby from the middle of that report. Whoever rings back ends a wait first. Both routes answer the four of them, check who is on which set, and fail if anybody rings twice or out of turn.

Both routes inspect the exchange photograph. The fresh route asks Tess where the wire fell and marks the orchard steps directly on the print. The flat-control route marks the service meter, saves during the accessible transcript, restores, clears the mark and corrects it before calling Vega. The marker should remain on the print after dispatch without changing the wall map.

## Optional controller audit with tasks hidden

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/first_unaided.gd -- --seated --pad --size=1280x800 --ridge-access
```

The route turns off **Show current task** through Settings and checks that the usual instructions stay hidden. It uses the folded survey, files the three rooms, calls Cal while he is still loading and returns to the CRT before the first alarm. After the E2 mark and Cal’s description of the road, another press of A must repeat his answer without naming a crossing or changing the recording. The route then gives the separate detour order, asks Lenora about access and finishes at the door.

Use this optional audit to catch changes to focus or controls. The script knows the answers and uses standby. A first-time player still needs to test how readily the evidence leads from one call to the next.

## Accessibility during calls

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/legible.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/legible.gd -- --pad --size=1280x800
```

`legible.gd` enables reduced flashes, persistent high-contrast guidance and the largest captions from the title menu. It follows the detailed opening through the final scene. It opens the largest directory transcript during the handover and reviews the shift log on both telephone lines. The keyboard route also types during both calls.

The script samples each foreground line after the interface has settled. Checks cover text, size, visible line count, screen bounds, task visibility and overlap with buttons whose scroll area is visible. It inspects the sound of the rear latch within Cal’s recording and the change of speaker location during the visit. Add `--rabbit` to test both plays of Cal’s later call. Use `tools/audio/test_visitor.gd` at `--max-fps 60` for the actual audio clock and phase timing. Inspect rendered captures separately for readability, motion and visual contrast.

Add `--sound-cues` after `--` to turn off speech captions. The crossing bell, children, rear latch, siren pattern, both perspectives on the air horn and electrical hum must still appear in writing. The script verifies both the individual captions and the choice saved to the private profile.

## Live alarms without standby

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/watch.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/watch.gd -- --pad --size=1280x800
```

`watch.gd` follows the same route as `first.gd -- --details` with every simulated clock tick intact. It takes the four red calls from the notebook, the CRT, the open station and the west window. It checks the incoming stamps, the receiver resting in the cradle when Cal’s number repeats by itself, the 540-second offset from the player’s first keypress and uninterrupted access to both versions of the timecard. It also checks that the two crew arrival reports play exactly once and begin within a tenth of a second of the scheduled arrival.

Each wait deliberately leaves the controls alone as soon as the route has solved an emergency. The log measures that wait and its longest stretch without foreground dialogue or the repeated line tones. This allows comparison across changes to dispatch pacing. Rain, room sounds and other station events can still occur during these intervals. The elapsed time is measured in fixed simulation frames. Godot runs the frames as quickly as the machine allows.

## West Bench 14

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/entry.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/entry.gd -- --pad --size=1280x800
```

`entry.gd` uses the uninterrupted watch to reach Fitch’s service message. It restores the follow-up on the CRT, walks to the door and aims at three separate targets. The manual route saves after one tap, leaves the plate, restores the partial pattern and finishes it with two different intervals. Mouse and keyboard disconnect the leads. Controller keeps the monitor connected.

The script measures the inside taps and outside reply in station time. It expects the first reply three seconds after the whisper, verifies each interval to within two simulation frames and continues through the final door decision. These checks use the game’s strike and reply signals. They do not measure audio output latency.

Add `--assisted` after `--` to use F or controller Y for the whole pattern instead of recording a partial tap.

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

The campaign tests use the same keyboard, controller and render flags as the demo. They need a complete imported project including the line room and remote cameras. Both `campaign.gd` and `night.gd` use flat controls by default. Add `--physical` after `--` to exercise the actual desk keypad, radio and CRT instead. The controller route moves from key to key with the D-pad, calls with the right shoulder and tunes by channel.

## Entire campaign and endings

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd -- --branches
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd -- --branches --pad --size=1280x800
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd -- --physical --branches
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd -- --physical --branches --pad --size=1280x800
```

The full shift test drives the production scene from the menu to 03:32. It resolves the three opening rescues and every additional campaign case, reads the notebook on an open line, restores that conversation, asks for an unlisted number, verifies the tower lamps through the live county camera and uses the desk, breaker and line room. Standby stops at the earlier of the last two deadlines. It verifies a zero-casualty ending with every response recorded.

`--branches` also checks that passing along a missed message changes a later emergency. It visits the records cabinet during handover, files all four personal effects, then compares three changed copies through the shift log after the inquest. The route saves while looking at an earlier copy and checks both versions after restoring.

The remaining branches retry the last call three times and reload the isolated Chapter 5 save three times. These routes exercise all seven campaign end cards, including the warnings for deliberately abandoned incidents. The expected casualties on each route are part of the assertions. These are accelerated input tests with known solutions, so playthrough duration and puzzle clarity still require human testing.

## Window signal, county tape and Kit’s claim

```sh
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/evidence.gd -- --physical
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/coat.gd -- --physical --branches
godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/coat.gd -- --physical --branches --pad --size=1280x800
```

`evidence.gd` adds two detours to the normal campaign. The dispatcher checks the live tower patch using TEST, looks through both windows in turn, saves and restores a north-facing view from the west side of the desk, switches the test off and checks the same panes again. The west booth’s number must appear in both the caption and the shift log. Calling the number extinguishes the lights. Cal’s response depends on the bus rescue.

At the C–2 deck the player tries to mark a timestamp without a witness, switches tracks without losing the stopped counter, restores the saved position, authenticates the response, replays the passage through the CRT and calls Lyle.

`coat.gd` adds a personal errand to that route. The dispatcher cuts two corners off a repair ticket, hears the second punch in the hall, retrieves a damp duplicate under the door and compares both tickets under the desk lamp. The mouse route drags the copies partway, saves, restores and finishes the drag. The controller uses the alignment button. Large print must preserve the chosen cuts and withhold the OUT time until the second stamp develops.

The mouse route leaves the damp ticket for night relief. The controller route keeps it. With `--branches`, each retry starts before the dry original changes hands. Across the two runs the player reaches all six pairs of recipients. Returning the ticket to Kit requires walking to his slicker in the hall. Both routes can still reach all seven campaign endings. Omit `--branches` for a single ending.

## Epilogue controls

The default demo and campaign walkthroughs wait up to 1,500 fixed frames per end card, since a film lasts as long as its recording. They check that the expected camera shots play, pending speech finishes and in-game retry returns control. Where the closing report keeps a caller on the line, they wait for the prompt and hang up with Use or B before choosing a button. Add `--skip-epilogues` after `--` to press Space or controller X during each opening shot instead. In rendered mode the full route captures a frame inside each shot as well as the end card.

## Returning to the switchboard

Run `godot --headless --path game --fixed-fps 60 -s ../tools/qa/player/receiver.gd` for both hands and hooks. The test enters from a new shift and times the first and last 0.2 mm of travel. Add `-- --pad --size=1280x800` or `-- --flat`. On a display, replace `--headless` with `--disable-render-loop --audio-driver Dummy --resolution 1920x1080` and append `-- --size=1920x1080 --native-pointer --capture=/absolute/path`. The ten frames preserve the clock being measured. Use `tools/desk/turning.gd` for angular velocity and socket orientation during a turn.

`open_line.gd` gives Cal the warning about Cider Bridge and takes its hands off. The panel has to fold by itself. It then looks at the window, gets up, walks to the end of the cord with its back to the desk and hangs up with Escape or B. A second time it presses Use just as the panel folds, which must not hang up, and once more, which must. Add `-- --pad --size=1280x800` for the controller, or `--capture=/absolute/path` on a display.

For the controller and audio soak, first import an Extended checkout and run `tools/qa/controller_soak.sh . 12` from the root. The third argument accepts an output directory. Each attempt launches a new headless process with an isolated profile, visits all seven reports in `night.gd` and checks for errors before continuing. Odd attempts use flat controls. Even attempts use the physical equipment. This accelerates the simulation and uses standby. Keep it separate from a real-time listening run and physical pad testing.

## Routes without a section of their own

All of them start like the examples above, and all but the last are stages of the suite.

| Script | What it does | Stages |
|---|---|---|
| `monitor.gd` | From the chair to the monitor in the aisle at 00:09. It looks, walks, operates, saves, returns and restores. `--flat` takes the larger controls | `video_cart`, `video_pad`, `video_flat` |
| `double.gd` | Extends `monitor.gd` with a look at the monitor after a rescue. The figure on the camera may use only what the player has used. `--ivory` dials on the beige telephone first, `--pencil` marks the map | `camera_memory`, `camera_memory_pad`, `camera_ordinary`, `camera_pencil` |
| `held.gd` | The red receiver at the ear while the player turns away, walks to the end of the cord and comes back. The line stays open | `red_cord`, `red_cord_pad` |
| `keypad.gd` | Extends `receiver.gd`. Dials 6211 on the telephone. The finger has to lie on the key and the key has to be down | `dial_keys`, `dial_stick` |
| `detent.gd` | Extends `receiver.gd`. The keys and the tuning wheel of the radio through the player's camera. `--guide` stops at the first view | `tuning_keys`, `tuning_pad` |
| `change_device.gd` | Extends `first.gd`. Keyboard to controller and back during a live call. The line, the notes and the printed keys have to follow | `switch_inputs` |
| `motion.gd` | Sitting down, getting up, turning, footsteps, dead zone and the end of the cord on a bare floor without the station | `movement` |
| `take.gd` | One continuous first minute on ordinary controls, for a recording. Start it with `--fixed-fps 24` and a temporary profile | none |

## One folder up

`tools/qa` holds the tests that set up a single moment of the game instead of walking there. Start one with `godot --headless --path game --fixed-fps 60 -s ../tools/qa/NAME.gd`, or start its stage. These are described nowhere else.

| Script | What it checks | Stage |
|---|---|---|
| `first_impression.gd` | Title and seated introduction at supported window shapes. Every line fits and has its own space. `--dir=` saves pictures on a display | `first_impression` |
| `front.gd` | Where the title is seen from, for a new operator, for one who has been on and for a call to come | `title_place` |
| `options.gd` | Settings are stored, keys can be reassigned, a lost controller is noticed | `preferences` |
| `held_keys.gd` | Key repeat, digits on shifted number rows and the closing pause | `held_keys` |
| `guidance.gd` | When the current task appears, and that it never gives away the next step during a line | `guidance` |
| `reference.gd` | Notes on a live line, clues that count once they were heard, captions and a clean retry | `reference` |
| `standby_bell.gd` | An alert stays on the desk until the receiver is lifted | `standby_bell` |
| `terminal.gd` | The screen of the terminal fills the view at every supported shape | `terminal` |
| `files.gd` | The desk archive with records that change | `documents` |
| `casebook.gd` | Case files shared by both editions, every spread with keyboard and controller | `personnel` |
| `claim_host.gd` | Both endings of the time card in the short shift, and every paper of the garment claim at its largest | `timecard` |
| `dub.gd` | The county tape keeps its place | `cassette` |
| `pair.gd` | The echo of a dialed number on an idle pair. It never grants, repeats or undoes a reply | `line_echo` |
| `entry_contact.gd` | The cue of three seconds and the pattern pressed on the contact plate, across saves | `contact` |
| `patrol.gd` | The passing patrol car, in step with its sound after a restore | `passing_cruiser` |
| `borrowed.gd` | All three pickups of the figure on CAM 03 at two frame rates. It never takes a real call | `camera_reach` |
| `visitor.gd` | A chair in the visitors' bay moves once, unseen, and makes its sound once | `visitor` |
| `pressed.gd` | The eye at the door glass, first on the pane and then through it. `--capture=DIR` takes pictures on a display | `at_the_glass` |
| `afterhours.gd` | Calls booked on the clock of the player's own computer, through the real title and save folder | `afterhours`, `afterhours_title` |
| `frame_budget.gd` | Loading, frame and memory counters for the views of [the rendering checks](../../../docs/qa/performance.md). Its head shows how to start it on a display | none |
| `notices.gd` | Writes the licence notices of the engine. `tools/package.py` calls it | none |
| `packed_shift.gd` | Reads a packed archive back. `package_audit.py` calls it | none |

`machine.sh`, run as root, prepares a bare Ubuntu machine: the engine and its export templates, checked against their published sums, a virtual display, Wine, fonts and the first import. `--no-wine` and `--no-import` leave parts out.

`samplers.py` counts the textures each finish of the 3D scene reads and fails if one has more than a card with sixteen units leaves it. `verify.sh` runs it before the stages.

`stages.py` reads the table of `verify.sh` and runs any part of it. Import first. Logs lie in `build/qa`.

```sh
python3 tools/qa/stages.py --list
python3 tools/qa/stages.py --jobs 4 red_cord red_cord_pad
python3 tools/qa/stages.py --jobs 4 --like player/first
python3 tools/qa/stages.py --all --shard 1/2
```

## How much time does standby cover?

Use an imported Extended project and start at the repository root.

```sh
godot --headless --path game --fixed-fps 60 --resolution 1280x800 -s ../tools/qa/player/standby_audit.gd -- --pad --physical --size=1280x800
```

This reuses the six-chapter input route. It counts requests for ordinary standby separately from the advances that can follow a radio report. Every jump must start with a covered desk and land at the next scheduled event. The route checks for unsafe overrides and accounts for reloads. The first four minutes use the accelerated office clock. All totals are converted to play seconds.

This operator knows the route and skips speech. The time left on the clock is a lower bound for this specific rehearsal. Use the [unskipped night](../watch_metrics.md) to measure pauses between performances. Neither method measures the attention of a new player.
