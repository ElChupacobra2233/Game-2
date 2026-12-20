extends SceneTree
## The real player and equipment in the key art poses and every physical
## close-up. Use --dir=path followed by one or more named stills.
var game
var folder := ProjectSettings.globalize_path("res://../build/desk/equipment")
var failure := false
var shots: Array[String] = []

func _init() -> void:
	run.call_deferred()

func advance(frames: int) -> void:
	for i in frames:
		await process_frame

func write_frame(label: String) -> void:
	RenderingServer.force_draw(true)
	var image: Image = root.get_texture().get_image()
	var saved := image.save_png(folder.path_join(label+".png"))
	if saved!=OK:
		failure = true
		push_error("Could not save "+label)
	print(label,"  ",image.get_size())

func shot(name: String,frames:=32) -> void:
	await advance(frames)
	if name in ["seat","seat_near","seat_mid","seat_far","survey","dial","crt"]:
		# The viewports which feed the instruments need one frame first.
		RenderingServer.force_draw(true)
		await advance(1)
	write_frame(name)

func survey_match() -> void:
	game.use("atlas")
	await advance(8)
	game.field_view._move(Vector2(.537,.50))
	await advance(12)
	var input := InputEventKey.new()
	input.keycode = KEY_E
	input.physical_keycode = KEY_E
	input.pressed = true
	root.push_input(input,true)
	await advance(37)
	var pen = game.desk._writer
	if pen==null or not pen._hand.visible:
		push_error("The physical writing grip is missing")
		failure = true
		return
	await shot("survey",0)
	if "zoom" in shots:
		for i in 2:
			game.field_view._zoom(.15 if i==0 else .45)
			await advance(3)
			print("Survey zoom ",game.field_view.zoom, " lens ",game.player.camera.fov)
			write_frame("zoom"+str(i+1))
	game._close()
	await advance(23)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): folder=arg.trim_prefix("--dir=")
		else: shots.append(arg)
	if shots.is_empty(): shots.assign(["seat","standing","red","beige","survey","crt","radio","dial","dark"])
	if "seat_near" in shots and "seat_far" in shots and "seat_mid" not in shots:
		shots.append("seat_mid")
	DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-equipment-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.prefs.guide = false
	if "clear" in shots:
		game.prefs.grain = false
		game._apply()
	game.hud.visible = false
	await advance(130)
	for name in ["seat","seat_near","seat_mid","seat_far","standing","red","beige","keyboard","housing","cup","cup_near"]:
		if name not in shots: continue
		var cam: Camera3D = game.player.camera
		game.player.reset()
		if name!="standing": game.player.take_seat(true)
		game.player.cinematic=true
		match name:
			"seat_near","seat_mid","seat_far":
				var z := 1.105 if name=="seat_far" else (1.095 if name=="seat_mid" else 1.085)
				cam.global_position=Vector3(.0,1.015,z)
				cam.global_rotation=Vector3(-.061,.0,.0)
				cam.fov=44.5
			"red":
				cam.global_position=Vector3(.092,.98,.731)
				cam.look_at(Vector3(.299,.864,.352))
				cam.fov=29.
			"beige":
				cam.global_position=Vector3(-.624,1.04,.479)
				cam.look_at(Vector3(-.743,.845,-.025))
				cam.fov=34.
			"cup":
				cam.global_position=Vector3(.139,.976,.319)
				cam.look_at(Vector3(.190,.818,-.029))
				cam.fov=27.
			"cup_near":
				cam.global_position=Vector3(.161,.877,.253)
				cam.look_at(Vector3(.194,.814,-.031))
				cam.fov=29.
			"keyboard":
				cam.global_position=Vector3(-.294,.997,.339)
				cam.look_at(Vector3(-.411,.797,-.042))
				cam.fov=26.
			"housing":
				cam.global_position=Vector3(-.849,1.072,.371)
				cam.look_at(Vector3(-.589,.939,-.255))
				cam.fov=32.
		await shot(name,6)
		if name in ["seat_near","seat_mid","seat_far"]:
			print(name,"  eye ",cam.global_position,"   lens ",cam.fov)
	game.player.cinematic=false
	game.player.reset()
	game.player.take_seat(true)
	await advance(8)
	game.shift.tick(960.-game.shift.time)
	game.use("red")
	if "answer" in shots: await shot("answer",44)
	game._close()
	await advance(42)
	if "survey" in shots or "zoom" in shots: await survey_match()
	for name in ["crt","radio","dial","dark"]:
		if name not in shots: continue
		if name=="dark":
			game.items.lamp=false
			game.items.lights=false
			game.shift.power=false
			game._sync()
			await shot("dark",12)
			continue
		game.use("beige" if name=="dial" else name)
		if name=="dial":
			await advance(39)
			for digit in "2174":
				game._digit(digit)
				await advance(4)
		await shot(name,31)
		game._close()
		await advance(28)
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failure))
