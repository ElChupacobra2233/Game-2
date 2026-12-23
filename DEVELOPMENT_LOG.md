# Development log

## 2026-12-20

- Initialized a private Godot 4.7.2 project. Built a meter-scale station and custom dispatch desk, a flooded exterior, live CRT, clocks, interaction rays, and the Bellwether survey.
- Implemented the four-call opening with a persistent call ledger, scheduled responses, branching outcomes, eight possible closing reports, and a saved checkpoint at each incoming incident.
- Recorded original local voice cues and spatial effects, composed the title music, and mixed a private trailer edit. Added caption timing and audio checks. Temporary acting still needs human review.
- Fixed a beige handset hitbox masking the cassette, incorrect black desk materials, journal wrapping, partial-dial recovery, and controller acceptance. Added text alternatives for each paper, live CCTV and a changed room behind the peephole.
- Exported both desktop targets, ran Linux and Wine input smoke tests, and packaged a clean revision at `4a3c5b22`. Subsequent work fixed a turn across the yaw wrap and controller focus after resuming.

- Isolated demo and campaign saves. Added 26 longer-shift situations, optional callbacks, a physical emergency switchboard, hydro selector, live field feeds, the duty binder and seven longer-shift outcomes. Early tests use captions while the campaign voice bank is recorded.
- Added projected phone keys and VHF controls alongside the larger interface, a rolling voice log, references during calls, and branch-specific retry data. Repositioned subtitles after a live mouse test found a blocked video button.
- Timed the original demo route at 29:46.37. Built live closing scenes with a turning lock, a sheet sliding under the door, a raised receiver and a caller seen outside. Mat height and paper travel were corrected after visual review.
- Completed 485 campaign performances in addition to the 174 opening and closing cues. Verified extended snapshot `7ebdd375` through a clean build and Linux and Wine input probes.
- Added an idle telephone that repeats personal dialing, the two sides of an old tape, the time clock, a wet claim ticket and a signal that returns from the wrong window. Corrected the camera at the junction between two panes.
- Isolated build profiles, fixed campaign-only dependencies in demo tests and changed the long-run driver to read station time on slow frames.

## The empty chair

- Put the player in control at the chair on entry. Reframed both phones at the map, the low eye at the window and the trolley beside the working desk. Added a physical survey, moving model bus, scribbled duty log and a common red pencil. The writing hand uses a contoured grip, pressure at the pads and an elbow following the player.
- Built a working return for CAM 03, with a single lens for both sizes. Only its camera can see the dispatcher, wet coat and borrowed instruments. Rehearsing a quick look exposed an unbounded cooldown. Leaving the monitor now releases it. A second regression caught the copied cable leaving a contact mesh alive. The 1080p replay now exits cleanly.
- Saved counts of voluntary glances, station visits and equipment use. Removed two clock-triggered footsteps and automatic changes to the working radio channel. The optional clock mark requires a clear nine seconds out of view, independently of the sound mix.
- Put Cal's three clues in the dispatch log as they are heard. Reworked the negative in his rear-door line after an audition made the door sound operable. The latch is repeated quietly in the callback.
- Rehearsed both routes through the window warning, a restored warning on the door line, player-controlled approach, whispered warning and knock. Survey marks and the real lamp remain visible through the peephole. Rechecked the timecard after a sound cooldown delayed the printed copy.

## The trolley and the pencil

- Rebuilt the writing grip with separate knuckle, nail, skin, hair and turned cuff surfaces. The curved hand supports follow the paper triangles and avoid the coach and log. The latest check sampled 698,862 hand positions. Revisit the skin highlights in movement as well as at rest.
- CAM 03 can borrow either receiver with its own cradle, hook and moving lead. It can also borrow the wax pencil, trace a reachable existing circle or turn to the duty log. No entry or live call is created. It remembers only which sheet was handled and never reads the contents for the performance.
- Preserved the overdue self-call sound as a sound alone. At the deadline the door remains settled and Pat can still get through. The original three-second knock still uses the completion or skip time.
- A clean archive failed playback after only 5.57 seconds of a briefing clip emerged during 7.74 seconds on the caption clock. The host now follows measured progress with a rate floor and a stall limit. A separate slowed-mixer run matched the final voiced word to the master. Keep both tests.
- The unskipped Extended route from frozen source reached Long Book. The [run log](docs/qa/extended-1c9c71ff.txt) is distinct from accelerated checks and input-driven ending sweeps. It has no human pacing observations.

## Receiver contact and the door

