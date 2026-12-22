extends "../qa/player/play.gd"
## Only advance the incident clock to stage the final warning. The operator
## still answers, approaches, aims, turns and restores through the input queue.
const SHIFT:=preload("res://sim/shift.gd")
const AIM:=Vector3(.0,.885,7.942)
const HAND:=Vector3(.212,1.528,7.969)
const GLASS:=Vector3(.0,1.604,7.977)
var heard:float=-1.
var initial:Vector3

func default_controls()->bool:
	return true

func age()->float:
	return game.shift.time-game.shift.state.knock_eta

func contact()->Vector4:
	return game.station.threshold.contact

func wait_for_elapsed(t:float)->bool:
	for i in 1300:
		if age()>=t: return true
		await frames(1)
	return check(false,"Shift did not reach the expected knock interval")

func pickup()->bool:
	game.dialogue.heard.connect(func(id:String):
		if id=="self_0": heard=game.shift.time)
	game.shift.tick(SHIFT.SELF-game.shift.time)
	game.dialogue.clear()
	await frames(7)
	if not check(game.shift.ringing=="red" and contact()==Vector4.ZERO,"Quiet glass before the red call"): return false
	check(not game.station._footprints.visible,"No tracks appear during the incoming ring")
	if not await interact("red"): return false
	if not check(game.items.receiver=="red" and game.shift.state.read.has("self"),"Answer the dispatcher's warning"): return false
	await frames(22)
	if not check(game.dialogue.current.get("id","")=="self_0","Whisper receiver active"): return false
	check(not game.station._footprints.visible,"Whisper does not install tracks while the line is open")
	if not pad:
		for i in 800:
			if heard>=.0: break
			await frames(1)
		if not check(heard>=.0 and absf(game.shift.state.knock_eta-heard-3.)<.02,"Full take schedules the three-second knock"): return false
	else:
		check(heard<.0,"Dropped before the end of the take")
	await dismiss()
	if not check(game.items.receiver=="" and game.modal=="","Handset back in cradle"): return false
	if pad:
		check(heard<.0 and age()<-6.,"Missed warning uses the delayed knock")
	return true

func stance()->bool:
	var cam:Camera3D=game.player.camera
	if not await walk(.024,4.045): return false
	await glance(AIM-cam.global_position)
	initial=game.player.position
	if not check(not game.player.seated and not game.player.cinematic and steps>0,"Unassisted walk to the entry"): return false
	if age()<-.5:
		check(contact()==Vector4.ZERO,"No premature press while looking straight at the door")
		await capture("approach")
	if not await wait_for_elapsed(3.076): return false
	var target:Transform3D=cam.global_transform
	await frames(42)
	if not check(game.shift.state.seen.has("knocked") and contact().y>.99,"A sustained hand at the glass"): return false
	check(not game.station._footprints.visible and not game.director.memory.get("tracks",true),"The floor is bare while he is still outside")
	if not check(cam.is_position_in_frustum(HAND) and cam.is_position_in_frustum(GLASS),"A regular camera can see both contact points"): return false
	if not check(target.origin.distance_to(cam.global_position)<.011 and target.basis.z.dot(cam.global_basis.z)>.9998,"The pressure never turns the head"): return false
	await capture("threshold")
	await quicksave()
	return true

func leave_it()->bool:
	var cam:Camera3D=game.player.camera
	if not await walk(.046,6.826): return false
	if not await look_at_object("peephole"): return false
	if not check(contact().y>.9 and game.modal=="" and not game.station.replacement.visible,"The viewer remains an opt-in choice"): return false
	await capture("wired-viewer")
	await glance(Vector3(-.52,.02,-1.))
	if not check(not cam.is_position_in_frustum(GLASS),"Choose to look back into the room"): return false
	if not await wait_for_elapsed(17.071): return false
	if not check(contact().x==.0 and contact().y==.0 and contact().z>.0,"The pressure receded while unobserved"): return false
	if not check(not cam.is_position_in_frustum(GLASS) and game.modal=="","No automated return to the door"): return false
	if not await look_at_object("peephole"): return false
	await capture("wet-trace")
	if not await look_at_object("door"): return false
	return check(game.shift.options("door").has("hold") and game.shift.options("door").has("open"),"The unanswered door keeps both choices")

func study_glass()->void:
	# A single backward step and the normal zoom put the water, door and
	# hanging garments in one shot. The lens returns when controls release.
	var cam:Camera3D=game.player.camera
	if pad: axis(JOY_AXIS_LEFT_Y,1.)
	else: key(KEY_S,true)
	await frames(12)
	if pad:
		axis(JOY_AXIS_LEFT_Y,.0)
		axis(JOY_AXIS_TRIGGER_LEFT,1.)
		button(JOY_BUTTON_LEFT_STICK,true)
	else:
		key(KEY_S,false)
		mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,true)
		key(KEY_CTRL,true)
	await frames(38)
	await glance(Vector3(.004,.808,7.928)-cam.global_position)
	check(game.player.crouch and cam.fov<40. and cam.global_position.y<1.093,"Lower the eye and lean in")
	check(cam.is_position_in_frustum(HAND) and cam.is_position_in_frustum(Vector3(.0,.002,7.37)),"Hand and wet floor in the same lens")
	# Let the standard restore confirmation clear on its own. The clue
	# must remain visible while a player takes a moment to look closer.
	for i in 178:
		if not game.hud.alert.visible: break
		await frames(1)
	check(not game.hud.alert.visible,"The restore notice clears before the palm withdraws")
	check(contact().y>.98 and not game.player.cinematic,"Pressure survives a voluntary lean")
	await capture("closer")
	if pad:
		axis(JOY_AXIS_TRIGGER_LEFT,.0)
		button(JOY_BUTTON_LEFT_STICK,false)
	else:
		mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,false)
		key(KEY_CTRL,false)
	await frames(28)
	check(not game.player.crouch and cam.fov>60. and cam.global_position.y>1.443,"Standing eye returns")

func restore_press()->bool:
	await load_manual()
	await frames(42)
	if not check(initial.distance_to(game.player.position)<.04 and game.modal=="","Restore on the same side of the hall"): return false
	if not check(contact().y>.99 and game.player.camera.is_position_in_frustum(HAND),"Resume a held press without a camera cut"): return false
	await capture("restored-glass")
	await study_glass()
	if not await walk(-.027,6.825): return false
	if not await look_at_object("door"): return false
	return check(game.player.walking and not game.player.cinematic,"Control at the bolt after restore")

func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(303)
	if not check(game.player.seated and game.mode=="play","At the working chair"): return
	if not await pickup(): return
	if not await stance(): return
	if not await leave_it(): return
	check(await restore_press(),"Hand pressure and freedom of movement after restore")
