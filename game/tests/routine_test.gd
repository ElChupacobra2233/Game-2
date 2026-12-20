extends SceneTree
const Routine=preload("res://afterimage/routine.gd")
var total:=0
var failed:=0
func _init()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	total+=1
	if not ok:
		failed+=1
		push_error(label)

func run()->void:
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.global_position=Vector3(.02,1.35,1.1)
	for rate:int in [15,20,24,30,60,144]:
		var r:=Routine.new()
		r.setup()
		var dt:=1./rate
		# Crossing the muntin isn't another check of the parking lot.
		for _i in rate:
			r.sample(dt,cam,"",false)
		check(r.data.checks==0 and r.data.visits.is_empty(),"A starting frame is not a choice")
		for _i in rate*3:
			r.sample(dt,cam,"",true)
		check(r.data.checks==1 and r.data.visits.desk==1,"First look")
		cam.rotation.y=PI
		for _i in int(rate*.25): r.sample(dt,cam,"",true)
		cam.rotation.y=.07
		for _i in rate: r.sample(dt,cam,"",true)
		check(r.data.checks==1,"Brief glance away")
		var before:int=r.data.gaze[0]
		for _i in rate: r.sample(dt,cam,"atlas",true)
		check(r.data.gaze[0]==before and not r.data.glass,"Consult the survey")
		for _i in rate: r.sample(dt,cam,"window",true)
		check(r.data.checks==2 and r.data.gaze[0]==before,"Deliberate inspection once")
		for _i in rate: r.sample(dt,cam,"",true)
		check(r.data.checks==2,"Dismiss inspection facing the same glass")
		cam.global_position=Vector3(.02,1.61,3.2)
		cam.rotation.y=PI
		for _i in rate: r.sample(dt,cam,"",true)
		cam.global_position=Vector3(-2.,1.41,.22)
		cam.rotation.y=PI/2.
		for _i in rate*3: r.sample(dt,cam,"",true)
		check(r.data.checks==3 and r.data.visits.floor==1 and r.data.visits.west==1,"Both glass banks and walking")
		cam.global_position=Vector3(.02,1.35,1.1)
		cam.rotation.y=.0
		r.use("door")
		r.use("lamp")
		r.use("beige")
		r.use("beige")
		r.use("private notes")
		check(not r.data.used.has("private notes") and r.data.used.lamp==1,"Closed equipment list")
		var route:={"bus_route":"Ridge"}
		for _i in rate*2:
			r.watch(dt,false,true,route)
			r.watch(dt,true,false,route)
		check(r.screen().is_empty(),"Neither unattended nor during speech")
		for _i in rate: r.watch(dt,true,true,route)
		check(r.screen().gesture=="left" and r.screen().glance>0. and r.data.pause>.5,"Repeated actions recalled with a leftwards glance")
		var first_time:float=r.data.time
		for _i in rate: r.watch(dt,false,true,route)
		check(r.showing(),"Keep time while changing lenses")
		for _i in rate*27: r.watch(dt,false,true,route)
		check(not r.showing() and not r.data.seen and is_equal_approx(r.data.time,first_time),"A glance cannot reserve the whole night")
		for _i in rate: r.watch(dt,true,false,route)
		check(not r.showing(),"Other voices still take priority")
		r.watch(dt,true,true,route)
		check(r.showing() and is_equal_approx(r.data.time,first_time+dt),"Continue same movement on a quiet return")
		var snapshot=JSON.parse_string(JSON.stringify(r.data))
		var alt:=Routine.new()
		alt.setup(snapshot)
		check(alt.data.used==r.data.used and alt.data.checks==3,"Use and visit data restored")
		check(absf(alt.screen().acted-r.screen().acted)<.0001,"Restore the same frame")
		for _i in rate*5: alt.watch(dt,true,true,route)
		check(alt.screen().lean>.63,"Listener moves within range")
		var ended:=0
		for _i in rate*5:
			if alt.watch(dt,false,true,route): ended+=1
		check(ended==1 and alt.data.seen and alt.screen().is_empty(),"Leave without a forced conclusion")
		r.setup(alt.data)
		for _i in rate*20: r.watch(dt,true,true,route)
		check(r.data.seen and r.screen().is_empty(),"Does not repeat on reload")
		for source:String in ["notes","map","atlas"]:
			r.setup()
			r.use("notes")
			r.use("atlas")
			r.use(source)
			r.watch(dt,true,true,{})
			var log_entry:=source=="notes"
			check(r.screen().gesture=="write" and r.screen().logbook==log_entry,"Recall the last paper, never its text")
			r.use("atlas" if log_entry else "notes")
			r.setup(JSON.parse_string(JSON.stringify(r.data)))
			check(r.screen().logbook==log_entry,"Changing papers cannot switch an active gesture")
		for motion:String in ["red","beige","atlas","radio","door"]:
			r.setup()
			r.use(motion)
			ended=0
			var peak:=.0
			for _i in rate*12:
				if r.watch(dt,true,true,{}): ended+=1
				peak=maxf(peak,r.screen().get("lean",.0))
			check(peak>.99 and ended==1 and r.data.seen,"One complete gesture at %d fps"%rate)
	for raw in [true,null,[],{"last":123,"used":[],"film":"foo","logbook":"secret","gaze":false,"angle":INF,"visits":null},
			{"used":{"beige":-9,"crt":INF},"film":"write","angle":"bad","time":NAN,"seen":[],"glass":{}}]:
		var r:=Routine.new()
		var rec:Dictionary=r.setup(raw)
		check(rec.gaze.size()==8 and not rec.seen and not rec.logbook and not rec.glass and rec.used.is_empty(),"Validate damaged state")
	cam.queue_free()
	print("Routine • ",total," checks, ",failed," failures")
	quit(int(failed>0))
