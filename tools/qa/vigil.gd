extends SceneTree
## Sitting still in the real host, one frame after the other by hand. Every
## way out of it, everything that has to hold it off, what the room does while
## the clock on the wall runs, and the times it slows down for nothing.
## Names of scenes as arguments run only those. Whole nights of it are played
## in idle_nights.gd.
const Shift := preload("res://sim/shift.gd")
const Vigil := preload("res://incidents/vigil.gd")
const CAMPAIGN := "res://campaign/campaign.gd"
const FIXTURE := "res://tests/campaign_fixture.gd"
const DT := 1./60.
const NIGHT_START := 85620.
const NIGHT := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960.,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",1320.,"red","hangup","radio:154.3","fire_run",
	1890.,"red","hangup","radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police"]
var game
var checks := 0
var failures := 0
var clock := 0.
var usual := 1.
var rate := 0.
var nights := {}
var strikes := []
var ticked := 0

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func frame() -> void:
	var from:float = game.shift.time
	usual = 4. if from<Shift.BUS else 1.
	game.player._physics_process(DT)
	game._process(DT)
	for part in [game.storm,game.station,game.desk]: part._process(DT)
	clock += DT
	rate = (game.shift.time-from)/DT

func step(seconds:float) -> void:
	for i in roundi(seconds/DT): frame()

func until(done:Callable,limit:float) -> bool:
	for i in roundi(limit/DT):
		if done.call(): return true
		frame()
	return done.call()

func usually() -> bool:
	return rate<=usual*1.0001

func act(list:Array) -> void:
	for item in list:
		if item is String: game.shift.act(item)
		else: game.shift.tick(item-game.shift.time)
	game.dialogue.clear()

## Everything said, read and shown so far is over, and Fitch has given up on
## his plate. She has just sat down.
func open(id:String,at:=0.) -> void:
	game.begin(nights[id].duplicate(true))
	game.director.entry.data.stage = "expired"
	if at>game.shift.time: game.shift.tick(at-game.shift.time)
	game.items.receiver = ""
	game.silence = 0.
	game.curtain = 0.
	seat()
	frame()
	settle()
	strikes.clear()
	ticked = _ticks()

## The clock at full speed. The six seconds before it are measured elsewhere,
## and the room keeps its small sounds to itself for a while.
func running(id:String) -> bool:
	open(id)
	game.director.memory.hold = 90.
	frame()
	game.waited = Vigil.SETTLED-.1
	return until(func(): return rate>14.,12.)

func settle() -> void:
	game.dialogue.clear()
	for timer in ["intro_timer","help_timer","alert_timer","task_timer"]: game.hud.set(timer,0.)
	game.director.memory.hold = 0.

func seat() -> void:
	game.player.get_up()
	game.player.position = Vector3(0,.005,1.5)
	game.player.velocity = Vector3.ZERO
	game.player.take_seat(true)
	face(0.,game.player.View.TILT)

func face(yaw:float,pitch:float) -> void:
	game.player.rotation.y = yaw
	game.player.pitch = pitch
	game.player.head.rotation.x = pitch

func remember(id:String) -> void:
	check(game._save("manual"),"Keep "+id)
	nights[id] = game.record.read(game._slot("manual"))

func evening() -> void:
	game.begin()
	seat()
	settle()
	act(NIGHT.slice(0,10))
	game.shift.tick(1.)
	game.curtain = 0.
	remember("filed")
	act(NIGHT.slice(10,18))
	remember("bus")
	act(NIGHT.slice(18,23))
	remember("motel")
	act(NIGHT.slice(23))
	remember("exchange")
	act([2135.,"compare","replay:relay","archive","dead_air"])
	remember("quiet")
	# Another night. The clinic's own van, and Medic 3 behind Bus 7. She has
	# talked to both of them, so neither has a reason to ring.
	game.begin()
	seat()
	act(NIGHT.slice(0,18)+[1320.,"red","hangup",1520.,"dial:6211","motel_clinic","hangup",1531.,"red","hangup","dial:2174","cal_aftermath","hangup"])
	remember("ridge")

