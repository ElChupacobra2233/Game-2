extends SceneTree
## Where the title is seen from: the desk for a new operator and for a call to
## come, the doorway for everyone who has been on. Drives the real title.
var game
var clock := 1890000000
var checks := 0
var errors := 0
var out := ""

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func frames(n: int) -> void:
	for i in n: await process_frame

func seconds(n: float) -> void: await frames(roundi(n*60.))

func snap(id: String) -> void:
	if out=="": return
	for i in 3: RenderingServer.force_draw(true)
	await process_frame
	RenderingServer.force_draw(true)
	root.get_texture().get_image().save_png(out.path_join(id+".png"))

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

## Read everything back from disk, as a new launch would.
func returned() -> void:
	game.after.setup(game.record)
	game.profile.setup(game.record)
	game.in_game = false
	game._title()

func at_desk() -> bool:
	var eye: Vector3 = game.player.camera.global_position
	return not game.front.hall and eye.z<1.2 and game.player.camera.global_basis.z.z>.8 and game.desk.held.shown==0.

func at_door() -> bool:
	var eye: Vector3 = game.player.camera.global_position
	return game.front.hall and eye.distance_to(game.front.EYE)<.03 and game.player.camera.global_basis.z.z<-.8 and game.desk.held.staged

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-front-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.after.now = func(): return clock
	game.after.bias = func(): return -8*3600
	root.add_child(game)
	for i in 600:
		if game.ui_ready: break
		await process_frame
	var front = game.front

	await frames(3)
	check(at_desk() and not front.known,"a new operator sees the desk")
	await seconds(front.IDLE-1.)
	check(front.gone==0. and game.menu.modulate.a==1.,"the menu stays while somebody could be reading it")
	await seconds(front.LEAVING+3.)
	check(at_door() and front.gone==1. and game.menu.modulate.a==0.,"left alone, the title turns round")
	await seconds(front.COMES+4.)
	check(front.glass<0. and not front.tracks and not game.station._footprints.visible,"nobody comes for a new operator")
	await snap("alone")
	var held: Control = root.gui_get_focus_owner()
	await press(KEY_ENTER)
	check(game.mode=="title" and game.menu.active=="title" and root.gui_get_focus_owner()==held,"the first key only brings the menu back")
	await seconds(1.)
	check(at_desk() and game.menu.modulate.a==1.,"and the desk with it")
	await press(KEY_DOWN)
	check(root.gui_get_focus_owner()!=held,"the next one is for the menu")

	# A few minutes at the desk, then back.
	game.begin({},false)
	await frames(4)
	check(game.mode=="play" and not front.hall and game.desk.held.shown==0. and game.menu.modulate.a==1.,"the shift gets its room back")
	check(game.player.seated and game.player.position.z<1.3,"in the chair")
	check(game._save("auto"),"save the shift")
	game.prefs.after_hours = false
	returned()
	await frames(3)
	check(at_door() and front.known and not front.met,"whoever has been on comes back to the doorway")
	check(game.menu.modulate.a==1. and game.menu.active=="title","with the menu beside the door")
	await seconds(2.)
	await snap("known")
	await seconds(front.COMES+4.)
	check(front.glass<0.,"nobody comes before there has been a knock")

	# After an ending the visitor is somebody the operator has met.
	game.profile.reports = {"hold":"The bolt held."}
	game.profile.dirty = true
	game.profile.flush()
	returned()
	await seconds(front.COMES-1.)
	check(front.met and front.glass<0. and is_zero_approx(game.station.threshold.contact.x),"at first there is nobody")
	await seconds(1.+front.PALM+1.)
	check(front.glass==front.PALM and game.station.threshold.contact.y>.99,"then a hand on the glass, and it stays")
	await snap("met")
	check(not game.station._footprints.visible,"the floor is clean")
	var brightest := 0.
	for i in 90:
		await process_frame
		brightest = maxf(brightest,game.station.threshold.storm.z)
	check(brightest>.6 and brightest<=1.,"lightning shows who it is: %.2f" % brightest)
	check(is_equal_approx(fposmod(-game.station._clock_hands[1].rotation.z,TAU),TAU*37./60.+TAU*22./3600.),"and the clocks stand at the minute on the stamp")
	await press(KEY_DOWN)
	await seconds(front.STAYS-front.PALM+6.)
	check(game.station.threshold.contact.x<.02,"then it has gone")
	check(not game.station._footprints.visible and game.station._line,"the lantern burns")
	var out_for := 0
	var seen_dark := false
	for i in roundi(60.*front.DROPS):
		await process_frame
		if not game.station._line:
			seen_dark = true
			out_for += 1
		check(game.station._footprints.visible==front.tracks,"the floor follows the title")
		if front.tracks and game.station._line: break
	check(seen_dark and absi(out_for-roundi(front.DROP*60.))<=2,"the mains drop out once: %d frames" % out_for)
	check(game.station._footprints.visible and game.station.threshold.contact.x<.02,"and the prints are inside the bolted door")
	await snap("prints")

	# With a call to come the red set has to be in the picture.
	game.prefs.after_hours = true
	game.after.facts = {"open":true}
	check(game.after.leave(),"book a call")
	returned()
	await seconds(1.)
	check(at_desk(),"the call is taken at the desk")
	await seconds(front.IDLE+front.LEAVING+1.)
	check(at_door() and front.gone==1.,"nobody there to take it")
	clock += 541
	await seconds(1.)
	check(at_desk() and game.shift.ringing=="red" and game.menu.modulate.a==1.,"the bell brings the desk back")
	game._command("answer")
	await seconds(1.)
	check(at_door() and game.menu.active=="line","pick up, and look round")
	await seconds(game.after.OPEN_LINE-4.8)
	check(game.station.threshold.contact.y>.8,"the hand is there when the line breathes")
	await snap("line")
	await seconds(4.5)
	check(game.menu.active=="slip" and at_door(),"nine seconds")
	game._command("back")
	await seconds(1.)
	check(at_door() and game.menu.active=="title" and game.menu.modulate.a==1.,"no more calls, so the doorway stays")

	game.queue_free()
	# The mixer lets go of its streams on its own thread, in real time.
	for i in 12:
		await process_frame
		OS.delay_msec(10)
	for file in DirAccess.get_files_at("user://qa-front-"+str(OS.get_process_id())): DirAccess.remove_absolute("user://qa-front-"+str(OS.get_process_id())+"/"+file)
	DirAccess.remove_absolute("user://qa-front-"+str(OS.get_process_id()))
	print("Title views ",checks," checks / ",errors," failures")
	quit(int(errors>0))
