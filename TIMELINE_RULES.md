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

The first four minutes of real time cover sixteen minutes on the desk clock. Without standby or pauses, the standalone warning arrives at 29 minutes and the extended shift ends at 3 hours 33 minutes. A bolt held from the desk brings the standalone stamp at about 31 minutes. Watching the door the whole time brings it a minute later. Reading or telephoning until the end brings it at 38. Those figures are arithmetic. Human completion times and the amount of time players spend on standby are unmeasured. Sitting still between two calls shortens all of them. In the test host, with every action taken at once, nobody speaking, everybody who rings back cut off at the first burst and somebody sitting still for the rest, the standalone warning arrives after about eight minutes and the extended shift ends after an hour and twenty. Letting them ring adds a minute and a half. Nobody plays that fast.

## Commit and replay

1. Each red call transmits exactly 540 seconds before its stamp. Answering late consumes part of the window. Replaying never resets it. A new forecast clears an open skip confirmation.
2. Commands immediately recalculate every affected active recording. Fir Bend hears the projected spill before it hits the road. The last caller can hear the OLD carrier before its warning stamp. Forecasts include any pending siren losses once. The actual end applies the same rules to committed results. Each distinct version remains on the CRT. A deadline fixes the result permanently in that save. Ordinary callbacks preserve the take chosen when the message arrived, including messages passed over on standby.
3. The oldest unread active emergency rings first. An occupied red receiver shows CALL WAITING in the bell area and leaves the current conversation alone. Hang up to hear the next ring. The stamp stays fixed while the player holds the line. Beige messages ring briefly when work permits and stay in the CRT mailbox. The game may progress even if nobody answers.
4. A unit must be free and able to arrive by the stamp. Arrival on the stamped second succeeds. The phone, radio and terminal retire a last departure on the first frame after its cutoff, even if the displayed second has not changed. An on-time order restored on the exact frame remains valid. Actions after the stamp cannot reverse the outcome. An exchange unit approaching from the truck side must detour around a fallen wire. The desk can still send a late unit with an explicit breaker warning. A late arrival cannot change Tess’s fate. In the extended shift unit availability includes time on scene. Changing the first crest can reroute Fire 2 after it departs for Fir Bend. A flooded Ridge cancels a cross-river run. The engine takes as long to reach base as it spent outbound. The dispatcher can arrange a local van even before the engine has returned.
5. The selector sends one channel at a time. The first crest fixes the wet approach. A missed spill affects all three. The river gauge falls after the 03:12:15 crest. The dam staff measures reservoir head separately. A switchboard source takes at most one destination. Reusing a destination displaces its old lead. Controls held at the stamp count, even if they were set before the call. If Maris verifies Wren by voice, GRANGE needs TAPE through 02:16. A siren carried by DESK or OLD needs that lead through 03:25:45. In either overlap, the desk can wait for the first stamp before transferring the cord. Deliberately taking a live lead still changes the forecast.
6. The breaker can prevent a shock and restoring power can put it back. A dark feed at 00:27:30 transfers valley calls to 0009. Local radio and field control stay on battery. Camera 4 latches the fault at the start of each tower incident. Its lower lamp selects the available supply.
7. A single knock occurs three simulation seconds after the first complete whisper or Skip. Hanging up leaves an eight-second fallback from pickup. Restarting an unfinished sentence on the CRT or from a save can extend the fallback to at most sixteen seconds after pickup. Once the line finishes, replays cannot delay the knock. In the extended shift the door choice locks, the phone stays live and an admitted visitor can energize a second feed.
8. Standby pauses at each stamped report, at urgent telephone requests and at both ends of a ring. In the opening a wait of a minute or more leaves one row in the log, written at 40% of the way by whoever kept the desk meanwhile. There are three of them. Each appears once, and only if the person it names could have called. A waiting call takes priority over spoken results. Each committed report is replayable from the CRT. Unresolved work needs confirmation. During the final overlap a ready warning lets the desk hold through 03:25:45 while leaving the last call open. Keep the warning lead connected until that boundary. The remaining 375 seconds are for repatching.
9. The Grange monitor follows Bus 7. A county rescue takes five minutes each way with forty-five seconds to board. The schoolchildren stay checked in on the east bank. The SPUR camera waits until the actual arrival of a crew or completion of a live connection. A valid order can revise the recording sooner. The camera waterline and the road display share the same flood state.
10. The optional wet claim ticket is issued at the door reply, or the self-call deadline when nobody answers. Its OUT stamp is exactly 540 seconds later. The IN time and corner cuts belong to the original dry ticket. The wet copy cannot be created by cutting a ticket after the self call.
11. The northern test lamps need the correct TOWER feed. Disconnecting it before observing and clearing the test resets the sequence. The western answer persists without power until the observed booth is dialed or the 02:00 emergency begins. The number enters the record only on inspection.
12. Personal invitations reach the CRT at `file_at` or at the start of the suggestion window. Standby preserves them. The desk can list a number quietly before it suggests making the call. A new forecast clears the selected reminder. Asking the question retires the invitation and stores the answer in Messages. Interrupted first playbacks stay marked PART until their last caption finishes or the player skips that caption. A repeat cannot mark a complete recording partial again. Bea’s request enters the journal only when heard while it can still be delivered. A player returning to a known route can still pass the message on immediately after pickup.
13. Automatic decision checkpoints precede answering each red call. Loading a save restores its own contacts, orders, evidence, tape history and previous decisions. Campaign and standalone saves use separate slots.
14. Answering records a pickup. Hearing a sentence adds its evidence separately. A skip of a visible caption counts as read. A dropped receiver clears unheard words. Restoring during speech repeats the sentence, with no extra deadline time. Live orders, blocked roads, rescue costs and travel cutoffs remain available regardless of pickup or playback.

