extends SceneTree
## Apply the distance-to-screen calibration at supported screen shapes and exercise focus transitions.
var game
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/night")
var checks := 0
var errors := 0
var current := ""

func _init() -> void:
	call_deferred("run")

func check(ok:bool,title:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(current+" / "+title)

func wait_frames(n:int=4) -> void:
	for _i in n: await process_frame

func view(id:String) -> void:
	await wait_frames()
	if not capture: return
	RenderingServer.force_draw(true)
	var result := root.get_texture().get_image().save_png(target.path_join(id+".png"))
	print("Saved ",id," ",result)

func click(id:String) -> void:
	for b in game.console.actions:
		if b.get_meta("command")==id:
			var p:Vector2=b.get_global_rect().get_center()
			var move:=InputEventMouseMotion.new()
			move.relative=Vector2(2,2)
			move.position=p
			move.global_position=p
			root.push_input(move,true)
			await process_frame
			for down in [true,false]:
				var e:=InputEventMouseButton.new()
				e.button_index=MOUSE_BUTTON_LEFT
				e.pressed=down
				e.position=p
				e.global_position=p
				root.push_input(e,true)
				await process_frame
			return
	check(false,"Unavailable "+id)

func edges() -> void:
	var terminal = game.console
	var cam:Camera3D=game.player.camera
	var above:=cam.unproject_position(terminal.CRT_SURFACE+terminal.CRT_UP*(terminal.CRT_HEIGHT/2.))
	var below:=cam.unproject_position(terminal.CRT_SURFACE-terminal.CRT_UP*(terminal.CRT_HEIGHT/2.))
	var mid:Vector2=terminal.global_position+Vector2(640,terminal.FACE_Y)*terminal.scale
	check(absf(mid.y-(above.y+below.y)*.5)<2.,"Calibrated center")
	check(absf(terminal.scale.y*terminal.FACE_HEIGHT-(below.y-above.y))<2.,"Calibrated height")
	check(terminal.screen_text.get_global_rect().position.y>above.y+2,"Text stays on glass")
	check(terminal.current_time.get_global_rect().end.y<below.y,"Clock stays on glass")
	check(terminal.actions.back().get_global_rect().end.y<below.y,"Exit stays on glass")
	if game.hud.caption_bg.visible:
		check(terminal.actions.back().get_global_rect().end.y<game.hud.caption_bg.get_global_rect().position.y,"Captions clear of terminal actions")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-terminal-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.curtain=0
	game.prefs.caption_size=34
	await wait_frames()
	current="demo"
	game.use("crt")
	await view("terminal_in")
	check(game.equipment_view=="crt" and game.player.cinematic,"Physical mode")
	edges()
	await click("act|units")
	check(game.modal=="units","Units")
	await view("terminal_units")
	edges()
	await click("act|back_log")
	check(game.modal=="crt","Call records")
	await click("close")
	check(game.modal=="" and game.player.camera.current and not game.player.cinematic,"Return to station")
	game.shift.tick(960-game.shift.time)
	game.use("red")
	game._close()
	game.use("beige")
	for value in ["2","1","7","4","CALL"]: game._digit(value)
	game._panel_command("act|bus_hazard")
	game._panel_command("act|crossing:Cider")
	game._panel_command("act|bus_warn")
	game._close()
	game.use("crt")
	await view("terminal_two")
	check(game.console.actions.front().get_meta("command")=="act|replay:bus","Revised tape ahead of standby")
	# Space also maps to ui_accept in Godot. A late caption skip must
	# leave an unheard recording alone, even on a focused button.
	game.console.actions.front().grab_focus()
	for down in [true,false]:
		var skip:=InputEventKey.new()
		skip.keycode=KEY_SPACE
		skip.physical_keycode=KEY_SPACE
		skip.pressed=down
		root.push_input(skip,true)
		await process_frame
	check(not game.items.audited.has("bus_saved") and not game.dialogue.busy(),"A spare skip keeps the tape unheard")
	await click("act|replay:bus")
	check(game.console.actions.front().get_meta("command")=="act|earlier:bus:0","Earlier copy highlighted next")
	await click("act|earlier:bus:0")
	await wait_frames(5)
	check(game.dialogue.busy() and game.hud.caption_bg.visible,"Earlier tape played")
	await view("terminal_audible")
	edges()
	game._save("manual")
	game._load_slot("manual")
	await wait_frames()
	check(game.equipment_view=="crt","Restored desk camera")
	edges()
	game.dialogue.clear()
	game._close()
	if game._campaign_ready():
		current="extended"
		game.begin({},true)
		game.curtain=0
		game.shift.tick(12188)
		game.dialogue.clear()
		game.use("crt")
		await view("terminal_night")
		edges()
		await click("act|units")
		await view("terminal_flood")
		var screen:Label=game.console.screen_text
		var face:Font=screen.get_theme_font("font")
		var size:=screen.get_theme_font_size("font_size")
		for route in game.shift.town.roads:
			var status:String=game.shift.town.roads[route]
			if status=="foot only": status="foot"
			check((route+" "+status).to_upper() in screen.text,"Road visible: "+route)
		check(screen.text.split("\n").size()<=9,"All rows visible")
		for row in screen.text.split("\n"):
			check(face.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=screen.size.x,"Road label width: "+row)
		await click("act|back_log")
		await click("act|remote")
		check(game.modal=="remote" and game.equipment_view=="","Remote view")
		game._close()
		await wait_frames(32)
		check(game.modal=="crt" and game.equipment_view=="crt","Return from field camera")
		edges()
		await click("act|feeds")
		game._close()
		await wait_frames(32)
		check(game.modal=="crt" and game.equipment_view=="crt","Return from CCTV")
		edges()
		await click("close")
		check(game.player.camera.position.length()<.05 and not game.player.cinematic,"Player camera restored")
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Terminal checks: ",checks," errors: ",errors)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
