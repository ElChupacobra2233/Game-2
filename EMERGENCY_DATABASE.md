# Emergency database

**Puzzle spoilers.** Both modes share the first three calls. Times use the station's 24-hour clock. The [map](game/art/map.png), [directory](game/art/directory.png) and [register](game/art/archive.png) carry the player's evidence.

Before the first call, reach Ora at 6211. Her husband occupies the suite. File three spare rooms at the CRT. Including the suite reopens the count. The question about Amos becomes available after Ora mentions him. Filing is optional. The first red call displays both its received time and its future stamp.

If you heard Vega request beds, filing the count pairs the three rooms with the nine children on the CRT. Looking up the directory adds 2174. Call before 00:03 to hear about the boy with the rabbit while Cal is still loading. You can still catch him cleaning mustard off the wheel if you call back promptly after the emergency.

| Red line | Stamp | Evidence | Intervention and consequence |
| --- | --- | --- | --- |
| 00:03 · Bus 7 | 00:12 | Rail bell, double fire siren, apple packing. Cider is the only matching crossing. Quarry is closed. | Dial 2174. Warn Cal, name the crossing, then confirm the Ridge detour. An incorrect identification gets a correction. A marker puts that crossing first. Corroborated marks also allow a direct readback. For an escort, pin Cider on the map and call Vega on 155.7 by 00:10. He needs two minutes. A safe bus blocks the one-lane cut. A Quarry diversion leaves him on the low road until corrected. |
| 00:09 · Medic 3 | 00:18 | Room 6 at the Pine Rest needs oxygen. The map shows a six-minute pipe catwalk from Fire 2. Lenora, Ora and Cal can confirm foot access. | Dispatch Fire 2 at 154.3 by 00:12. If the Ridge is free, Lenora at 3103 can drive it in five minutes if sent by 00:13. A later bus diversion can defeat that plan. At 00:12 the East Ridge clinic van arrives. If necessary, authorize Ora on 6211 to open the motel to the clinic by 00:16:30. This takes the last beds from the children. |
| 00:18:30 · Old exchange | 00:27:30 | Ask Tess for the approach note. A wire is down below the meter. Mark the [exchange photograph](game/art/photo.png) at the orchard steps or truck-side windows. | Orchard route requires Vega by 00:23:30 or Fire 2 by 00:22:30. The truck side adds three minutes. A late detour spends the unit. Tess can report her arrival on the sidewalk between calls before the final stamp. Escorting Bus 7 commits Vega. Sending oxygen on foot commits Fire 2. If both are out, keep the breaker off through 00:27:30 to save Tess. Valley calls transfer to board 0009. |
| 00:28 · Dispatch, standalone | 00:37 | The caller's voice, the bolt, the glass, the 1965 report and the old test circuit after 00:03. | Looking through the glass is optional. Open the door, or request a readback if both historical clues were found, and the shift ends there. Hold the bolt or give no answer and it runs to the stamp. The CRT offers a seat until then. |

The journal logs the bell, siren and apple bins as their captions finish, including deliberate skips. A hang-up leaves unheard clues out. The CRT copy can supply the missing words. Until the diversion or the 00:09 call the CRT pairs those clues with the last marked crossing. The survey and its large-print road card distinguish the dam gate (E1), co-op (E2) and hopper (E4). For a direct readback, hear all three clues, consult either map, mark a crossing and check a local detail with Cal, Tess on 154.3 or Vega on 155.7. Every crossing allows the same readback. Cal can disagree and the detour always takes a separate order. The last pin also goes to Vega if sent. A misplaced pin elicits a correction and leaves the cruiser available.

Medic 3 always shows the departure cutoff, even on battery. The journal adds Room 6 when Lenora or Ora describes the oxygen problem. Asking Ora about her husband during the room count puts his name on the later dispatch. Tess identifies the exchange before the feed. Her approach note gives the meter hazard before the three-minute detour.

After diverting Seven, replay either Bus 7 recording to bring up Ridge access on the CRT until 00:08:40. Cal counts the children and spots lights. The air horn behind them is heard again on Medic 3’s blocked call. The access listing names Medic 3 only after the horn on Seven’s tape. The number 3103 is already on the duty screen. Dial 3103 and ask Lenora about room to pass. Her second line adds the pipe walk to the journal and the later Fire 2 order. The request leaves a tape beside Bus 7, so an early hang-up is recoverable. Neither the inquiry nor replay files an ambulance order. Standby still goes straight to the 00:09 call.

