extends SceneTree
## Store a moving swivel in a real shift. Use --create and --read with
## the same --run=number for a cold process boundary, or omit both flags
## for a new scene and save service in one headless test.
var game
var checks:=0
var failures:=0
var path:=""

func _initialize()->void: _run.call_deferred()

func _check(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	if failures<10:push_error(message)
	failures+=1

func _start()->void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory=path
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.station.set_process(false)

func _stop()->void:
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame

func _create()->void:
	game.begin()
	game.player.reset()
	game._sync()
	var seat=game.station.operator_chair
	for j in 60:seat.advance(1./60.)
	# Brush the outer arm of the star. Save while the chair is still rolling.
	for j in 28:
		var u:=(j+1)/28.
		game.player.position=Vector3(-.765*u,.005,1.24+.246*u)
		game._sync()
		seat.advance(1./60.)
	_check(seat._speed.length()>.1 and absf(seat._spin)>.01,"Stationary test fixture")
	var angles:=[]
	for wheel in seat._casters:angles.append(wheel.rotation.y)
	var sample:={"chair":seat.global_position,"back":seat._back.global_transform,
		"angles":angles,"speed":seat._speed,"spin":seat._spin}
	_check(game._save("manual"),"Shift write")
	_check(game.record.write("sample",sample),"Sample write")
	print("At save / ",sample.chair," / speed ",sample.speed," / spin ",sample.spin)

func _blocked(data:Dictionary,at:Vector2,body:Vector2)->void:
	var seat=game.station.operator_chair
	data.director.swivel.pose=Vector3(at.x,-.91,at.y)
	data.player.at=Vector3(body.x,.005,body.y)
	game.begin(data)
	var delta:float=seat._loose.distance_to(body)
	_check(delta>=seat.CLEARANCE-.0001,"Blocked operator "+str(body))
	_check(seat._margin(seat._loose)>=-.0001,"Chair crossed furniture "+str(body))
	_check(seat._speed.is_zero_approx() and is_zero_approx(seat._spin),"Trapped motion resumed")
	var start:Vector3=seat.position
	for i in 42:seat.advance(1./30.)
	_check(start.distance_to(seat.position)<.001,"Drift after settling "+str(body))

func _read()->void:
	var data:Dictionary=game.record.read("manual")
	var sample:Dictionary=game.record.read("sample")
	_check(not sample.is_empty() and data.get("director",{}).has("swivel"),"No stored pose")
	if failures:return
	game.begin(data)
	var seat=game.station.operator_chair
	print("On read / ",seat.global_position," / speed ",seat._speed," / spin ",seat._spin)
	_check(sample.chair.is_equal_approx(seat.global_position),"Restored position")
	_check(sample.back.is_equal_approx(seat._back.global_transform),"Restored orientation")
	_check(sample.speed.is_equal_approx(seat._speed) and is_equal_approx(sample.spin,seat._spin),"Restored velocity")
	for i in 5:_check(absf(angle_difference(sample.angles[i],seat._casters[i].rotation.y))<.0001,"Restored caster")
	seat.advance(1./60.)
	_check(sample.chair.distance_to(seat.global_position)>.0003,"Lost rolling motion")
	var old:Dictionary=data.duplicate(true)
	old.director.erase("swivel")
	old.player.at=Vector3(-.85,.005,3.54)
	game.begin(old)
	_check(seat._loose==seat.PARK and is_equal_approx(seat._yaw,seat.IDLE_YAW),"Missing legacy fallback")
	_check(seat._speed.is_zero_approx() and is_zero_approx(seat._spin),"Legacy save inherited movement")
	for broken in [false,{"pose":Vector3.ZERO},{"pose":Vector3(NAN,1.,2.)}]:
		old.director.swivel=broken
		game.begin(old)
		_check(seat._loose==seat.PARK,"Malformed pose escaped the room")
	_blocked(data,Vector2(-2.98,.916),Vector2(-2.737,1.09))
	_blocked(data,Vector2(2.95,2.843),Vector2(2.75,2.757))
	_blocked(data,Vector2(-.463,2.72),Vector2(-.245,2.668))
	_blocked(data,Vector2(.0,.94),Vector2(.0,1.28))
	_blocked(data,Vector2(-2.054,1.874),Vector2(-2.052,1.639))
	_blocked(data,seat.PARK,seat.PARK)
	var memory:Dictionary=game.director.memory
	var original=memory.swivel.duplicate(true)
	game.station.sync({"title":true,"operator_position":Vector3.ZERO,"director_memory":memory})
	seat.advance(.1)
	_check(memory.swivel==original,"Title changed the previous shift")
	game.begin()
	_check(game.player.seated and seat.position.is_equal_approx(Vector3(0.,0.,1.06)),"New game inherited chair")
	_check(seat._speed.is_zero_approx() and is_zero_approx(seat._spin),"New seat inherited movement")

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var serial:=str(OS.get_process_id())
	for a in args:
		if a.begins_with("--run="): serial=a.trim_prefix("--run=")
	if not serial.is_valid_int():
		quit(2)
		return
	path="user://qa-chair-recall-"+serial
	DirAccess.make_dir_recursive_absolute(path)
	if "--read" not in args:
		_start()
		_create()
		await _stop()
	if "--create" not in args:
		_start()
		_read()
		for slot in ["auto","checkpoint","settings","sample","manual","casebook"]:
			game.record.erase(slot)
		DirAccess.remove_absolute(path)
		await _stop()
	print("Chair relaunch / ",checks," checks / ",failures," failures")
	quit(int(failures>0))
