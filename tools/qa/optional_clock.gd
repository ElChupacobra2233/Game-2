extends "campaign_clock.gd"
## Exercise the optional evidence in one uninterrupted shift. The base route
## checks the 29 stamps, 14 live messages, final losses and exact knock gap.
## This variant takes time to visit both windows and hear each personal call.
## It uses host interactions and positions the lens at the west window.
## For character movement and physical targeting, see player/evidence.gd.
##
## godot --headless --path game --script ../tools/qa/optional_clock.gd -- --rehearsal
##
## Add --encounters for the extra voluntary return and +540 playback checks.
## That route defaults to 200 ms steps. Add --realtime and remove --rehearsal
## for a production-speed run. Neither route calls the terminal’s wait command.

var encounters := "--encounters" in OS.get_cmdline_user_args()
var quiet_audit := preload("quiet_audit.gd").new()
var sequence := []
var returned := []
var warnings := 0
var attempts := {}
var passenger_checked := false

func run() -> void:
	if encounters:
		if DisplayServer.get_name()=="headless": root.size=Vector2i(1280,720)
		rehearsal="--realtime" not in OS.get_cmdline_user_args()
	await super.run()

func next() -> void:
	if encounters and rehearsal:
		# In fast mode the scene only draws every twelfth step. Service the
		# actual listening and weather clocks on each intervening step too.
		game.sound._process(.20)
		game.storm._process(.20)
	await super.next()
	if encounters and not quiet_audit.ended:
		quiet_audit.sample(game,chronometer())
		if game.shift.ending!="":
			quiet_audit.finish()
			check(quiet_audit.events.get("utterance",0)==played,"Audited every spoken cue")
			check(quiet_audit.events.get("outside",0)==3,"Audited each returned tap")

func seed_gesture() -> void:
	quiet_audit.begin(game,rehearsal)
	if rehearsal:
		game.sound.set_process(false)
		game.storm.set_process(false)
	game.sound.signature_used.connect(func(id):
		if game.shift.time<45.: sequence.append({"id":id,"at":chronometer()}))
	game.sound.sound_caption.connect(return_sound)
	game.dialogue.started.connect(func(id,_who,_words):
		if id=="window_warning_0": warnings+=1)
	# The opening clock runs at 4x. Put down the directory, test the
	# lamp, then press Play at the base route’s ordinary handover time.
	await rest(1.4)
	await examine("directory",4.7)
	await rest(.8)
	game.use("lamp")
	await rest(1.3)
	game.use("lamp")

func return_sound(words:String) -> void:
	if not (words.begins_with("[ Beyond the door,") or words.begins_with("[ At the desk,")): return
	if game.sound._recall_players.is_empty():
		check(false,"Caption without a sounding source")
		return
	var player:AudioStreamPlayer3D=game.sound._recall_players.back()
	var id:String=player.stream.resource_path.get_file().get_basename()
	check(not game.dialogue.busy() and game.shift.ringing=="" and game.items.receiver=="",
		"Equipment return leaves the phones clear")
	check(words.begins_with("[ Beyond the door,") and player.global_position.is_equal_approx(game.sound.BEYOND),
		"Readback kept the visitor outside")
	returned.append({"id":id,"time":game.shift.time,"at":game.sound._recall_at})
	log_text("Beyond the door • "+id+" • "+str(snappedf(game.sound._recall_at,.01)))

func check_return() -> void:
	check(warnings==1,"One window warning in the whole shift")
	check(sequence.size()==4 and returned.size()==4,"All four signature sounds reached the door")
	check(game.director.reprise.data.done,"Stamp consumed once")
	if sequence.size()!=4 or returned.size()!=4: return
	var stamp:float=game.shift.book["self"].at+game.shift.LEAD
	check(returned[0].time>=stamp and returned[0].time<stamp+.24,"First sound on the stamped frame")
	for i in sequence.size():
		var gap:float=sequence[i].at-sequence[0].at
		check(sequence[i].id==returned[i].id,"The same device at the door")
		check(absf(gap-returned[i].at)<.24,"The same spacing after the clock slows")

