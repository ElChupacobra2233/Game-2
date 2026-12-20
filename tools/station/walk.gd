extends "../qa/player/play.gd"
## An ordinary new shift and a walking inspection of the room using only
## production controls. No detached lens, hidden props or scene changes.

var views := PackedStringArray()

func default_controls()->bool: return true

func view(id:String,aim:Vector3=Vector3.ZERO)->void:
	if aim!=Vector3.ZERO: await glance(aim-game.player.camera.global_position)
	await frames(14)
	check(not game.player.cinematic and game.modal=="","Free movement at "+id)
	print(id,"   Eye ",game.player.camera.global_position,"   FOV ",game.player.camera.fov)
	if not views.is_empty() and not id in views: return
	if captures.is_empty() or DisplayServer.get_name()=="headless": return
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(captures.path_join(id+".png"))==OK,"Write "+id)

func exercise_scene()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--views="): views=arg.trim_prefix("--views=").split(",",false)
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(315)
	if not check(game.mode=="play" and game.player.seated,"New shift at the desk"): return
	var torch := "--flash" in OS.get_cmdline_user_args()
	if torch:
		if pad: await press(JOY_BUTTON_Y)
		else: await tap(KEY_F)
	if pad: await press(JOY_BUTTON_RIGHT_STICK)
	else: await tap(KEY_R)
	await frames(42)
	check(game.player.torch.visible==torch,"Inspection lighting preserved")
	check(game.player.camera.global_basis.z.z<-.9,"Seat turned to the south wall")
	await view("at-seat")
	if pad: await press(JOY_BUTTON_DPAD_DOWN)
	else: await tap(KEY_C)
	await frames(44)
	if not check(not game.player.seated,"Stand at the desk"): return
	await view("rear")
	if not await walk(-.654,2.051): return
	await view("west",Vector3(-3.041,.763,2.366))
	if not await walk(-2.284,1.259): return
	await view("rack",Vector3(-3.025,.752,2.467))
	if not await walk(-2.255,1.909): return
	if pad: button(JOY_BUTTON_LEFT_STICK,true)
	else: key(KEY_CTRL,true)
	await frames(32)
	await view("meter",Vector3(-2.965,.86,2.431))
	if pad: button(JOY_BUTTON_LEFT_STICK,false)
	else: key(KEY_CTRL,false)
	if not await walk(-2.398,.214): return
	await view("convector",Vector3(-3.549,.356,-.395))
	await view("desk-side",Vector3(.064,.887,.194))
	if not await walk(-2.354,1.236): return
	if not await walk(2.287,1.164): return
	await view("archive",Vector3(2.43,1.196,3.365))
	await view("chart",Vector3(3.642,1.39,.621))
	await view("ceiling",Vector3(.35,2.617,1.65))
	await view("corner",Vector3(-2.132,1.055,2.85))
	if not await walk(2.466,-.715): return
	await view("north-wall",Vector3(2.86,.306,-1.594))
	await view("desk-back",Vector3(-.29,.996,.153))
	if pad: button(JOY_BUTTON_LEFT_STICK,true)
	else: key(KEY_CTRL,true)
	await frames(32)
	await view("desk-leg",Vector3(-.19,.375,.018))
	if pad: button(JOY_BUTTON_LEFT_STICK,false)
	else: key(KEY_CTRL,false)
	check(steps>8,"Physical walk completed")
