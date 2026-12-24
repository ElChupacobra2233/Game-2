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
	if g.hud.shown_task!="Answer the phone.": fail("nobody says it, and the first goal does not stand there at once: '%s'" % g.hud.shown_task)
	await _first_keys()
	await _receiver()
	await _his_orders()
	for i in 12:
		await quiet()
		if _waits("pin:Cider"): break
		await act(night._step())
		await frames(6)
	await quiet()
	await _over_the_map()
	await _in_the_dark()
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
## What he asks for stands there as soon as he has said it, and not twice at the same moment.
func _his_orders():
	if g.host.word("sheet")!="Write the date": fail("at the empty sheet stands '%s'" % g.host.word("sheet"))
	await use("speaker")
	var from := Time.get_ticks_msec()
	while not _waits("use:sheet") and Time.get_ticks_msec()-from<20000:
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
	await frames(8)
	if not g.dialogue.busy(): fail("he says nothing about the sheet")
	if g.hud.shown_task!="": fail("he is still saying it, and there it stands already: '%s'" % g.hud.shown_task)
	await quiet()
	await frames(4)
	if not g.hud.shown_task.begins_with("Write the date"): fail("he has said it, and there stands '%s'" % g.hud.shown_task)
	await use("sheet")
	await frames(4)
	if g.host.word("sheet")!="Night sheet": fail("at the sheet with a date stands '%s'" % g.host.word("sheet"))
	while not _waits("look:map|use:map") and Time.get_ticks_msec()-from<60000:
		if g.dialogue.busy(): g.dialogue.skip()
		elif not night.jumping(): await act(night._step())
		await process_frame
	# Nobody waits longer than five seconds for it.
	await frames(4)
	if not g.dialogue.busy() or g.hud.shown_task!="": fail("while he speaks of the map there stands '%s'" % g.hud.shown_task)
	g.host._holds = .05
	await secs(.2)
	if g.dialogue.busy() and g.hud.shown_task=="": fail("five seconds are over, and the goal still waits for him")
	# Who walks about without getting anything done is told again as well.
	await quiet()
	g.host._rest = 19.7
	g.host.asked = 0.
	await hold(KEY_W,.6)
	if g.host.asked<=0.: fail("she walks about for twenty seconds, and the goal does not come forward")
	g.host._rest = 19.7
	g.host.asked = 0.
	g.use("directory")
	await secs(.6)
	if g.host.asked>0. or g.host._rest>19.8: fail("over an open book the time runs on")
	g._close()
	await frames(4)
