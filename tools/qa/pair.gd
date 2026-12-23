extends SceneTree
## The second copy of a keypad rhythm is a local event. Neither that copy
## nor a voluntary line test can grant, repeat or undo a response.
var game
var checks:=0
var failed:=0
var tones:=[]
var filed:=[]
var render:=DisplayServer.get_name()!="headless"
var target:=ProjectSettings.globalize_path("res://../build/records")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func _init() -> void: call_deferred("run")

func still(id:String) -> void:
	if not render: return
	for i in 6: await process_frame
	RenderingServer.force_draw(true)
	var image:=root.get_texture().get_image()
	check(image.save_png(target.path_join(id+".png"))==OK,id)
	print("Captured ",id)

func go(dt:float) -> void:
	while dt>0.00001:
		game._process(minf(.01,dt))
		dt-=.01

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://dial-qa-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.curtain=0.
	var pair=game.director.pair
	pair.tone.connect(func(key:String): tones.append([key,game.shift.time]))
	pair.filed.connect(func(number:String,at:float): filed.append([number,at]))
	game.use("beige")
	for n in ["6","2","1","1","CALL"]: game._digit(n)
	game._close()
	check(not pair.reel.has("stamp"),"No ghost during routine handover")
	game.shift.tick(960)
	game.use("red")
	game._close()
	game.use("beige")
	var at:float=game.shift.time
	game._digit("2")
	go(.21)
	game._digit("8")
	go(.11)
	game._digit("DEL")
	go(.15)
	game._digit("1")
	game._save("manual")
	game._load_slot("manual")
	check(game.console.digits=="21","Restore corrected number")
	go(.93)
	game._digit("7")
	go(.32)
	game._digit("4")
	go(.35)
	game._digit("CALL")
	for action in ["bus_hazard","crossing:Cider","bus_warn"]: game._panel_command("act|"+action)
	game._close()
	check(pair.reel.number=="2174" and is_equal_approx(pair.reel.stamp,at),"Final keys only")
	check(pair.reel.ticks.size()==4 and is_equal_approx(pair.reel.ticks[2],1.40),"Timing through restore")
	game.shift.tick(1320-game.shift.time)
	game.use("red")
	game._close()
	game.use("radio")
	game._panel_command("tune|154.3")
	game._panel_command("act|fire_run")
	game._close()
	game.dialogue.clear()
	game.shift.tick(1499.8-game.shift.time)
	go(.1)
	check(not pair.shown and tones.is_empty(),"No early return")
	# Simultaneous deadline traffic takes priority. The exception still gets filed.
	game._save("manual")
	go(.5)
	check(pair.shown and filed.size()==1 and tones.is_empty(),"No automatic overlap with a field report")
	check(game.items.log.back().cue=="line_exception" or game.items.log[-2].cue=="line_exception","Recorded on paper")
	check(game.items.log.any(func(row): return "2174 dialed." in row.words),"Spelled as everywhere else in the county")
	game.dialogue.clear()
	game.use("crt")
	check(game.console.current_options.has("pair"),"Reachable line test")
	game._panel_command("act|pair")
	check(game.modal=="pair" and game.console.active=="pair","Read line test")
	var incident_count:int=game.shift.state.choices.size()
	var copy:String=game.console.screen_text.text
	check("00:03:00" in copy and "00:12:00" in copy and "2174" in copy,"Two timestamps")
	check("470 930 320" in copy,"Calibrated intervals")
	game._panel_command("act|set")
	go(3.8)
	check(tones.size()==4 and pair.reel.heard==1,"First four tones")
	game._save("manual")
	game._load_slot("manual")
	check(game.modal=="pair" and pair.reel.heard==1 and not pair.playing,"Restore stopped")
	game._panel_command("act|repeat")
	go(1.90)
	await still("line_exception")
	go(2.8)
	check(tones.size()==9 and tones.back()[0]=="line_breath","Breath on second set")
	check(game.profile.earned.has("IDLE_PAIR"),"Comparison")
	check(game.shift.state.choices.size()==incident_count,"No order to the town")
	game._panel_command("act|repeat")
	go(.4)
	game._close()
	check(game.modal=="crt" and not pair.playing and pair.digits=="","Exit interrupts audition")
	game._close()
	go(1.)
	check(filed.size()==1,"Only one exception per branch")
	# On an uninterrupted branch confirm the same rhythm in space and on
	# the physical handset. The emergency times themselves are unchanged.
	game.begin()
	game.set_process(false)
	game.shift.tick(975.)
	game.use("red")
	game._close()
	game.use("beige")
	for d in ["2","1","7","4"]:
		game._digit(d)
		go(.42 if d!="7" else 1.03)
	game._digit("CALL")
	for action in ["bus_hazard","crossing:Cider","bus_warn"]: game._panel_command("act|"+action)
	game._close()
	game.shift.tick(1320-game.shift.time)
	game.use("red")
	game._close()
	game.use("radio")
	game._panel_command("tune|154.3")
	game._panel_command("act|fire_run")
	game._close()
	game.shift.tick(1514.9-game.shift.time)
	game.dialogue.clear()
	tones.clear()
	go(.99)
	check(pair.digits=="217" and pair.key==7,"Display and key depth synced")
	check(not tones.is_empty() and absf(tones[0][1]-975.-540.)<.012,"Exactly nine minutes from the first key")
	go(1.)
	check(tones.size()==4 and absf(tones[3][1]-tones[2][1]-1.03)<.016,"Copied long hesitation")
	await still("dial_return")
	game.use("beige")
	go(.025)
	check(not pair.playing and pair.key==-1 and game.modal=="dial","An actual call wins")
	game._close()
	game._save("manual")
	game._load_slot("manual")
	go(1.)
	check(pair.shown and filed.size()==2,"Reload never repeats automatic tones")
	for slot in ["auto","manual","casebook","settings","checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	print("Line exception ",checks," checks, ",failed," failures")
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failed>0))