The crossing bell alone leaves the hazard unknown. Before Cal gives his account the dispatcher can report a road hazard, without the telephone naming a crossing. Once the sheriff’s last departure passes, Cal no longer claims to have just left school. An escort revises the forecast immediately. Until Vega reaches him, the bus stays on the low road and Lenora cannot report seeing it on the Ridge.

The outside line can take only one call. If Ora is already speaking when the clinic arrives, she continues into the request for beds. The bridge report goes onto the CRT. If somebody else is speaking, the phone rings for Ora as soon as the line is free, up to her cutoff. When the Ridge is clear, the CRT shows 3103 alongside 6211 until Lenora’s last departure, even on battery. An oxygen delivery in the last eight seconds shares the 00:18 report.

If you filed the count and saved the bus, the clinic order mentions the children’s rooms once Ora explains what she needs. After the bus has cleared Cider and an oxygen route is covered, the CRT adds a reminder to call Bus 7 from 00:12:20 until 00:17:30. Dial 2174 and ask about the children, or specifically about the boy if you heard Cal’s early call. If nobody has asked him by 00:13:15 he rings by himself. Cal’s account stays available on the same line through handover. After the first answer the option is labeled as a replay. When Cal is taking an urgent order, finish the dispatch first.

Hear the failed latch, Cal’s new head count and the boy with the rabbit’s memory of an open door. Hang up. During the callback interval the powered CRT can show Seven on hold at the west booth, and after 00:15:10 that line rings by itself, with the lamp over the booth lit. Check the west glass for the number, 0188. The optional call after diverting the bus preserves a voice from the overwritten emergency. It also works by memory, without the hold. Redial for the first call on request. The hold clears before the 00:18 report. The later lamp test still needs both observations, and a live rescue at the booth takes priority over the old recordings.

## Demo outcomes

| ID | Conditions |
| --- | --- |
| `relief` | Open the door. |
| `first_entry` | Obtain both clues, save everyone and request the first entry. |
| `roll_call` | Request the first entry after any death. |
| `low_water` | Hold after losing the bus. |
| `carbon` | Hold after saving the bus but losing Amos or Tess. |
| `no_carrier` | Hold after saving everyone while the valley was transferred. |
| `folding_chairs` | Hold after saving everyone with the clinic and keeping the tower online at transfer time. |
| `nine_minutes` | Hold after saving everyone with the tower online at transfer time and the motel still open to the children. |

## Extended shift

Use [the case file](game/campaign/cases.json) for exact predicates, victim counts, labels, departure times and unit commitments. The [clue transcripts](game/art/transcripts.json) include the six field binder sheets. The binder numbers work before control transfers. Until midnight, 0037 plays Kit’s line test. Times below show transmission followed by the immutable stamp. Keep a switch or cord in place until its stamp. A CRT line marked LATE has no remaining timely intervention. The next solvable call takes priority. OPEN records the irreversible decision to admit the visitor.

### Between calls

**Coat 582.** The extended shift opens with Kit’s repair ticket beside the hall clock. Before the self call, cut any combination of corners and detach the marked ticket. The large piece goes in the desk drawer. A duplicate arrives under the door when the dispatcher answers the visitor or misses that deadline. Collect it, take out the dry copy, then align both at a lit desk lamp or the window. A clean transcript and a button support the same comparison. During or after the desk proof at 02:53:45, use the drawer to keep the wet copy or leave it for relief. After the 03:25:45 warning stamp, file the original or reserve it for the other dispatcher at the drawer. To give Kit his copy, return to his coat in the hall. The six results leave the emergency outcomes intact.

Reopen the drawer to see which papers and brass fittings remain. A missing wet copy leaves the cut pattern on Form 97-B. Reading the old register before pinning Kit’s ticket can leave a handwritten line. The text view preserves the direction of the writing.

**Field handovers.** From 00:27:30 the CRT files each handover under its original time in Messages. Look for TAPE beside the speaker or use *Field handovers only* in a long inbox. Compare June’s first handover with the gate request at 02:18:30. She asks about Tess only if Tess died at the exchange. *Replay handover* plays the current chapter’s tape. Kit’s opening briefing stays on the desk cassette.

**Personal questions.** During a lull, choose *Mark a personal call* at the CRT to review open invitations, including those missed on standby. Mark a name for a reminder, then use the beige phone or radio to reach them. A new red call clears the reminder. Unasked questions stay on file while the caller remains available. Afterward, replay their answer under Messages. A partial conversation is marked PART until its last caption completes. Personal recordings include the topic so two calls to the same person remain distinct.

