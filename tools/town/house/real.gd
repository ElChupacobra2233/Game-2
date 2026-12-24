extends "res://../tools/town/walk.gd"
## The walk through Alice's house with the real night (game/town/night.gd) in place of
## the stand-in: from the moment the truck stops until the names are due on the sheet.
## Up to there the night is played in a hurry, without rooms. See real.sh.
##	ORDER=first		Alice before Ora
##	ORDER=second	Ora is at the station already

const Story := preload("res://../tools/town/test_story.gd")
const Real := preload("res://town/night.gd")

var receiver := ""
var queue := []			# What is still to be said. The first one is being spoken.
var left := -1.
var past := {}
var _kept := {}
var _last := "house"

func _story() -> RefCounted:
	var before := Story.Desk.new(Real.new())
	before.night.act("begin")
	var second := OS.get_environment("ORDER")=="second"
	var there := false
	for i in 60000:
		before.tick(.1)
		var it = before.night
		if before.speaking() or it.busy() or it.jumping(): continue
		if it.ringing and before.receiver!=it.ringing:
			before.do("home" if it.state.place else it.ringing)
			continue
		if it.state.list!="":
			var step: Array = it._step()
			if step and step[0]=="ask" and it.state.spoken: before.do(step[2].get_slice("|",0))
			elif step and step[0]=="offer" and it.offered: before.do("say:"+it.offered.keys()[0])
			continue
		var open: Array = it._open_calls()
		if it.state.aboard: before.do("home")
		elif "house" in open and "motel" in open and not it._unpinned().is_empty(): before.do("pin:"+it.PLACES[it._unpinned()[0]].area.get_slice("|",0))
		elif "house" in open and (it.has("motel_done") if second else it.has("motel_called")):
			before.do("there:yard")
			before.do("there:ride")
			there = true
			break
		elif open:
			for each in ["there:yard","there:ride","there:"+open[-1],"job:"+open[-1]]: before.do(each)
		elif it.state.place: before.do("home")
		elif it.state.queue: before.do("did:sit")
	if not there: fail("The night never came to Alice's house")
	var data: Dictionary = bytes_to_var(before.save())
	before.leave()
	var story := _sit(data.shift)
	print("REAL  %s, on the sheet %s, flags %s" % [_clock(story),story.state.sheet.size(),", ".join(story.state.flags.keys())])
	return story

func _clock(story) -> String:
	var minutes := 23*60+47+int(story.time/60.)
	return "%02d:%02d" % [minutes/60%24,minutes%60]

func _sit(data: Dictionary) -> RefCounted:
	var story := Real.new()
	story.host = self
	story.line.connect(_line)
	story.hush.connect(_hush)
	story.dropped.connect(func() -> void: night.act("hangup"))
	story.restore(data)
	queue = story.restored_speech([],[])
	left = -1.
	story.act("begin")
	return story

func _end() -> void:
	night.host = null
	queue.clear()
	await super()

# What host.gd does for the night.

func speaking() -> bool: return not queue.is_empty()
func heard(scene: String) -> void:
	print("HEARD ",scene)
	if town: town.heard(scene)
func remember(key: String, value: Variant) -> void: past[key] = value
func recall(key: String) -> Variant: return past.get(key)
func _line(id: String, speaker: String, text: String) -> void: queue.append({"id":id,"speaker":speaker,"text":text})
func _hush(scenes: Array) -> void:
	var gone := []
	for scene in scenes: gone += night.takes(scene)
	if queue and queue[0].id in gone: left = -1.
	queue = queue.filter(func(row: Dictionary) -> bool: return row.id not in gone)

func _tick() -> void:
	await super()
	if not is_instance_valid(town) or night==null: return
	if town.where!=_last and not town.travelling:
		_last = town.where
		night.act("there:"+_last if _last else "home")
		print("REAL  %s at %s" % [_clock(night),_last if _last else "the station"])
	if queue.is_empty(): return
	if left<0.:
		left = clampf(queue[0].text.length()/15.,1.2,8.)
		var cue: String = night.cue_of(queue[0].id)
		var made: bool = cue!="" and town.cue(cue)
		print("      ",queue[0].speaker,": ",queue[0].text,"  <made by the place>" if made else "")
	left -= 1./60.
	if left<=0.:
		left = -1.
		night.finish_take(queue.pop_front().id)

func _land(way: String, data: Variant = null) -> void:
	await super(way,data)
	night.act("there:"+town.where)

func _answer(id: String) -> void:
	var asked: Dictionary = night.offered.duplicate()
	if town.use("say:"+id):
		if night.offered==asked: night.offered = {}
	else: night.act("say:"+id)
	await _tick()

func _do(command: String) -> void:
	match command.get_slice(" ",0):
		"save": _kept = bytes_to_var(var_to_bytes({"shift":night.dump(),"queue":queue}))
		"board":
			var who := command.get_slice(" ",1)
			if not who in night.state.aboard: fail("%s is not aboard: %s" % [who,night.state.aboard])
		"home":
			town.clear()
			town.where = ""
			night.act("home")
			for i in 60: night.tick(1./60.)
			print("REAL  home: list %s, step %s, goal %s" % [night.state.list,night._step(),night.goal()])
			if night.state.list!="home" or not "alice" in night.state.come: fail("The night does not take Alice in")
			return
		"night_goal":
			print("REAL  goal: ",night.goal(),"  mistakes: ",night.slips("house"),"  her door: ",town.place.words.get("knob",""),"  stair: ",town.place.get("stair"))
			return
	if command.begins_with("board"): return
	await super(command)

## The night is thrown away and comes back out of its own save, like the place.
func _load() -> void:
	if _saved.is_empty(): return fail("Nothing was saved")
	night.host = null
	night = _sit(_kept.shift)
	queue = night.restored_speech(_kept.queue,[])
	_saved.state = night.state
	town.night = night
	await super()
	night.state = _saved.state
