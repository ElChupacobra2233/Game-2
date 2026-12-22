extends "field.gd"
## Drive the large-print map with a full tin and an active intercept. Start
## on the physical survey or use --flat for the larger desk controls.

const TITLES:={"Cider":Vector2(.534,.546),"Pine Rest":Vector2(.615,.333),
	"Ridge":Vector2(.71,.196),"Quarry":Vector2(.567,.721)}

func open_chart() -> bool:
	if not await aim_field("Cider"): return false
	await use()
	return check(game.modal==("map" if flat else "atlas"),"Open desk survey")

func read_chart() -> bool:
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	return check(game.modal=="map" and game.documents.reading,"Read map transcript")

func place(uv:Vector2) -> bool:
	if game.modal=="atlas": return await mark_position(uv)
	return await mark_paper(uv)

func titles() -> bool:
	if not await open_chart(): return false
	for area in TITLES:
		if not await place(TITLES[area]): return false
		var point:String="Pine" if area=="Pine Rest" else area
		if not check(game.shift.state.pin==point,"Find the lettering of "+area): return false
	var earlier:Array=game.items.markers.duplicate(true)
	if not await place(TARGETS.Cider) or not await read_chart(): return false
	for area in TITLES:
		if not check(control("pin|"+area).text=="Lift "+area,"Recognize earlier pin at "+area): return false
	if not await select_action("pin|Cider"): return false
	if not check(game.items.markers==earlier and game.shift.state.pin=="Quarry","Remove only the newest of two Cider pins"): return false
	if not check("Quarry Bridge" in game.hud.alert.text,"Use Vega's full crossing name in the confirmation"): return false
	await capture("named-stops")
	if pad: await press(JOY_BUTTON_DPAD_LEFT)
	else: await tap(KEY_LEFT)
	if not check(focus()=="pin|Pine Rest" and game.items.trace=="","Navigate pin controls without adding a route"): return false
	if pad: await press(JOY_BUTTON_DPAD_RIGHT)
	else: await tap(KEY_RIGHT)
	if not check(focus()=="pin|Cider" and game.items.trace=="","Return to Cider without changing trace"): return false
	for area in TITLES:
		if not await select_action("pin|"+area): return false
		if not check(control("pin|"+area).text=="Pin "+area,"Lift at exact printed name of "+area): return false
	if not await reconcile([]): return false
	await dismiss()
	return true

func full_tin() -> bool:
	if not await open_chart(): return false
	if not flat:
		if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
		else: await tap(KEY_SPACE)
	# Two distinct pins at high magnification fall within a single pickup
	# radius at normal scale. Select the one nearest the point.
	for step in 3:
		if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
		else: await tap(KEY_EQUAL)
	if not await mark_paper(Vector2(.405,.49)): return false
	var first:Array=game.items.markers.duplicate(true)
	if not await mark_paper(Vector2(.423,.49)): return false
	if not check(game.items.markers.size()==2,"Place close pins under magnification"): return false
	var second:Array=game.items.markers[-1]
	for step in 3:
		if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
		else: await tap(KEY_MINUS)
	var nearest:=Vector2(second[0],second[1])
	var previous:=Vector2(first[0][0],first[0][1])
	if not check(nearest.distance_to(previous)<.023,"Both close pins within normal reach"): return false
	if not await mark_paper(nearest): return false
	if not check(game.items.markers==first,"Lift nearest after returning to normal scale"): return false
	if not await mark_paper(previous) or not await reconcile([]): return false
	for y in 4:
		for i in 6:
			var x:=i if y%2==0 else 5-i
			if not await mark_paper(Vector2(.11+.05*x,.62+.08*y)): return false
	if not check(game.items.markers.size()==24 and game.shift.state.pin=="other","Use all pins west of the crossings"): return false
	if not await read_chart(): return false
	await quicksave()
	await load_manual()
	if not check(game.documents.reading and control("pin|last").text=="Lift last (24)","Resume a full tin in large print"): return false
	var packed:Array=game.items.markers.duplicate(true)
	if not await select_action("pin|Cider"): return false
	if not check("Pin tin empty" in game.hud.alert.text and game.items.markers==packed,"Keep the full tin message and all existing pins"): return false
	await capture("no-pins-left")
	if not await select_action("pin|last"): return false
	packed.pop_back()
	if not check(game.items.markers==packed,"Recover one anonymous pin"): return false
	if not await select_action("pin|Cider"): return false
	if not check(game.shift.state.pin=="Cider" and game.items.markers.size()==24,"Reuse the last pin on a crossing"): return false
	for i in 24:
		if not await select_action("pin|last"): return false
	if not check(control("pin|last").disabled and focus()=="read","Return focus when no pins remain"): return false
	if not check("No pins on the map" in game.hud.alert.text,"Distinguish an empty board from an empty tin"): return false
	if not await reconcile([]): return false
	await dismiss()
	return true

func evidence() -> Array:
	var s:Dictionary=game.shift.state
	var clues:={}
	for cue in s.seen:
		if cue.begins_with("heard:"): clues[cue]=s.seen[cue]
	return [s.intercept_eta,s.choices,s.originals,s.records,s.voice_log,s.changed,s.bus_result,clues,s.read].duplicate(true)

func rescue() -> bool:
	if not await prepare_shift() or not await answer_red("bus"): return false
	if not await open_chart() or not await place(TITLES.Cider): return false
	await dismiss()
	if not await radio("155.7","intercept"): return false
	await skip_speech()
	var s:Dictionary=game.shift.state
	if not check(s.intercept_eta>game.shift.time and not game.shift.town.available.police,"Vega dispatched to the named crossing"): return false
	if not check(s.records.bus=="bus_saved" and s.originals.bus==["bus_river","bus_saved"],"Both versions of the future exist"): return false
	var under_way:=evidence()
	if not await open_chart() or not await read_chart(): return false
	if not await select_action("pin|Cider") or not await reconcile([]): return false
	if not check(evidence()==under_way and not game.shift.town.available.police,"Lifting the pin preserves the intercept, ETA and both tapes"): return false
	await dismiss()
	if not await advance("medic") or not await answer_red("medic"): return false
	if not await radio("154.3","fire_run") or not await answer_back("medic",720): return false
	if not await advance("relay",["2174"]): return false
	if not only_cal(): return false
	if not check(s.bus_result=="saved" and s.voice_log.has("bus"),"Intercept succeeds without a pin and the report arrives"): return false
	var confirmed:=evidence()
	if not await open_chart() or not await read_chart(): return false
	if not await select_action("pin|Cider") or not await select_action("pin|last"): return false
	await quicksave()
	await load_manual()
	if not await reconcile([]): return false
	return check(evidence()==confirmed,"New pin, removal and reload preserve completed rescue and all recordings")

func exercise_scene() -> void:
	if not await select_action("new"): return
	await frames(430)
	if not await titles(): return
	if not await full_tin(): return
	captures="" # The rest of the route compares simulation state.
	if not await rescue(): return
	await dismiss()
	check(game.modal=="" and game.shift.ringing=="red","Ready to take the next call")