**Paired directions.** North and south at the Grange, both levers at the spur, both ways out of camp, the two coolers, stairs and lift at County and the two walking routes out of the last shelter all show the same time for a decision within each pair. A caller who objects does not set a crew in motion. Only an actual departure is entered as an ETA.

### 2 · The Water Rises

| Case | Time | Evidence and approach |
| --- | --- | --- |
| `grange` | 00:28:15 → 00:37:15 | Routes shows the kitchen north and fire west. Send Maris on 4170 through the south exit to the stock pens. Fire 2 takes six minutes. |
| `spur` | 00:34:50 → 00:43:50 | Camera 1 and Routes identify the truck and triangle lever. Ira on 6550 can put four runaway cars in the sand drag. Patrol or SPUR → SHERIFF also works. |
| `release` | 00:42:00 → 00:51:00 | June on 4820 explains Gates. MILL needs the freight stopped. NORTH wets the Ridge. SOUTH slows Fire 2 at Fir Bend. HOLD floods all three roads. A late freight intervention can revise both tapes. |
| `camp` | 00:49:15 → 00:58:15 | The map and Routes show the cemetery trail. Ask Bea on 4419 for the flower van in five minutes, or send Fire 2 in six if Ridge stays open. SOUTH adds a minute. NORTH or overflow cuts off the engine. Call Bea to replace a recalled engine. |
| `wren` | 00:54:45 → 01:03:45 | Ask Maris about the tree sign. The machine making “rocks” by room six is at the Pine Rest. Ora on 6211 can check behind it. The market has bagged ice. |

**Optional favor.** After saving the campers, hear Bea’s 01:01:20 call or replay BEA / MARKET from the CRT mailbox. Call Ira on 6550 before 02:02 and before the crew reaches high ground to keep Sol upstairs. After their arrival, Ira can still pass on the news until the stamp. That call leaves the earlier rescue intact. Bea’s second sentence supplies the journal entry. A dispatcher who already knows the message can relay it after pickup. The prompt lasts two minutes from the first complete hearing and returns at 01:49:30 if still needed. The call stays available in between. Ira then accounts for him on the later tape without needing a crew.

### 3 · Dead Air

| Case | Time | Evidence and approach |
| --- | --- | --- |
| `tower` | 01:04:15 → 01:13:15 | Use Camera 4 and Line Pairs. Lower lamp lit means DESK → TOWER. Both dark means DAM → TOWER. Lyle on 5036 can explain the fault. |
| `ward` | 01:10:50 → 01:19:50 | Lenora on 3103 can clear the rear stairs. Fire 2 can pump. June explains a third route using HOLD with mains on. |
| `party` | 01:16:55 → 01:25:55 | Lyle identifies the flood party line. Patch OLD → MEDIC or send Medic 3 to West Bench. Ansel is Lenora’s father. If he dies, she asks the desk to hold her calls. The line reopens with her 01:27:20 callback. |
| `sign` | 01:22:50 → 01:31:50 | Ask Bea what the store phone says. EAST → FIRE lets the crew talk Nell out. A free engine can drive if Ridge stayed open. |
| `carbon` | 01:29:20 → 01:38:20 | Route OLD → TAPE to preserve Ruth’s sworn testimony before it is filed as a test. |
| `masons` | 01:36:45 → 01:45:45 | Alice’s chair can go via a dry Ridge, a clear Grange, the motel clinic or a saved store. If all fail, have Lenora hold her above the drain with the selector on HOLD. |

**Optional lamp test.** With the correct lead on TOWER, press its TEST button. Check the north window behind the desk for two white lamps. Press the same TEST button again. The ridge lamps go dark, but an identical pair appears over the empty west booth. Look through the west window for the number. Dial 0188 before 02:00 to extinguish the lamps. The trace will remind the dispatcher of the number when Mari calls. No rescue depends on having seen the test.

**Optional recording.** Once the carbon case closes, match Glen’s request for the time to Jean Parr’s 00:46 reply on the cassette deck. The CRT keeps the reply under “Six names on one slip.” Ask Lyle on 5036 whether a bus could turn at Fir Bend. This discovery cannot restore a lost sworn recording.

### 4 · The Other Dispatcher

