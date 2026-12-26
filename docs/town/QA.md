# Testing and packing the night in the town

This says which of the old test stages stay, what the new ones prove and how the
download is made. Times are in UTC.

## 1. The old stages

The Extended tree has 231 stages (`python3 tools/qa/stages.py --list`), the
Standalone tree 183. © marks the 48 that exist only in the Extended tree. The old
night stays in the tree, and its stages stay green, until the new night is
finished. A stage is retired only because its subject is gone, never because it
fails.

| | Stages | |
|---|---|---|
| KEEP | 33 | still true as it is |
| ADAPT | 57 | the subject stays, the test has to change |
| RETIRE | 141 | only about the old nights |

The title offers the new night as soon as `night.gd` is there, and 128 of the old
stages start the game and use its title or its saves. `verify.sh` and `stages.py`
therefore set `HWH_OLD_NIGHTS=1` for all of them, which brings the old title back.
`HWH_OLD_NIGHTS= tools/qa/stages.py ...` shows a stage the new one.

The last column says what I know today:

- `passed`: starts only parts of the game. Run on 23 December against this worktree
  (f2ceab4 plus what lay beside it), 48 of 48 passed.
- `parts`: starts only parts, can run now, not run.
- `alone`: real-time sound. Can run now, but only on a machine where nothing else
  runs. Not run.
- `game`: starts the whole game without a picture (about 1.2 GB). Can run now, not
  run. As soon as `game/town/night.gd` is there, the title offers the new night, and
  these need `HWH_OLD_NIGHTS=1` in the environment.

