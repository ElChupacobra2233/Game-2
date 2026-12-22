extends SceneTree
## Long-duration playback through the production host. No skipping, waiting at the
## terminal, direct state changes, or direct shift calls. --rehearsal changes the
## frame step only. Physical walking is covered separately by player/night.gd.
var game
var rehearsal := "--rehearsal" in OS.get_cmdline_user_args()
var start := 0
var failures := 0
var checks := 0
var frames := 0
var entered := [1]
var played := 0
var heard := 0
var old_ring := ""
var warning_end := -1.0
var knock_time := -1.0
var knocks := 0
var answered := []
var sent := 0
var messages := 0
var scheduled := []
var last_measure := 0.
var longest_silence := 0.
var speech_time := 0.
var previous_end := 0.
var at_start := 0.
var dead_air := []
var red_times := []
var rang_back := []
var abort_at := 15000.
const ROUTE := {
	"grange":["4170","yard"],"spur":["6550","drag"],"camp":["4419","trail"],
	"wren":["6211","ice"],"ward":["3103","stairs"],"masons":["4170","hall"],
	"booth":["0188","sleeve"],"ident":["4170","ear"],"return":["4820","brake"],
	"rescue":["2174","bus"],"roll":["2174","bus"]
}

func _init() -> void:
	call_deferred("run")

func elapsed() -> float:
	return (Time.get_ticks_msec()-start)*.001

func chronometer() -> float:
	return game.shift.time*.25 if game.shift.time<=960 else game.shift.time-720

func log_text(data:String) -> void:
	print("%8.2f   %s   %s"%[elapsed(),game.clock_text(),data])

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("%s   %s"%[game.clock_text(),label])

func spoke(id:String,_speaker:String,_words:String) -> void:
	played+=1
	at_start=chronometer()
	var pause_for:=at_start-previous_end
	if pause_for>longest_silence: longest_silence=pause_for
	if pause_for>90:
		dead_air.append([snappedf(previous_end,.1),snappedf(pause_for,.1)])
	log_text("Play "+id)

func completed(id:String) -> void:
	heard+=1
	previous_end=chronometer()
	speech_time+=maxf(0,previous_end-at_start)
	if id=="self_0": warning_end=previous_end

func effects(id:String) -> void:
	if id=="knock":
		knocks+=1
		knock_time=chronometer()
		log_text("Knock")

func next() -> void:
	if rehearsal:
		game._process(.20)
		if frames%12==0: await process_frame
	else:
		await process_frame
	frames+=1
	if elapsed()>abort_at:
		push_error("Timed out")
		quit(3)
		return
	if old_ring!=game.shift.ringing:
		old_ring=game.shift.ringing
		if old_ring!="":
			var who:String=game.shift.called_back
			log_text("Ring "+old_ring+("" if who=="" else " • "+who+" rings back"))
			if who!="": rang_back.append(who)
			elif old_ring=="red": red_times.append(game.shift.time)
	if chronometer()-last_measure>300:
		last_measure=chronometer()
		log_text("Godot static memory %.1f MiB, objects %s, nodes %s"%[OS.get_static_memory_usage()/1048576.,Performance.get_monitor(Performance.OBJECT_COUNT),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])

func until(when:float) -> void:
	while game.shift.time<when and game.shift.ending=="": await next()

func rest(seconds:float) -> void:
	var mark:=chronometer()+seconds
	while chronometer()<mark and game.shift.ending=="": await next()

func listen() -> void:
	var before:=chronometer()
	while game.dialogue.busy() and game.shift.ending=="":
		if chronometer()-before>180:
			check(false,"Speech did not complete")
			return
		await next()
	await rest(.4)

func choose(id:String) -> void:
	check(game.console.current_options.has(id),"Unavailable "+id+" during "+game.modal)
	log_text("Choose "+id)
	game._panel_command("act|"+id)
	sent+=1

