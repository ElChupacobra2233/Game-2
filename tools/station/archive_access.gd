extends SceneTree
## Real game path from standing in front of the closed archive, through
## one-button reading, physical document access and the saved open tray.
var game
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, why: String) -> void:
	checks+=1
	if not value:
		push_error(why)
		failures+=1

func _press() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	game._input(key)

func _settle() -> void:
	game._sync()
	game.station._process(.405)
	await physics_frame
	await physics_frame

func _aim(point: Vector3, expected: String) -> void:
	var pitch := atan2(point.y-1.51,point.z-2.445)
	game.player.restore({"at":Vector3(point.x,.004,2.445),"yaw":PI,"pitch":pitch,"torch":false})
	await _settle()
	check(game.player.ray_target()==expected,"Ray at "+str(point)+" wanted "+expected+", saw "+game.player.ray_target())
	check(game.player.target==expected,"Interaction focus did not follow the ray.")

func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://station-archive-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.curtain=0
	await _settle()
	await _aim(Vector3(2.86,1.038,3.289),"archive")
	_press()
	check(game.modal=="archive" and game.documents.active=="archive","E did not open the 1965 register directly.")
	await _settle()
	check(game.shift.state.seen.has("archive"),"Reading the register was not recorded.")
	check(game.items.cabinet and is_equal_approx(game.station._archive_drawer.position.z,.31),"Dead files tray did not slide out.")
	check(is_zero_approx(game.station._drawer.position.z),"Both cabinets opened at once.")
	check(game._save("check_archive"),"Could not save with the register visible.")
	_press()
	check(game.modal=="","Second E did not put the file away.")
	await _aim(Vector3(2.86,1.116,3.248),"archive")
	_press()
	check(game.modal=="archive","E through the open folder did not reopen the sheet.")
	_press()
	await _aim(Vector3(2.86,.943,2.959),"cabinet")
	_press()
	await _settle()
	check(not game.items.cabinet and is_zero_approx(game.station._archive_drawer.position.z),"The real handle did not close the dead-files tray.")
	game._load_slot("check_archive")
	await _settle()
	check(game.modal=="archive" and game.documents.active=="archive","Restoring the open archive lost the sheet.")
	check(is_equal_approx(game.station._archive_drawer.position.z,.31),"Restoring opened the wrong cabinet.")
	_press()
	await _settle()
	game.begin()
	await _aim(Vector3(2.21,1.033,3.298),"cabinet")
	_press()
	await _settle()
	check(game.modal=="cabinet","The central cabinet lost its original action.")
	check(is_equal_approx(game.station._drawer.position.z,.31) and is_zero_approx(game.station._archive_drawer.position.z),"The old file was present after a restart.")
	for slot in ["check_archive","casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Archive controls: ",checks," checks. Total failures: ",failures)
	if game.sound.has_method("shutdown"):
		game.sound.shutdown()
	game.queue_free()
	await create_timer(.35).timeout
	quit(1 if failures else 0)
