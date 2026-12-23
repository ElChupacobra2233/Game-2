extends SceneTree
## Test the actual projected keys. Send keyboard, mouse and gamepad events to the viewport.
var game
var checks := 0
var failures := 0
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/night")

func _init() -> void:
	call_deferred("run")

func test(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		push_error(note)
		failures+=1

func press(code:Key) -> void:
	var key := InputEventKey.new()
	key.keycode=code
	key.pressed=true
	root.push_input(key,true)
	key.pressed=false
	root.push_input(key,true)

func pad(code:JoyButton) -> void:
	var b := InputEventJoypadButton.new()
	b.button_index=code
	b.pressed = true
	root.push_input(b,true)
	b.pressed = false
	root.push_input(b,true)

func click(point:Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = point
	m.global_position = point
	m.relative = Vector2(1,1)
	root.push_input(m,true)
	var b := InputEventMouseButton.new()
	b.position = point
	b.global_position = point
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	root.push_input(b,true)
	b.pressed = false
	root.push_input(b,true)

func hit(n:int) -> void:
	var rig = game.desk._dialer
	var point:Vector3 = rig._body.to_global(rig.CENTER+rig._axes*Vector3((n%3-1)*.034,rig.PLANE,(n/3)*.026))
	var pixel:Vector2 = rig._camera.unproject_position(point)
	test(root.get_visible_rect().has_point(pixel),"Physical key outside viewport "+str(n))
	click(pixel)

func shot(id:String) -> void:
	if not capture: return
	RenderingServer.force_draw(true)
	var rc := root.get_texture().get_image().save_png(target.path_join(id+".png"))
	print("Saved ",id," ",rc)

func settle() -> void:
	for i in 18: await physics_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-equipment-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.write("settings",{"hands":true})
	root.add_child(game)
	game.begin()
	game.curtain=0
	game.hud.intro_timer=0
	await settle()
	test(game.prefs.physical,"Physical settings default")
	game.use("beige")
	await settle()
	test(game.modal=="dial" and game.equipment_view=="dial" and not game.console.visible,"Physical close-up")
	test(game.player.cinematic and not game.player.camera.current,"Keypad camera")
	hit(5)
	hit(1)
	shot("dial62")
	test(game.console.digits=="62","Mouse dials 62")
	hit(11)
	test(game.modal=="dial" and game.items.number.is_empty(),"Block an incomplete call")
	press(KEY_F5)
	press(KEY_0)
	test(game.console.digits=="620","Digit")
	press(KEY_TAB)
	test(game.modal=="notes" and game.player.camera.current,"Restore original view under notes")
	press(KEY_TAB)
	test(game.modal=="dial" and game.console.digits=="620" and not game.player.camera.current,"Return to physical keys")
	press(KEY_BACKSPACE)
	test(game.console.digits=="62","Backspace")
	press(KEY_ESCAPE)
	test(game.items.receiver=="" and game.modal=="" and game.player.camera.current,"Release on escape")
	game._load_slot("manual")
	await settle()
	test(game.equipment_view=="dial" and game.console.digits=="62","F5 checkpoint")
	hit(0)
	hit(0)
	shot("dial6211")
	hit(11)
	test(game.modal=="call" and game.items.number=="6211" and game.console.visible and game.player.camera.current,"Connect to Pine Rest")
	await settle()
	shot("receiver-left")
	test(game.console.actions.back().get_global_rect().get_center().x>640,"Controls avoid beige receiver")
	test(game.hud.caption_bg.get_global_rect().end.x<game.console.actions.back().get_global_rect().position.x,"Spoken line adjacent to choices")
	pad(JOY_BUTTON_B)
	var warp:=InputEventMouseMotion.new()
	warp.relative=Vector2(274,74)
	var facing:float=game.player.rotation.y
	game._input(warp)
	test(is_equal_approx(facing,game.player.rotation.y),"Ignore pointer recenter when closing a panel")
	await settle()
	game._input(warp)
	test(not is_equal_approx(facing,game.player.rotation.y),"Resume mouse look")
	game.player.reset()
	game.use("beige")
	await settle()
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_A)
	test(game.console.digits=="21","D-pad projects 2,1")
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	test(game.console.digits=="2174","D-pad projects 7,4")
	pad(JOY_BUTTON_X)
	test(game.console.digits=="217","Pad erase")
	pad(JOY_BUTTON_A)
	shot("dial2174")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	test(game.modal=="call" and game.items.number=="2174","Controller shortcut calls driver")
	pad(JOY_BUTTON_B)
	game.use("beige")
	press(KEY_3)
	press(KEY_KP_1)
	press(KEY_0)
	press(KEY_3)
	press(KEY_3)
	test(game.console.digits=="3103","Keyboard entry capped at four")
	press(KEY_P)
	game._command("settings")
	game._command("tab|3")
	game._command("toggle|physical")
	game._command("back")
	game._command("resume")
	test(game.console.digits=="3103" and game.equipment_view=="" and game.player.camera.current and game.console.visible,"Switch to overlay mid-dial")
	press(KEY_P)
	game._command("settings")
	game._command("tab|3")
	game._command("toggle|physical")
	game._command("back")
	game._command("resume")
	test(game.console.digits=="3103" and game.equipment_view=="dial" and not game.console.visible,"Return to hardware")
	press(KEY_ENTER)
	test(game.items.number=="3103" and game.player.camera.current,"Keyboard call")
	press(KEY_ESCAPE)
	if game.desk.has_method("radio_enter"):
		game.use("radio")
		await settle()
		var set_ = game.desk._vhf
		test(game.equipment_view=="radio" and set_.focused and not game.player.camera.current,"Physical VHF")
		press(KEY_1)
		test(game.items.frequency=="155.7" and game.console.current_options.has("checkin"),"Check in with sheriff")
		await settle()
		test(game.console.visible and game.console.actions[0].is_visible_in_tree(),"Visible radio commands")
		shot("vhf")
		click(game.console.actions[0].get_global_rect().get_center())
		await physics_frame
		test(game.shift.state.seen.has("checkin"),"Request radio check by mouse")
		press(KEY_E)
		test(game.items.frequency=="154.3","Detent Q/E")
		pad(JOY_BUTTON_LEFT_SHOULDER)
		test(game.items.frequency=="155.7","Shoulder turns left")
		pad(JOY_BUTTON_LEFT_SHOULDER)
		test(game.items.frequency=="150.9","Wrap channel selector")
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		test(game.items.frequency=="155.7","Right shoulder")
		await settle()
		shot("vhf-pad")
		game._save("manual")
		for index in 4:
			var local:Vector3 = set_.KEY0+Vector3.RIGHT*set_.PITCH*index
			var pt:Vector2=set_._camera.unproject_position(set_.to_global(set_.ORIGIN+set_._axes*local))
			click(pt)
			test(game.items.frequency==set_.CHANNELS[index],"Projected preset "+str(index))
		press(KEY_TAB)
		test(game.modal=="notes" and game.player.camera.current,"Notes over VHF")
		press(KEY_TAB)
		test(game.equipment_view=="radio" and game.items.frequency=="150.9","Return to VHF")
		game._load_slot("manual")
		await settle()
		test(game.items.frequency=="155.7" and set_.focused,"Restore VHF")
		press(KEY_ESCAPE)
		test(game.player.camera.current and not set_.focused,"Back to desk")
	game.use("beige")
	game._title()
	test(game.player.camera.current and not game.desk._dialer.focused,"Cancel on return to menu")
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Equipment checks: ",checks," errors: ",failures)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
