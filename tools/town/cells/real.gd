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

func _end() -> void:
	print("REAL  asked for: ",", ".join(desk.asked))
	print("REAL  flags: ",night.state.flags.keys()," aboard: ",night.state.aboard," place: ",night.state.place)
	desk.leave()
	super()
