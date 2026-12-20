extends SceneTree
## Launch from repository with godot --path game --script ../tools/station/inspect.gd
## Writes stills into the ignored build folder for local art direction checks.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_2X
	var environment := WorldEnvironment.new()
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
	environment.environment = env
	stage.add_child(environment)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	camera.near = .025
	camera.fov = 69
	var start_time := Time.get_ticks_msec()
	var station = load("res://world/station.gd").new()
	stage.add_child(station)
	print("Station startup ",Time.get_ticks_msec()-start_time,"ms")
	var room_only := "--bare" in OS.get_cmdline_user_args()
	if not room_only and ResourceLoader.exists("res://storm/storm.gd"):
		stage.add_child(load("res://storm/storm.gd").new())
	if not room_only and ResourceLoader.exists("res://desk/desk.gd") and not "--room" in OS.get_cmdline_user_args():
		stage.add_child(load("res://desk/desk.gd").new())
	var parked: Vector2 = station.operator_chair.PARK
	var views := {
		"pot":[Vector3(-2.68,1.511,2.472),Vector3(-3.180,1.119,3.657),45.],
		"perch":[Vector3(-.552,1.512,1.016),Vector3(-2.143,.684,2.588),57.],
		"chair":[Vector3(-2.355,1.041,1.912),Vector3(-2.08,.678,2.686),60.],
		"counter":[Vector3(-2.175,1.514,1.966),Vector3(-2.594,1.126,3.698),55.],
		"north":[Vector3(0,1.48,1.15),Vector3(.03,1.24,0)],
		"operator":[Vector3(.475,1.29,.55),Vector3(parked.x,.53,parked.y),39.],
		"seatback":[Vector3(-1.151,1.266,2.798),Vector3(parked.x,.53,parked.y),44.],
		"upholstery":[Vector3(.072,1.041,1.414),Vector3(parked.x,.654,parked.y),41.],
		"wheels":[Vector3(.118,.231,1.219),Vector3(parked.x,.202,parked.y),33.],
		"glance":[Vector3(0.,1.015,1.085),Vector3(0.,.973,3.778),44.5],
		"loaded":[Vector3(1.097,1.18,2.543),Vector3(0.,.54,1.056),38.],
		"watch":[Vector3(.242,1.465,-.512),Vector3(1.548,1.445,-1.604),44.],
		"face":[Vector3(1.357,1.526,-.912),Vector3(1.528,1.703,-1.6),37.],
		"roll":[Vector3(.727,1.417,-1.159),Vector3(1.802,1.377,-1.356),53.],
		"trail":[Vector3(.066,1.512,1.229),Vector3(.011,.581,3.773),61.],
		"trail_dark":[Vector3(.066,1.512,1.229),Vector3(.011,.581,3.773),61.],
		"mat":[Vector3(.081,1.51,4.766),Vector3(.014,.307,6.869),62.],
		"wide":[Vector3(-.016,1.54,3.89),Vector3(.015,1.31,-1.0)],
		"east":[Vector3(-.38,1.5,1.0),Vector3(3.65,1.38,1.16)],
		"rear":[Vector3(0,1.5,.97),Vector3(-.1,1.31,4.)],
		"west":[Vector3(1.,1.5,-.97),Vector3(-3.38,1.32,1.54)],
		"shell":[Vector3(.41,1.55,5.24),Vector3(-.78,1.36,5.747)],
		"exchange":[Vector3(.41,1.55,5.24),Vector3(-.78,1.36,5.747)],
		"entry":[Vector3(-.16,1.51,3.65),Vector3(.045,1.36,7.96)],
		"bench":[Vector3(-1.61,1.52,1.97),Vector3(-2.47,1.319,3.799)],
		"door":[Vector3(-.017,1.54,5.01),Vector3(0,1.31,8.)],
		"double":[Vector3(0,1.54,7.67),Vector3(0,1.35,0)],
		"files":[Vector3(1.674,1.52,1.99),Vector3(2.32,1.141,3.48)],
		"register":[Vector3(2.689,1.51,2.445),Vector3(2.857,1.114,3.243)],
		"labels":[Vector3(1.844,1.51,2.175),Vector3(2.23,1.632,3.397)],
		"worker":[Vector3(-2.18,1.51,2.872),Vector3(-2.273,1.258,3.74)],
		"basin":[Vector3(-1.5,1.2,1.36),Vector3(-2.756,.386,2.65)],
		"latch":[Vector3(.1,1.51,6.76),Vector3(0,1.329,7.92)],
		"payroll":[Vector3(.083,1.51,6.873),Vector3(.82,1.438,6.98),46.],
		"transfer":[Vector3(.083,1.51,6.873),Vector3(.82,1.438,6.98),46.],
		"second":[Vector3(.257,1.51,7.21),Vector3(.821,1.478,7.172),28.],
		"pay_outage":[Vector3(.019,1.51,6.558),Vector3(.82,1.431,6.98),49.],
		"coatcheck":[Vector3(.029,1.51,5.989),Vector3(-.778,1.567,5.937),49.],
		"claim":[Vector3(-.224,1.51,6.21),Vector3(-.72,1.627,6.113),28.],
		"notched":[Vector3(-.224,1.51,6.21),Vector3(-.72,1.627,6.113),28.],
		"pocket":[Vector3(-.038,1.51,5.94),Vector3(-.715,1.26,5.833),46.],
		"pinned":[Vector3(-.267,1.34,5.821),Vector3(-.68,1.204,5.776),23.],
		"soaked":[Vector3(-.118,.62,7.33),station.timeclock.WET_AT,17.],
		"stub":[Vector3(-.224,1.51,6.21),Vector3(-.72,1.627,6.113),28.],
		"strike":[Vector3.ZERO,Vector3.RIGHT],
		"impact":[Vector3.ZERO,Vector3.RIGHT],
		"no_mains":[Vector3.ZERO,Vector3.RIGHT],
		"threshold":[Vector3(.046,1.51,6.822),station.timeclock.WET_AT,43.],
		"switch":[Vector3(-.267,1.47,3.218),Vector3(-1.2,1.3,3.879),49.],
		"meter":[Vector3(-2.387,1.043,1.993),Vector3(-2.967,.857,2.412),43.],
		"heater":[Vector3(-2.398,1.511,.223),Vector3(-3.549,.356,-.395),63.],
		"fluorescent":[Vector3(.893,1.51,1.234),Vector3(.617,2.749,.865),51.],
		"breaker":[Vector3(2.52,1.6,1.878),Vector3(3.649,1.351,2.61)],
		"dark":[Vector3(0,1.5,1.12),Vector3(0,1.27,4.)]
	}
	for label in ["meter_rx","meter_tel","meter_red","meter_outage"]:
		views[label]=views.meter
	views.turn=views.perch
	views.reverse_chair=views.chair
	views.blackout=views.pot
	views.heater_outage=views.heater
	views.fluorescent_outage=views.fluorescent
	var seated := {
		"uniform":Vector2(0.,-1.49),"lap":Vector2(0.,-1.08),
		"hem":Vector2(1.15,-1.49),"lap_pocket":Vector2(.92,-1.),
		"lap_back":Vector2(PI,-1.49),"lap_turn":Vector2(PI,-.805),
		"lap_side":Vector2(PI*.5,-.79),"lap_wide":Vector2(PI*.5,-1.49),
		"lap_edge":Vector2(-2.41,-1.19),"lap_level":Vector2(PI,-.28)
	}
	for key in seated:
		var angles: Vector2=seated[key]
		var eye := Vector3(.0,1.015,1.085)
		var guide := Basis.from_euler(Vector3(angles.y,angles.x,0.))
		views[key]=[eye,eye-guide.z,58. if key=="lap_wide" else 44.5]
	var path := ProjectSettings.globalize_path("res://../build/station")
	DirAccess.make_dir_recursive_absolute(path)
	var args := OS.get_cmdline_user_args()
	for key in views:
		if "--only" in args and not key in args:
			continue
		var state := {}
		if key in ["turn","reverse_chair"]:
			state={"chair_yaw":deg_to_rad(47.)}
		elif key=="blackout":
			state={"power":false}
		elif key in seated:
			state={"lap_allowed":true,"operator_heading":seated[key].x,"seat_blend":1.,"operator_position":Vector3(0,.005,1.24),"director_memory":{}}
		elif key in ["glance","loaded"]:
			state={"seat_blend":1.,"operator_position":Vector3(0,.005,1.24),"director_memory":{}}
		elif key in ["mat","trail","trail_dark"]:
			state = {"horror":2,"power":key!="trail_dark"}
		elif key in ["rear","files"]:
			state = {"cabinet":true,"horror":3,"markers":[[.4,.4]]}
		elif key == "exchange":
			state = {"horror":3,"director_memory":{"stencil":true}}
		elif key in ["entry","door"]:
			state = {"horror":3}
		elif key == "register":
			state = {"horror":3,"cabinet":true,"context":{"seen":{"archive":true}}}
		elif key in ["payroll","transfer","second","pay_outage","coatcheck","claim","notched","stub","pocket","pinned","soaked","threshold"]:
			var item_state: String = {"stub":"paired","threshold":"floor","soaked":"floor","pocket":"kit","pinned":"kit"}.get(key,"blank")
			state={"time":1980.,"campaign":true,"power":key!="pay_outage","director_memory":{"punched":key in ["transfer","second","pay_outage"]},"context":{"coat":{"stage":item_state,"cuts":0 if key=="claim" else 5,"issued":1980. if item_state!="blank" else -1.}}}
		elif key in ["meter","meter_rx","meter_tel","meter_red","meter_outage"]:
			state={"power":key!="meter_outage","frequency":"154.3" if key=="meter_rx" else "162.4",
				"flood":.93 if key=="meter_outage" else .37,"radio_playing":key=="meter_rx",
				"receiver":{"meter_red":"red","meter_tel":"beige"}.get(key,"")}
		elif key in ["dark","no_mains","heater_outage","fluorescent_outage"]:
			state = {"power":false,"horror":4}
		station.set_process(not room_only and key not in ["transfer","impact"])
		station.sync(state)
		station._process(.47)
		if key=="transfer":
			station.punch()
			station._process(.194)
		camera.fov = views[key][2] if views[key].size()>2 else (41 if key=="double" else 69)
		camera.position = views[key][0]
		camera.look_at(views[key][1])
		if key in ["strike","impact","no_mains"]:
			station.strike_pose(camera)
			if key=="impact":
				station.strike_hit()
		# A cabinet or light transition invalidates the static shadow cache.
		# Count an idle camera after that one-time pass has completed.
		if "--force" in args:
			await process_frame
			RenderingServer.force_draw(true)
		else:
			for frame in (4 if room_only else 1):
				await process_frame
				await RenderingServer.frame_post_draw
		print(key," (",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws, ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," prims)")
		var img := root.get_texture().get_image()
		img.save_png(path+"/"+key+".png")
	quit()
