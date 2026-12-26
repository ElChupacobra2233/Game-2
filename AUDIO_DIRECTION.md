# Audio direction

The station should be legible with your eyes closed. Glass takes the bright hits, the roof carries bass and the fan flutters to the left of the desk. The downspout establishes a harmless explanation for a bang. A wet step in the hallway has a different distance, floor texture and direction. Let the weather fall away before the dispatcher hears herself.

The beige bell is fast and even. The red phone inhales before nine descending pairs of strikes. Keep this sound for the physical instrument. The crossing bell has a slower, constant pulse. Fire Two sounds twice with a clear gap. The signature on the title screen, *Nine, Then the Water*, runs in eight nine-second phrases.

The red set has two steel cups near 702 and 851 Hz. A lower note descends under the cups. Listen for the sprung arm returning to rest while the bells still vibrate. The beige set uses smaller cups near 914 and 1136 Hz, with 25 fast pairs and a shorter decay. If a bell starts under a caller, keep the level down through short breaths on the line and bring it back gradually.

Whoever rings back uses the ordinary bell at its ordinary level. Seven bursts, evenly spaced, and the last one rings out before the caller gives up. Of the rescues only the first one, the changed tape of Bus 7, has a `beep`. For the others in the first chapter the bell takes that place, and in the later chapters silence does. A `beep` belongs to danger there. After the breaker the red bell falls into the seven seconds in which the storm holds its breath, and nothing else may.

The number of an open name rings once (`beige_once`). It is the same set at the same level, rung by a hand and not by the exchange: the pairs of strokes gather speed for a third of a second, run evenly until about 1.1 s, slow down and end on a single stroke at 1.91 s. No second burst follows. That absence is the sound, so leave the room after it alone. On the line behind it a contact ticks every 1.08 s. It never stops, never speaks and never hangs up. Do not add breath, a hum or a word to it.

The red pencil in the log (`wax_line`) is the pencil of the survey pulled along a line of writing. Its 2.1 s repeat without a seam. It starts and stops with the hand within 18 ms and follows the pace of the hand in pitch and level. Nothing sounds when the line is complete. The pencil has simply come to the end.

The time clock (`punch`) strikes within ten milliseconds. A brief ballast buzz gives way to the metal return. The ticket pliers (`snip`) cut sharply and spring open. Paper at the foot of the door (`slip`) catches once and slides softly into the room.

Standing up (`rise`) puts sleeve movement ahead of the rollers. Sitting down (`sit`) puts the weight on the chair at 0.266 s. The empty chair (`turn`) keeps only the dry swivel and its stop. A pad leaf (`page_down`) settles in 0.442 s. Alternate `graphite_1`, `graphite_2` and `graphite_3` during writing. Each stroke fits one 125 ms refresh at normal speed.

On the survey a grease pencil (`wax`) makes one half-second circle. The point drags through its first mark at 0.46 s. Keep the pitch fixed across the three textures so this stays in time with the hand. A new stroke or closing the map lifts the pencil. The model bus (`bus_pin`) lands on the paper, then the loose axle taps the casting. Let both sounds fall back under a caller.

The tower lamp test closes a relay at the desk (`lamp_relay`). Its faint high ring returns from the glass (`lamp_glass`) with the second answer. Keep the two sources separate so the player can locate the window.

The operator's chair has a split bushing. Its two short squeaks (`spindle`) are present when getting up and sitting down. The handset fork springs release at 161 ms and the receiver settles at 315 ms. The cassette lever catches at 35 ms. The stop key releases it at 78 ms and brakes the reel. Its return plays only at the recorder and stays out of the saved echo. The lamp switch leaves a short ring in the shade.

The intercom test uses three hand positions on a thin metal plate (`strike_1` through `strike_3`). From the other side, `reply_1` through `reply_3` transmit more through the wood and leave a short latch rattle. Keep the player’s intervals intact at every tempo. A short terminal bell (`teletype`) announces equipment messages on the CRT.

The cruiser passes the orchard window six seconds into its 12-second sound. Engine, wet tires and a brief radio chirp share one moving source. The coat ticket’s brass snap reaches the wooden drawer at 0.532 s, just after the paper lands. With both snaps present, the rims roll together and close once.

## Storm recordings

The cover over the desk and each of the two windows have their own rain. `tools/audio/weather.py` excites glass and timber separately, then adds fine running water at the window putty. The front pane repeats every 16 s, the side pane every 19 s and the roof every 29 s. The roof has two channels sharing a low rumble. Keep their mono sum clear.

The bucket alternates four splashes at the actual water level. A drop hits on the first frame, then the five visible droplets return between 118 and 214 ms. Keep their playback speed fixed. Leave a gap when a caller, overhead creak or siren takes priority. Distant water heard through the phone uses its original separate recording.

Near the back wall, a loose transformer plate vibrates under load at twice the 60 Hz mains frequency. The passing siren rises twice and falls away as it turns beyond the road. Its second peak is quieter. The two short signals from Fire Two have their own timing and pitch.

## Runtime

While the clock on the wall runs ahead it makes no sound, and no other sound may hint at its speed. Once it is back in its beat the tick carries through the rain as far as the chair, until the dispatcher moves. The strike of the payroll clock at a false stop is the ordinary `punch` at its place in the hall. It never plays while she can see the clock.

