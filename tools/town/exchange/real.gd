extends "res://../tools/town/walk.gd"
## The exchange inside the real night. qa/desk.gd plays town/night.gd up to the drive there, then
## somebody walks through the real place with that very story, and the desk plays on to the ending.
##
##     godot --headless --path game -s ../tools/town/exchange/real.gd -- exchange --script=../tools/town/exchange/real.txt [--order=kit]
##
## --order is who is fetched last, cells or kit: the two orders in which the exchange can come.
## --ending is shut, open or out. Without a picture and without a sound.

class Host extends "res://../tools/town/qa/desk.gd":
	var town
	var spoken := ""
	func where() -> String: return town.where if town else place
	func heard(scene: String) -> void:
		super(scene)
		if town and is_instance_valid(town): town.heard(scene)
	func go(way: String) -> void:
		if town: town.go(way)
		else: super(way)
	## What main.gd and host.gd do in every frame while she is out there.
	func frame(dt: float) -> void:
		night.tick(dt)
		if rows and rows[0].id!=spoken:
			spoken = rows[0].id
			print("SAY   ",rows[0].speaker,": ",rows[0].text)
			var cue: String = night.cue_of(spoken)
			if cue: town.cue(cue)
		_speak(dt)

var host: Host
var order := "kit"
var ending := "shut"
var _moment := {}

func _story() -> RefCounted:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--order="): order = arg.trim_prefix("--order=")
		elif arg.begins_with("--ending="): ending = arg.trim_prefix("--ending=")
	for number in 60:
		host = Host.new(number)
		host.ends = ending
		host.open()
		var fetched: Array[String] = []
		for i in 3000:
			if host.over() or (host.night.has("exchange_called") and host.place=="ride" and host.quiet()): break
			host.settle()
			if host.night.works.bells and host.night.ringing=="": host.wait(3.)
			if not host.go_on(): host.wait(11.)
			for each in ["school","house","motel","cells","kit"]:
				if each not in fetched and host.night.has(each+"_done"): fetched.append(each)
		if not host.over() and fetched.size()==5 and fetched[-1]==order:
			print("REAL  player %d, fetched %s, the sheet has %d names, %s" % [number,", ".join(fetched),host.night.state.sheet.size(),host.clock()])
			return host.night
		host.close()
	fail("Nobody comes to the exchange with %s last" % order)
	return Stub.new()

func _land(way: String, data: Variant = null) -> void:
	host.town = town
	town.arrived.connect(_come)
	await super("ride>exchange",data)
	_come("exchange")

func _come(place: String) -> void:
	host.place = place
	night.state.place = place
	print("REAL  there:",place)
	night.act("there:"+place if place else "home")

func _tick() -> void:
	await physics_frame
	if not is_instance_valid(town): return
	if host.town: host.frame(1./60.)
	town.frame(1./60.)

## As host.gd gives an answer on.
func _answer(id: String) -> void:
	if not town.use("say:"+id): night.act("say:"+id)
	await _tick()

func _do(command: String) -> void:
	if command.begins_with("--"): return	# Mine, _story() has read it.
	if command.begins_with("expect") and _board(command.trim_prefix("expect").strip_edges()): return
	match command:
		"save":
			_moment = str_to_var(var_to_str({"town":town.dump(),"night":host.save()}))
		"load":
			var had: Array = night.state.flags.keys()
			had.sort()
			host.load_from(_moment.night)
			night = host.night
			town.night = night
			if not town.valid(_moment.town): fail("The save would be refused")
			if not town.restore(_moment.town.duplicate(true)): fail("The place did not come back")
			for i in 6: await _tick()
			if str(town.dump().data)!=str(_moment.town.data): fail("dump() gives something else after restore()")
			var now: Array = night.state.flags.keys()
			now.sort()
			if now!=had: fail("Flags then %s, now %s" % [had,now])
		_: await super(command)

## What the board shows and says: expect answers N, voice SCENE, no voice, name ID TEXT, hint SCENE, siren N, slips N.
func _board(what: String) -> bool:
	var word := what.get_slice(" ",0)
	var rest := what.substr(word.length()).strip_edges()
	var is_: String
	var speech := []
	for entry in night.works.saying: speech.append(entry.scene)
	match word:
		"answers": is_ = str(night.offered.size())
		"voice": is_ = rest if rest in speech else ",".join(speech)
		"silence":
			rest = ""
			for scene in speech: if scene.begins_with("line_"): is_ += scene+" "
			for row in host.rows: if row.id.begins_with("t_line_"): is_ += row.id+" "
		"name":
			is_ = town.word(rest.get_slice(" ",0))
			rest = rest.substr(rest.get_slice(" ",0).length()).strip_edges()
		"hint": is_ = ",".join(town.hints())
		"siren": is_ = str(town.place.valley._next)
		"slips": is_ = str(night.slips("exchange"))
		_: return false
	if is_!=rest: fail("%s: wanted \"%s\", it is \"%s\"" % [word,rest,is_])
	return true

## What is left of the night without a place: the way home, the door and the ending.
func _end() -> void:
	for fault in host.faults: fail(fault)
	if town.where=="poles":
		print("REAL  the story is at %s, goal \"%s\"" % [host.here(),night.goal()])
		if night.state.list!="door": fail("The last hour does not begin on the poles")
		host.town = null
		var steps_left := 3000
		while not host.over() and steps_left>0:
			steps_left -= 1
			if not host.go_on(): host.wait(11.)
		if not host.over(): fail("The night does not end: "+host.facts())
		elif night.ending_id!=ending: fail("The ending is %s" % night.ending_id)
		print("REAL  ending %s, %d names, %s, %d faults" % [night.ending_id,night.state.sheet.size(),host.clock(),host.faults.size()])
		for fault in host.faults: fail(fault)
	else: fail("The walk ends in "+town.where)
	host.town = null
	await super()
	host.close()
