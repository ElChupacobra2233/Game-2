# The hunt for hidden faults

Ten readers took the delivered version 0593503 apart, each through one lens (goals, controls, the first ten minutes, saves, speed, dead ends, dread, Windows, sound). A second reader tried to refute each finding. What they measured in the running game says so; what they only read in the code says so too. This is the list to repair from, sorted by who repairs it.

Rules for every repair:

1. **No step may be added to or taken out of a list in `night.gd`.** A saved night keeps only the number of its step. Change a step in place, or do it beside the list.
2. A night saved in 0593503 has to go on. A new key in `dump()` needs a default in `restore()`.
3. The repair has to fit into a small update: no new `class_name`, no new shader global, no project setting unless it is named here.
4. A proposed repair is a proposal. Look at the code and at the running game first, and reject the finding if it does not hold.
5. The word in the goal line, the hint of Kit's voice and the thing's own name have to say the same.

## The school {school}

### goals_a-1 · Owen's door punishes a player who comes back knowing the rabbit's name: having read BISCUIT without pressing E on the card, she can only knock, the second knock costs a minute and the fourth loses the boy.

*hurts, sure 0.9*

- **Where:** game/town/school/place.gd:193-198, 298, 506 (kindergarten, goal "Find out what his rabbit is called.")
- **Seen:** 1. Owen asks "What's my rabbit called? The man said you'd know." 2. She looks at the cage. The label says "Name card: BISCUIT" and the word is printed on the card itself. That is what the goal asked for, so she walks back (about 6 m) without pressing E. 3. The goal still says "Find out what his rabbit is called." She uses his door: he asks again, and no answer "Biscuit" is offered. 4. She uses it again: "That cost a minute." Again: "That's two. There isn't a third." Again: Owen is lost. Measured from save step54 (run2.txt): knock 1 free, knock 2 slips 1, knock 3 slips 2, knock 4 lost ["owen"].
- **What it does to the player:** This is the first rescue, so every player gets here. She has solved the riddle and is punished without a reason. DESIGN.md:110 says he opens to somebody who knows his rabbit, and INTERFACE.md:247 allows this mistake only after Owen has said that he does not open, which he never says. Only Kit's second and third hints (T) point to the card.
- **Proposed:** school/place.gd: add `var read := false` and `func looked(what: String) -> void: if what=="card": read = true` (the host calls it after 0.6 s of looking, host.gd:592-593). Line 193 becomes `elif not (card or read):`, line 298 `if card or read`, and `read` goes into dump() and restore(). Her knock then pushes the card under as if she had taken it. One-line alternative, line 196: `if pressed<3: night.say("owen_ask" if pressed==1 else "owen_ask_3")`, so Kit names the card before anything costs.

### goals_a-8 · Kit's hints do not move on with the work: when she has to fetch the bottle he tells her to put it down and to lay the plank she has already laid.

*small, sure 0.95*

- **Where:** game/town/motel/place.gd:1194; the same in game/town/school/place.gd:305
- **Seen:** Measured with T at the saved steps (run1.txt, run2.txt). Goal "Go back for the oxygen bottle." (plank laid): "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap." Goal "Lay the plank over the gap." (plank in her hands): the same three. Beside the truck, 26 m before the walkway, he asks by himself after 40 s "What did that last step sound like?" Goal "Push the card under Owen's door." (card taken): "Where would a rabbit live?", "There's a cage by the window. Read the card."
- **What it does to the player:** Whoever presses T is unsure. She is told to do what she has just done and thinks it did not count. The trainer is meant to be the one who knows where she stands.
- **Proposed:** motel/place.gd line 1194, split: `"look","plank": return ["catwalk_1" if _on_walkway(here()) else "catwalk_there","catwalk_2","catwalk_3"]`, `"lay": return ["catwalk_3"]`, `"bottle": return ["catwalk_there"]`. school/place.gd line 305: `return ["owen_ask_3"] if card else ["owen_ask_1","owen_ask_2","owen_ask_3"]`. All lines are recorded already.

### goals_a-9 · In the school Kit asks "Which side did he answer from?" before anybody has answered, and gives the same way-finding hints while she already stands at Owen's door.

*small, sure 0.9*

- **Where:** game/town/school/place.gd:304
- **Seen:** 1. She pulls the gray switch; the goal is "Find Owen." The roll call starts only further down the corridor. 2. If she stands still, Kit says by himself after 30 s "Which side did he answer from?"; T brings the same (save step52, run2.txt). Nobody has called or answered yet. 3. Later Owen asks "Who is it?", the goal is "Tell Owen who you are." and two answers are on the screen. T again brings "Which side did he answer from?", "Past the fish. Under the sun.", "Left at the end. Kindergarten. Third little door." (save step53).
- **What it does to the player:** She thinks she missed something she could not have heard yet, or that this is the wrong door, on her very first mission.
- **Proposed:** school/place.gd line 304, instead: `if not rolled: return ["school_find_2","school_find_3"]`, `if talk==0: return ["school_find_1","school_find_2","school_find_3"]`, `if talk==1: return [""]`.

### saves-2 · Whoever saves at the live water in the school after the first, harmless shock is killed on Continue.

*hurts, sure 0.96*

- **Where:** game/town/school/place.gd:307-317 (dump and restore leave out _wary), 257-260; in the delivered 0593503 about three lines higher
- **Seen:** 1. She walks into the kitchen corridor up to the water. The first shock costs nothing: 'Not like that. Listen to it first.' 2. Nothing pushes her back. The invisible wall holds her at x 13.01, inside the bite zone (below 13.07), and only _wary protects her until she steps back past 13.37. 3. She presses F5, or leaves the night there, and later presses Continue. 4. _wary is false again, the water bites in the first frame, has('shocked') is set, and night.say() calls die('shock'). Measured: run1.txt part B (Continue, then 'Load the saved night': dead both times; after a step back before saving: alive) and run2.txt part K (the same with the black that a real graphics card brings).
- **What it does to the player:** She dies without having done anything, right at the first puzzle outside. A save made by hand there kills her every time it is loaded, and with two deaths already the night is lost.
- **Proposed:** school/place.gd restore(), before _set_out(): '_wary = live and night.has("shocked")'. Tried in run2.txt part K: she lives after Continue, can step back, and a second step into the water still kills her as intended.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

## The motel {motel}

### goals_a-2 · While she has Ora on the telephone, and again when Ora stands in the door behind her, the goal line orders "Drive to Fire 2 for Ora."

*hurts, sure 0.97*

- **Where:** game/town/motel/place.gd:1186-1190, with game/town/host.gd:1119-1120 and game/town/night.gd:902
- **Seen:** 1. The valve is open, the telephone in room six rings, she lifts it. 2. For the stages "asks", "answer" and "stands" the motel's goal() is empty, so the night's own goal shows through. 3. Beside the two answers "Drive to Fire 2 for Ora." comes up in large letters and stays until she has answered and Ora has finished. 4. Then "Stay with him." 5. The door opens behind her, Ora stands there, and "Drive to Fire 2 for Ora." comes up large again. Measured from save step94 (run1.txt): front goal at full strength with the answers on offer, and again 1.4 s after Ora appears. If Alice still waits, the code makes it "Drive to West Bench for Alice, or to Fire 2 for Ora."
- **What it does to the player:** She is at Fire 2, in that room. With the goal line on (the default) every player sees it. It contradicts "Stay with him." and Ora's "Don't you leave him." Whoever obeys walks back over the river, and nothing goes on until she is in the room again. It also puts large false letters over the best scare of the mission.
- **Proposed:** motel/place.gd line 1186: `"wait","asks","answer","coming","stands": return "Stay with him."`. Line 1188: `"gone","along": return "Take Ora across to the truck."`. Then nothing changes on the screen when she appears.

### goals_a-4 · At the gap Kit says "Put it down and look.", but the key the player's page names for putting down (E) does nothing there, and the next try in the dark kills her.

*hurts, sure 0.8*

- **Where:** game/town/motel/place.gd:863-877, 807, 1181; docs/town/PLAY.txt:28 and 46
- **Seen:** 1. She carries the bottle onto the walkway in the dark and is stopped at the gap: "That's far enough. Put it down and look." 2. PLAY.txt says "E / click  Use, pick up, put down". She presses E straight ahead and at the boards: nothing. 3. She steps back a good metre and walks forward again: she falls. Measured from save step89 (run1.txt): still in her arms after both presses, then deaths 1, died "fall". Only F (or picking up the plank) puts the bottle down. The goal stays "Get the oxygen across to the Pine Rest.", and no key is shown.
- **What it does to the player:** One of her three lives and the whole trip from the desk again. She was warned of the gap, but not of how to do what he asks, and the page names the wrong key. DESIGN.md says that F sets it down; the player is never told.
- **Proposed:** motel/place.gd line 1181: `"look","plank": return "Put the bottle down and look. {light}" if _s.carry and _edge>0 else "Get the oxygen across to the Pine Rest."` (hud.gd:354 fills in the player's own key). PLAY.txt: "F  Flashlight, puts down what you carry"; the same for Y on the controller.

### goals_a-8 · Kit's hints do not move on with the work: when she has to fetch the bottle he tells her to put it down and to lay the plank she has already laid.

*small, sure 0.95*

- **Where:** game/town/motel/place.gd:1194; the same in game/town/school/place.gd:305
- **Seen:** Measured with T at the saved steps (run1.txt, run2.txt). Goal "Go back for the oxygen bottle." (plank laid): "What did that last step sound like?", "Put it down. Go ahead with the light.", "There's a loose plank on your side. Lay it over the gap." Goal "Lay the plank over the gap." (plank in her hands): the same three. Beside the truck, 26 m before the walkway, he asks by himself after 40 s "What did that last step sound like?" Goal "Push the card under Owen's door." (card taken): "Where would a rabbit live?", "There's a cage by the window. Read the card."
- **What it does to the player:** Whoever presses T is unsure. She is told to do what she has just done and thinks it did not count. The trainer is meant to be the one who knows where she stands.
- **Proposed:** motel/place.gd line 1194, split: `"look","plank": return ["catwalk_1" if _on_walkway(here()) else "catwalk_there","catwalk_2","catwalk_3"]`, `"lay": return ["catwalk_3"]`, `"bottle": return ["catwalk_there"]`. school/place.gd line 305: `return ["owen_ask_3"] if card else ["owen_ask_1","owen_ask_2","owen_ask_3"]`. All lines are recorded already.

### saves-7 · After a save in the middle of a call inside a place, the voice and the answers go on although the receiver lies on the hook.

*small, sure 0.92*

- **Where:** game/town/motel/place.gd:479-507 (stage goes back to 'rings', the line and the answers of the story stay); game/town/exchange/place.gd:392-408 (nothing is plugged in after a load), 245-246 (_answer)
- **Seen:** Room six: 1. Ora speaks on the telephone and she saves. 2. After Continue the telephone rings, and at the same time Ora's sentence 'I can hear him. Oh, God bless you, I can hear him breathing.' is heard with the receiver down. 3. She picks up and hears the same sentence again. If the answers were on the screen, they stand there while it rings; key 1 makes them vanish and nothing follows. At the board of the exchange: the three answers stand there although no cord is in and the headset is off, and choosing one does nothing. Measured: run2.txt part H and run1.txt part X.
- **What it does to the player:** The quietest and eeriest call of the night comes twice and shows its workings, and answers on the screen do nothing. Nobody gets stuck: it goes on once she picks up or plugs in again.
- **Proposed:** motel restore(), before _show(): if _s.stage is 'rings', 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("six_phone"))'. exchange restore(), before _show(): 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("line_"))'. Ask has_method("_cut") first because of the stand-in nights of the tools. Not tried in the game.