- A close-up of the lifted red line showed a small ridge of wrist skin passing through the plaid. The handset hand now bends under the cuff. Each separate nail bed rolls into its pad. Refit the closed knuckle against the door spring after the sculpt changed.
- The final map zoom step could back away from the player. It now enlarges the sheet across all five tested display shapes. A lifted pin leaves the rescue, incident ledger and earlier calls intact. The lead pays out over the desk lip and follows a moved bus.
- The duty drawer now reflects six combinations of custody and discovery. The previous register can contribute a single question to the new form. Preserve the quiet gap before returning to the desk.
- The beige line keeps the carrier until the first digit. Dial pulses now follow the mechanical stroke. Stopping the briefing releases the rewind motor. A frequency change clears its old static on pickup.

## Work at the exchange

- Added a right hand for dialing. The finger lands on the moving cap, then curls away. Real key events still own the number, connection and tone. An unattended repeat moves the switch alone. Disabling hands, reducing motion to zero or using the large alternative keeps the equipment usable.
- At full magnification the highlights on the first finger broke into square patches. Switched the small skin relief to continuous precomputed slopes. The lacquer and dial key shaders share the moving contact shade.
- Changed the desk map wax at its shoulders to retain the original pencil pressure at the nib. The bus gained district lettering and detailed windows. Checked the moving cord against the creased paper beneath it.
- Late calls to the Ridge now respect the bus's actual progress. A crew crossing its cutoff within the current second also refreshes any open order list. The window for the order is unchanged.

## Passing room

- Both clean packages from `d79f6084` exported after 117 opening and 141 longer-shift suites. They preserve the first keypad pose for comparison.
- Fine skin detail follows the writing, dialing and receiver hands. Two steps into the map keep the call log over the bridge without moving a marker. The controls leave space for the two stamps, even when expanded.
- After rescuing the bus, the player can call Lenora about passing room before the next alarm. Her advice waits for the second sentence before entering the log. A returning dispatcher can find Kit’s carbon copy in the journal. The Exchange marks stay with the physical photograph.
- Revised the view over the surveillance trolley. Limited unneeded shadow and outdoor submissions from behind the corridor door and near the clock. See [performance notes](docs/qa/performance.md) for the measured views.

## Four stops on the radio

- Placed both pads of the tuning grip against the brass collar. The wheel slips under a continuous grip during a long drag. A preset or controller change releases any previous mouse drag. Automatic tuning never produces a hand.
- The gooseneck folds farther toward the paperwork to clear the wrist. The second preset is just visible against the bend. Review from the player’s eye whenever changing the radio, desk microphone or camera.
- Verified 812 poses across switches and detents with 1.08 mm sampled clearance from neighboring props. A separate 1080p X11 mouse run passed all 32 checks, including the four presses, turns in both directions and release. Added a controller call to Lenora and 9,216 projections of the duty log and photograph to regular verification.

## The picture at the end of the hall

- Took a picture of the south hall as the bar for every view. The camera fitted to it stands 3.62 m south of the middle of the desk, about 2.4 m behind the chair, and sees 43 degrees (`still` in `tools/station/hall.gd`). The picture is not in the repository.
- Replaced hand-placed light with light traced through the furnished hall, one layer for each source (`tools/station/radiance.py`). This renderer adds a light with a shadow after encoding. The hall and room shaders take that back out, so the flashlight adds what it should.
- Traced the dispatch room as well (`office_light.py`). Its light in the hall had been one constant, which left the right-hand side black. Every face the desk lamp hits is now a source of its own, which gives a thirtieth of the noise on the ceiling.
- Rebuilt cabinet, shelf, lantern, papers, bolt and door by script. The hall floor is dry, damp or under water, and a second camera draws its mirror image.
- Stored only the light that gets past whoever stands outside. The data hold no face.
- Moved all contrast into the film curve. An extra step had made a fifth of a dark picture pure black in one channel.
- Left the hall's trace `aca9a3d` in place, although paint, side door and amber coat have changed since. Estimated linear means for `BOUNCE`: boards on the coats' wall .104 .052 .019, on the lantern's wall .072 .033 .010, beside the door .064 .028 .011, end of the partition .106 .050 .020, upper paint .069 .072 .042, on the lantern's wall .075 .074 .038, front door .031 .034 .026, floor .155 .129 .099. After a new trace look at `HALL_BLUE`, `HALL_BACK`, `HALL_POOL` and the wall tints again.

## The lot, the room and the people

