extends "../host/bot.gd"
## The faults that the hunt found in the truck, each tried in the whole game with real
## keys: the door, the goal at a crossing and in the drowned truck, saves, Reduce flashes.
##	DISPLAY=:60 godot --path game --resolution 640x360 --audio-driver Dummy -s ../tools/town/ride/faults.gd
func ride(way: String, flags: Array, aboard := []) -> void:
	g._title()
	await frames(10)
	g._command("night")
	if g.menu.active=="confirm": g._command("yes|night")
	night = g.shift
	await frames(10)
	g.dialogue.clear()
	for flag in ["bus_heard"]+flags: night.flag(flag)
	night.state.aboard = aboard
	night.works.saying.clear()
	night.state.list = ""
	night.ringing = ""
	g.town.land(way)
	await _until(func(): return not g.town.travelling and g.town.shade==0.)
	await frames(5)

func here(): return g.town.place

func gas(on: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = g.player.keys.forward; e.keycode = e.physical_keycode; e.pressed = on
	Input.parse_input_event(e)

## Hold W until done or so many seconds have gone by.
func hold(done: Callable, most := 60.) -> bool:
	gas(true)
	var t := 0.
	while t<most and not done.call():
		keep()
		await process_frame
		t += g.get_process_delta_time()
	gas(false)
	return t<most

func goal() -> String: return g.hud.with_keys(g.host.goal())

func want(text: String, what: String) -> void:
	if text in goal(): note("%s: %s" % [what,goal()])
	else: fail("%s: the goal is '%s'" % [what,goal()])

## How many of the looks at door and window answer.
func share() -> float:
	var all := 0; var hit := 0
	for left in range(30,121,10):
		for up in range(-45,16,10):
			g.player.face(deg_to_rad(left),deg_to_rad(up))
			await settle()
			all += 1
			if g.player.target=="door": hit += 1
	return float(hit)/all

func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	await ride("yard>ride",["school_called","school_pinned"])
	want("Hold","first drive")
	g.player.holds = false
	want("once","first drive without holding")
	g.player.holds = true
	here().drive.place("school",1,here().STOPS.school[1]-45.)
	here()._driven = 200.
	here().said.pedal = true
	if not await hold(func(): return here().drive.speed>4.): fail("she does not drive")
	gas(true); g.player.face(PI/2.,0.); await settle()
	if g.player.target=="door": fail("the wide door answers while she drives")
	g.player.face(0.,-.04)
	if not await hold(func(): return here().drive.halted=="school"): fail("she does not stop at the school")
	await frames(30)
	want("door","at the school")
	note("the door answers to %.0f %% of the looks" % (100.*await share()))
	g.player.face(PI/2.,0.); await settle()
	if g.player.target!="door": fail("the window does not answer")
	# Saved in the turnout: there again.
	var at: Vector3 = here().drive.at
	var data: Dictionary = JSON.parse_string(JSON.stringify(g.town.dump()))
	g.town.restore(data)
	await _until(func(): return not g.town.travelling)
	if here().drive.at.distance_to(at)>.05: fail("a save in the turnout stands %.2f m aside" % here().drive.at.distance_to(at))
	want("door","at the school, loaded")
	g.player.face(PI/2.,0.); await settle()
	await key(KEY_E)
	await _until(func(): return g.town.where=="school")
	note("E at the window leads to: "+g.town.where)

	# At the same stop, but so near that there was no way into the turnout any more.
	await ride("yard>ride",["school_called","school_pinned"])
	here().drive.place("school",1,here().STOPS.school[1]-6.)
	here()._driven = 200.
	here().said.pedal = true
	if not await hold(func(): return here().drive.halted=="school"): fail("she does not stop beside the turnout")
	if here().drive._pulled!="": fail("this was meant to be beside the turnout")
	await frames(20)
	want("door","beside the turnout")
	data = JSON.parse_string(JSON.stringify(g.town.dump()))
	g.town.restore(data)
	await _until(func(): return not g.town.travelling)
	want("door","beside the turnout, loaded")

	await ride("motel>ride",["school_called","school_done","motel_called","motel_done","house_called"],["ora"])
	want("under the lamp","from Fire 2")
	await hold(func(): return here()._asked>2.5)
	want("again to go straight on","at the crossing")
	want("Look left or right","at the crossing")
	g.player.holds = false
	here().drive._held_down = true
	note("the same without holding: "+goal())
	g.player.holds = true
	await frames(10)
	await hold(func(): return here().drive.speed>3.,8.)
	if here().drive.speed<2.: fail("a second push does not lead on")
	# The black right after a load, and the black of leaving.
	g.town.travelling = true
	if g.town.place.dump().drive.is_empty() or g.town.place.dump().came!="motel": fail("a save in the black after a load forgets the truck")
	g.player.cinematic = true
	if not g.town.place.dump().drive.is_empty(): fail("leaving the truck keeps its place")
	g.town.travelling = false; g.player.cinematic = false
	data = JSON.parse_string(JSON.stringify(g.town.dump()))
	g.town.restore(data)
	await _until(func(): return not g.town.travelling)
	want("under the lamp","after a load")

	await ride("yard>ride",["school_called","school_done","sol_in","lyle_in","motel_done","cells_done","kit_done","house_done","exchange_key","exchange_called"])
	here().drive.place("poles",1,here().STOPS.exchange[1]-40.)
	here()._driven = 300.
	await hold(func(): return here()._drowned>=0.)
	await frames(20)
	want("door","in the drowned truck")
	for calm in [false,true]:
		g.town.calm = calm
		var least := 1.
		for i in 100:
			here()._drowned = 4.05+i*.019
			least = minf(least,here()._lamps_left()/clampf((9.-here()._drowned)/3.,0.,1.))
		note("lamps in the water, Reduce flashes %s: down to %.2f" % [calm,least])
		if calm and least<.99: fail("they flicker all the same")
	# Not g._shut(): that waits for the sound and then ends the program itself, and quit() would come before it.
	g.queue_free()
	await preload("../qa/silent.gd").wait(self)
	print("FAULTS  "+("ok" if fails==0 else "NOT OK")+"  %d" % fails)
	quit(fails)