## Recording and recovery boundaries

* The first transmitted take stays the reference. Returning to that take removes the revision label. The other copies remain available. Only a delivered final line, including a deliberate caption skip, counts toward comparing two distinct takes from the same incident.
* The first three urgent ring bursts stay intact on a covered red call. A slower reminder follows only while the case remains protected. The line and lamp are still live. A new transmission, lost coverage or restore restarts the bell pattern. Somebody who rings back never slows down like that. He gives up instead. The desk advertises a wait only when that command is available.
* GRANGE must remain on TAPE through the child’s stamp for the voice route. The two taps share a clock. Hearing the return files the time difference. Reviewing the wedding handover never operates the selector. A completed Cider Bridge, Hydro or Grange comparison cannot move a deadline.
* The desk has separate automatic, manual and retry slots for each edition. Continue checks each slot in this edition, falling back to its backup when needed. The most recent write wins, even when the operator deliberately returns to an earlier branch. For older saves without write order, a valid primary auto wins. Without one, ties go to the furthest surviving moment. A loaded manual keeps its own valid embedded retry point. Replacing a shift stages the new pair, journals the old filenames and reads back the installed files before committing. Recovery replays an interrupted rollback. Settings and case files lie outside that transaction.
* A night that has ended can no longer be saved. In the first frame of its ending the newest progress of that edition becomes the automatic save once more, marked as over and carrying the retry point of the end card. The title then offers a new shift first and, in the place of Continue, Last decision, which loads that retry point. Without one the item is left out. The next save of the edition clears the mark. A mark that is not a boolean counts as none. Behind a damaged marked file lies the last autosave of the live night, and Continue loads that as before.
* An incoming chapter checkpoint preserves just that handover, including the sentence about Tess when appropriate. An ordinary save owns its own queue. Reconstructing an older clean handover never restarts an earlier conversation or reissues an order.
* A prepared night can close with every rescue intact even if the final call goes unanswered. The status of Ruth’s reply changes the last exchange. Only hearing the safe forecast and keeping the Long Book available after the warning stamp permits reading the name back.

## Calls that ring back

The message and the beep for the changed tape of Bus 7 stay, because they teach her to compare. No later rescue in the first chapter of either edition is announced. The log has a row and the CRT has the revised take. A while later the people themselves ring. [ring_back.gd](game/sim/ring_back.gd) holds the rules.

| Caller | Set | First second | Last second |
| --- | --- | --- | --- |
| Medic 3, Tess | Red | 11 s after the order that makes the tape safe, 5 s after a cut breaker | 59.5 s before the stamp |
| Cal, 2174, with Bus 7 and Medic 3 safe | Beige | 00:13:15, or 40 s after that is so | 00:15:20 |
| Cal at the west booth, 0188, with the evidence for the hold | Beige | 00:15:10, or 100 s after Cal’s last word about the door | 00:16:45 |
| The old exchange, 0009, with Bus 7 lost and Medic 3 safe | Beige | 00:13:40, or 40 s after that is so | 00:16:45 |

