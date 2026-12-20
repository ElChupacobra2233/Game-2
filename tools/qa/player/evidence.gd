extends "night.gd"
## Track two physical clues in addition to the normal emergency route.
## Both phone calls use the number pad and leave the live shift running.

func test_tower(src: int,stage: String) -> bool:
	if not await enter_line_room(): return false
	if not await walk(3.22,5.91): return false
	if not await work_at("patch"): return false
	if pad:
		await board_down(src-1)
		await press(JOY_BUTTON_Y)
	else: await board_click(-.91,src-1)
	await frames(19)
	if not check(game.shift.state.lamp.stage==stage and game.shift.state.patch[src-1]==3,"TEST follows the live tower patch • "+stage): return false
	await capture("carrier-"+stage)
	await dismiss()
	if not await walk(2.18,6.08): return false
	return await leave_line_room()

func sight(pane: String,stage: String,caption: String="") -> bool:
	# Aim at two panes in succession without moving the player's feet.
	var target := Vector3(-3.65,1.63,.1) if pane=="west" else Vector3(-2.58,1.63,-1.65)
	await glance(target-game.player.camera.global_position)
	if not check(game.player.target=="window","Reach the "+pane+" bank of windows"): return false
	await use()
	await frames(42)
	if not check(game.modal=="window" and game.window_pane==pane and game.player.cinematic,"Look through the "+pane+" window"): return false
	if not check(game.shift.state.lamp.stage==stage,"Look "+pane+" during "+stage): return false
	var at: Vector3 = game.player.camera.global_position
	check(at.x < -3. if pane=="west" else at.z < -1.,"Use the correct lens pose")
	if not caption.is_empty():
		check(game.hud.alert.visible and caption in game.hud.alert.text,"Caption the "+pane+" signal • "+caption)
	await capture("window-"+pane+"-"+stage)
	if stage=="seen":
		var snapshot: Dictionary = game.shift.state.lamp.duplicate()
		await quicksave()
		await dismiss()
		await load_manual()
		await frames(10)
		if not check(game.modal=="window" and game.window_pane=="north" and game.player.camera.global_position.distance_to(at)<.1,"Restore the ridge view on the west side of the desk"): return false
		if not check(game.shift.state.lamp==snapshot,"Restoring the lens does not retrigger the pulse"): return false
	await dismiss()
	return check(game.modal=="" and not game.player.cinematic,"Leave the "+pane+" window")

func visit_corner() -> bool:
	return await walk(-2.59,1.24) and await walk(-2.59,.07)

func leave_corner() -> bool:
	return await walk(-2.59,1.24) and await walk(0,1.24)

func trace_tower() -> bool:
	var src: int = game.shift.state.lamp.source
	if not check(src in [1,5] and game.shift.state.lamp.stage=="ready","Carrier available after patching the tower"): return false
	if not await test_tower(src,"ridge"): return false
	if not await visit_corner(): return false
	if not await sight("west","ridge"): return false
	if not await sight("north","seen","Two white lamps"): return false
	if not await leave_corner(): return false
	if not await test_tower(src,"lot"): return false
	if not await visit_corner(): return false
	if not await sight("north","lot","Only the red"): return false
	if not await sight("west","booth","0188"): return false
	if pad: await press(JOY_BUTTON_BACK)
	else: await tap(KEY_TAB)
	await frames(6)
	if not check(game.modal=="notes" and not game.documents.log_voices,"Open the shift log at the window"): return false
	var note: Label = game.documents.journal_rows.get_child(0)
	if not check(note.is_visible_in_tree() and "0188" in note.text and "TEST OFF" in note.text,"Write down the unlisted number for later"): return false
	await capture("booth-log")
	await dismiss()
	if not await leave_corner(): return false
	if not await dial("0188"): return false
	if not check(game.shift.state.lamp.stage=="done" and game.shift.state.voice=="booth","Opening the line extinguishes the booth lamps"): return false
	for _i in 720:
		if game.dialogue.current.get("id","")=="booth_2": break
		await frames(1)
	if not check(game.dialogue.current.get("id","")=="booth_2","Cal sees his own bus on the Ridge"): return false
	await capture("booth-cal")
	await skip_speech()
	await dismiss()
	return true

func deck_key(code: Key, action: JoyButton) -> void:
	if pad: await press(action)
	else: await tap(code)

func compare_cassette() -> bool:
	await glance(Vector3(-.295,.801,.055)-game.player.camera.global_position)
	if not check(game.player.target=="dub","Aim at the county cassette beside the monitor"): return false
	await frames(18)
	await use()
	await frames(24)
	if not check(game.modal=="dub" and game.player.cinematic,"Load the field recording at the desk"): return false
	await deck_key(KEY_TAB,JOY_BUTTON_Y)
	await deck_key(KEY_RIGHT,JOY_BUTTON_DPAD_RIGHT)
	await deck_key(KEY_RIGHT,JOY_BUTTON_DPAD_RIGHT)
	await deck_key(KEY_ENTER,JOY_BUTTON_RIGHT_SHOULDER)
	if not check(game.items.dub.track==1 and game.items.dub.counter==12.0 and not game.items.dub.marked,"The reply alone is insufficient to establish the time"): return false
	await capture("cassette-unverified")
	await deck_key(KEY_TAB,JOY_BUTTON_Y)
	await deck_key(KEY_SPACE,JOY_BUTTON_A)
	await frames(90)
	await deck_key(KEY_S,JOY_BUTTON_X)
	var parked: float = game.items.dub.counter
	if not check(game.items.dub.track==0 and parked>13. and parked<14. and int(game.items.dub.read)&4!=0,"Hear Glen on LINE at the matching counter"): return false
	await capture("cassette-line")
	await quicksave()
	await dismiss()
	await load_manual()
	if not check(game.modal=="dub" and game.items.dub.track==0 and is_equal_approx(game.items.dub.counter,parked),"Load the stopped cassette at the same counter"): return false
	await deck_key(KEY_TAB,JOY_BUTTON_Y)
	if not check(game.items.dub.track==1 and is_equal_approx(game.items.dub.counter,parked),"Compare DESK without losing the selected passage"): return false
	await deck_key(KEY_SPACE,JOY_BUTTON_A)
	await frames(123)
	await deck_key(KEY_ENTER,JOY_BUTTON_RIGHT_SHOULDER)
	if not check(game.items.dub.marked and game.shift.state.flags.get("dub_matched",false),"Authenticate the 00:46 recording"): return false
	await capture("cassette-matched")
	await dismiss()
	if not await interact("crt"): return false
	if not await select_action("act|dub:desk3"): return false
	if not check(game.dialogue.current.get("id","").begins_with("c3_dub_desk3"),"Replay the reply from the terminal"): return false
	await skip_speech()
	await dismiss()
	if not await dial("5036"): return false
	if not await select_action("act|personal:c3_check_dub"): return false
	if not check(game.shift.state.checkins.has("c3_check_dub") and control("act|personal:c3_check_dub")==null,"Ask Lyle about the return bus exactly once"): return false
	await capture("cassette-lyle")
	await skip_speech()
	await dismiss()
	return true

func rescue_case(id: String) -> bool:
	if id=="badge" and not await compare_cassette(): return false
	if not await super.rescue_case(id): return false
	if id=="tower": return await trace_tower()
	return true
