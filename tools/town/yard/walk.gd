extends "../walk.gd"
## The walk tool with three more words for the yard, which reads the story's state:
##	state KEY VALUE		as the story would put it: state box "ringing"
##	expect said SCENE	he has been asked for that scene since the last time
##	expect unsaid SCENE	he has not
##	expect told EVENT	the yard has told it since the last time
## With STATION=1 in the environment the real rooms stand behind the windows.

class Heard extends "../walk.gd".Stub:
	var told := {}
	var said := {}
	func say(scene: String) -> void:
		said[scene] = true
		super(scene)
	func tell(word: String) -> void:
		told[word] = true
		super(word)

func _story() -> RefCounted: return Heard.new()

func _land(way: String, data: Variant = null) -> void:
	await super(way,data)
	get_first_node_in_group("storm").empty_lot(true)
	if OS.get_environment("STATION")=="" or root.has_node("Rooms"): return
	var rooms := Node3D.new()
	rooms.name = "Rooms"
	root.add_child(rooms)
	for part in ["res://world/station.gd","res://desk/desk.gd"]:
		var unit: Node3D = load(part).new()
		rooms.add_child(unit)
		for i in 2: unit.sync({"time":50.,"power":true,"rain":.75,"horror":0,"lamp":true,"watching":true,
			"lights":true,"reflections":true,"operator_position":player.global_position,"screen":"","modal":""})
	root.find_child("OperatorChair",true,false).sync({},true)
	town.place.shell.sitter._mode = "?"
	town.place._was = "?"
	for i in 4: await _tick()

func _do(command: String) -> void:
	if not command.begins_with("state "):
		await super(command)
		return
	print("      ",command)
	var key := command.get_slice(" ",1)
	night.state[key] = str_to_var(command.substr(7+key.length()))
	town.place._show()
	await _tick()

func _expect(what: String) -> void:
	var kind := what.get_slice(" ",0)
	if kind=="told":
		if not night.told.erase(what.get_slice(" ",1)): fail("Nobody was told "+what.get_slice(" ",1))
	elif kind=="said":
		if not night.said.erase(what.get_slice(" ",1)): fail("Nobody said "+what.get_slice(" ",1))
	elif kind=="unsaid":
		if night.said.has(what.get_slice(" ",1)): fail("Somebody said "+what.get_slice(" ",1))
	elif kind=="state":
		var key := what.get_slice(" ",1)
		var wanted: Variant = str_to_var(what.substr(7+key.length()))
		if night.state.get(key)!=wanted: fail("%s is %s" % [key,night.state.get(key)])
	else: super(what)
