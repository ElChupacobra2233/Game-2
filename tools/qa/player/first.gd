extends "play.gd"
## Unskipped first shift, beginning with an empty profile and the production
## controls. This measures scripted interactions, not a human solving time.
var rabbit := "--rabbit" in OS.get_cmdline_user_args()
var details := "--details" in OS.get_cmdline_user_args()
var desk_route := "--seated" in OS.get_cmdline_user_args()
var first_frame: int
var spoken: Array[String] = []

func default_controls() -> bool:
	return true

func elapsed() -> float:
	return (Engine.get_process_frames()-first_frame)/60.0

func snapshot(id: String) -> void:
	var task: String = game.hud.objective.text if game.hud.objective.visible else ""
	print("%6.2f   %s   %-25s  %s"%[elapsed(),game.clock_text(),id,task])
	if not rabbit or id.begins_with("rabbit-"): await capture(id)

func mark_line(id: String, who: String, words: String) -> void:
	spoken.append(id)
	if verbose: print("  %6.2f   %s   %s   %s   %s"%[elapsed(),game.clock_text(),id,who,words])

func speech() -> bool:
	for _i in 5400:
		if not game.dialogue.busy():
			await frames(8)
			return true
		if game.hud.objective.visible:
			return check(false,"Do not show a later instruction over speech")
		await frames(1)
	return check(false,"Finish the conversation")

func guide(term: String) -> bool:
	var label: Label = game.hud.objective
	return check(label.visible and term.to_lower() in label.text.to_lower(),"Visible guidance includes "+term)

func hands_on(id: String) -> bool:
	if not await look_at_object(id): return false
	await frames(35)
	if not check(game.hud.prompt_bg.visible,"Visible interaction prompt for "+id): return false
	await use()
	await frames(24)
	return true

func desk_chart(location: String) -> bool:
	if not check(game.player.seated,"Consult the field copy without standing"): return false
	var survey=game.papers.survey
	var target:Vector3=survey.to_global(survey.point(Vector2(.46,.54)))
	await glance(target-game.player.camera.global_position)
	await frames(35)
	if not check(game.player.target=="atlas" and game.hud.prompt_bg.visible,"Reach the folded survey from the chair"): return false
	await use()
	await frames(24)
	if not check(game.modal=="atlas" and game.field_view.visible,"Read the folded desk copy"): return false
	if location=="Cider":
		if pad: await press(JOY_BUTTON_DPAD_UP)
		else: await tap(KEY_Q)
		if not check(game.documents.active=="crossings","Consult the crossing drawings"): return false
		await frames(185)
		await snapshot("crossing-card")
		if pad: await press(JOY_BUTTON_DPAD_UP)
		else: await tap(KEY_Q)
		if pad: await navigate(JOY_BUTTON_DPAD_RIGHT,2)
		else: await choose("road|E2")
		if not check(game.documents.trace=="E2" and game.shift.state.pin=="Pine","Trace the rail crossing before changing the marker"): return false
	else:
		if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
		else: await tap(KEY_SPACE)
		if not check(game.modal=="map" and game.documents.active=="map","Read the road index"): return false
	return true

func read_map(location: String, point: Vector2) -> bool:
	if desk_route:
		if not await desk_chart(location): return false
	else:
		if not await walk(2.08,1.30): return false
		if not await hands_on("map"): return false
		if not check(game.modal=="map","Read the wall map"): return false
	await frames(224)
	if not await mark_paper(point): return false
	if not check(game.shift.state.pin==location,"Place a marker at "+location): return false
	await snapshot("pin-"+location)
	await dismiss()
	await frames(25)
	if not desk_route and not await walk(0,1.24): return false
	if not await hands_on("directory"): return false
	await frames(180)
	await snapshot("directory-"+location)
	await dismiss()
	return true

func tune(n: int) -> bool:
	if not await hands_on("radio"): return false
	if not check(game.equipment_view=="radio","Physical radio"): return false
	await turn_radio(n)
	await frames(66)
	await snapshot("vhf-"+FREQUENCIES[n])
	return check(game.items.frequency==FREQUENCIES[n],"Selected "+FREQUENCIES[n])

