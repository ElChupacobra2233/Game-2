extends SceneTree
## The engine of the new night without the station: one thing at a time, then the
## sample night played as badly as possible, then the real night to its three endings,
## with a load after every event.
##	godot --headless --path game -s ../tools/town/test_story.gd
##	... -- short		without the whole nights
## Ends with 1 when something is wrong, also when a script has reported an error.

const STEP := .1
const Rooms := preload("res://town/blank/plain.gd")
const HOST := ["main.gd","dialogue.gd","front.gd","town/host.gd","town/town.gd","town/place.gd"]
const WORDS := {
	"a":["speaker",["Voice","One."],["Voice","Two."]],
	"b":["speaker",["Voice","Three."]],
	"call":["phone",["Cal","Hello."],["Cal","Goodbye."]],
	"red":["red",["","[Water.]","drip"],["You","No."]],
	"room":["local",["Dell","In here."],["Dell","It's in the wall."]],
	"h1":["speaker",["Voice","What do you see?"]],
	"h2":["speaker",["Voice","Over there."]],
	"h3":["speaker",["Voice","The box."]],
	"blank_hint_1":["radio",["Voice","What does a lamp need?"]]
}

## Whatever goes wrong in a script counts, unless it is expected.
class Ear extends Logger:
	var wrong := []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, traces: Array[ScriptBacktrace]) -> void:
		if kind==ERROR_TYPE_WARNING: return
		var at := "%s:%d" % [file,line]
		for trace in traces:
			for i in trace.get_frame_count():
				if "story" in trace.get_frame_file(i) and "test" not in trace.get_frame_file(i):
					at = "%s:%d" % [trace.get_frame_file(i),trace.get_frame_line(i)]
					break
		wrong.append("%s (%s)" % [rationale if rationale else code,at])

## No story, only ears.
class Bare extends "res://town/story.gd":
	var events := []
	var aim := "Do it."
	var ways := ["h1","h2","h3"]
	var likes_speaker := false
	func lines() -> Dictionary:
		var book := {}
		for scene in WORDS:
			book[scene] = []
			for row in WORDS[scene].slice(1):
				book[scene].append({"id":"x_%s_%d" % [scene,book[scene].size()],"channel":WORDS[scene][0],"speaker":row[0],"text":row[1],"cue":row[2] if row.size()>2 else ""})
		return book
	func goal() -> String: return aim
	func hints() -> Array: return ways
	func on(event: String) -> void:
		events.append(event)
		if event=="use:speaker" and likes_speaker: flag("loud")

## Both nights tell the desk what they hear and say.
class Trial extends "res://town/sample_night.gd":
	func on(event: String) -> void:
		host.events.append(event)
		super(event)
	func say(scene: String) -> void:
		if scene!="" and not _speaks(works.saying,scene): host.asked.append(scene)
		super(scene)

class Real extends "res://town/night.gd":
	func on(event: String) -> void:
		host.events.append(event)
		super(event)
	func say(scene: String) -> void:
		if scene!="" and not _speaks(works.saying,scene): host.asked.append(scene)
		super(scene)

## What the station does for a night: it speaks, lays the receiver down, saves. In the
## place called blank it is the place as well.
class Desk:
	const WORD := .15	# Seconds for a line, so that a night does not take all evening.
	var night
	var receiver := ""
	var stuck := []	# The areas under the pins in the map.
	var queue := []	# The first one is being spoken.
	var left := 0.
	var past := {}
	var asked := []
	var events := []
	var done := []
	var effects := {}
	var dropped := 0
	var marked := PackedByteArray()
	var first_part := true	# What the program is. True leaves it to the night.
	var town: get = _town

	func _init(story) -> void: sit(story)
	func sit(story) -> void:
		night = story
		night.host = self
		night.line.connect(_line)
		night.hush.connect(_hush)
		night.dropped.connect(_dropped)
		night.effect.connect(_effect)
		night.checkpoint.connect(_mark)
	func leave() -> void: night.host = null
	func _town(): return self if night.state.place=="blank" else null
	func speaking() -> bool: return not queue.is_empty()
	func heard(scene: String) -> void: done.append(scene)
	func remember(key: String, value: Variant) -> void: past[key] = value
	func recall(key: String) -> Variant: return past.get(key)
	func _line(id: String, speaker: String, text: String) -> void: queue.append({"id":id,"speaker":speaker,"text":text})
	func _effect(id: String) -> void:
		effects[id] = int(effects.get(id,0))+1
		if id!="pin": return
		stuck.pop_back()
		stuck.append(night.taken)
	func _mark() -> void: marked = save()
	func _hush(scenes: Array) -> void:
		var gone := []
		for scene in scenes: gone += night.takes(scene)
		queue = queue.filter(func(row: Dictionary) -> bool: return row.id not in gone)
	func _dropped() -> void:
		dropped += 1
		receiver = ""
		night.act("hangup")
	func pins() -> Array: return stuck.duplicate()
	func save() -> PackedByteArray: return var_to_bytes({"shift":night.dump(),"queue":queue,"stuck":stuck})
	## Everything is thrown away and comes back out of the bytes.
	func fetch(bytes: PackedByteArray) -> void:
		var data: Dictionary = bytes_to_var(bytes)
		var kind: GDScript = night.get_script()
		leave()
		sit(kind.new())
		night.restore(data.shift)
		receiver = ""
		queue = night.restored_speech(data.queue,[])
		stuck = data.stuck
		night.act("begin")
	func tick(dt: float) -> void:
		night.tick(dt)
		if queue.is_empty(): return
		if not queue[0].has("logged"):
			queue[0].logged = true
			left = WORD
		left -= dt
		if left<=0.: skip()
	func skip() -> void:
		if queue: night.finish_take(queue.pop_front().id)
	func pass_by(seconds: float) -> void:
		for i in roundi(seconds/STEP): tick(STEP)
	func do(what: String) -> void:
		match what.get_slice(":",0):
			"": pass
			"load": fetch(save())
			"skip": skip()
			"wait": pass_by(float(what.get_slice(":",1)))
			"replay": night.replay()
			"red","beige":
				receiver = what
				# A silent beige one is only good for dialling.
				if what=="red" or night.ringing=="beige": night.act(what)
			"dial":
				receiver = "beige"
				night.act(what)
			"hangup":
				receiver = ""
				night.act(what)
			"there","home":
				# Nobody arrives where she already is.
				if night.state.place==(what.get_slice(":",1) if ":" in what else ""): return
				if receiver: do("hangup")
				night.act(what)
			"pin":
				# The second time it is lifted, and the host names the one that was set last.
				var area := what.get_slice(":",1)
				if area in stuck: stuck.erase(area)
				else: stuck.append(area)
				night.act("pin:"+(stuck.back() if stuck else "none"))
			"job":
				var place := what.get_slice(":",1)
				night.clack(6)
				night.flag(place+"_done")
				for who in night.PLACES[place].who: night.board(who)
			_:
				if not (night.state.place=="blank" and use(what)): night.act(what)
		if night.hands_free and receiver=="beige": receiver = ""
	func goal() -> String: return "" if night.has("blank_done") else "Put the light on."
	func hints() -> Array: return ["blank_hint_1","blank_hint_2","blank_hint_3"]
	func use(id: String) -> bool:
		if id=="fuse" and not night.has("blank_fuse"):
			night.flag("blank_fuse")
			night.tell("fuse")
		elif id=="fusebox" and not night.has("blank_done"):
			if not night.has("blank_fuse"): night.say("blank_empty")
			else:
				night.job("blank","done")
				night.tell("done")
		return id in ["fuse","fusebox"]

var _ear := Ear.new()
var _checks := 0
var _failures := 0
var _runs := 0
var _loads := 0

func _initialize() -> void:
	OS.add_logger(_ear)
	_names()
	_voices()
	_receivers()
	_clocks()
	_morning()
	_silence()
	_answers()
	_help()
	_recorder()
	_after_red()
	_paper()
	_river()
	_faults()
	_pipe()
	_forgotten()
	_truck()
	_last_booth()
	_dawn()
	_marks()
	_way_out()
	_quick()
	_ways()
	_silences()
	_asked_for()
	_numbers()
	_outside()
	_early_pins()
	_mistakes()
	_too_late()
	_dies()
	_bridge()
	_window()
	_dark()
	_first_part()
	_left_behind()
	_comes_home()
	_other_tapes()
	_the_knock()
	_same_steps()
	_with_the_knife()
	_with_the_axe()
	_old_saves()
	_too_quick()
	_from_the_first_part()
	_keeps_the_rescue()
	_the_bridge_again()
	_shifted()
	if "short" not in OS.get_cmdline_user_args():
		_trial()
		_real()
	for text in _ear.wrong: _fail("a script reports: "+text)
	print("Engine of the night • %d checks • %d nights with %d loads • %d failures" % [_checks,_runs,_loads,_failures])
	OS.remove_logger(_ear)
	quit(1 if _failures else 0)

func _fail(label: String) -> void:
	_failures += 1
	if _failures<=30: printerr("FAIL  "+label)

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok: _fail(label)

func _same(found: Variant, wanted: Variant, label: String) -> void:
	_check(found==wanted,"%s: %s instead of %s" % [label,found,wanted])

## A desk with nothing going on.
func _desk() -> Desk:
	var desk := Desk.new(Bare.new())
	desk.night.act("begin")
	desk.night.events.clear()
	return desk

func _take(desk: Desk) -> Array:
	var out: Array = desk.night.events.filter(func(event: String) -> bool: return not event.begins_with("still:"))
	desk.night.events.clear()
	return out

# One thing at a time. ---------------------------------------------------------

## Whatever the host asks a night for has to be there.
func _names() -> void:
	var night := Bare.new()
	var pattern := RegEx.create_from_string("\\b(?:shift|night)\\.([A-Za-z_]+)")
	for file in HOST:
		if not FileAccess.file_exists("res://"+file): continue
		for found in pattern.search_all(FileAccess.get_file_as_string("res://"+file)):
			var name := found.get_string(1)
			if name=="gd": continue
			_check(name in night or night.has_method(name) or night.has_signal(name),"%s asks for %s" % [file,name])

func _voices() -> void:
	var desk := _desk()
	var night = desk.night
	night.say("a")
	night.say("a")
	night.say("b")
	desk.pass_by(2.)
	_same(_take(desk),["heard:a","heard:b"],"one after the other, each heard once")
	night.say("a")
	desk.tick(STEP)
	desk.skip()
	desk.skip()
	_same(_take(desk),["heard:a"],"skipped is heard")
	night.say("a")
	night.say("b")
	night.quiet()
	_same([_take(desk),desk.queue.size(),night.busy()],[["heard:a","heard:b"],0,false],"broken off is heard")
	night.say("a")
	desk.tick(STEP)
	desk.skip()
	desk.do("load")
	_same(desk.queue.map(func(row): return row.text),["Two."],"a load goes on with the line that broke off")
	desk.pass_by(1.)
	_same(_take(desk),["heard:a"],"and is heard once")
	night = desk.night
	night.say("a")
	desk.queue.clear()
	desk.pass_by(2.)
	_same(_take(desk),["heard:a"],"what the host has lost is said again")
	_same([night.takes("red"),night.cue_of("x_red_0"),night.cue_of("x_red_1"),night.channel_of("x_red_0")],[["x_red_0","x_red_1"],"drip","","red"],"names, sounds and channels")
	desk.leave()

