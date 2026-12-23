# The picture at the end of the hall

Private development review • High Water Hotline • Godot 4.7.2

State: `a80e83a`. This part covers the work after `56bc8e0`. It was done on the private branch `claude/upbeat-keller-rjg9zf` and moved to `development` on 23 December 2026. Operation First Impression, the older report, follows below.

## What I need from you

Two things that no script can give. Let one person who knows nothing about the story play the opening, alone, with the sound on. The [observer sheet](docs/qa/first-watch.md) is ready. And start the game on a Windows computer with a graphics card. Everything below was drawn by a processor and played by scripts, so neither the fear nor the frame rate is proven.

## What was asked

You asked for phenomenal graphics, great play and a game that stays with people after they switch it off. Then came a picture of our own south hall, as the least any view may look like, and the reason: it looks real. I compared every view with that picture. It is not in the repository.

## Look at these first

1. Finish a first shift. Then leave the title alone for half a minute.
2. Turn round in the chair after midnight and look down the hall.
3. Leave the bolt on until 00:37 and keep your back to the door.
4. Once a tape has changed, keep the relief register open for half a minute and watch your own shadow on it.
5. Talk Cal into the detour and do not hang up.
6. Quit from the desk.

## What changed to the eye

| Place | Before | Now |
| --- | --- | --- |
| South hall | Lamps placed by hand, boxes with painted detail | Light traced through the furnished hall, one layer for each source. Cabinet, lantern, shelf, door and bolt are modelled and worn. The floor is dry, damp or under water, with a mirror image |
| Outside the south door | A silhouette on a plane | A modelled figure behind moving water, with a palm that presses and lets go. The data hold no face |
| Dispatch room | Flat walls, new furniture | Traced light, paint yellowed by smoke, cabinets of three makes, cartons, dust and the mark of the river at one height round the room |
| Windows and lot | A painted backdrop | Waves, rain, five lamps, some 27,000 trees. The eye focuses on the wet glass or through it. The room is mirrored in it. One can look into the cabs of the vehicles |
| People | Dolls in glowing outlines | Clothes cut, sewn and hung on bodies: a soaked coat in the flood, an apprentice in the call box, somebody in wet oilcloth on CAM 03 |
| Raincoats | Stiff shapes on pegs | Three coats that fell onto their hooks as cloth. The amber one is snapped shut over its hook |
| Desk | New things of one kind | Grease, dust and scratches on every object. The lamp shows its shape in the red telephone. The terminal is a glass tube with old letters burnt into it |
| Hands | Rubber gloves that went through the computer | A hand that an artist modelled, with skin, nails and tendons. Every hold starts from where the operator sits and reaches round what stands on the desk. The hand shades the receiver, the tuning wheel and the brass at the door. No hand holds an open page |
| Papers | Evenly lit pages | Pages in the light of the lamp that is burning, typed, photocopied or written by hand |
| Security cameras | A clean green picture | A small grey receiver with five keys. 236 lines, burnt lamps and noise in the dark |
| Line room, Extended only | A lit box | Traced light that also falls into the hall. Tie-line board, battery cells, terminal frame and spillway console |
| Flashlight | A soft cone | The uneven disc of an old reflector, a little behind the turn of the head |
| Every picture | Hard pixels, even corners | One lens: softer pixels, darker corners, grain. High contrast keeps the picture hard |

The last round of repairs, at the desk, the light of the room, the windows, the screens, the line room, the furniture and the hands, was merged part by part up to `803a795`. The battery corner of the line room stayed nearly as dark as it was. In an outage the paper on the desk is still brighter than the sky in the window. The other points stand in [known issues](KNOWN_ISSUES.md). The hands were built from formulas until `d69c36b`. You turned them down, above all the one that dials. Since `37936f5` every hold comes from a hand that an artist modelled (MakeHuman base mesh, CC0 1.0). You saw it before it went in.

## What changed in play

- **The last nine minutes.** Whoever keeps the bolt on waits until 00:37 with the door behind them. Things happen there only while nobody is looking.
- **A night that passes.** With nobody in danger the wall clock runs ahead for whoever sits still. It slows down before something happens. It also slows down for nothing, once in the short shift and twice in the longer one.
- **Calls that come back.** Somebody the desk has helped rings a while later and mentions something that does not fit.
- **A line through a name.** Tonight's names stand on the clipboard. The saved get a tick. The lost get nothing until the player crosses them out by hand. A name left open rings once, nine minutes after its stamp.
- **Staying on the line.** Some callers lay the receiver down without hanging up, and the room they have left goes on. Nothing on the screen says that one may stay.
- **Work at an empty desk.** Whoever does not sit hears the desk at work behind them. It is empty whenever they turn round.
- **Three things that come once a night.** Wet finger marks on the red handset. Somebody at the south door who is only in the window glass. Late in Extended, the door of the line room half closed behind whoever works at the board. Nothing on the screen mentions them.
- **Leaving.** The last line stays open until the player hangs up. Quitting signs the operator off in the log, and the red line rings once more.

None of it is explained. The camera is never taken from the player.

## What I would not claim

- That it frightens anyone. No human has played it.
- That it runs well. No real graphics card and no handheld has drawn a frame of it. The 3D picture drops to fewer pixels when frames are missed, but the cost on a card is unknown. Checked without one: no finish reads more textures than a card with sixteen units has room for. What else was checked: in either edition a scripted night asked for no shader that had not been built before the title, and a second compiler accepted every shader.
- That it sounds right. Levels were set by measurement, and nobody has listened to it.
- That it is well acted. The voices are synthetic. Cal is still my first casting priority.
- That Windows works without Wine. It was only tried under Wine.
- That people would agree about the pictures. The reviewers who ranked them were programs.

## Evidence

| Check of `a80e83a` | Standalone | Extended |
| --- | --- | --- |
| Stages passed | 183 of 183 | 231 of 231 |
| Linux and Windows archives, audit | Passed. 0 failures, 178 captions checked | Passed. 0 failures, 693 captions checked |
| Linux program, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |
| Windows program under Wine, played by script | 21 of 21 pictures, closed by itself, exit code 0 | 22 of 22 pictures, closed by itself, exit code 0 |
| Textures in video memory during play | 1,064 to 1,077 MiB at `a6768c9`, opening shift | 1,235 MiB with buffers in the line room, at `fed92da` |

| Earlier complete runs | Standalone | Extended |
| --- | --- | --- |
| `9f7915d` | Stopped after 95 stages, all passed | 174 of 174 |
| `cca2184` | 154 of 155 | 194 of 194 |
| `e606035` | 171 of 174 | 216 of 221 |

The stages that failed at `cca2184` and `e606035` passed when they were repeated. The [validation record](PLAYTEST_RESULTS.md) says why each one failed and lists the nights that a script played to the end. The [archive check](docs/qa/package-audit.md) has the hashes and the commands. [Known issues](KNOWN_ISSUES.md) lists what is open.

# Operation First Impression

Private development review • High Water Hotline • Godot 4.7.2

## The first decision for the director

I would put the opening in front of a first-time player now, in private. I would keep it out of a public demo until we hear what they think happened on the Ridge. Watch the player when Cal thanks them for saving all nine children. If they turn back to the map when he says there is nowhere to pull off, the next call has already started in their head. Let Lenora’s horn land before asking them anything. The [observer sheet](docs/qa/first-watch.md) leaves space for their first explanation.

