extends SceneTree
## Drives production scene, interaction rays, UI buttons, audio queue, restore and retry, not a second simulation.
var game
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func verify(ok:bool, detail:String) -> void:
	checks += 1
	if not ok:
		push_error(detail)
		failures += 1

func ray(id:String,from:Vector3,to:Vector3) -> void:
	game.player.position = from
	game.player.head.position.y = 1.51
	game.player.camera.look_at(to)
	var found:String = game.player.ray_target()
	verify(found==id, "Ray %s hit '%s' from %s" % [id,found,from])
	game.player.reset()

func button(id:String) -> void:
	var panel = game.console if game.mode=="play" else game.menu
	for b in panel.actions:
		if b.get_meta("command")==id:
			b.pressed.emit()
			return
	verify(false,"Missing button "+id+" at "+game.modal+" "+game.mode)

func dial(num:String) -> void:
	game.use("beige")
	for d in num: button("digit|"+d)
	button("digit|CALL")
	verify(game.items.number==num and game.modal=="call","Dial "+num)

func run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-integration-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await physics_frame
	await physics_frame
	verify(game.mode=="title","Boot")
	button("settings")
	button("toggle|invert")
	verify(game.player.invert,"Invert settings")
	button("defaults")
	button("back")
	button("new")
	# Large-key controls are covered here, projected hardware is covered in tools/qa/equipment.gd.
	game.prefs.physical=false
	await physics_frame
	var at := Vector3(0,0,1.24)
	ray("crt",at,Vector3(0,1.08,-0.23))
	ray("red",at,Vector3(.49,.86,.26))
	ray("beige",at,Vector3(-.49,.86,.26))
	ray("radio",at,Vector3(.73,.95,-.17))
	ray("tape",at,Vector3(-.53,.83,-.11))
	ray("directory",at,Vector3(-.80,.78,.25))
	ray("notes",at,Vector3(.815,.78,.27))
	ray("photo",at,Vector3(-.82,.90,-.13))
	ray("lamp",at,Vector3(-1.04,1.18,-.20))
	ray("fan",at,Vector3(1.11,1.06,-.20))
	ray("drawer",Vector3(.96,0,1.27),Vector3(.96,.59,.52))
	ray("clock",at,Vector3(0,2.42,-1.49))
	ray("map",Vector3(1.92,0,1.2),Vector3(3.61,1.60,.40))
	ray("breaker",Vector3(2,0,2.3),Vector3(3.57,1.4,2.64))
	ray("cabinet",Vector3(2.2,0,2),Vector3(2.21,1.03,3.3))
	ray("archive",Vector3(2.8,0,2),Vector3(2.86,1.03,3.3))
	ray("door",Vector3(0,0,6.72),Vector3(0,1.02,7.92))
	ray("peephole",Vector3(0,0,6.72),Vector3(0,1.54,7.90))
	game.use("tape")
	game.dialogue.tick(.001)
	verify(game.dialogue.current.id=="handover_0" and game.dialogue.remaining>0,"Tape starts")
	game.dialogue.clear()
	game.use("radio")
	button("tune|155.7")
	button("act|checkin")
	button("close")
	game.use("map")
	game.documents.map_pin(Vector2(640,344))
	verify(game.items.markers.size()==1,"Physical pin")
	game._close()
	game.use("directory")
	game._close()
	game.use("notes")
	game.documents.editor.text = "Room six"
	game.documents.editor.text_changed.emit()
	game._close()
	dial("6211")
	game._close()
	game.use("crt")
	button("act|file_count")
	button("act|file:4")
	verify(not game.shift.state.warmup and game.console.current_options.has("file"),"Occupied suite rejected without closing the room count")
	button("act|file")
	button("act|units")
	verify(game.modal=="units" and game.console.screen_text.text.contains("VALLEY"),"Live unit board")
	button("act|back_log")
	button("act|advance")
	verify(game.shift.time==960 and game.shift.ringing=="red","Red ring")
	game.use("red")
	verify(game.items.receiver=="red" and game.dialogue.busy(),"Pick up")
	game._close()
	dial("2174")
	verify(not game.console.current_options.has("bus_warn"),"No bridge giveaway")
	button("act|bus_hazard")
	button("act|crossing:Quarry")
	verify(not game.console.current_options.has("bus_warn"),"Wrong crossing recoverable")
	game._save("manual")
	button("act|crossing:Cider")
	game._load_slot("manual")
	verify(game.console.current_options.has("crossing:Ridge") and not game.console.current_options.has("bus_warn"),"Restore readback")
	button("act|crossing:Cider")
	button("act|bus_warn")
	verify(game.shift.state.records.bus=="bus_saved","Tape overwritten")
	game._pause()
	button("save")
	game._close()
	game.items.notes = ""
	game._load_slot("manual")
	verify(game.items.number=="2174" and game.modal=="call","Phone restore")
	verify(game.items.notes=="Room six" and game.items.markers.size()==1,"Notes and markers restored")
	game._close()
	game._load_slot("checkpoint")
	verify(game.shift.ringing=="red" and game.shift.time==960 and game.items.receiver=="","Checkpoint retry")
	game._load_slot("manual")
	game._close()
	game.use("crt")
	button("act|earlier:bus:0")
	verify(game.dialogue.queue.front().id=="bus_river_0","Hear original")
	button("act|replay:bus")
	verify(game.dialogue.queue.front().id=="bus_saved_0","Hear revised")
	button("act|advance")
	verify(game.shift.ringing=="red","Medic call")
	game.use("red")
	game._close()
	game.use("radio")
	button("tune|154.3")
	button("act|fire_run")
	game._close()
	game.use("crt")
	button("act|advance")
	game.use("red")
	game._close()
	game.use("radio")
	button("tune|155.7")
	button("act|relay_police")
	game._close()
	game.use("crt")
	button("act|advance")
	game.use("red")
	game.dialogue.tick(0.01)
	verify(game.dialogue.current.id=="self_0","Self call")
	game.dialogue.tick(4)
	game._close()
	game.shift.tick(2.999)
	verify(game.shift.horror==4,"Before knock")
	game.shift.tick(.002)
	verify(game.shift.horror==5,"Knock")
	game.use("peephole")
	game._close()
	game.use("door")
	button("act|hold")
	verify(game.shift.ending_id=="nine_minutes","All survivors")
	for _i in 100:
		if game.mode=="ending": break
		game._process(.25)
	verify(game.mode=="ending","Ending card")
	button("casebook")
	verify(game.profile.reports.has("nine_minutes") and game.menu.active=="casebook","Closing report persisted")
	button("back")
	button("retry")
	verify(game.mode=="play" and game.shift.time==2460,"Retry from ending")
	game.use("red")
	game._close()
	game.shift.tick(10)
	game.use("door")
	button("act|open")
	verify(game.shift.ending_id!="" and game.shift.ending_id!="nine_minutes","Alternative ending")
	for slot in ["casebook","settings","manual","auto","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Integration checks: ",checks,", failures: ",failures)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
