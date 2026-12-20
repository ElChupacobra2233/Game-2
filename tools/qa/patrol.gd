extends SceneTree
## Drive the actual front road clock, both channels and a fresh playback
## after resuming the shift. A detour, skip or distinct timeline stays quiet.
const Patrol=preload("res://storm/patrol.gd")
var mixer=preload("res://sound/sound.gd").new()
var checks:=0
var failures:=0
var heard:=0
var snapshot:={"relay_unit":"police","approach":"orchard","choices":[{"id":"relay_police","time":1900.0}],"relay_eta":2100.0}
var listener:=Camera3D.new()

func _init()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func drive(now:float)->void:
	var age:=Patrol.patrol_elapsed(snapshot,now)
	var point:=Patrol.patrol_position(age)
	mixer.sync({"time":now,"patrol_elapsed":age,"patrol_position":point})
	if age>=4.0 and age<16.0:
		check(is_equal_approx(mixer._patrol_age,age),"Track correct phase")
		check(mixer._patrol.position==point,"Follow the wheels")
	else:
		check(mixer._patrol_age<0.0 and (not mixer._patrol or not mixer._patrol.playing),"No stray traffic at "+str(now))

func run()->void:
	root.add_child(listener)
	listener.position=Vector3(.2,1.68,.97)
	root.add_child(mixer)
	mixer.car_passing.connect(func():heard+=1)
	drive(1932.)
	drive(1935.999)
	check(mixer._patrol==null,"No eager audio allocation")
	for i in 721:
		drive(1936.+i/60.)
		if i%120==0: await physics_frame
	check(heard==1,"Caption once for a continuous pass")
	var original=mixer._patrol
	check(absf(original.stream.get_length()-12.)<.02 and not original.stream.loop,"One finite timed asset")
	drive(1945.42)
	for i in 2: await physics_frame
	check(original.playing and absf(original.get_playback_position()-9.42)<.4,"Restore on east side of window")
	check(heard==1,"No late caption on resume")
	drive(1936.)
	drive(1941.74)
	for i in 2: await physics_frame
	check(original.playing and absf(original.get_playback_position()-5.74)<.4,"Jump to correct audio time")
	check(mixer._patrol==original and heard==2,"Reuse the same emitter across retries")
	snapshot.approach="meter"
	drive(1941.8)
	snapshot.approach="orchard"
	drive(1936.2)
	drive(2040.)
	check(heard==2,"No old radio chirp on standby")
	drive(1940.)
	mixer.sync({"time":1940.,"title":true})
	check(not original.playing,"Leaving the station clears traffic")
	for id in ["brass_drop","brass_pair"]:
		mixer.fx(id)
		check(mixer._cache.has(id) and mixer._cache[id].get_length()>1.0,"Claim sound "+id)
	print("Passing cruiser ",checks," checks, ",failures," failures")
	await mixer.drain()
	mixer.queue_free()
	listener.queue_free()
	await process_frame
	quit(1 if failures else 0)
