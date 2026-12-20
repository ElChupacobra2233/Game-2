extends SceneTree
## Anatomical and contact check for the first-person switchboard operator.
var desk
var room
var camera: Camera3D
var dest := ProjectSettings.globalize_path("res://../build/desk/")
var state := {"hands":true,"power":true,"lamp":true,"receiver":"red"}

func _init() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	root.size = Vector2i(1280,720)
	root.msaa_3d = Viewport.MSAA_2X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("20394f")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("94acbb")
	world.environment.ambient_light_energy = .28
	world.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment.tonemap_exposure = 1.05
	world.environment.fog_enabled = true
	world.environment.fog_light_color = Color("274259")
	world.environment.fog_density = .015
	root.add_child(world)
	if not "--bench" in OS.get_cmdline_user_args():
		room = load("res://world/station.gd").new()
		root.add_child(room)
		room.sync(state)
	else:
		var lamp := OmniLight3D.new()
		root.add_child(lamp)
		lamp.position = Vector3(.53,2.427,.735)
		lamp.omni_range = 5.32
		lamp.omni_attenuation = 1.32
		lamp.light_energy = 2.06
		lamp.light_color = Color("def0e4")
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.near = .027
	camera.global_position = Vector3(0,1.51,1.24)
	camera.look_at(Vector3(.024,.977,-.032))
	camera.fov = 63.
	if "--knock" in OS.get_cmdline_user_args():
		await knock()
		return
	if "--framing" in OS.get_cmdline_user_args():
		await framing()
		return
	if "--stress" in OS.get_cmdline_user_args():
		state.sway = 1.
		state.danger = 1.
	desk.sync(state)
	for i in 35:
		desk._process(1./60.)
		if i in [8,10,15,20,32]:
			await shot("red"+str(i))
	camera.look_at(Vector3(.515,.849,.212))
	desk._process(.1)
	await shot("tight")
	state.receiver = ""
	desk.sync(state)
	for i in 35:
		desk._process(1./60.)
	camera.look_at(Vector3(-.021,.977,-.032))
	state.receiver = "beige"
	desk.sync(state)
	for i in 35:
		desk._process(1./60.)
		if i in [16,32]:
			await shot("beige"+str(i))
	desk.dial_enter(camera,"6211")
	desk._dialer.set_process(false)
	desk._dialer._process(.54)
	desk._process(.55)
	await shot("dial")
	desk.dial_leave()
	state.power = false
	if room:
		room.sync(state)
	desk.sync(state)
	desk._process(.3)
	await shot("dark")
	quit()

func shot(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--only" in args and tag not in args:
		return
	await process_frame
	RenderingServer.force_draw(true)
	if "--profile" in args:
		# Separate a stable render from any light or shadow queue invalidation.
		await process_frame
		RenderingServer.force_draw(true)
		print("Pose %s, calls %d, primitives %d" % [tag,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	var image := root.get_texture().get_image()
	var filename := dest+"hand_"+tag+".png"
	if image.save_png(filename)!=OK:
		push_error("Cannot save "+filename)
		quit(1)
	print("Grip   ",tag)

func framing() -> void:
	var proof := Image.create_empty(1320,1170,false,Image.FORMAT_RGB8)
	var cases := [
		[Vector3(.51,1.04,.84),50.],
		[Vector3(0,1.51,1.24),63.],
		[Vector3(-.26,1.51,1.86),88.]
	]
	for j in cases.size():
		camera.global_position=cases[j][0]
		camera.look_at(desk._phones.red.handset.global_position)
		camera.fov=cases[j][1]
		state.receiver = "red"
		desk.sync(state)
		var frames := [9,20,32]
		for i in 34:
			desk._process(1./60.)
			if i in frames:
				await process_frame
				RenderingServer.force_draw(true)
				var snap := root.get_texture().get_image()
				snap.convert(Image.FORMAT_RGB8)
				var rect := Rect2i(424 if i==9 else 620 if i==20 else 840,236 if i==9 else 116 if i==20 else 330,440,390)
				proof.blit_rect(snap,rect,Vector2i(frames.find(i)*440,j*390))
				print("Field   ",camera.fov,"    ",i)
		state.receiver = ""
		desk.sync(state)
		for i in 34: desk._process(1./60.)
	quit(0 if proof.save_png(dest+"hand_framing.png")==OK else 1)

func knock() -> void:
	if room==null:
		push_error("--knock uses the station. Remove --bench.")
		quit(1)
		return
	state.receiver = ""
	state.sway = .72
	desk.sync(state)
	room.set_process(false)
	room.sync(state)
	room.strike_pose(camera)
	desk.knock_enter(camera)
	await shot("ready")
	room.strike_hit()
	desk.knock_tap()
	await shot("contact")
	room._process(.112)
	desk._process(.112)
	await shot("return")
	desk.knock_leave()
	quit()