## Alice's house {house}

### goals_a-3 · A tablet she has picked up is shown nowhere, and the next knock at Alice's door pushes it under and costs a minute.

*hurts, sure 0.9*

- **Where:** game/town/house/place.gd:441-449, 497-507, 519-532
- **Seen:** 1. On her way through the kitchen she presses E on "White tablets" or "Yellow tablets" on the lit table. A rattle, nothing on the screen, the tablets keep their name. 2. Upstairs Alice asks what she takes at ten. 3. She uses "Alice's door" once more, to hear it again or to answer. The door's name is unchanged, but the key now pushes the tablet: "That's for mornings. Go away." "That cost a minute." Measured from step79 (run1.txt). Also from step81 (run2.txt): white, cutter, then white again silently turns the half back into a whole one: "That's a whole one. He'd have told you." The cutter used before taking a tablet only clicks.
- **What it does to the player:** She loses a minute for something she did not know she was doing, and must go down and up again. Even somebody who read the chart correctly cannot see whether she holds nothing, a whole one, a half or the yellow one.
- **Proposed:** house/place.gd: a small `_in_hand()` with `named("knob",{"":"Alice's door","yellow":"Push the yellow tablet under the door","whole":"Push the whole white tablet under the door","half":"Push the half tablet under the door"}[pill])`, called after lines 442, 446, 532 and 923. In the "white","yellow" branch (441) first: `if what=="white" and pill=="half": return true`. Optional line at the table: `night.emit_signal("alert","You have a yellow tablet.")`, as the motel does with "Ora has it."

### goals_a-6 · Asking Alice again at her door is free only once; each further press with empty hands costs a minute and the fourth loses her, though nobody has warned about the handle.

*hurts, sure 0.8*

- **Where:** game/town/house/place.gd:498-505, 895
- **Seen:** 1. Alice asks: "If the county sent you, you'd know what I take at ten." The goal says only "Show Alice you're no burglar." 2. She reads the chart, goes back up and wants to say "half of the white one". No answer is offered; the only key is E on "Alice's door". 3. E: Alice repeats her question. E: "That cost a minute." E: "That's two. There isn't a third." E: Alice is lost. Measured from save step81 (run2.txt): lost ["alice"] at the fourth press.
- **What it does to the player:** Who wants to hear the question again, or to answer it, is treated as a burglar. INTERFACE.md:248 allows this mistake only once Alice has said that she hears somebody at the handle; she never says it (a handle is only heard in her first call). Her question does not stay on the screen either.
- **Proposed:** house/place.gd line 505: `else: night.say("house_prove")` instead of `_slip()`; the whole and the yellow tablet stay as this place's mistakes. Line 895: "Bring Alice what she takes at ten." instead of "Show Alice you're no burglar."

### goals_a-7 · "Wait for Alice downstairs.": at the foot of the stair, exactly where walking down leaves her, Alice never comes, nothing is heard, and going up to look costs a minute.

*hurts, sure 0.88*

- **Where:** game/town/house/place.gd:643-654, 898, 906, 880-885
- **Seen:** 1. "You go first." She holds W and ends at the foot of the stair (-2.41, -5.38). 2. She turns round, looks up the stair and waits. That spot counts as "by the stair", so Alice's walk never starts. 3. Measured from save step84 (run2.txt): 70 s there, Alice still on stair 12, no step and no word; T brings only the knocking pipe. 4. She goes up to look: after 1.25 s of W it counts as a mistake, though Alice has not taken one step. 5. Once she stood in the parlor, Alice had come and spoken after 13 s.
- **What it does to the player:** The natural place to wait is the one place where the game stands still, and neither the goal, Kit nor a sound says so. The natural reaction then costs a minute. The robot always waits in the parlor, so the tests cannot see it.
- **Proposed:** house/place.gd line 898: "Wait for Alice in the parlor." Line 646: `elif did.get("below",false) and stair<12 and at.x<-1.9 and ...`, so it only counts once she has started down. In _nudge() add `elif did.get("boots_gone",false): play("wood",_tread(12))`.

## The yard {yard}

### goals_a-5 · In the medics' shed the second press on the same oxygen bottle takes it; nobody says so, and it costs one of Ora's two spare minutes before the trip has begun.

*hurts, sure 0.85*

- **Where:** game/town/yard/place.gd:79, 180-194
- **Seen:** 1. Kit has only said "Take a full one. It takes both arms." All three bottles are called "Oxygen bottle". 2. She presses E on the first one she comes to. It rings and stays where it is, with no word on the screen. 3. She presses E again, as one does when a thing did not come along: "That one's all bell. Try another." "That cost a minute." and under the goal "Ora can spare one more mistake." Measured from save step76 (run1.txt). That E knocks first is said only if she asks with T.
- **What it does to the player:** I expect this to be the most common mistake of the night: two presses on one of the two empty bottles, in her own yard. By the project's own rule (INTERFACE.md:243) she must have been told beforehand that it is wrong. A second one there leaves Ora with none to spare at the motel.
- **Proposed:** yard/place.gd, after line 183 (`_knocked = which`): `for i in 3: named("bottle_%d" % (i+1),"Take this one" if i+1==which else "Oxygen bottle")`, and back to "Oxygen bottle" for all three after line 187. The second press is then announced and the riddle stays.

### goals_b-6 · In the medics' shed the second E on a ringing bottle costs Ora a minute, and nothing says that the second E takes it.

*hurts, sure 0.85*

- **Where:** game/town/yard/place.gd:79 and 179-194 (_bottle); night.gd:77 (shed_empty in WRONG)
- **Seen:** 1. Goal: "Take a full oxygen bottle from the medics' shed." 2. She presses E on the first bottle: it rings and nothing else happens. The prompt still says "Oxygen bottle" (measured, the same before and after the knock). 3. She presses E again to take it, or to hear it once more: "That one's all bell. Try another." and "That cost a minute. There's one more to spare." 4. The same at the third bottle: "The next mistake is Ora's last." Measured from step76: two bottles, each pressed twice, slips motel 2.
- **What it does to the player:** Pressing E again when the first press seems to do nothing is a reflex, not a decision. Before she has even set out she has used up both spare mistakes of a woman she has not met, and the next slip at the motel loses her. The three hints explain the knocking, not that a second E takes the bottle.
- **Proposed:** yard/place.gd after line 183: "for i in [1,2,3]: named(\"bottle_%d\" % i,\"Take this bottle\" if i==which else \"Oxygen bottle\")", and after line 187 set all three names back to "Oxygen bottle". The second press is then a decision she has read.

## The cells {cells}

### goals_b-2 · In the cells the goal orders "Try the key in the barred gate." for every wrong key, and each try costs Dell a minute, even with the same key again.

*hurts, sure 0.95*

- **Where:** game/town/cells/place.gd:1003 (goal) and 487-495 (_use_gate, _mistake)
- **Seen:** 1. The gate is called "Barred gate with a round keyhole". Six keys hang on the board, and one is called "Keys: CELLS". 2. She takes that one, and the goal becomes "Try the key in the barred gate." 3. She obeys: "That cost a minute. There's one more to spare." The goal still says "Try the key in the barred gate.", now with "Dell can spare one more mistake." below it. 4. She presses E again with the same key: "That's two. There isn't a third." The goal is still the same. 5. Third press: Dell is lost. Measured from step119 with key_cells: slips 1, 2, 3, then lost ["dell"].
- **What it does to the player:** The most natural key is the wrong one and the goal line itself tells her to use it. An ordinary player loses one or two minutes by obeying, and whoever takes the unchanged line for "try again" loses the man. Only the name of the gate and key T ("What shape is the hole?") hint at the hollow key.
- **Proposed:** Line 1003: "if s.key:" becomes "if s.key==\"blank\":". With a wrong key in her hand the goal then stays "Find the man in cell two." or, after one try, "Find the key to the barred gate." Better also line 494: "if s.key!=\"\" and _mark(\"no_\"+s.key): _mistake()", so that each key costs once. In that case wrong() in tools/town/cells/solve.gd has to take another key each time.

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

## The truck and the road {ride}

### goals_b-4 · At every crossing where the way goes straight on, the truck stops with W held down and nobody says that W has to be pressed again; after Fire 2 even the line that explains the stop is hidden.

*hurts, sure 0.85*