Each of them rings once, for 39.5 s, which is seven bursts on either set. Lifting the receiver plays what they have to say. The task line never asks for it, and a bell that nobody answers leaves `RED   /   MEDIC 3   /   no answer` or `LINE 1   /   2174   /   no answer` in the log. The words stay on the CRT or behind the number as before. Whatever she has already asked for or played by herself does not ring any more.

A bell waits until every open case is covered, both receivers are down, no unread forecast is on the red line and the room has been quiet for three seconds. It keeps 60 s from the end of the last one, 45 s from the window warning, 20 s before and 30 s after an arrival or the bus report, and stays clear of the number that the idle pair repeats. Whatever is in the way puts it off in steps of six seconds. If its last second goes by meanwhile it does not come. The lamp over the west booth burns while that line rings and as long as she is on it. Nobody stands there.

`state.rings` keeps the second in which each bell starts. Once nobody rings any more it keeps the second of that below zero. Both ends are moments for `tick` and for `next_moment`, so steps of any size give the same night, a wait at the terminal stops there and a running clock is back in its beat before. A save made during a ring goes on with it, on the same beat. Anything except finite numbers is refused. A save from before this rule plans only what may still ring.

If a rescue comes undone the ring stops, and the message and the beep are back. The next rescue may ring again.

Vega’s car sets out along the frontage 32 s after the order, but never before ten seconds have passed since Tess stopped ringing or was picked up. It always starts at the end of the road, or it does not come. For the twenty seconds of its drive nothing in the room makes a sound of its own. The drawer, the payroll clock, Fitch’s message and the small noises of the building wait until it is gone.

The clinic van reaches the Pine Rest at 00:12:12, twelve seconds behind the stamp of Bus 7, so that what Vega has just seen in the river has the room to itself. The task line, the CRT and Ora's bell all wait for it, and a wait at the CRT stops for both. In between, the task line only drops the walk, for which it is too late. With Ora already on the line nobody rings: Vega's report goes onto the CRT and she comes to the beds by herself.

From chapter two on nobody rings back. A case that comes right makes no sound and brings no message. A beep there means only that somebody is in danger, still or again. She can ask the terminal, which marks the case and offers the revised take, and the task line names the report until which the settings count. The spillway selector clicks when it is set.

## Open lines

Whoever goes off to do what the desk said, and was the one on the telephone, leaves it off the hook. [stay.gd](game/incidents/stay.gd) holds what happens at the desk, [stayed.gd](game/sim/stayed.gd) what is kept of it and [open_lines.gd](game/campaign/open_lines.gd) the calls of the extended shift. The last column is measured in the running game with somebody who sits still, from the fold of the panel until her own receiver is down.

| Line | After | Seconds of the night | At her ear |
| --- | --- | ---: | ---: |
| Cal, 2174 | The warning about Cider Bridge, until Medic 3 rings | 337 | 55 s |
| Cal, 2174 | Any call before 00:12:00, until he has hung up | 180 from 00:09:00 | 68 s |
| Maris, 4170 | South exit | 60 | 51 s |
| Bea, 4419 | Up the trail | 300 | 58 s |
| Ora, 6211 | Behind the ice machine | 45 | 40 s |
| Ira, 6550 | Up the bank, or out to the spur | 180 or 90 | 57 or 54 s |
| Mari, 0188 | The sleeve | 20 | 19 s |
| Cal, 2174 | Back for the road crew | 300 | 68 s |
| Ira, 6550 | Off the slope | 180 | 57 s |
| Maris, 4170 | The walk | 360 | 67 s |
| Cal, 2174 | The last run | 180 | 60 s |
| The other line, 4170 | 02:16:00 to 02:28:00, once Maris has asked for it on the tape or been asked about it | | Until she puts it down |

The yard man at the spur stands on a catwalk, Lenora keeps hers in her hand on the stairs, and Maris never sets down either receiver while she has two callers. Those three keep their panel.

Whoever has been told in this call where to go lays the receiver down 0.8 s after the last word, and no hand on the panel holds him back. Only a question that could still help somebody else does, such as the ambulance behind Bus 7. His passenger list can wait. A driver who was rung up again gives her more time: 7 s after a mere greeting, 3.5 s while a question is left, and any touch starts it again. Skip ends the sentence and nothing else. Nobody folds a panel for less than twelve seconds, eight in the booth. After that everything is as with the red receiver up: the cord, the walk, the key at the bottom of the screen. For 0.6 s a press that was meant for the panel does not hang up.

