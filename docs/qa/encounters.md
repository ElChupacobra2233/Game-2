# Encounter review

**Production spoilers.** I reviewed the [opening](../../game/sim/lines.json), [extended calls](../../game/campaign/lines.json), forecast conditions, personal questions, captions and station events. The [unskipped rehearsal](../../tools/qa/optional_clock.gd) took one successful route through 29 emergencies with fourteen personal conversations. Its baseline had 363 completed cues, 346 distinct cue IDs and 50 gaps between cues longer than 90 seconds. The longest was 282.6 seconds. These are simulated intervals between lines. Walking, rain and equipment continue. No human reaction or audio quality can be inferred from this run.

## Keep the silence

| Part of the shift | What earns the next disturbance |
| --- | --- |
| The Wrong Time | Teach the leaking downspout, Kit’s cup, the occupied suite and Cal’s mustard first. Let the crossing bell and both siren blasts be heard clearly. Cal’s daughter and the stuck latch carry the successful rescue. If the bus goes down, let Vega’s yellow roof and Ora’s unused beds stand alone. Protect Lenora’s route, the oxygen arrival and Tess’s approach instructions. |
| The Water Rises | Cecil’s ribbon, Hugo’s sandwich and Bea’s borrowed towels belong to three different people. Give them space. The dam selector takes precedence over the parked-car cue. Leave Wren’s second ice bucket unexplained. |
| Dead Air | A missing glove, the stair chairs, Ansel’s shoes, Bea’s pennies and Alice’s car keys carry real losses. Hold Lenora’s line if she asks. Reserve the impossible lamps for the deliberate tower test. Allow a quiet comparison of the 1965 voices before asking Lyle what he remembers. |
| The Other Dispatcher | Quinn’s first name, Sol’s message, Mari’s scores, Wren’s repaired ear and June’s dress let the player verify a speaker. Keep the six names a consequence of preserving the register. A changed paper can be compared without a notice telling the player what to think. |
| Nine Minutes | The first definite sight of another desk belongs at the wired glass. Let the player miss it. Preserve the whispered warning, three-second gap and door choice. At the original stamp, give a private gesture room before the welfare report. Protect Pat’s two-feed warning, the road crew, Vic’s recall and the player’s own testimony from optional sounds. |
| The Last Call | Preserve clear instructions for the second crest, the remaining chairs and the warning lead. Keep the pair’s cost visible until the sirens finish. Let the last choice, then the final voice, carry the ending. |

## Risks and checks

- Reopening the photograph or repeatedly checking the bolt used to produce predictable sounds. Each now offers its rare sound once, only after a revision and before the self call. Keep a closed drawer, a deliberate door pull and a real handset movement audible whenever the player causes them.
- The uncertain speaker can be labeled **Return line** until the visitor is seen or admitted. Keep known speaker names, recorded call times, directional captions and the separate sources of the two sentences at the glass. Two chapter-five captions now describe footsteps and electrical noise without assuming the player stood still. At the door test the CRT already contains the measured rhythm. Caption the individual taps.
- Lyle’s idle greeting played three times. Ira, Lenora and the old board each repeated theirs once. Idle redials now keep the line open, with the greeting available on request. Repeating the rehearsal produced 358 cues, the same 346 distinct IDs and the same 50 long gaps. The 12 remaining repeats were requests to compare earlier or revised takes. Each new emergency still gets its own automatic answer.
- Personal questions wait while that caller needs an order. Keep June’s account of the first crest, the patrol voice, Fir Bend testimony and Ruth’s record available for related orders. The [host test](../../game/tests/campaign_afterimage_host.gd) lets the transport call arrive during Bea’s story. It checks the second sentence, hanging up to take the emergency, saving both lines together and recovering her complete answer on retry.
- A later rehearsal used the quiet Bus 7 callback row on the CRT and reached Cal at 00:14. The run finished all 361 cues, 349 distinct, and kept all 50 long pauses. The reminder clears after the first question. The handset offers an explicit replay, including after the field handover.
- The full encounter clock added the window warning at 00:06:52. It finished 362 cues. At 02:37:15 the closed door returned a page, two lamp switches and a cassette with offsets of 0, 1, 2.2 and 3.6 seconds. All 50 long pauses remain. The host test also checks a player who never looks. Her tape remembers Kit’s cup until the first look or the stamp.
- Pat’s call overlaps the unanswered door by 175 seconds. The red line takes precedence. A player who hangs up halfway through Kit’s warning gets the next instruction from replay or a call to Lyle. The deadline and host tests save before the ring and restore partway through the warning. Check in a blind session whether someone who admitted the visitor understands why the breaker alone cannot save Pat.
- The two fixed wet steps at 00:05:30 and 00:20:30 used to play over calls and standby. Only reactive steps remain. The bus journal now records the crossing bell, siren and packing bins as the captions finish. The host test hangs up before the first clue, plays the CRT copy and restores midway through the siren in each edition.
- In the extended route, the incident source and stamp can appear before the explanation. Maris’s second distress call is labeled M. SNOW. The call itself establishes what she hears. [Dropped-call tests](../../game/tests/campaign_deadlines.gd) verify the fallback for each ordinary case, how to recover it on tape and that a dispatcher who already knows the route can still act immediately.
- In blind play, watch for the first unprompted glance behind the chair, recognition of Cal’s latch, and whether someone who ignores the window still notices a change in the desk light. Separately check whether they can state which feed to isolate and when the 03:25:45 siren lead can be moved. Do not explain any anomaly in advance.

