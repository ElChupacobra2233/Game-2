# Timeline rules

[Shift](game/sim/shift.gd) owns the standalone chapter. [Campaign](game/campaign/campaign.gd) uses the same opening, then transfers at the exchange stamp. All offsets are seconds after Saturday, November 15, 1997 at 23:47:00 in Bellwether local time. Midnight is second 780.

| Offset | Clock | Boundary |
| --- | --- | --- |
| 0 | 23:47:00 | The Wrong Time |
| 960 | 00:03:00 | First red call. Host changes from 4× to 1× |
| 2430 | 00:27:30 | Extended shift enters The Water Rises |
| 2460 | 00:28:00 | Standalone shift alone receives the self call |
| 3000 | 00:37:00 | Standalone shift closes on a held bolt or no answer |
| 4620 | 01:04:00 | Dead Air |
| 7140 | 01:46:00 | The Other Dispatcher |
| 9660 | 02:28:00 | Nine Minutes |
| 11760 | 03:03:00 | The Last Call |
| 13500 | 03:32:00 | Extended shift closes |

The first four minutes of real time cover sixteen minutes on the desk clock. Without standby or pauses, the standalone warning arrives at 29 minutes and the extended shift ends at 3 hours 33 minutes. A bolt held from the desk brings the standalone stamp at about 31 minutes. Watching the door the whole time brings it at 38. Those figures are arithmetic. Human completion times and the amount of time players spend on standby are unmeasured.

## Commit and replay

1. Each red call transmits exactly 540 seconds before its stamp. Answering late consumes part of the window. Replaying never resets it. A new forecast clears an open skip confirmation.
2. Commands immediately recalculate every affected active recording. Fir Bend hears the projected spill before it hits the road. The last caller can hear the OLD carrier before its warning stamp. Forecasts include any pending siren losses once. The actual end applies the same rules to committed results. Each distinct version remains on the CRT. A deadline fixes the result permanently in that save. Ordinary callbacks preserve the take chosen when the message arrived, including messages passed over on standby.
3. The oldest unread active emergency rings first. An occupied red receiver shows CALL WAITING in the bell area and leaves the current conversation alone. Hang up to hear the next ring. The stamp stays fixed while the player holds the line. Beige messages ring briefly when work permits and stay in the CRT mailbox. The game may progress even if nobody answers.
4. A unit must be free and able to arrive by the stamp. Arrival on the stamped second succeeds. The phone, radio and terminal retire a last departure on the first frame after its cutoff, even if the displayed second has not changed. An on-time order restored on the exact frame remains valid. Actions after the stamp cannot reverse the outcome. An exchange unit approaching from the truck side must detour around a fallen wire. The desk can still send a late unit with an explicit breaker warning. A late arrival cannot change Tess’s fate. In the extended shift unit availability includes time on scene. Changing the first crest can reroute Fire 2 after it departs for Fir Bend. A flooded Ridge cancels a cross-river run. The engine takes as long to reach base as it spent outbound. The dispatcher can arrange a local van even before the engine has returned.
5. The selector sends one channel at a time. The first crest fixes the wet approach. A missed spill affects all three. The river gauge falls after the 03:12:15 crest. The dam staff measures reservoir head separately. A switchboard source takes at most one destination. Reusing a destination displaces its old lead. Controls held at the stamp count, even if they were set before the call. If Maris verifies Wren by voice, GRANGE needs TAPE through 02:16. A siren carried by DESK or OLD needs that lead through 03:25:45. In either overlap, the desk can wait for the first stamp before transferring the cord. Deliberately taking a live lead still changes the forecast.
6. The breaker can prevent a shock and restoring power can put it back. A dark feed at 00:27:30 transfers valley calls to 0009. Local radio and field control stay on battery. Camera 4 latches the fault at the start of each tower incident. Its lower lamp selects the available supply.
7. A single knock occurs three simulation seconds after the first complete whisper or Skip. Hanging up leaves an eight-second fallback from pickup. Restarting an unfinished sentence on the CRT or from a save can extend the fallback to at most sixteen seconds after pickup. Once the line finishes, replays cannot delay the knock. In the extended shift the door choice locks, the phone stays live and an admitted visitor can energize a second feed.
8. Standby pauses at each stamped report and at urgent telephone requests. A waiting call takes priority over spoken results. Each committed report is replayable from the CRT. Unresolved work needs confirmation. During the final overlap a ready warning lets the desk hold through 03:25:45 while leaving the last call open. Keep the warning lead connected until that boundary. The remaining 375 seconds are for repatching.
9. The Grange monitor follows Bus 7. A county rescue takes five minutes each way with forty-five seconds to board. The schoolchildren stay checked in on the east bank. The SPUR camera waits until the actual arrival of a crew or completion of a live connection. A valid order can revise the recording sooner. The camera waterline and the road display share the same flood state.
10. The optional wet claim ticket is issued at the door reply, or the self-call deadline when nobody answers. Its OUT stamp is exactly 540 seconds later. The IN time and corner cuts belong to the original dry ticket. The wet copy cannot be created by cutting a ticket after the self call.
11. The northern test lamps need the correct TOWER feed. Disconnecting it before observing and clearing the test resets the sequence. The western answer persists without power until the observed booth is dialed or the 02:00 emergency begins. The number enters the record only on inspection.
12. Personal invitations reach the CRT at `file_at` or at the start of the suggestion window. Standby preserves them. The desk can list a number quietly before it suggests making the call. A new forecast clears the selected reminder. Asking the question retires the invitation and stores the answer in Messages. Interrupted first playbacks stay marked PART until their last caption finishes or the player skips that caption. A repeat cannot mark a complete recording partial again. Bea’s request enters the journal only when heard while it can still be delivered. A player returning to a known route can still pass the message on immediately after pickup.
13. Automatic decision checkpoints precede answering each red call. Loading a save restores its own contacts, orders, evidence, tape history and previous decisions. Campaign and standalone saves use separate slots.
14. Answering records a pickup. Hearing a sentence adds its evidence separately. A skip of a visible caption counts as read. A dropped receiver clears unheard words. Restoring during speech repeats the sentence, with no extra deadline time. Live orders, blocked roads, rescue costs and travel cutoffs remain available regardless of pickup or playback.

