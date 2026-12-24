extends "res://../tools/town/walk.gd"
## The walk scripts against the real night (night.gd) instead of the small stand-in
## of walk.gd: its scenes, clocks, answers and goals. The station is not there.
##	godot --headless --path game --fixed-fps 60 --disable-render-loop -s ../tools/town/motel_out/night.gd -- "ride>motel" --script=tools/town/motel_out/walk.txt

## Speaks the lines and passes on what is heard, as host.gd and main.gd do.
class Desk extends RefCounted:
	var walk
	var queue := []
	var left := 0.
	var town: get = _town
	func _town(): return walk.town.place if walk.town and is_instance_valid(walk.town) else null
	func speaking() -> bool: return not queue.is_empty()
	func heard(scene: String) -> void: walk.town.heard(scene)
	func remember(_key: String, _value: Variant) -> void: pass
	func recall(_key: String) -> Variant: return null
	func line(id: String, speaker: String, text: String) -> void:
		queue.append(id)
		print("SAY   %s  %s: %s" % [id,speaker,text])
	func tick(dt: float) -> void:
		if queue.is_empty(): return
		left -= dt
		if left>0.: return
		left = .6
		walk.night.finish_take(queue.pop_front())

class Real extends "res://town/night.gd":
	func on(event: String) -> void:
		print("EVENT ",event)
		super(event)
	func tick(dt: float) -> void:
		super(dt)
		if host: host.tick(dt)

func _story() -> RefCounted:
	var it := Real.new()
	var desk := Desk.new()
	desk.walk = self
	it.host = desk
	it.line.connect(desk.line)
	it.hush.connect(func(scenes: Array) -> void:
		for scene in scenes:
			for id in it.takes(scene): desk.queue.erase(id))
	it.go("")
	for id in ["school_called","school_done","house_called","house_done","motel_called","bottle_full"]: it.flag(id)
	it.state.place = "motel"
	it.act("begin")
	return it

func _answer(id: String) -> void:
	if not town.use("say:"+id): fail("Nobody listens to the answer "+id)
	night.offered = {}
	await _tick()

func _land(way: String, data: Variant = null) -> void:
	night.state.place = way.get_slice(">",1).get_slice(":",0)
	await super(way,data)
	night.act("there:"+night.state.place)

func _end() -> void:
	var s: Dictionary = night.state
	print("NIGHT %s, aboard %s, goal: %s" % [s.beat if s.beat else "open town",", ".join(s.aboard),night.objective])
	print("NIGHT flags: ",", ".join(s.flags.keys()))
	if "ora" not in s.aboard or not night.has("motel_done"): fail("Ora is not in the truck")
	night.host = null
	# Its own handler holds it.
	for each: Dictionary in night.hush.get_connections()+night.line.get_connections(): each.signal.disconnect(each.callable)
	await super()

## A save in the middle of Ora's call, once while she speaks and once with the answers on
## the screen. After the load the telephone rings and nothing else (saves-7 of HUNT.md).
var _rung := false
func _do(command: String) -> void:
	await super(command)
	if command!="use phone6" or _rung: return
	_rung = true
	await _wait(.3)
	if not night.works.saying.any(_hers): fail("Ora does not speak, the case cannot be tried")
	await _call_again()
	await super("wait quiet")
	if not night.offered.has("six_a"): fail("No answers on the screen, the case cannot be tried")
	await _call_again()

func _hers(each: Dictionary) -> bool: return each.scene.begins_with("six_phone")

func _call_again() -> void:
	var saved: Dictionary = str_to_var(var_to_str({"night":night.dump(),"place":town.dump()}))
	night.host.queue.clear()
	night.restore(saved.night)
	if not town.restore(saved.place): fail("The place did not come back")
	await _wait(.3)
	if night.works.saying.any(_hers): fail("Ora speaks out of a telephone that rings")
	if night.works.offer or night.offered: fail("Answers of a call that nobody has taken")
	await super._do("expect goal telephone")
	await super._do("use phone6")
