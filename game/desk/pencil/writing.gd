extends Node3D
## The point of the red pencil follows the actual stroke on the folded paper.
## The hand, cuff and wood are one local pose with a compliant wrist.
const MODEL := preload("res://desk/pencil/writing.glb")
const FIBERS := preload("res://desk/hand_fibers.png")
const DERMIS := preload("res://desk/pencil/dermis.png")
const POROSITY := preload("res://desk/pores.png")
const SKIN := preload("res://desk/pencil/surface.png")
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool","Wax","Vellus"]
const WRIST := Vector3(.143,.030,.046)
const MCP := Vector3(.100,.043,-.011)
const HOVER := .013
var _rig: Node3D
var _hand: MeshInstance3D
var _sleeve: MeshInstance3D
var _materials := {}
var _rest: Basis
var _tip := Vector3.ZERO
var _last := Vector3.ZERO
var _pressure := .0
var _held := false
var _clearance := .0
var _down := false
var _clock := .0
var _incline := Vector2.ZERO
var _motion := 1.
var _lit := true

func _ready() -> void:
	name = "Chinagraph"
	visible = false
	_rig = MODEL.instantiate()
	add_child(_rig)
	_hand = _rig.get_node("Grip")
	_hand.lod_bias = 2.39
	_sleeve = _rig.get_node("Sleeve")
	_sleeve.lod_bias = 1.48
	_sleeve.position = WRIST
	_sleeve.custom_aabb = AABB(Vector3.ONE*-.94,Vector3.ONE*1.88)
	var axis := (WRIST-MCP).normalized()
	var across := Vector3(-.030,.048,.021)
	across = (across - axis*axis.dot(across)).normalized()
	_rest = Basis(across,axis.cross(across),axis)
	_sleeve.basis = _rest
	for part in [_hand,_sleeve,_rig.get_node("Pencil")]:
		for i in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			var mat := ShaderMaterial.new()
			if key=="Vellus":
				mat.shader=preload("res://desk/pencil/vellus.gdshader")
			else:
				mat.shader = preload("res://desk/pencil/writing.gdshader")
				mat.set_shader_parameter("fibers",FIBERS)
				mat.set_shader_parameter("part",PARTS.find(key))
				mat.set_shader_parameter("dermis",DERMIS)
				mat.set_shader_parameter("cutis",POROSITY)
				mat.set_shader_parameter("marbling",SKIN)
			_materials[key] = mat
			part.set_surface_override_material(i,mat)

func place(tip: Vector3, down: bool, active: bool, clearance := .0) -> void:
	if not active:
		visible = false
		_held = false
		return
	if not _held:
		_pressure = 1. if down else .0
		_last = tip
		_incline = Vector2.ZERO
		_clock = .0
		_held = true
	_tip = tip
	_down = down
	_clearance = clearance if is_finite(clearance) else .0
	visible = true

func advance(delta: float, hands: bool, motion: float, lit: bool) -> void:
	if not _held:
		return
	_motion = motion
	_hand.visible = hands
	_sleeve.visible = hands
	if _lit != lit:
		_lit = lit
		for key in _materials:
			_materials[key].set_shader_parameter("lit",lit)
	if delta<=.0:
		_pose()
		return
	var movement := _tip-_last
	_last = _tip
	_clock = fmod(_clock+delta*1.73,TAU)
	_pressure = move_toward(_pressure,1. if _down else .0,delta*14.)
	var speed := Vector2(movement.x,movement.z)*(.011/maxf(.001,delta))
	_incline = _incline.lerp(speed.limit_length(.09),1.-exp(-delta*17.))
	_pose()

func _pose() -> void:
	# Pin the point under the pad even at 20 fps. The digits compress a
	# fraction after contact. Their motion never shifts the graphite.
	var airborne := .0 if _down else HOVER
	var lift := .0 if _down else .00048*sin(_clock)*_motion*(1.-_pressure)
	global_position = _tip + Vector3.UP*(airborne+lift)
	var breath := .013*sin(_clock-.26)*_motion*(1.-.64*_pressure)
	var yaw := clampf((-.324-_tip.x)*.95,-.22,.245)
	var twist := yaw - .187 + _incline.y*_motion + breath
	# As the point comes off the page the hand pivots around its lower
	# edge. Lift only while moving between places or clearing an obstacle.
	var moving:=smoothstep(.004,.048,_incline.length())*_motion
	var tilt:=_clearance+maxf(.0,.034-_incline.x)*moving
	global_basis = (Basis(Vector3.UP,twist)*Basis(Vector3.BACK,tilt)).scaled(Vector3.ONE*1.174)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# Keep the wrist comfortable above the desk through the entire survey.
	var joint := _sleeve.global_position
	var elbow := camera.global_position+camera.global_basis.x*.252+Vector3(.0,-.53,.057)
	elbow.y = maxf(.824,elbow.y)
	var tangent := global_basis.inverse()*(elbow-joint).normalized()
	var axis := _rest.z.lerp(tangent,.38).normalized()
	_sleeve.basis = Basis(Quaternion(_rest.z,axis))*_rest
	var forearm := _sleeve.global_basis.inverse()*(elbow-joint)-Vector3.BACK*.062
	var dir := forearm.normalized()
	var curve := _sleeve.global_basis.inverse()*Vector3(.019,.041,-.017)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",dir)
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",clampf(forearm.length()+.062,.317,1.16))
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("pressure",_pressure)
