extends SceneTree
## What only a real graphics card does, and no other test would see: before the title everything
## that the station has is drawn once (world/rehearsal.gd), and before she sees a place everything
## that is there or hangs on her eyes (town/warm.gd). Here it is done without a card, first with the
## game as it is shipped and then with the hands of town/held switched on.
##
##   godot --headless --fixed-fps 60 --path game --audio-driver Dummy -s ../tools/town/qa/rehearse.gd -- --rehearse
##
## A thing that goes while the renderer is still told about it takes the whole program with it. So
## the last line counts, REHEARSE  ok, and the exit code follows it.

const Rehearsal := preload("res://world/rehearsal.gd")
const Warm := preload("res://town/warm.gd")
const PLACE := "cells"	# There are real lamps in it.
var bad := 0

func _init() -> void: _run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("        " if ok else "FAIL    ",what)

func _run() -> void:
	check(Rehearsal.wanted(self),"asked to prepare without a card")
	for hands in ["0","1"]:
		OS.set_environment("HWH_HELD",hands)
		await _start(hands=="1")
	await preload("silent.gd").wait(self)
	print("REHEARSE  %s  %d wrong" % ["NOT OK" if bad else "ok",bad])
	quit(1 if bad else 0)

func _start(hands: bool) -> void:
	print("------- ","with the hands" if hands else "as it is shipped")
	Warm.told.clear()
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	var told := {}
	while not g.ui_ready:
		for layer in g.get_children():
			if layer is Rehearsal: told = layer.told
		await process_frame
	check(told.size()>400,"the title is there, %d things were drawn before it" % told.size())
	g.begin_night()
	for i in 900:
		if g.open_town and g.in_game and g.mode=="play" and not g.town.travelling: break
		await process_frame
	var held = g.town.held
	check((held!=null)==(hands or load("res://town/held/held.gd").SHOWN),"her hands are %s" % ("there" if held else "not there"))
	check(g.town.land("station>"+PLACE),"she stands in "+PLACE)
	for i in 900:
		if not g.town.travelling: break
		await process_frame
	check(not g.town.travelling and Warm.told.size()>40,"%d things were drawn before she saw it" % Warm.told.size())
	if held:
		for part: MeshInstance3D in [held._arms,held._torch]+held._right.values()+[held._beam]:
			var item := part.get_instance()
			check(Warm.told.has(item) and Warm.told[item]==part.is_visible_in_tree(),"%s was among them" % part.mesh.resource_path.get_file() if part.mesh.resource_path else "the beam was among them")
	g.town.clear()
	for i in 12: await process_frame
	g.queue_free()
	for i in 30: await process_frame