**What works in the rehearsal.** Cal’s call gives the player enough evidence to identify the crossing. The rail bell, two blasts and packing sheds all point to the same mark on the map. A player who knows the answer can still act. The best new detail is optional. After the diversion a boy thanks Cal for opening a door he never opened. Nobody at the desk explains it.

**What still feels weak.** Cal sounds almost as composed in the river as he does at the wheel. His first distress call is my first casting priority. The quiet shift still depends heavily on the operator noticing standby or wanting to investigate. The worst ordinary wait fell from 278.8 to 212.0 seconds, yet total time in the longer pauses fell by just 17.4 seconds. The fastest automated operator spent most of the night in standby. Neither route tells us whether a new player will want to finish.

The candidate of this older report is `a123f867`. The comparisons below identify the source revision and the type of test. The decision about performance on a real PC or handheld remains open.

## Intake at 924b2113

The requested branch and the independent review point are the same commit. The cloud checkout initially showed the older main snapshot. I fetched the private development ref, checked the clean tree and started the unmodified verification script from a separate Git archive. Results from the earlier environment setup on main do not count here.

The opening already has two different clocks, a physical survey, a red handset the player can carry to the map, a replayable briefing and a way to spend the children's beds on another rescue. The risk is that the desk explains its own solutions. A first-time player should hear the crossing, find it on paper, recognize Cal's bus from the wrong end of the traffic queue and feel responsible before reading the report. A player who already knows the route should still be able to act immediately.

| Intake finding | Evidence at the review point | Required outcome |
| --- | --- | --- |
| Missing calls | Gravel's word-delivered branch has two scripted lines without audio, import metadata or manifest rows. | Check the whole script against recordings before editor import can hide gaps. |
| Destructive restart | Title logic considers only auto. Starting over erases manual and checkpoint before establishing a replacement. | Offer all viable same-edition recovery paths, ask before replacing, preserve the last usable shift across failure. |
| Interrupted handover | Chapter transfers queue their briefing and a conditional addition, then clean saves discard the queue. | Restore the incoming duty only, on the original clock. |
| Timecard | The late impression belongs to CARDS but falls outside the viewer's controller input list. | Test pan and both directions of transcript scrolling at maximum size on each impression. |
| Recorded evidence | Opening playback counts copies while the clock compares the active take with the first. Selecting a single tape can award Second pressing. | One version rule. Require completed evidence from distinct versions of one incident, including captions. |

The reference machine has four CPU equivalents, a 32 GiB memory limit and no exposed hardware GPU. Private X11 software rendering can show composition, clipping and work submitted. It cannot establish PC or handheld frame rates. The next performance decision needs matched views before and after any change. Automated routes know the solution. Blind play, performance direction and physical input comfort remain separate review items.

## Recovery and evidence

The missing paths were the two lines of Ira's high-ground reply. Their generated takes, sidecars and production records are back. The audio preflight reads authored lines, recording manifests, Vorbis metadata and import sidecars before the editor can silently recreate missing imports. It also checks named dependencies such as Wren’s source recording. The first five Python fault fixtures passed. The later eight-case run includes missing or corrupt pages and stale dependencies. Judging the mix still requires listening.

On the original shift a lost auto could expose “New shift” with a perfectly good night still in another slot. The title now checks recoverable progress in the requested edition. Continue now respects the order of verified writes. For older saves that lack this information, it still prefers an intact primary auto and otherwise checks the other candidates. A confirmed restart stages and reads back both fresh saves, then protects the outgoing night with a rollback journal until the two installed files have been verified. Cancel is the first choice. A failed write keeps the player at the menu with an explicit notice.

At a transfer the correct unit of recovery is the incoming briefing, including the extra sentence when Tess is missing. The checkpoint reconstructs it without collecting earlier dispatches, turning the clock back or issuing another order. Copies of a mid-sentence save keep their own queue.

| Focused regression | Before | Development result so far |
| --- | --- | --- |
| Chapter transfers | 36 failures in 149 checks | First repair passed 149. Expanded host run passed 173. |
| Save recovery | A valid manual or retry alone could be overwritten | 230 host checks passed. The independent file-state simulation passed 1,536 interruption points, including interruptions of recovery itself. This is simulated file loss, not a physical power cut. |
| Timecard, both impressions | Late card failed controller pan and last transcript line | All 61 host checks passed with simulated stick input, including maximum magnification and 36 px document text. |
| Second pressing | Opening a single recording could count | 20 profile checks passed. Completing two different takes of the same incident now matters. A caption skip counts as finishing that line. A hang-up does not. |

The first recording remains the reference even after a second change restores it. Old save data and previously earned profile awards are retained. The release gate is still open pending the integrated runs and both archive checks.

## First contact

A blind route needs a chance to notice something and decide what it means. The map can now support Cal's own readback. The crossing bell, two-note alarm and packing sheds leave separate evidence. Nobody has to walk to the wall, hear a stereo cue or follow the guided route. A player who already knows the crossing can call directly. The revised bus tape carries a vehicle horn before the unit identifies itself, and an operator can call back about the children. This is the place to observe whether a new player recognizes their own detour.

The new movement probe measured a worst sampled reversal of 6.0 mm and 0.23 degrees, down from a discontinuity of 1,012.9 mm and 69.31 degrees. The crouch bob step fell from 3.54 to 0.70 mm. Automated sampling passed 43 motion checks and 97 seat checks. No near-plane intrusion was detected in 832 seated samples. Those measurements establish continuity, not comfort.

The first pacing intervention keeps the red lamp and caption live. A fully covered call still rings normally three times, then once per 28 seconds. A new call, dropped protection or restore resets it. The CRT uses a spare line for the ordinary wait command. No hazardous skip is advertised there. The simulation and mixer ran 180 assertions across both rule sets with no failures. This does not measure human annoyance or prove that the player understood the opportunity to wait.

## Who picked up

Wren's test is a live decision. With GRANGE connected to TAPE, Maris taps a pencil twice at each door. The two returns carry the same child and the same note, a quarter second after the second tap at the kitchen and 1.15 seconds after it at the yard. The text stages those sounds and records the delay only after playback. A caption reader can compare the same evidence with speech captions disabled. Saving the voices occupies the recorder when Exhibit C needs it. Ora can still identify Wren without using that socket.

The wedding question puts the two accounts on separate lines. A player can ask either first, compare what June wore with the incoming handover and send either order to Dean. The physical selector still matters. The local brake remains independent. In the last minutes, preparation alone can protect every life. Ruth waits for an answer if no one listens. A dispatcher who hears the safe forecast can choose to read a name back or leave that question open.

The new simulation passed 82 initial checks. A separate headless run through the actual scene passed 43 checks including the queue, muted caption stages, saved evidence and final exchange. The independent prior-knowledge test passed 116 checks at intake and again on the changed campaign, with 29 rescues, zero red pickups, just the DISPATCH replay and the Long Book. Its last command was at 03:16:45. This demonstrates a preserved route. It cannot establish that a first-time player will infer the right door, remember June or want to answer Ruth.

