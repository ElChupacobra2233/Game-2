extends SceneTree
## Real campaign and switchboard. A TEST is sent with projected mouse events.
## Both window banks must resolve from either side of the northwest corner.
const Campaign := preload("res://campaign/campaign.gd")
const F := preload("res://tests/campaign_fixture.gd")

var player
var room
var board
var shift
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _sync() -> void:
	room.sync({"campaign":true,"context":shift.state,"patch":shift.state.patch,"power":shift.power})

func _act(code: String) -> void:
	shift.act(code)
	_sync()

func _press(x: float, row: int) -> void:
	var event := InputEventMouseButton.new()
	event.position=player.camera.unproject_position(board.to_global(Vector3(x,board._row(row-1),.044)))
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	check(room.handle(event),"Missed the switchboard")
	board._process(.37)

func _aim(from: Vector3, target: Vector3) -> String:
	player.position=from-Vector3(0,player.EYE,0)
	player.camera.global_position=from
	player.camera.look_at(target)
	return player.ray_target()

func _approach() -> void:
	check(_aim(Vector3(3.225,1.51,5.91),Vector3(4.466,1.46,6.01))=="patch","Cannot reach board")
	room.act("patch")
	room.enter(player.camera)

func _bank(x: float, side: String, height: float) -> String:
	var at := Vector3(x,1.51,.04)
	var point := Vector3(room.pane_at_x(x),height,-1.58) if side=="north" else Vector3(-3.51,height,.04)
	check(_aim(at,point)=="window","Window target missed from "+str(at))
	var bank: String=room.window_side(player.camera)
	check(bank==side,"Wrong pane at "+str(at)+", expected "+side)
	return bank

func _route(line: int) -> void:
	shift=Campaign.new()
	F.opening(shift,"call","crew","patrol" if line==5 else "blackout")
	F.route(shift,"tower")
	F.receive(shift)
	_sync()
	_approach()
	_press(-.354,line)
	_press(.354,3)
	check(shift.state.lamp.stage=="ready" and board._check_display.visible,"Carrier did not engage")
	check("TEST %02d"%line in board._check_display.text,"Wrong incoming number")
	_press(-.911,6-line)
	check(shift.state.lamp.stage=="ready","Wrong switch energized carrier")
	_press(-.911,line)
	check("NORTH" in board._check_display.text,"First press did not request north")
	room.leave()
	_act("window:"+_bank(-2.74,"north",1.68))
	check("DROP" in board._check_display.text,"Ridge reply did not direct release")
	_approach()
	_press(-.911,line)
	check("WEST" in board._check_display.text,"Second press did not direct west")
	_press(-.765,line)
	check(shift.state.patch[line-1]==0 and board._check_display.visible,"Loss of wire cleared impossible reply")
	room.leave()
	_act("window:"+_bank(-1.89,"west",1.71))
	check("0188" in board._check_display.text,"Booth lost its contact number")
	_act("dial:0188")
	check(not board._check_display.visible,"Phone call did not release display")

func _run() -> void:
	room=preload("res://world/station.gd").new()
	player=preload("res://dispatcher.gd").new()
	root.add_child(room)
	root.add_child(player)
	room.action_requested.connect(_act)
	room.sync({"campaign":true})
	board=room.service.panel
	await physics_frame
	await physics_frame
	for x in [-2.74,-1.89]:
		for height in [1.73,.858]:
			for side in ["north","west"]:
				_bank(x,side,height)
		_aim(Vector3(x,1.51,.04),Vector3(x,1.51,1.5))
		check(room.window_side(player.camera)==("north" if x> -2.28 else "west"),"Scripted fixed lens chose wrong bank")
	for line in [5,1]:
		_route(line)
	print("Tower and booth carrier: ", checks," checks. Total failures: ",failures)
	quit(1 if failures else 0)
