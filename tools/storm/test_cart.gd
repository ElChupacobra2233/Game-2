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
	print("Cart shadows / ",cases," poses / ",culled," culls / ",failures," failures")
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
	game.player.torch.visible = false
	probe.free()
	game.player.reset()
	game.player.take_seat(true)
	guard.update(cam,false)
	_check((key.shadow_caster_mask&BODY)==0,"Ordinary desk still submits the trolley")
	guard.update(cam,true)
	_check((key.shadow_caster_mask&BODY)!=0,"Secondary view lost its shadow")
	guard.update(null,false)
	_check((key.shadow_caster_mask&BODY)!=0,"Missing camera must restore the cart")

	for pair in [[false,true],[true,false],[false,false],[true,true]]:
		game.items.lamp = pair[0]
		game.items.lights = pair[1]
		game._sync()
		game.station._illumination(1.)
		guard.update(cam,false)
		_check((task.shadow_caster_mask!=0)==pair[0],"Task lamp applied the wrong mask")
		_check((key.shadow_caster_mask!=0)==pair[1],"Fluorescent applied the wrong mask")
	guard.update(cam,true)

func _sample(lens: Camera3D, box: AABB) -> void:
	guard.update(lens,false)
	cases += 1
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

func _image() -> Image:
	# These pairs share one idle tick. Flush each changed transform,
	# including off-axis glass lenses, before forcing the draw.
	cam.force_update_transform()
	for pane in game.storm._panes:
		pane.lens.force_update_transform()
	game.video.camera.force_update_transform()
	RenderingServer.force_draw(false,.0)
	return root.get_texture().get_image()

func _control() -> void:
	if RenderingServer.frame_pre_draw.is_connected(guard._draw):
		RenderingServer.frame_pre_draw.disconnect(guard._draw)
	for lamp in guard._lights:
		lamp.shadow_caster_mask = guard._lights[lamp]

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
	print("Pair ",label," / ",actual.get_size()," eye ",cam.global_position)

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
	_secondary("standing-glass",0)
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