The highest-value blind test is whether players hear a delay as a reason to doubt a recording. The game never announces the true door on the test screen. Preserve that uncertainty unless real players cannot connect the two events.

## Dispatch review

This is the spoiler log for the current playable route. The [emergency database](EMERGENCY_DATABASE.md) carries the individual times and interventions. The most damaging giveaway after the opening was typography. Six pairs of plausible orders showed a travel deadline only beside the rescue. Both alternatives now carry the decision time. If the other end objects, the ledger does not invent an arrival. The badge, camp and last walk also lost wording that signalled the preferred answer.

| Decisions reviewed | What the player can work out | Remaining risk to test |
| --- | --- | --- |
| Bus 7, Medic 3, Exchange | Name the crossing from memory, or read a pin directly after all three sounds and a response from Cal, Vega or Tess. Hear the obstruction before naming it. Compare an approach photograph against a live hazard. | A practiced player can send the walking crew immediately. Watch where a new player thinks the queue came from. |
| Grange, Spur, Release | Interpret the exits and lever markings, then decide which district takes water. The spur changes which gate can be used. | Pulling the other lever costs only the correction time. A caller’s objection needs to sound urgent. |
| Fir Bend, missing Wren | Use the wet route, sign and ice machine to place people. A favor to Bea can save Sol much later. | The offer to help Sol is easy to miss on standby. Check discovery before adding guidance. |
| Radio tower, County, West Bench | Read the exterior lamps, compare June’s gate with Lenora’s stairs, recognize a party line. Losing Ansel closes a line briefly and costs a vehicle later. | Counting lit lamps is easy once learned. Preserve the second use of this knowledge under time pressure. |
| East Ridge, Board Two, Masons | Choose whether to spend an engine. Preserve testimony using the later contested recorder. Alice’s routes depend on earlier shelter, clinic and road choices. | HOLD is a strong fallback. Watch whether the player knows whom it strands. |
| Badge, Gravel, booth | Verify the second dispatcher's authority before Quinn drives through a barricade. Deliver news before sending a unit for Sol. Reach Mari Peck through the payphone or disconnect the voice that has her trapped there. | A player can memorize the code. Leave that route open. |
| Wren, Exhibit C, false gate | Work out which response is delayed. Keep the recorder for the child or release it for a document. Check the bride’s clothes against two callers. | A player may expect a positive answer immediately after choosing a door. Check how often they pull the cord too soon. |
| Dispatch, Lights | Decide who is in the hall while a second forecast threatens the real office. Carry the reply into the records. | Avoid a mandatory look through the glass. Test the three-second delay with a listener who usually skips lines. |
| County rescue, missing horn, desk copy | Cal, Quinn and Tess matter long after their own emergencies. The isolated line can also carry testimony about the person at the desk. | Repeated use of the patch board can feel mechanical if the voices are skipped. |
| Last crest, shelter roll | Early gate and road work govern the options. Ansel’s lift van connects Dean’s survival to a question the operator chose to ask Lenora. | Check whether the player remembers the offer without the guide. It is intentionally unnecessary on a perfect route. |
| Warning, last call | An earlier tower lesson frees the final two cords. Compare what the caller heard with the county record and choose who speaks for it. | Find out whether a player who earned the book understands the cost of Ruth hearing silence. |

### Focused verification

* The Pike offer requires both relatives and delivery of the second line. An interrupted call, a pre-update breakfast recording, all four combinations of family survival, the responder assignment and six paired cutoffs ran in the expanded comparison test. All 176 checks passed.
* Campaign simulation through the rescue change covered 628 routes and all seven reports. The deadline review passed 1,503 checks. Fairness exercised 13,327 board states, 106 local histories and 72 time boundaries. These tests cannot decide whether a choice feels obvious.
* In the first timing pass, moving Ira to break up a 205-second wait hid Kit’s second coat invitation. The test caught it. The full 125-second invitation now falls between the spur report and the call. Ira retains his 70 seconds. The earlier time, take and read status survive an old save. June and Lyle remain in the personal file at the original times. Their automatic reminders come later. The focused mail and invitation run then passed 312 checks. A repeat of the full clock is still needed.
* At 720p, an X11 typography pass showed the saved-game menu and Kit’s signed note without collisions. The test also exercised keyboard navigation and every save combination. It ran 3,326 checks including two captured menu layers. These layers exclude the room. The incoming call test now claims the circuit at once and withholds the caller and caption until the pickup click, approximately 161 ms later. All 62 host integration checks passed headlessly.

## First rendered review

A 1280 × 720 player view from the original build showed a strong visual hierarchy, with the red receiver in warm lamplight and a cruiser visible through wet glass. The original title submitted 698 draws for 1,381,984 primitives. At the seated desk it submitted 728 draws for 1,396,814 primitives. These are two individual Mesa llvmpipe frames forced by the matched-view tool. The computer needed roughly 44 minutes to produce the cold first image while other jobs were running. That delay includes software shader compilation and scheduling. It is not a retail launch or frame-time estimate.

Three issues survived a purely numerical layout review. The lamp appeared solid white underneath. The original approach pose already showed the caller’s first words before the fingers reached the hook. And although the evidence strip fit on the CRT, the last line of the third traffic entry disappeared below the scroll boundary. The new layout test reproduced that cut at all four sizes. After moving the top of the list up six pixels, tightening gaps and using the space above the rule, all three entries are visible without reducing the font. Headless UI checks passed 3,344 assertions. The software-rendered UI run passed 3,347 including the menu layers and CRT. The full room needs a separate final capture.

The revised opening bank now contains 178 recordings including the four closing memories. The Extended archive adds 515. The source inventory passed for both. The six fault tests include a change to the parent recording used to make Wren’s two returns. The final five supporting edits are intelligible. June still sounds too composed for someone with Dean below an opening gate. Ruth’s question at daybreak could be fear or impatience. Both are priorities for a human session.

An experimental threaded load of the full station reached the title and then logged resource errors during shutdown. A smaller load-only probe aborted. The experiment was removed. The shipping path still uses the original scene entry, with the game’s phone emblem in place of the engine splash. Startup responsiveness during import-heavy work remains a performance concern.

The unskipped baseline also left 201.8 seconds after Lenora’s hospital keys. The number stays on file at its original time, while the optional CRT reminder now comes a minute later. All 314 focused checks passed with this third timing adjustment. Its measured effect still needs the repeat run.

## Listening at the desk

The goal of the first minute is to let the operator make out a crossing through the rain. Godot played all four rain and wind loops across a common wrap, added thunder, interrupted Cal at the switch between handsets and dialled the first key on the outside line. The dry reference here is the voice circuit. The comparison is with everything else at the simulated seat, before the master limiter. No output device, headphones or human listener is represented in these figures.

| Sampled event | Voice circuit above the rest of the mix |
| --- | --- |
| Crossing and pickup | 8.6 dB |
| Cal over thunder | 15.7 dB |
| Cal cleaning the wheel | 16.3 dB |
| Horn inside the bus | 13.0 dB |
| Same horn from Medic 3 | 15.3 dB |
| Lenora's two reports | 17.2 and 16.7 dB |

