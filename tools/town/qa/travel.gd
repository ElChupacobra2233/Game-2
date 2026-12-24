extends SceneTree
## Does every way lead somewhere, and how long does a place take to come up?
##
##   godot --headless --path game -s ../tools/town/qa/travel.gd [-- slow=3000]
##
## From the station over every way that a place has, until all of them have been
## taken. Each must end in a place that exists and that knows this way: it says
## itself where somebody stands who comes by it. She stands on something there, no
## wall holds her, and some way leads out again. All nine places can be reached.
## The times are those of the processor, with nothing drawn. The best of all visits
## counts, because other programs run on this machine too. The last line is
## TRAVEL  ok  or  TRAVEL  NOT OK, and the exit code follows it.

const PLACES := ["yard","ride","poles","school","house","motel","cells","kit","exchange"]
const FIRST := ["station>yard","station>ride"]	# What night.gd opens at the door of the station.

class Night extends RefCounted:
	var state := {"place":"","radio":true}
	var history: Array[String] = []
	func act(_event: String) -> void: pass
	func has(_event: String) -> bool: return false

var town
var player
var bad := 0

func _initialize() -> void: _run.call_deferred()

func wrong(where: String, why: String) -> void:
	bad += 1
	if bad<=40: print("  %s: %s" % [where,why])

func _run() -> void:
	var slow := 3000
	for each in OS.get_cmdline_user_args():
		if each.begins_with("slow="): slow = int(each.get_slice("=",1))
	player = load("res://dispatcher.gd").new()
	root.add_child(player)
	town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = Night.new()
	town.wants_light = true
	var open: Array = FIRST.duplicate()
	var taken := {}
	var best := {}
	var out := {}
	while open:
		var way: String = open.pop_front()
		if taken.has(way): continue
		taken[way] = true
		var to := way.get_slice(">",1).get_slice(":",0)
		if to=="station": continue
		if not ResourceLoader.exists("res://town/%s/place.gd" % to):
			wrong(way,"there is no place called "+to)
			continue
		town.land(way)
		await physics_frame
		await physics_frame
		if town.where!=to:
			wrong(way,"does not end there")
			continue
		best[to] = minf(best.get(to,INF),1000.*town.took[to])
		out[to] = town.place.ways.map(func(each): return each.id)
		_arrived(way,to)
		open.append_array(out[to])
	for id: String in PLACES:
		if not out.has(id): wrong(id,"no way leads there")
		elif out[id].is_empty(): wrong(id,"no way leads out again")
		else:
			print("%-9s %5.0f ms   ways: %s" % [id,best[id],"  ".join(out[id])])
			if best[id]>slow: wrong(id,"takes %.1f seconds to come up" % (.001*best[id]))
	town.clear()
	print("TRAVEL  %s  %d ways taken, %d places, %d wrong" % ["NOT OK" if bad else "ok",taken.size(),out.size(),bad])
	town.free()
	player.free()
	await process_frame
	quit(1 if bad else 0)

func _arrived(way: String, to: String) -> void:
	var place = town.place
	# The same as for a way that nobody knows: then it was forgotten on this side.
	# A place with a single way in need not ask which one it was.
	var known: Dictionary = place.enter(way)
	var strange: Dictionary = place.enter("nowhere>"+to)
	var source: String = place.get_script().source_code
	if known==strange and not way.begins_with("station>") and "\"%s\"" % way not in source and "\"%s" % way.get_slice(">",0) not in source:
		wrong(way,"%s does not know it and puts her where everybody lands" % to)
	if place.drives():
		if player.torch.visible: wrong(way,"her flashlight burns at the wheel")
		return
	if way.begins_with("ride>") and to!="yard" and not player.torch.visible: wrong(way,"she gets out in the dark")
	var space := (player as Node3D).get_world_3d().direct_space_state
	var feet: Vector3 = place.to_global(known.at)
	var down := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.6,feet+Vector3.DOWN*1.2)
	down.exclude = [player.get_rid()]
	var ground := space.intersect_ray(down)
	if ground.is_empty(): wrong(way,"she stands on nothing at %s" % known.at)
	elif absf(ground.position.y-feet.y)>.35: wrong(way,"the ground is %.2f m away from her feet" % (ground.position.y-feet.y))
