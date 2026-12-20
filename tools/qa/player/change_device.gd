extends "first.gd"
## Both directions of the handoff over a live call must preserve the line and typed notes.
func journal_hint() -> String:
	for text in game.documents.find_children("*","Label",true,false):
		if text.is_visible_in_tree() and "Close" in text.text:
			return text.text
	return "None"

func check_hint(step: String, controller: bool) -> bool:
	await frames(6)
	var hint:=journal_hint()
	print(step," • gamepad ",game.gamepad," • hint ",hint)
	return check(game.gamepad==controller and (("Scroll the log" in hint) if controller else ("Esc" in hint)),step)

func speech() -> bool:
	if game.dialogue.current.get("id","")=="motel_0":
		await press(JOY_BUTTON_BACK)
		if not check(game.modal=="notes","Use controller to open notes on Line 1"):return false
		await check_hint("Open with controller",true)
		await click(game.documents.editor.get_global_rect().get_center())
		await type_text("ora 3")
		check("ora 3" in game.items.notes,"Type in the journal")
		await check_hint("Switch to keyboard",false)
		await tap(KEY_TAB)
		if not check(game.modal=="call","Return to beige line"):return false
		await tap(KEY_TAB)
		await check_hint("Open with keyboard",false)
		await press(JOY_BUTTON_DPAD_UP)
		await check_hint("Switch to controller",true)
		await press(JOY_BUTTON_B)
		if not check(game.modal=="call" and game.items.receiver=="beige" and game.dialogue.busy(),"Leave the active call connected"): return false
	return await super.speech()

func exercise_scene() -> void:
	if not await handover():return
	check(game.modal=="crt","Finish handover after changing input")
