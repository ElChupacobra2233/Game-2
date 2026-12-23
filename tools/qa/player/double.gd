extends "monitor.gd"
## Rehearse a voluntary inspection after a rescue. Set the incident times
## directly, then use real input to answer the call, walk, look and restore.
## No detached cameras or replacement clock in the surveillance sequence.

func _wait_for(at:float)->bool:
	var r=game.director.routine
	for _i in 550:
		if r.data.time>=at or r.data.seen: break
		await frames(1)
	return check(r.data.time>=at,"Witnessed %s at %.3f, time %.3f and hold %.3f"%[r.data.film,at,r.data.time,game.director.memory.hold])

var line:="red"
var pencil:="--pencil" in OS.get_cmdline_user_args()
const CIDER:=Vector2(.537,.50)

func _trace()->bool:
	var survey=game.papers.survey
	var point:Vector3=survey.to_global(survey.point(CIDER))
	await glance(point-game.player.camera.global_position)
	if not check(game.player.target=="atlas","Reach the county survey"): return false
	await use()
	await frames(23)
	if not check(game.modal=="atlas","Open the folded paper"): return false
	if pad:
		var view=game.field_view
		for i in 260:
			var delta:Vector2=CIDER-view.cursor
			if delta.length()<.002: break
			var steer:=Vector2(delta.x,delta.y/1.5)*45.
			if steer.length()<.51: steer=steer.normalized()*.51
			axis(JOY_AXIS_LEFT_X,clampf(steer.x,-1.,1.))
			axis(JOY_AXIS_LEFT_Y,clampf(steer.y,-1.,1.))
			await frames(1)
		axis(JOY_AXIS_LEFT_X,.0)
		axis(JOY_AXIS_LEFT_Y,.0)
		await frames(2)
		await use()
	else:
		await click(game.field_view.project(CIDER))
	await frames(43)
	await dismiss()
	await frames(27)
	return check(game.modal=="" and survey.marks.size()==1 and survey.marks[0].distance_to(CIDER)<.012 and game.shift.state.pin=="Cider","One real pencil circle")

func _room_only()->void:
	var phone=game.desk._phones[line]
	var room=game.video.instruments
	check(not room.tracing and game.papers.clipboard.stick.layers==1 and (not room.pen or not room.pen.visible),"Pencil returned to the pad")
	check(not room.active,"Transmission released the instrument")
	check(phone.handset.layers==1 and phone.hook.layers==1 and phone.cord.layers==1,"Desk remains on its ordinary layer")
	check(phone.lead.shade.layers==1 and (not room.lead or not room.lead.shade.visible),"The real lead retains its own contact shadow")
	check(not room.phone or not room.phone.visible,"No borrowed receiver under the real one")
	check(not game.video.coat or not game.video.coat.visible,"No listener in the room")

