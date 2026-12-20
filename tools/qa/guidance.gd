extends SceneTree
## Timer and visibility checks use the actual queue, caption settings and receivers.
var game
var count:=0
var issues:=0
var save_frames:=DisplayServer.get_name()!="headless"
var target:=ProjectSettings.globalize_path("res://../build/guidance")
func _init()->void: call_deferred("run")
func check(valid:bool,note:String)->void:
	count+=1
	if not valid:
		issues+=1
		push_error(note)
func shot(id:String)->void:
	if not save_frames: return
	for i in 3: await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(target.path_join(id+".png"))==OK,id)

func step(seconds:float)->void:
	for f in ceili(seconds*10): game._process(.10)

func listen(id:String)->void:
	var elapsed:=0
	var leaked:=false
	while game.dialogue.busy() and elapsed<1200:
		game._process(.10)
		elapsed+=1
		if game.dialogue.busy() and game.hud.objective.visible: leaked=true
	check(not leaked,id+" never gives away the next direction during a line")
	check(elapsed<1200 and elapsed>10,id+" has a playable voice sequence")
	print(id,"  ",elapsed*.1," seconds including gaps")

func run()->void:
	DirAccess.make_dir_recursive_absolute(target)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-guide-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.player.set_physics_process(false)
	step(1.8)
	await shot("midnight")
	step(5)
	check(game.hud.objective.visible,"First direction")
	game.player.target="tape"
	game.use("tape")
	step(.1)
	check(game.hud.prompt.text.contains("Rewind") and game.hud.prompt.text.contains("Stop"),"Tape transport is available while playing")
	await shot("briefing")
	listen("Kit")
	step(.3)
	check(game.hud.objective.visible and game.hud.task_timer>9 and game.hud.objective.text.contains("155.7"),"New direction after briefing")
	game.use("map")
	game.documents.map_pin(game.documents.cursor)
	check(game.shift.state.pin=="other","Neutral pencil")
	game._close()
	game.shift.tick(960-game.shift.time)
	game.use("red")
	step(.3)
	await shot("bus")
	listen("Bus")
	step(22)
	check(not game.hud.objective.visible and game.hud.task_timer>9,"Still waiting for hangup")
	game._close()
	step(.2)
	check(game.hud.objective.visible and game.hud.objective.text.contains("bridge"),"Clue prompt after hanging up")
	step(9.2)
	check(game.hud.objective.visible,"Clue prompt readable for a full nine seconds")
	step(.8)
	check(not game.hud.objective.visible,"Clue prompt fades")
	game.prefs.subtitles=false
	game.shift.tick(1320-game.shift.time)
	game.use("red")
	listen("Medic without dialogue captions")
	game._close()
	step(.1)
	check(game.hud.objective.visible and game.hud.task_timer>9,"Timed direction after second hangup")
	game.prefs.guide=false
	step(.1)
	check(not game.hud.objective.visible,"Guide hidden when disabled")
	for slot in ["auto","manual","casebook","settings","checkpoint"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Guidance checks: ",count," errors: ",issues)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(issues>0))
