# The hunt for hidden faults

Ten readers took the delivered version 0593503 apart, each through one lens (goals, controls, the first ten minutes, saves, speed, dead ends, dread, Windows, sound). A second reader tried to refute each finding. What they measured in the running game says so; what they only read in the code says so too. This is the list to repair from, sorted by who repairs it.

Rules for every repair:

1. **No step may be added to or taken out of a list in `night.gd`.** A saved night keeps only the number of its step. Change a step in place, or do it beside the list.
2. A night saved in 0593503 has to go on. A new key in `dump()` needs a default in `restore()`.
3. The repair has to fit into a small update: no new `class_name`, no new shader global, no project setting unless it is named here.
4. A proposed repair is a proposal. Look at the code and at the running game first, and reject the finding if it does not hold.
5. The word in the goal line, the hint of Kit's voice and the thing's own name have to say the same.

The second reader's word stands under a finding where it is in already.

## The school {school}

The helper of this place has worked through these, and it is merged.

### goals_a-1 · Owen's door punishes a player who comes back knowing the rabbit's name: having read BISCUIT without pressing E on the card, she can only knock, the second knock costs a minute and the fourth loses the boy.

*hurts, sure 0.9*

- **Where:** game/town/school/place.gd:193-198, 298, 506 (kindergarten, goal "Find out what his rabbit is called.")
- **Seen:** 1. Owen asks "What's my rabbit called? The man said you'd know." 2. She looks at the cage. The label says "Name card: BISCUIT" and the word is printed on the card itself. That is what the goal asked for, so she walks back (about 6 m) without pressing E. 3. The goal still says "Find out what his rabbit is called." She uses his door: he asks again, and no answer "Biscuit" is offered. 4. She uses it again: "That cost a minute." Again: "That's two. There isn't a third." Again: Owen is lost. Measured from save step54 (run2.txt): knock 1 free, knock 2 slips 1, knock 3 slips 2, knock 4 lost ["owen"].
- **What it does to the player:** This is the first rescue, so every player gets here. She has solved the riddle and is punished without a reason. DESIGN.md:110 says he opens to somebody who knows his rabbit, and INTERFACE.md:247 allows this mistake only after Owen has said that he does not open, which he never says. Only Kit's second and third hints (T) point to the card.
- **Proposed:** school/place.gd: add `var read := false` and `func looked(what: String) -> void: if what=="card": read = true` (the host calls it after 0.6 s of looking, host.gd:592-593). Line 193 becomes `elif not (card or read):`, line 298 `if card or read`, and `read` goes into dump() and restore(). Her knock then pushes the card under as if she had taken it. One-line alternative, line 196: `if pressed<3: night.say("owen_ask" if pressed==1 else "owen_ask_3")`, so Kit names the card before anything costs.

- **Second reader:** It is real. Not dealt with anywhere. game/town/school/place.gd:193-198 asks only for `card`, and `card` is set only by E on the card (166-169). The host reports every thing her eyes rest on for .6 s (host.gd:585-593 -> town.looked -> place.looked), but the school has no looked(), only the empty one in game/town/place.gd:50. The name is on the glass without E (506 `named("card","Name card: BISCUIT")`) and printed on the card. First helper's run2.txt, step54: knock 1 only repeats the question, knock 2 = slip 1, knock 3 = slip 2, knock 4 = lost ["owen"]. What speaks against it: the prompt reads "E    Name card: BISCUIT" the first times, so many will press E; Kit warns after the first slip; the third T says "Biscuit. Push the card under his door." So one lost minute is likely, losing the boy is unlikely.
- **Better repair:**

      game/town/school/place.gd (line numbers of the tree; 0593503 is 1-2 lower).
      1) After line 29 add: `var read := false			# her eyes have rested on the name in the cage`
      2) Line 193 `	elif not card:` -> `	elif not card and not read:`
      3) First line of the `else:` branch at 199, before the comment: `		if not card: night.note("Rabbit: Biscuit."); night.tell("card"); night.clack(1)`
      4) Before `func heard(scene: String) -> void:` (206) add `func looked(what: String) -> void:` / `	if what=="card" and eye().distance_to(Plan.CARD)<2.6: read = true` (the distance is needed: player.seen() reaches 9 m, nobody can read the card from there)
      5) Line 298 -> `	if card: return "Push the card under Owen's door."` / `	return "Tell Owen what his rabbit is called." if read else "Find out what his rabbit is called."`
      6) dump(), line 308: `"pressed":pressed,"rolled"` -> `"pressed":pressed,"read":read,"rolled"`. restore() takes only keys that are there, so saves of 0593503 stay good (read = false).
      Tried in the running game, scripts changed only in memory (goals_a_check/run1.txt): one second on the card -> goal "Tell Owen what his rabbit is called."; read survives save and load; one knock -> passed, no slip, the note is on the pad; the robot finishes the school. His mistake still works (0 -> 1), because school/solve.gd wrong() never looks at the card. Could break: only the save comparison and the goal texts: tools/town/walk.sh with school/walk.txt (expects "rabbit" and "under Owen's door", both still true, also saves and loads), `python3 tools/town/qa/whole.py shut --lose school`, `whole.py shut --saves`. All repairs of this list as one patch that fits the tree: goals_a_check/repairs.diff (patch -p0 inside game/town).

### goals_a-8 · Kit's hints do not move on with the work: when she has to fetch the bottle he tells her to put it down and to lay the plank she has already laid.

*small, sure 0.95*

- **Where:** game/town/motel/place.gd:1194; the same in game/town/school/place.gd:305
- **Seen:** Measured with T at the saved steps (run1.txt, run2.txt). Goal "Go back for the oxygen bottle." (plank laid): "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap." Goal "Lay the plank over the gap." (plank in her hands): the same three. Beside the truck, 26 m before the walkway, he asks by himself after 40 s "What did that last step sound like?" Goal "Push the card under Owen's door." (card taken): "Where would a rabbit live?", "There's a cage by the window. Read the card."
- **What it does to the player:** Whoever presses T is unsure. She is told to do what she has just done and thinks it did not count. The trainer is meant to be the one who knows where she stands.
- **Proposed:** motel/place.gd line 1194, split: `"look","plank": return ["catwalk_1" if _on_walkway(here()) else "catwalk_there","catwalk_2","catwalk_3"]`, `"lay": return ["catwalk_3"]`, `"bottle": return ["catwalk_there"]`. school/place.gd line 305: `return ["owen_ask_3"] if card else ["owen_ask_1","owen_ask_2","owen_ask_3"]`. All lines are recorded already.

- **Second reader:** It is real. game/town/motel/place.gd:1194 gives the same three scenes for "look", "plank", "lay" and "bottle"; school/place.gd:305 gives owen_ask_1 to 3 whether she has the card or not. First helper's runs: step91 "Go back for the oxygen bottle." -> "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap."; step90 and step55 the same kind; beside the truck he asks about the last step by himself after 40 s. Only somebody who asks or stands still hears it, and nothing is lost by it.
- **Better repair:**

      game/town/motel/place.gd line 1194 -> four lines:
      `		"look": return ["catwalk_1" if here().z<LOOSE else "catwalk_there","catwalk_2","catwalk_3"]`
      `		"plank": return ["catwalk_1","catwalk_3"] if here().z<LOOSE else ["catwalk_3"]`
      `		"lay": return ["catwalk_3"]`
      `		"bottle": return ["catwalk_there"]`
      (LOOSE is the board that rocks; before it there is no last step to ask about.)
      game/town/school/place.gd line 305 -> `	return ["owen_ask_3"] if card or read else ["owen_ask_1","owen_ask_2","owen_ask_3"]` (without the repair of the first finding leave out `or read`).
      All scenes are recorded. The shorter lists are safe: the hint takes scenes[mini(helped,size-1)].
      Tried in the game (run1.txt step89): beside the truck "Nobody can carry that and a light. ...", then "Put it down. Go ahead with the light.", then the plank; with the light down the last step, then the plank; with the plank in hand only the plank; with the plank laid only "Nobody can carry that and a light. So it'll have to be one, then the other." No test reads these lists. Tests: motel_out/walk.txt, school/walk.txt.

### goals_a-9 · In the school Kit asks "Which side did he answer from?" before anybody has answered, and gives the same way-finding hints while she already stands at Owen's door.

*small, sure 0.9*

- **Where:** game/town/school/place.gd:304
- **Seen:** 1. She pulls the gray switch; the goal is "Find Owen." The roll call starts only further down the corridor. 2. If she stands still, Kit says by himself after 30 s "Which side did he answer from?"; T brings the same (save step52, run2.txt). Nobody has called or answered yet. 3. Later Owen asks "Who is it?", the goal is "Tell Owen who you are." and two answers are on the screen. T again brings "Which side did he answer from?", "Past the fish. Under the sun.", "Left at the end. Kindergarten. Third little door." (save step53).
- **What it does to the player:** She thinks she missed something she could not have heard yet, or that this is the wrong door, on her very first mission.
- **Proposed:** school/place.gd line 304, instead: `if not rolled: return ["school_find_2","school_find_3"]`, `if talk==0: return ["school_find_1","school_find_2","school_find_3"]`, `if talk==1: return [""]`.

- **Second reader:** It is real. game/town/school/place.gd:304: `if talk<2` gives school_find_1 to 3 from the moment the power is off, but the roll call starts only at x<9.5 (261-262) and Owen answers in it. First helper's run2.txt step52: after 30 s of standing Kit says by himself "Which side did he answer from?", nobody has called yet; step53, with Owen's "Who is it?" and two answers on the screen, the same three way-finding hints. Only somebody who stands still or asks hears it; the other two hints are right.
- **Better repair:**

      game/town/school/place.gd line 304 -> three lines:
      `	if not rolled: return ["school_find_2","school_find_3"]`
      `	if talk==0: return ["school_find_1","school_find_2","school_find_3"]`
      `	if talk==1: return [""] if here().distance_to(Plan.CUPBOARD[2])<4. else ["school_find_3"]`
      ([""] is the usual form for "only the pipe knocks and the goal comes forward". The distance is there because somebody who walks away from the question still needs the way back to the door; the proposal in HUNT.md would leave her without one.)
      Tried in the game (run1.txt): step52 "Past the fish. Under the sun.", "Left at the end. Kindergarten. Third little door."; step53 at the door only the knock, away from it "Third little door." `rolled` is saved already. No test reads this list. Test: school/walk.txt.

### saves-2 · Whoever saves at the live water in the school after the first, harmless shock is killed on Continue.

*hurts, sure 0.96*

- **Where:** game/town/school/place.gd:307-317 (dump and restore leave out _wary), 257-260; in the delivered 0593503 about three lines higher
- **Seen:** 1. She walks into the kitchen corridor up to the water. The first shock costs nothing: 'Not like that. Listen to it first.' 2. Nothing pushes her back. The invisible wall holds her at x 13.01, inside the bite zone (below 13.07), and only _wary protects her until she steps back past 13.37. 3. She presses F5, or leaves the night there, and later presses Continue. 4. _wary is false again, the water bites in the first frame, has('shocked') is set, and night.say() calls die('shock'). Measured: run1.txt part B (Continue, then 'Load the saved night': dead both times; after a step back before saving: alive) and run2.txt part K (the same with the black that a real graphics card brings).
- **What it does to the player:** She dies without having done anything, right at the first puzzle outside. A save made by hand there kills her every time it is loaded, and with two deaths already the night is lost.
- **Proposed:** school/place.gd restore(), before _set_out(): '_wary = live and night.has("shocked")'. Tried in run2.txt part K: she lives after Continue, can step back, and a second step into the water still kills her as intended.

- **Second reader:** It is real. The bar in the doorway holds her at x 13.011, inside the biting zone x < SHOCK_X+.05 (game/town/school/place.gd:258; 255 in 0593503). Only _wary keeps the water off her until she has stepped back past SHOCK_X+.35 (257). restore() does not set _wary, so the first light frame after a load says school_shock a second time, and the second one kills. Measured by the finder: dead two seconds after Continue (run1.txt B, run2.txt K). Kit has just told her 'Not like that. Listen to it first.', so this is a natural moment to save or to leave. It costs one of three lives and nine minutes, and a save by hand made there kills her at every load.
- **Better repair:**

      game/town/school/place.gd, restore(), between '_rolling = false' and the last '_set_out()' (lines 316-317, in 0593503 313-314):
      	# Saved at the edge of the water: it lets her step back first, as before the save.
      	_wary = live and night.has("shocked")
      It cannot make the water harmless: line 257 takes _wary away as soon as she is past 13.37, and everybody who comes in from outside passes there first.
      Tried: at x 13.011 after the shock, Continue, eight seconds later alive with 0 deaths; she steps back to 14.1, _wary is false; the second step into the water still kills.
      The helper's commit 1a69597 has the same line, so that commit only has to be in the update.
      Test: those four steps as a case of the school's walk, plus whole.py with --die school, which shows that the water still kills.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

- **Second reader:** It is real. game/town/school/place.gd:358-360 switches the mirror by position only. game/town/cells/mirror.gd:41 does so by height and direction of view only. game/town/cells/place.gd:404 and 408 make two lamps with shadow=true. town.gd gets only 'calm' from the settings (main.gd:367). The hint in options.gd:88 does say "of the station", so nothing false is promised, and both places are light compared with the station (school at most 96 draws, cells 326-427 by their READMEs). Only a slow PC notices it, in two of nine places. My run with the repair (hunt/speed_check/game.txt): setting off, the mirror of the school stops drawing and the water is told so; on again, both come back; the cells load without an error.
- **Better repair:**

      Only the mirror half.
      - game/town/town.gd after line 31: var mirrors := true	# Window reflections, in the settings. The water in a place is one, too.
      - game/main.gd after line 367 (town.calm = prefs.flash_reduce): 	town.mirrors = prefs.reflections
      - game/town/school/place.gd:358 new: 	var wet: bool = town.mirrors and at.x<19. and (at.z<6. or at.x<-8.2)   and below it: 	_pools.set_shader_parameter("mirrored",town.mirrors)
      - game/town/school/water.gdshader after line 12: uniform bool mirrored = true;	// Window reflections, in the settings.   and line 61: put the loop into if (mirrored) { ... }   Without this the last picture stays frozen in the water.
      - game/town/cells/mirror.gd:41 new: 	var seen: bool = eye!=null and get_parent().town.mirrors and eye.global_position.y>level+.02 and _in_sight(eye)   (river.gdshader:40 already turns black without a mirror)
      - tools/town/air/look.gd after line 35, the stand-in for the town: 	var mirrors := true
      Leave the shadow lamps alone. Without shadow the blue lamp in front of the door (range 9) would shine through the front wall into the office. That is worse than the cost.
      What could break: with the setting off the school's water turns black at a flat angle; look at one picture of it. The headless run does not compile shaders, so stage shaders is needed, then warm and travel.

## The motel {motel}

The helper of this place has worked through these, and it is merged (543c3945).

### goals_a-2 · While she has Ora on the telephone, and again when Ora stands in the door behind her, the goal line orders "Drive to Fire 2 for Ora."

*hurts, sure 0.97*

- **Where:** game/town/motel/place.gd:1186-1190, with game/town/host.gd:1119-1120 and game/town/night.gd:902
- **Seen:** 1. The valve is open, the telephone in room six rings, she lifts it. 2. For the stages "asks", "answer" and "stands" the motel's goal() is empty, so the night's own goal shows through. 3. Beside the two answers "Drive to Fire 2 for Ora." comes up in large letters and stays until she has answered and Ora has finished. 4. Then "Stay with him." 5. The door opens behind her, Ora stands there, and "Drive to Fire 2 for Ora." comes up large again. Measured from save step94 (run1.txt): front goal at full strength with the answers on offer, and again 1.4 s after Ora appears. If Alice still waits, the code makes it "Drive to West Bench for Alice, or to Fire 2 for Ora."
- **What it does to the player:** She is at Fire 2, in that room. With the goal line on (the default) every player sees it. It contradicts "Stay with him." and Ora's "Don't you leave him." Whoever obeys walks back over the river, and nothing goes on until she is in the room again. It also puts large false letters over the best scare of the mission.
- **Proposed:** motel/place.gd line 1186: `"wait","asks","answer","coming","stands": return "Stay with him."`. Line 1188: `"gone","along": return "Take Ora across to the truck."`. Then nothing changes on the screen when she appears.

- **Second reader:** It is real. game/town/motel/place.gd:1186-1190: the stages "asks" and "answer" fall through to `return ""`, "stands" returns "" on purpose. An empty place goal lets the night's goal through (host.gd:1119-1120), and that is _free_goal() with "Drive %s." (night.gd:902). No other place does this in the middle of its work; the exchange has a comment about exactly this trap (exchange/place.gd:326). It needs no unusual behaviour: every player gets it. First helper's run1.txt, step94: the false order stands large beside the two answers and comes forward again 1.4 s after Ora stands behind her.
- **Better repair:**

      game/town/motel/place.gd, goal().
      Line 1186 `		"wait","coming": return "Stay with him."` -> `		"wait","asks","answer","coming","stands": return "Stay with him."`
      Line 1188 `		"stands","gone","along": return "Take Ora across to the truck." if _s.stage!="stands" else ""` -> `		"gone","along": return "Take Ora across to the truck."`
      Because the text does not change from "answer" to "stands", nothing comes to the front and nothing gives Ora away.
      Tried in the game (goals_a_check/run1.txt, step89 and step94): rings "Answer the telephone.", asks/answer/coming/stands "Stay with him.", gone "Take Ora across to the truck."; 1.6 s after she stands there the line is small and unchanged; the motel ends without a slip. Nothing else reads these texts except tools/town/motel_out/walk.txt and wrong.txt (`expect goal telephone`, `Stay`, `Take Ora`, all still true). Tests: these two walks and `whole.py shut`.

### goals_a-4 · At the gap Kit says "Put it down and look.", but the key the player's page names for putting down (E) does nothing there, and the next try in the dark kills her.

*hurts, sure 0.8*

- **Where:** game/town/motel/place.gd:863-877, 807, 1181; docs/town/PLAY.txt:28 and 46
- **Seen:** 1. She carries the bottle onto the walkway in the dark and is stopped at the gap: "That's far enough. Put it down and look." 2. PLAY.txt says "E / click  Use, pick up, put down". She presses E straight ahead and at the boards: nothing. 3. She steps back a good metre and walks forward again: she falls. Measured from save step89 (run1.txt): still in her arms after both presses, then deaths 1, died "fall". Only F (or picking up the plank) puts the bottle down. The goal stays "Get the oxygen across to the Pine Rest.", and no key is shown.
- **What it does to the player:** One of her three lives and the whole trip from the desk again. She was warned of the gap, but not of how to do what he asks, and the page names the wrong key. DESIGN.md says that F sets it down; the player is never told.
- **Proposed:** motel/place.gd line 1181: `"look","plank": return "Put the bottle down and look. {light}" if _s.carry and _edge>0 else "Get the oxygen across to the Pine Rest."` (hud.gd:354 fills in the player's own key). PLAY.txt: "F  Flashlight, puts down what you carry"; the same for Y on the controller.

- **Second reader:** It is real. game/town/motel/place.gd:807 puts the bottle down only when the flashlight goes on; 863-879: the first foot over the edge gives the warning catwalk_gap, one metre back arms it (_edge = 2), the next step in the dark is die("fall"). use() does nothing with full arms on the walkway unless the loose plank is under her eyes. docs/town/PLAY.txt:28 and 46 name E / A for "put down", line 31 names F only "Flashlight"; the goal stays "Get the oxygen across to the Pine Rest." First helper's run1.txt step89: E twice nothing, one step back and forward = death "fall". What speaks against it: "look" makes many people press F by themselves, and that works. It still can take one of her two spare deaths without having told her the key.
- **Better repair:**

      game/town/motel/place.gd line 1181 `		"look","plank": return "Get the oxygen across to the Pine Rest."` -> `		"look","plank": return "Press {light} to put the bottle down and look." if _s.carry and _edge>0 else "Get the oxygen across to the Pine Rest."` ({light} is filled in by hud.with_keys, hud.gd:347 and main.gd:1351: F, Y or her own key; 432 of 640 points wide).
      docs/town/PLAY.txt, same columns, at most 72 characters: line 31 `R          Hear the call again       F           Light, sets a load down`; line 48 `Y          Light, sets a load down   D-pad up    Ask him`. Leave the E and A lines as they are: E does put down a receiver (host.gd:1100-1103) and the bottle at its place in room six (motel 598). PLAY_FIRST.txt needs nothing, there is no load in the first part.
      Tried in the game (run1.txt step89): foot over the edge, Kit's words, then large "Press F to put the bottle down and look."; F -> bottle down, light on, the old goal is back. _edge is not saved, so after a load the old goal stands until the next warning, never a wrong one. Tests: motel_out/walk.txt and wrong.txt (`expect goal oxygen` at the start, `bottle` later stay true), `whole.py shut --die motel`.

### goals_a-8 · Kit's hints do not move on with the work: when she has to fetch the bottle he tells her to put it down and to lay the plank she has already laid.

*small, sure 0.95*

- **Where:** game/town/motel/place.gd:1194; the same in game/town/school/place.gd:305
- **Seen:** Measured with T at the saved steps (run1.txt, run2.txt). Goal "Go back for the oxygen bottle." (plank laid): "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap." Goal "Lay the plank over the gap." (plank in her hands): the same three. Beside the truck, 26 m before the walkway, he asks by himself after 40 s "What did that last step sound like?" Goal "Push the card under Owen's door." (card taken): "Where would a rabbit live?", "There's a cage by the window. Read the card."
- **What it does to the player:** Whoever presses T is unsure. She is told to do what she has just done and thinks it did not count. The trainer is meant to be the one who knows where she stands.
- **Proposed:** motel/place.gd line 1194, split: `"look","plank": return ["catwalk_1" if _on_walkway(here()) else "catwalk_there","catwalk_2","catwalk_3"]`, `"lay": return ["catwalk_3"]`, `"bottle": return ["catwalk_there"]`. school/place.gd line 305: `return ["owen_ask_3"] if card else ["owen_ask_1","owen_ask_2","owen_ask_3"]`. All lines are recorded already.

- **Second reader:** It is real. game/town/motel/place.gd:1194 gives the same three scenes for "look", "plank", "lay" and "bottle"; school/place.gd:305 gives owen_ask_1 to 3 whether she has the card or not. First helper's runs: step91 "Go back for the oxygen bottle." -> "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap."; step90 and step55 the same kind; beside the truck he asks about the last step by himself after 40 s. Only somebody who asks or stands still hears it, and nothing is lost by it.
- **Better repair:**

      game/town/motel/place.gd line 1194 -> four lines:
      `		"look": return ["catwalk_1" if here().z<LOOSE else "catwalk_there","catwalk_2","catwalk_3"]`
      `		"plank": return ["catwalk_1","catwalk_3"] if here().z<LOOSE else ["catwalk_3"]`
      `		"lay": return ["catwalk_3"]`
      `		"bottle": return ["catwalk_there"]`
      (LOOSE is the board that rocks; before it there is no last step to ask about.)
      game/town/school/place.gd line 305 -> `	return ["owen_ask_3"] if card or read else ["owen_ask_1","owen_ask_2","owen_ask_3"]` (without the repair of the first finding leave out `or read`).
      All scenes are recorded. The shorter lists are safe: the hint takes scenes[mini(helped,size-1)].
      Tried in the game (run1.txt step89): beside the truck "Nobody can carry that and a light. ...", then "Put it down. Go ahead with the light.", then the plank; with the light down the last step, then the plank; with the plank in hand only the plank; with the plank laid only "Nobody can carry that and a light. So it'll have to be one, then the other." No test reads these lists. Tests: motel_out/walk.txt, school/walk.txt.

### saves-7 · After a save in the middle of a call inside a place, the voice and the answers go on although the receiver lies on the hook.

*small, sure 0.92*

- **Where:** game/town/motel/place.gd:479-507 (stage goes back to 'rings', the line and the answers of the story stay); game/town/exchange/place.gd:392-408 (nothing is plugged in after a load), 245-246 (_answer)
- **Seen:** Room six: 1. Ora speaks on the telephone and she saves. 2. After Continue the telephone rings, and at the same time Ora's sentence 'I can hear him. Oh, God bless you, I can hear him breathing.' is heard with the receiver down. 3. She picks up and hears the same sentence again. If the answers were on the screen, they stand there while it rings; key 1 makes them vanish and nothing follows. At the board of the exchange: the three answers stand there although no cord is in and the headset is off, and choosing one does nothing. Measured: run2.txt part H and run1.txt part X.
- **What it does to the player:** The quietest and eeriest call of the night comes twice and shows its workings, and answers on the screen do nothing. Nobody gets stuck: it goes on once she picks up or plugs in again.
- **Proposed:** motel restore(), before _show(): if _s.stage is 'rings', 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("six_phone"))'. exchange restore(), before _show(): 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("line_"))'. Ask has_method("_cut") first because of the stand-in nights of the tools. Not tried in the game.

- **Second reader:** It is real. Motel: restore() sets the stage back to 'rings', but the sentence and the answers of the story stay (game/town/motel/place.gd:479-507). Exchange: nothing is plugged in and the headset is off after a load, but works.saying and the answers remain (game/town/exchange/place.gd:392-408). Measured by the finder: run2.txt part H, run1.txt part X. Ora is heard while the telephone rings, and the same sentence comes again when it is picked up; answers stand there that do nothing. Nobody gets stuck.
- **Better repair:**

      game/town/motel/place.gd, restore(), between line 506 (if _lost() and _s.stage!="over": _empty()) and the last _show():
      	# It rings again, so nobody speaks out of it yet, and nobody waits for an answer.
      	if _s.stage=="rings":
      		night.offer({})
      		if night.has_method("_cut"): night._cut(func(each: Dictionary) -> bool: return each.scene.begins_with("six_phone"))
      game/town/exchange/place.gd, restore(), after line 403 (if board.child_done and not freed: _quiet = 0.):
      	# The cord is out and the headset is off: nobody speaks, and nobody waits for an answer.
      	night.offer({})
      	if night.has_method("_cut"): night._cut(func(each: Dictionary) -> bool: return each.scene.begins_with("line_"))
      has_method is there because of the stand-in nights of the tools. _cut() inside a restore is safe: it only appends 'heard:...', which both places ignore at that moment, and a sentence that was cut is not given back by restored_speech(). Do not do the same in one central place for the booth in the yard, because its receiver stays up.
      Tried in both places, saved in the middle of the sentence and with the answers on the screen: silence and no answers after Continue, the call can be taken again and comes to its end, and at the board the first line can be cleared. The helper's commit 5d7033f repairs the exchange in the same way; I saw no commit for the motel yet.
      Test: the load cases of the motel and of tools/town/exchange/real.gd.

### windows-4 · "Reduce flashes" does nothing for the flickering lamps of the new places, although PLAY.txt and the setting promise it; the motel's neon flickers almost ten times a second.

*hurts, sure 0.92*

- **Where:** docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 (the promise); game/town/motel/place.gd:1110-1116, game/town/ride/place.gd:403, game/town/cells/place.gd:849-850, game/town/ride/roadside.gd:604
- **Seen:** 1. PLAY.txt says that Reduce flashes "softens lightning and flickering lamps". The setting says "Soften lightning and flickering lights." docs/town/INTERFACE.md:62 demands it for "the neon fir of the motel and for every lamp on the ride". 2. The player switches it on. The lightning becomes weaker (storm.gd:716). 3. In the new night only open_air.gd:585-592 and host.gd:488 read the setting. None of the four places above asks for it, and no test covers it. 4. At the motel the neon fir switches hard on and off. Every 13 seconds it flickers for half a second between 25 and 100 % by sin(_clock*61), which is 9.7 times a second. That goes to the court and into room six. When the truck sinks, its head lamps drop to 35 % 3.1 times a second for up to five seconds. In the cells the lamps dip to 45 % up to four times within a third of a second. I counted this from the formulas at 60 pictures a second (hunt/windows/flicker.py): at most 5, 4 and 4 falls within one second.
- **What it does to the player:** The usual limit for light-sensitive people is three flashes a second. Somebody who relies on this setting gets five within half a second at the motel, again and again.
- **Proposed:** motel/place.gd after line 1112: `if air.calm(): on = air.blink()`. ride/place.gd:403: `(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)`. cells/place.gd:850: `var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.`. ride/roadside.gd:604: `place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))`. All four fit into a small update. I have not run them.

- **Second reader:** It is real. I opened the places alone in the game, headless, and read the lamps 60 times a second with the setting off and on. As delivered both are the same: - motel fir (game/town/motel/place.gd:1109-1115): out for 0.9 of every 2.6 s, and every 13 s it flickers for half a second at 9.7 times a second, up to 5 flashes within one second, from full to dark - lamps of the sinking truck (game/town/ride/place.gd:403): up to 4 a second - flashers on the road (game/town/ride/roadside.gd:604): hard on and off, once a second - cells (game/town/cells/place.gd:850): up to 5 dips a second, to .45 - one that the finding does not have: the school when the hum comes back (game/town/school/place.gd:270), about 15 flashes a second for 0.4 s, down to .21  More than three flashes in one second is the usual limit for people with photosensitive epilepsy (WCAG 2.3.1).  The promise stands in docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 ("Soften lightning and flickering lights."). The switch exists and arrives in the town (game/main.gd:367 sets town.calm; game/town/open_air.gd:584-592 has calm() and blink()). These five lines do not ask for it.
- **Better repair:**

      Five lines, tabs as in the files:
      
      1. game/town/motel/place.gd, _blink(), new line after 1112 and before "if _dread>0.: on = 0.":
      	if air.calm(): on = air.blink()	# Reduce flashes: it swells and sinks.
      
      2. game/town/ride/place.gd:403 becomes:
      	return clampf((9.-_drowned)/3.,0.,1.)*(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)
      
      3. game/town/ride/roadside.gd:604 becomes:
      		place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))
      
      4. game/town/cells/place.gd:850 becomes:
      	var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.
      
      5. game/town/school/place.gd:270 becomes:
      		lamp_level(1,.12+.5*absf(sin(_flare*47.)) if _flare>4.55 and _flare<4.95 and not air.calm() else 1.)
      
      Tried in the real places, with the scripts changed in memory only; all five compile.
      - Setting on: no fall of the light any more, largest step between two pictures .01. The fir swells between .35 and 1, the truck's lamps only fade, cells and school burn steadily.
      - Setting off: the same numbers as delivered, so pictures and tests do not change. The fir still goes out before door six.
      
      The measurement is calm/calm.gd with run1.log. Only the picture tool tools/town/air/look.gd ever switches town.calm on; no test does.

### sound-4 · Before the door of room six everything is supposed to fall silent, and nothing changes for the ears.

*hurts, sure 0.92*

- **Where:** game/town/motel/place.gd:1123-1151 (_before_six), goal "Get into room six."
- **Seen:** She takes the key and walks up to door six. The code switches off the hum of the neon fir, then the ice machine after .8 s, then the hiss of the old bottle after 1.8 s: "Nothing is added, everything goes." But the rain on the gallery and the river run on at full level, and the three things that stop were already below them. Recorded at the door in the running game: -27.2 LUFS before, -27.2 LUFS after everything has been switched off. Only the bands at 63 and 79 Hz change, by 2 to 3 dB.
- **What it does to the player:** One of the few frights that are built up without showing anything works only for the eyes: two lamps go out. The held breath in front of the door is not there.
- **Proposed:** The shared sound has the means and no place uses it (out_there.gd:595, only()). After line 1128: `if town.sound: town.sound.only(_hiss,1.4)`. Wherever _dread is set to -1 (lines 476 and 1130): `if town.sound: town.sound.back(1.5)`. The first call was tested in the running game: from -27.6 LUFS, after one second only the bottle is left at -37, after two and a half seconds there is nothing.

- **Second reader:** It is real. The comment at motel/place.gd:1118-1122 says that everything goes, but _before_six() (1123-1151) only turns down the fir, the ice machine and the hiss, three loops at a point. The shared rain, the own rain, the river and everything else run on. Recorded: -25.7 LUFS before, -27.1 (between -26.7 and -27.7) during the whole seven seconds. Every player who opens room six passes here with the key in her hand. The means for it exists (only() in out_there.gd) and is not used. With the repair below, run in the real game: -28 LUFS at the start, -37 after 1 s, -52 after 1.8 s, nothing from 2.6 s on, until the key turns; then the storm is back within 1.5 s. The lamps already do their part, so nothing is broken, but the held breath before the strongest room is missing.
- **Better repair:**

      game/town/motel/place.gd, three insertions.
      (a) _before_six(), after line 1128 (level(_hum,-60.)), same indentation:
      		if town.get("sound"): town.sound.only(_hiss,1.4)
      (b) _before_six(), after line 1130 (_dread = -1.):
      		if town.get("sound"): town.sound.back(1.5)
      (c) _empty(), before line 476 (_dread = -1.):
      	if _dread>0. and town.get("sound"): town.sound.back(1.5)
      (c) is needed because _empty() ends the approach without passing (b), when Amos is lost in the ninth minute. It happens once per visit. It ends when the door opens, when she goes more than 6 m away, and on leaving, dying or loading (hush()). Her steps, the key, the door and his voice stay audible; his knock pauses for these seconds. Tests: tools/town/motel_out/check.sh, python3 tools/town/qa/whole.py open --saves, and once with --lose motel.

## Alice's house {house}

The helper of this place has worked through these, and it is merged.

### goals_a-3 · A tablet she has picked up is shown nowhere, and the next knock at Alice's door pushes it under and costs a minute.

*hurts, sure 0.9*

- **Where:** game/town/house/place.gd:441-449, 497-507, 519-532
- **Seen:** 1. On her way through the kitchen she presses E on "White tablets" or "Yellow tablets" on the lit table. A rattle, nothing on the screen, the tablets keep their name. 2. Upstairs Alice asks what she takes at ten. 3. She uses "Alice's door" once more, to hear it again or to answer. The door's name is unchanged, but the key now pushes the tablet: "That's for mornings. Go away." "That cost a minute." Measured from step79 (run1.txt). Also from step81 (run2.txt): white, cutter, then white again silently turns the half back into a whole one: "That's a whole one. He'd have told you." The cutter used before taking a tablet only clicks.
- **What it does to the player:** She loses a minute for something she did not know she was doing, and must go down and up again. Even somebody who read the chart correctly cannot see whether she holds nothing, a whole one, a half or the yellow one.
- **Proposed:** house/place.gd: a small `_in_hand()` with `named("knob",{"":"Alice's door","yellow":"Push the yellow tablet under the door","whole":"Push the whole white tablet under the door","half":"Push the half tablet under the door"}[pill])`, called after lines 442, 446, 532 and 923. In the "white","yellow" branch (441) first: `if what=="white" and pill=="half": return true`. Optional line at the table: `night.emit_signal("alert","You have a yellow tablet.")`, as the motel does with "Ora has it."

- **Second reader:** It is real. game/town/house/place.gd:441-443 only sets `pill` and plays a rattle; the names "knob" -> "Alice's door" and "gap" -> "Under the door" (335-336) never change; 506-507 pushes whatever she holds as soon as Alice has asked. house_yellow and house_whole slip by themselves (night.gd WRONG). First helper's run1.txt step79: yellow in hand, prompt "Alice's door", E -> "That's for mornings. Go away." and a slip; run2.txt step81: white, cutter, white again makes the half a whole one without a word. No note, no notice, no sign on the screen anywhere.
- **Better repair:**

      game/town/house/place.gd. New function before `func frame` (731):
      `## The name of her door says what the next press gives away.`
      `func _in_hand() -> void:`
      `	var gives: String = {"yellow":"Push the yellow tablet under","whole":"Push the whole tablet under","half":"Push the half tablet under"}.get(pill,"")`
      `	if not did.get("prove",false) or did.get("half",false): gives = ""`
      `	named("knob",gives if gives!="" else "Alice's door")`
      `	named("gap",gives if gives!="" else "Under the door")`
      and in frame(), after `	var at := here()` (732): `	_in_hand()`.
      The condition on prove/half matters: before she has asked and after she has the half, the same key does something else, so the name must not promise a push.
      Do not take the longer names proposed in HUNT.md: "Push the whole white tablet under the door" with its key is 363 points wide, the box is 340 (424 of 374 with strong contrast), so it runs out of the box; mine measure 228 to 247 (289 of 374 at most).
      Tried in the game (run1.txt step79, run2.txt step81): before she speaks "Alice's door", afterwards "E    Push the yellow tablet under", after white "whole", after the cutter "half"; after the wrong one is pushed "Alice's door" again; the house is finished to the end, answers included. named() only writes into a dictionary, so once a frame costs nothing. Optional: at line 442 leave a cut half alone when White is pressed again (`if what=="white" and pill=="half": return true` before it). Tests: tools/town/house/real.sh, `whole.py shut --lose house` (the robot's mistake is the yellow tablet and still counts).

### goals_a-6 · Asking Alice again at her door is free only once; each further press with empty hands costs a minute and the fourth loses her, though nobody has warned about the handle.

*hurts, sure 0.8*

- **Where:** game/town/house/place.gd:498-505, 895
- **Seen:** 1. Alice asks: "If the county sent you, you'd know what I take at ten." The goal says only "Show Alice you're no burglar." 2. She reads the chart, goes back up and wants to say "half of the white one". No answer is offered; the only key is E on "Alice's door". 3. E: Alice repeats her question. E: "That cost a minute." E: "That's two. There isn't a third." E: Alice is lost. Measured from save step81 (run2.txt): lost ["alice"] at the fourth press.
- **What it does to the player:** Who wants to hear the question again, or to answer it, is treated as a burglar. INTERFACE.md:248 allows this mistake only once Alice has said that she hears somebody at the handle; she never says it (a handle is only heard in her first call). Her question does not stay on the screen either.
- **Proposed:** house/place.gd line 505: `else: night.say("house_prove")` instead of `_slip()`; the whole and the yellow tablet stay as this place's mistakes. Line 895: "Bring Alice what she takes at ten." instead of "Show Alice you're no burglar."

- **Second reader:** It is real. game/town/house/place.gd:498-505: `did.again` lets one question through, after that _slip(). First helper's run2.txt step81: E 1 free, E 2 slip, E 3 slip 2, E 4 lost ["alice"]. It is meant that way (docs/town/INTERFACE.md:248: "once she has said that she hears somebody at it"), but no recorded line says that, and the project's own rules forbid it: 243 (a mistake must have been called wrong beforehand) and 232 (a locked door tried is not a mistake). Her question does not stay on the screen, so pressing again is how one hears it again. What speaks against it: Kit warns after the first and the second one. The mildest of the "hurts".
- **Better repair:**

      game/town/house/place.gd, replace lines 501-505 (comment, `if not did.get("again",false):`, `did.again = true`, `night.say("house_prove")`, `else: _slip()`) by
      `			# She says again what she wants to know. Nobody has said that asking is wrong.`
      `			night.say("house_prove")`
      Tried in the game (run1.txt step81): five presses, each time her question, no slip. night.say blocks only while the same scene is being spoken, so it cannot pile up. Alice can still be lost: whole tablet, yellow tablet and the stair remain; the robot's mistake (yellow tablet) still counts, 0 -> 1. An old save with did.again does no harm. Leave the goal "Show Alice you're no burglar." as it is, house/walk.txt expects "no burglar". Bring up to date: INTERFACE.md:248 (take the handle out) and tools/town/house/slips.txt (its handle no longer counts; it only prints the number, nothing fails). Tests: tools/town/house/real.sh, `whole.py shut --lose house`.

### goals_a-7 · "Wait for Alice downstairs.": at the foot of the stair, exactly where walking down leaves her, Alice never comes, nothing is heard, and going up to look costs a minute.

*hurts, sure 0.88*

- **Where:** game/town/house/place.gd:643-654, 898, 906, 880-885
- **Seen:** 1. "You go first." She holds W and ends at the foot of the stair (-2.41, -5.38). 2. She turns round, looks up the stair and waits. That spot counts as "by the stair", so Alice's walk never starts. 3. Measured from save step84 (run2.txt): 70 s there, Alice still on stair 12, no step and no word; T brings only the knocking pipe. 4. She goes up to look: after 1.25 s of W it counts as a mistake, though Alice has not taken one step. 5. Once she stood in the parlor, Alice had come and spoken after 13 s.
- **What it does to the player:** The natural place to wait is the one place where the game stands still, and neither the goal, Kit nor a sound says so. The natural reaction then costs a minute. The robot always waits in the parlor, so the tests cannot see it.
- **Proposed:** house/place.gd line 898: "Wait for Alice in the parlor." Line 646: `elif did.get("below",false) and stair<12 and at.x<-1.9 and ...`, so it only counts once she has started down. In _nudge() add `elif did.get("boots_gone",false): play("wood",_tread(12))`.

- **Second reader:** It is real. game/town/house/place.gd:650-654: `by_stair := at.x<-1.55 and at.z<-4.` holds Alice back, and the foot of the stair is (-2.41, -5.38), inside it. 645-649: going back up past the fifth stair slips, whether she has set out or not. 906: the hint is [""], so T only knocks. First helper's run2.txt step84: held W ends at (-2.41, .36, -5.38); 70 s there, Alice still on stair 12, nothing heard; going up = slip; in the parlor she comes and speaks after 13 s. "Downstairs" is true for the foot of the stair, so the player does what she is told. The robot always waits in the parlor, so the tests cannot see it.
- **Better repair:**

      game/town/house/place.gd.
      Line 898: `"Wait for Alice downstairs."` -> `"Wait for Alice in the parlor."` (289 of 640 points).
      Line 646: `	elif did.get("below",false) and at.x<-1.9 and at.y>_tread(6).y-.05:` -> `	elif did.get("below",false) and stair<12 and at.x<-1.9 and at.y>_tread(6).y-.05:` (12 is the landing, line 45; so it only counts once she has set out).
      Tried in the game (run1.txt step84): the goal names the parlor at the foot; up again with Alice on 12 costs nothing; in the parlor she comes; up against her on 9 costs the minute as before (slips 1); Alice is brought out. Her walk itself is untouched. house/walk.txt `expect goal wait for alice` stays true. tools/town/house/slips.txt goes up again after `wait 1`, before Alice has set out (2.2 s plus .95 s a stair): make it `wait 4`, otherwise it no longer shows the mistake. Tests: tools/town/house/real.sh, `whole.py shut --lose house`.

### dead_ends-6 · Alice never comes down while the player waits at the foot of the stair, which is exactly where walking down leaves her.

*hurts, sure 0.95*

- **Where:** (a log of the hunt) (_descend, by_stair in 650), 880-885, 898
- **Seen:** Already in HUNT.md as goals_a-7; measured here independently. 1. 'You go first. I don't like anybody behind me on the stairs.' She holds W for 3.5 s and stands at (-2.41, -5.38). 2. That spot counts as 'by the stair', so Alice's walk never starts. A minute later Alice is still on stair 12, the goal says 'Wait for Alice downstairs.', and T brings nothing. 3. One second further into the next room, and Alice has come after 17 s. 4. By the code (lines 645-649) going back up to look is a mistake each time, and the third one loses her. run1.txt, part stair.
- **What it does to the player:** She does what the goal says in the most natural spot, and the house stands still without a sound. The natural reaction, going up to look, costs minutes and in the end Alice.
- **Proposed:** house/place.gd:898: 'Wait for Alice in the parlor.' instead of 'Wait for Alice downstairs.' And at the end of _nudge(): `elif did.get("boots_gone",false): play("wood",_tread(12))`, so she hears that Alice is still up there. Not tried in the game.

- **Second reader:** It is real. Read: house/place.gd:650 `by_stair := at.x<-1.55 and at.z<-4. or at.y>FLOOR+.5`. While that is true, 652-654 set _waits to 0 and return, so Alice never takes a step. Whoever holds W down the stair stops at about (-2.41, -5.38), inside that area. The goal then says 'Wait for Alice downstairs.' (line 898), and she is downstairs. T has only the pipe for this moment (last line of hints()), and _nudge() (880-885) has nothing for it. It gets worse: whoever goes up again to look for her pays a mistake (646-648). Run of the first reader (hunt/dead_ends/run1.txt, stair): 60 s at the foot and Alice still on stair 12; 17 s after a step into the kitchen she is there. My run (dead_ends_check/run1.txt, stair): after 3.5 s of W she stands at (-2.41, .36, -5.38), 8 s later Alice is still on stair 12, and 12 s after the player went into the parlor she speaks. This is not in wt/fix yet.
- **Better repair:**

      game/town/house/place.gd, two lines.
      (1) goal(), line 898. Old: `... else "Wait for Alice downstairs."` New: `... else "Wait for Alice in the parlor."` The word 'parlor' is known from the goal two lines above.
      (2) _nudge(), a new last branch behind line 885:
      `\telif did.get("boots_gone",false): play("wood",_tread(stair))`
      After a minute without a step the wood creaks where she still stands.
      Do not let her come down past the player instead: 638-651 hide her on purpose when somebody is at the stair.
      What could break: nothing in the logic, because only a text and a sound change. The old text stands nowhere else in the code, the tools or the papers (searched).
      Test: tools/town/host/bot.gd, or tools/town/qa/whole.py. With both lines my robot played the house from the front door to the station, 0 fails, and Alice came home (run2.txt, house).
      Optional: line 646 `elif did.get("below",false) and stair<12 and at.x<-1.9 and ...`, so that looking for her before she has taken a step costs nothing. Then tools/town/house/slips.txt needs 'wait 5' instead of the 'wait 1' before it goes up again. I did not try this one.

## The yard {yard}

The helper of this place has worked through these, and it is merged.

### goals_a-5 · In the medics' shed the second press on the same oxygen bottle takes it; nobody says so, and it costs one of Ora's two spare minutes before the trip has begun.

*hurts, sure 0.85*

- **Where:** game/town/yard/place.gd:79, 180-194
- **Seen:** 1. Kit has only said "Take a full one. It takes both arms." All three bottles are called "Oxygen bottle". 2. She presses E on the first one she comes to. It rings and stays where it is, with no word on the screen. 3. She presses E again, as one does when a thing did not come along: "That one's all bell. Try another." "That cost a minute." and under the goal "Ora can spare one more mistake." Measured from save step76 (run1.txt). That E knocks first is said only if she asks with T.
- **What it does to the player:** I expect this to be the most common mistake of the night: two presses on one of the two empty bottles, in her own yard. By the project's own rule (INTERFACE.md:243) she must have been told beforehand that it is wrong. A second one there leaves Ora with none to spare at the motel.
- **Proposed:** yard/place.gd, after line 183 (`_knocked = which`): `for i in 3: named("bottle_%d" % (i+1),"Take this one" if i+1==which else "Oxygen bottle")`, and back to "Oxygen bottle" for all three after line 187. The second press is then announced and the riddle stays.

- **Second reader:** It is real. game/town/yard/place.gd:79 calls all three "Oxygen bottle" for good; 180-194: the first E knocks and returns, the second E on the same one takes it, and an empty one says shed_empty, which is in WRONG (night.gd:77) and slips for the motel. Nothing on the screen changes after the knock. Pressing again when a thing did not come along is a reflex. First helper's run1.txt step76: second E = slip. Kit's hints explain the knocking, but only to somebody who asks with T.
- **Better repair:**

      game/town/yard/place.gd (there is no _names in this file yet). New function before `func _show` (324):
      `## What E does with a bottle: a knock first, and then it is taken.`
      `func _names() -> void:`
      `	for i in 3: named("bottle_%d" % (i+1),"Oxygen bottle" if not _wanted() else "Take this bottle" if _knocked==i+1 else "Knock on this bottle")`
      Call it in _bottle() after line 185 `		shell.knock(which)` (before its `return`) and in _show() (after `	_leaves()`, 326). _show() runs after building, after a load and after a bottle was taken.
      Tried in the game (run1.txt step76): "Knock on this bottle" three times; after a knock exactly that one says "Take this bottle" and the one before goes back to "Knock"; after the full one is taken "Oxygen bottle". 183 and 147 of 340 points wide. The riddle stays, only the key is explained. Before Ora has called and once a bottle is there _wanted() is false and the old name stands. Tests: tools/town/yard/shed.txt (uses only ids and flags), `whole.py shut`. goals_b-6 is the same fault: one repair for both.

### goals_b-6 · In the medics' shed the second E on a ringing bottle costs Ora a minute, and nothing says that the second E takes it.

*hurts, sure 0.85*

- **Where:** game/town/yard/place.gd:79 and 179-194 (_bottle); night.gd:77 (shed_empty in WRONG)
- **Seen:** 1. Goal: "Take a full oxygen bottle from the medics' shed." 2. She presses E on the first bottle: it rings and nothing else happens. The prompt still says "Oxygen bottle" (measured, the same before and after the knock). 3. She presses E again to take it, or to hear it once more: "That one's all bell. Try another." and "That cost a minute. There's one more to spare." 4. The same at the third bottle: "The next mistake is Ora's last." Measured from step76: two bottles, each pressed twice, slips motel 2.
- **What it does to the player:** Pressing E again when the first press seems to do nothing is a reflex, not a decision. Before she has even set out she has used up both spare mistakes of a woman she has not met, and the next slip at the motel loses her. The three hints explain the knocking, not that a second E takes the bottle.
- **Proposed:** yard/place.gd after line 183: "for i in [1,2,3]: named(\"bottle_%d\" % i,\"Take this bottle\" if i==which else \"Oxygen bottle\")", and after line 187 set all three names back to "Oxygen bottle". The second press is then a decision she has read.

- **Second reader:** It is real. game/town/yard/place.gd:79 calls all three "Oxygen bottle" for good. In _bottle() (180-194) the first E knocks and the second on the same one takes it; an empty one says shed_empty, and night.gd:77 counts that as a mistake.  The finder's log: the name is the same before and after the knock, and the second E brings "That one's all bell. Try another." and "That cost a minute." Kit's three hints speak only of knocking.  Pressing again when a thing did not come along is a reflex, so an ordinary player loses a minute here before she has set out. Nobody can be lost in the yard, because the third mistake does not count there (INTERFACE.md, "When something goes wrong"). It can still use up both of Ora's spare minutes.  This is the same finding as goals_a-5, so repair it once.
- **Better repair:**

      game/town/yard/place.gd, _bottle()
      
      After line 185 `		shell.knock(which)` add `		_name_bottles()`.
      After line 187 `	_knocked = 0` add `	_name_bottles()`.
      Before the comment `## Both arms round it. The light goes out by itself.` add:
      ## The second use of the same one takes it, and its name says so.
      func _name_bottles() -> void:
      	for i in [1,2,3]: named("bottle_%d" % i,"Take this bottle" if i==_knocked and _wanted() else "Oxygen bottle")
      
      Run: a knock on 1 makes only 1 "Take this bottle", and a knock on 3 moves the name there. Taking the empty one costs a minute and all three are "Oxygen bottle" again. 2 knocked and taken gives bottle_full. The riddle stays, because every knocked bottle gets the same words.
      
      Nothing else breaks: _knocked is not saved, and after a load the yard is built with the plain names. The tests use only the ids (yard/solve.gd, shed.txt, whole.gd, bot.gd).
      
      Tests: tools/town/yard/shed.txt and whole.py open. My whole night with it had 0 fails.

### dread-2 · At the bolted south door on the last walk home she sees a bare iron leaf and blind glass; the finished picture of the hall with somebody halfway down it is in the download and nobody hangs it.

*hurts, sure 0.9*

- **Where:** game/town/yard/shell.gd:27-29; game/town/hub/outside.gd with outside.gdshader and hall.png (loaded by nothing in game/); DESIGN.md section 8 "The door"; wish in tools/town/hub/WISHES.md:13
- **Seen:** After the roll call she wades to the south door and tries it. It is bolted, and Dell asks behind it "What was I in for?". What she looks at meanwhile: shell.gd:29 hides the yard's own painted leaf and its glass as soon as hub.gd exists, with the comment "The hub brings the leaf, its pane and the hall behind them". The hub has an outer face only for its second, open leaf (south.gd _outer). So what remains is the back of the hall's leaf: four plain iron boxes (threshold.gd _leaf) without handle, kick plate, rust or a bead round the glass. The glass itself is opaque from this side, a dark film with wire (threshold.gdshader:256, "from the step there is only a dark hall"; the shader has no ALPHA). The picture for exactly this moment is finished: wet wired glass, the hall, her lit desk at its end, and with someone(true) a black shape halfway that comes no closer. Only the helper's viewer tools/town/hub/view.gd loads it. I computed it from its shader for an eye one metre before the glass, and the shape reads clearly against the desk lamp. The sound made for this moment, her wet palm landing on the glass (game/sound/town/common/palm_glass.ogg, promised in INTERFACE.md:185), is not played by any script either. By reading, not seen running. The known picture of the painted door from the yard was taken in a tree that did not have the hub yet.
- **What it does to the player:** This is the mirror of the title picture: now she is the one outside with her hand on the glass, and somebody is inside. Without it the scene is a quiz question in front of a blank door, and Dell's "Nobody's touched your chair. I'd have seen." has nothing to contradict.
- **Proposed:** shell.gd: new variable "var hall". Replace line 29 by: station.pane.visible = not hub, and if hub: hall = load("res://town/hub/outside.gd").new(); owner.add_child(hall); hall.position = Vector3(0.,1.604,8.05). That is the place of the yard's own pane, and station.door stays visible: it was built as the outer skin at z 8.0845 over the leaf that ends at 8.076. In show(): if hall: hall.someone(finale=="outside" and bool(place.night.state.get("barred",false))). In yard/place.gd before line 137 (night.tell("south_door")): play("palm_glass",Vector3(.226,1.50,8.06)); town.gd sound_path() finds the common sound by itself.

- **Second reader:** It is real. yard/shell.gd:27-29 hides the yard's leaf and its pane as soon as hub.gd exists, and nothing in game/ loads hub/outside.gd. What is left is the back of the hall's leaf, whose glass draws only "a dark hall" from the step (world/threshold.gdshader, `if (!FRONT_FACING)`). outside.gd, its shader, hall.png and palm_glass.ogg are in the delivered pack (I read its index). Everybody who saved Dell meets it, because only then is the door barred (night.gd, list "door"). It has been repaired since: origin/town/yard (05a7f69) hangs the pane, keeps the painted leaf, shows somebody while the door is barred, lets him fade when the bolt goes back and leaves her print on the glass; 9ee6891 plays the palm. That version I only read. The finder's shorter one I tried in the running game, scripts changed only in memory (run1.txt, part Y, step156): leaf there, blind pane gone, the hall there with somebody in it; she tries the door, bolt and palm are heard, Dell asks, after the right answer she goes in. At "out" the hall is there with nobody in it.
- **Better repair:**

      Nothing new to write: take origin/town/yard (yard/shell.gd door(), hub/outside.gd, hub/outside.gdshader) together with the palm of 9ee6891 (yard/place.gd, before night.tell("south_door")). Both branches change yard/place.gd, so check after the merge that the palm line is still there.
      If only the delivered tree is to be patched, game/town/yard/shell.gd:
        below `var shed` (line 12):
      var hall	# What she sees through the pane of the south door.
        line 29, old: for part: MeshInstance3D in [station.door,station.pane]: part.visible = not hub
        new:
      	station.pane.visible = not hub
      	if hub:
      		hall = load("res://town/hub/outside.gd").new()
      		owner.add_child(hall)
      		hall.position = Vector3(0.,1.604,8.05)
        in show(), below line 37:
      	if hall: hall.someone(finale=="outside" and bool(place.night.state.get("barred",false)))
      No key in a save. Shown by run.py (warm, travel), whole.py shut open out, and one still from step156 with her eye a metre before the glass.

### dread-3 · Behind her lit window two people sit in the same chair, and one of them is still there when the chair should be empty.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:392-393 (hub.sitter), game/town/hub/hub.gd:317, game/town/yard/shell.gd:37, game/town/yard/sitter.gd
- **Seen:** From the poles she comes into the yard at (-11.8, -6.2), looking straight at her window. finale becomes "outside", and barred is true whenever Dell was saved. In that frame the host seats the hub's figure (People.cardigan at 0, .475, 1.06). In the same frame the yard shows its own figure (world/relief.gd with its own chair at -.115, 0, .9) and hides the real chair. Both have their backs to the window and stand 20 cm apart, one through the other. She looks for a second and then away for half a second on her way to the door. The yard's figure is gone and its chair turns, as planned. The hub's figure goes on sitting there without moving until she has given Dell the right answer (barred = false). By reading, not seen running; tools/town/host/NEXT.md:50 also says that hub.sitter() is called and has never been seen.
- **What it does to the player:** "The chair is empty and still turning" never happens in a night in which Dell is alive. She sees a doubled figure, and then somebody sitting still in a chair that turns round them.
- **Proposed:** Delete host.gd:392-393 (or call hub.sitter(false) there). The yard's version already has everything: the blinds down, the back at the window, the empty chair at the second look, the turning that slows only while she watches, and the same figure with the receiver for the ending "out".

- **Second reader:** It is real. host.gd:392-393 seats the hub's figure (hub.gd:317 sitter(), at 0, .475, 1.06) whenever finale is "outside" and the door is barred, that is in every night in which Dell was saved. In the same state yard/shell.gd:37 shows the yard's own one (yard/sitter.gd, figure and chair at -.115, 0, .9), and that script hides only the real OperatorChair. Both are drawn behind the same window. The yard's figure leaves at the second look, the hub's one stays until barred is false, so the chair is never empty. By reading; the repaired state I saw in the running game: 9ee6891 has taken the two lines out, and then nobody of the hub sits there at "outside" with the door barred, nor at "out" (run1.txt, parts Y and O).
- **Better repair:**

      Delete game/town/host.gd:392-393 (done in 9ee6891):
      			# Behind her own lit window somebody sits at the desk while she stands outside.
      			if hub.has_method("sitter"): hub.sitter(night.state.get("finale","")=="outside" and night.state.get("barred",false))
      Nobody is missing then: the yard keeps its own figure for "outside" and for "out" (tools/town/yard/NEXT.md on origin/town/yard, point 1). hub.sitter() is still used by tools/town/hub/view.gd:150 and may stay. Nothing is saved.
      Shown by whole.py open out and a still from step156 at the west window: one figure at the first look, an empty chair at the second.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### sound-2 · In the yard and in front of Alice's house it rains twice, so the voices there have to fight the rain.

*hurts, sure 0.93*

- **Where:** game/town/yard/place.gd:86 and game/town/house/place.gd:119 (right in game/town/motel/place.gd:125)
- **Seen:** The shared sound already lets it rain at every place by itself (out_there.gd, RAIN; tools/town/common/README.md, "What happens by itself"). The motel knows this and plays its own rain at -18 dB. The yard and the house play theirs at full level on top. Recorded with nobody speaking: yard -17.2 to -17.4 LUFS, house -19.3, motel -25.7. While he speaks: "Do me a favor on your way in" stands 10.6 dB above the rain in the better ear and 6.4 in the other. In the booth "Try the coin return. That's where they leave the truck key." has 6.7 and 1.9 dB. Dell behind the bolted door, "What was I in for?", has 5.8 and 4.5 dB. The project asks for at least 12 dB, and its own table promises 15.2 for the radio, 15.7 for the telephone and 13.7 for the door.
- **What it does to the player:** On her first steps outside, where he is supposed to lead her, and at the question that decides whether she gets back in, she has to strain or read. Somebody with headphones turns the game down there and then hears too little in the quiet places.
- **Proposed:** Give both the level the motel has: loop("rain",Vector3.INF,12.,-18.) in yard/place.gd:86 and house/place.gd:119. Tested in the running game: the yard then stands at -25 to -26.7 LUFS like the motel; the favor has 20 and 16 dB, the coin return 15.6 and 11.1, Dell 13.5 and 12.3, the radio at the house 19.7 and 15.4 (before 11.4 and 7.1).

- **Second reader:** It is real. game/town/yard/place.gd:86 and game/town/house/place.gd:119 play loop("rain") at 0 dB everywhere, on top of the shared bed rain_open that out_there.gd already plays under the open sky. The motel had the same case and it was solved there: motel/place.gd:125 plays its own rain at -18 dB with the comment that it rains out there by itself. Measured in recordings of the joined game (300 to 3000 Hz, left/right; the project asks for 12 dB): yard +9.3/+5.1 and +8.9/+4.7, call box +.2/+4.9 and +9.2/+9.1, Dell behind the door +3.3/+4.6, hint at the house +9.6/+5.3. With the own rain at -18 dB: yard +18.8/+14.9, call box +9.2/+13.8 and +17.6/+17.2, Dell +11.2/+12.5, house +17.9/+13.7. The knock behind him gains too: by the measure of tools/town/common/hear.py the ordinary one goes from 1.7 to 4.3 dB out of the rest, and two of the three knocks after "Thank you" from 10.0/9.3 to 14.5/14.4 dB (10 are asked for). Everybody passes the yard in the first minutes.
- **Better repair:**

      In build() of both files, game/town/yard/place.gd line 86 and game/town/house/place.gd line 119, old:
      	loop("rain")
      new (the same line as motel/place.gd:125):
      	loop("rain",Vector3.INF,12.,-18.)	# Out there rains by itself. This is only what falls on her hood.
      The handle is not stored in either file and nothing else sets its level. The yard then lies at about -27 LUFS, as the motel does (-25.7). kit (rain_lane) and exchange (rain_window) sound from a point and stay as they are. Tests: tools/town/common/test_sound.gd (rain), tools/town/house/hear.sh, python3 tools/town/qa/whole.py open.

- **Repaired** in yard/place.gd and house/place.gd.

### sound-7 · Her palm lands on the glass of the bolted door without a sound, although the sound was made for it.

*small, sure 0.95*

- **Where:** game/town/yard/place.gd:136-137, docs/town/INTERFACE.md:185
- **Seen:** At the end she comes home and tries the south door. It is bolted: only the knob and the leaf rattle (door_bolted), and from that moment the print of her own hand is on the pane. The agreement says that the yard plays common/palm_glass when it reports south_door. The file exists (1.7 s, a wet palm that lands, stays and slips a little), but no script names it.
- **What it does to the player:** The print that she sees for the rest of the ending appears as if it had been painted there. The touch that should make it hers is missing.
- **Proposed:** Between lines 136 and 137: play("palm_glass",Vector3(.12,1.38,8.),8.). The shared file is found by itself. Tested in the running game: -27 LUFS, about 14 dB above the present rain in its best band. Once the rain of the yard is lowered (finding 2), 4 dB instead of 8 should be enough.

- **Second reader:** It is real. docs/town/INTERFACE.md:185 says that the yard plays common/palm_glass when it reports south_door. game/sound/town/common/palm_glass.ogg exists (1.70 s, peak -10.2 dBFS), but no script in game/ names it. yard/place.gd:132-137 plays only door_bolted, and night.gd:283 then sets "print", so her hand appears on the pane without a sound. Everybody who reaches the last door passes it. At +8 dB, in front of the door, it has -27.7 LUFS against a bed of -16.9 as delivered and -28.4 with the yard's own rain at -18 dB. Run with the repair: the first use of the door plays door_bolted and palm_glass, the second only door_bolted.
- **Better repair:**

      game/town/yard/place.gd, use(), case "yard>station", between line 136 (play door_bolted) and line 137 (night.tell("south_door")) insert:
      			if not _state("print",false): play("palm_glass",Vector3(.12,1.38,8.),4.)	# Once: the way can be touched again
      It must stand before night.tell("south_door"), because that leads to print=true. 4 dB is right together with the quieter rain of the yard (finding 2); without that repair take 8. town.gd finds the shared file by itself (sound_path falls back to common). Nothing is saved, the condition uses a key that exists. Tests: python3 tools/town/qa/whole.py open, shut and out; python3 tools/town/qa/run.py.

- **Repaired** in yard/place.gd.

## The cells {cells}

The helper of this place has worked through these, and it is merged.

### goals_b-2 · In the cells the goal orders "Try the key in the barred gate." for every wrong key, and each try costs Dell a minute, even with the same key again.

*hurts, sure 0.95*

- **Where:** game/town/cells/place.gd:1003 (goal) and 487-495 (_use_gate, _mistake)
- **Seen:** 1. The gate is called "Barred gate with a round keyhole". Six keys hang on the board, and one is called "Keys: CELLS". 2. She takes that one, and the goal becomes "Try the key in the barred gate." 3. She obeys: "That cost a minute. There's one more to spare." The goal still says "Try the key in the barred gate.", now with "Dell can spare one more mistake." below it. 4. She presses E again with the same key: "That's two. There isn't a third." The goal is still the same. 5. Third press: Dell is lost. Measured from step119 with key_cells: slips 1, 2, 3, then lost ["dell"].
- **What it does to the player:** The most natural key is the wrong one and the goal line itself tells her to use it. An ordinary player loses one or two minutes by obeying, and whoever takes the unchanged line for "try again" loses the man. Only the name of the gate and key T ("What shape is the hole?") hint at the hollow key.
- **Proposed:** Line 1003: "if s.key:" becomes "if s.key==\"blank\":". With a wrong key in her hand the goal then stays "Find the man in cell two." or, after one try, "Find the key to the barred gate." Better also line 494: "if s.key!=\"\" and _mark(\"no_\"+s.key): _mistake()", so that each key costs once. In that case wrong() in tools/town/cells/solve.gd has to take another key each time.

- **Second reader:** It is real. game/town/cells/place.gd:1003 returns "Try the key in the barred gate." for whatever key is in her hand; five of the six in KEYS (line 45) are wrong. _use_gate(), line 494, `if s.key!="": _mistake()` counts every use, also with the same key. The finder's log shows three uses with "cells": slips 1, 2, 3, Dell lost, goal unchanged. It is intended that a wrong key costs a minute (DESIGN.md:52, INTERFACE.md:250). It is not intended that the goal line orders the mistake, or that the same key costs again; at Kit's each wrong pot costs only once. "Keys: CELLS" is the most natural key to take, so an ordinary player gets here.  The finder's repair of the goal (`if s.key=="blank"`) would give the puzzle away: she could take one key after the other and read the goal until it changes.
- **Better repair:**

      game/town/cells/place.gd
      
      _use_gate(), line 494
      old: `		if s.key!="": _mistake()`
      new: `		if s.key!="" and _mark("no_"+s.key): _mistake()`
      
      goal(), lines 1003-1004
      old:
      	if s.key: return "Try the key in the barred gate."
      	if "gate" in s.said: return "Find the key to the barred gate."
      new:
      	if s.key and not "no_"+s.key in s.said: return "Look at the lock of the barred gate. Does this key fit?"
      	if s.key or "gate" in s.said: return "Find the key to the barred gate."
      
      This fits the thing's name ("Barred gate with a round keyhole") and Kit's first hint ("What shape is the hole?"). s.said is already saved, and old saves go on.
      
      My run: a wrong key costs once, the same key again costs nothing, the goal is the same after a load, and the nameless key opens. Three different wrong keys still lose Dell.
      
      Two test files use the same key three times and must change with it.
      (1) tools/town/cells/solve.gd, wrong(): replace the two lines `var out := [] if s.key=="cells" else IN+[...]` and `return out+[...]` by
      		for key in ["cells","front","boiler"]:
      			if not "no_"+key in s.said: return IN+["go .75,0.01,-4.4","use key_"+key,"go -1.2,0.01,-4.5","use gate"]
      (2) tools/town/cells/wrong.txt: before the second `use gate` insert the lines `go .75,-4.4`, `use key_front`, `go -1.2,-4.5`; before the third insert the same three with `use key_boiler`.
      
      I played a whole night with (1): Dell lost, 0 fails. (2) I have not run. walk.txt:11 and back.txt:11 expect "key to the barred gate", and that text stays.
      
      Tests: whole.py open --lose cells, and cells/real.gd with wrong.txt.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

- **Second reader:** It is real. game/town/school/place.gd:358-360 switches the mirror by position only. game/town/cells/mirror.gd:41 does so by height and direction of view only. game/town/cells/place.gd:404 and 408 make two lamps with shadow=true. town.gd gets only 'calm' from the settings (main.gd:367). The hint in options.gd:88 does say "of the station", so nothing false is promised, and both places are light compared with the station (school at most 96 draws, cells 326-427 by their READMEs). Only a slow PC notices it, in two of nine places. My run with the repair (hunt/speed_check/game.txt): setting off, the mirror of the school stops drawing and the water is told so; on again, both come back; the cells load without an error.
- **Better repair:**

      Only the mirror half.
      - game/town/town.gd after line 31: var mirrors := true	# Window reflections, in the settings. The water in a place is one, too.
      - game/main.gd after line 367 (town.calm = prefs.flash_reduce): 	town.mirrors = prefs.reflections
      - game/town/school/place.gd:358 new: 	var wet: bool = town.mirrors and at.x<19. and (at.z<6. or at.x<-8.2)   and below it: 	_pools.set_shader_parameter("mirrored",town.mirrors)
      - game/town/school/water.gdshader after line 12: uniform bool mirrored = true;	// Window reflections, in the settings.   and line 61: put the loop into if (mirrored) { ... }   Without this the last picture stays frozen in the water.
      - game/town/cells/mirror.gd:41 new: 	var seen: bool = eye!=null and get_parent().town.mirrors and eye.global_position.y>level+.02 and _in_sight(eye)   (river.gdshader:40 already turns black without a mirror)
      - tools/town/air/look.gd after line 35, the stand-in for the town: 	var mirrors := true
      Leave the shadow lamps alone. Without shadow the blue lamp in front of the door (range 9) would shine through the front wall into the office. That is worse than the cost.
      What could break: with the setting off the school's water turns black at a flat angle; look at one picture of it. The headless run does not compile shaders, so stage shaders is needed, then warm and travel.

### windows-4 · "Reduce flashes" does nothing for the flickering lamps of the new places, although PLAY.txt and the setting promise it; the motel's neon flickers almost ten times a second.

*hurts, sure 0.92*

- **Where:** docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 (the promise); game/town/motel/place.gd:1110-1116, game/town/ride/place.gd:403, game/town/cells/place.gd:849-850, game/town/ride/roadside.gd:604
- **Seen:** 1. PLAY.txt says that Reduce flashes "softens lightning and flickering lamps". The setting says "Soften lightning and flickering lights." docs/town/INTERFACE.md:62 demands it for "the neon fir of the motel and for every lamp on the ride". 2. The player switches it on. The lightning becomes weaker (storm.gd:716). 3. In the new night only open_air.gd:585-592 and host.gd:488 read the setting. None of the four places above asks for it, and no test covers it. 4. At the motel the neon fir switches hard on and off. Every 13 seconds it flickers for half a second between 25 and 100 % by sin(_clock*61), which is 9.7 times a second. That goes to the court and into room six. When the truck sinks, its head lamps drop to 35 % 3.1 times a second for up to five seconds. In the cells the lamps dip to 45 % up to four times within a third of a second. I counted this from the formulas at 60 pictures a second (hunt/windows/flicker.py): at most 5, 4 and 4 falls within one second.
- **What it does to the player:** The usual limit for light-sensitive people is three flashes a second. Somebody who relies on this setting gets five within half a second at the motel, again and again.
- **Proposed:** motel/place.gd after line 1112: `if air.calm(): on = air.blink()`. ride/place.gd:403: `(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)`. cells/place.gd:850: `var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.`. ride/roadside.gd:604: `place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))`. All four fit into a small update. I have not run them.

- **Second reader:** It is real. I opened the places alone in the game, headless, and read the lamps 60 times a second with the setting off and on. As delivered both are the same: - motel fir (game/town/motel/place.gd:1109-1115): out for 0.9 of every 2.6 s, and every 13 s it flickers for half a second at 9.7 times a second, up to 5 flashes within one second, from full to dark - lamps of the sinking truck (game/town/ride/place.gd:403): up to 4 a second - flashers on the road (game/town/ride/roadside.gd:604): hard on and off, once a second - cells (game/town/cells/place.gd:850): up to 5 dips a second, to .45 - one that the finding does not have: the school when the hum comes back (game/town/school/place.gd:270), about 15 flashes a second for 0.4 s, down to .21  More than three flashes in one second is the usual limit for people with photosensitive epilepsy (WCAG 2.3.1).  The promise stands in docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 ("Soften lightning and flickering lights."). The switch exists and arrives in the town (game/main.gd:367 sets town.calm; game/town/open_air.gd:584-592 has calm() and blink()). These five lines do not ask for it.
- **Better repair:**

      Five lines, tabs as in the files:
      
      1. game/town/motel/place.gd, _blink(), new line after 1112 and before "if _dread>0.: on = 0.":
      	if air.calm(): on = air.blink()	# Reduce flashes: it swells and sinks.
      
      2. game/town/ride/place.gd:403 becomes:
      	return clampf((9.-_drowned)/3.,0.,1.)*(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)
      
      3. game/town/ride/roadside.gd:604 becomes:
      		place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))
      
      4. game/town/cells/place.gd:850 becomes:
      	var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.
      
      5. game/town/school/place.gd:270 becomes:
      		lamp_level(1,.12+.5*absf(sin(_flare*47.)) if _flare>4.55 and _flare<4.95 and not air.calm() else 1.)
      
      Tried in the real places, with the scripts changed in memory only; all five compile.
      - Setting on: no fall of the light any more, largest step between two pictures .01. The fir swells between .35 and 1, the truck's lamps only fade, cells and school burn steadily.
      - Setting off: the same numbers as delivered, so pictures and tests do not change. The fir still goes out before door six.
      
      The measurement is calm/calm.gd with run1.log. Only the picture tool tools/town/air/look.gd ever switches town.calm on; no test does.

### sound-8 · If she tries the radio in the sheriff's office, it falls silent for good a few seconds later.

*small, sure 0.93*

- **Where:** game/town/cells/place.gd:448 and game/sound/out_there.gd:188 (the radio itself: cells/place.gd:106)
- **Seen:** In the office a radio hisses quietly, a loop of 21 seconds. She uses it. The code plays the same file once more as a single sound, at the spot where she stands. shot() switches "loop" off on the shared recording, and with that also for the radio on its shelf. Seen in the running game: loop was true before and false after, and at the end of its current round the radio stopped and did not start again.
- **What it does to the player:** For up to 21 seconds the hiss hangs in the air where she stood instead of coming from the set, and then the office loses this sound for the rest of the visit. Small, but it feels broken.
- **Proposed:** out_there.gd:188: `if "loop" in stream and stream.loop: stream = stream.duplicate(); stream.loop = false`, which cures it for every place. And in cells/place.gd:448 play it at the radio, Vector3(-.3,.9,-3.5), instead of here()+Vector3.UP.

- **Second reader:** It is real. cells/place.gd:106 runs radio_idle as a loop, and 448 plays the same recording once when she uses the radio. out_there.gd:188 then sets stream.loop = false on the shared, cached resource, so the running loop ends at its next end. Recorded in the real game: loop true before, false after she has tried it, playing false at its next end (21 s long). A scan of all places: this is the only recording used both ways. It comes back when she leaves and returns. A quiet hiss in the corner (-14 dB, reach 5 m) that stops: hardly anybody will miss it, but it is wrong. With the repair: after she has tried it and past its end, loop true and playing true.
- **Better repair:**

      game/sound/out_there.gd, shot(), line 188, old:
      	if "loop" in stream and stream.loop: stream.loop = false
      new:
      	if "loop" in stream and stream.loop:
      		stream = stream.duplicate()	# The same recording may be running as a loop.
      		stream.loop = false
      This alone cures it. In addition game/town/cells/place.gd:448, so that the sound comes out of the radio and not from above her head, old:
      		"box","radio": play("radio_idle" if what=="radio" else "stub_hand",here()+Vector3.UP,-10.)
      new:
      		"box","radio": play("radio_idle" if what=="radio" else "stub_hand",Vector3(-.3,.9,-3.5) if what=="radio" else here()+Vector3.UP,-10.)
      The copy shares the sound data and goes with its player. Test: tools/town/common/test_sound.gd (near, brackets), python3 tools/town/qa/whole.py open.

- **Repaired** in out_there.gd, so the radio goes on. Where the hiss is heard is still to do in cells/place.gd.

## The truck and the road {ride}

The helper of this place has worked through these, and it is merged.

### goals_b-4 · At every crossing where the way goes straight on, the truck stops with W held down and nobody says that W has to be pressed again; after Fire 2 even the line that explains the stop is hidden.

*hurts, sure 0.85*

- **Where:** game/town/ride/place.gd:381-383; drive.gd:324-327; hint "way_on"
- **Seen:** 1. She drives away from Fire 2 with Ora and holds W. After 21 s the truck stops at the crossing by itself. 2. The goal says "Stop for the man under the lamp.", but he stands 172 m further on. Line 381 comes before line 383, so "Look left or right, and drive on." ("needs to know why nothing moves") never appears here. 3. T says "Keep going. You're all right." while W is down and nothing moves. 4. Looking left (Cider road) or right (highway) leads into the water. Only letting go of W and pressing it again leads on, 17 s later she meets Sol. All measured from step100. On the way to Alice the goal is "Look left or right, and drive on." while T says "Keep going."; W held does nothing there either, the second press does (measured). Calculated from road.json with the rules of pick(): it happens at five crossings of the night, and at four of them one of the two directions is wrong.
- **What it does to the player:** The truck seems stuck or broken in the dark, and the goal line and T give no usable answer or contradict each other. It hits the player at the first such crossing, usually on the way to Alice, and again after Fire 2. The leaflet and the first drive do not mention the second press. The test driver knows it: "A crossing ... takes a second push" (tools/town/ride/solve.gd).
- **Proposed:** ride/place.gd: move the crossing line above the Sol line and name the key: "if _asked>2.: return (\"Look left or right, or press %s again to go straight on.\" % Keys.name_of(player.keys.forward)) if drive.pick(drive.road,drive.way,0.) else \"Look left or right, and drive on.\"", then "if waits(\"sol\") and _came==\"motel\": return ...". Keep the words "Look left or right", because tools/town/host/monkey.gd:631 looks for them.

- **Second reader:** It is real. game/town/ride/drive.gd:324-327: without a look to the side the truck goes straight on only after a FRESH press at the crossing. ride/place.gd:381 returns the line about Sol before line 383 can explain the stop. T says "Keep going. You're all right." meanwhile.  The finder's log: 21 s after leaving Fire 2 the truck stands with W down and the goal is "Stop for the man under the lamp.", but he is 172 m away. After letting go and pressing again she meets him 17 s later. The same happens on the way to Alice.  The stop itself is intended (DESIGN.md:73), so only the text needs the repair. I listed every approach to a crossing in the running game: at 12 of 16 there is a way straight on, so this meets every player several times.
- **Better repair:**

      game/town/ride/place.gd: replace goal() (lines 374-383) as a whole. This also contains the repair of the next finding.
      
      func goal() -> String:
      	if _meeting: return ""
      	# The water has killed the engine, or she stands where somebody waits for her.
      	if _drowned>=0. or drive.halted==near and near!="yard" and near in waiting() and _driven>20.: return "Get out. The door is on your left."
      	if _first() and near in waiting() and _still>.5: return "Get out. The door is on your left."
      	var pad: bool = player.device in Input.get_connected_joypads()
      	# Until she has driven for three seconds, and never again in this night.
      	if _first() and not said.has("pedal"):
      		return "Drive. Hold %s. The road steers. Let go and she stops." % ("the left stick forward" if pad else Keys.name_of(player.keys.forward))
      	# Whoever stands at a crossing and holds on needs to know why nothing moves, and what goes on.
      	if _asked>2.:
      		var on: Array = drive.pick(drive.road,drive.way,0.)
      		if on.is_empty() or on[0] in drive.shut and on[1]>0: return "Look left or right, and drive on."
      		return "Look left or right, or %s again to go straight on." % ("push the left stick forward" if pad else "press "+Keys.name_of(player.keys.forward))
      	if waits("sol") and _came=="motel": return "Stop for the man under the lamp."
      	return ""
      
      Use pick() and not choose(), because choose() sets `refused`. With somebody aboard a shut road straight ahead keeps the old text, which is right there.
      
      Run with exactly this code: after Fire 2 the new line stands there after four seconds. W pressed again gives speed 5.1 and Sol is met 15 s later. On the way to Alice W pressed again gives speed 7.7. The controller wording was not run. If controls-6 is put in, use its {gas} here as well.
      
      What else reads these texts: tools/town/host/monkey.gd:631 looks for "Look left or right", so keep those words. ride/home.txt:4 expects "under the lamp" at once, and it still comes before two seconds have passed. ride/first.txt wants no "hold" once she has driven, and the new text has none.
      
      Tests: tools/town/ride/all.sh and monkey.gd (neither run by me).

### goals_b-5 · When the water has killed the engine at the old exchange, the goal goes on saying "Drive to the old exchange." and T stays silent.

*hurts, sure 0.9*

- **Where:** game/town/ride/place.gd:374-376 and 406-409; fallback goal night.gd:902
- **Seen:** 1. She drives into the water before the old exchange. The engine dies and W does nothing any more. 2. place.goal() returns "", so the night's own goal shows: "Drive to the old exchange." It stood there unchanged 50 s later. 3. T gives no word (hints() is empty), and the unasked help does not come either. 4. After 9 s headlamps and dials are dark. 5. Only a look down to the left at the handle shows "Get out at the old exchange". All measured from step142. The same happens at every later turnout: standing at Fire 2 the goal says "Drive to Fire 2 for Ora." and T is silent; only the handle shows "Get out at Fire 2" (measured from step88).
- **What it does to the player:** The goal names something that can no longer be done, in the one moment in which the truck is lost for good, and the helper has no word for it. She has used the door before ("The door is on your left." stands there on the first drive only), so most will get out, but the line on the screen works against it.
- **Proposed:** ride/place.gd:375-376: "if _meeting: return \"\"", then "if _drowned>=0. and _still>1. or near in waiting() and near!=\"yard\" and _still>.5 and (_first() or _driven>20.): return \"Get out. The door is on your left.\""

- **Second reader:** It is real. game/town/ride/place.gd:375 returns "" once _drowned>=0, so host.gd:1119-1120 falls back to the story's own goal, night.gd:902 "Drive to the old exchange." hints() is [] there (408), so T has no word either.  The finder's log shows the line still there 50 s later. The same happens at every turnout after the first drive: hints() is [] (409), the goal is "Drive to Fire 2 for Ora.", and only the handle, low down on the left, says "Get out at Fire 2".  Every night that reaches the exchange passes through this. She has learnt on the first drive that the door is on the left, so she is not stuck.
- **Better repair:**

      game/town/ride/place.gd, goal(), line 375
      old: `	if _meeting or _drowned>=0.: return ""`
      new:
      	if _meeting: return ""
      	# The water has killed the engine, or she stands where somebody waits for her.
      	if _drowned>=0. or drive.halted==near and near!="yard" and near in waiting() and _driven>20.: return "Get out. The door is on your left."
      
      (It is already part of the whole function given in the finding before this one.)
      
      drive.halted is the condition the robot itself uses (tools/town/ride/solve.gd:21-22). `_driven>20.` keeps the line away when she has just climbed in at a place that is not finished.
      
      T then brings this goal forward again, so no new voice line is needed.
      
      What I ran: at the turnout of Fire 2 and in the dead truck the line stands there, T brings it forward, and it is the same from the first frame after a save and a load (monkey.gd compares exactly that). In a whole night it came at the school, Alice, Fire 2, the cells, Kit and the exchange, and never on the open road.
      
      One limit: at the exchange it already appears while the truck rolls out (measured at 6.7 m/s). Until it stands the handle only rattles (place.gd:274-276). That is harmless.
      
      Tests: tools/town/ride/all.sh (first.txt expects "door" at the school, drown.txt reads no goal), monkey.gd, whole.py open --saves. It gains a lot from controls-1, the larger touch area of the truck door.

### controls-1 · The truck door can only be used on a hand-sized patch around its inside handle, about 37 degrees below eye level, so looking left and pressing E does nothing.

*hurts, sure 0.9*

- **Where:** game/town/ride/cab.gd:67 (the only touch box, 12 x 16 x 26 cm); game/town/ride/place.gd:252-259, 376, 406-409
- **Seen:** 1. First drive: she stops at the school and the goal says "Get out. The door is on your left." 2. She looks left, at the window or the door, and presses E. Nothing appears on the glass, nothing sounds, nothing happens. Measured in the running game: no name and no target at 0, 30, 60 and 90 degrees left at eye level, at 90 left with 15, 30 or 45 down, at 60 left with 20 or 30 down, or at 45 left with 20 down. 3. Only looks 32 to 56 degrees left AND 30 to 50 degrees down give "Get out at Bellwether Elementary". That is 3.3 % of the door with its window. A sweep to the left at 0, 10, 20 or 25 degrees down never meets it. 4. The handle is 37 degrees down and the picture ends 32 degrees below its middle, so at eye level the handle is not in the picture at all. 5. T does not help: hints() returns [] at a stop that waits, so nobody speaks and the same goal comes forward again. From the second trip on, no goal mentions getting out.
- **What it does to the player:** At the first place the player goes to alone, the instruction on the screen seems not to work. She has to find a dark handle by looking down, at every stop of the night.
- **Proposed:** cab.gd:67: keep the area, `door = place._soft(...)` (with `var door: Area3D`). At the end of _find_stop() in ride/place.gd (it runs every frame): if near!="" and absf(drive.speed)<1.2, set the area's position to Vector3(-.80,1.24,-.10) and its box size to Vector3(.12,1.30,1.10); otherwise set the present values, so that no name appears while she drives. I set these numbers in the running game: 97.6 % of door and window answered, every sweep met it, and E while looking out of the left window got her out. The least that helps: "Get out. Look down to your left, at the door handle."

- **Second reader:** It is real. game/town/ride/cab.gd:67 is the only touch box in the cab (12 x 16 x 26 cm around the handle). dispatcher.ray_target() sends one ray from the middle of the picture. With no target, main.use("") returns without a sound or a word (main.gd:1658-1659). My run at the school (near = 'school', goal 'Get out. The door is on your left.'): as delivered 3.5 % of the looks at door and window answer; the first reviewer measured 3.3 %. The picture ends about 32 degrees below its middle and the handle lies 37 degrees down, so at eye level it is out of sight. The goal exists only on the first trip (ride/place.gd:376), and hints() returns [] at a stop that waits (409), so T says nothing. The robot (tools/town/ride/solve.gd) aims exactly at the handle, so no test can notice this. It is the first place she goes to alone, which makes this the most important of the ten.
- **Better repair:**

      Keep the small box and add a second one that answers only at a stop.
      (1) game/town/ride/cab.gd, after line 45 `var _breath := 0.` add:
      `var wide: Area3D`
      (2) cab.gd, after line 67 (`place._soft(self,Vector3(-.80,1.09,-.30),Vector3(.12,.16,.26),"door")`, which stays) add, one tab in:
      `wide = place._soft(self,Vector3(-.80,1.24,-.10),Vector3(.12,1.30,1.10),"door")`
      `wide.collision_layer = 0`
      (3) game/town/ride/place.gd, after line 259 (`named("door","Get out at "+...`) in _find_stop() add, one tab in:
      `cab.wide.collision_layer = 1 if near and absf(drive.speed)<1.2 else 0`
      
      Measured with it: 97.5 % of door and window answer, for looks from 24 to 132 degrees to the left. While she looks out of the left window the name stands on the glass, and E gets her out. While rolling at 4.8 m/s nothing appears. The robot's look at the handle still gives 'door'.
      
      What could break: nothing found. The story listens to 'look:door' and 'use:door' only in the station (night.gd:297, 646, 1311). Tests to run: tools/town/ride/all.sh and tools/town/qa/whole.py.

### controls-6 · The first driving instruction names the left stick to a keyboard player as soon as any controller is connected, and it is wrong when "Hold buttons down" is off.

*small, sure 0.93*

- **Where:** game/town/ride/place.gd:378-380; game/main.gd:203-204 (player.device is the first connected device); game/town/town.gd:314-325
- **Seen:** 1. A controller, or a device that pretends to be one, is plugged in, but she plays with keyboard and mouse. Every other line on the screen shows keys, because it follows the device used last (hud.use_pad). 2. She gets into the truck for the first time and reads "Drive. Hold the left stick forward. The road steers. Let go and she stops." The code asks only whether the device is connected, not whether it is used. 3. With "Hold buttons down" switched off, one press drives until the next press, but the line still says "Hold W. ... Let go and she stops." (measured). She lets go and the truck drives on.
- **What it does to the player:** The only instruction for driving names the wrong thing to people who have a controller lying connected, and tells people who cannot hold keys the opposite of what happens.
- **Proposed:** hud.gd:349-350: add "gas":"the left stick forward" to `pad` and "gas":keys.forward to `typed`. place.gd:378-380: drop the `pad` variable and return "Drive. Hold {gas}. The road steers. Let go and she stops." if player.holds, else "Drive. Press {gas} once. The road steers. Press it again and she stops." main._goal() already sends the goal through with_keys().

- **Second reader:** It is real. game/town/ride/place.gd:379 asks only whether a controller is connected (`player.device in Input.get_connected_joypads()`), while every other line follows the device used last (hud.use_pad). town.gd:314-325 (_latched) lets one press drive on until the next one when "Hold buttons down" is off, but line 380 always says "Hold ... Let go and she stops."
- **Better repair:**

      (1) game/ui/hud.gd:349, end of the dictionary `pad`: `"back":"B"}` becomes `"back":"B","gas":"the left stick forward"}`.
      (2) hud.gd:350, end of `typed`: `"back":"Esc"}` becomes `"back":"Esc","gas":keys.forward}`.
      (3) game/town/ride/place.gd:379-380: replace both lines (`var pad ...` and `return ...`) by, two tabs in:
      `return "Drive. Hold {gas}. The road steers. Let go and she stops." if player.holds else "Drive. Press {gas} once. The road steers. Press it again and she stops."`
      `const Keys` in line 7 is then unused and can go.
      
      Tested in all four cases, each with the right words. Every way of a goal to the screen passes with_keys() (hud.gd:354, main.gd:1351), so no {gas} can appear as such.
      
      Tests to run: tools/town/ride/all.sh and tools/town/host/keys_test.gd.

### saves-9 · In the truck, the automatic save right after Continue holds no position, and closing the window in that black keeps it so.

*small, sure 0.8*

- **Where:** game/town/ride/place.gd:420-424 (dump forgets the position while town.travelling); game/town/town.gd:178-187 (_draw_unseen, only on a real graphics card); game/main.gd:738-744
- **Seen:** 1. She leaves the night in the middle of a road and later presses Continue. 2. On a real graphics card the place is first drawn in the black, and town.travelling is true meanwhile. begin_night() saves at once, and that file says drive {}. 3. She takes the black for a hang and closes the window, or the program dies within the first 45 seconds. 4. The next Continue finds no position, and enter() puts the truck at the start of that road (ride/place.gd:113-120); from the yard the trip counts as a second one, so the help of the first drive is gone. Measured with --rehearse: run2.txt part G shows the empty file; the return to the start of the road is read from the code, not seen.
- **What it does to the player:** One or two minutes of driving are lost, without a reason she could see. After 45 seconds of play the next automatic save is right again.
- **Proposed:** ride/place.gd:422: 'not town.travelling' becomes 'not (town.travelling and player.cinematic)'. town.go() and a death set cinematic, the black after a load does not. Not tried in the game.

- **Second reader:** It is real. game/town/ride/place.gd:422 leaves the position out while town.travelling is true. That is meant for leaving the truck, but the black after a load sets travelling too, and main.gd saves 'auto' in exactly that black. Measured by the finder (run2.txt part G): the save then has an empty drive, the next Continue starts at the beginning of the road, and trips counts one more. After 45 seconds of play the next automatic save is right again, so only somebody who closes the window in the black loses the last stretch of road.
- **Better repair:**

      game/town/ride/place.gd, dump(), line 422.
      Old: 	var on: bool = not town.travelling	# Leaving the truck forgets where it was.
      New:
      	# Leaving the truck forgets where it was. The black right after a load does not.
      	var on: bool = not (town.travelling and player.cinematic)
      go(), blink() and dying all set player.cinematic; the black after a load does not.
      Tried on the levee road at 152.0: the save written in that black holds the road and the place, a second Continue stands at 152.0 with the same number of trips, and whoever leaves the truck for good still leaves an empty drive behind.
      Test: the load case of the ride, with one save written in the black after Continue.

### windows-4 · "Reduce flashes" does nothing for the flickering lamps of the new places, although PLAY.txt and the setting promise it; the motel's neon flickers almost ten times a second.

*hurts, sure 0.92*

- **Where:** docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 (the promise); game/town/motel/place.gd:1110-1116, game/town/ride/place.gd:403, game/town/cells/place.gd:849-850, game/town/ride/roadside.gd:604
- **Seen:** 1. PLAY.txt says that Reduce flashes "softens lightning and flickering lamps". The setting says "Soften lightning and flickering lights." docs/town/INTERFACE.md:62 demands it for "the neon fir of the motel and for every lamp on the ride". 2. The player switches it on. The lightning becomes weaker (storm.gd:716). 3. In the new night only open_air.gd:585-592 and host.gd:488 read the setting. None of the four places above asks for it, and no test covers it. 4. At the motel the neon fir switches hard on and off. Every 13 seconds it flickers for half a second between 25 and 100 % by sin(_clock*61), which is 9.7 times a second. That goes to the court and into room six. When the truck sinks, its head lamps drop to 35 % 3.1 times a second for up to five seconds. In the cells the lamps dip to 45 % up to four times within a third of a second. I counted this from the formulas at 60 pictures a second (hunt/windows/flicker.py): at most 5, 4 and 4 falls within one second.
- **What it does to the player:** The usual limit for light-sensitive people is three flashes a second. Somebody who relies on this setting gets five within half a second at the motel, again and again.
- **Proposed:** motel/place.gd after line 1112: `if air.calm(): on = air.blink()`. ride/place.gd:403: `(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)`. cells/place.gd:850: `var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.`. ride/roadside.gd:604: `place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))`. All four fit into a small update. I have not run them.

- **Second reader:** It is real. I opened the places alone in the game, headless, and read the lamps 60 times a second with the setting off and on. As delivered both are the same: - motel fir (game/town/motel/place.gd:1109-1115): out for 0.9 of every 2.6 s, and every 13 s it flickers for half a second at 9.7 times a second, up to 5 flashes within one second, from full to dark - lamps of the sinking truck (game/town/ride/place.gd:403): up to 4 a second - flashers on the road (game/town/ride/roadside.gd:604): hard on and off, once a second - cells (game/town/cells/place.gd:850): up to 5 dips a second, to .45 - one that the finding does not have: the school when the hum comes back (game/town/school/place.gd:270), about 15 flashes a second for 0.4 s, down to .21  More than three flashes in one second is the usual limit for people with photosensitive epilepsy (WCAG 2.3.1).  The promise stands in docs/town/PLAY.txt:10-11 and game/ui/options.gd:92 ("Soften lightning and flickering lights."). The switch exists and arrives in the town (game/main.gd:367 sets town.calm; game/town/open_air.gd:584-592 has calm() and blink()). These five lines do not ask for it.
- **Better repair:**

      Five lines, tabs as in the files:
      
      1. game/town/motel/place.gd, _blink(), new line after 1112 and before "if _dread>0.: on = 0.":
      	if air.calm(): on = air.blink()	# Reduce flashes: it swells and sinks.
      
      2. game/town/ride/place.gd:403 becomes:
      	return clampf((9.-_drowned)/3.,0.,1.)*(1. if _drowned<4. or side.air.calm() or fmod(_drowned*3.1,1.)>.22 else .35)
      
      3. game/town/ride/roadside.gd:604 becomes:
      		place.lamp_level(i,_dim[i]*(1. if beat==0. else air.blink(beat,beat*.36,i*.37)))
      
      4. game/town/cells/place.gd:850 becomes:
      	var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.
      
      5. game/town/school/place.gd:270 becomes:
      		lamp_level(1,.12+.5*absf(sin(_flare*47.)) if _flare>4.55 and _flare<4.95 and not air.calm() else 1.)
      
      Tried in the real places, with the scripts changed in memory only; all five compile.
      - Setting on: no fall of the light any more, largest step between two pictures .01. The fir swells between .35 and 1, the truck's lamps only fade, cells and school burn steadily.
      - Setting off: the same numbers as delivered, so pictures and tests do not change. The fir still goes out before door six.
      
      The measurement is calm/calm.gd with run1.log. Only the picture tool tools/town/air/look.gd ever switches town.calm on; no test does.

### dead_ends-9 · If she turns back soon after leaving a place, the truck drives past its turnout without stopping, in both directions.

*small, sure 0.95*

- **Where:** (a log of the hunt) (_pull_in), 237-243 (_halt), 424-446 (_manoeuvre); (a log of the hunt)
- **Seen:** 1. She drives away from Alice's house, which lies at 832 m, and at 818 m turns round to go back. 2. With W held the truck passes the turnout at about 9 m/s and runs to the end of the road. Kit: 'That was it. Turn around.' 3. It is turned there and passes the house a second time at 9.6 m/s. 4. The stop she came from is skipped until she has been more than 45 m away from it, and turning round does not end that. She can only stop by hand, within 16 to 20 m. run1.txt, part truck; by the code the same holds at every place.
- **What it does to the player:** All night the truck has stopped at places by itself, so she relies on it. Coming back for something she forgot, she rushes past the house twice and hears that this was it. Nobody is stuck for good.
- **Proposed:** drive.gd:271: `>45.` becomes `>10.` A stop behind her is not considered anyway (line 242 requires d>-.5), so it only has to be skipped while she is standing at it. Not tried in the game.

- **Second reader:** It is real. Read: the ride begins with drive._skip set to the place she comes from (ride/place.gd:118), and _halt() leaves that stop out (drive.gd:240). _pull_in() clears it only when she is more than 45 m away (drive.gd:271). Whoever turns round sooner has the turnout still switched off and drives past. Run of the first reader (hunt/dead_ends/run1.txt, truck): away from Alice's house for 3 s to 818 m, turned round, past the house (832 m) at 8.7 and 9.6 m/s with skip 'house'. E still lets her out when she stops there by herself, so small. My run with the repair (dead_ends_check/run1.txt, truck): the same drive, _skip is empty at 818 m, and the truck stops by itself at 832 m, halted 'house'. Four more seconds of W and she is at 848 m, so she is not held there. This is not in wt/fix yet.
- **Better repair:**

      game/town/ride/drive.gd, func _pull_in(), line 271.
      Old: `\t\t\tif each.id==_skip and (each.road!=road or absf(each.at-where())>45.): _skip = ""`
      New: the same line with `>10.` instead of `>45.`
      What could break: the truck could stop again directly after leaving. It does not, because _halt() ignores a stop that lies behind her. In the station lot she starts at 46 m with the stop at 50 m behind her, and the automatic homecoming still needs 70 m driven.
      Test: tools/town/ride/drive_test.gd; no line of it holds the 45 m. I ran its parts _steer (all stops from both sides, 'turns in at', 'and drives on from') and _obey (all trips) with the repair: 0 failed (run2.txt). The third part, _words, only asks for the way and does not touch this line; I did not run it.

## The old exchange {exchange}

The helper of this place has worked through these, and it is merged.

### goals_b-7 · At the cord board a man who is not next gets three answers that all cost a minute, and nothing says how to let go of him; "Pull the cord." names a thing that is called "Lamp".

*hurts, sure 0.75*

- **Where:** game/town/exchange/place.gd:235-261, 322-342; board.gd:97
- **Seen:** 1. Six lit lamps, all called "Lamp"; five of the six are not the first caller. She plugs into lamp 1: "Wesley Du." 2. Goal: "Somebody called before him. Look at the sheet." At the same time "Somebody's coming.", "Get out of there." and "Nobody came." stand there to be chosen. 3. T says "What do you think they want to hear?" and the third time "tell him somebody's coming", which is the mistake here. 4. Any answer costs a minute, he says "I'll hold." and the same three answers come back. Measured from step147: keys 1, 2, 3 and she is dead. 5. The free ways out (E on the same lamp, or on another lamp) are told nowhere. When a man has been told, the goal is "Pull the cord.", but the prompt at his plug says "Lamp", and the only thing named like a cord is the loose "0009" (measured; it costs nothing).
- **What it does to the player:** The goal does warn that somebody called before him, but the answers and the hints pull the other way, and she does not learn that hanging up is free. Whoever thinks an answer is owed dies here.
- **Proposed:** exchange/place.gd:336: "Somebody called before him. Pull the cord, then look at the sheet." In _show(): "for i in 7: named(\"jack_%d\" % (i+1),\"Cord\" if i==plugged else \"DISPATCH\" if i==CHILD else \"Lamp\")". In hints() before line 342: "if plugged>=0 and plugged<CHILD and cleared<6 and CALLERS[plugged]!=MEN[cleared]: return [\"exchange_2\"]".

- **Second reader:** It is real. game/town/exchange/place.gd:241 offers the three answers of COMING (line 25) to whoever is plugged in. For a man who is not next all three count (253-259). The goal (336) says only "Look at the sheet."  The free ways out do exist: E on the same lamp (209-211) and E on another lamp (218). Neither the goal, a hint nor a name mentions them for this case. exchange_3, "tell him somebody's coming. Then pull the cord.", describes the mistake here.  board.gd:97 names the plugs "Lamp" once and never changes it, so the goal "Pull the cord." (332) points at nothing with that name. The only loose cord is "0009".  The finder's log: three answers, dam_1, dam_2, death. Five of the six lamps are the wrong ones to begin with, so this is common. The goal does warn that somebody called before him, so "hurts" and not more.
- **Better repair:**

      (1) game/town/exchange/place.gd:336, the else text
      old: `"Somebody called before him. Look at the sheet."`
      new: `"Somebody called before him. Pull the cord, then look at the sheet."`
      
      (2) same file, hints(), before line 342 `	return ["exchange_1","exchange_2","exchange_3"]`:
      	if plugged>=0 and plugged<CHILD and cleared<6 and CALLERS[plugged]!=MEN[cleared]: return ["exchange_2"]
      
      (3) game/town/exchange/board.gd, show_state(), after line 222 `	_head.visible = not place.headset`:
      	for i in 7: place.named("jack_%d" % (i+1),"Pull the cord" if i==place.plugged else "DISPATCH" if i==CHILD else "Lamp")
      
      The goal, the name and the hint then say the same. _show() calls show_state() at every change of `plugged` and after a load.
      
      Run: at lamp 1 the goal is the new one, the prompt is "E    Pull the cord", and T says "The sheet on the desk says who called first." E lets go of him and costs nothing. The right man is told, the prompt is "Pull the cord", and one line is cleared. The seventh lamp keeps "DISPATCH" until its cord is in. A whole night through the board had 0 fails.
      
      The tests use only the ids jack_N (exchange/solve.gd, walk.txt, real.txt, night.txt).
      
      Tests: whole.py open, whole.py shut --die exchange, exchange/real.gd.

### saves-6 · A save during the fall of the bridge or during the six sirens skips that moment after Continue.

*small, sure 0.93*

- **Where:** game/town/night.gd:139-140 and 1036-1038 (the effect is given once, the save stands on the wait after it); game/town/exchange/place.gd:390 and 405-407
- **Seen:** Bridge: 1. The nine seconds in which it goes have begun and she saves or leaves. 2. After Continue the lamps over there burn on without a sound until the twelve seconds of waiting are over, then all eight are dark at once and the driver says 'Just saw the bridge go out in my mirror.' Sirens: 1. She turns the brass key and saves or leaves within the next 38 seconds. 2. After Continue all six lights in the window are on, no siren is heard, and the goal is already 'Go home along the poles.' Measured: run2.txt part I and run1.txt part X.
- **What it does to the player:** She misses the event the introduction builds up to, or the climax of the exchange. It only happens if she saves or leaves inside those seconds.
- **Proposed:** exchange/place.gd:390: '"turned":turned' becomes '"turned":turned and sung'; she turns the key once more and hears all six. Bridge: give night.gd a restore(data) that calls super(data) and then, if state.list is 'handover', state.step is above 0 and the step before is ['call','_bridge_goes'], does 'state.step -= 1' and 'works.due.push_front("begin")'. Neither was tried in the game.

- **Second reader:** It is real. Bridge: _bridge_goes() (game/town/night.gd:1036-1038) gives the effect once and goes on to the step ['wait',12], where the save stands. After a load nothing starts the bridge again (finder's run2.txt part I). Sirens: game/town/exchange/place.gd:405-407 calls valley.wake(true) and awake(), so all six lights are on at once without a sound and the goal is already 'Go home along the poles.' (finder's run1.txt part X). In both places she has to save or leave within 12 or 38 seconds, so it is rare, but what is lost is the event the introduction builds up to, or the climax of the exchange.
- **Better repair:**

      Bridge, game/town/night.gd, new function before 'func on(event' (631):
      func restore(data: Dictionary) -> void:
      	super(data)
      	if state.list!="handover" or has("bus_saved") or state.step<1: return
      	if _steps(state.list).slice(state.step-1,state.step)!=[["call","_bridge_goes"]]: return
      	state.step -= 1
      	works.still = 0.	# Or the twelve seconds would go on from where they were.
      	if "begin" not in works.due: works.due.push_front("begin")
      The line with works.still is needed and is missing in the lead's working copy. Without it the driver said 'Just saw the bridge go out in my mirror' 8.1, 4.1 and 1.1 seconds after the load when saved 4, 8 and 11 seconds into it, so into the bell and the crash. With it he always waits the full twelve.
      Sirens, game/town/exchange/place.gd, restore(), old lines 405-407:
      	if turned:
      		valley.wake(true)
      		if not sung: awake()
      new:
      	if turned: valley.wake(sung)	# Saved while they sound: all six once more.
      This is simpler than the finder's proposal, because the key need not be turned a second time, and dump() stays as it is.
      Tried: saved 2.5 s into the bridge it goes once more and he speaks after 12 s; saved 4.3 s into the sirens they begin at the first one, are heard to the end, and the night goes on. The helper's commit 5d7033f does the same for the sirens.
      Test: _the_bridge_again() in test_story.gd (loads at .5, 4, 8 and 11 s) and tools/town/exchange/real.gd.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### saves-7 · After a save in the middle of a call inside a place, the voice and the answers go on although the receiver lies on the hook.

*small, sure 0.92*

- **Where:** game/town/motel/place.gd:479-507 (stage goes back to 'rings', the line and the answers of the story stay); game/town/exchange/place.gd:392-408 (nothing is plugged in after a load), 245-246 (_answer)
- **Seen:** Room six: 1. Ora speaks on the telephone and she saves. 2. After Continue the telephone rings, and at the same time Ora's sentence 'I can hear him. Oh, God bless you, I can hear him breathing.' is heard with the receiver down. 3. She picks up and hears the same sentence again. If the answers were on the screen, they stand there while it rings; key 1 makes them vanish and nothing follows. At the board of the exchange: the three answers stand there although no cord is in and the headset is off, and choosing one does nothing. Measured: run2.txt part H and run1.txt part X.
- **What it does to the player:** The quietest and eeriest call of the night comes twice and shows its workings, and answers on the screen do nothing. Nobody gets stuck: it goes on once she picks up or plugs in again.
- **Proposed:** motel restore(), before _show(): if _s.stage is 'rings', 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("six_phone"))'. exchange restore(), before _show(): 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("line_"))'. Ask has_method("_cut") first because of the stand-in nights of the tools. Not tried in the game.

- **Second reader:** It is real. Motel: restore() sets the stage back to 'rings', but the sentence and the answers of the story stay (game/town/motel/place.gd:479-507). Exchange: nothing is plugged in and the headset is off after a load, but works.saying and the answers remain (game/town/exchange/place.gd:392-408). Measured by the finder: run2.txt part H, run1.txt part X. Ora is heard while the telephone rings, and the same sentence comes again when it is picked up; answers stand there that do nothing. Nobody gets stuck.
- **Better repair:**

      game/town/motel/place.gd, restore(), between line 506 (if _lost() and _s.stage!="over": _empty()) and the last _show():
      	# It rings again, so nobody speaks out of it yet, and nobody waits for an answer.
      	if _s.stage=="rings":
      		night.offer({})
      		if night.has_method("_cut"): night._cut(func(each: Dictionary) -> bool: return each.scene.begins_with("six_phone"))
      game/town/exchange/place.gd, restore(), after line 403 (if board.child_done and not freed: _quiet = 0.):
      	# The cord is out and the headset is off: nobody speaks, and nobody waits for an answer.
      	night.offer({})
      	if night.has_method("_cut"): night._cut(func(each: Dictionary) -> bool: return each.scene.begins_with("line_"))
      has_method is there because of the stand-in nights of the tools. _cut() inside a restore is safe: it only appends 'heard:...', which both places ignore at that moment, and a sentence that was cut is not given back by restored_speech(). Do not do the same in one central place for the booth in the yard, because its receiver stays up.
      Tried in both places, saved in the middle of the sentence and with the answers on the screen: silence and no answers after Continue, the call can be taken again and comes to its end, and at the board the first line can be cleared. The helper's commit 5d7033f repairs the exchange in the same way; I saw no commit for the motel yet.
      Test: the load cases of the motel and of tools/town/exchange/real.gd.

### dead_ends-10 · In the old exchange the goal says 'Pull the cord.' after the cord has already come out together with the headset.

*small, sure 0.95*

- **Where:** (a log of the hunt) (goal), 279-286 (_unplug), 364-367
- **Seen:** 1. The last lamp: 'Is somebody coming?' She answers and hears 'Okay.' 2. In the silence after it the headset comes off, by E or by stepping more than 2.4 m away, and the cord comes out by itself. 3. The goal is 'Pull the cord.' with nothing plugged in. After 25 s and T he asks 'They've been holding a long time. What do you think they want to hear?' 4. E on the lamp without the headset does nothing for the story. Putting the headset on and plugging in again goes on, but the goal still says 'Pull the cord.' while the answer 'Somebody's coming.' is waiting. run2.txt, part cord.
- **What it does to the player:** In the quietest moment of the night she looks for a cord that is no longer there, and nothing says that she needs the headset again. Nobody is stuck for good.
- **Proposed:** exchange/place.gd:327: `if silent() and (board.child_done or told): return "Listen." if board.child_done else "Pull the cord."`. Without a cord in, the lines below then give 'Put on the headset.' and 'Answer the last lamp.' by themselves. Not tried in the game.

- **Second reader:** It is real. Read: exchange/place.gd:327 answers with 'Pull the cord.' as long as silent() (line 123) is true and the child is not done, without asking whether a cord is in. More than 2.4 m from the seat the headset comes off by itself and _unplug() pulls the cord (364-367, 279-286: plugged -1, told false). Then there is nothing left to pull; what she has to do is take the headset and answer the last lamp once more. Run of the first reader (hunt/dead_ends/run2.txt, cord): 'Pull the cord.' with plugged -1, also when the headset is on again and the answer stands on the screen. My run with the repair (dead_ends_check/run1.txt, cord): said it, 'Pull the cord.'; three steps away, 'Put on the headset.'; headset on, 'Answer the last lamp.'; said once more, 'Pull the cord.'; pulled, 'Listen.' This is not in wt/fix yet. She can get on without the repair by trying the board, hence small.
- **Better repair:**

      game/town/exchange/place.gd, func goal(), line 327.
      Old: `\tif silent(): return "Listen." if board.child_done else "Pull the cord."`
      New: `\tif silent() and (board.child_done or told): return "Listen." if board.child_done else "Pull the cord."`
      The lines below it already have the right texts: 331 'Put on the headset.' and 334 'Answer the last lamp.' They cannot run into MEN[6], because 334 comes before 336.
      What could break: an empty goal in the silence, for which the comment at 326 warns. Every way through 328-336 returns a text.
      Test: tools/town/exchange/solve.gd, played by tools/town/host/bot.gd. With the repair my robot played the exchange from the front door to the poles, 0 fails, with the goals in the right order up to 'Pull the cord.', 'Listen.', 'Turn the brass key.' (run2.txt, exchange).

## Kit's kitchen {kit}

The helper of this place has worked through these, and it is merged.

### goals_b-8 · In Kit's kitchen the thing called "Left burner" punishes her for following "Light the stove.", and nobody says why.

*small, sure 0.8*

- **Where:** game/town/kit/place.gd:178, 470-473, 585-588 and hints 553-555
- **Seen:** 1. Goal: "Light the stove." 2. On the stove two things have names: "Gas stove" (lights it) and "Left burner" (has no pilot light). 3. She uses "Left burner": it hisses, no flame. 4. Nine seconds later: "That cost a minute. There's one more to spare." The goal is unchanged, with "You can spare one more mistake." below it (measured from step133). 5. T says "You've already told yourself." and "Play it again. You were very clear.", but her tape does not mention a burner.
- **What it does to the player:** The minute is her own, and the third one kills her. The only sign beforehand is a hiss, and no paper or voice says that this burner has no pilot. She learns that something was wrong but not what, and may do it again.
- **Proposed:** kit/place.gd:178: name it "Left burner, no pilot light". Or let the first time be the warning, line 588: "if before<GAS and _gas_open>=GAS and not _step(\"gas_left\"): _slip()" (_step returns true only the first time).

- **Second reader:** It is real. game/town/kit/place.gd:178 names two things on the stove, "Gas stove" (lights it, 465-469) and "Left burner" (no pilot, 470-473). The goal is "Light the stove." (548). Nine seconds after the gas is opened there it costs a minute (585-588). kitchen_1 and kitchen_2 (555) send her to her own recording, which does not mention a burner. The finder's log: slips {"kit":1} nine seconds later, goal unchanged.  The mistake is intended (INTERFACE.md:251: "The gas left open without a flame"). The same file also says that a mistake has to be known as wrong beforehand, and here only the hiss and the missing pilot flame tell her.  The whole front of the stove is "Gas stove" and the left burner is only a small knob box (168), so few players will pick it. It costs one of two spare minutes. That makes it small.
- **Better repair:**

      game/town/kit/place.gd:178
      old: `["burner_left","Left burner"]`
      new: `["burner_left","Left burner, no pilot light"]`
      
      Nothing else. She can then read before she uses it why it will not light, and the mistake stays a mistake.
      
      Do not take the finder's second proposal (the first time free). tools/town/kit/solve.gd, wrong(), uses exactly this burner as its mistake (`use burner_left`, `wait 10`), so that test would break, and the player would still not learn the reason.
      
      Run: the name is there in the kitchen, and the whole night through Kit's house had 0 fails. No test reads this name.
      
      Tests: whole.py shut --die kit, and kit/real.sh with real_a.txt.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

- **Second reader:** It is real. game/town/school/place.gd:358-360 switches the mirror by position only. game/town/cells/mirror.gd:41 does so by height and direction of view only. game/town/cells/place.gd:404 and 408 make two lamps with shadow=true. town.gd gets only 'calm' from the settings (main.gd:367). The hint in options.gd:88 does say "of the station", so nothing false is promised, and both places are light compared with the station (school at most 96 draws, cells 326-427 by their READMEs). Only a slow PC notices it, in two of nine places. My run with the repair (hunt/speed_check/game.txt): setting off, the mirror of the school stops drawing and the water is told so; on again, both come back; the cells load without an error.
- **Better repair:**

      Only the mirror half.
      - game/town/town.gd after line 31: var mirrors := true	# Window reflections, in the settings. The water in a place is one, too.
      - game/main.gd after line 367 (town.calm = prefs.flash_reduce): 	town.mirrors = prefs.reflections
      - game/town/school/place.gd:358 new: 	var wet: bool = town.mirrors and at.x<19. and (at.z<6. or at.x<-8.2)   and below it: 	_pools.set_shader_parameter("mirrored",town.mirrors)
      - game/town/school/water.gdshader after line 12: uniform bool mirrored = true;	// Window reflections, in the settings.   and line 61: put the loop into if (mirrored) { ... }   Without this the last picture stays frozen in the water.
      - game/town/cells/mirror.gd:41 new: 	var seen: bool = eye!=null and get_parent().town.mirrors and eye.global_position.y>level+.02 and _in_sight(eye)   (river.gdshader:40 already turns black without a mirror)
      - tools/town/air/look.gd after line 35, the stand-in for the town: 	var mirrors := true
      Leave the shadow lamps alone. Without shadow the blue lamp in front of the door (range 9) would shine through the front wall into the office. That is worse than the cost.
      What could break: with the setting off the school's water turns black at a flat angle; look at one picture of it. The headless run does not compile shaders, so stage shaders is needed, then warm and travel.

### dead_ends-4 · If she gets into the truck during her own answer on Kit's wall phone, his house can never be finished and the night cannot reach its end.

*stops_the_game, sure 0.95*

- **Where:** (a log of the hunt) (heard, the only place that sets kit_chair), 598, 717-723 (restore has no net); (a log of the hunt) (_arrive)
- **Seen:** 1. At Kit's the wall phone rings and she lifts it. The single answer 'Third pot. The key's in the cup. Sit down a minute.' stays on the screen wherever she goes in this place. 2. She walks to the truck with it still open (12 s) and presses 1 there. The goal is at once 'Take the key and go.', and she gets in 1 s later, within the 4.4 s of the sentence. 3. _arrive() cuts the sentence and hands heard:kitchen_you to the truck instead of the house, so kit_chair is never set. 4. Back at Kit's the phone is silent, T only says 'You've already told yourself.', she walks out with the key, kit_done does not come and Lyle does not stand in the lane. The house says 'Take the key and go.', the truck says 'Drive to Kit's lane for the key.' 5. Getting into the truck has also overwritten the last call with this state (measured). run2.txt, part kitcall. That the old exchange then never calls follows from the code, which needs all six names; I did not play on to it.
- **What it does to the player:** It is rare, because she has to carry the open question all the way to the truck. But it is final, and it comes late in the night after all the other rescues.
- **Proposed:** kit/place.gd, a net before line 598: `if night.has("kit_answered") and not night.has("kit_chair") and not night.busy(): heard("kitchen_you")`. It also heals saved nights, and in the normal course it is harmless because _step("chair") counts only once. Not tried in the game.

- **Second reader:** It is real. Read: the answer sets kit_answered and says kitchen_you (kit/place.gd:506-510). kit_chair is set only in heard("kitchen_you") (529-535). Getting into the truck changes the place, and story.gd:654-660 (_arrive) cuts the sentence; its 'heard' goes to the place where she is now, which is the ride. kit/place.gd:598 needs kit_chair for kit_done, and without it neither Lyle nor the exchange comes. No other line sets kit_chair. Of all places this is the only one without a net for a sentence that is cut by leaving. Run of the first reader (hunt/dead_ends/run2.txt, kitcall): kit_chair never comes, goal 'Take the key and go.', no Lyle, and the retry point has been overwritten by getting into the truck. So only a new night helps. It is rare: the sentence lasts 4.4 s and the truck stands about 30 m away. The likelier way: she lifts the receiver, drives off without answering, comes back, and the only answer stands on the screen beside the truck. I played that way with the repair (dead_ends_check/run2.txt, kitlate); it leads to the same state.
- **Better repair:**

      game/town/kit/place.gd, func frame(), before the comment at line 597 (`# What she heard first on the tape is what she comes to last.`), one new line:
      `\tif night.has("kit_answered") and not night.has("kit_chair") and not night.busy(): heard("kitchen_you")`
      It also heals saved nights. Measured with the repair (run1.txt kitcall, run2.txt kitlate): when she is out of the truck again, chair, kit_done and 'There you are.' follow at once, and because Lyle stands less than 5 m away she sits in the truck with him .2 s later, goal 'Take Lyle to the station.' That is abrupt but right. Do not tie it to her walking to the house, because the goal there tells her to go.
      What could break: the ordinary call, if the net were faster than the sentence. While the sentence waits or is spoken night.busy() is true, and _step("chair") works only once.
      Test: tools/town/qa/whole.py shut --fast, whose robot plays Kit's house with the ordinary call. wt/fix has this line already.

- **Repaired** in kit/place.gd.

## The program around the night (main, dispatcher, hud, papers, preparation, resolution, settings) {engine}

### controls-2 · The game opens as a window of 1280x720 real screen pixels, whatever the screen or the Windows scaling, and F11 and Alt+Enter do nothing.

*hurts, sure 0.88*

- **Where:** game/project.godot [display] (no window mode set); game/main.gd:28 ("fullscreen":false) and 385-391; game/ui/options.gd:15; docs/town/PLAY.txt
- **Seen:** 1. The player starts the program. The engine's allow_hidpi is on, so Windows does not enlarge the window. It covers 44 % of a 1920x1080 screen, 40 % of 1920x1200, 25 % of 2560x1440, 19 % of 3440x1440 and 11 % of 4K. 2. The goal line is 16 pixels (hud.gd:180). By calculation that is about 2.5 mm on a 27 inch 4K screen and 1.4 mm on a 15.6 inch 4K laptop. 3. On a 1366x768 laptop, window plus title bar need about 751 rows and about 728 are free above the taskbar. 4. She presses F11 or Alt+Enter: nothing (tried at the title). PLAY.txt does not mention full screen. 5. The maximise button works but is forgotten at the next start. Settings > Picture > Full screen works and is remembered, but she has to find it.
- **What it does to the player:** The first impression of a first-person horror game is a small window with the bright desktop around it and tiny text. Uneasiness has a hard time there.
- **Proposed:** project.godot [display]: add `window/size/mode=2` (maximised). main.gd:385-391 leaves that alone, because it acts only when the option changes. In main._input: KEY_F11 pressed and not an echo toggles prefs.fullscreen, calls _apply() and saves the settings. One line in PLAY.txt: "F11 Full screen".

- **Second reader:** It is real. game/project.godot:10-14 gives only the size and the stretch, no window mode. main.gd:28 has "fullscreen":false, and main.gd:385-391 changes the window only when that option changes. No code in game/ handles F11 or Alt+Enter. The option exists (ui/options.gd:15, 56) and is remembered, but docs/town/PLAY.txt does not mention full screen.
- **Better repair:**

      (1) game/project.godot, after line 12 `window/size/viewport_height=720` add `window/size/mode=2` (maximised). Do not use mode 3: the stored choice is Off, so main.gd:388-391 would switch back to the small window at once. It can go out in the small update with `--setting '[display] window/size/mode=2'` (tools/town/qa/update.py).
      (2) game/main.gd:391: `DisplayServer.WINDOW_MODE_WINDOWED` becomes `DisplayServer.WINDOW_MODE_MAXIMIZED`, otherwise leaving full screen ends in the small window again.
      (3) main.gd _input(), directly after line 1426 `if not ui_ready or quitting: return`, one tab in:
      `if event is InputEventKey and event.pressed and not event.echo and Keys.physical(event)==KEY_F11 and menu.capture_key=="" and prefs.keys_map.find_key(KEY_F11)==null:`
      and below it, two tabs in, six lines:
      `prefs.fullscreen = not prefs.fullscreen`
      `_apply()`
      `if menu.active=="settings": menu.update_choice("fullscreen")`
      `record.write("settings",prefs)`
      `get_viewport().set_input_as_handled()`
      `return`
      (4) docs/town/PLAY.txt, a line after `F5 / F9 ...`: `F11        Full screen, or a window`.
      (5) tools/town/qa/start_pack.sh:37: `mode="--resolution ` becomes `mode="--windowed --resolution `, otherwise Wine probably maximises and the software renderer has to draw the whole display.
      
      Tested headless: F11 switches the option on and off, writes it to disk each time, and an open settings page follows ('Off' to 'On'). Not tested, because it needs a display: (1), (2) and (5).
      
      Cost: more pixels to draw. world/resolution.gd lowers the 3D resolution by itself.

### controls-3 · Walking and turning with the arrow keys or a stick move only 60 times a second, so the picture jerks on every screen that is not exactly 60 Hz.

*hurts, sure 0.9*

- **Where:** game/dispatcher.gd:417-504 (walking, _arrows and _stick look in _physics_process); game/project.godot [physics] common/physics_ticks_per_second=60, no interpolation
- **Seen:** 1. On a 144 Hz screen the player holds W. Measured at 144 pictures per second: 84 of 144 pictures show no movement at all (58 %), the others jump by up to 4.95 cm. 2. She holds the right arrow, which the game recommends to touchpad players: again 84 of 144 pictures without a turn, the others turn 1.66 degrees at once. 3. An evenly moved mouse turns the view in every picture, so walking while looking with the mouse shows two rhythms against each other. 4. On a slow computer at 45 pictures per second every third picture moves twice as far (measured as a ratio).
- **What it does to the player:** Every walk through the hall, the school or the house stutters on 120, 144, 165 and 240 Hz screens and on computers below 60, although the frame rate itself is fine. It looks cheap, and it can make people feel sick in the wrong way.
- **Proposed:** main.gd _ready(), before _apply() (near line 205), when not headless: `var hz := DisplayServer.screen_get_refresh_rate()`; `if hz>0.: Engine.physics_ticks_per_second = clampi(roundi(hz),60,165)`; `Engine.max_physics_steps_per_frame = 16`. Measured with 144 ticks at 144 pictures: 0 pictures without movement and the same speed (1.93 against 1.95 m/s). The only other _physics_process is town.gd:331, a check of crossings, and there are no rigid bodies.

- **Second reader:** It is real. dispatcher.gd:417-504 moves the body and does the arrow-key and stick look in _physics_process; project.godot:25 sets 60 ticks and there is no interpolation. The first reviewer measured 84 of 144 pictures without movement at 144 pictures a second. A 60 Hz screen shows nothing of it.  IMPORTANT: the repair proposed with the finding breaks the town if it goes in alone. dispatcher.gd:544 `if motion.length_squared()<.00001: return` compares the step of one tick with a fixed 3.16 mm. From standing still she gains 14 x delta x delta in a tick: 3.89 mm at 60 ticks, 2.49 mm at 75, .68 mm at 144. My second run, feet touching a kerb of 10, 13, 15 or 18 cm: at 60 ticks she always gets up. At 90, 120, 144 and 165 ticks she is STUCK at every one of them, and at 75 ticks in nearly every case. With the line changed as below she gets up everywhere.
- **Better repair:**

      Put both parts in together, never part (1) alone.
      (1) game/main.gd _ready(), directly before line 205 `_apply()`, one tab in:
      `if DisplayServer.get_name()!="headless" and get_tree().get_script()==null:`
      and below it, two tabs in, three lines:
      `var hz := DisplayServer.screen_get_refresh_rate()`
      `if hz>60.: Engine.physics_ticks_per_second = mini(roundi(hz),165)`
      `Engine.max_physics_steps_per_frame = ceili(Engine.physics_ticks_per_second*8/60.)`
      The last line keeps today's limit of 133 ms per picture, so a slow computer does not fall into slow motion. The condition keeps tests and tools at 60.
      (2) game/dispatcher.gd:520 `_climb(motion)` becomes `_climb(motion,delta)`.
          Line 543 `func _climb(motion:Vector3) -> void:` becomes `func _climb(motion:Vector3,delta:float) -> void:`.
          Line 544 `if motion.length_squared()<.00001: return` becomes `if motion.length()<11.4*delta*delta: return` (3.17 mm at 60 ticks, as today).
      
      Tested at 60, 75, 90, 120, 144 and 165 ticks: kerbs of 5, 10, 13, 15 and 18 cm. Slopes of 30, 38 and 42 degrees at 60, 144 and 165 ticks: the same speed within 5 %. With 144 ticks the first reviewer counted 0 of 144 pictures without movement. I read the rest of the walking code: everything else uses delta. The only other _physics_process is town.gd:331, a check of crossings. Part (1) is only parsed, because it does nothing headless.
      
      What stays: at 240 Hz about a third of the pictures show no movement, and below 60 pictures a second it is as today. The delivered tests run at 60 ticks and cannot notice either fault. Run tools/town/test_look.gd and whole.py for the rest.

### speed-3 · Her feet and eyes move only 60 times a second with nothing in between, so walking judders on a 75, 120, 144 or 165 Hz screen and on a PC between about 35 and 55 pictures a second, while the mouse turns the view smoothly.

*hurts, sure 0.9*

- **Where:** game/dispatcher.gd:417-504 (move_and_slide 482, _set_eye 497, head bob 499-501, arrow keys and stick 428-430), no _process there; game/project.godot [physics]: 60 ticks, no interpolation
- **Seen:** Hold W or A on a 144 Hz screen. The mouse turns the view with every picture (main.gd:1437-1443), but her position changes only in the physics tick. Nothing in the game smooths it: no physics_interpolation in project.godot, and nobody reads Engine.get_physics_interpolation_fraction(). Calculated with a small model of the engine's ticks per picture at 1.92 m/s (hunt/speed/walk_steps.py, dispatcher_try.py): - 144 Hz: 58 % of the pictures show her where she already stood, then she jumps 32 mm. - 75 Hz: she stands still for one picture 15 times a second. - 40 pictures a second, a value the menu offers as Frame limit: steps of 32 and 64 mm in turn. Outdoors at a run a step is 53 mm. Walking sideways, something one metre away jumps by about 30 pixels at 1080p. Arrow keys and controller turn the view in the same ticks, up to 1.7 degrees each. It is even at 60 and at 30. The truck is not affected, because town.frame moves it with the picture.
- **What it does to the player:** It looks like stutter although nothing is slow, at the desk and in all places on foot, and no setting helps. A quick PC with a quick screen sees it most. The menu offers 90, 120 and 144 as frame limits, so such screens are expected. Tests that run headless or look at single pictures cannot see it.
- **Proposed:** In dispatcher.gd: - `var _step := Vector3.ZERO`; after line 483 `_step = Vector3(get_position_delta().x,0.,get_position_delta().z)`; `_step = Vector3.ZERO` before the returns in lines 421 and 443. - Line 244: `head.position=basis.inverse()*(offset+_lag-_step*(1.-Engine.get_physics_interpolation_fraction()))`. - New `func _process(delta): if _step!=Vector3.ZERO and not cinematic and not driven: _set_eye()`, with process_priority -1 so that it runs before main. Lines 428-430 (arrows and stick) belong in the same _process. - Once at the start: `Engine.physics_jitter_fix = 0.` On paper the steps are then even at every rate; not tried in the game. Do not use the project switch physics_interpolation: it would also touch everything that is moved in _process.

- **Second reader:** It is real. Code: game/dispatcher.gd moves and calls _set_eye (497) only in _physics_process (417-504). There is no _process, and nobody reads the interpolation fraction. Measured by me with the real dispatcher.gd (hunt/speed_check/walk.txt), W held for a second at 144 pictures/s: 84 of 143 pictures without any movement, then steps of up to 32 mm. At 120: 72 of 143, at 75: 29 of 143. Hurrying: up to 53 mm. Arrow keys: 58 of 100 pictures without turning, then up to 1.66 degrees. Even at 60 and at 30. At 45-50 the steps alternate one to two. Correction: V-Sync is on by default, and on an ordinary 60 Hz screen that half is mostly the missed refresh itself, so the repair adds little there. It counts above 60 Hz and on screens with a variable rate. The proposed version (x and z only) makes level walking even, but the height still jumps: on a 30 degree slope 84 of 143 pictures without change, on stairs 116 of 198. Setting physics_jitter_fix to 0 changed nothing in any row, so leave it alone.
- **Better repair:**

      This is the same fault as controls-3: put in ONE repair, this one. The finished file is new/dispatcher.gd (made from 1082395; dispatcher.gd is identical in wt/fix, so it can be copied). The edits in game/dispatcher.gd:
      - after 100: var _step := Vector3.ZERO	# How far the last tick took the eyes. The pictures until the next one share it out.
      - after 107 (name = "Dispatcher"): 	process_priority = -1	# Before main, which looks through these eyes.
      - after 155 (_lag = Vector3.ZERO in reset): 	_step = Vector3.ZERO
      - 244 old: head.position=basis.inverse()*(offset+_lag)   new: head.position=basis.inverse()*(offset+_lag-_step*(1.-Engine.get_physics_interpolation_fraction()))
      - before 417 a new function:
      func _process(delta:float) -> void:
      	if cinematic: return
      	if walking:
      		var stick := _stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)+_arrows(delta)
      		if not stick.is_zero_approx(): look(stick*delta*1460.0*look_speed/sensitivity)
      	if not driven and _step!=Vector3.ZERO: _set_eye()
      - delete 428-430 (the same stick lines) in _physics_process
      - first line inside 'if cinematic:' (418) and inside 'if driven:' (441): 		_step = Vector3.ZERO
      - after 480 (var stood := position.y): 	var eyes := position+_lag
      - after 486 (reset() of 'elif position.y < -1'): 	_step = position+_lag-eyes
      	if _step.length_squared()>.04: _step = Vector3.ZERO	# She was put somewhere else.
      Measured with it: 0 pictures without movement at 30, 45, 50, 60, 75, 90, 120, 144 and 240, every step 13.3 mm; slope 5.3-5.7 mm of height per picture instead of 0-13.7; stairs 1.2-11.1 instead of 0-26.7; arrows .69 degrees in every picture. The feet end in the same place on slope, stairs up and kerb, within 1 mm on stairs down. Sitting down, getting up, driving, restore and cinematic come out right. The whole game ran with it (truck, school, cells: hunt/speed_check/game.txt).
      What could break: the eye is up to one tick behind the body (3.2 cm walking, 5.3 cm hurrying). A test that steps _physics_process by hand and expects the arrows or the stick to turn her would fail; I found none. A key press of .07 s turns .0153 rad, test_look.gd wants .001 to .05. Stages: look, then night and story (not run by me).

### controls-4 · Alt+Tab, the Windows key, a volume key, Print Screen or any mouse click ends the preparation before the title for good.

*hurts, sure 0.85*

- **Where:** game/world/rehearsal.gd:91-95 (PATIENCE 1.2 s), text in line 398; docs/town/PLAY.txt ("Any key skips that")
- **Seen:** 1. First start: "Getting the station ready for your graphics card" with a percentage. This is the long start, so people do something else meanwhile. 2. She presses Alt for Alt+Tab, or the Windows key, or turns the volume up. Each arrives as a pressed InputEventKey. Three seconds into the preparation I sent Alt, Windows key, volume up, Print Screen, Shift and a mouse click, and each one set `skipped = true`. 3. The click on the window with which she comes back would do the same (that Windows passes this click on is from my knowledge of the engine, not tried). 4. The rest of the preparation is left out without a question.
- **What it does to the player:** Without knowing it she loses what the preparation is for. During her first night the picture stops for a moment whenever something new comes into view, just when a scare or a new place appears. The first session decides what she thinks of the game.
- **Proposed:** rehearsal.gd:95: `if event is InputEventKey and event.physical_keycode==KEY_ESCAPE or event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B: skipped = true`. Line 398 and PLAY.txt: "Esc skips this" instead of "Any key". game/tests/rehearsal_test.gd:131-143 presses Space and then needs Esc.

- **Second reader:** It is real. game/world/rehearsal.gd:95 takes every pressed key, mouse button and controller button after 1.2 s; the first reviewer sent each of these and each one set skipped. "For good" is too strong: wanted() (70-73) keeps no mark, so the preparation runs again at the next start, and the places in the town are prepared on the way there (town.gd:77 and 182, warm.gd). What she loses is the station in the first session. The project's own count (docs/qa/performance.md:347) says what that means without the preparation: 30 programs at the first look west, 35 at the hall door, 23 when the flashlight goes on, 16 when the red phone rings, and "on a real card each of those moments would have stopped the picture". Those are the moments of the opening. The length of the stops on a real card has not been measured.
- **Better repair:**

      game/world/rehearsal.gd:95, old: `if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton: skipped = true`
      new: `if event is InputEventJoypadButton or event is InputEventKey and event.physical_keycode in [KEY_SPACE,KEY_ENTER,KEY_ESCAPE] and not event.alt_pressed: skipped = true`
      
      Line 398: `Any key skips this` becomes `Space skips this`. The same words `Any key skips that` become `Space skips that` in docs/town/PLAY.txt:14, docs/town/PLAY_FIRST.txt:18, docs/PLAY.txt:14 and README.md:44.
      
      Tested: Alt, Windows key, volume, Print Screen, Shift and A no longer skip; Space, Enter and Esc do.
      
      What could break: nothing found. game/tests/rehearsal_test.gd presses Space with its physical code and needs no change, unlike with the Esc-only repair proposed first. No tool ends the preparation with another key.

### first_ten-8 · The preparation before the title is broken off by any mouse click, turn of the wheel, volume key or Alt+Tab, although the text only says that a key skips it.

*small, sure 0.7*

- **Where:** game/world/rehearsal.gd:91-95, text in line 398, docs/town/PLAY.txt:14
- **Seen:** First start on her PC: after 1.2 s the screen says "Getting the station ready for your graphics card. Later starts are quicker. Any key skips this, but the picture may then stop for a moment during play." with a percentage. She means to wait, but clicks into the window to bring it to the front, turns the volume up on the keyboard, or changes to another program with Alt+Tab. Line 95 sets skipped for every pressed InputEventKey and InputEventMouseButton; Alt alone is a key and the wheel is a mouse button. The loop ends after the current group of materials (lines 106-121) and the title comes without a word about it. Read in the code, not tried on Windows.
- **What it does to the player:** What was left out is built during play. The file's own header names the moments: the first flashlight and the first look into the hall, which in the introduction is the scene where the lights go out. She did not choose that and does not know why the picture stops.
- **Proposed:** rehearsal.gd:95: `if event is InputEventKey and event.keycode==KEY_SPACE or event is InputEventJoypadButton: skipped = true`, and in line 398 and PLAY.txt:14 "Space skips" instead of "Any key skips". Space is already the game's key for skipping, and game/tests/rehearsal_test.gd:132 presses it, so that test keeps passing.

- **Second reader:** It is real. game/world/rehearsal.gd:95 sets skipped for every pressed InputEventKey, InputEventMouseButton and InputEventJoypadButton after 1.2 s. I gave the delivered script such events (run2.log 0.4): click, wheel, Alt, volume up, E, Space and a controller button all end it. The text at :398 speaks only of a key. Not tried on Windows itself. Small, because nothing is lost for good: the title comes, the game may pause for a moment when something is drawn for the first time, and the next start prepares everything again.
- **Better repair:**

      game/world/rehearsal.gd:95
      old: `\tif event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton: skipped = true`
      new: `\tif event is InputEventKey and KEY_SPACE in [event.keycode,event.physical_keycode] or event is InputEventJoypadButton: skipped = true`
      :398 'Any key skips this, but' -> 'Space skips this, but'.
      docs/town/PLAY.txt:14 and docs/town/PLAY_FIRST.txt:18 'Any key skips that, but' -> 'Space skips that, but' (docs/PLAY.txt:14 has the same sentence for the old edition).
      With the new line only Space and a controller button end it (run2.log 0.4). Closing the window goes another way (_notification) and is untouched. game/tests/rehearsal_test.gd:128-143 presses KEY_SPACE as keycode and physical_keycode and checks that moving the mouse ends nothing, so by reading it keeps passing.

### speed-7 · In the preparation before the title one step builds the programs of two finishes in six lights within a single frame, so on a slow driver the words, the percentage and the skip key stand still for seconds, and a click made on the frozen icon can cancel the whole preparation.

*small, sure 0.6*

- **Where:** game/world/rehearsal.gd:91-119 and 396-399
- **Seen:** 1. run() starts its clock (line 99) and gathers everything (.84 s here, headless). Then each step draws six pictures of two finishes without a frame in between (lines 111-115). Only after the step come _tell(), a frame, and the look at `skipped`. 2. The first words therefore appear after the first finished step. In the main session's runs with a real GL driver without a card that was 5 to 8 s after the clock started, and the longest step took 57 s against 17 s for the usual one (town/lead/rehearse/*.txt). Those times are far too long for a real card; the ratio of about 3 is the point. 3. An older count gives 1,512 programs before the title (docs/qa/performance.md:49), about 15 per step. At .1 s per program a usual step takes 1.5 s and the longest about 5 s (calculated). 4. A key or click made on the frozen icon waits in the queue and arrives right after gathering. Line 94 ignores it only during the first 1.2 s of the clock. On a PC that gathers longer than that, it sets `skipped`, and all 104 steps are left out before a word was on the screen.
- **What it does to the player:** On a slow driver the percentage moves in jerks and a key seems to do nothing for seconds. Whoever clicked impatiently on the icon of a slow PC loses the preparation without knowing it and gets the stops during play instead, on just the machine that needs it most.
- **Proposed:** In run(): after `_take_over(game)` (line 104) `_clock = Time.get_ticks_usec()`, so that nothing pressed earlier counts. Before line 111 `var since := Time.get_ticks_usec()`, and after line 115, as in warm.gd: `if Time.get_ticks_usec()-since>100000: _tell(); await tree.process_frame; since = Time.get_ticks_usec(); if skipped: break`, written on separate lines so that the break belongs to the check.

- **Second reader:** It is real. game/world/rehearsal.gd:109-119 draws the six states of REHEARSED with force_draw and gives the frame back only after the last. My run of the delivered file with 100 ms per forced picture (hunt/speed_check/game.txt): the ten longest stops of the window were 602-609 ms, six pictures in one block; with .5 s per picture it would be 3 s. The click: _clock starts at line 99, before gather and _take_over. If those two take longer than PATIENCE (1.2 s; .84 s measured on this machine), a press that waited in the queue counts. My run with 1.5 s added there: skipped true after step 1 of 104. An empty project started the normal way shows that such a key arrives before the first process_frame (3 of 3). Correction: the words do not wait for the first six-light step; they already come with the quick page steps (106-108, _tell at 183).
- **Better repair:**

      game/world/rehearsal.gd
      1. The click, one line, the more valuable half: after line 105 (await tree.process_frame):
      	skipped = closing	# What was pressed on the silent window before counts for nothing.
      Closing the window meanwhile still works, because closing stays true. My patched copy does the same with a flag. In my test that flag did not stop the early key, because the test starts the game from inside a running frame and the key then comes after that signal; in a real start it comes before. Not tried in a real start.
      2. The block: after line 110 (_open_worlds(group)): 		var since := Time.get_ticks_usec()
      and after line 115 (_show(group,false)), inside the loop:
      			if Time.get_ticks_usec()-since<100000: continue
      			_tell()
      			await tree.process_frame
      			if skipped: break
      			since = Time.get_ticks_usec()
      Tried in the game: a key pressed in the middle of such a step ends the preparation there, its own things are gone, the game runs again, 0 things left in the wrong state. The longest stop with the repair was not measured; by its construction it is one program picture plus .1 s.
      What could break: game/tests/rehearsal_test.gd presses Space after one process_frame; I replayed that order against the patched copy and it passed. Combine with controls-4 (only named keys skip), which changes _input and the text in _tell; the test then needs that key. Test: game/tests/rehearsal_test.gd.

### controls-5 · Scrolling with two fingers on a laptop touchpad counts every small message as a whole notch of a wheel.

*hurts, sure 0.72*

- **Where:** game/town/host.gd:1041-1046 (answers); game/ui/documents.gd:827-828 (map, papers); game/art/field_view.gd:465-466
- **Seen:** Precision touchpads send many wheel messages of a fraction of a notch. The engine passes the fraction in event.factor, and nothing in game/ reads it. 1. Answers are on the screen and two fingers slide by the amount of one notch: eight messages of an eighth. Measured: the lit answer goes 0,1,2,0,1,2,0,1, while one mouse notch moves it by one. 2. The lit answer stays lit for 5 seconds, and E or a tap within that time gives it, whatever she is looking at. 3. On the wall map the same small movement goes from zoom 1 through 1.25, 1.56, 1.95, 2.44, 3.05 and 3.81 to the end at 4.2. One mouse notch gives 1.25.
- **What it does to the player:** On a laptop the answers cannot be chosen by scrolling and a wrong one is given easily. In the old exchange a wrong answer costs a minute and the third ends it. The map jumps from the whole county to a few streets and back.
- **Proposed:** One place at the top of main._input: for a pressed wheel button with event.factor below 1, add the factor to a sum kept per direction (cleared when the direction changes or after .3 s). Return without passing the event on until the sum reaches 1, then subtract 1 and let that one event through. A normal mouse has factor 1 and stays as it is.

- **Second reader:** It is real. Nobody in game/ reads event.factor. main.gd:1502 passes the bare button number to host.gd:1041-1046 (answers); ui/documents.gd:827-828 zooms by 1.25 for each message; art/field_view.gd:465-466 by .15. The first reviewer measured eight eighths of a notch: the lit answer runs 0,1,2,0,1,2,0,1 and the map goes from 1 to its end at 4.2. I set it to small because the screen itself names 1, 2 and 3 for the answers and the whole map is visible without zooming. That real touchpads send such fractions is knowledge of Windows and the engine, not tried here.
- **Better repair:**

      Do not swallow the events at the top of _input as proposed: ScrollContainers (book, log, settings) scroll by the factor, so seven of eight parts would be lost and every page would crawl. Instead:
      (1) game/main.gd:1502 `if event is InputEventMouseButton: mouse = event.button_index` becomes `if event is InputEventMouseButton:` and below it, two tabs in: `if not _notch(event): return` and `mouse = event.button_index`.
      (2) main.gd, before `func _stop_tape` (line 1645), add `var notches := 0.` and
      `func _notch(event:InputEventMouseButton) -> bool:`
      with this body, one tab in:
      `if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] or event.factor<=0. or event.factor>=1.: return true`
      `var by:float = event.factor if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -event.factor`
      `notches = by if notches*by<0. else notches+by`
      `if absf(notches)<.999: return false`
      `notches = 0.`
      `return true`
      (3) game/ui/documents.gd:828 `change_zoom(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8,at)` becomes two lines:
      `var part:float=clampf(event.factor,.05,1.) if event.factor>0. else 1.`
      `change_zoom(pow(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8,part),at)`
      (4) game/art/field_view.gd:465-466: `_zoom(.15)` and `_zoom(-.15)` become `_zoom(.15*(clampf(event.factor,.05,1.) if event.factor>0. else 1.))` and the same with `-.15`.
      
      Tested: three notches in eighths light answers 0, 1, 2 at the 8th, 16th and 24th message; a mouse still moves one per notch; a driver that sends no factor behaves as before; eight eighths zoom the map to exactly 1.25. Releases return at main.gd:1491, so nothing counts twice. (4) is only parsed.

### controls-7 · The number pad does not answer, although the screen says "Press 1, 2 or 3".

*small, sure 0.92*

- **Where:** game/controls.gd:59-62 (digit); game/town/host.gd:1030 and 1040
- **Seen:** 1. Somebody asks a question, the answers appear with 1, 2, 3 and the line "Press 1, 2 or 3". 2. She presses 1 on the number pad with Num Lock on. digit() returns KEY_KP_1, and host.gd accepts only KEY_1 to KEY_9. Measured: nothing happens. The 1 above the letters answers. 3. On the keypad of the telephone the number pad does work (main.gd:1578), so she has learned that it is good for numbers.
- **What it does to the player:** For somebody whose right hand rests on the number pad the game seems to ignore the answer while a frightened caller waits. There is no sound or word that explains it.
- **Proposed:** controls.gd digit(), after line 60: `if code>=KEY_KP_0 and code<=KEY_KP_9 and event.keycode==code: return (KEY_0+(code-KEY_KP_0)) as Key`. The condition on keycode leaves the pad alone when Num Lock is off. main.gd:1577 then takes the same digits, and 1578 becomes unnecessary.

- **Second reader:** It is real. game/controls.gd:59-62: digit() returns KEY_KP_1 for the number pad, and host.gd:1030 and 1040 accept only KEY_1 to KEY_9. The telephone does take the number pad (main.gd:1578), so she has reason to expect it.
- **Better repair:**

      game/controls.gd, digit(), after line 61 `if code>=KEY_0 and code<=KEY_9: return code` add, one tab in:
      `if code>=KEY_KP_0 and code<=KEY_KP_9 and event.keycode==code: return (KEY_0+code-KEY_KP_0) as Key`
      
      Tested: 2 on the number pad with Num Lock gives the second answer. Without Num Lock it moves the lit answer, as today.
      
      What could break: nothing found. The branches for the number pad in main.gd:1578, desk/dial.gd:385 and desk/vhf.gd:346 become spare, and no digit is entered twice, because each of them returns or is an elif. Test to run: tools/town/host/keys_test.gd.

### controls-8 · A device that reports axes all the time walks and turns her by itself and flips every prompt to controller buttons, and no setting ignores it.

*small, sure 0.8*

- **Where:** game/main.gd:1448-1450; game/dispatcher.gd:329-335 and 428-430; the dead zone in the settings ends at .4
- **Seen:** 1. Pedals, a throttle, a virtual pad or a worn stick is connected, with axes that do not rest at zero. 2. Measured during 2 seconds without touching anything: axes at .36 move her .38 m and turn the view by 29 degrees; axes at 1.0, as pedals or a throttle can rest, move her 2.25 m and turn her by 201 degrees; axes at .20 are harmless. 3. Every report above .32 sets `gamepad = true`. Each key press sets the prompts back to the keyboard and the next report flips them again (measured at .30 to .36). 4. The settings have no switch for controllers, and the largest dead zone does not stop an axis at 1.0.
- **What it does to the player:** With such a device the game cannot be played: the view spins and the names of the keys flicker. Few people are affected, but they will not guess that the pedals under the desk are the reason.
- **Proposed:** Trust a device only after a button on it was pressed. Keep a dictionary `trusted` in main, set by InputEventJoypadButton. main.gd:1448: accept InputEventJoypadMotion only when trusted.has(event.device). dispatcher.gd _stick(): `if not trusted: return Vector2.ZERO`, set by main for player.device. A person with a controller presses A at the title anyway.

- **Second reader:** It is real. main.gd:203-204 takes the first connected device. dispatcher.gd:329-335 reads its axes without a condition, 428-430 turns the view with them, 393 reads the trigger, and main.gd:1448-1450 switches the prompts at every report above .32. The largest dead zone in the settings is .4, and there is no switch for controllers. Rare: it takes pedals, a throttle or a badly worn stick. Judging by its strings the engine uses the SDL driver, which as far as I know keeps silent about an axis until it has really moved, so untouched pedals would mostly do nothing. I could not check that here.
- **Better repair:**

      Optional. An axis counts once it has been seen near its middle, or once a button on that device was pressed. This is gentler than "only after a button": there, somebody who starts with the mouse and then picks up a controller would push the stick and nothing would happen.
      (1) game/dispatcher.gd, after line 37 `var device := 0` add `var trusted := {}`.
      (2) dispatcher.gd, before line 329 `func _stick` add two functions:
      `func trusts(id:int,axis:int) -> bool:` with the body `return trusted.has(id) or trusted.has(Vector2i(id,axis)) or id not in Input.get_connected_joypads()`
      `func _pull(axis:JoyAxis) -> float: return Input.get_joy_axis(device,axis) if trusts(device,axis) else 0.`
      (3) Line 332: `Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y))` becomes `Vector2(_pull(x),_pull(y))`.
          Line 393: `Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT)>pulled` becomes `_pull(JOY_AXIS_TRIGGER_LEFT)>pulled`.
      (4) game/main.gd, after line 1426 add, one tab in:
      `if event is InputEventJoypadButton: player.trusted[event.device] = true`
      `elif event is InputEventJoypadMotion and absf(event.axis_value)<.25: player.trusted[Vector2i(event.device,event.axis)] = true`
      (5) main.gd:1448: `absf(event.axis_value)>maxf(.32,prefs.dead_zone)):` becomes `absf(event.axis_value)>maxf(.32,prefs.dead_zone) and player.trusts(event.device,event.axis)):`
      
      Only parsed: without a real device it cannot be tried headless. Tests that send stick events without a connected device behave as before. An open page can still scroll by such an axis (ui/skin.gd:50, ui/note_keys.gd:264-265).

### controls-9 · The name "Square stub: EMERGENCY RELEASE, ALL CELLS" runs 85 pixels out of its dark box on the right.

*small, sure 0.94*

- **Where:** game/town/cells/place.gd:376; game/ui/hud.gd:236-245
- **Seen:** 1. In the cells she looks at the square stub, the goal of that part of the mission. 2. The box under the point is always 340 wide (374 with high contrast), except for five names whose width is measured. 3. Measured: the box goes from 470 to 810, the words from 470 to 895. The last 85 pixels stand on the bare picture and the whole line sits off centre. The cause is the fixed width, so it is the same at every window size. Of the names in the 75 steps I looked at, this is the only one that is too long.
- **What it does to the player:** At a tense moment one line looks broken, and its end is hard to read where the wall behind it is bright.
- **Proposed:** hud.gd, after line 242: `width = maxf(width,ceilf(prompt.get_combined_minimum_size().x)+28.)`, for every name. The box then grows with the words and stays centred, because line 243 uses width.

- **Second reader:** It is real. game/town/cells/place.gd:376 gives the name. game/ui/hud.gd:240-243 makes the box 340 wide (374 with high contrast) and measures the words only for five other names. The words need 424.
- **Better repair:**

      game/ui/hud.gd, _place_prompt(), after line 242 (`width=maxf(164.,ceilf(prompt.get_combined_minimum_size().x)+44.)`) add one line, ONE tab in, so that it stands outside the `if` and holds for every name:
      `width=maxf(width,ceilf(prompt.get_combined_minimum_size().x)+28.)`
      
      Tested: box and words both go from 414 to 866, so the line is centred. 'Barred gate with a round keyhole' keeps its 340. Only names wider than 312 change.

### controls-10 · A click on the wall map during which the pointer moves by 5 points or more sets no pin and says nothing, even when the map cannot be moved.

*small, sure 0.7*

- **Where:** game/ui/documents.gd:825 (`drag_start.distance_to(at) < 5`), 829-831
- **Seen:** 1. The goal says to put a pin in the school. She sweeps to the place and clicks before the hand has come to rest. 2. Measured at zoom 1 with pointer movements of 0, 3 and 4 points between press and release: a pin. With 5, 6, 8, 12 and 20 points: nothing, no sound and no word. The points are those of the 1280x720 picture, so in the 1280x720 window 5 points are 5 real pixels. 3. At zoom 1 the whole map is on the screen and dragging moves nothing, so there is no reason to take the click for a drag.
- **What it does to the player:** Now and then a pin does not go in, although she clicked the right place. A new player concludes that the place was wrong and looks elsewhere on the map.
- **Proposed:** documents.gd:825: `elif drag_start.distance_to(at) < (24. if zoom_factor<=1. else 8.):` and, so that the pin lands where she pressed, `map_pin(drag_start)` in line 826.

- **Second reader:** It is real. game/ui/documents.gd:825 `elif drag_start.distance_to(at) < 5:` has no other branch, so the click is dropped without a word. At zoom 1 confine() (847-848) holds the sheet in place, so there is no drag it could be mistaken for. The first reviewer measured a pin at 0, 3 and 4 points and nothing from 5 on.
- **Better repair:**

      game/ui/documents.gd:825-826, old: `elif drag_start.distance_to(at) < 5:` and `map_pin(at)`
      new: `elif drag_start.distance_to(at)<(24. if zoom_factor<=1. else 8.):` and `map_pin(sheet.position+drag_start-origin)`
      
      Do not use the proposed `map_pin(drag_start)`: when zoomed in, the sheet has already moved with the pointer and the pin lands beside the place. Measured at zoom 1.56 after 6 points: .4148 instead of .4197. With the line above it is exact.
      
      Tested: at zoom 1 movements of 0, 3, 6, 7 and 12 give a pin where the button went down, 20 and 30 none. At zoom 1.56, 0, 3 and 6 give the pin and more is a drag. The stage 'pins' (tools/map/town_pins.gd) clicks without moving and should pass unchanged (read, not run).

### speed-1 · The automatic 3D resolution mistakes the black between two places for a slow card: on a slow PC a first trip throws it from 60 % back to 100 % and blinds it for minutes, and on a quick PC new places first appear blurred.

*hurts, sure 0.95*

- **Where:** game/world/resolution.gd:83-90 (with 117-125 and 140-156); game/town/warm.gd:57-66; game/town/town.gd:75-80 and 178-185
- **Seen:** 3D resolution stands on Automatic, the default (main.gd:25). 1. First night on this PC, first trip to a place. town.gd builds the place in one long frame, and resolution.gd:83 pauses its measuring for one second. 2. warm.gd then draws kind after kind in the black. Each of these frames lasts as long as the driver needs for the new programs. The tree is not paused, and the frame before was long too, so line 83 (delta>.25 and _last<.1) does not hold. Lines 90-97 count these frames as play at a few pictures a second. 3a. Quick card: below 40 % of the wanted rate one look is enough, so 1.00 goes to .75 and then .60. 3b. Slow card that had rightly settled at .60: the looks in the black are slower than the rate at which the way down began (line 149). Lines 151-155 then ignore the next 120 late looks and set the scale back to 1.00. With each further new place the number doubles: 120, 240, 480 looks of 1.5 s. Measured with the real game, headless, with its own resolution.gd, warm.gd and town.go; only the building time of programs and the card's time per picture were played by a wait (town/lead/hunt/speed/probe2.gd and probe2.txt). Quick card, ride to school, 200 ms per program: she sees the school at .60. Slow card (60 ms per picture at 100 %): .60 and 27 ms before the trip, 1.00 with 120 looks to ignore in the black, and 9 s after the arrival still 1.00 and 60 ms per picture.
- **What it does to the player:** The only help a slow PC gets by itself is taken away just when she steps into a new place. Calculated with the game's own rules for an 81-minute night on a card that manages 22 pictures a second at 100 % and 49 at 60 %: about 45 minutes at 22. This uses 29 ms per program (from QA.md:236-239) and program counts per place that I estimated from probe1.txt. With the same values a quick PC shows the first look at every place at 75 % (60 % with slower drivers) and needs 2.5 to 4 minutes to be sharp again. Once the driver has its programs, on the second night, it does not happen. It comes back after a new build or a new graphics driver.
- **Proposed:** resolution.gd, before line 83: `var town = get_parent().get("town")`, and in the condition of line 83 add `or (town and town.travelling)`. The node hangs directly under main, and main.town is a member. travelling is true from the first darkening to the end of the black, also in _draw_unseen after a load. I tried exactly this condition in the same run (hunt/speed/mended.gd): .60 stayed .60 and .75 stayed .75.

- **Second reader:** It is real. Code: game/world/resolution.gd:83 pauses the measuring only when the frame before was short (_last<.1). That one second is used up in the same call by the long build frame itself (_pause -= delta). In warm.gd:57-66 every frame is long, so the condition never holds again and lines 90-97 count these frames as play. One look below 40 % of the wanted rate is enough to go down (117-125). On a card that had settled at .60, lines 149-155 set the size back to 1.0 and ignore the next 120 late looks of 1.5 s, then 240, then 480. Runs: the hunter's run with the delivered scripts shows both cases (hunt/speed/probe2.txt). I did not repeat the delivered case. My own headless run of the whole game with the repair laid over it (hunt/speed_check/game.txt): ride to the school, 38 forced pictures of .32 s, 13.6 s of black, size .75 before and after, 0 looks ignored. Second trip with programs ready: 1.00 before and after. Corrections: a card that reaches about 55 pictures at .60 stays at .60 and is only blind for a while. The yard alone (five kinds) will usually not trigger it. It happens only while programs are new: first night, new build, new driver.
- **Better repair:**

      game/world/resolution.gd, line 83. Old:
      	if (delta>.25 and _last<.1) or get_tree().paused or get_viewport().disable_3d or not get_window().has_focus(): _pause = 1.
      New:
      	# Nor does the black between two places, where new programs are built.
      	var town: Variant = get_parent().get("town")
      	if (delta>.25 and _last<.1) or (town and town.travelling) or get_tree().paused or get_viewport().disable_3d or not get_window().has_focus(): _pause = 1.
      Fits a small update. The file is the same in wt/fix. It also covers the black after a load and at a death.
      What could break: a parent without a town gives null and behaves as before (tried in my run). The drive itself is not 'travelling', so measuring goes on there. game/tests/resolution_test.gd only calls look, limit and least. Stages: travel, warm.

### speed-2 · At every start the window shows nothing but the icon for about 10 to 16 seconds in one block, without a word, and whoever clicks or presses a key meanwhile can get "(Not Responding)" from Windows.

*hurts, sure 0.8*

- **Where:** game/project.godot:5-9 (splash = icon.png, main scene = main.tscn); game/main.gd:9-117 (preloads) and 119-210 (_ready without a frame in between)
- **Seen:** 1. Double click: a window with the icon on a dark field. 2. The engine loads main.tscn with everything it preloads. Then main._ready builds station, storm, desk, sound and town up to its first await in line 210. Until then no frame is drawn and Windows gets no answer, because the engine takes window messages only in its main loop, after _ready. Measured here: 5.4 s loading plus 6.5 s _ready = 11.9 s in one block, with 428 MB read (probe2.txt); 16 s in a busier moment (probe1.txt). The delivered Windows program under Wine needed 10.9 s to the title (pack_logs/start_windows_0593503e.log). A hard disk adds about 4 s or more for the 428 MB (calculated). 3. PLAY.txt:13-15 says that the first start takes longer and that any key skips it. So she presses a key or clicks. After about five seconds without an answer Windows greys such a window, writes (Not Responding) and offers to close it.
- **What it does to the player:** The very first impression looks like a crash. Some people will end the program there or start it a second time. Nothing says that something is going on. A good PC will be quicker than this shared machine, one with a slow disk slower. I could not measure a real Windows PC, and the Windows message follows from how Windows treats silent windows; I have not seen it.
- **Proposed:** Smallest: in project.godot:5 a splash picture with one line of text ("High Water Hotline is loading. This can take half a minute.") instead of icon.png. Then call `DisplayServer.force_process_and_drop_events()` in main._ready after lines 136, 138, 140, 143, 146 and 150, so that Windows gets its answer; the longest piece left is the storm with 2.7 s. For the 5.4 s before _ready: a small first scene with the same line of text that loads the 24 big scripts one per frame (list CHUNKS in hunt/speed/probe2.gd, longest 1.1 s) and then changes to main.tscn.

- **Second reader:** It is real. Code: main.gd preloads everything, and _ready has no await before line 210. The engine takes window messages only in its main loop, after that. My own run (hunt/speed_check/game.txt): 5.3 s loading plus 6.2 s _ready (7.7 s minus 1.5 s that my test waits), with 0 pictures drawn in all that time. The delivered program under Wine took 10.9 s to the title. This machine is shared and busy, so an ordinary PC with an SSD is probably quicker; I could not measure one. "(Not Responding)" follows from Windows' rule for silent windows after about 5 s. Neither of us has seen it. Severity lowered: nothing is lost and the title comes by itself. The costly part is that a click there can cancel the preparation, see the last finding; that one-line repair is worth more than this one.
- **Better repair:**

      Only the words, no change of the start order.
      1. New picture game/ui/loading.png with its .import (lossless, no mipmaps), at most 1280x720, background exactly Color(.098,.1216,.1255): the icon and under it "High Water Hotline is loading. This can take half a minute."
      2. Next full build: game/project.godot, line boot_splash/image: "res://icon.png" becomes "res://ui/loading.png". This also makes pack_list.py keep the picture.
      3. Small update, which cannot change project.godot: tools/town/qa/update.py, text LOADER, directly after the line ProjectSettings.set_setting("application/config/version","{version}"), two tabs deep and without curly braces because of .format():
      		var words := load("res://ui/loading.png") as Texture2D
      		if words and DisplayServer.get_name()!="headless": RenderingServer.set_boot_image(words.get_image(),Color(.098,.1216,.1255),false)
      Checked: set_boot_image(image, color, scale, use_filter=true) exists in 4.7.2, and an autoload's _init runs before main's _ready and can call it without an error (empty project, headless, 3 of 3). NOT seen: the picture itself. Somebody has to look at one start in a window before this is sent.
      Do not use DisplayServer.force_process_and_drop_events() as proposed: from memory of the engine it throws away close, size and focus messages too, so a click on the X could be lost or leave the game running without a window.

### speed-4 · The advice for slow computers names first a setting that is already off and last the one that saves most, and it leaves out the window reflections.

*small, sure 0.95*

- **Where:** docs/town/PLAY.txt:56-59; game/main.gd:28 (hq_glass false, shadows true, reflections true); game/ui/options.gd:16-22 and 58-62
- **Seen:** Somebody whose picture stutters reads: "turn off Detailed reflections under Picture and Depth of field under Look & movement, then Edge smoothing and Dynamic shadows." 1. Detailed reflections is off by default, so nothing changes. 2. The project measured at the desk that Dynamic shadows removes 504 of 721 draws and 998,856 of 1,601,038 triangles, and that "A smaller picture and no MSAA cannot remove that cost" (docs/qa/performance.md:274-277). So neither the automatic resolution nor Edge smoothing can do the same, but the switch comes last. 3. Window reflections is on by default and doubles the draws in single pictures while she moves: 1,478 instead of about 730 (performance.md:259). PLAY.txt does not name it.
- **What it does to the player:** On a PC that is held up by the number of draws or triangles she tries three switches with little or no gain, and may give up before the fourth, which takes away about two thirds of the work at the desk.
- **Proposed:** PLAY.txt:57-59: "If the picture still stutters, turn off Dynamic shadows, then Window reflections and Edge smoothing, all under Settings, Picture, and then Depth of field under Look & movement." In options.gd:61 add to the hint for Window reflections: "Turning it off helps a slow computer."

- **Second reader:** It is real. docs/town/PLAY.txt:57-59 says to turn off Detailed reflections first and Dynamic shadows last. game/main.gd:28 has hq_glass false (off already), shadows true, reflections true. docs/qa/performance.md, same pose: 721 draws and 1.60 million primitives with shadows, 217 and .60 million without. A picture that also draws the window reflection has 1,478 draws instead of 718. Those counts are from an old commit (ca453a03), so the size may differ today; what the settings do has not changed. Only somebody with a slow PC reads this, and the automatic 3D resolution helps first.
- **Better repair:**

      docs/town/PLAY.txt, from "If the picture" in line 57 to line 59. New text:
      If the picture still stutters, turn off Dynamic shadows, then Window reflections and Edge smoothing, all under Settings, Picture, and then Depth of field under Look & movement.
      (break the lines at the same width as the rest). PLAY.txt lies outside the pack, so this comes with the next full download; in a small update the sentence can go into UPDATE.txt.
      game/ui/options.gd:88 (TONIGHT, the text shown in the new night, not line 61). Old:
      	"reflections":"Show the room reflected in the wet windows and floor of the station.",
      New:
      	"reflections":"Show the surroundings reflected in wet windows, floors and water. Off helps a slow computer.",
      The words "and water" are only true together with the repair of the next finding; without it leave them out. Test: tools/town/pages/words.gd (every setting has a hint, no hint without a setting), and look once whether the line still fits its box.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

- **Second reader:** It is real. game/town/school/place.gd:358-360 switches the mirror by position only. game/town/cells/mirror.gd:41 does so by height and direction of view only. game/town/cells/place.gd:404 and 408 make two lamps with shadow=true. town.gd gets only 'calm' from the settings (main.gd:367). The hint in options.gd:88 does say "of the station", so nothing false is promised, and both places are light compared with the station (school at most 96 draws, cells 326-427 by their READMEs). Only a slow PC notices it, in two of nine places. My run with the repair (hunt/speed_check/game.txt): setting off, the mirror of the school stops drawing and the water is told so; on again, both come back; the cells load without an error.
- **Better repair:**

      Only the mirror half.
      - game/town/town.gd after line 31: var mirrors := true	# Window reflections, in the settings. The water in a place is one, too.
      - game/main.gd after line 367 (town.calm = prefs.flash_reduce): 	town.mirrors = prefs.reflections
      - game/town/school/place.gd:358 new: 	var wet: bool = town.mirrors and at.x<19. and (at.z<6. or at.x<-8.2)   and below it: 	_pools.set_shader_parameter("mirrored",town.mirrors)
      - game/town/school/water.gdshader after line 12: uniform bool mirrored = true;	// Window reflections, in the settings.   and line 61: put the loop into if (mirrored) { ... }   Without this the last picture stays frozen in the water.
      - game/town/cells/mirror.gd:41 new: 	var seen: bool = eye!=null and get_parent().town.mirrors and eye.global_position.y>level+.02 and _in_sight(eye)   (river.gdshader:40 already turns black without a mirror)
      - tools/town/air/look.gd after line 35, the stand-in for the town: 	var mirrors := true
      Leave the shadow lamps alone. Without shadow the blue lamp in front of the door (range 9) would shine through the front wall into the office. That is worse than the cost.
      What could break: with the setting off the school's water turns black at a flat angle; look at one picture of it. The headless run does not compile shaders, so stage shaders is needed, then warm and travel.

### speed-6 · On the first trip to a place the screen is black without any sign for as long as the driver builds its programs, and after that the full length of the travel sounds is waited once more.

*small, sure 0.65*

- **Where:** game/town/town.gd:72-80 and 112-118; game/sound/out_there.gd:517-542 and 609-617; game/town/host.gd:1023 and 1232
- **Seen:** 1. First trip to a new place: the screen goes dark, and the sounds of the way begin (town.gd:72). They run on their own clock during the black. 2. The place is built (.5 to 1.4 s here), then warm.gd has the programs built, for as long as the driver needs. I estimate about 79 programs for the drive and 40 to 73 for most other places: about 2 s at the 29 ms measured with Mesa, 8 s for the drive at 100 ms. 3. Only then does _stay_dark (line 79) begin to count the whole length of the travel sounds, 2.8 to 3.9 s, from zero. While the programs are built the sounds have already advanced by up to .1 s per frame, up to about 1.8 to 2.8 s in all. 4. Meanwhile every key is swallowed (host.gd:1023), the goal line is hidden (host.gd:1232), and no word is on the screen.
- **What it does to the player:** With a slow driver it is black for about 8 to 12 seconds, silent towards the end, and nothing reacts. Shortly after a start that looked frozen this seems like another crash. PLAY.txt:15-16 warns of "some seconds", but the game itself says nothing. How long it takes on a real card has not been measured.
- **Proposed:** town.gd: `var _dark := 0.`; set `_dark = 0.` in line 72; in frame(dt), before the return in line 295, `if travelling: _dark += minf(dt,.1)`; line 79 becomes `_stay_dark(turn,maxf(under-_dark,UNDER))`. In host.frame, after three real seconds of black: `main.hud.caption("","The first time takes a little longer.",main.prefs.caption_size)`, cleared on arrival. The lines at a death already stand on black in this way (host.gd:657-660).

- **Second reader:** It is real. game/town/town.gd:77 waits for Warm.run, then line 79 calls _stay_dark(turn,under), which counts from 0 again (112-118). The sounds of the way have gone on during Warm.run (game/sound/out_there.gd:609-618 advances by at most .1 s per frame). My run with the repair (hunt/speed_check/game.txt), a driver that needs about .2 s per program: black for 13.6 s, only .9 s of it after the last program, and every sound of the way had begun by then. With programs ready the black lasts 3.4 s, so nothing changes on later trips. As delivered, the whole length of the way (about 2.4 to 3.9 s) comes on top. Small, because it happens once per place and driver version, nothing is lost and the sounds are heard meanwhile.
- **Better repair:**

      game/town/town.gd
      - after line 36 (var _turn := 0): var _dark := 0.		# So much of the sounds of the way has gone by already.
      - before line 72 (if sound: under = ...): 	_dark = 0.
      - line 79 old: 	if not await _stay_dark(turn,under): return   new: 	if not await _stay_dark(turn,maxf(under-_dark,UNDER)): return
      - between 294 and 295 in frame(): 	if travelling: _dark += minf(dt,.1)	# As sound/out_there.gd counts it.
      What could break: the picture coming before the last sound of the way. It does not, because both count with the same limit per frame, and UNDER stays the least black (0 sounds left at the arrival in my run). Stages: travel, warm.
      Words on the black are not needed. The proposed "after three real seconds" would appear on nearly every normal trip, because the sounds alone take up to 3.9 s. If wanted all the same: not before under+2.5 real seconds, and only when no speech and no caption is on.

### saves-5 · Once a night has ended, the save she made by hand can no longer be loaded, and the next night deletes it without asking.

*hurts, sure 0.65*

- **Where:** game/main.gd:1266-1270 (command 'night' asks only while the last night is open), 1090; game/ui/menu.gd:98-99; game/record.gd:128 (replace_shift)
- **Seen:** 1. Before the door she uses 'Save the night' or F5 to see the other endings later. 2. The night ends in the morning. 3. The title offers only 'Begin the night'; F9 does nothing there. 4. 'Begin the night' starts at once and the manual save is gone. After a lost night it is the same with 'Start over' and 'New night': no question, and both the manual save and the way behind 'Go back nine minutes' are deleted, while an open night does ask first. Measured: run1.txt parts F and E.
- **What it does to the player:** There are three endings, but whoever saved before the last decision has to play the whole night again to see another. The comment at main.gd:948 shows that Continue is meant to have no way back; nobody tells the player that her own save becomes worthless too.
- **Proposed:** main.gd:1269: 'elif _open_night() or _lost_night() or _has("manual","town"):' with the question 'Start over? The saved nights are lost.' And in menu.gd night(), when no night is open and a manual save exists, one more button 'Load the saved night' whose command in main.gd calls _load_slot("manual","town").

- **Second reader:** It is real. F5 answers 'The night is saved.' After an ending _title() and menu.night() (game/main.gd:1090, game/ui/menu.gd:90-100) offer only 'Begin the night', and F9 on the title page does nothing. main.gd:1266-1270 asks a question only for an open night; otherwise begin_night() calls record.replace_shift(), which clears auto, checkpoint and manual (game/record.gd:71-77 and 128). Measured by the finder (run1.txt parts E and F). After a lost night 'New night' does not ask either, although it throws away the way back of nine minutes. The comment at main.gd:948 shows that no way back in front of an ending is intended, but neither the game nor PLAY.txt tells the player. It only concerns people who save by hand.
- **Better repair:**

      The least is the question. game/main.gd, after line 1269 (elif _open_night(): ...):
      			elif _lost_night() or _has("manual","town"): menu.confirm("night","Start over? The saved night is lost.","Begin the night")
      The way back to her own save as well:
      game/main.gd:1090, old: 		menu.night(_open_night(),_lost_night())
      new: 		menu.night(_open_night(),_lost_night(),_has("manual","town"))
      game/ui/menu.gd:90, old: func night(open:bool,lost:bool=false) -> void:
      new: func night(open:bool,lost:bool=false,own:bool=false) -> void:
      game/ui/menu.gd, after line 99 (if lost: items = ...):
      	elif own and not open: items["yes|load"] = "Load the saved night"
      The command 'yes|load' exists already and finds the slot of the town from the title too, because _edition() (main.gd:824) says 'town' there. The other caller, tools/town/pages/pages.gd:61, keeps working because of the default value. The page then has six rows, as many as with 'Continue'; I have not seen it as a picture.
      Tried: after the morning the row is there, 'Begin the night' asks first, 'Load the saved night' leads in front of her last decision, 'New night' after a lost night asks first, and the new night begins clean.
      Test: a picture of the title with the new row (pages.gd), and these steps in the host test.

### windows-1 · When the game crashes, freezes or gets stuck on the player's PC, it leaves no usable trace, and no text says where to look or what to send.

*hurts, sure 0.93*

- **Where:** The delivered HighWaterHotline.exe; game/project.godot [application] (run/flush_stdout_on_print not set); tools/package.py (--export-release); docs/town/PLAY.txt:56-63; tools/town/qa/start_pack.sh:49
- **Seen:** 1. The picture freezes, the window vanishes, or a step of the story does not go on. 2. Somebody wants to send something. PLAY.txt, the title, the credits and the chat message name no folder. The log is in %APPDATA%\Godot\app_userdata\High Water Hotline\logs, which Explorer hides and which carries the engine's name. 3. After a hard end the log is empty. I measured this under Wine with the delivered exe file (byte for byte the engine's release template, sha256 d34d36f3...) and a tiny pack of my own: godot.log had 0 bytes. With run/flush_stdout_on_print=true in override.cfg every line was there. The words of the engine's crash handler are only in the debug template, not in this exe. 4. Faults in scripts are never written at all. Five typical ones (call on null, property of null, wrong index, missing key, freed object) gave no line in the release engine, which just goes on. The debug engine named file and line for all five. So the search for "ERROR:" in start_pack.sh:49 cannot see script faults in the finished program either.
- **What it does to the player:** Whoever gets it is the first to run the night on a real Windows with a real graphics card (docs/town/QA.md:390). Whatever goes wrong only there cannot be traced. All that can be reported is "it stopped".
- **Proposed:** 1. Next small update: give update.py --setting "[application] run/flush_stdout_on_print=true" (the setting works from override.cfg, tried), and put the same line under [application] in project.godot. 2. For test versions, ship the engine's windows_debug_x86_64.exe under the name HighWaterHotline.exe (34 MB compressed, the pack stays), or use --export-debug in package.py. I tried this only with the Linux debug engine and my tiny pack. It writes script faults with file and line, has a crash handler, and switches on the check for a missing goal in host.gd:412. 3. PLAY.txt after line 63: "If something goes wrong: before you start the game again, press the Windows key and R, type %APPDATA%\Godot\app_userdata, press Enter and open the folder High Water Hotline. Send the folder logs and the files that end in .hwh."

- **Second reader:** It is real. True for a crash, a freeze and a fault in a script. Not quite true for a night that is stuck.  Crash or freeze: the delivered HighWaterHotline.exe is byte for byte the release template (sha256 d34d36f3...), and game/project.godot:2-9 does not set run/flush_stdout_on_print. I ran a tiny project of my own with the Linux release engine of the same version and killed it after 5 seconds, as the Task Manager does: its log has 0 bytes. The line that names the graphics card is printed the same way, so it would be lost too. With the setting in override.cfg, everything printed until then is in the log.  Faults in scripts: five deliberate ones left no line in the release engine; the function simply goes on with null.  Two corrections: (1) push_error, push_warning and the engine's own errors are written at once even in the delivered program, together with everything printed before them. (2) A stuck night does leave a trace. Closing the window saves it (game/main.gd:1160 and 1167-1174, _save at 989) to town_auto.hwh, with the list, the step and the history with clock times (game/town/story.gd:865 and 926).  But nobody tells him. docs/town/PLAY.txt:61 says only "All saves stay on this computer", and no text in the game or on the page names a folder (searched for appdata, app_userdata, get_user_data_dir, shell_open).
- **Better repair:**

      1. game/project.godot, new line after line 9 (run/main_scene=...):
      run/flush_stdout_on_print=true
      and before [display]:
      [debug]
      settings/gdscript/always_track_call_stacks=true
      The second makes the release engine add script file and line to every engine error and warning (tried; no cost in a loop of 51 ms). Script faults stay silent even so.
      
      2. For the small update, the same two as arguments of tools/town/qa/update.py:
      --setting "[application] run/flush_stdout_on_print=true" --setting "[debug] settings/gdscript/always_track_call_stacks=true"
      By reading: the tool compares the settings and stops by itself if they are forgotten.
      
      3. docs/town/PLAY.txt, new paragraph after line 63:
      If something goes wrong: close the window first. That saves the night
      exactly as it stands, also when it is stuck. Then press the Windows key
      and R, type %APPDATA%\Godot\app_userdata and press Enter. Open the
      folder High Water Hotline and send the folder logs and all files that end
      in .hwh. The logs of the last five starts are kept.
      
      4. The same paragraph can go into the chat today; it needs no new version. (With the delivered program the log is only complete after a normal end; the saves are always useful.)
      
      Not needed: a print for every story step, because the save holds list and step.
      Not advisable: sending him the debug engine as the normal version. It stops a function at the first fault where the release engine goes on, and it took 63 instead of 51 ms in the same loop. tools/town/qa/whole.py --pack already plays the pack with the debug engine, so faults that do not depend on his PC are seen there.
      
      What else could break: nothing in the game reads these settings. package.py:57 looks only at run/main_scene, config/version and [hotline]; package_audit.py compares PLAY.txt with the one of the same revision. tools/town/qa/start_pack.sh GAME.zip UPDATE.zip shows that the program still starts with them and reports no error.

### sound-5 · No sound that a place in the town makes is ever written on the screen, although the options promise it.

*hurts, sure 0.9*

- **Where:** game/town/town.gd:430 (shot) and game/ui/options.gd:53 ("Sound clues still appear if you switch off speech captions.")
- **Seen:** Somebody who is hard of hearing or plays with the sound off relies on the captions. In the station and for the telephones the sounds are printed. In the town nothing that play() or loop() makes is. Motel, "Stay with him.": three knocks overhead, a chain, a door and 38 steps that come down and along the wall, about 27 seconds, and the screen shows only the goal (motel/place.gd:905-925). The bottle that is set down a second time behind her (motel/place.gd:897), the fifth stair with nobody on it (house/place.gd:762) and the hum that comes back although the switch is down (school/place.gd:267) are not printed either. In the shed the full bottle is "the one that doesn't ring": only the ear gets the answer, apart from a tiny rocking of the empty ones, and each wrong one costs a minute.
- **What it does to the player:** The night can still be finished, because goals and hints say what to do. But for such a player the creepy thing of several places does not exist, and one puzzle is a guess.
- **Proposed:** A small table in town.gd from sound name to text, and in shot(): `if PRINT.has(sound_id) and sound: sound.ear.sound_caption.emit(PRINT[sound_id])`. The signal exists, out_there.gd:487 uses it for the booth, and main.gd already keeps it quiet while somebody speaks. About ten entries are enough: bottle_ring_1 and bottle_ring_3 "[ It rings. ]", bottle_full "[ It does not ring. ]", knock_soft, chain_slide, door_above, slipper, stair, hum_back.

- **Second reader:** It is real. Place.play() (place.gd:187) goes to town.shot() (town.gd:430-433) and out_there.shot(), and none of them says anything to the screen. Only bracket lines of lines.json and the pipe are printed (main.gd:1353). ui/options.gd:53 promises "Sound clues still appear if you switch off speech captions." It costs something in two places. In the medics' shed only the sound tells the full bottle: the picture rocks .0125 rad for an empty one and .0016 for the full one, and a wrong one costs a minute, so it is a guess of one in three. At "Stay with him." about 27 s pass in which everything is only heard. The title goes a little too far, because the recorded scenes are printed, but it is true for every sound a place plays itself. Nobody gets stuck. In my run of the real game the helper below showed "[ It rings. ]", "[ A dull knock. ]", "[ It rings. ]" at the three bottles.
- **Better repair:**

      No table by name inside shot(): "slipper" is also every step of Ora on the way back (motel/place.gd:1009) and would fill the screen. Instead a helper in game/town/place.gd after play() (line 188):
      
      ## A sound in print, for somebody who cannot hear it. main.gd keeps it back while somebody speaks.
      func written(text: String) -> void:
      	if town.get("sound"): town.sound.ear.sound_caption.emit("[ %s ]" % text)
      
      Calls, in the words the game already uses:
      - yard/place.gd, _bottle(), after line 184 (indented like the play line): written("A dull knock. It doesn't ring." if which==FULL else "It rings.")
      - motel/place.gd, _coming(), after line 912: if _step in [0,3,4]: written({0:"Three knocks overhead. Not hard.",3:"A door chain slides off.",4:"A door opens overhead."}[_step])
      - after line 918: if k==0: written("Slippers on the gallery.")
      - after line 922: if k==14: written("Slippers on the iron stairs.")
      - after line 925: if k==24: written("Slippers along the wall.")
      - motel/place.gd after line 897: written("The bottle is set down again.")
      - house/place.gd after line 762: written("A stair cries under a foot.")
      - school/place.gd line 267, after the play call: written("Water. Under it a deep electric hum.");
      It is shown to everybody for 2.35 s, as the pipe's line is today. The shed and the motel are the two that matter if it has to be shorter. No place has a name "written" yet. Tests: python3 tools/town/qa/run.py, python3 tools/town/qa/whole.py open.

## The end of the night in the station (hub/ending, waiting, south, papers, threshold.gdshader) {ends}

### dread-1 · In two of the three endings flat gray boards cover the last picture: her window with somebody in her chair, and the open door.

*hurts, sure 0.9*

- **Where:** game/town/hub/ending.gd:7 (MORNING), _windows() from line 41, frame() from line 94; endings "out" and "open"
- **Seen:** Ending "out": she opens the door and walks out, there:yard starts the list "out" and sets finale "out". host.gd:398 lets hub.frame() run in the yard as well (grounds() is true there and the station stays visible). Because "out" is in MORNING, _day rises to 1 in nine seconds and every "Fog" quad appears. The one of the west window measures 3.02 x 1.52 m, stands at x = -3.764, which is outside the glass (x = -3.7), and ends at alpha .97, visible from both sides. She needs about that long to wade round the corner to the ringing booth. When she then looks at her window it is one even gray board; the lamp and the figure with the receiver up (yard/sitter.gd, mode "rings") are behind it. Meanwhile it is 03:32, dark and raining, because the clock only runs on to morning in "shut". Ending "open": she turns away, sits down or waits 40 seconds, finale becomes "open". Within nine seconds all windows turn to gray daylight although it is night and raining. The quad meant for the glass of the shut door (.78 x .78 m at 0, 1.604, 7.948) hangs in the air in the open doorway, because south.gd hides only the leaf and the quad is a child of Ending. Followed through the code and calculated, not seen running. The hub builder's own note (tools/town/hub/NEXT.md) says these two endings were never looked at with the real story.
- **What it does to the player:** "Through the rain you see your window, your lamp, and somebody in your chair" and "Rain, an empty step" are the pictures that should stay with her after she turns the game off. She gets a gray board and a floating gray square, which read as a fault.
- **Proposed:** ending.gd:7: const MORNING := ["dawn","kit"]. Nothing else reads this constant (waiting.gd has its own), and in "black" the screen is black anyway.

- **Second reader:** It is real. hub/ending.gd:7 counts "open", "out" and "black" as morning. frame() (103-106) then raises every gray quad to .97 within nine seconds, and fog.gdshader is unshaded and cull_disabled, so it covers from both sides. host.gd:398 runs hub.frame() in the yard as well, so in "out" the quad of the west window stands between her and the lit window. In "open" south.gd:162-169 hides only the leaf; the small quad of its pane (ending.gd:46, world 0, 1.604, 7.948) is a child of Ending and stays hanging in the open doorway. Clock, rain and sky stay night in both endings, and waiting.gd:29 has its own, correct list. I found no place that already deals with it. On origin/town/hub (2cd60c5) the small quad goes with the leaf, but line 7 is unchanged there, and its new fog with poles and trees would stand as a daylight picture in front of her lit window. Tried in the running game with line 7 changed, scripts changed only in memory (run1.txt, part O): in the yard at "out" no gray quad, gray 0.00. The same variable has a second effect: _day is never set back between two nights. Measured after loading a night save out of the morning: the gray boards hung there for 9.0 s (run2.txt, 89.66 to 98.62). By reading, a second night in the same session begins the same way: 2.6 s black, then windows about two thirds gray at the far end of the hall that fade back into night.
- **Better repair:**

      game/town/hub/ending.gd, two places, the same on 0593503 and on origin/town/hub.
      Line 7, old: const MORNING := ["dawn","kit","open","out","black"]
      Line 7, new: const MORNING := ["dawn","kit"]
      sync(), new line directly under `_finale = str(state.get("finale",""))`:
      	if _finale not in MORNING: _day = 0.	# Another night, or an older save, does not begin in the gray of the last one.
      Nothing else reads this constant, nothing of it is saved, "black" is black anyway, and the fade of nine seconds at "dawn" stays as it is. The first change is tried in the game, the second only read.
      Shown by: python3 tools/town/qa/run.py (night, story, look) and python3 tools/town/qa/whole.py open out shut. No test looks at the gray itself, so take two stills from the kept saves: step165 through the door and then her west window seen from the booth, and step166 with the open south door.

- **Repaired** in hub/ending.gd.

### dread-6 · The main ending breaks twice before her eyes: cord and gray wool blink out in the frame in which she pulls, and in the morning the door is shut again while he says "Morning."

*hurts, sure 0.95*

- **Where:** game/town/hub/waiting.gd:28-29, 296-323 and hub/ending.gd:87; game/town/night.gd:320-323, hub/south.gd:173, host.gd:532 and 928-932
- **Seen:** Measured in the running game. First: she stands 1.14 m before the cord and pulls (36.35 s). At 36.36 s finale is "dawn", the wool and the cord are gone and eight sleeping shapes stand in the gap. The movement of the cord that ending.gd draws (half a second) is never seen. INTERFACE.md:187 says: "shut, still, dawn: the same", wool and cord. Second: she draws the bolt (73.00 s), it is black until about 74.5 s, then the hall is there as before with the south door shut. "Morning. I see you found the chair." is spoken from 76.01 to 78.96 s in the light, in front of the closed door, and the night ends. south.gd:173 waits for state.door_open, which no script ever sets. INTERFACE.md:190 wants the door open on gray fog with nobody in it.
- **What it does to the player:** The one act that nobody told her to do is answered by things that vanish like a fault. The last picture of the ending most careful players get is a closed door and a voice from nowhere, so the question "whom did I let in?" does not arise.
- **Proposed:** Cord, smallest: in waiting.gd move "dawn" from MORNING to GAP. Wool and cord then stay while the hands run (ending.gd:87 reads the same list). For the step to "kit", change only when the host has opened the door, which it does while she looks away: in waiting.sync() var gap: bool = finale in GAP or (finale=="kit" and hub.host!=null and hub.host._lean>45.), put gap into told, morning = finale in MORNING and not gap, at the end hub.ending._cord.visible = gap (delete ending.gd:87), and in waiting.frame() call sync(hub._state) while finale is "kit". Door, smallest and tried in the running game (stays black to the end, the line is heard, ending "shut"): insert ["set","finale","black"] after night.gd:320, and in host.gd:532 use STEP if finale in ["kit","black"]. Better, as agreed: set state.door_open in the dark of the bolt's blink when finale is "kit", with a tall gray pane (.97 x 2.13 m) in the doorway while the door is open, the small pane hidden, and the leaf's collision left in place so that she cannot walk out.

- **Second reader:** It is real. Both halves hold. waiting.gd:28-29 has "dawn" in MORNING and not in GAP, so sync() drops the wool, and ending.gd:87 the cord, in the very frame in which "use:cord" moves the story on; the pull that ending.gd draws for half a second is never seen. INTERFACE.md:187 says wool and cord stay through "dawn". south.gd:173 waits for state.door_open, which no script set in 0593503. 9ee6891 sets it in _draw_the_bolt(); the rest is still to do and stands below. Tried as a whole in the running game, scripts changed only in memory (run2.txt, part M): cord pulled 42.16, wool and cord stay while the hands run, "kit" 66.12, still there at 69.16, gone right after she looks away, with eight people next door; bolt 78.72, black, at 80.86 the south door stands open without rain, "Morning. I see you found the chair." 81.76 to 84.59, ending "shut". 9ee6891 alone, without the repair below, is worse in two ways: on the delivered hub the small gray quad would hang in the open doorway (by reading; origin/town/hub has that and a morning step already), and nothing stops her there: with my barrier taken away she walked out during "Morning.", fell, and stood at the desk with her light off (81.9 to 82.9).
- **Better repair:**

      night.gd is done (9ee6891), no list is touched. The rest, line numbers of 0593503; it fits origin/town/hub 2cd60c5 as well.
      
      game/town/hub/waiting.gd
        line 28, GAP: add "dawn" at the end: [...,"shut","still","dawn"]
        below `var _lean := 0.` (53):
      var gap := false	# The door is open a hand's width, wool in the gap, and the cord hangs out of it.
        sync(), line 296, old: var told := var_to_str([guests,finale,lost])
        new:
      	gap = _narrow(finale)
      	var told := var_to_str([guests,finale,lost,gap])
        lines 300-301, old: var gap := finale in GAP / var morning := finale in MORNING
        new:
      	var morning := finale in MORNING and not gap
        before func frame():
      ## In the morning it stays like that until she looks away. Then the host has the door wide open.
      func _narrow(finale: String) -> bool:
      	return finale in GAP or finale=="kit" and hub.host!=null and "_lean" in hub.host and hub.host._lean>45.
        in frame(), below `_time += dt`:
      	if gap and str(hub._state.get("finale",""))=="kit" and not _narrow("kit"): sync(hub._state)
      
      game/town/hub/ending.gd
        delete line 87: _cord.visible = _finale in hub.Waiting.GAP
        in frame(), below `_day = move_toward(...)`:
      	_cord.visible = hub.waiting.gap
      
      game/town/hub/south.gd
        below `var _outside: Array[ShaderMaterial] = []` (26):
      var _sill: StaticBody3D
        in build(), below `hub.offer("door",false)` (58):
      	# There is no ground behind it. Only from "opened" the host takes her out into the yard.
      	_sill = hub._hit(_frame,Vector3(0,1.1,-.10),Vector3(1.1,2.2,.10))
      	_sill.collision_layer = 0
        at the end of sync():
      	_sill.collision_layer = 1 if open and str(state.get("finale",""))!="opened" else 0
        in frame(), below the line with "mains" (186):
      		made.set_shader_parameter("wet",1.-hub.ending._day)
      
      Only where origin/town/hub is not merged (its step.gdshader draws the morning itself), ending.gd needs a gray doorway too. In _windows() below the last _pane():
      	_pane(hub.station.threshold.front,Vector2(1.3,2.4),Vector3(0,1.2,-.028),HALL_LAYER)
        and in frame() instead of `_fog[i].visible = _day>.002`:
      		_fog[i].visible = _day>.002 and (i<_fog.size()-2 or hub.south.open==(i==_fog.size()-1))
      
      Nothing of it is saved, and Waiting.GAP is read nowhere else. Only `and not gap` was added after the run and is read, not tried; the helper's sleepers on the cots need it, or they lie there behind the wool. The barrier is off at "opened": in run2.txt, part B, she turns the bolt at night and walks out into the yard as before.
      Shown by run.py (night, story, look) and whole.py shut open out. No test looks at wool, cord or the doorway today. Worth adding to tools/town/host/loads.gd: load step166, hold W in front of the open door for 2.6 s, fail if position.z>8. or position.y<-.1.

- **Repaired** in night.gd, hub/waiting.gd, hub/ending.gd and hub/south.gd.

### dread-7 · The papers on the corkboard are not the papers she has seen out there.

*hurts, sure 0.9*

- **Where:** game/town/hub/papers.png, painted by tools/town/hub/papers.py (drawing(), chart(), pad(), order()); hub.gd:12 and 306; against INTERFACE.md:188 "The hub hangs these very files on the corkboard"
- **Seen:** Compared side by side. Owen's drawing at school: fish on threads, a sun with glasses, a huge hooded yellow man, three doors. On the corkboard with the gold star: fish in waves, a sun without glasses, a small yellow man with black legs. Alice's chart at her house: "MORNING yellow, 10 PM HALF of the white one". At home a form "MY TABLETS" with half in the morning and yellow at night, the wrong way round. Lyle's slip at the mailbox: "10:52 Stand by the mailbox. One good headlight." At home a different order from 1965 ("CUT THE CORD. PAINT OVER THE END." ... "10:52. It rang after. Told me to wait here."). Only Ora's pad says the same in both places. The prompt "E  Corkboard" does nothing when she presses it (measured).
- **What it does to the player:** The board is the one place where a player can put the three calls of 10:52 side by side by herself. Whoever compares finds a mistake of the makers instead, and the star is on a picture that the boy never drew.
- **Proposed:** tools/town/hub/papers.py: let the four functions load the finished sheets game/town/papers/drawing.png, chart.png, pad.png and order.png (the same painters make the ones in the places), scale them into their CELLS (order: fit by height and fill the sides with its own paper), keep only crease() and damp() on top, and keep the gold star on the corner of the drawing. Run it once. One file of the game changes: game/town/hub/papers.png.

- **Second reader:** It is real. INTERFACE.md:188 says that the hub hangs the very files of the places. tools/town/hub/papers.py:173-287 paints four sheets of its own into game/town/hub/papers.png. Compared side by side with game/town/papers: the drawing is another picture; the chart says half a tablet in the morning and yellow at night, while the one in Alice's house, the answer to her puzzle, says yellow in the morning and HALF of the white one at 10 PM; the order is a work order of 1965 and not "10:52 Stand by the mailbox. One good headlight."; only Ora's pad agrees. The word "Corkboard" is offered by hub.gd:285 and 307, and no script answers it. No branch has changed any of this yet. Tried outside the tree: papers.py with the functions below, written into my own folder. Not one pixel outside the four cells differs from the delivered papers.png, and all four sheets can be read at the size of their cells. With line 285 gone the corkboard offers nothing and nothing complains (run1.txt, part C).
- **Better repair:**

      tools/town/hub/papers.py. New, before drawing():
      def hung(key, box=None):
          """The very sheet that she has seen out there, as its place has drawn it."""
          art = Image.open(ROOT/f"game/town/papers/{key}.png").convert("RGB")
          return np.asarray(art.resize(CELLS[key][2:], Image.LANCZOS, box), float)/255
      
      drawing(): everything between its docstring and the comment "# The star: gummed foil ..." (line 215) becomes
          w, h = CELLS["drawing"][2:]
          page = damp(crease(hung("drawing"), (.5,), (.5,)), 4, .30)
      The gold star below it stays, and it lies on free paper. The other three become one line each:
      def chart(): return crease(damp(hung("chart"), 9, .25), (.5,), ()), .84
      def pad(): return damp(hung("pad"), 12, .25), .85
      def order(): return crease(damp(hung("order", (0, 90, 720, 1047)), 17, .2), (), (.34, .67)), .85
      The box cuts the order to the shape of its cell; all its words are inside. crayon(), scribble(), ring() and written() are not used any more after that.
      Then run python3 tools/town/hub/papers.py once and let Godot import game/town/hub/papers.png again. One picture of the game changes, no model: things.py keeps its CELLS.
      game/town/hub/hub.gd: delete line 285, touch(board,"cork",Vector3(0,-.05,.02),Vector3(1.05,.66,.05)). Line 307 may stay, offer() copes with a body that is not there (tried).
      Shown by run.py (look, shaders, notes) and one still of the corkboard with all four sheets up.

- **Repaired** in tools/town/hub/papers.py: the board shows the very sheets of the places.

### dread-5 · The only answer she can give is "A yellow coat.", but the shape behind the glass is black and bareheaded, and the knocks fall in the same frame as "Mine's hanging in your hall."

*hurts, sure 0.9*

- **Where:** game/town/night.gd:297-301; game/world/threshold.gdshader:239, 260 and light()
- **Seen:** Kit asks "What have they got on?", the goal says "Look at the door.". She sees a black outline with a bare head and ears against cold gray (picture palm/door/n0_palm.png: the coat averages 23, 28, 35 of 255). Her flashlight does not find it either; the shader says so on purpose ("a black coat against the sky stays black behind a lit pane"). The one answer offered is "A yellow coat.". Then "Mine's hanging in your hall." ends at 65.04 s and the three knocks start at 65.04 s (measured), so there is no moment to turn round to the hook.
- **What it does to the player:** The payoff of the coat on the hook, of Owen's yellow man and of the dripping coat in the exchange rests on something she cannot see. She answers what the game tells her, not what frightens her, and the best sentence of the scene has no silence after it.
- **Proposed:** night.gd: insert ["wait",4] before ["call","_knock"] at line 301 (test_story: pass_by(4)). threshold.gdshader: uniform float oilskin = 0.; and after line 260: float cloth = oilskin*there*(1.-past)*block*smoothstep(-.06,.06,p.y); if (FRONT_FACING) colour += vec3(1.,.60,.08)*cloth*(.25+3.*shape.a)*overhead; (y grows downward, so the head stays black). hub/south.gd sync(): hub.station.threshold.pane.set_shader_parameter("oilskin",1. if str(state.get("finale","")) in ["knock","shut"] else 0.). With 0 the title and the old nights stay as they are. I tried these factors on the picture named above: the coat becomes 74, 61, 41 and reads as wet yellow behind rain, while .10+1.35*shape.a stays brown. This touches a picture that is approved already, so show a still first. If it must stay black: the answer is only printed, never spoken, and "A coat." would be true of what she sees.

- **Second reader:** It is real. Timing: in 0593503 "_knock" stood right behind the drop (night.gd:299-301) and knocked in the same frame (finder: 65.04 and 65.04). Repaired in 9ee6891 and tried in the running game: Kit's last word 9.92, three knocks 13.96, and sitting down before them no longer decides the ending (run2.txt, parts K and S). Colour: true as well, a smaller matter. The shader says of the visitor that he is "only ever the absence of light", and light() leaves "a black coat against the sky" black behind a lit pane, so nothing she can do shows her a yellow coat, and the only answer claims one. But that picture is approved already, and the proposed tint colours only (1.-past)*block: the raised sleeve and the hand stay black and the yellow ends in a straight edge along the arm (the finder's own test picture), which looks pasted on. The cheaper and better cure is the sentence.
- **Better repair:**

      Timing: done in 9ee6891 (night.gd _knock() and _at_the_door() with the flag "knocked").
      Words, game/town/night.gd:298, changed in place, no step added:
      old: ["offer",{"coat":"A yellow coat."},{"coat":"kit_last_a"}],
      new: ["offer",{"coat":"A coat like yours."},{"coat":"kit_last_a"}],
      It is true of a black shape, it still says yellow to everybody who remembers the hook by the south door, and "Mine's hanging in your hall." answers it better than before. The sentence is only printed: there is no recording and no test of it, and a save keeps the key "coat", not the words. For the record also docs/town/DESIGN.md:168 and tools/town/hub/NEXT.md:21.
      If it is to be yellow all the same: behind a uniform oilskin that is 0 by default (the title and the two old nights use the same shader), set by hub/south.gd as the finder says, and with the sleeve in it. In game/world/threshold.gdshader, below `vec3 colour = COLD*light+...`:
      	float cloth = oilskin*there*max((1.-past)*block*smoothstep(-.06,.06,p.y),(1.-block)*sunk);
      	if (FRONT_FACING) colour += vec3(1.,.60,.08)*cloth*(.25+3.*shape.a)*overhead;
      Nobody has seen that yet; show a still before it goes in.
      Shown by run.py (notes, lines, story, shaders) and whole.py shut.

- **Repaired** the four silent seconds are in the night, her answer is "A raincoat. Yellow, I think.", and her light finds the yellow (hub/south.gd COAT, world/threshold.gdshader).

## The night itself (night, host, poles) {story}

### saves-1 · A night begun in the first part goes on in the whole game, but the truck stays locked for good.

*stops_the_game, sure 0.98*

- **Where:** game/town/night.gd:469-470 (_whole_game), 90-102 (_without_yard leaves out line 177, the step that sets truck_key), 834 (refuses); game/town/yard/place.gd:138-143, 168, 224
- **Seen:** 1. She played the first part (26560bd) and starts the whole game; both use the same user folder. 2. The title shows 'Continue' first and lit. She presses it and stands before the south door, 00:18, goal 'Go out to the truck.' 3. She goes out and uses the truck: only the locked sound, not a word, the goal stays. 4. The coin return is empty (the key only shows while box is 'lifted', and here box is ''), the booth has only a tone, and T always answers 'Out in the lot. Past the phone booth, and on around the building.' 5. 'Back to the last call' leads to the same state. Measured with a real save of the first part: run1.txt, part A. A save from the middle of the first part plays through the whole introduction and then stands at the same locked truck: run2.txt in the same folder, part J. tools/town/test_story.gd:1386-1399 misses it because its stand-in sends there:ride without asking the lock.
- **What it does to the player:** Whoever played the first part and presses Continue in the whole game never gets past the yard, and nothing says that only 'Start over' helps.
- **Proposed:** night.gd:470: put both statements into the if: 'first_part = false' and 'state.truck_key = true'. Both callers (_wake and start) run only once the introduction is over, when the key is hers anyway, so this also heals saves that were already continued once. With the key set by hand the truck opened and the drive began (run1.txt, end of part A).

- **Second reader:** It is real. game/town/night.gd:97 leaves every step about box, way and truck_key out of the first part, so its automatic save stands at list "" with truck_key false. _whole_game() (night.gd:469-470) only sets first_part = false. After that night.gd:834 refuses yard>ride, yard/place.gd:139 plays the locked door, and the key can never appear (yard/place.gd:168 and 224 need the receiver lifted, which only the introduction asks for). Both downloads use the same user folder, so the title of the whole game lights 'Continue' first. Runs: the finder's run1.txt part A and run2.txt part J; the reader of dead ends with saves of the real 26560bd (parts old and mid); mine: the delivered night.gd fails for three different saves of the first part (truck_key false, refuses('yard>ride') true). I found nothing in the code that deals with it. Until the update is out the way round it is 'Start over' on the title instead of 'Continue'; the player has both downloads and can meet this tonight.
- **Better repair:**

      game/town/night.gd, _whole_game(), line 470.
      Old:
      	if host!=null and "first_part" in host and not host.first_part: first_part = false
      New:
      	if host!=null and "first_part" in host and not host.first_part:
      		first_part = false
      		state.truck_key = true	# The first part has no yard and never gave her the key.
      _wake() (472) and start() (476) call it for every list except 'handover', so it also heals nights that were already continued in 0593503. A new night of the whole game is in 'handover' until she has taken the key herself, so nobody gets it early (checked: a new night starts with truck_key false).
      Tried: with the repair the loaded night has the key, the door of the truck opens and she drives (run2.txt part _first).
      Test: _from_the_first_part() for tools/town/test_story.gd. It plays a first part, sets desk.first_part = false before the load and wants truck_key true and refuses('yard>ride') false. The present _first_part() never sets that, so it cannot see the fault.
      
      How all nine repairs were tried: together, in the delivered game, one headless run with the scripts patched in memory. 30 checks in the running game, 0 wrong. All of test_story.gd with the repaired night: 12078 checks, 86 nights, 1481 loads, 0 failures. Clumsy players: 64 nights, 0 stuck. Not tried in the Windows program and not looked at as a picture. Log: run2.txt. All repairs as one diff that applies to 1082395: repairs.diff in the same folder. The new tests are the five functions under 'What the hunt has found' in more/10_new_checks_repaired.gd there; they use only helpers that test_story.gd already has.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### saves-3 · 'Back to the last call' at home leads not to the call but back into the truck before the rescue she has just finished.

*hurts, sure 0.8*

- **Where:** game/town/night.gd:411-456 (_home: its only mark is at line 454, the very end) and 281-302 ('door': its mark is at line 300); pause menu command 'retry', game/main.gd:1290-1292
- **Seen:** 1. She brings Owen home and writes his name on the sheet; Cal rings (00:44). 2. She opens the pause menu and picks 'Back to the last call', for instance to hear Cal again. The question only says 'What you did since then is lost.' 3. She sits in the truck at 00:18: Owen is back in the school and the sheet is empty. 4. The automatic save is overwritten at once, so Continue leads there too. The same happens after the exchange: on the poles, in the yard and at the desk (03:02-03:05) it goes back to 02:17, before the whole exchange. Measured: run1.txt part D (saved steps 64, 65, 162); the list for all 170 steps comes from retry.py in the same folder.
- **What it does to the player:** A finished rescue, or the whole old exchange with the walk home, has to be played again, about ten to fifteen minutes. There is no way to undo it unless she saved by hand.
- **Proposed:** Do not add a step to the lists, that would shift saves (see the next finding). night.gd _write() (1040-1047): replace the last '_next()' with 'state.step += 1', 'checkpoint.emit()', '_begin()'. night.gd:866: after 'start("door")' also 'checkpoint.emit()'. Both run while an event is being handled, so the save is marked midway and the step begins again after a load. Not tried in the game.

- **Second reader:** It is real. The last retry point is written on entering the truck (game/town/night.gd:854). The list 'home' writes its first one only at its very end (454), the list 'door' only at line 300. Measured in the delivered night: after bringing Owen home the menu item leads to place 'ride', nobody brought home, school_done false; on the way home along the poles it leads back in front of the whole exchange. The finder saw the same (run1.txt part D). 10 to 15 minutes are gone, and the automatic save is overwritten with them. The question 'What you did since then is lost' does not say that the rescue goes too.
- **Better repair:**

      game/town/night.gd, start(), between 'state.step = 0' (489) and '_begin()' (490):
      	# 'Back to the last call' leads here, and not behind a rescue that is already done.
      	if list=="door" or list=="home" and not state.come.any(lost): checkpoint.emit()
      No step is added to a list, so old saves stay valid.
      Tried without the condition on the lost ones: after Owen, 'Back to the last call' stands at home:0 with come [owen], his name is written, the list ends and the house is next; on the poles it stands at door:0 with the exchange done, and the way home goes on.
      The condition only leaves the mark out and was not in my run. I advise it because after a loss the way back in front of it should stay open as long as it does today; otherwise coming home would already seal it.
      The lead's working copy marks only in _write(). My check fails there: between coming home and writing the name the item still leads into the truck, and the four silent seconds that are new there make this gap longer. Both marks can stand together: with the line above a rescue is safe from the door on, and a loss is final once she has written it down.
      Test: _keeps_the_rescue(), and the existing 'a load at every retry point', which then passes through the new points by itself.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### saves-4 · A save keeps only the number of the story step, so the first update that adds or removes a step can leave saved nights standing still for good.

*hurts, sure 0.82*

- **Where:** game/town/night.gd:493-495 (_step), 631-717 (on), 597-615 (_lost, line 613); promise 'Your saved nights stay.' in tools/town/qa/update.py:60
- **Seen:** 1. She saves in 0593503 in the middle of a list, for example at home during 'desk_sit' (list 'home', step 7). 2. An update puts one more step in front of it, for example another ['mark']. 3. After Continue number 7 is now ['drop']. A load does not call _begin() (only a save made midway does), on() has no branch for set, flag, note, cross, pad, drop, queue, mark, skip or go, and _lost() returns false for them after five seconds. 4. Nobody speaks, nothing rings, goal() is empty, hints() is empty. Read through to the end, not measured. The delivered version alone does not show it: its lists and those of the first part still fit each other.
- **What it does to the player:** After a small update a saved night can be dead at a silent desk; only 'Back to the last call' gets it moving. The repairs that come out of this hunt are the likely cause.
- **Proposed:** night.gd:613: '_: return false' becomes '"wait": return false'. The other kinds then fall through to _begin(), and a shifted save goes on by itself after five silent seconds. In the normal run such steps never stay current, so nothing else changes. Also put repairs into existing steps instead of inserting new ones.

- **Second reader:** It is real. game/town/night.gd:492-495: a night knows its place only as state.list plus state.step. After a load _lost() (597-615) is the only net, and it gives up at set, flag, drop, mark, skip and most calls ('_: return false', 613), at ring, ask and offer with an unfitting 'spoken' (607-610), and behind the end of a list (600). Measured: of 113 saves of one night whose step number I moved by one, 61 never come to the end of their list in the delivered night. In the delivered game alone nobody meets this. It is a trap for the update that is being prepared, and it is avoided as long as no list gets longer or shorter. The lead's working copy keeps to that so far: its list lines are changed in place.
- **Better repair:**

      First, the rule for every update: add or remove no step. As a gate load the 170 step saves with the new version and compare night._step() with the field 'step' in steps.json.
      Second, the net. game/town/night.gd, _lost():
      line 600, old: 	if step.is_empty(): return false
      new:
      	if step.is_empty():
      		if state.list=="": return false
      		_begin()	# Behind the end of a list that has become shorter since.
      		return true
      lines 607-613, old: the branches "ring","ask" / "offer" / "call" / _
      new:
      		"ring":
      			if not state.spoken and not _bell(step[1]).is_empty(): return false
      		"ask":
      			if not _is_done(step[2]) and state.spoken and (step.size()<7 or not works.offer.is_empty()): return false
      		"offer":
      			if state.answer=="" and not works.offer.is_empty(): return false
      		"call":
      			if step[1] in ["_rattle","_happens","_dies","_knock","_opened","_run_clock","_comes_up","_in_the_wall"]: return false
      		"wait": return false
      _is_done() is the small function given under 'missed'.
      Tried: 1 of 113 instead of 61. The one left is a fault of the stand-in player, who lifts the booth receiver while standing in the station. The lead's version, which only turns '_: return false' into '"wait": return false', still left 14 of 113, for example the red phone of the school and both calls of Kit.
      What could break: a sentence said twice in a normal night. test_story.gd with the new night (12078 checks, 0 failures) and 64 nights by clumsy players show that it does not. Test: _shifted().

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### saves-6 · A save during the fall of the bridge or during the six sirens skips that moment after Continue.

*small, sure 0.93*

- **Where:** game/town/night.gd:139-140 and 1036-1038 (the effect is given once, the save stands on the wait after it); game/town/exchange/place.gd:390 and 405-407
- **Seen:** Bridge: 1. The nine seconds in which it goes have begun and she saves or leaves. 2. After Continue the lamps over there burn on without a sound until the twelve seconds of waiting are over, then all eight are dark at once and the driver says 'Just saw the bridge go out in my mirror.' Sirens: 1. She turns the brass key and saves or leaves within the next 38 seconds. 2. After Continue all six lights in the window are on, no siren is heard, and the goal is already 'Go home along the poles.' Measured: run2.txt part I and run1.txt part X.
- **What it does to the player:** She misses the event the introduction builds up to, or the climax of the exchange. It only happens if she saves or leaves inside those seconds.
- **Proposed:** exchange/place.gd:390: '"turned":turned' becomes '"turned":turned and sung'; she turns the key once more and hears all six. Bridge: give night.gd a restore(data) that calls super(data) and then, if state.list is 'handover', state.step is above 0 and the step before is ['call','_bridge_goes'], does 'state.step -= 1' and 'works.due.push_front("begin")'. Neither was tried in the game.

- **Second reader:** It is real. Bridge: _bridge_goes() (game/town/night.gd:1036-1038) gives the effect once and goes on to the step ['wait',12], where the save stands. After a load nothing starts the bridge again (finder's run2.txt part I). Sirens: game/town/exchange/place.gd:405-407 calls valley.wake(true) and awake(), so all six lights are on at once without a sound and the goal is already 'Go home along the poles.' (finder's run1.txt part X). In both places she has to save or leave within 12 or 38 seconds, so it is rare, but what is lost is the event the introduction builds up to, or the climax of the exchange.
- **Better repair:**

      Bridge, game/town/night.gd, new function before 'func on(event' (631):
      func restore(data: Dictionary) -> void:
      	super(data)
      	if state.list!="handover" or has("bus_saved") or state.step<1: return
      	if _steps(state.list).slice(state.step-1,state.step)!=[["call","_bridge_goes"]]: return
      	state.step -= 1
      	works.still = 0.	# Or the twelve seconds would go on from where they were.
      	if "begin" not in works.due: works.due.push_front("begin")
      The line with works.still is needed and is missing in the lead's working copy. Without it the driver said 'Just saw the bridge go out in my mirror' 8.1, 4.1 and 1.1 seconds after the load when saved 4, 8 and 11 seconds into it, so into the bell and the crash. With it he always waits the full twelve.
      Sirens, game/town/exchange/place.gd, restore(), old lines 405-407:
      	if turned:
      		valley.wake(true)
      		if not sung: awake()
      new:
      	if turned: valley.wake(sung)	# Saved while they sound: all six once more.
      This is simpler than the finder's proposal, because the key need not be turned a second time, and dump() stays as it is.
      Tried: saved 2.5 s into the bridge it goes once more and he speaks after 12 s; saved 4.3 s into the sirens they begin at the first one, are heard to the end, and the night goes on. The helper's commit 5d7033f does the same for the sirens.
      Test: _the_bridge_again() in test_story.gd (loads at .5, 4, 8 and 11 s) and tools/town/exchange/real.gd.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### saves-8 · On the way home along the poles, the name that was being called during a save is called twice after Continue.

*small, sure 0.95*

- **Where:** game/town/poles/place.gd:155-163 (dump and restore forget _said), 141-142 (heard)
- **Seen:** 1. She walks along the poles; 'Owen Marr.' 'Here.' is being spoken and she saves. 2. After Continue the story finishes the line: 'Here.' 3. The place has set _said back to _over, so heard() ignores it and the lamp does not go out. 4. frame() calls the same name again: 'Owen Marr.' 'Here.' Measured: run1.txt part P.
- **What it does to the player:** The roll call, one of the strongest moments of the end, stumbles once: a name answers twice. Nothing is lost.
- **Proposed:** poles/place.gd:159: '_said = _over', and after it: if _over<names().size() and night.works.saying holds an entry whose scene is names()[_over], then '_said = _over+1'. The line that is finished then counts as the name. Not tried in the game.

- **Second reader:** It is real. game/town/poles/place.gd:159 sets _said = _over in restore(). The sentence that was cut off is given back by the story, and frame() (112-117) sees _said==_over and calls the same name again. Measured by the finder (run1.txt part P). It happens only when she saves within the seconds of a name. It is heard once more, nothing else follows.
- **Better repair:**

      game/town/poles/place.gd, restore(), after line 159 (_said = _over):
      	# The name that was being called is called anew by frame(), and only there.
      	if _over<names().size() and night.has_method("_cut"): night._cut(func(each: Dictionary) -> bool: return each.scene==names()[_over])
      The lead's variant, _said = _over+1 when works.saying holds the name, is right as well by reading; take one of the two and not both.
      Tried: saved while 'Owen Marr.' was being said; after Continue it is said once, then 'Here.', and the counter stands at 1.
      Test: the load case of the poles, and test_story.gd with a load at every event.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-1 · Kit's only direction to the truck is wrong: he sends her past the phone booth and round the building, but the truck stands on this side of the booth.

*hurts, sure 0.9*

- **Where:** game/town/night.gd:1011 and 1016 (desk_truck_1); text docs/town/night.txt:396 and game/town/lines.json:369; truck game/town/yard/ground.gd:15
- **Seen:** At about 8:59 the goal becomes "Go out to the truck." She presses T in the station, or waits 30 s there, or waits 30 s in the yard. Each time she hears "Out in the lot. Past the phone booth, and on around the building." (b.log 538.86, 573.16, 585.36). All three hint steps are this same line until she has driven once. It was true for the old parking place north-east behind the house (7.8, -5.9). The line was written on 23 Dec at 18:51; commit 9cb68ce moved the truck at 21:54 to the west lot (-10.6, 6.6). The booth is at (-8.2, 1.2), so coming from the steps she reaches the truck about 5 m before the booth. Whoever follows the words walks past the booth, north and round to the east side, where only dark water is. From the door she sees neither: truck door 10.2 m away and 108 degrees to the right, booth 11.3 m and 134 degrees. "Under the light", which he says just before, also fits the lamp at the locked gate straight ahead (7.4 m). In fairness: some minutes earlier she passed the truck at 4 to 5 m on her way to the booth, and whoever remembers that needs no hint.
- **What it does to the player:** The first time she has to find something outside on her own, the only help leads away from it. It costs time and her trust in T.
- **Proposed:** New sentence for desk_truck_1, for example "Down the steps and to your right. She's in the lot, under the lamp.", recorded anew as t_desk_truck_1_0. Without a new recording: let desk_truck_1 in docs/town/night.txt:396 and game/town/lines.json:369 reuse owen_drive_0 ("The truck's out there, under the light."), which is at least not wrong, and let the goal in night.gd:901 and 956 read "Go out to the truck, to the right of the steps." while _knows_the_way() is false (tools/town/test_story.gd:1370 checks the goal there).

- **Second reader:** It is real. Read and run. The truck stands at (-10.6, 6.6) (game/town/yard/ground.gd:15). She comes out at (0, 9.1) facing south and the booth is at (-8.15, 1.22), so the truck is about 10 m away on her right and comes before the booth. 'Past the phone booth, and on around the building' leads to the empty east side. The sentence (docs/town/night.txt:396, game/town/lines.json:369) is older than commit 9cb68ce, which moved the truck. night.gd:1011 and :1016 return it for all three hints, and it is also said unasked after 30 and 75 s. My run of the delivered night.gd (run1.log, 'old'): before she has driven the hints are desk_truck_1 x3 at the desk and desk_truck_1 x3 in the yard. What speaks against it only softens it: he has just said 'under the light' (which also fits the lamp at the locked gate straight ahead), and she passed the truck with its parking lights at about 5 m on the way to the booth. Found beside it: once she knows the way, T in the yard answers 'Down the hall. She's right outside.' although she is already standing outside.
- **Better repair:**

      (1) game/town/night.gd:1011, only the condition changes:
      old: `... return ["desk_truck_2","desk_truck_2","desk_truck_2"] if _knows_the_way() else ["desk_truck_1","desk_truck_1","desk_truck_1"]`
      new: `... return ["desk_truck_2","desk_truck_2","desk_truck_2"] if state.place=="" else ["desk_truck_1","desk_truck_1","desk_truck_1"]`
      At the desk he then always says 'Down the hall. She's right outside.' (recorded and true), in the yard always desk_truck_1. Line 1016 stays.
      (2) New words for desk_truck_1. Best: docs/town/night.txt:396 `Voice: Down the steps and to your right. She's in the lot, under the lamp.`, then `python3 tools/town/lines.py`, and record it again under the same name t_desk_truck_1_0.
      Without a new recording: replace line 396 by `= owen_drive_0` ('The truck's out there, under the light.') and run lines.py. Tried on a copy: only lines.json:369 changes, 0 faults. Then delete game/sound/town/vo/t_desk_truck_1_0.ogg, its .import and its row in game/sound/town/vo/takes.json, or tools/town/qa/story.py --release counts a recording that belongs to no line.
      Leave the goal 'Go out to the truck.' as it is, tools/town/test_story.gd:1370 compares it.
      Ready as patches in : repairs_code.patch (code of findings 1-5, 7 and 8 together) and repairs_truck_words.patch (the version without a recording). git apply --check is clean on 1082395, and the files are the same in 0593503.
      What could break: only the hints. With all night.gd repairs in place test_story.gd passes whole (12,033 checks, 86 nights, 1,469 loads, 0 failures) and moments.gd direction is ok (154 moments, 0 wrong).

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-2 · If her eyes already rest on the wall map (or on the window) when he asks her to look there, the game does not notice and seems to hang.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:569-573 and 586-596 (_watch); the steps in game/town/night.gd:126 and 134
- **Seen:** During the bus call and his words after it (55 s) she looks round, and her eyes rest on the big wall map. Then he asks "Now. What's on the wall to your right?" and the goal says "Look at the map on the wall to your right." She is doing just that, and nothing happens. A look is reported only in the tick in which _eye_for passes .6 s. A new step clears _told but not _eye_for, so a look older than .6 s never counts. Run 1 (a.log 39 to 89): 47 s with the eyes on the map, a little sway of the hand included; after 30 s and on T he only repeats the question; from the chair no E is offered (3.57 m, REMOTE map 3.2). Looking away for a second and back goes on at once. The same holds at 4:11 for "Now look out of the window": the window is straight ahead of the chair, and whoever has been looking out since before "There. That's the job." waits 20 s after his last word until still:20 helps, or has to press E there.
- **What it does to the player:** The goal asks for what she is doing, Kit repeats it, and the game does not move. A newcomer takes that for a hang, two and four minutes into the night.
- **Proposed:** host.gd, in the block `if step!=_step:` (lines 569-573): add one line `_eye_for = 0.`. A look that goes on then counts .6 s after he has begun to ask; state.early already lets him finish his sentence first.

- **Second reader:** It is real. host.gd:586-596 reports a look only in the one tick in which _eye_for passes .6 s. A new step (host.gd:569-573) clears _told but not _eye_for, so a look that is older than .6 s when he begins to ask never counts. The map step (night.gd:126) has no still:N as a way out, T and the hints only repeat the question, and from the chair the map is out of reach for E. The finder's a.log shows 47 s with the eyes on the map and nothing happening. At the window (night.gd:134) still:20 ends it at the latest 20 s after his last word, but the window is straight ahead of the chair, so it is the more likely case. Real game with the one-line repair (run2.log, 118.4 to 121.9): same case, her eyes never leave the map, and it goes on 3.5 s after he has begun to ask, that is at the end of his sentence. The window case with the repair I have only read; it is the same code. Related and milder (read only): with a map open on the screen _watch returns at :574, so nothing happens until she closes it. After that it goes on by itself.
- **Better repair:**

      game/town/host.gd, _watch(), block `if step!=_step:`. After line 571 `\t\t_told.clear()` add one line: `\t\t_eye_for = 0.`
      A look then counts .6 s after the new step. While he is still asking, night.gd:695 keeps it in state.early and lets him finish.
      Put it in together with finding 5: with this line alone, whoever already looks out of the window never sees 'Look out of the window.' at all.
      What else could change (read): town.looked() is sent once more for a thing she keeps looking at, and its two receivers are guarded (exchange/place.gd:200, cells/place.gd:614). The coat is guarded by state.seen.coat. 'Look at the door.' (night.gd:297) and the sheet (:329) go on after .6 s instead of 20 or 40 s when she is already looking there.
      Test: I ran tools/town/host/loads.gd in the real game with this line and the ones of finding 3. All its checks on goals, coat, flashlight prompt, dark hall, saves and loads pass. Three checks fail, see the note on the baseline in finding 3.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-3 · The flashlight, the radio and the yellow coat offer E from the first second, and for five minutes pressing it does nothing at all.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:893 (flashlight, handset), 31 (coat in WORDS), 762 and 884 (_learn, fresh)
- **Seen:** The night begins at the south door. On the way to the ringing phone she passes the yellow coat and the hooks with the flashlight and the radio. The screen says "E Yellow coat" and "E Flashlight and radio". She presses E: no sound, no word, nothing is taken (a.log 5.69 to 13.02). She presses again at the flashlight, and now the key is gone from the prompt and only "Flashlight and radio" is left, because vain presses use up the two times that the key is shown. At 5:00 he says "There's a flashlight and a radio on the wall by the hall", and at that hook the prompt no longer has a key. Other things without a use yet get no word at all by the game's own rule (STILL, and the tape deck with "Nothing on it yet" in word()).
- **What it does to the player:** The first things a horror player reaches for are dead. In the first ten seconds the game teaches her that E does nothing, and later the key is missing where it is needed.
- **Proposed:** host.gd:893: `if id in ["flashlight","handset"]: return WORDS[id] if "use:flashlight" in main.shift.waits_for() else ""`. Next to it: `if id=="coat" and not _replies("use:coat"): return ""`. host.gd:762: `if word(id)!="": _learn(id)`.

- **Second reader:** It is real. host.gd:893 names flashlight and radio at any time and :31 the coat. _learn (:762) counts every press, so two vain presses use up the key in the prompt (fresh, :884). The story answers use:flashlight only at night.gd:148 (and in the three seconds before it) and use:coat only at :164. The finder's a.log: E at coat, flashlight, radio and bolt does nothing, and after the second press the key is gone from the flashlight. Correction: the hook board faces the room, so on the way in from the door only the coat meets her. The flashlight comes when she turns round. Real game with my repair (run2.log, 102.7 to 185.0): at the coat stands 'Yellow coat' without a key, at flashlight and radio nothing, and no press is counted. When he has asked, 'E Flashlight and radio' stands at both. In the dark hall 'E Yellow coat' stands there and E brings t_intro_coat_0.
- **Better repair:**

      Three lines in game/town/host.gd:
      :893 old `\tif id in ["flashlight","handset"]: return WORDS[id]\t# One hand takes both.`
           new `\tif id in ["flashlight","handset"]: return WORDS[id] if "use:flashlight" in main.shift.waits_for() else ""\t# One hand takes both.`
      :884 old `func fresh(id: String) -> bool: return int(main.items.get("known",{}).get(_kind(id),0))<2`
           new `func fresh(id: String) -> bool: return int(main.items.get("known",{}).get(_kind(id),0))<2 and (id!="coat" or _replies("use:coat"))`
      :762 old `\t_learn(id)`
           new `\tif word(id)!="" and (id!="coat" or _replies("use:coat")): _learn(id)`
      Do not take the proposed empty name for the coat: tools/town/host/loads.gd:271-273 wants the prompt to end with 'Yellow coat' while Bus 7 is still to be called, and there _replies("use:coat") is false (run2.log 127.6). So the coat keeps its name and only loses the key.
      E itself is not blocked by an empty name (use() goes by player.target), so taking the flashlight just before he asks still works.
      Tests with these lines: loads.gd:161-165 (names at the hooks), :186-214 (coat has its say once, by walking past and by light) and :271-273 pass.
      Note on the baseline: loads.gd fails three checks in my run, and they are out of date, not broken by this. Lines 128 and 467 expect 'Sheet under the lamp' and 'SPEAKER', but since the hub was joined game/town/hub/hub.gd:33 says 'Night sheet' and 'Speaker key'; the finder's log of the delivered game (a.log:205) shows the same names. Line 168 looks for a visible body, but hub.gd:150 only switches the hit box off. The third I have from reading, I made no run of loads.gd without my repairs.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-4 · A wrong pin that she sets while he is still talking gets no answer at all, neither then nor afterwards.

*hurts, sure 0.85*

- **Where:** game/town/night.gd:755 (_reply)
- **Seen:** At 2:32 he asks for the pin: two sentences, 13.6 s, ending with "It's only a wrong one that costs you a minute." She has listened well, opens the map and pins at once, for example Quarry Bridge. `if busy(): return` drops the event. Run 1 (a.log 99.89 to 126.22), pin 1.2 s after he had begun: the pin stands on the map, no word, no minute, the counter of mistakes stays empty, then 14 s of silence after he has finished, with the goal unchanged. A right pin at the same moment counts at once. The same gap is open for about 4 s after each wrong pin (his answer), about 6 s after Quarry, and while he says "Pin first. Then take the truck."
- **What it does to the player:** He has just said that a wrong one costs a minute, and nothing happens. She takes the pin for right and waits for him, or thinks the map is broken. It hits the quick and attentive players.
- **Proposed:** night.gd:755: instead of `if busy(): return` write `if busy():`, below it `if not event.begins_with("pin:"): return`, then `_cut(_anyone)`, as story.gd:627 does when she answers while he is still asking. Only in _reply(); the same line in _free() (880) should stay, because there the red phone may be speaking.

- **Second reader:** It is real. night.gd:755 `if busy(): return` drops every wrong pin while anybody speaks. A right pin does not go through _reply and counts at once. My run of the delivered night.gd (run1.log, 'old'): Quarry pinned while he asks for the bridge brings no word, slips stay {}, no minute passes and the goal is unchanged. The same happens with three pins at once, and with a wrong pin while he asks for Owen. The finder's a.log shows it in the real game. What she still has: the goal line stays, T works, and after 30 quiet seconds he gives a hint by himself. So nobody is stuck, but his words 'It's only a wrong one that costs you a minute' are contradicted by what happens.
- **Better repair:**

      game/town/night.gd:755, in _reply():
      old: `\t\t\tif busy(): return`
      new:
      `\t\t\tif busy():`
      `\t\t\t\tif state.spoken or not event.begins_with("pin:"): return`
      `\t\t\t\t_cut(_anyone)`
      state.spoken is false only until his question has been heard, so a wrong pin cuts the question once, and nothing counts while he answers.
      Why not the plain cut that was proposed: with it three quick wrong clicks at the first bridge are three slips, he takes the call over at once and the first task is lost. At Owen's pin they use up both spare mistakes (run1.log, 'finder'). With the version above the same clicks are one mistake.
      Leave the same line in _free() (:880), there the red phone may be speaking. Left open: a second wrong pin during the four to six seconds of his answer still gets none.
      Real game with it (run2.log 124.9): he says t_intro_bridge_0, she pins Quarry, 1.6 s later comes t_intro_quarry_0, slips intro 1, the clock is about a minute on, and then the goal stands there.
      What could break: slips and the taking over of the call. test_story.gd whole passes (its _early_pins and _mistakes cover this), and so does tools/town/qa/night.gd with 18 clumsy and 1 careful player (37 nights, 0 stuck).

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-5 · "Look out of the window." disappears .6 seconds after the first glance, before there is anything to see, and the goal line then stays empty for 46 seconds.

*hurts, sure 0.65*

- **Where:** game/town/night.gd:134-140 and goal() at 946-962
- **Seen:** b.log: the goal appears at 4:16.6. At 4:19.2 she has looked out for .6 s and it is gone, after 2.6 s on the screen. Nothing is to be seen yet: 3.5 s of clacks and a second of rain, at 4:23.8 the bell across the river, and from 4:28 to 4:32 the row of lamps on the far bank goes out one by one, 9 to 12.5 s after her look. Then Cal, Kit and a phone outside speak; the next goal stands at 5:05.6. In between T brings only "[ Behind him, a pipe knocks. ]" (266.8) and E on the flashlight does nothing. In fairness: the bell and the siren come from the side of the window and may call her back, and while she looks at the wall clock the lamps stay at the edge of the picture.
- **What it does to the player:** Whoever sees the task vanish takes it for done, turns to look for the next thing and misses the one picture that shows what her first call was for. PLAY.txt promises that what to do next stands in the upper left corner, and there it is empty.
- **Proposed:** night.gd:137, 138 and 140: `["until",12,"Look out of the window."]`, `["wait",1,"Look out of the window."]`, `["wait",12,"Look out of the window."]`; in goal() one more branch: `"until","wait": return step[2] if step.size()>2 else ""`. The line then stays until Cal speaks, and the timing of the scene does not change.

- **Second reader:** It is real. night.gd:134 ends with the look. The steps after it (:137 until 12, :138 wait 1, :140 wait 12) have no goal, because goal() (:946-962) knows only ring, ask and offer. My run of the delivered night.gd: goal '' from 0.0 s after the look until 'bus_seen' at 16.7 s. The lamps on the far bank go out only 9 to 12.5 s after the look (finder's b.log). I set the severity lower than the finder: he has just told her to look out, no other goal competes, bell, siren and crash come from the window side and call her back, and of the 46 s only about 16 are without speech. She may miss a picture, not the meaning and not the way on. The repair is still worth making, because this is the only picture of what her first call was for, and because the repair of finding 2 would otherwise hide the line completely from whoever already looks out.
- **Better repair:**

      game/town/night.gd, four places. The number of steps does not change, so old saves stay right:
      :137 `["until",12],` -> `["until",12,"Look out of the window."],`
      :138 `["wait",1],` -> `["wait",1,"Look out of the window."],`
      :140 `["wait",12],` -> `["wait",12,"Look out of the window."],`
      goal(), new line after :961 (the "offer" line): `\t\t"until","wait": return step[2] if step.size()>2 else ""`
      hints(), new line after :1015 (`\tif step.is_empty(): return []`): `\tif step[0] in ["until","wait"] and step.size()>2: return [""]`
      The last line is missing in the finder's repair and is needed: without it T brings neither a word nor the pipe during these steps, and tools/town/qa/moments.gd direction reports 'handover/28 and /30: T brings nothing. Goal "Look out of the window."' (run1.log). With it T brings the pipe as today, and direction is ok (154 moments, 0 wrong).
      Real game (run2.log 156.2 to 172.5): the line stands for 16.3 s without a gap and goes when he speaks. test_story.gd whole passes.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### first_ten-6 · Between writing the date (0:51) and the goal at the map (2:23) she does one single thing in 92 seconds; two thirds of the first five minutes are listening.

*hurts, sure 0.5*

- **Where:** game/town/night.gd:117-126 (intro_lines, until 3, intro_clock, red phone, intro_notyet)
- **Seen:** Measured in b.log, table in seconds.txt: date written 0:51.1; "Six lines..." 12.6 s; the clock runs 3.7 s; "Hear that? That's the clock..." 9.0 s; the red phone rings at 1:16.4, goal at 1:21.4; lifted 1:24.6; bus call 34.8 s; silence 5.0 s; "Put it down. Breathe..." 15.0 s; his question 3.1 s; goal 2:23.2. That is 30 s and 59 s without anything to do, with one lifted receiver between them. Up to "Get up" (5:06) it is 204 of 306 s. The clock talk comes when nothing can be done, and the red phone waits for its end. Space skips single lines, but a newcomer will hardly skip his instructions.
- **What it does to the player:** Here an impatient player gets bored, before the first task has been solved. The call itself carries the story and should stay; the nine seconds about the clock can go elsewhere.
- **Proposed:** Take the step `["say","intro_clock"]` out (night.gd:119) and put its two lines into the scene intro_cider directly behind "Cider Bridge." (docs/town/night.txt, game/town/lines.json). There the clock has just clacked because of her own pin, and she can already open the green book and dial while he talks. No new recording, 9 s less before the red phone. Whoever lets him take the call over would not hear it then.

- **Second reader:** It is not real. The numbers are right (seconds.txt: 92 s with one action), but the proposed change does not make it better and breaks a rule of the script. (1) A save keeps only the number of the step. Taking `["say","intro_clock"]` out of the handover list (night.gd:117-126) moves every later step by one, so a save from the delivered version would wake up one step too far. (2) 'Hear that? That's the clock.' belongs to the clock that has just run from 23:47 to 00:03 (`until 3`), the first time she hears it. (3) He would say 'It's only a wrong one that costs you a minute' (t_intro_bridge_1), and the clock would jump for a wrong pin, before he has told her what the clock is. (4) Nine seconds of explanation would stand between 'Cider Bridge.' and 'Now tell him.', the one moment with pressure in it. (5) Whoever fails at the bridge and lets him make the call would never hear it. What is won is 9 of 92 s, spent again later. The longest piece is the red call with its silence (40 s), which the finder wants to keep as well. Meanwhile she can look round, get up and walk, and Space skips single lines.
- **Better repair:**

      None. If it is ever to be shorter, then only in place: shorten or re-record the lines inside intro_lines, intro_clock and intro_notyet, and never take a step out of the list or put one in.

- **Not repaired,** rejected: his words about the clock belong where it is first heard.

### first_ten-7 · The bolt of the south door says nothing while the door is shut; his answers come only when she hits the leaf beside it.

*small, sure 0.85*

- **Where:** game/town/night.gd:646
- **Seen:** She tries the door she has come in by, or at 8:28 (goal "Put a pin in the school, Bellwether Elementary.") she hurries to the door as she has learned it: "turn the bolt and open the door". Her eyes are on the bolt and the screen says "E Bolt". The press sends use:bolt (host.gd:770-775), and night.gd:646 asks only for use:door, so there is no word and no sound. A hand's width beside it, on the leaf, the same press says "Not yet. You only just got here." or "Pin first. Then take the truck." Everywhere else both names stand together (night.gd:319, 1268, 1285, 1318). The bolt even has its own small light, because it "is what a hand goes for" (game/town/hub/south.gd:149). Tried in run 1 only in the first seconds of the night (a.log 15.56), before he answers at any door; the later moments are read in the code.
- **What it does to the player:** The door seems broken just when she wants to hurry to Owen, and she does not get the answer that was recorded for this press.
- **Proposed:** night.gd:646: `if event in ["use:door","use:bolt"] and state.way=="" and state.speaker and state.finale=="":`. The last scenes that wait for the bolt all have a finale set and are not touched.

- **Second reader:** It is real. night.gd:646 asks only for use:door, and host.gd:770-775 sends use:bolt for the bolt. My run of the delivered night.gd (run1.log, 'old'): use:door brings door_early, door_early, intro_stand_2 and intro_light at four moments of the introduction, use:bolt brings nothing at any of them. Correction: the 8:28 case does not exist in the delivered whole game. By then state.way is 'station>yard' (set at night.gd:157, kept for the list 'school' at :480), so bolt and leaf both simply let her out (host.gd:774). The true cases are from SPEAKER (0:34) until the way opens (about 5:24), while a phone rings ('Get the phone first.') and before the sheet is written. In the first 34 s neither the bolt nor the leaf answers, because he is not on the loudspeaker yet.
- **Better repair:**

      game/town/night.gd:646
      old: `\tif event=="use:door" and state.way=="" and state.speaker and state.finale=="":`
      new: `\tif event in ["use:door","use:bolt"] and state.way=="" and state.speaker and state.finale=="":`
      What could break: steps that wait for use:bolt (:319, :1268, :1285, :1318). All of them have a finale set and never reach this line. With the change use:bolt gives the same four answers as use:door (run1.log, 'new'). test_story.gd whole passes, including the bolt at the end (:799), and the clumsy players of tools/town/qa/night.gd, who try door and bolt at any moment, get through 37 nights with 0 stuck.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### goals_b-1 · If she walks to the glass while Kit's last call is still ringing, the scene at the last door is over before it begins: no voices, only "All right."

*hurts, sure 0.9*

- **Where:** game/town/host.gd:569-584 (_watch, _deepest); night.gd:295-301 and 1319; the step "Answer the phone." after her own red call
- **Seen:** 1. Her own voice says "Whatever you do, don't open the door." The night sets finale to "knock" (night.gd:295) and only then does the beige phone ring (296). From that ring on the figure stands behind the glass. 2. She walks down the hall to look at it (z beyond 4.6). host.gd:582 already counts _deepest, although its own comment at line 106 says "since the knock". 3. She goes back, answers, looks at the door and says "A yellow coat." Kit hangs up and _knock begins. A step change clears _told but not _deepest. 4. As soon as she faces the desk, did:turn_away fires, and night.gd:1319 starts "shut". Measured from step161: 1.9 s after her answer he says "All right.", with none of the six lines at the door spoken (state.knock 0), and the clock runs to 03:32. Control run with the same movements but without the walk: the scene stays open (door:22).
- **What it does to the player:** The curious player, the one the figure is meant for, loses the climax of the night: "There's a bolt", Ora, Dell, Alice and Owen's "That's not anybody". The game answers a decision she has not made. The bolt still turns afterwards, but nobody tells her so. The robots cannot see this: they never walk to the door during the ringing, and a load clears _deepest (host.gd:268).
- **Proposed:** host.gd, in the block "if step!=_step" after line 572: add "_deepest = 0.". It then counts from the knock on, as the comment says. The way out through "opened" keeps working, because she stands at the door when that step begins.

- **Second reader:** It is real. game/town/host.gd:581-583 counts _deepest (how near the south door she has been) as soon as finale is "knock". night.gd:295 sets that BEFORE the beige phone rings (296). The knock itself is only the step at 301. The block for a new step, host.gd:569-573, clears _told, _walked and _yaw but not _deepest. Only a load (268) and another finale (584) clear it, although the comment at line 106 says "since the knock". So the walk made during the ringing still counts when she is back at the desk: did:turn_away fires at once and night.gd:1319 starts "shut". I found no other place that catches it. An ordinary player can get there: by DESIGN.md:168 the figure stands behind the glass from the first ring of this very call. With the receiver in her hand she cannot go that far, so it happens only while it rings. The finder's log shows the fault: list "shut" 1.9 s after her answer, no sentence at the door spoken. I made one run with the repair put into the scripts in memory and the same walk to z 5.6. After the knock _deepest was 1.4, the scene stayed open (door:22), and "Turn it on." and "There you are." were spoken. Only a real walk to z 6.4 and back ended it with "All right." Log: check.log, part 1. Of the eight this one does the most damage, because it takes away the climax and the decision. The night still goes on to an ending, so "hurts" is right.
- **Better repair:**

      game/town/host.gd, _watch(), in the block `if step!=_step:` directly after line 573 `		_yaw = player.rotation.y` add:
      		# How near the door she has been counts from the knock on.
      		_deepest = 0.
      
      What else could break: the ending "open", which also needs did:turn_away. It does not break, because "opened" begins with her standing at the door, so _deepest is full again in the next frame. I played one whole night with all eight repairs in memory: walk to the glass while it rings, back, answer, knock, bolt, open, step aside. It ended "open", stuck 0, fails 0 (whole.log in the same folder).
      
      Tests: python3 tools/town/qa/whole.py shut open out. The robot never walks to the glass while it rings, so it cannot see this fault. To make it a lasting test, copy answer() and at_the_door() from whole.gd into tools/town/host/bot.gd.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### goals_b-3 · At the last door he says "Turn it on." although her flashlight is already burning, and "There you are." never comes.

*hurts, sure 0.9*

- **Where:** game/town/night.gd:1069-1072 (_knock) and 1311-1323 (_at_the_door); host.gd:1066-1074 and 355-361
- **Seen:** 1. She walks home along the poles with her light on. It stays on through the yard into the hall (town.gd carries it over). 2. Kit hangs up, three knocks. She stands in the hall with her light on the glass. 3. Ten seconds later he says "Turn it on." It is on. The flag door_light is only set by pressing the key (host.gd:1073). By the code it also stays unset when the light goes out at the desk by itself and comes back when she gets up. 4. If she does nothing, the other voices follow and "There you are." never comes (measured from step159, a whole minute). If she presses F as told, it gets dark. Only F twice and a second look at the glass bring the line (measured).
- **What it does to the player:** He asks for what she has already done, and obeying him makes it dark. The answer to her light on the glass, one of the four "There you are." in the design, is missing for everybody who comes home with the light on. The tests miss it because the robot's torch is off in every saved step from 60 on.
- **Proposed:** night.gd _knock(): add "if host!=null and host.main.player.torch.visible: flag(\"door_light\")" (host can be null in tests). In "still:10", before line 1322: "if _speakers()[state.knock]==\"intro_light\" and has(\"door_light\"): state.knock += 1". host.gd after line 572: "_eye_for = 0.", so that eyes already resting on the glass count again.

- **Second reader:** It is real. door_light is set only by the event did:torch (night.gd:1316), and only the F key sends it (host.gd:1066-1074). _knock() (night.gd:1070-1072) never asks whether the light burns. _rest_light() (host.gd:355-361) switches it off and on at the chair without telling the story. "still:10" (night.gd:1320-1323) says the first sentence, "Turn it on.", in every case. The finder's log shows the sentence with the torch on and door_light false.  There is a second cause: _watch tells a look only once, when her eyes arrive (host.gd:586-595). Whoever stares at the pane and presses F therefore also gets silence. This is the same fault as dread-4 in docs/town/HUNT.md, so repair both once.  Everybody who walks home along the poles with the light on gets here, because it stays on through the yard into the hall.  The finder's repair is not safe. host.main does not exist in the stand-in hosts of the tests (tools/town/qa/desk.gd:67, also in the school, kit, house and motel_out tools), so _knock() would raise script errors there. `_eye_for = 0.` at every new step would send looks again through the whole night.
- **Better repair:**

      game/town/host.gd
      
      (a) _watch(), in the block `if step!=_step:` directly after the new `_deepest = 0.` of the first finding:
      		if night.state.get("finale","")=="knock" and player.torch.visible: tell("did:torch")
      
      (b) _rest_light(), after line 361 `	main.sound.fx("switch")`:
      	tell("did:torch" if torch.visible else "did:torch_off")
      	if main.shift.state.get("finale","")=="knock": _eye_for = 0.
      
      (c) the F key, after line 1073 `tell("did:torch" if player.torch.visible else "did:torch_off")`, before `return true`:
      			# Her eyes may rest on the pane already. Her light falls on it only now.
      			if main.shift.state.get("finale","")=="knock": _eye_for = 0.
      
      game/town/night.gd, _at_the_door(), "still:10", between line 1321 and line 1322:
      			# Her light burns. He need not ask for it, and what comes after it is not lost.
      			if has("door_light"):
      				if _speakers()[state.knock]=="intro_light": state.knock += 1
      				if not has("door_seen"):
      					flag("door_seen")
      					say("intro_there")
      					return
      
      No step is added to a list. _speakers() always holds more than one entry, so the index stays valid. With the light off nothing changes. Only the last door and the introduction's step "Turn on your flashlight." listen to did:torch, and there she cannot yet have a resting light.
      
      What I ran: (a), (b) without its second line, and a narrower "still:10" that only skipped "Turn it on." when it was next. Light on and eyes on the glass gave "There you are.", then "Down the hall". Light on and eyes elsewhere gave the same after ten seconds. Sitting with a resting light and then getting up gave "There you are." The narrower night.gd also went through 255 simulated nights (120 clumsy players, 15 careful ones) with none stuck.
      
      What I did not run: the two `_eye_for` lines and the wider condition above. They are checked by reading only.
      
      Tests: godot --headless --path game -s ../tools/town/qa/night.gd; tools/town/test_story.gd (its last-scene check expects "Turn it on." with the light off, unchanged); whole.py shut open out. By hand: stand at the pane with the light off, wait for "Turn it on.", press F without moving the eyes.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dread-3 · Behind her lit window two people sit in the same chair, and one of them is still there when the chair should be empty.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:392-393 (hub.sitter), game/town/hub/hub.gd:317, game/town/yard/shell.gd:37, game/town/yard/sitter.gd
- **Seen:** From the poles she comes into the yard at (-11.8, -6.2), looking straight at her window. finale becomes "outside", and barred is true whenever Dell was saved. In that frame the host seats the hub's figure (People.cardigan at 0, .475, 1.06). In the same frame the yard shows its own figure (world/relief.gd with its own chair at -.115, 0, .9) and hides the real chair. Both have their backs to the window and stand 20 cm apart, one through the other. She looks for a second and then away for half a second on her way to the door. The yard's figure is gone and its chair turns, as planned. The hub's figure goes on sitting there without moving until she has given Dell the right answer (barred = false). By reading, not seen running; tools/town/host/NEXT.md:50 also says that hub.sitter() is called and has never been seen.
- **What it does to the player:** "The chair is empty and still turning" never happens in a night in which Dell is alive. She sees a doubled figure, and then somebody sitting still in a chair that turns round them.
- **Proposed:** Delete host.gd:392-393 (or call hub.sitter(false) there). The yard's version already has everything: the blinds down, the back at the window, the empty chair at the second look, the turning that slows only while she watches, and the same figure with the receiver for the ending "out".

- **Second reader:** It is real. host.gd:392-393 seats the hub's figure (hub.gd:317 sitter(), at 0, .475, 1.06) whenever finale is "outside" and the door is barred, that is in every night in which Dell was saved. In the same state yard/shell.gd:37 shows the yard's own one (yard/sitter.gd, figure and chair at -.115, 0, .9), and that script hides only the real OperatorChair. Both are drawn behind the same window. The yard's figure leaves at the second look, the hub's one stays until barred is false, so the chair is never empty. By reading; the repaired state I saw in the running game: 9ee6891 has taken the two lines out, and then nobody of the hub sits there at "outside" with the door barred, nor at "out" (run1.txt, parts Y and O).
- **Better repair:**

      Delete game/town/host.gd:392-393 (done in 9ee6891):
      			# Behind her own lit window somebody sits at the desk while she stands outside.
      			if hub.has_method("sitter"): hub.sitter(night.state.get("finale","")=="outside" and night.state.get("barred",false))
      Nobody is missing then: the yard keeps its own figure for "outside" and for "out" (tools/town/yard/NEXT.md on origin/town/yard, point 1). hub.sitter() is still used by tools/town/hub/view.gd:150 and may stay. Nothing is saved.
      Shown by whole.py open out and a still from step156 at the west window: one figure at the first look, an empty chair at the second.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dread-4 · At the last door he asks for a light that is already burning, and "There you are." does not come as long as she keeps her eyes on the pane.

*hurts, sure 0.95*

- **Where:** game/town/host.gd:565-595 (_watch), 352-362 (_rest_light), 925-927 ("knock"); game/town/night.gd:1309-1326 (_at_the_door)
- **Seen:** Measured in the running game. Standing with the flashlight on (it is carried along from the walk home): three knocks, ten seconds later "Turn it on.", while it is on. She puts it off and on again with her eyes on the pane: door_light is true, four seconds later still no "There you are.". Sitting (it went out by itself when she sat down): "Turn it on.", she presses F with her eyes on the pane, five seconds later nothing. The sentence came only after she had looked away for 1.2 seconds and back again. If she just stands up, the light comes on by itself without telling the story, and that does not count at all. Cause: door_light is set only by the key, and _watch tells a look only once, when the eyes arrive on a thing.
- **What it does to the player:** The echo of the first evening is the heart of this scene: her light falls on the glass, and he says "There you are.", nobody knows to whom. Whoever does the natural thing, staring at the pane and switching the light on, gets silence, and whoever already has light gets an order that makes no sense. It reads like a fault.
- **Proposed:** host.gd, at the end of _watch(): if _eye_for>3. and night.state.get("finale","")=="knock" and player.torch.visible and _eye_on in ["door","peephole","glass","palm"] and not night.has("door_seen"): night.flag("door_light"); _eye_for = 0. The look is then told again .6 seconds later. host.gd effect "knock": if main.shift.state.get("finale","")=="knock" and main.player.torch.visible: main.shift.flag("door_light"). night.gd:1320 "still:10", after the busy() line: if state.knock==0 and has("door_light"): state.knock = 1, so he leaves out "Turn it on." when it burns already.

- **Second reader:** It is real. Both halves hold in 0593503. town.gd:209 carries the burning light from the road into the hall, and door_light is set only by the key while "_knock" is the step (night.gd:1316-1317), so he orders a light that burns; that is the ordinary way home. And _watch() tells a look only in the one frame in which it passes .6 s (host.gd:592), so a light that goes on while her eyes rest on the pane is not noticed until she looks away and back (the finder's log, 90.65 to 119.46). Repaired in 9ee6891. Tried in the running game (run2.txt): with the light from the road the knocks come at 13.96, "There you are." at 17.59, "Turn it on." never, then "Down the hall" at 29.36 (part K). Seated with the light off: knocks 104.32, "Turn it on." 114.36, F at 117.42, "There you are." 118.06 (part S).
- **Better repair:**

      Done in 9ee6891, nothing to add: host.gd STARES, _anew(), _lights_the_pane(), light(); night.gd _lit() and in "still:10" `if state.knock==0 and _lit(): state.knock = 1`.
      No step in a list. The flag door_light was there before, and a save of 0593503 without the new flag "knocked" only hears the three knocks once more after four seconds.
      Watch at a merge: _anew() also runs at every new step, so a turn or a look that had begun before counts afresh. python3 tools/town/qa/run.py (story, night, time) and whole.py open shut go through all of it.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dread-5 · The only answer she can give is "A yellow coat.", but the shape behind the glass is black and bareheaded, and the knocks fall in the same frame as "Mine's hanging in your hall."

*hurts, sure 0.9*

- **Where:** game/town/night.gd:297-301; game/world/threshold.gdshader:239, 260 and light()
- **Seen:** Kit asks "What have they got on?", the goal says "Look at the door.". She sees a black outline with a bare head and ears against cold gray (picture palm/door/n0_palm.png: the coat averages 23, 28, 35 of 255). Her flashlight does not find it either; the shader says so on purpose ("a black coat against the sky stays black behind a lit pane"). The one answer offered is "A yellow coat.". Then "Mine's hanging in your hall." ends at 65.04 s and the three knocks start at 65.04 s (measured), so there is no moment to turn round to the hook.
- **What it does to the player:** The payoff of the coat on the hook, of Owen's yellow man and of the dripping coat in the exchange rests on something she cannot see. She answers what the game tells her, not what frightens her, and the best sentence of the scene has no silence after it.
- **Proposed:** night.gd: insert ["wait",4] before ["call","_knock"] at line 301 (test_story: pass_by(4)). threshold.gdshader: uniform float oilskin = 0.; and after line 260: float cloth = oilskin*there*(1.-past)*block*smoothstep(-.06,.06,p.y); if (FRONT_FACING) colour += vec3(1.,.60,.08)*cloth*(.25+3.*shape.a)*overhead; (y grows downward, so the head stays black). hub/south.gd sync(): hub.station.threshold.pane.set_shader_parameter("oilskin",1. if str(state.get("finale","")) in ["knock","shut"] else 0.). With 0 the title and the old nights stay as they are. I tried these factors on the picture named above: the coat becomes 74, 61, 41 and reads as wet yellow behind rain, while .10+1.35*shape.a stays brown. This touches a picture that is approved already, so show a still first. If it must stay black: the answer is only printed, never spoken, and "A coat." would be true of what she sees.

- **Second reader:** It is real. Timing: in 0593503 "_knock" stood right behind the drop (night.gd:299-301) and knocked in the same frame (finder: 65.04 and 65.04). Repaired in 9ee6891 and tried in the running game: Kit's last word 9.92, three knocks 13.96, and sitting down before them no longer decides the ending (run2.txt, parts K and S). Colour: true as well, a smaller matter. The shader says of the visitor that he is "only ever the absence of light", and light() leaves "a black coat against the sky" black behind a lit pane, so nothing she can do shows her a yellow coat, and the only answer claims one. But that picture is approved already, and the proposed tint colours only (1.-past)*block: the raised sleeve and the hand stay black and the yellow ends in a straight edge along the arm (the finder's own test picture), which looks pasted on. The cheaper and better cure is the sentence.
- **Better repair:**

      Timing: done in 9ee6891 (night.gd _knock() and _at_the_door() with the flag "knocked").
      Words, game/town/night.gd:298, changed in place, no step added:
      old: ["offer",{"coat":"A yellow coat."},{"coat":"kit_last_a"}],
      new: ["offer",{"coat":"A coat like yours."},{"coat":"kit_last_a"}],
      It is true of a black shape, it still says yellow to everybody who remembers the hook by the south door, and "Mine's hanging in your hall." answers it better than before. The sentence is only printed: there is no recording and no test of it, and a save keeps the key "coat", not the words. For the record also docs/town/DESIGN.md:168 and tools/town/hub/NEXT.md:21.
      If it is to be yellow all the same: behind a uniform oilskin that is 0 by default (the title and the two old nights use the same shader), set by hub/south.gd as the finder says, and with the sleeve in it. In game/world/threshold.gdshader, below `vec3 colour = COLD*light+...`:
      	float cloth = oilskin*there*max((1.-past)*block*smoothstep(-.06,.06,p.y),(1.-block)*sunk);
      	if (FRONT_FACING) colour += vec3(1.,.60,.08)*cloth*(.25+3.*shape.a)*overhead;
      Nobody has seen that yet; show a still before it goes in.
      Shown by run.py (notes, lines, story, shaders) and whole.py shut.

- **Repaired** the four silent seconds are in the night, her answer is "A raincoat. Yellow, I think.", and her light finds the yellow (hub/south.gd COAT, world/threshold.gdshader).

### dread-6 · The main ending breaks twice before her eyes: cord and gray wool blink out in the frame in which she pulls, and in the morning the door is shut again while he says "Morning."

*hurts, sure 0.95*

- **Where:** game/town/hub/waiting.gd:28-29, 296-323 and hub/ending.gd:87; game/town/night.gd:320-323, hub/south.gd:173, host.gd:532 and 928-932
- **Seen:** Measured in the running game. First: she stands 1.14 m before the cord and pulls (36.35 s). At 36.36 s finale is "dawn", the wool and the cord are gone and eight sleeping shapes stand in the gap. The movement of the cord that ending.gd draws (half a second) is never seen. INTERFACE.md:187 says: "shut, still, dawn: the same", wool and cord. Second: she draws the bolt (73.00 s), it is black until about 74.5 s, then the hall is there as before with the south door shut. "Morning. I see you found the chair." is spoken from 76.01 to 78.96 s in the light, in front of the closed door, and the night ends. south.gd:173 waits for state.door_open, which no script ever sets. INTERFACE.md:190 wants the door open on gray fog with nobody in it.
- **What it does to the player:** The one act that nobody told her to do is answered by things that vanish like a fault. The last picture of the ending most careful players get is a closed door and a voice from nowhere, so the question "whom did I let in?" does not arise.
- **Proposed:** Cord, smallest: in waiting.gd move "dawn" from MORNING to GAP. Wool and cord then stay while the hands run (ending.gd:87 reads the same list). For the step to "kit", change only when the host has opened the door, which it does while she looks away: in waiting.sync() var gap: bool = finale in GAP or (finale=="kit" and hub.host!=null and hub.host._lean>45.), put gap into told, morning = finale in MORNING and not gap, at the end hub.ending._cord.visible = gap (delete ending.gd:87), and in waiting.frame() call sync(hub._state) while finale is "kit". Door, smallest and tried in the running game (stays black to the end, the line is heard, ending "shut"): insert ["set","finale","black"] after night.gd:320, and in host.gd:532 use STEP if finale in ["kit","black"]. Better, as agreed: set state.door_open in the dark of the bolt's blink when finale is "kit", with a tall gray pane (.97 x 2.13 m) in the doorway while the door is open, the small pane hidden, and the leaf's collision left in place so that she cannot walk out.

- **Second reader:** It is real. Both halves hold. waiting.gd:28-29 has "dawn" in MORNING and not in GAP, so sync() drops the wool, and ending.gd:87 the cord, in the very frame in which "use:cord" moves the story on; the pull that ending.gd draws for half a second is never seen. INTERFACE.md:187 says wool and cord stay through "dawn". south.gd:173 waits for state.door_open, which no script set in 0593503. 9ee6891 sets it in _draw_the_bolt(); the rest is still to do and stands below. Tried as a whole in the running game, scripts changed only in memory (run2.txt, part M): cord pulled 42.16, wool and cord stay while the hands run, "kit" 66.12, still there at 69.16, gone right after she looks away, with eight people next door; bolt 78.72, black, at 80.86 the south door stands open without rain, "Morning. I see you found the chair." 81.76 to 84.59, ending "shut". 9ee6891 alone, without the repair below, is worse in two ways: on the delivered hub the small gray quad would hang in the open doorway (by reading; origin/town/hub has that and a morning step already), and nothing stops her there: with my barrier taken away she walked out during "Morning.", fell, and stood at the desk with her light off (81.9 to 82.9).
- **Better repair:**

      night.gd is done (9ee6891), no list is touched. The rest, line numbers of 0593503; it fits origin/town/hub 2cd60c5 as well.
      
      game/town/hub/waiting.gd
        line 28, GAP: add "dawn" at the end: [...,"shut","still","dawn"]
        below `var _lean := 0.` (53):
      var gap := false	# The door is open a hand's width, wool in the gap, and the cord hangs out of it.
        sync(), line 296, old: var told := var_to_str([guests,finale,lost])
        new:
      	gap = _narrow(finale)
      	var told := var_to_str([guests,finale,lost,gap])
        lines 300-301, old: var gap := finale in GAP / var morning := finale in MORNING
        new:
      	var morning := finale in MORNING and not gap
        before func frame():
      ## In the morning it stays like that until she looks away. Then the host has the door wide open.
      func _narrow(finale: String) -> bool:
      	return finale in GAP or finale=="kit" and hub.host!=null and "_lean" in hub.host and hub.host._lean>45.
        in frame(), below `_time += dt`:
      	if gap and str(hub._state.get("finale",""))=="kit" and not _narrow("kit"): sync(hub._state)
      
      game/town/hub/ending.gd
        delete line 87: _cord.visible = _finale in hub.Waiting.GAP
        in frame(), below `_day = move_toward(...)`:
      	_cord.visible = hub.waiting.gap
      
      game/town/hub/south.gd
        below `var _outside: Array[ShaderMaterial] = []` (26):
      var _sill: StaticBody3D
        in build(), below `hub.offer("door",false)` (58):
      	# There is no ground behind it. Only from "opened" the host takes her out into the yard.
      	_sill = hub._hit(_frame,Vector3(0,1.1,-.10),Vector3(1.1,2.2,.10))
      	_sill.collision_layer = 0
        at the end of sync():
      	_sill.collision_layer = 1 if open and str(state.get("finale",""))!="opened" else 0
        in frame(), below the line with "mains" (186):
      		made.set_shader_parameter("wet",1.-hub.ending._day)
      
      Only where origin/town/hub is not merged (its step.gdshader draws the morning itself), ending.gd needs a gray doorway too. In _windows() below the last _pane():
      	_pane(hub.station.threshold.front,Vector2(1.3,2.4),Vector3(0,1.2,-.028),HALL_LAYER)
        and in frame() instead of `_fog[i].visible = _day>.002`:
      		_fog[i].visible = _day>.002 and (i<_fog.size()-2 or hub.south.open==(i==_fog.size()-1))
      
      Nothing of it is saved, and Waiting.GAP is read nowhere else. Only `and not gap` was added after the run and is read, not tried; the helper's sleepers on the cots need it, or they lie there behind the wool. The barrier is off at "opened": in run2.txt, part B, she turns the bolt at night and walks out into the yard as before.
      Shown by run.py (night, story, look) and whole.py shut open out. No test looks at wool, cord or the doorway today. Worth adding to tools/town/host/loads.gd: load step166, hold W in front of the open door for 2.6 s, fail if position.z>8. or position.y<-.1.

- **Repaired** in night.gd, hub/waiting.gd, hub/ending.gd and hub/south.gd.

### dread-8 · At every homecoming he speaks before she can see the room, so the changes in it are never met in silence.

*hurts, sure 0.9*

- **Where:** game/town/night.gd:409-419 (_home(), first step), host.gd _arrived()
- **Seen:** Measured with Owen and again with Dell: she comes home, the screen is still fully black, and at 19.54 s "That's one. Put him down on the sheet." begins. The picture starts to come at 19.55 s and is clear .7 s later, the goal "Write Owen down on the sheet." stands there at once, and the line runs until 22.83 s. The first thing she does in the room is therefore the next order.
- **What it does to the player:** The hub is built to disturb quietly after each trip: the cup stands elsewhere and steams, wet prints lead to her chair, there is one more shape next door. None of it gets a second of its own. The station feels like a menu that hands out the next job.
- **Proposed:** night.gd, in _home() directly after "var steps := []": steps.append(["wait",4]). She stands in the rain sound for four seconds without voice and without goal. If she goes to the sheet at once, that already counts, because a wait step lets through what the next ask wants (night.gd, match "wait"). tools/town/test_story.gd needs pass_by(4) at each homecoming.

- **Second reader:** It is real. night.gd:420 begins every homecoming with an ask that speaks at once, and host._arrived() tells "home" while the picture is still black: the finder measured the voice .7 s before the picture is clear, twice. After that one sentence nobody says a word until she writes on the sheet, so she can still look round in silence with the goal on the screen; that is why I call it small. Repaired in 9ee6891. Tried in the running game (run1.txt): with Owen the picture is clear at 313.96 and the first word and the goal come at 317.29; with Dell 326.29 and 329.63. The goal line is empty until then.
- **Better repair:**

      Done in 9ee6891, nothing to add: night.gd _looks_round(), the branch "ask" in _begin() and in on() ("still:4"). The words only wait, no step was added, and whoever goes to the sheet at once is not held up.
      The finder's own proposal, a ["wait",4] in front of the list "home", must not go in: it would shift the steps of nights that are saved already.
      Shown by run.py (story, time, direction).

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dread-9 · The first proof that the knocking is his is explained in print before it can be heard.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:28 (BEHIND) and 912-915 (begins()); game/sound/town/common/pipe.gd:26 (THANKS)
- **Seen:** He asks her to push the loose pipe into its clip. She does. With the first word of his thanks the screen says for six seconds: "[ The pipe by the steps is silent. Something still knocks behind his voice. ]", and the same goes into the log. The first knock comes 3.6 s later (measured: line 0 to 3.77 s, knocks at 3.63, 5.43 and 7.23 s, next line at 8.77 s). The note was added so that a line that cannot be skipped explains itself.
- **What it does to the player:** This is the best quiet clue of the first half hour: she silences the pipe herself and it goes on knocking on his side. Told in advance it is information. Found by herself it is the first cold moment with a voice she trusts.
- **Proposed:** host.gd:28: const BEHIND := {}. pipe.gd:26: const THANKS := {"yard_pipe":[1.0,2.8,4.6]}. The first knock then falls after his last word instead of into it, and the neutral caption that exists already, "[ Behind him, a pipe knocks. ]", appears with the knock for those who cannot hear it. Today main.gd _acoustic_caption() swallows it because he is still speaking. All three knocks stay inside the silence before his next line.

- **Second reader:** It is real. host.gd:28 and 912-915: with his first word "[ The pipe by the steps is silent. Something still knocks behind his voice. ]" stands on the screen for six seconds and in the log, and the first knock falls into his last word about 3.5 s later (sound/town/common/pipe.gd:26; the finder measured the line to 3.77 and the knock at 3.63). Its own neutral caption is swallowed then, because he is still speaking. Repaired in 9ee6891. Tried in the running game (run1.txt, part P): his line ends at 379.33, the first knock comes at 379.89 together with "[ Behind him, a pipe knocks. ]", the next ones at 381.66 and 383.49, his next line at 384.36. Whoever cannot hear it still reads it, but no longer before it happens.
- **Better repair:**

      Done in 9ee6891, nothing to add: BEHIND, KEPT, begins() and keeps_on() are gone from host.gd and their two calls from main.gd, and game/sound/town/common/pipe.gd:26 reads
      const THANKS := {"yard_pipe":[1.,2.8,4.6]}
      Nothing of it is saved. The three knocks still lie inside the silence before his next line. Shown by the sound test: godot --headless --path game -s ../tools/town/common/test_sound.gd (_favour), and by run.py (story, lines).

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dread-10 · The changed tapes are recorded and in the download, but no key is shown for them, and in the most natural order two of the four can never be heard.

*hurts, sure 0.85*

- **Where:** game/town/night.gd:910-923 (tape()) and 980-986 (keys()); DESIGN.md section 4, point 5
- **Seen:** After a rescue key R should play the red call as it is now. Measured after Owen: R plays "Owen Marr." "Here.", but the only key on the screen is the one for the chair, and as soon as she sits down the next call takes its place. Measured after Alice, while Ora waits: R plays Ora's call. tape() gives the changed call only when nobody is waiting, and then only the one of the last name on the sheet. In the order Alice, Ora, Dell, Kit the stair and "Not yet, Walter." and the tape from the cells cannot be reached at all. Alice is also the one that the goal line names first.
- **What it does to the player:** Playing back a call that she took herself and hearing something else on it is the kind of thing that comes back a day later. It is finished, and nearly every player will never know that it exists.
- **Proposed:** night.gd, new: func _changed_tape() -> String: if state.place is not "" return ""; for who in state.come, for place in CALLS: now = CALLS[place][1]; if who in PLACES[place].who and now.begins_with("tape_") and not lost(who) and not has("heard_"+now): return now; else return "". In tape(), before "var waiting": if it is not "", flag("heard_"+it) and return it, so the first R after a homecoming plays the changed call once and the next R the waiting ones as today. First line of keys(): if _changed_tape()!="" and state.list in ["","home"] and offered.is_empty(): return ["replay"], so "R  Hear the call again" stands under the goal until she has heard it.

- **Second reader:** It is real. tape() (night.gd:910-923) gives an open call before a changed one, and a changed one only for the last name on the sheet. House and motel are open together, and so are the cells and Kit's house (the list "cells" goes straight on into "kit"). So whoever of a pair comes home first has the changed tape covered by the other call, and afterwards by the other name: in the order Alice, Ora, Dell, Kit neither tape_house nor tape_cells can be reached. keys() (980-986) returns nothing once two names stand on the sheet. Small, because nothing looks broken; it is a finished creepy moment that almost nobody would have met. Repaired in 9ee6891. Tried in the running game (run1.txt): after Owen the key stands there and R plays "Owen Marr." and the child's "Here." (T1); after Alice, with Ora waiting, R plays the stair and "Not yet, Walter.", the next R plays Ora's call, and the key is gone once the changed one has been heard (T2).
- **Better repair:**

      Done in 9ee6891, nothing to add: night.gd _changed_tape() with the flag "heard_"+tape, asked first in tape() and in keys(). The flags go into a dictionary that is saved whole, so an older save simply has not heard them yet.
      Shown by run.py (story, direction).

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-1 · A night begun in the first part can never leave the yard: after Continue in the whole game the truck stays locked for good.

*stops_the_game, sure 0.99*

- **Where:** (a log of the hunt) (_whole_game), 90-102 (_without_yard leaves out line 177, the step that gives the key), 834; (a log of the hunt), 168, 224
- **Seen:** Already in HUNT.md as saves-1; measured here independently. 1. She has played the first part (26560bd) to its end. Both downloads use the same save folder. 2. The title of the whole game offers 'Continue' first. 3. She stands at the south door, goal 'Go out to the truck.' The save holds truck_key false, because the first part leaves out the step that sets it. 4. E on the truck: it stays locked. The coin return is empty, the receiver gives nothing, and T twice says 'Out in the lot. Past the phone booth, and on around the building.' 5. Twenty seconds indoors, 'Back to the last call' and out again: the same. 6. With truck_key set by hand the next E on the truck began the drive, so the key is the only cause. A save from the middle of the first part plays through the rest of the introduction and ends at the same locked truck. Measured with genuine first-part saves: run2.txt, parts old and mid.
- **What it does to the player:** This is the player's own situation tonight if he presses Continue. The first thing he is asked to do outside cannot be done, and nothing tells him that only 'Start over' helps.
- **Proposed:** night.gd:470: put two statements into the if: `first_part = false` and `state.truck_key = true`. _whole_game() only runs once the introduction is over, when the key is hers anyway, and it runs at every load, so nights that were already continued are healed too.

- **Second reader:** It is real. Read: night.gd:84-102 (_steps/_without_yard) leaves out every step of the booth and the key in the first part, so state.truck_key keeps its false from night.gd:462. _whole_game() (night.gd:469-470) only turns first_part off. After that night.gd:834 refuses yard>ride, yard/place.gd:139 plays the locked door, and the key can neither be seen nor taken, because state.box is '' (yard/place.gd:168 and 224). The only other line that gives the key is the step at night.gd:177 of 'handover', and that list is over. I found no net. Run of the first reader (hunt/dead_ends/run2.txt, parts old and mid): truck locked, T only says that the truck is in the lot, 'Back to the last call' leads to the same place. I did not repeat the unrepaired case. My run with the repair in memory (dead_ends_check/run1.txt): his save, which had already been continued once in 0593503, has the key right after the load and E on the truck leads into the ride. A save from the middle of the first part (handover:40), played on in the whole game, gets into the ride as well.
- **Better repair:**

      game/town/night.gd, func _whole_game(), line 470.
      Old: `\tif host!=null and "first_part" in host and not host.first_part: first_part = false`
      New, three lines:
      `\tif host==null or not "first_part" in host or host.first_part: return`
      `\tfirst_part = false`
      `\tstate.truck_key = true`
      It also heals nights that were already continued, because _wake() (night.gd:472-474) calls it at every load outside 'handover'. No step and no key of dump() changes.
      What could break: a normal night, where the function runs too. There the key is hers anyway when 'handover' is over (step at night.gd:177). opening() runs in _init() before a host is known, so a new night still starts without the key. The first-part program returns in the first line.
      Test: tools/town/test_story.gd, case _first_part, plus one check that refuses("yard>ride") is false after a load in the whole game. The tree wt/fix has this repair and that test (_from_the_first_part). Its log says 12300 checks, 0 failures; I read that log and did not run it.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-2 · Taking the truck key out of the coin return before Kit mentions it locks the night.

*stops_the_game, sure 0.98*

- **Where:** (a log of the hunt) (_coin); (a log of the hunt) (step 59) and 635-638
- **Seen:** 1. She lifts the receiver in the booth. From that moment the key lies in the thing labelled 'Coin return', about 24 cm below the hook. There is mostly no goal line. 2. She presses E on it at any time in the next 19 s or so, from 'Only me.' to the end of 'Leave that lamp on.' 3. _coin() sets truck_key first and tells the story afterwards, so the story's own branch for an early key (night.gd:635, which requires 'not state.truck_key') is never true. 4. Then Kit says 'Try the coin return. That's where they leave the truck key.' and the story waits for place:truck_key, but _coin() returns at line 168 because she already has it. 5. Stuck: E on the coin return again, T, the truck ('Not yet. He hasn't called.'), 25 s indoors, out again, save and load. Nothing goes on. Only 'Back to the last call' in the pause menu frees her (measured), and the same early grip locks it again. run1.txt and run2.txt, part key.
- **What it does to the player:** Anybody curious enough to take a key that lies in front of her is stopped before the first drive. The goal orders her to take a key she already holds, and nothing points to the pause menu.
- **Proposed:** yard/place.gd: move line 169 (`night.state.truck_key = true`) below line 171, so the story hears of the key first and its own early branch works. For nights already stuck, split line 168: if the key is already hers, `if night.has_method("waits_for") and "truck_key" in night.waits_for(): night.tell("truck_key")` and then return; after that `if not _key.visible: return`. The window does the same at line 308. Not tried in the game.

- **Second reader:** It is real. Read: yard/place.gd:169 sets night.state.truck_key = true, and only line 171 tells the night. So the condition 'not state.truck_key' in night.gd:635, which was meant for exactly this case, can never be true from the real yard. The event then meets a step that does not wait for it and is lost. Later the step at night.gd:176 (ask place:truck_key) waits for something that yard/place.gd:168 no longer allows. _lost() (night.gd:607-608) does not help, because state.spoken is true for an ask. The key is visible and has a name as soon as the receiver is lifted (yard/place.gd:224), long before he speaks of it. Run of the first reader (hunt/dead_ends/run1.txt, part key): taken .7 s after the lifting, the night stands at handover:59. T, doors, save and load do not help, only 'Back to the last call'. My run with the repair (dead_ends_check/run1.txt): the key taken .6 s after the receiver, the night goes on to the pipe and to Cal's call. The genuine stuck save (handover:59) goes on too, 16 s after the load.
- **Better repair:**

      All in game/town/night.gd, together with the next finding.
      (a) _begin(), line 520. Old: `if _is_there(step[2]) or _is_pinned(step[2]):` New: `if _is_there(step[2]) or _is_pinned(step[2]) or _is_done(step[2]):`
      (b) New function after _is_there():
      `func _is_done(wanted: String) -> bool:`
      `\treturn wanted=="place:box_lift" and state.box=="lifted" or wanted=="place:truck_key" and state.truck_key`
      (c) _lost(), line 608. Old: `if state.spoken!=(step[0]=="ring"): return false` New: `if state.spoken!=(step[0]=="ring") and not (step[0]=="ask" and _is_done(step[2])): return false`
      (d) on(), line 635. Old: `if event=="place:truck_key" and state.box=="lifted" and not state.truck_key:` New: `if event=="place:truck_key" and _key_ahead():` with this function before on():
      `func _key_ahead() -> bool:`
      `\treturn state.box=="lifted" and state.list=="handover" and \`
      `\t\t_steps(state.list).slice(state.step).any(func(step: Array) -> bool: return step[0]=="ask" and step[2]=="place:truck_key")`
      The one-line minimum is to move yard/place.gd:169 below line 171, but that does not heal saved nights.
      (e) A HOLE THAT wt/fix STILL HAS: works.still is saved and a load does not reset it. A night saved after more than 5 s of silence never gets still:5 again. If both unasked hints are used up as well, it stands still until she presses T or uses a door. Measured (run1.txt, stucklift): still 100, nudged 2, 12 s after the load nothing, T frees it. Repair in restore(data) of night.gd, in wt/fix directly behind its line `if state.list!="handover" or state.step<1: return`:
      `\tvar step := _step()`
      `\tif step and step[0]=="ask" and _is_done(step[2]) and "begin" not in works.due: works.due.push_front("begin")`
      In the delivered tree restore() has to be added first: `func restore(data: Dictionary) -> void:`, `\tsuper(data)`, then these two lines behind the same condition. With it the same save goes on at once (run2.txt, heal). Do not simply reset works.still at every load: the tests load again and again, and silences would then start over each time.
      Ready patches, both pass git apply --check: repairs.diff for the delivered tree (all ten repairs) and rest_for_fix.diff in the same folder for wt/fix (only what is missing there: this hole and findings 6, 9 and 10).
      What could break: the second ringing booth in list 'out'. It sets box to 'ringing' just before its ask, so it is not skipped. No step is added or removed.
      Test: tools/town/test_story.gd; _too_quick in wt/fix takes the key at 29 moments. Add there a load with works.still = 100. and works.nudged = 2.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-3 · Whoever goes out at once and picks up the ringing booth while Kit is still speaking is locked in the yard, and every automatic save is locked with her.

*stops_the_game, sure 0.95*

- **Where:** (a log of the hunt) (the check whether a step is already done) and 160-167 (steps 47 to 53); (a log of the hunt) (_lift)
- **Seen:** 1. She takes the flashlight off the wall, the lights go out, she presses F. The south door gives 2.3 s later. By the code it is 3.4 m from the wall to where the door can be used, about 1.8 s of walking, and the phone outside is already ringing. 2. She presses E on the door during the 3 s of silence that follow, before 'That's the phone booth, across the yard.' 3. Outside those 3 s begin anew, then he speaks for 7.5 s. The booth is about 14.5 m away. 4. She picks up 8.2 s after coming out, while he is still speaking. _lift() sets the box to 'lifted' and tells box_lift once, but nobody waits for it yet. 5. About 2.5 s later the story asks for place:box_lift. The bell is silent, the receiver does nothing (line 160 returns), the goal stays 'Wade over to the ringing phone booth and pick up.', and T sends her to the booth she is standing in. 6. The save of the last call is written just before that step, with the box already lifted. 'Back to the last call', title and Continue, and indoors and out again all end in the same place. Measured twice with Shift and once without Shift, there with 1.5 s of looking round and a stop at the drainpipe: run1.txt parts fast and slow, run2.txt part fast. In these runs I had put her at the south door before she pressed F.
- **What it does to the player:** The most eager players lose the whole night before the first drive. Only 'Start over' or a save made earlier by hand helps. The robot waits for every goal, so the tests never saw it.
- **Proposed:** night.gd:520: `if _is_there(step[2]) or _is_pinned(step[2]) or step[2]=="place:box_lift" and state.box=="lifted":` (no step is added). To free nights already stuck, begin _lift() in yard/place.gd with: if the box is 'lifted' and `night.has_method("waits_for") and "box_lift" in night.waits_for()`, then `night.tell("box_lift")` and return. The list 'out' sets the box to 'ringing' right before its own ask, so it is not passed by mistake. Not tried in the game.

- **Second reader:** It is real. Read: between coming out and the step that waits for the receiver lie wait 3, the words yard_ring and a retry point (night.gd:160-167). _lift() in yard/place.gd:152-163 sets box to 'lifted' and tells it once; the second time line 160 returns without a word. If that one event comes while an earlier step is on, it is lost, and _begin() (night.gd:519-525) only knows _is_there and _is_pinned. The 'mark' stands directly before the ask, so the retry point is written with box 'lifted' and is locked too. Runs of the first reader (hunt/dead_ends/run1.txt and run2.txt): receiver lifted 8.2 s after coming out with real keys, the story reaches the step at 10.7 s, the goal stays 'Wade over to the ringing phone booth and pick up.' Retry, Continue and going indoors do not free her. My run with the repair (dead_ends_check/run1.txt, fast): lifted 8.2 s after coming out again, and the night goes on through window, key and pipe. A player who hurries to a ringing phone does exactly what the game asks for, so this is an ordinary way.
- **Better repair:**

      The same set in game/town/night.gd as for the key: (a) line 520 with `or _is_done(step[2])`, (b) the function _is_done(), (c) line 608, and (e) the two lines in restore() for nights that are already locked. (a) and (b) alone cure new nights.
      The finder's one-line version works for new nights as well: line 520 `if _is_there(step[2]) or _is_pinned(step[2]) or step[2]=="place:box_lift" and state.box=="lifted":`. It does not heal a save that already stands on the step, because an ask is not begun again there. (c) and (e) do that.
      What could break: list 'out', where the booth rings a second time. Its box is set to 'ringing' directly before the ask, so the step still waits.
      Test: tools/town/test_story.gd; _too_quick in wt/fix lifts the receiver at 14 moments after she came out and also covers old saves with and without a load. Then one whole night with tools/town/qa/whole.py out --fast for the second call.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-5 · Three quick presses use up all three mistakes, so somebody is lost, or she dies, before the first warning has been spoken to its end.

*hurts, sure 0.95*

- **Where:** (a log of the hunt) (slip); (a log of the hunt) and 505-510; (a log of the hunt); (a log of the hunt)
- **Seen:** There is no pause between two mistakes. Measured with E pressed three times a second. 1. The cells gate with the keys that say CELLS: presses at .07, .40 and .73 s are mistakes 1, 2 and 3, and Dell is lost. 'That's two. There isn't a third.' is spoken 3 s after he is gone. 2. The bent lock of cell two after 'Forget the lock.': the same. 3. The new valve in room six while 'Shh. He's only just gone off.' is still on the screen: Ora is lost after .73 s, and the first warning comes 1.4 s after that. 4. The brass key in the old exchange, where the first try is free: four presses in 1.07 s and she is dead, right after 'I can give you one more minute.' run1.txt parts gate, lock and brass; run2.txt part valve.
- **What it does to the player:** Pressing E again on a thing that does not open is a reflex, not a decision. Somebody dies for it, against the design's own rule that two mistakes can be spared 'and he says so' (DESIGN.md:52), and the warning that follows is plainly wrong.
- **Proposed:** night.gd, first line of slip(): `if works.saying.any(func(entry: Dictionary) -> bool: return entry.scene.begins_with("slip_") or entry.scene.begins_with("dam_")): return`. A mistake made while he is still warning her then costs nothing. Tests that lose somebody on purpose will have to wait for the sentence between two mistakes. Not tried in the game.

- **Second reader:** It is real. Read: slip() (night.gd:1166-1177) has no pause at all, and the places call it at every press: cells/place.gd:514, exchange/place.gd:258 and 300, motel/place.gd:439, house/place.gd:505 and 648. The warnings last 3.0 to 3.5 s (t_slip_1_0 3.46 s, t_slip_2_0 2.95 s, t_dam_1_0 3.14 s, t_dam_2_0 2.97 s). Runs of the first reader (hunt/dead_ends/run1.txt and run2.txt): three presses in .73 s lose Dell at the gate and at the lock, the same loses Ora, and four presses in 1.07 s kill her in the exchange, each time before the first warning was over. That is against docs/town/DESIGN.md ('Two of them can be spared, and he says so in his kind voice', 'Whatever can kill has warned you once'). Pressing E again on a door that does not open is what people do. My run with the repair (dead_ends_check/run1.txt): five presses in 1.7 s on the cell lock, on the valley key and on the new valve count as one mistake each. Five more after the warning are the second, and the third is still the last (Dell lost, or her death).
- **Better repair:**

      game/town/night.gd, func slip(), line 1168.
      Old: `\tif place=="" or state.place in ["","yard"] and slips(place)>=SPARE: return`
      New: `\tif place=="" or state.place in ["","yard"] and slips(place)>=SPARE or _warns(): return`
      and behind slip():
      `func _warns() -> bool:`
      `\treturn works.saying.any(func(entry: Dictionary) -> bool: return entry.scene.begins_with("slip_") or entry.scene.begins_with("dam_"))`
      Only the five warnings slip_1, slip_late, slip_2, dam_1 and dam_2 have such names.
      What could break: tests that lose somebody on purpose without a pause. In tools/town/host/bot.gd, _goes_wrong(), put `await _until(func(): return not night._warns())` before `var before: int = night.slips(there)`.
      Test: tools/town/test_story.gd (_mistakes; its mistakes lie 3 to 5 s apart and a line takes .15 s) and tools/town/qa/whole.py out --lose school,house,cells --die kit,exchange --fast. With the repair and that pause my robot lost Dell in the cells after exactly three mistakes and brought the night on to the next list, 0 fails (run2.txt, cells). wt/fix has both changes.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-7 · If her eyes already rest on the wall map when Kit asks what hangs there, the look is not counted and the game seems to hang.

*hurts, sure 0.95*

- **Where:** (a log of the hunt) (_watch); (a log of the hunt)
- **Seen:** Already in HUNT.md as first_ten-2; measured here independently. 1. She looks round while Kit speaks after the bus call, and her eyes stay on the big map. 2. 'Now. What's on the wall to your right?' Goal: 'Look at the map on the wall to your right.' 3. A look is told only in the one frame in which it passes .6 s, and a new step does not start it anew. After 25 s with her eyes on the map the story still waits. 4. Looking away for a second and back goes on at once; by the code E on the map does as well. run2.txt, part map.
- **What it does to the player:** In the first minutes of her first night she does exactly what the goal says and nothing happens. Unlike the look out of the window (still:20), this step has no safety net.
- **Proposed:** host.gd, one more line in the block `if step!=_step:` (569-573): `if "look:"+_eye_on in night.waits_for(): _eye_for = 0.` A look that goes on then counts .6 s after he has begun to ask. It is tied to the thing he asks for, so that the look at the door glass in the last scene is not told a second time. Not tried in the game.

- **Second reader:** It is real. Read: _watch() (host.gd:565-595) tells look:<thing> only at the moment when _eye_for passes .6 s (592). At a new step (569-573) _told, _walked and _yaw are cleared, but not _eye_for. If her eyes are on the map already, the look was told during an earlier step, and nothing is told any more until she looks away and back. The step at night.gd:126 (`look:map|use:map`) has no way out by silence, unlike the window (134) and the last door (297), which have still:20. Run of the first reader (hunt/dead_ends/run2.txt, map): 25 s with her eyes on the map and nothing happens; away and back works at once. This is in the first minutes, and a curious player looks at the only big thing on that wall while he talks. My run with the repair (dead_ends_check/run1.txt, map): eyes never moved, the look counts 3.3 s after the question begins, directly after his sentence.
- **Better repair:**

      game/town/host.gd, func _watch(), in the block `if step!=_step:` behind line 573 (`_yaw = player.rotation.y`), one new line:
      `\t\t_eye_for = 0.`
      A look that goes on is then told once more .6 s after the step has begun. He is not cut off, because night.gd:695 keeps a look that comes before his last word in state.early.
      What could break: steps that also wait for a look, the window (134), the last door (297) and the sheet (329). There the same look now counts at once instead of after 20 or 40 s, which is what they want. At the last door look:door only does something when her light is on (night.gd:1311-1315).
      Test: tools/town/test_look.gd and tools/town/qa/whole.py shut open out --fast for the last door. I did not play the last door myself. wt/fix has the line (_anew()), and its logs of the endings shut and out, which I only read, show 0 fails.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### dead_ends-8 · If Kit's question is asked while she is in the yard and she goes indoors again, the goal says 'Answer Kit.' and there is nothing to answer.

*small, sure 0.95*

- **Where:** (a log of the hunt) (_ahead) and 200 (the question)
- **Seen:** 1. After Owen's red call Kit says 'Well. Nine minutes. Same as the bus. I'd go if I could.' (6.9 s). She walks out into the yard meanwhile. 2. The question is asked out there: 'Who told him to wait there?' or 'I'm on my way.' 3. She goes indoors without answering. The answers are gone, the goal still says 'Answer Kit.', T brings nothing, and neither the key 1 nor 25 s of waiting change anything. 4. Going out again brings the answers back (measured); by the code the pin on the map also goes on. The other way round it works, because _ahead() takes 'there:yard' for an answer but not 'home'. run1.txt, part kit.
- **What it does to the player:** She stands at the desk with an order she cannot carry out, and the trainer is silent. It looks like a hang until she happens to go out or set the pin.
- **Proposed:** night.gd:725: `if what in ["there","home"]: return works.offer!={} and works.offer.place!=state.place`. Not tried in the game.

- **Second reader:** It is real. Read: answers belong to the place where she was asked (works.offer.place), and night.offered is empty anywhere else. _ahead() (night.gd:723-726) goes on when she drives to another place with the question open, but only for events that begin with 'there'. Coming indoors is the event 'home' (story.gd:660), so the offer step stays, and the goal 'Answer Kit.' with it. Run of the first reader (hunt/dead_ends/run1.txt, kit): indoors the goal is 'Answer Kit.', the answers are [], T brings nothing, and outside the answers are back. So she can still get on, hence small. My run with the repair (dead_ends_check/run1.txt, kit): indoors the night goes on at once to 'Put a pin in the school, Bellwether Elementary.' and Kit says 'Pin first. Then take the truck.'
- **Better repair:**

      game/town/night.gd, func _ahead(), line 725.
      Old: `\tif what=="there": return works.offer!={} and works.offer.place!=state.place`
      New: `\tif what in ["there","home"]: return works.offer!={} and works.offer.place!=state.place`
      What could break: a question that was asked indoors, when she comes in again. Its place is the station, so the condition is false and the answers stay. The step that follows (the pin) does not know 'home' and simply begins.
      Test: tools/town/test_story.gd; _too_quick in wt/fix has the case, and wt/fix has this line already.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

### sound-1 · On the last walk the people she lost never answer: their voices are played about 700 metres away and cannot be heard.

*hurts, sure 0.98*

- **Where:** game/town/poles/place.gd:139 (scenes walk_lost_owen, walk_lost_alice, walk_lost_ora, walk_lost_dell; docs/town/night.txt:1178-1192)
- **Seen:** The player has lost somebody and walks home along the poles. The name comes over the radio, the lamp on the pole goes out, and the script lets the lost one answer out of the water beside the road ("Here, hon. Both of us."). _from_the_water() works out that point in the place's own coordinates, for example (97.9, 0.1, -6.5), and hands it to town.mouth(), which wants world coordinates. The place stands at (-700, 0, -100) (place.gd:9, town.gd:226), so the voice stands about 708 m from her. Every other place uses its own mouth() (place.gd:213), which converts the point; this is the only call that does not. Recorded in the running game at saved step 155: "Ora Bell." is in the mix at full level, her answer is there about 47 dB down, some 35 dB below rain and water. The caption is printed, nothing is heard.
- **What it does to the player:** The payoff for losing people, the most frightening moment of the walk home, is mute. With captions she reads a line that nobody speaks; without captions there is only a gap after the name.
- **Proposed:** Line 139: mouth("local",best) instead of town.mouth("local",best). Tested in the running game: the answer is then heard, but only 0.4 to 5 dB above rain and water. So also let everything fall silent for it with the means that exist: at the end of _from_the_water() add `if town.sound: town.sound.only("",1.2)`, and at line 144, when _gone(scene), also `if town.sound: town.sound.back(2.)`. Tested too: Owen and Dell then stand more than 24 dB above what is left.

- **Second reader:** It is real. game/town/poles/place.gd:131-139: road.beside() gives coordinates of the place (air/road.gd:68-71), but line 139 hands them to town.mouth(), which takes world coordinates (town.gd:453-455). Only Place.mouth() converts them (place.gd:213), and every place but the grounds stands at Place.ORIGIN (-700,0,-100). Nothing later puts it right. In the first reader's recording of the joined game she stands at (-604.07,-.37,-101.15) and the voice at (97.87,.12,-6.46), 708 m away. My own measurement, 300 to 3000 Hz against rain and water: Ora -38.6/-39.2 dB, Owen -41.2/-41.8 dB (left/right). Any player who loses one person and still finishes the walk gets there: the lamp goes out, the caption shows, nobody is heard. I ran the repair below in the real game (patched in memory, tree unchanged): voice 7.23 m away, Owen +36.1/+27.9 dB and Ora +30.7/+31.1 dB over the rest, 11 to 13 dB quieter than the trainer who reads the name. The silence is over about 2 s after the answer.
- **Better repair:**

      game/town/poles/place.gd.
      (a) _from_the_water(), line 139, old:
      	town.mouth("local",best)
      new:
      	mouth("local",best)
      	if town.get("sound"): town.sound.only("",1.2)
      (b) heard(), line 144, old:
      	if _gone(scene): town.mouth("local",Vector3.INF)
      new:
      	if _gone(scene):
      		town.mouth("local",Vector3.INF)
      		if town.get("sound"): town.sound.back(2.)
      The first line alone gives only -.5 to +4 dB over rain and water, so the held breath of the storm is needed. The names, her steps and the pole sound are not touched by only(). heard() also runs when the scene is skipped, and leaving or loading ends the silence by itself (hush(), out_there.gd:308). Nothing new is saved. Tests: tools/town/poles/lost.gd (its log line "the local speaks from" must show a point about 7 m from her instead of (798,.1,94)), then python3 tools/town/qa/whole.py out --lose school,motel.

- **Repaired** in game/town/night.gd, story.gd, host.gd, poles/place.gd.

## The shared sound {sound}

### sound-3 · In the truck the engine, the tyres, the rain on the roof, the heater and the radio sound as if they were behind a wall, and only the wipers are loud.

*hurts, sure 0.93*

- **Where:** game/sound/out_there.gd:650-652 together with game/town/host.gd:451 (the sounds: game/town/ride/place.gd:101-107)
- **Seen:** She gets in and drives. host.gd says the cab echoes a little (echo .12). out_there.gd takes any echo of 0 or more for a room with a roof and puts a low-pass at 900 Hz and -9.4 dB on every loop that has no point in space. That is meant for rain heard from inside a house, but in the truck those loops are the cab itself. Recorded: before that filter the cab has -23.6 LUFS standing and -23.3 driving, behind it -34.8 and -34.6; one stroke of the wipers has -24.8. So a wiper slaps 10 dB louder than the whole running truck, and the truck is as quiet as the inside of the school. The builder measured voices "at least 14.6 dB above engine and rain" in his own tool (tools/town/ride/README.md); in the joined game it is 25 dB, so this is not the mix he made.
- **What it does to the player:** Every drive through the flood feels like sitting in a silent box with a ticking wiper: no engine that pulls, no patter on the tin, no hiss of the radio. The drives join all the missions, and they lose their weight and their unease.
- **Proposed:** Line 650: `1. if away and echo>=0. and place!="ride" else 0.` (place is used the same way in line 333). The voice keeps its room echo. From the same recording his voice still stands 13.5 dB above the unfiltered cab in one ear and 17.3 in the other. The only other thing in the truck that depends on it is the knock behind his voice, which then gets the 3.5 dB more it has under the open sky.

- **Second reader:** It is real. host.gd:451 gives the truck echo .12, so out_there.gd:650 treats it as a room behind a roof. All seven loops of ride/place.gd:101-107 are without a place, run through the bus "sky" and get the 900 Hz low pass and the fader .34 (lines 651-652). Recorded in the real game: cab -34.0 LUFS, loudest wiper stroke -25.4, everything above 900 Hz about 20 dB down. The repair of the first reader (cab simply open) must not go in as written. I ran it in the real game: the words in the truck fall to +9.1/+12.8 dB over the cab (12 are asked for), and the knock behind his voice, the central clue, falls from +13 to -1 dB against the cab. The variant below, same run: cab -30.8 LUFS and bright, words +15.9/+19.6 dB, knock +5.3 dB over the cab. Against cab and wipers together the knock stands at -1.2 dB (delivered -4.3, first reader -5.2), so it is heard better than today.
- **Better repair:**

      game/sound/out_there.gd, three places.
      (a) after line 70 (var _shelter := 0.) add:
      var _cab := 0.	# The cab of the truck is no roof between her and its noises.
      (b) frame(), line 650, old:
      	_shelter = lerpf(_shelter,1. if away and echo>=0. else 0.,1.-exp(-dt*5.))
      new:
      	_shelter = lerpf(_shelter,1. if away and echo>=0. and place!="ride" else 0.,1.-exp(-dt*5.))
      	_cab = lerpf(_cab,1. if place=="ride" else 0.,1.-exp(-dt*5.))
      (c) line 652, old:
      	ear._level("sky",lerpf(1.,.34,_shelter))
      new:
      	ear._level("sky",lerpf(lerpf(1.,.45,_cab),.34,_shelter))
      Do not leave out .45: it keeps the words above 12 dB and the knock audible. With _shelter at 0, pipe.gd:316 makes the knock in the truck 1.5 times as loud by itself, which is wanted. _shelter has no other effect in the truck, because the shared rain is "" there. The fader moves in the black. No existing test reads the sky bus. Tests: tools/town/common/test_sound.gd (in_the_truck, rain, on_the_way), then tools/town/ride/hear.gd with python3 tools/town/common/hear.py FOLDER ride for lines and knock. Put the repair named under "missed" in at the same time.

- **Repaired** in out_there.gd.

### sound-6 · Whoever turns the storm down to nothing also silences a telephone that has to be answered.

*small, sure 0.92*

- **Where:** game/sound/out_there.gd:162 (loop), game/town/motel/place.gd:835, game/ui/options.gd:85-86
- **Seen:** She finds the rain too loud and sets "Ambience and music" to 0. Every loop of a place that has a point goes to the bus of the storm, also those that are a telephone or a voice. In room six the telephone rings and the goal says "Answer the telephone." Recorded 1.9 m from the set: -26.3 LUFS with the slider where it is by default, complete silence with the slider at 0. The options say that telephones belong to "Rings and effects". The receiver that mutters in Alice's kitchen and his murmuring behind her door hang on the same slider (house/place.gd:122-123).
- **What it does to the player:** Nobody is stuck, because the goal says what to do. But the ring that should startle her is missing, and nothing draws her to the receiver in the kitchen.
- **Proposed:** Line 162: `var player := _source(at,reach,"sky" if at==Vector3.INF else "room" if path.get_file().get_basename() in ["phone_ring","mutter","murmur"] else "weather")`.

- **Second reader:** It is real. out_there.gd:162 puts every loop with a place on the weather bus, whose fader is the ambience slider. motel/place.gd:835 is the only telephone that rings as a loop; the call box and the desk use strike() on the room bus. In room six, 1.92 m from it: -21.1 LUFS at the loudest with the usual settings, and with ambience 0 digital silence (-120.7), nothing in print, while the goal "Answer the telephone." stands. The options say that telephones belong to the other slider. It needs a player who has pulled ambience to 0 or close to it, and the goal line still leads her to the phone, so she is not stuck. With the repair, run at ambience 0: -20.1 LUFS.
- **Better repair:**

      game/sound/out_there.gd, loop(), line 162, old:
      	var player := _source(at,reach,"sky" if at==Vector3.INF else "weather")
      new:
      	# A telephone is no weather: it hangs on the slider for telephones and things she touches.
      	var player := _source(at,reach,"sky" if at==Vector3.INF else "room" if path.get_file()=="phone_ring.ogg" else "weather")
      With the usual settings it is 1.7 dB louder and no longer ducked; nobody speaks while it rings. Do not move mutter and murmur in the house the same way: they would lose the ducking and stand almost 7 dB louder against Alice at her door. only() still works on it, because that goes by the handle. Tests: tools/town/common/test_sound.gd (near, silence), python3 tools/town/qa/whole.py open.

- **Repaired** in out_there.gd.

### sound-8 · If she tries the radio in the sheriff's office, it falls silent for good a few seconds later.

*small, sure 0.93*

- **Where:** game/town/cells/place.gd:448 and game/sound/out_there.gd:188 (the radio itself: cells/place.gd:106)
- **Seen:** In the office a radio hisses quietly, a loop of 21 seconds. She uses it. The code plays the same file once more as a single sound, at the spot where she stands. shot() switches "loop" off on the shared recording, and with that also for the radio on its shelf. Seen in the running game: loop was true before and false after, and at the end of its current round the radio stopped and did not start again.
- **What it does to the player:** For up to 21 seconds the hiss hangs in the air where she stood instead of coming from the set, and then the office loses this sound for the rest of the visit. Small, but it feels broken.
- **Proposed:** out_there.gd:188: `if "loop" in stream and stream.loop: stream = stream.duplicate(); stream.loop = false`, which cures it for every place. And in cells/place.gd:448 play it at the radio, Vector3(-.3,.9,-3.5), instead of here()+Vector3.UP.

- **Second reader:** It is real. cells/place.gd:106 runs radio_idle as a loop, and 448 plays the same recording once when she uses the radio. out_there.gd:188 then sets stream.loop = false on the shared, cached resource, so the running loop ends at its next end. Recorded in the real game: loop true before, false after she has tried it, playing false at its next end (21 s long). A scan of all places: this is the only recording used both ways. It comes back when she leaves and returns. A quiet hiss in the corner (-14 dB, reach 5 m) that stops: hardly anybody will miss it, but it is wrong. With the repair: after she has tried it and past its end, loop true and playing true.
- **Better repair:**

      game/sound/out_there.gd, shot(), line 188, old:
      	if "loop" in stream and stream.loop: stream.loop = false
      new:
      	if "loop" in stream and stream.loop:
      		stream = stream.duplicate()	# The same recording may be running as a loop.
      		stream.loop = false
      This alone cures it. In addition game/town/cells/place.gd:448, so that the sound comes out of the radio and not from above her head, old:
      		"box","radio": play("radio_idle" if what=="radio" else "stub_hand",here()+Vector3.UP,-10.)
      new:
      		"box","radio": play("radio_idle" if what=="radio" else "stub_hand",Vector3(-.3,.9,-3.5) if what=="radio" else here()+Vector3.UP,-10.)
      The copy shares the sound data and goes with its player. Test: tools/town/common/test_sound.gd (near, brackets), python3 tools/town/qa/whole.py open.

- **Repaired** in out_there.gd, so the radio goes on. Where the hiss is heard is still to do in cells/place.gd.

## The two downloads and the small update {package}

### windows-1 · When the game crashes, freezes or gets stuck on the player's PC, it leaves no usable trace, and no text says where to look or what to send.

*hurts, sure 0.93*

- **Where:** The delivered HighWaterHotline.exe; game/project.godot [application] (run/flush_stdout_on_print not set); tools/package.py (--export-release); docs/town/PLAY.txt:56-63; tools/town/qa/start_pack.sh:49
- **Seen:** 1. The picture freezes, the window vanishes, or a step of the story does not go on. 2. Somebody wants to send something. PLAY.txt, the title, the credits and the chat message name no folder. The log is in %APPDATA%\Godot\app_userdata\High Water Hotline\logs, which Explorer hides and which carries the engine's name. 3. After a hard end the log is empty. I measured this under Wine with the delivered exe file (byte for byte the engine's release template, sha256 d34d36f3...) and a tiny pack of my own: godot.log had 0 bytes. With run/flush_stdout_on_print=true in override.cfg every line was there. The words of the engine's crash handler are only in the debug template, not in this exe. 4. Faults in scripts are never written at all. Five typical ones (call on null, property of null, wrong index, missing key, freed object) gave no line in the release engine, which just goes on. The debug engine named file and line for all five. So the search for "ERROR:" in start_pack.sh:49 cannot see script faults in the finished program either.
- **What it does to the player:** Whoever gets it is the first to run the night on a real Windows with a real graphics card (docs/town/QA.md:390). Whatever goes wrong only there cannot be traced. All that can be reported is "it stopped".
- **Proposed:** 1. Next small update: give update.py --setting "[application] run/flush_stdout_on_print=true" (the setting works from override.cfg, tried), and put the same line under [application] in project.godot. 2. For test versions, ship the engine's windows_debug_x86_64.exe under the name HighWaterHotline.exe (34 MB compressed, the pack stays), or use --export-debug in package.py. I tried this only with the Linux debug engine and my tiny pack. It writes script faults with file and line, has a crash handler, and switches on the check for a missing goal in host.gd:412. 3. PLAY.txt after line 63: "If something goes wrong: before you start the game again, press the Windows key and R, type %APPDATA%\Godot\app_userdata, press Enter and open the folder High Water Hotline. Send the folder logs and the files that end in .hwh."

- **Second reader:** It is real. True for a crash, a freeze and a fault in a script. Not quite true for a night that is stuck.  Crash or freeze: the delivered HighWaterHotline.exe is byte for byte the release template (sha256 d34d36f3...), and game/project.godot:2-9 does not set run/flush_stdout_on_print. I ran a tiny project of my own with the Linux release engine of the same version and killed it after 5 seconds, as the Task Manager does: its log has 0 bytes. The line that names the graphics card is printed the same way, so it would be lost too. With the setting in override.cfg, everything printed until then is in the log.  Faults in scripts: five deliberate ones left no line in the release engine; the function simply goes on with null.  Two corrections: (1) push_error, push_warning and the engine's own errors are written at once even in the delivered program, together with everything printed before them. (2) A stuck night does leave a trace. Closing the window saves it (game/main.gd:1160 and 1167-1174, _save at 989) to town_auto.hwh, with the list, the step and the history with clock times (game/town/story.gd:865 and 926).  But nobody tells him. docs/town/PLAY.txt:61 says only "All saves stay on this computer", and no text in the game or on the page names a folder (searched for appdata, app_userdata, get_user_data_dir, shell_open).
- **Better repair:**

      1. game/project.godot, new line after line 9 (run/main_scene=...):
      run/flush_stdout_on_print=true
      and before [display]:
      [debug]
      settings/gdscript/always_track_call_stacks=true
      The second makes the release engine add script file and line to every engine error and warning (tried; no cost in a loop of 51 ms). Script faults stay silent even so.
      
      2. For the small update, the same two as arguments of tools/town/qa/update.py:
      --setting "[application] run/flush_stdout_on_print=true" --setting "[debug] settings/gdscript/always_track_call_stacks=true"
      By reading: the tool compares the settings and stops by itself if they are forgotten.
      
      3. docs/town/PLAY.txt, new paragraph after line 63:
      If something goes wrong: close the window first. That saves the night
      exactly as it stands, also when it is stuck. Then press the Windows key
      and R, type %APPDATA%\Godot\app_userdata and press Enter. Open the
      folder High Water Hotline and send the folder logs and all files that end
      in .hwh. The logs of the last five starts are kept.
      
      4. The same paragraph can go into the chat today; it needs no new version. (With the delivered program the log is only complete after a normal end; the saves are always useful.)
      
      Not needed: a print for every story step, because the save holds list and step.
      Not advisable: sending him the debug engine as the normal version. It stops a function at the first fault where the release engine goes on, and it took 63 instead of 51 ms in the same loop. tools/town/qa/whole.py --pack already plays the pack with the debug engine, so faults that do not depend on his PC are seen there.
      
      What else could break: nothing in the game reads these settings. package.py:57 looks only at run/main_scene, config/version and [hotline]; package_audit.py compares PLAY.txt with the one of the same revision. tools/town/qa/start_pack.sh GAME.zip UPDATE.zip shows that the program still starts with them and reports no error.

### windows-2 · JOIN.bat does not find the second part in five natural layouts, among them the one that comes from unzipping both "into the same folder", and its message names neither the file nor the place.

*hurts, sure 0.9*

- **Where:** JOIN.bat lines 7, 8 and 21 in part 1 (made by (a log of the hunt) and 34-35)
- **Seen:** 1. He unpacks part 1 and opens the folder HighWaterHotline with JOIN.bat in it. 2. The chat said "Unzip both into the same folder", so he unpacks part 2 there or drags its folder there. That makes HighWaterHotline\HighWaterHotline\HighWaterHotline.pck.part2. 3. JOIN.bat says: "Download 2 of 2 was not found. Unzip all two next to each other, then start JOIN.bat again." The part is there, one folder deeper. I measured this with the delivered script under Wine (only the size number made small; log hunt/windows/wine/try2_delivered.log). It ends with exit 1 in five layouts: part 2 unpacked where JOIN.bat lies; the same with "Extract all"; part 1 by "Extract all" and the folder of part 2 dragged out; the reverse; the file of part 2 alone beside the folder of part 1. Part 2 is found only if both parts lie in one folder, or both were unpacked side by side with "Extract all".
- **What it does to the player:** The message tells him to do what he has just done, and it says "next to each other" where the chat said "same folder". He cannot play until he guesses that one file has to move, or unpacks everything again another way.
- **Proposed:** split6.py:34-35, search more places: `for %%D in (. HighWaterHotline .. ..\.. ..\..\HighWaterHotline) do if exist "%%D\HighWaterHotline.pck.part2" set "PART2=%%D\HighWaterHotline.pck.part2"` and `for /d %%D in (* ..\* ..\..\*) do if exist "%%D\HighWaterHotline\HighWaterHotline.pck.part2" set "PART2=%%D\HighWaterHotline\HighWaterHotline.pck.part2"`. split6.py:24, new text: "The file HighWaterHotline.pck.part2 is missing. It is in HighWaterHotline-Windows-part-2.zip. Unzip that download and move the file into this folder:" and below it "%~dp0". The whole repaired script joins in all five layouts under Wine: JOIN_repaired.txt

- **Second reader:** It is real. I ran the JOIN.bat of the delivered download under Wine, with small files, in 18 layouts. The two most natural ones work: "Extract all" for both (each gets its own new folder), and both into one common folder.  Five end with exit 1 and no data file: - part 2 unzipped into the folder in which JOIN.bat lies, without a folder of its own - the same with "Extract all" - the folder of part 2 dragged out of the one that Windows made - the folder of part 1 dragged out - the file of part 2 alone beside the folder of part 1 Reason: split6.py:34-35 looks only beside JOIN.bat and in ..\..\*\HighWaterHotline.  The title is too hard in one point: "into the same folder" fails only if he takes the folder in which JOIN.bat lies. But the chat message with the download says exactly "Unzip both into the same folder", so this is near. The message of JOIN.bat (split6.py:24, "Unzip all two next to each other") does lead to a layout that works, but names neither the file nor the place. The chat shows that he has played older versions that also came with a JOIN.bat, so it is a stumbling block and not a wall.  The first reader's repair (JOIN_repaired.txt) would bring a new fault. It takes the last second part that it finds and does not look at its length. The older Extended download uses the same folder and file names (its part 2 has 323,049,363 bytes). With such a leftover in Downloads and the new game on the Desktop, the delivered JOIN.bat works and the repaired one ends with "fetch both again" (tried).
- **Better repair:**

      The delivered download cannot be changed any more. One sentence in the chat covers all five cases: "If JOIN.bat does not find the second part, move the file HighWaterHotline.pck.part2 into the folder in which JOIN.bat lies."
      
      For the next full download: wine/split7.py takes the place of town/lead/halves/split6.py, same arguments. diff -u of the two is the whole change; it also holds the repairs of findings 3, 6 and 7. It changes the .bat text at lines 12, 24 and 28-29, adds the part :look after line 22, replaces lines 33-37 (find) and fills the new places in lines 50-52. For the delivered pack it would write:
      
      @echo off
      rem Puts the parts of the game data together. Run it once, then start HighWaterHotline.exe.
      setlocal
      cd /d "%~dp0"
      for %%F in ("HighWaterHotline.pck") do if "%%~zF"=="936363868" goto ready
      if not exist "HighWaterHotline.pck.part1" for %%F in ("HighWaterHotline.pck") do if "%%~zF"=="444108273" ren "HighWaterHotline.pck" "HighWaterHotline.pck.part1"
      set "MISSING=1"
      for %%F in ("HighWaterHotline.pck.part1") do if not "%%~zF"=="444108273" goto missing
      set "PART2="
      for %%D in (. HighWaterHotline .. ..\.. ..\..\HighWaterHotline) do call :look "%%D"
      for /d %%D in (* ..\* ..\..\*) do call :look "%%D\HighWaterHotline"
      set "MISSING=2"
      if not defined PART2 goto missing
      echo Joining the game data. This takes a moment.
      copy /b /y "HighWaterHotline.pck.part1"+"%PART2%" "HighWaterHotline.pck" >nul
      for %%F in ("HighWaterHotline.pck") do if not "%%~zF"=="936363868" goto broken
      del "HighWaterHotline.pck.part1"
      del "%PART2%"
      :ready
      echo Done. Now start HighWaterHotline.exe in this folder.
      if not "%~1"=="quiet" pause
      exit /b 0
      :look
      for %%F in ("%~1\HighWaterHotline.pck.part2") do if "%%~zF"=="492255595" set "PART2=%~1\HighWaterHotline.pck.part2"
      goto :eof
      :missing
      echo Download %MISSING% of 2 is not here, or it is not complete.
      echo Unzip both downloads first ("Extract all"), then start JOIN.bat again in the unzipped folder.
      echo If they are unzipped, move the file HighWaterHotline.pck.part%MISSING% into the folder in which JOIN.bat lies.
      if not "%~1"=="quiet" pause
      exit /b 1
      :broken
      if exist "HighWaterHotline.pck" del "HighWaterHotline.pck"
      echo The parts could not be put together. They are still here, nothing has to be unzipped again.
      echo Make 1000 MB of room on this drive, or move this folder to another drive, and start JOIN.bat again.
      if not "%~1"=="quiet" pause
      exit /b 2
      
      The three numbers are size, cuts[0] and cuts[1] of split6.py:41-45.
      
      Tried under Wine in the same 18 layouts: the data file is right in 12, among them all five from above; in 5 a part is really missing, incomplete or old, and the message names it; with a full drive both parts stay. The test is wine/all.sh in the same folder (KINDS=mine); test_join6.sh covers three of the layouts with the real files.
      
      What else could break: Wine is not Windows. The search stays inside the program's own folder and its neighbours, as before. For three parts I have only read the script that it writes, not run it.

- **Repaired** in tools/town/qa/update.py and parts.py.

### windows-3 · Whoever starts the program before JOIN.bat gets a programmer's message that leads away from JOIN.bat, and if he follows it, JOIN.bat says "Done." over half a data file.

*hurts, sure 0.9*

- **Where:** HighWaterHotline.exe without its data; JOIN.bat line 5 (split6.py:12); the exe is written into the zip at split6.py:63
- **Seen:** 1. He unpacks and double-clicks what looks like the game. 2. A box says: "Couldn't load project data at path ... Is the .pck file missing? If you've renamed the executable, the associated .pck file should also be renamed to match the executable's name (without the extension)." It does not mention JOIN.bat. I photographed this with the delivered exe file under Wine: message_boxes.png. 3. In the folder lies HighWaterHotline.pck.part1, so he renames it to HighWaterHotline.pck. With a cut-off pack the next box says: "HighWaterHotline.pck was found in the current working directory. To be able to load a project from the CWD, use the `disable_path_overrides=no` SCons option when compiling Godot." 4. Now he starts JOIN.bat. Line 5 sees a .pck and no .part1 and jumps to the end without looking at the size: "Done. Now start HighWaterHotline.exe in this folder." (measured: 3000 of 8000 bytes, exit 0). The program shows the same box again.
- **What it does to the player:** Whoever overlooks one step of the instructions is sent the wrong way by the program itself. After the renaming the game cannot be started and JOIN.bat claims that all is well. Only undoing the renaming or unpacking part 1 again helps, and no text says so.
- **Proposed:** split6.py:12 becomes `for %%F in ("HighWaterHotline.pck") do if "%%~zF"=="@SIZE@" goto ready`, with a clear text for a missing part 1. split6.py:63: write the program into the zip as HighWaterHotline.exe.part. After `:ready` add `if exist "HighWaterHotline.exe.part" move /y "HighWaterHotline.exe.part" "HighWaterHotline.exe" >nul`. Then nothing can be started too early. Both are in JOIN_repaired.txt and tried under Wine.

- **Second reader:** It is real. Both halves are true.  The message is in the delivered program: "Couldn't load project data at path ... Is the .pck file missing? If you've renamed the executable, the associated .pck file should also be renamed to match the executable's name". Nothing in it points to JOIN.bat.  If he then renames HighWaterHotline.pck.part1 to HighWaterHotline.pck, the delivered JOIN.bat says "Done. Now start HighWaterHotline.exe in this folder." over 47,665 of 100,000 bytes (tried under Wine with small files, exit 0). Reason: split6.py:12 takes any HighWaterHotline.pck without a part1 beside it for the finished one.  Small, because it takes two wrong steps, and the chat, PLAY.txt line 4 and the name JOIN.bat all say the right one. The first step alone costs one message box.
- **Better repair:**

      Covered by the JOIN.bat of finding 2. These lines take the place of line 12 of split6.py (shown with the numbers of the delivered pack; the script has @SIZE@ and @FIRST@):
      for %%F in ("HighWaterHotline.pck") do if "%%~zF"=="936363868" goto ready
      if not exist "HighWaterHotline.pck.part1" for %%F in ("HighWaterHotline.pck") do if "%%~zF"=="444108273" ren "HighWaterHotline.pck" "HighWaterHotline.pck.part1"
      
      Tried under Wine: the renamed half gets its name back, both parts are joined and the data file is right. A second start after a finished joining still says Done. A complete data file of an older game in the same folder is replaced by the new one.
      
      The engine's message cannot be changed without building the engine. I advise against the first reader's idea of sending the program as .exe.part and letting the .bat rename it: a batch file that produces an .exe is something virus scanners look for, that cannot be tried here, and it would save one message box.

- **Repaired** in tools/town/qa/update.py and parts.py.

### windows-5 · The small update that is to bring the repairs does nothing, and says nothing, if Windows unpacks it the usual way (it has not been sent yet).

*hurts, sure 0.8*

- **Where:** tools/town/qa/update.py:52-55 (UPDATE.txt) and 203-205 (contents of the zip); HighWaterHotline-Update-e51ba32.zip
- **Seen:** This is not in the two delivered files, but it is the way their repairs are to reach him. 1. He takes "Extract all", as with every zip. Windows makes a new folder HighWaterHotline-Update-e51ba32 and in it HighWaterHotline with update.pck, update.gd, override.cfg and UPDATE.txt. 2. He starts the game from its old place. The program reads override.cfg only beside itself, so the old version runs. 3. Nothing says so. The delivered 0593503 shows no version anywhere (its game/ui/menu.gd has no such line; that came with e51ba32). The instruction to unpack "into the same place" is inside the zip, so he reads it only afterwards, if at all.
- **What it does to the player:** He plays the old version, meets the repaired faults again and reports them once more. The whole round of repairs seems to have failed.
- **Proposed:** Put an UPDATE.bat into the zip beside the four files. It looks nearby for the HighWaterHotline.pck of 936363868 bytes and copies the four files beside it. If it finds none, it says which files to move where. A finished script is in UPDATE_proposed.txt. I tried it under Wine in five layouts, also with older games beside it. In UPDATE.txt and in the chat: "Unzip, then start UPDATE.bat once. Credits then shows the version."

- **Second reader:** It is real. The files lie in a folder HighWaterHotline inside the zip (tools/town/qa/update.py:203-205). "Extract all" turns that into Downloads\HighWaterHotline-Update-e51ba32\HighWaterHotline\. The engine reads override.cfg only beside its own exe, so the game starts as before. Nothing says so: the delivered version shows no version number (git show 0593503:game/ui/menu.gd), so nobody would notice that the repairs are not there.  UPDATE.txt does say "into the same place where you unpacked the game" (update.py:52). Whoever chooses that folder by hand gets it right, and tools/town/qa/start_pack.sh:18 tries only this case.  The first reader's UPDATE.bat (UPDATE_proposed.txt), tried under Wine in 8 layouts, says Done in two although something is left out. Unzipped over the folder of an older game, the right game beside it gets nothing. Of two copies of the right game only one gets the update. By reading: it also says Done when the copying fails because the game is running and an earlier update already lies there.
- **Better repair:**

      tools/town/qa/update.py; ready as wine/update7.py, and diff -u of the two is the whole change.
      
      (a) New constant BAT = r'''...''' before line 68, with this text:
      @echo off
      rem Lays this update beside the game. Start it once, from wherever it has been unzipped.
      setlocal
      cd /d "%~dp0"
      if not exist "update.pck" goto unzip
      set "GAME="
      set "WRONG="
      for %%D in (. .. ..\.. ..\HighWaterHotline ..\..\HighWaterHotline) do call :lay "%%D"
      for /d %%D in (* ..\* ..\..\*) do call :lay "%%D\HighWaterHotline"
      if not defined GAME goto missing
      if defined WRONG goto broken
      echo Done. Start HighWaterHotline.exe as always. "Credits" on the title now shows version @VERSION@.
      if not "%~1"=="quiet" pause
      exit /b 0
      :lay
      @CHECKS@
      goto :eof
      :found
      set "GAME=%~1"
      for %%F in (update.pck update.gd override.cfg UPDATE.txt) do copy /y "%%F" "%~1\%%F" >nul 2>nul
      for %%F in ("%~1\update.pck") do if not "%%~zF"=="@LENGTH@" set "WRONG=1"
      goto :eof
      :unzip
      echo Unzip the whole download first ("Extract all"), then start UPDATE.bat again in the unzipped folder.
      if not "%~1"=="quiet" pause
      exit /b 1
      :missing
      echo The game that this update belongs to was not found near it. Copy update.pck, update.gd,
      echo override.cfg and UPDATE.txt into the folder in which HighWaterHotline.exe lies.
      if not "%~1"=="quiet" pause
      exit /b 1
      :broken
      echo The update could not be written beside the game. Close the game, then start UPDATE.bat again.
      if not "%~1"=="quiet" pause
      exit /b 2
      
      (b) Two new lines after line 201:
              checks = "\n".join(f'for %%F in ("%~1\\{FOLDER}.pck") do if "%%~zF"=="{n}" goto found' for n in delivered["sizes"])
              (folder / "UPDATE.bat").write_text(BAT.replace("@CHECKS@", checks).replace("@LENGTH@", str((folder / "update.pck").stat().st_size)).replace("@VERSION@", version), newline="\r\n")
      
      (c) Line 204: add "UPDATE.bat" to the tuple.
      
      (d) TEXT, lines 52-58 become:
      1. Unzip this download near the game, for example in Downloads as well.
      2. Start UPDATE.bat once. It finds the game and lays these files beside
         HighWaterHotline.exe:
      
             update.pck   update.gd   override.cfg   UPDATE.txt
      
      3. Start HighWaterHotline.exe as always.
      
      It knows the game by the length of its data file, so older games are left alone, and every copy of the right one gets the update. Tried under Wine in the same 8 layouts with small files (wine/upd.sh, upd2.log): the right copies get all four files, an older game gets nothing, and without a game near or started inside the zip it says what to do. I have not run the changed tool itself on the real packs, only compared the .bat that its text gives with the one I tried.
      
      What else could break: start_pack.sh unzips the update over the game as before; UPDATE.bat then only lies beside it (tried as a layout). The length check in update.gd stays as a second lock. If the game has been moved far away, for example to another drive, he has to copy the four files himself, and the message says so.

- **Repaired** in tools/town/qa/update.py and parts.py.

### windows-6 · When joining fails, JOIN.bat gives the same advice for every cause: unzip both downloads again, although after a full disk both parts are still there.

*small, sure 0.9*

- **Where:** JOIN.bat lines 12-13 and 24-26 (split6.py:16-17 and 27-29)
- **Seen:** 1. JOIN.bat needs another 936 MB while both parts still lie in the folder. Without that room `copy` fails. Measured with the delivered script on a tiny drive: "The game data is incomplete. Check for 1000 MB of free space, then unzip all two downloads again.", exit 2, both parts untouched. 2. If part 1 is missing, the same text comes after "File not found." (measured). 3. By reading, the same happens in a folder that may not be written to, or when a virus scanner holds a file: every failure of `copy` ends at line 13.
- **What it does to the player:** He unzips 1 GB again, or downloads 779 MB again if he has deleted the zips, although only room was missing. If a part is missing, he looks for room that he already has.
- **Proposed:** split6.py:29, new text: "The two parts could not be put together. They are still here, nothing has to be unzipped again. Make 1000 MB of room on this drive, or move this folder to another one, and start JOIN.bat again. If that does not help, one of the downloads is damaged: fetch both again." Before `copy` add: `if not exist "HighWaterHotline.pck.part1" goto missing` with the name of that file and its zip. Both are in JOIN_repaired.txt and tried under Wine.

- **Second reader:** It is real. Tried under Wine on a tiny drive of my own without room: the copy fails, exit 2, both parts are still there, and the delivered JOIN.bat says "The game data is incomplete. Check for 1000 MB of free space, then unzip all two downloads again." (split6.py:28-29). The same words come when part 1 is gone, when part 2 is not complete and when an older part 2 lies there.  Small: the free space is named first, so whoever follows the sentence in its order gets there. Only the second half is wrong, and it costs him the time to unzip 1 GB again.
- **Better repair:**

      Covered by the JOIN.bat of finding 2. Lines 28-29 of split6.py become:
      if exist "HighWaterHotline.pck" del "HighWaterHotline.pck"
      echo The parts could not be put together. They are still here, nothing has to be unzipped again.
      echo Make @ROOM@ MB of room on this drive, or move this folder to another drive, and start JOIN.bat again.
      
      The lengths of both parts are compared before the copying. A missing, incomplete or old part therefore gets its own message with its file name, and this one is left for a copy that has failed.
      
      Tried under Wine: part 1 gone, part 2 gone, part 2 cut short and an older part 2 end with exit 1 and the name of the part. The full drive ends with exit 2, with both parts still there.

- **Repaired** in tools/town/qa/update.py and parts.py.

### windows-7 · PLAY.txt, the only instruction that stays with the game, leaves out what a Windows user meets first: the blue warning, the room it needs and which Windows it needs.

*small, sure 0.75*

- **Where:** docs/town/PLAY.txt:4-7; replacement text in split6.py:48-49; HighWaterHotline-Windows-part-2.zip
- **Seen:** 1. The exe is not signed (security directory 0,0 in the delivered file), and a .bat like this carries no signature either. Windows marks files from the web, and "Extract all" passes the mark on. So JOIN.bat, and perhaps the program too, can first meet "Windows protected your PC", where only "Don't run" is in plain sight. That is known Windows behaviour; I could not measure it here. 2. PLAY.txt does not mention it. The advice "More info", then "Run anyway" stood only in the chat. 3. It does not say how much room is needed: 779 MB of zips, 1046 MB unpacked and another 936 MB while joining, together about 2.8 GB. It names no Windows version, but it does talk about Linux in the Windows download. 4. The second zip holds one bare file and not a word of text.
- **What it does to the player:** Whoever gets the two files without the chat, or unpacks them again in a month, stops at the blue window or runs out of room without having been told.
- **Proposed:** Text at split6.py:48-49 for the Windows download: "For 64 bit Windows 10 or 11. You need 3 GB of free space while you unpack, 1 GB afterwards. If Windows shows a blue window, choose More info, then Run anyway: the game is not signed." Leave out the sentence about Linux there. Put a READ ME.txt with the same three steps into the zip of part 2.

- **Second reader:** It is real. The PLAY.txt in the delivered zip has no word about the blue window, about free space or about which Windows. The word Windows stands there only in the part about the touchpad (searched for windows, MB, GB, free space).  The program is not signed, so Windows can be expected to show the blue window at the first start of a downloaded copy; that cannot be tried here. The need for space is 779 MB for the two zips, 1,046 MB unpacked and 936 MB more while joining, about 2.8 GB together. JOIN.bat names its 1000 MB only after it has failed.  Small: the chat message of 04:34Z names the blue window and both buttons, and he has started older unsigned versions before. The page matters when the chat is not at hand.
- **Better repair:**

      Covered by split7.py (see finding 2). In split6.py, old (lines 38-39) goes on to the end of its paragraph:
      Extract the entire archive and keep the executable and
      HighWaterHotline.pck in the same directory. Run HighWaterHotline.exe. Linux may
      need execute permission. No engine, account, network connection or
      microphone is required.
      
      and new (lines 48-49) becomes, with both='both' if parts==2 else 'all of them' in the line before:
      This download comes in {word} parts. Unzip {both}, then start JOIN.bat in
      this folder once. It puts the game data together, for which it needs another
      {math.ceil(size/1e8)/10:.1f} GB of free space for a moment. Then run HighWaterHotline.exe.
      
      If Windows shows a blue window ("Windows protected your PC"), choose More
      info, then Run anyway: this private build is not signed. The game is made
      for Windows 10 and 11, 64 bit. No engine, account, network connection or
      microphone is required.
      
      Tried with the present docs/town/PLAY.txt: the page comes out right. The number will be 1.0 GB for the real pack. The assertion in line 61 stops the script if the page has changed meanwhile.
      
      He reads PLAY.txt only after unzipping, so the whole need belongs in the chat message: "You need 3 GB of free space until the two zips are deleted."
      
      Windows 10 and 11 is what the makers of the engine name for this version as far as I know; I could not look it up or try it here.

## The kitchen knife and the fire axe {scenes}

Four readers played both scenes with real keys and clicks before anybody else saw them, each through one lens (words, dead ends, sound, cost); others tried to refute what they had found. This is what they found and what was done about it. All of it is in the commit that brings the two things; the checks are in `tools/town/house/knife.gd` and `tools/town/school/axe.gd`.

### What was wrong

- **At Alice's door a click on the name "Lay the knife down" was a stab, and three of them lost her.** Her door is called that only when a press does it, and until she has taken the knife up again there no click is a blow.
- **On a controller A could only strike**: with the axe in the hand there was no knocking at Owen's door, and the card never went under it. A takes hold of what stands under the cross, RB strikes.
- **In the kitchen the goal ordered "Lay the knife down."** while she needed the knife for the tablet. It says so only upstairs.
- **The drawer opened before the stair and the handle**, so the house was not heard in the order of the red call. It opens after the handle.
- **"You won't need that." was never said to whoever walked straight to the axe**, because the roll call was still running. He waits for the first silence.
- **Whoever clicked on after the third blow had Owen in her arms half a second later** and had never seen what was behind the door. For 2.4 seconds no key does anything there.
- **With him in both arms she could take the axe, and it vanished.** Nobody can take it then.
- **A mistake made while the pocket recorder ran had no consequence for up to 38 seconds**, and no goal stood there. The recorder stops when somebody is lost and when she dies.
- **After a load Alice said "Put it down. Where I can hear it." twice.** What she was just saying goes on from the save, once.
- **"Lay the knife down" stood there for almost six seconds while no key did anything.** The name comes when she has finished; a key pressed before that is remembered.
- **A save in the black after a load put the knife from her hand on the breadboard.** Only a farewell does that.

### Small things

- Alice asked "What have you got in your other hand?" twice in full. The second time it is "Put it down. Where I can hear it."
- After the boots have been told the knife could still be taken from the board. Nobody can take it any more.
- Of the four seconds in which nobody breathes behind her door one heard half a second, because he spoke at once. He waits two and a half.
- After the third stab the voices behind the door came back for a second although she was lost.
- The rush of air came before the axe did. It begins with the way down.
- The first blow at Owen's door silenced everybody except Owen's own voice in the pocket recorder.
- After a load the little door went on falling into the water while it stood in its frame. Every sound that has begun in a place ends with a load (`out_there.gd`, `cut()`).
- Taking the axe up again at the kitchen door made no sound (`axe_up`), nor did the little hammer on its chain (`pane`).
- The knife was taken from the breadboard and from the landing with the sound of a drawer full of others (`knife_lift`).
- Quick keys piled up sounds: eight in a second at the breadboard, pane and axe on top of each other.
- Between 1.0 and 1.7 metres the little door had its name, and a blow met only air. What has its name under the cross is struck from as far as that.
- With the hands switched off in the options the axe could be taken and was of no use. Whoever has not begun with it leaves it where it hangs.
- The chair that answers the drawer and the drawer itself were not printed for whoever cannot hear them.
- The pad in Kit's kitchen said "Biscuit." although she had come through the door. It says "Three blows."
- When the curtain in the parlor opened, the picture stood still for a fifth of a second (measured without a graphics card): the second light of the house was loaded in that moment. The house has it at hand from the start, as the motel does.
- PLAY.txt said "While you carry something, F puts it down.", which is not true for the iron, the knife and the axe.
- Whoever had cut the tablet, laid the knife on the landing and then took hold of the yellow bottle had lost the half and could not take the knife up again. The half stays a half, whichever bottle she takes hold of.
- With quick hands the knife hung in the air a metre beside the breadboard, because the drawer it came from was still sliding.
- With the kitchen telephone at her ear the flashlight and the knife both stayed in the picture. Both hands go down.
- With the hands switched off after the first blow the little door fell to a key while the axe lay at the other end of the school.
- "Drawing" stood before the little door before any drawing lay there.
- Whoever drove out to West Bench once more after bringing her home was told to take Alice to the truck.
- A stab at Alice's door that was saved before he had said what it costs was forgotten with the load. It stands in the save (`struck`).
- Key R after somebody was lost started the pocket recorder again, and the black waited for it. In the ninth minute it does not start.
- "You won't need that." came right behind the last child of the roll call. He waits for .8 s of silence.
- Whoever loaded out of the black after losing Owen still heard the spark for three seconds. Only the sound of her own death rings out (`out_there.gd`, `cut()`).
- With "Camera movement" at 0 a blow was as wide as ever. It is half as wide.
- The yellow bottle taken while the edge came down turned into half a white tablet. Both hands are on the board until the cut is done.
- On the way from the kitchen door to the truck the flashlight came back into her left hand although she still had Owen in both arms. It stays on her belt, or over her shoulder, until he sits.

### What it costs

- **The first step into the dark school stopped the picture**, once on every computer: the water shows the place a second time, that picture needs 15 graphics programs of its own, and it is switched on only where the water comes into sight. `game/town/warm.gd` lends every such picture an eye on the way in. In the delivered game the count is 15, now it is 0.
- **The jail and the way home along the poles did the same in small.** In the jail it was 13: the river's picture, Dell's soaked coat, which had never been shown and so was drawn in the middle of the world, and everything that is seen while she has her back to a lamp, because the renderer leaves out a lamp that is not in the picture. Along the poles it was 2, ferns and grass, which are left out from 34 metres on and so were never drawn from up there. `warm.gd` now draws every place with and without its own lamps, tells the renderer where a hidden thing stands, and lets it draw small things from any distance. All nine places count 0 on their first look. Stage `warm` asks for each of these; `tools/town/qa/first_look.sh PLACE` counts the programs, but only with Mesa and a display.
- The water drew her arms, the flashlight and the axe a second time and threw them away again, 243,935 triangles in every frame. Its eye no longer sees that layer.
- Left as it is: Alice's house is over three of the four guidelines of `tools/town/qa/places.py` (48 MB of files where 45 are meant, up to 189,939 triangles with the curtain open where 160,000 are meant, 207 MB on the graphics card where 60 are meant, 225 while both lights are there). The school has 91 to 109 MB on the card and up to 177,830 triangles. All of it was measured without a graphics card. Nobody has seen either house on a slow one yet.
- No memory is lost: five visits one after the other end where the first one ended. A blow costs 1 to 3 ms on this machine.

## What the second readers found besides

### goals_a

Nothing worse than findings 1 to 7. Two smaller things that are not in HUNT.md yet, and one that is and that I can confirm.

(1) Room six, Ora in the doorway (game/town/motel/place.gd:959-968). Goal "Take Ora across to the truck.", she stands in the only way out and does not move as long as she is anywhere in the picture. One cup is heard at the bed after 5 s, then never again; T only knocks. Measured: 24 s without any change; walking past her on either side ends at her body. It resolves about 2 s after the player looks away. Small. Repair: line 963 `if _t>5. and _step==0:` -> `if _t>5.+7.*_step:` and line 964 `_step = 1` -> `_step += 1`, so the bed is heard again every 7 s until she turns round. Tried in the game: heard again and again, _go() resets _step, the robot finishes the motel without a slip. **Repaired** in motel/place.gd: the bed goes on, a cup and the blanket in turn.

(2) School, the right little door is the only dead one during the roll call (game/town/school/place.gd:187: `night.busy()` returns before the knock is played; the two wrong doors do knock, 170-171). Measured: the calling lasts about 30 s from x = 9.5, the straight way to the third door about 18 s (34 m at 1.92 m/s). E there at 18 s, prompt "E    Little door": no sound, no word. Small. Repair: `if passed or carried or done: return`, then the line `play("knock",Plan.CUPBOARD[2])`, then `if night.busy(): return`. Read only, not tried.

(3) goals_b-5 is true. From a save on the way there, as delivered: the engine is dead 9 m before the steps, W does nothing, T only knocks and then brings "Drive to the old exchange." large to the front. With ride/place.gd:375 split into `if _meeting: return ""` and `if _drowned>=0.: return "Get out. The door is on your left."` the right line stands there from the first second (goals_a_check/run2.txt).

Tested how: two headless runs of my own, all repairs put into the scripts in memory only, on copies of saves; the tree is unchanged. NOT run by me with the repairs: whole.py, the walk scripts, real.sh; they have to be run once after putting them in. Scripts, both logs and the patch are in  (repairs.diff holds the nine repairs and the cup of (1), not (2), not (3), not the lines for PLAY.txt, INTERFACE.md and slips.txt).

### controls

I found nothing in the delivered game that is worse than the ten. Two warnings and one small extra fault:

1. The repair first proposed for finding 3 (more physics ticks) would, on its own, make the town worse than it is today. On screens faster than about 66 Hz she sticks at kerbs of 10 to 18 cm that her feet already touch. In my run she was stuck at 90, 120, 144 and 165 ticks, nearly always at 75, and never at 60. The cause is the fixed length in game/dispatcher.gd:544. If that repair has already been handed to somebody, the change to line 544 in my repair must go with it.

2. The repair first proposed for finding 5 (swallowing small wheel messages at the top of _input) would make every scrolling page crawl on a touchpad. This one is from reading, not measured.

3. Small, and not in the list: the touchpad detection also counts the time at the wheel (game/dispatcher.gd:427 and 350-357). A mouse player who presses Continue straight into the truck and holds W for four seconds without moving the mouse is told that his touchpad stops. The game remembers it, and from then on two short presses of W make her go on by herself until he has looked round while walking. The first reviewer measured this but did not report it. Repair: line 427 `if _steps(): _held += delta` becomes `if _steps() and not driven: _held += delta`, and mouse_moved() (line 350) gets the first line `if driven: return`. Tested: after 8 s at the wheel with W held he is no longer taken for a touchpad player.

All repairs, including this one, are in one patch: repairs.diff. `git apply --check` says it fits the tree at 1082395. I did not apply it, and the tree is unchanged. All nine changed scripts parse. The twelve test groups and whole nights have not been run with the patch.

### speed

Not in the delivered game, but it would come in with a repair that is on the list: controls-3 as written (physics ticks at the refresh rate of the screen) makes every ordinary kerb impassable. game/dispatcher.gd:544 (_climb: if motion.length_squared()<.00001: return) compares the distance of one tick with a fixed number, and with more ticks each distance is smaller. My own run with the delivered dispatcher.gd, a 15 cm kerb, W held for two seconds (hunt/speed_check/walk.txt): at 60 ticks she is on the kerb, at 75, 100, 120, 144 and 165 ticks she is stuck in front of it. The second reader of the controls found the same for 10 to 18 cm (hunt/controls_check/run2.txt). So leave the ticks at 60 and take the repair of the walking finding above, which only shares out the eye between two ticks. If the ticks are raised all the same, line 544 needs the time in it, and Engine.max_physics_steps_per_frame has to grow with them.

Minor and not proven: while driving, the frames that lay a new piece of road took 16-18 ms, up to 30 ms, against 2.6 ms for the others, about every two seconds on this machine. On a slower PC that could be a regular hitch in the ride.

### saves

1. Two ordinary ways to stop the night for good at the phone booth in the yard. The reader of dead ends measured them first; I confirmed them in the story engine and tried the repair. (a) She lifts the ringing receiver before Kit has finished 'It's for you. If you can get to a ringing phone, you can get to anybody.', which happens to whoever goes straight there. yard/place.gd tells 'box_lift' once, night.gd still stands on the sentence at line 162 and ignores it, and line 167 then waits for it for ever. (b) She takes the key out of the coin return as soon as she sees it, before turning to her window. yard/place.gd:169 sets truck_key before it tells the night, so night.gd:635 does not count it and line 176 waits for ever, with the key already in her pocket. Continue does not help in either case, and 'Back to the last call' helps only if its point is from before the receiver was lifted. In the delivered night 26 of 30 combinations of timing ended like this, with the repair none.
Repair in game/town/night.gd. New function before 'static func _is(' (577):
func _is_done(wanted: String) -> bool:
	return wanted=="place:box_lift" and state.box=="lifted" or wanted=="place:truck_key" and state.truck_key
Line 520, old: 			if _is_there(step[2]) or _is_pinned(step[2]):
new: 			if _is_there(step[2]) or _is_pinned(step[2]) or _is_done(step[2]):
In _lost() the branch "ask" must let a step pass that _is_done (see the repair of the step numbers), so that saves already stuck go on after five quiet seconds. Tried in the running game: both ways lead on to the drainpipe, and both kinds of stuck saves heal. The tests could not see it because their stand-in player sends the event without setting the state; _too_quick() does it as the yard does. By 06:16 UTC the lead's working copy had the same function.

2. In the delivered game Kit talks into the six sirens, without any save. hints() in game/town/exchange/place.gd:338-342 still returns the hints for the board after the brass key has been turned, and the count of silent seconds has been running since the child's last word. Measured: 12.4 seconds after the key he says 'They've been holding a long time. What do you think they want to hear?', in the middle of the climax. By the numbers it meets everybody who turns the key within about 14 seconds after it comes free. T brings the same wrong hint. Repair, after line 339 (if not called() or done(): return []):
	if turned: return [""]	# The valley answers, and he listens too.
Tried: he stays silent, T gives no words, and 'Listen to that. The whole valley's gone up the hill.' comes as before. The helper's commit 5d7033f cures it in its own way, so it has to be part of the update.

### sound

Yes, one, and it is heard at every boarding of the truck, about ten times a night: while the screen is black on the way into it, the truck roars at full speed before she has opened its door.

Cause: game/town/ride/place.gd:101-104 starts engine, engine_idle, tyres and gravel as loops at 0 dB. Their real levels are set only by _noises(), called from frame() (line 204), and town.gd:295 calls no frame() while she is travelling. The sound itself runs on. So all four play together, louder than at top speed (there the engine has -5 dB, the tyres -6, the gravel -60 on asphalt), and unmuffled, because out_there.gd:647 holds the old place until the door has shut.

Recorded in the real game, yard to truck, as delivered: the finished mix jumps from -27 LUFS in the yard to -13/-14 for about two seconds and hits the limiter. Her steps through the water lie 20 dB below it. Then come the truck's door and the starter, and after that a cab of -34 LUFS. On a real graphics card the black lasts longer, because the place is prepared in it, and after loading a save made in the truck the same noise is there, muffled. My recordings: rec/in_0_output.wav (delivered) and in_2_output.wav (repaired together with the cab of finding 3).

Severity: hurts. Repair, game/town/ride/place.gd, build(), lines 101-104, old:
	_engine = loop("engine")
	_idle = loop("engine_idle")
	_tyres = loop("tyres")
	_dirt = loop("gravel")
new:
	# Silent until _noises() says how loud each one is. That is only when the picture comes back.
	_engine = loop("engine",Vector3.INF,12.,-60.)
	_idle = loop("engine_idle",Vector3.INF,12.,-60.)
	_tyres = loop("tyres",Vector3.INF,12.,-60.)
	_dirt = loop("gravel",Vector3.INF,12.,-60.)
Run in the real game with it: the black stays at about -22 LUFS (rain on the roof and the heater), and after arrival the engine is there as before (the octaves from 31 to 500 Hz agree within 1 dB). Tests: python3 tools/town/qa/run.py travel, tools/town/ride/hear.gd, python3 tools/town/qa/whole.py open.

Also a warning: the first reader's repair for the truck (finding 3) must not go in as written. It drowns the knock behind his voice and brings his words under 12 dB. Use the variant given there.

How this was checked: one start of the game out of two allowed. The repairs of findings 1, 2 (yard only), 3, 4, 6, 7, 8, the shed captions of 5 and the one above were patched in memory only; the tree is unchanged. The house rain of 2 rests on the first reader's recording, and the other captions of 5 were not run. The named test groups were not run with the repairs.

### windows

1. The fastest flicker of all is missing in finding 4: the lamp in the school when the hum comes back (game/town/school/place.gd:268-270). It flashes about 15 times a second for 0.4 s, while she stands on the dry landing with Owen on her arm, and "Reduce flashes" does not touch it. The repair is line 5 in finding 4.

2. The new exe can start the OLD game without a word (by reading, not run). The older downloads that he has (Extended, Demo) use the same folder name and the same file names, and the Extended one holds the very same HighWaterHotline.exe (same sha256). Suppose he unzips the new part 1 over the old folder, which "Unzip both into the same folder" may suggest, and starts the exe before JOIN.bat. Then the old HighWaterHotline.pck still lies beside it and the old game opens. The delivered version shows no version number by which he could tell. JOIN.bat itself copes with this layout (tried under Wine). Repair today: one sentence in the chat, "Unzip both into a new, empty folder." From e51ba32 on the credits show the version.

### dread

In the ending with the empty room (finale "open") she can walk through the open south door and falls out of the world. Shown in the running game with the doorway as delivered (run1.txt, part V, from step166): W held in front of the door, z 9.04, y -0.95, and then she stands at the desk facing north, in the middle of the last scene.
Cause: hub/south.gd:167 takes the collision off the shut leaf as long as the door is open; host.gd:508 takes her into the yard only at "opened"; the floor of the station ends at z 8.1 (world/station.gd:327); dispatcher.gd:485 `elif position.y < -1: reset()` then puts her back at the start with her light off.
It is an ordinary path: she turns the bolt, goes back up the hall (three metres with her back to the door, or 40 quiet seconds, turn "opened" into "open"), and then goes out after all. The open door is the only strange thing left and no goal stands on the screen. The robot never does this.
Since 9ee6891 sets door_open, the same hole is in the main ending too, during "Morning." (run2.txt, part M, 81.9 to 82.9), so that commit should not go out without the barrier. I call it: hurts.
Repair, game/town/hub/south.gd, tried in the game: `var _sill: StaticBody3D`; in build() below `hub.offer("door",false)`: `_sill = hub._hit(_frame,Vector3(0,1.1,-.10),Vector3(1.1,2.2,.10))` and `_sill.collision_layer = 0`; at the end of sync(): `_sill.collision_layer = 1 if open and str(state.get("finale",""))!="opened" else 0`. With it she stops in the doorway at z 7.81 and looks out; at "opened" she still walks into the yard (run2.txt, part B).
Smaller, in the same corner: after a finished night the next one of the same session begins with gray morning in the windows for some seconds, because ending.gd never sets _day back. The one line for it stands in the repair of the first finding (that line is only read, not run).
All hub and yard repairs as patches: repairs.diff (delivered tree, tried), repairs_on_town_hub.diff (the same on origin/town/hub 2cd60c5, not run) and papers.diff. The game was started twice, both headless, so nobody has seen a picture of these repairs yet.

## The motel's second round, read once more

Three testers with a second reader each: states and saves, sound, play in odd orders. Nothing stops anybody. What they
found is repaired and stands in `tools/town/motel_out/README.md`. One fault is older and belongs to all places:

### After a word with a guest next door, a save loaded out there is all but silent

- **What happens:** the guest leaves the place of his voice behind (`host.gd`, `_ask()`). At the station nothing takes it back,
  and `town.restore()` only cut sounds off. Whoever then loads a save made at the motel or in the truck hears the people
  there from the cot next door, 700 to 1,500 m away (level 0.002 to 0.005). Only the captions are left.
- **Second reader:** It is real, and the delivered version does it as well. Measured in the whole game.
- **Repaired** in `game/town/town.gd`, `restore()`: a load into a place clears the table of places first. It stands after the
  return for the station, so the silence of the morning is not touched. `tools/town/host/voices.gd` holds it.
