extends SceneTree
var game
var dest := ProjectSettings.globalize_path("res://../build/frames")
var chosen := OS.get_cmdline_user_args()

func _init() -> void:
	call_deferred("run")

## `after` is how long the hand needs until it is where it stays.
func snap(id:String, after:=0.) -> void:
	if not chosen.is_empty() and not id in chosen: return
	# Each device opens out of the dark. The picture is of what comes after.
	game.curtain = 0
	for _i in maxi(3,ceili(after*60.)): await process_frame
	# The desk under a closing report is a picture of its own and takes a few frames.
	for _i in 6 if id.begins_with("ending") else 1: RenderingServer.force_draw(true,.02)
	var path := dest.path_join(id+".png")
	var result := root.get_texture().get_image().save_png(path)
	print("CAPTURE ",id," ",result, " draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-captures"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.record.erase("auto")
	game.record.erase("settings")
	root.add_child(game)
	await snap("title")
	game._command("credits")
	await snap("credits")
	game._command("back")
	game._command("settings")
	await snap("settings")
	game._command("back")
	game._command("help")
	await snap("controls")
	game._command("back")
	game.begin()
	game.curtain = 0
	game.hud.intro_timer = 4.0
	await snap("arrival")
	game.hud.help_timer = 0
	game.hud.intro_timer = 0
	game.hud.task_timer = 0
	await snap("desk")
	game.use("peephole")
	game.curtain = 0
	await snap("porch")
	game._close()
	game.use("tape")
	await snap("handover")
	game.dialogue.clear()
	game.use("radio")
	await snap("radio")
	game._panel_command("tune|155.7")
	game._panel_command("act|checkin")
	game._close()
	game.dialogue.clear()
	for id in ["map","directory","notes","archive","photo"]:
		game.use(id)
		await snap(id)
		if id=="map":
			game.documents.toggle_read()
			await snap("survey")
		game._close()
	game.use("beige")
	game._digit("6")
	game._digit("2")
	await snap("dial")
	game._digit("1")
	game._digit("1")
	game._digit("CALL")
	await snap("call",1.6)
	game._close()
	game.use("crt")
	game._panel_command("act|file_count")
	game._panel_command("act|file")
	await snap("crt")
	game._panel_command("act|advance")
	game.curtain = 0
	await snap("ring")
	game.use("red")
	game.dialogue.skip()
	await snap("red",1.6)
	game._close()
	game.use("beige")
	for d in ["2","1","7","4","CALL"]: game._digit(d)
	await snap("cal",1.6)
	game._panel_command("act|bus_hazard")
	game._panel_command("act|crossing:Cider")
	game._panel_command("act|bus_warn")
	game._close()
	game.use("crt")
	await snap("revised")
	game._panel_command("act|feeds")
	for i in range(3):
		game._feed(i)
		game.feed.roll = 0
		await snap("monitor"+str(i))
	game._close()
	game._close()
	game.use("window")
	game.curtain = 0
	await snap("window")
	game._close()
	# The lens leaves a half-second curtain. Without this the hall reads as unlit.
	game.curtain = 0
	game.hud.task_timer = 0
	game.player.pitch = -0.1
	game.player.head.rotation.x = -0.1
	game.player.rotation.y = PI
	await snap("hall")
	game.player.rotation.y = -PI/2
	await snap("east")
	game.player.rotation.y = PI/2
	await snap("west")
	# The second camera behind the panes follows once per frame of play.
	for _i in 3: await process_frame
	game._pause()
	await snap("pause")
	game._resume()
	game.shift.tick(2460-game.shift.time)
	game.dialogue.clear()
	game.use("red")
	game._close()
	game.shift.tick(10)
	game.use("peephole")
	game.curtain = 0
	game.lens_time = 0.35
	await snap("peephole")
	game.lens_time = 5.5
	await snap("double")
	game._close()
	game.use("door")
	await snap("door")
	game._panel_command("act|hold")
	game.shift.tick(540)
	for _i in 100:
		if game.mode=="ending": break
		game._process(.25)
	# Long enough to read the report and for the prompt to come up under it.
	for _i in 36: game._process(.25)
	await snap("ending")
	# The page from the desk is turned to by hand. It has the screen to itself
	# for as long as it takes to read.
	for id in ["names","buttons"]:
		game.sign_off.takes(game,true)
		for _i in 8:
			game._process(.25)
			game.menu.report._process(.25)
		await snap("ending-"+id)
	print("Captured.")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit()
