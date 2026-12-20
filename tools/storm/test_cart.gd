extends SceneTree
## Test all shadow rays from a cart around seated and standing cameras.
## A display additionally compares unmodified and bounded images at fixed time.
const BODY = preload("res://watch/monitor.gd").BODY
const View = preload("res://duty/view.gd")
var game
var cam: Camera3D
var guard
var key: SpotLight3D
var task: SpotLight3D
var cases := 0
var culled := 0
var quiet := 0
var trimmed := 0
var failures := 0
var output := ""

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures<12: push_error(what)
		failures += 1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var render := DisplayServer.get_name()!="headless"
	if render:
		if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
			push_error("Use --disable-render-loop and supply an image output folder after --")
			quit(2)
			return
		output = args[0]
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-cart-shadow-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.player.set_physics_process(false)
	game.storm.set_process(false)
	game.world.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.cinematic = true
	game.hud.visible = false
	game.vignette.set_shader_parameter("fade",.0)
	game.prefs.shadows = true
	game.prefs.reflections = true
	game.prefs.msaa = not "noaa" in args
	game._apply()
	cam = game.player.camera
	key = game.station._main
	task = game.desk._fixture.task
	guard = game.video.get_node("CartShadows")
	await physics_frame
	_geometry()
	if render: _images()
	_turns(render)
	_joint_margin()
	print("Cart shadows / ",cases," poses / ",culled," culls / ",failures," failures")
	print("Hidden moving casters / ",quiet," poses")
	print("Hidden rear casters / ",trimmed," poses / ",guard._rear.size()," dense meshes")
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))

func _geometry() -> void:
	var probe := SubViewport.new()
	probe.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(probe)
	var lens := Camera3D.new()
	lens.near = .027
	lens.far = 300.
	probe.add_child(lens)
	game.player.torch.visible = true
	var box: AABB = guard._body.global_transform*guard._bounds
	var count := 0
	for part in game.video.cart.find_children("*","MeshInstance3D",true,false):
		_check(part.layers==BODY,"Unexpected trolley layer")
		var bounds: AABB = part.global_transform*part.get_aabb()
		_check(box.grow(.01).encloses(bounds),"Cart bound misses "+str(part.name))
		count += 1
	_check(count>0,"Cart lacks geometry")
	for size in [Vector2i(800,600),Vector2i(1280,720),Vector2i(1680,720),Vector2i(2560,720)]:
		probe.size = size
		for j in 13:
			var t := j/12.
			var position := View.EYE.lerp(Vector3(.0,1.515,1.24),t)
			lens.fov = lerpf(View.FOV,63.,t)
			lens.global_position = position
			for i in 49:
				lens.global_rotation = Vector3(lerpf(View.TILT,-.41,t),TAU*i/48.,.0)
				_sample(lens,box)
		for point in [Vector3(.13,1.54,1.72),Vector3(-.76,1.46,3.71),
				Vector3(-2.1,1.57,2.46),Vector3(-.71,1.49,-1.13)]:
			lens.global_position = point
			for i in 18:
				lens.global_rotation = Vector3(-.017,TAU*i/18.,.0)
				_sample(lens,box)
		game.video.inspect(lens)
		guard.update(lens,false)
		_check((key.shadow_caster_mask&BODY)!=0,"Monitor inspection lost its shadow")
	_check(culled>0 and cases>culled,"Expected a mix of visible and culled cart shadows")
	_check(guard._movers.size()>=7 and quiet>0 and quiet<cases,"Missing idle shadow coverage")
	_check(trimmed>0 and trimmed<cases,"Missing rear shadow coverage")
	game.player.torch.visible = false
	probe.size = Vector2i(1280,720)
	_clock_edge(lens)
	probe.free()
	game.player.reset()
	game.player.take_seat(true)
	guard.update(cam,false)
	_check((key.shadow_caster_mask&BODY)==0,"Ordinary desk still submits the trolley")
	_check(guard._trimmed,"Ordinary desk still submits the entire rear room")
	_rear_rays(cam)
	guard.update(cam,true)
	_check((key.shadow_caster_mask&BODY)!=0,"Secondary view lost its shadow")
	_full_rear("Secondary camera")
	guard.update(cam,false)
	guard.update(null,false)
	_check((key.shadow_caster_mask&BODY)!=0,"Missing camera must restore the cart")
	_full_rear("Missing camera")

	for pair in [[false,true],[true,false],[false,false],[true,true]]:
		game.items.lamp = pair[0]
		game.items.lights = pair[1]
		game._sync()
		game.station._illumination(1.)
		guard.update(cam,false)
		_check((task.shadow_caster_mask!=0)==pair[0],"Task lamp applied the wrong mask")
		_check((key.shadow_caster_mask!=0)==pair[1],"Fluorescent applied the wrong mask")
		if not pair[0] and not pair[1]: _full_rear("Lights off")
	guard.update(cam,true)