What the empty desk sounds like behind her is her own work: `sit`, `page_down`, `cassette_stop`, `key`, `graphite`, `squelch`, `paper`, `pickup`, `hangup` and `rise`, each at the place where she makes that sound herself, a little lower and with no more reach than the room gives it. They go through `from_desk`, because everything that goes through `fx` counts as a gesture of hers and may be repeated outside the door. Add no new recording for it. It only works with sounds she knows from her own hands.

The roof, windows and gutter have separate positions. The fan bearing rattles near a turn, the desk radio briefly picks up a carrier without words, and rain moves weight across the ceiling. A distant siren comes from the road. Leave at least 13 seconds between these details. When nothing else was heard, shown or touched for 72 seconds, `stir` brings the next of the hiss, the siren and the scrape forward. The first gutter and bearing sounds have captions. In the older nights the [door study](docs/THRESHOLD_DIRECTION.md) gives the gutter one more captioned appearance, 25.6 seconds after an unanswered knock. Keep it on the weather bus. Drop it if there is competing traffic or the clock skips past it. The rarer sounds keep theirs on each return. The wet step in the hall has separate heel and toe impacts, water pushed aside, and a short release.

`director_memory.hold` defers optional sounds while ordinary rain and fan noise continue. `audio_quiet` pulls the fan down and leaves a little room tone. Ringing, speech, electrical state, active equipment and the self-call return take precedence. Standby never queues a backlog of room sounds. Thunder follows the strike bearing. If a call arrives during a long roll, let it recede through the gaps between lines. Hold new thunder during the visitor or a remembered action. Weather and incidental sounds follow the ambience control. Physical actions remain on the effects control.

