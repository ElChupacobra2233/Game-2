extends SceneTree
## Controlled software or hardware stress cases with the complete room.
## From game/ use --disable-render-loop --fixed-fps 60 --resolution 1920x1080
## --audio-driver Dummy -s ../tools/storm/profile.gd -- /output track standard 120
## One case per process. See docs/qa/performance.md for the scene list,
## shadow counters, monitor captures and recommended hardware protocol.
## Off, standard and high isolate the pane cost at full settings. Low tests
## minimum 3D scale with no reflections, shadows, grain or MSAA. These are
## test combinations of normal settings. Final flags allow noaa to disable MSAA
## or short for a 10 Hz sample of mirror refreshes (use --fixed-fps 10).
## Append motion to a track run at --fixed-fps 12 for a short, storm-lit
## comparison without lightning. Saves each full frame and every new
## mirror image after the timed readback. Use six or more samples.
## The synthetic weather and feed states below exercise drawing only.
var step := 1./60.
var motion := false
const View := preload("res://duty/view.gd")
const CASES := ["seat","standing","track","dark","watch","pool","yard","dispatch","loss",
	"spur","dam","grange","tower","hall","files","north"]
const MODES := ["off","standard","high","low"]
const LOCAL := {"pool":0,"yard":1,"dispatch":2,"loss":0}
const REMOTE := {"spur":0,"dam":1,"grange":2,"tower":3}
const START := {"spur":10755.,"dam":12315.,"grange":2518.,"tower":6020.}
var game
var cam: Camera3D
var sample: String
var mode: String
var count: int
var stem: String
var aa := true
var unculled := false
var uncached := false
var allrear := false
var hidden_caster_frames := 0
var trimmed_frames := 0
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
		push_error("Choose /output [%s] [%s] samples [noaa] [motion] [noshadows] [unculled|uncached] [allrear]" % ["|".join(CASES),"|".join(MODES)])
		quit(2)
		return
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		push_error("A display and a writable results directory are required")
		quit(2)
		return
	sample = args[1]
	mode = args[2]
	count = int(args[3])
	aa = mode!="low" and not "noaa" in args
	unculled = "unculled" in args
	uncached = "uncached" in args and not unculled
	allrear = "allrear" in args and not unculled
	motion = "motion" in args
	if motion and (sample!="track" or count<6):
		push_error("Motion captures require the track camera and at least six frames")
		quit(2)
		return
	if motion:
		step = 1./12.
	elif "short" in args:
		step = .1
	stem = args[0].path_join(sample+"_"+mode+("_noaa" if "noaa" in args else ""))
	if "noshadows" in args: stem += "_noshadows"
	if unculled: stem += "_unculled"
	if uncached: stem += "_uncached"
	if allrear: stem += "_allrear"
	if motion:
		stem += "_motion"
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
	var guard = game.video.get_node_or_null("CartShadows")
	if unculled or uncached or allrear:
		if not guard:
			push_error("The shadow control requires the cart visibility guard")
			await _finish(2)
			return
		if unculled:
			guard.free()
		else:
			guard._restore()
			if uncached: guard._movers.clear()
			if allrear: guard._rear.clear()
	game.set_process(false)
	game.player.set_physics_process(false)
	game.storm.set_process(false)
	game.player.cinematic = true
	game.prefs.reflections = not mode in ["off","low"]
	game.prefs.hq_glass = mode=="high"
	game.prefs.msaa = aa
	game.prefs.drawn = game.Menu.DRAWN.find(.6 if mode=="low" else 1.)
	game.prefs.shadows = mode!="low" and not "noshadows" in args
	game.prefs.grain = mode!="low"
	game.prefs.flash_reduce = false
	game._apply()
	_check(is_equal_approx(root.scaling_3d_scale,game.Menu.DRAWN[game.prefs.drawn]),"3D scale was not applied")
	_check((root.msaa_3d==Viewport.MSAA_4X)==aa,"Unexpected MSAA setting")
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
	var tube_before: int = game.video.captures
	for k in count:
		await process_frame
		var before := Time.get_ticks_usec()
		if k==roundi(.25/step) and not county and not motion:
			game.storm.strike()
		_pose(k)
		RenderingServer.force_draw(false,step)
		frame = root.get_texture().get_image()
		var ms := (Time.get_ticks_usec()-before)*.001
		if is_instance_valid(guard) and guard._cached:
			hidden_caster_frames += 1
		if is_instance_valid(guard) and guard._trimmed:
			trimmed_frames += 1
		var captures := _updates()-captured
		captured += captures
		var tube_updates: int = game.video.captures-tube_before
		tube_before += tube_updates
		_check(tube_updates<=1,"Two live monitor updates in a single frame")
		_check(captures<=1,"Two mirrors in a single frame")
		_check(sample=="track" and game.prefs.reflections or captures==0,"Unexpected mirror update")
		var returns := 0
		if captures:
			var pane = game.storm._panes[1-game.storm._next_pane]
			returns = pane.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tris := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var shadow := root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		if sample=="loss":
			_check(root.disable_3d and tris==0 and shadow==0,"Local video loss still draws the world")
		var tube_draws := 0
		if tube_updates:
			tube_draws = game.video.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var total_draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var total_tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		rows.append([ms,draws,tris,returns,captures,total_draws,total_tris,shadow,tube_draws,tube_updates])
		if motion:
			var shot := stem+"_%03d"%k
			_check(frame!=null and frame.save_png(shot+".png")==OK,"Missing motion image")
			var north = game.storm._panes[0]
			if captures:
				var reflection: Image = north.view.get_texture().get_image()
				_check(reflection!=null and reflection.save_png(shot+"_pane.png")==OK,"Missing motion return")
				_check(north.eye.is_equal_approx(cam.global_position),"Reflection came from a different pose")
			print("Eye ",k," / x ",snappedf(cam.global_position.x,.001)," m / captures ",captures)
		if (k+1)%5==0 or k==count-1:
			print("Timed ",k+1," / ",count)
	_check(frame!=null and frame.save_png(stem+".png")==OK,"Missing profile image")
	_summary(rows)
	await _finish(int(failures>0))