func _receivers() -> void:
	var desk := _desk()
	var night = desk.night
	night.ring("beige","call")
	night.ring("beige","call")
	night.ring("red","red")
	desk.pass_by(1.)
	_same(night.ringing,"red","the red one goes first")
	night.say("a")
	desk.do("red")
	_same(_take(desk),["heard:a","use:red"],"whoever spoke is cut off by the call")
	night.say("red")
	desk.tick(STEP)
	desk.do("hangup")
	_same([_take(desk),desk.queue.size()],[["hangup"],0],"hanging up is not hearing")
	night.ring("red","again")
	desk.pass_by(1.5)
	_check(night.ringing!="red","somebody tries again only after a while")
	desk.pass_by(1.5)
	_same(night.ringing,"red","but he does")
	desk.do("load")
	night = desk.night
	desk.pass_by(1.)
	_same(night.ringing,"red","a load lets it ring on")
	desk.do("red")
	night.say("red")
	night.hang_up()
	_same(desk.dropped,0,"the other end waits for the last word")
	desk.pass_by(1.)
	_same([_take(desk),desk.dropped,desk.receiver],[["use:red"],0,"red"],"and for the silence after it")
	desk.pass_by(Bare.HOLD)
	_same([_take(desk),desk.dropped,desk.receiver],[["heard:red","hangup"],1,""],"then it hangs up, once")
	night.hang_up()
	desk.pass_by(1.)
	_same([_take(desk),desk.dropped],[[],1],"nobody is there to hang up")
	_same(night.ringing,"beige","the other call is still waiting")
	desk.do("there:school")
	_same(night.ringing,"","no bell out there")
	desk.do("there:yard")
	_same(night.ringing,"beige","but one in the yard")
	desk.do("home")
	desk.do("dial:2174")
	_same(_take(desk),["there:school","there:yard","home","use:beige"],"dialling into a ringing phone answers it")
	night.say("call")
	desk.tick(STEP)
	desk.do("speaker")
	_same([_take(desk),night.hands_free],[["use:speaker"],false],"the key does nothing when the night does nothing")
	night.likes_speaker = true
	desk.do("speaker")
	desk.pass_by(1.)
	_same([_take(desk),night.hands_free,desk.receiver],[["use:speaker","heard:call"],true,""],"on the loudspeaker he goes on without a hangup")
	night.say("a")
	desk.do("red")
	desk.do("hangup")
	desk.pass_by(1.)
	_same(_take(desk),["use:red","hangup","heard:a"],"a loudspeaker goes on when a receiver goes down")
	desk.do("dial:0000")
	desk.pass_by(1.)
	_same(_take(desk),["dial:0000","heard:line_dead"],"a number without an answer is dead")
	desk.leave()

func _clocks() -> void:
	var desk := _desk()
	var night = desk.night
	night.ways = [""]
	desk.pass_by(100.)
	_check(night.time<=50.,"no minute passes by itself")
	night.clack(0)
	night.until(-13)
	desk.pass_by(1.)
	_same([night.jumping(),_take(desk)],[false,[]],"nothing to jump, nothing to say")
	night.clack(2)
	night.clack()
	desk.tick(STEP)
	_same(int(night.time/60.),1,"the first minute jumps at once")
	desk.do("load")
	night = desk.night
	desk.pass_by(3.)
	_same([int(night.time/60.),_take(desk),desk.effects.clack],[3,["clacked"],3],"three minutes and one report, over a load")
	night.until(185)
	desk.pass_by(4.2)
	_same([night._clock(night.time),_take(desk),night.jumping()],["03:05",["clacked"],false],"a big jump takes four seconds")
	night.until(100)
	_check(not night.jumping(),"no way back")
	desk.leave()

func _morning() -> void:
	var desk := _desk()
	var night = desk.night
	night.clack(192)
	desk.pass_by(5.)
	_take(desk)
	night.run_clock(true)
	var before: float = night.time
	for i in 200:
		desk.tick(STEP)
		_check(desk.night.time>=before,"the hands never turn back")
		before = desk.night.time
		if i==60: desk.do("load")
	night = desk.night
	_same([_take(desk),night._clock(night.time),night.dawn,night.rain],[["clock:dawn"],"06:50",1.,0.],"the morning, with a load on the way")
	desk.leave()

func _silence() -> void:
	var desk := _desk()
	var night = desk.night
	night.aim = ""
	night.ways = []
	desk.pass_by(130.)
	_same(night.events,Bare.STILL.map(func(seconds: int) -> String: return "still:%d" % seconds),"silence is counted once")
	night.events.clear()
	desk.do("load")
	night = desk.night
	night.flag("new")
	desk.pass_by(2.4)
	night.say("b")
	desk.pass_by(4.5)
	_same(night.events.filter(func(event: String) -> bool: return event not in ["still:1","still:2","still:3","still:4"]),["heard:b"],"whatever happens begins the silence again")
	desk.leave()

func _answers() -> void:
	var desk := _desk()
	var night = desk.night
	night.offer({"yes":"Yes.","no":"No."})
	desk.do("say:maybe")
	desk.do("there:yard")
	_same(night.offered,{},"nobody answers from another place")
	desk.do("home")
	desk.do("load")
	night = desk.night
	_same(night.options("say"),{"say:yes":"Yes.","say:no":"No."},"a load keeps the question")
	desk.do("say:yes")
	desk.do("say:no")
	_same([_take(desk),night.offered],[["say:yes"],{}],"one question, one answer")
	night.offer({"yes":"Yes."})
	night.offered = {}
	desk.do("say:yes")
	_same(_take(desk),[],"the host may take the answers away")
	desk.leave()

func _help() -> void:
	var desk := _desk()
	var night = desk.night
	for i in 4:
		desk.do("help")
		desk.pass_by(.5)
	_same(_take(desk),["help","heard:h1","help","heard:h2","help","heard:h3","help","heard:h3"],"three helps, the last again")
	night.aim = "Something else."
	desk.do("help")
	desk.pass_by(.5)
	_same(_take(desk),["help","heard:h1"],"another goal begins again")
	night.ways = [""]
	desk.do("help")
	night.ways = []
	desk.do("help")
	night.aim = ""
	desk.do("help")
	_same([_take(desk),desk.effects.get("pipe",0)],[["help","help","help"],2],"silence, and the pipe behind it")
	desk.do("there:blank")
	desk.do("help")
	_same(night.works.saying[0].scene,"blank_hint_1","the place is asked first")
	desk.leave()
	desk = _desk()
	night = desk.night
	desk.pass_by(600.)
	_same(_take(desk),["heard:h1","heard:h2"],"unasked he helps twice")
	night.state.list = "door"
	night.aim = "At the door."
	desk.pass_by(600.)
	_same(_take(desk),[],"but not at the door")
	desk.leave()

func _recorder() -> void:
	var desk := _desk()
	var night = desk.night
	night.state.last_red = "red"
	desk.do("replay")
	desk.pass_by(1.)
	_same([_take(desk),night.replaying],[[],""],"the night does not hear the recorder")
	desk.do("replay")
	desk.do("replay")
	_same([night.replaying,desk.queue.size()],["",0],"the same key stops it")
	desk.do("replay")
	night.say("b")
	_same(desk.queue.map(func(row): return row.id),["x_b_0"],"it stops when somebody speaks")
	desk.pass_by(1.)
	desk.do("red")
	desk.do("replay")
	_same(night.replaying,"","not with the red receiver in her hand")
	desk.leave()

## After the last word on the red phone nobody speaks, nothing rings, and the clock stands.
func _after_red() -> void:
	var desk := _red_is_over()
	var night = desk.night
	var clock: float = night.time
	night.ring("beige","call")
	night.help()
	desk.pass_by(Bare.HOLD-.2)
	_same([night.events,desk.speaking(),night.busy(),night.ringing,night.time,desk.receiver],[[],false,true,"",clock,"red"],"nothing at all")
	desk.pass_by(.4)
	_same([_take(desk),night.busy(),night.ringing],[["heard:red"],false,"beige"],"then it goes on")
	desk.leave()
	var ends := {"hangup":["heard:red","hangup"],"load":["heard:red","hangup"],"there:yard":["heard:red","hangup","there:yard"],"dial:2174":["heard:red","hangup","dial:2174"]}
	for deed: String in ends:
		desk = _red_is_over()
		desk.pass_by(.5)
		desk.do(deed)
		desk.tick(STEP)
		_same(_take(desk),ends[deed],"the silence ends with "+deed)
		desk.leave()
	desk = _red_is_over()
	desk.pass_by(3.)
	desk.do("replay")
	_same([desk.night.replaying,desk.queue.size()],["red",2],"the call once more")
	desk.pass_by(3.)
	_same([_take(desk),desk.night.replaying,desk.night.busy()],[[],"",true],"and the silence from the beginning")
	desk.pass_by(1.)
	_same(_take(desk),["heard:red"],"it goes on once")
	desk.leave()

func _red_is_over() -> Desk:
	var desk := _desk()
	desk.night.ring("red","red")
	desk.do("red")
	desk.night.say("red")
	# Skipping the words does not skip what comes after them.
	while desk.speaking(): desk.do("skip")
	desk.night.events.clear()
	return desk

func _paper() -> void:
	var desk := _desk()
	var night = desk.night
	night.note("A line.")
	night.note("A line.")
	night.cross("A line.")
	_same(night.state.pad.map(func(row): return [row.text,row.done]),[["A line.",true]],"the pad")
	night.board("p0")
	night.board("p0")
	_same(night.state.aboard,["p0"],"nobody rides twice")
	for i in 8: night.enter("p%d" % (i/2 if i<4 else i),"Name","There")
	_same([night.state.sheet.map(func(row): return row.id),night.sheet_full()],[["p0","p1","p4","p5","p6","p7"],true],"six lines on the sheet")
	desk.leave()

func _river() -> void:
	var desk := _desk()
	var night = desk.night
	night.water = .5
	desk.tick(STEP)
	_same([night.water,night.state.stood],[.5,0.],"nobody sees the river rise")
	night.clack(2)
	desk.tick(STEP)
	_same(night.state.stood,.25,"it is higher with each minute")
	desk.pass_by(1.)
	_same(night.state.stood,.5,"and there with the last")
	night.water = 1.
	desk.do("there:yard")
	_same(night.state.stood,1.,"or when she comes back")
	_check(is_equal_approx(night.state.water,7.86),"the storm reads it in metres")
	_check(night.rain>.9,"the rain follows")
	desk.leave()

## Mistakes of a writer are told, and the night goes on.
func _faults() -> void:
	var desk := _desk()
	var night = desk.night
	_ear.wrong.clear()
	print("Four errors on purpose:")
	night.say("nowhere")
	night.ring("green")
	night.cross("never written")
	night.say("red")
	_same([_ear.wrong.size(),_take(desk)],[4,["heard:nowhere"]],"mistakes are reported")
	_ear.wrong.clear()
	desk.leave()

# Places where the night could stop, and what others read from it. -------------

## The real night, played right until something is true.
func _reach(what: String, there: Callable, ending := "shut", first := false) -> Desk:
	var desk := Desk.new(Real.new())
	desk.night.first_part = first
	var plan := []
	desk.night.act("begin")
	for i in 60000:
		desk.tick(STEP)
		if there.call(desk.night): return desk
		if desk.night.ending: break
		if desk.speaking() or desk.night.busy() or desk.night.jumping(): continue
		if plan.is_empty(): plan = _real_plan(desk,{"ending":ending},0.)
		if plan: desk.do(plan.pop_front())
	_fail("the night never comes to "+what)
	return desk

func _waits(event: String) -> Callable: return func(night) -> bool: return night.waits_for()==event and night.state.spoken

## The pipe by the steps can be pushed into its clip before he has asked for it.
func _pipe() -> void:
	for when in ["place:box_lift","place:window_seen","place:truck_key"]:
		var desk := _reach("the yard",_waits(when))
		_same(desk.night.state.get("pipe_fixed"),false,"the pipe hangs loose")
		desk.do("place:pipe")
		desk.do("load")
		_same(desk.night.state.pipe_fixed,true,"the pipe stays in its clip")
		desk.pass_by(2.)
		for event in ["place:box_lift","place:window_seen","place:truck_key"]:
			if desk.night.waits_for()!=event: continue
			desk.do(event)
			desk.pass_by(6.)
		desk.pass_by(20.)
		_same([desk.night.ringing,desk.asked.count("yard_pipe"),desk.asked.count("yard_ask")],["beige",1,0],"the pipe is fixed before "+when)
		desk.leave()