func phone(number: String) -> bool:
	if not await hands_on("beige"): return false
	if not check(game.equipment_view=="dial","Physical telephone"): return false
	await enter_digits(number,19)
	if not check(game.console.digits==number,"Dial "+number+" on the desk phone"): return false
	await snapshot("dial-"+number)
	await place_call()
	await frames(24)
	if not check(game.modal=="call" and game.items.number==number,"Reach "+number): return false
	await snapshot("answer-"+number)
	if number=="6211":
		check(control("act|motel_patient")==null,"Ora has not mentioned her husband yet")
	if not await speech(): return false
	if number=="6211":
		check(control("act|motel_patient")!=null,"Ask about the occupied suite after hearing Ora")
	return true

func terminal() -> bool:
	if not await hands_on("crt"): return false
	await frames(50)
	return check(game.modal=="crt" and game.equipment_view=="crt","Read the physical CRT")

func pick_up(phone: String) -> bool:
	return await hands_on(phone)

func hear_out() -> bool:
	return await speech()

## Everybody whose call she takes, in order. Who has been asked already on
## the same number has nothing to ring about.
func callers() -> Array:
	return ["medic","0188","relay"] if rabbit else ["medic","2174","0188","relay"]

func reach_report(id: String) -> bool:
	# Whoever rings back ends a wait before the next forecast does.
	for who in callers() if id=="relay" else []:
		if who in ["medic","relay"]: continue
		if not await select_action("act|advance"): return false
		if not await answer_back(who): return false
		await snapshot("back-"+who)
		if not await terminal(): return false
	return await select_action("act|advance")

func report(id: String) -> bool:
	if not await reach_report(id): return false
	await frames(90)
	if not check(game.shift.ringing=="red" and game.hud.bell.visible,"Red line rings for "+id): return false
	await snapshot("alert-"+id)
	if not check(not game.dialogue.busy(),"Report clear of the incoming "+id+" call"): return false
	if id=="relay":
		for cue in ["bus_confirm_0","medic_confirm_0"]:
			check(spoken.count(cue)==1,"Hear one report before the exchange call • "+cue)
	elif id=="self":
		check(spoken.count("relay_thanks_0")==1,"Hear Tess before the last call")
	if not await hands_on("red"): return false
	if not check(game.items.receiver=="red" and game.shift.state.read.has(id),"Answer "+id): return false
	await snapshot("line-"+id)
	if not await speech(): return false
	await frames(64)
	check(not game.hud.objective.visible,"No next direction until the handset is returned")
	await dismiss()
	await frames(30)
	await snapshot("after-"+id)
	return check(game.items.receiver=="" and game.modal=="","Return red handset")

func handover() -> bool:
	if not await select_action("new"): return false
	first_frame=Engine.get_process_frames()
	game.dialogue.started.connect(mark_line)
	await frames(132)
	check(game.hud.intro.visible and not game.hud.objective.visible,"Title unobscured by initial task")
	await snapshot("title-card")
	await frames(244)
	if not guide("cassette"): return false
	if not await hands_on("tape"): return false
	if not check("Rewind" in game.hud.prompt.text and "Stop" in game.hud.prompt.text,"Playing handover shows both Rewind and Stop"): return false
	await snapshot("kit-playing")
	if not await speech(): return false
	if not guide("155.7"): return false
	await snapshot("after-handover")
	if not await tune(0): return false
	if not await select_action("act|checkin"): return false
	if not await speech(): return false
	await dismiss()
	await frames(20)
	if not guide("Pine Rest"): return false
	if not await read_map("Pine",Vector2(.64,.38)): return false
	if not await hands_on("photo"): return false
	if not check(game.documents.active=="photo","Two telephonists in the old photograph"): return false
	await frames(150)
	await snapshot("original-print")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(game.documents.reading and control("aim|orchard")==null,"No approach prompt during handover")
	await dismiss()
	if details:
		if not await walk(.08,6.87): return false
		if not await clock_card(false): return false
		if not await walk(0,1.24): return false
		if desk_route:
			if pad: await press(JOY_BUTTON_DPAD_DOWN)
			else: await tap(KEY_C)
			await frames(50)
	if not await phone("6211"): return false
	await dismiss()
	await frames(20)
	if not guide("CRT"): return false
	if not await terminal(): return false
	if not await select_action("act|file_count"): return false
	await snapshot("file-rooms")
	if not await select_action("act|file"): return false
	await frames(66)
	return check(game.shift.state.warmup and game.shift.time<960,"File before first red call")

