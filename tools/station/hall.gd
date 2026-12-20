extends SceneTree
## A repeatable lens inside the walkable corridor. The wet doorway uses the
## same shift time, rain, power, directional camera, seed and elapsed knock
## time in both modes. Export stills under the ignored local build directory.
const EYE:=Vector3(.024,1.51,4.066)
const AIM:=Vector3(.0,.748,7.934)
const FOV:=43.
var folder:=ProjectSettings.globalize_path("res://../build/station/threshold")

func _initialize()->void:
	_capture.call_deferred()

func _capture()->void:
	seed(14111997)
	var stage:=Node3D.new()
	root.add_child(stage)
	root.msaa_3d=Viewport.MSAA_2X
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("20394f")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("acb9c6")
	env.ambient_light_energy=.305
	var material:=ShaderMaterial.new()
	material.shader=preload("res://duty/north.gdshader")
	var sky:=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	sky.process_mode=Sky.PROCESS_MODE_QUALITY
	sky.sky_material=material
	env.sky=sky
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.05
	env.fog_enabled=true
	env.fog_light_color=Color("274259")
	env.fog_density=.015
	env.fog_sky_affect=.3
	var camera:=Camera3D.new()
	camera.environment=env
	stage.add_child(camera)
	camera.current=true
	camera.near=.027
	var room=preload("res://world/station.gd").new()
	stage.add_child(room)
	room.set_process(false)
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--dir="):
			folder=arg.trim_prefix("--dir=")
			args.remove_at(args.find(arg))
			break
	DirAccess.make_dir_recursive_absolute(folder)
	var cuts:={
		"before":[EYE,AIM,FOV,-1.],
		"knock":[EYE,AIM,FOV,2.81],
		"fingers":[EYE,AIM,FOV,1.927],
		"lift":[EYE,AIM,FOV,11.817],
		"trace":[EYE,AIM,FOV,17.1],
		"foyer":[Vector3(.022,1.04,3.618),Vector3(.0,.692,7.955),39.4,2.81],
		"regular":[Vector3(.022,1.51,4.006),Vector3(.0,.885,7.942),63.,3.72],
		"side":[Vector3(.17,1.51,3.751),Vector3(.715,1.091,4.791),49.,-1.],
		"full":[Vector3(-.061,1.076,3.924),Vector3(-.071,.749,7.94),42.3,2.81],
		"entry":[Vector3(.047,1.51,4.916),Vector3(.001,1.162,7.904),61.,2.81],
		"oblique":[Vector3(.47,1.51,6.042),Vector3(-.06,1.39,7.937),53.,2.81],
		"wire":[Vector3(.217,1.511,7.122),Vector3(.003,1.582,7.936),48.,2.81],
		"wire_trace":[Vector3(.217,1.511,7.122),Vector3(.003,1.582,7.936),48.,17.1],
		"empty":[Vector3(.123,1.515,6.594),Vector3(.011,1.544,7.936),46.,22.],
		"strike":[Vector3.ZERO,Vector3.LEFT,54.,-1.],
		"slicker":[Vector3(.414,1.507,4.781),Vector3(-.752,1.429,5.995),59.,2.81],
		"shell":[Vector3(.262,1.486,5.514),Vector3(-.753,1.393,5.766),64.,-1.],
		"reverse":[Vector3(.322,1.493,6.895),Vector3(-.768,1.423,5.74),56.,-1.],
		"shroud":[Vector3(.262,1.486,5.514),Vector3(-.753,1.393,5.766),64.,-1.],
		"stamp":[Vector3(-.253,1.511,5.667),Vector3(-.764,1.627,5.725),42.,-1.],
		"returned":[Vector3(-.253,1.511,5.667),Vector3(-.764,1.627,5.725),42.,-1.],
		"claim":[Vector3(.262,1.486,5.514),Vector3(-.753,1.393,5.766),64.,-1.],
		"clasp":[Vector3(-.327,1.472,6.07),Vector3(-.712,1.229,5.769),32.,-1.],
		"payroll":[Vector3(-.171,1.49,6.244),Vector3(.688,1.47,6.87),57.,-1.],
		"outage":[Vector3(-.171,1.49,6.244),Vector3(.688,1.47,6.87),57.,-1.],
		"slot":[Vector3(.118,1.537,6.911),Vector3(.715,1.469,6.88),53.,-1.],
		"morning":[EYE,AIM,FOV,-1.],
		"cage":[Vector3(-.282,1.507,5.649),Vector3(.658,1.59,6.628),55.,2.81],
		"cases":[Vector3(-.241,1.432,4.227),Vector3(.635,1.208,4.868),53.,-1.],
		"pull":[Vector3(.051,1.322,4.746),Vector3(.568,1.263,4.879),39.,-1.],
		"plinth":[Vector3(-.016,1.198,4.083),Vector3(.46,.0,4.934),51.,-1.],
		"landing":[Vector3(.032,1.39,2.293),Vector3(.0,.091,5.137),59.,-1.],
		"landing_clean":[Vector3(.032,1.39,2.293),Vector3(.0,.091,5.137),59.,-1.],
		"landing_dry":[Vector3(.032,1.39,2.293),Vector3(.0,.091,5.137),59.,-1.],
		"bore":[Vector3(.014,1.336,7.511),Vector3(.422,1.172,7.881),24.,-1.],
		"withdrawn":[Vector3(.014,1.336,7.511),Vector3(.422,1.172,7.881),24.,-1.],
		"bolt":[Vector3(-.073,1.507,7.307),Vector3(.34,1.15,7.925),42.,2.81],
		"unbolt":[Vector3(-.073,1.507,7.307),Vector3(.34,1.15,7.925),42.,-1.],
		"sill_dry":[Vector3(.185,1.042,6.296),Vector3(-.082,.097,7.781),51.,-1.],
		"sill":[Vector3(.185,1.042,6.296),Vector3(-.082,.097,7.781),51.,2.81],
		"papers":[Vector3(-.106,1.53,4.058),Vector3(.71,1.38,4.921),51.,-1.],
		"cylinder":[Vector3(.057,1.228,4.512),Vector3(-.754,.998,4.407),44.,-1.],
		"forms":[Vector3(.187,1.493,3.877),Vector3(-.675,1.08,4.736),57.,-1.],
		"ceiling":[Vector3(.053,1.504,4.658),Vector3(.061,2.345,7.916),56.,-1.],
		"trail":[Vector3(.0,1.51,4.628),Vector3(.0,.063,6.945),57.,2.81],
		"dark":[EYE,AIM,FOV,2.81],
		"bright":[EYE,AIM,FOV,2.81],
		"recede":[EYE,AIM,FOV,22.],
		"service":[Vector3(1.597,1.512,5.512),Vector3(2.882,.0,6.742),61.,2.81],
		"extended":[EYE,AIM,FOV,2.81],
		"patrol":[Vector3(0.,1.515,2.81),Vector3(0.,1.302,7.95),63.,2.81]
	}
	var failed:=false
	for name in cuts:
		if args.size() and not name in args: continue
		var pose:Array=cuts[name]
		camera.position=pose[0]
		camera.look_at(pose[1])
		camera.fov=pose[2]
		if name=="strike": room.strike_pose(camera)
		room.sync({"time":2478.,"water_time":32.691,"power":name not in ["dark","outage"],"rain":.14 if name=="sill_dry" else .91,
			"flood":.19 if name in ["recede","landing_dry","sill_dry"] else .79,
			"lightning":.93 if name=="bright" else 0.,"threshold_age":pose[3],"horror":0 if name in ["morning","landing_clean"] else 5,
			"visitor_has_turned":true,"director_memory":{"stencil":name in ["shroud","returned"]},
			"campaign":name in ["extended","service","claim","clasp"],
			"context":{"coat":{"stage":"kit" if name in ["claim","clasp"] else "blank"}},
			"operator_position":camera.position,"listener_position":camera.position,
			"reduced_flashes":false,"flicker":false})
		if name in ["unbolt","withdrawn"]: room.sync({"bolt_turn":-.5*PI,"rain":.91,"flood":.79,"horror":5,"water_time":32.691})
		room._process(.012)
		await process_frame
		if DisplayServer.get_name()=="headless": continue
		RenderingServer.force_draw(true)
		if root.get_texture().get_image().save_png(folder.path_join(name+".png"))!=OK: failed=true
		print("Vestibule ",name," ",root.size," visible draws ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			" primitives ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	quit(int(failed))
