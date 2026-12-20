extends "player/campaign.gd"
## Opt-in input checks for the county archive. Seed three shift snapshots from
## normal dispatch actions. After loading each snapshot, all terminal work,
## recording selection, caption skips, manual save and restore use input events.
##
## godot --headless --fixed-fps 60 --path game -s ../tools/qa/duty_tapes.gd
## Repeat with -- --pad --physical --size=1280x800 and -- --arrows.
## --arrows uses keyboard arrows and Enter for the late tape filter and rows.
const Campaign := preload("res://campaign/campaign.gd")
const Fixture := preload("res://tests/campaign_fixture.gd")
const JUNE := "act|transfer:2"
var seat: Dictionary

func exercise_scene() -> void:
	if not await enter_extended(): return
	if not check(game._save("manual"),"Seed a seated operator"): return
	seat=game.record.read(game._slot("manual"))
	if not await scrolled_comparison(): return
	if not await scrolled_replay(): return
	await full_archive()

func open_records(route) -> bool:
	var point:=seat.duplicate(true)
	point.shift=route.dump()
	game.begin(point)
	await frames(60)
	return await interact("crt")

func open_messages(route) -> bool:
	if not await open_records(route): return false
	return await select_action("act|mailbox")

func scrolled_comparison() -> bool:
	# Keep the first bus, both forecasts, the early access check and
	# the crew's report together, well below the most recent records.
	var route:=Campaign.new()
	Fixture.until(route,960.)
	Fixture.receive(route)
	Fixture.acts(route,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
	Fixture.until(route,1095.)
	Fixture.acts(route,["replay:bus","dial:3103","ridge_access","heard:ridge_access_1","hangup"])
	Fixture.until(route,1320.)
	Fixture.receive(route)
	Fixture.acts(route,["radio:154.3","fire_run"])
	Fixture.until(route,1890.)
	Fixture.receive(route)
	Fixture.until(route,2430.)
	Fixture.route(route,"return")
	Fixture.receive(route)
	if not await open_records(route): return false
	for n in range(1,9):
		if "ridge_recording" in game.console.current_options: break
		if not await select_action("act|page:"+str(n)): return false
	for action in ["act|ridge_recording","act|debrief:medic","act|replay:bus","act|earlier:bus:0","act|brief"]:
		var row:=control(action)
		if not check(row!=null,"Early tape listed "+action): return false
		var page:ScrollContainer=row.get_parent().get_parent()
		if not await select_action(action): return false
		await frames(12)
		if not check(is_instance_valid(page) and focus()==action,"Keep the focused tape "+action): return false
		var offset:=page.scroll_vertical
		if not check(offset>0 and game.dialogue.busy(),"Audible below the fold "+action): return false
		await skip_speech()
		if not check(is_instance_valid(page) and page.scroll_vertical==offset and focus()==action,
			"Same row after playback %s at %d"%[action,offset]): return false
	await dismiss()
	return check("return" in game.shift.state.active and not game.shift._solved("return"),
		"Playing the ambulance report leaves the live gate order alone")

func hear_dress() -> bool:
	await frames(15)
	if not check(game.dialogue.current.get("id")=="c2_transfer_0","First hydro handover"): return false
	for _i in 3:
		await finish_line()
		await frames(14)
	return check(game.dialogue.current.get("id")=="c2_transfer_3","June remembers the blue dress")

func scrolled_replay() -> bool:
	# The disputed gate request arrives almost two hours after the clue.
	var route:=Campaign.new()
	Fixture.opening(route,"call","crew","none")
	Fixture.route(route,"return")
	Fixture.receive(route)
	if not await open_messages(route): return false
	var row:=control(JUNE)
	if not check(row!=null,"June listed alongside messages"): return false
	var page:ScrollContainer=row.get_parent().get_parent()
	if not await select_action(JUNE): return false
	if not check(is_instance_valid(page),"Keep the same list during playback"): return false
	var offset:=page.scroll_vertical
	check(offset>0 and focus()==JUNE,"First tape below the fold")
	if not await hear_dress(): return false
	await capture("archive-june")
	await finish_line()
	await frames(14)
	check(game.dialogue.current.get("id")=="c2_transfer_loss_0","Tess addendum in original context")
	await skip_speech()
	check(is_instance_valid(page) and page.scroll_vertical==offset and focus()==JUNE,
		"Keep the focused row and scroll offset %d after playback"%offset)
	if not await select_action("act|mail_back"): return false
	await dismiss()
	return check("return" in game.shift.state.active and not game.shift._solved("return"),
		"The gate order still needs a decision")

func choose_tape(action:String) -> bool:
	# Keep the same 28-step mouse and D-pad limit as other player routes.
	if pad or "--arrows" not in OS.get_cmdline_user_args():
		return await select_action(action)
	for taps in 7:
		if focus()==action:
			print(action," in ",taps," Down taps")
			await tap(KEY_ENTER)
			await frames(4)
			return true
		await tap(KEY_DOWN)
	return check(false,"Keyboard reaches "+action+" within six steps")

func full_archive() -> void:
	var route:=Campaign.new()
	Fixture.opening(route)
	Fixture.route(route,"roll")
	Fixture.respond(route,"roll",Fixture.BEST.roll)
	route.act("dub:matched")
	for topic in route._checkins.values():
		var via:String=topic.via
		var contact:=("radio:" if "." in via else "dial:")+via
		Fixture.acts(route,[contact,"personal:"+topic.id,"hangup"])
	Fixture.until(route,12895.) # 03:21:55, before the final overlapping call.
	if not await open_messages(route): return
	var all_rows:Dictionary=game.console.current_options
	check(all_rows.size()==35,"Five transfers and all 28 calls on file")
	if not await choose_tape("act|mail_tapes"): return
	check(game.console.current_options.size()==7 and "mail_all" in game.console.current_options,
		"Show five field handovers")
	if not await choose_tape(JUNE) or not await hear_dress(): return
	await capture("archive-tapes")
	await skip_speech()
	check(focus()==JUNE,"Press again to replay")
	if not await choose_tape(JUNE) or not await hear_dress(): return
	await quicksave()
	await load_manual()
	await frames(20)
	check(game.modal=="crt" and game.dialogue.current.get("id")=="c2_transfer_3","Restore exact sentence")
	await finish_line()
	await frames(30)
	check(not game.dialogue.busy(),"No loss addendum when Tess lived")
	check("mail_all" in game.console.current_options,"Restore filtered tapes")
	if not await choose_tape("act|mail_all"): return
	check(game.console.current_options==all_rows,"Back to chronological records")
	if not await select_action("act|mail_back"): return
	if not await select_action("act|brief"): return
	await frames(14)
	check(game.dialogue.current.get("id")=="c6_transfer_0","Current handover available separately")
	await skip_speech()
	await dismiss()
