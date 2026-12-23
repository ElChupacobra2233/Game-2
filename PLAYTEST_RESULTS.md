# Validation record

## The picture at the end of the hall

This section covers the work after `56bc8e0`, 22 and 23 December 2026. No human has played this version or listened to it. A script gave every input, a processor drew every picture, and most runs were headless.

A stage is one test process. It passes if it ends with exit code 0 and its log has no error text. At `a80e83a` the table in `tools/qa/verify.sh` holds 183 stages for Standalone and 231 for Extended.

### The final commit

| Check of `a80e83a` | Standalone | Extended |
| --- | --- | --- |
| Stages passed, shared among eight machines | 183 of 183 | 231 of 231 |
| Linux and Windows archives, audit | Passed. 0 failures, 178 captions checked | Passed. 0 failures, 693 captions checked |
| Linux program, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |
| Windows program under Wine, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |
| Textures in video memory | 1,064 to 1,077 MiB at `a6768c9`, opening shift | 1,235 MiB with buffers in the line room, at `fed92da` |
| Textures of one finish, against a card with sixteen units | At most 13 of 13, blended 9 of 9, at `59e8819` | The same count covers both |
| Other limits of real cards, checked without one | No shader asked for after the title in a scripted night, `fed92da` | The same |

The same checks passed at `f269165`, where one machine ran every stage in the clean folder of each build. Three scripts of the game changed after it: the dialling finger, the shadow behind the sound clue and one hint in the settings. The nights below were not played again. Hashes and commands stand in [the archive check](docs/qa/package-audit.md).

### Nights played by script

Played at `fed92da`. The hands, the wall clock beside the figure in the window, the door of the line room and the close during the preparation of the shaders changed after it. The nights ran without a display, in a source tree and not in an exported build.

| What | Result |
| --- | --- |
| 600 short and 100 longer nights with random orders in the simulation, saved and restored on the way | Every night reached an ending. No rule was broken |
| The 8 endings of the short shift and the 7 of the longer one, forced in the running game | All reached, up to the report and the hang-up |
| 14 whole short nights and 8 longer ones from a random chapter on, with random hands, manual saves and retries | No fault |
| 261 saves of `56bc8e0` and 263 of `a6768c9` | All load. 39 were played on, and all reached their report |
| One night of each length with "Hold buttons down" off, and one with all 14 keys changed | No fault |
| The whole longer night once more at `f269165`, with keyboard and controller, with physical and with flat controls | All seven endings in each of the four runs. The script had walked into the line-room door, which has stood half closed once after work at the board since `f94d9b8d`. It now goes round the leaf |
| One night of each length at `f269165`, played on a display with a picture every 25 seconds and at every new view | 105 and 179 pictures, all looked at, most of them on contact sheets. 297 and 883 checks without a failure, no error in the log. The longer night is joined from two runs of one route, because the first ran out of memory at 03:26 |
| The hands switched off and on in the settings while dialling, talking, reaching, hanging up, at the radio and with the pencil on the map | 136 checks. Nothing stays behind and nothing appears twice |
| The minute of film, 1,440 frames at 1280 × 720 | Drawn by five machines from the running game at `f269165`, the dialling at `ee84e59`. A script found every frame whole and large steps only at cuts and at the quick reach for a telephone. The dial tones fall within .03 seconds of the keys |

The longer nights skipped the quiet stretches between calls. What a second night takes over from the first was not played.

### Builds on the way

The archives of `d69c36b` passed every check, 182 and 230 stages, both audits and four launches. Their hands were turned down, so they were replaced.

After `d69c36b` the hands were replaced by an artist's model, and nine small faults were repaired. The commits on the way passed every stage as well: 230 and 182 at `e9b22af`, 231 and 183 at `37936f5` with the hands switched off and at `1f2590f` with the hands on. The stage that came in is `photo_pad`: the stick and A mark both landmarks of the photograph.

### Complete runs on the way