What she hears takes real seconds, however fast the night goes by. Only the return and the stamp belong to the clock. They are back at the second of their arrival, take between two and eleven seconds to hang up, and after two seconds of a dead line her own receiver goes down. An order that is lost, or given to somebody else, leaves the line open on an empty room. Hanging up is Use or Escape at any time, and the red bell does not take the receiver out of her hand.

Bus 7 is different, because its tape has a stamp. The rain under the tyres has gone when the bell starts at exactly 00:12:00. On the low road `bus_river` plays once more on the line in the same order and at the same length, and after that the line is empty. Neither waits for a panel or for the end of a question. A red phone that has been ringing all the while strikes no burst from 2.6 s before that bell until it has gone by. A notice that falls into the end of a call is shown when it is over. The changed tape of Bus 7 is announced when she has put the receiver down, unless the red phone or he was quicker. The log has it at once, and the task line comes back to it.

His first call has no end of its own, because the phone for Medic 3 cuts it short. Four things happen in its first fifty seconds: the telephone on the dash, the count after 18 s, the stop with the open door between 27 and 41 s, and the second count after 48 s. Every other call with him leaves room for one thing between its beginning and the bell. Nothing begins that might still be going on when the bell comes, even if the night hurries from there on, and nothing is told twice.

The red phone only takes her own receiver down. The other one still lies where it was laid, so whoever lifts the beige phone afterwards has the same line again, with no dial tone and with everything on it that has not happened yet. One press ends it, and the next lift has a tone, even if the red phone is still ringing. A line is gone once the other end has come back to it, or once she has answered another call on that set. The other line at the Grange is kept up until 02:28:00.

Whoever has put it down and dials the same number again gets a busy line until they are back, with nothing to ask on the panel. Cal has the telephone beside him and answers. Whoever hung up before the receiver was laid down has been quicker than their boots and is answered as well.

`haste` in stay.gd is the reason given to `_pace` meanwhile: what remains until eight seconds before the next ring, the change of the hour or the return, divided by 38 s and limited to 15×. It starts four seconds after the last word or bell, gathers speed for three, and is not worth it for less than twenty seconds of the night. She may turn round and walk as far as the cord reaches without stopping it. *Time passes while you sit still* turns this off as well. No sound ever runs faster.

`next_for_listener` names what can still reach her: the red bell and the change of the hour. Stamps, arrivals and messages only go on file while she holds a line, and the director brings nobody.

`state.held` has an entry for each call: since when she has been listening, for how long altogether, who put it down and when, and what she has heard. A save from the middle of a call comes back with the line held and tells nothing twice. A file for the moment before a call has every receiver on its hook. Anything damaged is refused, and a save without the field has stayed with nobody. `state.away` in the extended shift is the order that is on its way. An unknown one counts as none.

Somebody who comes back and finds her there trusts the desk one point more, where the extended shift has trust for that person. The second sheet of the closing report, under tonight's names, gives up to four lines to these calls, by name and in the order of the night. Less than eight seconds are only a slow hand. Whoever was put down for no reason is mentioned after a minute, with the minutes. Whoever she found on the line again and put down is mentioned with the time.

The gutter outside her window knocks once in the night, in the first call that lasts longer than 25 s, and half a second later on the line. Where a call has enough to tell already, it takes the place of something that can be missed. The booth, the slope and every call with somebody on Bus 7 leave it out, and so does the walk, because those captions tell one story.

On the other line somebody breathes, four breaths in turn that never change. It is one second behind her. If she has not touched anything for four seconds it stops, and one second after she moves it goes on. Whoever has not moved since she took the line hears three breaths first. It is on the panel once in a night.

## Names on the clipboard

A stamp puts whoever the case was about on the leaf under the duty form, with the time: a tick for the living, nothing for the lost. [tally.gd](game/sim/tally.gd) holds the rules and takes the names from the victims of the cases. The leaf shows the last eight. A row is only written while the clipboard is out of view, and waits for that as long as it has to. A search that closes without the person gets a question mark and takes no line.

`state.struck` keeps how much of an open name the red line covers, from 0 to 1. It only grows. `state.penned` keeps how many rows are on the leaf. In the log the line follows the button: half a second covers a third of it and a whole name takes about 1.1 s. With *Hold buttons down* switched off, one press starts the line and the next one stops it. Inspecting closely and the lower viewpoint follow the same option.