## Recording and recovery boundaries

* The first transmitted take stays the reference. Returning to that take removes the revision label. The other copies remain available. Only a delivered final line, including a deliberate caption skip, counts toward comparing two distinct takes from the same incident.
* The first three urgent ring bursts stay intact on a covered red call. A slower reminder follows only while the case remains protected. The line and lamp are still live. A new transmission, lost coverage or restore restarts the bell pattern. The desk advertises a wait only when that command is available.
* GRANGE must remain on TAPE through the child’s stamp for the voice route. The two taps share a clock. Hearing the return files the time difference. Reviewing the wedding handover never operates the selector. A completed Cider Bridge, Hydro or Grange comparison cannot move a deadline.
* The desk has separate automatic, manual and retry slots for each edition. Continue checks each slot in this edition, falling back to its backup when needed. The most recent write wins, even when the operator deliberately returns to an earlier branch. For older saves without write order, a valid primary auto wins. Without one, ties go to the furthest surviving moment. A loaded manual keeps its own valid embedded retry point. Replacing a shift stages the new pair, journals the old filenames and reads back the installed files before committing. Recovery replays an interrupted rollback. Settings and case files lie outside that transaction.
* An incoming chapter checkpoint preserves just that handover, including the sentence about Tess when appropriate. An ordinary save owns its own queue. Reconstructing an older clean handover never restarts an earlier conversation or reissues an order.
* A prepared night can close with every rescue intact even if the final call goes unanswered. The status of Ruth’s reply changes the last exchange. Only hearing the safe forecast and keeping the Long Book available after the warning stamp permits reading the name back.

## Optional encounters

The window warning plays at most once per shift. The player must listen to an open red receiver for 2.2 seconds or choose a revised take and leave room after it ends. A player who keeps watching the sedan hears nothing. Selecting an earlier copy cancels any pending warning, even during the pause after the last word. A later deliberate return to the revision can still earn it. The shift must have recorded the rescue of Bus 7, Vega must be back at base and the local board must have power and a live carrier. A dispatch, a signal test, a waiting call or a transfer to 0009 excludes it. The window cue stays out of the first 195 seconds of the bus case and avoids Cal’s confirmation and the medical crew’s actual arrival. No wet step fires at a fixed time. Chapter two also protects a moving evacuation and an unsafe rail crossing. Looking up during the warning or in the next two seconds sends light across the ceiling. Looking away sends it across the papers. Skipping the sentence preserves that choice. Losing the connection or opening the breaker abandons it. Neither response moves a patrol or changes a rescue.

