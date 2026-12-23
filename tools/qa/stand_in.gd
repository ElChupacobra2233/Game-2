extends SceneTree
## Nobody sits at the desk. What somebody on her feet hears from it when the
## night is quiet for long, in the real host and one frame after the other by
## hand.
## Names of scenes as arguments run only those.
const Shift := preload("res://sim/shift.gd")
const StandIn := preload("res://incidents/stand_in.gd")
const Last := preload("res://incidents/last_nine.gd")
const CAMPAIGN := "res://campaign/campaign.gd"
const FIXTURE := "res://tests/campaign_fixture.gd"
const DT := 1./30.
const NIGHT := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960.,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",1320.,"red","hangup","radio:154.3","fire_run",
	1890.,"red","hangup","radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police",2135.,"compare","replay:relay","archive","dead_air"]
const SOUTH := PI
var game
var checks := 0
var failures := 0
var clock := 0.
var nights := {}
var heard := []		# [second, take, place]
var read := []		# [second, words]
var _known := {}
var _words := ""

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func frame() -> void:
	game.player._physics_process(DT)
	game._process(DT)
	for part in [game.storm,game.station,game.desk]: part._process(DT)
	clock += DT
	for node in game.sound.get_children():
		if _known.has(node.get_instance_id()): continue
		_known[node.get_instance_id()] = true
		# The far end of the open line keeps its players to itself.
		var stream = node.get("stream")
		var take:String = stream.resource_path.get_file().get_basename() if stream else ""
		if StandIn.WORK.any(func(row): return row.takes.any(func(pair): return pair[1]==take)):
			heard.append([clock,take,node.global_position if node is Node3D else Vector3.INF])
	var words:String = game.hud.alert.text if game.hud.alert_timer>0. else ""
	if words!=_words and words!="": read.append([clock,words])
	_words = words

func step(seconds:float) -> void:
	for i in roundi(seconds/DT): frame()

## Until she hears something from the desk, and how long that took.
func listen(limit:float) -> float:
	var from := clock
	var before := heard.size()
	while heard.size()==before and clock-from<limit: frame()
	return clock-from if heard.size()>before else INF

func act(list:Array) -> void:
	for item in list:
		if item is String: game.shift.act(item)
		else: game.shift.tick(item-game.shift.time)
	game.dialogue.clear()

func settle() -> void:
	game.dialogue.clear()
	for timer in ["intro_timer","help_timer","alert_timer","task_timer"]: game.hud.set(timer,0.)
	game.director.memory.hold = 0.

func stand(at:Vector3,yaw:float,pitch:=0.) -> void:
	game.player.get_up()
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = yaw
	game.player.pitch = pitch
	game.player.head.rotation.x = pitch

## In front of the desk with her back to it. Fitch has given up on his plate,
## the visitor's chair has turned, the payroll clock has printed and the boots
## have stood on the step.
func open(id:String,at:=0.) -> void:
	game.begin(nights[id].duplicate(true))
	game.director.entry.data.stage = "expired"
	game.director.memory.punched = true
	game.director.memory.visitor = true
	game.director.memory.boots = true
	if at>game.shift.time: game.shift.tick(at-game.shift.time)
	game.items.receiver = ""
	game.silence = 0.
	game.curtain = 0.
	stand(Vector3(0,.005,2.3),SOUTH)
	frame()
	settle()
	# The chair she has just pushed back rolls out.
	step(2.)
	wait_for(0.)
	forget()

func forget() -> void:
	heard.clear()
	read.clear()

func wait_for(seconds:float) -> void:
	game.director.quiet = seconds
	game.director.stand_in._still = seconds
	game.director.stand_in._alone = seconds

## All the waiting is behind her.
func long_enough() -> void:
	settle()
	wait_for(StandIn.QUIET+1.)

func remember(id:String) -> void:
	check(game._save("manual"),"Keep "+id)
	nights[id] = game.record.read(game._slot("manual"))

func evening() -> void:
	game.begin()
	act(NIGHT.slice(0,10))
	game.shift.tick(1.)
	remember("filed")
	act([960.,"red","hangup"])
	remember("bridge")
	act(NIGHT.slice(13,18))
	remember("bus")
	act(NIGHT.slice(18,32))
	remember("exchange")
	act(NIGHT.slice(32))
	remember("quiet")

