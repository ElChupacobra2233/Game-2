extends SceneTree
## Render station with real desk and glass, comparing fixed camera positions.
## From game/ run godot --audio-driver Dummy --fixed-fps 24 --script ../tools/storm/glass.gd -- /output/path
## Add "off" for the fallback, "hold" for the witness, "reply" for the lamp test,
## "booth" for the rescue route and the lost call, "staff" for road depth, or
## "patrol" for the Exchange response. Use "bench" for hidden-pane timings.
## "frustum" compares frozen images pixel for pixel with and without indoor
## culling. Use --disable-render-loop --resolution 640x360 for this check.
## "sighting" frames the unannounced lightning figure from the chair, floor
## and inspection lens. "force" supports sparse shots with --disable-render-loop.
## "window" stages both paths of the optional headlight cue in the same storm.
## "return" checks the separate surveillance camera's frame budget.
## "profile" measures the same short tracking shot in all three reflection
## modes. Use --disable-render-loop and optionally "deep" for 120 samples.
## Add "msaa" after the output path to enable 2x sample smoothing.

var camera := Camera3D.new()
var region := WorldEnvironment.new()
var station = preload("res://world/station.gd").new()
var desk = preload("res://desk/desk.gd").new()
var weather = preload("res://storm/storm.gd").new()
var output: String
var args := OS.get_cmdline_user_args()
var failed := 0
var state := {"time":50.,"rain":.65,"horror":0,"watching":true,"power":true,
	"screen":"BELLWETHER      23:47:16\nTOWER ON    RIVER 2.1 M\nQUARRY / BANK LOSS"}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	output = args[0] if args.size() else OS.get_user_data_dir()
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	if "msaa" in args:
		root.msaa_3d = Viewport.MSAA_2X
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
	region.environment = env
	root.add_child(region)
	root.add_child(camera)
	root.add_child(station)
	root.add_child(weather)
	root.add_child(desk)
	camera.near = .027
	camera.far = 300.
	camera.fov = 63.
	camera.position = Vector3(.0,1.51,1.24)
	camera.rotation.x = -.41
	camera.current = true
	state.reflections = not "off" in args
	_sync()
	if "window" in args:
		await _window()
		quit(failed)
		return
	if "return" in args:
		weather.set_process(false)
		await _monitor_capture()
		await _restore_mirror()
		quit(failed)
		return
	if "profile" in args:
		await _profile()
		await _monitor_capture()
		quit(failed)
		return
	if "frustum" in args:
		await _frustum()
		quit(failed)
		return
	if "bench" in args:
		await _benchmark()
		quit(failed)
		return
	if "patrol" in args:
		state.context = {"choices":[{"id":"relay_police","time":1900.}],
				"relay_unit":"police","relay_eta":2140.,"approach":"orchard"}
		state.time = 1942.
		state.rain = .89
		_sync()
		camera.rotation.x = -.035
		await _shot("desk_pass")
		camera.fov = 57.
		camera.position = Vector3(.0,1.58,-1.29)
		camera.look_at(Vector3(-2.,.8,-12.))
		for age in [0.,38.,40.,42.,43.2,45.]:
			state.time = 1900.+age
			_sync()
			await _shot("pass"+str(age))
		state.time = 1942.
		state.reduced_flashes = true
		_sync()
		camera.fov = 65.
		camera.position = Vector3(3.52,2.5,-2.08)
		camera.look_at(Vector3(-.36,.55,-9.2))
		await _shot("motor_pass")
		quit(failed)
		return
	if "staff" in args:
		state.reduced_flashes = true
		for mark in [[0.,2.1,"start"],[12315.,7.86,"crest"],[13500.,7.06,"drained"]]:
			state.time = mark[0]
			state.context = {"water":mark[1]}
			_sync()
			camera.fov = 57.
			camera.position = Vector3(.0,1.58,-1.29)
			camera.look_at(Vector3(-2.,.8,-12.))
			await _shot("sill_"+mark[2])
			camera.fov = 65.
			camera.position = Vector3(3.52,2.5,-2.08)
			camera.look_at(Vector3(-.36,.55,-9.2))
			await _shot("motor_"+mark[2])
		quit(failed)
		return
	if "booth" in args:
		state.power = true
		state.rain = .87
		state.reduced_flashes = true
		state.time = 8100.
		state.context = {"water":7.27,"active":["booth"]}
		camera.fov = 57.
		camera.position = Vector3(-3.31,1.58,1.01)
		camera.look_at(Vector3(-13.,1.,1.))
		_sync()
		await _shot("listening")
		state.context.orders = {"booth":{"id":"sleeve","eta":8120.}}
		for t in [8105.,8111.3,8113.8,8120.]:
			state.time = t
			_sync()
			await _shot("sleeve"+str(int(t)))
		state.time = 8520.
		state.context = {"water":7.32,"results":{"booth":"lost"}}
		_sync()
		await _shot("band")
		quit(failed)
		return
	if "sighting" in args:
		weather.set_process(false)
		state.time = 1801.
		state.rain = .887
		state.horror = 2
		for reduced in [false,true]:
			weather.sync({"time":.0,"horror":0})
			state.reduced_flashes = reduced
			state.power = not reduced
			state.seat_blend = 1.
			camera.position = Vector3(.0,1.015,1.085)
			camera.rotation = Vector3(-.061,.0,.0)
			camera.fov = 44.5
			_sync()
			weather.strike(true)
			weather._process(.237)
			await _shot("seat_reduced" if reduced else "seat",2)
			if not reduced:
				state.seat_blend = .0
				_sync()
				camera.position = Vector3(.0,1.51,1.24)
				camera.rotation.x = -.115
				camera.fov = 63.
				weather._refresh_windows(.247)
				await _shot("standing",2)
				camera.position = Vector3(-.4875,1.58,-1.29)
				camera.look_at(Vector3(-2.,.8,-12.))
				camera.fov = 57.
				weather._refresh_windows(.247)
				await _shot("inspection",2)
		quit(failed)
		return
	if "reply" in args:
		state.time = 6010.
		state.power = false
		state.rain = .91
		state.reduced_flashes = true
		state.context = {"water":7.1,"flags":{"ridge_reply":true}}
		_sync()
		camera.fov = 57.
		for x in [-1.565,-.4875,.6175]:
			camera.position = Vector3(x,1.58,-1.29)
			camera.look_at(Vector3(-2.,.8,-12.))
			await _shot("ridge"+str(int(x*1000)))
		state.context.flags = {"lot_reply":true}
		_sync()
		camera.position = Vector3(-3.31,1.58,1.01)
		camera.look_at(Vector3(-13.,1.,1.))
		await _shot("lot")
		state.context.flags = {}
		state.payphone = true
		_sync()
		await _shot("ring")
		quit(failed)
		return
	if "hold" in args:
		state.time = 12600.
		state.horror = 5
		state.silence = true
		state.reduced_flashes = true
		state.power = false
		_sync()
		weather.set_witness(true)
		await _shot("hold_desk")
		camera.rotation.x = -.035
		await _shot("hold_north")
		state.power = true
		_sync()
		await _shot("hold_power")
		# Exact lens and zoom endpoints from the nine-minute ending.
		state.time = 13500.
		state.context = {"water":7.06}
		state.rain = .45
		state.power = false
		_sync()
		camera.position = Vector3(-1.35,1.47,-1.28)
		camera.look_at(Vector3(-3.43,.48,-9.89))
		camera.fov = 22.
		await _shot("hold_lot")
		camera.fov = 13.
		await _shot("hold_receiver")
		quit(failed)
		return
	await _shot("desk")
	camera.rotation.x = -.035
	await _shot("north")
	if "short" in args:
		quit(failed)
		return
	camera.position = Vector3(-1.21,1.49,1.133)
	camera.look_at(Vector3(-3.66,1.46,-1.76))
	await _shot("corner")
	camera.position = Vector3(-1.44,1.43,.83)
	camera.look_at(Vector3(-8.15,1.08,1.22))
	await _shot("west")
	camera.fov = 57.
	camera.position = Vector3(-3.31,1.58,1.01)
	camera.look_at(Vector3(-13.,1.,1.))
	state.payphone = true
	_sync()
	await _shot("ringing")
	camera.position = Vector3(.0,1.58,-1.29)
	camera.look_at(Vector3(-2,.8,-12))
	state.payphone = false
	state.horror = 1
	state.time = 1440.
	state.rain = .945
	_sync()
	await _shot("sill")
	weather.strike()
	await _shot("ridge")
	weather.sync({"time":0.})
	_sync()
	weather.strike(true)
	await _shot("witness",3)
	weather.sync({"time":0.})
	camera.position = Vector3(2.416,1.5,.805)
	camera.look_at(Vector3(-.284,1.56,-6.12))
	state.power = false
	_sync()
	await _shot("blackout")
	quit(failed)