A knock due before the stamp gives the player a live door choice. In the standalone chapter an open door or a readback ends the shift at once. A held bolt or no answer ends it at 00:37:00. In the extended shift an answer begun before 02:37:15 can finish on either side of that stamp, including after a save and reload. A knock due at or after the stamp still sounds three seconds after the last word or Skip. The caption identifies the door. The plate stays quiet, the lock holds and the next dispatch stays in front of the player. The overdue knock takes precedence over any simultaneous return of equipment sounds. A dropped line loses its eight-second fallback at the stamp. Playing the archive afterward cannot bring anyone to the door. Older saves can recover a sentence still on the red handset. A late knock already played in an older save remains in the past without creating a visitor on the next look.

The extended self call transmits at 02:28:15. At 02:37:15 the result locks, even if the player answered late. Holding the bolt or asking for the readback without looking records the cold cup. Looking before the stamp quietly files that take and substitutes the glass. A later look can move the mug. It cannot change a stamped recording. Neither take counts as evidence.

A clear line can return two to four earlier equipment sounds with their actual spacing. The save retains only known equipment names and shift times for this cue. It never stores recordings, typed text or numbers dialed. Admitting the visitor puts the return at the chair. A held bolt, a successful readback and an unanswered door leave it outside. No source or an occupied channel means a permanent miss. Standby passes directly to the report. A live shift files the report immediately on the CRT and leaves eight seconds before its automatic playback. If a late knock is still due or started less than three seconds ago, the report stays on the CRT. Listening manually cancels the automatic take.

## The last nine minutes

This applies to the standalone chapter. Keeping the bolt on marks `door_hold`, closes the panel and leaves the desk in use until 00:37:00. Twenty seconds without an answer start the same wait. An answer given after that does not start it again.

Apart from the jumps on the terminal, `_pace` in [main.gd](game/main.gd) is the only place that turns seconds in the room into seconds of the shift. The usual rate is 4× before 00:03 and 1× after it. A scene may add one reason to hurry, with a rate, a delay, a ramp and a time that must not be passed. When the reason ends the clock is back at its usual rate within a tenth of a second. A hurried frame never moves the shift by more than 0.35 s. Add further reasons there and nowhere else.

During the wait the rate is what remains until 00:36:40 divided by 75 s, limited to 7×. It needs the work aisle, her back to the hall, no open panel, no lifted receiver and nobody speaking. The clock keeps the speed of the room for three seconds after every sound and from 00:36:40 on. Held at 00:28:11, the wait takes about 110 seconds at the desk.

| When | Heard at the desk | Seen at the door |
| --- | --- | --- |
| 27% of the way to 00:36:40 | The handle turns, the bolt holds | A shape and a palm for as long as she looks |
| 58% | A wet step in the hall | Nobody. Prints lead from the bolted door to the chair |
| 87% | A breath | The same |
| 00:36:52.5 | The storm stops | The shape and the palm again, above the prints |
| 00:36:56.4 | The line from the red phone, through the door | The same. One flash without thunder if she is looking |
| 00:37:00 | The report | Nobody |

The first three keep at least twelve seconds of the room between them. Each waits until the door has been out of view for a second and the desk is quiet. One that finds no such moment before the next is due does not come. `unseen` in [last_nine.gd](game/incidents/last_nine.gd) decides this for the figure, the handle and the prints alike: their whole bounds must lie outside one plane of the view. With the hall in front of her and the door behind, a visitor needs time to reach the glass, because his shadow crosses the floor she can see. No caption or task mentions the figure or the prints.

The figure in the lot belongs to both editions. It appears once, from the first ring until the voice has finished. Hanging up, the window view, a loss of power or ninety seconds end it as well.

A save keeps the next sound, the moment at the glass, the answer and the spent flash. Damaged values start the wait again. A shift saved before this rule loads with a dry floor and the bolt still to be answered. After a load, a whisper that can no longer finish before the stamp stays silent.

## Verification

