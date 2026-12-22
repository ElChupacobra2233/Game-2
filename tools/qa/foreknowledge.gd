extends "campaign_clock.gd"
## Run from game/ with godot --headless -s ../tools/qa/foreknowledge.gd
## An experienced operator knows the schedule and numbers. Leave red on
## its hook and play just the DISPATCH forecast to hear the knock. Check
## that earlier preparations still work with no action after the last ring.
## This is a 200 ms host rehearsal, not walking, rendering or a blind test.

var replays: Array[String] = []
var lifted_red := false
var ringing_seconds := 0.
var before_last := -1.
var covered_seconds := 0.
var last_bell := 0
var red_bells := 0

func next() -> void:
	var before := chronometer()
	var red: bool = game.shift.ringing == "red"
	var covered: bool = red and game.shift._ready_to_wait()
	# Tick the bell at the same cadence as dispatch. Count new players,
	# not device samples or perceived loudness on the accelerated route.
	game.sound._process(.20)
	var ringer = game.sound._ringer
	if red and is_instance_valid(ringer) and ringer.get_instance_id() != last_bell:
		last_bell = ringer.get_instance_id()
		red_bells += 1
	await super.next()
	if red:
		ringing_seconds += chronometer() - before
	if covered:
		covered_seconds += chronometer() - before
	lifted_red = lifted_red or game.items.receiver == "red" or game.shift.state.contact == "red"

func choose(id: String) -> void:
	if id.get_slice(":",0) in ["earlier","replay"]:
		replays.append(id)
	super.choose(id)

func opening() -> void:
	await until(game.shift.BUS)
	await phone("2174","bus_warn")
	await until(game.shift.MEDIC)
	await radio("154.3","fire_run")
	await until(game.shift.RELAY)
	game.use("photo")
	await rest(6.)
	game._panel_command("aim|orchard")
	check(game.shift.state.approach == "orchard","Identify the steps in the photograph")
	game._close()
	await radio("155.7","relay_police")

func respond(id: String) -> void:
	var desk = game.shift
	await until(desk.book[id].at)
	check(id in desk.state.active and id not in desk.state.read, "Forecast still unread on arrival " + id)
	await listen()
	match id:
		"release": await field("telemetry:2")
		"tower": await field("patch:5:3")
		"party": await field("patch:6:4")
		"sign": await field("patch:4:2")
		"carbon": await field("patch:6:5")
		"badge":
			await phone("0037")
			await radio("155.7","order:badge:read")
		"gravel": await phone("6550","order:gravel:high")
		"register":
			await examine("inquest")
		"self":
			game.use("crt")
			choose("replay:self")
			await listen()
			game._close()
			await rest(5.)
			check(knocks == 1 and warning_end > 0., "A replay can deliver the knock")
			game.use("door")
			choose("readback")
		"lights": game.use("breaker")
		"rescue": await field("patch:2:1")
		"hush": await field("patch:6:6")
		"copy": await field("patch:5:5")
		"slope": await field("telemetry:3")
		"roll": await phone("4170","order:roll:walk")
		"warning":
			await field("patch:1:3")
			game.use("breaker")
			before_last = desk.time
			check(desk.power and desk.state.patch[4] == 5 and desk.state.patch[5] == 6,
				"Both relief cords prepared with the siren live")
		"last":
			check(before_last >= 0. and before_last < desk.book.last.at, "Already prepared when the final ring starts")
		_:
			if id in ROUTE:
				var route: Array = ROUTE[id]
				await phone(route[0],"order:"+id+":"+route[1])
			else:
				check(false, "Unhandled case " + id)
	check(desk._solved(id), "Response in time for " + id)

func run() -> void:
	rehearsal = true
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-foreknowledge-" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.prefs.pace = false
	game._apply()
	game.begin({},true)
	game.set_process(false)
	game.sound.set_process(false)
	start = Time.get_ticks_msec()
	game.shift.effect.connect(effects)
	game.dialogue.started.connect(spoke)
	game.dialogue.heard.connect(completed)
	await opening()
	for id in game.shift.book:
		await respond(id)
	await until(game.shift.FINISH)
	while game.mode == "play":
		await next()
	var state: Dictionary = game.shift.state
	for result in [state.bus_result,state.medic_result,state.relay_result]:
		check(result == "saved", "Opening rescue")
	for id in game.shift.book:
		check(state.results.get(id) == "saved", "Stamped response " + id)
	check(state.records.size() == 29 and state.results.size() == 26, "All incidents stamped")
	check(not lifted_red and replays == ["replay:self"] and state.read.keys() == ["self"], "Only the dispatch tape")
	check(state.casualties == 0, "No casualties")
	check(red_bells > 0 and ringing_seconds > covered_seconds and covered_seconds > 0., "Sampled urgent and covered bells")
	check(game.shift.ending_id == "long_book" and game.mode == "ending", "Long Book from advance preparation")
	print("FOREKNOWLEDGE ", JSON.stringify({
		"lifted_red":lifted_red, "red_ringing_s":snappedf(ringing_seconds,.1),
		"covered_red_s":snappedf(covered_seconds,.1), "red_bells":red_bells,
		"forecast_replays":replays, "incidents":state.records.size(), "choices":state.choices.size(),
		"casualties":state.casualties, "ending":game.shift.ending_id, "cues":played,
		"last_action":game.shift._clock(before_last,true), "checks":checks, "failures":failures
	}))
	game.quitting = true
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures > 0))