- The game ships local Ogg Vorbis files. No network, microphone, AI runtime or account is required.
- `game/sound/sound.gd` positions equipment, windows and the hallway in world space. Telephone voices stay centered. The conversation at the door glass travels from the door to the desk. The ambience ducks under dialogue. A common ceiling limits peaks.
- Each cue sheet maps a line or sound clue to `<scene>_<zero-based index>.ogg` in its recording bank. The host takes its subtitle duration from the clip. Nonverbal clues retain captions when speech subtitles are off.
- The present cast uses **temporary synthetic performances**. Cal’s first call uses hand-directed vowels, pitch and breath, with pitch analysis through [Praat Parselmouth](https://parselmouth.readthedocs.io/). Preserve a recognizable timbre when the player calls him back. The Operator borrows the dispatcher's vocal blend. Distress, distant crying, storm effects, instruments and room sounds use synthesis and filtering. Human direction and headphone listening tests remain essential before commercial release.

| Cue sheet | Recording bank | Spoken lines | Sound clues |
| --- | --- | ---: | ---: |
| `game/sim/lines.json` | `game/sound/vo/` | 159 | 15 |
| `game/sound/coda.json` | `game/sound/coda/` | 4 | 0 |
| `game/campaign/lines.json` | `game/sound/campaign/vo/` | 477 | 38 |

The shared opening includes Cal's crossing corrections and five radio lines about the service wire at the exchange. Lenora answers the optional Ridge access inquiry on the beige phone. Let the memory of her father land before explaining what crews can carry on the walkway. The campaign bank covers chapters two through six, including 14 optional personal questions and seven endings. Bea’s penny dish and Lenora’s envelope each get two lines, with a different reading for each rescue outcome. The four aftermaths belong to the demo.

Listen to the fourth revised Bus 7 cue, `bus_saved_3`, as one last moment inside the bus. The three pitches of a horn come through the back windows. A bottle rolls and comes to rest. Preserve the horn’s pitch intervals in `medic_blocked_0`, heard from beside the driver of the ambulance. Give the listener time to make the connection before Lenora describes the road.

At the Grange the pencil hits twice at 0.18 and 0.49 s. The near line answers at 0.74 s and the delayed line at 1.64 s. The same intake, sob and hummed note return in both 3.8 s slots. Keep the two timed captions and the complete transcript equivalent. Changing the source sob in `c4_ident_danger_0` also requires rebuilding `c4_ident_kitchen_0` and `c4_ident_stockyard_0`.

The line to Sol on the orchard steps, `c4_gravel_word`, has two separate recordings. Ira turns away from the phone into the yard, then comes back to it. Preserve the change of distance. Dawn has a similar listening decision. Leave the open line after Ruth’s first unanswered question, and on the attended route give “Tomás Ríos” the full weight of a name.

Vega’s radio reply `c4_badge_confirm` accepts either form of prior confirmation before addressing Quinn. Lyle acknowledges the verified test and tape in `c4_register_signed`. While Maris listens for her daughter, `c4_live_grange` and `c4_wait_register` ask the dispatcher to keep the Grange on tape until 02:16. If a relief cord still carries the siren when the final calls arrive, Lyle asks dispatch to leave it in. His phone cue `c6_live_hold` separates “three twenty-five” from “and forty-five seconds.”

The same pencil writes Ruth’s 00:37 entry and both impressions of the final time through carbon paper. At the Grange a rubber foot drags twice before twelve steel folding chairs fall. Let the last frame hit the cabinet and leave room for the handles to settle.

The 1965 cassette alternates three callers with supervisor Jean Parr. Keep the names and the time clear on both sides of the recording. The player can replay the two sides separately. The private recording sheets show the exchange in conversation order.

## The empty chair

Seven's rear emergency latch sticks, then hits the steel twice. Both impacts return quietly after Cal mentions August. The two bus recordings have different engine and water beds. The latch itself has the same timing and waveform, about 13 dB quieter on the safe callback. Its two captions stay available with dialogue subtitles off. Keep the air on the line afterward.

The window warning is an optional 4.17-second whisper on an open line. Dispatch traffic cuts it off. The door warning remains a distinct recording. The silence after the door warning belongs to the three knocks.

The last picture of a film outstays the last voice. Six endings answer that voice with one sound of the place: the chair at the desk, a pencil, a tape that stops, a line that goes dead. Leave at least a second after the voice, keep the sound out of the black and caption it. From that picture on the room falls back to about -52 LUFS and returns with the buttons. The closing score does not fall back with it. In two endings it is all there is left to hear.

Eight endings leave a caller waiting. `hold_line` keeps the hiss of that circuit on the speech bus until the player hangs up, with the rain at the other end where it is a radio. With the room gone the line rests near -36 LUFS, about 20 dB under a voice. It moves by a decibel or two about as slowly as somebody breathing, because an ear stops hearing a steady hiss. Do not put a breath, a word or a sting on it. The cradle or the squelch ends everything at once. Leave two seconds of nothing before the room comes back, and any closing score after that.

Quit rings the red set once more over a room that has stopped. The recorded bell strikes for a second and then only rings out, so the pickup and the closing window both cut it off inside that second. The row in the log is printed on the first stroke, 0.16 s into the file. The line stays open for 0.9 s before anybody speaks. Print and sound end in the same frame, on the last word, and the clock of the recording decides which frame that is. A device that stops answering hands the time back to the page. Nothing can hold the window for longer than twelve seconds.

Keeping the bolt closed without looking through the glass leaves a memory of cold coffee. Let the caller pause after “here.” Keep that whisper on the same line and at the same distance as the version about the glass.

One 4.20-second visitor cue keeps the transcript and restart point together. The first sentence runs from 0.18 to 1.21 s. A palm covers the mouthpiece at 1.30 s. The effects bus plays the real chair at 1.64 s. At 2.45 s the second sentence starts at that chair, dry on the speech bus. The captions and the hand at the mouthpiece follow the live playback position. Looking away leaves the sound intact. A skip clears both sources.

At the extended shift's self-call stamp the mixer accepts two to four equipment IDs with relative times. A closed door puts the sound just outside. Otherwise it comes from the operator's chair. Only lamp, cassette, rewind, page, handset lift, sit and rise can enter the sequence. A new call cancels playback. No sound from the room is recorded.

In the short shift a held bolt leaves nine minutes in which every sound comes from behind the player. `handle` is the `locked` take slowed to 0.86 at the front door and carries as far as the chair. It must never be mistaken for the player’s own hand on the bolt. `wet_step` falls inside the hall and `breath` at the listener’s ear. At the desk each peaks at least 6 dB above the storm between 1 and 4 kHz. All three keep their captions with dialogue subtitles off.

At 00:36:52.5 the storm stops and leaves nothing in the mix. A caption says so, since silence is the only cue that a player without sound cannot otherwise notice. It is gone before the line begins. The sentence from the red line follows 3.9 s later. `self_door_0` plays the recording `self_0` from the far side of the door, with distance and a 2.2 kHz shelf in place of the receiver. Do not record another version. The player has to know it again. It ends half a second before the stamp and the storm returns with the closing scene.

## Open lines

Some callers lay the receiver down instead of hanging up. What it hears goes through the `wire` bus: from 320 to 2900 Hz, then on to the speech bus, so that it follows the volume of the voices. The bed of a place opens over 1.2 s and rests between -27 and -31 LUFS, eleven to fourteen decibels below a voice. That is about as loud as the rain in the room, which drops to 70% while a line is open. The booth in the rain is some four decibels louder than the others, the other line five quieter. An event reaches -20 to -24. A voice on the line takes the bed down by ten decibels, a burst of either bell by seven and a half until it has rung out. A carbon microphone bends whatever is close and loud. That is in the files. Nothing on this bus ever runs faster, however fast the clock on the wall is.

`far_end.gd` plays two loops of different length for most places and starts each call somewhere else in them. The recordings of a call come in one a frame while the caller is still talking. No loop is only rain. It breathes over five to ten seconds, and what gives a place its name stands at a distance of its own:

| Bed | Lies on | Never stops | Happens |
| --- | --- | --- | --- |
| `bus` | The dash of Bus 7 | Diesel, wipers every 1.3 s, tyres in water | A lower gear, a seat, a puddle, a thermos on the floor, the ring on the wheel, a stop with the door open |
| `hall` | The counter at the Grange | Rain on the length of a roof, old ballasts | A chain, a kettle, wheels on a plank ramp, folding chairs, three switches, a big door |
| `store` | The counter of Bea’s store | An awning, a cooler with bottles on it | A van behind the wall, the cooler that stops |
| `motel` | A desk at Pine Rest | A heater, a clock, rain on a storm window | Keys, ice into a bucket and into another |
| `mill`, `sill` | A sill over the packing floor | Corrugated iron, rollers and a drive chain until they run down | A wooden stair, a rail in the gravel, the yard horn, a truck |
| `booth` | Nothing. It hangs on its cord | Rain a yard away, a tube with a bad end | It knocks on the tin, the door folds open |
| `other` | | The hiss behind the child’s take | A plug, and somebody who breathes |

What lies beside a receiver has no room around it. What is far away has no edge and is mostly room. Leave six to twenty seconds between two events, give each its own sound and never repeat one within a call. Steps go away at the beginning and come nearer five or six seconds before the return. The hook ends everything in the same instant. The captions carry the whole story for a player without sound, one for each thing and four at most, and wait until most of it has been heard. No voice belongs here, no cough and no breath that could be taken for a word.

The bell at 00:12:00 is the bell of the tape. `bus_bell` is the first line of `bus_river` without the river, stroke for stroke and as long, and `mix.py` makes both from the same `strokes`. The bed gives up its rain and its tyres in the two seconds before it. On the low road the line plays the eight recordings of the red call and nothing else.

Cal’s ring taps the wheel once for every head that he counts. The strokes are uneven the way a hand is, and there are nine and nine again. In between he stops. `bus_halt` is that whole stop in one recording, 13.9 s with its own engine, roof and blades, and the bed is silent for as long as it plays. The door stands open for six seconds. What comes in is the road and a few drops on the step, and no foot. On his later runs there is one more than got on. Do not explain it and do not make it louder.

The breath on the other line is one intake from `c4_ident_stockyard_0`, 1.67 to 1.86 s, drawn out four ways. Rebuild `line.py` after changing that take. The gutter that she hears twice is the ordinary `downspout`, from its place in the room and half a second later through the wire.

`python tools/audio/line.py` builds this bank in `game/sound/line/` from fixed seeds. It needs the recorded takes and no model. `wire.py` holds what all places share, `line_county.py` everything outside the bus. `test_signals.py` counts the taps, compares the two bells and looks for wipers, seams and anything that follows a hook.

## Offline authoring

Run the checkout inventory **before opening the editor**. It needs only the Python standard library. It checks each cue against its script signature, mono 24 kHz Vorbis page sequence and final frame count, imported resource path, loop setting and manifest. It also checks dependencies for repeated and reversed sounds. Use `--edition demo` for the two shared banks or `--edition extended` to require the campaign bank as well. Both package targets run the corresponding preflight before import.

```sh
python3 tools/audio/inventory.py
python3 tools/audio/test_inventory.py
python3 tools/audio/test_production.py
```

Use Python 3.12 and a dedicated virtual environment. From the repository root, install `tools/audio/requirements.txt`. For synthetic voice generation only, put [kokoro-v1.0.onnx and voices-v1.0.bin](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.1) in a local directory outside the project. Set `MODELS` to that directory. The tool verifies the expected model hashes and caches dry reads there.

```sh
python tools/audio/field.py
python tools/audio/score.py
python tools/audio/mix.py "$MODELS" --changed
python tools/audio/mix.py "$MODELS" --coda --changed
python tools/audio/line.py
python tools/audio/verify.py
python tools/audio/test_signals.py
python tools/audio/test_sessions.py
godot --headless --path game --import
godot --headless --path game --script ../tools/audio/test_audio.gd
godot --headless --path game --script ../tools/audio/test_encounter.gd
godot --headless --path game --max-fps 60 --script ../tools/audio/test_visitor.gd
godot --headless --path game --max-fps 60 --script ../tools/audio/test_survey.gd
godot --headless --path game --max-fps 30 --script ../tools/audio/test_playback.gd
godot --headless --path game --max-fps 60 --script ../tools/audio/test_dispatch.gd
godot --headless --path game --script ../tools/audio/test_mix.gd
```

`--changed` uses the cue sheet hash. Use `--only bus_river_5 self` to force a new mix after processing changes. To substitute cleared performances, pass `--performances /path/to/dry` with mono WAVs named after the same take IDs. Keep actor files outside source control. Prior recording hashes prevent accidental synthetic replacement. Each take allows at least 1.72 seconds and up to 18 characters per second for the source text. The short visitor captions change with the sound source.

Kit’s seven handover clips share one synthetic voice. `tools/audio/opening.py` provides the base delivery. Four pickups use the private masters listed below. The capstan and tape floor stay quiet under the voice. A gentle cut above 3.36 kHz softens sharp consonants in the pickups. Keep “one fifty-five point seven” together and hold the silence after “Oh.” The clearest intake comes just before “The clock.” Rebuild with `python tools/audio/mix.py "$MODELS" --only handover` when the selected masters are present. Resynthesis can change the texture of unvoiced consonants.

Cal uses one synthetic timbre in the moving bus, the river and the rescue. The selected synthetic masters receive their final filtering and mix in `tools/audio/mix.py`. They are stored as 24 kHz mono WAVs in `$MODELS/selected_sources/audio`. Short master names in the table use the suffix `_prechannel.wav`. The studio checks their hashes against `$MODELS/selected_sources/SHA256SUMS` and compares the words with the cue sheet. Preserve the selected Ogg files when working without the private masters. A forced mix from the standard synthesizer alone produces alternate performances.

| Cue | Private master | Direction |
| --- | --- | --- |
| `handover_0` | `cup` | Give the date for the tape. Talk to the next dispatcher about the cup. Allow the smile to come through on “first.” |
| `handover_3` | `map` | Say “VAY-guh.” Leave room after the frequency to look up at the wall. |
| `handover_4` | `directory` | Remember which phone they need as an aside. Then ask about the rooms. |
| `handover_6` | `clock` | Keep the original “Oh” separate. Let the warning arrive when the cassette is about to stop. |
| `weather_1` | `forecast` | Separate the bridge closure from “Report obstructions.” Keep the time “one” distinct. |
| `checkin_0` | `roof` | Acknowledge the dispatcher first. The roof is bending. The first syllable of “bowing” rhymes with “low.” |
| `checkin_1` | `school` | Let the L in “Cal’s” reach the receiver. Give the head count and the bus number separately. Drop your voice on the folding chairs. |
| `motel_1` | `suite` | Stress “was” as you correct yourself. Take a moment to think of your husband before offering the other rooms. |
| `cal_early_0` | `loading_prechannel.wav` | Give the unit number on its own. Pause after “asking” to glance at the boy. |
| `cal_early_1` | `jacket_prechannel.wav` | Reassure the boy while reporting to dispatch. Let the smile come through on “jacket.” |
| `bus_present_0` | `wheel_prechannel.wav` | Mercer is Cal’s surname. Give him a beat before “Hang on.” Wipe the rim and finish the thought turned slightly away from the handset. |
| `bus_present_1` | `route_prechannel.wav` | Count nine. Come back to the line to ask about the route. Keep the final consonant of “change” audible over the idle motor. |
| `bus_clue_0` | `lowroad` | Describe the familiar turn as you approach it. Listen to the silence on the line before asking “Why?” |
| `bus_confirm_0` | `floating` | A piece of the bridge drifts past. Let the thank-you land quietly on “You called it.” |
| `cross_cider_0` | `crossing_prechannel.wav` | Recognize Cider from the tracks. Give “road” a lift and wait for an answer before turning. |
| `bus_warn_0` | `climb_prechannel.wav` | Repeat “Cider” lower. Take the turn wide, then remember to tell traffic about the climb. |
| `cal_ridge_0` | `question_prechannel.wav` | Give the unit number quietly. Listen for the reason dispatch called back. |
| `bus_river_1` | `panic_prechannel.wav` | Let the two mentions of the bridge rise at different rates. Keep the L in “whole” clear of the next word. The final cry runs into the glass. Keep all 110,869 samples, the same duration as the first trailer. |
| `bus_river_2` | `passenger_prechannel.wav` | Two close breaths frame a distant child saying “I can’t get up!” at 0.81 s. Keep her words captioned as part of the glass cue, even with dialogue off. |
| `bus_river_3` | `effort_prechannel.wav` | Keep “Seven to dispatch” distinct above the water. Let the throat catch early on “please.” Keep the P and the final consonant audible over the water. The release of the T in “can’t” comes from a separate take by the same synthetic Cal. Rush “get the back door” and catch a breath before “open.” `tools/audio/passenger.py` adds the latch and its two surrounding sound beds. |
| `bus_river_5` | `bins_prechannel.wav` | Find the bins first. Start “there’s apple bins” in the same breath as “sign.” Keep the final S from the alternate reading. Breathe before the packing place. Let the next thought land on “tracks.” |
| `bus_river_6` | `light_prechannel.wav` | Turn from the phone to a child. Get her attention and tell her to keep her chin up in one breath. Catch briefly after the last “at.” Let the second “light” fall almost to a whisper, keeping the final consonant. |
| `bus_saved_0` | `mirror_prechannel.wav` | The mirror catches Cal’s eye mid-report. Take a moment to work out where those children would have been. |
| `bus_saved_1` | `count_prechannel.wav` | Count for dispatch, then count for yourself. Keep the nasal release of the second “nine.” Hesitate after “tell them.” Give the thank-you quietly. |
| `bus_saved_2` | `ridge_prechannel.wav` | Break off just after “lights” to check the mirror. Finish as a driver working out where to pull over. |
| `bus_lost_0` | `yellow` | Call for lights at Cider in one breath. Get the order out quickly. Take a moment to recognize the roof. Speak to the dispatcher about what you can see. |
| `cal_aftermath_0` | `rabbit_prechannel.wav` | Start telling the story as if the dispatcher already knows the boy. Let “Funny thing” run on into the thought. |
| `cal_aftermath_1` | `august_prechannel.wav` | Stop to remember the month. Say it more quietly, then leave the last 1.78 seconds for the same latch as the first call. The background phone line stays open through the pause. |
| `behind_0` | `visit_prechannel.wav` | Speak plainly through the closed door, keeping the short vowel in “book.” The recording already has the door filter. The game moves it to the desk during the silent gap and plays the spindle separately. Let “You can go home” sound like a kindness. |
| `medic_blocked_1` | `cut_prechannel.wav` | Lenora closes the radio ID crisply. Let frustration surface on “whole cut” and “mile.” |
| `medic_blocked_2` | `oxygen_prechannel.wav` | Give the Pine Rest room number time. Tell dispatch what the man needs. Only then think to ask about coming over on foot. |
| `medic_blocked_4` | `place_prechannel.wav` | Speak Ora’s name clearly. The two readings meet in Lenora’s pause after “gone.” Hear her breath run out as she looks up at the motel. |
| `medic_saved_1` | `certify` | Stop briefly after “confirm.” Look at the man in front of you. Offer to put him on. Leave room for an answer. |
| `c2_check_ora_2_0` | `openline` | Let the room fall quiet after “down.” Keep the soft onset of “the room” and Ora’s earlier phrasing on “Let’s leave it a minute.” |
| `c2_grange_danger_1` to `_3` | `smoke`, `kitchen`, `cecil` | Maris checks the west side, raises her voice as she looks back toward the kitchen, then turns away to call Cecil. Give his name a long first vowel. |
| `c2_spur_danger_1` and `_3` | `spur`, `hugo` | Ira identifies the truck to dispatch. After the wheels pass he turns to call Hugo. Give “Hugo” space before shouting the rest of the warning toward the loading yard. |
| `c2_wren_danger_1` to `_3` | `machine`, `six`, `moved` | Bring Maris close to the mouthpiece. Let her recover enough to say “six” and “ice rocks” clearly. Leave a breath after “me” before the last admission. |
| `c4_ident_danger_0` | `two_lines_prechannel.wav` | Play exactly the same child’s sob twice. A switch separates the two copies. |
| `c4_ident_danger_1` to `_3` | `cold`, `song`, `door` | Maris leans on “both” as she describes the song. Leave room for her to lose her nerve after “You tell me.” |
| `c5_lights_danger_1` to `_3` | `bench`, `main`, `shunt` | Keep the sound of Kit’s handover voice. Start with the address, get to Pat quickly, then make both switches clear. Release the T in “shunt” before saying “too.” |
| `c5_sign_0_0` | `label_prechannel.wav` | Remember the boy who asked about the rabbit. Tell dispatch about his tag as a small favor, with a pause before “Said he had room.” |
| `c6_slope_danger_1` to `_3` | `bank`, `clear`, `south` | June calls over the spillway. Count six lights. Take a breath before asking for a clear route. Drop the level on “again.” |

### Speaker and caption QA

The current three banks contain 640 spoken lines and 53 sound clues. The complete playback duration, including mutually exclusive outcomes, is 3,238.18 s. The fastest source caption is 18.00 characters per second. The encoded latch returns 13.3 dB below the original. The two Grange responses measure 0.994 correlation after time alignment. See [listening notes](docs/voice/LISTENING_NOTES.md) for the remaining performance problems.

Ten temporary opening performances were edited from the approved, filtered 24 kHz Ogg files because the private dry masters were unavailable. `python tools/audio/pickups.py` checks these cuts against the original `924b2113` archive. Applying the cuts requires `--apply` and the unedited source files in an isolated checkout. This protects subsequent performances against double processing. The resulting ten Ogg files include one additional lossy encode. Use the original dry sources for a future studio remix. Nine timings remain identical. Lenora has 526 ms more to hear Ora after “gone” in `medic_blocked_4`.

`test_dispatch.gd` runs the mixer and dialogue queue in real time with a camera at the seated position, default levels and maximum rain. It compares the speech feed to the rest of the sum before limiting. It crosses each weather loop boundary, interrupts the red set with a beige pickup, checks the dial tone, plays both sides of the ambulance obstruction and drops the power. One headless Godot 4.7.2 pass observed 12 simultaneous streams, a highest captured output peak of −5.9 dBFS and no dropped capture blocks. The feed cleared the rest of the mix by 8.6 dB during the first pickup, 15.7 dB over thunder, 16.3 dB during the mustard call, 13.0 and 15.3 dB during the two horns, and 17.2 and 16.7 dB on Lenora’s radio. This measures internal mix levels in selected windows. Device output, latency and comprehension still need live tests.

### Earlier studio measurements before Operation First Impression

The ten early pickups retain every original sample count, line ID and caption. They measured 0.1 to 0.7 LU quieter than their immediate predecessors using FFmpeg’s EBU R128 meter after Ogg decoding. The opening checks in `test_signals.py` measure the speech band over ten vulnerable phrases. Check names by ear. On the narrow radio channel “Cal’s” can still sound close to “cowls.” The radio, cassette and phone retain separate sound treatments.

The two emergency pickups retain 147,840 and 117,263 samples. They measured −17.3 and −17.9 LUFS after decoding, unchanged to the nearest 0.1 LU. The final 42,240 samples of the first clip match the previous version exactly, including both latch impacts. Check the report on the red line immediately after the double siren. Listen for the final consonants in “bins” and “tracks.”

The mustard callback keeps all 76,246 samples and the same caption. The voice turns away during a short wipe before “off the wheel.” The new take measured 0.5 LU quieter. In a continuous desk capture, the latch returned after “August” about 12.5 dB below the first scrape and clicks, measured on the two impacts in mono from 380 to 3650 Hz. Check both impacts in the earlier CRT recording and listen for quiet behind Cal on the revised one.

The two bus outcomes and Lenora’s offer to put the patient on retained their exact durations. The new files measured 0.3 to 0.7 LU below the previous ones. In the small speaker test, Vega’s pause between “everything” and “there’s a yellow roof” was about 19 dB below either phrase. Listen for both “all nine” readings in the saved call and the question at the end of Lenora’s report.

With default levels, the live desk played all three revised bus cues before the window warning. The open red line also carried the warning. On a separate door run, the knock alert followed the warning by three simulation seconds. The chair caption survived with speech subtitles off. With them on, the speaker label moved from the door to the desk.

Folding the mixer capture to mono cost at most 0.1 dB on speech and 0.6 dB on the chair. In a 380–3650 Hz speaker simulation the measured speech sections averaged at least 19 dB above the other sounds in each section. The chair cleared the background by 15.9 dB. These are Godot capture measurements. Physical laptop speakers and phones still need a listening pass. `test_signals.py` checks the encoded speech in this frequency band. `test_encounter.gd` checks mono cancellation in the live mix.

### Human pickup priorities

Create the private recording books with the commands below. Each archive opens offline at `INDEX.html` after extraction. There is a printable script and matching CSV per performer. Keep the complete package and the selection log with production. The director should read the [session guide](docs/voice/SESSION_GUIDE.md) and [supervisor notes](docs/voice/SUPERVISOR.md) before separating role folders. Only use cleared adult performances for child sound elements.

```sh
python3 tools/audio/production.py build/private_audio/HighWaterHotline_Voice.zip --campaign
python3 tools/audio/production.py build/private_audio/HighWaterHotline_Voice_Standalone.zip
```

Cast Cal first. The revised readings of “Cider” distinguish the question from the turn. His repeated unit number can still sound rehearsed, the strain can sound pitched, and Kit’s checklist sometimes falls on a regular beat. Have another reader play dispatch. Record the scene straight through before cutting individual files. Keep one actor across the school pickup, the emergency, the detour and the later calls.

| Session | What to listen for |
| --- | --- |
| `cal_early`, `bus_present`, `bus_clue`, `cross_cider`, `bus_warn` | Let the boy overhear the promise about his rabbit. On the second call, Cal is busy cleaning the wheel. The concern arrives at “Why?” The first “Cider” identifies the crossing. The next confirms a turn he has already begun. |
| `bus_river_1`, `bus_river_3`, `bus_river_6` | The synthesized catch in “please” still lands on a pitched vowel. With a light prop handset and an easy spring handle, let the effort interrupt a word. Keep “can’t” unmistakable. Turn toward the passenger and wait for her to look up before repeating “the light.” |
| `bus_saved`, `bus_confirm`, `cal_ridge`, `cal_aftermath`, `c5_sign_0` | The second “all nine” is for Cal himself. Let relief carry into his next “Seven.” When he calls about the rabbit, he expects dispatch to remember the boy. Let him find the month of the inspection in his own time. Leave the latch unexplained. |
| `medic_blocked`, `medic_ridge`, `medic_explain` | Lenora knows how long it takes to walk the bridge. Have her listen to the answer before she asks for help. Let her lose that professional rhythm at “Oh, Ora.” |
| `handover_0`, `handover_3`, `handover_4`, `handover_6`, `c5_lights_danger_3` | Kit still lands some instructions on a regular beat. Give him the actual checklist and let him find the next item. Smile about the cup. Remember the last warning as his hand reaches for Stop. Later, let “feeds” and “too” come out in the same urgent breath. |
| `window_warning_0`, `self_0`, `behind_0` | Record with one dispatcher. Move closer to the microphone as the voice softens. Keep the short vowel in “book” and the ordinary kindness of “You can go home.” Preserve the gap for the hand and the chair. |

The sheet’s `reference_seconds` includes sound effects. In `bus_river_3` the voice and its margins occupy 4.38 s. In `cal_aftermath_1` they occupy about 4.04 s. The mixer adds 1.78 s for the latch to each clip. Check the result on the red line, on the beige callback and in the CRT’s earlier and revised recordings. Read the voice log afterward to check the speaker labels and exact words.

`python tools/audio/sessions.py /path/to/private/sheets --campaign` exports one UTF-8 CSV per performer. The dispatcher and Operator have a shared sheet. Each row contains the spoken text, adjacent dialogue, direction, timing and expected filename. Campaign sheets include the incoming call time, personal question or decision that led to a line. Omit `--campaign` for the opening and aftermaths. Use `--performances /path/to/dry` to compare replacement WAVs with the mix. Add `--recorded-only` to a mix command to disable synthetic fallback for selected lines.

`python tools/audio/trailer.py build/private_audio` writes a private 60-second sound edit, score stem and SRT. For the 24 fps in-engine cut, add `--sync-dial` and render to a separate folder. The four tones follow frames 485, 494, 503 and 512, with the CALL button at 521. Both cuts keep the same dialogue, score and captions. Verify timing after dialogue edits.

After encoding, run `python tools/audio/test_trailer.py build/trailer build/HighWaterHotline.mp4` with the synced audio folder and the private movie. This uses FFmpeg and FFprobe to compare the English captions, stereo mix, mono dialogue and audible evidence with the masters. It also checks that the five key sounds coincide with the visible highlights in the 1080p keypad shot.

## Extended shift

Four brief aftermaths in `game/sound/coda.json` use `game/sound/coda/`. The campaign shares the opening calls with the demo. New scenes in `game/campaign/lines.json` start with `c2_` through `c6_`. Their recordings, score and equipment live under `game/sound/campaign/`. Each recording bank has its own manifest.

Each line supplies `speaker` and `text`. Use an empty speaker, a descriptive caption and a `cue` for a sound clue. For speech, optional fields are `say` for pronunciation, `channel` for phone, radio, tape or local and `delivery` for urgent, panic, tired, grief, relief or whisper. Check the take in headphones after any change. A changed mix recipe requires forcing the affected IDs with `--only`.

```sh
python tools/audio/campaign.py
python tools/audio/underscore.py
python tools/audio/mix.py "$MODELS" --campaign --changed
python tools/audio/verify.py --campaign
python tools/audio/test_signals.py --campaign
python tools/audio/test_sessions.py
godot --headless --path game --import
godot --headless --path game --script ../tools/audio/test_audio.gd -- --campaign
godot --headless --path game --script ../tools/audio/test_score.gd
godot --headless --path game --script ../tools/audio/test_mix.gd -- --campaign
godot --headless --verbose --path game --fixed-fps 60 --time-scale 6 --script ../tools/audio/test_overlap.gd -- --campaign
```

`tools/audio/clues.py` scores individual captioned details. The empty reel runs back the actual preceding performance. A repeated sob reuses the same sound on both lines. The room on the call has the same ballast hum as the room around you.

The score uses brief phrases separated by minutes of room tone. Keep the opening free of musical accents. Later edits can receive a low accent after 3.5 seconds of quiet, at most once every 218 seconds within a chapter. A long call lets the accent expire. Chapter four answers each note nine seconds later. Chapter five leaves space for the door. The seven closing arrangements use different intervals and instrumentation. Calls and intentional silence take priority. Music follows the ambience level. At the switchboard, loaded lines raise the rack noise, a loss of mains brings up the battery inverter and the rubber mats soften the player's footsteps. The flood grows audible under the door as the valley level rises.

## Provenance and verification

[Hexgrad Kokoro v1.0](https://huggingface.co/hexgrad/Kokoro-82M) lists Apache 2.0 weights. [Kokoro ONNX](https://github.com/thewh1teagle/kokoro-onnx) lists MIT for the authoring wrapper. No model weights or authoring libraries ship. Voice styles are blended for fictional characters. No real speaker reference recordings were supplied. Review the synthetic-content disclosure and voice clearances before release.

`verify.py` checks script correspondence, decoded lengths, peak margin and signal presence. The Godot caption test checks the loaded resource path, looping, subtitle text and reading time for each take. It also exercises pickups, emitters, menu score, silence and bus teardown. The real-time mix test captures the master bus internally to measure bell direction, dial frequencies, pause and resume, the last warning, silence, knocks and peak levels.

`test_visitor.gd` stages a real-time final warning and a view through the glass. It checks the deadline, right wrist, covered mouthpiece, speech bus, chair, master output, captions, two interrupted restores and a second look. The output comparison measures the in-engine mix before device latency. Use a normal frame cap such as 24 or 60 for this test. A fixed simulation rate can run ahead of audio playback.

`test_playback.gd` compares Kit’s final “wall map” against the actual speech bus at 15, 24, 30 or 60 fps. Run at normal speed. A silent or disconnected output keeps the original caption timer. A late voice has startup grace of 34% of the line or 1.8 s, whichever comes first. Only a voice that has advanced in the last 340 ms and reached at least 60% of elapsed caption time can extend beyond that grace. The hard limit is the recording length divided by 0.60. The latch captions follow a delayed recording too. Explicit skips and hang-ups still stop a line immediately.

The ordinary playback test drives captions 10% faster than the frame clock. A shared computer can run its mixer even slower. Check that the device is still delivering the word on every frame beyond grace, and finish sampling before judging the match. The separate `--slow-output` run steps from the captured sample count at a fixed 1.39 ratio. Both require a final-word match above 0.94 and no discarded capture frames.

`test_signals.py` measures the encoded bell strikes, radio tones and recurring evidence in the sound files. The overlap test exercises rapid playback, clock reversals and three mixer lifetimes. Use `await sound.drain()` before quitting a live scene. It lets the audio device release stopped streams even when simulated time runs faster than the speakers.

For an optional intelligibility check, install `faster-whisper==1.2.1` in the authoring environment. Run `python tools/audio/recognize.py /path/to/local/model --only bus_river self` with a local copy of [faster-whisper-base.en](https://huggingface.co/Systran/faster-whisper-base.en). Use `--campaign --only c4 c5` for chapters four and five. Omit `--only` to review the selected bank. Compare discrepancies by ear, particularly names and numbers. Recognition output and meters cannot judge emotional authenticity or replace listening on consumer hardware.
