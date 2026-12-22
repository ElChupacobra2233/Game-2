extends SceneTree
## Notes while on a live line, exposure of heard clues, caption accessibility and clean retry.
var game
var checks := 0
var failures := 0
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/night")

func _init() -> void:
	call_deferred("run")

func test(value:bool,label:String) -> void:
	checks+=1
	if not value:
		failures+=1
		push_error(label)

func press(code:Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	game._input(e)

func shot(name:String) -> void:
	for i in 3: await process_frame
	if capture:
		RenderingServer.force_draw(true)
		var rc := root.get_texture().get_image().save_png(target.path_join(name+".png"))
		print("Saved ",name," ",rc)

func wait_for_line(cue:String) -> void:
	# The circuit closes on input. Audio follows the pickup click, about
	# 160 ms later. Give the host half a second of simulation to start it.
	var elapsed := 0.0
	while game.dialogue.current.is_empty() and elapsed < .5:
		await process_frame
		elapsed += root.get_process_delta_time()
	test(game.dialogue.current.get("id","")==cue,"Expected the next line to be "+cue)

func avoid_controls(ui,tag:String) -> void:
	for control in ui.actions:
		if control.is_visible_in_tree() and control.get_parent() is not VBoxContainer:
			test(not control.get_global_rect().intersects(game.hud.caption_bg.get_global_rect()),tag+": caption obscures "+str(control.get_meta("command")))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-reference-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.curtain=0
	game.prefs.physical=false
	game.prefs.caption_size=34
	game.use("map")
	game._close()
	game.use("directory")
	game._close()
	game.shift.tick(960)
	game.use("red")
	test(game.shift.state.contact=="red" and game.items.log.is_empty(),"Claim red without logging unheard speech")
	await wait_for_line("bus_river_0")
	await shot("bus")
	test(game.items.log.size()==1 and game.items.log[0].cue=="bus_river_0","Record only audio that began")
	test(game.hud.subtitle_stack.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Transparent subtitle input")
	press(KEY_TAB)
	test(game.modal=="notes" and game.items.receiver=="red","Notes while on red")
	game._panel_command("listen_log")
	test(game.documents.log_voices and game.documents.journal_rows.get_child_count()==1,"Visible transcript")
	await shot("voices")
	avoid_controls(game.documents,"Journal")
	game._panel_command("review|directory")
	test(game.documents.active=="directory","Reference during emergency")
	await shot("oncall")
	avoid_controls(game.documents,"Directory")
	test(game.hud.caption_bg.visible and game.documents.sheet.get_global_rect().end.y<game.hud.caption_bg.get_global_rect().position.y,"Caption clear of directory")
	game._save("manual")
	game._load_slot("manual")
	await physics_frame
	await physics_frame
	test(game.items.receiver=="red" and game.modal=="directory","Saved during reference")
	test(game.items.log.size()==1,"Resumed sentence logged once")
	game._close()
	test(game.items.receiver=="red" and game.modal=="notes","Keep call open after putting reference down")
	press(KEY_TAB)
	test(game.items.receiver=="red" and game.modal=="" and game.shift.state.contact=="red","Return to red call")
	game._close()
	game.use("beige")
	press(KEY_2)
	press(KEY_1)
	press(KEY_TAB)
	test(game.modal=="notes","Notes mid-dial")
	game._save("manual")
	game._load_slot("manual")
	press(KEY_TAB)
	test(game.modal=="dial" and game.console.digits=="21","Partial number through notes and restore")
	press(KEY_7)
	press(KEY_4)
	press(KEY_ENTER)
	test(game.items.number=="2174" and game.modal=="call","Call from partial number")
	await shot("cal")
	avoid_controls(game.console,"Beige")
	press(KEY_TAB)
	game._panel_command("review|map")
	game._pin(Vector2(.53,.49))
	game._close()
	game._close()
	test(game.items.number=="2174" and game.modal=="call" and game.console.current_options.has("bus_hazard"),"Map during beige call")
	game._panel_command("act|bus_hazard")
	game._panel_command("act|crossing:Cider")
	game._panel_command("act|bus_warn")
	game._close()
	game.use("crt")
	game._panel_command("act|earlier:bus:0")
	await shot("large")
	avoid_controls(game.console,"CRT")
	press(KEY_TAB)
	game._close()
	test(game.modal=="crt" and game.console.active=="crt","Return to terminal")
	game._close()
	game.use("radio")
	test(game.console.active=="radio","Radio")
	press(KEY_TAB)
	press(KEY_TAB)
	test(game.modal=="radio" and game.console.active=="radio","Return to frequency")
	game._close()
	game._load_slot("checkpoint")
	test(game.items.log.is_empty() and game.items.receiver=="" and game.modal=="","Retry removes discarded transcript")
	game.prefs.subtitles=false
	game.use("red")
	await wait_for_line("bus_river_0")
	test(game.items.log.size()==1 and game.items.log[0].cue=="bus_river_0" and game.hud.caption_bg.visible,"Keep the sound clue with speech captions off")
	press(KEY_SPACE)
	await wait_for_line("bus_river_1")
	test(game.items.log.size()==2 and game.items.log[1].cue=="bus_river_1" and not game.hud.caption_bg.visible,"Transcription independent of visible speech")
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Reference checks: ",checks," errors: ",failures)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
