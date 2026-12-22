extends SceneTree
## One real-time run with the production clock, no call skipping and no time manipulation.
## This exercises a timed sequence of interactions at the host boundary, not navigation.
var game
var start := 0
var checks := 0
var failed := 0
var last_objective := ""
var last_ring := ""
var last_incident := ""
var events := []
var rang_back := []
var warning_end := -1.0
var knock_time := -1.0
var spoken := 0
var last_line := ""

func _init() -> void:
	call_deferred("run")

func expect(value:bool,label:String) -> void:
	checks+=1
	if not value:
		failed+=1
		push_error(label)

func elapsed() -> float:
	return (Time.get_ticks_msec()-start)*0.001

func log_event(event:String) -> void:
	print("%7.2f   %s   %s" % [elapsed(),game.clock_text(),event])

func watch_time() -> float:
	# Convert the live game clock to the operator's schedule. A slow machine
	# can drop simulation time on a long frame. Do not answer an unlit phone
	# based on the OS clock. The wall timestamp remains in every log line.
	return game.shift.time*.25 if game.shift.time<=960 else game.shift.time-720.

func wait_until(t:float) -> void:
	while watch_time()<t:
		if elapsed()>1970:
			push_error("Exceeded time budget")
			quit(3)
			return
		await process_frame
		if last_ring!=game.shift.ringing:
			last_ring=game.shift.ringing
			log_event("Ringing "+last_ring+("" if game.shift.called_back=="" else " • "+game.shift.called_back+" rings back"))
			if game.shift.called_back!="": rang_back.append(game.shift.called_back)
			elif last_ring=="red":
				events.append(game.shift.time)
				var schedule:=[960.,1320.,1890.,2460.]
				expect(events.size()<=4 and absf(schedule[events.size()-1]-game.shift.time)<.2,"Incoming timestamp")
		if last_objective!=game.shift.objective:
			last_objective=game.shift.objective
			log_event("Task "+last_objective)
		if not game.dialogue.current.is_empty() and last_line!=game.dialogue.current.id:
			last_line=game.dialogue.current.id
			spoken+=1
			log_event("Speech "+last_line)
		if game.mode=="ending": return

func use(id:String) -> void:
	log_event("Use "+id)
	game.use(id)

func choose(id:String) -> void:
	log_event("Choose "+id)
	expect(game.console.current_options.has(id),"Unavailable command "+id)
	game._panel_command("act|"+id)

