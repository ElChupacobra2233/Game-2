extends SceneTree
## Inspect everything the player's hands do: both phone grips and the way to
## them, a key, the radio's switches and collar, the pencil on the survey and
## the knuckles at the door. Name the frames wanted, or none for all of them.
## --zoom adds a second picture of each from the same place with a long lens
## and nothing written over it.
var game
var folder := ProjectSettings.globalize_path("res://../build/desk/contact")
var selected := PackedStringArray()
var failure := false
var zoom := false

func _init() -> void:
	run.call_deferred()

func advance(frames: int) -> void:
	for i in frames:
		await process_frame

func actor(label: String) -> Node3D:
	match label:
		"knock","recoil": return game.desk._knock
		"key": return game.desk._dialer._index
		"switch","collar": return game.desk._vhf._reach
		"pencil": return game.desk._writer
		"dial","callback": return game.desk._phones.beige.arm
	return game.desk._phones.red.arm

func wanted(labels: Array) -> bool:
	return selected.is_empty() or labels.any(func(label): return label in selected)

func save(file: String) -> void:
	RenderingServer.force_draw(true)
	var image: Image = root.get_texture().get_image()
	var saved := image.save_png(folder.path_join(file+".png"))
	if saved!=OK:
		failure = true
		push_error("Could not save "+file)
	print(file,"  ",image.get_size())

func write_frame(label: String) -> void:
	if not selected.is_empty() and label not in selected:
		return
	var hand := actor(label)
	if hand==null or not hand.is_visible_in_tree():
		push_error("Missing player gesture at "+label)
		failure = true
		return
	save(label)
	if not zoom: return
	var lens := root.get_camera_3d()
	var view := lens.global_transform
	var angle := lens.fov
	var skin: MeshInstance3D = hand._hand
	var middle := skin.global_transform*skin.mesh.get_aabb().get_center()
	lens.look_at(middle,view.basis.y)
	lens.fov = rad_to_deg(2.*atan(.10/middle.distance_to(view.origin)))
	lens.force_update_transform()
	for sheet in [game.hud,game.console]:
		RenderingServer.canvas_item_set_visible(sheet.get_canvas_item(),false)
	save(label+"_close")
	for sheet in [game.hud,game.console]:
		RenderingServer.canvas_item_set_visible(sheet.get_canvas_item(),sheet.visible)
	lens.global_transform = view
	lens.fov = angle
	lens.force_update_transform()

func run() -> void:
	var clean := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			folder = arg.trim_prefix("--dir=")
		elif arg=="--clean":
			clean = true
		elif arg=="--zoom":
			zoom = true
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
	if wanted(["key"]):
		game.desk._dialer._activate(4)
		await advance(5)
		write_frame("key")
		await advance(24)
		game._digit("DEL")
		await advance(3)
	for digit in "2174":
		game._digit(digit)
		await advance(3)
	write_frame("dial")
	game._digit("CALL")
	await advance(31)
	write_frame("callback")
	game._close()
	await advance(42)
	if wanted(["switch","collar"]):
		game.use("radio")
		await advance(42)
		game.desk._vhf._choose(1,true)
		await advance(5)
		write_frame("switch")
		await advance(30)
		game.desk._vhf._choose(2,false)
		await advance(5)
		write_frame("collar")
		await advance(30)
		game._close()
		await advance(42)
	if wanted(["pencil"]):
		game.use("atlas")
		await advance(42)
		game.field_view._mark()
		await advance(18)
		write_frame("pencil")
		await advance(30)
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