| Case | Time | Evidence and approach |
| --- | --- | --- |
| `badge` | 01:46:15 → 01:55:15 | The relief procedure uses the first register entry. Dial 0037, then challenge the second dispatcher with Vega on 155.7. Alternatively, DESK → TAPE and have him sign the recall. |
| `gravel` | 01:53:00 → 02:02:00 | Ira can lead Sol behind the bins. The spur needs stopped cars and a dry mill road. Patrol can escort. Bea’s earlier message gives him a reason to stay upstairs. |
| `booth` | 02:00:00 → 02:09:00 | Get the booth number from the west window or Lyle. Dial 0188 and release Mari. Alternatively ask Lyle to hold the splice and patch OLD → SHUNT. |
| `ident` | 02:07:00 → 02:16:00 | Call 4170. If Ora found Wren, choose **Have Ora identify the bag** to leave TAPE free. Asking what only her bag would show gives a hint. For the other route patch GRANGE → TAPE, ask Maris for two taps and play both returns on 4170 or the CRT. The kitchen answers after 0.25 seconds. The stockyard echoes it after 1.15 seconds. Send Maris to the kitchen and hold the cord through 02:16. |
| `register` | 02:13:40 → 02:22:40 | Dial 0037. Read Exhibit C and patch OLD → TAPE. If Maris is identifying Wren by voice, leave GRANGE on tape through 02:16 first. The CRT can wait for her report. A saved sworn tape plus Lyle’s witness order can replace the exhibit and cord. |
| `return` | 02:18:30 → 02:27:30 | Ask A and B on 4820 what they wore. The yellow slicker conflicts with June’s 00:27:30 handover. Replay it at the CRT. Put B through to Dean and set HOLD. The selector can be set before or after the order. The independent brake takes 90 seconds with mains on. |

### 5 · Nine Minutes

| Case | Time | Evidence and approach |
| --- | --- | --- |
| `self` | 02:28:15 → 02:37:15 | Keep the bolt on or challenge the visitor with the test code or both original clues. Until the first look through the glass, a closed door gives the cold cup recording. Opening the door creates a second feed. Silence forfeits the verified handoff. |
| `lights` | 02:34:20 → 02:43:20 | Kit reports a shock at the dispatcher’s own address. His call takes priority while the bolt is undecided. Switch the mains off. If the visitor is inside, also patch DESK → SHUNT. Recover a missed instruction from the West Bench tape or Lyle on 5036. |
| `rescue` | 02:41:00 → 02:50:00 | A surviving Cal can drive across a dry Ridge. Quinn can help from the west bank if saved. Otherwise the packing crew can reach the wall phone. Patch SPUR → SHERIFF. |
| `hush` | 02:47:00 → 02:56:00 | The horn was removed decades ago. A surviving Tess can countermand the call on 154.3. Otherwise isolate OLD → SHUNT. |
| `copy` | 02:53:45 → 03:02:45 | DESK → TAPE and the relief code or a successful door readback prove who worked the shift. |

### 6 · The Last Call

| Case | Time | Evidence and approach |
| --- | --- | --- |
| `slope` | 03:03:15 → 03:12:15 | Ask June which road stayed clear. NORTH requires dry Ridge, MILL needs stopped cars, SOUTH requires saved campers. If all failed, give Ira three minutes to empty the yard for MILL. |
| `roll` | 03:10:05 → 03:19:05 | Maris can walk four residents up the highway in six minutes. A saved bus or market convoy can take them. GRANGE → FIRE reaches a high truck. If Ansel and Dean survived, ask Lenora about her family on 3103 after 02:27:30 and before 03:10:05. Finish her offer or replay it in Messages. Send Dean’s lift van on 3103 by 03:16:35. Medic 3 must be free. |
| `warning` | 03:16:45 → 03:25:45 | Recheck Camera 4. Apply the tower test or accept OLD → TOWER, which leaves the line in the Operator’s hands. The CRT can hold a working warning through the stamp. |
| `last` | 03:23:00 → 03:32:00 | If DESK or OLD is carrying the siren, Lyle on 5036 asks you to leave that cord until 03:25:45. DAM leaves both free immediately. Consult Relief. Keep mains on, DESK → TAPE and OLD → SHUNT for a county record. Reverse these cords to stay on duty. OLD carrying the warning with six recovered names can open a party line. |

### Open lines

An order that sends off the person on the telephone can leave the line open. Stay until they are back and they trust the desk one point more, exactly as if a case of theirs had come right. Hanging up costs nothing, and no rescue depends on it. The ten orders are the south exit, the cemetery trail, the machine at room 6, the steps behind the bins, the freight yard, the booth on Mari’s sleeve, Seven to the packing road, the yard cleared for MILL, the Mountain Highway and the last four. Cal leaves the first line open as well, after the warning about Cider Bridge.