func _clock_edge(lens: Camera3D) -> void:
	# At the rightmost window some positions of the minute and second
	# hands approach the cone before their rays can enter the picture.
	lens.fov = 57.
	lens.global_position = Vector3(.6175,1.58,-1.29)
	lens.look_at(Vector3(-2,.8,-12))
	var original: float = game.shift.time
	for t in [0.,15.,21.,35.,45.,1831.,1941.,1960.,2190.,2300.]:
		game.shift.time = t
		game._sync()
		guard.update(lens,false)
		_check(guard._cached,"Clock triggered an offscreen shadow at "+str(t))
		if guard._cached: _rays(lens,guard._movers)
	game.shift.time = original
	game._sync()

func _joint_margin() -> void:
	# A small part near a 30° beam projects farther outside the beam
	# as its ray approaches the lens. Keep it if either margin overlaps.
	var lamp := SpotLight3D.new()
	lamp.visible = false
	lamp.spot_angle = 30.
	lamp.spot_range = 3.
	root.add_child(lamp)
	var planes: Array[Plane] = [Plane(Vector3.BACK,-1.8)]
	var box := AABB(Vector3(.776,-.004,-1.004),Vector3.ONE*.008)
	_check(guard.outside(planes,box,lamp),"Separated cone and camera still redraw")
	box.position.x = .696
	_check(not guard.outside(planes,box,lamp),"Lost spotlight filtering allowance")
	box.position.x = .776
	planes[0] = Plane(Vector3.BACK,-1.05)
	_check(not guard.outside(planes,box,lamp),"Lost near-camera filtering allowance")
	lamp.free()

func _sample(lens: Camera3D, box: AABB) -> void:
	guard.update(lens,false)
	cases += 1
	if guard._cached:
		quiet += 1
		if quiet%11==1: _rays(lens,guard._movers)
	if guard._trimmed:
		trimmed += 1
		_check(not guard._cached,"Changing rear casters during a cached view")
		_rear_rays(lens)
	if (key.shadow_caster_mask&BODY)==0: culled += 1
	for lamp in game.shadows:
		if not lamp.shadow_enabled or not lamp.is_visible_in_tree() or lamp.light_energy==.0: continue
		if (lamp.shadow_caster_mask&BODY)!=0: continue
		for i in 8:
			for t: float in [1.,1.13,1.5,2.,5.]:
				var point: Vector3 = lamp.global_position.lerp(box.get_endpoint(i),t)
				if lens.is_position_in_frustum(point):
					_check(false,"A discarded shadow ray entered the image at "+str(point))
					return

func _full_rear(label: String) -> void:
	_check(not guard._trimmed,label+" kept the rear shadow test active")
	for part in guard._rear:
		_check(part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,label+" lost a room caster")

func _rear_rays(lens: Camera3D) -> void:
	var hidden := []
	for part in guard._rear:
		_check(part.layers==1 and not part in guard._movers,"Special caster in rear group")
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			hidden.append(part)
	_check(not hidden.is_empty(),"No rear shadows skipped")
	_rays(lens,hidden)