func the_run() -> void:
	# Six seconds of nothing, three to gather speed, and never past 00:03.
	open("filed")
	check(game._goal()=="On watch. Check the files, or sit still and the night passes.","It says so once: "+game._goal())
	check(until(func(): return not usually(),20.),"The clock on the wall runs")
	check(absf(game.waited-Vigil.SETTLED)<.05,"After six seconds of nothing, not %.2f" % game.waited)
	var from := clock
	check(until(func(): return rate>14.99,5.) and absf(clock-from-Vigil.GATHER)<.1,"At fifteen to one three seconds later, not %.2f" % (clock-from))
	var top := 0.
	var spare := INF
	var rang := INF
	var passed := INF
	var pause := INF
	while game.shift.time<Shift.BUS and game.shift.ringing=="":
		var next:float = game.shift.next_moment()
		frame()
		top = maxf(top,rate)
		if passed<INF and pause==INF and not usually(): pause = clock-passed
		if next<Shift.BUS and game.shift.time>=next: passed = clock
		if game.shift.time<next and next-game.shift.time<Vigil.CLEAR: spare = minf(spare,usual*1.0001-rate)
		if game.shift.ringing!="": rang = game.shift.time
	check(top<=15.0001 and top>14.9,"Never faster than fifteen to one")
	check(spare>=0.,"The last eight seconds before a creak or a call keep their usual speed")
	check(absf(rang-Shift.BUS)<=4.*DT+.001,"Bus 7 rings on its second")
	check(absf(pause-Vigil.LINGER)<.05,"A noise in the walls has %.2f s to itself" % pause)
	step(12.)
	check(usually() and game.haste==0.,"A ringing phone is not a quiet night")
	# It does not set off for the few seconds left before a report.
	open("quiet",Shift.RELAY+Shift.LEAD-Vigil.CLEAR-Vigil.WORTH+1.)
	while game.shift.time<Shift.RELAY+Shift.LEAD-.1:
		frame()
		check(usually(),"Too little left to run for")

func event(kind:String) -> InputEvent:
	var made:InputEvent
	match kind:
		"key":
			made = InputEventKey.new()
			made.physical_keycode = KEY_F8
			made.keycode = KEY_F8
			made.pressed = true
		"button":
			made = InputEventMouseButton.new()
			made.button_index = MOUSE_BUTTON_MIDDLE
			made.pressed = true
		"mouse","resting mouse":
			made = InputEventMouseMotion.new()
			made.relative = Vector2(3,1) if kind=="mouse" else Vector2(1,-1)
			made.screen_relative = made.relative
		"pad":
			made = InputEventJoypadButton.new()
			made.button_index = JOY_BUTTON_PADDLE1
			made.pressed = true
		_:
			made = InputEventJoypadMotion.new()
			made.axis = JOY_AXIS_LEFT_Y if kind=="left stick" else JOY_AXIS_RIGHT_X
			made.axis_value = .3 if kind!="resting stick" else .11
	return made

func send(made:InputEvent) -> void:
	Input.parse_input_event(made)
	Input.flush_buffered_events()

func give(kind:String) -> void:
	send(event(kind))

func touches() -> void:
	for kind in ["key","button","mouse","pad","right stick","left stick"]:
		check(running("quiet"),"The night runs before the "+kind)
		var began := clock
		give(kind)
		frame()
		check(rate<14.5,"The %s is felt at once" % kind)
		until(usually,1.)
		check(usually() and clock-began<=.2501,"The %s brings the clock back in %.3f s" % [kind,clock-began])
		if "stick" in kind:
			# Held there it keeps the clock where it is.
			step(8.)
			check(usually(),"A held "+kind)
			var home := event(kind)
			home.axis_value = 0.
			send(home)
			settle()
			game.director.memory.hold = 90.
			seat()
			began = clock
			frame()
		until(func(): return not usually(),12.)
		check(absf(clock-began-Vigil.SETTLED)<.05,"Six seconds again after the %s, not %.2f" % [kind,clock-began])
	# Held against the end of her neck a stick turns nothing and sends nothing.
	check(running("quiet"),"The night runs before the held stick")
	game.player.look(Vector2(0.,9000.))
	var down := event("right stick")
	down.axis = JOY_AXIS_RIGHT_Y
	send(down)
	step(8.)
	check(usually() and game.waited==0.,"A stick held down is not a hand at rest")
	down = event("right stick")
	down.axis = JOY_AXIS_RIGHT_Y
	down.axis_value = 0.
	send(down)
	# What a hand at rest does is not a movement.
	check(running("quiet"),"The night runs under a resting hand")
	for i in 90:
		if i%30==0: give("resting mouse")
		give("resting stick")
		frame()
		check(rate>4. or game.shift.time>game.director.next_moment(game.shift)-40.,"A hand that only rests does not count")
	# A slow look round comes in steps too small to notice one by one.
	check(running("quiet"),"The night runs before a slow look round")
	var turned := 0.
	while not usually() and turned<2.:
		game.player.look(Vector2(.6,0.))
		frame()
		turned += DT
	check(turned<.7,"A slow look round counts within %.2f s" % turned)