## The errand with the lights out: one hand takes both things, then it is dark but for the
## lamp on the desk, and the yellow coat has its say, once.
func _in_the_dark():
	if not g._save("spare"): fail("no save before the errand in the dark")
	var steps_: Array = night._steps("handover")
	for i in steps_.size():
		if steps_[i][0]=="ask" and "use:flashlight" in steps_[i][2]: night.state.step = i
	night.flag("bus_saved")
	night.state.box = "ringing"
	night._begin()
	await quiet()
	for id: String in ["flashlight","handset"]:
		if g.host.word(id)!="Flashlight and radio": fail("at %s stands '%s'" % [id,g.host.word(id)])
	await use("handset")
	await frames(6)
	if not night.state.torch or not night.state.radio: fail("one hand does not take both")
	if _hangs("flashlight") or _hangs("handset"): fail("one of the two still hangs on the wall")
	await _dark("after she has taken both")
	if not g._save("dark"): fail("no save in the dark")
	g._load_slot("dark","town")
	night = g.shift
	await frames(20)
	await _dark("after a load")
	await quiet()
	await key(KEY_F)
	# In the first part he sends her nowhere before the lights are back.
	if night.first_part:
		g._load_slot("spare","town")
		night = g.shift
		await frames(20)
		if not night.power or not g.station._line: fail("the lights are still out after a load of an older save")
		return
	var from := Time.get_ticks_msec()
	while not _waits("there:yard") and Time.get_ticks_msec()-from<40000:
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
	# The key for asking him stands there until she has done it once. She walks past the coat
	# while he is still telling her the way.
	await quiet()
	await frames(3)
	if not "help" in g.host._keys(): fail("in the dark hall no key stands there for asking him")
	await key(KEY_T)
	await frames(2)
	if g.host._teaches_help(): fail("she has asked him, and is still told how")
	g.player.position = Vector3(.1,.005,4.8)
	g.player.face(PI,0.)
	await hold(KEY_W,.9)
	if not "intro_hall" in str(g.dialogue.current.get("id","")): fail("he does not send her down the hall")
	g.dialogue.skip()
	await _until(func(): return not g.dialogue.queue.is_empty() or "intro_coat" in str(g.dialogue.current.get("id","")))
	await secs(.3)
	if not "intro_coat" in str(g.dialogue.current.get("id","")): fail("she has passed the yellow coat, and he says '%s'" % g.dialogue.current.get("text",""))
	await quiet()
	for times in 2:
		g.player.position = Vector3(.1,.005,4.8)
		await hold(KEY_W,.8)
		await secs(.3)
		if g.dialogue.busy(): fail("the yellow coat has its say again")
	# The light alone is enough, for whoever looks at it from the other end of the hall.
	night.state.seen.erase("coat")
	g.player.position = Vector3(.55,.005,4.6)
	await settle()
	aim(g.host._shape("coat").global_position)
	await secs(1.)
	if not "intro_coat" in str(g.dialogue.current.get("id","")): fail("her light rests on the yellow coat, and he says nothing")
	await quiet()
	g._load_slot("spare","town")
	night = g.shift
	await frames(20)
	if not night.power or not g.station._line: fail("the lights are still out after a load of an older save")
func _dark(when: String):
	await frames(4)
	if night.power: fail("the mains are on "+when)
	if g.station._line: fail("the lights are on "+when)
	if not g.desk._lamp or not g.station._task_lamp: fail("the lamp on the desk is out "+when)
	if g.desk._spinning: fail("the fan turns "+when)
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
	await _over_the_desk_map()
	await _small_things()
## Three answers on the phone, for whoever plays with a controller: A lights one and
## takes it, the cross goes down the list, and up is still the way to ask him.
var _by_pad := false
func _with_a_controller():
	_by_pad = true
	var last := ""
	for row in g.items.log:
		if row.who!="Sound": last = row.words
	if not g.hud.caption_bg.visible or g.hud.speech.text!=last: fail("the answers stand there, and the question '%s' is gone" % last)
	await button(JOY_BUTTON_A)
	if g.items.receiver!="beige": fail("A hangs up while he waits for an answer")
	if g.host.picked!=0: fail("A lights answer %d first" % g.host.picked)
	await button(JOY_BUTTON_DPAD_DOWN)
	if g.host.picked!=1: fail("down lights answer %d" % g.host.picked)
	await secs(5.6)
	if g.host.picked!=1: fail("the lit answer goes out by itself")
	if g.hud.prompt_bg.visible: fail("while an answer is lit there also stands '%s'" % g.hud.prompt.text)
	await button(JOY_BUTTON_DPAD_UP)
	if g.shift.offered and g.host.picked!=1: fail("asking him moves the lit answer to %d" % g.host.picked)
	await quiet()
	await button(JOY_BUTTON_A)
	if g.shift.offered: fail("A does not take the lit answer")
	await frames(4)
	if g.hud.caption_bg.visible and g.hud.speech.text==last: fail("she has answered, and the question still stands there")
	await mouse(MOUSE_BUTTON_MIDDLE,0.)
