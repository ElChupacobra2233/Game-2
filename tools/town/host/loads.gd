extends "bot.gd"
## Every way to load a save that a player has: Continue on the title, the key for
## quick load on the title and in the night, the pause menu, and the last retry
## point. Each has to bring back the same step in the same place. Before that the
## first call, for what the key for using does while she holds the receiver.
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	if g.menu.actions.any(func(b): return b.get_meta("command","")=="night_continue"): fail("Continue is offered on the very first start")
	g._command("night")
	night = g.shift
	# The first ring is heard in the dark.
	await _until(func(): return night.ringing=="beige")
	if g.town.shade<1.: fail("the hall is lit before the phone rings")
	await _until(func(): return not g.town.travelling and g.town.shade==0.)
	await frames(3)
	await _first_keys()
	await _receiver()
	for i in 12:
		await quiet()
		if _waits("pin:Cider"): break
		await act(night._step())
		await frames(6)
	await quiet()
	await _over_the_map()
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
	# A damaged file is passed over, and where nothing can be read nothing is offered.
	_damage("town_auto")
	g._title()
	await frames(20)
	g._command("night_continue")
	await frames(20)
	if not g.open_town or not g.in_game: fail("Continue does nothing when only the newest save is damaged")
	else: note("Continue past a damaged save: "+_here())
	g._title()
	_damage("town_")
	g._title()
	await frames(20)
	if g.menu.actions.any(func(b): return b.get_meta("command","")=="night_continue"): fail("Continue is offered, and no save can be read")
	note("end: fails %d" % fails)
	g._shut()
	await create_timer(2.).timeout
## Walk, look and use stand below until she has done each of them once. The keys for
## walking also lift her out of the chair.
func _first_keys():
	if g.host._first()!=["walk","look","use"]: fail("the first keys are %s" % [g.host._first()])
	if not g.hud.first_row.visible: fail("the first keys are not to be seen")
	var from: Vector3 = g.player.position
	await hold(KEY_W,1.2)
	if "walk" in g.host._first(): fail("she has walked %.1f m, and the keys for it still stand there" % from.distance_to(g.player.position))
	for i in 30:
		var sweep := InputEventMouseMotion.new()
		sweep.relative = Vector2(30.,0.)
		sweep.screen_relative = sweep.relative
		Input.parse_input_event(sweep)
		await process_frame
	await frames(3)
	if "look" in g.host._first(): fail("she has looked round, and the word for it still stands there")
	# The chair is named and can be used from where it is seen. She walks up to it.
	g.player.position = Vector3(.1,.005,3.2)
	await frames(3)
	aim(find("chair").global_position)
	await frames(4)
	if g.player.target!="chair" or not g.hud.prompt.text.ends_with("Sit down"): fail("at the chair stands '%s' (%s)" % [g.hud.prompt.text,g.player.target])
	await key(KEY_E)
	await secs(2.2)
	if not g.player.seated: fail("she does not sit down on the chair")
	await hold(KEY_W,.3)
	if g.player.seated: fail("the keys for walking do not lift her out of the chair")
	await secs(1.2)
## Over the open map she can ask him with the same key as everywhere, and another one
## turns the map into plain text.
func _over_the_map():
	if not _waits("pin:Cider"): fail("he does not come to the bridge")
	g.use("map")
	await secs(.6)
	if g.modal!="map" or not g.hud.strip_back.visible or g.hud.front_goal.modulate.a<.5: fail("the goal is not beside the open map")
	await key(KEY_T)
	await frames(6)
	if g.documents.reading: fail("the key for asking him turns the map into text")
	if not g.dialogue.busy(): fail("he does not answer while the map is open")
	await quiet()
	await key(KEY_V)
	await frames(3)
	if not g.documents.reading: fail("the map cannot be read as text")
	await key(KEY_V)
	await key(KEY_ESCAPE)
	await frames(3)
	# The same over the keypad. Her finger is on the first digit there.
	await wish("pin:Cider")
	for i in 6:
		await quiet()
		if night.waits_for().begins_with("dial:"): break
		await act(night._step())
		await frames(4)
	g.use("beige")
	await secs(.6)
	if g.modal!="dial": fail("no keypad")
	await key(KEY_T)
	await frames(6)
	if not g.dialogue.busy(): fail("he does not answer while the keypad is open")
	if g.modal!="dial" or g.items.number!="": fail("asking him closes the keypad or dials")
	await quiet()
	await key(KEY_ESCAPE)
	await frames(3)
	# The glass of the south door is where the eyes are.
	g.player.get_up()
	await secs(1.2)
	g.player.position = Vector3(0,.005,7.1)
	await frames(3)
	aim(find("peephole").global_position)
	await frames(4)
	if g.player.target!="peephole" or not g.hud.prompt.text.ends_with("Front door"): fail("at the glass of the door stands '%s' (%s)" % [g.hud.prompt.text,g.player.target])
	aim(find("coat").global_position)
	await secs(.4)
	if not g.hud.prompt.text.ends_with("Yellow coat"): fail("at the yellow coat stands '%s'" % g.hud.prompt.text)