func rescue_bus() -> bool:
	if not await report("bus"): return false
	if not guide("bridge"): return false
	for line in ["bus_river_0","bus_river_3","bus_river_4","bus_river_5"]:
		check(line in spoken,"Received clue "+line)
	if not await hands_on("clock"): return false
	await snapshot("local-clock")
	if not await terminal(): return false
	check("00:12" in game.shift.screen and game.clock_text().begins_with("00:03"),"Stamped call is in the future")
	check("TAPE  BELL  2 BLASTS  BINS" in game.console.screen_text.text,"The audible clues stay together on the CRT")
	await snapshot("future-time")
	await dismiss()
	if not await read_map("Cider",Vector2(.537,.5)): return false
	if not await phone("2174"): return false
	if not check(control("act|bus_mark")==null,"The initial call has no independent witness yet"): return false
	if not await select_action("act|bus_clue"): return false
	if not await speech(): return false
	var mark:=control("act|bus_mark")
	if not check(mark!=null and "E2" in mark.text and "Cider" in mark.text,"Read back the corroborated index mark"): return false
	if desk_route:
		await snapshot("crossing-readback")
		if not await select_action("act|bus_mark"): return false
	else:
		if not await select_action("act|bus_hazard"): return false
		await snapshot("crossing-decision")
		if not await select_action("act|crossing:Cider"): return false
	if not await speech(): return false
	if not check(game.shift.state.records.bus=="bus_river","Driver awaits a detour"): return false
	await snapshot("route-decision")
	if not await select_action("act|bus_warn"): return false
	if not await speech(): return false
	await dismiss()
	await frames(22)
	if not guide("CRT"): return false
	if not await terminal(): return false
	await snapshot("changed-recording")
	if not check(control("act|earlier:bus:0")!=null,"Original retained alongside revision"): return false
	if not check(not game.profile.earned.has("OVERDUB"),"The original and a dispatch do not complete the comparison"): return false
	if not await select_action("act|replay:bus"): return false
	if not check(not game.profile.earned.has("OVERDUB"),"Selecting the revised tape is only the start"): return false
	if not await speech(): return false
	if not check(spoken.slice(-3)==["bus_saved_1","bus_saved_2","bus_saved_3"],"Cal counts nine, sees lights and hears the horn"): return false
	await frames(61)
	return check(game.profile.earned.has("OVERDUB"),"The full incoming call and revised tape earn the comparison")

func ask_about_access() -> bool:
	# Only the logging terminal suggests this call. Complete it before
	# standby and leave the normal Medic 3 timing and priorities in place.
	var offer:String=game.console.screen_text.text
	if not check("RIDGE ACCESS" in offer and "3103" in offer,"Offer on the revised call"): return false
	var start:float=game.shift.time
	await dismiss()
	if not await phone("3103"): return false
	if not await select_action("act|ridge_access"): return false
	if not await speech(): return false
	if not check("ridge_access_1" in spoken and game.shift._seen("pipe_walk"),"Lenora’s answer goes on the sheet"): return false
	await dismiss()
	if not await terminal(): return false
	if not check("RIDGE ACCESS" not in game.console.screen_text.text,"The notice has cleared"): return false
	print("Ridge access and back at CRT ",game.clock_text()," in ",snappedf(game.shift.time-start,.01)," s")
	if not await select_action("act|ridge_recording"): return false
	if not await speech(): return false
	return check(spoken.count("ridge_access_1")==2,"One requested replay on the CRT")

func compare_keys() -> bool:
	if not await select_action("act|pair"): return false
	var before: int = game.shift.state.choices.size()
	if not check(game.modal=="pair" and game.console.screen_text.text.count("2174")==2,"The line test compares two calls to Bus 7"): return false
	for row in ["set","repeat"]:
		if not await select_action("act|"+row): return false
		for _i in 420:
			if game.director.pair.digits.length()==4: break
			await frames(1)
		if not check(game.director.pair.digits=="2174" and game.items.receiver=="","Hear all four "+row+" digits with the receiver down"): return false
		await snapshot("line-check-"+row)
		for _i in 240:
			if not game.director.pair.playing: break
			await frames(1)
	check(game.profile.earned.has("IDLE_PAIR"),"Listen to both sets of keys")
	check(game.shift.state.choices.size()==before,"Playback never orders another intervention")
	if not await select_action("act|back_log"): return false
	return check(game.modal=="crt","Return from the line test to the call log")