- **Where:** game/town/ride/place.gd:381-383; drive.gd:324-327; hint "way_on"
- **Seen:** 1. She drives away from Fire 2 with Ora and holds W. After 21 s the truck stops at the crossing by itself. 2. The goal says "Stop for the man under the lamp.", but he stands 172 m further on. Line 381 comes before line 383, so "Look left or right, and drive on." ("needs to know why nothing moves") never appears here. 3. T says "Keep going. You're all right." while W is down and nothing moves. 4. Looking left (Cider road) or right (highway) leads into the water. Only letting go of W and pressing it again leads on, 17 s later she meets Sol. All measured from step100. On the way to Alice the goal is "Look left or right, and drive on." while T says "Keep going."; W held does nothing there either, the second press does (measured). Calculated from road.json with the rules of pick(): it happens at five crossings of the night, and at four of them one of the two directions is wrong.
- **What it does to the player:** The truck seems stuck or broken in the dark, and the goal line and T give no usable answer or contradict each other. It hits the player at the first such crossing, usually on the way to Alice, and again after Fire 2. The leaflet and the first drive do not mention the second press. The test driver knows it: "A crossing ... takes a second push" (tools/town/ride/solve.gd).
- **Proposed:** ride/place.gd: move the crossing line above the Sol line and name the key: "if _asked>2.: return (\"Look left or right, or press %s again to go straight on.\" % Keys.name_of(player.keys.forward)) if drive.pick(drive.road,drive.way,0.) else \"Look left or right, and drive on.\"", then "if waits(\"sol\") and _came==\"motel\": return ...". Keep the words "Look left or right", because tools/town/host/monkey.gd:631 looks for them.

### goals_b-5 · When the water has killed the engine at the old exchange, the goal goes on saying "Drive to the old exchange." and T stays silent.

*hurts, sure 0.9*

- **Where:** game/town/ride/place.gd:374-376 and 406-409; fallback goal night.gd:902
- **Seen:** 1. She drives into the water before the old exchange. The engine dies and W does nothing any more. 2. place.goal() returns "", so the night's own goal shows: "Drive to the old exchange." It stood there unchanged 50 s later. 3. T gives no word (hints() is empty), and the unasked help does not come either. 4. After 9 s headlamps and dials are dark. 5. Only a look down to the left at the handle shows "Get out at the old exchange". All measured from step142. The same happens at every later turnout: standing at Fire 2 the goal says "Drive to Fire 2 for Ora." and T is silent; only the handle shows "Get out at Fire 2" (measured from step88).
- **What it does to the player:** The goal names something that can no longer be done, in the one moment in which the truck is lost for good, and the helper has no word for it. She has used the door before ("The door is on your left." stands there on the first drive only), so most will get out, but the line on the screen works against it.
- **Proposed:** ride/place.gd:375-376: "if _meeting: return \"\"", then "if _drowned>=0. and _still>1. or near in waiting() and near!=\"yard\" and _still>.5 and (_first() or _driven>20.): return \"Get out. The door is on your left.\""

### controls-1 · The truck door can only be used on a hand-sized patch around its inside handle, about 37 degrees below eye level, so looking left and pressing E does nothing.

*hurts, sure 0.9*

- **Where:** game/town/ride/cab.gd:67 (the only touch box, 12 x 16 x 26 cm); game/town/ride/place.gd:252-259, 376, 406-409
- **Seen:** 1. First drive: she stops at the school and the goal says "Get out. The door is on your left." 2. She looks left, at the window or the door, and presses E. Nothing appears on the glass, nothing sounds, nothing happens. Measured in the running game: no name and no target at 0, 30, 60 and 90 degrees left at eye level, at 90 left with 15, 30 or 45 down, at 60 left with 20 or 30 down, or at 45 left with 20 down. 3. Only looks 32 to 56 degrees left AND 30 to 50 degrees down give "Get out at Bellwether Elementary". That is 3.3 % of the door with its window. A sweep to the left at 0, 10, 20 or 25 degrees down never meets it. 4. The handle is 37 degrees down and the picture ends 32 degrees below its middle, so at eye level the handle is not in the picture at all. 5. T does not help: hints() returns [] at a stop that waits, so nobody speaks and the same goal comes forward again. From the second trip on, no goal mentions getting out.
- **What it does to the player:** At the first place the player goes to alone, the instruction on the screen seems not to work. She has to find a dark handle by looking down, at every stop of the night.
- **Proposed:** cab.gd:67: keep the area, `door = place._soft(...)` (with `var door: Area3D`). At the end of _find_stop() in ride/place.gd (it runs every frame): if near!="" and absf(drive.speed)<1.2, set the area's position to Vector3(-.80,1.24,-.10) and its box size to Vector3(.12,1.30,1.10); otherwise set the present values, so that no name appears while she drives. I set these numbers in the running game: 97.6 % of door and window answered, every sweep met it, and E while looking out of the left window got her out. The least that helps: "Get out. Look down to your left, at the door handle."

### controls-6 · The first driving instruction names the left stick to a keyboard player as soon as any controller is connected, and it is wrong when "Hold buttons down" is off.

*small, sure 0.93*

- **Where:** game/town/ride/place.gd:378-380; game/main.gd:203-204 (player.device is the first connected device); game/town/town.gd:314-325
- **Seen:** 1. A controller, or a device that pretends to be one, is plugged in, but she plays with keyboard and mouse. Every other line on the screen shows keys, because it follows the device used last (hud.use_pad). 2. She gets into the truck for the first time and reads "Drive. Hold the left stick forward. The road steers. Let go and she stops." The code asks only whether the device is connected, not whether it is used. 3. With "Hold buttons down" switched off, one press drives until the next press, but the line still says "Hold W. ... Let go and she stops." (measured). She lets go and the truck drives on.
- **What it does to the player:** The only instruction for driving names the wrong thing to people who have a controller lying connected, and tells people who cannot hold keys the opposite of what happens.
- **Proposed:** hud.gd:349-350: add "gas":"the left stick forward" to `pad` and "gas":keys.forward to `typed`. place.gd:378-380: drop the `pad` variable and return "Drive. Hold {gas}. The road steers. Let go and she stops." if player.holds, else "Drive. Press {gas} once. The road steers. Press it again and she stops." main._goal() already sends the goal through with_keys().

### saves-9 · In the truck, the automatic save right after Continue holds no position, and closing the window in that black keeps it so.

*small, sure 0.8*

- **Where:** game/town/ride/place.gd:420-424 (dump forgets the position while town.travelling); game/town/town.gd:178-187 (_draw_unseen, only on a real graphics card); game/main.gd:738-744
- **Seen:** 1. She leaves the night in the middle of a road and later presses Continue. 2. On a real graphics card the place is first drawn in the black, and town.travelling is true meanwhile. begin_night() saves at once, and that file says drive {}. 3. She takes the black for a hang and closes the window, or the program dies within the first 45 seconds. 4. The next Continue finds no position, and enter() puts the truck at the start of that road (ride/place.gd:113-120); from the yard the trip counts as a second one, so the help of the first drive is gone. Measured with --rehearse: run2.txt part G shows the empty file; the return to the start of the road is read from the code, not seen.
- **What it does to the player:** One or two minutes of driving are lost, without a reason she could see. After 45 seconds of play the next automatic save is right again.
- **Proposed:** ride/place.gd:422: 'not town.travelling' becomes 'not (town.travelling and player.cinematic)'. town.go() and a death set cinematic, the black after a load does not. Not tried in the game.

## The old exchange {exchange}

### goals_b-7 · At the cord board a man who is not next gets three answers that all cost a minute, and nothing says how to let go of him; "Pull the cord." names a thing that is called "Lamp".

*hurts, sure 0.75*

- **Where:** game/town/exchange/place.gd:235-261, 322-342; board.gd:97
- **Seen:** 1. Six lit lamps, all called "Lamp"; five of the six are not the first caller. She plugs into lamp 1: "Wesley Du." 2. Goal: "Somebody called before him. Look at the sheet." At the same time "Somebody's coming.", "Get out of there." and "Nobody came." stand there to be chosen. 3. T says "What do you think they want to hear?" and the third time "tell him somebody's coming", which is the mistake here. 4. Any answer costs a minute, he says "I'll hold." and the same three answers come back. Measured from step147: keys 1, 2, 3 and she is dead. 5. The free ways out (E on the same lamp, or on another lamp) are told nowhere. When a man has been told, the goal is "Pull the cord.", but the prompt at his plug says "Lamp", and the only thing named like a cord is the loose "0009" (measured; it costs nothing).
- **What it does to the player:** The goal does warn that somebody called before him, but the answers and the hints pull the other way, and she does not learn that hanging up is free. Whoever thinks an answer is owed dies here.
- **Proposed:** exchange/place.gd:336: "Somebody called before him. Pull the cord, then look at the sheet." In _show(): "for i in 7: named(\"jack_%d\" % (i+1),\"Cord\" if i==plugged else \"DISPATCH\" if i==CHILD else \"Lamp\")". In hints() before line 342: "if plugged>=0 and plugged<CHILD and cleared<6 and CALLERS[plugged]!=MEN[cleared]: return [\"exchange_2\"]".

### saves-6 · A save during the fall of the bridge or during the six sirens skips that moment after Continue.

*small, sure 0.93*

- **Where:** game/town/night.gd:139-140 and 1036-1038 (the effect is given once, the save stands on the wait after it); game/town/exchange/place.gd:390 and 405-407
- **Seen:** Bridge: 1. The nine seconds in which it goes have begun and she saves or leaves. 2. After Continue the lamps over there burn on without a sound until the twelve seconds of waiting are over, then all eight are dark at once and the driver says 'Just saw the bridge go out in my mirror.' Sirens: 1. She turns the brass key and saves or leaves within the next 38 seconds. 2. After Continue all six lights in the window are on, no siren is heard, and the goal is already 'Go home along the poles.' Measured: run2.txt part I and run1.txt part X.
- **What it does to the player:** She misses the event the introduction builds up to, or the climax of the exchange. It only happens if she saves or leaves inside those seconds.
- **Proposed:** exchange/place.gd:390: '"turned":turned' becomes '"turned":turned and sung'; she turns the key once more and hears all six. Bridge: give night.gd a restore(data) that calls super(data) and then, if state.list is 'handover', state.step is above 0 and the step before is ['call','_bridge_goes'], does 'state.step -= 1' and 'works.due.push_front("begin")'. Neither was tried in the game.