func watch_lot() -> void:
	# Finish comparing both recordings before lifting the idle receiver.
	await rest(24.3)
	var player=game.player
	var speed:float=player.sensitivity*.00175*player.camera.fov/63.
	player.look(Vector2(player.rotation.y/speed,(player.pitch+.42)/speed))
	check(not game.storm.valley_view(player.camera),"Looking at the dispatch papers")
	var clear_until:float=game.shift.time+8.
	while not game.storm.approach_clear() and game.shift.time<clear_until: await next()
	check(game.shift.window_open(),"The board is free for a voluntary return")
	game.use("red")
	var stop:float=game.shift.time+40.
	while warnings==0 and game.shift.time<stop: await next()
	check(warnings==1,"The dispatcher speaks on an open line")
	if warnings==1:
		await rest(.85)
		player.look(Vector2((player.rotation.y+.137)/speed,(player.pitch-.027)/speed))
		check(game.storm.valley_view(player.camera),"Looking up at the reserve sedan")
		await listen()
		while game.director.window.data.stage not in ["look","avoid","done"] and game.shift.time<stop:
			await next()
		await rest(1.8)
		check(game.director.window.data.stage=="look" and game.storm._window.shoulder.visible,
			"One moving shadow in the rain")
		await rest(5.)
		check(game.director.window.data.stage=="done" and not game.storm._window.spill.visible,
			"The room returns to its ordinary light")
	game._close()

func visit(id:String) -> void:
	await super.visit(id)
	match id:
		"bus":
			if encounters: await watch_lot()
		"relay": await service_test()
		"tower": await trace_lamps()
		"self": await inspect_clock()
		"last": await handover()

func callback(id:String,until_time:float) -> void:
	await super.callback(id,until_time)
	match id:
		"c3_reel": await cassette()
		"c5_test":
			await ticket("drawer",["kept"])
			check(game.shift.state.coat.stage=="kept","Keep the wet copy in the drawer")

func until(when:float) -> void:
	if encounters and frames==0: await seed_gesture()
	# The shift suggests a number only when the current cases are covered.
	# Leave a full minute plus the time to reach the receiver.
	while game.shift.time<when and game.shift.ending=="":
		var free:bool=game.modal=="" and not game.dialogue.busy() and game.shift.ringing==""
		if free and not passenger_checked and game.shift.time+72<when and "CALL BACK 2174" in game.shift.screen:
			game.use("crt")
			check("CALL BACK 2174" in game.console.screen_text.text,"Passenger check at the terminal")
			await rest(5.2)
			game._close()
			await listen()
			# While she reads that, he may already be ringing her.
			if game.shift.called_back=="2174": await lift("beige","2174")
			else: await phone("2174","cal_aftermath")
			passenger_checked=true
			check(game.shift._seen("cal_aftermath") and "CALL BACK" not in game.shift.screen,"Cal’s callback complete")
			continue
		if free and game.shift.time+72<when and "CHECK ON" in game.shift.screen:
			var prompt:Dictionary=game.shift._quiet_contact()
			if not prompt.is_empty() and not attempts.has(prompt.id):
				await personal(prompt)
				continue
		await next()

func lift(line:String,number:String) -> void:
	check(game.shift.ringing==line,"Still ringing "+number)
	game.use(line)
	check(game.modal!="dial" and game.items.number==number,"Lifted "+number)
	log_text("Lift "+number)
	await listen()
	game._close()

func personal(prompt:Dictionary) -> void:
	attempts[prompt.id]=game.shift.time
	check(prompt.via in game.shift.screen,"Visible number for "+prompt.id)
	game.use("crt")
	await rest(4.3)
	choose("followups")
	await rest(5.4)
	choose("follow:"+prompt.id)
	check(game.shift.state.follow_key==prompt.id,"CRT call reminder "+prompt.id)
	await rest(3.1)
	game._close()
	if "." in prompt.via: await radio(prompt.via,"personal:"+prompt.id)
	else: await phone(prompt.via,"personal:"+prompt.id)
	check(prompt.id in game.shift.state.checkins,"Answer on file "+prompt.id)

