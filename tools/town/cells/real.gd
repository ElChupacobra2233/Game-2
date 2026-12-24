extends "../walk.gd"
## The walk through the cells with the real night instead of the walker's stub:
##   WALK_FROM=$PWD DISPLAY=:44 godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
##     -s ../tools/town/cells/real.gd -- ride\>cells --script=tools/town/cells/walk.txt
## At the end it prints what the night has been asked to say and what it knows.

const Test := preload("../test_story.gd")

class Host extends Test.Desk:
	var walked
	func _town(): return walked.town
	func heard(scene: String) -> void: walked.town.heard(scene)		# As town/host.gd does.

var desk

func _story() -> RefCounted:
	var real = Test.Real.new()
	desk = Host.new(real)
	desk.walked = self
	real.state.place = "cells"
	return real

func _tick() -> void:
	await physics_frame
	if not is_instance_valid(town): return
	desk.tick(1./60.)
	town.frame(1./60.)

## "home": everybody aboard has been brought to the station, and she comes here again.
## The night itself is told only that; the way there and back is not played.
## ONLY=_06_,_07_ takes only pictures with one of these in their names. A picture is slow, walking is not.
## "setting calm on": Reduce flashes. "setting mirrors off", "setting casts off": as the options hand them on.
## "weigh": the heaviest things that are visible now.
## "ninth": it is black, and the place does what the host asks of it then.
func _do(command: String) -> void:
	var only := Array(OS.get_environment("ONLY").split(",",false))
	if command.begins_with("shot ") and not only.is_empty() and not only.any(func(part: String) -> bool: return part in command): return
	if command.begins_with("dark "):
		town.place._parts[command.trim_prefix("dark ")].shadow_enabled = false
		return
	if command.begins_with("setting "):
		town.set(command.get_slice(" ",1),command.get_slice(" ",2)=="on")
		if town.get(command.get_slice(" ",1))==null: fail("town.gd does not know "+command.get_slice(" ",1))
		return
	if command=="weigh":
		var by := {}
		for node: MeshInstance3D in town.place.find_children("*","MeshInstance3D",true,false):
			if not node.is_visible_in_tree() or not node.mesh: continue
			var up: Node = node
			while up.get_parent()!=town.place: up = up.get_parent()
			by[up.name] = by.get(up.name,0)+node.mesh.get_faces().size()/3
		var names := by.keys()
		names.sort_custom(func(a,b): return by[a]>by[b])
		for each in names.slice(0,14): print("WEIGH ",by[each]," ",each)
		return
	if command=="ninth":
		town.place.ninth()
		await _tick()
		return
	if command!="home":
		await super(command)
		return
	print("      home")
	town.go("cells>ride")
	await _until_there()
	night.state.aboard.clear()
	town.go("ride>cells")
	await _until_there()

func _end() -> void:
	print("REAL  asked for: ",", ".join(desk.asked))
	print("REAL  flags: ",night.state.flags.keys()," aboard: ",night.state.aboard," place: ",night.state.place)
	desk.leave()
	super()