### saves-7 · After a save in the middle of a call inside a place, the voice and the answers go on although the receiver lies on the hook.

*small, sure 0.92*

- **Where:** game/town/motel/place.gd:479-507 (stage goes back to 'rings', the line and the answers of the story stay); game/town/exchange/place.gd:392-408 (nothing is plugged in after a load), 245-246 (_answer)
- **Seen:** Room six: 1. Ora speaks on the telephone and she saves. 2. After Continue the telephone rings, and at the same time Ora's sentence 'I can hear him. Oh, God bless you, I can hear him breathing.' is heard with the receiver down. 3. She picks up and hears the same sentence again. If the answers were on the screen, they stand there while it rings; key 1 makes them vanish and nothing follows. At the board of the exchange: the three answers stand there although no cord is in and the headset is off, and choosing one does nothing. Measured: run2.txt part H and run1.txt part X.
- **What it does to the player:** The quietest and eeriest call of the night comes twice and shows its workings, and answers on the screen do nothing. Nobody gets stuck: it goes on once she picks up or plugs in again.
- **Proposed:** motel restore(), before _show(): if _s.stage is 'rings', 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("six_phone"))'. exchange restore(), before _show(): 'night.offer({})' and 'night._cut(func(each): return each.scene.begins_with("line_"))'. Ask has_method("_cut") first because of the stand-in nights of the tools. Not tried in the game.

## Kit's kitchen {kit}

### goals_b-8 · In Kit's kitchen the thing called "Left burner" punishes her for following "Light the stove.", and nobody says why.

*small, sure 0.8*

- **Where:** game/town/kit/place.gd:178, 470-473, 585-588 and hints 553-555
- **Seen:** 1. Goal: "Light the stove." 2. On the stove two things have names: "Gas stove" (lights it) and "Left burner" (has no pilot light). 3. She uses "Left burner": it hisses, no flame. 4. Nine seconds later: "That cost a minute. There's one more to spare." The goal is unchanged, with "You can spare one more mistake." below it (measured from step133). 5. T says "You've already told yourself." and "Play it again. You were very clear.", but her tape does not mention a burner.
- **What it does to the player:** The minute is her own, and the third one kills her. The only sign beforehand is a hiss, and no paper or voice says that this burner has no pilot. She learns that something was wrong but not what, and may do it again.
- **Proposed:** kit/place.gd:178: name it "Left burner, no pilot light". Or let the first time be the warning, line 588: "if before<GAS and _gas_open>=GAS and not _step(\"gas_left\"): _slip()" (_step returns true only the first time).

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

## The program around the night (main, dispatcher, hud, papers, preparation, resolution, settings) {engine}

### controls-2 · The game opens as a window of 1280x720 real screen pixels, whatever the screen or the Windows scaling, and F11 and Alt+Enter do nothing.

*hurts, sure 0.88*

- **Where:** game/project.godot [display] (no window mode set); game/main.gd:28 ("fullscreen":false) and 385-391; game/ui/options.gd:15; docs/town/PLAY.txt
- **Seen:** 1. The player starts the program. The engine's allow_hidpi is on, so Windows does not enlarge the window. It covers 44 % of a 1920x1080 screen, 40 % of 1920x1200, 25 % of 2560x1440, 19 % of 3440x1440 and 11 % of 4K. 2. The goal line is 16 pixels (hud.gd:180). By calculation that is about 2.5 mm on a 27 inch 4K screen and 1.4 mm on a 15.6 inch 4K laptop. 3. On a 1366x768 laptop, window plus title bar need about 751 rows and about 728 are free above the taskbar. 4. She presses F11 or Alt+Enter: nothing (tried at the title). PLAY.txt does not mention full screen. 5. The maximise button works but is forgotten at the next start. Settings > Picture > Full screen works and is remembered, but she has to find it.
- **What it does to the player:** The first impression of a first-person horror game is a small window with the bright desktop around it and tiny text. Uneasiness has a hard time there.
- **Proposed:** project.godot [display]: add `window/size/mode=2` (maximised). main.gd:385-391 leaves that alone, because it acts only when the option changes. In main._input: KEY_F11 pressed and not an echo toggles prefs.fullscreen, calls _apply() and saves the settings. One line in PLAY.txt: "F11 Full screen".

### controls-3 · Walking and turning with the arrow keys or a stick move only 60 times a second, so the picture jerks on every screen that is not exactly 60 Hz.

*hurts, sure 0.9*

- **Where:** game/dispatcher.gd:417-504 (walking, _arrows and _stick look in _physics_process); game/project.godot [physics] common/physics_ticks_per_second=60, no interpolation
- **Seen:** 1. On a 144 Hz screen the player holds W. Measured at 144 pictures per second: 84 of 144 pictures show no movement at all (58 %), the others jump by up to 4.95 cm. 2. She holds the right arrow, which the game recommends to touchpad players: again 84 of 144 pictures without a turn, the others turn 1.66 degrees at once. 3. An evenly moved mouse turns the view in every picture, so walking while looking with the mouse shows two rhythms against each other. 4. On a slow computer at 45 pictures per second every third picture moves twice as far (measured as a ratio).
- **What it does to the player:** Every walk through the hall, the school or the house stutters on 120, 144, 165 and 240 Hz screens and on computers below 60, although the frame rate itself is fine. It looks cheap, and it can make people feel sick in the wrong way.
- **Proposed:** main.gd _ready(), before _apply() (near line 205), when not headless: `var hz := DisplayServer.screen_get_refresh_rate()`; `if hz>0.: Engine.physics_ticks_per_second = clampi(roundi(hz),60,165)`; `Engine.max_physics_steps_per_frame = 16`. Measured with 144 ticks at 144 pictures: 0 pictures without movement and the same speed (1.93 against 1.95 m/s). The only other _physics_process is town.gd:331, a check of crossings, and there are no rigid bodies.

### speed-3 · Her feet and eyes move only 60 times a second with nothing in between, so walking judders on a 75, 120, 144 or 165 Hz screen and on a PC between about 35 and 55 pictures a second, while the mouse turns the view smoothly.

*hurts, sure 0.9*

- **Where:** game/dispatcher.gd:417-504 (move_and_slide 482, _set_eye 497, head bob 499-501, arrow keys and stick 428-430), no _process there; game/project.godot [physics]: 60 ticks, no interpolation
- **Seen:** Hold W or A on a 144 Hz screen. The mouse turns the view with every picture (main.gd:1437-1443), but her position changes only in the physics tick. Nothing in the game smooths it: no physics_interpolation in project.godot, and nobody reads Engine.get_physics_interpolation_fraction(). Calculated with a small model of the engine's ticks per picture at 1.92 m/s (hunt/speed/walk_steps.py, dispatcher_try.py): - 144 Hz: 58 % of the pictures show her where she already stood, then she jumps 32 mm. - 75 Hz: she stands still for one picture 15 times a second. - 40 pictures a second, a value the menu offers as Frame limit: steps of 32 and 64 mm in turn. Outdoors at a run a step is 53 mm. Walking sideways, something one metre away jumps by about 30 pixels at 1080p. Arrow keys and controller turn the view in the same ticks, up to 1.7 degrees each. It is even at 60 and at 30. The truck is not affected, because town.frame moves it with the picture.
- **What it does to the player:** It looks like stutter although nothing is slow, at the desk and in all places on foot, and no setting helps. A quick PC with a quick screen sees it most. The menu offers 90, 120 and 144 as frame limits, so such screens are expected. Tests that run headless or look at single pictures cannot see it.
- **Proposed:** In dispatcher.gd: - `var _step := Vector3.ZERO`; after line 483 `_step = Vector3(get_position_delta().x,0.,get_position_delta().z)`; `_step = Vector3.ZERO` before the returns in lines 421 and 443. - Line 244: `head.position=basis.inverse()*(offset+_lag-_step*(1.-Engine.get_physics_interpolation_fraction()))`. - New `func _process(delta): if _step!=Vector3.ZERO and not cinematic and not driven: _set_eye()`, with process_priority -1 so that it runs before main. Lines 428-430 (arrows and stick) belong in the same _process. - Once at the start: `Engine.physics_jitter_fix = 0.` On paper the steps are then even at every rate; not tried in the game. Do not use the project switch physics_interpolation: it would also touch everything that is moved in _process.

### controls-4 · Alt+Tab, the Windows key, a volume key, Print Screen or any mouse click ends the preparation before the title for good.

*hurts, sure 0.85*

- **Where:** game/world/rehearsal.gd:91-95 (PATIENCE 1.2 s), text in line 398; docs/town/PLAY.txt ("Any key skips that")
- **Seen:** 1. First start: "Getting the station ready for your graphics card" with a percentage. This is the long start, so people do something else meanwhile. 2. She presses Alt for Alt+Tab, or the Windows key, or turns the volume up. Each arrives as a pressed InputEventKey. Three seconds into the preparation I sent Alt, Windows key, volume up, Print Screen, Shift and a mouse click, and each one set `skipped = true`. 3. The click on the window with which she comes back would do the same (that Windows passes this click on is from my knowledge of the engine, not tried). 4. The rest of the preparation is left out without a question.
- **What it does to the player:** Without knowing it she loses what the preparation is for. During her first night the picture stops for a moment whenever something new comes into view, just when a scare or a new place appears. The first session decides what she thinks of the game.
- **Proposed:** rehearsal.gd:95: `if event is InputEventKey and event.physical_keycode==KEY_ESCAPE or event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B: skipped = true`. Line 398 and PLAY.txt: "Esc skips this" instead of "Any key". game/tests/rehearsal_test.gd:131-143 presses Space and then needs Esc.

### first_ten-8 · The preparation before the title is broken off by any mouse click, turn of the wheel, volume key or Alt+Tab, although the text only says that a key skips it.

*small, sure 0.7*

