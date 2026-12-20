extends SceneTree
## A chair in the visitors' bay should only move once, in an unseen part of
## the live office. The same action must not be audible again on restore.
var ticks:=0
var failures:=0
var turns:=0
var game

func _init()->void: run.call_deferred()

func check(ok:bool,what:String)->void:
	ticks+=1
	if not ok:
		failures+=1
		push_error(what)

func run()->void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-quiet-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.begin()
	await process_frame
	var room=game.station
	var director=game.director
	room.visitor_turned.connect(func(): turns+=1)
	game.shift.horror=3
	game.shift.ringing="red"
	director.quiet=10.
	var cam:Camera3D=game.player.camera
	for i in 2: game._sync()
	check(turns==0,"Never under a bell")
	game.shift.ringing=""
	game.items.receiver="red"
	game._sync()
	check(turns==0,"Never on a live line")
	game.items.receiver=""
	game.modal="map"
	game._sync()
	check(turns==0,"Return the paper first")
	game.modal=""
	game.silence=5.
	game._sync()
	check(turns==0,"Respect silence")
	game.silence=0.
	game.standing_by=true
	game._sync()
	check(turns==0,"No movement in standby")
	game.standing_by=false
	cam.look_at(room._chair.global_position+Vector3.UP*.37)
	game._sync()
	check(turns==0,"Still when observed")
	cam.transform=Transform3D.IDENTITY
	director.quiet=0.
	game._sync()
	check(turns==0,"Hold through a brief gap")
	director.quiet=4.01
	for i in 5: game._sync()
	check(turns==1,"One movement")
	check(game.hud.alert_timer>0 and "squeak across the room" in game.hud.alert.text,"Caption the sound and location")
	check("chair" not in game.hud.alert.text,"Keep the unseen source ambiguous")
	check(director.memory.hold>=38.,"Reserve the room after a movement")
	check(director.memory.has("visitor") and director.quiet==0.,"Remember the movement and avoid double cues")
	var shifted:float=room._chair.rotation.y
	game.shift.horror=1
	game._sync()
	check(is_equal_approx(shifted,room._chair.rotation.y),"Holds its position through lower intensity")
	check(game._save("manual"),"Save after the swivel")
	game.begin(game.record.read(game._slot("manual")))
	game.shift.horror=3
	director.quiet=12.
	game.hud.alert_timer=0.
	game._sync()
	check(turns==1 and director.memory.has("visitor"),"No cue when restored")
	check(is_equal_approx(shifted,room._chair.rotation.y),"The chair remembers even when the actor has moved")
	game.begin()
	check(not director.memory.has("visitor") and not is_equal_approx(shifted,room._chair.rotation.y),"Reset on a fresh shift")
	print("Visitor ",ticks," checks, ",failures," failures")
	for slot in ["auto","manual","checkpoint","settings","casebook"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
