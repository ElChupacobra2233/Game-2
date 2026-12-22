extends SceneTree
## An idle dispatcher, from an untouched desk and from every point of both
## nights at which it has been left in order. The clock of the host runs
## without speech, notices or drawing, so nothing but its own rules slows it.
## Sitting still must never cost anybody a second of a deadline, and whatever
## happens by itself comes after eight seconds at the usual speed.
## Arguments choose the short shift, or the longer one up to its fourth
## chapter or from there on: short, early, late. All three without one.
const Shift := preload("res://sim/shift.gd")
const Vigil := preload("res://incidents/vigil.gd")
const CAMPAIGN := "res://campaign/campaign.gd"
const FIXTURE := "res://tests/campaign_fixture.gd"
const DESK := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file"]
const SHORT := {
	"untouched":[],
	"desk filed":DESK,
	"bus called":[960.,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"],
	"motel cleared":[1320.,"red","hangup","radio:154.3","fire_run"],
	"exchange covered":[1890.,"red","hangup","radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police"],
	"files read":[2000.,"replay:bus","replay:relay","compare","archive","dead_air"],
	"exchange dark":[1890.,"red","hangup","breaker"],
}
const ESCORT := [960.,"red","hangup","map","pin:Cider","radio:155.7","intercept"]
var game
var checks := 0
var failures := 0
var happened := 0
var fast := -INF
var unsafe := 0
var fastest := 0.
var stops := 0
var shown := []

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func covered() -> bool:
	var s = game.shift
	if s.state.get("chapter",1)>1: return s.state.active.all(func(id): return s._solved(id))
	for id in ["bus","medic","relay","self"]:
		if s._active(id) and (id=="self" or not s.call("_%s_safe"%id)): return false
	return true

func marks() -> Array:
	var s = game.shift
	return [happened,s.history.size(),s.ringing,s.ending,s.state.get("results",{}).size(),s.state.changed,s.state.get("chapter",1),game._goal()]

## One frame of the wait. Returns how fast the night went.
func frame(dt:float) -> float:
	var s = game.shift
	game.dialogue.clear()
	game.silence = 0.
	for wait in ["intro_timer","alert_timer","task_timer"]: game.hud.set(wait,0.)
	var from:float = s.time
	var usual := 4. if from<Shift.BUS else 1.
	if shown.is_empty(): shown = marks()
	var held := covered()
	s.tick(game._pace(dt))
	game.director.frame(dt,s,game.player,game.items,"",false)
	if game.director.vigil.frame(s,game.waited>0.): stops += 1
	var rate:float = (s.time-from)/dt
	if rate>usual*1.0001: fast = s.time
	if game.haste>0. and not held: unsafe += 1
	fastest = maxf(fastest,rate)
	var before := shown
	shown = marks()
	if shown!=before and s.time-fast<Vigil.CLEAR-.001:
		check(false,"Only %.2f s of warning at %d fps. %s  %s" % [s.time-fast,roundi(1./dt),"  ".join(s.history.slice(-2)),game._goal()])
	return rate

func open(state:Dictionary) -> void:
	game.shift.restore(state.duplicate(true))
	game.director.restore()
	game.haste = 0.
	game.waited = 0.
	game.silence = 0.
	fast = -INF
	unsafe = 0
	happened = 0
	fastest = 0.
	stops = 0
	shown = []

## What came of the night, without the second at which each row was written.
func outcome() -> Dictionary:
	var state:Dictionary = game.shift.state.duplicate(true)
	state.seen = state.seen.keys()
	return {"state":state,"rows":game.shift.history.map(func(row): return row.substr(8)),"ending":game.shift.ending_id}

## The same night at the usual speed. In steps of a second, because nothing
## in it depends on the frame.
func leave_alone(state:Dictionary,until:float) -> Dictionary:
	open(state)
	var s = game.shift
	var real := 0.
	while s.time<until and s.ending=="":
		var usual := 4. if s.time<Shift.BUS else 1.
		var to := minf(floorf(s.time)+1.,until)
		var dt:float = (to-s.time)/usual
		real += dt
		s.tick(to-s.time)
		game.director.frame(dt,s,game.player,game.items,"",false)
	return {"real":real,"night":outcome()}

func sit(state:Dictionary,until:float,fps:float) -> Dictionary:
	open(state)
	var real := 0.
	var windows := {}
	var s = game.shift
	while s.time<until and s.ending=="":
		# With somebody in danger nothing may hurry, so those minutes pass in
		# longer frames. Any haste would show in them all the same.
		var dt := 1./fps if s.at_rest() and s.ringing=="" else .5
		var waiting := {}
		if s.state.get("chapter",1)>1:
			for id in s.state.active:
				if not s._solved(id): waiting[id] = true
		else:
			for id in ["bus","medic","relay","self"]:
				if s._active(id) and (id=="self" or not s.call("_%s_safe"%id)): waiting[id] = true
		var from:float = s.time
		frame(dt)
		for id in waiting:
			if not windows.has(id): windows[id] = {"real":0.,"night":0.}
			windows[id].real += dt*(4. if from<Shift.BUS else 1.)
			windows[id].night += s.time-from
		real += dt
	return {"real":real,"windows":windows,"night":outcome(),"fastest":fastest,"unsafe":unsafe,"stops":stops}

func idle(label:String,state:Dictionary,until:float,fps:=60.) -> void:
	var before := failures
	var slow := leave_alone(state,until)
	var still := sit(state,until,fps)
	check(still.unsafe==0,label+": nobody in danger while the clock ran")
	check(still.night.ending==slow.night.ending and still.night.rows==slow.night.rows,label+": the same log")
	for key in slow.night.state:
		check(still.night.state.get(key)==slow.night.state[key],label+": the same "+str(key))
	for id in still.windows:
		check(absf(still.windows[id].real-still.windows[id].night)<.6,"%s: %s keeps %.0f s" % [label,id,still.windows[id].night])
	check(still.real<=slow.real+.6,label+": never slower than before")
	print("%-20s %3d fps to %s   %6.0f s instead of %6.0f   at up to %5.2f   %d stops   %s" % [label,fps,game.shift._clock(game.shift.time,true),still.real,slow.real,still.fastest,still.stops,"" if failures==before else "%d failures" % (failures-before)])

func act(list:Array) -> void:
	for step in list:
		if step is String: game.shift.act(step)
		else: game.shift.tick(step-game.shift.time)

func short_night() -> void:
	game.begin()
	seat()
	var points := {}
	for label in SHORT:
		if label=="exchange dark": game.shift.restore(points["motel cleared"].duplicate(true))
		act(SHORT[label])
		game.shift.tick(1.)
		points[label] = game.shift.dump()
	game.shift.restore(points["desk filed"].duplicate(true))
	act(ESCORT)
	points["escort sent"] = game.shift.dump()
	for label in points:
		idle(label,points[label],Shift.SELF+Shift.LEAD+1.)
	for label in ["desk filed","motel cleared","files read"]:
		for fps in [30.,144.]: idle(label,points[label],Shift.SELF+30.,fps)

func long_night(early:bool,late:bool) -> void:
	var fixture = load(FIXTURE)
	var route = load(CAMPAIGN).new()
	game.begin({},true)
	seat()
	if early: idle("untouched long",game.shift.dump(),route.FINISH+1.)
	fixture.opening(route)
	if early: idle("opening done",route.dump(),route.FINISH+1.)
	var rates := [30.,60.,30.,144.]
	for id in route.book:
		if route.book[id].at<route.time: continue
		fixture.respond(route,id,fixture.BEST[id])
		if not (late if route.state.chapter>3 else early): continue
		# To the end of the next call, which she lets ring out.
		var next:float = route.FINISH+1.
		for other in route.book:
			if route.book[other].at>route.time: next = minf(next,route.book[other].at+Shift.LEAD+30.)
		rates.push_back(rates.pop_front())
		idle(id,route.dump(),next,rates[0])
	check(route.ending=="","The whole route was played")

func seat() -> void:
	game.hud.intro_timer = 0.
	game.curtain = 0.
	game.player.get_up()
	game.player.position = Vector3(0,.005,1.5)
	game.player.velocity = Vector3.ZERO
	game.player.take_seat(true)
	game.shift.line.connect(func(_a=null,_b=null,_c=null): happened += 1)
	game.shift.effect.connect(func(_id): happened += 1)
	game.shift.alert.connect(func(_text): happened += 1)
	game.shift.trace.connect(func(_id): happened += 1)
	for told in [game.director.caption,game.director.pair.noise]: told.connect(func(_text): happened += 1)
	game.director.entry.text_arrived.connect(func(): happened += 1)

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-idle-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.storm.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	var only := OS.get_cmdline_user_args()
	var all := only.is_empty()
	if all or "short" in only: short_night()
	if (all or "early" in only or "late" in only) and ResourceLoader.exists(CAMPAIGN) and ResourceLoader.exists(FIXTURE) and game._campaign_ready():
		long_night(all or "early" in only,all or "late" in only)
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Idle nights: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