func hold_offs() -> void:
	# Whatever is going on, the night waits for it.
	var stops := {
		"a notice":func(): game.hud.message("[ Something ]",3.),
		"a lifted receiver":func(): game.items.receiver = "beige",
		"a voice":func(): game.dialogue.enqueue("ridge_access_0","Lenora","Somebody is talking."),
		"the storm holding its breath":func(): game.silence = 3.,
		"a sheet of paper":func(): game.use("map"),
		"a wait at the terminal":func(): game.standing_by = true,
		"looking over her shoulder":func(): face(1.3,0.),
		"standing up":func(): game.player.get_up(),
		"her own number coming back":func(): game.director.pair.playing = true,
		"a step in the hall":func(): game.director.echo = .6,
		"a new task":func():
			game.shift.objective = "Trace the old exchange • 150.9 or 0009"
			game.hud.shown_task = game.shift.objective
			game.hud.task_timer = 5.
	}
	for label in stops:
		check(running("quiet"),"The night runs before "+label)
		stops[label].call()
		step(.25)
		check(usually(),"It stops for "+label)
	# Whatever else is happening in the room keeps it from running.
	open("quiet")
	var director = game.director
	check(not director.occupied(),"An empty room")
	for stage in ["armed","voice","pending","look","avoid"]:
		director.window.data.stage = stage
		check(director.occupied(),"The warning on the red line, "+stage)
	director.window.data.stage = "idle"
	director.routine.data.film = "door"
	check(director.occupied(),"A film on the door monitor")
	director.routine.data.film = ""
	for stage in ["armed","local"]:
		director.entry.data.stage = stage
		check(director.occupied(),"A test of the door plate, "+stage)
	director.entry.data.stage = "matched"
	director.entry.data.echo = 0.
	check(director.occupied(),"An answer through the plate")
	director.entry.data.heard = 3
	check(not director.occupied(),"The whole of it")
	director.entry.data.stage = "expired"
	check(not director.occupied(),"And an empty room again")
	# Being told to sit still is no task.
	check(running("quiet"),"The night runs before the reminder")
	game.hud.task_timer = 10.
	step(.3)
	check(rate>10.,"Being on watch is no task")
	# Somebody in danger. The phone has been put down again.
	game.begin()
	seat()
	act(NIGHT.slice(0,10)+[960.,"red","hangup"])
	for i in 20:
		settle()
		step(1.)
		check(usually() and game.haste==0.,"No hurry with nine people on a bridge")
	check(running("quiet"),"The night runs before a pause")
	give("key")
	game._pause()
	var at:float = game.shift.time
	step(8.)
	check(game.shift.time==at,"A pause is a pause")
	game._resume()
	step(.3)
	check(usually(),"And she starts from nothing afterwards")

## Ticks of the clock on the wall since she sat down.
func ticks() -> int:
	return _ticks()-ticked

func _ticks() -> int:
	return game.sound.get_children().filter(func(n): return n.get_meta("transient","")=="tick").size()

