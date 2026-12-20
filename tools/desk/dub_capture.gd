extends SceneTree
## Inspect the optional two-track review head and transcript under working light.
var desk
var room
var camera: Camera3D
var dest := ProjectSettings.globalize_path("res://../build/desk/")
var state := {"campaign":true,"dub_available":true,"power":true,"lamp":true}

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
	var memo := {}
	state.dub = memo
	desk.sync(state)
	desk._process(.1)
	await shot("case")
	desk.dub_enter(camera,memo,false,{"sway":0.})
	await shot("ready")
	for code in [KEY_RIGHT,KEY_RIGHT,KEY_TAB,KEY_SPACE]:
		press(code)
	desk.dub_update(2.5)
	desk.sync(state)
	await shot("reply")
	press(KEY_ENTER)
	desk.dub_update(.1)
	desk.sync(state)
	await shot("success")
	desk.dub_leave()
	state.power=false
	desk.sync(state)
	if room: room.sync(state)
	desk.dub_enter(camera,memo,true,{"sway":0.,"caption_size":34})
	await shot("dark")
	desk.dub_leave()
	quit()

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	desk.dub_handle(event)

func shot(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--only" in args and tag not in args:
		return
	await process_frame
	RenderingServer.force_draw(true)
	print("Dub   ",tag)
	if root.get_texture().get_image().save_png(dest+"dub_"+tag+".png")!=OK:
		quit(1)