func hold(code: Key, seconds: float):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		if down: await secs(seconds)
	await process_frame

## This key uses what is named and nothing else. It hangs up only on the phone itself
## and only when nobody speaks, and it is never offered for two things at a time.
func _receiver():
	await _until(func(): return g.shift.ringing!="")
	await secs(.5)
	await use("beige")
	if g.items.receiver!="beige": fail("the receiver was not lifted")
	await secs(1.6)
	if not g.player.seated: fail("the first call is not taken sitting down")
	if not g.dialogue.busy(): fail("he says nothing on the first call")
	if g.hud.prompt_bg.visible: fail("on the phone he speaks from stands '%s'" % g.hud.prompt.text)
	await key(KEY_E)
	await frames(3)
	if g.items.receiver!="beige": fail("the key for using cuts him off on his phone")
	g.player.face(2.4,0.)
	await frames(6)
	await key(KEY_E)
	await frames(3)
	if g.items.receiver!="beige": fail("the key for using cuts him off when it points at nothing")
	if not "Hang up" in g.hud.hook.text: fail("nothing says how to hang up: '%s'" % g.hud.hook.text)
	note("low on the right: "+g.hud.hook.text)
	await key(KEY_ESCAPE)
	await frames(3)
	if g.items.receiver!="" or g.mode!="play": fail("Esc does not hang up")
	# Lifted again before he can ring: a dial tone, and then he is through at once.
	g.use("beige")
	await frames(4)
	if g.modal!="dial": fail("no dial tone before anybody calls")
	await _until(func(): return g.dialogue.busy())
	if not g.dialogue.busy() or g.modal!="": fail("he calls while she holds the receiver, and is not through")
	else: note("through at once, she held it already")
	await secs(1.)
	await key(KEY_ESCAPE)
	await frames(3)
	var from := Time.get_ticks_msec()
	await _until(func(): return g.shift.ringing=="beige")
	if g.shift.ringing!="beige": fail("he does not ring again")
	else: note("he rings again after %.1f s" % ((Time.get_ticks_msec()-from)/1000.))
	await use("beige")
	for i in 12:
		await quiet()
		if _waits("use:speaker"): break
		await act(g.shift._step())
		await frames(4)
	if await reach("speaker"):
		await frames(4)
		if "Hang up" in g.hud.hook.text or not "SPEAKER" in g.hud.prompt.text:
			fail("at the SPEAKER key stand '%s' and '%s'" % [g.hud.prompt.text,g.hud.hook.text])
	else: fail("cannot reach the SPEAKER key")
	if g.host._first(): fail("after the first call there still stand %s" % [g.host._first()])
	var page := {"screen":g.shift.screen}
	g.host.state(page)
	if page.screen.get_slice("\n",0).count(":")!=1: fail("seconds run on the terminal: "+page.screen.get_slice("\n",0))
func _until(so: Callable):
	var from := Time.get_ticks_msec()
	while not so.call() and Time.get_ticks_msec()-from<12000: await process_frame
func _damage(what: String):
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with(what) and ".hwh" in file:
			var broken := FileAccess.open("user://"+file,FileAccess.WRITE)
			broken.store_string("not a save")
func _waits(event: String) -> bool:
	var step: Array = g.shift._step()
	return step.size()>2 and str(step[2])==event

func _here() -> String: return "%s:%s at %s" % [night.state.list,night.state.step,night.state.place]
func _same(here: String, how: String):
	await frames(20)
	night = g.shift
	if not g.open_town or not g.in_game: fail(how+" does not load the night")
	elif _here()!=here: fail("%s brings %s and not %s" % [how,_here(),here])
	else: note(how+": "+_here())
