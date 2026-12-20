extends "campaign_clock.gd"
## Exercise the optional evidence in one uninterrupted shift. The base route
## checks the 29 stamps, 14 live messages, final losses and exact knock gap.
## This variant takes time to visit both windows and hear each personal call.
## It uses host interactions and positions the lens at the west window.
## For character movement and physical targeting, see player/evidence.gd.
##
## godot --headless --path game --script ../tools/qa/optional_clock.gd -- --rehearsal

var attempts := {}
var passenger_checked := false

func visit(id:String) -> void:
	await super.visit(id)
	match id:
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
	# The shift suggests a number only when the current cases are covered.
	# Leave a full minute plus the time to reach the receiver.
	while game.shift.time<when and game.shift.ending=="":
		var free:bool=game.modal=="" and not game.dialogue.busy() and game.shift.ringing==""
		if free and not passenger_checked and game.shift.time+72<when and "CALL BACK 2174" in game.shift.screen:
			game.use("crt")
			check("CALL BACK 2174" in game.console.screen_text.text,"Passenger check at the terminal")
			await rest(5.2)
			game._close()
			await phone("2174","cal_aftermath")
			passenger_checked=true
			check(game.shift._seen("cal_aftermath") and "CALL BACK" not in game.shift.screen,"Cal’s callback complete")
			continue
		if free and game.shift.time+72<when and "CHECK ON" in game.shift.screen:
			var prompt:Dictionary=game.shift._quiet_contact()
			if not prompt.is_empty() and not attempts.has(prompt.id):
				await personal(prompt)
				continue
		await next()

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