## A place that has let somebody go and told nobody that he comes along.
func _forgotten() -> void:
	for case in [["kit",[],["lyle"]],["motel",["ora"],["ora","sol"]],["house",[],["alice"]]]:
		var desk := _reach(case[0],func(night) -> bool: return night.state.list=="" and case[0] in night._open_calls())
		desk.do("there:ride")
		desk.do("there:"+case[0])
		desk.pass_by(5.)
		desk.night.flag(case[0]+"_done")
		for who in case[1]: desk.night.board(who)
		desk.do("there:ride")
		desk.do("home")
		_same([desk.night.state.list,desk.night.state.come],["home",case[2]],"nobody is left behind at "+case[0])
		desk.leave()

## Outside at the end only the booth rings. Whoever does not go there reads it after a while.
func _last_booth() -> void:
	var desk := _reach("the last booth",func(night) -> bool: return night.state.list=="out" and night.waits_for()=="place:box_lift","out")
	_same([desk.night.goal(),desk.night.ringing],["",""],"nobody tells her at first")
	desk.pass_by(11.)
	_same(desk.night.goal(),"Wade over to the ringing phone booth and pick up.","she reads it after ten seconds")
	desk.do("load")
	_same(desk.night.goal(),"Wade over to the ringing phone booth and pick up.","and also after a load")
	desk.do("place:box_lift")
	_same(desk.night.goal(),"","not any more when she has picked up")
	desk.leave()

## The water takes the truck at the exchange, and nobody walks home before the six are clear.
func _truck() -> void:
	for case in [["the booth",func(night) -> bool: return night.state.box=="lifted",true],["the key",func(night) -> bool: return night.state.truck_key,true],["the first call",func(night) -> bool: return night.has("school_called"),false]]:
		var early := _reach(case[0],case[1])
		_same(early.night.refuses("yard>ride"),case[2],"the truck stays shut until she has its key and somebody has called, at "+case[0])
		early.leave()
	var desk := _reach("the exchange",func(night) -> bool: return night.state.list=="" and "exchange" in night._open_calls())
	var way := func() -> Array: return [desk.night.refuses("exchange>ride"),desk.night.refuses("exchange>poles"),desk.night.refuses("ride>station")]
	_same([way.call(),desk.night.has("truck_lost"),desk.night.refuses("ride>exchange")],[[false,true,false],false,false],"before she drives there")
	desk.do("there:ride")
	desk.do("there:exchange")
	desk.do("load")
	_same([way.call(),desk.night.has("truck_lost")],[[true,true,false],true],"once she has come to the exchange")
	desk.do("there:poles")
	_same(desk.night.state.list,"","the poles alone are not the way home")
	desk.do("there:exchange")
	desk.do("job:exchange")
	desk.pass_by(5.)
	_same(way.call(),[true,false,false],"when the six are clear")
	desk.do("there:poles")
	_same(desk.night.state.list,"door","the way home")
	desk.do("there:yard")
	_same(desk.night.refuses("yard>ride"),true,"no truck in the lot")
	desk.leave()

## Wherever the open ways lead her, one leads back to where the night goes on. Along
## the poles there is none, there the last scene begins. And nobody can walk away from
## somebody who waits for an answer and has no other way to go on.
func _ways() -> void:
	var seen := {}
	for ending in ["open","out"]:
		_reach("the end, "+ending,func(night) -> bool:
			var here: String = night.state.place
			var at := "%s at %s" % [night._spot(),here if here else "station"]
			if not seen.has(at):
				seen[at] = true
				var open := _open_to(night,here)
				for there: String in open:
					if here not in _open_to(night,there): _fail("%s: a way to %s and none back" % [at,there if there else "the station"])
				var asks: bool = night.offered!={} and night._step()[0]=="ask"
				if asks and open.size()>1: _fail("%s: he waits for an answer and she can go to %s" % [at,open.slice(1)])
			return night.state.finale in ["open","black"],ending).leave()
	_same(seen.size()>100,true,"every step of the night has been looked at")

func _open_to(night, from: String) -> Array:
	var out := [from]
	var i := 0
	while i<out.size():
		var ways: Array = Rooms.PLACES[out[i]].ways.keys() if out[i] else [night.state.way]
		i += 1
		for way: String in ways:
			if way in ["","exchange>poles","poles>yard"] or night.refuses(way): continue
			var to := way.get_slice(">",1)
			if to=="station":
				if night.state.barred: continue
				to = ""
			# Where he sends her the night goes on.
			if to in out or night._is("there:"+to if to else "home",night.waits_for()): continue
			out.append(to)
	return out

## The same in the night, after each red call: goal, keys, clocks and river stay as they
## are, the pencil comes after a moment, and then he speaks or the next one rings.
func _silences() -> void:
	var held := {}
	var last := [""]
	_reach("the last call",func(night) -> bool:
		var scene: String = night.works.hold.get("scene","")
		if scene!="":
			if not held.has(scene): held[scene] = {"ticks":0,"seen":{},"pad":night.state.pad.size(),"pencil":0,"then":0}
			var row: Dictionary = held[scene]
			row.ticks += 1
			row.seen[str([night.goal(),night.keys(),night.time,night.water,night.ringing,night.offered,night.host.receiver,night.host.speaking()])] = true
			if row.pencil==0 and night.state.pad.size()>row.pad: row.pencil = row.ticks-1
			last[0] = scene
		elif last[0]!="":
			if night.host.speaking() or night.ringing: last[0] = ""
			else: held[last[0]].then += 1
		return night.state.finale=="knock" and night.ringing=="beige").leave()
	var calls := held.keys()
	calls.sort()
	_same(calls,["alice_red","all_red","bus_river","dell_red","ora_red","owen_red","self","you_red"],"every red call has its silence")
	for scene: String in held:
		var row: Dictionary = held[scene]
		var long: float = {"bus_river":5.,"owen_red":4.5,"you_red":5.,"all_red":5.}.get(scene,3.5)
		_check(absf(row.ticks*STEP-long)<.15,"%s: %.1f seconds of silence" % [scene,row.ticks*STEP])
		_same(row.seen.size(),1,scene+": nothing changes in the silence")
		_check(scene=="self" or absf(row.pencil*STEP-1.4)<.15,"%s: the pencil after %.1f seconds" % [scene,row.pencil*STEP])
		_check(row.then*STEP<=1.,"%s: %.1f seconds more until somebody speaks" % [scene,row.then*STEP])
		for deed in ["hangup","load"]:
			var desk := _reach("the silence after "+scene,func(night) -> bool: return night.works.hold.get("scene","")==scene)
			desk.pass_by(.5)
			var spot: String = desk.night._spot()
			desk.do(deed)
			for i in 11:
				if desk.speaking() or desk.night.ringing: break
				desk.tick(STEP)
			_same([desk.night.works.hold,desk.night.state.cut,desk.night._spot()!=spot,desk.speaking() or desk.night.ringing=="beige"],[{},"",true,true],"%s in the silence after %s" % [deed,scene])
			desk.leave()

## What the host asks before it shows a key or passes on a look.
func _asked_for() -> void:
	var desk := _reach("the map",_waits("pin:Cider"))
	var night = desk.night
	_same([night.wants_pin(),night.replies("pin:Quarry"),night.replies("look:coat")],[true,true,false],"he waits for a pin")
	desk.do("pin:Cider")
	_same([night.wants_pin(),night.replies("pin:Quarry")],[false,false],"it stands")
	desk.leave()
	desk = _reach("two calls",func(night_) -> bool: return night_.state.list=="" and night_._open_calls().size()==2)
	night = desk.night
	var wants := [night.wants_pin()]
	for place in night._open_calls():
		desk.do("pin:"+night.PLACES[place].area.get_slice("|",0))
		wants.append(night.wants_pin())
	_same(wants,[true,true,false],"one for each")
	desk.leave()

## Three knocks, the bolt, then his sentence.
func _dawn() -> void:
	var desk := _reach("the last scene",func(night) -> bool: return "intro_light" in night.works.saying.map(func(entry: Dictionary) -> String: return entry.scene) and night.state.finale!="","open")
	_same([desk.night.state.finale,desk.night.channel_of("t_intro_light_0")],["knock","speaker"],"he speaks from the desk behind her")
	desk.leave()
	desk = _reach("the morning",func(night) -> bool: return night.state.finale=="kit")
	var knocks: int = desk.effects.get("knock",0)
	var bolts: int = desk.effects.get("bolt",0)
	desk.pass_by(1.)
	_same(desk.effects.get("knock",0)-knocks,0,"nobody knocks yet")
	desk.do("did:walk")
	desk.do("load")
	_same(desk.effects.get("knock",0)-knocks,1,"somebody knocks when she has left the cord")
	desk.pass_by(45.)
	_same([desk.effects.get("knock",0)-knocks,"shut_kit" in desk.asked],[3,false],"and again every twenty seconds")
	desk.do("use:door")
	_same([desk.effects.get("bolt",0)-bolts,"shut_kit" in desk.asked],[1,false],"the bolt")
	desk.pass_by(6.)
	_same([desk.asked.back(),desk.night.ending],["shut_kit","shut"],"and then his sentence")
	desk.leave()
	desk = _reach("the morning",func(night) -> bool: return night.state.finale=="kit")
	knocks = desk.effects.get("knock",0)
	desk.pass_by(11.)
	_same(desk.effects.get("knock",0)-knocks,1,"somebody knocks when she stands still")
	desk.leave()
	desk = _reach("the morning",func(night) -> bool: return night.state.finale=="kit")
	knocks = desk.effects.get("knock",0)
	desk.do("use:bolt")
	_same([desk.effects.get("knock",0)-knocks,desk.night.waits_for()],[1,"use:door|use:bolt"],"a hand on the bolt too soon is answered")
	desk.leave()

## What the places draw from state.
func _marks() -> void:
	var desk := _reach("the last call",func(night) -> bool: return "exchange" in night.state.queue)
	var last: Dictionary = desk.night.state.pad.back()
	_same([last.text,last.done],["Clear the six.",false],"the pad has written itself on")
	_same(desk.night.state.pad.filter(func(row: Dictionary) -> bool: return not row.done).size(),1,"everybody else is crossed out")
	desk.leave()
	desk = _reach("the bolted door",_waits("place:south_door"))
	_same(desk.night.state.get("print"),false,"no hand on the pane yet")
	desk.do("place:south_door")
	_same(desk.night.state.get("print"),true,"her hand on the pane")
	desk.leave()
	for ending in ["shut","open","out"]:
		desk = _reach("no end",func(night) -> bool: return night.ending!="",ending)
		_same(desk.night.state.handed,ending=="open","the last column in "+ending)
		desk.leave()

## From the end of the bridge to the yard: a phone rings out there, one hand takes both
## things off the wall, the lights go out, and she asks him or runs out without asking.
func _way_out() -> void:
	for thing in ["use:flashlight","use:handset"]:
		var desk := _reach("the ringing",func(night) -> bool: return night.state.box=="ringing")
		desk.pass_by(5.)
		var night = desk.night
		_same(["intro_stand" in desk.asked,"yard_ring" in desk.asked,night.state.torch,night.state.radio,night.power],[true,false,false,false,true],"it rings, and he says nothing about it")
		desk.do("use:door")
		_same(desk.asked.back(),"intro_stand_2","the door, with empty hands")
		desk.pass_by(1.)
		desk.do(thing)
		desk.do("load")
		night = desk.night
		_same([night.state.torch,night.state.radio,night.power,night.state.mains],[true,true,false,false],thing+" takes both, and then it is dark, also after a load")
		desk.pass_by(3.5)
		_same("intro_light" in desk.asked,false,"four seconds of dark before he speaks")
		desk.pass_by(2.5)
		_same([desk.asked.count("intro_light"),night.channel_of("t_intro_light_0")],[1,"radio"],"then he does, out of her hand")
		desk.do("use:door")
		_same([desk.asked.count("intro_light"),night.state.way],[2,""],"the door, with the light off")
		desk.do("did:torch")
		desk.pass_by(1.)
		_same([night.state.open_line,night.state.way,night.goal()],[true,"station>yard",""],"she has a light, and the line is open")
		if thing=="use:handset": desk.do("there:yard")
		desk.pass_by(1.5)
		_same("yard_ring" in desk.asked,false,"he says nothing")
		desk.pass_by(1.5)
		_same(["yard_ring" in desk.asked,night.state.open_line],[true,false],"then he speaks")
		if thing=="use:flashlight":
			_same([night.power,night.teach],[false,"help"],"in the hall it is dark, and she can ask him")
			desk.pass_by(1.)
			desk.do("help")
			_same([desk.asked.back(),night.teach],["intro_hall",""],"she has")
			desk.pass_by(1.)
			desk.do("there:yard")
		desk.pass_by(3.)
		_same([night.power,night.waits_for(),desk.asked.count("yard_ring")],[true,"place:box_lift",1],"in the yard, with her window lit")
		desk.leave()

