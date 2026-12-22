extends SceneTree
## Nobody sits at the desk. What somebody on her feet hears from it while the
## night is quiet, in the real host and one frame after the other by hand.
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
		var take:String = node.stream.resource_path.get_file().get_basename() if node.stream else ""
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
## the visitor's chair has turned and the payroll clock has printed.
func open(id:String,at:=0.) -> void:
	game.begin(nights[id].duplicate(true))
	game.director.entry.data.stage = "expired"
	game.director.memory.punched = true
	game.director.memory.visitor = true
	if at>game.shift.time: game.shift.tick(at-game.shift.time)
	game.items.receiver = ""
	game.silence = 0.
	game.curtain = 0.
	stand(Vector3(0,.005,2.3),SOUTH)
	frame()
	settle()
	# The chair she has just pushed back rolls out.
	step(2.)
	game.director.quiet = 0.
	game.director.stand_in._alone = 0.
	forget()

func forget() -> void:
	heard.clear()
	read.clear()

## All the waiting is behind her.
func long_enough() -> void:
	settle()
	game.director.quiet = 100.
	game.director.stand_in._alone = 100.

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

func a_quiet_minute() -> void:
	open("quiet",2140.)
	var chair:Vector3 = game.station.operator_chair.global_position
	var first:Dictionary = StandIn.WORK[0]
	var took := listen(100.)
	check(absf(took-StandIn.LULLS[0]-StandIn.AWAY)<.1,"After a quiet minute, not %.1f s" % took)
	check(heard.size()==1 and heard[0][1]=="sit" and heard[0][2].distance_to(chair+StandIn.CHAIR)<.01,"Her own chair, where it stands: "+str(heard))
	check(read.size()==1 and read[0][1]==first.says and absf(read[0][0]-heard[0][0])<=DT*1.01,"With the words for it: "+str(read))
	var at := clock
	took = listen(100.)
	var second:Dictionary = StandIn.WORK[1]
	check(absf(took-StandIn.LULLS[1]-StandIn.AWAY)<.1 and heard[-1][1]==second.takes[0][1],"And a page, %.1f s later" % took)
	check(heard[-1][2].distance_to(StandIn.PAD)<.01,"From the pad")
	check(clock-at>StandIn.HUSH,"Never one right after the other")
	# Walking about is no work. Something of her own is.
	open("quiet",2140.)
	for i in 5:
		step(9.)
		stand(Vector3(0,.005,2.3+.4*(i%3)),SOUTH)
	took = listen(100.)
	check(absf(took+45.-StandIn.LULLS[0]-StandIn.AWAY)<.1,"Steps in the room do not count, %.1f s" % (took+45.))

func her_eyes_on_it() -> void:
	# From the hall the whole desk is in the picture, and it keeps still.
	open("quiet",2140.)
	var chair:Vector3 = game.station.operator_chair.global_position
	stand(Vector3(0,.005,3.1),0.,-.26)
	frame()
	for row in StandIn.WORK:
		check(not Last.unseen(game.player.camera,AABB(game.director.stand_in._place(row,chair),Vector3.ZERO).grow(.2)),"She sees where the "+row.id+" would be")
	check(listen(200.)==INF,"Nothing moves in front of her")
	# The moment she turns away.
	stand(Vector3(0,.005,3.1),SOUTH)
	var took := listen(5.)
	check(absf(took-StandIn.AWAY)<.1,"Two seconds after she has turned away, not %.2f" % took)
	# She turns back at once. The room is as she left it.
	stand(Vector3(0,.005,3.1),0.,-.26)
	frame()
	check(game.station.operator_chair.global_position.distance_to(chair)<.001,"The chair has not moved")
	# Every place counts for itself. The deck is behind her and the telephone in
	# front of her, and then it is the other way round.
	open("quiet",2140.)
	for row in StandIn.WORK:
		if row.id not in ["deck","phone","rises"]: game.director.stand_in.done.append(row.id)
	stand(Vector3(0,.005,1.2),1.35)
	long_enough()
	step(1.5)
	stand(Vector3(0,.005,1.2),-1.35)
	took = listen(5.)
	check(absf(took-StandIn.AWAY)<.1 and heard[-1][1]=="hangup","And two seconds for the next place, not %.2f %s" % [took,heard])

func in_the_chair() -> void:
	open("quiet",2140.)
	game.prefs.pace = false
	game._apply()
	game.player.position = Vector3(0,.005,1.5)
	game.player.take_seat(true)
	check(listen(120.)==INF,"Nobody else sits there while she does")
	stand(Vector3(0,.005,2.3),SOUTH)
	# The chair creaks as she gets out of it herself.
	frame()
	var took := listen(100.)
	check(absf(took-62.)<2.5,"The minute starts when she gets up, not %.1f s" % took)
	game.prefs.pace = true
	game._apply()

func at_work() -> void:
	# A sheet of paper in her hands is work. The window and the lens are not,
	# but nothing is said over them.
	open("quiet",2140.)
	for i in 3:
		step(40.)
		game.use("map")
		step(1.)
		game._close()
		settle()
	check(game.director.stand_in.done.is_empty(),"She has been busy")
	for view in ["window","peephole"]:
		open("quiet",2140.)
		game.modal = view
		check(listen(90.)==INF,"Nothing over the "+view)
		game.modal = ""
		var took := listen(3.)
		check(absf(took-StandIn.AWAY)<.1,"And then it comes, after %.1f s" % took)
	# A voice, a bell or a lifted receiver starts the minute again.
	for label in ["voice","receiver"]:
		open("quiet",2140.)
		step(50.)
		if label=="voice": game.dialogue.enqueue("ridge_access_0","Lenora","Somebody is talking.")
		else: game.items.receiver = "beige"
		step(.5)
		game.dialogue.clear()
		game.items.receiver = ""
		var took := listen(100.)
		check(took>60.,"A full minute after the "+label+", not %.1f s" % took)

func clear_of_calls() -> void:
	# The next report is due soon. Whoever sits there leaves it alone.
	for ahead in [73.,62.,40.]:
		open("quiet",Shift.RELAY+Shift.LEAD-ahead)
		listen(ahead-2.)
		check(heard.is_empty(),"Too close to Tess, %d s before her" % ahead)
	open("quiet",Shift.RELAY+Shift.LEAD-85.)
	check(listen(83.)<65.,"Enough room before her")
	# Nor while anybody waits for a decision.
	open("bridge")
	check(listen(150.)==INF,"Nine people on a bridge")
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
		game.shift.time = 2150.
		long_enough()
		step(4.5)
		check(read.size()==1 and read[0][1]==row.says,"In its place: "+str(read))
		check(heard.map(func(entry): return entry[1])==row.takes.map(func(pair): return pair[1]),"As it sounds: "+str(heard))
		for i in heard.size():
			check(absf(heard[i][0]-heard[0][0]-row.takes[i][0])<=DT*1.01,"In its own time")
			check(heard[i][2].distance_to(game.director.stand_in._place(row,chair))<.01,"From one place")
		check(game.director.memory.hold>10.,"And then quiet")
	forget()
	game.shift.time = 2150.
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
	var scenes := {"a_quiet_minute":a_quiet_minute,"her_eyes_on_it":her_eyes_on_it,"in_the_chair":in_the_chair,"at_work":at_work,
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
