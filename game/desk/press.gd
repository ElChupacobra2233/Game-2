extends Node3D
## A planted fingertip, in metres from the actual contact on the raised switch.
const MODEL := preload("res://desk/press.glb")
const SKIN := preload("res://desk/press.gdshader")
const Flesh := preload("res://desk/skin.gd")
const CLOTH := preload("res://desk/pencil/writing.gdshader")
const GRAIN := preload("res://desk/hand_fibers.png")
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool"]
const WRIST := Vector3(.1510,.0433,-.0211)
const ARM := Vector3(.077,.001,.004)		# The way the forearm leaves it.
var model: PackedScene = MODEL
var pose := "point"		# Its joints in skin_joints.gd.
var wrist := WRIST
var arm := ARM
var _materials := {}
var _sleeve: MeshInstance3D
var _hand: MeshInstance3D

func _ready() -> void:
	name = "Finger"
	visible = false
	var made := model.instantiate()
	add_child(made)
	_hand = made.get_node("Grip")
	_hand.lod_bias = 2.4
	_sleeve = made.get_node("Sleeve")
	_sleeve.position = wrist
	_sleeve.basis = _along(arm)
	for part in [_hand,_sleeve]:
		for i in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			var mat := ShaderMaterial.new()
			if key in ["Palm","Nail"]:
				mat = Flesh.finish(SKIN,key)
				Flesh.hinge(mat,pose)
			else:
				mat.shader = CLOTH
				mat.set_shader_parameter("part",PARTS.find(key))
				mat.set_shader_parameter("fibers",GRAIN)
			_materials[key] = mat
			part.set_surface_override_material(i,mat)

	_wrist(arm)

static func _along(way: Vector3) -> Basis:
	var axis := way.normalized()
	var across := axis.cross(Vector3(0.,1.,-.118)).normalized()
	return Basis(across,axis.cross(across),axis)

## Seat the skin in the sleeve. way is the way the wrist was modelled.
func _wrist(way: Vector3) -> void:
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("hem",_sleeve.basis)
		_materials[key].set_shader_parameter("joint",_sleeve.position)
		_materials[key].set_shader_parameter("arm",way.normalized())

## rise lifts the forearm off the plane of the switches, about the fingertip.
func place(tip: Vector3, basis_at_cap: Basis, turn: float, bend: float, pressure: float, rise := 0.) -> void:
	global_transform = Transform3D(basis_at_cap*Basis(Vector3.UP,turn)*Basis(Vector3.BACK,rise),tip)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("force",pressure)
		_materials[key].set_shader_parameter("flex",bend)
	visible = true
