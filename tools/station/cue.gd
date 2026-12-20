extends SceneTree
## Render the relief dispatcher in the actual station. Run with -- and a view
## string (feed, profile, near, hand, writing, oblique, aperture, ending or desk), then seconds to inspect.
## Use -- suite to capture the close views, peephole and ending in a single run.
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
		"writing":[Vector3(0,1.885,.133),Vector3(0,.775,.352),24],
		"oblique":[Vector3(.702,1.186,.608),Vector3(0,.812,.368),35],
		"across":[Vector3(.057,1.019,-.241),Vector3(-.02,.818,.396),32],
		"feed":[Vector3(2.52,2.35,2.71),Vector3(0,1.085,.697),41],
		"profile":[Vector3(1.43,1.28,.421),Vector3(0,1.11,.805),44],
		"near":[Vector3(0,1.411,1.669),Vector3(0,1.311,.917),36],
		"hand":[Vector3(.778,1.44,1.027),Vector3(0,1.282,.75),47],
		"ending":[Vector3(0,1.45,3.96),Vector3(.04,1.207,.547),22],
		"aperture":[Vector3(0,1.54,7.67),Vector3(0,1.35,0),29],
		"desk":[Vector3(.045,1.5,2.85),Vector3(0,1.,.85),48],
	}
	var args := OS.get_cmdline_user_args()
	var force := "--force" in args
	if force: args.remove_at(args.find("--force"))
	var selection := "desk" if args.is_empty() else args[0]
	var path := ProjectSettings.globalize_path("res://../build/cue")
	DirAccess.make_dir_recursive_absolute(path)
	var times: Array = [0.,1.99,2.71,3.55,4.65]
	if args.size()>1:
		times.clear()
		for raw in args.slice(1):
			times.append(float(raw))
	var sequence := {selection:times}
	if selection=="suite":
		sequence = {
			"near":[0.,3.37,4.55],"profile":[0.,2.75,4.55],"hand":[2.09],
			"ending":[0.,4.55],"aperture":[0.,2.09,3.37,4.55],"feed":[.6]
		}
	if selection=="wrists":
		sequence = {"writing":times,"oblique":times,"across":times}
	var detailed := false
	for view in sequence:
		var cut := views[view] as Array
		if not detailed and view in ["feed","desk","aperture","ending","writing","oblique","across"]:
			stage.add_child(load("res://storm/storm.gd").new())
			stage.add_child(load("res://desk/desk.gd").new())
			stage.add_child(load("res://duty/desk_papers.gd").new())
			detailed=true
		camera.position = cut[0]
		camera.look_at(cut[1])
		camera.fov = cut[2]
		for t in sequence[view]:
			if view=="aperture":
				camera.fov=41.-14.*smoothstep(.4,5.4,t)
			room.sync({"horror":5,"double":true,"double_time":t})
			await process_frame
			if force:
				RenderingServer.force_draw(true)
			else:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png(path+"/"+view+("_%03d.png"%int(round(t*100))))
			print("Cue ",view," ",t)
	quit()