func _prepare() -> void:
	game.shift.time = START.get(sample,1941.)
	game.shift.rain = 1.
	game.shift.power = not sample in ["dark","loss"]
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
		"tower":
			state.flags.beacon_upper = true
			state.flags.beacon_lower = true
		_:
			state.choices = [{"id":"relay_police","time":1900.}]
			state.relay_unit = "police"
			state.relay_eta = 2140.
			state.approach = "orchard"
	if REMOTE.has(sample):
		game._remote(REMOTE[sample],false)
		game.relay.set_process(false)
		_check(game.relay.channel==REMOTE[sample]+1,"Selected county lens unavailable")
	elif LOCAL.has(sample):
		game._feed(LOCAL[sample],false)
	elif sample=="standing":
		game.player.reset()
	elif sample in ["hall","files","north"]:
		game.player.reset()
		if sample=="north":
			game.player.position.x = .6175
			game.modal = "window"
			game.window_pane = "north"
			game._lens(true)
		elif sample=="hall":
			game.player.position = Vector3(.15,.0,4.64)
			cam.look_at(Vector3(.0,1.45,7.91))
		else:
			game.player.position = Vector3(.0,.0,2.1)
			cam.look_at(Vector3(3.5,1.31,1.64))
		# Measure sustained play after the chair has rolled to a stop.
		game._sync()
		for i in 28: game.station.operator_chair.advance(.1)
	elif sample=="watch":
		game.modal = "watch"
		game.video.inspect(cam)
	else:
		game.player.take_seat(true)
		# Pitch already lives on the player's head. Doubling it on the
		# camera itself would profile a different crop from the opening.
		_check(cam.global_position.is_equal_approx(View.EYE),"Unexpected seat anchor")
		_check(is_equal_approx(cam.global_rotation.x,View.TILT),"Unexpected seat pitch")
	# The live channel switch also re-enables the player's HUD. Keep the
	# real CCTV overlays and omit the player's idle interaction panel.
	game.hud.visible = false
	cam.force_update_transform()

func _pose(k: int) -> void:
	game.shift.time = START.get(sample,1941.)+k*step
	if sample=="track" or sample=="seat":
		var x := lerpf(-.21,.21,float(k)/(count-1)) if sample=="track" else .0
		cam.global_position = View.EYE+Vector3.RIGHT*x
		cam.force_update_transform()
	elif REMOTE.has(sample):
		if sample=="grange":
			game.shift.state.traffic.grange = minf(.0,(game.shift.time-2520.)/12.)
		game.relay._process(step)
	if LOCAL.has(sample) or REMOTE.has(sample):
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
		"case":sample,"profile":mode,"reflections":mode if game.prefs.reflections else "off",
		"resolution":[root.size.x,root.size.y],"scale_3d":root.scaling_3d_scale,
		"shadows":game.prefs.shadows,"grain":game.prefs.grain,"unculled":unculled,"uncached":uncached,
		"sampling":"scene synchronization + forced draw + image readback",
		"frames":count,"frame_step":step,"motion":motion,"godot":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
		"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"lp_num_threads":OS.get_environment("LP_NUM_THREADS"),"msaa_2x":aa,
		"static_peak_mib":Performance.get_monitor(Performance.MEMORY_STATIC_MAX)/1048576.}
	var sorted: Array[float] = []
	var sums := [.0,.0,.0,.0,.0,.0,.0,.0,.0,.0]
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
	stats.shadow_primitives = sums[7]/count
	stats.hidden_caster_frames = hidden_caster_frames
	stats.allrear = allrear
	stats.trimmed_frames = trimmed_frames
	stats.extra_monitor_draws = sums[8]/count
	stats.monitor_updates = int(sums[9])
	stats.texture_mib = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.
	if sample=="watch" and count>=12:
		_check(stats.monitor_updates>0,"The physical monitor failed to refresh")
	if count>=100:
		var worst := ceili(count*.01)
		var total := .0
		for i in worst:
			total += sorted[count-1-i]
		stats.low_1_percent_fps = 1000.*worst/total
	if sample=="track" and game.prefs.reflections and (motion or count>=30):
		_check(stats.mirror_updates>0,"Tracking shot used a stale return")
	print("Stress ",JSON.stringify(stats))
	var result := FileAccess.open(stem+".json",FileAccess.WRITE)
	if not result:
		_check(false,"Cannot write profile data")
		return
	stats.columns = ["ms","root_draws","root_primitives","mirror_draws","mirror_updates","server_draws","server_primitives",
			"shadow_primitives","monitor_draws","monitor_updates"]
	stats.samples = rows
	result.store_string(JSON.stringify(stats,"  ")+"\n")
	result.close()

func _finish(code: int) -> void:
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
		game.record.erase("campaign_"+slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(code)
