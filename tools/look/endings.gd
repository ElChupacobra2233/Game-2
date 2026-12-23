extends "res://../tools/qa/outros.gd"
## Photographs of the endings: ... -s ../tools/look/endings.gd -- dir=FOLDER [final|late] kind=NAME,NAME
## "final" takes only the last view of each, "late" every view in the middle and just before it goes.
func run() -> void:
	var opt := {}
	for arg in OS.get_cmdline_user_args(): opt[arg.get_slice("=",0)] = arg.trim_prefix(arg.get_slice("=",0)+"=") if "=" in arg else "1"
	var kinds:PackedStringArray = opt.kind.split(",")
	DirAccess.make_dir_recursive_absolute(opt.dir)
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://lasts-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	while not game.ui_ready: await process_frame
	for kind in kinds:
		game.set_process(false)
		game.begin({},kind in LATE)
		prepare(kind)
		for i in 4: await process_frame
		var start := 0.
		var t := 0.
		game._process(1./60.)
		t += 1./60.
		for cut in game.closing.cuts:
			var last:bool = cut==game.closing.cuts[-1]
			for at in ([] if opt.has("final") and not last else ([.9] if opt.has("final") else ([.55] if not opt.has("late") else [.55,.9]))):
				var goal:float = start+cut[1]*at
				if cut==game.closing.cuts[-1] and at>.8: goal = game.closing.duration-1.0
				while t<goal:
					game._process(1./60.)
					t += 1./60.
				await process_frame
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				var name_ := "%s_%s_%d"%[kind,cut[0],int(at*100)]
				root.get_texture().get_image().save_png(opt.dir.path_join(name_+".png"))
				print("saved ",name_," t=%.2f fade=%.2f"%[t,game.closing.fade])
			start += cut[1]
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint","afterhours"]: game.record.erase(slot)
	game.quitting=true
	game.queue_free()
	await process_frame
	quit()
