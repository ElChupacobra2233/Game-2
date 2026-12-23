extends "res://desk/hand.gd"
## A private tap on the station door. The outside answers without a player hand.

const PLATE := preload("res://world/entry_contact.gd")
const SHADE := preload("res://desk/hand_shade.gdshader")
const FIST := preload("res://desk/skin_fist.glb")
# The same skin and cloth in the light of the south hall.
const SKIN := preload("res://desk/skin_knock.gdshader")
const SLEEVE := preload("res://desk/skin_knock_sleeve.gdshader")
# The middle knuckle of the fist, from tools/desk/skin_contact.py.
const CONTACT := Vector3(-0.015826313,-0.002707059,-0.046153165)
const FACING := Basis(Vector3.UP,PI)
const ASIDE := Vector3(-.016,-.010,.0)	# From the middle of the disc, below its legend.
const BEAT := .224
var _shadow := MeshInstance3D.new()
var _at := BEAT
var _camera: Camera3D
var _target := Vector3.ZERO
var _sway := .72
var _breath := .0
var _hall: Object

func _ready() -> void:
	super._ready()
	_shape(FIST,"fist")
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("knocking",true)

	# The shade of the fist lies on the brass diaphragm and moves with it.
	var disc := QuadMesh.new()
	disc.size = Vector2(.143,.143)
	var shade := ShaderMaterial.new()
	shade.shader = SHADE
	shade.set_shader_parameter("digits",_digits)
	# Half of the light there comes from the lantern on the other wall.
	shade.set_shader_parameter("lamp",Vector3(.792,1.700,6.600))
	shade.set_shader_parameter("share",.45)
	# The print on the brass is drawn late, the shade has to follow it.
	shade.render_priority = 1
	_shadow.mesh = disc
	_shadow.material_override = shade
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_shadow.top_level = true
	_shadow.global_basis = FACING
	_borrow()

## The station lends the light of its hall. On a bench the hand keeps the room's.
func _borrow() -> void:
	var hall: Object = PLATE.hall.get_ref() if PLATE.hall else null
	if hall==null or hall==_hall: return
	_hall = hall
	for key in _materials:
		_materials[key].shader = SKIN if key in ["Palm","Nail"] else SLEEVE
		hall.adopt(_materials[key])
	_hand.layers = hall.LAYER
	_sleeve.layers = hall.LAYER

func enter(camera: Camera3D, center: Vector3, sway: float) -> void:
	_borrow()
	_camera = camera
	_target = (PLATE.CENTER if center==Vector3.ZERO else center)+ASIDE
	_at = BEAT
	_breath = .0
	advance(.0,sway)

func tap() -> void:
	if _camera==null:
		return
	_at = .0
	advance(.0,_sway)

func leave() -> void:
	visible = false
	_shadow.visible = false
	_camera = null

func advance(delta: float, sway: float) -> void:
	if not is_instance_valid(_camera):
		leave()
		return
	_sway = sway
	visible = true
	_at = minf(BEAT,_at+delta)
	_breath = fmod(_breath+delta*2.,TAU)
	var return_phase := smoothstep(.012,.137,_at)
	var recoil := sin(smoothstep(.014,BEAT,_at)*PI)
	var distance := (return_phase+.37*recoil)*(.49+.51*sway)
	var turn := Basis(Vector3.BACK,-.717-.19*distance)*Basis(Vector3.RIGHT,.627+.24*distance)*Basis(Vector3.UP,.065)
	var base := FACING*turn
	var offset := Vector3(.042,-.014,.056)*distance
	# Keep the last letter clear even at minimum motion.
	offset.x += .0125*(1.-sway)*return_phase
	offset.y += .0014*sin(_breath)*return_phase*sway
	# Follow the plate spring during contact. The knuckles separate on the
	# rebound, giving a fast impact and softer return before the next tap.
	var stroke := PLATE.offset(_at)
	offset.z -= stroke
	global_transform = Transform3D(base,_target+FACING*offset-base*CONTACT)
	_shadow.visible = true
	_shadow.global_position = _target-ASIDE+Vector3(.0,.0,stroke-.00041)
	_shadow.material_override.set_shader_parameter("hand_space",_rig.global_transform.affine_inverse())
	var joint := _rig.to_global(WRIST)
	var elbow := _camera.to_global(Vector3(.314,-.49,.082))
	var tangent := ((elbow-joint).normalized()+global_basis.z*.87+global_basis.x*.35).normalized()
	var rest_axis := Basis(Vector3.UP,.419)
	var dir_local := _rig.global_basis.inverse()*tangent
	_set_cuff(Basis(Quaternion(rest_axis.z,dir_local))*rest_axis)
	var axis := _sleeve.global_basis.inverse()*(elbow-_sleeve.global_position)-Vector3.BACK*.062
	var curve := _sleeve.global_basis.inverse()*_camera.global_basis*Vector3(.016,-.057,.025)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",axis.normalized())
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",axis.length()+.062)