func the_room() -> void:
	# At fifteen to one nothing may rattle, flicker or step back.
	open("ridge")
	check(game.storm._traffic.x>0. and game.storm._traffic.y>0.,"Bus 7 and Medic 3 climb the ridge")
	var beacon := {}
	for i in 60:
		frame()
		beacon[snappedf(game.storm._traffic.w,.001)] = true
	check(beacon.size()>30,"The beacon turns at the usual speed")
	check(until(func(): return rate>14.,20.),"The night runs over the ridge")
	var second:float = game.station._second_hand
	var tube:String = game.desk._display._last
	var before := ticks()
	var writes := 0
	var swept := 0.
	beacon = {}
	for i in 60:
		frame()
		check(game.station._second_hand>=second,"The second hand never steps back")
		swept += game.station._second_hand-second
		second = game.station._second_hand
		beacon[snappedf(game.storm._traffic.w,.001)] = true
		writes += int(game.desk._display._last!=tube)
		tube = game.desk._display._last
	check(swept>13. and swept<16.,"It sweeps a quarter of the dial in a second, not %.1f s" % swept)
	check(absf(angle_difference(game.station._clock_hands[2].rotation.z,-TAU*fposmod(second,60.)/60.))<.0001,"On the dial")
	check(writes<=1,"The tube follows by the minute, not %d times a second" % writes)
	check(beacon.size()==1,"The rescue lights hold steady")
	check(ticks()==before,"No ticking at that speed")
	# It comes back into its beat without a step the wrong way.
	give("key")
	for i in 90:
		frame()
		check(game.station._second_hand>=second,"Nor on the way down")
		second = game.station._second_hand
	check(second==floorf(NIGHT_START+game.shift.time),"And beats the seconds again")
	# From her chair she hears the clock once it has slowed down, and only then.
	check(running("quiet") and ticks()==0,"Not one while it runs")
	# She has looked about before. The radio in front of her has its label.
	game.player.oriented = true
	until(usually,20.)
	frame()
	before = ticks()
	step(6.)
	check(absi(ticks()-before-6)<=1,"It ticks for her once a second, %d in six" % (ticks()-before))
	var prompt:Control = game.hud.prompt_bg
	check(prompt.visible and prompt.modulate.a==0. and game.hud.dot.modulate.a==0.,"Nothing is written across the room meanwhile")
	give("key")
	frame()
	check(prompt.visible and prompt.modulate.a==1. and game.hud.dot.modulate.a==1.,"The first touch brings the prompt back")
	before = ticks()
	step(3.)
	check(ticks()==before,"Until she moves")

func mari() -> void:
	# Her breath and the receiver on its cord keep the pace of the rain.
	var booth = game.storm._yard.booth
	var context := {"active":["booth"],"orders":{"booth":{"id":"cut","at":8400.,"eta":8400.}},"patch":[0,0,0,0,0,6],"results":{}}
	var most := {}
	for hurried in [false,true]:
		var last := 0.
		game.storm.reset_timeline()
		most[hurried] = 0.
		for i in 240:
			var now := 8100.+(i*DT*(15. if hurried else 1.))
			game.storm.sync({"time":now,"context":context,"hurried":hurried and i>0,"power":true,"chapter":4})
			game.storm._process(DT)
			var chest:float = booth.mari._bones.get_bone_pose_position(booth.mari.TRUNK+1).y
			if i>1: most[hurried] = maxf(most[hurried],absf(chest-last))
			last = chest
	check(most[false]>0. and most[true]>most[false]*.5 and most[true]<=most[false]*1.05,"She breathes no faster: %.6f and %.6f" % [most[true],most[false]])

