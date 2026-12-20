# Timeline rules

[Shift](game/sim/shift.gd) owns the standalone chapter. [Campaign](game/campaign/campaign.gd) uses the same opening, then transfers at the exchange stamp. All offsets are seconds after Saturday, November 15, 1997 at 23:47:00 in Bellwether local time. Midnight is second 780.

| Offset | Clock | Boundary |
| --- | --- | --- |
| 0 | 23:47:00 | The Wrong Time |
| 960 | 00:03:00 | First red call. Host changes from 4× to 1× |
| 2430 | 00:27:30 | Extended shift enters The Water Rises |
| 2460 | 00:28:00 | Standalone shift alone receives the self call, ending by 00:37 |
| 4620 | 01:04:00 | Dead Air |
| 7140 | 01:46:00 | The Other Dispatcher |
| 9660 | 02:28:00 | Nine Minutes |
| 11760 | 03:03:00 | The Last Call |
| 13500 | 03:32:00 | Extended shift closes |

The first four minutes of real time cover sixteen minutes on the desk clock. Without standby or pauses, the standalone warning arrives at 29 minutes and the extended shift ends at 3 hours 33 minutes. Those figures are arithmetic. Human completion times and the amount of time players spend on standby are unmeasured.

## Commit and replay

1. Each red call transmits exactly 540 seconds before its stamp. Answering late consumes part of the window. Replaying never resets it. A new forecast clears an open skip confirmation.
2. Commands immediately recalculate every affected active recording. Fir Bend hears the projected spill before it hits the road. The last caller can hear the OLD carrier before its warning stamp. Forecasts include any pending siren losses once. The actual end applies the same rules to committed results. Each distinct version remains on the CRT. A deadline fixes the result permanently in that save. Ordinary callbacks preserve the take chosen when the message arrived, including messages passed over on standby.
3. The oldest unread active emergency rings first. An occupied red receiver holds the next call. Beige messages ring briefly when work permits and stay in the CRT mailbox. The game may progress even if nobody answers.
4. A unit must be free and able to arrive by the stamp. Arrival on the stamped second succeeds. Actions taken after that instant cannot reverse it. An exchange unit approaching from the truck side must detour around a fallen wire. The desk can still send a late unit with an explicit breaker warning. A late arrival cannot change Tess’s fate. In the extended shift unit availability includes time on scene. Changing the first crest can reroute Fire 2 after it departs for Fir Bend. A flooded Ridge cancels a cross-river run. The engine takes as long to reach base as it spent outbound. The dispatcher can arrange a local van even before the engine has returned.
5. The selector sends one channel at a time. The first crest fixes the wet approach. A missed spill affects all three. The river gauge falls after the 03:12:15 crest. The dam staff measures reservoir head separately. A switchboard source takes at most one destination. Reusing a destination displaces its old lead. Controls held at the stamp count, even if they were set before the call.
6. The breaker can prevent a shock and restoring power can put it back. A dark feed at 00:27:30 transfers valley calls to 0009. Local radio and field control stay on battery. Camera 4 latches the fault at the start of each tower incident. Its lower lamp selects the available supply.
7. A single knock occurs three simulation seconds after the first complete whisper or Skip. Hanging up leaves an eight-second fallback from pickup. Restarting an unfinished sentence on the CRT or from a save can extend the fallback to at most sixteen seconds after pickup. Once the line finishes, replays cannot delay the knock. In the extended shift the door choice locks, the phone stays live and an admitted visitor can energize a second feed.
8. Standby pauses at each stamped report and at urgent telephone requests. A waiting call takes priority over spoken results. Each committed report is replayable from the CRT. Unresolved work needs confirmation. During the final overlap a ready warning lets the desk hold through 03:25:45 while leaving the last call open. Keep the warning lead connected until that boundary. The remaining 375 seconds are for repatching.
9. The Grange monitor follows Bus 7. A county rescue takes five minutes each way with forty-five seconds to board. The schoolchildren stay checked in on the east bank. The SPUR camera waits until the actual arrival of a crew or completion of a live connection. A valid order can revise the recording sooner. The camera waterline and the road display share the same flood state.
10. The optional wet claim ticket is issued at the door reply, or the self-call deadline when nobody answers. Its OUT stamp is exactly 540 seconds later. The IN time and corner cuts belong to the original dry ticket. The wet copy cannot be created by cutting a ticket after the self call.
11. The northern test lamps need the correct TOWER feed. Disconnecting it before observing and clearing the test resets the sequence. The western answer persists without power until the observed booth is dialed or the 02:00 emergency begins. The number enters the record only on inspection.
12. Personal invitations reach the CRT at `file_at` or at the start of the suggestion window. Standby preserves them. The desk can list a number quietly before it suggests making the call. A new forecast clears the selected reminder. Only asking the question retires it and stores the answer in Messages.
13. Automatic decision checkpoints precede answering each red call. Loading a save restores its own contacts, orders, evidence, tape history and previous decisions. Campaign and standalone saves use separate slots.
14. Answering records a pickup. Hearing a sentence adds its evidence separately. A skip of a visible caption counts as read. A dropped receiver clears unheard words. Restoring during speech repeats the sentence, with no extra deadline time. Live orders, blocked roads, rescue costs and travel cutoffs remain available regardless of pickup or playback.

## Optional encounters