A name that is still open rings the beige set nine minutes after its stamp, to the second, for one burst and from the number that person had. Bus 7 is due at 00:21:00 and Medic 3 at 00:27:00. The exchange would only be due after the last call of the short shift, so it never rings there. Lifted within eight seconds the line is open and ticks until the receiver goes down. Otherwise the log and the messages keep the number and `No message.` A line that is finished in the last second before the bell still stops it. Half a line does not, and crossing the name out afterwards changes only the page.

The bell gives way to every voice and every other bell. It does not wait for the board: somebody else may be in danger while it rings, but nobody rings into the last minute they have. Both receivers have to be down, and it keeps 60 s from the last ring of any kind, 45 s from the window warning, 20 s before and 30 s after a call, a stamp or an arrival. Three minutes after its second it stops looking and goes straight to the messages, under the second it was due. Three bells and three such rows are the most for one night, and none comes in the nine minutes after the last call. `state.knells` keeps the second in which each number rings, or how that came out. The start, the end and a row without a bell are moments for `tick` and for `next_moment`. A save from before this rule has its names on the leaf at once and never rings for what is long past. Damaged values are clamped or dropped.

## Optional encounters

The window warning plays at most once per shift. The player must listen to an open red receiver for 2.2 seconds or choose a revised take and leave room after it ends. A player who keeps watching the sedan hears nothing. Selecting an earlier copy cancels any pending warning, even during the pause after the last word. A later deliberate return to the revision can still earn it. The shift must have recorded the rescue of Bus 7, Vega must be back at base and the local board must have power and a live carrier. A dispatch, a signal test, a waiting call or a transfer to 0009 excludes it. The window cue stays out of the first 195 seconds of the bus case and avoids Cal’s confirmation and the medical crew’s actual arrival. No wet step fires at a fixed time. Chapter two also protects a moving evacuation and an unsafe rail crossing. Looking up during the warning or in the next two seconds sends light across the ceiling. Looking away sends it across the papers. Skipping the sentence preserves that choice. Losing the connection or opening the breaker abandons it. Neither response moves a patrol or changes a rescue.

A knock due before the stamp gives the player a live door choice. In the standalone chapter an open door or a readback ends the shift at once. A held bolt or no answer ends it at 00:37:00. In the extended shift an answer begun before 02:37:15 can finish on either side of that stamp, including after a save and reload. A knock due at or after the stamp still sounds three seconds after the last word or Skip. The caption identifies the door. The plate stays quiet, the lock holds and the next dispatch stays in front of the player. The overdue knock takes precedence over any simultaneous return of equipment sounds. A dropped line loses its eight-second fallback at the stamp. Playing the archive afterward cannot bring anyone to the door. Older saves can recover a sentence still on the red handset. A late knock already played in an older save remains in the past without creating a visitor on the next look.

The extended self call transmits at 02:28:15. At 02:37:15 the result locks, even if the player answered late. Holding the bolt or asking for the readback without looking records the cold cup. Looking before the stamp quietly files that take and substitutes the glass. A later look can move the mug. It cannot change a stamped recording. Neither take counts as evidence.

A clear line can return two to four earlier equipment sounds with their actual spacing. The save retains only known equipment names and shift times for this cue. It never stores recordings, typed text or numbers dialed. Admitting the visitor puts the return at the chair. A held bolt, a successful readback and an unanswered door leave it outside. No source or an occupied channel means a permanent miss. Standby passes directly to the report. A live shift files the report immediately on the CRT and leaves eight seconds before its automatic playback. If a late knock is still due or started less than three seconds ago, the report stays on the CRT. Listening manually cancels the automatic take.

## The last nine minutes

This applies to the standalone chapter. Keeping the bolt on marks `door_hold`, closes the panel and leaves the desk in use until 00:37:00. Twenty seconds without an answer start the same wait. An answer given after that does not start it again.

Apart from the jumps on the terminal, `_pace` in [main.gd](game/main.gd) is the only place that turns seconds in the room into seconds of the shift. The usual rate is 4× before 00:03 and 1× after it. A scene may add one reason to hurry, with a rate, a delay, a ramp and a time that must not be passed. When the reason ends or has to start over, the clock is back at its usual rate within a quarter of a second. A hurried frame never moves the shift by more than 0.35 s, which limits a room drawn at 30 frames to 10.5×. Add further reasons there and nowhere else.

