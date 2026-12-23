extends SceneTree
## Photographs of the papers in the hand: ... -s ../tools/look/pages.gd -- FOLDER PAGE[+dark][+flash][+zoom][+text][+plain][+beside] ...
var game
func _init() -> void: call_deferred("run")
func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out:String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://pages-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await process_frame
	game.begin()
	game.curtain = 0
	game.hud.intro_timer = 0
	game.hud.help_timer = 0
	for want in a.slice(1):
		var parts := want.split("+")
		var id := parts[0]
		if "plain" in parts: game.documents.plain = true
		else: game.documents.plain = false
		if "dark" in parts:
			game.shift.state.power = false
			game.items.lamp = false
		if id=="notes": game.use("notes")
		else:
			game.modal = id
			game.documents.visible = true
			game._inspect_paper(id)
		if "zoom" in parts:
			game.documents.change_zoom(2.4,Vector2(520,300))
		if "text" in parts: game.documents.toggle_read()
		for _i in 4: await process_frame
		if "beside" in parts:
			game.documents.company=1.
			game.documents._hold_light(.1)
			game.set_process(false)
		if "flash" in parts: game.storm.strike()
		game.hud.task_timer = 0
		await process_frame
		RenderingServer.force_draw(true,.1)
		root.get_texture().get_image().save_png(out.path_join(want.replace("+","_")+".png"))
		print("PAGE ",want,"")
		game.set_process(true)
		game._close()
		if "dark" in parts:
			game.shift.state.power = true
			game.items.lamp = true
	game.quitting = true
	await game.sound.drain()
	quit()
