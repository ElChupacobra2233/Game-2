extends SceneTree
## Restore the same sightline on both sides of the stencil change using
## the actual game, director, shift clock and binary save format.
var game
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		push_error(label)
		failures+=1

func _visible(is_changed: bool, label: String) -> void:
	check(game.player.camera.is_position_in_frustum(Vector3(-.77,1.366,5.71)),label+" lost viewpoint.")
	check(game.station._restencilled==is_changed,label+" displayed the wrong label.")
	check(game.director.memory.get("stencil",false)==is_changed,label+" changed the director.")

func _run() -> void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://station-restore-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.player.restore({"at":Vector3(.412,.005,5.71),"yaw":PI/2.,"pitch":-.11,"torch":false})
	game.shift.tick(1890.)
	game.shift.act("archive")
	game._sync()
	check(game.shift.horror>=3 and game.shift.state.seen.has("archive"),"Register was not read at the exchange.")
	_visible(false,"Before")
	check(game._save("stencil_before"),"Could not save before the turn.")
	game.player.rotation.y=-PI/2.
	game._sync()
	game.player.rotation.y=PI/2.
	game._sync()
	_visible(true,"After")
	check(game._save("stencil_after"),"Could not save after the turn.")
	for i in 4:
		var revised := i%2==1
		game._load_slot("stencil_after" if revised else "stencil_before")
		_visible(revised,"Restore "+str(i))
		await process_frame
		_visible(revised,"Frame after restore "+str(i))
	for slot in ["stencil_before","stencil_after","casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Stencil save checks: ",checks,". Total failures: ",failures)
	if game.sound.has_method("shutdown"):
		game.sound.shutdown()
	game.queue_free()
	await create_timer(.35).timeout
	quit(1 if failures else 0)
