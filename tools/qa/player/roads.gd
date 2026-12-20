extends "play.gd"
## Act on the reference pages exclusively through Godot input events. Tracing
## must never mutate bridge choice, clue state or a player's pin coordinates.
func default_controls()->bool: return true

func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not check(game.in_game,"New shift"): return
	if not await walk(1.94,1.27) or not await interact("map"): return
	var sheet=game.documents
	var old_pin=game.shift.state.pin
	check(sheet.trace=="" and sheet.active=="map","Unmarked wall index")
	if pad:
		await press(JOY_BUTTON_DPAD_RIGHT)
		await press(JOY_BUTTON_DPAD_RIGHT)
	else: await choose("road|E2")
	check(sheet.trace=="E2" and game.items.trace=="E2","Select grid E2")
	check(sheet.sheet.get_child_count()==1 and sheet.sheet.get_child(0).mouse_filter==Control.MOUSE_FILTER_IGNORE,"See through the acetate")
	check(game.items.markers.is_empty() and game.shift.state.pin==old_pin,"No implicit pin")
	await capture("trace")
	if pad:
		await press(JOY_BUTTON_RIGHT_SHOULDER)
		axis(JOY_AXIS_RIGHT_X,.63)
		await frames(11)
		axis(JOY_AXIS_RIGHT_X,0)
	else: await tap(KEY_EQUAL)
	var previous:Vector2=sheet.sheet.position
	var zoom:float=sheet.zoom_factor
	check(zoom>1. and sheet.sheet.get_child(0).size==sheet.sheet.size,"Zoom preserves registration")
	if pad: await press(JOY_BUTTON_DPAD_UP)
	else: await choose("road_card")
	if not check(sheet.active=="crossings" and game.modal=="map","Open road booklet"): return
	check(sheet.transcripts.crossings.contains("bell"),"Crossing bell available before forecast")
	await capture("card")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(sheet.reading and sheet.typescript.text.contains("rail gate"),"Read road booklet")
	await capture("read_card")
	await quicksave()
	await dismiss()
	await load_manual()
	if not check(sheet.active=="crossings" and sheet.reading,"Load into the road booklet"): return
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	if pad: await press(JOY_BUTTON_DPAD_UP)
	else: await tap(KEY_Q)
	check(sheet.active=="map" and sheet.trace=="E2" and sheet.sheet.position.is_equal_approx(previous) and is_equal_approx(sheet.zoom_factor,zoom),"Return to previous framing")
	if pad:
		await steer_pin(Vector2(.537,.50))
		await press(JOY_BUTTON_A)
	else: await click(sheet.sheet.get_global_rect().position+sheet.sheet.get_global_rect().size*Vector2(.537,.50))
	check(game.items.markers.size()==1,"Pin through route drawing")
	for code in ["E4","D2","","E1"]:
		if pad: await press(JOY_BUTTON_DPAD_RIGHT)
		else: await tap(KEY_RIGHT)
		check(sheet.trace==code and game.items.markers.size()==1,"Cycle trace "+code)
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(sheet.typescript.text.contains("single file"),"Describe the overlay")
	await capture("read_trace")
	await dismiss()
	if not await interact("map"): return
	check(sheet.trace=="E1" and game.items.markers.size()==1,"Retain route after leaving paper")
	await dismiss()
