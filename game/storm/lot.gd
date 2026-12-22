extends RefCounted
## Everything in the flooded lot that is neither a vehicle nor a tree. The
## models and both sheets come out of tools/storm/lot.py, which reads the
## survey in storm.gd and apron.gd.

const MODELS := preload("res://storm/lot.glb")
const SHEET := preload("res://storm/lot_sheet.png")
const RELIEF := preload("res://storm/lot_relief.png")

var works: MeshInstance3D
var wires: MeshInstance3D
var drift: MeshInstance3D
var drift_twin: MeshInstance3D

func build(world) -> void:
	var stock := MODELS.instantiate()
	works = world._add(stock.get_node("LotWorks").mesh,"County works",_coat(world,"night_lot"))
	world._mirror(works)
	wires = world._add(stock.get_node("LotWires").mesh,"Lines",world._weather("night_twig"))
	wires.material_override.render_priority = -4
	world._mirror(wires).material_override = world._orchard
	drift = world._add(stock.get_node("LotDrift").mesh,"Orchard drift",_coat(world,"night_drift"))
	# It rides on the mirror, so its twin stays at the waterline with it.
	drift_twin = world._mirror(drift)
	world._twins.erase(drift_twin)
	stock.free()

func rise(waterline: float) -> void:
	drift.position.y = waterline
	drift_twin.position.y = waterline

func _coat(world, name_: String) -> ShaderMaterial:
	var mat: ShaderMaterial = world._weather(name_,true)
	mat.set_shader_parameter("sheet",SHEET)
	mat.set_shader_parameter("relief",RELIEF)
	return mat