func phone(number:String,order:String="",question:String="") -> void:
	await listen()
	game.use("beige")
	check(game.modal=="dial","Dial tone for "+number)
	for n in number:
		game._digit(n)
		await rest(.55)
	game._digit("CALL")
	check(game.items.number==number,"Dial "+number)
	log_text("Call "+number)
	await listen()
	for dispatch in [question,order]:
		if dispatch!="":
			await rest(4.1)
			if dispatch=="bus_warn":
				choose("bus_hazard")
				await rest(3.1)
				choose("crossing:Cider")
				await listen()
			choose(dispatch)
			await listen()
	game._close()

func radio(frequency:String,command:String) -> void:
	await listen()
	game.use("radio")
	game._panel_command("tune|"+frequency)
	await rest(3.9)
	choose(command)
	await listen()
	game._close()

func examine(id:String,reading:float=16.) -> void:
	if id in game.Documents.BINDER: game._sheet(id)
	else: game.use(id)
	await rest(reading)
	game._close()

func field(command:String) -> void:
	var source:=command.get_slice(":",0)
	game.use(source)
	await rest(10.3)
	log_text("Select "+command)
	game._field_input(command)
	await rest(3.3)
	game._close()
	await listen()

func monitor() -> void:
	game.use("crt")
	choose("remote")
	game._view(3)
	check(game.feed.channel==3 and game.shift.state.feed==4,"Look at tower")
	await rest(11.6)
	game._close()
	game._close()

func visit(id:String) -> void:
	await listen()
	await rest(4.2)
	check(game.shift.ringing=="red" and id not in answered,"Incoming "+id)
	game.use("red")
	answered.append(id)
	check(game.shift.state.read.has(id),"Line opened "+id)
	log_text("Forecast "+id)
	await listen()
	if id=="self": await rest(5.)
	game._close()
	await rest(7.8)
	if id in ROUTE:
		var route:Array=ROUTE[id]
		await examine("roster",18)
		if id=="booth": await phone("5036","order:booth:wall")
		await phone(route[0],"order:"+id+":"+route[1],"order:grange:count" if id=="grange" else "")
	else:
		match id:
			"bus":
				game.use("map")
				await rest(31.2)
				game._pin(Vector2(.535,.504))
				game._close()
				await examine("directory",17)
				await phone("2174","bus_warn","bus_clue")
			"medic":
				await phone("3103","medic_explain")
				await examine("map",19)
				await radio("154.3","fire_run")
			"relay":
				await radio("154.3","relay_advice")
				await radio("154.3","relay_guide")
				game.use("photo")
				await rest(21.)
				game.documents.map_pin(game.documents.sheet.position+game.documents.sheet.size*Vector2(.304,.568))
				game._close()
				await radio("155.7","relay_police")
			"release":
				await examine("gates")
				await field("telemetry:2")
			"tower":
				await monitor()
				await examine("pairs")
				await field("patch:5:3")
			"party": await field("patch:6:4")
			"sign": await field("patch:4:2")
			"carbon": await field("patch:6:5")
			"badge":
				await examine("archive")
				await examine("relief")
				await phone("0037")
				await radio("155.7","order:badge:read")
			"gravel":
				if game.shift.state.flags.get("word_delivered",false):
					check(game.shift.state.records.gravel=="c4_gravel_brother","Family call changed Gravel")
				else: await phone("6550","order:gravel:high")
			"register": await examine("inquest",30)
			"self":
				check(knocks==1 and warning_end>0,"Heard the knock")
				await examine("peephole",12)
				game.use("door")
				choose("readback")
				await listen()
				if game.modal!="": game._close()
			"lights": game.use("breaker")
			"hush": await field("patch:6:6")
			"copy": await field("patch:5:5")
			"slope": await field("telemetry:3")
			"warning":
				await monitor()
				await field("patch:1:3")
			"last":
				await until(13130)
				check(game.shift.state.results.get("warning")=="saved","Complete tower warning")
				game.use("breaker")
			_: check(false,"Unknown incident "+id)
	await listen()
	if id not in ["self","last"]:
		await rest(12.4)
		game.use("crt")
		choose("replay:"+id)
		await listen()
		if id=="bus":
			choose("earlier:bus:0")
			await listen()
		game._close()

