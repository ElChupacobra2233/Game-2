extends SceneTree
## Use the same lens and projection for every station art pass, including side
## glances and bright/dark power states. All material and scene code is live.
const View=preload("res://duty/view.gd")
var arguments:=OS.get_cmdline_user_args()
var home:=ProjectSettings.globalize_path("res://../build/duty")
var game
var cam:Camera3D
var failed:=0

func _init()->void: run.call_deferred()

func run()->void:
	var shots:=[]
	if DisplayServer.get_name()=="headless": root.size=View.RESOLUTION
	for arg in arguments:
		if arg.begins_with("--dir="): home=arg.trim_prefix("--dir=")
		else: shots.append(arg)
	if shots.is_empty(): shots=["seat","standing","title","reverse"]
	DirAccess.make_dir_recursive_absolute(home)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-seat-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	cam=game.player.camera
	game.set_process(false)
	game.player.set_physics_process(false)
	game.hud.visible=false
	game.vignette.set_shader_parameter("fade",0.)
	await physics_frame
	for id in shots:
		game.items.lamp=id!="off" and id!="dark"
		game.items.lights=id!="dim" and id!="dark"
		if id=="ink":
			game.items.notes="Bus 6 / 2174\nAre we still on the air?\nLeft a light on in room 3."
		if id=="dispatch":
			game.shift.time=960.
			game.shift.ringing="red"
		game.player.reset()
		if id not in ["standing","title","reverse","wide"]: game.player.take_seat(true)
		game.player.cinematic=true
		game._sync()
		match id:
			"standing":
				game.player.reset()
			"reverse":
				cam.global_position=Vector3(-.32,1.49,1.12)
				cam.look_at(Vector3(.34,1.38,6.37))
				cam.fov=62
			"title":
				game.player.title_camera(0.)
			"low":
				cam.global_position=Vector3(-.115,1.1,.932)
				cam.look_at(Vector3(.144,.831,.11))
			"red":
				cam.global_position=Vector3(.092,.98,.731)
				cam.look_at(Vector3(.299,.864,.352))
				cam.fov=29.
			"beige":
				cam.global_position=Vector3(-.624,1.04,.479)
				cam.look_at(Vector3(-.743,.845,-.025))
				cam.fov=34.
			"ink","oak":
				cam.global_position=Vector3(.01,1.14,.534)
				cam.look_at(Vector3(.042,.763,.22))
				cam.fov=31.
			"wide":
				cam.global_position=Vector3(.307,1.387,1.581)
				cam.look_at(Vector3(.0,1.154,-.206))
				cam.fov=54.
		for _i in 9: await process_frame
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(true)
			# Settle sub-viewports used for CRT, surveillance and hand-written ink.
			await process_frame
			if id==shots[0] or id in ["red","beige","ink"]: RenderingServer.force_draw(true)
			var result:=root.get_texture().get_image().save_png(home.path_join(id+".png"))
			if result!=OK: failed+=1
			print("Saved ",id,"  ",root.size,"  draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"  tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if id=="seat":
			if not cam.global_position.is_equal_approx(View.EYE) or not is_equal_approx(cam.fov,game.player.resting_fov()): failed+=1
			for p in [Vector3(.314,.76,.349),Vector3(-.751,.76,-.013),Vector3(.49,1.115,-.144),Vector3(1.56,1.73,-1.6)]:
				print(p,"  →  ",(root.get_final_transform()*cam.unproject_position(p)).round())
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed>0))