## Measuring an uneventful desk

Use `godot --headless --path game -s ../tools/qa/optional_clock.gd -- --encounters` for the fast rehearsal. For a continuous run with the audio device clock, use `godot --headless --max-fps 20 --path game -s ../tools/qa/optional_clock.gd -- --encounters --realtime`. Both routes avoid the terminal wait action. Search the log for **QUIET AUDIT**.

[The sampler](../../tools/qa/quiet_audit.gd) uses play seconds from the opening through the last stamp. The station clock runs four times faster before 00:03. Intervals list local times and elapsed play seconds. A sampling gap over one second breaks a span. A new event closes it at the preceding frame. Counting resumes after three quiet seconds.

- **ORDINARY** excludes voices, rings, receivers, interacting with equipment or a menu, revised tapes, director sounds, active returns, the window encounter, either lit test pair, the occupied monitor, the lot figure, door contact, visitor, punch and changes to the claim, tracks, coat and photograph. Rain and ordinary building sounds continue. A prop that has changed stays changed.
- **UNSCORED** additionally excludes the music and accent players and live mixer speech or carrier tails. This count requires real time. In rehearsal the accelerated captions can finish before the audio device reaches the last sample.
- Gaps between lines count silent work at the desk. A gap can contain a revision, an equipment test or a silent sighting. Compare those gaps with the narrower counts above. One automated route can establish timing. It cannot establish what a listener notices or how long a pause feels.

The first accelerated run of this sampler completed 398 checks and 362 cues across 12,780 play seconds with no sampling gap. The 50 pauses between lines became 42 ordinary stretches over 90 seconds. Four lasted over three minutes. The longest ran from 01:41:06 to 01:45:44, about 279 seconds. Lyle had just realized they could have backed a bus out of Fir Bend. In blind sessions, watch whether players use this space to take another look at the register, stand by at the CRT or lose track of their next step. The accelerated route cannot measure unscored stretches.

## What the long pauses contain

The [continuous run at 1c9c71ff](extended-1c9c71ff.txt) went from 23:47 to 03:32 with no standby. It used the known route through the town. It did not ask the personal questions. Three intervals deserve a blind test.

| Dispatch time | What happened | What to watch |
| --- | --- | --- |
| 00:20:21–00:27:30 | The 429.3 seconds began after Tess’s revised tape. The old shift reported a successful arrival only on request. On the current accelerated route the crew confirms it at 00:23:56, splitting this stretch into 214.4 and 208.6 seconds between lines. The optional route used Fitch’s plate at 00:21:10 and cut Kit’s claim by 00:22:53. It still left 169 seconds of ordinary watch before handover. | Can a first player tell that the photo route worked and that the desk can stand by? The location report belongs here. Another threat would crowd out the discovery in the hall. |
| 01:41:06–01:45:44 | A player who checks the cassette has just heard Lyle admit the bus could have backed out. The register and the two voices are still there to compare. A dispatcher can also check in with Bea or use standby. | Leave space for the admission. Watch for uncertainty about whether the private ambulance still needs orders. |
| 03:25:45–03:32 | The known route leaves 371.4 seconds after the siren report. The side route returned the ticket to Kit, called Lyle and Ruth, tried both patch combinations and replayed both forecasts. It left about 149 ordinary seconds. | Can players say whose voice each connection preserves? If they choose early, can they find standby without taking the cable back out? |

