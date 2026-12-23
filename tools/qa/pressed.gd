extends SceneTree
## An eye to the wired glass of the south door, in the running game: it rests on
## the pane, looks through it, and one lightning shows more than the yard. Then
## the relief register, where a second shadow falls on the page.
## With a display, --capture=DIR photographs the moments at 1600 x 900.
const STEP := 1./60.
var game
var glass: ShaderMaterial
var total := 0
var failures := 0
var captures := ""
var said := []

func _init() -> void: run.call_deferred()

func check(ok:bool,what:String) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error(what)

func value(key:String) -> float:
	var found:Variant = glass.get_shader_parameter(key)
	return -1. if found==null else float(found)

func step(seconds:float) -> void:
	for i in ceili(seconds/STEP): await process_frame

func shot(name:String) -> void:
	if captures=="": return
	RenderingServer.force_draw(true,STEP)
	root.get_texture().get_image().save_png(captures.path_join(name+".png"))
	print("shot ",name)

func look() -> void:
	game.use("peephole")
	game.hud.alert_timer = 0.

## The shadow on the pages, from what the lamp over them is told.
func shadow() -> float:
	var found:Variant = game.documents.light.material.get_shader_parameter("beside")
	return found.z if found is Vector3 else 0.

## Somebody else reads the relief register too, once.
func over_the_shoulder() -> void:
	# The third call has been taken, and one sheet no longer reads as it did.
	game.shift.tick(maxf(0.,1891.-game.shift.time))
	for id in ["red","hangup"]: game.shift.act(id)
	game.dialogue.clear()
	game.shift.state.changed = maxi(1,game.shift.state.changed)
	check(game.shift.ringing=="" and game.shift.horror<4,"Nothing rings")
	said.clear()
	game.director.memory.hold = 0.
	game.use("archive")
	check(game.modal=="archive","The register lies open")
	await step(13.)
	check(game.documents.company==0. and shadow()==0.,"She reads alone at first")
	await step(9.)
	check(game.documents.company==1. and is_equal_approx(shadow(),1.),"Then a second shadow lies on the page: %.2f" % shadow())
	shot("register")
	game._close()
	await step(.2)
	check(game.documents.company==0.,"It goes with the page")
	game.director.memory.hold = 0.
	game.use("archive")
	await step(22.)
	check(game.modal=="archive" and game.documents.company==0. and shadow()==0.,"The next time she reads alone")
	check(said.is_empty(),"Nothing is said about that either")
	game._close()

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			captures = argument.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(captures)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-pressed-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.hud.intro_timer = 0.
	game.hud.help_timer = 0.
	game.dialogue.clear()
	glass = game.pressed.material
	game.director.caption.connect(func(text): said.append(text))
	await process_frame

	# Early in the night there is only the yard.
	look()
	check(game.modal=="peephole" and game.porch and game.pressed.visible,"An eye to the glass shows the steps")
	await step(.4)
	check(value("focus")<.05,"It rests on the wet pane first: %.2f" % value("focus"))
	shot("pane")
	await step(.75)
	check(value("focus")>.2 and value("focus")<.8,"Then it looks up: %.2f" % value("focus"))
	shot("between")
	await step(1.)
	check(value("focus")==1.,"And looks through")
	shot("yard")
	await step(5.)
	check(value("beside")==0. and not game.director.memory.has("beside"),"Nobody early in the night")
	game._close()
	check(not game.pressed.visible,"The glass goes with the look")

	# Whoever does without depth of field looks through at once.
	game.prefs.focus = false
	look()
	await step(.1)
	check(value("focus")==1.,"Without depth of field the yard is sharp from the start")
	game._close()
	game.prefs.focus = true

	# After the prints have come in, one lightning.
	game.shift.tick(1862.-game.shift.time)
	game.dialogue.clear()
	await step(.2)
	check(game.shift.horror==2 and game.shift.ringing=="","A quiet moment after the second call")
	game.director.memory.hold = 0.
	game.storm._next = 60.
	look()
	# While words are on the screen, the eyes are on them.
	game.hud.message("[ The building settles ]",30.)
	await step(7.)
	check(not game.director.memory.has("beside") and not game.storm.flashing(),"Not behind a caption")
	game._close()
	look()
	var came := -1.
	var longest := 0
	var shown := 0
	for i in 720:
		await process_frame
		if game.storm.flashing() and came<0.:
			came = game.lens_time
			check(game.director.memory.has("beside"),"The night remembers it from the first moment")
		if value("beside")==1.:
			shown += 1
			if game.storm._strike>.09 and captures!="" and longest==0:
				longest = 1
				shot("flash")
	check(came>4. and came<7.,"It lightens after a while: %.1f s" % came)
	check(shown>30 and shown<90,"Somebody for as long as the light lasts: %d frames" % shown)
	check(value("beside")==0.,"And nobody afterwards")
	check(said.is_empty(),"Nothing is said about it")
	shot("after")
	var again := 0
	game.director.memory.hold = 0.
	game.storm.strike()
	for i in 90:
		await process_frame
		again += int(value("beside")!=0.)
	check(again==0,"The next lightning shows the yard and nobody")
	game._close()
	await over_the_shoulder()
	print("At the glass • ",total," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.free()
	await process_frame
	quit(int(failures>0))