| Commit | Standalone | Extended | What failed |
| --- | --- | --- | --- |
| `9f7915d` | Stopped after 95 stages, all passed | 174 of 174 | Nothing. Both package runs were stopped before the export |
| `cca2184` | 154 of 155 | 194 of 194 | `storm_test_storm` left Tess's bell ringing and still expected the patrol car on the second. The test now answers her and passes alone. The Standalone run was not repeated |
| `e606035` | 171 of 174 | 216 of 221 | Two stages read pictures and could not pass on the light copy under test, which has small stand-ins for the large textures. Three had wrong expectations or left a sound behind at exit and were corrected. All passed when repeated, the two on the real files |

After `2abb90b`, which followed `e606035`, only neighbouring stages were repeated: 26 of 26, 5 of 5 and 3 of 3.

### Selected stages after a part was finished

| Part | Tested at | Result |
| --- | --- | --- |
| Desk | before it was joined as `9643162` | 49 of 49, and 35 of 35 Python tests |
| Line room | `9de2477` | 12 of 12 |
| Hall floor | `8c8398b` | 17 of 17 |
| Hall walls, lantern, side door | `3542876` | 13 of 13 |
| Coats, people, CAM 03 | `471f67c` | 29 of 29, 16 of them repeated after the last change |
| Lot, water, vehicles | `d9bdbe6` | 11 of 11 |
| Papers and menus | `c8339c0`, then `19ba8cc` | 33 of 33, then 41 of 41 |
| Floor and walls together | `ce07e2a` | 18 of 18 and 7 of 7 |
| All of these joined | 23 December, 01:18 UTC | 49 of 52. `empty_desk`, `work_goes_on` and `camera_memory` failed, were corrected and passed. So did ten neighbours |
| Every material shown before the title | `a6768c9` | 4,722 checks, none failed |
| Everything joined again after the last repairs | `a6768c9` | 24 of 24 selected stages |

### Whole nights, driven by a script

The times are real seconds from 23:47 to a closing report. "Quiet" is the longest time without anything to do, see or hear. Sounds of the building count as something.

| Player | Night | Quiet | Commit |
| --- | ---: | ---: | --- |
| Sits still whenever the game allows it | 1,104 s | at most 45 s | `cca2184` |
| Never sits | 1,889 s | 76 s, before the change 122 s | `cca2184` |
| Frightened, keeps turning round | 1,423 s | 80 s | `cca2184` |
| Skips from call to call | 311 s | 46 s | `cca2184` |
| Does nothing | 2,281 s | not measured | `cca2184` |
| Saves everybody and stays on the line with Cal | 1,035 s | under 60 s | `2abb90b` |
| Loses the bus, crosses out no name | 1,831 s | under 60 s | `2abb90b` |
| Does everything late | 2,329 s | under 60 s | `2abb90b` |
| Extended from 00:27:30, hangs up on everybody | 31.6 min | under 60 s | before `2abb90b` |
| Extended from 00:27:30, stays on every line | 95.4 min | under 60 s | before `2abb90b` |

A script reads nothing and never hesitates, so these lengths do not say how long a person needs. If sounds of the building do not count, Extended has stretches of 90 to 320 seconds while a case is left open.

## Operation First Impression

This section belongs to `a123f867` and the commits before it. The lower part of the [director’s report](DIRECTORS_REPORT.md) identifies the source of each comparison. The older paired builds below predate this work.

