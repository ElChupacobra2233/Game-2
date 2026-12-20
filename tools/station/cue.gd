extends SceneTree
## Render the relief dispatcher in the actual station. Run with -- and a view
## string (feed, profile, near, hand, aperture or desk), then seconds to inspect.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_2X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("20394f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("94acbb")
	env.ambient_light_energy = .28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("274259")
	env.fog_density = .015
	var room = load("res://world/station.gd").new()
	stage.add_child(room)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.environment = env
	camera.current = true
	camera.near = .018
	var views := {
		"feed":[Vector3(2.52,2.35,2.71),Vector3(0,1.085,.697),41],
		"profile":[Vector3(1.43,1.28,.421),Vector3(0,1.11,.805),44],
		"near":[Vector3(0,1.411,1.669),Vector3(0,1.311,.917),36],
		"hand":[Vector3(.778,1.44,1.027),Vector3(0,1.282,.75),47],
		"aperture":[Vector3(0,1.54,7.67),Vector3(0,1.35,0),29],
		"desk":[Vector3(.045,1.5,2.85),Vector3(0,1.,.85),48],
	}
	var args := OS.get_cmdline_user_args()
	var selection := "desk" if args.is_empty() else args[0]
	var cut := views[selection] as Array
	if selection in ["feed","desk","aperture"]:
		stage.add_child(load("res://storm/storm.gd").new())
		stage.add_child(load("res://desk/desk.gd").new())
	var path := ProjectSettings.globalize_path("res://../build/cue")
	DirAccess.make_dir_recursive_absolute(path)
	camera.position = cut[0]
	camera.look_at(cut[1])
	camera.fov = cut[2]
	var times: Array = [0.,1.99,2.71,3.55,4.65]
	if args.size()>1:
		times.clear()
		for raw in args.slice(1):
			times.append(float(raw))
	for t in times:
		room.sync({"horror":5,"double":true,"double_time":t})
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(path+"/"+selection+("_%03d.png"%int(round(t*100))))
		print("Cue ",selection," ",t)
	quit()