func a_long_quiet() -> void:
	# The hospital calls in 198 seconds. Three equal parts of 66 with a sound
	# of her own work after the first and after the second.
	open("bus",Shift.MEDIC-200.)
	var chair:Vector3 = game.station.operator_chair.global_position
	var bell:float = clock+Shift.MEDIC-game.shift.time
	var took := listen(100.)
	check(absf(took-66.)<.1,"The first after %.1f s" % took)
	check(heard.size()==1 and heard[0][1]=="sit" and heard[0][2].distance_to(chair+StandIn.CHAIR)<.01,"Her own chair, where it stands: "+str(heard))
	check(read.size()==1 and read[0][1]==StandIn.WORK[0].says and absf(read[0][0]-heard[0][0])<=DT*1.01,"With the words for it: "+str(read))
	took = listen(100.)
	# The quiet begins once she has read what it was.
	check(absf(took-68.)<1.5 and heard[-1][1]=="page_down" and heard[-1][2].distance_to(StandIn.PAD)<.01,"A page from the pad, %.1f s later" % took)
	check(listen(bell-clock-1.)==INF and absf(bell-clock-1.)<.1 and game.shift.ringing=="","And nothing more until the bell")
	step(2.)
	check(game.shift.ringing=="red","Which comes after as long again")
	# Walking about is no work.
	open("bus",Shift.MEDIC-200.)
	for i in 7:
		step(9.)
		stand(Vector3(0,.005,2.3+.4*(i%3)),SOUTH)
	took = listen(100.)
	check(absf(took+63.-66.)<.1,"Steps in the room do not count, %.1f s" % (took+63.))
	# A noise of the building is one as well.
	open("bus",Shift.MEDIC-227.)
	step(40.)
	game._acoustic_caption("[ A low scrape overhead. ]")
	step(3.)
	took = listen(100.)
	check(took>58. and took<64.,"A third of what is left, %.1f s" % took)
	# A shorter quiet needs nobody.
	open("bus",Shift.MEDIC-69.)
	check(listen(66.)==INF,"Sixty-seven seconds are left alone")
	open("bus",Shift.MEDIC-80.)
	took = listen(76.)
	check(absf(took-39.)<.1,"A little more has its noise in the middle, not after %.1f s" % took)

func one_more_call() -> void:
	# Tess has crossed the bridge and has nothing to say for four minutes. One
	# more call is taken at the desk, and then the chair is free again.
	open("quiet",Shift.RELAY+Shift.LEAD-242.)
	game.director.stand_in.done.append("sits")
	for take in ["pickup","hangup","rise"]:
		var took := listen(100.)
		check(absf(took-61.)<2. and heard[-1][1]==take,"A quarter of the time to the "+take+", not %.1f s %s" % [took,heard])
	check(listen(55.)==INF,"And then no more")
	# None of it before that.
	open("quiet",2140.)
	for row in StandIn.WORK:
		if row.id not in StandIn.CALL: game.director.stand_in.done.append(row.id)
	var until:float = StandIn.LATE-game.shift.time
	wait_for(StandIn.QUIET+1.-until)
	var took := listen(until+10.)
	check(absf(took-until-StandIn.AWAY)<.1 and heard[-1][1]=="pickup","Kept for the last minutes, %.1f s after they begin" % (took-until))
	# Little time is left for it. It is taken up all the same, but not hurried.
	open("quiet",Shift.RELAY+Shift.LEAD-122.)
	game.director.stand_in.done.append("sits")
	took = listen(100.)
	check(absf(took-40.)<.1,"Never less than the half of a long quiet, %.1f s" % took)
	# Whoever was never heard sitting down does not get up.
	open("quiet",Shift.RELAY+Shift.LEAD-150.)
	for row in StandIn.WORK:
		if row.id not in ["sits","rises"]: game.director.stand_in.done.append(row.id)
	stand(Vector3(.1,.005,.62),SOUTH+.33,-.6)
	check(listen(69.)==INF,"The chair is in front of her")
	stand(Vector3(0,.005,2.3),SOUTH)
	listen(5.)
	check(heard.size()==1 and heard[0][1]=="sit","It creaks before it can roll back: "+str(heard))