| Exercise | Result | Scope |
| --- | --- | --- |
| Original v4 saves from `924b2113` | 22 checks in standalone and 483 in Extended | Two applicable files and all 27 files respectively on clean `ca453a03` imports |
| Opening clock at `ca453a03` | The First Entry, 39 checks passed, 79 clips started, 3.058 s between warning and knock | Unskipped headless play with a virtual PulseAudio output and a scripted operator |
| Emergency history at `6e2a478` | Both early-dispatch reminders reproduced, 30,154 checks passed after repair | Simulation across 340 paths |
| Competing use of the recorder at `e53c952` | Six failures reproduced, then 201 evidence checks passed | Campaign simulation including two unfinished comparisons |
| Exit and keyboard fixes in `a123f867` | 366 recovery checks, 173 transfers, 47 evidence host checks and 67 terminal checks passed | Separate headless runs during development. Injected input, simulated blocked writes and disposable profiles |
| Unskipped Extended run at `a123f867` | The Long Book, 400 checks passed, 364 of 364 clips completed, 3.0 s between warning and knock | Headless production clock with a private virtual audio output. The route elapsed time was 13,415.4 seconds |
| Known route at `a123f867` | 135 checks passed, 29 rescues, zero red pickups, one CRT replay and both unattended lines | Scripted headless route with no standby in 0.2 s steps |
| Controller soak at `ca453a03` | All seven endings on each of six runs | Simulated events at 1280 × 800 with alternating flat and physical controls |
| First package tests at `a123f867` | 135 of 139 standalone and 169 of 175 Extended stages passed | Both exports stopped. The following row covers isolated checks after correcting stale test assumptions |
| Targeted repeats through `74089e8e` | Reference 38 per edition, lamp 218 per edition, Kit 44 keyboard and 53 controller, acoustic stamp 466, pressure 4,798 and evidence 201 | Headless tests. The full reruns use separate fresh staging folders |

These results do not cover blind play, a physical pad, output through speakers or actual PC and handheld frame rates.

## Automated

The next paired package `d79f6084` passed 117 Demo suites and 141 Extended suites in clean source trees. Both editions exported Windows and Linux x64 with matching SHA-256. Both editions passed the packaged test described below on both platforms. The Windows checks use Wine. That package contains the new dial hand and the revised wax, miniature bus and cord. It precedes the medium zoom, revised skin, Lenora’s access inquiry and later monitor changes.

The skin pass at `6f408e3` passed seven suites covering the hand, cloth, keypad and writing. The player exercised a real map mark in a staged bus forecast at 1080p with 112 checks and 155 input events. At `9087fba` the new intermediate view passed 3,030 lens checks on five display shapes, 5,299 survey checks and 3,264 reach assertions. Extra 720p and 4:3 controller runs tested both clock rows against the expanded toolbar. The first graphical mouse run lost its position while a second application used the same virtual pointer. Repeating it in isolation at 720p passed 139 checks. A second 1080p pass on the shared game tree also passed all 139, with full controls visible at the middle step. This does not establish the exact cause.

The paired archives at `de9dda42` passed 111 Demo and 134 Extended verification suites and exported for Windows and Linux x64. SHA-256 checks passed on both pairs. On both unmodified editions, X11 events reached the desk and CRT, saved, walked away, loaded by mouse, dialed 6211, reached the motel and closed cleanly. Linux and the Windows executable under Wine both passed. The profiles were isolated and sound output went to the Dummy driver. The first prototype of this test at `38f6de25` needed manual input when it mistook the keyboard for the CRT and later read a short number as complete. Only subsequent fresh runs that recognized each digit separately are counted.

The new index hand and relief at `532227f` passed 341 switch tests with 2,930 sampled positions. A 1080p X11 route completed all 27 checks on the actual beige phone, including two consecutive presses on 1. The first three digits used the projected buttons and the fourth used the numeric keypad. The separate headless mouse and controller routes passed 22 checks each. These changes follow the `de9dda42` pair.

All [12 isolated controller runs](docs/qa/controller-54e8d586.txt) at `54e8d586` reached the seven distinct campaign reports and reloaded each. Six runs used the physical desk and six the large controls. Across 232,018 injected events, 17,508 assertions passed. This checks repeated startup, fast endings, audio teardown and input routing. The tests ran headless with the Dummy audio driver and no physical gamepad.

At `4af2739f` the Demo verification stopped export with 105 passing suites and one failure. Extended had 128 passing suites and the same failure. The monitor actor missed the repositioned phone by up to 5.87 mm. Moving the cart-view seat 11 mm right and 23 mm forward closed the reach in 4,320 samples. Both isolated builds at `de9dda42` have since passed this check.

