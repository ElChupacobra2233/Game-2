extends "files.gd"
## Mark the photograph with a controller, then with the mouse, through real input events.

func turn(n:=1)->void:
	for i in n:
		game._process(1./60.)
		await process_frame

func press(button:int)->void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=button
		e.pressed=down
		root.push_input(e,true)
		await turn(3)

func stick(way:Vector2)->void:
	for axis in 2:
		var e:=InputEventJoypadMotion.new()
		e.axis=[JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y][axis]
		e.axis_value=clampf(way[axis],-1.,1.)
		Input.parse_input_event(e)
		root.push_input(e,true)
	await turn()

func click(point:Vector2)->void:
	mark(point,true)
	await turn(3)
	mark(point,false)
	await turn(3)

func run()->void:
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-photo-pad-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	game.set_process(false)
	game.curtain=0
	game.shift.tick(1891)
	game.dialogue.clear()
	game.use("photo")
	var file=game.documents
	await turn(4)
	verify(file.routing and game.shift.state.approach=="none","The crew waits for an approach")
	await stick(Vector2(.9,0.))
	verify(file.use_pad and file.reticle.visible,"The stick brings up the mark")
	# Seek both landmarks with the stick, as a thumb does.
	for spot in [[file.WINDOWS,"meter"],[file.STEPS,"orchard"]]:
		var goal:Vector2=file.sheet.position+file.sheet.size*spot[0].get_center()
		for i in 400:
			if file.cursor.distance_to(goal)<4.: break
			await stick((goal-file.cursor)/30.)
		await stick(Vector2.ZERO)
		verify(file.cursor.distance_to(goal)<12.,"The stick reaches "+spot[1])
		await press(JOY_BUTTON_A)
		verify(game.shift.state.approach==spot[1],"A marks "+spot[1])
	# The first click after the controller counts. A click on the same place takes the mark away.
	var windows:Vector2=file.get_global_transform()*(file.sheet.position+file.sheet.size*file.WINDOWS.get_center())
	for wanted in ["meter","none","meter"]:
		await click(windows)
		verify(not file.use_pad and not file.reticle.visible,"The mouse takes over")
		verify(game.shift.state.approach==wanted,"A click gives "+wanted)
	print("Photograph with a controller: ",checks," checks, ",failures," failed")
	game._close()
	game.quitting=true
	for slot in ["auto","manual","casebook","settings","checkpoint"]: game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