- Flooded the lot with waves from a wind spectrum, rain, five lamps and a valley of some 27,000 trees (`tools/storm/land`). `tools/storm/survey.gd` tells the water what stands in it. Run it after moving anything there.
- Put drops, runs and dirt on the panes. The eye focuses on the glass or on the lot. "Depth of field" switches that off.
- Built the reserve car, radio truck, patrol car and call box 0188 at life size. The reserve car looks a third smaller than before.
- Replaced the furniture along the walls from one generator (`room_set.py`). Positions, texts, touch areas and moving parts stayed. What hangs closer than 11.5 cm to a wall reads that wall's light.
- Cut the desk from 623,000 to 149,477 triangles, counted before it was joined as `9643162`. What no eye can reach is left out, and free forms are thinned.
- Hung clothes on everybody with a small cloth solver (`tools/storm/figure`). Gestures and times are the old ones. The three raincoats fell onto their hooks. No two falls are alike, so those in the game are kept in `tools/station/coat/falls`.
- Replaced the rubber hands with one pair on one set of bones. The dialling hand used to go through keyboard and computer. A check now follows the whole movement. The hand that held open pages is out.
- Traced and rebuilt the line room (`wing_light.py`, `wing_set.py`). Its shaders and maps load when an extended shift begins. The Standalone demo never loads them, but its archive carries the files.

## Papers and screens

- Lit every page by the lamp that is burning in the room. High contrast keeps the flat page.
- Printed forms, map, personnel file and closing report again. Nothing on the map has moved.
- Drew the security cameras as a set of 1988 with 236 lines. The world behind one is drawn with at most 480.

## The night

- Filled the nine minutes until 00:37 for whoever keeps the bolt on. Things change at the door, on the floor and in the prints, but never while they are in view.
- Let the wall clock run up to fifteen times as fast for whoever sits still with nobody in danger. It is back in its beat before the next thing happens.
- Let people the desk has helped ring back later. Such a bell waits for a free line and a board with nobody left in danger.
- Kept the names of tonight's cases on the clipboard. The player crosses out the lost by holding a button, or with two presses if "Hold buttons down" is off. An open name rings once, 540 s after its stamp, three at most in a night.
- Let some callers lay the receiver down without hanging up. Neither the task line nor the log says that the line is still open.
- Divided every quiet longer than 68 s in the opening chapter with a small noise from the empty desk, always out of sight. The longest quiet for a player who never sits fell from 122 to 76 s.
- Booked one call nine real minutes after quitting. Nothing runs while the game is closed.
- Let the patrol car wait for Tess instead of driving through her call.
- Stopped accepting a save with an invalid time for the last bell. It had blocked every later save.

## One lens for everything

- Put `game/ui/lens.gdshader` behind every picture: softness, darker corners, grain that changes 24 times a second. High contrast keeps the picture hard.
- Moved the noise that hides steps between dark tones. Standing still, it looked like a net.
- Turned brass edges thinner than a pixel towards the eye. They used to break into beads.
- Let lightning throw the pane on the wet floor as one patch instead of lifting the whole hall.

## Slower computers

- Packed 85 sheets in video memory. `tools/textures/loss.txt` holds what 145 lose by it. With the last 63, all textures together went from 1,779 to 1,075 MB, calculated from their sizes at `de226d3`. Relief and maps of light stay unpacked. In play the opening shift holds 1,064 to 1,077 MiB of textures at `a6768c9`, against 1,370 to 1,397 on 22 December. In the line room of the longer shift textures and buffers together took 1,235 MiB at `fed92da`.
- Took out a 34 MB map of light that nothing drew any more.
- Added a 3D resolution that follows the frame rate (`game/world/resolution.gd`). Pages and captions always keep every pixel.
- Drew every material once in every light before the title (`game/world/rehearsal.gd`). At `e8e4c4a`, with an empty cache, the title needed 477 shader programs and one night asked for 166 more. The list has grown since then, and the count was not repeated. `rehearsal_test.gd` fails if a new shader is not reached.
- Kept every solid finish to 13 textures of its own and every one in the blended pass to 9. Direct3D 11 and a Mac give a shader sixteen, and the renderer keeps the rest. `tools/qa/samplers.py` counts them in every run of the suite. What else was checked against real cards: at `fed92da` a scripted night of either edition asked for no shader that had not been built before the title, and a second compiler (glslang) accepted all of them.

## What the engine does by itself

- Set `vertex_color_use_as_albedo` by script. The glTF importer leaves it off on the first surface of a mesh, and the baked shade is lost.
- Stored a colour for a plain `vec4` uniform as a Vector4. `duplicate()` drops a Color there and returns the default.
- Avoided `blend_mul` where glow is on. It darkens the whole square of a card. Black with alpha does not.
- Took "up" in `SCREEN_UV` from the sign of `PROJECTION_MATRIX[1][1]`, which is negative here.
- Gave up on `textureLod` for a soft copy of the screen in a spatial shader. It always returns the sharp one, and the water had relied on it.
- Switched off `fix_alpha_border` for sheets that hold data. The importer paints over whatever lies under a clear pixel.

## Rules, words and drivers

