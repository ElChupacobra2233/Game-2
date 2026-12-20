extends "play.gd"
## A second Godot process opens the same private save at a different aspect.
## No font size, controller position or UI nodes survive between processes.

func default_controls() -> bool:
	return true

func run() -> void:
	pad = true
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--readback="): continue
		var token := arg.trim_prefix("--readback=").split("-")
		if token.size()!=2 or not token[0].is_valid_int() or not token[1].is_valid_int():
			push_error("Invalid isolated QA folder")
			quit(1)
			return
		root.size = Vector2i(1024,768)
		game = Game.instantiate()
		game.record.directory = "user://qa-input-%d-%d" % [int(token[0]),int(token[1])]
		root.add_child(game)
		await frames(6)
		await readback()
		await game.sound.drain()
		game.queue_free()
		await process_frame
		print("Cold reader • ",checks," checks, ",failures," failures")
		quit(1 if failures else 0)
		return
	await super.run()

func exercise_scene() -> void:
	await press(JOY_BUTTON_A)
	await frames(430)
	if not await walk(1.94,1.27) or not await interact("map"): return
	if not await steer_pin(Vector2(.537,.50)): return
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await press(JOY_BUTTON_Y)
	await navigate(JOY_BUTTON_RIGHT_SHOULDER,7)
	axis(JOY_AXIS_RIGHT_Y,1.)
	await frames(65)
	axis(JOY_AXIS_RIGHT_Y,0.)
	await frames(3)
	var page = game.documents
	var top: int = page.reader.scroll_vertical
	if not check(page.reading and page.transcript_scale==36 and top>400,"Reach large type well down the page"): return
	await quicksave()
	var saved: Dictionary = game.record.read("auto").view
	if not check(saved.get("paper_cursor")==page.cursor and saved.get("transcript_scale")==36 and saved.scroll==top,"Record text size and exact pencil location"): return
	var token: String = game.record.directory.trim_prefix("user://qa-input-")
	var args := ["--headless","--fixed-fps","60","--path",ProjectSettings.globalize_path("res://"),
		"-s",ProjectSettings.globalize_path(get_script().resource_path),"--","--readback="+token]
	var output := []
	var result := OS.execute(OS.get_executable_path(),args,output,true)
	var log := "".join(output)
	print(log)
	check(result==0 and "Cold reader" in log and not "ERROR:" in log,"Restore in a fresh process")

func readback() -> void:
	var saved: Dictionary = game.record.read("auto").get("view",{})
	if not check(not saved.is_empty() and game.documents.transcript_scale==22,"Fresh title with default type"): return
	if not await select_action("continue"): return
	await frames(18)
	var page = game.documents
	if not check(page.active=="map" and page.reading,"Continue in the transcript"): return
	check(page.transcript_scale==36 and page.typescript.get_theme_font_size("font_size")==36,"Recover actual largest type")
	check(page.reader.scroll_vertical==saved.scroll,"Recover same lines after reflow")
	await press(JOY_BUTTON_Y)
	check(page.cursor==saved.paper_cursor and page.reticle.is_visible_in_tree() and page.reticle.position==page.cursor,"Recover visible gamepad target")
	check(page.sheet.position==saved.pan and page.zoom_factor==saved.zoom,"Preserve zoomed paper position")
	await press(JOY_BUTTON_A)
	check(game.shift.state.pin=="Cider","One press still marks the chosen bridge")
