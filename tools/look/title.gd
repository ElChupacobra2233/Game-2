extends SceneTree
## Photographs of the title. ... -s ../tools/look/title.gd -- FOLDER SHOT ...
## Shots: fresh fresh_idle known known_idle met met_flash met_art met_figure met_idle met_prints answer answer_met
var game
var out := ""
func _init() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await process_frame
func snap(id: String) -> void:
	for i in 3: RenderingServer.force_draw(true)
	await process_frame
	RenderingServer.force_draw(true)
	root.get_texture().get_image().save_png(out.path_join(id+".png"))
	print("TITLE ",id," hall ",game.front.hall," gone ",game.front.gone," glass ",game.front.glass," stage ",game.front._stage," tracks ",game.front.tracks," active ",game.menu.active)
func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var clock := [1890000000]
	seed(14111997)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://title-look-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	game.after.now = func(): return clock[0]
	game.after.bias = func(): return -8*3600
	root.add_child(game)
	for i in 600:
		if game.ui_ready: break
		await process_frame
	await frames(30)
	for shot in args.slice(1):
		var who: String = shot.split("_")[0]
		game.after.book.due = 0
		game.after.book.left = 0 if who=="fresh" else clock[0]-4000
		game.profile.reports = {"hold":"x"} if who=="met" or shot=="answer_met" else {}
		game.profile.earned = {}
		if who=="answer": game.after.book.due = clock[0]
		game._title()
		await frames(50)
		match shot:
			"fresh_idle","known_idle": await frames(60*31)
			"met_figure": await frames(60*24)
			"met_idle": await frames(60*31)
			"met_flash","met_art":
				if shot=="met_art": game.front._idle = 60.
				for i in 4000:
					await process_frame
					if game.front._stage==1 and game.front._since>game.front.LIT+(.13 if shot=="met_flash" else .19): break
			"met_prints": await frames(60*55)
			"answer","answer_met":
				game._command("answer")
				await frames(60*6)
		await snap(shot)
	for file in DirAccess.get_files_at(game.record.directory): DirAccess.remove_absolute(game.record.directory.path_join(file))
	DirAccess.remove_absolute(game.record.directory)
	game.queue_free()
	await process_frame
	quit()
