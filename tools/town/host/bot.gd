extends SceneTree
## Plays the night in the real game: looks at the step the story is in and does
## with keys, feet and eyes what it waits for. Tells where a player would be stuck.
##
##	UNTIL=home		stops when this list of steps begins
##	PAD=1			with a controller, all but the number and the pin
##	ENDING=first HWH_FIRST_PART=1	the version that ends at the south door
##	ENDING=shut		what she does at the door: shut, open or out
##	LOSE=school,motel	makes three mistakes there, and whoever waits there is lost
##	DIE=motel,cells		dies there and has to come back to the desk
##	ENDING=lost DIE=school,motel,cells	the third time nobody picks up. Then back to the
##			truck from the last page, and on to the morning
##	SAVES=1			saves and loads at every step, and everything has to be the same
##	KEEPS=1			keeps a save of every step for shots.gd
##	HWH_PLAIN_PLACES=1	gray rooms with a box for each thing the story waits for
var g
var night
var log_ := []
var fails := 0
var seen_goal := ""
var until := "zz"
func _init(): run.call_deferred()
func note(t): print("%6.1f  " % (Time.get_ticks_msec()/1000.),t)
var _shots := 0
func fail(t):
	fails += 1
	print("FAIL    ",t)
func frames(n):
	for i in n: await process_frame
func secs(s):
	var t := Time.get_ticks_msec()+int(s*1000.)
	while Time.get_ticks_msec()<t: await process_frame
## The same on a controller.
const PAD := {KEY_E:JOY_BUTTON_A,KEY_F:JOY_BUTTON_Y,KEY_T:JOY_BUTTON_DPAD_UP,KEY_R:JOY_BUTTON_DPAD_LEFT,KEY_ESCAPE:JOY_BUTTON_B,
	KEY_TAB:JOY_BUTTON_BACK,KEY_SPACE:JOY_BUTTON_X}
var _pad := OS.get_environment("PAD")!=""
func button(index: int):
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = index
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)
func key(code: Key):
	if _pad and code==KEY_1:
		await button(JOY_BUTTON_DPAD_DOWN)
		await button(JOY_BUTTON_A)
		return
	if _pad and PAD.has(code):
		await button(PAD[code])
		return
	await press(code)
