extends SceneTree
## Campaign art checks. Capture in either normal operation or a mains outage.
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
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.environment = env
	camera.current = true
	camera.near = .026
	var room = load("res://world/station.gd").new()
	stage.add_child(room)
	var scene := {"campaign":true,"chapter":2,"panel":{"gate":1,"head":10.7,"trend":.14,"fault":true},"patch":[3,5,1,6,4,2],"power":true,"horror":3}
	room.sync(scene)
	if ResourceLoader.exists("res://desk/desk.gd") and "--desk" in OS.get_cmdline_user_args():
		var desk = load("res://desk/desk.gd").new()
		stage.add_child(desk)
		desk.sync(scene)
	var views := {
		"arch":[Vector3(-.23,1.51,4.421),Vector3(1.42,1.51,5.856)],
		"arrival":[Vector3(1.146,1.51,5.541),Vector3(4.355,1.423,5.539)],
		"evidence":[Vector3(1.857,1.51,2.073),Vector3(1.947,1.435,3.319)],
		"manual":[Vector3(2.282,1.51,1.746),Vector3(3.53,1.12,1.997)],
		"south":[Vector3(3.55,1.51,5.434),Vector3(2.391,1.26,7.75)],
		"telemetry":[Vector3(2.881,1.51,6.224),Vector3(2.18,1.148,4.671)],
		"bank":[Vector3(1.78,1.51,5.366),Vector3(4.416,1.45,6.019)],
		"bay":[Vector3.ZERO,Vector3.RIGHT],
		"preview":[Vector3.ZERO,Vector3.RIGHT],
		"dark":[Vector3.ZERO,Vector3.RIGHT],
		"ready":[Vector3.ZERO,Vector3.RIGHT],
		"ridge":[Vector3.ZERO,Vector3.RIGHT],
		"seen":[Vector3.ZERO,Vector3.RIGHT],
		"lot":[Vector3.ZERO,Vector3.RIGHT],
		"booth":[Vector3.ZERO,Vector3.RIGHT],
	}
	var path := ProjectSettings.globalize_path("res://../build/line")
	DirAccess.make_dir_recursive_absolute(path)
	for key in views:
		var selected := OS.get_cmdline_user_args()
		if "--only" in selected and not key in selected:
			continue
		if key == "dark":
			scene.power = false
			room.sync(scene)
		camera.position = views[key][0]
		camera.look_at(views[key][1])
		camera.fov = 63.
		if key in ["ready","ridge","seen","lot","booth"]:
			scene.power=true
			scene.context={"lamp":{"stage":key,"source":5}}
			scene.patch=[4,0,0,0,3,0]
			room.sync(scene)
			room.enter(camera)
			room.service.panel._focus_cell(Vector2i(0,4))
		elif key in ["bay","preview","dark"]:
			room.enter(camera)
		if key == "preview":
			var event := InputEventKey.new()
			event.keycode=KEY_ENTER
			event.pressed=true
			room.handle(event)
			event.keycode=KEY_DOWN
			room.handle(event)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(path+"/"+key+".png")
		print("Line room ",key)
		room.leave()
	quit()
