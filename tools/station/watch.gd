extends SceneTree
## The clock should be visible from the chair, and both narrow passages
## by the watch log should fit the dispatcher. Include the live console.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")
const Duty := preload("res://duty/view.gd")
var room
var player
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		push_error(message)

func _walk(to: Vector3) -> void:
	var distance: float=player.position.distance_to(to)
	var steps := ceili(distance/.04)
	var step: Vector3=(to-player.position)/steps
	for i in steps:
		player.move_and_collide(step)
	_check(player.position.distance_to(to)<.017,"Obstructed at %s en route to %s."%[player.position,to])

func _run() -> void:
	room=preload("res://world/station.gd").new()
	player=preload("res://dispatcher.gd").new()
	var desk := preload("res://desk/desk.gd").new()
	root.size=Duty.RESOLUTION
	root.add_child(room)
	root.add_child(desk)
	root.add_child(player)
	player.cinematic=true
	room.set_process(false)
	await physics_frame
	await physics_frame
	var camera: Camera3D=player.camera
	Duty.seat(camera)
	for i in 32:
		var a := i*TAU/32.
		var edge: Vector3=room.CLOCK_CENTER+Vector3(sin(a),cos(a),0.)*.199
		_check(camera.is_position_in_frustum(edge),"Clock clips screen at "+str(edge))
	camera.look_at(room.CLOCK_CENTER)
	_check(player.ray_target()=="clock","Clock unavailable from the dispatch seat.")
	player.reset()
	player.cinematic=true
	camera.look_at(room.CLOCK_CENTER)
	_check(player.ray_target()=="clock","Clock unavailable while standing.")
	for working in [true,false]:
		for desk_lamp in [true,false]:
			for line in [true,false]:
				room.sync({"lights":working,"power":line,"lamp":desk_lamp})
				room._process(.1)
				_check((Room._power.y>0.)==(working and line),"Ceiling circuit mismatch.")
				desk.sync({"lights":working,"power":line,"lamp":desk_lamp})
				_check((Room._power.x>0.)==(desk_lamp and line),"Desk circuit mismatch.")
	_check(Traced.takes(room._lens),"Clock glass missed the blackout.")
	desk.sync({})
	room.sync({})
	player.position=Vector3(2.58,.005,.614)
	_walk(Vector3(2.58,.005,-.787))
	_walk(Vector3(1.436,.005,-.787))
	_walk(Vector3(.627,.005,-.948))
	for x in [.6175,-.4875,-1.565]:
		_walk(Vector3(x,.005,-.948))
		camera.look_at(Vector3(x,1.51,-1.696))
		_check(player.ray_target()=="window","Pane unreachable at "+str(x))
		_check(room.window_side(camera)=="north","Incorrect window lens selected.")
	_walk(Vector3(1.69,.005,-.788))
	_walk(Vector3(1.69,.005,.621))
	print("Watch wall: ",checks," checks. Total failures: ",failures)
	quit(int(failures>0))