- **Where:** game/world/rehearsal.gd:91-95, text in line 398, docs/town/PLAY.txt:14
- **Seen:** First start on her PC: after 1.2 s the screen says "Getting the station ready for your graphics card. Later starts are quicker. Any key skips this, but the picture may then stop for a moment during play." with a percentage. She means to wait, but clicks into the window to bring it to the front, turns the volume up on the keyboard, or changes to another program with Alt+Tab. Line 95 sets skipped for every pressed InputEventKey and InputEventMouseButton; Alt alone is a key and the wheel is a mouse button. The loop ends after the current group of materials (lines 106-121) and the title comes without a word about it. Read in the code, not tried on Windows.
- **What it does to the player:** What was left out is built during play. The file's own header names the moments: the first flashlight and the first look into the hall, which in the introduction is the scene where the lights go out. She did not choose that and does not know why the picture stops.
- **Proposed:** rehearsal.gd:95: `if event is InputEventKey and event.keycode==KEY_SPACE or event is InputEventJoypadButton: skipped = true`, and in line 398 and PLAY.txt:14 "Space skips" instead of "Any key skips". Space is already the game's key for skipping, and game/tests/rehearsal_test.gd:132 presses it, so that test keeps passing.

### speed-7 · In the preparation before the title one step builds the programs of two finishes in six lights within a single frame, so on a slow driver the words, the percentage and the skip key stand still for seconds, and a click made on the frozen icon can cancel the whole preparation.

*small, sure 0.6*

- **Where:** game/world/rehearsal.gd:91-119 and 396-399
- **Seen:** 1. run() starts its clock (line 99) and gathers everything (.84 s here, headless). Then each step draws six pictures of two finishes without a frame in between (lines 111-115). Only after the step come _tell(), a frame, and the look at `skipped`. 2. The first words therefore appear after the first finished step. In the main session's runs with a real GL driver without a card that was 5 to 8 s after the clock started, and the longest step took 57 s against 17 s for the usual one (town/lead/rehearse/*.txt). Those times are far too long for a real card; the ratio of about 3 is the point. 3. An older count gives 1,512 programs before the title (docs/qa/performance.md:49), about 15 per step. At .1 s per program a usual step takes 1.5 s and the longest about 5 s (calculated). 4. A key or click made on the frozen icon waits in the queue and arrives right after gathering. Line 94 ignores it only during the first 1.2 s of the clock. On a PC that gathers longer than that, it sets `skipped`, and all 104 steps are left out before a word was on the screen.
- **What it does to the player:** On a slow driver the percentage moves in jerks and a key seems to do nothing for seconds. Whoever clicked impatiently on the icon of a slow PC loses the preparation without knowing it and gets the stops during play instead, on just the machine that needs it most.
- **Proposed:** In run(): after `_take_over(game)` (line 104) `_clock = Time.get_ticks_usec()`, so that nothing pressed earlier counts. Before line 111 `var since := Time.get_ticks_usec()`, and after line 115, as in warm.gd: `if Time.get_ticks_usec()-since>100000: _tell(); await tree.process_frame; since = Time.get_ticks_usec(); if skipped: break`, written on separate lines so that the break belongs to the check.

### controls-5 · Scrolling with two fingers on a laptop touchpad counts every small message as a whole notch of a wheel.

*hurts, sure 0.72*

- **Where:** game/town/host.gd:1041-1046 (answers); game/ui/documents.gd:827-828 (map, papers); game/art/field_view.gd:465-466
- **Seen:** Precision touchpads send many wheel messages of a fraction of a notch. The engine passes the fraction in event.factor, and nothing in game/ reads it. 1. Answers are on the screen and two fingers slide by the amount of one notch: eight messages of an eighth. Measured: the lit answer goes 0,1,2,0,1,2,0,1, while one mouse notch moves it by one. 2. The lit answer stays lit for 5 seconds, and E or a tap within that time gives it, whatever she is looking at. 3. On the wall map the same small movement goes from zoom 1 through 1.25, 1.56, 1.95, 2.44, 3.05 and 3.81 to the end at 4.2. One mouse notch gives 1.25.
- **What it does to the player:** On a laptop the answers cannot be chosen by scrolling and a wrong one is given easily. In the old exchange a wrong answer costs a minute and the third ends it. The map jumps from the whole county to a few streets and back.
- **Proposed:** One place at the top of main._input: for a pressed wheel button with event.factor below 1, add the factor to a sum kept per direction (cleared when the direction changes or after .3 s). Return without passing the event on until the sum reaches 1, then subtract 1 and let that one event through. A normal mouse has factor 1 and stays as it is.

### controls-7 · The number pad does not answer, although the screen says "Press 1, 2 or 3".

*small, sure 0.92*

- **Where:** game/controls.gd:59-62 (digit); game/town/host.gd:1030 and 1040
- **Seen:** 1. Somebody asks a question, the answers appear with 1, 2, 3 and the line "Press 1, 2 or 3". 2. She presses 1 on the number pad with Num Lock on. digit() returns KEY_KP_1, and host.gd accepts only KEY_1 to KEY_9. Measured: nothing happens. The 1 above the letters answers. 3. On the keypad of the telephone the number pad does work (main.gd:1578), so she has learned that it is good for numbers.
- **What it does to the player:** For somebody whose right hand rests on the number pad the game seems to ignore the answer while a frightened caller waits. There is no sound or word that explains it.
- **Proposed:** controls.gd digit(), after line 60: `if code>=KEY_KP_0 and code<=KEY_KP_9 and event.keycode==code: return (KEY_0+(code-KEY_KP_0)) as Key`. The condition on keycode leaves the pad alone when Num Lock is off. main.gd:1577 then takes the same digits, and 1578 becomes unnecessary.

### controls-8 · A device that reports axes all the time walks and turns her by itself and flips every prompt to controller buttons, and no setting ignores it.

*small, sure 0.8*

- **Where:** game/main.gd:1448-1450; game/dispatcher.gd:329-335 and 428-430; the dead zone in the settings ends at .4
- **Seen:** 1. Pedals, a throttle, a virtual pad or a worn stick is connected, with axes that do not rest at zero. 2. Measured during 2 seconds without touching anything: axes at .36 move her .38 m and turn the view by 29 degrees; axes at 1.0, as pedals or a throttle can rest, move her 2.25 m and turn her by 201 degrees; axes at .20 are harmless. 3. Every report above .32 sets `gamepad = true`. Each key press sets the prompts back to the keyboard and the next report flips them again (measured at .30 to .36). 4. The settings have no switch for controllers, and the largest dead zone does not stop an axis at 1.0.
- **What it does to the player:** With such a device the game cannot be played: the view spins and the names of the keys flicker. Few people are affected, but they will not guess that the pedals under the desk are the reason.
- **Proposed:** Trust a device only after a button on it was pressed. Keep a dictionary `trusted` in main, set by InputEventJoypadButton. main.gd:1448: accept InputEventJoypadMotion only when trusted.has(event.device). dispatcher.gd _stick(): `if not trusted: return Vector2.ZERO`, set by main for player.device. A person with a controller presses A at the title anyway.

### controls-9 · The name "Square stub: EMERGENCY RELEASE, ALL CELLS" runs 85 pixels out of its dark box on the right.

*small, sure 0.94*

- **Where:** game/town/cells/place.gd:376; game/ui/hud.gd:236-245
- **Seen:** 1. In the cells she looks at the square stub, the goal of that part of the mission. 2. The box under the point is always 340 wide (374 with high contrast), except for five names whose width is measured. 3. Measured: the box goes from 470 to 810, the words from 470 to 895. The last 85 pixels stand on the bare picture and the whole line sits off centre. The cause is the fixed width, so it is the same at every window size. Of the names in the 75 steps I looked at, this is the only one that is too long.
- **What it does to the player:** At a tense moment one line looks broken, and its end is hard to read where the wall behind it is bright.
- **Proposed:** hud.gd, after line 242: `width = maxf(width,ceilf(prompt.get_combined_minimum_size().x)+28.)`, for every name. The box then grows with the words and stays centred, because line 243 uses width.

### controls-10 · A click on the wall map during which the pointer moves by 5 points or more sets no pin and says nothing, even when the map cannot be moved.

*small, sure 0.7*

- **Where:** game/ui/documents.gd:825 (`drag_start.distance_to(at) < 5`), 829-831
- **Seen:** 1. The goal says to put a pin in the school. She sweeps to the place and clicks before the hand has come to rest. 2. Measured at zoom 1 with pointer movements of 0, 3 and 4 points between press and release: a pin. With 5, 6, 8, 12 and 20 points: nothing, no sound and no word. The points are those of the 1280x720 picture, so in the 1280x720 window 5 points are 5 real pixels. 3. At zoom 1 the whole map is on the screen and dragging moves nothing, so there is no reason to take the click for a drag.
- **What it does to the player:** Now and then a pin does not go in, although she clicked the right place. A new player concludes that the place was wrong and looks elsewhere on the map.
- **Proposed:** documents.gd:825: `elif drag_start.distance_to(at) < (24. if zoom_factor<=1. else 8.):` and, so that the pin lands where she pressed, `map_pin(drag_start)` in line 826.

### speed-1 · The automatic 3D resolution mistakes the black between two places for a slow card: on a slow PC a first trip throws it from 60 % back to 100 % and blinds it for minutes, and on a quick PC new places first appear blurred.

*hurts, sure 0.95*