## Whoever is quicker than he is need not do it twice.
func _quick() -> void:
	var desk := _reach("the ringing",func(night) -> bool: return night.state.box=="ringing")
	desk.do("use:flashlight")
	_same([desk.night.state.torch,"intro_stand" in desk.asked],[true,false],"she takes the light before he says so")
	desk.do("did:torch")
	desk.pass_by(5.)
	_same(["intro_light" in desk.asked,"intro_there" in desk.asked,desk.night.waits_for()],[false,true,"there:yard"],"and turns it on in the dark")
	desk.leave()
	desk = _reach("the dark",func(night) -> bool: return not night.power)
	desk.pass_by(1.)
	desk.do("use:door")
	desk.pass_by(5.)
	_same(desk.asked.count("intro_light"),1,"whoever tries the door in the dark hears it once")
	desk.leave()

## The window and the key. She looks for as long as she likes and nobody says a word, but
## the key counts from the moment she has picked up.
func _window() -> void:
	var desk := _reach("the booth",func(night) -> bool: return night.state.box=="lifted")
	var night = desk.night
	desk.pass_by(1.5)
	_same([desk.asked.back()=="yard_lift",night.goal()],[false,""],"she has picked up, and he waits")
	desk.pass_by(1.5)
	_same([desk.asked.back(),night.goal()],["yard_lift","Turn around. Look at your window."],"then he speaks")
	desk.pass_by(1.)
	desk.do("place:window_seen")
	desk.pass_by(3.5)
	_same([desk.asked.back(),desk.speaking(),night.goal()],["yard_lift",false,""],"four seconds for her window")
	desk.pass_by(.7)
	_same(desk.asked.back(),"yard_seen","then he speaks again")
	desk.pass_by(1.)
	_same([desk.asked.back(),night.goal()],["yard_key","Take the truck key out of the coin return."],"and of the key")
	desk.leave()
	# What she looks like from out here everybody hears once, whatever she does: when she turns
	# round and when she takes the key, in seconds after the lifting, and with which words.
	for how in [[-1.,.5,"yard_lift"],[-1.,2.1,"yard_lift"],[-1.,4.,"yard_lift"],[3.,4.,"yard_lift"],[2.1,2.2,"yard_lift"],
			[.5,-1.,"yard_looks"],[1.7,-1.,"yard_looks"],[.5,.6,"yard_looks"],[.5,2.6,"yard_looks"],[.5,5.,"yard_looks"],[.6,.5,"yard_lift"]]:
		for loading in [false,true]:
			desk = _reach("the booth",func(night_) -> bool: return night_.state.box=="lifted")
			var name_ := "turned at %s, key at %s%s: " % [how[0],how[1],", loaded" if loading else ""]
			for i in 400:
				var now := i*STEP
				if how[0]>=0. and absf(now-how[0])<STEP*.5: desk.do("place:window_seen")
				if how[1]>=0. and absf(now-how[1])<STEP*.5:
					desk.do("place:truck_key")
					_same(desk.night.state.truck_key,true,name_+"the key at once")
					desk.do("place:truck_key")
				if loading and i%7==3 and not desk.speaking(): desk.do("load")
				desk.tick(STEP)
				_check(desk.night.state.box!="" or desk.night.state.looked,name_+"the receiver is down and he has not said it")
			var said: Array = desk.asked.filter(func(scene: String) -> bool: return scene in ["yard_lift","yard_looks"])
			_same(said,[how[2]],name_+"what he says about her")
			_same(desk.asked.has("yard_key"),how[1]<0.,name_+"and nothing about a key that she has")
			_same(desk.night.state.box,"" if how[1]>=0. else "lifted",name_+"the receiver")
			desk.leave()
	# Whoever goes in with the key in the middle of it need not come out for the rest.
	desk = _reach("the booth",func(night_) -> bool: return night_.state.box=="lifted")
	desk.do("place:pipe")
	desk.do("place:truck_key")
	desk.tick(STEP)
	_same(desk.speaking(),true,"he says it after the key")
	desk.do("home")
	desk.pass_by(20.)
	_same([desk.night.state.box,desk.night.ringing],["","beige"],"and inside the phone rings")
	desk.leave()

## Both phones stand indoors.
func _outside() -> void:
	var desk := _reach("the first call out there",func(night) -> bool: return night.ringing=="beige" and night.state.place=="yard")
	_same(desk.night.goal(),"Go in and answer the phone.","a phone rings and she is in the yard")
	desk.do("home")
	_same(desk.night.goal(),"Answer the phone.","and once she is in")
	desk.leave()

## She comes home. Four seconds of rain and of the room as it is now, then he speaks. Whoever goes
## to the sheet at once does not hear what he would have said, and the night goes on.
func _comes_home() -> void:
	for quick in [false,true]:
		var desk := _reach("the first homecoming",func(night) -> bool: return night.state.list=="home")
		var from: int = desk.asked.size()
		_same([desk.night.state.step,desk.night.goal(),desk.speaking()],[0,"",false],"she looks round, and nothing is wanted of her")
		desk.pass_by(3.5)
		desk.do("load")
		_same([desk.asked.slice(from),desk.night.goal()],[[],""],"not a word for as long as that, also after a load")
		if quick: desk.do("use:sheet")
		else:
			desk.pass_by(1.)
			_same([desk.asked.slice(from),desk.night.goal()],[["desk_owen"],"Write Owen down on the sheet."],"then he speaks")
			desk.pass_by(2.)
			desk.do("use:sheet")
		_same([desk.night.state.sheet.size(),desk.night.has("school_home")],[1,true],"the name stands there")
		# From now on "Back to the last call" does not lead out there once more.
		desk.fetch(desk.marked)
		_same([desk.night.state.place,desk.night.state.sheet.size(),desk.night.state.list],["",1,"home"],"and going back leads to the desk")
		desk.pass_by(30.)
		_same([desk.asked.count("desk_owen"),desk.asked.has("desk_owen_2")],[0 if quick else 1,true],"nothing is said twice, and the rest is")
		desk.leave()
	var last := _reach("the poles",func(night) -> bool: return night.state.place=="poles")
	last.fetch(last.marked)
	_same([last.night.state.place,last.night.state.list,last.night.has("exchange_done")],["poles","door",true],"nor does it lead back into the old exchange")
	last.leave()

## The calls of those she has brought home are other ones now. Key R says so once for each, and
## after it come those who are still waiting.
func _other_tapes() -> void:
	var heard := []
	var desk := _reach("the end",func(night) -> bool:
		if night.state.list!="" or night.state.place!="" or night.busy(): return night.ending!=""
		var now: String = night._changed_tape()
		if now=="": return false
		var it: Desk = night.host
		_same(night.keys(),["replay"],"the key for it stands there")
		var waits: Array = night._open_calls()
		night.replay()
		_same(night.replaying,now,"it is the call that has changed")
		it.pass_by(3.)
		_same("replay" in night.keys() and night.state.sheet.size()>1,false,"she has heard it")
		if waits:
			night.replay()
			_check(night.replaying in waits.map(func(place: String) -> String: return night.CALLS[place][0]),"then somebody who waits: "+night.replaying)
			it.pass_by(3.)
		heard.append(now)
		return false)
	_same(heard,["tape_school","tape_house","tape_motel","tape_cells"],"all four are to be heard")
	desk.leave()

## Kit has hung up. Four seconds, and then somebody knocks. Only what she does afterwards is an answer.
func _the_knock() -> void:
	var there := func(night) -> bool: return night.state.finale=="knock" and night._step()==["call","_knock"]
	for lit in [false,true]:
		var desk := _reach("the door",there)
		var knocks: int = desk.effects.get("knock",0)
		desk.pass_by(1.)
		desk.do("did:sit")
		desk.do("did:turn_away")
		desk.pass_by(2.5)
		_same([desk.effects.get("knock",0)-knocks,desk.night.state.finale],[0,"knock"],"nobody has knocked yet, and sitting down is no answer")
		desk.do("load")
		desk.pass_by(4.5)
		_same([desk.effects.get("knock",0)-knocks,desk.night.goal()],[1,""],"now they have")
		var from: int = desk.asked.size()
		if lit:
			desk.do("did:torch")
			desk.do("look:glass")
			_same(desk.asked.slice(from),["intro_there"],"her light falls on the glass")
		desk.pass_by(10.5)
		_same(desk.asked.back(),"intro_hall" if lit else "intro_light","he does not ask for a light that is burning")
		desk.do("did:sit")
		_same(desk.night.state.list,"shut","and now it is an answer")
		desk.leave()
	# As version 0593503 saved it, some seconds after the knock.
	for waited: float in [2.,6.,30.]:
		var desk := _reach("the door",there)
		desk.night.works.still = waited
		desk.do("load")
		desk.pass_by(45.)
		_check(desk.asked.has("intro_light"),"an old save %s seconds after the knock goes on" % waited)
		desk.do("did:sit")
		_same(desk.night.state.list,"shut","and comes to its end")
		desk.leave()
	# In the morning it stands open, and only then.
	var desk := _reach("the morning",func(night) -> bool: return night.waits_for()=="use:door|use:bolt")
	_same(desk.night.state.door_open,false,"she has not drawn the bolt yet")
	desk.do("use:bolt")
	_same(desk.night.state.door_open,true,"the door stands open")
	desk.leave()

## Who does a thing in the yard before he has asked for it. The yard writes it down before it says
## so, and she cannot do it a second time. So it has to count at once, or as soon as he asks.
func _too_quick() -> void:
	# The key, at every moment from the lifting of the receiver until he speaks of it.
	for tenth in range(0,200,7):
		var desk := _reach("the booth",func(night) -> bool: return night.state.box=="lifted")
		if tenth%2: desk.do("place:window_seen")
		desk.pass_by(.1*tenth)
		if desk.night.state.box=="lifted" and not desk.night.state.truck_key:
			desk.night.state.truck_key = true
			desk.do("place:truck_key")
		desk.pass_by(25.)
		_same([desk.night.state.box,desk.night.state.looked,desk.night.waits_for().begins_with("place:")],["",true,desk.night.waits_for()=="place:pipe"],"the key %.1f seconds after the lifting" % (.1*tenth))
		desk.do("place:pipe")
		desk.pass_by(20.)
		_same(desk.night.ringing,"beige","and the night goes on")
		desk.leave()
	# The receiver, while he still says where it rings.
	for tenth in range(0,40,3):
		var desk := _reach("the way out",func(night) -> bool: return night.state.way=="station>yard")
		desk.do("there:yard")
		desk.pass_by(.1*tenth)
		if desk.night.state.box=="ringing":
			desk.night.state.box = "lifted"
			desk.do("place:box_lift")
		desk.pass_by(8.)
		_same([desk.asked.has("yard_lift"),desk.night.waits_for()],[true,"place:window_seen"],"the receiver %.1f seconds after she came out" % (.1*tenth))
		desk.leave()
	# Nights of version 0593503 that already stand still there. They go on as soon as nobody has
	# said a word for five seconds, with a load and without one.
	# Saved after a long silence, with both his unasked words used up, it goes on as well.
	for loading in [true,false,"late"]:
		var late: bool = loading is String
		var desk := _reach("the ringing booth",_waits("place:box_lift"))
		desk.night.state.box = "lifted"
		if late: desk.tick(.1); desk.night.works.still = 100.; desk.night.works.nudged = 2
		if loading: desk.do("load")
		desk.pass_by(6.)
		_check(desk.night.waits_for()!="place:box_lift","she has lifted it long ago")
		desk.pass_by(3.)
		_same(desk.asked.has("yard_lift"),true,"and he speaks")
		desk.leave()
		desk = _reach("the key",_waits("place:truck_key"))
		desk.night.state.truck_key = true
		if late: desk.tick(.1); desk.night.works.still = 100.; desk.night.works.nudged = 2
		if loading: desk.do("load")
		desk.pass_by(6.)
		_same(desk.night.state.box,"","she has had it for a long time")
		desk.leave()
	# E many times on a thing that does not open is one mistake, as long as he speaks about it.
	# A sentence takes only a moment here.
	var desk := _called("school")
	desk.pass_by(3.)
	for i in 5:
		desk.night.slip()
		desk.tick(.01)
	_same([desk.night.slips("school"),desk.night.has("school_lost")],[1,false],"five presses while he speaks")
	desk.pass_by(5.)
	for i in 5:
		desk.night.slip()
		desk.tick(.01)
	_same([desk.night.slips("school"),desk.night.has("school_lost"),desk.night.warning()],[2,false,"The next mistake is Owen's last."],"and five more after he has said so")
	desk.pass_by(5.)
	desk.night.slip()
	_same(desk.night.state.lost,["owen"],"the third is still the last")
	desk.leave()
	# He asks while she is in the yard, and she goes in without an answer.
	desk = _reach("his question",func(night) -> bool: return night.waits_for()!="" and "told" in night.offered or "owen_go" in night.works.saying.map(func(entry: Dictionary) -> String: return entry.scene))
	desk.do("there:yard")
	desk.pass_by(4.)
	_same([desk.night.offered.keys(),desk.night.goal()],[["told","way"],"Answer Kit."],"he asks her out there")
	desk.do("home")
	desk.pass_by(1.)
	_same([desk.night.offered,desk.night.waits_for(),desk.asked.back()],[{},"pin:School|there:ride","owen_pin"],"inside he goes on, and nothing waits for an answer that she cannot give")
	desk.leave()

