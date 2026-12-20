extends SceneTree
## VHF framing review with live station geometry and the right-hand radiogram panel.
var desk
var room
var console
var camera: Camera3D
var destination := ProjectSettings.globalize_path("res://../build/desk/")
var state := {"campaign":false,"frequency":"162.4","power":true,"lamp":true,"sway":1.}

func _init() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(destination)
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
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.near = .027
	camera.global_position = Vector3(.18,1.51,1.24)
	camera.look_at(Vector3(.64,.94,-.12))
	camera.fov = 63.
	desk.sync(state)
	desk.tune_requested.connect(tune)
	console = load("res://ui/console.gd").new()
	root.add_child(console)
	desk.radio_enter(camera,state.frequency)
	desk._vhf.set_process(false)
	tune("162.4")
	step(.083)
	await capture("fold")
	step(.24)
	await capture("weather")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_1
	desk.radio_handle(key)
	step(.043)
	await capture("press")
	step(.5)
	await capture("sheriff")
	var event := InputEventJoypadButton.new()
	event.pressed = true
	event.button_index = JOY_BUTTON_RIGHT_SHOULDER
	desk.radio_handle(event)
	step(.42)
	await capture("pad")
	state.power = false
	if room:
		room.sync(state)
	desk.sync(state)
	await capture("backup")
	desk.radio_leave()
	console.exit()
	state.power = true
	if room:
		room.sync(state)
	desk.sync(state)
	desk._process(.23)
	await capture("closed")
	quit()

func step(delta: float) -> void:
	desk._vhf._process(delta)
	desk._process(delta)

func tune(freq: String) -> void:
	print("Preset   ",freq)
	state.frequency = freq
	desk.sync(state)
	var cases := {
		"155.7":{"checkin":"Check in with Sheriff Vega","police_status":"Unit status • Sheriff"},
		"154.3":{"bridge_radio":"Identify the double siren","fire_check":"Speak to Tess • Fire 2","fire_status":"Unit status • Fire 2"},
		"162.4":{"weather":"Listen to the flood bulletin"},
		"150.9":{"dead_air":"Open the unassigned channel"}
	}
	console.radiogram(freq,cases[freq])

func capture(id: String) -> void:
	await process_frame
	if "--force" in OS.get_cmdline_user_args():
		RenderingServer.force_draw(true)
	else:
		await RenderingServer.frame_post_draw
	var filename := destination+"vhf_"+id+".png"
	var status := root.get_texture().get_image().save_png(filename)
	if status != OK:
		push_error("Cannot capture "+filename)
		quit(1)
	print("VHF   ",filename)