- Kept a line busy while whoever ran out has the receiver off the hook. Cal drives with the telephone beside him and still answers.
- Held back the notice of a ringing phone while its receiver is in the player's hand. Captioned two breaths that had no line of their own.
- Named things as the player finds them: the spillway selector in the task for Alice's van, the breaker by its label, one name for the CRT, and the buttons of the device in use on the spillway board.
- Let Ira mourn Vic however much he trusts the desk. The closing report leaves open who was let in.
- Defined results that the shading language leaves to the driver, such as powers of negative numbers. The clock of the shaders starts over after four hours instead of one.
- Gave five small printed sheets their smaller sizes. Took sixteen pictures that only the tools read out of the pack, 14 MB.
- Stopped drawing for pictures that are switched off.
- Wrote only the new row into the log. The whole page used to be set again, which late in the night stopped the picture for more than a tenth of a second at every spoken line. The notes keep the pencil, and a red line stays on the page.
- Let one press lean in or bend down when "Hold buttons down" is off. A letter on the bar of the desk map keeps its own meaning when Use is put on it, and Enter marks.
- Held back the boots under the south door and the figure in the window while a line rings or somebody talks.

## The last round

- Showed 105 and later 40 pictures from the running game to automated reviewers that had built none of it. They ranked 24 and then 22 faults. The second list was merged part by part up to `803a795`.
- Ended the pool of the desk lamp at the voice logger. Gave the red phone one moulding and the desk top one film of varnish that mirrors what stands on it.
- Let the exit sign colour its own wall. In an outage terminal and radio run on battery and light the desk, and the haze goes out with the lamps.
- Mirrored the room in the windows, wrote the terminal's page inside its tube and put the county cameras into a receiver with five keys.
- Drew the mark of the river at .975 m on walls and casings. Greyed the rubber and cleared the glass in the line room.
- Solved every hold of the hands again from the operator's seat, with the forearm on its own side of the picture. `hand_shade.gdshaderinc` lays their shade on receiver, tuning wheel and the brass at the door.
- Rebuilt the dialling hand with its cords and the web of the thumb, and bent the thumb at the radio wheel. The shade that the wheel lays on the fingers now goes when the hand lets go. It had stayed as a black blot on one fingertip.
- Added three things that come once a night (`director.gd`): wet finger marks on the red handset, somebody at the south door who is only in the window glass, and from chapter five on the door of the line room half closed behind the operator.
- Left open what [known issues](KNOWN_ISSUES.md) lists under the last picture repairs. The hand at the radio wheel is still the weakest.
- Added `tools/qa/machine.sh` for a bare machine, `tools/qa/stages.py` for some stages at once and `tools/look/gallery.py` for pictures. At `d69c36b` all 182 stages of Standalone and all 230 of Extended passed. Both pairs of archives were audited, and all four programs ran from them.

## After the archives of `d69c36b`

These changes are in the archives of `f269165`.

- Slowed the clock on the wall before somebody stands in the window, and kept it slow meanwhile.
- Stopped counting a loaded save as a visit to the board of the line room. Its door also stays still while somebody is at the front door.
- Said once that the case file cannot be written, instead of every second.
- Prepared the three glasses of the spillway console before the title. They had been the only programs built in the middle of a night.
- Let five tests prove what their names say: the second yard camera, the camera of CAM 03, the second shadow on the relief register, the ring at 00:21:00, and the 3D resolution with the frame limit.
- Replaced all seven holds of the hand with an artist's model, the MakeHuman base mesh (CC0 1.0). `tools/desk/skin_model.py` poses it and paints the skin. `Notices/Hand-CC0.txt` in every archive has the source. The hands built from formulas are gone.
- Switched the new hand on after the director had seen it dial.
- Turned the hand over and stretched its fingers on the way to a telephone. In the first quarter second one had seen a stump with one big toe.
- Let the pencil keep its distance from the paper under the new, longer thumb, too. The probe of the desk map had ended nine millimetres short of it.
- Closed the program cleanly when the window goes while the shaders are being prepared.
- Added `photo_pad`, which marks the photograph with a controller.

## After the archives of `f269165`

These changes are in the archives of `a80e83a`.

- Kept the dialling finger raised over its key for up to .6 seconds. It had left the picture after every digit and shot back in for the next one, which looked like a flicker.
- Widened the shadow behind the sound clue, so that it can be read over the lit exit sign.
- Named everything in the settings that "hands" switches.
- Took the minute of film again with the new hands. `tools/trailer/shots.gd` draws any part of it, so that machines can share it. The encoder converts and tags BT.709. With the old matrix the red telephone had come out orange.
- Let machines share the stages of a build with `HWH_QA_PART`. `tools/package.py --tested` exports a commit whose stages passed elsewhere, and `--imported` takes over an import cache.
