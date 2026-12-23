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

## What the pad says, from the top down.
func written() -> Array:
	return game.documents.journal_rows.get_children().map(func(row): return row.text if row is Label else [row.get_child(0).text,row.get_child(1).text])

## A row laid out for the first time costs far more than one that lies there. With
## a full log one new row must not write the page again, or the picture stops at
## every spoken line.
func one_more(label:String,add:Callable,at:int,kept:int) -> void:
	var book = game.documents
	var before:Array = book.journal_rows.get_children()
	add.call()
	for i in 3: await process_frame
	var after:Array = book.journal_rows.get_children()
	test(after.filter(func(row): return row in before).size()==kept,label+": the other rows stay")
	test(after[at] not in before,label+": the new one is in its place")
	var page := written()
	book.journal_rows.remove_meta("made")
	book.refresh_log()
	test(not after.has(book.journal_rows.get_child(0)) and page==written(),label+": it reads like a page written afresh")
	for i in 3: await process_frame

func long_night() -> void:
	var book = game.documents
	game._load_slot("checkpoint")
	game.items.log.clear()
	game.shift.history.clear()
	for i in 250: game.items.log.append({"at":"00:%02d:%02d" % [i/60,i%60],"who":"Vega","words":"Number %d is still on the river road, and the water is over the rail." % i,"cue":"long_%d" % i})
	for i in 200: game.shift.history.append("00:%02d:%02d   Bus 7   /   Number %d" % [i/60,i%60,i])
	game.use("notes",false)
	for i in 3: await process_frame
	test(not book.log_voices and book.journal_rows.get_child_count()==200,"A long shift log")
	await one_more("Shift log",func(): game.shift.history.append("00:03:30   Bus 7   /   One more"),0,200)
	await one_more("A row about an earlier second",func(): game.shift.history.insert(199,"00:03:18   Bus 7   /   Late"),2,201)
	game._panel_command("listen_log")
	for i in 3: await process_frame
	test(book.log_voices and book.journal_rows.get_child_count()==250,"A full voice log")
	await one_more("Voice log",game._append_transcript.bind("long_250","red","One more line."),0,249)
	# The same words in the same second are two rows.
	await one_more("Said twice",game._append_transcript.bind("long_250","red","One more line."),1,249)
	# Whoever reads an older line keeps it under the eye.
	book.journal_scroll.scroll_vertical = 2000
	for i in 3: await process_frame
	var place:Dictionary = book.journal_place()
	game._append_transcript("long_251","red","And another.")
	for i in 3: await process_frame
	var now:Dictionary = book.journal_place()
	test(now.scroll>place.scroll and now.get("entry")==place.entry and now.offset==place.offset,"The older line stays under the eye")
	var points:int = book.journal_rows.get_child(1).get_child(1).get_theme_font_size("font_size")
	book.journal_zoom(4)
	test(book.journal_rows.get_children().all(func(row): return row.get_child(1).get_theme_font_size("font_size")>points),"Every row in the larger type")
	game._close()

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
	await long_night()
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Reference checks: ",checks," errors: ",failures)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