func key(k:Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.pressed=down
		root.push_input(e,true)

func ticket(receipt:String,actions:Array) -> void:
	await listen()
	if receipt=="drawer" and game.items.drawer:
		game.use("drawer")
		await rest(2.2)
	game.use(receipt)
	check(game.modal=="ticket","Take receipt on "+receipt)
	await rest(6.8)
	for command in actions:
		game.ticket.send("coat:"+command)
		log_text("Mark coat "+command)
		await rest(4.5)
	game._close()
	await rest(3.3)

func service_test() -> void:
	await until(2050)
	check("Fitch" in game._goal(),"Coat leaves room for service")
	game.use("crt")
	choose("entry")
	await rest(11.0)
	choose("entry:ask")
	await rest(11.0)
	choose("entry:arm")
	check("plate" in game._goal(),"Fitch’s plate")
	await rest(12.0)
	choose("entry:go")
	await rest(8.5)
	game.use("strike")
	await rest(2.0)
	key(KEY_E)
	await rest(.4)
	key(KEY_E)
	await rest(1.3)
	key(KEY_E)
	await rest(3.1)
	check(game.director.entry.data.stage=="local","Three strikes at the door")
	var taps:Array=game.director.entry.data.taps
	if taps.size()==3:
		check(taps[1]-taps[0]<taps[2]-taps[1],"A distinct rhythm")
	game._close()
	await rest(8.4)
	game.use("crt")
	choose("entry")
	await rest(10.1)
	choose("entry:cut")
	await rest(7.2)
	game._close()
	await rest(9.4)
	await ticket("ticket",["notch:1","notch:2","cut"])
	check(game.shift.state.coat.stage=="cut" and game.shift.state.coat.cuts==6,"Marked claim in drawer")

func cassette() -> void:
	await listen()
	await rest(4.1)
	game.use("dub")
	check(game.modal=="dub","Open tape")
	await rest(5.4)
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	key(KEY_SPACE)
	await rest(2.2)
	key(KEY_S)
	key(KEY_TAB)
	await rest(1.8)
	key(KEY_SPACE)
	await rest(1.7)
	key(KEY_ENTER)
	check(game.items.dub.marked and game.shift.state.flags.get("dub_matched",false),"Two tracks verified")
	await rest(2.4)
	game._close()
	game.use("crt")
	choose("dub:desk3")
	await listen()
	game._close()

func test_carrier() -> void:
	game.use("patch")
	await rest(10.3)
	game._field_input("test:5")
	await rest(3.3)
	game._close()
	await listen()

func trace_lamps() -> void:
	await until(4760)
	await test_carrier()
	await rest(9.2)
	game.use("window")
	check(game.shift.state.lamp.stage=="seen","Ridge reply")
	await rest(9.7)
	game._close()
	await rest(11.7)
	await test_carrier()
	await rest(8.0)
	# Position the observation lens over the west window for this host test.
	var previous: Transform3D=game.player.camera.global_transform
	game.player.camera.global_position=Vector3(-2.60,1.52,.07)
	game.player.camera.look_at(Vector3(-3.65,1.63,.1),Vector3.UP)
	game.use("window")
	check(game.shift.state.lamp.stage=="booth","West reply")
	await rest(13.2)
	game._close()
	game.player.camera.global_transform=previous
	await rest(11.2)
	await phone("0188")
	check(game.shift.state.lamp.stage=="done","West booth answered")

func inspect_clock() -> void:
	check(game.director.entry.data.stage=="matched","Three strikes returned from outside")
	check(game.director.entry.data.route=="cut","Both leads are disconnected")
	var claim:Dictionary=game.shift.state.coat
	check(claim.stage=="floor" and claim.cuts==6,"A second ticket, cut the same way")
	check(is_equal_approx(claim.out-claim.returned,540.),"Claim nine minutes ahead")
	await ticket("ticket",["take"])
	await rest(11.4)
	await examine("timecard",16.5)
	check(game.director.memory.has("punched"),"Second payroll time")
	await rest(8.1)
	await ticket("drawer",["pair"])
	if not game.items.lamp: game.use("lamp")
	await ticket("lamp",["align:0:0"])
	check(game.shift.state.coat.stage=="matched","Dry and wet copies")
	game.use("crt")
	choose("entry")
	await rest(13.7)
	choose("back_log")
	choose("replay:self")
	await listen()
	game._close()

func handover() -> void:
	if encounters: check_return()
	check(passenger_checked,"Heard the passenger callback")
	check(attempts.size()==14 and game.shift.state.checkins.size()==14,"All fourteen personal calls")
	log_text("Personal calls on file • "+str(game.shift.state.checkins.size()))
	await listen()
	check("county" in game.shift.objective and "CLAIM 582" in game.shift.screen,"Handover terms and claim")
	await rest(32.4)
	check("Kit" in game.shift.objective,"A quieter moment for the ticket")
	await ticket("ticket",["kit"])
	check(game.shift.state.coat.stage=="kit","Pinned the marked original back on Kit’s coat")
	await phone("5036","order:last:sacrifice","order:last:live")
	await phone("0009","order:last:six")
	await examine("relief",25.8)
	await field("patch:6:5")
	await field("patch:5:6")
	check("stay on duty" in game.shift.objective,"Handover terms on reversal")
	check(game.shift.state.records.last=="c6_last_stay","Cost audible")
	game.use("crt")
	choose("replay:last")
	await listen()
	game._close()
	await rest(5.2)
	await field("patch:6:6")
	await field("patch:5:5")
	check(game.shift.state.records.last=="c6_last_safe","County can hear us")
	game.use("crt")
	choose("replay:last")
	await listen()
	game._close()
	await rest(5.2)
