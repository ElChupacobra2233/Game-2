extends SceneTree
## Inspect both phone grips, their transitions, and the knuckles at the door.
var game
var folder := ProjectSettings.globalize_path("res://../build/desk/contact")
var selected := PackedStringArray()
var failure := false

func _init() -> void:
	run.call_deferred()

func advance(frames: int) -> void:
	for i in frames:
		await process_frame

func write_frame(label: String) -> void:
	if not selected.is_empty() and label not in selected:
		return
	var actor: Node3D
	if label in ["knock","recoil"]:
		actor = game.desk._knock
	else:
		var id := "beige" if label in ["dial","callback"] else "red"
		actor = game.desk._phones[id].arm
	if actor==null or not actor.is_visible_in_tree():
		push_error("Missing player gesture at "+label)
		failure = true
		return
	RenderingServer.force_draw(true)
	var image: Image = root.get_texture().get_image()
	var saved := image.save_png(folder.path_join(label+".png"))
	if saved!=OK:
		failure = true
		push_error("Could not save "+label)
	print(label,"  ",image.get_size())

func run() -> void:
	var clean := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			folder = arg.trim_prefix("--dir=")
		elif arg=="--clean":
			clean = true
		else:
			selected.append(arg)
	DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-grip-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.prefs.guide = false
	if clean:
		game.prefs.grain = false
		game._apply()
	# Finish the opening dateline before moving the clock to Bus 7.
	await advance(330)
	game.shift.tick(960.-game.shift.time)
	game.use("red")
	await advance(8)
	write_frame("approach")
	await advance(6)
	write_frame("reach")
	await advance(25)
	write_frame("answer")
	if "blackout" in selected:
		# An art check of the skin and sleeve at battery brightness.
		game.shift.state.power = false
		game.shift.power = false
		game._sync()
		await advance(8)
		write_frame("blackout")
		game.shift.state.power = true
		game.shift.power = true
		game._sync()
	game._close()
	await advance(42)
	game.use("beige")
	await advance(42)
	for digit in "2174":
		game._digit(digit)
		await advance(3)
	write_frame("dial")
	game._digit("CALL")
	await advance(31)
	write_frame("callback")
	game._close()
	await advance(42)
	game.use("strike")
	await advance(54)
	game.station.strike_hit()
	game.desk.knock_tap()
	if game.desk._knock!=null:
		game.desk._knock.force_update_transform()
		game.desk._knock._hand.force_update_transform()
		game.desk._knock._sleeve.force_update_transform()
	write_frame("knock")
	await advance(6)
	write_frame("recoil")
	game._close()
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failure))