From 02:16:00, with Wren identified, call Maris on 4170. If you have heard her report on the CRT, or ask her about the other line, *Stay on the other line* is on the panel until 02:28:00, once in the night. Hold still for five seconds. It never ends by itself.

## Campaign endings

The first matching rule wins. During the final overlap, the tape projects the consequences of the current siren feed as well as the live positions of DESK and OLD. The CRT shows those two cords once the caller has been heard. A working circuit alone cannot promise a handover if earlier losses or a forged signature prevent it. Evidence counts the original register, verified code, sworn carbon tape, restored six names and authenticated desk recording. A protected valley requires both the lower bank and the shelter saved. The count of losses uses the case weights, including ten for Bus 7. A disputed child handoff costs proof of identity without declaring a child dead.

| ID | Conditions and consequence |
| --- | --- |
| `low_count` | At least fifteen losses, or both the lower bank and shelter lost. The county count no longer matches the lights. |
| `relief` | Visitor admitted without desk proof. The other dispatcher signs for the shift. |
| `staffed` | Protected valley, reverse cords and at least two evidence items. The dispatcher remains on the line. |
| `chorus` | OLD carried the warning and the six names survive. Every house gets a second number. |
| `long_book` | Protected valley, warning sent, county circuit live. Hold the door or use the readback, recover Wren, restore the six names and authenticate the desk with at least four evidence items and at most two losses. The missing page returns. After the warning stamp, finish the safe final forecast to unlock **Read a name back to Ruth at 03:32** on the CRT. This commits the remaining time to Ruth. Finishing any version and filing without a reply gives a different exchange. Leaving the line alone or hanging up before finishing any version counts as unattended. |
| `county_line` | Protected valley, warning sent and live county circuit without the full record. The dispatcher keeps the carbon. |
| `county_line` or `relief` | In remaining cases with a shelter rescue or successful warning, proof of the live desk decides who goes home. |
| `lost_station` | Remaining paths. A washed-out road still takes calls. |

## Authoring

The [opening](game/sim/lines.json) and [extended script](game/campaign/lines.json) use ordered takes. Preserve stable `scene_index` keys. Each take has `speaker` and `text`. A blank speaker needs a bracketed caption and matched `cue`. Campaign takes may specify delivery and channel. Regenerate edited audio with the tools in `tools/audio`.

Add a case with a unique `id` and start `at`, in seconds from shift start. Chapter bounds must contain its stamp 540 seconds later. List physical evidence in `proof`. Supply both future tapes, a post-stamp report and a failed report when appropriate. Each `rules` row is a sufficient route. Every predicate on that row must hold. `versions` evaluates in order before the default prediction. A negated term starts with `!`. Reference earlier cases only. The final call alone can use `ending` conditions in its tape variants. Those read the same ruling as the coda.

Each ordinary warning in chapters 2–6 includes a `lead` with a fallback number or radio channel in `via`. Set `after` to the caption ID that establishes the danger in each relevant version. Until that sentence finishes, the desk gives the source, stamp or callback. Listening never gates a dispatch action. The visitor, junction and final handover have their own prompts.

The stamp files `won` or `lost` in the journal. For a result with more than one explanation, add `ledger` rows using the same conditions in `when` and the replacement text in `entry`. The first match wins and changes only the journal. The front door records a readback, a held bolt, an admission or no reply. The junction records which feed remained live.

A choice uses `via` for the number or frequency, `ask` for repeatable questions, `needs` for prerequisites and `eta` for travel. The normal `voice` can request the missing evidence. Set `confirmed_voice` to acknowledge an already working test or recording when the new order completes the route. An assigned `unit` also needs `busy` seconds after arrival. Always include a route without a responder. Use [callbacks](game/campaign/callbacks.json) for optional ordinary calls with a final unconditional variant. [Personal questions](game/campaign/checkins.json) unlock after a case commits. At a number or channel awaiting dispatch, defer unrelated stories. List a live case in `during` only if the answer gives useful evidence on that line. The first matching answer can depend on earned trust and past decisions. Store that exact answer in the CRT mailbox.

Run the checks in [Timeline rules](TIMELINE_RULES.md) and add public action sequences for new lines. An unreachable scene, invalid predicate or missing clue fails authoring checks. Verify rendered takes and subtitle timing separately with the audio tools.