During the wait the rate is what remains until 00:36:40 divided by 75 s, limited to 7×. It needs the work aisle and her back to the hall. Anywhere else, and with her eyes on the door, the divisor is 130 s, and the clock keeps the speed of the room until her eyes have rested for eight seconds and nobody is coming or going behind the glass. An open panel, the beige receiver or anybody speaking holds the clock at the speed of the room. The red receiver does not, because after the last call it is an open line, and neither do the window, the lens in the door and the two answers beside it. The clock also keeps that speed for three seconds after every sound and from 00:36:40 on. Held at 00:28:11, the wait takes about 110 seconds at the desk and three minutes in front of the door.

| When | Heard at the desk | Seen at the door |
| --- | --- | --- |
| 27% of the way to 00:36:40 | The handle turns, the bolt holds | A shape and a palm for as long as she looks |
| 58% | A wet step in the hall | Nobody. Prints lead from the bolted door to the chair |
| 87% | A breath | The same |
| 00:36:52.5 | The storm stops | The shape and the palm again, above the prints |
| 00:36:56.4 | The line from the red phone, through the door | The same. One flash without thunder if she is looking |
| 00:37:00 | The report | Nobody |

The first three keep at least twelve seconds of the room between them. Each waits until the door has been out of view for a second and the desk is quiet. One that finds no such moment before the next is due does not come. `unseen` in [last_nine.gd](game/incidents/last_nine.gd) decides this for the figure, the handle and the prints alike: their whole bounds must lie outside one plane of the view. With the hall in front of her and the door behind, a visitor needs time to reach the glass, because a shadow crosses the floor she can see. No caption or task mentions the figure or the prints. A task that is still on the screen steps aside while she looks at the figure.

Eyes that never leave the door keep all three from happening. When the time of one passes and she has watched the glass for four seconds, some breath settles on its dry side and leaves again: beside the bolt in place of the handle, at the height of her own mouth in place of the others. It makes no sound and has no caption. Behind the palm somebody breathes as well, for as long as she looks. The last line mists the glass over once more, and what is left of that is drying beside the bolt when the closing scene begins there. [breath.gd](game/incidents/breath.gd) holds the rhythm.

The figure in the lot belongs to both editions. It appears once, from the first ring until the voice has finished. Hanging up, the window view, a loss of power or ninety seconds end it as well.

A save keeps the next sound, the moment at the glass, the answer and the spent flash. Damaged values start the wait again. A shift saved before this rule loads with a dry floor and the bolt still to be answered. After a load, a whisper that can no longer finish before the stamp stays silent. The stamp itself cuts off any tape, call or radio that is still playing, so that the closing scene never waits for it.

## Sitting still

While nobody is in danger the night passes by itself for a dispatcher who sits still. After six seconds without a touch the clock on the wall gathers speed for three seconds, up to 15×. Nothing else shows it. Rain, steam, music, voices and the sway of a cord keep a time of their own. The second hand sweeps instead of beating, a turning lamp holds steady, and the tube and the gauges follow by the minute. The prompt and the dot in the middle of the picture fade once the clock runs, and the first touch brings them back.

`haste` in [vigil.gd](game/incidents/vigil.gd) is the reason given to `_pace`. Its rate is what remains until eight seconds before the next moment, divided by two seconds. The clock therefore slows down by itself and passes the last eight seconds at its usual rate. It does not set off when less than twenty seconds are left before that point, nor in the first four seconds after a moment that came without a word. `next_moment` in [shift.gd](game/sim/shift.gd), [campaign.gd](game/campaign/campaign.gd) and [director.gd](game/director.gd) names that moment: a call, a deadline, an arrival, somebody who rings back or gives up, a creak in the mast, a message from Fitch, a number dialled back, the patrol car, an offer on the task line. Anything that happens by itself has to be in one of those lists, or the clock runs into it at full speed.

It needs the chair, the desk in front of her and `at_rest`: every open case covered and nothing left to decide. An open panel, a lifted receiver, a ring, a voice, a notice, a film on the door monitor, a test of the door plate in progress or the silence of the storm hold it off. An optional offer that nobody takes up can still run out, as it does on standby, but it comes and goes at the usual rate. A new task stays up for its ten seconds first. The last forecast of the extended shift always keeps its nine minutes. Any key, any button, a stick beyond its dead zone or a turn of the head brings the usual rate back, and the six seconds start over. *Time passes while you sit still* under Accessibility turns it off.