| Stage | What it proves | | Why, or what has to change | Now |
|---|---|---|---|---|
| **Saving, settings, window** | | | | |
| record | A save is written whole, backed up and replaced; a torn or foreign file is refused | KEEP | The new night saves through the same record.gd | passed |
| restart_matrix | A restart interrupted at any point on the disk leaves the old or the new night, never half of one | KEEP | Same record.gd | passed |
| shift_recovery | Save, Continue, Retry and loading a broken file, by the real title | ADAPT | Same mechanics; the slots are now town_auto, town_checkpoint, town_manual, and there is one night | game; passed with `HWH_OLD_NIGHTS=1` |
| profile | The case file on disk and the notice when it cannot be written | ADAPT | The notice stays; the case file of the old nights goes | passed |
| resolution | The automatic 3D resolution follows slow and fast computers | KEEP | Same resolution.gd | passed |
| rehearsal | Every material of the station is drawn once before the title, and a key ends it | KEEP | The places draw theirs in the black of the way there (`game/town/warm.gd`); stage "warm" asks for those | game; passed |
| preferences | Options are kept, keys reassigned, a lost controller, contextual keys | ADAPT | Starts the old night; the new key list has T, R, F and Tab | game |
| held_keys | Holding a key does not type or press twice, foreign number rows dial, losing focus pauses | ADAPT | Starts the old night; the closing shots at its end are gone | game |
| pause_return | Pause and options before and during a night, read-only profile | ADAPT | Starts the old night | game |
| switch_inputs | Changing between pad and keyboard in the middle of a call keeps the call and the notes | ADAPT | Starts the old night | game |
| leave_pause, leave_title, leave_close, leave_stuck | Quitting lets the sound run out cleanly, even when the driver hangs | ADAPT | Quitting stays; the last page of the log and the last bell go | game |
| last_decision | A night that has ended has nothing to continue | ADAPT | Only this sentence stays; "the last decision" and the end card go | game |
| personnel | Case files of both editions on one profile | RETIRE | There are no case files and only one edition | game |
| **Title and first minutes** | | | | |
| first_impression | The title's lines, buttons and the seated introduction fit every window | ADAPT | New title text and buttons; the introduction is gone | passed |
| title_place | Where the title is seen from | ADAPT | The new title has its own picture and two buttons | game |
| guidance | The line that says what to do shows, waits for speech and goes | ADAPT | Now the goal line at the top left with T and R below it | game |
| first_entry, seated_first, seated_pad, ridge_advice | The first quarter of an hour of the old night by keyboard and pad | RETIRE | The old opening is gone; stage g plays the new one | game |
| player_keyboard, player_pad | The old night from the title to its end with real input | RETIRE | Replaced by stage g | game |
| integrated | The old night in the real scene: rays, buttons, queue, restore, retry | RETIRE | Replaced by stages b and g | game |
| title_skip©, title_ready©, title_immediate©, title_refused©, title_dispose©, title_quit©, title_demo© | The longer night is loaded behind the title without holding it up | RETIRE | There is no second night to load | game |
| **Walking, sitting, light** | | | | |
| movement | Walking, turning, sitting down, zoom, measured by real physics | KEEP | Same dispatcher.gd | passed |
| chair_body | The eye never goes through the chair on the way down or up | ADAPT | Starts the old night in the chair; the new one starts in the hall | game |
| seat | The desk as it is seen from the chair, everything on it can be aimed at | ADAPT | Starts the old night; SPEAKER key and sheet are new targets | game |
| torch | The flashlight follows the eyes, lights what it hits and leaves nothing lit when off | ADAPT | Starts the old night; the flashlight must first be taken from its hook | game |
| office_walk, office_walk_pad | A walk through the whole station with normal controls | ADAPT | Starts the old night | game |
| station_chair | Both chairs turn and roll the same at every frame rate | KEEP | Same furniture | passed |
| station_breakroom | The visitors' chair, head room and the marks on the carpet | KEEP | Same room | passed |
| station_watch | The clock is visible from the chair and both passages are wide enough | KEEP | Same room | passed |
| station_validate | Everything in the room can be reached and nothing blocks the way | ADAPT | The list of things is the old one; hook, sheet and radio are new | passed |
| station_equipment_check | Instruments show the same after loading | ADAPT | Only clock and lamps stay in use | passed |
| station_tracks | Wet prints appear only unseen and stay | ADAPT | They now lie there from the first second | passed |
| wired_door | The south door with bolt, glass and the hand behind it | ADAPT | Same door and glass; it can now be opened | passed |
| fixtures_test | The desk lamp's axes, switch and light | KEEP | Same lamp | passed |
| duty_test | Papers on the desk can be read from floor, seat and standing | KEEP | Same papers | passed |
| visitor | The visitors' chair has moved once, unseen | RETIRE | An event of the old director | game |
| field_trip | The children's drawing under the clock changes | RETIRE | The drawing is Owen's now and belongs to the hub's own test | game |
| **Telephones, hands** | | | | |
| cable_contact | The telephone shakes with the strokes of its bell and the cable follows | KEEP | Same telephones | passed |
| winding | The cord is wound evenly, also over the edge of the desk | KEEP | Same cords | passed |
| dial_reach | Hand and sleeve go through nothing while dialling | KEEP | Same hand | passed |
| fold_contact | The cord lies on the folded map and not in it | KEEP | Same map | passed |
| fold_support | The relief of the paper under the cord is up to date | KEEP | Same map | passed |
| pen_contact | The writing hand rests on the paper, beside receivers and edges | KEEP | Same hand | passed |
| handset_turn | A receiver turns the short way when it is lifted and laid down | KEEP | Same receivers | passed |
| desk_receiver_fit | The hand holds both receivers, at low frame rates too | KEEP | Same receivers | passed |
| desk_hand_test | Both hands move without a jump | KEEP | Same hands | passed |
| desk_cuff_test | The sleeve keeps its width while the arm turns | KEEP | Same sleeve | passed |
| desk_press_test | The finger meets the key it presses, also when keys are fast | KEEP | Same keypad | passed |
| desk_dial_test | Dialling by key, mouse and pad with four digits | KEEP | Same keypad | passed |
| desk_test | Everything on the desk follows the state it is given | ADAPT | Cards, claim ticket and gates go; SPEAKER key and sheet come | passed |
| desk_cup_test | The coffee cools, the ring stays, the hand goes round the cup | ADAPT | It steams at the beginning and is full again later | passed |
| dial_keys, dial_stick | A number is dialled through the real camera, by mouse, keys and pad | ADAPT | Starts the old night | game |
| equipment | Keypad close-up: every key can be hit, a wrong length is refused, saved in the middle | ADAPT | Starts the old night; the part with the desk radio goes | game |
| reach_switch, reach_switch_pad, reach_switch_flat | Lifting and laying down both receivers through the real camera | ADAPT | Starts the old night | game |
| red_cord, red_cord_pad | Walking off with the red receiver ends at the length of its cord | ADAPT | Starts the old night | game |
| line_echo | A copied key rhythm on the line | RETIRE | An event of the old night | game |
| handset_echo | The keys that move by themselves | RETIRE | An event of the old night | parts |
| desk_knock_test | The finger that taps the service plate | RETIRE | Nobody taps the plate any more | parts |
| station_strike | The reach to the plate at the door | RETIRE | Fitch's service call belongs to the old night | parts |
| plate_pad | Tapping the plate during the night, by pad | RETIRE | Fitch's service call belongs to the old night | game |
| contact | The three seconds in which the tap counts | RETIRE | Fitch's service call belongs to the old night | game |
| **Papers, map, notes** | | | | |
| map_verify | The map's data: bridges, roads, telephone numbers | KEEP | Numbers and bridges are the same; the places are added | passed |
| map_inspect | A pin goes where the pointer is, on the wall map and on the sheet | KEEP | Ten pins now, already changed by the map builder | passed |
| map_desk_test, map_field_test, map_lens_test, map_reach_test | The map on the desk: position, lens, reach of the arm | KEEP | Same map | passed |
| map_aim | The aim mark on printed evidence is never covered | ADAPT | The terminal's papers go, the map stays | passed |
| working_survey | Wall map and folded map show the same pins after loading | ADAPT | Starts the old night | game |
| desk_sheet, map_caption, live_fold, live_stick, live_text, desk_pins | Marking the map from the desk with keys, mouse and pad, also during a call | ADAPT | Starts the old night | game |
| paper_clearance | Captions and keys never cover the paper that is read | KEEP | Same papers | passed |
| note_layout | Writing on the pad by keys and by letters on the screen | KEEP | Same pad | passed |
| note_keys, note_stick | Writing notes in the running game by keys and pad | ADAPT | Starts the old night | game |
| desk_slow | Pad and mouse mixed at 24 frames a second | ADAPT | Starts the old night; the desk radio part goes | game |
| free_line | The clock is readable from the chair and nothing covers it | ADAPT | New lines on the screen | passed |
| reference | Reading papers during a call, captions, the log stays fast | ADAPT | Starts the old night; its clues are the old ones | game |
| photo_pad | The photograph on the desk is marked | ADAPT | Starts the old night; the photograph shows the old exchange now | game |
| desk_handheld© | desk_slow at 40 frames a second in the longer night | RETIRE | desk_slow covers it once it begins the new night | game |
| documents© | The records drawer of the longer night | RETIRE | No records are read | game |
| note_links©, note_transfer© | Notes that point to papers of the longer night | RETIRE | Those papers are gone | game |
| map_road_test | The road card laid over the map | RETIRE | There is no road card in the new night | passed |
| road_sheet, road_overlay | The road card by keys and pad | RETIRE | There is no road card in the new night | game |
| bus_drag, bus_pad | The model bus is moved on the map | RETIRE | The model bus is not moved in the new night | game |
| **Things in the room that are of no use tonight** | | | | |
| tuning_contact, desk_vhf_test | Tuning the desk radio by hand | RETIRE | Nothing is tuned; the radio is the one in her hand | passed |
| tuning_keys, tuning_pad | Tuning the desk radio through the real camera | RETIRE | Nothing is tuned | game |
| kit_keys | The tape deck's keys, batteries and hooks | RETIRE | Nobody plays a tape | passed |
| kit_table, kit_stick | The handover tape by keys and pad | RETIRE | Nobody plays a tape; he speaks for himself | game |
| desk_drawer_test | The steel drawer moves with its contents | RETIRE | The drawer stays shut | passed |
| terminal | The terminal's distance and shapes | RETIRE | The terminal shows nothing tonight | game |
| desk_telemetry_test, storm_test_relay | Levels and gates of the dam | RETIRE | No gates are worked | parts |
| station_archive_access | The records cabinet | RETIRE | No records are read | game |
| station_test_patch | The switchboard and the way into the line room | RETIRE | No lines are switched | passed |
| station_stencil_save | The board label in the hall changes | RETIRE | The board stays as it is | game |
| at_the_glass | An eye at the peephole of the south door | RETIRE | The peephole is not used; the glass itself is tested by wired_door | game |
| glass_voice | The whisper at the peephole | RETIRE | The peephole is not used | game |
| **Sound** | | | | |
| playback, mixer_lag | The last word of a line is really heard before the next begins, also on a slow driver | KEEP | Same dialogue.gd | alone |
| dispatch_audio | Bell, pickup, voice and hang-up come out of the right telephone | ADAPT | Voices come from the loudspeaker and the radio as well | alone |
| audio_overlap | Sounds end cleanly when a night is restored under them | KEEP | Same mixer | alone |
| audio_test_audio | Every line has a take, takes and captions agree, levels are right | ADAPT | Has to read game/town/lines.json; stage a does the first half already | alone |
| audio_test_mix, warning_gap | Speech stays on top of rain, bells and fans | ADAPT | Switchboard, old warning and closing song go | alone |
| audio_test_encounter | Noises of the empty room, their captions, and what keeps quiet for whom | ADAPT | The room's noises stay; the visitor goes | alone |
| audio_test_score | The music comes in after speech and goes under it | ADAPT | Chapters go | alone |
| visitor_audio | The visitor's voice moves from the door to the chair | RETIRE | That visitor is gone | game |
| passing_cruiser | The patrol car that passes at a fixed time | RETIRE | Belongs to an old incident | parts |
| **Storm and yard** | | | | |
| storm_test_storm | Rain, lightning, water and power follow the state; the same after loading | ADAPT | Rain and lightning stay; people and cars of the old incidents go | passed |
| storm_sedan_test | The county car: measures, lights, glass | KEEP | The model stands in the yard | passed |
| storm_focus | The yard behind a window is drawn by its own camera and handed back | ADAPT | Starts the old night | game |
| shadow_sweep | Moving shadows are limited without a visible difference | ADAPT | Starts the old night | game |
| ridge_traffic | Cars of the old incidents pass on the ridge | RETIRE | Those incidents are gone | parts |
| **Cameras of the station** | | | | |
| video_cart, video_pad, video_flat | The camera screen on its cart | RETIRE | The cameras show nothing tonight | game |
| camera_memory, camera_memory_pad, camera_ordinary, camera_pencil, camera_reach | What camera 3 has seen | RETIRE | The cameras show nothing tonight | game |
| video_loss | Snow on the camera screen | RETIRE | The cameras show nothing tonight | game |
| other_dispatcher | The other dispatcher on camera 3 | RETIRE | The cameras show nothing tonight | game |
| **The old night itself** | | | | |
| shift, smoke | Rules, deadlines and routes of the old night | RETIRE | Incidents and deadlines are gone; stage b proves the new night | parts |
| director, habits | When the old night may frighten, and what it learns | RETIRE | The new night is a list of steps | parts |
| shift_rings, standby_bell | Calls that ring back in the old night | RETIRE | No case rings back | parts |
| ring_back | The same in the running game | RETIRE | No case rings back | game |
| names | The list of names on the clipboard | RETIRE | The sheet under the lamp has its own six names; stage b counts them | parts |
| names_host, names_ring | The same in the running game | RETIRE | The sheet under the lamp has its own six names | game |
| held_door | The bolt held for nine minutes | RETIRE | The new ending is another scene at the same door | parts |
| wired_host, wired_walk, wired_pad | The knock at the end of the old night, by keys and pad | RETIRE | The new ending is another scene at the same door; stages b and g play it | game |
| authoring, full_authoring© | Every written scene can be reached | RETIRE | Stages a and b do this for the new script | authoring passed, full_authoring not run |
| bus_evidence | The clues of Bus 7 in the old night | RETIRE | Bus 7 is a fixed scene of the introduction now | parts |
| warning_windows, window_memory | The warning on the window | RETIRE | That warning is gone | parts |
| window_host | The same in the running game | RETIRE | That warning is gone | game |
| last_nine, sitting_still, slowed_down, empty_desk, work_goes_on | What happens when nobody does anything in the old night | RETIRE | No clock runs any more; stage d proves that waiting costs nothing | game |
| idle_short, idle_early©, idle_late© | An idle dispatcher in the old nights | RETIRE | No clock runs any more; stage d | game |
| open_line, open_line_away, open_line_stop, open_line_stamp, open_line_low, open_line_room, open_line_files, open_line_rates, open_line_fast, open_line_keys, open_line_pad | A caller who stays on the line after a rescue | RETIRE | Only in the old incidents | game |
| afterhours, afterhours_title, off_desk | Calls booked for the next day, and the last page | RETIRE | Nothing is booked, there is no last page | game |
| sign_off, outros | The endings and the closing report of the old nights | RETIRE | Three new endings without a report; stages b and g play them | game |
| timecard | The time card and the claimed coat | RETIRE | Nobody stamps, nothing is claimed | game |
| time_clock | The time card in the wall clock | RETIRE | Nobody stamps | parts |
| **The longer night** | | | | |
| full_shift©, first_calls©, full_cases©, quiet_rescues©, all_names©, known_route©, two_callers© | Rules, calls and endings of the longer night | RETIRE | The longer night is gone | parts |
| testimony© | Two witnesses of the longer night in the running game | RETIRE | The longer night is gone | game |
| open_lines©, open_lines_high©, open_lines_late©, open_lines_last©, open_lines_left©, open_lines_files©, other_line© | Callers who stay on the line in the longer night | RETIRE | The longer night is gone | game |
| acoustic_stamp©, handover_paths©, pressure©, full_fairness©, last_departures© | Deadlines and changes of duty of the longer night | RETIRE | The longer night is gone | parts |
| acoustic_return© | A returning sound of the longer night in the running game | RETIRE | The longer night is gone | game |
| claims© | The yellow coat's claim ticket | RETIRE | No ticket; the coat only hangs there | parts |
| receipts© | The same in the running game | RETIRE | No ticket | game |
| lamp_test©, tower_carrier© | The switchboard and the tower lamp | RETIRE | No lines are switched | parts |
| full_replay© | The longer night played twice gives the same signals | RETIRE | Stage b saves and loads at every step of the new one | parts |
| deck© | The county cassette's player | RETIRE | That tape is gone | alone |
| cassette© | The county cassette in the running game | RETIRE | That tape is gone | game |
| clock©, night©, night_choices©, night_window©, night_keyboard©, night_pad© | The longer night in real time and with real input | RETIRE | Stage g plays the new one | game |