func exercise_scene()->void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(310)
	var cam:Camera3D=game.player.camera
	var routine=game.director.routine
	game.shift.tick(960.-game.shift.time)
	await frames(3)
	if not await interact("red"): return
	await frames(32)
	if not check(game.items.receiver=="red" and routine.data.used.get("red")==1,"The original gesture belongs to the player"): return
	await dismiss()
	await frames(50)
	if not check(game.items.receiver=="","Replaced the receiver"): return
	if pencil:
		if not await _trace(): return
	elif "--ivory" in OS.get_cmdline_user_args():
		line="beige"
		if not await dial("2174"): return
		await frames(25)
		if not check(game.items.receiver=="beige" and routine.data.used.get("beige")==1,"Dialed Seven on the other line"): return
		await dismiss()
		await frames(55)
	for op in ["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]:
		game.shift.act(op)
	game.shift.tick(1320.-game.shift.time)
	game.shift.act("red")
	game.shift.act("hangup")
	game.dialogue.clear()
	check(game.shift.state.changed>0 and game.shift.horror>=2,"Rescue established")
	# Boots seen under the south door take the turn for the next 24 seconds. That
	# is right in a night, and director_test.gd covers it. Here they have been.
	game.director.memory.boots=true
	if not await walk(.02,3.57): return
	if not await walk(-.85,3.54): return
	await glance(Vector3(.3,.1,.97))
	await frames(183)
	if not check(routine.data.film=="","The performance waits for a voluntary look"): return
	if not await aim_return(): return
	await use()
	if not check(game.modal in ["watch","feeds"],"Watch from the aisle"): return
	if not await _wait_for(.56): return
	check(routine.data.film==("write" if pencil else ("left" if line=="beige" else "right")),"Same gesture and same hand")
	var original:Transform3D=cam.global_transform
	var lens:float=cam.fov
	var world=game.video
	var phone=game.desk._phones[line]
	var seat:Transform3D=phone.handset.global_transform
	if not await _wait_for(1.92): return
	var rig=world.instruments
	if pencil:
		var survey=game.papers.survey
		if not check(rig.tracing and not rig.active and rig.pen.visible,"Pencil picked up on CAM 03"): return
		check(game.papers.clipboard.stick.layers==Cart.CHAIR and rig.pen.layers==Cart.GHOST,"No duplicate pencil")
		var near:float=rig.pen.global_position.distance_to(survey.to_global(survey.point(survey.marks[0])))
		check(near>.022 and near<.049,"Same mark and same diameter")
		check(phone.handset.layers==1 and phone.handset.global_transform.is_equal_approx(seat),"The phone stays on the desk")
	else:
		if not check(rig.active and rig.picked==line and rig.phone.visible and rig.lead.visible and rig.hook.visible,"Phone lifts only on the tube"): return
		check(rig.lead.shade.is_inside_tree() and rig.lead.shade.layers==Cart.GHOST and phone.lead.shade.layers==Cart.CHAIR,"Only the lifted winding casts a shadow in the transmission")
		check(rig.phone.layers==Cart.GHOST and rig.hook.layers==Cart.GHOST and rig.lead.layers==Cart.GHOST,"All transmission pieces isolated")
		check(phone.handset.layers==Cart.CHAIR and phone.cord.layers==Cart.CHAIR and phone.hook.layers==Cart.CHAIR,"Receiver on its real cradle absent only from the feed")
		check(phone.handset.global_transform.is_equal_approx(seat),"Real handset undisturbed")
		check(rig.phone.global_position.distance_to(world.actor.head.global_position)<.24,"The set follows the speaker's head")
		check(rig.hook.global_position.y-phone.hook.global_position.y>.008,"Springs uncompressed")
	check(game.items.receiver=="" and game.shift.state.contact=="","No fictitious call entered on live line")
	check(not world.coat or not world.coat.visible,"No early coat")
	await capture("memory")
	await quicksave()
	var saved:Dictionary=game.record.read(save_prefix+"manual")
	var recalled:float=saved.director.habits.time
	if not await _wait_for(3.7+routine.data.pause): return
	_room_only()
	await load_manual()
	await frames(3)
	routine=game.director.routine
	check(routine.data.time>=recalled and routine.data.time<recalled+.34,"Restore inside the movement without restarting it")
	if pencil:
		check(rig.tracing and not rig.active and game.papers.clipboard.stick.layers==Cart.CHAIR,"Restore the tool during its movement")
		check(game.items.markers.size()==1 and game.shift.state.pin=="Cider","The dispatcher left no extra mark")
	else:
		check(rig.active and phone.handset.layers==Cart.CHAIR,"Restore the active line only on the return")
	if not await _wait_for(4.13+routine.data.pause): return
	check(not rig.active and not rig.tracing,"Equipment returned before the turn")
	check(not world.coat or not world.coat.visible,"Nothing visible at the start of the turn")
	if not await _wait_for(5.83+routine.data.pause): return
	check(world.coat and world.coat.visible,"One listener")
	if world.coat:
		for part:GeometryInstance3D in world.coat.find_children("*","GeometryInstance3D",true,false):
			check(part.layers==Cart.GHOST and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No borrowed light or shadow")
	var look:Vector3=-world.actor.head.global_basis.z
	var eye:Vector3=world.actor.head.global_position
	check(look.y<-.5 and look.dot(eye.direction_to(Cart.MOUNT))<-.5 and world.actor.writing,"Writes on, away from the lens, and knows of nobody")
	check(not game.station.replacement.visible,"No physical reveal")
	check(cam.global_transform.is_equal_approx(original) and is_equal_approx(cam.fov,lens),"No camera pull")
	await capture("listener")
	if game.modal=="watch":
		await use()
		await frames(9)
		check(game.modal=="feeds" and world.coat.visible,"Large view stays on this instant")
		await capture("listener-large")
	await dismiss()
	await frames(6)
	await glance(Vector3(.39,.0,1.))
	await frames(118)
	_room_only()
	check(not world.live and not assigned(cam,Cart.GHOST),"Room and mask restored in the aisle")
	check(routine.data.seen and game.director.memory.hold>20.,"A quiet interval follows the sighting")
	await quicksave()
	await load_manual()
	if not await aim_return(): return
	await use()
	await frames(273)
	check(game.director.routine.data.seen and not rig.active and not world.coat.visible,"No duplicate sighting after restore")
	await dismiss()
	await frames(4)