func press(code: Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
func aim(at: Vector3):
	var from: Vector3 = g.player.camera.global_position
	var d := at-from
	g.player.face(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
func find(id: String) -> Node3D:
	for node in g.world.find_children("*","CollisionObject3D",true,false):
		if node.get_meta("action","")==id and node.is_visible_in_tree(): return node
	return null
## Feet and eyes belong to the physics, and that may be slower than the pictures.
func settle():
	for i in 2: await physics_frame
	await frames(2)
## Stand somewhere from which the thing can be used, look at it, press E.
func reach(id: String) -> bool:
	if g.player.target==id: return true
	var node := find(id)
	if not node: return false
	var at := node.global_position
	for shape in node.find_children("*","CollisionShape3D",true,false): at = shape.global_position
	aim(at)
	await settle()
	if g.player.target==id: return true
	if g.player.seated:
		g.player.get_up()
		await secs(1.3)
	# Not from inside a cupboard: whoever is wedged in one has no floor under her, and a load pushes her out.
	for wedged in [false,true]:
		for radius in [.75,1.05,1.35]:
			for i in 12:
				var angle := TAU*i/12.
				var foot := Vector3(at.x+sin(angle)*radius,g.player.position.y,at.z+cos(angle)*radius)
				if not g.town.away() and foot.z>7.65: continue	# Behind the south door.
				if not g.player.can_stand(foot) if g.player.has_method("can_stand") else false: continue
				var before = g.player.position
				g.player.position = foot
				await settle()
				if g.player.position.distance_to(foot)>.15 or not wedged and not g.player.is_on_floor(): continue
				aim(at)
				await settle()
				if g.player.target==id: return true
				g.player.position = before
	return false
func use(id: String):
	if await reach(id): await key(KEY_E)
	# Whoever looks for the way out while standing in it has gone through it on foot.
	elif ">" in id and (g.town.travelling or g.town.way==id): note("on foot: "+id)
	else:
		fail("cannot reach %s from %.2v, %s" % [id,g.player.position,_why(id)])
		g.use(id)
	await frames(4)
func _why(id: String) -> String:
	if not find(id): return "it is not there"
	return "looking at '%s', %s%s" % [g.player.target,"sitting" if g.player.seated else "standing"," with a receiver" if g.items.receiver else ""]
func quiet(most := 60.):
	## Skip everything that is said.
	var t := 0.
	while (g.dialogue.busy() or night.busy() or night.jumping() or g.town.travelling) and t<most:
		keep()
		if g.dialogue.busy(): g.dialogue.skip()
		await process_frame
		t += g.get_process_delta_time()
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	until = OS.get_environment("UNTIL") if OS.get_environment("UNTIL")!="" else "zz"
	g._command("night")
	night = g.shift
	await secs(1.)
	await _night()
	if night.ending_id=="lost":
		await _lost_night()
		await _night()
	note("seconds each place took: "+str(g.town.took))
	if not _saved.is_empty(): note("saved and loaded at %d steps" % _saved.size())
	g._shut()
	await create_timer(2.).timeout
var _nights := 0
func _night():
	var stuck := 0
	var since := Time.get_ticks_msec()
	var last := ""
	while g.in_game and night.ending=="":
		night = g.shift	# After her death it is another one.
		keep()
		await quiet()
		if not g.in_game: break
		keep()
		var step: Array = night._step() if night.state.list!="" else []
		var here := "%s:%s" % [night.state.list,night.state.step]
		if g.host.goal()!=seen_goal:
			seen_goal = g.host.goal()
			note("GOAL    "+seen_goal)
		# Somebody who plays has patience. Only half a minute without any change is a fault.
		var now := "%s %s %s" % [night.state.hash(),g.host.goal(),night.ringing]
		if now!=last: since = Time.get_ticks_msec()
		last = now
		if _in_circles!="":
			stuck = 1
			fail(_in_circles)
			break
		# The real road home with nobody beside her is a silent minute.
		if Time.get_ticks_msec()-since>(90000 if g.town.where=="ride" else 30000):
			stuck = 1
			fail("nothing goes on at "+here)
			break
		if night.state.list==until: break
		if here==":0" or night.state.list=="": await _ask_them()
		if OS.get_environment("SAVES")!="": await save_and_load(here)
		note("%s %s   at %s  %s" % [here,str(step).left(110),night.state.place if night.state.place else "station",g.clock_text()])
		# She was cut off, by a load or because she hung up. They call again.
		if night.state.get("cut","")!="":
			if night.ringing!="": await use(night.ringing)
			else: await secs(.3)
			continue
		await act(step)
		await frames(6)
	_nights += 1
	for part in _parts: note(part)
	_parts.clear()
	_silences.sort_custom(func(a,b): return a[0]>b[0])
	for each in _silences.slice(0,8): note("%5.1f s without a word, a bell, a goal or an answer, up to %s" % each)
	var ended: String = night.ending
	# A lost night ends on a page as well, and with --fast it can stand there already.
	if g.menu.active=="part" and night.ending_id!="lost": ended = await _first_part()
	note("%s: list %s step %s place %s ending %s stuck %d fails %d" % ["end" if _nights==1 else "and then",night.state.list,night.state.step,night.state.place,ended,stuck,fails])
	note("lost: %s, deaths: %d, sheet: %s" % [night.state.lost,night.state.deaths,night.state.sheet.map(func(row): return row.id)])
	if night.ending!="":
		await secs(4.5)
		note("after the end: mode %s menu %s" % [g.mode,str(g.menu.actions.map(func(b): return b.get_meta("command","")))])
## The page after her last death. From there and from the title she can go back to the truck.
func _lost_night():
	if night.state.deaths!=3: fail("the night is lost after %d deaths" % night.state.deaths)
	if g.menu.active!="part": fail("no page after the lost night, but "+g.menu.active)
	await press(KEY_ESCAPE)
	await frames(6)
	var offers: Array = g.menu.actions.map(func(b): return b.get_meta("command",""))
	if g.menu.active!="title" or "night_back" not in offers or "night_continue" in offers: fail("the title after a lost night offers %s" % [offers])
	g._command("night_back")
	await secs(1.5)
	night = g.shift
	if not g.in_game or g.town.where!="ride" or night.state.deaths!=2 or g.host.goal()=="":
		fail("the way back leads to %s, deaths %d, goal '%s'" % [g.town.where,night.state.deaths,g.host.goal()])
	note("back nine minutes: %s, %s" % [g.host.goal(),g.clock_text()])
## The page at the end of the first part, back to the title, and once more from the save in
## front of the door.
func _first_part() -> String:
	note("the page stands there after %.1f s of black" % _black)
	if _black<3.8 or _black>5.: fail("the rain is alone for %.1f s" % _black)
	if g.in_game or g.town.shade>0. or g.town.travelling: fail("the night goes on behind the page")
	await secs(.5)
	if _pad: await button(JOY_BUTTON_A)
	else: await press(KEY_ENTER)
	await frames(6)
	if g.menu.active!="title": fail("the button does not lead to the title but to "+g.menu.active)
	var offers: Array = g.menu.actions.map(func(b): return b.get_meta("command",""))
	if not "night_continue" in offers or not "night" in offers: fail("the title offers %s" % [offers])
	g._command("night_continue")
	await secs(1.5)
	night = g.shift
	if not g.in_game or night.state.way!="station>yard" or g.host.goal()=="": fail("Continue does not lead back in front of the door")
	note("Continue: '%s' at %.2v" % [g.host.goal(),g.player.position])
	if _kept.is_empty() and g.player.position.z<5.: fail("Continue does not put her in front of the door")
	await quiet()
	await use("door")
	await secs(6.)
	if g.menu.active!="part": fail("the door does not lead to the page a second time")
	await key(KEY_ESCAPE)
	await frames(6)
	g._command("night")
	await frames(6)
	if g.menu.active=="confirm": g._command("yes|night")
	night = g.shift
	await _until(func(): return night.ringing=="beige")
	if not g.in_game or night.state.list!="handover" or not night.first_part: fail("no new night after the last page")
	note("a new night: list %s step %s, %s" % [night.state.list,night.state.step,g.host.goal()])
	return "first"
func _until(so: Callable):
	var from := Time.get_ticks_msec()
	while not so.call() and Time.get_ticks_msec()-from<12000: await process_frame
var _black := 0.
## How far the clock is after every list of steps, and how long nobody speaks,
## nothing rings and nothing is asked of her.
var _parts := []
var _part := ["",0,{}]
var _empty := 0.
var _silences := []
func _process(dt: float) -> bool:
	if g==null or night==null or not g.in_game: return false
	_black = 0. if g.town.shade<1. else _black+dt
	_told[night.state.get("voice","")] = true
	var list: String = night.state.get("list","")
	var here := "%s:%s@%s" % [list,night.state.step,night.state.place if night.state.place else "station"]
	if list!="": _part[2][night.state.step] = true
	if list!=_part[0]:
		if _part[0]!="": _parts.append("PART  %-10s %2d steps seen, clock %s" % [_part[0],_part[2].size(),g.clock_text()])
		_part = [list,0,{}]
	var empty: bool = night.ending=="" and not g.dialogue.busy() and night.ringing=="" and night.offered.is_empty() and g.host.goal()=="" and g.modal==""
	if empty: _empty += dt
	elif _empty>0.:
		if _empty>2.5: _silences.append([_empty,here])
		_empty = 0.
	return false

## KEEPS=1: a save at the beginning of every step, for shots.gd to photograph.
var _kept := []
func keep():
	if OS.get_environment("KEEPS")=="" or g.town.travelling: return
	var here := "%s:%s" % [night.state.list,night.state.step]
	var name_ := "%s@%s" % [here,night.state.place]
	if night.state.list=="": name_ += "/"+g.host.goal()
	for each in _kept:
		if each.name==name_: return
	var slot := "step%02d" % _kept.size()
	if not g._save(slot): return
	_kept.append({"slot":slot,"name":name_,"step":night._step() if night.state.list!="" else [],"goal":g.host.goal(),"at":g.town.where})
	FileAccess.open("user://steps.json",FileAccess.WRITE).store_string(JSON.stringify(_kept,"\t",false))

## SAVES=1: everything has to be the same after a load, at every step. Only an open call ends
## with a load: it rings again, or she dials once more. So every step is saved once.
var _saved := {}
## Every scene she has heard so far.
var _told := {}
const CALL := ["contact","cut","step","spoken"]
func save_and_load(here: String):
	var moment := "%s@%s %s" % [here,night.state.place,g.host.goal()]
	if g.town.travelling or _saved.has(moment) or night.ending!="": return	# Nobody can save once it ends.
	_saved[moment] = true
	var calling: bool = night._line()!="" or night.state.cut!="" or not night.works.talk.is_empty()
	# A silence of two seconds can be over before anybody has looked.
	var passing: bool = night.state.list!="" and night._step() and night._step()[0]=="wait"
	# Nor can the ten seconds after which she hears the telephone in the booth wait for the test.
	var silent: float = night.works.still
	var hears: bool = night.state.list=="out" and not night.state.overheard and silent>9.
	if hears: note("she is about to hear the booth: %.2f s of silence" % silent)
	var before := [night.state.duplicate(true),g.town.where,g.player.position,night.goal(),night.ringing]
	var told := _told.duplicate()
	if not g._save("manual"):
		fail("could not save at "+here)
		return
	await frames(3)
	g._load_slot("manual")
	night = g.shift
	await frames(8)
	for key_ in before[0]:
		if calling and key_ in CALL or passing and key_ in ["step","spoken","voice"]: continue
		if hears and key_=="overheard": continue
		# Somebody may have begun to speak since. But nobody says again what she has heard before.
		if key_=="voice" and not told.has(night.state.voice): continue
		if night.state.get(key_)!=before[0][key_] and key_ not in ["stood","water","seated","door_reply"]:
			fail("after a load at %s %s is %s and was %s (after %.2f s of silence)" % [here,key_,str(night.state.get(key_)).left(80),str(before[0][key_]).left(80),silent])
	if g.town.where!=before[1]: fail("after a load at %s she is at %s and was at %s" % [here,g.town.where,before[1]])
	# She may still be coming to a stop.
	if g.player.position.distance_to(before[2])>.1: fail("after a load at %s she stands %.2f m away" % [here,g.player.position.distance_to(before[2])])
	if not calling and not passing and not hears and night.goal()!=before[3]: fail("after a load at %s the goal is '%s' and was '%s'" % [here,night.goal(),before[3]])
## What a step is known by, however many stand before it: "use:speaker", "ring:cal_ten",
## "offer:which", "call:_knock".
func event_of(step: Array) -> String:
	if step.is_empty(): return ""
	match step[0]:
		"ask": return step[2].get_slice("|",0)
		"ring": return "ring:"+step[2]
		"offer": return "offer:"+",".join(step[1].keys())
	return "%s:%s" % [step[0],step[1] if step.size()>1 else ""]
## Whoever has been brought home says one sentence next door, when she asks.
var _asked := {}
func _ask_them():
	if g.town.away() or night.state.get("finale","")!="" or night.busy(): return
	for who: String in night.state.guests:
		if _asked.has(who): continue
		_asked[who] = true
		var mute: bool = night.mute(who)	# Owen, when somebody has come through his door with the axe.
		if g.player.seated:
			g.player.get_up()
			await secs(1.3)
		await use(who)
		# There is a breath before every line.
		for i in 30:
			if g.hud.caption_bg.visible: break
			await process_frame
		if mute:
			if night.has("room_"+who) or g.hud.caption_bg.visible: fail("%s speaks tonight" % who)
		elif not night.has("room_"+who): fail("%s is asked next door and says nothing" % who)
		elif not g.hud.caption_bg.visible: fail("nobody can read what %s says" % who)
		await quiet()
func act(step: Array):
	if night.offered:
		await key(KEY_1)
		return
	if step.is_empty():
		await town()
		return
	match step[0]:
		"ring": await answer(step[1])
		"ask": await wish(step[2])
		"call": await at_the_door(step[1])
		_: await secs(.4)

## ENDING=shut, open or out.
func at_the_door(what: String):
	var ending := OS.get_environment("ENDING") if OS.get_environment("ENDING")!="" else "shut"
	match what:
		"_knock":
			await _shines_on_the_pane()
			if ending=="shut": await turn_away()
			else: await use("bolt")
		"_opened":
			if ending=="open": await turn_away()
			else: await use("door")
			await secs(1.6)
		"_in_the_wall": await use("cord")
		_: await secs(.4)
## Somebody who plays goes up to the glass with a light in her hand and stands there. He has a
## word for it, and nothing is decided yet.
func _shines_on_the_pane():
	if g.player.seated:
		g.player.get_up()
		await secs(1.3)
	g.player.position = Vector3(.1,.005,5.6)
	g.player.face(PI,0.)
	if not g.player.torch.visible: await key(KEY_F)
	await _until(func(): return night.has("door_seen") or night.state.list!="door")
	if night.state.list!="door": fail("the last door has decided by itself")
	elif not night.has("door_seen"): fail("her light rests on the pane and nobody says a word")
	else: note("her light on the pane, and he says so")
	await quiet()
func turn_away():
	if g.player.seated:
		g.player.get_up()
		await secs(1.3)
	for z in [6.4,5.,3.]:
		g.player.position = Vector3(0,.005,z)
		g.player.face(0.,0.)
		await secs(.4)
func answer(line: String):
	# There is a breath between two calls.
	var from := Time.get_ticks_msec()
	while night.ringing!=line and Time.get_ticks_msec()-from<20000: await process_frame
	if g.town.away() and line in ["red","beige"]: await use(home_way())
	else: await use(line)
func home_way() -> String:
	for way in g.town.place.ways:
		if way.id.ends_with(">station"): return way.id
	return ""
func wish(event: String):
	var first := event.get_slice("|",0)
	var what := first.get_slice(":",1)
	match first.get_slice(":",0):
		"use": await use(what)
		"look":
			var node := find(what)
			for each in event.split("|"):
				if not node and each.begins_with("look:"):
					what = each.trim_prefix("look:")
					node = find(what)
			if not node:
				fail("nothing to look at called "+what)
				g.host.tell(first)
				return
			if g.player.seated and what in ["map","glass","door"]:
				g.player.get_up()
				await secs(1.3)
			aim(node.global_position)
			await secs(1.)
		"pin":
			g.use("map")
			await frames(5)
			if not g.documents.reading: g._panel_command("read")
			await frames(3)
			g._panel_command("pin|"+what)
			await frames(5)
			g._close()
		"dial":
			g.use("beige")
			await frames(3)
			for d in what: g._digit(d)
			g._digit("CALL")
		"did":
			match what:
				"torch": await key(KEY_F)
				"sit": g.player.take_seat()
				"turn_away":
					g.player.position = Vector3(0,.005,3.6)
					g.player.face(0.,0.)
					await secs(.5)
				_: await secs(1.)
		"help": await key(KEY_T)
		"there":
			if g.town.where=="": await use("door")
			else: await town()
		"home": await town()
		"place": await steps(what)
		"say": await key(KEY_1)
		_: await secs(1.)
## What a player does next in the place she is in. The place may know it (solve()), or
## tools/town/<place>/solve.gd beside its other tools: solve(place,night) -> Array. Both
## give lines for doing(), and [] when nothing is left to do there.
var _solvers := {}
func solution() -> Array:
	var where: String = g.town.where
	if not _solvers.has(where):
		var path: String = get_script().resource_path.get_base_dir().path_join("../%s/solve.gd" % where).simplify_path()
		_solvers[where] = load(path).new() if FileAccess.file_exists(path) and not g.town.plain_places else null
	if _solvers[where]: return _solvers[where].solve(g.town.place,night)
	for each: String in ["solve","open_steps"]:
		if g.town.place.has_method(each): return g.town.place.call(each)
	return []
## One line of it, in the words of tools/town/walk.sh as far as they go:
##	use ID     stand before the thing, look at it, press the key. ID alone is the same
##	look ID    let the eyes rest on it, or on a point X,Y,Z of the place
##	go X,Z     stand there, in metres of the place (X,Y,Z on another floor)
##	say ID     choose this answer, once it is on offer
##	press KEY  the key with this name, F for the light
##	wait S     seconds, or "wait quiet" until nobody speaks
func doing(line: String):
	var word := line.get_slice(" ",0)
	var rest := line.substr(word.length()).strip_edges()
	match word:
		"use": await use(rest)
		"look":
			if "," in rest:
				var to := rest.split_floats(",")
				aim(g.town.place.to_global(Vector3(to[0],to[1],to[2])))
				await secs(1.)
				return
			var node := find(rest)
			if not node:
				fail("nothing to look at called "+rest)
				return
			aim(node.global_position)
			await secs(1.)
		"go":
			var to := rest.split_floats(",")
			var from: Vector3 = g.town.place.here()
			g.player.position = g.town.place.to_global(Vector3(to[0],to[1] if to.size()>2 else from.y,to[-1]))
			await settle()
		"say":
			var answers: Array = night.offered.keys()
			if rest in answers: await key((KEY_1+answers.find(rest)) as Key)
			else: await secs(.3)
		"press": await key(OS.find_keycode_from_string(rest))
		"wait":
			if rest=="quiet": await quiet()
			else: await secs(rest.to_float())
		_:
			if rest=="": await use(word)
			else: fail("%s: nobody knows how to '%s'" % [g.town.where,line])
	await frames(4)
## In a gray room there is a box for each word. A real place may have its own way there.
func steps(word: String):
	if not g.town.place:
		await use("door")
		return
	var lines := solution()
	if lines: for line: String in lines: await doing(line)
	else: await use(word)
	await secs(.3)
## She is about to leave. Where she has been called to and it is not done, the bot would
## walk in and out for ever, and that says nothing against the place.
var _in_circles := ""
var _left := {}
func _may_leave():
	var where: String = g.town.where
	if not night.has(where+"_called") or night.has(where+"_done"): return
	_left[where] = _left.get(where,0)+1
	if not _solvers.get(where) and not g.town.place.has_method("solve") and not g.town.place.has_method("open_steps"):
		_in_circles = "%s has neither solve() nor tools/town/%s/solve.gd" % [where,where]
	elif _left[where]>3: _in_circles = "%s is left for the fourth time and is not done, goal '%s'" % [where,g.host.goal()]
## What goes wrong tonight, from LOSE and DIE.
var _loses := OS.get_environment("LOSE").split(",",false)
var _deaths := OS.get_environment("DIE").split(",",false)
const DEATH := {"school":"shock","motel":"fall","cells":"water","kit":"river","house":"shock","exchange":"valley"}
func _goes_wrong() -> bool:
	var there: String = g.town.where
	if not night.has(there+"_called") or night.has(there+"_done"): return false
	if there in _deaths:
		_deaths.remove_at(_deaths.find(there))
		await _dies(there)
		return true
	if there not in _loses: return false
	# As long as he is still saying what the last one has cost, the next one costs nothing.
	await _until(func(): return not night._warns())
	var before: int = night.slips(there)
	note("a mistake in %s, clock %s, '%s'" % [there,g.clock_text(),g.host.goal().replace("\n"," / ")])
	var lines := _other_way("wrong")
	if lines:
		for line: String in lines: await doing(line)
		await _until(func(): return night.slips(there)!=before)
	elif find("wrong"): await use("wrong")
	else: night.slip()
	if night.slips(there)!=before+1: fail("a mistake in %s does not count" % there)
	return true
## tools/town/<place>/solve.gd can say how something goes wrong there, too: wrong(place, night) is
## one mistake, deadly(place, night) is everything up to her death. Lines as in solve().
func _other_way(what: String) -> Array:
	solution()
	var solver = _solvers.get(g.town.where)
	return solver.call(what,g.town.place,night) if solver and solver.has_method(what) else []
func _dies(there: String):
	var old = g.shift
	var before: Dictionary = night.state.duplicate(true)
	note("she dies in %s, clock %s" % [there,g.clock_text()])
	var lines := _other_way("deadly")
	if lines:
		for line: String in lines:
			if old.state.deaths==before.deaths: await doing(line)
		await _until(func(): return old.state.deaths!=before.deaths)
	elif find("deadly"): await use("deadly")
	else: night.die(DEATH[there])
	if old.state.deaths!=before.deaths+1: fail("her death in %s does not count" % there)
	if g.town.shade<1.: fail("she dies and still sees the room")
	if old.state.deaths==3: return
	await _until(func(): return g.shift!=old)
	night = g.shift
	await frames(3)
	if g.shift==old or g.town.where!="" or not g.player.seated or g.items.receiver!="red" or g.town.shade<1.:
		fail("after her death she is at '%s', seated %s, receiver '%s', shade %.1f" % [g.town.where,g.player.seated,g.items.receiver,g.town.shade])
	for each in ["sheet","lost","guests"]:
		if night.state[each]!=before[each]: fail("after her death %s is %s and was %s" % [each,night.state[each],before[each]])
	if night.has(there+"_done"): fail("%s is done after her death" % there)
	note("she hears herself, clock %s, %s" % [g.clock_text(),g.hud.caption_text.text if "caption_text" in g.hud else ""])
	await _until(func(): return g.dialogue.busy())
	if not g.dialogue.busy(): fail("nobody speaks on the red phone after her death")
	await quiet()
	await _until(func(): return g.town.shade<=0.)
	if g.town.shade>0. or g.player.cinematic: fail("the desk stays dark after her death")
func town():
	if g.town.away():
		if await _goes_wrong(): return
		var place = g.town.place
		var lines := solution()
		if lines:
			for line: String in lines: await doing(line)
			return
		_may_leave()
		if _in_circles!="": return
		var want := "station"
		if g.town.where=="ride":
			var waiting: Array = night._open_calls()
			if waiting and not night.full(): want = waiting[0]
		elif g.town.where=="yard" and night._open_calls() and not night.full():
			want = "ride"
			if "motel" in night._open_calls() and not night.has("bottle_full"):
				await use("bottle_full")
				return
		elif g.town.where!="yard" and g.town.where!="poles": want = "ride"
		for way in place.ways:
			if way.id.get_slice(">",1).get_slice(":",0)==want:
				await use(way.id)
				await secs(1.4)
				return
		for way in place.ways:
			await use(way.id)
			await secs(1.4)
			return
	elif night._unpinned(): await wish("pin:"+night.PLACES[night._unpinned()[0]].area.get_slice("|",0))
	elif night.state.way!="" and (night._open_calls() or night.state.queue.is_empty()):
		await use("door")
		await secs(1.4)
	elif night.state.queue:
		if g.player.seated:
			g.player.get_up()
			await secs(1.2)
		if g.host._keys().front()!="seat": fail("'%s', and no key for it stands there" % g.host.goal())
		await use("chair")
		await secs(2.2)
	else: await secs(1.)
