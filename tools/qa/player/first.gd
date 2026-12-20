extends "play.gd"
## Unskipped first shift, beginning with an empty profile and the production
## controls. This measures scripted interactions, not a human solving time.
const FREQUENCIES := ["155.7","154.3","162.4","150.9"]
var first_frame: int
var spoken: Array[String] = []

func default_controls() -> bool:
	return true

func elapsed() -> float:
	return (Engine.get_process_frames()-first_frame)/60.0

func snapshot(id: String) -> void:
	var task: String = game.hud.objective.text if game.hud.objective.visible else ""
	print("%6.2f   %s   %-25s  %s"%[elapsed(),game.clock_text(),id,task])
	await capture(id)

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

func read_map(location: String, point: Vector2) -> bool:
	if not await walk(2.08,1.30): return false
	if not await hands_on("map"): return false
	if not check(game.modal=="map","Read the wall map"): return false
	await frames(224)
	if not await mark_paper(point): return false
	if not check(game.shift.state.pin==location,"Place a marker at "+location): return false
	await snapshot("pin-"+location)
	await dismiss()
	await frames(25)
	if not await walk(0,1.24): return false
	if not await hands_on("directory"): return false
	await frames(180)
	await snapshot("directory-"+location)
	await dismiss()
	return true

func tune(n: int) -> bool:
	if not await hands_on("radio"): return false
	if not check(game.equipment_view=="radio","Physical radio"): return false
	if pad:
		var from := FREQUENCIES.find(game.items.frequency)
		await navigate(JOY_BUTTON_RIGHT_SHOULDER,posmod(n-from,4))
	else:
		await tap(KEY_1+n)
	await frames(66)
	await snapshot("vhf-"+FREQUENCIES[n])
	return check(game.items.frequency==FREQUENCIES[n],"Selected "+FREQUENCIES[n])

func phone(number: String) -> bool:
	if not await hands_on("beige"): return false
	if not check(game.equipment_view=="dial","Physical telephone"): return false
	var index := 4 # The 5 key carries the tactile locator.
	for k in number:
		if pad:
			var target := "123456789*0#".find(k)
			var delta := Vector2i(target%3,target/3)-Vector2i(index%3,index/3)
			await navigate(JOY_BUTTON_DPAD_RIGHT if delta.x>0 else JOY_BUTTON_DPAD_LEFT,absi(delta.x))
			await navigate(JOY_BUTTON_DPAD_DOWN if delta.y>0 else JOY_BUTTON_DPAD_UP,absi(delta.y))
			index=target
			await use()
		else:
			await tap(KEY_0+int(k))
		await frames(19)
	if not check(game.console.digits==number,"Dial "+number+" on the desk phone"): return false
	await snapshot("dial-"+number)
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_ENTER)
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

func report(id: String) -> bool:
	if not await select_action("act|advance"): return false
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
	if not check("Restart" in game.hud.prompt.text,"Playing handover has a restart prompt"): return false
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
	await snapshot("future-time")
	await dismiss()
	if not await read_map("Cider",Vector2(.537,.5)): return false
	if not await phone("2174"): return false
	if not await select_action("act|bus_clue"): return false
	if not await speech(): return false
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
	if not await select_action("act|replay:bus"): return false
	if not await speech(): return false
	return check("bus_saved_2" in spoken,"Hear what the detour means to Medic 3")

func rescue_units() -> bool:
	if not await report("medic"): return false
	if not guide("00:12"): return false
	if not await tune(1): return false
	if not await select_action("act|fire_run"): return false
	if not await speech(): return false
	await dismiss()
	check(game.shift.state.medic_route=="catwalk","Fire 2 approaches on foot")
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
	if not await terminal(): return false
	return check(game.shift.state.relay_eta>0,"Vega is on the way")

func last_call() -> bool:
	if not await report("self"): return false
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
	if not check(await rescue_units(),"Assist Amos and Tess"): return
	check(await last_call(),"Resolve the shift with the old register")
	print("Complete foreground lines ",spoken.size()," / fixed simulation seconds ",snappedf(elapsed(),.1))