func her_eyes_on_it() -> void:
	# From the hall the whole desk is in the picture, and it keeps still.
	open("quiet",2140.)
	var chair:Vector3 = game.station.operator_chair.global_position
	stand(Vector3(0,.005,3.1),0.,-.26)
	frame()
	for row in StandIn.WORK:
		check(not Last.unseen(game.player.camera,AABB(game.director.stand_in._place(row,chair),Vector3.ZERO).grow(.2)),"She sees where the "+row.id+" would be")
	check(listen(69.)==INF,"Nothing moves in front of her")
	# The moment she turns away.
	stand(Vector3(0,.005,3.1),SOUTH)
	var took := listen(5.)
	check(absf(took-StandIn.AWAY)<.1,"Two seconds after she has turned away, not %.2f" % took)
	# She turns back at once. The room is as she left it.
	stand(Vector3(0,.005,3.1),0.,-.26)
	frame()
	check(game.station.operator_chair.global_position.distance_to(chair)<.001,"The chair has not moved")
	# The two seconds do not outlast a voice.
	open("quiet",2100.)
	long_enough()
	step(1.5)
	game.director.quiet = 0.
	step(1.)
	long_enough()
	took = listen(5.)
	check(absf(took-StandIn.AWAY)<.1,"Two seconds from the beginning, not %.2f" % took)
	# Every place counts for itself. The deck is behind her and the directory in
	# front of her, and then it is the other way round.
	open("quiet",2100.)
	for row in StandIn.WORK:
		if row.id not in ["deck","book"]: game.director.stand_in.done.append(row.id)
	stand(Vector3(0,.005,1.2),1.35)
	settle()
	wait_for(64.)
	step(1.5)
	stand(Vector3(0,.005,1.2),-1.35)
	took = listen(5.)
	check(absf(took-StandIn.AWAY)<.1 and heard[-1][1]=="paper","And two seconds for the next place, not %.2f %s" % [took,heard])

func she_keeps_watch() -> void:
	# The whole desk stays in the picture until the hospital calls, and none of
	# the building's own noises is due. It does not leave her alone all the same.
	open("bus",Shift.MEDIC-222.)
	stand(Vector3(0,.005,3.1),0.,-.26)
	var sound = game.sound
	for id in sound._detail_at: sound._detail_at[id] = 900.
	var last := clock
	var longest := 0.
	while game.shift.ringing=="":
		var before := read.size()
		frame()
		sound._process(DT)
		# By hand no recording ever comes to its end.
		if clock-last>5.: sound._stop_detail()
		if read.size()==before and game.shift.ringing=="": continue
		longest = maxf(longest,clock-last)
		last = clock
	check(heard.is_empty(),"Nothing from the desk: "+str(heard))
	check(read.size()==2 and read.all(func(row): return row[1] in sound.DETAIL_TEXT.values()),"The building instead: "+str(read))
	check(longest<85.,"And never a minute and a half without anything, %.1f s" % longest)
	# In her chair as well, with the clock left at its usual speed.
	game.prefs.pace = false
	open("bus",Shift.MEDIC-150.)
	game._apply()
	game.player.position = Vector3(0,.005,1.5)
	game.player.take_seat(true)
	for id in sound._detail_at: sound._detail_at[id] = 900.
	last = clock
	while read.is_empty() and clock-last<100.:
		frame()
		sound._process(DT)
	check(game.player.seated and clock-last>70. and clock-last<80.,"Nor in the chair, %.1f s" % (clock-last))
	game.prefs.pace = true
	game._apply()

func in_the_chair() -> void:
	open("quiet",2140.)
	game.prefs.pace = false
	game._apply()
	game.player.position = Vector3(0,.005,1.5)
	game.player.take_seat(true)
	# She looks over her shoulder, with every place at the desk behind her.
	game.player.rotation.y = SOUTH
	check(listen(90.)==INF and game.player.seated,"Nobody else sits there while she does")
	stand(Vector3(0,.005,2.3),SOUTH)
	# The chair creaks as she gets out of it herself.
	frame()
	var took := listen(100.)
	check(absf(took-40.)<2.5,"The quiet starts when she gets up, not %.1f s" % took)
	game.prefs.pace = true
	game._apply()

