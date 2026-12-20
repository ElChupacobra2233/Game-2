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
