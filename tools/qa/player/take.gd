extends "play.gd"
## One continuous first minute on ordinary controls. The input driver never
## sets a camera, dispatch time, position, item, setting or incident outcome.
## Record with a fixed 24 fps. Use a separate temporary profile for this run.
var rate:=24
var starts:=[]
var first:=0

func default_controls()->bool: return true

func seconds(value:float)->void: await frames(roundi(value*rate))

func point_at(target:Vector3,duration:float)->void:
	var count:=roundi(duration*rate)
	var from:=Vector2(game.player.rotation.y,game.player.pitch)
	var axis:Vector3=target-game.player.camera.global_position
	var yaw:=atan2(-axis.x,-axis.z)
	var pitch:=atan2(axis.y,Vector2(axis.x,axis.z).length())
	var delta:=Vector2(angle_difference(from.x,yaw),pitch-from.y)
	var middle:=root.get_visible_rect().get_center()
	for i in range(1,count+1):
		var u:=float(i)/count
		var desire:=from+delta*smoothstep(.0,1.,u)
		var error:=Vector2(angle_difference(desire.x,game.player.rotation.y),game.player.pitch-desire.y)
		var scale:float=game.player.sensitivity*.00175*game.player.camera.fov/63.
		motion(middle,(error/scale).limit_length(180.))
		await frames(1)
	await frames(3)

func clear_line()->bool:
	for _i in rate*53:
		if not game.dialogue.busy(): return true
		await frames(1)
	return check(false,"Release the line without a skip")

func mark(id:String,_who:String,_what:String)->void:
	print("%6.2f   %s   %s"%[float(Engine.get_process_frames()-first)/rate,game.clock_text(),id])
	starts.append(id)

func exercise_scene()->void:
	# Let a 60 Hz headless rehearsal use the same real-time pauses.
	rate=clampi(roundi(1./maxf(root.get_process_delta_time(),.001)),10,240)
	first=Engine.get_process_frames()
	game.dialogue.started.connect(mark)
	await seconds(2.5)
	await choose("new")
	await seconds(6.3)
	if not check(game.player.seated,"Begin at the desk"): return
	await point_at(POINTS.tape,1.39)
	if not check(game.player.target=="tape","Tape in reach"): return
	await seconds(.77)
	await use()
	await seconds(3.8)
	if not check(starts.has("handover_0"),"Kit's voice"): return
	await point_at(Vector3(-.26,1.39,-1.92),1.43)
	await seconds(4.3)
	await point_at(Vector3(1.5,1.686,-1.60),1.18)
	await seconds(2.15)
	await point_at(POINTS.radio,1.8)
	await seconds(2.2)
	await point_at(POINTS.beige,1.32)
	await seconds(3.1)
	await point_at(POINTS.crt,1.08)
	await seconds(1.8)
	await point_at(POINTS.red,1.91)
	if not await clear_line(): return
	check(starts.count("handover_6")==1,"Kit finishes the warning once")
	await seconds(1.28)
	await point_at(POINTS.radio,1.2)
	if not check(game.player.target=="radio","Find the county set"): return
	await use()
	await seconds(1.31)
	if not check(game.equipment_view=="radio","Radio face in focus"): return
	await turn_radio(0)
	await seconds(1.2)
	if not check(game.items.frequency=="155.7","Listen on County"): return
	if not await select_action("act|checkin"): return
	if not await clear_line(): return
	await seconds(.85)
	await dismiss()
	await seconds(.61)
	var map=game.papers.survey
	var pine:=Vector2(.64,.381)
	await point_at(map.to_global(map.point(pine)),1.04)
	if not check(game.player.target=="atlas","Open Bellwether survey"): return
	await use()
	await seconds(1.58)
	if not check(game.modal=="atlas","Physical survey"): return
	var marker:Vector2=game.field_view.project(pine)
	motion(marker)
	await seconds(.78)
	await click(marker)
	await seconds(2.6)
	check(game.shift.state.pin=="Pine","Mark Pine Rest while talking to County")
	print("Continuous first shift / %.3f s"%[float(Engine.get_process_frames()-first)/rate])