func at_work() -> void:
	# A sheet of paper in her hands is work. The window and the lens are not,
	# but nothing is said over them.
	open("quiet",2140.)
	for i in 2:
		step(40.)
		game.use("map")
		step(1.)
		game._close()
		settle()
	check(game.director.stand_in.done.is_empty(),"She has been busy")
	for view in ["window","peephole"]:
		open("quiet",2140.)
		game.modal = view
		check(listen(69.)==INF,"Nothing over the "+view)
		game.modal = ""
		var took := listen(3.)
		check(absf(took-StandIn.AWAY)<.1,"And then it comes, after %.1f s" % took)
	# Another incident has the room to itself.
	open("quiet",2140.)
	long_enough()
	game.director.memory.hold = 30.
	step(4.)
	check(heard.is_empty(),"Something else is going on")
	# After a voice, a bell or a lifted receiver the quiet starts again.
	for label in ["voice","receiver"]:
		open("quiet",2140.)
		step(50.)
		if label=="voice": game.dialogue.enqueue("ridge_access_0","Lenora","Somebody is talking.")
		else: game.items.receiver = "beige"
		step(.5)
		game.dialogue.clear()
		game.items.receiver = ""
		var took := listen(100.)
		check(took>45.,"Long after the "+label+", not %.1f s" % took)

func clear_of_calls() -> void:
	# She has seen the desk all this time and turns away when a report is due.
	for ahead in [18.,14.,8.]:
		open("quiet",Shift.RELAY+Shift.LEAD-ahead)
		long_enough()
		step(5.)
		check(heard.is_empty()==(ahead<18.),"Tess calls in %d s" % ahead)
	# Nor while anybody waits for a decision.
	open("bridge")
	check(listen(90.)==INF,"Nine people on a bridge")
	# Vega's car has the street to itself, and so has a voice on the tape.
	open("quiet",2140.)
	game.shift.state.relay_eta = 2400.
	for order in game.shift.state.choices:
		if order.id=="relay_police": order.time = game.shift.time+5.-32.
	step(6.)
	check(game.storm.patrol_passing(),"The car passes")
	long_enough()
	var quietly := true
	while game.storm.patrol_passing():
		long_enough()
		frame()
		quietly = quietly and heard.is_empty()
	check(quietly,"Without a sound from the desk")

func after_fitch() -> void:
	# Fitch writes at 00:21:07. The open drawer in the cabinet behind her does
	# not move just before that, nor before she has had time to read it.
	open("exchange",2034.)
	game.items.cabinet = true
	game.director.entry.data.stage = "idle"
	game.director.entry.data.scheduled = -1.
	stand(Vector3(0,.005,2.3),.4)
	long_enough()
	var wrote := INF
	while game.items.cabinet and clock<wrote+60.:
		frame()
		if wrote==INF and game.director.entry.data.stage=="invited": wrote = clock
	check(wrote<INF and game.hud.alert.text!="","He has written")
	check(clock-wrote>15.9 and not game.items.cabinet,"The drawer moves %.1f s after the message" % (clock-wrote))
	check(game.director.stand_in.done.is_empty(),"And nobody sits down yet")

func before_and_after() -> void:
	open("filed")
	long_enough()
	step(5.)
	check(heard.is_empty(),"Not before the first call")
	open("bus",1030.)
	long_enough()
	step(5.)
	check(heard.size()==1,"From then on")
	open("quiet",Shift.SELF+1.)
	act(["red","hangup"])
	settle()
	for i in 20:
		long_enough()
		step(3.)
	check(heard.is_empty(),"Never once she has called herself")

func a_whole_shift_of_it() -> void:
	# All of it, in order. Each once, and the chair rolls back last.
	open("quiet",2140.)
	var before:Dictionary = game.items.duplicate(true)
	var gestures:Dictionary = game.director.memory.echo.duplicate(true)
	var chair:Vector3 = game.station.operator_chair.global_position
	var rows:int = game.shift.history.size()
	for row in StandIn.WORK:
		forget()
		game.shift.time = StandIn.LATE+(10. if row.id in StandIn.CALL else -60.)
		long_enough()
		step(4.5)
		check(read.size()==1 and read[0][1]==row.says,"In its place: "+str(read))
		check(heard.map(func(entry): return entry[1])==row.takes.map(func(pair): return pair[1]),"As it sounds: "+str(heard))
		for i in heard.size():
			check(absf(heard[i][0]-heard[0][0]-row.takes[i][0])<=DT*1.01,"In its own time")
			check(heard[i][2].distance_to(game.director.stand_in._place(row,chair))<.01,"From one place")
		check(game.director.memory.hold>10.,"And then quiet")
	for at in [StandIn.LATE-60.,StandIn.LATE+10.]:
		forget()
		game.shift.time = at
		long_enough()
		step(5.)
		check(heard.is_empty() and game.director.stand_in.done.size()==StandIn.WORK.size(),"There is no more of it")
	# Nothing of it was hers and nothing of it can be seen.
	check(game.items==before,"Everything lies where it lay")
	check(game.director.memory.echo==gestures,"None of it is taken for a habit of hers")
	check(game.station.operator_chair.global_position.distance_to(chair)<.001,"The chair stands where it stood")
	check(game.shift.history.size()==rows,"The log knows nothing of it")