Twelve streams were active together at the busiest sampled pickup. The highest observed output peak was −5.9 dBFS. No captured blocks were dropped. All four weather loops continued through power loss. The previous voice was gone. The two caption inventories passed at 178 takes and 796.92 seconds for the standalone shift, 693 takes and 3,238.39 seconds for Extended. That includes the two delayed replies with dialogue text off. The open question is whether a listener recognizes the same horn from the two positions at home volume. The captions preserve that route.

## Loading the desk

The direct scene loaded and exited cleanly in an eight-frame headless launch. It took 210.1 seconds under contention, with 37.86 seconds of user CPU and a peak resident size of 759 MiB. Six local textures now avoid lossless WebP decoding at first inspection. The before and after images and mip levels matched. In two full-scene tests, combined first opens of the directory and crossing card used 1.78 → 1.08 and 2.25 → 1.57 CPU seconds. The price is 95.36 MiB of installed data and about 20.64 MiB in a level-six ZIP of these assets. Actual package sizes are a separate measurement.

Whole-scene CPU times moved in opposite directions across the two pairs. There is no basis for promising faster startup. The next point to measure is the first time the operator starts the Extended shift. A separate headless comparison measured 31 ms of main-thread CPU at clock-in for standalone and 5,958 ms for Extended. The extra cost of loading the late equipment on this first selection needs isolating.


## Second look at the opening

The revised 720p seated view now says where Kit left the cassette, shows how to stand and keeps the clocks visible. A newly visible signal on the radio lined up with a menu arrow. Read together, they implied that Extended shift selected 162.4. The arrow has gone and the title shade extends over the dial. The geometry suite passed 3,344 checks after that change. The 1080p original confirms the separate issue of the lamp’s nearly white underside. Check the same angle on the final build.

There is another way into Cal’s story. Hear Vega’s request, consult the directory and file the three rooms. Now you can ask Cal who is aboard before the first red ring. One child has a live rabbit, the other a bag. If you call again after the rescue, Cal remembers the question. The first recorded panic and ordinary conversation still work if you never ask. That is the better reason to make the optional call. A future performance should clarify that eight children get off at the Grange before anyone finds them a bed.

The latest save pass included 268 recovery checks and 173 transfer checks. All passed. A file with a valid length and checksum but a malformed recording, incident log or patch board now falls back to a playable copy. The handover survives, and the damaged primary cannot displace the useful backup.

### Performance notes for direction

The five priority roles need an acting session. In the first isolated listening pass through all 42 Cal cues and all 67 Lenora cues, the strongest details are a stubborn latch, a child with space on a rabbit’s tag and a pair of shoes left on a mat. Cal calls into the river at nearly the same distance from the microphone as when driving. In the quiet version, the child is just about audible through the language he uses. In the dangerous version he should turn away halfway through a word to try the handle again. Keep a separately recorded line at the original microphone position for intelligibility.

In Lenora’s emergency, try a take where she is counting the seconds of oxygen remaining and cannot afford a second explanation. On the call about her father, leave time to hear whatever she thinks of saying instead of asking for her calls to be held. Her later offer of the lift van needs to land as the next thing she thought of doing for him. A conspicuous pause splits “Mrs. Dunn” in the transport report. Lyle’s “lead” on the tower circuit can sound like the metal. Both have been sent back for an offline pronunciation check.

Kit is most believable on the last sentence of the first cassette. Let the red phone’s faulty clock be the irritating detail he has nearly forgotten to mention. The later identity test works because the cup is already familiar. In the full 25-cue comparison his delivery on “Tell Pat’s wife” is too close to his weather bulletin. Ask for a second version where he has just looked through the cab window and has to turn his back to finish.

## A quiet desk at 23:47

These are matched 1280 × 720 Godot frames with the interface hidden. The camera is at the initial seat. Look at the enamel inside the lamp, the gap above its arm, the clock and the light under the cruiser.

| [Original at 924b2113](docs/qa/first-impression/desk-before.png) | [Lighting pass through fda2d40](docs/qa/first-impression/desk-after.png) |
| --- | --- |
| ![Desk before](docs/qa/first-impression/desk-before.png) | ![Desk after](docs/qa/first-impression/desk-after.png) |

In a fixed region over the reflector, the fraction above luminance 230 on an eight-bit scale fell from 93.9% to 21.4%. The bulb itself moved from median 245 to 243. The clock face lifted from 65 to 74. With the wet window in its original position, the dark ridge now has space for a queue that appears only if the operator sends both vehicles there. In the [00:14:10 view](docs/qa/first-impression/ridge-queue.png), look above the parked sheriff’s car. The red and white light is behind the three amber lights. Checking the road in person is optional. The boy's thanks at the back door and the horn keep the contradiction accessible without spotting distant lights.

The two seated views submitted 722 and 719 draws and 1,375,064 and 1,375,102 primitives. Treat this as a change of visual emphasis. A difference of three draws establishes very little about playing speed.

## What happened in the long gaps

The untouched night at 924b2113 ran to The Long Book with zero losses in an accelerated, unskipped host rehearsal. The clock sampled 12,780 seconds of play with no unsampled jumps. All 362 clips finished and the knock followed the warning by 3.0 seconds. It passed 400 checks. This runner heard the calls, retrieved the personal notes and selected every altered recording. Its 4,366.47 seconds of wall time exclude scene preparation. The highest sampled Godot static allocation was 799.5 MiB.

| Chapter | Play minutes | Ordinary gaps over 90 s | Seconds in those gaps | Longest in seconds |
| --- | ---: | ---: | ---: | ---: |
| I | 28.5 | 2 | 297.0 | 169.2 |
| II | 36.5 | 9 | 1,264.6 | 205.0 |
| III | 42 | 9 | 1,313.6 | 278.8 |
| IV | 42 | 8 | 1,137.8 | 201.8 |
| V | 35 | 8 | 1,167.8 | 212.0 |
| VI | 29 | 6 | 927.0 | 169.0 |
| Whole night | 213 | 42 | 6,107.8 | 278.8 |

The 42 long ordinary pauses consumed nearly 48% of the route. A safe wait was available throughout. The suggested task was actually visible for 269.6 seconds, or 4.4% of those intervals. Eight had no visible objective. Five had optional calls ready. There were also 50 gaps between lines of speech, with the longest at 282.6 seconds. The distinction matters. A dispatcher trying to read a meter has something to do during a break in speech.

* **Investigation**. The two early gaps can hold a call to Cal, a look at the ridge, a visit to the cabinet or a call to the old line. Leave the 137.6 seconds after Wren and 158 seconds around June's contradictory accounts available to compare and reconsider.
* **Inactivity**. The old 205-second pause around Ira, 278.8 seconds after the recorder and 201.8 after Lenora’s keys cost a prepared operator too much time. The revised offers and their fallback windows are the timing experiment.
* **Anticipation**. The 212 seconds after the dispatcher’s own recorded reply leave the door physically present, with Pat due before the stamp. Preserve this, with ordinary standby available.
* **Reflection**. In the original, the warning report came 136.8 seconds after the last danger tape. There were 148.8 seconds after the revised tape. The new readback gives someone a reason to stay on the line and an immediate way to decide. The listener may still do nothing.

The repeat uses the same route and step. A split gap can raise the number of pauses while shortening the time spent without a decision. Watch what a new player chooses when the desk goes quiet before cutting those clocks again.

