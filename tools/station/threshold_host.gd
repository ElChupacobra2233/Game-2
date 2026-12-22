extends SceneTree
## Actual self-call delivery, skipped warning fallback, both door paths,
## save and reload of the fogged pane. Use a unique local save directory.
const FIXTURE:="res://tests/campaign_fixture.gd"
const Shift=preload("res://sim/shift.gd")
const CAMPAIGN:="res://campaign/campaign.gd"
var checks:=0
var failures:=0
var game

func _initialize()->void:
	_run.call_deferred()

func _check(ok: bool, reason: String)->void:
	checks+=1
	if ok: return
	if failures<9: push_error(reason)
	failures+=1

func _read()-> Vector4:
	game._sync()
	return game.station.threshold.contact

func _shift(extended:bool) -> void:
	var s
	if extended:
		var fixture=load(FIXTURE)
		s=load(CAMPAIGN).new()
		fixture.opening(s)
		fixture.route(s,"self")
	else:
		s=Shift.new()
		s.tick(Shift.SELF)
	var start:=s.dump() as Dictionary
	for skip in [false,true]:
		game.begin({},extended)
		game.shift.restore(start)
		game.player.restore({"at":Vector3(.0,.005,4.06),"yaw":PI,"pitch":-.19,"torch":false})
		game.player.set_physics_process(false)
		_check(_read()==Vector4.ZERO,"A visitor appeared before the warning.")
		game.shift.act("red")
		if not skip: game.shift.act("heard:self_0")
		game.shift.act("hangup")
		var wait:=8. if skip else 3.
		game.shift.tick(wait-.003)
		_check(_read()==Vector4.ZERO and game.shift.options("door").is_empty(),"Pressure or door choices started early.")
		game.shift.tick(.004)
		_check(game.shift.state.seen.has("knocked"),"Contact did not knock.")
		_check(_read().y==0.,"Full palm appeared on the knock.")
		game.shift.tick(1.89)
		var arriving:=_read()
		_check(arriving.y>.07 and arriving.y<.95,"The palm did not arrive gradually.")
		_check(game._save("pressure"),"Could not save the moving hand.")
		game.shift.tick(1.99)
		_check(_read().y>.97,"No pressure at the glass.")
		game.shift.tick(16.21)
		var after:=_read()
		_check(after.x==0. and after.y==0. and after.z>0.,"Glass did not hold the missing film.")
		_check(game._save("trace"),"Could not save the interrupted water film.")
		game._load_slot("pressure",extended)
		_check(_read().is_equal_approx(arriving),"Restore changed the arriving hand.")
		var here:Transform3D=game.player.camera.global_transform
		game.shift.tick(3.04)
		_check(_read().y>.97 and here.is_equal_approx(game.player.camera.global_transform),"Arrival took camera control.")
		game._load_slot("trace",extended)
		_check(_read().is_equal_approx(after),"Restore resurrected the hand.")
		for reply in ["hold","open"]:
			game._load_slot("pressure",extended)
			game.shift.tick(1.9)
			_check(game.shift.options("door").has(reply),"Lost a door response.")
			game.shift.act(reply)
			if not extended and reply=="hold":
				_held()
				continue
			_check(_read()==Vector4.ZERO,"A resolved choice left the pressure held.")
			if extended:
				_check(game.shift.state.door_reply==reply,"A physical answer was not recorded.")
				game.station._process(.44)
				var angle:float=-.5*PI if reply=="open" else .0
				_check(is_equal_approx(game.station._bolt.rotation.z,angle),"Reply did not operate the bolt.")
				_check(game._save("response"),"Could not save a door choice.")
				game._load_slot("pressure",true)
				_read()
				_check(is_zero_approx(game.station._bolt.rotation.z),"Save before the knock was left unbolted.")
				game._load_slot("response",true)
				_read()
				_check(is_equal_approx(game.station._bolt.rotation.z,angle),"Door choice changed on restore.")
			else:
				_check(game.shift.ending!="","Door choice did not conclude the shorter shift.")
	for slot in ["pressure","trace","response","checkpoint","manual","auto"]:
		game.record.erase(game._slot(slot,extended))

## The short shift goes on behind a held bolt. The hand has to come off the
## glass the way it does on an unanswered door, and only its water stays.
func _held()->void:
	_check(game.shift.ending=="" and not game.shift.options("door").has("hold") and game.shift.options("door").has("open"),"A held door closed the shift or lost its other answer.")
	var pressed:=_read()
	_check(pressed.x==1. and pressed.y>.97 and pressed.w==0.,"The answer cut the hand off the glass.")
	game.shift.tick(1.3)
	var leaving:=_read()
	_check(leaving.y>.04 and leaving.y<.96 and leaving.x>.99 and leaving.w>0.,"The hand did not lift before the shape went.")
	_check(game._save("response"),"Could not save a hand coming off the glass.")
	game.shift.tick(6.)
	var film:=_read()
	_check(film.x==0. and film.y==0. and film.z>0.,"The held door kept somebody at the glass.")
	game._load_slot("response",false)
	_check(_read().is_equal_approx(leaving) and game.shift.state.seen.has("door_hold"),"Restore changed the departing hand.")
	game.shift.tick(21.)
	_check(_read()==Vector4.ZERO,"The print never dried.")
	# An answer before the palm has landed still lets it land.
	game._load_slot("pressure",false)
	var arriving:=_read()
	game.shift.act("hold")
	_check(_read().is_equal_approx(arriving),"An early answer jumped ahead.")
	game.shift.tick(1.)
	_check(_read().y>.97,"An early answer stopped the hand in the air.")

func _run()->void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://station-pressure-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	_shift(false)
	# A staged demo deliberately omits both campaign scripts.
	if ResourceLoader.exists(CAMPAIGN):
		var has_fixture:=ResourceLoader.exists(FIXTURE)
		_check(has_fixture,"Missing extended shift fixture.")
		if has_fixture: _shift(true)
	for slot in ["casebook","settings"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	print("Door timing and typed restores: ",checks," checks. Total failures: ",failures)
	quit(int(failures>0))