From the repository root run `godot --headless --path game --script res://tests/campaign_test.gd`. The companion `campaign_smoke.gd` follows a clean route. `campaign_deadlines.gd` walks all 26 later incidents at 30 seconds remaining, including blocked searches, live alternatives and alerts at the exact last departure. The test suite covers full timelines, typed saves, standby, delayed outcomes and the ending matrix. Each of 576 late histories checks the prediction against the result, including the effects of prior losses and a disputed visitor.

`campaign_fairness.gd` checks every legal six-line routing, departure cutoffs and local fallback routes with busy units. It injects historical conditions to isolate each puzzle. It does not enumerate every sequence of play. `campaign_authoring.gd` tests public action reachability, emitted captions and simultaneous cases that compete for the same jack. The corresponding standalone checks are `shift_test.gd`, `shift_smoke.gd` and `shift_authoring.gd`. Rendering, recorded audio and human pacing need separate checks.

`campaign_pressure.gd` holds receivers through every incoming emergency, interrupts power, misses callbacks, reloads pending standby decisions and tests both sides of the knock deadline. `campaign_afterimage_host.gd` checks the real audio sources, plate, doorway and next dispatch across a loaded save.

Run `godot --headless --path game -s res://tests/campaign_handover.gd` for 216 complete simulations. Hold a line through changes of duty, restore both sides of each change, then vary Cal’s route, the county transfer, the flooded road, the decision at the door and the last pair. The final casualty count must preserve the costs already paid at 00:27:30 if every later rescue succeeds.

`campaign_replay.gd` pairs an uninterrupted simulation with a second copy restored from typed snapshots between decisions. It compares instruments, case outcomes, distinct tapes and the order of voice, effect and checkpoint signals. The default covers 24 seeded runs. Append `-- --long` for 192.

`campaign_claim.gd` tests all fifteen private marks and six dispositions through completed shifts. `campaign_ticket.gd` checks the paper controls, interrupted alignment, ordinary window and lamp actions, and the text alternative. With an active rendering display, pass `-- --frames=/absolute/path` to inspect all twelve views on a frozen station background.

`campaign_lamp.gd` checks both tower supplies, both early bus outcomes, the interrupted circuit, the booth deadline, duplicate sounds, and accessible window captions.

Run `godot --headless --path game --script ../tools/qa/optional_clock.gd -- --rehearsal` for an accelerated night without standby. The host calls Cal about the children, visits both windows, compares the cassette tracks, makes fourteen additional personal calls, matches the door rhythm and ticket, and listens to two possible handovers. The test positions the camera for the west window. The player input suite checks walking and aiming separately. Replace `--rehearsal` with `--encounters` to add a voluntary listen, a look toward the parked sedan and four early gestures heard again through the door. Append `--realtime` to that version for the normal clock. The accelerated version advances game, sound and weather in 200 ms steps.

`shift_afterimage.gd` checks the opportunity, protected arrivals and all eight reports. `campaign_afterimage.gd` covers transfer, line and power exclusions, the +540 return, spacing across the opening clock change, restored and malformed gesture data, manual playback and all seven extended reports. These tests inspect simulation state and emitted events.

`shift_hold.gd` holds the bolt at several step sizes, late and after a load, and checks both immediate endings. `tools/qa/last_nine.gd` plays the wait through the real host, frame by frame: the order and spacing of the sounds, every view in which nothing may change, a player who never turns, never looks away or never answers, very late answers, saves in the middle and work at the desk in between. It also follows the lines of sight from the chair to the glass and to every print on the tiles, so nothing left in the hall can cover them. On a graphical display append `-- --capture=/absolute/path` to photograph the door from the chair and from two metres.

`campaign_afterimage_host.gd` uses actual desk controls, scripted campaign saves and the game and audio clocks advancing together. It checks the four door outcomes, directional captions, source positions, quiet redials, interrupted restores, the heat and location of the mug and the timing of all three bus clues in both editions. Run it headless with `--fixed-fps 60`.

`godot --headless --fixed-fps 60 --path game --script res://tests/window_host.gd` follows both responses from Cal’s actual dispatch through saved sentences, skipped speech, interrupted lines, live lights and the shift handover. The camera moves through the game’s look handler. The script uses station controls directly. On a graphical display, remove `--headless` and append `-- --out=/absolute/path --size=1920x1080` to inspect the warning and both light paths.