## A saved night knows its place only by the name of a list and the number of a step. So the lists
## that somebody has at home keep their length and their order in every later version. Words, goals
## and what a step waits for may change. The table is written from the version named in the file.
func _same_steps() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../tools/town/qa/steps_0593503.json"))
	_check(table.size()==60,"the table of the steps is there")
	for name: String in table:
		var night := Real.new()
		night.first_part = name.contains(" first part")
		night.state.come = ["owen","alice","ora","sol","dell","lyle"]
		if name.ends_with(" lost"): night.state.lost = ["owen","alice"]
		var kinds := " ".join(night._steps(name.get_slice(" ",0)).map(func(step: Array) -> String: return str(step[0])))
		_same(kinds,table[name],"the steps of '%s', which stand in saved nights" % name)

## With a knife to be taken out of her drawer Alice's call is another one, everywhere. The steps are not.
func _with_the_knife() -> void:
	var plain := Real.new()
	var night := Real.new()
	night.carries = ["iron","knife","axe"]
	var kinds := func(which) -> Array: return which._steps("house").map(func(step: Array) -> Array: return [step[0],step.size()])
	_same(kinds.call(night),kinds.call(plain),"the steps of her call")
	_same([plain._steps("house")[0][2],night._steps("house")[0][2]],["alice_red","alice_red_knife"],"the call")
	var rows: Array = night.takes("alice_red_knife")
	_same(rows.slice(0,plain.takes("alice_red").size()),plain.takes("alice_red"),"it begins with the recordings of the first")
	_same([night.cue_of(rows[-2]),night.cue_of(rows[-4])],["drawer","stair_down"],"down the stair, to the drawer")
	for each in [plain,night]:
		each.state.list = ""
		each.state.place = "house"
		each.flag("house_called")
		each.state.late = "house"
	_same([plain.tape(),night.tape(),plain.last_heard(),night.last_heard()],["alice_red","alice_red_knife","handle","drawer"],"the recorder and the ninth minute")
	_check(night.words_of("drawer")!="","and it can be read")
	night.state.place = ""
	night.state.sheet = [{"id":"alice"}]
	night.flag("house_lost")
	_same(night.tape(),"alice_red_knife","lost, the call stays what it was")

## Whoever broke Owen's door with the axe does not hear another word from him tonight.
func _with_the_axe() -> void:
	var night := Real.new()
	night.state.sheet = [{"id":"owen"},{"id":"alice"}]
	_same([night.mute("owen"),night.roll(),night._speakers().has("door_owen")],[false,["walk_owen","walk_alice","walk_you"],true],"without it he speaks")
	night.flag("owen_axe")
	_same([night.mute("owen"),night.mute("alice"),night.roll(),night._speakers().has("door_owen")],[true,false,["walk_owen_axe","walk_alice","walk_you"],false],"after it he does not")
	_same(night.takes("walk_owen_axe").size(),1,"his name is read, and nobody answers")
	_check(night.takes("school_everybody_axe").all(func(id): return night._rows[id].speaker!="Owen"),"nor on the bench")
	night.state.lost = ["owen"]
	_same(night.roll()[0],"walk_lost_owen","whoever is lost answers all the same")

## A saved night keeps only the number of its step. When a list has become another one since, it
## can stand on a step that nobody ever stands on. It goes on all the same.
func _old_saves() -> void:
	for kind in ["set","flag","note","drop","queue","mark","skip","go","pad"]:
		for list in ["handover","school","house","motel","kit_first","cells","kit","exchange","home"]:
			var probe := Real.new()
			probe.state.come = ["owen","alice","ora","sol","dell","lyle"]
			var at := -1
			var steps: Array = probe._steps(list)
			for i in steps.size():
				if steps[i][0]==kind and at<0: at = i
			if at<0: continue
			var desk := _reach("the open town",func(night) -> bool: return night.state.list=="" and night.has("school_called"))
			desk.night.state.list = list
			desk.night.state.step = at
			if list=="home": desk.night.state.come = probe.state.come.duplicate()
			var spot: String = desk.night._spot()
			desk.do("load")
			desk.pass_by(6.)
			_check(desk.night._spot()!=spot,"a save on '%s' in %s stands still for ever" % [kind,list])
			desk.leave()

## A night of the short first part goes on in the whole game, and the truck opens.
func _from_the_first_part() -> void:
	for when in ["use:flashlight|use:handset","pin:School|there:ride",""]:
		var there := func(night) -> bool: return night.state.way!=""
		if when!="": there = _waits(when)
		var desk := _reach("a save of the first part",there,"shut",true)
		desk.first_part = false	# The program is the whole game now.
		desk.do("load")
		for i in 9000:
			desk.tick(STEP)
			if desk.night.state.list=="": break
			if desk.speaking() or desk.night.busy() or desk.night.jumping(): continue
			for event in _real_plan(desk,{"ending":"shut"},0.): desk.do(event)
		_same([desk.night.state.list,desk.night.state.truck_key,desk.night.refuses("yard>ride")],["",true,false],"a night of the first part, saved at '%s': the truck" % when)
		desk.leave()

## 'Back to the last call' after a rescue.
func _keeps_the_rescue() -> void:
	var desk := _called("school")
	for what in ["job:school","there:ride","home"]:
		desk.do(what)
		desk.pass_by(.2)
	_same([desk.night.state.list,desk.night.state.step,desk.night.state.come],["home",0,["owen"]],"she is home with Owen")
	desk.fetch(desk.marked)
	_same([desk.night.state.list,desk.night.state.place,desk.night.state.come,desk.night.has("school_done")],["home","",["owen"],true],"back to the last call before she has written him down")
	for i in 3000:
		desk.tick(STEP)
		if desk.night.state.list=="": break
		if desk.speaking() or desk.night.busy() or desk.night.jumping(): continue
		for event in _real_plan(desk,{"ending":"shut"},0.): desk.do(event)
	_same([desk.night.state.list,desk.night.state.sheet.size(),desk.night.state.queue],["",1,["house"]],"and the night goes on")
	desk.leave()
	desk = _reach("the end of the exchange",func(night) -> bool: return night.state.place=="exchange" and night.has("exchange_done"))
	desk.do("there:poles")
	desk.pass_by(.2)
	desk.fetch(desk.marked)
	desk.pass_by(3.)
	_same([desk.night.state.list,desk.night.state.place,desk.night.has("exchange_done")],["door","poles",true],"back to the last call on the way home along the poles")
	desk.leave()

## Saved while the bridge goes.
func _the_bridge_again() -> void:
	for after: float in [.5,4.,8.,11.]:
		var desk := _reach("the bridge",func(night) -> bool: return night.waits_for()=="look:window|use:window|still:20" and night.state.spoken)
		desk.do("look:window")
		for i in 900:
			if desk.effects.get("bridge",0)>0: break
			desk.tick(STEP)
		desk.pass_by(after)
		desk.do("load")
		var waited := 0.
		while not desk.night.has("bus_saved") and waited<30.:
			desk.tick(STEP)
			waited += STEP
		_same(desk.effects.get("bridge",0),2,"saved %s s after it began: it goes once more" % after)
		_check(absf(waited-12.)<.35,"saved %s s after it began: he speaks %.1f s after the load and not 12" % [after,waited])
		desk.leave()

## A list that has got one step more or less since the save was made.
func _shifted() -> void:
	Engine.print_error_messages = false
	var desk := Desk.new(Real.new())
	var been := {}
	var plan := []
	var tried := 0
	var stands := []
	desk.night.act("begin")
	for i in 60000:
		desk.tick(STEP)
		var night = desk.night
		if night.ending: break
		if desk.speaking() or night.busy() or night.jumping(): continue
		var here := "%s:%d" % [night.state.list,night.state.step]
		if night.state.list!="" and not been.has(here):
			been[here] = true
			for by in [-1,1]:
				var data: Dictionary = bytes_to_var(desk.save())
				data.shift.state.step += by
				if data.shift.state.step<0: continue
				tried += 1
				var why := _comes_through(data)
				if why!="": stands.append("%s%+d %s" % [here,by,why])
		if plan.is_empty(): plan = _real_plan(desk,{"ending":"shut"},0.)
		if plan: desk.do(plan.pop_front())
	desk.leave()
	Engine.print_error_messages = true
	# One is the fault of whoever plays here: it lifts the receiver of the booth from inside the station.
	_check(stands.size()<=1,"%d of %d saves with a step number that is one off stand still: %s" % [stands.size(),tried,stands])

func _comes_through(data: Dictionary) -> String:
	var list: String = data.shift.state.list
	var desk := Desk.new(Real.new())
	desk.fetch(var_to_bytes(data))
	var plan := []
	for i in 2500:
		desk.tick(STEP)
		if desk.night.ending or desk.night.state.list!=list:
			desk.leave()
			return ""
		if desk.speaking() or desk.night.busy() or desk.night.jumping(): continue
		if plan.is_empty(): plan = _real_plan(desk,{"ending":"shut"},0.)
		if plan: desk.do(plan.pop_front())
	var why := "stands at %d %s, spoken %s" % [desk.night.state.step,str(desk.night._step()).left(70),desk.night.state.spoken]
	desk.leave()
	return why

## Nobody talks into the end of the bridge.
func _bridge() -> void:
	var desk := _reach("the end of the bridge",func(night) -> bool: return night.waits_for()=="look:window|use:window|still:20" and night.state.spoken)
	desk.do("look:window")
	while desk.night.jumping(): desk.tick(STEP)
	_same([desk.effects.get("bridge",0),desk.night._clock(desk.night.time)],[0,"00:12"],"first the clocks")
	desk.pass_by(1.3)
	_same([desk.effects.get("bridge",0),desk.night.has("bus_saved")],[1,false],"then it goes")
	_same(desk.night.goal(),"Look out of the window.","and until the driver speaks she is told where to look")
	var half: PackedByteArray = desk.save()
	desk.pass_by(11.5)
	_same([desk.asked.has("bus_seen"),desk.night.has("bus_saved")],[false,false],"nine seconds long, and three of nothing")
	desk.pass_by(1.)
	_same([desk.asked.has("bus_seen"),desk.night.has("bus_saved")],[true,true],"then Cal speaks")
	desk.asked.clear()
	desk.fetch(half)
	desk.pass_by(1.)
	_same(desk.effects.bridge,2,"out of a save it goes from the beginning")
	desk.pass_by(10.5)
	_same(desk.asked.has("bus_seen"),false,"and as long as the first time")
	desk.pass_by(1.)
	_same([desk.asked.has("bus_seen"),desk.effects.bridge],[true,2],"then Cal speaks")
	desk.leave()