### After two in the morning

The accelerated encounter route measured the following ordinary stretches over 90 seconds. The first row includes the accelerated handover. The last stops at the stamp, before the closing voice.

| Local time | Play minutes | Stretches | Longest |
| --- | ---: | ---: | ---: |
| 23:47–00:27:30 | 28.5 | 2 | 169 s |
| 02:00–02:28 | 28 | 6 | 158 s |
| 02:28–03:03 | 35 | 8 | 212 s |
| 03:03–03:32 | 29 | 6 | 169 s |

The first stretch of the night fills the desk with names, routes and procedures. By 02:00, Lyle can leave a jumper in his pocket, Maris can notice which hand holds the pencil and Ruth can read six names without explaining what happened. Keep those intervals. The player has time to doubt a familiar person. In the finale the same space has a practical use while the siren occupies the line.

On this route, 212 seconds of ordinary watch followed the glass recording. Another 120 led up to the 02:37:15 stamp. The front door now changes the dispatcher’s tape quietly. The journal records the bolt or the readback, without inventing a second key. If opening the door also changes Pat’s forecast, WEST BENCH 14 still sounds a warning. The log distinguishes a live main from the desk feed.

One late answer used to crowd the last knock. Playing Pat’s tape first and taking the handset 0.125 seconds before the stamp put the knock at +6.125 seconds. Its 2.56 seconds overlapped the report at +8. [The host test](../../game/tests/campaign_afterimage_host.gd) now verifies that this report remains available on request, both continuously and after a reload. In a blind session, watch for recognition of the earlier hand movements at the stamp. Avoid prompting the player to listen.

### A few minutes at County

The controller watch on `de9dda42` finished the revised bus tape 252.7 seconds before the next alarm. The comparable stretch before the last ring lasted 251.3 seconds, immediately after the door contact test. Leave the second one alone. In the first, a player still at the CRT can now check passing room with Lenora. She remembers her father asking her to pull her elbow in. The walk under the pipes goes on the sheet only after her second line. She has no reason yet to mention oxygen.

There is no outgoing task, extra ring or time change. The two recorded lines last 4.61 and 6.82 seconds. The invitation ends 20 seconds before Medic 3 calls. An interrupted check can be replayed from 3103 while the invitation is open or from Bus 7’s page in the call log. The report remains separate from the emergency instructions.

On the [controller route](../../tools/qa/player/first.gd) the extra trip from the terminal to the phone and back took 20.82 seconds. The operator played Lenora’s answer a second time at the CRT, took standby and heard Medic 3 at 00:09. All 221 checks passed through the final door decision. Run `godot --headless --fixed-fps 60 --path game -s ../tools/qa/player/first.gd -- --pad --size=1280x800 --ridge-access` to repeat those scripted inputs. Native 720p captures showed the invitation on the glass terminal, the phone choice, Lenora’s supply advice and the filed note in the flat terminal.

The 720p mouse route took 20.1 seconds for the same trip. With `-- --size=1280x720 --seated --rabbit --ridge-access` the dispatcher also asked Cal about the children at 00:12, played the answer again and reached the door with all 231 checks passing. On both terminal layouts an interrupted access check now adds its route to Recent Traffic the instant the recovered line finishes or the reader skips the caption.

### The occupied red line

Keeping red off the hook at 00:03 or at Pat’s 02:34:20 call used to hide the waiting notice along with the current objective. Twenty seconds later the only visible instruction was the ordinary hang-up control. The bell caption now shows CALL WAITING, even with guidance disabled. It reveals no caller or emergency details. The [host checks](../../game/tests/campaign_afterimage_host.gd) cover the battery, restored receiver, both map views with the largest captions, and Pat’s arrival while the earlier decision stands.

