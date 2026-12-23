extends "play.gd"
## Input route from the chair to the aisle. Advance *only* the incident clock
## to stage a dispatch at 00:09. Look, walk, operate, save, return and restore
## through real device events. All new camera layers must be mutually exclusive.
const Room := preload("res://world/room.gd")
const Cart := preload("res://watch/monitor.gd")

func default_controls() -> bool:
	return not "--flat" in OS.get_cmdline_user_args()

func assigned(cam:Camera3D,layer:int) -> bool:
	return cam.cull_mask&layer!=0

func aim_return() -> bool:
	await glance(game.video.to_global(Cart.SCREEN)-game.player.camera.global_position)
	return check(game.player.target=="watch","Can point at the return on its trolley")

func frame_checks(on:bool,large:bool=false) -> void:
	var video=game.video
	var cam:Camera3D=game.player.camera
	check(assigned(cam,Cart.GHOST)==(large and on),"Actor confined to the dispatch camera")
	check(assigned(cam,Cart.BODY)==(not large),"No recursion into the tube")
	check(assigned(cam,Cart.CHAIR)!=(large and on),"Real chair stays on the floor")
	check(not game.station.replacement.visible,"First reveal reserved for the peephole")
	check(video.live==on,"Feed state agrees with the selected source")
	if not large and video.seen:
		check(assigned(video.camera,Cart.GHOST)==on,"Seated figure only on a changed line")
		check(assigned(video.camera,Cart.CHAIR)!=on,"Never two chairs on the feed")
		check(not assigned(video.camera,Cart.BODY),"Only one generation on screen")
		check(video.camera.global_position==Cart.MOUNT,"Interior mount matches floor plan")
	if on:
		check(game.station.operator_chair.visible and video.actor.visible,"Occupied on screen and empty in the room")
		for part:GeometryInstance3D in video.actor.find_children("*","GeometryInstance3D",true,false):
			check(part.layers==Cart.GHOST and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"No actor mesh or shadow bleeds into the aisle • "+part.name)

func previous_call() -> void:
	game.shift.tick(960.-game.shift.time)
	for op in ["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]:
		game.shift.act(op)
	game.shift.tick(360.)
	game.shift.act("red")
	game.shift.act("hangup")
	game.dialogue.clear()
	check(game.shift.horror>=2 and game.shift.state.changed>0,"Altered line before first inspection")

func exercise_scene() -> void:
	# Without a display the trolley has no camera of its own. Give it one, or
	# nothing below looks at what the tube would show.
	if not game.video.view: game.video._wire()
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(303)
	var cam:Camera3D=game.player.camera
	if not check(game.player.seated and game.mode=="play","At work"): return
	var before:int=game.video.captures
	await frames(12)
	check(before==0 and game.video.captures==0,"No monitor renders from the working seat")
	if not await walk(.02,3.57): return
	if not await walk(-.85,3.54): return
	if not await aim_return(): return
	if default_controls():
		await use()
		if not check(game.modal=="watch","Voluntary inspection"): return
		await frames(175)
		frame_checks(false)
		await capture("ordinary")
		await dismiss()
		await frames(37)
		if not check(game.modal=="" and not game.player.cinematic,"Leave cart in control"): return
		await glance(Vector3(.57,0.,1.))
		await frames(20)
		before=game.video.captures
		await frames(60)
		check(game.video.captures==before,"Return sleeps behind you")
	previous_call()
	if not await aim_return(): return
	await capture("aisle")
	await use()
	if default_controls():
		await frames(178)
		if not check(game.modal=="watch" and cam.fov==41.,"Comparison view"): return
		frame_checks(true)
		await capture("changed")
		await quicksave()
		await dismiss()
		await frames(14)
		await load_manual()
		await frames(7)
		check(game.modal=="watch" and game.player.cinematic,"Restore at the physical tube")
		frame_checks(true)
		await use()
	await frames(18)
	if not check(game.modal=="feeds" and game.feed.channel==2 and game.from_rack,"Large accessible return"): return
	# The engine stores fov in a 32-bit float. Compare the actual lenses
	# directly and check both conversions against the specified projection.
	check(cam.global_position.distance_to(Cart.MOUNT)<.003 and is_equal_approx(cam.fov,Cart.LENS),"Identical view on enlargement")
	check((-cam.global_basis.z).is_equal_approx(Cart.MOUNT.direction_to(Cart.AIM)),"Enlargement is aimed at the desk")
	check(cam.fov==game.video.camera.fov and cam.global_basis.is_equal_approx(game.video.camera.global_basis),"Tube and full view share lens, tilt and aim")
	frame_checks(true,true)
	await capture("enlarged")
	if pad: await press(JOY_BUTTON_RIGHT_SHOULDER)
	else: await tap(KEY_1)
	await frames()
	check(game.feed.channel==0,"Can switch away")
	frame_checks(false)
	if pad: await press(JOY_BUTTON_LEFT_SHOULDER)
	else: await tap(KEY_3)
	await frames(12)
	check(game.feed.channel==2,"Return to camera three")
	frame_checks(true,true)
	await quicksave()
	await dismiss()
	await frames(12)
	await load_manual()
	await frames(7)
	check(game.modal=="feeds" and game.from_rack,"Restored inside enlarged return")
	frame_checks(true,true)
	await dismiss()
	await frames(6)
	check(game.modal=="" and not game.player.cinematic and not game.from_rack,"Step back at cart, no teleport to desk")
	check(assigned(cam,Cart.BODY) and not assigned(cam,Cart.GHOST),"Direct vision restored")
	game.shift.act("breaker")
	await frames(6)
	if not await aim_return(): return
	await use()
	await frames(48)
	check(not game.video.live and Room._glow.z==0.,"Outage")
	if default_controls(): await capture("outage")
	await dismiss()
	await frames(5)
	game.shift.act("breaker")
	await frames(6)
	check(Room._glow.z>0.,"Power restored")
	await glance(Vector3(.57,0.,1.))
	await frames(6)
	check(not game.video.live and not assigned(cam,Cart.GHOST),"No actor carried into hallway")