## Where the handset belongs

These are two intermediate iterations of the same staged 720p callback. The first version of the new grip hid the evidence. The second keeps the wrist below the display. The dispatcher can check what time Cal called and what time the tape says it is while he is still cleaning the wheel.

| [Earlier grip](docs/qa/first-impression/call-first.png) | [Stamp visible](docs/qa/first-impression/call-clear.png) |
| --- | --- |
| ![Earlier call](docs/qa/first-impression/call-first.png) | ![Revised call](docs/qa/first-impression/call-clear.png) |

A separate 1080p breaker-off frame at default brightness keeps the ivory dial, radio and battery terminal visible. The red plastic loses contrast with the table. The light keys and cable still read. Keep a low-contrast laptop on the human test list before approving this exposure.

The same 90-pixel mouse sweep turned the seated camera 6.374° at 720p but only 4.249° at 1080p. After taking motion in physical units, the 1080p headless input run measured 6.374°. It passed 49 checks in 137 injected events at 24 simulated steps per second. These included a same-frame turn and click, a deliberately interrupted phone call, controller drift, changed prompts, the muted bell and a maximum-size index. The separately run settings and fade test passed 606 checks. This measures simulated responsiveness. End-to-end latency on a real mouse, controller and screen remains unknown.

Six more 720p captures used just the interface layers, with the 3D viewport disabled. Both measured delays fit together on the CRT. June’s two versions stayed on screen with her old handover. The final readback and the unattended desk produced different text on the same outcome. That run passed 49 checks, including the screenshots. It does not test contrast against real-world light through the station glass.

## What the office remembers

In a working room, the strongest change is one a visitor could almost explain. After hearing both versions of Seven, leave Kit’s drawing out of sight. Look again once the phones are quiet. A rescue can change what the children put on paper. No one announces the change. A missed clue here costs the player nothing. A rehearsal initially treated Ora’s ringing line as a quiet moment. The revised test now distinguishes that case. The room passed 432 headless and 440 rendered checks. The exterior route test passed 74. A separate pane test captured all 15 signal states. It isolates the glass and cannot establish whether an operator will notice the distant car from a chair.

The physical cable had two different faults. A single turn carried too much of a 130 mm drop at the back of the phone. The shader used depth for the height of the mug. After spreading the bend, the worst rear turn with the revised grip went from 116.7 to 63.5 mm. The cable passed 96 winding, 587 cup and 33 folded-map checks. The new graphical probe failed against the old shader and passed against the repair. Preserve that negative control when retuning the cord.

## What I would ask the cast for

I reviewed the 693 individual cues in 169 short groups, including the effects. The ledger keys each cue to its file. I compared the rerecorded lines again after the grouped pass. The three delivery changes to watch are Lenora’s “Mrs. Dunn”, Lyle’s electrical “lead” and his warning before the final sacrifice. The old warning sounded like “don’t do air”. A breath break after “it” makes the condition audible. The new print keeps all 91,021 samples, with the last 290 ms on the wire. Keep the approved Ogg. Repeating the pitch process offline can change the waveform slightly even with identical dry audio.

* Have Ora answer as though Amos can hear her, then let her imitate the child on the other end. Protect the intelligibility of his oxygen deadline. The dispatcher should have a reason to look at the phone between listening and repeating a name. The absent answer needs room. Ruth’s last question still sounds quite businesslike.
* Keep Bea’s dish of pennies, Maris’s extra pencil and Ira’s turn toward the apple bins as reference takes. The quieter images are specific enough to hear someone thinking. The transport emergencies often have the same breath and vocal distance. That sameness makes it hard to tell relief from shock.
* Let Pete and Wesley work at different distances on the 1965 tape. The two men sound too similar. Parr should speak to Ruth across the desk when she orders the change on the slip. Save a clean recording of Ruth’s instruction to write it down before the circuit filter goes on.

The private recording books cover 640 spoken cues across 17 roles, with alternate direction on 43. The standalone extract has 163 spoken cues. Ten opening edits use one more lossy generation because the dry sources were unavailable. These performances remain temporary. No cast or audience has evaluated the game. The [session guide](docs/voice/SESSION_GUIDE.md) and [listening notes](docs/voice/LISTENING_NOTES.md) are the starting point for a director.

## The second unskipped night

The accelerated host rehearsal through 748aaff finished at 03:32 with no deaths and The Long Book. All 364 cues finished, including the two extra lines. There were 14 live messages, 31 tape revisions and no skipped samples in 12,780 seconds on the play clock. The knock still followed the last word by three seconds. All 400 checks passed. Sampled Godot static memory peaked at 804.2 MiB, up from 799.5. Wall time after setup was 1,543.06 seconds on a less busy machine. The wall times cannot be used to infer a speedup.

| Chapter | Gaps over 90 s | Over 180 s | Total seconds in long gaps | Longest in seconds |
| --- | ---: | ---: | ---: | ---: |
| I | 2 | 0 | 297.6 | 169.2 |
| II | 9 | 0 | 1,204.6 | 178.2 |
| III | 10 | 0 | 1,310.4 | 173.2 |
| IV | 9 | 0 | 1,188.0 | 158.2 |
| V | 8 | 1 | 1,162.8 | 212.0 |
| VI | 6 | 0 | 927.0 | 169.0 |
| Whole night | 44 | 1 | 6,090.4 | 212.0 |

Three of the four gaps above three minutes are gone. The remaining one gives the dispatcher time to reconsider the closed door before Pat arrives. Moving the notices for Lyle and Lenora split two holds into shorter intervals, taking the count above 90 seconds from 42 to 44. Optional follow-ups were ready in seven intervals, up from five. The ordinary wait command was on the CRT throughout all 6,090.4 seconds. The task appeared on the HUD for only 274 seconds. This route still spends almost half its time in long gaps. Total time in those gaps fell by just 17.4 seconds. Visibility of standby, willingness to use it and whether a player trusts it to stop for the next call are the next pacing questions. [Repeat the measurement](tools/qa/watch_metrics.md) with the clock running in real time before evaluating the effects of the mix.

## What the early tests missed

One original desktop audio check reported a lost word. It stopped recording after 7.927 seconds of caption time with only 5.306 seconds mixed. It passed on repeat. The same limit failed twice in three attempts on development. The sampler was closing before a still-advancing voice could finish. Every extra frame now has to show a live clock covering at least 60% of elapsed time, recent progress and a visible caption. The line must clear on completion. The original cap for an ordinary voice, the controlled slowdown, interruption checks, capture integrity and final-word comparison remain. No runtime timing changed in this repair. At 15, 24, 30 and 60 fps caps and under imposed mixer lag, seven headless passes each completed 31 checks with a measured final-word match of 1.000. The separate real-device question remains open.

When a save has an intact checksum but broken links to its recordings, a malformed trust table or an impossible gate position, the menu now checks the next copy. The repeat host test passed 316 recovery and 173 transfer checks. The controller-only route with guidance off passed 245 checks at 1280 × 800. The guided keyboard and mouse route passed 472 checks at 1280 × 720 with sound captions retained, speech text disabled, enlarged transcripts, reduced flashing and high contrast. Both used injected input. In a second desktop configuration, a 40 Hz simulation passed 53 checks in 160 events. A physical handheld is still needed.