func nobody() -> void:
	# After 00:23:40 the clock slows down once and there is no call. The first
	# time the payroll clock prints. It has been waiting for that.
	open("quiet",2150.)
	check(not game.director.memory.has("punched"),"A clean card")
	check(until(func(): return game.director.vigil.phantom<INF,60.),"A moment that is not there")
	var at:float = game.director.vigil.phantom
	var began := INF
	var spare := INF
	while game.shift.time<at-.02:
		frame()
		if game.shift.time>at-Vigil.CLEAR: spare = minf(spare,1.0001-rate)
		if began==INF and rate<=1.0001 and game.shift.time>at-15.: began = clock
	check(spare>=0. and clock-began>8.9 and clock-began<11.,"It keeps still for %.1f s" % (clock-began))
	check(not game.director.memory.has("punched") and strikes.is_empty(),"Nothing yet")
	step(.5)
	check(game.director.memory.has("punched") and strikes.size()==1 and "clack" in game.hud.alert.text,"Then somebody clocks in down the hall")
	check(1 in game.director.memory.vigil,"Once")
	check(game._save("manual"),"Save after it")
	until(func(): return game.shift.time>=2429.,120.)
	check(strikes.size()==1 and game.director.vigil.phantom==INF,"And no second time that night")
	game._load_slot("manual")
	seat()
	check(1 in game.director.memory.vigil,"Not after loading either")
	var alone := true
	while game.shift.time<2380.:
		settle()
		frame()
		alone = alone and game.director.vigil.phantom==INF
	check(alone,"The clock runs straight through to the exchange")
	# Wherever it falls there is room to run before it and after it.
	open("quiet",2150.)
	var first := INF
	var last := -INF
	for i in 300:
		game.director.vigil.phantom = INF
		game.director.vigil._plan(game.shift,Shift.RELAY+Shift.LEAD)
		first = minf(first,game.director.vigil.phantom)
		last = maxf(last,game.director.vigil.phantom)
	check(first>=Vigil.FROM+38. and first<2250. and last<=Vigil.LATEST and last>2355.,"Between %s and %s" % [game.shift._clock(first,true),game.shift._clock(last,true)])
	# The card is already stamped. The clock slows down and nothing comes.
	open("quiet",2150.)
	game.director.memory.punched = true
	step(1.)
	settle()
	strikes.clear()
	until(func(): return game.director.vigil.phantom<INF,60.)
	at = game.director.vigil.phantom
	check(until(func(): return game.shift.time>at-Vigil.CLEAR,60.) and usually(),"It slows down all the same")
	var said := false
	var stays := true
	while game.shift.time<at+4.:
		frame()
		said = said or game.hud.alert_timer>0. or game.shift.ringing!=""
		if game.shift.time<at+Vigil.LINGER-.1: stays = stays and usually()
	check(not said and strikes.is_empty(),"For nothing at all")
	check(stays,"And stays a little longer")
	check(until(func(): return rate>8.,6.),"And the night goes on")
	# Moving before it shows keeps it for later. Moving after spends it.
	open("quiet",2150.)
	until(func(): return game.director.vigil.phantom<INF,60.)
	give("key")
	step(.1)
	check(game.director.vigil.phantom==INF and game.director.memory.vigil.is_empty(),"She moved too early to know")
	check(until(func(): return game.director.vigil.phantom<INF,60.),"It comes back")
	at = game.director.vigil.phantom
	until(func(): return game.shift.time>at-6.,60.)
	give("key")
	strikes.clear()
	step(6.5)
	check(1 in game.director.memory.vigil and strikes.size()==1,"Looking round does not call it off")
	# A wait at the terminal goes past it.
	open("quiet",2150.)
	until(func(): return game.director.vigil.phantom<INF,60.)
	at = game.director.vigil.phantom
	until(func(): return game.shift.time>at-6.,60.)
	strikes.clear()
	game._watch("advance")
	step(2.)
	check(strikes.is_empty() and game.director.vigil.phantom==INF,"The terminal jumps over it")

func in_the_window() -> void:
	# Somebody comes to the pane behind her, and only the window shows it. That
	# goes by the time she has looked at it. The clock has slowed down before.
	# The second time a moment that never was is on its way as well.
	for power in [true,false]:
		var label:String = "by lamplight" if power else "by battery"
		var left := 24. if power else 28.
		open("quiet",2060.)
		var director = game.director
		director.memory.visitor = true
		if power: director.memory.vigil.append(1)
		if not power: game.shift.act("breaker")
		step(1.)
		settle()
		director.outlook = director.PATIENCE-(left/director.LAMPLIT if power else left)
		var began := INF
		var top := 0.
		var other := false
		for i in roundi(60./DT):
			frame()
			# As late as it can be, so that the clock is still running then.
			if director.vigil.phantom<INF:
				other = true
				director.vigil.phantom = Vigil.LATEST
			top = maxf(top,rate)
			if not usually(): began = INF
			elif began==INF: began = clock
			if director.stood>=0.: break
		check(director.stood>=0. and top>14.,"The night runs until somebody comes "+label)
		check(clock-began>Vigil.CLEAR-.1,"The clock keeps still for %.1f s before it, %s" % [clock-began,label])
		check(other!=power and director.vigil.phantom==INF,"Nothing else is due meanwhile, "+label)
		began = clock
		var still := true
		while director.stood>=0.:
			frame()
			still = still and usually()
		check(still and director.memory.has("behind"),"And for as long as somebody stands there, "+label)
		step(Vigil.LINGER-.1)
		check(usually(),"It stays a little longer")
		check(until(func(): return rate>8.,30.),"And the night goes on "+label)