func out_of_order() -> void:
	# Only what she cannot see. The rest keeps for later.
	open("quiet",2140.)
	var chair:Vector3 = game.station.operator_chair.global_position
	stand(Vector3(.1,.005,.62),SOUTH+.33,-.6)
	frame()
	var seen := []
	for row in StandIn.WORK:
		if not Last.unseen(game.player.camera,AABB(game.director.stand_in._place(row,chair),Vector3.ZERO).grow(.45)): seen.append(row.id)
	check(seen==["sits","rises"],"Only the chair is in the picture: "+str(seen))
	long_enough()
	step(3.)
	check(game.director.stand_in.done==["page"],"From behind her: "+str(game.director.stand_in.done))

func kept() -> void:
	open("quiet",2140.)
	for i in 2:
		long_enough()
		step(3.)
	check(game.director.stand_in.done==["sits","page"],"Two of them")
	check(game._save("manual"),"Save")
	game._load_slot("manual")
	check(game.director.stand_in.done==["sits","page"] and is_same(game.director.memory.stand_in,game.director.stand_in.done),"Known after loading")
	stand(Vector3(0,.005,2.3),SOUTH)
	step(1.)
	forget()
	long_enough()
	step(3.)
	check(heard.size()==1 and heard[0][1]=="cassette_stop","It goes on from there")
	var plain:Dictionary = nights.quiet.duplicate(true)
	plain.director.erase("stand_in")
	game.begin(plain)
	check(game.director.memory.stand_in==[],"An older save")
	for damaged in ["x",7,{"sits":true},["page","page",3,null,"nobody",["sits"]]]:
		var broken:Dictionary = nights.quiet.duplicate(true)
		broken.director.stand_in = damaged
		game.begin(broken)
		check(game.director.memory.stand_in==(["page"] if damaged is Array else []),"Damaged: "+str(damaged))
		check(game.mode=="play","Playable all the same")

func other_chapters() -> void:
	# The longer shift has other company in the building.
	var fixture = load(FIXTURE)
	var route = load(CAMPAIGN).new()
	fixture.opening(route)
	for stop in [["party",3],["lights",5]]:
		fixture.route(route,stop[0])
		fixture.respond(route,stop[0],fixture.BEST[stop[0]])
		game.begin({},true)
		game.shift.restore(route.dump())
		game.curtain = 0.
		stand(Vector3(0,.005,2.3),SOUTH)
		frame()
		forget()
		check(game.shift.state.chapter==stop[1],"Chapter %d" % stop[1])
		long_enough()
		step(4.)
		check(game.director.stand_in.done.is_empty(),"Only in the first hours, not in chapter %d" % stop[1])

func run() -> void:
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-stand-in-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for part in [game,game.storm,game.station,game.desk]: part.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	evening()
	var scenes := {"a_long_quiet":a_long_quiet,"one_more_call":one_more_call,"she_keeps_watch":she_keeps_watch,"her_eyes_on_it":her_eyes_on_it,"in_the_chair":in_the_chair,"at_work":at_work,
		"clear_of_calls":clear_of_calls,"after_fitch":after_fitch,"before_and_after":before_and_after,"a_whole_shift_of_it":a_whole_shift_of_it,"out_of_order":out_of_order,"kept":kept}
	if ResourceLoader.exists(CAMPAIGN) and ResourceLoader.exists(FIXTURE) and game._campaign_ready(): scenes.other_chapters = other_chapters
	var only := OS.get_cmdline_user_args()
	for id in scenes:
		if not only.is_empty() and id not in only: continue
		var before := failures
		var begun := Time.get_ticks_msec()
		scenes[id].call()
		print("%-20s %5d ms   %s" % [id,Time.get_ticks_msec()-begun,"" if failures==before else "%d failures" % (failures-before)])
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Nobody at the desk: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
