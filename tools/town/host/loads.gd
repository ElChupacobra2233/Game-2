extends "bot.gd"
## Every way to load a save that a player has: Continue on the title, the key for
## quick load on the title and in the night, the pause menu, and the last retry
## point. Each has to bring back the same step in the same place.
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	g._command("night")
	night = g.shift
	await secs(1.)
	for i in 3:
		await quiet()
		await act(night._step())
		await frames(6)
	await quiet()
	await key(KEY_F5)
	await frames(4)
	var here := _here()
	note("saved at "+here)
	g._title()
	await frames(20)
	note("title: "+str(g.menu.actions.map(func(b): return b.get_meta("command",""))))
	g._command("night_continue")
	await _same(here,"Continue")
	g._title()
	await frames(20)
	await key(KEY_F9)
	await frames(4)
	if g.menu.active=="confirm":
		g._command("yes|load")
		await _same(here,"the key on the title")
	else:
		note("the key for loading does nothing on the title")
		g._command("night_continue")
		await frames(20)
		night = g.shift
	await quiet()
	await act(night._step())
	await frames(10)
	await quiet()
	if _here()==here: fail("the night does not go on after a load")
	await key(KEY_F9)
	await frames(4)
	g._command("yes|load")
	await _same(here,"the key in the night")
	g._pause()
	await frames(4)
	g._command("yes|load")
	await _same(here,"the pause menu")
	g._command("yes|retry")
	await frames(20)
	night = g.shift
	if not g.open_town or g.mode!="play": fail("no night after the retry point")
	note("retry point: "+_here())
	note("end: fails %d" % fails)
	g._shut()
	await create_timer(2.).timeout
func _here() -> String: return "%s:%s at %s" % [night.state.list,night.state.step,night.state.place]
func _same(here: String, how: String):
	await frames(20)
	night = g.shift
	if not g.open_town or not g.in_game: fail(how+" does not load the night")
	elif _here()!=here: fail("%s brings %s and not %s" % [how,_here(),here])
	else: note(how+": "+_here())
