extends SceneTree
## Photographs through the door glass: ... -s ../tools/look/peephole.gd -- FOLDER porch|double[+raw][+flash][+breath][+late] ...
var game
func _init() -> void: call_deferred("run")
func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out:String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://peep-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await process_frame
	game.begin()
	game.curtain = 0
	game.hud.intro_timer = 0
	game.hud.help_timer = 0
	for want in a.slice(1):
		var parts := want.split("+")
		if parts[0]=="double" and game.shift.time<2400:
			game.shift.tick(2460-game.shift.time)
			game.dialogue.clear()
			game.use("red")
			game._close()
			game.shift.tick(10)
		game.use("peephole")
		game.lens_time = 3.1 if parts[0]=="double" else 4.
		if "breath" in parts: game.lens_time = 3.4
		if "late" in parts: game.lens_time = 9.
		game.curtain = 0
		for _i in 5:
			await process_frame
			game.curtain = 0
		if "raw" in parts: game.pressed.visible = false
		if "flash" in parts: game.storm.strike()
		await process_frame
		game.curtain = 0
		game.hud.alert_timer = 0
		RenderingServer.force_draw(true,.1)
		root.get_texture().get_image().save_png(out.path_join(want.replace("+","_")+".png"))
		print("PEEP ",want," modal ",game.modal," porch ",game.porch," lens ",game.lens_time)
		game._close()
		await process_frame
	game.quitting = true
	await game.sound.drain()
	quit()