func dial(number:String) -> void:
	use("beige")
	for d in number:
		game._digit(d)
		await create_timer(.5).timeout
	game._digit("CALL")
	log_event("Dial "+number)

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://long-run-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	# The schedule is that of the usual clock.
	game.prefs.pace = false
	game._apply()
	game.begin()
	start = Time.get_ticks_msec()
	game.dialogue.heard.connect(func(id:String):
		if id=="self_0": warning_end=elapsed()
	)
	game.shift.effect.connect(func(id:String):
		if id=="knock": knock_time=elapsed()
	)
	await wait_until(10)
	use("tape")
	await wait_until(61)
	expect(not game.dialogue.busy(),"handover still playing")
	use("radio")
	game._panel_command("tune|155.7")
	choose("checkin")
	await wait_until(85)
	game._close()
	await wait_until(97)
	use("map")
	game._pin(Vector2(.641,.381))
	await wait_until(132)
	game._close()
	use("directory")
	await wait_until(152)
	game._close()
	await dial("6211")
	await wait_until(179)
	game._close()
	use("crt")
	choose("file_count")
	choose("file")
	game._close()
	await wait_until(196)
	use("window")
	await wait_until(212)
	game._close()
	await wait_until(243)
	expect(game.shift.ringing=="red","First call")
	use("red")
	await wait_until(284)
	expect(not game.dialogue.busy(),"First call duration")
	game._close()
	use("map")
	game._pin(Vector2(.535,.504))
	await wait_until(321)
	game._close()
	use("directory")
	await wait_until(343)
	game._close()
	await dial("2174")
	await wait_until(365)
	choose("bus_clue")
	await wait_until(377)
	choose("bus_hazard")
	await wait_until(380)
	choose("crossing:Cider")
	await wait_until(388)
	choose("bus_warn")
	await wait_until(409)
	game._close()
	use("crt")
	choose("replay:bus")
	await wait_until(439)
	choose("earlier:bus:0")
	await wait_until(483)
	game._close()
	expect(game.shift.state.records.bus=="bus_saved","Revised bus call")
	use("photo")
	await wait_until(504)
	game._close()
	use("window")
	await wait_until(537)
	game._close()
	await dial("0188")
	await wait_until(579)
	game._close()
	await wait_until(606)
	expect(game.shift.ringing=="red","Second call")
	use("red")
	await wait_until(643)
	game._close()
	await dial("3103")
	await wait_until(663)
	choose("medic_explain")
	await wait_until(693)
	game._close()
	use("radio")
	game._panel_command("tune|154.3")
	choose("fire_run")
	await wait_until(731)
	game._close()
	use("crt")
	choose("replay:medic")
	await wait_until(760)
	game._panel_command("act|feeds")
	game._feed(2)
	expect(game._camera_echo(),"Camera timestamp variation")
	await wait_until(788)
	game._close()
	game._close()
	expect(game.shift.state.bus_result=="saved","Bus survival")
	await wait_until(842)
	use("archive")
	await wait_until(900)
	game._close()
	use("radio")
	game._panel_command("tune|150.9")
	choose("dead_air")
	await wait_until(958)
	game._close()
	await dial("0009")
	await wait_until(1027)
	game._close()
	await wait_until(1149)
	expect(game.shift.state.medic_result=="saved","Motel survival")
	await wait_until(1173)
	expect(game.shift.ringing=="red","Third call")
	use("red")
	await wait_until(1219)
	game._close()
	use("radio")
	game._panel_command("tune|154.3")
	choose("relay_advice")
	await wait_until(1238)
	choose("relay_guide")
	await wait_until(1251)
	game._close()
	use("photo")
	game.documents.map_pin(game.documents.sheet.position+game.documents.sheet.size*Vector2(.304,.568))
	await wait_until(1267)
	game._close()
	use("radio")
	game._panel_command("tune|155.7")
	choose("relay_police")
	await wait_until(1300)
	game._close()
	use("crt")
	choose("replay:relay")
	await wait_until(1350)
	game._close()
	use("photo")
	await wait_until(1380)
	game._close()
	use("peephole")
	await wait_until(1400)
	game._close()
	use("notes")
	game.documents.editor.text = "Ask for the first entry."
	await wait_until(1469)
	game._close()
	await wait_until(1514)
	use("radio")
	choose("police_status")
	await wait_until(1536)
	game._close()
	await dial("6211")
	await wait_until(1590)
	game._close()
	await wait_until(1722)
	expect(game.shift.state.relay_result=="saved","Exchange survival")
	await wait_until(1746)
	expect(game.shift.ringing=="red","Final call")
	use("red")
	await wait_until(1760)
	game._close()
	expect(warning_end>0 and absf(knock_time-warning_end-3)<.15,"Knock timing")
	log_event("Gap between warning end and knock = %.3f s" % [knock_time-warning_end])
	use("peephole")
	await wait_until(1775)
	expect(game.station.replacement.visible,"Other dispatcher")
	game._close()
	use("door")
	choose("readback")
	await wait_until(1810)
	expect(game.mode=="ending","Ending card")
	expect(game.shift.ending_id=="first_entry","First entry ending")
	expect(events.size()==4,"Four incoming red rings")
	expect(rang_back==["medic","2174","relay"],"Three rang back: "+str(rang_back))
	log_event("Complete. %s assertions, %s failures, %s clips started" % [checks,failed,spoken])
	for slot in ["casebook","manual","auto","checkpoint","settings"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
