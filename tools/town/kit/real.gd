extends "../walk.gd"
## Walks through Kit's house with the real night behind it (game/town/night.gd), not
## with the stand-in of walk.gd. tools/town/kit/real.sh runs it. More commands:
##	night owen,alice      begin the free part of the night, with these in the station.
##	help                  key T: what he says, or that only the pipe knocks
##	save, load            the whole night goes through bytes, as in a save
##	river                 walk on past the broken rail until the current has had her
##	idle S                stand still so long and tell what happens by itself

class Desk:
	const PACE := .035		# Seconds a letter takes.
	var walk
	var night
	var queue := []
	var left := 0.
	var past := {}
	var town: get = _town
	func _town(): return walk.town if walk.town and walk.town.away() else null
	func sit(story) -> void:
		night = story
		night.host = self
		night.line.connect(_line)
		night.hush.connect(_hush)
		night.effect.connect(func(id: String) -> void: print("EFFECT ",id))
		night.checkpoint.connect(func() -> void: print("MARK"))
	func speaking() -> bool: return not queue.is_empty()
	func heard(scene: String) -> void: walk.town.heard(scene)
	func remember(key: String, value: Variant) -> void: past[key] = value
	func recall(key: String) -> Variant: return past.get(key)
	func _line(id: String, speaker: String, text: String) -> void: queue.append({"id":id,"speaker":speaker,"text":text})
	func _hush(scenes: Array) -> void:
		var gone := []
		for scene in scenes: gone += night.takes(scene)
		queue = queue.filter(func(row: Dictionary) -> bool: return row.id not in gone)
	func tick(dt: float) -> void:
		if queue.is_empty(): return
		if not queue[0].has("logged"):
			queue[0].logged = true
			left = clampf(queue[0].text.length()*PACE,.5,5.)
			var cue: String = night.cue_of(queue[0].id)
			var made: bool = cue!="" and walk.town.cue(cue)
			print("SAY   ",queue[0].id,"  ",queue[0].speaker,": ",queue[0].text,"  <"+cue+(", made by the place>" if made else ">") if cue else "")
		left -= dt
		if left<=0.: night.finish_take(queue.pop_front().id)

const DONE := {"owen":["school"],"alice":["house"],"ora":["motel"],"sol":["motel"],"dell":["cells"]}

var desk: Desk
var _all := PackedByteArray()
var _last := {}

func _story() -> RefCounted:
	desk = Desk.new()
	desk.walk = self
	return _new_night(["owen","alice","ora","sol","dell"])

func _end() -> void:
	night.host = null
	desk.night = null
	desk.walk = null
	super()

func _new_night(guests: Array) -> RefCounted:
	var story: RefCounted = load("res://town/night.gd").new()
	story.works = story.WORKS.duplicate(true)
	story.state.merge({"list":"","step":0,"speaker":true,"radio":true,"torch":true,"truck_key":true,"box":"","guests":guests.duplicate(),"way":"station>ride","place":"kit"},true)
	for who in guests:
		for place in DONE[who]:
			for word in ["_called","_there","_done"]: story.flag(place+word)
	desk.sit(story)
	return story

func _land(way: String, data: Variant = null) -> void:
	if not town.arrived.is_connected(_came): town.arrived.connect(_came)
	await super(way,data)
	if data==null: _came(town.where)

func _came(place: String) -> void:
	night.act("there:"+place if place else "home")
	print("NIGHT place ",place,", aboard ",night.state.aboard)

func _tick() -> void:
	await super()
	if not is_instance_valid(town) or night==null: return
	desk.tick(1./60.)
	if night.offered!=_last:
		_last = night.offered.duplicate()
		for id in _last: print("ASK   ",id,": ",_last[id])

func _answer(id: String) -> void:
	# As in host.gd: the place asked, or the story did.
	var before: Dictionary = night.offered
	if town.use("say:"+id):
		if night.offered==before: night.offered = {}
	else: night.act("say:"+id)
	await _tick()

## The line under the picture, as the host puts it together.
func _aim() -> String:
	var here: String = town.goal() if town.away() else ""
	return here if here!="" else night.goal()

func _do(command: String) -> void:
	var word := command.get_slice(" ",0)
	var rest := command.substr(word.length()).strip_edges()
	match word:
		"night":
			var flags: Dictionary = night.state.flags
			night.host = null
			night = _new_night(Array(rest.split(",",false)))
			town.night = night
			town.place.night = night
		"help":
			while night.busy(): await _tick()
			var ok: bool = night.help()
			print("HELP  goal \"",_aim(),"\" -> ","he answers" if ok else "nothing at all")
			await _wait(.3)
			while night.busy(): await _tick()
		"river":
			await _look("1.,-1.6,-9.")
			_key(player.keys.forward,true)
			for i in 180:
				await _tick()
				if town.travelling: break
			_key(player.keys.forward,false)
			if not town.travelling and night.state.deaths==0: fail("The river lets her stand at "+_where(player.global_position))
			while town.travelling: await _tick()
			print("RIVER she stands at ",_where(player.global_position),", deaths ",night.state.deaths)
		"idle":
			print("IDLE  goal \"",_aim(),"\", keys ",night.keys())
			await _wait(rest.to_float())
		"save":
			_all = var_to_bytes({"night":night.dump(),"town":town.dump(),"queue":desk.queue})
			print("SAVED ",_all.size()," bytes, goal \"",_aim(),"\"")
		"load":
			var data: Dictionary = bytes_to_var(_all)
			night.host = null
			night = load("res://town/night.gd").new()
			desk.sit(night)
			night.restore(data.night)
			desk.queue = night.restored_speech(data.queue,[])
			town.night = night
			if not town.restore(data.town): fail("The place did not come back")
			night.act("begin")
			for i in 6: await _tick()
			var again: Dictionary = town.dump()
			if str(again.data)!=str(data.town.data): fail("dump() gives something else after restore():\n  %s\n  %s" % [data.town.data,again.data])
			if again.at.distance_to(data.town.at)>.25: fail("Came back at %s and not at %s" % [again.at,data.town.at])
			print("LOADED goal \"",_aim(),"\"")
		_: await super(command)
