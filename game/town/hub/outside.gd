extends Node3D
## The pane of the south door for whoever stands on the step, a picture of its
## own. For the yard:
##
##	const Outside := preload("res://town/hub/outside.gd")
##	var pane := Outside.new()
##	add_child(pane)
##	pane.transform = ...	# The middle of the glass, +z towards the yard.
##	pane.someone(true)		# A shape halfway down the hall. It comes no closer.
const SIZE := Vector2(.782,.782)
const LAYER := 1024
var _made := ShaderMaterial.new()

func _init() -> void:
	name = "SouthPane"
	_made.shader = preload("res://town/hub/outside.gdshader")
	_made.set_shader_parameter("hall",preload("res://town/hub/hall.png"))
	_made.set_shader_parameter("beads",preload("res://world/finishes/pane_beads.png"))
	_made.set_shader_parameter("runs",preload("res://world/finishes/pane_runs.png"))
	var part := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = SIZE
	part.name = "Glass"
	part.mesh = mesh
	part.layers = LAYER
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = _made
	add_child(part)

func someone(there: bool) -> void: _made.set_shader_parameter("someone",float(there))

func morning(day: float) -> void: _made.set_shader_parameter("day",day)