- **Where:** game/world/resolution.gd:83-90 (with 117-125 and 140-156); game/town/warm.gd:57-66; game/town/town.gd:75-80 and 178-185
- **Seen:** 3D resolution stands on Automatic, the default (main.gd:25). 1. First night on this PC, first trip to a place. town.gd builds the place in one long frame, and resolution.gd:83 pauses its measuring for one second. 2. warm.gd then draws kind after kind in the black. Each of these frames lasts as long as the driver needs for the new programs. The tree is not paused, and the frame before was long too, so line 83 (delta>.25 and _last<.1) does not hold. Lines 90-97 count these frames as play at a few pictures a second. 3a. Quick card: below 40 % of the wanted rate one look is enough, so 1.00 goes to .75 and then .60. 3b. Slow card that had rightly settled at .60: the looks in the black are slower than the rate at which the way down began (line 149). Lines 151-155 then ignore the next 120 late looks and set the scale back to 1.00. With each further new place the number doubles: 120, 240, 480 looks of 1.5 s. Measured with the real game, headless, with its own resolution.gd, warm.gd and town.go; only the building time of programs and the card's time per picture were played by a wait (town/lead/hunt/speed/probe2.gd and probe2.txt). Quick card, ride to school, 200 ms per program: she sees the school at .60. Slow card (60 ms per picture at 100 %): .60 and 27 ms before the trip, 1.00 with 120 looks to ignore in the black, and 9 s after the arrival still 1.00 and 60 ms per picture.
- **What it does to the player:** The only help a slow PC gets by itself is taken away just when she steps into a new place. Calculated with the game's own rules for an 81-minute night on a card that manages 22 pictures a second at 100 % and 49 at 60 %: about 45 minutes at 22. This uses 29 ms per program (from QA.md:236-239) and program counts per place that I estimated from probe1.txt. With the same values a quick PC shows the first look at every place at 75 % (60 % with slower drivers) and needs 2.5 to 4 minutes to be sharp again. Once the driver has its programs, on the second night, it does not happen. It comes back after a new build or a new graphics driver.
- **Proposed:** resolution.gd, before line 83: `var town = get_parent().get("town")`, and in the condition of line 83 add `or (town and town.travelling)`. The node hangs directly under main, and main.town is a member. travelling is true from the first darkening to the end of the black, also in _draw_unseen after a load. I tried exactly this condition in the same run (hunt/speed/mended.gd): .60 stayed .60 and .75 stayed .75.

### speed-2 · At every start the window shows nothing but the icon for about 10 to 16 seconds in one block, without a word, and whoever clicks or presses a key meanwhile can get "(Not Responding)" from Windows.

*hurts, sure 0.8*

- **Where:** game/project.godot:5-9 (splash = icon.png, main scene = main.tscn); game/main.gd:9-117 (preloads) and 119-210 (_ready without a frame in between)
- **Seen:** 1. Double click: a window with the icon on a dark field. 2. The engine loads main.tscn with everything it preloads. Then main._ready builds station, storm, desk, sound and town up to its first await in line 210. Until then no frame is drawn and Windows gets no answer, because the engine takes window messages only in its main loop, after _ready. Measured here: 5.4 s loading plus 6.5 s _ready = 11.9 s in one block, with 428 MB read (probe2.txt); 16 s in a busier moment (probe1.txt). The delivered Windows program under Wine needed 10.9 s to the title (pack_logs/start_windows_0593503e.log). A hard disk adds about 4 s or more for the 428 MB (calculated). 3. PLAY.txt:13-15 says that the first start takes longer and that any key skips it. So she presses a key or clicks. After about five seconds without an answer Windows greys such a window, writes (Not Responding) and offers to close it.
- **What it does to the player:** The very first impression looks like a crash. Some people will end the program there or start it a second time. Nothing says that something is going on. A good PC will be quicker than this shared machine, one with a slow disk slower. I could not measure a real Windows PC, and the Windows message follows from how Windows treats silent windows; I have not seen it.
- **Proposed:** Smallest: in project.godot:5 a splash picture with one line of text ("High Water Hotline is loading. This can take half a minute.") instead of icon.png. Then call `DisplayServer.force_process_and_drop_events()` in main._ready after lines 136, 138, 140, 143, 146 and 150, so that Windows gets its answer; the longest piece left is the storm with 2.7 s. For the 5.4 s before _ready: a small first scene with the same line of text that loads the 24 big scripts one per frame (list CHUNKS in hunt/speed/probe2.gd, longest 1.1 s) and then changes to main.tscn.

### speed-4 · The advice for slow computers names first a setting that is already off and last the one that saves most, and it leaves out the window reflections.

*small, sure 0.95*

- **Where:** docs/town/PLAY.txt:56-59; game/main.gd:28 (hq_glass false, shadows true, reflections true); game/ui/options.gd:16-22 and 58-62
- **Seen:** Somebody whose picture stutters reads: "turn off Detailed reflections under Picture and Depth of field under Look & movement, then Edge smoothing and Dynamic shadows." 1. Detailed reflections is off by default, so nothing changes. 2. The project measured at the desk that Dynamic shadows removes 504 of 721 draws and 998,856 of 1,601,038 triangles, and that "A smaller picture and no MSAA cannot remove that cost" (docs/qa/performance.md:274-277). So neither the automatic resolution nor Edge smoothing can do the same, but the switch comes last. 3. Window reflections is on by default and doubles the draws in single pictures while she moves: 1,478 instead of about 730 (performance.md:259). PLAY.txt does not name it.
- **What it does to the player:** On a PC that is held up by the number of draws or triangles she tries three switches with little or no gain, and may give up before the fourth, which takes away about two thirds of the work at the desk.
- **Proposed:** PLAY.txt:57-59: "If the picture still stutters, turn off Dynamic shadows, then Window reflections and Edge smoothing, all under Settings, Picture, and then Depth of field under Look & movement." In options.gd:61 add to the hint for Window reflections: "Turning it off helps a slow computer."

### speed-5 · Two picture settings end at the station door: the school and the cells draw the place a second time for their water, and the cells keep two shadow lamps, whatever Window reflections and Dynamic shadows say.

*small, sure 0.85*

- **Where:** game/town/school/place.gd:357-360 and school/mirror.gd:10-35; game/town/cells/mirror.gd:38-61; game/town/cells/place.gd:404 and 408; game/town/kit/place.gd:289; game/main.gd:175-176 and 375-379
- **Seen:** 1. Her PC is slow, so she switches both off. main._ready collects the lamps with shadows once, before any place exists (175-176), and _apply (375-379) switches only those. The setting for reflections reaches only the station (world/station.gd:205). 2. School: as long as she is in the building or at its door the mirror stands on UPDATE_ALWAYS. A second camera draws the place again in every picture, 640x360 in a 16:9 window, with its own 2x smoothing and its own shadow map. The place has about 141,000 triangles (tools/town/school/README.md). 3. Cells: the same while the water is in sight, with a shadow map of 2048 of its own. Two lamps there are made with shadows on (fixtures.gd:329), and each "looks six ways for its shadows" (cells/place.gd:201). With the flashlight on the cells already take 569 draws against the project's budget of 500 (tools/town/cells/README.md). 4. The automatic resolution does not shrink these second pictures either. Their size follows the visible rectangle, not the 3D scale.
- **What it does to the player:** The two switches do little in the two places that draw everything twice. Whoever has a slow PC has nothing left there but the 3D resolution and Edge smoothing. Nobody has measured on a real card how many pictures a second it costs.
- **Proposed:** Hand the two settings on as `calm` is handed on today. main.gd after line 367: `town.mirrors = prefs.reflections; town.casts = prefs.shadows`, with both variables in town.gd beside line 31. town.gd after line 227: `for lamp in place.find_children("*","Light3D",true,false): if lamp.shadow_enabled: lamp.shadow_enabled = casts`. school/place.gd:358: `var wet: bool = town.mirrors and at.x<19. and (...)`. cells/mirror.gd:41: `var seen := allowed and eye!=null and ...`, with `allowed` set from town.mirrors where the mirror is made (cells/place.gd:398-400); river.gdshader:40 can already do without its mirror. This takes effect at the next arrival, which is enough.

### speed-6 · On the first trip to a place the screen is black without any sign for as long as the driver builds its programs, and after that the full length of the travel sounds is waited once more.

*small, sure 0.65*

- **Where:** game/town/town.gd:72-80 and 112-118; game/sound/out_there.gd:517-542 and 609-617; game/town/host.gd:1023 and 1232
- **Seen:** 1. First trip to a new place: the screen goes dark, and the sounds of the way begin (town.gd:72). They run on their own clock during the black. 2. The place is built (.5 to 1.4 s here), then warm.gd has the programs built, for as long as the driver needs. I estimate about 79 programs for the drive and 40 to 73 for most other places: about 2 s at the 29 ms measured with Mesa, 8 s for the drive at 100 ms. 3. Only then does _stay_dark (line 79) begin to count the whole length of the travel sounds, 2.8 to 3.9 s, from zero. While the programs are built the sounds have already advanced by up to .1 s per frame, up to about 1.8 to 2.8 s in all. 4. Meanwhile every key is swallowed (host.gd:1023), the goal line is hidden (host.gd:1232), and no word is on the screen.
- **What it does to the player:** With a slow driver it is black for about 8 to 12 seconds, silent towards the end, and nothing reacts. Shortly after a start that looked frozen this seems like another crash. PLAY.txt:15-16 warns of "some seconds", but the game itself says nothing. How long it takes on a real card has not been measured.
- **Proposed:** town.gd: `var _dark := 0.`; set `_dark = 0.` in line 72; in frame(dt), before the return in line 295, `if travelling: _dark += minf(dt,.1)`; line 79 becomes `_stay_dark(turn,maxf(under-_dark,UNDER))`. In host.frame, after three real seconds of black: `main.hud.caption("","The first time takes a little longer.",main.prefs.caption_size)`, cleared on arrival. The lines at a death already stand on black in this way (host.gd:657-660).

### saves-5 · Once a night has ended, the save she made by hand can no longer be loaded, and the next night deletes it without asking.

*hurts, sure 0.65*

- **Where:** game/main.gd:1266-1270 (command 'night' asks only while the last night is open), 1090; game/ui/menu.gd:98-99; game/record.gd:128 (replace_shift)
- **Seen:** 1. Before the door she uses 'Save the night' or F5 to see the other endings later. 2. The night ends in the morning. 3. The title offers only 'Begin the night'; F9 does nothing there. 4. 'Begin the night' starts at once and the manual save is gone. After a lost night it is the same with 'Start over' and 'New night': no question, and both the manual save and the way behind 'Go back nine minutes' are deleted, while an open night does ask first. Measured: run1.txt parts F and E.
- **What it does to the player:** There are three endings, but whoever saved before the last decision has to play the whole night again to see another. The comment at main.gd:948 shows that Continue is meant to have no way back; nobody tells the player that her own save becomes worthless too.
- **Proposed:** main.gd:1269: 'elif _open_night() or _lost_night() or _has("manual","town"):' with the question 'Start over? The saved nights are lost.' And in menu.gd night(), when no night is open and a manual save exists, one more button 'Load the saved night' whose command in main.gd calls _load_slot("manual","town").

