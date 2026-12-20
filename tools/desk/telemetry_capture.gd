extends SceneTree
## Run after importing the project. Use -- --bench to remove the surrounding station.
var desk
var room
var camera: Camera3D
var destination := ProjectSettings.globalize_path("res://../build/desk/")
var state := {
	"campaign":true,"chapter":2,"power":true,"patch":[3,5,1,6,4,2],
	"panel":{"gate":1,"head":10.7,"trend":.14,"battery":false,"fault":true}
}

func _init() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(1440,810)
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
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.near = .027
	camera.global_position = Vector3(1.52,1.51,6.1)
	camera.look_at(Vector3(2.18,1.007,4.67))
	camera.fov = 63.
	desk.sync(state)
	desk.action_requested.connect(func(id): print("Operator   ",id))
	await capture("approach")
	desk.enter(camera)
	desk._telemetry._process(.38)
	await capture("live")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_RIGHT
	desk.handle(key)
	desk._telemetry._process(.38)
	await capture("choice")
	key.physical_keycode = KEY_ENTER
	desk.handle(key)
	state.panel.gate = 2
	state.panel.battery = true
	state.panel.trend = -.31
	state.panel.head = 11.62
	state.power = false
	if room:
		room.sync(state)
	desk.sync(state)
	desk._telemetry._process(.91)
	await capture("backup")
	desk.leave()
	state.chapter = 1
	desk.sync(state)
	desk.enter(camera)
	desk._telemetry._process(.38)
	await capture("locked")
	desk.leave()
	quit()

func capture(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename := destination+"hydro_"+id+".png"
	var status := root.get_texture().get_image().save_png(filename)
	if status != OK:
		push_error("Cannot capture "+filename)
		quit(1)
	print("Hydro   ",filename)