The Extended title now prepares five textures after its first frame. An instrumented prototype reduced first clock-in work from 9.24 to 4.91 main-thread CPU seconds at the cost of keeping 47 MiB ready earlier. Both live entries worked with five requests still pending. Standalone leaves the helper out. Direct entry can still wait for demanded files, and quitting drains outstanding work. The service-room lights, spillway panel and radio now avoid resending unchanged values. A lighting test spanning 45 actions and the 81 telemetry and 101 radio checks passed. Those savings alone do not establish frame rates.

## What a returning dispatcher keeps

I used the original source to create 22 saves in the old file format. Both editions stopped in the middle of Cal’s emergency. The Extended shift also saved the initial retry point and the autosave on arrival in chapters II through VI, once after Tess survived and again after losing her. The source confirmed that those 20 saves discarded the briefing.

With the originals out of reach except for a single copy, both editions recovered the time, handset, sentence and handwritten note. Cal's line resumed once and the transcript stayed the same length. Both transfer slots restored their calls and consequences. The standalone reader passed eight checks. An Extended repeat advanced the desk, cleared the line and explicitly confirmed Retry so that an ignored command would fail. All 416 checks passed. These [source-to-source checks](docs/qa/continuity.md) exercise real saved bytes on Godot 4.7.2. They do not cover a change to the words inside a recorded sentence. That needs its own comparison.

## How expensive is the view from the chair?

Both 720p runs used four warmup frames and eight measured frames in the same seated pose. Each timed sample includes pose synchronization, a forced draw and synchronous image readback on Mesa llvmpipe. The camera stayed still. Neither monitor nor pane requested an update during those eight frames.

| Counter | 924b2113 | e6483e35 |
| --- | ---: | ---: |
| Server draw calls | 723 | 721 |
| Submitted primitives | 1,378,398 | 1,378,460 |
| Main viewport shadow primitives | 847,484 | 847,460 |
| Texture estimate in MiB | 571.4 | 576.0 |
| Peak resident memory in MiB | 2,102.5 | 2,042.5 |
| Preparation / first draw in seconds | 76.704 / 165.874 | 261.974 / 518.933 |
| Median / slowest synchronized sample in seconds | 65.956 / 84.760 | 49.915 / 81.688 |

The VM lost 61–62% of CPU time to host contention, and its CPU quota throttled almost every sampling period. The table reports **seconds** per sample. The median averages the middle two values. The profiling tool reports the fourth value as its nearest-rank p50. There is no credible speed comparison here. Shadows account for about three fifths of submitted primitives in the seated view. Measure their GPU cost as the camera starts moving, separately from recapturing the room or updating the security screen. The [profiling protocol](docs/qa/performance.md) specifies the two hardware targets.

## Looking through the front window

| [Title at 924b2113](docs/qa/first-impression/title-before.png) | [Title at e6483e35](docs/qa/first-impression/title-after.png) |
| --- | --- |
| ![Original menu at 720p](docs/qa/first-impression/title-before.png) | ![Revised menu at 720p](docs/qa/first-impression/title-after.png) |

These are unedited frames from the same seat and time on a software display. The date and place now sit above the title. The two lengths of play are explicit. The arrow is gone. The lamp shows the enamel of the reflector, and Kit already has a thank-you on the wall. In the first playable view the tape sits immediately above the red phone, with the control for standing visible by default. The number on the radio is still just legible beside the second menu item. Watch for new operators reading it as part of the option.

[![Captioned call with the survey on the desk at 720p](docs/qa/first-impression/large-survey.png)](docs/qa/first-impression/large-survey.png)

At 00:03, Cal's call is stamped 00:12. His crossing bell, both clocks and the control strip fit together on the map. The marking hand briefly crosses part of Cider's name. The enlarged reader shows a partial next row at its scroll boundary. The muted, reduced-flash route passed 52 checks on 190 injected events. This was a rendered 720p run with a 34 px caption and a 36 px index. Ask a player who relies on these settings whether they can still mark the right crossing while Cal is speaking.

## A second look at missed calls

After an interrupted forecast, the guide kept asking for a replay even when a caller had already supplied the evidence. Five checks reproduced it. The guide now reacts to completed phone interviews. An operator who patched the Grange before speaking to Maris can still discover the reason to compare the two returns. A test at the other end of the night rules out changing the empty cradle shot on the same frame Ruth starts her answer. The revised tests passed 187 checks, then 1,503 checks covering deadlines on 26 calls and 23 late saves.

I stopped the first two package trials before export. The new restart test had demonstrated that a well-formed but misplaced recovery file could erase progress in the other edition. The marker now names the edition and the recovery code checks the entire file list before it touches a slot. Original untagged markers still work. An old empty marker contains no evidence of which edition created it. The record test passed and the repeated interruption matrix passed all 32,440 checks over 1,536 simulated cuts. These are focused results. Full verification has to start again from a new archive.

## When the dispatcher knows every number

A separate controller run used ordinary standby at the CRT. This operator knew the orders, moved through physical controls, skipped sentences and reached The Long Book with no losses. It selected standby 37 times. The desk advanced 63 times because an ordinary report can play and then let standby resume. All 63 jumps began at a covered desk and landed on the scheduled event. There was no override. The run passed 1,042 checks in 14,202 injected events at 1280 × 800, with 264 footsteps.

The jumps accounted for 12,293.20 of 12,780 play seconds. The simulated operator spent just 487.15 seconds on the clock, including 0.37 seconds later rewound by a restore. In the opening, standby displaced 1,660.08 of 1,710 seconds. This is a warning about the limits of a perfect-route test. The same game can feel very empty with the operator waiting for the next call or very thin if they race straight through it. A blind session should track what a newcomer does after the first change to Cal's recording and when they first decide to trust standby. Retain prior knowledge and the option to skip, then compare against the [unskipped route](tools/qa/watch_metrics.md).

I also let the expert leave the red phone on its hook the whole night, with no standby. The same host rehearsal ran on both revisions in 0.2-second steps. The simulation counted starts of the red bell player. It cannot measure what someone would hear through a pair of headphones.

| Unanswered line | 924b2113 | ca453a03 |
| --- | ---: | ---: |
| Seconds with a red alert | 11,965.6 | 11,965.6 |
| Seconds when the desk could safely wait | 11,651.0 | 11,651.0 |
| Red bell starts | 2,068 | 539 |
| Last command | 03:16:59 | 03:16:59 |
| Red pickups / CRT replays | 0 / 1 | 0 / 1 |
| Rescues / casualties | 29 / 0 | 29 / 0 |

The lamp stayed live for the same amount of time with 73.9% fewer bell starts. Each run passed 135 checks with DISPATCH as the only replay. In the newer run Ruth asked her last question into the silence. Both reports were The Long Book. Even 539 rings could wear out someone who ignores every call. Listen for fatigue after the first covered rescue before slowing it any further.

The candidate `a123f867` reproduced every value in the right column, including the last action at 03:16:59. It passed the same 135 checks. In the final minute the operator had left no one in danger. At 03:32 the audio queue still had someone waiting for an answer. Ruth said “I’ll spell it again.” Then “Are you still there?” The two ending cues started in order. Whether a player finds that moment moving or punitive is the question for a blind session. Keep the rescue credit either way.