At `de9dda42` the cuff test sampled 2,168 points across 162 poses. All 649 assertions passed. The real X11 player path passed 28 checks including 8.6 mm of hook movement on both phones. The forecast and full zoom route passed 112 checks at 1080p. These routes include actual input with a staged forecast. Five display sizes passed 3,030 zoom checks. Separate code and model checks verified that changing the grip preserved knuckle contact at the door.

On 20 December the clean demo archive `38f6de25` passed 99 checks and Extended `36ac2084` passed 119. Both exported Windows and Linux x64. The first demo Linux input probe paused twice on the correct CRT because it measured dark pixels. It finished with revised probes, then a fresh isolated application run and Wine each completed without intervention. These builds precede the updated receiver turn, camera and cast changes.

At `cbc38c9`, 52,224 frames of handset travel at 24, 60 and 120 Hz included two yaw directions and four pitch angles. No switch of rotation path or upside-down socket was detected. The previous interpolation had 241 spikes. The 1080p physical cart route passed 64 checks. The controller at 1280 × 800 then passed 156 checks including shared framing between the two displays.

The first post-survey archive at `84200fd7` exposed a timecard delay during the power-cut hush. The physical clock now counts unattended time separately from the pause and sound gates. A clean local host run passed 48 timecard and coat checks, 29 director checks, 643 player checks at 720p, 168 acoustic return checks and 508 window checks.

At `14781c71` a loaded machine exposed 149.3 ms of lag between a visitor pose and voice playback. The final live animation pass resamples the mix clock after the station updates. Three repeated real-time checks with this change reported zero observable pose delta at their sampled frames. The separate timing test also reproduced a 4,096-sample offset between capture starts. Starting all three probes at a common audio block recovered the chair squeak 1.672 s into the line. The speech, room and output thresholds remain unchanged.

The CAM 03 pickup test at `e3f0130` samples 4,320 poses at 24 and 120 Hz. The 1,884 lifted poses stayed within 0.5 mm of their intended grip. The shuttered and restored beige route passed 64 keyboard and 81 controller assertions. Both checks use scripted input. The central choice and the elapsed time between calls are staged.

The private checkpoint at `03434f29` passed 82 Demo and 102 Extended verification stages from separate Git archives, including the two desktop exports. The packaged players were then driven through their own menus and save files on Linux and Windows under Wine. Both editions reached the desk, notebook, save confirmation, restore and terminal, then quit cleanly on both platforms. SHA-256 digests were checked again after staging the private archives. Playback on native Windows remains untested.

After that checkpoint, a 1080p run of `tools/qa/player/double.gd` reached the physical trolley and large return, resumed a gesture from disk, observed the empty room and left again. All 61 checks passed. Keyboard and controller repeats also passed. These are scripted player inputs with the dispatch clock and rescue preconditions staged. The 508-check window host exercise independently checks approaching the window, looking away, interrupted lines, reduced flashes, restored states and neither monitor falsely registering as a look.

The package run for `79270cb` stopped at a visitor assertion that still expected a caption to name a hidden chair. The revised check requires a direction, sound quality, no identified cause and a quiet interval. All 17 visitor checks passed. The failed archive was excluded from distribution.

On 20 December 2026 a clean archive at `4a3c5b22` passed import, storage, simulation, smoke, dialogue reachability, host integration, map, storm, voice timing, desk, station and input checks run by `tools/qa/verify.sh`. The simulation enumerated 340 paths and reached eight endings. The original host suite exercised 40 checks. These numbers describe assertions and paths, not the number of people who played.

An earlier desktop export ran through a virtual display using actual Linux and Windows executables. The Windows run used Wine 10. X11 events reached the terminal and notebook, wrote a save, restored the shift on Windows, moved the player and quit through the menu. Both normal exits released resources. Forced termination via Godot's `--quit-after` bypassed the mixer's drain and emitted warnings. Native Windows and Steam Deck tests are still required.

The clean `7ebdd375` extended archive passed 43 verification stages. Both unmodified desktop packages booted in private X11 displays, started Extended shift, entered the terminal and notebook, saved, restored by clicking the confirmation, and exited normally. Windows used Wine 10. The test did not verify visible movement after the restore. The old test could release the key before a frame rendered.

