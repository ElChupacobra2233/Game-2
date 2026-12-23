extends "play.gd"
## Turn away from the desk with the red line open, walk to the doorway and
## back. The cord reaches no further. The local set is busy with its keypad here
## and does the same on an open line, see open_line.gd.

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await tap(KEY_ENTER)
	await frames(350)
	if not check(game.player.seated and game.mode=="play","Start in the chair"): return
	var held = game.desk.held
	var red: Dictionary = game.desk._phones.red
	if not await interact("red"): return
	await frames(50)
	check(game.items.receiver=="red" and red.lift>=1.,"The red receiver is up")
	check(held.shown==0. and not held.visible,"At the desk it stays in the hand")
	check(in_view(red.handset),"The hand holds it in view")
	await glance(Vector3(0.,.05,1.))
	await frames(50)
	check(held.shown==1. and held.visible and not held.local,"Facing the hall it rests at the cheek")
	check(not in_view(red.handset),"The hand has left the view")
	expose("turned")
	await walk(.25,1.75)
	await walk(.04,2.95)
	if pad: axis(JOY_AXIS_LEFT_Y,-1)
	else: key(KEY_W,true)
	await frames(110)
	if pad: axis(JOY_AXIS_LEFT_Y,0)
	else: key(KEY_W,false)
	await frames(20)
	var at := Vector2(game.player.position.x,game.player.position.z)
	check(at.y>3.5 and at.length()<=game.player.LONG+.001,"The cord ends in the doorway: %.3f" % at.y)
	check(game.items.receiver=="red" and red.lift>=1. and held.shown==1.,"The line is still open there")
	expose("doorway")
	# A step to the side follows the taut cord round and never lengthens it.
	if pad: axis(JOY_AXIS_LEFT_X,1)
	else: key(KEY_D,true)
	var longest := 0.
	var fastest := 0.
	for i in 90:
		var before := at
		await frames(1)
		at = Vector2(game.player.position.x,game.player.position.z)
		longest = maxf(longest,at.length()-maxf(game.player.reach(at),game.player.SHORT))
		fastest = maxf(fastest,at.distance_to(before)*60.)
	if pad: axis(JOY_AXIS_LEFT_X,0)
	else: key(KEY_D,false)
	check(longest<.06 and fastest<2.2,"Sideways: %.3f m over, %.2f m/s" % [longest,fastest])
	await frames(20)
	await glance(Vector3(-at.x,-.2,-at.y))
	await frames(50)
	check(held.shown==0. and not held.visible,"Turning back hands it over again")
	check(in_view(red.handset),"The hand holds it once more")
	expose("back")
	await walk(.35,1.55)
	await use()
	await frames(60)
	check(game.items.receiver=="" and red.lift<=0.,"The red line is hung up")
	# Nobody walks off with a keypad in front of them.
	await walk(.35,1.9)
	await walk(-.75,1.9)
	await walk(-.75,1.05)
	if not await interact("beige"): return
	await frames(50)
	var stood := Vector2(game.player.position.x,game.player.position.z)
	await glance(Vector3(0.,.05,1.))
	await frames(40)
	check(game.modal=="dial" and held.shown==0.,"The local receiver has no such place over the keypad")
	if pad: axis(JOY_AXIS_LEFT_Y,-1)
	else: key(KEY_W,true)
	await frames(120)
	if pad: axis(JOY_AXIS_LEFT_Y,0)
	else: key(KEY_W,false)
	at = Vector2(game.player.position.x,game.player.position.z)
	check(at.length()<=game.player.SHORT+.001 and at.distance_to(stood)<.01,"The local cord holds at %.3f m" % at.length())

func in_view(part: Node3D) -> bool:
	var eye: Camera3D = game.player.camera
	if eye.is_position_behind(part.global_position): return false
	return root.get_visible_rect().has_point(eye.unproject_position(part.global_position))

func expose(id: String) -> void:
	if captures.is_empty() or DisplayServer.get_name()=="headless": return
	for i in 3: RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	check(frame!=null and frame.save_png(captures.path_join(id+".png"))==OK,"Capture "+id)