Whoever is on her feet when the task line says so finds the key for the chair written below it.

Three times the clock slows down for a moment that is not there: after 00:23:40 in the standalone chapter, in chapter three and in chapter five. `memory.vigil` keeps the ones that are spent. The rest of the clock cannot tell them from a call. The first ends with the payroll clock striking down the hall. It has saved its second stamp for that, for as long as the dispatcher sits still, and prints after nine quiet seconds as soon as she does not. If the card is stamped already, nothing comes. The second is a strike without a stamp. The third is nothing at all. Whoever moves before the clock begins to slow down is told another time.

## Nobody at the desk

With nobody in danger, a dispatcher on her feet hears somebody else’s work at the desk behind her. [stand_in.gd](game/incidents/stand_in.gd) has ten small noises for it, and each comes once a night. A quiet in which nothing is said, shown or touched lasts 68 real seconds at most for her. A longer one is cut into equal parts by those noises, so none of them falls near a call or keeps a beat of its own, and no part is shorter than 34 seconds. The place of a noise must have been out of her sight for two seconds. An open panel or a line on the screen starts the quiet again. The window and the lens in the front door do not, but nothing is heard over them.

The first may come after the call from Bus 7: the chair, a page, the cassette deck, four keys, a pencil, the radio, the directory. From 00:23, when Tess is safe, a receiver is lifted, put back a part later, and the chair rolls back before the red phone rings at 00:28. All of them need `at_rest`, keep the last twelve seconds before the next moment clear and leave twenty quiet ones behind them. In the longer shift they belong to chapter one. Nothing at the desk ever moves, the log does not know about it and none of it counts as a habit of hers. `memory.stand_in` keeps the ones that have been heard. A dispatcher in her chair hears none of this. For her the night passes.

Whoever keeps the whole desk in sight hears the building instead, and so does anybody in the chair with the clock at its usual speed. After 72 seconds without anything the next of its rarer noises comes at once.

A wait at the terminal jumps over the small noises. The creak at 23:53 and the lamps at 23:59 are not made up for when the picture comes back, and the log still has the bridge that closed. A bell cuts any small noise short and takes its caption with it.

## Verification

From the repository root run `godot --headless --path game --script res://tests/campaign_test.gd`. The companion `campaign_smoke.gd` follows a clean route. `campaign_deadlines.gd` walks all 26 later incidents at 30 seconds remaining, including blocked searches, live alternatives and alerts at the exact last departure. The test suite covers full timelines, typed saves, standby, delayed outcomes and the ending matrix. Each of 576 late histories checks the prediction against the result, including the effects of prior losses and a disputed visitor.

`campaign_fairness.gd` checks every legal six-line routing, departure cutoffs and local fallback routes with busy units. It injects historical conditions to isolate each puzzle. It does not enumerate every sequence of play. `campaign_authoring.gd` tests public action reachability, emitted captions and simultaneous cases that compete for the same jack. The corresponding standalone checks are `shift_test.gd`, `shift_smoke.gd` and `shift_authoring.gd`. Rendering, recorded audio and human pacing need separate checks.

`campaign_pressure.gd` holds receivers through every incoming emergency, interrupts power, misses callbacks, reloads pending standby decisions and tests both sides of the knock deadline. `campaign_afterimage_host.gd` checks the real audio sources, plate, doorway and next dispatch across a loaded save.

Run `godot --headless --path game -s res://tests/campaign_handover.gd` for 216 complete simulations. Hold a line through changes of duty, restore both sides of each change, then vary Cal’s route, the county transfer, the flooded road, the decision at the door and the last pair. The final casualty count must preserve the costs already paid at 00:27:30 if every later rescue succeeds.

`campaign_replay.gd` pairs an uninterrupted simulation with a second copy restored from typed snapshots between decisions. It compares instruments, case outcomes, distinct tapes and the order of voice, effect and checkpoint signals. The default covers 24 seeded runs. Append `-- --long` for 192.

`campaign_claim.gd` tests all fifteen private marks and six dispositions through completed shifts. `campaign_ticket.gd` checks the paper controls, interrupted alignment, ordinary window and lamp actions, and the text alternative. With an active rendering display, pass `-- --frames=/absolute/path` to inspect all twelve views on a frozen station background.