func ask_about_children() -> bool:
	# Leave the radio dispatch intact and let the old forecast stamp pass
	# in the room. Standby would skip this optional gap before Tess rings.
	if not check(not "CALL BACK 2174" in game.shift.screen,"No callback before the bus arrives"): return false
	for _wait in 210:
		if game.shift.time>=1522: break
		await frames(60)
	if not check("CALL BACK 2174" in game.shift.screen and game.shift.state.bus_result=="saved","Bus report opens Cal’s callback"): return false
	if not await terminal(): return false
	await snapshot("rabbit-log")
	await dismiss()
	if not await phone("2174"): return false
	var command:="act|cal_aftermath"
	var prompt:=control(command)
	if not check(is_instance_valid(prompt) and "children" in prompt.text and not "Replay" in prompt.text,"Ask about the children once"): return false
	if not await select_action(command): return false
	if not await speech(): return false
	if not check(spoken.count("cal_aftermath_0")==1 and spoken.count("cal_aftermath_1")==1,"Hear Cal remember the passenger"): return false
	prompt=control(command)
	if not check(is_instance_valid(prompt) and "Replay" in prompt.text,"Repeat is explicit"): return false
	await snapshot("rabbit-replay")
	if not await select_action(command): return false
	if not await speech(): return false
	if not check(spoken.count("cal_aftermath_0")==2 and spoken.count("cal_aftermath_1")==2,"One requested replay"): return false
	await dismiss()
	return check(not "CALL BACK 2174" in game.shift.screen and game.shift.state.medic_route=="catwalk","Retire note without changing the oxygen run")

func rescue_units() -> bool:
	if not await report("medic"): return false
	if not guide("00:12"): return false
	if not await tune(1): return false
	if not await select_action("act|fire_run"): return false
	if not await speech(): return false
	await dismiss()
	check(game.shift.state.medic_route=="catwalk","Fire 2 approaches on foot")
	if not await answer_back("medic",720): return false
	await snapshot("back-medic")
	if rabbit and not await ask_about_children(): return false
	if not await walk(2.18,2.04): return false
	if not await hands_on("archive"): return false
	if not check(game.modal=="archive","Review the old register"): return false
	await frames(300)
	await snapshot("exhibit")
	await dismiss()
	if not await walk(0,1.24): return false
	if not await tune(3): return false
	if not await select_action("act|dead_air"): return false
	if not await speech(): return false
	await dismiss()
	if not await terminal(): return false
	if not await report("relay"): return false
	if not guide("154.3"): return false
	if not await tune(1): return false
	if not await select_action("act|relay_guide"): return false
	if not await speech(): return false
	if not check("relay_guide_0" in spoken and "relay_guide_1" in spoken,"Hear Tess warn about the meter and photo"): return false
	await dismiss()
	await frames(20)
	if not guide("photo"): return false
	if not await hands_on("photo"): return false
	await frames(154)
	await snapshot("empty-steps")
	if not await tag_exchange(): return false
	if not await tune(0): return false
	if not await select_action("act|relay_police"): return false
	if not await speech(): return false
	await dismiss()
	if not await answer_back("relay",720): return false
	await snapshot("back-relay")
	if details:
		await frames(650)
		if not await walk(.08,6.87): return false
		if not await clock_card(true): return false
		if not await walk(0,1.24): return false
	if not await terminal(): return false
	if details and not await compare_keys(): return false
	return check(game.shift.state.relay_eta>0,"Vega is on the way")

func last_call() -> bool:
	if not await report("self"): return false
	if not check(rang_back==callers(),"Everybody rang back once: "+str(rang_back)): return false
	for i in 240:
		if game.shift.horror==5: break
		await frames(1)
	if not check(game.shift.horror==5,"Wait for the three knocks"): return false
	if not await walk(0,6.8): return false
	if not await hands_on("peephole"): return false
	await frames(72)
	await snapshot("opposite-desk")
	if not await speech(): return false
	await dismiss()
	if not await hands_on("door"): return false
	if not await select_action("act|readback"): return false
	return await wait_end_card("first_entry")

func exercise_scene() -> void:
	if not check(await handover(),"Complete handover with fresh defaults"): return
	if not check(await rescue_bus(),"Identify the crossing and reroute the bus"): return
	if "--ridge-access" in OS.get_cmdline_user_args() and not await ask_about_access(): return
	if desk_route:
		check(game.player.seated and (details or steps==0),"Solve the opening calls from the dispatch chair")
	if not check(await rescue_units(),"Assist Amos and Tess"): return
	check(await last_call(),"Resolve the shift with the old register")
	print("Complete foreground lines ",spoken.size()," / fixed simulation seconds ",snappedf(elapsed(),.1))
