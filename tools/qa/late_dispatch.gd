extends "player/first.gd"
## Optional battery rehearsal. Start each route in an unbriefed, dark station.
## After restoring the specified clock edge, use real equipment inputs and
## complete recorded lines. The known route measures access, not player skill.
##
## godot --headless --fixed-fps 60 --path game -s ../tools/qa/late_dispatch.gd
## Repeat with -- --extended --pad --size=1280x800.
var point:Dictionary

func exercise_scene() -> void:
	if "--extended" in OS.get_cmdline_user_args():
		save_prefix="campaign_"
		if not await select_action("campaign_menu"): return
		if not await select_action("campaign_new"): return
	else:
		if not await select_action("new"): return
	await frames(65)
	if not check(game._save("manual"),"Seed a seated dispatcher"): return
	point=game.record.read(game._slot("manual"))
	game.dialogue.started.connect(mark_line)
	if not await ridge(): return
	if not await missed_both(): return
	await late_bus()

func start_at(offset:float) -> void:
	var shift=game.shift.get_script().new()
	shift.act("breaker")
	shift.tick(offset)
	point.shift=shift.dump()
	game.begin(point.duplicate(true))
	first_frame=Engine.get_process_frames()
	spoken.clear()
	await frames(58)
	check(not game.shift.power and game.shift.state.read.is_empty(),"No prior calls and on battery")
	print("Start ",state())

func hear(take:String) -> bool:
	if not await speech(): return false
	print(game.clock_text(),"   ",take,"   ",game.shift.objective)
	return check(take in spoken,"Complete playback of "+take)

func key_fits(id:String) -> bool:
	var b:=control("act|"+id)
	if not check(b!=null,"Visible "+id): return false
	var f:=b.get_theme_font("font")
	var fs:=b.get_theme_font_size("font_size")
	var room:float=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x
	var width:float=f.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	return check(width<=room,"Full command without wrap "+id)

func ridge() -> bool:
	# The bus has fallen. Both routes to Amos are available for one minute.
	await start_at(1500.1)
	if not await interact("red") or not await hear("medic_bridge_2"): return false
	await dismiss()
	await frames(20)
	if not check(game.shift.ringing=="beige","Ora calling after the bus falls"): return false
	if not await interact("beige") or not await hear("clinic_after_loss_1"): return false
	if not key_fits("motel_clinic"): return false
	await capture("late-van")
	await dismiss()
	await frames(16)
	if not await terminal(): return false
	var face:String=game.console.screen_text.text
	if not check("3103 BY 00:13" in face and "6211 BY 00:16:30" in face,"Two battery routes"): return false
	await capture("late-crt")
	await dismiss()
	await frames(16)
	if not await dial("3103") or not await hear("medic_present_0"): return false
	if not key_fits("medic_go"): return false
	await capture("late-ambulance")
	if not await select_action("act|medic_go"): return false
	print("Ridge order ",game.clock_text()," ETA ",game.shift._clock(game.shift.state.medic_eta,true))
	if not check(game.shift._medic_safe() and not game.shift._bus_safe(),"The Ridge can still help Amos"): return false
	await dismiss()
	await frames(16)
	return true

func missed_both() -> bool:
	await start_at(1860.1)
	if not await terminal(): return false
	for event in ["bus","medic"]:
		if not await select_action("act|debrief:"+event): return false
		if not await hear(event+"_lost_0"): return false
	await dismiss()
	await frames(24)
	return check(game.shift.state.medic_result=="lost" and game.shift.state.bus_result=="lost" and
		game.shift.time<1890.,"Recover both reports before Tess calls")

func late_bus() -> bool:
	# Vega can no longer reach School Turn. No room count or Pine Rest pin.
	await start_at(1391.)
	if not await interact("red") or not await hear("bus_river_7"): return false
	await dismiss()
	if not await interact("red") or not await hear("medic_bridge_2"): return false
	await dismiss()
	await frames(20)
	if not check("00:12" in game.shift.objective,"Deadline after both forecasts"): return false
	if not await desk_chart("index"): return false
	await frames(224)
	if not await mark_paper(Vector2(.537,.5)): return false
	if not check(game.shift.state.pin=="Cider","Record the crossing without dispatching"): return false
	await dismiss()
	await frames(24)
	if not await hands_on("directory"): return false
	await frames(180)
	await dismiss()
	await frames(24)
	if game.shift.ringing=="beige":
		if not await interact("beige") or not await hear("motel_alarm_1"): return false
		await dismiss()
	if not await dial("2174") or not await hear("bus_repeat_0"): return false
	if not await select_action("act|bus_clue") or not await hear("bus_clue_0"): return false
	if not await select_action("act|bus_hazard"): return false
	if not await select_action("act|crossing:Cider") or not await hear("cross_cider_0"): return false
	if not key_fits("bus_warn"): return false
	await capture("late-ridge")
	if not await select_action("act|bus_warn"): return false
	print("Detour ",game.clock_text(),"   seconds remaining %.2f"%(1500.-game.shift.time))
	if not await hear("bus_warn_0"): return false
	await dismiss()
	await frames(30)
	return check(game.shift._bus_safe() and game.shift.state.records.medic=="medic_blocked",
		"The changed forecast still needs an oxygen route")
