extends "res://../tools/town/walk.gd"
## The school with the night of the game, night.gd, in place of the stand-in of
## walk.gd. The station is left out: the night starts where the red phone has been
## heard and the pin sits. What she drives home to is played to its first bell.
##	tools/town/school/play.sh [script]

const WORD := .3	# Seconds for a line.

class Desk extends RefCounted:
	var night
	var town
	var queue := []
	var left := 0.
	var past := {}
	func sit(story) -> void:
		night = story
		night.host = self
		night.line.connect(func(id: String, speaker: String, text: String) -> void: queue.append({"id":id,"speaker":speaker,"text":text}))
		night.hush.connect(func(scenes: Array) -> void:
			var gone := []
			for scene in scenes: gone += night.takes(scene)
			queue = queue.filter(func(row: Dictionary) -> bool: return row.id not in gone))
	func speaking() -> bool: return not queue.is_empty()
	func heard(scene: String) -> void: town.heard(scene)
	func remember(key: String, value: Variant) -> void: past[key] = value
	func recall(key: String) -> Variant: return past.get(key)
	func tick(dt: float) -> void:
		if queue.is_empty(): return
		var row: Dictionary = queue[0]
		if not row.has("begun"):
			row.begun = true
			left = WORD
			var cue: String = night.cue_of(row.id)
			print("      ",night.channel_of(row.id),"  ",row.speaker,": ",row.text,"  <%s%s>" % [cue,", made by the place" if town.cue(cue) else ""] if cue else "")
		left -= dt
		if left<=0.: night.finish_take(queue.pop_front().id)

class Night extends "res://town/night.gd":
	var desk := Desk.new()
	func on(event: String) -> void:
		if not event.begins_with("still:"): print("NIGHT ",event)
		super(event)
	func tick(dt: float) -> void:
		super(dt)
		desk.tick(dt)

func _story() -> RefCounted:
	var it := Night.new()
	it.desk.sit(it)
	for flag in ["school_called","school_pinned"]: it.flag(flag)
	# Where main.gd stands once the pin sits.
	it.state.beat = "free"
	it.start("")
	return it

func _land(way: String, data: Variant = null) -> void:
	night.desk.town = town
	await super(way,data)
	night.act("begin")
	night.act("there:"+way.get_slice(">",1).get_slice(":",0))

func _end() -> void:
	night.desk.night = null
	night.host = null
	super()

func _answer(id: String) -> void:
	if not night.offered.has(id): return fail("No answer "+id)
	night.offered = {}
	if not town.use("say:"+id): night.act("say:"+id)
	await _tick()
