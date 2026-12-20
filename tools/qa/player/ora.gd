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
	check(game.shift.ringing=="red" and "6211" not in game.shift.objective,"Bus supersedes motel training")