func _sync() -> void:
	station.sync(state)
	weather.sync(state)
	desk.sync(state)

func _shot(stem: String,count:=3) -> void:
	for i in range(count):
		await process_frame
		if "force" in args:
			RenderingServer.force_draw(true)
		else:
			await RenderingServer.frame_post_draw
	print("Glass ",stem," / draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for pane in weather._panes:
		if pane.active:
			var mirror := (pane.view as SubViewport).get_texture().get_image()
			if mirror.is_empty() or mirror.save_png(output.path_join(stem+"_"+pane.view.name+".png"))!=OK:
				failed = 1
				push_error("Missing mirror capture")
			var calls: int = pane.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			if pane.normal.z>.9 and calls<48:
				push_error("Opaque interior surfaces missing from the north reflection")
				failed = 1
	var img := root.get_texture().get_image()
	if img == null or img.is_empty() or img.save_png(output.path_join(stem+".png"))!=OK:
		failed = 1
		push_error("Missing glass screenshot "+stem)

func _captures() -> int:
	var n := 0
	for pane in weather._panes:
		n += pane.captures
	return n

func _sample_frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _benchmark() -> void:
	camera.rotation.x = -.035
	for i in range(4):
		await _sample_frame()
	print("Rendered root resolution = ", root.get_texture().get_image().get_size())
	# Same active camera and clock path, alternating ABBA to reduce bias from
	# other workloads. Warm the shader and initial capture before each pass.
	var modes := ["move","static"] if "brief" in args else ["static","move","rotate","away","overlay"]
	for mode in modes:
		var timings := [[],[]]
		for quality in [0,1,1,0]:
			state.reflections = quality==1
			state.watching = mode!="overlay"
			_sync()
			camera.rotation.y = PI if mode=="away" else .0
			camera.position.x = -.66 if mode=="move" else .0
			await _sample_frame()
			await _sample_frame()
			var count := _captures()
			var draws := .0
			for k in range(12):
				if mode=="move":
					camera.position.x = (k-5)*.11
				elif mode=="rotate":
					camera.rotation.y = k*.119
				var before := _captures()
				var start := Time.get_ticks_usec()
				await _sample_frame()
				timings[quality].append((Time.get_ticks_usec()-start)*.001)
				var rendered := _captures()-before
				if rendered>1 or (quality==0 and rendered>0):
					failed = 1
					push_error("Exceeded the one-pane update budget")
				if rendered==1:
					# Global draw totals retain stale counts for inactive viewports.
					var pane = weather._panes[1-weather._next_pane]
					draws += pane.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			print("Glass ",mode," quality ", quality," / average mirror draws ",snappedf(draws/12.,.1),
					" / pane captures ",_captures()-count)
			if mode in ["away","overlay","static"] and _captures()!=count:
				push_error("Unexpected offscreen reflection update")
				failed = 1
		var output_stats := []
		for samples in timings:
			samples.sort()
			var trimmed := .0
			for j in range(3,samples.size()-3):
				trimmed += samples[j]
			output_stats.append(snappedf(trimmed/(samples.size()-6),.01))
		print(mode, "   ms/frame (trimmed average)   off ",output_stats[0],"   on ",output_stats[1])

func _frustum() -> void:
	# Compare the same frame twice with no TIME advancement. In the room a
	# fully occluded exterior must not contribute even one pixel to the image.
	state.reflections = false
	_sync()
	weather.set_process(false)
	for i in range(3):
		RenderingServer.force_draw(false,.0)
	var screen := SubViewport.new()
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(screen)
	weather.bind_return(screen)
	var truck: MeshInstance3D = weather._service_truck
	var eye := Vector3(.0,1.51,1.24)
	var poses := [
		["seated",Vector3(.0,1.015,1.085),Vector3(.0,.954,.085),44.5,true],
		["jamb",eye,Vector3(7.81,1.,-5.92),62.,true],
		["beside",Vector3(-.49,1.58,-1.29),Vector3(7.81,1.,-5.92),57.,true],
		["north",eye,Vector3(.0,1.44,-1.7),63.,true],
		["both",Vector3(-1.21,1.49,1.133),Vector3(-3.66,1.46,-1.76),63.,true],
		["west",Vector3(-3.56,1.59,1.),Vector3(-13.,1.,1.),54.,true],
		["rear",eye,Vector3(.71,1.49,7.8),63.,false],
		["east",Vector3(2.16,1.53,.61),Vector3(3.7,1.67,.68),58.,false],
		["desk",eye,Vector3(.0,.69,.60),41.,false],
		["records",Vector3(2.66,1.49,2.62),Vector3(2.44,1.06,3.81),62.,false],
		["hall",Vector3(.0,1.53,5.46),Vector3(.0,1.21,.62),49.,true],
		["lot",Vector3(3.52,2.5,-2.08),Vector3(-.36,.55,-9.2),65.,true],
		["yard",Vector3(.81,2.46,8.44),Vector3(-.51,.61,14.1),65.,true],
	]
	for pose in poses:
		camera.position = pose[1]
		camera.look_at(pose[2])
		camera.fov = pose[3]
		await process_frame
		weather._frame(camera)
		var visible: bool = weather._scenery.visible
		var truck_visible := truck.visible
		if visible!=pose[4]:
			push_error("Unexpected exterior visibility for %s" % pose[0])
			failed = 1
		weather._scenery.visible = true
		truck.visible = true
		RenderingServer.force_draw(false,.0)
		RenderingServer.force_draw(false,.0)
		var before := root.get_texture().get_image()
		var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var triangles := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		weather._scenery.visible = visible
		truck.visible = truck_visible
		RenderingServer.force_draw(false,.0)
		var after := root.get_texture().get_image()
		var spared := draws-root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var fewer := triangles-root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var same := before.get_data()==after.get_data()
		if not same:
			before.save_png(output.path_join(pose[0]+"_before.png"))
			after.save_png(output.path_join(pose[0]+"_after.png"))
			push_error("Frame mismatch in "+pose[0])
			failed = 1
		print("Storm ",pose[0]," / saved draws ",spared," / saved triangles ",fewer," / identical ",same)
	weather.bind_return(null)
	screen.free()

func _profile() -> void:
	# Force a synchronized read after each frame. These timings intentionally
	# include readback and exclude interaction, audio and post processing.
	weather.set_process(false)
	state.seat_blend = 1.
	state.rain = 1.
	camera.rotation = Vector3(-.061,.0,.0)
	camera.fov = 44.5
	var width := root.size.x
	var frames := 120 if "deep" in args else 6
	var north = weather._panes[0]
	print("Storm motion / ",root.size," / ",RenderingServer.get_video_adapter_name(),
			" / ",frames," synchronized frames per mode")
	for mode in [-1,0,1]:
		var label: String = ["off","standard","high"][mode+1]
		state.reflections = mode>=0
		state.reflection_quality = maxi(0,mode)
		state.watching = true
		camera.position = Vector3(.49,1.015,1.085)
		_sync()
		for warm in range(3):
			# Arrive on the start mark on the last warm-up, with both
			# presets on the same capture clock for the tracking shot.
			if warm == 2:
				camera.position.x = -.21
			await process_frame
			weather._refresh_windows(1./12.)
			RenderingServer.force_draw(false,.0)
		var count := _captures()
		var start := Time.get_ticks_usec()
		var draws := .0
		var mirror_draws := .0
		var elapsed := .0
		var samples: Array[float] = []
		var img: Image
		for k in range(frames):
			await process_frame
			var frame := k%12
			camera.position.x = -.21+.07*(frame+1 if frame<6 else 11-frame)
			var before := _captures()
			start = Time.get_ticks_usec()
			weather._refresh_windows(1./12.)
			RenderingServer.force_draw(false,.0)
			img = root.get_texture().get_image()
			var ms := (Time.get_ticks_usec()-start)*.001
			elapsed += ms
			samples.append(ms)
			var n := _captures()-before
			if n>1 or (mode<0 and n>0):
				push_error("Reflection budget exceeded in "+label)
				failed = 1
			if n==1:
				mirror_draws += north.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,
						Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			draws += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var captures := _captures()-count
		if not img or img.get_width()!=width or img.save_png(output.path_join(label+".png"))!=OK:
			push_error("Missing profile frame "+label)
			failed = 1
		if mode>=0:
			var pane: Image = north.view.get_texture().get_image()
			if pane.get_size()!=north.target_size(mode) or pane.save_png(output.path_join(label+"_return.png"))!=OK:
				push_error("Missing reflected frame "+label)
				failed = 1
			if captures<1 or captures>=frames or not north.active or north.lens.cull_mask!=(1 | 32 | 64 | 128):
				push_error("Stale or unbounded reflection in "+label)
				failed = 1
		samples.sort()
		print("Storm ",label," / visible draws %.1f / pane %.1f per frame" % [draws/frames,mirror_draws/frames],
				" / ",captures," updates / %.1f ms avg / %.1f ms median" %
				[elapsed/frames,samples[frames>>1]]," / ",north.view.size,
				" / engine static %.1f MiB" % (OS.get_static_memory_usage()/1048576.))
		if frames>=100:
			var slow := .0
			var n := maxi(1,roundi(.01*frames))
			for j in range(n):
				slow += samples[frames-j-1]
			print("Storm ",label," / synchronized 1%% low %.2f fps" % (1000.*n/slow))
		# Held view, looking away, and overlay should never spend a camera.
		for check in ["held","away","overlay"]:
			camera.rotation.y = PI if check=="away" else .0
			state.watching = check!="overlay"
			if check!="held":
				camera.position.x += .11
			_sync()
			weather._refresh_windows(.25)
			if _captures()!=count+captures:
				push_error("Unexpected refresh in "+check)
				failed = 1

func _window() -> void:
	weather.set_process(false)
	# Include the actual physical writing surface. Older release archives
	# may omit those models, so the window test can run without them.
	if ResourceLoader.exists("res://duty/desk_papers.gd"):
		var paper = load("res://duty/desk_papers.gd").new()
		root.add_child(paper)
		paper.sync({"notes":"Bus 7   /   Cider Bridge\nCH. 162.4"})
	state.time = 1221.
	state.rain = .862
	state.context = {"water":4.3}
	state.seat_blend = 1.
	camera.position = Vector3(.0,1.015,1.085)
	camera.rotation = Vector3(-.061,.0,.0)
	camera.fov = 44.5
	state.reserve_window = true
	_sync()
	weather._refresh_windows(.26)
	for phase in [["before",.0],["lit",1.28],["fold",2.211],["after",5.4]]:
		state.window_cue = {"path":"look","elapsed":phase[1]}
		_sync()
		await _shot(phase[0],2)
	state.reflections = false
	state.reduced_flashes = true
	state.window_cue = {"path":"look","elapsed":2.211}
	_sync()
	weather._refresh_windows(.26)
	await _shot("steady",2)
	camera.fov = 57.
	camera.position = Vector3(.6175,1.58,-1.29)
	camera.look_at(Vector3(-2.,.8,-12.))
	state.reduced_flashes = false
	_sync()
	await _shot("right_sill",2)
	for path in ["look","avoid"]:
		if path=="look":
			camera.position = Vector3(.0,1.51,1.34)
			camera.look_at(Vector3(.14,2.85,.0))
		else:
			camera.position = Vector3(.0,1.15,1.085)
			camera.look_at(Vector3(-.047,.76,.018))
		for t in [.0,1.46,2.43,3.47]:
			state.window_cue = {"path":path,"elapsed":t}
			_sync()
			weather._refresh_windows(.26)
			await _shot(path+str(int(t*100.)),2)

func _monitor_capture() -> void:
	# A secondary view receives the same exterior while the main eye
	# points away. One capture is enough. The next frame can cull again.
	var target := SubViewport.new()
	target.size = Vector2i(160,90)
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.canvas_cull_mask = 0
	root.add_child(target)
	weather.bind_return(target)
	var feed := Camera3D.new()
	feed.cull_mask = 2
	target.add_child(feed)
	feed.position = Vector3(-.548,2.091,2.403)
	feed.look_at(Vector3(.016,1.016,.549))
	feed.fov = 34.5
	camera.rotation.y = PI
	state.reflections = true
	state.watching = true
	_sync()
	var n := _captures()
	for frame in [0,1]:
		await process_frame
		if frame==0:
			target.render_target_update_mode = SubViewport.UPDATE_ONCE
		weather._refresh_windows(.25)
		print("Return frame ",frame," / mode ",target.render_target_update_mode,
				" / exterior ",weather._scenery.visible," / mirrors ",_captures()-n)
		if weather._scenery.visible!=(frame==0) or _captures()!=n:
			push_error("Return captured a mirror or did not release the scenery")
			failed = 1
		if "force" in args or "profile" in args:
			RenderingServer.force_draw(false,.0)
		else:
			await RenderingServer.frame_post_draw
		if frame==0:
			var record := target.get_texture().get_image()
			if not record or record.save_png(output.path_join("lot_on_return.png"))!=OK:
				push_error("First monitor return missing")
				failed = 1
	print("Storm return / one capture, no secondary mirror refresh / mode ",target.render_target_update_mode)
	weather.bind_return(null)
	target.free()

func _restore_mirror() -> void:
	var north = weather._panes[0]
	camera.position = Vector3(.0,1.015,1.085)
	camera.rotation = Vector3(-.061,.0,.0)
	camera.fov = 44.5
	state.time = 1426.
	state.reflections = true
	for t in [1426.,1922.]:
		_sync()
		await process_frame
		weather._refresh_windows(.25)
		var before := _captures()
		if not north.active:
			failed = 1
			push_error("No reflection before restore")
		weather.reset_timeline()
		if north.active or north.view.render_target_update_mode!=SubViewport.UPDATE_DISABLED:
			failed = 1
			push_error("A stale mirror could render on restore")
		state.time = t
		_sync()
		weather._refresh_windows(.016)
		if not north.active or _captures()!=before+1:
			failed = 1
			push_error("Restoring the same view did not refresh exactly one mirror")
		if "force" in args:
			RenderingServer.force_draw(false,.0)
		else:
			await RenderingServer.frame_post_draw
		print("Restored mirror at ",t," / requested ",_captures()-before," capture")