func _rays(lens: Camera3D, parts: Array) -> void:
	for part: MeshInstance3D in parts:
		_check(part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Active offscreen caster")
		var box := part.global_transform*part.get_aabb()
		for lamp: SpotLight3D in game.shadows:
			if not lamp.shadow_enabled or not lamp.is_visible_in_tree() or lamp.light_energy==.0: continue
			var limit := cos(deg_to_rad(lamp.spot_angle))
			for i in 9:
				var end := box.get_endpoint(i) if i<8 else box.get_center()
				var dir := end-lamp.global_position
				if dir.normalized().dot(-lamp.global_basis.z)<limit: continue
				for t: float in [1.,1.13,1.5,2.,5.]:
					if t*dir.length()>lamp.spot_range: break
					var target := lamp.global_position+t*dir
					if lens.is_position_in_frustum(target):
						_check(false,"A skipped shadow entered the image at "+str(target))
						return

func _image() -> Image:
	# These pairs share one idle tick. Flush each changed transform,
	# including off-axis glass lenses, before forcing the draw.
	root.get_camera_3d().force_update_transform()
	for pane in game.storm._panes:
		pane.lens.force_update_transform()
	game.video.camera.force_update_transform()
	RenderingServer.force_draw(false,.0)
	return root.get_texture().get_image()

func _control() -> void:
	if RenderingServer.frame_pre_draw.is_connected(guard._draw):
		RenderingServer.frame_pre_draw.disconnect(guard._draw)
	guard._restore()

func _pair(label: String) -> void:
	# Use a direct frame with the same clock, fixtures and camera. Change
	# only the shadow test. Cached shadow counts cannot be compared here.
	_control()
	var base := _image()
	RenderingServer.frame_pre_draw.connect(guard._draw)
	var actual := _image()
	_compare(label,base,actual)

func _compare(label: String, base: Image, actual: Image) -> void:
	_check(not actual.is_empty() and not actual.is_invisible(),label+" missing image")
	_check(base.get_data()==actual.get_data(),label+" pixels changed")
	_check(base.save_png(output.path_join(label+"-control.png"))==OK,"Could not save control")
	_check(actual.save_png(output.path_join(label+"-result.png"))==OK,"Could not save result")
	print("Pair ",label," / ",actual.get_size()," eye ",root.get_camera_3d().global_position)

func _secondary(label: String, side := -1) -> void:
	var target = game.video if side<0 else game.storm._panes[side]
	var control: Image
	for i in 2:
		if i==0: _control()
		else: RenderingServer.frame_pre_draw.connect(guard._draw)
		var before: int = target.captures
		if side<0:
			game._sync(.4)
			game.storm._frame(cam)
		else:
			target.invalidate()
			game.storm._next_pane = side
			game.storm._refresh_windows(.5)
		_check(target.captures==before+1,label+" did not request a fresh return")
		_image()
		_check((key.shadow_caster_mask&BODY)!=0,label+" skipped the trolley")
		_check(not guard._cached,label+" skipped animated casters")
		_full_rear(label)
		var pic: Image = target.view.get_texture().get_image()
		if i==0: control = pic
		else: _compare(label,control,pic)

func _images() -> void:
	game.player.reset()
	game.player.take_seat(true)
	game._sync()
	game.station._illumination(1.)
	game.storm._refresh_windows(1.)
	_image()
	_check((key.shadow_caster_mask&BODY)!=0,"First room reflection lost trolley shadows")
	_image()
	_check((key.shadow_caster_mask&BODY)==0,"Held camera kept capturing the room")
	_pair("seat")
	_secondary("seat-glass",0)
	var a := cam.global_transform
	game.player.reset()
	var b := cam.global_transform
	for fraction: float in [.25,.50,.75,1.]:
		cam.global_transform = a.interpolate_with(b,fraction)
		cam.fov = lerpf(View.FOV,63.,fraction)
		game._sync()
		game.storm._refresh_windows(.5)
		_image()
		_check((key.shadow_caster_mask&BODY)!=0,"Changing reflection skipped the trolley")
		_pair("rise-%03d"%roundi(fraction*100.))
	game.prefs.hq_glass = true
	game._sync()
	_secondary("standing-glass",0)
	_check(game.storm._panes[0].view.size.y==192,"Detailed pane did not capture")
	cam.look_at(Vector3(-3.7,1.69,.24))
	_secondary("west-glass",1)
	game.video.inspect(cam)
	game.modal = "watch"
	_secondary("tube")
	_pair("watch")
	game._feed(0,false)
	game.feed.update_frame(.4,game.shift,false)
	game.storm._frame(cam)
	_pair("pool")
	game._feed(2,false)
	game.feed.update_frame(.4,game.shift,false)
	game.storm._frame(cam)
	_pair("dispatch")
	game.feed.visible = false
	game.modal = ""
	game.player.reset()
	game.player.take_seat(true)
	for phase in ["lamp_off","ceiling_off","blackout","restored"]:
		game.items.lamp = phase!="lamp_off"
		game.items.lights = phase!="ceiling_off"
		game.shift.power = phase!="blackout"
		game._sync()
		game.station._illumination(1.)
		game.storm._refresh_windows(1.)
		_image()
		_pair(phase)

func _first(label: String, render: bool) -> void:
	game.hud.visible = false
	game._sync()
	game.station._illumination(1.)
	# The telephone and VHF each own a secondary inspection lens.
	var lens := root.get_camera_3d()
	lens.force_update_transform()
	if not render:
		guard.update(lens,false)
		if guard._cached: _rays(lens,guard._movers)
		if guard._trimmed: _rear_rays(lens)
		return
	game.storm._refresh_windows(.5)
	# Read the first live frame before forcing a control. This catches
	# stale atlas contents on instant turns or returning from a close-up.
	var actual := _image()
	_control()
	var reference := _image()
	_compare(label,reference,actual)
	RenderingServer.frame_pre_draw.connect(guard._draw)
	_image()

func _turns(render: bool) -> void:
	game.begin()
	game.prefs.physical = true
	game.prefs.reflections = false
	game._apply()
	game.player.reset()
	game.player.rotation.y = PI
	game.player.pitch = -.02
	game.player.head.rotation.x = -.02
	_first("back-hall",render)
	_check(guard._cached,"Looking down the hall kept both desk shadow maps busy")
	_full_rear("Hall")
	_check(game._save("manual"),"Could not save a view with hidden desk casters")
	game.player.rotation.y = .0
	_first("turn-back",render)
	_check(not guard._cached,"Immediate turn failed to restore moving casters")
	game._load_slot("manual")
	_first("restore-hall",render)
	_check(guard._cached,"Restored hall view lost the cache")
	_full_rear("Restored hall")
	game.modal = "window"
	game.window_pane = "north"
	game._lens(true)
	_first("north-close",render)
	_check(game._save("manual"),"Could not save the window view")
	game._close()
	game.items.receiver = "beige"
	game._open_dial("01")
	_first("dial-close",render)
	_check(root.get_camera_3d()!=cam,"Missing handset close-up")
	game._load_slot("manual")
	_check(game.modal=="window","Lost the saved inspection lens")
	_first("restore-lens",render)
	var time: float = game.shift.time
	var x: float = game.player.position.x
	game.shift.time = 1941.
	game.player.position.x = .6175
	game._lens(true)
	_first("north-clock",render)
	game.player.position.x = x
	game.shift.time = time
	game._close()
	game._restore_view({"modal":"radio"})
	_first("radio-close",render)
	_check(root.get_camera_3d()!=cam,"Missing radio close-up")
	game._close()
	guard.update(cam,false)
	_check(guard._cached,"Closing the radio did not restore the hall view")
	game.prefs.shadows = false
	game._apply()
	guard.update(cam,false)
	_check(not guard._cached,"Shadow guard active with shadows disabled")
	_full_rear("Shadows off")
