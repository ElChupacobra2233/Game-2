extends SceneTree
## Host-level cassette continuity. Device geometry and all transport controls are
## exercised separately by tools/desk/dub_test.gd.
var game
var passed:=0
var errors:=0
var render:=DisplayServer.get_name()!="headless"
var target:=ProjectSettings.globalize_path("res://../build/records")

func _init() -> void:
	call_deferred("run")

func check(value:bool,message:String) -> void:
	if value: passed+=1
	else:
		errors+=1
		push_error(message)

func press(key:int,button:bool=false) -> void:
	for down in [true,false]:
		var e:InputEvent
		if button:
			e=InputEventJoypadButton.new()
			e.button_index=key
		else:
			e=InputEventKey.new()
			e.keycode=key
		e.pressed=down
		root.push_input(e,true)

func see(id:String) -> void:
	if not render: return
	for n in 6: await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(target.path_join(id+".png"))==OK,"Writing "+id)
	print("Saved ",id)

func tint(seconds:float=.6) -> void:
	game.hud.alert_timer=0
	for i in int(seconds*60): game._process(1./60.)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-dub-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.use("dub")
	check(game.modal=="" and game.desk._dub==null,"No supplemental exhibit in demo")
	game.begin({},true)
	game.use("archive")
	game._close()
	game.use("dub")
	check(game.modal=="" and not game._dub_ready(),"Carbon case is necessary")
	game.shift.tick(6682.)
	game.dialogue.clear()
	game._process(.016)
	check(game._dub_ready() and game.desk._dub!=null,"Exhibit has been released")
	check(game.shift.ringing=="red","A case is still ringing")
	game.use("dub")
	check(game.modal=="","Live traffic takes priority")
	game.use("red")
	game._close()
	game.dialogue.clear()
	tint()
	game.use("dub")
	tint()
	check(game.modal=="dub" and game.player.cinematic and not game.player.walking,"Camera at recorder")
	var deck=game.desk._dub
	check(deck.focused and deck._speaker.bus==game.sound._buses.speech,"Speech mixer")
	check(deck._clips.size()==6 and not deck._clips.has(null),"Both tracks voiced")
	press(KEY_F)
	press(KEY_SPACE)
	tint(1.2)
	check(game.items.dub.track==0 and deck.playing and game.items.dub.counter>7.,"Forward then play")
	press(KEY_TAB)
	check(game.modal=="dub" and game.items.dub.track==1 and not deck.playing,"Switch to desk and stop")
	press(KEY_ENTER)
	check(not game.items.dub.marked,"Do not accept the wrong counter")
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(not game.items.dub.marked,"Do not accept an unexamined witness")
	press(KEY_TAB)
	press(KEY_SPACE)
	tint(.8)
	var saved:float=game.items.dub.counter
	check(saved>12.7 and saved<13.,"Cue witness at last slot")
	await see("c2_witness")
	press(KEY_F5)
	press(KEY_P)
	check(game.mode=="pause" and paused,"Pause works inside the transport")
	game._command("resume")
	press(KEY_R)
	tint(.8)
	check(game.items.dub.counter==0.,"Rewind stops at zero")
	press(KEY_F9)
	check(game.mode=="pause","Restore confirmation")
	game._command("yes|load")
	check(game.modal=="dub" and game.mode=="play","Restore cassette")
	deck=game.desk._dub
	check(not deck.playing and game.items.dub.counter==saved and game.items.dub.track==0,"Keep position and stop")
	press(JOY_BUTTON_Y,true)
	press(JOY_BUTTON_RIGHT_SHOULDER,true)
	tint()
	check(game.items.dub.marked and game.shift.state.flags.dub_matched,"Controller marks matching reply")
	check(game.profile.earned.has("C2"),"Discovery in case file")
	var count:int=game.shift.state.choices.size()
	press(JOY_BUTTON_RIGHT_SHOULDER,true)
	check(game.shift.state.choices.size()==count,"Only one signed comparison")
	await see("c2_matched")
	press(JOY_BUTTON_B,true)
	check(not game.player.cinematic and game.modal=="" and not deck.focused,"Return camera")
	game.use("crt")
	check(game.console.current_options.has("dub:desk3"),"Permanent replay option")
	game._panel_command("act|dub:desk3")
	check(game.dialogue.busy(),"Replay testimony")
	game._close()
	game.dialogue.clear()
	game.use("beige")
	for d in ["5","0","3","6","CALL"]: game._digit(d)
	check(game.console.current_options.has("personal:c3_check_dub"),"Ask Lyle")
	game._panel_command("act|personal:c3_check_dub")
	check(game.shift.state.checkins.has("c3_check_dub"),"Remember Lyle's answer")
	game._close()
	game.dialogue.clear()
	game.use("dub")
	check(game.modal=="dub","Reopen")
	press(JOY_BUTTON_A,true)
	tint()
	var before:float=game.items.dub.counter
	game.shift.tick(7156.-game.shift.time)
	game._process(.015)
	check(game.modal=="" and game.shift.ringing=="red","Break through on a red ring")
	check(not deck.playing and not deck.focused and not game.player.cinematic,"Clean up audio and controls")
	check(is_equal_approx(game.items.dub.counter,before),"Counter survives interruption")
	game.begin()
	check(game.desk._dub==null and not game.items.dub.marked,"Reset on new shift")
	for slot in ["auto","manual","casebook","settings","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	print("C2 ",passed," passed, ",errors," failures")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(errors>0))