In the resting chair, the old bell text crossed the clock face. Run `godot --headless --fixed-fps 60 --path game -s ../tools/qa/call_waiting.gd` to check the new position against the projected clock bezel, optional hint, long mapped keys and widest 34 px caption at four aspect ratios. At a field setting of 50 the narrow lens itself crops the clock’s right edge. Free look still reaches the entire face. The paper viewer retains the outside margin for its notices.

### Who has the wire

The [full clock](extended-1c9c71ff.txt) shows the relief test at 01:47:17. Twenty seconds later, Vega asked for the same test again even though he had accepted the recall. He now calls Quinn back directly when the desk already has proof. Lyle signs without asking for a second test under the same conditions. Either man still gives instructions when the equipment is missing.

At 02:13:40 Maris may still need the tape to recognize Wren. Following the original instructions for the register immediately cost her the handoff. Lyle now gives her until 02:16. The recorder then belongs to Exhibit C for another six minutes and forty seconds. If Maris can identify the repaired ear instead, the recorder is available immediately. If the desk preserved the sworn statement, Lyle can sign for it without taking the wire. He cannot offer that oath over a missing tape.

During the last call, Lyle used to tell the desk to put its voice on tape even when the same lead carried a live warning. In the [simulated overlap](../../game/tests/campaign_test.gd), following him immediately left three homes without a warning. Waiting to 03:25:45 kept all three on the line. Lyle now asks the player to let the siren finish if DESK or OLD occupies that socket. Both wiring choices remain available. DAM carries the warning independently. A failed circuit still gets the fault diagnosis first.

On the same late route, dialing each idle number three times repeated five greetings verbatim and repeated the threat at the west booth. Keep a quiet line with a manual replay. Bea’s account changes once when she moves the phone, and an actual lamp test still gets a response. A closed road matters if that caller is needed. After the crew or the shelter has another route, calling Cal or Bea about their family no longer displays a stale road alert.

### Returning to a conversation

On a successful standby route thirteen personal topics stay on file. The fourteenth requires matching the testimony on the county cassette. Cal and Tess depend on earlier rescues. A live order can temporarily occupy a line. A missed ordinary call stays in Messages. Neither method postpones a rescue deadline.

Ask Lyle about Mari for the first time after 03:25:45. Losing the siren used to make him grieve Mena even if the tower crew got her down. His answer now depends on what happened to those two women. The [shift test](../../game/tests/campaign_test.gd) checks all eight combinations of tower, booth and siren, saves each answer, then reloads and plays it from Messages.

An interrupted call used to look complete. Dropping Bea’s first sentence even put Sol’s name into the journal before she gave the message. The CRT now counts partial recordings separately, names Bea beside the market number and distinguishes two stories recorded from the same person in one minute. A final spoken sentence or an explicit caption skip clears the partial mark. A subsequent interrupted replay cannot put it back. The player can still pass on a known message immediately. A first hearing after the packing deadline creates no new errand.

June mentions her blue dress at 00:27:30. A caller tests that memory at 02:18:30, long after the next handover used to erase the clue. Messages now keeps all five field tapes at their original times. The first still ends with June noticing a card over Tess’s name if Tess died. Replaying it leaves the live order, rescue clock and physical cues alone.

At 03:21:55, with fourteen callbacks and fourteen personal conversations on file, reaching June took 32 wheel turns on the flat 720p terminal. The full log still opens first. *Field handovers only* appears once the inbox holds more than eight recordings. Press Down once and Enter to show all five tapes. Six more Down taps reach June. Enter plays her tape and keeps that row selected. Automated mouse, keyboard and controller inputs verified the route, mid-sentence restore and return to the chronological list.

Comparing the bus call and its revision on a later page used to send the cursor back to Messages every time a tape played. The list now keeps its position for unchanged records. It still moves the unheard copy up after the first comparison and puts Medic 3 at the top if the phone rings during a replay. The input fixture compares the bus versions, the crew report, Lenora’s earlier access check and the current handover before returning to the open gate request.

The [input fixture](../../tools/qa/duty_tapes.gd) seeds a seated operator at each decision. Run `godot --headless --fixed-fps 60 --path game -s ../tools/qa/duty_tapes.gd` for the mouse route, append `-- --arrows` for keyboard selection or `-- --pad --physical --size=1280x800` for the physical terminal on controller.