## Who listens well sets the pin before he has asked for it.
func _early_pins() -> void:
	var desk := _reach("the map",func(night) -> bool: return "intro_map" in night.works.saying.map(func(entry: Dictionary) -> String: return entry.scene))
	desk.do("pin:Quarry")
	desk.do("pin:Cider")
	_same(desk.asked.back(),"intro_map","he is not disturbed")
	desk.pass_by(6.)
	_same(["intro_bridge" in desk.asked,"intro_cider" in desk.asked,desk.night.waits_for()],[false,true,"dial:2174"],"the bridge counts at once")
	desk.leave()
	desk = _reach("the bridge",_waits("pin:Cider"))
	var said: int = desk.asked.size()
	desk.do("pin:School")
	desk.pass_by(2.)
	_same(desk.asked.slice(said),["intro_nowhere"],"a wrong one is answered")
	desk.do("pin:Quarry")
	desk.pass_by(2.)
	desk.do("pin:Quarry")
	desk.do("pin:School")
	desk.pass_by(2.)
	_same(desk.asked.slice(said),["intro_nowhere","intro_quarry"],"lifting it is not")
	desk.do("load")
	desk.do("pin:Cider")
	desk.pass_by(2.)
	_same(desk.night.waits_for(),"dial:2174","the right one after all")
	desk.leave()
	# A wrong one while he is still asking.
	desk = _reach("his question",func(night) -> bool: return night.waits_for()=="pin:Cider" and not night.state.spoken and night.busy())
	said = desk.asked.size()
	desk.do("pin:School")
	_same([desk.asked.slice(said),desk.night.slips("intro"),desk.night.jumping()],[["intro_nowhere"],1,true],"he breaks off and answers it, and it costs the minute")
	desk.pass_by(.1)
	desk.do("pin:Quarry")
	_same([desk.asked.slice(said),desk.night.slips("intro")],[["intro_nowhere","intro_quarry"],1],"the next one in the middle of that gets its word and costs nothing")
	desk.do("pin:Ridge")
	desk.pass_by(5.)
	_same([desk.asked.size()-said,"intro_let_me" in desk.asked,desk.night.slips("intro")],[3,false,1],"three quick ones are not three mistakes")
	desk.do("pin:Kit")
	desk.pass_by(3.)
	_same([desk.night.slips("intro"),"intro_let_me" in desk.asked],[2,false],"one that comes after his word counts again")
	desk.do("pin:Cider")
	desk.pass_by(3.)
	_same(desk.night.waits_for(),"dial:2174","and she still calls the bus herself")
	desk.leave()
	# The same with Owen's pin, where he has said what the first one cost.
	desk = _reach("Owen's pin",_waits("pin:School|there:ride"))
	desk.do("pin:Quarry")
	desk.tick(.01)
	desk.do("pin:Ridge")
	desk.do("pin:Kit")
	_same([desk.night.slips("school"),"pin_let_me" in desk.asked],[1,false],"three quick ones there, too")
	desk.pass_by(6.)
	desk.do("pin:School")
	desk.pass_by(6.)
	_same([desk.night.has("school_pinned"),desk.night.slips("school")],[true,1],"and Owen can still spare one")
	desk.leave()
	# The third wrong one. Bus 7 has to be warned, and he does it in her voice.
	desk = _reach("the bridge",_waits("pin:Cider"))
	said = desk.asked.size()
	for area in ["School","Quarry","Ridge"]:
		desk.do("pin:"+area)
		desk.pass_by(2.)
		desk.do("load")
	desk.pass_by(12.)
	_same(desk.asked.slice(said),["intro_nowhere","intro_quarry","intro_let_me","intro_let_me_call","intro_let_me_a","intro_let_me_done"],"he takes the call himself")
	_same([desk.night.goal(),desk.night.slips("school"),desk.night.state.pad.back().text],["Look out of the window.",0,"Bus 7. Rail bell. Fire siren, twice. Apple bins."],"and she looks out")
	desk.do("load")
	desk.do("look:window")
	desk.pass_by(8.)
	_check(desk.night.state.step>_step_of(desk.night,"intro_let_me_done"),"and the night goes on")
	desk.leave()

func _step_of(night, scene: String) -> int:
	var steps: Array = night._whole("handover")
	for i in steps.size():
		if scene in steps[i]: return i
	return -1

## Where she is called to and has something to do.
func _called(place: String) -> Desk:
	return _reach(place,func(night) -> bool: return night.state.place==place and night.has(place+"_called") and not night.has(place+"_done"))

## Everything that is said from this on, and in between everything comes out of a save. Not in
## a call: that would ring again.
func _hears(desk: Desk, seconds: float, what := "") -> Array:
	var from: int = desk.asked.size()
	if what=="slip": desk.night.slip()
	else: desk.do(what)
	for i in ceili(seconds):
		desk.pass_by(1.)
		if i%2 and desk.queue.is_empty() and desk.receiver=="": desk.do("load")
	return desk.asked.slice(from)

## Every mistake costs a minute. Two can be spared.
func _mistakes() -> void:
	var desk := _called("school")
	desk.pass_by(3.)
	var night = desk.night
	var minute := int(night.time/60.)
	_same([night.at_stake(),night.warning(),night.state.spent],["school","",{"school":3}],"three minutes for the pin and the road")
	_same(_hears(desk,5.,"slip"),["slip_1"],"the first mistake")
	night = desk.night
	_same([night.slips("school"),night.warning(),int(night.time/60.)-minute],[1,"Owen can spare one more mistake.",1],"it costs a minute")
	_same(_hears(desk,5.,"slip"),["slip_2"],"the second")
	night = desk.night
	_same([night.warning(),int(night.time/60.)-minute,night.has("school_done")],["The next mistake is Owen's last.",2,false],"the last but one")
	# The rest of the way may not become the ninth minute by itself.
	for i in 6: night.clack(1)
	desk.pass_by(4.)
	_same([night.state.spent.school,int(night.time/60.)-minute],[8,5],"what is right costs only what is left")
	desk.do("job:school")
	desk.pass_by(3.)
	_same([night.state.lost,night.state.aboard,night.at_stake(),night.warning()],[[],["owen"],"",""],"he is saved all the same")
	desk.leave()
	# Eight minutes are gone and nothing was wrong yet. He does not say that it cost one.
	desk = _called("school")
	for i in 5: desk.night.clack(1)
	desk.pass_by(6.)
	minute = int(desk.night.time/60.)
	_same([desk.night.state.spent.school,_hears(desk,5.,"slip"),int(desk.night.time/60.)-minute],[8,["slip_late"],0],"the first mistake in the eighth minute")
	_same(_hears(desk,5.,"slip"),["slip_2"],"and the second")
	desk.leave()
	# In the introduction, in the first part and in the last scenes nothing can go wrong. A wrong
	# pin moves the clock there as well, he has just said so.
	desk = _reach("the bridge",_waits("pin:Cider"))
	desk.night.slip()
	desk.pass_by(3.)
	_same(desk.night.state.slips,{},"not in the introduction")
	minute = int(desk.night.time/60.)
	_same([_hears(desk,3.,"pin:Pine"),int(desk.night.time/60.)-minute],[["intro_nowhere"],1],"a wrong pin costs a minute there, too")
	_same([_hears(desk,3.,"pin:other"),int(desk.night.time/60.)-minute],[["intro_nowhere"],1],"and one beside everything none")
	_check("intro_let_me" in _hears(desk,4.,"pin:Bench"),"the third time he does it")
	desk.leave()
	desk = _reach("the last door",func(there) -> bool: return there.state.list=="door" and there.state.place=="poles")
	desk.night.slip()
	_same([desk.night.at_stake(),desk.night.state.lost],["",[]],"not on the way home")
	desk.leave()
	# A wrong pin at the desk is one as well, but no place is lost by a pin that means nothing.
	desk = _reach("Owen's pin",_waits("pin:School|there:ride"))
	_same(_hears(desk,3.,"pin:other"),["pin_wrong"],"a pin beside everything")
	_same(_hears(desk,5.,"pin:Pine"),["pin_wrong","slip_1"],"a wrong pin")
	_same([desk.night.at_stake(),desk.night.channel_of("t_slip_1_0"),desk.night.state.slips],["school","speaker",{"school":1}],"he says it out of the speaker")
	# Nobody is lost over a map. After two wrong ones he moves the pin himself.
	_same(_hears(desk,5.,"pin:Bench"),["pin_wrong","slip_2"],"another one")
	minute = int(desk.night.time/60.)
	_same(_hears(desk,9.,"pin:Kit"),["pin_let_me","owen_drive_none"],"and the third he takes over")
	night = desk.night
	_same([night.state.slips.school,night.has("school_pinned"),desk.stuck.back(),"Kit" in desk.stuck,night.state.lost,int(night.time/60.)-minute],[2,true,"School",false,[],1],"Owen can still be saved")
	for what in ["there:yard","there:ride","there:school"]: desk.do(what)
	desk.pass_by(6.)
	_same(desk.night.warning(),"The next mistake is Owen's last.","but nothing may go wrong any more")
	desk.leave()
	# The same in the open town, where two are waiting at once.
	desk = _reach("two pins",func(there) -> bool: return there.state.list=="" and there.state.place=="" and there._unpinned().size()>1 and there.at_stake()!="")
	var first: String = desk.night.at_stake()
	for area in ["Quarry","Ridge"]: _hears(desk,5.,"pin:"+area)
	_same([_hears(desk,6.,"pin:Exchange"),desk.night.has(first+"_pinned"),desk.night.slips(first),desk.night.state.lost],[["pin_let_me"],true,2,[]],"he takes over there as well")
	desk.leave()
	# An empty bottle in the shed: she has not set out yet.
	desk = _reach("the shed",func(there) -> bool: return there.state.list=="" and there.has("motel_called") and not there.has("bottle_full") and there.state.place=="")
	desk.do("there:yard")
	for i in 4:
		desk.night.say("shed_empty")
		desk.pass_by(5.)
	_same([desk.night.slips("motel"),desk.night.state.lost],[2,[]],"nobody is lost at the shed")
	desk.leave()
	# The clocks make up for something behind her back. That is nobody's minute.
	desk = _reach("the sheet",func(there) -> bool: return there.state.list=="home" and there.at_stake()!="")
	var spent: Dictionary = desk.night.state.spent.duplicate()
	desk.night.until(int(desk.night.time/60.)-13+7)
	desk.pass_by(4.)
	_same(desk.night.state.spent,spent,"a jump at the desk belongs to nobody")
	desk.leave()
	# The live water. The first time throws her back and is the warning, the second does not.
	desk = _called("school")
	desk.pass_by(3.)
	desk.night.say("school_shock")
	desk.pass_by(5.)
	_same([desk.night.slips("school"),desk.night.warning(),desk.night.state.deaths],[0,"",0],"the first shock costs nothing")
	desk.do("load")
	desk.night.say("school_shock")
	desk.pass_by(1.)
	_same([desk.night.state.died,desk.night.state.deaths],["shock",1],"the second does")
	desk.leave()
	# Begun in the first part, gone on in the whole game: from Owen on it can be lost.
	desk = _reach("the box",_waits("look:map|use:map"),"shut",true)
	_same([desk.night.first_part,desk.night.at_stake()],[true,""],"the first part")
	desk.first_part = false
	desk.do("load")
	_same(desk.night.first_part,true,"until the introduction is over")
	desk.night.start("school")
	_same(desk.night.first_part,false,"and then no more")
	desk.night.first_part = true
	desk.do("load")
	_same(desk.night.first_part,false,"nor after a load")
	desk.leave()

