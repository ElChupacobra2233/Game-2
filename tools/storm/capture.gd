extends SceneTree
## From game/: DISPLAY=:88 godot --audio-driver Dummy --script ../tools/storm/capture.gd -- /path/to/output
## Frames use the full exterior and isolated camera poses. A real renderer is required.

var scene: Node3D
var camera: Camera3D
var region: WorldEnvironment
var output: String

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(output)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#20394f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#94acbb")
	env.ambient_light_energy = .28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("#274259")
	env.fog_density = .015
	env.fog_sky_affect = .3
	region = WorldEnvironment.new()
	region.environment = env
	root.add_child(region)
	scene = load("res://storm/storm.gd").new()
	root.add_child(scene)
	camera = Camera3D.new()
	camera.fov = 65.
	root.add_child(camera)
	camera.position = Vector3(0.,1.48,1.15)
	camera.current = true
	await _shot("north")
	camera.position = Vector3(-1.92,1.47,-1.12)
	camera.look_at(Vector3(-3.1,1.35,-11.))
	await _shot("sill")
	scene.strike(true)
	scene.set_process(false)
	scene._set_flash(.96)
	await _shot("witness")
	scene._set_flash(.0)
	camera.position = Vector3(-3.22,1.52,1.23)
	camera.look_at(Vector3(-12.,.8,.47))
	await _shot("west")
	camera.position = Vector3(1.66,1.49,-1.19)
	camera.look_at(Vector3(4.96,.26,-8.1))
	await _shot("unit")
	camera.position = Vector3(-1.92,1.47,-1.12)
	camera.look_at(Vector3(-3.1,1.35,-11.))
	scene.sync({"power":false,"rain":.95,"time":1930.})
	await _shot("power")
	quit()

func _shot(stem: String) -> void:
	for i in range(4):
		await process_frame
		await RenderingServer.frame_post_draw
	print("Storm ", stem, " / draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var img := root.get_texture().get_image()
	img.save_png(output.path_join(stem+".png"))
