extends SceneTree
## Controlled software or hardware stress cases with the complete room.
## From game/ use --disable-render-loop --fixed-fps 60 --resolution 1920x1080
## --audio-driver Dummy -s ../tools/storm/profile.gd -- /output track standard 120
## One case per process. Use seat, track, pool, spur, dam or grange. Reflection
## mode is off, standard or high. Final flags allow noaa to disable MSAA
## or short for a 10 Hz sample of mirror refreshes (use --fixed-fps 10).
## The synthetic weather and feed states below exercise drawing, not routes.
var step := 1./60.
const CASES := ["seat","track","pool","spur","dam","grange"]
const MODES := ["off","standard","high"]
const REMOTE := {"spur":0,"dam":1,"grange":2}
const START := {"seat":1941.,"track":1941.,"pool":1941.,"spur":10755.,"dam":12315.,"grange":2518.}
var game
var cam: Camera3D
var sample: String
var mode: String
var count: int
var stem: String
var aa := true
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<4 or not args[1] in CASES or not args[2] in MODES or int(args[3])<3:
		push_error("Choose /output [seat|track|pool|spur|dam|grange] [off|standard|high] samples [noaa]")
		quit(2)
		return
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		push_error("A display and a writable results directory are required")
		quit(2)
		return
	sample = args[1]
	mode = args[2]
	count = int(args[3])
	aa = not "noaa" in args
	if "short" in args:
		step = .1
	stem = args[0].path_join(sample+"_"+mode+("" if aa else "_noaa"))
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://storm-profile-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	var county := REMOTE.has(sample)
	if county and not game._campaign_ready():
		push_error("Remote feeds require the extended project")
		await _finish(2)
		return
	game.begin({},county)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.storm.set_process(false)
	game.player.cinematic = true
	game.prefs.reflections = mode!="off"
	game.prefs.hq_glass = mode=="high"
	game.prefs.msaa = aa
	game.prefs.resolution = 1.
	game.prefs.shadows = true
	game.prefs.grain = true
	game._apply()
	game.vignette.set_shader_parameter("fade",.0)
	game.hud.visible = false
	cam = game.player.camera
	await physics_frame
	_prepare()
	print("Storm test ",sample," / ",mode," / ",root.size," / MSAA ",root.msaa_3d,
			" / ",RenderingServer.get_video_adapter_name()," / ",count," timed frames")
	for i in range(4):
		await process_frame
		_pose(0)
		RenderingServer.force_draw(false,step)
		var warm := root.get_texture().get_image()
		_check(warm!=null and not warm.is_empty(),"Missing warmup image")
	var rows: Array = []
	var frame: Image
	var captured := _updates()
	for k in count:
		await process_frame
		var before := Time.get_ticks_usec()
		if k==roundi(.25/step) and not county:
			game.storm.strike()
		_pose(k)
		RenderingServer.force_draw(false,step)
		frame = root.get_texture().get_image()
		var ms := (Time.get_ticks_usec()-before)*.001
		var captures := _updates()-captured
		captured += captures
		_check(captures<=1,"Two mirrors in a single frame")
		_check(sample=="track" and mode!="off" or captures==0,"Unexpected mirror update")
		var returns := 0
		if captures:
			var pane = game.storm._panes[1-game.storm._next_pane]
			returns = pane.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tris := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var total_draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var total_tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		rows.append([ms,draws,tris,returns,captures,total_draws,total_tris])
		if (k+1)%30==0:
			print("Timed ",k+1," / ",count)
	_check(frame!=null and frame.save_png(stem+".png")==OK,"Missing profile image")
	_summary(rows)
	await _finish(int(failures>0))

func _prepare() -> void:
	game.shift.time = START[sample]
	game.shift.rain = 1.
	game.shift.power = true
	game.shift.horror = 0
	var state: Dictionary = game.shift.state
	state.water = 6.18
	match sample:
		"spur":
			state.water = 7.64
			state.flags.spur_clear = true
			state.flags.spur_wet = false
			state.traffic = {"spur":.0}
		"dam":
			state.water = 7.86
			state.panel.head = 11.81
			state.panel.gate = 2
			state.panel.since = game.shift.time-1.48
		"grange":
			state.water = 6.48
			state.flags.grange_waiting = true
			state.traffic = {"grange":-1./6.}
		_:
			state.choices = [{"id":"relay_police","time":1900.}]
			state.relay_unit = "police"
			state.relay_eta = 2140.
			state.approach = "orchard"
	if REMOTE.has(sample):
		game._remote(REMOTE[sample],false)
		game.relay.set_process(false)
		_check(game.relay.channel==REMOTE[sample]+1,"Selected county lens unavailable")
	elif sample=="pool":
		game._feed(0,false)
	else:
		game.player.take_seat(true)
		cam.rotation = Vector3(-.061,.0,.0)
		cam.fov = 44.5

func _pose(k: int) -> void:
	game.shift.time = START[sample]+k*step
	if sample=="track" or sample=="seat":
		var x := lerpf(-.21,.21,float(k)/(count-1)) if sample=="track" else .0
		cam.global_position = Vector3(x,1.015,1.085)
	elif REMOTE.has(sample):
		if sample=="grange":
			game.shift.state.traffic.grange = minf(.0,(game.shift.time-2520.)/12.)
		game.relay._process(step)
	if sample=="pool" or REMOTE.has(sample):
		game.feed.update_frame(step,game.shift,false)
	game._sync(step)
	game.storm._process(step)

func _updates() -> int:
	var n := 0
	for pane in game.storm._panes:
		n += pane.captures
	return n

func _summary(rows: Array) -> void:
	var stats := {
		"case":sample,"reflections":mode,"resolution":[root.size.x,root.size.y],
		"sampling":"scene synchronization + forced draw + image readback",
		"frames":count,"frame_step":step,"godot":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
		"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"lp_num_threads":OS.get_environment("LP_NUM_THREADS"),"msaa_2x":aa,
		"static_peak_mib":Performance.get_monitor(Performance.MEMORY_STATIC_MAX)/1048576.}
	var sorted: Array[float] = []
	var sums := [.0,.0,.0,.0,.0,.0,.0]
	for row in rows:
		sorted.append(row[0])
		for i in sums.size():
			sums[i] += row[i]
	sorted.sort()
	for p in [50,95,99,100]:
		stats["p%d_ms"%p] = sorted[clampi(ceili(count*p/100.)-1,0,count-1)]
	stats.mean_ms = sums[0]/count
	stats.visible_draws = sums[1]/count
	stats.visible_primitives = sums[2]/count
	stats.extra_mirror_draws = sums[3]/count
	stats.mirror_updates = int(sums[4])
	stats.server_draws = sums[5]/count
	stats.server_primitives = sums[6]/count
	if count>=100:
		var worst := ceili(count*.01)
		var total := .0
		for i in worst:
			total += sorted[count-1-i]
		stats.low_1_percent_fps = 1000.*worst/total
	if sample=="track" and mode!="off" and count>=30:
		_check(stats.mirror_updates>0,"Tracking shot used a stale return")
	print("Stress ",JSON.stringify(stats))
	var result := FileAccess.open(stem+".json",FileAccess.WRITE)
	if not result:
		_check(false,"Cannot write profile data")
		return
	stats.columns = ["ms","root_draws","root_primitives","mirror_draws","mirror_updates","server_draws","server_primitives"]
	stats.samples = rows
	result.store_string(JSON.stringify(stats,"  ")+"\n")
	result.close()

func _finish(code: int) -> void:
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(code)
