extends SceneTree
## Matched game views. Only 'opening' and 'front' are ordinary player frames.
## The remaining views use fixed states and named lenses to compare set changes.
var g
var home:String
var cam:Camera3D
var failures:=0
var shots:=[]
var batch:=false
const START=preload("res://duty/view.gd")
# These local poses are common to the two station layouts. The original
# geometry predated both the mobile monitor and the close survey controls.
const LEGACY_EYE:=Vector3(0,1.015,1.085)
const COMPARE:=["desk","survey","return","landing"]
const HALL:=["door","threshold","bolt","landing"]

func _init()->void: run.call_deferred()

func draw(name_:String)->void:
	if not batch:
		if RenderingServer.get_rendering_device()!=null: await process_frame
		RenderingServer.force_draw(true)
		RenderingServer.force_draw(true)
		var frame:=root.get_texture().get_image()
		var err:=frame.save_png(home.path_join(name_+".png"))
		if err: failures+=1
	print("%s   %s   %s   %s   %.4f   %d draws   %d primitives"%[name_,g.clock_text(),cam.global_position,cam.global_rotation,cam.fov,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func pose(at:Vector3,point:Vector3,angle:float)->void:
	cam.global_position=at
	cam.look_at(point)
	cam.fov=angle

func run()->void:
	home=ProjectSettings.globalize_path("res://../build/look")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): home=arg.trim_prefix("--dir=")
		else: shots.append(arg)
	if shots==["pair"]:
		shots=["front","opening","seat","standing","map","wet"]+COMPARE
	if not shots: shots=["front","opening","seat","standing","map","wet","monitor","dispatch","door","threshold"]
	batch=DisplayServer.get_name()=="headless"
	if batch: root.size=Vector2i(1920,1080)
	DirAccess.make_dir_recursive_absolute(home)
	g=preload("res://main.tscn").instantiate()
	g.record.directory="user://matched-desk-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(g.record.directory)
	root.add_child(g)
	cam=g.player.camera
	for i in 8: await physics_frame
	if "front" in shots: await draw("front")
	for on in [true,false]:
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_ENTER
		key.keycode=KEY_ENTER
		key.pressed=on
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await physics_frame
	for i in 340: await physics_frame
	if "opening" in shots: await draw("opening")
	if g.mode!="play" or not g.player.seated or cam.global_position.distance_to(START.EYE)>.004:
		failures+=1
		push_error("Enter must leave the operator at the working desk.")
	g.set_process(false)
	g.player.set_physics_process(false)
	g.hud.visible=false
	g.vignette.set_shader_parameter("amount",0.)
	g.storm.set_process(false)
	for id in shots:
		if id in ["front","opening"]: continue
		g.begin()
		g.hud.visible=false
		g.curtain=0
		g.vignette.set_shader_parameter("fade",0.)
		g.player.cinematic=true
		if id=="survey":
			g.shift.tick(960.)
			g.shift.act("red")
			g.shift.act("hangup")
			g.dialogue.clear()
		if id in HALL or id in ["monitor","dispatch","aisle","west","close","return"]:
			g.shift.tick(960.)
			for op in ["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]: g.shift.act(op)
			g.shift.tick(360.)
			g.shift.act("red")
			g.shift.act("hangup")
			g.dialogue.clear()
			g.player.reset()
			g.player.cinematic=true
			g.player.position=Vector3(.025,.005,3.2)
		if id in HALL:
			g.shift.tick(1140.)
			g.shift.act("red")
			g.shift.act("heard:self_0")
			g.shift.tick(4.81)
			g.shift.act("hangup")
			g.dialogue.clear()
			if id=="landing":
				# Give the off-screen condition a normal frame before turning.
				# Do not switch footprints on by hand in the comparison.
				cam.global_position=LEGACY_EYE
				cam.global_rotation=Vector3(-.061,0,0)
				cam.fov=44.5
				if "last" in g.director:
					# In the short shift both are only there in the last silence.
					g.shift.act("hold")
					g.shift.tick(g.director.last.HUSH-g.shift.time)
					g.director.last.frame(.02,g.shift,cam,true)
				g._sync()
			g.player.position=Vector3(.024,.005,4.066)
		match id:
			"desk":
				cam.global_position=LEGACY_EYE
				cam.global_rotation=Vector3(-.061,0,0)
				cam.fov=44.5
			"survey":
				cam.global_position=Vector3(-.438,1.294,1.245)
				cam.global_rotation=Vector3(-.451,-.218,0)
				cam.fov=28.875
			"return": pose(Vector3(-.884,1.684,3.543),Vector3(-.99,1.437,2.722),41.)
			"standing": g.player.reset()
			"dim": g.items.lights=false
			"off": g.items.lamp=false
			"dark": g.items.lights=false;g.items.lamp=false
			"low": g.prefs.brightness=.65;g._apply()
			"high": g.prefs.brightness=1.8;g._apply()
			"map": pose(Vector3(-.245,1.086,.744),Vector3(-.35,.766,.372),54.)
			"wet": pose(Vector3(-.272,1.51,-.832),Vector3(-.143,1.26,-4.),54.)
			"monitor": pose(Vector3(.228,1.51,3.45),Vector3(-.754,1.196,.446),47.)
			"close": pose(Vector3(-.234,1.51,3.504),Vector3(-1.465,1.295,2.398),49.)
			"aisle": pose(Vector3(.086,1.51,3.796),Vector3(-1.918,1.249,.868),76.)
			"west": pose(Vector3(-1.945,1.51,1.067),Vector3(-1.36,1.295,3.94),75.)
			"dispatch":
				g._feed(2)
				g.hud.visible=false
				g.feed.update_frame(1.11,g.shift,g._camera_echo())
			"door","threshold","landing":
				if id=="door": g.shift.tick(19.)
				pose(Vector3(.024,1.51,4.066),Vector3(0,.748,7.934),43.)
			"bolt": pose(Vector3(-.015,1.51,6.148),Vector3(.078,1.227,7.954),53.)
		g._sync()
		for i in 14: await process_frame
		await draw(id)
		if id in COMPARE:
			print("Conditions ",id," / mains ",g.shift.power," / rain ",g.shift.rain," / changed ",g.shift.state.changed)
			if id=="landing" and "threshold" in g.station:
				print("Door ",g.station.threshold.contact," / tracks ",g.station._footprints.visible)
				if not g.station._footprints.visible:
					push_error("The turn should allow the trail to appear.")
					failures+=1
		g.prefs.brightness=1.05
		g._apply()
		g.vignette.set_shader_parameter("amount",0.)
	for slot in ["auto","manual","checkpoint","settings","casebook"]: g.record.erase(slot)
	DirAccess.remove_absolute(g.record.directory)
	g.quitting=true
	await g.sound.drain()
	g.queue_free()
	await process_frame
	quit(int(failures>0))
