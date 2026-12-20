extends SceneTree
## The local CCTV snow covers every pixel. Exercise visibility and mains
## transitions with the real station. A display verifies the raw pixels too.
var game
var checks := 0
var failures := 0
var output := ""

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless":
		if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
			push_error("Use --disable-render-loop and supply an image output folder after --")
			quit(2)
			return
		output = args[0]
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-video-loss-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin({},game._campaign_ready() and not "demo" in args)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.storm.set_process(false)
	game.world.process_mode = Node.PROCESS_MODE_DISABLED
	game.prefs.msaa = not "noaa" in args
	game._apply()
	game.vignette.set_shader_parameter("fade",.0)
	await physics_frame
	var film: ColorRect = game.feed.viewport_film
	var region := film.size
	_check(not root.disable_3d,"Ordinary dispatch draw disabled")
	for i in 3:
		game.shift.power = false
		game._feed(i,false)
		_signal(false)
		_check(root.disable_3d,"Local outage kept drawing the hidden camera")
		_check(game.feed.status.text=="VIDEO LOSS","Missing loss label")
		if output!="":
			await process_frame
			await process_frame
			_pair("loss-"+str(i+1))
		game._pause()
		_check(not root.disable_3d,"Pause left the room missing")
		game._resume()
		_check(root.disable_3d,"Resume did not restore the loss screen")
		film.size = Vector2(20,20)
		_check(not root.disable_3d,"Partial coverage hid the entire room")
		film.size = region
		_check(root.disable_3d,"Restored panel no longer covered the scene")
		film.hide()
		_check(not root.disable_3d,"Hidden panel kept the scene suppressed")
		film.show()
		_check(root.disable_3d,"Shown panel failed to suppress the scene")
		_signal(true)
		_check(not root.disable_3d and game.feed.status.text=="","Restoring power failed")
		if output!="":
			await process_frame
			var live := _draw()
			_check(_visible()>0,"Restored camera omitted geometry")
			_check(live.save_png(output.path_join("restored-"+str(i+1)+".png"))==OK,"Saving live feed failed")
	_signal(false)
	if game.full_shift:
		game._remote(1,false)
		_check(not root.disable_3d,"Battery-backed camera disabled with the mains")
		_check(game.feed.status.text=="","Battery camera still reports loss")
		game._leave_device()
	game.feed.hide()
	_check(not root.disable_3d,"Closing the feed left an empty station")
	root.disable_3d = true
	game._feed(1,false)
	game.feed.hide()
	_check(root.disable_3d,"Feed overwrote a restriction from another scene")
	root.disable_3d = false
	game._feed(0,false)
	_check(root.disable_3d,"Local blackout failed after reopening the monitor")
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
		game.record.erase("campaign_"+slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	_check(not root.disable_3d,"Unloading a failed feed suppressed the next scene")
	print("Video loss / ",checks," checks / ",failures," failures")
	quit(int(failures>0))

func _signal(on: bool) -> void:
	game.shift.power = on
	game.feed.update_frame(.4,game.shift,false)
	game._sync()
	game.hud.frame(0.,"","","","",false,false)
	game.station._illumination(1.)
	game.storm._frame(game.player.camera)

func _visible() -> int:
	return root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)

func _draw() -> Image:
	game.player.camera.force_update_transform()
	RenderingServer.force_draw(false,.0)
	return root.get_texture().get_image()

func _pair(label: String) -> void:
	root.disable_3d = false
	_draw()
	var control := _draw()
	var geometry := _visible()
	var before := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	game.feed._coverage()
	var actual := _draw()
	var after := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_check(geometry>0 and _visible()==0,label+" did not eliminate hidden geometry")
	_check(before>after,label+" did not reduce draws")
	_check(not actual.is_empty() and control.get_data()==actual.get_data(),label+" image changed")
	_check(control.save_png(output.path_join(label+"-control.png"))==OK,"Saving control failed")
	_check(actual.save_png(output.path_join(label+"-result.png"))==OK,"Saving result failed")
	print(label," / ",geometry," hidden primitives / server draws ",before," to ",after)
