extends SceneTree
## Run from game with --script ../tools/desk/inspect.gd -- /path/to/capture/folder

var desk: Node3D
var camera: Camera3D
var directory := ""

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	directory = args[0] if args.size() > 0 else OS.get_environment("PWD")
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1440,810)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("20394f")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("94acbb")
	world.environment.ambient_light_energy = .28
	world.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.environment.tonemap_exposure = 1.05
	root.add_child(world)
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.near = .027
	var overhead := OmniLight3D.new()
	root.add_child(overhead)
	overhead.position = Vector3(.56,2.535,.75)
	overhead.omni_range = 5.27
	overhead.light_energy = 2.06
	overhead.omni_attenuation = 1.38
	overhead.shadow_enabled = true
	overhead.shadow_bias = .03
	overhead.shadow_normal_bias = .85
	overhead.shadow_blur = 1.3
	overhead.light_specular = .66
	overhead.light_color = Color("def0e4")
	var rear := OmniLight3D.new()
	root.add_child(rear)
	rear.position = Vector3(-1.72,2.51,2.46)
	rear.omni_range = 4.4
	rear.light_energy = .94
	rear.omni_attenuation = 1.38
	rear.light_color = Color("c3ddd9")
	if "--notes" in args:
		desk.set_process(false)
		var origin := Vector3(.812,1.307,.658)
		var target := Vector3(.826,.768,.275)
		desk.sync({"time":960.,"notes":"12:03 • Bus 7 / Cider\nFitch says keep that line open.\n\nAsk Vega at 155.7\nPacking plant? 2174\n- Don't send anyone in."})
		desk._process(.2)
		await capture("handwriting",origin,target,32.)
		desk.sync({"time":960.,"notes":"Torre 4 / Café\n雪 と 雨  3 km\nСкорая помощь\nآخر مكالمة ١٧\nΠοταμός\nLínea pública 0188\nEm-dash — 9 minutes\n#2 - North"})
		desk._process(.2)
		await capture("language",origin,target,32.)
		var view: SubViewport = desk._notepad._view
		if view.get_texture().get_image().is_invisible():
			push_error("No pencil strokes in the rendered preview")
			quit(1)
			return
		desk.sync({"notes":"This must never be visible","title":true})
		await capture("wiped",origin,target,32.)
		if not view.get_texture().get_image().is_invisible():
			push_error("The title left the private surface populated")
			quit(1)
			return
		quit()
		return
	if "--cup" in args:
		desk.set_process(false)
		var origin := Vector3(.942,1.22,.835)
		var target := Vector3(1.09,.913,.163)
		for i in 83: desk._process(1./60.)
		await capture("hot",origin,target,34.)
		desk.sync({"time":960.})
		desk._process(.016)
		await capture("cold",origin,target,34.)
		desk.sync({"time":1981.,"context":{"seen":{"double":1972.}}})
		for i in 189: desk._process(1./60.)
		await capture("refill",origin,target,34.)
		quit()
		return
	await capture("wide",Vector3(0,1.51,1.24),Vector3(0,.98,0),63.)
	await capture("title",Vector3(.84,1.066,.942),Vector3(.28,.948,-.063),41.5)
	await capture("red",Vector3(.36,1.256,.72),Vector3(.484,.864,.245),37.)
	await capture("beige",Vector3(-.45,1.432,.84),Vector3(-.695,.832,.147),48.)
	await capture("crt",Vector3(-.092,1.245,.817),Vector3(.021,1.077,-.11),35.)
	desk.sync({"lift_red":1.})
	desk._process(.033)
	await capture("raised",Vector3(.104,1.169,.986),Vector3(.54,.941,.248),34.)
	desk.sync({"receiver":"red","drawer":true})
	for j in 6:
		desk._process(.09)
	await capture("phone",Vector3(0,1.51,1.24),Vector3(0,.98,0),63.)
	desk.sync({"receiver":"","drawer":true,"power":false,"ringing":"beige"})
	for j in 6:
		desk._process(.09)
	overhead.light_energy = 0.
	rear.light_energy = 0.
	await capture("dark",Vector3(.49,1.207,1.19),Vector3(.367,.846,.26),53.)
	overhead.light_energy = 2.
	rear.light_energy = .87
	desk.sync({"horror":5,"afterimage":true})
	for j in 31:
		desk._process(.1)
	await capture("echo",Vector3(-.29,1.20,.674),Vector3(-.485,.877,.245),37.)
	quit()

func capture(id: String, origin: Vector3, at: Vector3, fov: float) -> void:
	camera.global_position = origin
	camera.look_at(at)
	camera.fov = fov
	await process_frame
	RenderingServer.force_draw(true)
	var image := root.get_texture().get_image()
	if image.save_png(directory.path_join("desk_"+id+".png")) != OK:
		quit(1)