func the_stamp() -> void:
	# The payroll clock only waits while she sits still. Otherwise it prints
	# after nine seconds as it always did.
	open("exchange",1975.)
	var from := clock
	while not game.director.memory.has("punched") and clock-from<20.:
		if roundi((clock-from)/DT)%60==0: give("key")
		frame()
	check(clock-from>8.5 and clock-from<10.,"At work, after %.1f s" % (clock-from))
	open("exchange",1975.)
	game.player.get_up()
	game.player.position = Vector3(0.,.005,1.24)
	from = clock
	until(func(): return game.director.memory.has("punched"),20.)
	check(not game.player.seated and clock-from>8.5 and clock-from<10.,"On her feet, after %.1f s" % (clock-from))
	open("exchange",1975.)
	step(20.)
	check(not game.director.memory.has("punched"),"In the chair it waits")
	open("exchange",1975.)
	game.prefs.pace = false
	game._apply()
	from = clock
	until(func(): return game.director.memory.has("punched"),20.)
	check(clock-from>8.5 and clock-from<10.,"With the option off, after %.1f s" % (clock-from))
	game.prefs.pace = true
	game._apply()
	# Vega's car has the street to itself, and then nine seconds go by.
	open("exchange",1960.)
	game.player.get_up()
	game.player.position = Vector3(0.,.005,1.24)
	check(game.storm.patrol_passing(),"The car goes by")
	from = INF
	while not game.director.memory.has("punched") and game.shift.time<2000.:
		frame()
		if from==INF and not game.storm.patrol_passing(): from = clock
	check(clock-from>8.5 and clock-from<10.,"Not under the car, %.1f s after it" % (clock-from))

func stand_in() -> void:
	# Somebody keeps the desk while it is held at the terminal. One row each,
	# still on screen when the picture comes back.
	var rows := {"bus":Shift.STAND_IN.bus,"motel":Shift.STAND_IN.medic,"exchange":Shift.STAND_IN.door}
	for id in rows:
		open(id)
		if id!="bus":
			# Whoever she has just helped rings into the first wait. That one
			# is too short for anybody to have sat down.
			game._watch("advance")
			check(game.shift.called_back!="" and "stand_in" not in str(game.shift.state.seen.keys()),"Nobody else was at the desk before "+id)
			game._watch("advance")
			check("no answer" in game.shift.history.back(),"It rings out")
		var from:float = game.shift.time
		game._watch("advance")
		var ends:float = game.shift.time
		var written:Array = game.shift.history.filter(func(row): return row.ends_with(rows[id]))
		check(written.size()==1 and ends-from>=Shift.LONG_WAIT,"One row for "+id)
		if written.size()==1:
			check(written[0].begins_with(game.shift._clock(from+(ends-from)*.4,true)),"Written while she was away: "+written[0])
		step(.8)
		check(game.curtain==0. and game.hud.alert.visible and game.hud.alert.text==rows[id],"She reads it as she looks up: "+game.hud.alert.text)
		# It is never written twice, not even after loading.
		check(game._save("manual"),"Save after "+id)
		game._load_slot("manual")
		check(game.shift.state.seen.keys().any(func(key): return key.begins_with("stand_in:")) and game.shift._stand_in(ends)=="","Once a night")
	# Nobody can have called who is not there, and a short wait is only a wait.
	game.begin()
	seat()
	act(NIGHT.slice(0,10)+[800.])
	game._watch("advance")
	check(game.shift.time==Shift.BUS and "stand_in" not in str(game.shift.state.seen),"Nothing to report before the first call")
	open("bus",1290.)
	game._watch("advance")
	check(game.shift.time==Shift.MEDIC and "stand_in" not in str(game.shift.state.seen),"Thirty seconds need nobody")

func switched_off() -> void:
	open("filed")
	game.prefs.pace = false
	game._apply()
	step(1.1)
	check(game._goal()=="On watch. Check the files or wait at the CRT.","The old sentence: "+game._goal())
	settle()
	for i in 25:
		step(1.)
		check(usually(),"No hurry with the option off")
	open("quiet",2140.)
	step(1.1)
	check(game._goal()=="On watch. Review the log or wait at the CRT.","Nor later: "+game._goal())
	game.prefs.pace = true
	game._apply()
	step(1.1)
	check(game._goal()=="On watch. Sit still and the night passes.","And back: "+game._goal())
	check(game.DEFAULTS.pace,"On for everybody at first")
	game._read_prefs({"pace":"no"})
	check(game.prefs.pace,"A damaged setting falls back to it")
	game._read_prefs({"pace":false})
	check(not game.prefs.pace,"A choice is kept")
	game._read_prefs({})
	game._apply()

