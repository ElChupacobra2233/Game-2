extends SceneTree
## Integrated tests across both playable modes, including saved decision history and physical instruments.
var game
var count := 0
var errors := 0
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/night")

func _init() -> void:
	call_deferred("run")

func check(ok:bool,note:String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error(note)

func select(ui,id:String) -> void:
	for b in ui.actions:
		if b.get_meta("command")==id:
			b.pressed.emit()
			return
	check(false,"No control %s while %s in %s"%[id,game.mode,game.modal])

func grab(id:String,frames:int=4) -> void:
	if not capture: return
	game.dialogue.clear()
	for _i in frames: await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(target.path_join(id+".png"))==OK,id)
	print("Saved ",id)

func advance_to(time:float) -> void:
	game.shift.tick(time-game.shift.time)
	game.dialogue.clear()
	game._sync()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-night-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await physics_frame
	await physics_frame
	await grab("front")
	check(game._campaign_ready(),"All campaign resources available")
	if not game._campaign_ready():
		quit(1)
		return
	game.begin()
	advance_to(960)
	game.items.notes="Demo only"
	game._save("manual")
	advance_to(1320)
	check(game.record.read("checkpoint").shift.time==1320,"Later retry before loading")
	game._load_slot("manual")
	check(game.record.read("checkpoint").shift.time==960,"Restore retry to loaded branch")
	game._title()
	select(game.menu,"campaign_menu")
	check(game.menu.active=="campaign","Campaign selector")
	await grab("extended")
	select(game.menu,"campaign_new")
	check(game.full_shift and game.shift.chapter==1,"Start extended")
	game.curtain=0
	game.items.notes="Long night"
	await physics_frame
	await physics_frame
	game.player.position=Vector3(2.35,0,1.94)
	game.player.camera.look_at(Vector3(3.51,1.04,1.99))
	check(game.player.ray_target()=="manual","Hit binder")
	game.player.reset()
	game.use("manual")
	check(game.modal=="roster","Binder cover sheet")
	await grab("binder")
	for page in game.documents.BINDER:
		select(game.documents,"page|"+page)
		check(game.modal==page and game.shift.state.seen.has(page),page+" recorded")
	select(game.documents,"read")
	check(game.documents.reading,"Transcript")
	await grab("relief")
	game._save("manual")
	game._close()
	game._load_slot("manual")
	check(game.documents.active=="relief" and game.documents.reading,"Binder transcript restored")
	game._close()
	game.use("notes",false)
	select(game.documents,"review|roster")
	check(game.modal=="relief","Review previous sheet")
	game._close()
	check(game.modal=="notes" and game.items.notes=="Long night","Back to journal")
	game._close()
	advance_to(2475)
	check(game.shift.chapter==2 and game.shift.ringing=="red","Grange")
	game.use("red")
	game._close()
	game.use("beige")
	for k in ["4","1","7","0","CALL"]: game._digit(k)
	select(game.console,"act|order:grange:yard")
	check(game.shift.state.orders.has("grange"),"Issued the Grange order")
	game._close()
	advance_to(2870)
	game.use("crt")
	await grab("terminal")
	select(game.console,"act|remote")
	check(game.modal=="remote" and game.feed.remote,"Remote links")
	for i in 4:
		select(game.feed,"view|"+str(i))
		check(game.relay.channel==i+1 and game.shift.state.feed==i+1,"Switched feed "+str(i))
		check(game.feed.description.text!="","Alternate text "+str(i))
		await grab("video"+str(i),14)
	game._save("manual")
	game._close()
	check(game.modal=="crt" and not game.relay.visible and game.equipment_view=="crt","Stop video")
	game._load_slot("manual")
	check(game.modal=="remote" and game.relay.channel==4,"Restore previous feed")
	game._close()
	game._close()
	check(game.player.camera.position.length()<.05 and not game.player.cinematic,"Step away from CRT")
	game.use("patch")
	game._field_input("patch:2:3")
	check(game.shift.state.patch[1]==3,"Patch command")
	await grab("patch")
	game._save("manual")
	game._load_slot("manual")
	check(game.modal=="patch" and game.shift.state.patch[1]==3 and game.player.cinematic,"Restore patch")
	game._close()
	game.use("telemetry")
	game._field_input("telemetry:2")
	check(game.shift.state.panel.gate==2,"Gate state")
	await grab("selector")
	game._save("manual")
	game._load_slot("manual")
	check(game.modal=="telemetry" and root.get_camera_3d()!=game.player.camera,"Restore selector")
	game._close()
	check(root.get_camera_3d()==game.player.camera and not game.player.cinematic,"Leave selector")
	game._title()
	check(not game.full_shift,"Return to front")
	select(game.menu,"campaign_menu")
	select(game.menu,"campaign_continue")
	check(game.full_shift and game.shift.chapter==2 and game.items.notes=="Long night","Chapter restore")
	game._title()
	select(game.menu,"continue")
	check(not game.full_shift and game.items.notes=="Demo only","Demo isolated")
	game._load_slot("checkpoint")
	check(not game.full_shift and game.shift.ringing=="red" and game.shift.time==960,"Demo retry isolated")
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Night checks: ",count," errors: ",errors)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