The window warning plays at most once per shift. The player must listen to an open red receiver for 2.2 seconds or choose a revised take and leave room after it ends. A player who keeps watching the sedan hears nothing. Selecting an earlier copy cancels any pending warning, even during the pause after the last word. A later deliberate return to the revision can still earn it. The shift must have recorded the rescue of Bus 7, Vega must be back at base and the local board must have power and a live carrier. A dispatch, a signal test, a waiting call or a transfer to 0009 excludes it. The window cue stays out of the first 195 seconds of the bus case and avoids Cal’s confirmation and the medical crew’s actual arrival. No wet step fires at a fixed time. Chapter two also protects a moving evacuation and an unsafe rail crossing. Looking up during the warning or in the next two seconds sends light across the ceiling. Looking away sends it across the papers. Skipping the sentence preserves that choice. Losing the connection or opening the breaker abandons it. Neither response moves a patrol or changes a rescue.

A knock due before the stamp gives the player a live door choice. In the standalone chapter the shift ends at 00:37. In the extended shift an answer begun before 02:37:15 can finish on either side of that stamp, including after a save and reload. A knock due at or after the stamp still sounds three seconds after the last word or Skip. The caption identifies the door. The plate stays quiet, the lock holds and the next dispatch stays in front of the player. The overdue knock takes precedence over any simultaneous return of equipment sounds. A dropped line loses its eight-second fallback at the stamp. Playing the archive afterward cannot bring anyone to the door.

The extended self call transmits at 02:28:15. At 02:37:15 the result locks, even if the player answered late. Holding the bolt or asking for the readback without looking records the cold cup. Looking before the stamp quietly files that take and substitutes the glass. A later look can move the mug. It cannot change a stamped recording. Neither take counts as evidence.

A clear line can return two to four earlier equipment sounds with their actual spacing. The save retains only known equipment names and shift times for this cue. It never stores recordings, typed text or numbers dialed. Admitting the visitor puts the return at the chair. A held bolt, a successful readback and an unanswered door leave it outside. No source or an occupied channel means a permanent miss. Standby passes directly to the report. A live shift files the report immediately on the CRT and leaves eight seconds before its automatic playback. Listening manually cancels the automatic take.

## Verification

From the repository root run `godot --headless --path game --script res://tests/campaign_test.gd`. The companion `campaign_smoke.gd` follows a clean route. `campaign_deadlines.gd` walks all 26 later incidents at 30 seconds remaining, including blocked searches, live alternatives and alerts at the exact last departure. The test suite covers full timelines, typed saves, standby, delayed outcomes and the ending matrix. Each of 576 late histories checks the prediction against the result, including the effects of prior losses and a disputed visitor.

`campaign_fairness.gd` checks every legal six-line routing, departure cutoffs and local fallback routes with busy units. It injects historical conditions to isolate each puzzle. It does not enumerate every sequence of play. `campaign_authoring.gd` tests public action reachability and emitted captions. The corresponding standalone checks are `shift_test.gd`, `shift_smoke.gd` and `shift_authoring.gd`. Rendering, recorded audio and human pacing need separate checks.

`campaign_pressure.gd` holds receivers through every incoming emergency, interrupts power, misses callbacks, reloads pending standby decisions and tests both sides of the knock deadline. `campaign_afterimage_host.gd` checks the real audio sources, plate, doorway and next dispatch across a loaded save.

`campaign_replay.gd` pairs an uninterrupted simulation with a second copy restored from typed snapshots between decisions. It compares instruments, case outcomes, distinct tapes and the order of voice, effect and checkpoint signals. The default covers 24 seeded runs. Append `-- --long` for 192.

`campaign_claim.gd` tests all fifteen private marks and six dispositions through completed shifts. `campaign_ticket.gd` checks the paper controls, interrupted alignment, ordinary window and lamp actions, and the text alternative. With an active rendering display, pass `-- --frames=/absolute/path` to inspect all twelve views on a frozen station background.

`campaign_lamp.gd` checks both tower supplies, both early bus outcomes, the interrupted circuit, the booth deadline, duplicate sounds, and accessible window captions.

Run `godot --headless --path game --script ../tools/qa/optional_clock.gd -- --rehearsal` for an accelerated night without standby. The host calls Cal about the children, visits both windows, compares the cassette tracks, makes fourteen additional personal calls, matches the door rhythm and ticket, and listens to two possible handovers. The test positions the camera for the west window. The player input suite checks walking and aiming separately. Replace `--rehearsal` with `--encounters` to add a voluntary listen, a look toward the parked sedan and four early gestures heard again through the door. Append `--realtime` to that version for the normal clock. The accelerated version advances game, sound and weather in 200 ms steps.

`shift_afterimage.gd` checks the opportunity, protected arrivals and all eight reports. `campaign_afterimage.gd` covers transfer, line and power exclusions, the +540 return, spacing across the opening clock change, restored and malformed gesture data, manual playback and all seven extended reports. These tests inspect simulation state and emitted events.

`campaign_afterimage_host.gd` uses actual desk controls, scripted campaign saves and the game and audio clocks advancing together. It checks the four door outcomes, directional captions, source positions, quiet redials, interrupted restores, the heat and location of the mug and the timing of all three bus clues in both editions. Run it headless with `--fixed-fps 60`.

`godot --headless --fixed-fps 60 --path game --script res://tests/window_host.gd` follows both responses from Cal’s actual dispatch through saved sentences, skipped speech, interrupted lines, live lights and the shift handover. The camera moves through the game’s look handler. The script uses station controls directly. On a graphical display, remove `--headless` and append `-- --out=/absolute/path --size=1920x1080` to inspect the warning and both light paths.