func the_key() -> void:
	# The keys are only listed for the first half minute. Whoever is told to
	# sit still later on is told once more how to sit down.
	var hud = game.hud
	open("quiet",2140.)
	game.player.get_up()
	step(1.)
	hud.shown_task = ""
	step(.1)
	check(hud.objective.visible and hud.objective.text=="On watch. Sit still and the night passes.","The advice: "+hud.objective.text)
	check(hud.hint.visible and hud.hint.text==hud.keys.seat+"  Sit","With the key for it: "+hud.hint.text)
	send(event("pad"))
	hud.shown_task = ""
	step(.1)
	check(hud.hint.visible and hud.hint.text=="↓  Sit","And the button: "+hud.hint.text)
	give("key")
	step(11.)
	check(not hud.objective.visible and not hud.hint.visible,"Both are gone again")
	hud.shown_task = ""
	seat()
	step(.1)
	check(hud.objective.visible and not hud.hint.visible,"Nothing of the kind for somebody in the chair")
	# Without the hurry sitting down is only sitting down.
	game.prefs.pace = false
	game._apply()
	game.player.get_up()
	step(1.2)
	check(hud.objective.visible and not hud.hint.visible,"Nor with the option off: "+hud.objective.text)
	game.prefs.pace = true
	game._apply()

func older() -> void:
	# Saves from before know nothing of it. Damaged ones are put right.
	var plain:Dictionary = nights.quiet.duplicate(true)
	plain.director.erase("vigil")
	game.begin(plain)
	check(game.director.memory.vigil==[],"An older save")
	for damaged in ["x",7,{"1":true},[1,1,"3",9,null,5.5],[[1]]]:
		var broken:Dictionary = nights.quiet.duplicate(true)
		broken.director.vigil = damaged
		game.begin(broken)
		check(game.director.memory.vigil==([1] if damaged is Array and 1 in damaged else []),"Damaged: "+str(damaged))
		check(game.mode=="play" and game.haste==0. and game.waited==0.,"Playable all the same")

func longer_nights() -> void:
	# The longer shift has two. A strike with no new stamp, and nothing.
	var fixture = load(FIXTURE)
	var route = load(CAMPAIGN).new()
	fixture.opening(route)
	for stop in [["party",3],["lights",5]]:
		fixture.route(route,stop[0])
		fixture.respond(route,stop[0],fixture.BEST[stop[0]])
		game.begin({},true)
		game.shift.restore(route.dump())
		seat()
		frame()
		settle()
		var at := INF
		var card := false
		var slowed := 0.
		var quiet := true
		for i in 60*400:
			game.hud.task_timer = 0.
			game.dialogue.clear()
			if game.shift.ringing!="" or game.shift.state.chapter!=stop[1]: break
			frame()
			if at==INF:
				at = game.director.vigil.phantom
				card = game.director.memory.has("punched")
				strikes.clear()
			elif game.shift.time>at-Vigil.CLEAR and game.shift.time<at:
				slowed += DT
				quiet = quiet and rate<=1.0001
			elif game.shift.time>at+1.: break
		check(at<INF and quiet and absf(slowed-Vigil.CLEAR)<.1,"The clock slows down in chapter %d" % stop[1])
		check(game.director.memory.vigil==[stop[1]],"And remembers it")
		check(strikes.size()==(1 if stop[1]==3 else 0),"%d strikes in chapter %d" % [strikes.size(),stop[1]])
		check(game.director.memory.has("punched")==card,"The card stays as it was")

func run() -> void:
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-vigil-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for part in [game,game.storm,game.station,game.desk]: part.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	game.station.punch_impact.connect(func(): strikes.append(game.shift.time))
	evening()
	var scenes := {"the_run":the_run,"touches":touches,"hold_offs":hold_offs,"switched_off":switched_off,"the_key":the_key,"older":older,
		"the_room":the_room,"mari":mari,"nobody":nobody,"in_the_window":in_the_window,"the_stamp":the_stamp,"stand_in":stand_in}
	if ResourceLoader.exists(CAMPAIGN) and ResourceLoader.exists(FIXTURE) and game._campaign_ready(): scenes.longer_nights = longer_nights
	var only := OS.get_cmdline_user_args()
	for id in scenes:
		if not only.is_empty() and id not in only: continue
		var before := failures
		var begun := Time.get_ticks_msec()
		scenes[id].call()
		print("%-14s %5d ms   %s" % [id,Time.get_ticks_msec()-begun,"" if failures==before else "%d failures" % (failures-before)])
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Sitting still: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