`campaign_lamp.gd` checks both tower supplies, both early bus outcomes, the interrupted circuit, the booth deadline, duplicate sounds, and accessible window captions.

Run `godot --headless --path game --script ../tools/qa/optional_clock.gd -- --rehearsal` for an accelerated night without standby. The host calls Cal about the children, visits both windows, compares the cassette tracks, makes fourteen additional personal calls, matches the door rhythm and ticket, and listens to two possible handovers. The test positions the camera for the west window. The player input suite checks walking and aiming separately. Replace `--rehearsal` with `--encounters` to add a voluntary listen, a look toward the parked sedan and four early gestures heard again through the door. Append `--realtime` to that version for the normal clock. The accelerated version advances game, sound and weather in 200 ms steps.

`shift_rings.gd` checks the calls that ring back, with steps from 0.016 s to a minute, through saves, older saves and 240 random nights. [ring_back.gd](tools/qa/ring_back.gd) listens to the same bells in the running host, and to what may not sound beside them: a tray under the passing car, a caption under a bell, the noises a wait has jumped over. `campaign_rings.gd` compares the first chapter of both editions over 48 routes and requires silence for every case solved after it.

`shift_names.gd` takes the short shift through every combination of saved and lost, with whole, half and missing lines, saves on both sides of every bell and an untouched page of notes. `campaign_names.gd` does the same for the longer shift, with several numbers due at once. [names.gd](tools/qa/names.gd) draws the lines with a key, the mouse, a controller and single presses in the running host, watches when the leaf is written and listens to the one ring and to the line behind it. [sign_off.gd](tools/qa/sign_off.gd) turns the pages of the closing report.

`shift_afterimage.gd` checks the opportunity, protected arrivals and all eight reports. `campaign_afterimage.gd` covers transfer, line and power exclusions, the +540 return, spacing across the opening clock change, restored and malformed gesture data, manual playback and all seven extended reports. These tests inspect simulation state and emitted events.

`shift_hold.gd` holds the bolt at several step sizes, late and after a load, and checks both immediate endings. `tools/qa/last_nine.gd` plays the wait through the real host, frame by frame: the order and spacing of the sounds, every view in which nothing may change, a player who never turns, never looks away, never hangs up or never answers, very late answers, saves in the middle and work at the desk in between. It also follows the lines of sight from the chair to the glass and to every print on the tiles, so nothing left in the hall can cover them. On a graphical display append `-- --capture=/absolute/path` to photograph the door from the chair and from two metres.

`tools/qa/vigil.gd` sits still in the real host: the delay, the ramp and the last eight seconds, every kind of input, everything that has to hold the clock off, what the room does meanwhile, each false stop across a save, the rows written on standby and the option. `tools/qa/idle_nights.gd` leaves both nights alone from an untouched desk and from every point at which it has been left in order, at 30, 60 and 144 frames, and compares each of them with the same night at the usual speed. The logs have to match, every deadline has to keep its length, and nothing may happen, on the task line either, with less than eight seconds at the usual rate before it. `tools/qa/stand_in.gd` stays on its feet instead and listens to the desk: how a long quiet is cut, the last call that is taken there, from where, with her eyes on it, at work, before a call, across a save and in the later chapters.

`tools/qa/stay.gd` holds the line with Bus 7 in the real host, frame by frame, and `tools/qa/stay_county.gd` does it with every call of the extended shift: when the panel folds, what is heard and read and in which second, who hangs up, the bell in the middle, a line that nobody comes back to, a save at every step, the clock at 30, 60 and 144 frames with and without the option, trust and the lines of the report. Names of scenes as arguments run only those. `tools/qa/player/open_line.gd` does the same with keys, a mouse and a pad, down to the end of the cord.

`campaign_afterimage_host.gd` uses actual desk controls, scripted campaign saves and the game and audio clocks advancing together. It checks the four door outcomes, directional captions, source positions, quiet redials, interrupted restores, the heat and location of the mug and the timing of all three bus clues in both editions. Run it headless with `--fixed-fps 60`.

`godot --headless --fixed-fps 60 --path game --script res://tests/window_host.gd` follows both responses from Cal’s actual dispatch through saved sentences, skipped speech, interrupted lines, live lights and the shift handover. The camera moves through the game’s look handler. The script uses station controls directly. On a graphical display, remove `--headless` and append `-- --out=/absolute/path --size=1920x1080` to inspect the warning and both light paths.
