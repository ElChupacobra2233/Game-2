extends "first.gd"
## Optional first shift with Show current task disabled. The controller
## route calls Cal before the alarm and checks focus again after his reply.

func guide(term: String) -> bool:
	return check(not game.prefs.guide and not game.hud.objective.visible,"No task overlay at "+term)

func handover() -> bool:
	if not await super.handover(): return false
	if not check("EXT2174" in game.console.screen_text.text and "3 ROOMS" in game.console.screen_text.text,"Filed rooms and bus extension"): return false
	await dismiss()
	if not await phone("2174"): return false
	if not check("cal_early_1" in spoken and game.shift._seen("heard:cal_early_1"),"Listen to Cal while loading"): return false
	await dismiss()
	if not await terminal(): return false
	return check(game.shift.time < 960. and control("act|advance")!=null,"Leave the desk available after the early cab")

func exercise_scene() -> void:
	if not await select_action("settings"): return
	if pad: await navigate(JOY_BUTTON_RIGHT_SHOULDER,3)
	elif not await select_action("tab|3"): return
	if not await select_action("toggle|guide"): return
	if not await select_action("back"): return
	if not check(game.menu.active=="title" and not game.prefs.guide,"Persist hidden tasks through settings"): return
	await super.exercise_scene()

func select_action(id: String) -> bool:
	if not await super.select_action(id): return false
	if id == "act|bus_clue" and pad:
		# Let Cal's answer unlock the pin, then press A without navigating.
		if not await speech(): return false
		if not check(focus()==id and "repeat" in control(id).text,"Cal's readback stays a question after answering"): return false
		await press(JOY_BUTTON_A)
		if not await speech(): return false
		if not check(spoken.count("bus_clue_0")==2 and game.shift.state.bus_readback=="" and game.shift.state.records.bus=="bus_river","Additional A only repeats the route before E2 readback"): return false
		print("Repeated A only repeats Cal's answer (E2 pin)")
	return true
