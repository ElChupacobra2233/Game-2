extends "field.gd"
## An interrupted motel call should leave the dispatcher a way to confirm the
## count. The player can still file directly and a wrong answer remains useful.

func reminder() -> void:
	await frames(8)
	var label:Label=game.hud.objective
	check(label.visible and "6211" in label.text and "confirm" in label.text,"Suggest a return call on the visible task")
	check("suite" not in label.text and "three" not in label.text and "husband" not in label.text,"Keep the correction private")
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	check(game.modal=="notes" and game.documents.journal_task.text==label.text,"Same callback in the notebook")
	await dismiss()

func interrupted_bus() -> void:
	if not await interact("red"):return
	if not await aim_field("Cider"):return
	await use()
	await frames(4)
	if not check(game.modal=="atlas" and game.items.receiver=="red","Open the chart before Cal speaks"):return
	await dismiss()
	await dismiss()
	await frames(8)
	var label:Label=game.hud.objective
	if not check(not game.shift.state.seen.has("heard:bus_river_1"),"Drop the line before the driver identifies the hazard"):return
	check(label.visible and "Replay Bus 7" in label.text and "directory" in label.text and "00:12" in label.text,"Find a number or replay the interrupted tape")
	check("bridge" not in label.text and "Cider" not in label.text,"Consulting the map cannot reveal the hazard")
	if not await interact("directory"):return
	await dismiss()
	await frames(8)
	check(label.visible and "Replay Bus 7" in label.text and "155.7" in label.text and "00:10" in label.text and "00:12" in label.text,"Preserve both deadlines alongside the replay")
	if not await dial("2174"):return
	for step in ["bus_hazard","crossing:Cider","bus_warn"]:
		if not await select_action("act|"+step):return
	await dismiss()
	check(game.shift.state.records.bus=="bus_saved" and "bus_river" in game.shift.state.originals.bus,"Immediate rescue with an earlier copy")
	check(not game.shift.state.seen.has("heard:bus_river_1") and "Replay Bus 7" not in game.shift.objective,"Rescue does not require playback")

func exercise_scene() -> void:
	if not await select_action("new"): return
	await frames(410)
	if not await interact("tape"): return
	await skip_speech()
	if not await radio("155.7","checkin"): return
	await skip_speech()
	if not await aim_field("Pine"): return
	await use()
	await frames(25)
	await dismiss()
	if not await interact("directory"):return
	await dismiss()
	check("6211" not in game.hud.objective.text,"Find the original number in the directory")
	if not await dial("6211"):return
	await frames(25)
	if not check(game.dialogue.current.get("id")=="motel_0","First answer mentions possible rooms"): return
	await dismiss()
	await reminder()
	await quicksave()
	if not await interact("crt"): return
	if not await select_action("act|file_count"): return
	check(game.shift.state.filing and "Enter" in game.shift.objective,"Still offer the count form")
	if not await select_action("act|file:4"): return
	if not check(game.shift.state.seen.has("suite_occupied") and control("act|file")!=null,"Office suite correction leaves the right answer available"): return
	if not await select_action("act|file_back"): return
	await dismiss()
	check("CRT" in game.hud.objective.text,"Do not request another call after the correction")
	await load_manual()
	await reminder()
	if not await dial("6211"):return
	await frames(28)
	check(control("act|motel_patient")==null,"No early personal question")
	await finish_line()
	await frames(15)
	if not check(game.dialogue.current.get("id")=="motel_1","Ora begins to correct herself"): return
	await dismiss()
	await reminder()
	if not await dial("6211"):return
	for i in 1500:
		if not game.dialogue.busy(): break
		await process_frame
	if not check(game.shift.state.seen.has("heard_motel") and control("act|motel_patient")!=null,"Hear the complete correction"): return
	await dismiss()
	check("CRT" in game.hud.objective.text,"Guide the count to the terminal")
	if not await interact("crt"): return
	if not await select_action("act|file_count"): return
	if not await select_action("act|file"): return
	check(game.shift.state.warmup,"File the verified three rooms")
	if not await select_action("act|advance"):return
	if not check(game.shift.ringing=="red" and "6211" not in game.shift.objective,"Bus supersedes motel training"):return
	await interrupted_bus()