func callback(id:String,until_time:float) -> void:
	await listen()
	await rest(4.8)
	var live:bool=game.shift.ringing=="beige"
	if live:
		messages+=1
		game.use("beige")
	else:
		log_text("Return message via CRT "+id+" • window to "+str(until_time))
		game.use("crt")
		choose("mailbox")
		choose("mail:"+id)
	await listen()
	game._close()
	check(game.shift.state.messages.get(id,{}).get("heard",false),"Message "+id)
	if id=="c2_baby" and game.shift.state.flags.get("word_requested",false):
		await rest(5.)
		await phone("6550","deliver:sol")

func run() -> void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-campaign-clock-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	# Pauses are measured on the clock of the shift. Nobody sits them out here.
	game.prefs.pace=false
	game._apply()
	game.begin({},true)
	game.set_process(not rehearsal)
	start=Time.get_ticks_msec()
	log_text("REHEARSAL • 200 ms steps" if rehearsal else "Production clock • no standby")
	game.shift.chapter_changed.connect(func(chapter,_title): entered.append(chapter))
	game.shift.effect.connect(effects)
	game.dialogue.started.connect(spoke)
	game.dialogue.heard.connect(completed)
	await until(39)
	game.use("tape")
	await listen()
	await until(234)
	await radio("155.7","checkin")
	await until(340)
	game.use("map")
	await rest(21.)
	game._pin(Vector2(.641,.381))
	game._close()
	await examine("directory",22)
	await phone("6211")
	game.use("crt")
	choose("file_count")
	choose("file")
	game._close()
	check(game.shift.state.warmup,"Completed check-in")
	await until(960)
	await visit("bus")
	await until(1320)
	await visit("medic")
	await until(1540)
	await examine("archive",34)
	await radio("150.9","dead_air")
	await until(1890)
	await visit("relay")
	await until(2200)
	await examine("roster",27)
	await examine("routes",30)
	scheduled=JSON.parse_string(FileAccess.get_file_as_string("res://campaign/callbacks.json"))
	scheduled.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://campaign/cases.json")))
	scheduled.sort_custom(func(a,b): return a.at<b.at)
	for event in scheduled:
		await until(event.at)
		if "variants" in event: await callback(event.id,event.until)
		else: await visit(event.id)
	await until(13500)
	while game.mode!="ending" and game.mode=="play": await next()
	log_text("End "+game.shift.ending_id)
	check(entered==[1,2,3,4,5,6],"All chapters")
	check(answered.size()==29 and red_times.size()==29,"All 29 forecasts")
	check(rang_back==["medic","2174","relay"],"Ring-backs on the first night only: "+str(rang_back))
	check(game.shift.state.messages.size()==14,"14 callbacks")
	check(game.shift.state.casualties==0,"No casualties")
	check(game.shift.state.results.size()==26,"26 added reports")
	for id in game.shift.state.results:
		check(game.shift.state.results[id]=="saved","Result "+id)
	check(game.shift.ending_id=="long_book","Long book ending")
	check(absf(knock_time-warning_end-3.)<(.26 if rehearsal else .15),"Knock three seconds after whisper")
	check(game.mode=="ending","Closing scene complete")
	print("CALLS ",answered.size(),"   LIVE MESSAGES ",messages,"   ACTIONS ",sent,"   CLIPS ",played," / ",heard," completed   KNOCK GAP ",snappedf(knock_time-warning_end,.001))
	print("SPEECH ",snappedf(speech_time,.1),"   LONGEST PAUSE ",snappedf(longest_silence,.1),"   QUIET WINDOWS OVER 90s ",dead_air)
	print("Campaign clock ",checks," checks, ",failures," failures, ",snappedf(elapsed(),.01),"s elapsed")
	game.quitting=true
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