## Finish the sentence that was saved

The first transfer test missed an important distinction. A save can restore the exact right call, but show a different script from the recording on disk. Five more original saves caught June's old answers giving away the wedding question and two missing endings to other calls. The first test writer incorrectly used the campaign answer helper on the short shift. I corrected the writer and recreated all 27 files using the original game. The clean writer passed 64 checks.

Against those same 27 files the first package candidate failed 17 of 480 checks. With the repair, the Extended source passed 483. The extra checks reach the newly appended cues. Only speech still pending follows the installed take. The interrupted transcript line is corrected at its original timestamp. A finished conversation stays in the operator’s own history. The horn now plays exactly once after Cal mentions the lights. Lenora has time to offer Dean’s van. The player still has to listen or finish that caption. The separate opening simulation passed 30,137 checks across 340 decision paths and the later evidence simulation passed 193.

Blocking the autosave immediately after a new emergency exposed another loss. Both editions returned to the previous incident despite a successful checkpoint write. Saves now carry an increasing write order within a shift. A stale automatic copy cannot hide a newer manual note, even in the same second. Choosing an earlier branch is a new decision and takes priority over an old future checkpoint. Undated saves keep the old preference for an intact auto. The final host repeat passed 334 recovery and 173 chapter transfer checks. The clean source comparisons are recorded below.

## The pause before the knock

On an overloaded mixer the original room check failed, then passed without a change. An instrumented repeat started measuring silence with 2.917 of 3.118 seconds of voice played. The test was recording the end of the whisper. There was a separate in-game issue. If the last word arrived late enough, the weather could return while the operator was waiting for the knock.

At 62% playback speed the previous mixer had no suppression left at the last word and the room measured −27.6 and −30.0 dB. The new mixer protects the three-second gap while the live red-line warning is playing. It leaves other recordings alone. The test waits for the last word with a hard deadline and measures the next 1.2 seconds after the filter tail. It also requires at least three seconds of suppression at the end of speech. In the slowed repeat, 3.250 seconds remained and the room measured −116.1 and −118.5 dB. The ordinary run and the separate Extended mix with the line room passed. These are captured engine samples. A real audio device is still needed for sign-off.


## Reading the desk at three sizes

The title and first playable view now have matched pairs at 1280 × 720, 1280 × 800 and 1920 × 1080. The originals come from 924b2113 and the revised frames from e6483e35. One X11 display failed to start on the initial attempt. After a retry on a separate display, I could review all twelve frames. This comparison covers the full-build menu with both shifts available. Separate checks are needed for the standalone archive.

The 16:10 seat opens the vertical field to 48.87° from 44.50°. The cassette instruction stays clear of the radio. The extra space shows a little more of the clock and map without shrinking the words. At all three sizes the title submitted 698 draws in both versions. The seated view went from 728 to 726. The small change in submissions says little about frame rate.

The separate controller reach at 1280 × 800 passed 28 checks on 100 injected events. On both sets the hookswitch moved 8.6 mm. At a steep angle, the sleeve briefly hides the grasp on the red set. A more central reach exposed the thumb earlier but covered the right side of the case on the lift. We kept the clearer view of the phone. Try a natural pickup on a physical controller before adjusting the reach again.

## What the room clock misses

An unskipped headless opening at e6483e35 failed on the first call and on the gap before the knock. The knock arrived 3.616 seconds after the warning. The test ran out of wall time at 00:28:23 and its end card check failed. The eight river recordings total 33.53 seconds before gaps. A slow audio driver can use up the rest of the 41 seconds that the scripted operator allows for that call. This run cannot establish the cause on its own.

A 90-second diagnostic on one virtual CPU looped the fourth river clip. The simulated clock advanced at 99.6% of wall rate and the dummy mixer delivered 91.0%. On two reserved virtual CPUs these figures were 99.2% and 96.4%. Both probes used a 20 Hz cap. A previous dry probe requested playback before the audio node entered the tree and is excluded. These runs describe the test environment. The full route still has to complete with the original timing checks.


## What survived the clean import

The first clean import at `ca453a03` took 1,574 seconds for standalone on this VM and 1,620 for Extended. The recording preflight ran before either import. Both editions passed the restart matrix, including interruptions while restoring an interrupted restart.

The legacy reader ran again on both fresh copies of the candidate. The standalone build loaded the two applicable original files, a manual save and Cal’s interrupted reply. It passed all 22 checks. The Extended build loaded all 27 original files and passed 483 checks, including the 20 handover files for two histories, five chapters and two slots. Both runs used disposable profiles and new processes. The files were written by 924b2113. The tests used the imported source trees and carry no claim about an installed application.

The [operator guide](docs/PLAY.txt) and [Extended instructions](docs/EXTENDED.txt) now distinguish reading a caption from cutting the line, and pausing from loading a save. The controls stay in the line room after the third incident. The [case guide](EMERGENCY_DATABASE.md) also identifies the action that gets Ora to verify the bag. Asking about its contents alone leaves the child at risk. These guide corrections follow the frozen build source.

## The last tap on the keyboard

The operator who prepared for The Long Book could skip the last caption and press Space once more. The second press took the desk straight from 03:26:06 to 03:32. The standby button still had focus between the end of speech and the next clock tick. Space was both Skip and a standard Godot button press. It could also start a tape the player had yet to choose.

The first keyboard probe expected the new options to be on screen within a quarter of a second. That assumption was wrong. A second run checked the available reply separately from the visible panel and reproduced the jump. The updated desk consumes the extra press while leaving Enter available. The injected keyboard test now finishes the caption, taps Space before and after the refresh, restores a manual save and deliberately answers with Enter. All 47 host checks passed. The separate terminal run passed 67 checks, including a late skip with Cal’s revised recording in focus.

Two less obvious clues gave the wrong impression. Dispatching Fire 2 before hearing Medic 3 could leave an obsolete 00:12 departure in the journal. Both live pickup and replay failed. The updated opening passed 30,154 checks across 340 paths. Lyle could also give away the right door by objecting to a recorder change only after a correct choice. He now hears a live comparison even before the player chooses a door. This warning cannot secure Wren’s rescue. Six failed checks became a clean 201 in the evidence test.

## When the disk fills on the way out

I blocked only the next automatic write in a disposable profile. The last saved note was “The patient is on the Ridge”. The live note was “The ambulance cannot get past the bus”. The old host exited with just the first message. This was a loss of unsaved play even though the existing file survived.

The pause menu and window close now keep the game paused on failure. Cancel has focus. After unblocking the write I could save the second message. A separate run chose Quit anyway and verified the first note survived. Both editions ran inside the Extended recovery test. Its 366 checks and 173 transfer checks passed. No one physically disconnected a drive.

## Hearing the knock on the room clock

At `ca453a03` the unskipped opening reached The First Entry. The warning ended 3.058 seconds before the knock. All four red calls arrived and the test started 79 clips. All 39 timing and outcome assertions passed. The measured route took 1,828.54 seconds, with 1,893.37 seconds for the process and 809.6 MiB peak resident memory. The real-time headless test used a private virtual PulseAudio output at 44.1 kHz with a 180 ms buffer and a 20 Hz cap. It exercises the station clock and mixer. It cannot tell us how the horn sounds over speakers.