## The buttons that stand beside the goal do the same over the map on the desk.
func _over_the_desk_map():
	g.host._call_him()
	await frames(4)
	g.use("atlas")
	await secs(1.2)
	if g.modal!="atlas": fail("the map on the desk does not open")
	var line: Dictionary = g.dialogue.current.duplicate()
	if line.is_empty(): fail("he says nothing about the call to Bus 7")
	await key(KEY_SPACE)
	await frames(3)
	if g.modal!="atlas" or g.documents.active!="": fail("the key that skips his line opens the map on the wall")
	if g.dialogue.current==line: fail("over the map on the desk his line cannot be skipped")
	await quiet()
	await button(JOY_BUTTON_DPAD_LEFT)
	await frames(3)
	if g.shift.replaying=="": fail("left on the cross does not play the call again over the map on the desk")
	var room := {}
	g.host.state(room)
	if not room.get("kit_playing",false) or g.host.word("tape")=="": fail("the deck stands still while the call plays again")
	g.shift.replay()
	g.host.asked = 0.
	await key(KEY_TAB)
	if g.host.asked<=0.: fail("Tab does not bring the goal forward over the map on the desk")
	await quiet()
	# Two answers are on offer while she bends over it with a controller in her hands.
	g.shift.offered = {"one":"One.","two":"Two."}
	await frames(2)
	await button(JOY_BUTTON_DPAD_DOWN)
	if g.host.picked!=0: fail("over the map on the desk the cross lights answer %d" % g.host.picked)
	await button(JOY_BUTTON_A)
	if g.host.picked!=-1: fail("over the map on the desk A does not take the lit answer")
	if g.modal!="atlas" or g.items.markers.size()!=1: fail("over the map on the desk A does more than answer")
	g.shift.offered = {}
	await key(KEY_ESCAPE)
	await secs(.6)
func _small_things():
	if g.host.pins()!=["Cider"]: fail("one pin stands in Cider Bridge, and the night hears of %s" % [g.host.pins()])
	# A line goes dead, and B comes a moment too late for it.
	g.items.receiver = "red"
	g.host._dropped()
	await button(JOY_BUTTON_B)
	if g.mode!="play": fail("B just after the end of a call opens the menu")
	await secs(.7)
	await button(JOY_BUTTON_B)
	if g.mode!="pause": fail("B does not open the menu any more")
	g._resume()
	await frames(6)
	# From the wrong side of the desk she is told where the chair is.
	g.player.position = Vector3(-.2,.005,-1.5)
	await settle()
	g.hud.message("")
	g.host.use("chair")
	await frames(2)
	if g.player.seated or not "behind the desk" in g.hud.alert.text: fail("from the wrong side of the desk the chair does nothing: '%s'" % g.hud.alert.text)
	# At the wheel nobody is told how to walk.
	var known: Dictionary = g.items.get("known",{})
	var stood := [g.town.where,g.town.place]
	g.items.known = {}
	g.town.where = "ride"
	g.town.place = Wheel.new()
	var first: Array = g.host._first()
	g.town.place.free()
	g.town.where = stood[0]
	g.town.place = stood[1]
	g.items.known = known
	if first!=["look"]: fail("the first keys in the truck are %s" % [first])
	# "Hold buttons down" is off: once to drive, once more to stop.
	g.player.holds = false
	var drove := []
	for y: float in [0.,-1.,-1.,0.,0.,-1.,-1.,0.,-1.,0.,1.,0.]: drove.append(g.town._latched(Vector2(.2,y)).y)
	g.player.holds = g.prefs.hold
	if drove!=[0.,-1.,-1.,-1.,-1.,0.,0.,0.,-1.,-1.,1.,0.]: fail("the gas that stays down goes "+str(drove))
	# Kit has lost his name. His words are still words, and captions are off.
	var captions: bool = g.prefs.subtitles
	g.prefs.subtitles = false
	var kept: String = night.state.voice_name
	night.state.voice_name = ""
	g.dialogue.current = {"id":"t_kit_last_0","speaker":"Voice","text":"Words."}
	g.dialogue.refresh_caption()
	if g.hud.speech.text!="" and g.hud.caption_bg.visible: fail("captions are off, and there stands '%s'" % g.hud.speech.text)
	g.dialogue.current = {"id":"x","speaker":"","text":"[ A knock. ]"}
	g.dialogue.refresh_caption()
	if not "knock" in g.hud.speech.text: fail("captions are off, and the sounds have gone with them")
	g.dialogue.clear()
	night.state.voice_name = kept
	g.prefs.subtitles = captions
