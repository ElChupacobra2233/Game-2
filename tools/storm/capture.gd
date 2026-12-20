extends SceneTree
## From game/: DISPLAY=:88 godot --audio-driver Dummy --script ../tools/storm/capture.gd -- /path/to/output
## Append "details" to check the roadworks, windshield and closing shot.
## For pixel checks use --disable-render-loop --resolution 1280x720 before the
## script argument, and append "signals" after the output directory.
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
	if "signals" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			push_error("The signal test requires a display.")
			quit(2)
			return
		scene.set_process(false)
		await _signals()
		quit(failed)
		return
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

# Render each pair with exactly the same camera, rain phase and exposure.
# Frustum tests alone cannot prove that a lamp survives the glass or fog.
func _still(state: Dictionary, stem: String) -> Image:
	scene.sync(state)
	scene._frame(camera)
	RenderingServer.force_draw(false,.0)
	var frame := root.get_texture().get_image()
	if frame==null or frame.is_empty() or frame.save_png(output.path_join(stem+".png"))!=OK:
		failed = 1
		push_error("Could not save "+stem)
	return frame

# A break in mains power must extinguish the yard light, while both
# lenses on the independently powered cruiser stay visibly red.
func _lens_peak(frame: Image, world: Vector3, previous: Image=null) -> float:
	if not frame or not camera.is_position_in_frustum(world):
		return .0
	var size := frame.get_size()
	var uv := camera.unproject_position(world)/root.get_visible_rect().size
	var center := Vector2i(uv*Vector2(size))
	var radius := maxi(2,roundi(size.y*.004))
	var peak := .0
	for y in range(maxi(0,center.y-radius),mini(size.y,center.y+radius+1)):
		for x in range(maxi(0,center.x-radius),mini(size.x,center.x+radius+1)):
			var lit := frame.get_pixel(x,y)
			if not previous:
				peak = maxf(peak,lit.r-maxf(lit.g,lit.b))
			else:
				var gain := lit-previous.get_pixel(x,y)
				peak = maxf(peak,minf(gain.g,gain.b))
	return peak

func _signal_delta(a: Image, b: Image, world: Vector3) -> float:
	return _lens_peak(b,world,a) if a else .0

func _check_power(lit: Image, dark: Image) -> void:
	var lamp := _signal_delta(dark,lit,scene.LAMP)
	print("Apron light / grid lift ",snappedf(lamp,.001))
	if lamp<.15:
		failed = 1
		push_error("Sodium light hidden or still on after grid failure")
	for key in ["stop_left","stop_right"]:
		var bulb: Vector3 = scene._water.get_shader_parameter(key)
		var battery := minf(_lens_peak(lit,bulb),_lens_peak(dark,bulb))
		print(key," / red lift before and after blackout ",snappedf(battery,.001))
		if battery<.17:
			failed = 1
			push_error("Battery lamp hidden at "+key)

func _check_pair(state: Dictionary, mesh: MeshInstance3D, key: String, label: String) -> void:
	state.context.flags = {}
	var off := _still(state,label+"_off")
	state.context.flags[key] = true
	var on := _still(state,label+"_on")
	var faces := mesh.mesh.get_faces()
	# Each bulb is a separate quadrilateral. Sample the two centres
	# independently so a single saturated return cannot pass both tests.
	for i in [0,6]:
		var center := mesh.to_global((faces[i]+faces[i+2])*.5)
		var delta := _signal_delta(off,on,center)
		print(label," lens ",i/6," / green and blue lift ",snappedf(delta,.001))
		if delta<.15:
			failed = 1
			push_error("Manual test lens hidden at "+label)

# This scene isolates the pane without the physical desk lamp or its halo.
# Rain under the shade can warm. The middle pane and blackout stay unchanged.
func _check_task(state: Dictionary, cool: Image) -> void:
	state.lamp = true
	var on := _still(state,"task_on")
	state.lamp = false
	var off := _still(state,"task_off")
	var size := on.get_size()
	var lit := .0
	for y in range(roundi(.365*size.y),roundi(.47*size.y)):
		for x in range(roundi(.714*size.x),roundi(.782*size.x)):
			var gain := on.get_pixel(x,y)-off.get_pixel(x,y)
			lit = maxf(lit,gain.r-gain.b)
	print("Task lamp / warm droplet lift ",snappedf(lit,.001))
	if lit<.08 or off.get_data()!=cool.get_data():
		failed = 1
		push_error("Task lamp glints missing or still lit after switch-off")
	var middle := Rect2i(0,0,roundi(size.x*.56),size.y)
	if on.get_region(middle).get_data()!=off.get_region(middle).get_data():
		failed = 1
		push_error("Task lamp glints spilled onto the middle pane")

func _signals() -> void:
	const County = preload("res://storm/county.gd")
	var state := {"power":true,"time":1221.,"rain":.871,"reflections":false,
			"reduced_flashes":true,"context":{"water":4.3}}
	camera.position = Vector3(.0,1.015,1.085)
	camera.rotation = Vector3(-.061,.0,.0)
	camera.fov = 44.5
	# Let the new camera transform reach the renderer. Do not advance
	# the process clock between the two images at a single viewpoint.
	await process_frame
	var marker := County.frame()*Vector3(1.016,.65,2.25)
	var start := _still(state,"reserve_off")
	state.window_cue = {"path":"look","elapsed":2.19}
	var lit := _still(state,"reserve_on")
	state.erase("window_cue")
	var end := _still(state,"reserve_clear")
	var change := _signal_delta(start,lit,marker)
	var residue := maxf(_signal_delta(start,end,marker),_signal_delta(end,start,marker))
	print("Reserve corner / reduced-flash lift ",snappedf(change,.001)," / residue ",residue)
	if change<.045 or residue>.01:
		failed = 1
		push_error("Side return hidden or still lit after cancellation")
	_check_task(state,end)
	state.power = false
	var dark := _still(state,"reserve_blackout")
	_check_power(end,dark)
	state.lamp = true
	if _still(state,"task_blackout").get_data()!=dark.get_data():
		failed = 1
		push_error("Task lamp glints survived the blackout")
	state.time = 6020.
	state.context.water = 7.1
	for x: float in [-1.565,-.4875,.6175]:
		_pose(Vector3(x,1.58,-1.29),Vector3(-2.,.8,-12.),57.)
		await process_frame
		_check_pair(state,scene._reply.ridge,"ridge_reply","north_"+str(roundi(x*1000.)))
	_pose(Vector3(-3.31,1.58,1.01),Vector3(-13.,1.,1.),57.)
	await process_frame
	_check_pair(state,scene._reply.lot,"lot_reply","west")