Before the stages, `verify.sh` runs four Python checks: `tools/audio/inventory.py`
and `test_inventory.py` (which recordings belong to which edition),
`test_production.py` (how takes are made) and `tools/qa/samplers.py` (every shader
stays below 16 textures). The first two have to learn that there is one edition and
that the town has its own lines. The other two stay.

## 2. The new stages

    python3 tools/town/qa/run.py [NAME ...]

runs all of them that need no picture, one after the other, each with a profile of its
own. It takes ten minutes on a busy computer. The engine's own test (`tools/town/test_story.gd`)
and the map's (`tools/map/town_pins.gd`) are stages there too.

Each ends with one line, `NAME  ok` or `NAME  NOT OK`, and the exit code follows it. `run.py`
wants to see that line: a program that is gone before its test has come to the end leaves
with 0 as well.
"First look" and "places" need a display. Those in GDScript run from the worktree with

    godot --headless --path game -s ../tools/town/qa/<file>.gd -- <arguments>

| Stage | Command | What it proves | On 23 December |
| --- | --- | --- | --- |
| a story | `python3 tools/town/qa/story.py [--list] [--release]` | Every scene that a script says is written, `lines.json` is as new as `night.txt`, every recording still speaks the words of its line. A voice in square brackets, like the child's "Here.", counts as a line. It counts lines without a recording and scenes that nobody says; with `--release` these are faults too | ok at 993f8af: 371 spoken lines, of which six new ones are not recorded yet. 69 scenes wait for the places that say them |
| notes | `python3 tools/town/qa/notes.py [COMMIT]` | Every committed recording, picture and model has its committed `.import`, every script and shader its `.uid`. In the working folder nobody notices that one is missing | ok at d60fb1d. It had happened twice, in 3095b63 with two takes and in 983abd9 with three |
| voices | `tools/town/host/run.sh voices.gd 100` | After a load, voices in a place come from her ear or from where somebody stands there. A guest next door had kept his place on his cot, and a save made outside that was loaded after a word with him was all but silent: 700 m away | ok: 5 lines at the motel and in the truck. It fails four times on 28b206e |
| pictures | `python3 tools/town/qa/pictures.py [FOLDER]` | No picture of the game is one colour from edge to edge. The light on the ground before the school had been stored black, and nothing else noticed: a black sheet loads like any other | ok: 474 pictures. It fails on the sheet of 6a93ccc |
| b night | `night.gd [players=100] [first=0] [careful=6] [tell=NUMBER]` | Nobody gets stuck. Clumsy players hang up in the middle of a word, dial and pin anything, try the door too early, wait, save, load and retry, two nights each. Careful ones save and load once at every moment, and find everything as it was. Every night ends with six names and six guests | ok: 600 players and 12 careful ones, 1,212 nights, all three endings, nobody stuck. In the second half of them 9,084 loads |
| c direction | `moments.gd direction [walks=8] [list=1]` | At every moment at which nobody speaks there is a goal or an answer on the screen, and what it asks for is possible. Key T brings a word, the pipe or the crackle of the radio. Silence is allowed only after the knocks, in "shut" and "open", on the way out to the call box, and in the pause before the pipe knocks | ok: 139 moments, all 52 steps that wait |
| d time | `moments.gd time [walks=8] [list=1]` | Ten minutes without a touch at each of these moments: the clock stands, nothing is lost, nothing goes on by itself unless the step is made for it, and the night can still be played to its end. No step waits longer than 20 seconds | ok: 139 moments |
| warm | `warm.gd [release] [place ...]` | On the way to a place `game/town/warm.gd` draws all that is in it, shown or not, and the renderer hears the truth again at the end, also when a save is loaded in the middle. Every solid shader of the town is worn in one of the nine places. Nothing that throws a shadow stands mirrored, for that would be black in the flashlight | ok for all nine places |
| first look | `tools/town/qa/first_look.sh PLACE [cold]`, needs a display and Mesa, one to three minutes, 1 GB | After `warm.gd` the graphics driver has nothing left to build: not when she turns round, not when the flashlight comes on, not when a mission brings out what was hidden. No tree of a MultiMesh stands mirrored, which `warm.gd` cannot see without a display. It counts the programs that the driver writes down, so other programs on the machine do not disturb it | ok for all nine places, the school with 149 programs on the way there and none afterwards. Without `warm.gd` the flashlight alone needs 8 new ones on `sample_road` |
| travel | `travel.gd [slow=3000]` | Every way of every place ends in a place that knows it, she stands on something there, some way leads out again, and all nine can be reached. The time each takes to come up | ok: 18 ways, but all nine are gray rooms still, so the times (.1 to .5 s) say nothing yet |
| places | `python3 tools/town/qa/places.py [PLACE ...] [--release] [--look]`, needs a display, one to five minutes and 1.5 GB for each | A finished place: its own `walk.txt` runs through, with a save, a load and a way out, and what the night has to know before that stands in one of its notes as `--flags=a,b`; no hole in the floor, every way out can be walked into; 45 MB of files, 160,000 triangles, 500 draws and 60 MB on the graphics card are kept; import notes and script names are there, and nothing big is in a `preload` | all nine are gray rooms still. Tried on `sample_road`, where it found the open ends of that road: 36,142 triangles, 66 draws, 22 MB on the card |
| g whole night | `python3 tools/town/qa/whole.py [shut] [open] [out] [lost] [--saves] [--lose PLACE,...] [--die PLACE,...] [--pack ZIP] [--fast]`, four to six minutes and 1.5 GB for each ending; with `--saves` over twenty by the clock on the wall and seven with `--fast` | The real game from the title to each of the three endings, with `tools/town/host/bot.gd` as the player, who has only keys, feet and eyes. All nine places are visited, neither the game nor the player reports a fault, no file is missing. `--pack` plays inside a finished download | ok: all three endings inside the draft of d60fb1d, and "shut" in the tree. No picture is drawn, what is said is skipped, and the places are gray rooms with a box for each task |
| held | `godot --headless --path game --audio-driver Dummy -s ../tools/town/test_held.gd`, quarter of a minute; with a display also five shapes of picture | What she carries (`HELD.md`): when each arm is seen and when not, how fast it comes and goes, that a save keeps it, that a blow is heard once and stops before a person, that no sleeve shows its open end, and that her hands are no brighter than what stands round them | ok, 0 failures. It switches the hands on for itself |
| rehearse | `godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/qa/rehearse.gd -- --rehearse`, quarter of a minute | What only a real graphics card does and no other stage would see: the preparation before the title and before a place, once as the game is shipped and once with the hands. A thing that is freed while the renderer is still told about it takes the whole program with it | ok. On 7010301 it ends with signal 11 as soon as the hands are switched on |
| blows | `godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/cells/blows.gd`, quarter of a minute | The iron bar in the sheriff's office: what a click strikes and what it uses, what each thing sounds like, and who answers down among the cells, how often, from where, and when not | ok |
| wheel | `godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/ride/faults.gd`, one minute | The truck with real keys: the goal at a crossing, at a stop, beside a turnout and in the drowned truck, before and after a load; the door answers only when she stands; Reduce flashes keeps the lamps in the water calm | ok. On f203b62 the goal beside a turnout is lost with a load |
| pins | `godot --headless --path game -s ../tools/map/town_pins.gd` (by the map's builder) | Pins on the ten places by mouse, keyboard and controller, and the old nights keep their four | ok |

`tell=17` prints everything that happens to player 17, `list=1` every moment with its
goal and what T says.

What they found in the first version of `night.gd` (f784b08), all repaired by its
builder in c3ec329 and 4c793d2: whoever reached the yard before the clocks had
finished waited there for ever; in the old exchange there was no goal after the last
rescue; the goal for the first pin stood in the yard, where no map is; key T brought
nothing at 22 moments, at two of them although it stood under the goal.

Stage b plays with `tools/town/qa/desk.gd`, a stand-in for `main.gd`, `host.gd` and the
nine places that knows only words: speech lasts a second, a place is the list of its
tasks from `game/town/blank/plain.gd`. So it proves the story, not the game around it.
What the real host does with a receiver, a load or a door only stage g can show.

What `warm.gd` costs was measured on `sample_road` in seconds of the processor, which
draws here itself: with empty caches the first black takes 21.1 instead of 18.4, nearly
all of it for building 93 programs, and the first flashlight then .9 instead of 3.6.
Every later trip takes about 2 more in the black and 1.5 less at the flashlight. The
game itself leaves `warm.gd` out on a machine that draws with its processor. On a real
graphics card nobody has measured it yet.

### The stand-in for the renderer

The tests run without a picture. What the engine then puts in the place of the renderer keeps lists that are not
made for two threads. When a place is loaded behind the running game, a material, a mesh or a texture gets lost there
now and then. A material is one line, `ERROR: Parameter "material" is null.` from `servers/rendering/dummy/`, a texture
is one too, `ERROR: Parameter "t" is null.`; a mesh is a chain of about six that begins with `Initializing already
initialized RID` from `rid_owner.h`. A few of each may be left over at the end, also without any other word: with
`-- meshes 60 6` that was so in six of sixty runs, with `-- textures 60 40` in three of forty, though the tool frees all
it makes. Seen: one material in eleven whole nights, two meshes in one of the truck's tests, one texture of the yard in
a whole night, loaded while she was still at the desk. `tools/town/qa/stand_in.gd` lets two threads make materials,
meshes or textures for twelve seconds: the stand-in lost over ten thousand of ten million materials, over three thousand
of two million meshes and about eight thousand of four million textures, the real renderer none of any. `run.py` leaves
up to three such losses out of its verdict (`heard()`); a fourth, or any other error of the stand-in, still fails.

One more message of it has been seen once, in the longest of the random nights (two hours at the wheel and through
all places, 479 loads): `Condition "!F" is true. Continuing.` from `servers/rendering/storage/utilities.h`, twice in
the frame in which a place was taken down. It says that a list of who uses what had already been cleared. The night
went on without a trace of it. Where it comes from has not been found; with a real renderer it has never been seen.

A test that has run the whole game and frees it ends with `silent.gd`: the sounds that were playing go only when the
audio thread has had its turn, and on a busy machine the program was sometimes gone before that ("34 resources still in
use"). Not after `g._shut()`: there the game waits for its sounds itself and then ends the program, test or no test.

## 3. The download

There is one edition. Its archives are called `HighWaterHotline-<commit>-Linux-x64.zip`
and `-Windows-x64.zip`, a trial `HighWaterHotline-draft-<commit>-...`. "Demo" and
"Extended" are gone from the names, the note for players (`docs/town/PLAY.txt`) and
the title. The old two can still be built as long as the old nights are in the tree.

    python3 tools/package.py --edition town --ref COMMIT             tested and packed
    python3 tools/package.py --edition town --ref COMMIT --draft     a private trial
    python3 tools/qa/package_audit.py --edition town --ref COMMIT    [--draft]
    tools/town/qa/start_pack.sh build/packages/HighWaterHotline-COMMIT-Linux-x64.zip

### What stays out

`tools/town/qa/pack_list.py` makes the list, `--out` prints every file with its reason,
`--why FILE` says who asks for a file. The files stay in the repository. The packer
deletes them only in the copy that it has made of the commit.

With `--first` the same for the version that ends at the south door: the surfaces, the
road, room six, the people and the relief of the town stay out too, 173.6 MB. Its
Windows archive is then below the 500 MiB that the chat takes.

| | Files | As packed | Why |
|---|---|---|---|
| Pages of the old papers in `art/` | 17 | 113.2 MB | `ui/documents.gd` loads a page when somebody opens it, and in the new night nobody can: archive, booth, carbon, crossings, gates, inquest, pairs, relief, roster, routes, both of Sol and Wren, the second page of the report, the stub of the coat ticket |
| `sound/campaign/vo` | 515 | 22.2 MB | Speech of the longer night |
| `sound/vo`, all but 45 | 129 | 5.1 MB | Speech of the old night. What stays is borrowed by the new one or belongs to a scene whose name stands in one of its scripts |
| `campaign/` | 18 | 4.3 MB | The rules of the longer night. The Standalone edition has always done without |
| Named in `export_presets.cfg` | 16 | 16.3 MB | As before |
| Tests, trials of builders | 53 | 6.2 MB | As before, and `town/sample`, `town/sample_road`, `town/clothtest` |

645 MB were left on 23 December, with nine gray rooms and all recordings.
The tool refuses to leave out a file that a script which stays still names in full,
unless somebody has looked there and said why in `NAMED`. The first trial showed why: the
wall clock in the hall loads the coat's ticket, which was on the list.

The download itself was then built and tried, without a picture. All 380 scripts, scenes
and shaders in it load, and the real game was played inside it from the title to each of
the three endings, through all nine places, without missing a file.

| Built on 23 December | Linux | Windows | The pack inside |
|---|---|---|---|
| Draft of d60fb1d, one edition | 562.9 MB | 572.6 MB | 642.9 MB |
| Extended, a80e83a | 532.2 MB | 541.9 MB | 598.2 MB |

It will grow. Each of the nine places may bring 45 MB of files, and only the motel has
brought a part of its own yet (26 MB).

### What could still go

These are compiled in (`preload`) by scripts that `main.gd` still brings along for the
old nights. Leaving one out now would keep the game from starting. When the old nights
go out of `main.gd`, start `pack_list.py` again and look at what it then finds that
nobody asks for. It should be `epilogue` (7.7 MB), `watch`
(4.5), the camera receiver and the report in `ui`, the ledger in `desk/dub` (2.1), the
time cards and the ticket in `art` (13.1, they hang in the hall and may have to stay).
`sound/campaign/score` (4.4) and `sound/line` (4.2) are loaded by name. Whether the new
night plays any of them has not been checked, so they stay in.

### What the audit asks

`package_audit.py --edition town` checks both archives against the commit:

1. two archives and their checksums, nothing else beside them;
2. in each the program, the pack, `PLAY.txt` with the commit, and the notices: engine,
   the three fonts, Caveat, the hand. No outside material has come in with the town;
3. the program is what it says (ELF or PE, 64 bit), and the pack is of Godot 4.7.2;
4. inside each pack `tools/town/qa/pack_probe.gd`: all scripts, scenes and shaders load,
   what has to stay out is out, `lines.json` is that of the commit, every line has its
   recording, the nine places are there and none is a gray room, the title offers the
   new night. With `--draft` missing recordings and gray rooms are only counted.

`start_pack.sh` then unpacks an archive as a player would and starts the program itself
with an empty profile, the Windows one under Wine. It has to come to the title, begin the
night, answer the first call and leave without an error. Both drafts of d60fb1d did,
without a picture.

### A small update

The whole game is two files for the chat. What is repaired afterwards goes out as an update:
only the files that differ from the delivered version, laid over the old ones at the start.

    python3 tools/town/qa/update.py --list OLD-Windows-x64.zip OLD-Linux-x64.zip tools/town/qa/delivered_OLD.json.gz
    python3 tools/town/qa/update.py tools/town/qa/delivered_OLD.json.gz NEW-Windows-x64.zip HighWaterHotline-Update-NEW.zip NEW "what is new"
    tools/town/qa/start_pack.sh OLD-Linux-x64.zip HighWaterHotline-Update-NEW.zip

| Delivered | List | Packs |
|---|---|---|
| 0593503, 23 December, 8:18 PM | `delivered_0593503.json.gz` | 936,363,868 bytes, Windows and Linux |

The delivered program needs nothing for it. It reads `override.cfg` beside itself, that names
`update.gd` as the first script, and that one lays `update.pck` over the pack. It looks at the
length of the pack first: over another version than the one it was made for it does nothing.
Tried on 23 December with 0593503, on Linux and under Wine: both had the new file. Three
things are read before the update and cannot be changed by it: `project.godot`, the sheets
that it names for all shaders (room light and the beam of the flashlight) and new `class_name`s.
The tool stops when one of them has changed, and with a setting it says which.
A build of the same files gives the same bytes: e51ba32 differs from 0593503 in the three
scripts that were edited, and the update has 48 KB.

The credits show the version. `tools/package.py` writes it into every download, the update
writes its own over it.

In the download lies `UPDATE.bat` as well. Whoever has unzipped it starts that once. It looks for
the game by the length of its pack, in the folders around it, in Downloads, Desktop, Documents and
OneDrive, and copies the files beside every one it finds. If there is none it says what to do.

### Two downloads and JOIN.bat

    python3 tools/town/qa/parts.py HighWaterHotline-NEW-Windows-x64.zip OUT [NAME]
    tools/town/qa/bats.sh [NAME ...]

The first makes two downloads that the chat takes. `JOIN.bat` finds the second part by its length,
wherever it was unzipped, and until then the program is called `HighWaterHotline.exe.part`, so that
nobody can start a game without its second half. The second tries both batch files under Wine in
29 layouts of folders (10 s; with `BATS_PREFIX=FOLDER` it uses a Wine folder again).

## 4. The day the nine places are joined

Work in a checkout of its own, from its top folder, in this order. The times are those of
23 December on four cores that ten others were using too.

    R=/tmp/claude-0/s/060405121853/scratchpad/town/kit/room.sh

`$R MB COMMAND` waits until the computer has that much memory free and 900 MB more, and
lets only one big program start at a time. On a computer that nobody else is using leave
`$R MB` out. Never run two whole games at once.

| | Command | Time | What has to come out |
|---|---|---|---|
| 1 | `git merge-tree --write-tree --name-only HEAD COMMIT`, then `git merge --no-edit COMMIT`, once for each place | seconds | The first prints a single line if nothing collides. Each place touches only its own folders |
| 2 | `cp -a OTHER_CHECKOUT/game/.godot game/`, then `$R 1000 godot --headless --path game --import` | 1 min | No `ERROR`. Without the copied cache it imports everything anew. That takes far longer and was not tried |
| 3 | `$R 1000 python3 tools/town/qa/run.py` | 10 min | `TOWN  ok  10 of 10 stages passed` |
| 4 | `python3 tools/town/qa/story.py --release --list` | 15 s | `STORY  ok`: no scene that nobody says, no line without a recording, no gray room |
| 5 | `$R 1500 python3 tools/town/qa/places.py --release --look`, with a display | 1.5 min for the trial road, and 1 to 3 for the look, for each place | `PLACES  ok  9 places looked at` |
| 6 | `$R 1300 python3 tools/town/qa/whole.py --plain` | 12 min | `WHOLE  ok  3 of 3 endings`. These are gray rooms: if this fails, it is the story or the host |
| 7 | `$R 1300 python3 tools/town/qa/whole.py` | not run yet | The same with the real places. The player needs `open_steps()` in each of them, which gives the ids to use in their order. Without it he gets stuck there, and that says nothing against the place |
| 8 | `$R 1500 python3 tools/package.py --edition town --ref HEAD --tested --imported game/.godot` | 4 min, 5 GB on the disk | Two archives and their checksums in `build/packages`. It refuses missing import notes, silent scenes and gray rooms |
| 9 | `$R 1300 python3 tools/qa/package_audit.py --edition town --ref HEAD` | 1.5 min | `Verified Linux and Windows packages town` |
| 10 | `$R 1300 python3 tools/town/qa/whole.py --pack build/packages/HighWaterHotline-COMMIT-Linux-x64.zip` | 12 min | `WHOLE  ok  3 of 3 endings inside ...`. The pack in the Windows archive was the same, bit for bit |
| 11 | `env -u DISPLAY $R 1400 tools/town/qa/start_pack.sh build/packages/HighWaterHotline-COMMIT-Linux-x64.zip`, then the same with `-Windows-x64.zip` | .5 to 3.5 min, 1.5 min | `START  ok` twice. The program itself comes to the title, begins the night and answers the first call |
| 12 | `Xvfb :57 -screen 0 1280x720x24 &`, then `DISPLAY=:57 SIZE=1280x720 PICTURE=$PWD/build/title.png $R 4500 tools/town/qa/start_pack.sh` with the Windows archive | not run yet | `START  ok`, and what it showed last in `build/title.png` |
| 13 | `$R 1300 python3 tools/town/qa/whole.py lost`, `... open --lose school,house,motel,cells`, `... shut --lose school,motel --die cells`, side by side | 6 min | `WHOLE  ok` three times. The first dies three times, sees the last page, goes back nine minutes and plays on to a morning. The second loses everybody who can be lost |

A good hour if nothing fails, and the places on top. For a trial with gray rooms leave
`--release` out in 4 and 5 and give `--draft` to 8 and 9. The archives are then called
`HighWaterHotline-draft-COMMIT-...`. That is how it went on 23 December with d60fb1d, from
6 to 11.

A picture of every step of the night is made by the host builder's `tools/town/host/shots.gd`
from a run of his `bot.gd` with `KEEPS=1`; its head says how.

**Losing.** The players of `night.gd` make mistakes, die and lose people by themselves: of
206 nights on the evening of 23 December 67 were lost, with 283 deaths, and nobody got stuck. `test_story.gd` has three tests of its own for it (`_mistakes`, `_too_late`, `_dies`).
What it looks like is photographed by `tools/town/host/wrong.gd` (`ONLY=death`, `ninth` or `night` for one part of it), also out of the saves of
`bot.gd`; its head says how. In the gray rooms two iron boxes stand for it, "A mistake" and
"Something deadly". The random player (`monkey.gd`) uses them as well; with `MORE=mistake:14,death:4` he does little else.

## 5. What is still open

- Nobody has seen the new night on a real graphics card or under a real Windows. How long
  the black lasts there on the first way to a place, and how many pictures a second it
  makes, has to be measured by a person with such a computer.
- All whole nights were played without a picture, with what is said skipped, and through
  gray rooms. They prove the story, the host and the download, not the places.
- Of the old stages only `shift_recovery` and `rehearsal` have been run since the new
  night came in. Both pass, the first with `HWH_OLD_NIGHTS=1`, which `verify.sh` and
  `stages.py` set by themselves.
- When the old nights go out of `main.gd`: delete the 141 stages marked RETIRE in section 1
  and change the 57 marked ADAPT, take `HWH_OLD_NIGHTS` out of `host.gd`, `verify.sh` and
  `stages.py`, the editions "demo" and "extended" out of `package.py`, `package_audit.py`
  and `tools/audio/inventory.py`, and start `pack_list.py` again.
- `tools/qa/native.py`, which plays the packed old game with a picture, does not know the
  new title.
- Raw on the graphics card are still `room_faces`, `room_shares` and `room_small` (20 MB)
  and `pane_runs`. They hold numbers, and BC7 shifts them by up to nine steps where the
  original is calm.