## The night itself (night, host, poles) {story}

### saves-1 · A night begun in the first part goes on in the whole game, but the truck stays locked for good.

*stops_the_game, sure 0.98*

- **Where:** game/town/night.gd:469-470 (_whole_game), 90-102 (_without_yard leaves out line 177, the step that sets truck_key), 834 (refuses); game/town/yard/place.gd:138-143, 168, 224
- **Seen:** 1. She played the first part (26560bd) and starts the whole game; both use the same user folder. 2. The title shows 'Continue' first and lit. She presses it and stands before the south door, 00:18, goal 'Go out to the truck.' 3. She goes out and uses the truck: only the locked sound, not a word, the goal stays. 4. The coin return is empty (the key only shows while box is 'lifted', and here box is ''), the booth has only a tone, and T always answers 'Out in the lot. Past the phone booth, and on around the building.' 5. 'Back to the last call' leads to the same state. Measured with a real save of the first part: run1.txt, part A. A save from the middle of the first part plays through the whole introduction and then stands at the same locked truck: run2.txt in the same folder, part J. tools/town/test_story.gd:1386-1399 misses it because its stand-in sends there:ride without asking the lock.
- **What it does to the player:** Whoever played the first part and presses Continue in the whole game never gets past the yard, and nothing says that only 'Start over' helps.
- **Proposed:** night.gd:470: put both statements into the if: 'first_part = false' and 'state.truck_key = true'. Both callers (_wake and start) run only once the introduction is over, when the key is hers anyway, so this also heals saves that were already continued once. With the key set by hand the truck opened and the drive began (run1.txt, end of part A).

### saves-3 · 'Back to the last call' at home leads not to the call but back into the truck before the rescue she has just finished.

*hurts, sure 0.8*

- **Where:** game/town/night.gd:411-456 (_home: its only mark is at line 454, the very end) and 281-302 ('door': its mark is at line 300); pause menu command 'retry', game/main.gd:1290-1292
- **Seen:** 1. She brings Owen home and writes his name on the sheet; Cal rings (00:44). 2. She opens the pause menu and picks 'Back to the last call', for instance to hear Cal again. The question only says 'What you did since then is lost.' 3. She sits in the truck at 00:18: Owen is back in the school and the sheet is empty. 4. The automatic save is overwritten at once, so Continue leads there too. The same happens after the exchange: on the poles, in the yard and at the desk (03:02-03:05) it goes back to 02:17, before the whole exchange. Measured: run1.txt part D (saved steps 64, 65, 162); the list for all 170 steps comes from retry.py in the same folder.
- **What it does to the player:** A finished rescue, or the whole old exchange with the walk home, has to be played again, about ten to fifteen minutes. There is no way to undo it unless she saved by hand.
- **Proposed:** Do not add a step to the lists, that would shift saves (see the next finding). night.gd _write() (1040-1047): replace the last '_next()' with 'state.step += 1', 'checkpoint.emit()', '_begin()'. night.gd:866: after 'start("door")' also 'checkpoint.emit()'. Both run while an event is being handled, so the save is marked midway and the step begins again after a load. Not tried in the game.

### saves-4 · A save keeps only the number of the story step, so the first update that adds or removes a step can leave saved nights standing still for good.

*hurts, sure 0.82*

- **Where:** game/town/night.gd:493-495 (_step), 631-717 (on), 597-615 (_lost, line 613); promise 'Your saved nights stay.' in tools/town/qa/update.py:60
- **Seen:** 1. She saves in 0593503 in the middle of a list, for example at home during 'desk_sit' (list 'home', step 7). 2. An update puts one more step in front of it, for example another ['mark']. 3. After Continue number 7 is now ['drop']. A load does not call _begin() (only a save made midway does), on() has no branch for set, flag, note, cross, pad, drop, queue, mark, skip or go, and _lost() returns false for them after five seconds. 4. Nobody speaks, nothing rings, goal() is empty, hints() is empty. Read through to the end, not measured. The delivered version alone does not show it: its lists and those of the first part still fit each other.
- **What it does to the player:** After a small update a saved night can be dead at a silent desk; only 'Back to the last call' gets it moving. The repairs that come out of this hunt are the likely cause.
- **Proposed:** night.gd:613: '_: return false' becomes '"wait": return false'. The other kinds then fall through to _begin(), and a shifted save goes on by itself after five silent seconds. In the normal run such steps never stay current, so nothing else changes. Also put repairs into existing steps instead of inserting new ones.

### saves-6 · A save during the fall of the bridge or during the six sirens skips that moment after Continue.

*small, sure 0.93*

- **Where:** game/town/night.gd:139-140 and 1036-1038 (the effect is given once, the save stands on the wait after it); game/town/exchange/place.gd:390 and 405-407
- **Seen:** Bridge: 1. The nine seconds in which it goes have begun and she saves or leaves. 2. After Continue the lamps over there burn on without a sound until the twelve seconds of waiting are over, then all eight are dark at once and the driver says 'Just saw the bridge go out in my mirror.' Sirens: 1. She turns the brass key and saves or leaves within the next 38 seconds. 2. After Continue all six lights in the window are on, no siren is heard, and the goal is already 'Go home along the poles.' Measured: run2.txt part I and run1.txt part X.
- **What it does to the player:** She misses the event the introduction builds up to, or the climax of the exchange. It only happens if she saves or leaves inside those seconds.
- **Proposed:** exchange/place.gd:390: '"turned":turned' becomes '"turned":turned and sung'; she turns the key once more and hears all six. Bridge: give night.gd a restore(data) that calls super(data) and then, if state.list is 'handover', state.step is above 0 and the step before is ['call','_bridge_goes'], does 'state.step -= 1' and 'works.due.push_front("begin")'. Neither was tried in the game.

### saves-8 · On the way home along the poles, the name that was being called during a save is called twice after Continue.

*small, sure 0.95*

- **Where:** game/town/poles/place.gd:155-163 (dump and restore forget _said), 141-142 (heard)
- **Seen:** 1. She walks along the poles; 'Owen Marr.' 'Here.' is being spoken and she saves. 2. After Continue the story finishes the line: 'Here.' 3. The place has set _said back to _over, so heard() ignores it and the lamp does not go out. 4. frame() calls the same name again: 'Owen Marr.' 'Here.' Measured: run1.txt part P.
- **What it does to the player:** The roll call, one of the strongest moments of the end, stumbles once: a name answers twice. Nothing is lost.
- **Proposed:** poles/place.gd:159: '_said = _over', and after it: if _over<names().size() and night.works.saying holds an entry whose scene is names()[_over], then '_said = _over+1'. The line that is finished then counts as the name. Not tried in the game.

### first_ten-1 · Kit's only direction to the truck is wrong: he sends her past the phone booth and round the building, but the truck stands on this side of the booth.

*hurts, sure 0.9*

- **Where:** game/town/night.gd:1011 and 1016 (desk_truck_1); text docs/town/night.txt:396 and game/town/lines.json:369; truck game/town/yard/ground.gd:15
- **Seen:** At about 8:59 the goal becomes "Go out to the truck." She presses T in the station, or waits 30 s there, or waits 30 s in the yard. Each time she hears "Out in the lot. Past the phone booth, and on around the building." (b.log 538.86, 573.16, 585.36). All three hint steps are this same line until she has driven once. It was true for the old parking place north-east behind the house (7.8, -5.9). The line was written on 23 Dec at 18:51; commit 9cb68ce moved the truck at 21:54 to the west lot (-10.6, 6.6). The booth is at (-8.2, 1.2), so coming from the steps she reaches the truck about 5 m before the booth. Whoever follows the words walks past the booth, north and round to the east side, where only dark water is. From the door she sees neither: truck door 10.2 m away and 108 degrees to the right, booth 11.3 m and 134 degrees. "Under the light", which he says just before, also fits the lamp at the locked gate straight ahead (7.4 m). In fairness: some minutes earlier she passed the truck at 4 to 5 m on her way to the booth, and whoever remembers that needs no hint.
- **What it does to the player:** The first time she has to find something outside on her own, the only help leads away from it. It costs time and her trust in T.
- **Proposed:** New sentence for desk_truck_1, for example "Down the steps and to your right. She's in the lot, under the lamp.", recorded anew as t_desk_truck_1_0. Without a new recording: let desk_truck_1 in docs/town/night.txt:396 and game/town/lines.json:369 reuse owen_drive_0 ("The truck's out there, under the light."), which is at least not wrong, and let the goal in night.gd:901 and 956 read "Go out to the truck, to the right of the steps." while _knows_the_way() is false (tools/town/test_story.gd:1370 checks the goal there).

### first_ten-2 · If her eyes already rest on the wall map (or on the window) when he asks her to look there, the game does not notice and seems to hang.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:569-573 and 586-596 (_watch); the steps in game/town/night.gd:126 and 134
- **Seen:** During the bus call and his words after it (55 s) she looks round, and her eyes rest on the big wall map. Then he asks "Now. What's on the wall to your right?" and the goal says "Look at the map on the wall to your right." She is doing just that, and nothing happens. A look is reported only in the tick in which _eye_for passes .6 s. A new step clears _told but not _eye_for, so a look older than .6 s never counts. Run 1 (a.log 39 to 89): 47 s with the eyes on the map, a little sway of the hand included; after 30 s and on T he only repeats the question; from the chair no E is offered (3.57 m, REMOTE map 3.2). Looking away for a second and back goes on at once. The same holds at 4:11 for "Now look out of the window": the window is straight ahead of the chair, and whoever has been looking out since before "There. That's the job." waits 20 s after his last word until still:20 helps, or has to press E there.
- **What it does to the player:** The goal asks for what she is doing, Kit repeats it, and the game does not move. A newcomer takes that for a hang, two and four minutes into the night.
- **Proposed:** host.gd, in the block `if step!=_step:` (lines 569-573): add one line `_eye_for = 0.`. A look that goes on then counts .6 s after he has begun to ask; state.early already lets him finish his sentence first.

