extends Node3D
## A planted fingertip, in metres from the actual contact on the raised switch.
const MODEL := preload("res://desk/press.glb")
const SKIN := preload("res://desk/press.gdshader")
const CLOTH := preload("res://desk/pencil/writing.gdshader")
const GRAIN := preload("res://desk/hand_fibers.png")
const CUTIS := preload("res://desk/pores.png")
const LINES := preload("res://desk/pencil/dermis.png")
const VEINS := preload("res://desk/pencil/surface.png")
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool"]
const WRIST := Vector3(.155,.044,-.022)
const MCP := Vector3(.078,.043,-.026)
var _materials := {}
var _lit := false
var _ceiling := false
var _sleeve: MeshInstance3D
var _hand: MeshInstance3D

func _ready() -> void:
	name = "Finger"
	visible = false
	var pose := MODEL.instantiate()
	add_child(pose)
	_hand = pose.get_node("Grip")
	_hand.lod_bias = 2.15
	_sleeve = pose.get_node("Sleeve")
	_sleeve.position = WRIST
	var axis := (WRIST-MCP).normalized()
	var across := axis.cross(Vector3(0.,1.,-.118)).normalized()
	_sleeve.basis = Basis(across,axis.cross(across),axis)
	for part in [_hand,_sleeve]:
		for i in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			var mat := ShaderMaterial.new()
			if key in ["Palm","Nail"]:
				mat.shader = SKIN
				mat.set_shader_parameter("cutis",CUTIS)
				mat.set_shader_parameter("nail",key=="Nail")
				mat.set_shader_parameter("dermis",LINES)
				mat.set_shader_parameter("marbling",VEINS)
			else:
				mat.shader = CLOTH
				mat.set_shader_parameter("part",PARTS.find(key))
				mat.set_shader_parameter("fibers",GRAIN)
				mat.set_shader_parameter("lit",false)
			_materials[key] = mat
			part.set_surface_override_material(i,mat)

func place(tip: Vector3, basis_at_cap: Basis, turn: float, bend: float, pressure: float, lit: bool, ceiling: bool) -> void:
	global_transform = Transform3D(basis_at_cap*Basis(Vector3.UP,turn),tip)
	if _ceiling!=ceiling:
		_ceiling = ceiling
		for key in ["Palm","Nail"]:
			_materials[key].set_shader_parameter("ceiling",ceiling)
	if _lit!=lit:
		_lit = lit
		for key in _materials:
			_materials[key].set_shader_parameter("lit",lit)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("force",pressure)
		_materials[key].set_shader_parameter("flex",bend)
	visible = true
