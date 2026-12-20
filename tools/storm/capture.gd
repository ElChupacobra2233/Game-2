extends SceneTree
## From game/: DISPLAY=:88 godot --audio-driver Dummy --script ../tools/storm/capture.gd -- /path/to/output
## Append "details" to check the roadworks, windshield and closing shot.
## Frames use the full exterior and isolated camera poses. A real renderer is required.

var scene: Node3D
var failed := 0
var camera: Camera3D
var region: WorldEnvironment
var output: String

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else OS.get_user_data_dir()
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Could not create capture directory")
		quit(1)
		return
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
	# No interior geometry is present in this isolated exterior capture.
	scene.sync({"reflections":false})
	camera = Camera3D.new()
	camera.near = .027
	camera.far = 300.
	root.add_child(camera)
	camera.current = true
	camera.position = Vector3(0.,1.51,1.24)
	camera.fov = 63.
	if "details" in OS.get_cmdline_user_args():
		await _details()
		quit(failed)
		return
	await _shot("north")
	_pose(Vector3(0.,1.58,-1.29),Vector3(-2.,.8,-12.),57.)
	await _shot("sill")
	scene.sync({"rain":.85,"horror":2,"time":1360.})
	scene.strike(true)
	scene.set_process(false)
	scene._set_flash(.94)
	await _shot("witness")
	scene._set_flash(.0)
	scene._figure.visible = false
	_pose(Vector3(-3.31,1.58,1.01),Vector3(-13.,1.,1.),57.)
	await _shot("west")
	scene.sync({"rain":.85,"horror":2,"time":1360.,"payphone":true})
	await _shot("ringing")
	scene.sync({"rain":.85,"horror":2,"time":1365.})
	_pose(Vector3(3.52,2.5,-2.08),Vector3(-.36,.55,-9.2),65.)
	await _shot("lot")
	_pose(Vector3(.81,2.46,8.44),Vector3(-.51,.61,14.1),65.)
	await _shot("yard")
	_pose(Vector3(0.,1.54,8.19),Vector3(0.,.90,13.7),78.)
	await _shot("door")
	scene.sync({"power":false,"rain":.95,"time":1930.})
	await _shot("emergency")
	_pose(Vector3(0.,1.58,-1.29),Vector3(-2.,.8,-12.),57.)
	await _shot("power")
	scene.sync({"power":false,"time":12600.,"silence":true,"reduced_flashes":true})
	scene.set_witness(true)
	await _shot("still")
	scene.set_witness(false)
	scene.sync({"time":.0,"power":true,"rain":.97,"reflections":false})
	scene.strike()
	scene._set_flash(.88)
	_pose(Vector3(.0,1.50,1.24),Vector3(.0,3.0,-16.),63.)
	await _shot("ridge")
	_pose(Vector3(.0,1.58,-1.29),Vector3(1.2,3.3,-12.),57.)
	await _shot("fork")
	scene._set_flash(.32)
	await _shot("cloud")
	scene.strike()
	scene._set_flash(.76)
	_pose(Vector3(-3.31,1.58,1.01),Vector3(-13.,1.,1.),57.)
	await _shot("west_flash")
	scene._set_flash(.0)
	_pose(Vector3(.0,1.54,8.19),Vector3(.0,.90,13.7),78.)
	scene.sync({"time":12315.,"context":{"water":7.86},"rain":.96})
	await _shot("crest")
	scene.sync({"time":13500.,"context":{"water":7.06},"rain":.45})
	await _shot("draining")
	quit(failed)

func _details() -> void:
	scene.set_process(false)
	scene.sync({"time":985.,"power":true,"rain":.88})
	_pose(Vector3(1.43,1.45,-2.23),Vector3(4.21,.41,-8.20),25.)
	await _shot("unit")
	scene._set_flash(.77)
	await _shot("lit")
	scene._set_flash(.0)
	_pose(Vector3(3.52,2.5,-2.08),Vector3(-.36,.55,-9.2),65.)
	await _shot("lot")
	scene.sync({"time":.0,"power":true,"rain":.5})
	await _shot("arrive")
	scene.sync({"time":985.,"power":true,"rain":.88})
	_pose(Vector3(-1.4,1.57,-2.07),Vector3(-6.15,.22,-8.17),29.)
	await _shot("drums")
	scene._set_flash(.77)
	await _shot("drums_lit")
	scene._set_flash(.0)
	_pose(Vector3(-1.35,1.47,-1.28),Vector3(-3.43,.48,-9.89),16.)
	scene.sync({"time":13500.,"context":{"water":7.06},"power":false,"rain":.45})
	scene.set_witness(true)
	await _shot("operator")
	_pose(Vector3(-1.35,1.47,-1.28),Vector3(-3.43,.48,-9.89),13.)
	await _shot("close")
	scene.set_witness(false)

func _pose(eye: Vector3, aim: Vector3, fov: float) -> void:
	camera.position = eye
	camera.look_at(aim)
	camera.fov = fov

func _shot(stem: String) -> void:
	for i in range(2):
		await process_frame
		await RenderingServer.frame_post_draw
	print("Storm ", stem, " / draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var img := root.get_texture().get_image()
	if img == null or img.is_empty() or img.save_png(output.path_join(stem+".png")) != OK:
		failed = 1
		push_error("Could not save "+stem)