### first_ten-3 · The flashlight, the radio and the yellow coat offer E from the first second, and for five minutes pressing it does nothing at all.

*hurts, sure 0.85*

- **Where:** game/town/host.gd:893 (flashlight, handset), 31 (coat in WORDS), 762 and 884 (_learn, fresh)
- **Seen:** The night begins at the south door. On the way to the ringing phone she passes the yellow coat and the hooks with the flashlight and the radio. The screen says "E Yellow coat" and "E Flashlight and radio". She presses E: no sound, no word, nothing is taken (a.log 5.69 to 13.02). She presses again at the flashlight, and now the key is gone from the prompt and only "Flashlight and radio" is left, because vain presses use up the two times that the key is shown. At 5:00 he says "There's a flashlight and a radio on the wall by the hall", and at that hook the prompt no longer has a key. Other things without a use yet get no word at all by the game's own rule (STILL, and the tape deck with "Nothing on it yet" in word()).
- **What it does to the player:** The first things a horror player reaches for are dead. In the first ten seconds the game teaches her that E does nothing, and later the key is missing where it is needed.
- **Proposed:** host.gd:893: `if id in ["flashlight","handset"]: return WORDS[id] if "use:flashlight" in main.shift.waits_for() else ""`. Next to it: `if id=="coat" and not _replies("use:coat"): return ""`. host.gd:762: `if word(id)!="": _learn(id)`.

### first_ten-4 · A wrong pin that she sets while he is still talking gets no answer at all, neither then nor afterwards.

*hurts, sure 0.85*

- **Where:** game/town/night.gd:755 (_reply)
- **Seen:** At 2:32 he asks for the pin: two sentences, 13.6 s, ending with "It's only a wrong one that costs you a minute." She has listened well, opens the map and pins at once, for example Quarry Bridge. `if busy(): return` drops the event. Run 1 (a.log 99.89 to 126.22), pin 1.2 s after he had begun: the pin stands on the map, no word, no minute, the counter of mistakes stays empty, then 14 s of silence after he has finished, with the goal unchanged. A right pin at the same moment counts at once. The same gap is open for about 4 s after each wrong pin (his answer), about 6 s after Quarry, and while he says "Pin first. Then take the truck."
- **What it does to the player:** He has just said that a wrong one costs a minute, and nothing happens. She takes the pin for right and waits for him, or thinks the map is broken. It hits the quick and attentive players.
- **Proposed:** night.gd:755: instead of `if busy(): return` write `if busy():`, below it `if not event.begins_with("pin:"): return`, then `_cut(_anyone)`, as story.gd:627 does when she answers while he is still asking. Only in _reply(); the same line in _free() (880) should stay, because there the red phone may be speaking.

### first_ten-5 · "Look out of the window." disappears .6 seconds after the first glance, before there is anything to see, and the goal line then stays empty for 46 seconds.

*hurts, sure 0.65*

- **Where:** game/town/night.gd:134-140 and goal() at 946-962
- **Seen:** b.log: the goal appears at 4:16.6. At 4:19.2 she has looked out for .6 s and it is gone, after 2.6 s on the screen. Nothing is to be seen yet: 3.5 s of clacks and a second of rain, at 4:23.8 the bell across the river, and from 4:28 to 4:32 the row of lamps on the far bank goes out one by one, 9 to 12.5 s after her look. Then Cal, Kit and a phone outside speak; the next goal stands at 5:05.6. In between T brings only "[ Behind him, a pipe knocks. ]" (266.8) and E on the flashlight does nothing. In fairness: the bell and the siren come from the side of the window and may call her back, and while she looks at the wall clock the lamps stay at the edge of the picture.
- **What it does to the player:** Whoever sees the task vanish takes it for done, turns to look for the next thing and misses the one picture that shows what her first call was for. PLAY.txt promises that what to do next stands in the upper left corner, and there it is empty.
- **Proposed:** night.gd:137, 138 and 140: `["until",12,"Look out of the window."]`, `["wait",1,"Look out of the window."]`, `["wait",12,"Look out of the window."]`; in goal() one more branch: `"until","wait": return step[2] if step.size()>2 else ""`. The line then stays until Cal speaks, and the timing of the scene does not change.

### first_ten-6 · Between writing the date (0:51) and the goal at the map (2:23) she does one single thing in 92 seconds; two thirds of the first five minutes are listening.

*hurts, sure 0.5*

- **Where:** game/town/night.gd:117-126 (intro_lines, until 3, intro_clock, red phone, intro_notyet)
- **Seen:** Measured in b.log, table in seconds.txt: date written 0:51.1; "Six lines..." 12.6 s; the clock runs 3.7 s; "Hear that? That's the clock..." 9.0 s; the red phone rings at 1:16.4, goal at 1:21.4; lifted 1:24.6; bus call 34.8 s; silence 5.0 s; "Put it down. Breathe..." 15.0 s; his question 3.1 s; goal 2:23.2. That is 30 s and 59 s without anything to do, with one lifted receiver between them. Up to "Get up" (5:06) it is 204 of 306 s. The clock talk comes when nothing can be done, and the red phone waits for its end. Space skips single lines, but a newcomer will hardly skip his instructions.
- **What it does to the player:** Here an impatient player gets bored, before the first task has been solved. The call itself carries the story and should stay; the nine seconds about the clock can go elsewhere.
- **Proposed:** Take the step `["say","intro_clock"]` out (night.gd:119) and put its two lines into the scene intro_cider directly behind "Cider Bridge." (docs/town/night.txt, game/town/lines.json). There the clock has just clacked because of her own pin, and she can already open the green book and dial while he talks. No new recording, 9 s less before the red phone. Whoever lets him take the call over would not hear it then.

### first_ten-7 · The bolt of the south door says nothing while the door is shut; his answers come only when she hits the leaf beside it.

*small, sure 0.85*

- **Where:** game/town/night.gd:646
- **Seen:** She tries the door she has come in by, or at 8:28 (goal "Put a pin in the school, Bellwether Elementary.") she hurries to the door as she has learned it: "turn the bolt and open the door". Her eyes are on the bolt and the screen says "E Bolt". The press sends use:bolt (host.gd:770-775), and night.gd:646 asks only for use:door, so there is no word and no sound. A hand's width beside it, on the leaf, the same press says "Not yet. You only just got here." or "Pin first. Then take the truck." Everywhere else both names stand together (night.gd:319, 1268, 1285, 1318). The bolt even has its own small light, because it "is what a hand goes for" (game/town/hub/south.gd:149). Tried in run 1 only in the first seconds of the night (a.log 15.56), before he answers at any door; the later moments are read in the code.
- **What it does to the player:** The door seems broken just when she wants to hurry to Owen, and she does not get the answer that was recorded for this press.
- **Proposed:** night.gd:646: `if event in ["use:door","use:bolt"] and state.way=="" and state.speaker and state.finale=="":`. The last scenes that wait for the bolt all have a finale set and are not touched.

### goals_b-1 · If she walks to the glass while Kit's last call is still ringing, the scene at the last door is over before it begins: no voices, only "All right."

*hurts, sure 0.9*

- **Where:** game/town/host.gd:569-584 (_watch, _deepest); night.gd:295-301 and 1319; the step "Answer the phone." after her own red call
- **Seen:** 1. Her own voice says "Whatever you do, don't open the door." The night sets finale to "knock" (night.gd:295) and only then does the beige phone ring (296). From that ring on the figure stands behind the glass. 2. She walks down the hall to look at it (z beyond 4.6). host.gd:582 already counts _deepest, although its own comment at line 106 says "since the knock". 3. She goes back, answers, looks at the door and says "A yellow coat." Kit hangs up and _knock begins. A step change clears _told but not _deepest. 4. As soon as she faces the desk, did:turn_away fires, and night.gd:1319 starts "shut". Measured from step161: 1.9 s after her answer he says "All right.", with none of the six lines at the door spoken (state.knock 0), and the clock runs to 03:32. Control run with the same movements but without the walk: the scene stays open (door:22).
- **What it does to the player:** The curious player, the one the figure is meant for, loses the climax of the night: "There's a bolt", Ora, Dell, Alice and Owen's "That's not anybody". The game answers a decision she has not made. The bolt still turns afterwards, but nobody tells her so. The robots cannot see this: they never walk to the door during the ringing, and a load clears _deepest (host.gd:268).
- **Proposed:** host.gd, in the block "if step!=_step" after line 572: add "_deepest = 0.". It then counts from the knock on, as the comment says. The way out through "opened" keeps working, because she stands at the door when that step begins.

### goals_b-3 · At the last door he says "Turn it on." although her flashlight is already burning, and "There you are." never comes.

*hurts, sure 0.9*

- **Where:** game/town/night.gd:1069-1072 (_knock) and 1311-1323 (_at_the_door); host.gd:1066-1074 and 355-361
- **Seen:** 1. She walks home along the poles with her light on. It stays on through the yard into the hall (town.gd carries it over). 2. Kit hangs up, three knocks. She stands in the hall with her light on the glass. 3. Ten seconds later he says "Turn it on." It is on. The flag door_light is only set by pressing the key (host.gd:1073). By the code it also stays unset when the light goes out at the desk by itself and comes back when she gets up. 4. If she does nothing, the other voices follow and "There you are." never comes (measured from step159, a whole minute). If she presses F as told, it gets dark. Only F twice and a second look at the glass bring the line (measured).
- **What it does to the player:** He asks for what she has already done, and obeying him makes it dark. The answer to her light on the glass, one of the four "There you are." in the design, is missing for everybody who comes home with the light on. The tests miss it because the robot's torch is off in every saved step from 60 on.
- **Proposed:** night.gd _knock(): add "if host!=null and host.main.player.torch.visible: flag(\"door_light\")" (host can be null in tests). In "still:10", before line 1322: "if _speakers()[state.knock]==\"intro_light\" and has(\"door_light\"): state.knock += 1". host.gd after line 572: "_eye_for = 0.", so that eyes already resting on the glass count again.