## Clock and longer shift

The [unskipped demo at 38f6de25](docs/qa/demo-38f6de25.txt) completed in 31 min 7.09 s elapsed on this shared host. All 39 checks passed, with 78 clips started, a gap of 3.001 s between the end of the warning and the first knock, then readback. The headless route uses known solutions and direct host actions. A separate long run using a copy of a demo import was abandoned in chapter two because Extended voices were absent from its cache. Initialize both projects separately and run the audio bank check before a clock test.

On 20 December 2026 the [unskipped Extended route](docs/qa/extended-1c9c71ff.txt) from frozen source `1c9c71ff` completed in 3 h 38 min 29.76 s on a CPU shared with other tests. All 205 checks passed. This was `tools/qa/campaign_clock.gd` under Godot 4.7.2, headless at a cap of 20 fps. It used host interactions with the production clock and no standby. All six chapters, 29 forecasts, 14 messages, 59 scripted actions and 316 completed voice clips led to Long Book with zero casualties. The simulated knock gap measured 3.000 seconds. The longest voice gap on this route was 429.3 seconds. This is an older revision without the newer optional route. The test neither measures comfort with waiting nor verifies rendering or actual device audio.

An [unskipped opening run](docs/qa/unskipped-opening.txt) through the host, captured before the new closing shots, finished at 29 minutes 46.37 seconds. All 31 assertions passed. It started 78 clips. The gap from the end of the warning to the knock measured 3.009 seconds. The test ran at real speed and invoked interactions directly. Its timing excludes the time a person would need to learn the desk.

The `7ebdd375` full campaign test covered 628 paths, 10,312 assertions and seven distinct reports. The local fairness sweep ran 173,731 checks. A separate replay test observed 442 revisions in 24 runs. The fresh-input demo route heard all 55 foreground lines in 355 simulated seconds with standby and a known solution. The campaign clock rehearsal completed 316 cues, 29 red calls, 14 present-day messages and a three-second knock delay. It used accelerated test steps. Its longest gap between voices was 428 seconds, which highlights the need to test waits, discovery and standby with people.

Earlier separate keyboard and controller runs reached all seven extended reports via the game interface. These used standby and caption fallback on unfinished lines. The unmodified Windows executable has only had a short automated test under Wine.

## Visual review

Inspected Godot frames of the menu, station, view through both windows, wall survey, enlarged papers, telephone dialing, radio, recording changes, blackout, CCTV, hallway, door, and the double. Also reviewed the coat tickets against the lamp, the punch clock, recent papers in the log and the two lamp signals. Fixed material filtering and reading-order problems found in the images. A screenshot review does not validate pacing or frame rate on consumer hardware.

## Human playtests

None recorded. For a first blind run, give the player only the desktop archive. Observe time to identify the tape, interpret the conflicting clock, complete or lose the bus case, and explain the ambulance consequence. Record time spent waiting and whether the player discovers earlier recordings, the archive, and the door. Repeat with audio muted, with a controller, and with reduced flashing enabled. Collect headphone comfort and emotional response separately.

## Paired inspection

The private comparison of `34e4c801` and `de9dda42` uses the current `tools/look/match.gd` against both imported trees. Both were drawn in Godot at 1920 × 1080 under X11 using llvmpipe. Start, the desk after Enter and each revision's usual seated view retain the actual camera settings. The new seat is 10 mm farther back. The seven other views match their logged pose, time, angle and field of view. Power, rain and decision count also match in the three incident fixtures. Keep the two late pairs separate.

- The red handset stays in frame when control passes to the player. The CRT header is readable, and the player no longer starts by targeting the radio. The parked car and points of reflected light still take work to distinguish in motion.
- The closer survey shows lift at the paper edge, shadow beneath the fingers, the cord and the model bus. The grain on the roof and contrast of the wax line still warrant refinement.
- The empty chair and occupied return share a real viewing angle. The coat can merge with the headset from a distance. A closer view of the entry shows the dark tread, the slicker and the spread fingers behind the wet glazing. The pressure appears without forcing the player to turn.