[Simulation checks](../../game/tests/campaign_pressure.gd) recover an unfinished callback across two handovers, deliver it after the roads close and distinguish all fourteen stories filed together. [Host checks](../../game/tests/campaign_afterimage_host.gd) interrupt Bea, save mid-sentence, acknowledge the caption, and verify the journal and the actual command on Ira’s line. They also restore June’s dress clue at the CRT with both outcomes for Tess. These are automated tests. No player has judged these intervals in a blind session here.

### Returning to a dark desk

An optional [input rehearsal](../../tools/qa/late_dispatch.gd) starts each route from an unbriefed save on battery, then uses the seated player's equipment and lets every selected recording play. It restores three late starts. At 00:12:01, hear Lenora and Ora, compare routes on the CRT and dispatch Medic 3. At 00:18:01 recover the two missed reports. At 00:10:11 hear both forecasts, mark Cider on the map, consult the directory and ask Cal about his route before confirming the detour.

Run from the repository root.

```sh
godot --headless --fixed-fps 60 --path game -s ../tools/qa/late_dispatch.gd
godot --headless --fixed-fps 60 --path game -s ../tools/qa/late_dispatch.gd -- --extended --pad --size=1280x800
```

| Input | Checks passed | Medic 3 ordered | Detour before 00:12 |
| --- | ---: | --- | ---: |
| Demo, keyboard and mouse | 71 | 00:12:35 | 34.58 s |
| Extended, controller | 77 | 00:12:31 | 28.13 s |

These are automation timings with a known solution, short reading holds and synthetic input. They measure access to orders. A first-time player may need longer to work out the crossing. The [opening simulation](../../game/tests/campaign_opening.gd) also follows 28 routes through the outcomes, covering both editions and both power states.

## After the verdict

The original short films aimed the camera at the lot figure, a turning chair or a second dispatcher. The revised [codas](../../game/epilogue/epilogue.gd) leave those sightings to the player. Vega gets to finish his question over an ordinary rainy window. The picture after it is the empty chair at the desk, which creaks once his transmission has cleared. No film cuts to the report while somebody is speaking, however slowly the recording runs. The phones stay on their cradles. The evidence still carries the right names, date and count. The closing report supplies those details in text.

Eight of the fifteen leave somebody on a line. The Long Book does so unless the operator reads the name back. Their report stands alone, with no buttons and no time limit, until the player hangs up. The circuit keeps its hiss, or the rain at Vega's end, about eight decibels under the room of a moment before and moving by a decibel or two. Nothing else shows until the words have had time to be read, a second and a half and .22 s for each. The first press after half a second brings the rest at once and does nothing more. The buttons follow a second of silence, with *Main menu* first and *Retry last decision* last. A key that was skipping the scene cannot hang up, nor can the click that fetches the window back from behind another one. The [closing report test](../../tools/qa/sign_off.gd) covers every ending with keyboard, mouse and controller. The levels were measured at the mixer. Nobody has yet judged them on speakers in a quiet room.

Run `godot --headless --fixed-fps 60 --path game -s ../tools/qa/outros.gd`. The [fixture](../../tools/qa/outros.gd) creates saves through normal simulation actions, then lets the host apply the last command or stamp. It checks all fifteen films in the Extended source tree, the eight available in the standalone tree, the last voices and what answers them, actor and bolt state, and skipping. Two of the endings are also reached from behind every open view, with either receiver in the hand. It does not walk the routes. On a private display, omit `--headless` and append `-- --1080p --out=/absolute/path nine_minutes_lot relief_desk` for two representative frames. Keep those images out of public previews.

Quit turns one more page of the log, and the red line is stamped nine minutes ahead for the last time. The [page test](../../tools/qa/off_desk.gd) turns it by hand at sixty frames a second, with and without captions, speech and recordings, and tries every kind of button on it. A press closes the window. The keys for volume, printing and shifting do not. Four [real exits](../../tools/qa/leave.gd) run at wall speed, `-- pause`, `-- title`, `-- close` and `-- stuck`. They record the master bus until the process is gone. The last one stops the mixer in the middle of the bell. The [last decision](../../tools/qa/last_decision.gd) ends a night in each edition and lets a second process find it on the title. Nobody has yet heard the call on speakers.