## The third mistake. It happens, and there is an empty seat on the way home.
func _too_late() -> void:
	var desk := _called("school")
	desk.pass_by(3.)
	var minute := int(desk.night.time/60.)-3
	for i in 3:
		desk.night.slip()
		desk.pass_by(3.)
	_check(desk.night.state.lost==["owen"] and desk.night.has("school_lost") and desk.night.has("school_done"),"Owen is lost")
	_same([desk.effects.get("ninth",0),desk.night.last_heard(),desk.night.over_here()],[1,"spark",true],"the ninth minute")
	desk.do("load")
	desk.pass_by(1.)
	desk.do("did:ninth")
	_check("lost_him" in _hears(desk,8.),"he has got him")
	var night = desk.night
	_same([night.state.list,night.state.spent.school,int(night.time/60.)-minute,night.goal()],["",9,9,"Go back to the truck."],"nine minutes are over")
	desk.do("there:ride")
	_same([night.refuses("ride>house"),night.refuses("ride>school"),night.refuses("ride>station"),night.goal()],[true,true,false,"Drive back to the station."],"first the sheet")
	_same(_hears(desk,12.).filter(func(scene): return scene!="t"),["ride_lost_owen"],"somebody sits in the radio")
	_same(_hears(desk,6.,"home"),["lost_sheet"],"the sheet")
	var said := _hears(desk,10.,"use:sheet")
	night = desk.night
	_same([said,night.state.sheet.size(),night.state.sheet[0].id,night.state.sheet[0].lost,night.state.guests],[["lost_after"],1,"owen",true,[]],"his name stands there, and he does not")
	_same(night.ringing,"beige","Cal calls")
	said = _hears(desk,4.,"beige")
	_same([said,desk.night.offered.keys()],[["cal_lost"],["fine","late"]],"did she get him")
	said = _hears(desk,12.,"say:late")
	night = desk.night
	_check("cal_late" in said and night._cal_knows(),"she tells him")
	_same([night.tape(),night.roll()],[night.CALLS.school[0],["walk_lost_owen","walk_you"]],"the recorder and the roll")
	_same([night._speakers().has("door_owen"),night._speakers().back()],[false,"door_lost_owen"],"he will stand outside")
	_check(night._whole("open").any(func(step): return "open_late" in step),"and Cal cannot sleep")
	desk.leave()
	# Without Dell the south door is not barred, and nobody asks her anything there.
	night = Real.new()
	night.state.lost = ["dell"]
	var door: Array = night._whole("door")
	_check(["set","barred",false] in door and not ["call","_password"] in door and door.any(func(step): return "inside_lyle" in step),"the door without Dell")
	night.state.lost = []
	door = night._whole("door")
	_check(["set","barred",true] in door and ["call","_password"] in door and door.any(func(step): return "inside_dell" in step),"and with him")

## What the host does after her death.
func _back(desk: Desk) -> void:
	var data: Dictionary = bytes_to_var(desk.marked)
	data.shift = desk.night.back_from(data.shift)
	data.queue = []
	desk.fetch(var_to_bytes(data))

## She dies out there. Twice she hears it nine minutes before, and nothing of it has happened.
func _dies() -> void:
	var desk := _called("school")
	var lifts: Dictionary = {}
	for time in 2:
		var then := [desk.night.state.sheet.size(),desk.night.state.lost.duplicate()]
		var minute := int(desk.night.time/60.)
		desk.night.die(["fall","water"][time])
		desk.pass_by(1.)
		_same([desk.effects.get("died",0),desk.night.state.deaths,desk.night.state.list],[time+1,time+1,"dying"],"she dies")
		desk.do("load")
		desk.pass_by(1.)
		_check(desk.effects.get("died",0)>=time+1,"and a save of that moment dies as well")
		_back(desk)
		lifts = {"list":desk.night.state.list,"place":desk.night.state.place,"goal":desk.night.goal()}
		desk.pass_by(1.)
		_same([lifts.list,lifts.place,desk.night.ringing,desk.night.goal()],["dead","","red","Pick up the red phone."],"the red phone rings")
		_check(int(desk.night.time/60.)<=minute,"and it is earlier")
		_same(desk.night.state.way,"","and nobody goes out before she has heard it")
		desk.do("red")
		desk.pass_by(1.)
		_same(desk.asked.back(),["self_fall","self_water"][time],"she hears herself")
		var said := _hears(desk,14.)
		_check("dead_%d" % (time+1) in said,"he is there: %s" % [said])
		desk.do("hangup")
		said += _hears(desk,10.)
		_check("dead_%d_more" % (time+1) in said,"and says what it was: %s" % [said])
		var night = desk.night
		_same([night.state.list,night.state.deaths,[night.state.sheet.size(),night.state.lost],night.has("school_done")],["",time+1,then,false],"nothing has happened yet")
		_check(night.state.way!="","and the door is open again")
		for what in ["there:yard","there:ride","there:school"]: desk.do(what)
		desk.pass_by(1.)
		_same([desk.night.state.place,desk.night.at_stake()],["school","school"],"she goes again")
	desk.night.die("shock")
	desk.pass_by(1.)
	_same([desk.night.state.list,desk.night.state.deaths],["lost",3],"the third time")
	desk.do("load")
	desk.pass_by(1.)
	desk.do("did:died")
	var said := _hears(desk,6.)
	_same([said,desk.night.offered.keys(),desk.night.goal(),desk.night.state.finale],[["lost_ring"],["out","me","hear"],"Say something.","black"],"she is at the other end")
	desk.do("say:me")
	desk.pass_by(30.)
	_same([desk.night.ending_id,desk.asked.slice(-3)],["lost",["lost_me","lost_desk","lost_you"]],"and nobody hears her")
	desk.leave()
	# Somebody is lost, and then she dies in the same place. He stays lost, and she writes him down.
	desk = _called("school")
	desk.pass_by(3.)
	for i in 3:
		desk.night.slip()
		desk.pass_by(3.)
	desk.do("did:ninth")
	_hears(desk,8.)
	desk.night.die("shock")
	desk.pass_by(1.)
	_back(desk)
	desk.pass_by(1.)
	desk.do("red")
	desk.pass_by(8.)
	if desk.receiver!="": desk.do("hangup")
	_hears(desk,10.)
	_same([desk.night.state.lost,desk.night.state.place,desk.night.state.list,desk.night.goal()],[["owen"],"","home","Write Owen down on the sheet."],"lost and died on one trip")
	desk.leave()
	# Where the minutes are her own.
	for row in [["kit","kit"],["exchange","valley"]]:
		desk = _called(row[0])
		for i in 3:
			desk.night.slip()
			desk.pass_by(3.)
		_same([desk.night.state.died,desk.night.state.deaths,desk.night.state.lost],[row[1],1,[]],"three mistakes in "+row[0])
		if row[0]=="exchange": _check("dam_1" in desk.asked and "dam_2" in desk.asked and not "slip_1" in desk.asked,"June counts there")
		_back(desk)
		_same([desk.night.slips(row[0]),desk.night.has("truck_lost")],[0,false],"the truck is there again")
		desk.leave()
	desk = _reach("Owen's call",func(night) -> bool: return "owen_go" in night.works.saying.map(func(entry: Dictionary) -> String: return entry.scene))
	desk.do("pin:School")
	desk.pass_by(2.)
	desk.do("say:way")
	desk.pass_by(8.)
	_same(["owen_pin" in desk.asked,desk.night.has("school_pinned"),desk.night.state.list],[false,true,""],"Owen's pin")
	desk.leave()
	desk = _reach("Alice's call",func(night) -> bool: return "alice_go" in night.works.saying.map(func(entry: Dictionary) -> String: return entry.scene))
	desk.do("pin:Bench")
	desk.do("load")
	var night = desk.night
	for i in 600:
		if night.state.list=="": break
		desk.pass_by(.5)
		if night.ringing and desk.receiver!=night.ringing: desk.do(night.ringing)
	_same([night.state.list,night.goal()],["","Put a pin for Ora Bell."],"Alice's pin is there")
	desk.do("pin:Bench")
	desk.pass_by(2.)
	_same([night.goal(),"pin_wrong" in desk.asked],["Put a pin for Ora Bell.",false],"nobody minds when it is lifted")
	desk.leave()

## Whom she can call too early, and what is not in the notebook of this night.
func _numbers() -> void:
	var desk := _reach("the open town",func(night) -> bool: return night.state.list=="" and night.state.place=="")
	var lines: Array = desk.night.takes("motel_early")
	_same(lines.map(func(id: String) -> String: return desk.night._rows[id].speaker),["Ora","Ora"],"Ora offers rooms")
	desk.do("dial:6211")
	desk.pass_by(3.)
	_same([desk.asked.back(),desk.receiver],["motel_early",""],"and hangs up")
	desk.do("archive")
	desk.do("map")
	_same([desk.night.state.seen.has("archive"),desk.night.state.seen.has("map")],[false,true],"the notebook")
	desk.leave()

## Saved, or left for the title, while it was black: she is there already, and nobody
## has said so yet.
func _dark() -> void:
	var desk := _reach("the way out",_waits("there:yard"))
	desk.night.state.place = "yard"
	desk.do("load")
	desk.pass_by(1.)
	_same([desk.night.waits_for(),desk.events.count("there:yard")],["place:box_lift",1],"she has come to the yard in the dark")
	desk.do("load")
	desk.pass_by(1.)
	_same(desk.events.count("there:yard"),1,"she comes to a place once")
	desk.do("place:box_lift")
	desk.pass_by(2.2)
	_same(desk.speaking(),true,"he speaks out of the booth")
	desk.night.state.place = ""
	desk.do("load")
	desk.tick(STEP)
	_same([desk.speaking(),desk.events.slice(-2)],[false,["heard:yard_lift","home"]],"the booth is out there, and she is at home")
	desk.do("help")
	_same([desk.night.goal(),desk.asked.back()],["Go down the hall and out into the yard again.","intro_hall_1"],"and he sends her out again")
	desk.do("there:yard")
	desk.pass_by(1.)
	_same([desk.asked.back(),desk.asked.count("yard_lift")],["yard_lift",2],"what she has not heard he says again")
	desk.leave()
	# She goes in for a while in each of these moments, and nothing is said meanwhile.
	for word in ["yard_lift","yard_seen","yard_key"]:
		desk = _reach(word,func(night) -> bool: return word in night.host.asked)
		desk.do("home")
		var said: int = desk.asked.size()
		desk.pass_by(20.)
		_same([desk.asked.size(),desk.night.goal()],[said,"Go down the hall and out into the yard again."],"in the station after "+word)
		desk.do("there:yard")
		desk.tick(STEP)
		_same(desk.asked.back(),word,"and there he begins it again")
		desk.leave()
	desk = _reach("a rescue",func(night) -> bool: return night.state.list=="" and night.state.aboard)
	desk.do("there:ride")
	desk.night.state.place = ""
	desk.do("load")
	_same([desk.night.state.list,desk.night.state.come],["home",["owen"]],"she has come home in the dark")
	desk.leave()

## Whoever speaks next door does not come along to the yard, and whoever sits in the
## truck speaks on when it stops.
func _left_behind() -> void:
	var desk := _desk()
	desk.night.say("room")
	desk.tick(STEP)
	desk.do("there:yard")
	_same([_take(desk),desk.speaking()],[["heard:room","there:yard"],false],"a voice of the station stays there")
	desk.do("there:ride")
	desk.night.board("dell")
	desk.night.say("room")
	desk.tick(STEP)
	desk.do("home")
	_same(desk.speaking(),true,"whoever comes along speaks on")
	desk.leave()