I stopped the `ca453a03` package runs after 16 standalone stages and 14 Extended stages so the handoff could include the keyboard, exit and caller fixes as well as the corrected controls guide. Neither stopped run produced an archive. Both fresh archive checks for `a123f867` started from their own Git snapshot. The pre-import inventory found all 178 opening recordings and 693 in Extended.

## Back at the same desk

The fresh `a123f867` imports took 2,202 seconds for standalone and 2,238 for Extended on the shared machine. The staged recordings, sidecars, scripts and manifests match a second Git archive byte for byte. Both imports passed the 1,536 interruption matrix. Recovery passed 147 checks in standalone and 366 in Extended, with another 173 for the transfers. Opening the original files on these imports passed 22 checks for the two applicable opening saves and 483 across all 27 in Extended.

The first desktop retry at 1280 × 720 on the previous candidate timed out waiting for the chapter name to fade. The scene was visible. At the time of the last capture the station clock had advanced just twelve seconds. The first four minutes on the play clock run the office clock four times faster.

In a separate window at 640 × 360 on `a123f867`, the keyboard could already open the notebook while the chapter name was up. Closing it exposed the desk. The operator saved at 23:47:04, stood up, moved back and clicked Load shift. The desk, camera and saved time returned. Mouse movement reached the terminal and the beige telephone. All four digits of 6211 appeared, Ora picked up at Pine Rest and Quit to desktop closed the window without a reported engine error. This was a source run under Xvfb with synthetic X11 input, a disposable profile and the Dummy audio driver.

The [two handheld workloads](docs/qa/performance.md) suggest a priority for hardware testing. A window update or refreshing CAM 03 can nearly double the submitted draw calls. On the monitor the room must exist twice in the same view. Watch the frame as the operator turns away from it. Check the smallest writing before recommending reduced resolution. These scenes used 25 ms simulation steps and software rendering. No tested frame rate on a handheld follows from those settings.


## Where I would watch for drifting attention

I marked the last spoken line before each ordinary pause in both controlled rehearsals. My question was what an operator who had already solved the case might still want to do. These are editorial judgments made after seeing the route. A blind session could change every category.

| What the pause seems to offer | Original count | Original seconds | Revised count | Revised seconds |
| --- | ---: | ---: | ---: | ---: |
| Follow a lead or check a contradiction | 14 | 1,927.8 | 17 | 2,250.6 |
| Sit with the result | 11 | 1,510.0 | 10 | 1,395.4 |
| Wait for something specific to happen | 10 | 1,365.0 | 10 | 1,365.0 |
| Little left for a prepared operator to do | 7 | 1,305.0 | 7 | 1,079.4 |

The same seven lines precede the last group on both routes. Three waits shortened by a total of 225.6 seconds. After Hugo’s sandwich, 205.0 seconds became 145.0. After the recorded exchange about backing out the bus, 278.8 became 173.2. After Alice’s appointment, 201.8 became 141.8. Much of that time moved into other long pauses.

The untouched waits deserve attention next. They follow the baby at the camp (178.2 seconds), the ward evacuation (172.6), the joke about the shoes (102.0) and the boy’s tag for the rabbit (166.6). Watch for an operator checking the same completed item repeatedly. Ask afterward what they were waiting for. Someone protecting Wren until the promised report may look just as still as someone who has lost track of the shift.

The private timing review pairs each interval with the preceding recording, the next event and a question for the observer. It allows a direct comparison only when both samples contain a long pause after that same cue. The first-time operator should never see those questions or hear the examples before play.


## First complete verification of a123f867

**Both desktop exports are blocked at this checkpoint.** The complete standalone run passed 135 of 139 stages. Extended passed 169 of 175. Production packaging stopped before export in both editions. The intake at 924b2113 finished 136 of 151 stages successfully under its original limits. A separate repeat can establish whether a failure is reproducible but does not change that original record.

| Where the check stopped | Investigation |
| --- | --- |
| Both editions, reference | Check the first recorded line, directory clearance and transcript with speech hidden. |
| Both editions, Kit at the table with keyboard and controller | The test reached the confirmation panel when it expected the first call. Trace the exact input that opened it. |
| Both editions, station equipment | Check how the lamp return fades and whether steady mode leaves a dim reflection. |
| Extended, acoustic stamp | At 10,040 seconds the test expected only the incoming hazard. Check for another event sharing the stamp. |
| Extended, pressure | Restoring a handover left a briefing line where the test expected an empty effect queue. Distinguish speech from a new dispatch before changing any expectation. |

The separate Extended run at play speed reached The Long Book and passed all 400 checks. All 364 clips on that route finished. It logged 44 ordinary pauses above 90 seconds, totalling 6,123.7 seconds. Standby was offered throughout. A task was visible for 270.3 seconds. The route ran for 13,415.4 wall seconds under a 20 Hz cap with a virtual PulseAudio output. The process peaked at 918.9 MiB. This test is headless and uses scripted commands.

On the previous candidate ca453a03, six headless controller runs each completed all seven endings. The physical and flat control modes alternated. Both use injected events. On a separate 720p software desktop the standalone game saved and restored the desk at 23:47:04, accepted 6211 and displayed Ora’s answer. The first phone probe accepted an empty display during pickup. I verified the final number by looking at the frame and changed the probe to require the actual sequence of LCD digits before calling.


## Why those six checks failed

The differences were in the verification scripts. The new archive run uses `74089e8e`. The game files outside the tests match `a123f867` byte for byte. These focused results establish the repaired checks. Both full runs started again from Git archives.

* **Answering Cal.** The line belongs to the operator as soon as they lift the receiver. The pickup animation takes about 161 ms to reach the click. The first call now has to be queued and silent at frame nine and start playback at frame ten in the 60 Hz simulation. The Kit test passed 44 keyboard and mouse checks and 53 controller checks. The reference test passed 38 checks per edition, including the directory, the sound cue with subtitles off and the spoken transcript.
* **Turning on the light.** The reflector is dim on the first frame while the ballast warms. Comparing that frame to a fully lit lamp gave two false failures. Both editions passed 218 checks, including the warm-up, fade and steady setting.
* **Opening the door.** Pat’s safe forecast gives way to the first hazard again. The alert has to identify the original, leave the safe copy available and beep only once. All 466 acoustic checks passed.
* **Remembering the wedding.** Finishing June’s sentence records the first time the operator heard the detail. Replaying it must leave the time, dispatch orders and surrounding state alone. The pressure run passed 4,798 checks and the separate evidence run passed 201.
* **Reading 6211.** The new desktop probe rejected the empty pickup frames and read 6, 62, 621 and 6211 in sequence from a fresh Extended source run. I inspected all four frames. Ora’s answer still appeared. The test used a virtual 640 × 360 display and synthetic input.

The [1080p survey](docs/qa/performance.md) now includes the original room, the revised room and the revised room without shadows. The last view removes 504 draws. It also lets the patch of light on the desk run right up to the red telephone. Keep the contact shadows under the case and cable in the target hardware comparison. The measured wall times include synchronized readback on the software renderer.