class Wheel extends "res://town/place.gd":
	func drives() -> bool: return true
## True when the picture came closer meanwhile.
func mouse(which: int, seconds: float) -> bool:
	var near := false
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = which
		e.pressed = down
		e.position = Vector2(640,360)
		Input.parse_input_event(e)
		if down: await secs(seconds)
		near = near or g.player.zoom
		await process_frame
	return near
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
	# The right button looks closer, as everywhere, and he is still there.
	var near := await mouse(MOUSE_BUTTON_RIGHT,.5)
	if g.items.receiver!="beige": fail("the right mouse button hangs up on him")
	if not near: fail("with the receiver at her ear the right mouse button does not look closer")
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
		if g.shift.offered and not _by_pad:
			await _answer_on_the_hook()
			await _with_a_controller()
		else: await act(g.shift._step())
		await frames(4)
	if await reach("speaker"):
		await frames(4)
		if "Hang up" in g.hud.hook.text or not "Speaker key" in g.hud.prompt.text:
			fail("at the SPEAKER key stand '%s' and '%s'" % [g.hud.prompt.text,g.hud.hook.text])
	else: fail("cannot reach the SPEAKER key")
	if g.host._first(): fail("after the first call there still stand %s" % [g.host._first()])
	if g.host.word("tape")!="": fail("the tape deck has a name before there is anything on it")
	var page := {"screen":g.shift.screen}
	g.host.state(page)
	if page.screen.get_slice("\n",0).count(":")!=1: fail("seconds run on the terminal: "+page.screen.get_slice("\n",0))
var _slow := 0	# Milliseconds that every frame takes longer.
func _process(dt: float) -> bool:
	if _slow: OS.delay_msec(_slow)
	return super(dt)
## He waits for an answer, and the receiver lies on the hook again: after a load, or because
## she hangs up on him. He calls once more, and no answer stands there until she lifts it.
func _answer_on_the_hook():
	var said: Array = g.shift.offered.keys()
	if not g._save("answer"): fail("no save while he waits for an answer")
	for how: String in ["a load","hanging up","a load on a slow machine"]:
		_slow = 400 if "slow" in how else 0
		if "load" in how: g._load_slot("answer","town")
		else: await key(KEY_ESCAPE)
		night = g.shift
		var from := Time.get_ticks_msec()
		var stood := false
		while night.state.cut=="" and Time.get_ticks_msec()-from<2000: await process_frame
		while night.state.cut!="" and Time.get_ticks_msec()-from<20000:
			stood = stood or not g.host.answers().is_empty()
			if night.ringing=="beige":
				if g.hud.shown_task!="Answer the phone.": fail("he rings after %s, and there stands '%s'" % [how,g.hud.shown_task])
				await use("beige")
				await frames(4)
			await process_frame
		if stood: fail("the answers stand there after %s, and he rings" % how)
		if g.items.receiver!="beige" or g.shift.offered.keys()!=said: fail("after %s she holds '%s' and may say %s" % [how,g.items.receiver,g.shift.offered.keys()])
		else: note("after %s he rings, and then asks the same again" % how)
		await secs(.5)
	_slow = 0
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
## Its body stays where it is. What her hand can still find there is what counts.
func _hangs(id: String) -> bool:
	var body := find(id)
	return body!=null and body.collision_layer!=0 and body.find_children("*","CollisionShape3D",true,false).any(func(shape): return not shape.disabled)