## The first part ends at the south door. From the first ring until then nothing of the
## yard comes up, and until then the door is shut.
func _first_part() -> void:
	var night := Real.new()
	var whole: Array = night._steps("handover")
	_same(night.first_part,false,"unless the host says so it is the whole night")
	_same(whole,night._whole("handover"),"and nothing is left out")
	night.first_part = true
	var part: Array = night._steps("handover")
	# What is left stands in the same order, and only what he says to the ring is different.
	var at := 0
	var new := []
	for step in part:
		var found := whole.find(step,at)
		if found<0: new.append(step)
		else: at = found+1
	_same(new,[["ring","beige","cal_ten","Answer the phone.",""]],"nothing is added but that")
	_same(part.slice(part.find(["say","intro_there"])+1),[["call","_again"],["set","open_line",true],["wait",3],["set","open_line",false],
		["set","mains",true],["mark"],["wait",2],["until",17],["ring","beige","cal_ten","Answer the phone.",""]]+whole.slice(-3),"from the light in her hand to Cal")
	for list in ["school","house"]: _same(night._steps(list),night._whole(list),"the other lists are the same")
	for word in ["yard","box","place:","booth","drainpipe"]: _same(str(part).contains(word),false,"a step names the "+word)
	for loading in [false,true]:
		var goals := []
		var tried := {}
		var seen := [0]
		var there := func(night_) -> bool:
			var desk_: Desk = night_.host
			if night_.state.way: return true
			_check(night_.state.box=="" and night_.state.place=="","out there something rings, or she is out there")
			if night_.goal() not in goals: goals.append(night_.goal())
			var here := "%s %d" % [night_.state.list,night_.state.step]
			if here in tried or not night_.state.speaker or desk_.speaking() or night_.busy(): return false
			tried[here] = true
			# At every step she tries the door, asks him, and goes on with a save.
			seen[0] += 1
			desk_.do("use:door")
			desk_.do("help")
			if loading: desk_.do("load")
			return false
		var desk := _reach("the end of the first part",there,"shut",true)
		_same([desk.night.state.way,desk.night.state.list,desk.night.goal(),desk.asked.count("owen_drive")],["station>yard","","Go out to the truck.",1],"after he has said where the truck is")
		_check(seen[0]>20,"she has tried the door %d times" % seen[0])
		var yard: Array = desk.asked.filter(func(scene: String) -> bool: return scene.begins_with("yard_") or scene.begins_with("intro_hall"))
		_same([yard,desk.asked.has("door_early")],[[],true],"not a word about the yard, but that it is too early")
		var saved: int = desk.asked.find("bus_seen")
		_same(desk.asked.slice(saved).has("door_early"),false,"and that only before the bus is saved")
		_same(desk.asked.slice(saved).has("door_later") and desk.asked.slice(desk.asked.find("owen_red")).count("owen_pin")>1,true,"then it is the phone, and the pin")
		for i in 3:
			desk.do("help")
			desk.pass_by(1.)
		_same(desk.asked.slice(-3),["intro_hall","intro_hall_1","intro_hall_3"],"and the way to the door")
		_check(not goals.any(func(goal: String) -> bool: return goal.contains("yard") or goal.contains("booth") or goal.contains("hall and") or goal.contains("bolt")),"a goal sends her out: %s" % [goals])
		_same(goals.has("Answer the phone.") and goals.has("Turn on your flashlight."),true,"the rest is there: %s" % [goals])
		desk.leave()
	# Such a save goes on in the whole game, from any moment.
	for when in ["use:flashlight|use:handset","did:torch","pin:School|there:ride"]:
		var desk := _reach(when,_waits(when),"shut",true)
		desk.do("load")
		_same([desk.night.first_part,desk.night.waits_for()],[true,when],"the night remembers it")
		desk.first_part = false	# The program is the whole game now.
		desk.do("load")
		for i in 9000:
			desk.tick(STEP)
			if desk.night.state.place=="school": break
			if desk.speaking() or desk.night.busy() or desk.night.jumping(): continue
			for event in _real_plan(desk,{"ending":"shut"},0.):
				if desk.night.state.place!="school": desk.do(event)
		_same([desk.night.state.place,desk.night.has("school_pinned")],["school",true],"and so she gets to the school")
		_same([desk.night.state.truck_key,desk.night.refuses("yard>ride")],[true,false],"the truck is open, although nobody has sent her for its key")
		desk.leave()

# Whole nights. ----------------------------------------------------------------

## What a night comes to, whichever way it went.
func _outcome(desk: Desk) -> Dictionary:
	var state: Dictionary = desk.night.state
	var flags: Array = state.flags.keys()
	flags.sort()
	return {"ending":state.ending_id,"flags":flags,"guests":state.guests,"aboard":state.aboard,
		"pad":state.pad.map(func(row): return [row.text,row.done]),"minute":int(desk.night.time/60.),"mains":state.mains,
		"past":desk.past.keys(),"left":state.get("queue",[]),"sheet":state.sheet.map(func(row): return row.id),
		"times":state.sheet.map(func(row): return row.time)}

## how: ending, answer, load ("event", "mark" or "tick", each place in the night once),
## hang (up in every sentence, once), hasty (waits for no word and no clock), help, idle, seed (that many things at random first).
func _play(kind: GDScript, how: Dictionary, label: String) -> Desk:
	_runs += 1
	var desk := Desk.new(kind.new())
	var dice := RandomNumberGenerator.new()
	dice.seed = int(how.get("seed",0))
	var wild: int = 70 if how.has("seed") else 0
	var been := {}
	var plan := []
	var idle := 0.
	var before := 0.
	var heard := 0
	desk.night.act("begin")
	for i in 60000:
		if desk.night.ending: break
		desk.tick(STEP)
		var night = desk.night
		if night.time<before: _fail(label+": time went back")
		if fmod(night.time,60.)>50.01 and not night.works.running: _fail(label+": a minute passed by itself")
		before = night.time
		var spot: String = night._spot()
		if night.state.get("step",1)==0 and not night.power: _fail(label+": it is dark at the beginning of "+spot)
		match how.get("load",""):
			"event":
				while desk.events.size()>heard and night.ending=="":
					var key := "%s %s" % [spot,desk.events[heard]]
					heard += 1
					if not _once(been,key): continue
					desk.do("load")
					_loads += 1
			"mark":
				if desk.marked and _once(been,spot):
					desk.fetch(desk.marked)
					_loads += 1
				desk.marked.clear()
			"tick":
				if i%7==0 and int(been.get(spot,0))<4:
					been[spot] = int(been.get(spot,0))+1
					desk.do("load")
					_loads += 1
		night = desk.night
		if how.has("hang") and desk.receiver and desk.queue and desk.queue[0].has("logged") and _once(been,desk.queue[0].id):
			desk.do("hangup")
			continue
		if wild>0:
			if dice.randf()<.25:
				wild -= 1
				desk.do(_anything(desk,dice))
			continue
		if (desk.speaking() or night.busy() or night.jumping()) and not how.has("hasty"):
			idle = 0.
			continue
		idle += STEP
		if idle<.35: continue
		if (how.has("help") or how.has("idle")) and _once(been,"%s %s" % [spot,night.goal()]):
			var minute := int(night.time/60.)
			var words := desk.asked.size()
			if how.has("idle"): desk.pass_by(600.)
			else:
				for each in 4:
					desk.do("help")
					desk.pass_by(1.)
			_check(night._spot()==spot,"%s: %s went on by itself" % [label,spot])
			_check(int(night.time/60.)==minute and desk.asked.size()-words<=(2 if how.has("idle") else 4),"%s: too much happened in %s" % [label,spot])
		if plan.is_empty(): plan = _sample_plan(desk,how) if night is Trial else _real_plan(desk,how,idle)
		if plan:
			desk.do(plan.pop_front())
			idle = 0.
		elif idle>150.:
			_fail("%s: waits for ever in %s" % [label,spot])
			break
	_check(desk.night.ending!="",label+": no end")
	# Whatever was asked for and not hung up on has been heard, once.
	if not (how.has("hang") or how.has("load") or how.has("seed")):
		_same(desk.done,desk.asked,label+": said and heard")
	desk.leave()
	return desk

func _alike(found: Dictionary, wanted: Dictionary, label: String) -> void:
	for each in wanted: _same(found[each],wanted[each],"%s: %s" % [label,each])

func _once(been: Dictionary, key: String) -> bool:
	if been.has(key): return false
	been[key] = 1
	return true

func _anything(desk: Desk, dice: RandomNumberGenerator) -> String:
	var night = desk.night
	var all := ["hangup","hangup","speaker","help","replay","load","load","skip","skip","did:sit","did:stand","look:map","use:sheet",
		"look:window","pin:School","dial:2174","dial:9","red","beige","wait:3","wait:12","fuse","fusebox","use:door"]
	if night.ringing: all += [night.ringing,night.ringing]
	for id in night.offered: all.append("say:"+id)
	if night.state.way: all.append("there:"+night.state.way.get_slice(">",1))
	if night.state.place: all.append("home")
	var what: String = all[dice.randi()%all.size()]
	return "" if night.state.place and what in ["red","beige","dial:2174","dial:9","look:map","speaker"] else what

func _sample_plan(desk: Desk, how: Dictionary) -> Array:
	var night = desk.night
	if night.state.place=="":
		if night.ringing and desk.receiver!=night.ringing: return [night.ringing]
	match night.state.beat:
		"bell": return ["speaker"] if desk.receiver=="beige" else []
		"map": return ["look:map"]
		"chair": return ["did:sit"]
		"question": return ["say:"+how.get("answer","yes")] if night.offered else []
		"red": return ["there:blank"] if night.state.way else []
		"shed":
			if not night.has("blank_done"): return ["there:blank","fusebox","fuse","fusebox"] if night.state.place=="" else ["fusebox","fuse","fusebox"]
			return ["home"]
	return ["home"] if night.state.place else []

func _real_plan(desk: Desk, how: Dictionary, idle: float) -> Array:
	var night = desk.night
	if night.ringing and desk.receiver!=night.ringing: return ["home"] if night.state.place else [night.ringing]
	if night.state.list=="": return _roam(night)
	var step: Array = night._step()
	match step[0] if step else "":
		"ask": return [step[2].get_slice("|",0)] if night.state.spoken or how.has("hasty") else []
		"until": return ["there:yard"] if how.has("hasty") and night.state.place=="poles" else []
		"offer": return ["say:"+night.offered.keys()[0]] if night.offered else []
		"call":
			match step[1]:
				"_knock":
					if how.ending=="shut": return ["did:turn_away"]
					return ["use:bolt"] if night.state.knock>=6 else []
				"_opened": return ["there:yard" if how.ending=="out" else "did:turn_away"]
				"_in_the_wall": return ["use:cord"] if night.state.knock>=2 else []
	return []

func _roam(night) -> Array:
	if night.state.aboard: return ["there:ride","there:yard","home"]
	var waiting: Array = night._open_calls()
	if waiting:
		var place: String = waiting[0]
		if night.state.place=="" and not night.has(place+"_pinned"): return ["pin:"+night.PLACES[place].area.get_slice("|",0)]
		return ["there:yard","there:ride","there:"+place,"job:"+place]+(["there:poles"] if place=="exchange" else [])
	if night.state.place: return ["home"]
	return ["did:sit"] if night.state.queue else []

func _trial() -> void:
	var plain := _outcome(_play(Trial,{},"sample"))
	_same([plain.ending,plain.flags,plain.sheet.size(),plain.pad],["sample",["blank_called","blank_done","blank_fuse"],1,[["No light in the shed. A fuse.",true]]],"the sample night")
	var ways := {"other answer":{"answer":"no"},"a load after every event":{"load":"event"},"a load at every retry point":{"load":"mark"},
		"a load all the time":{"load":"tick"},"hung up in every sentence":{"hang":true},"help everywhere":{"help":true},"ten minutes everywhere":{"idle":true}}
	for each in 60: ways["at random %d" % each] = {"seed":each+1}
	for each in ways: _alike(_outcome(_play(Trial,ways[each],"sample, "+each)),plain,"sample, "+each)

func _real() -> void:
	for ending in ["shut","open","out"]:
		var plain := _outcome(_play(Real,{"ending":ending},"night, "+ending))
		_same([plain.ending,plain.sheet.size()],[ending,6],"the night")
		for each in ["event","mark","tick"]:
			_alike(_outcome(_play(Real,{"ending":ending,"load":each},"night, %s, loads: %s" % [ending,each])),plain,"night, %s, loads: %s" % [ending,each])
		_alike(_outcome(_play(Real,{"ending":ending,"hang":true},"night, %s, hung up" % ending)),plain,"night, %s, hung up" % ending)
		# Whoever does not wait for the clocks writes another time on the sheet.
		plain.erase("times")
		_alike(_outcome(_play(Real,{"ending":ending,"hasty":true},"night, %s, in a hurry" % ending)),plain,"night, %s, in a hurry" % ending)
