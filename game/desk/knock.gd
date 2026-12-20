extends "res://desk/hand.gd"
## A private tap on the station door. The outside answers without a player hand.

const PLATE := preload("res://world/entry_contact.gd")
const Shade := preload("res://desk/contact_shade.gd")
# Forward pad of the middle finger after the skin and wrist deformations.
const CONTACT := Vector3(-0.0063230,-0.0181980,-0.0359350)
const FACING := Basis(Vector3.UP,PI)
const BEAT := .224
var _shadow: Shade
var _at := BEAT
var _camera: Camera3D
var _target := Vector3.ZERO
var _sway := .72
var _breath := .0

func _ready() -> void:
	super._ready()
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("knocking",true)

	# This small contact patch follows the moving brass diaphragm.
	var disk := QuadMesh.new()
	disk.size = Vector2(.117,.089)
	_shadow = Shade.new(disk,[.0,.36,.69,1.],[.73,.54,.13,.0])
	add_child(_shadow)
	_shadow.top_level = true
	_shadow.global_basis = FACING*Basis(Vector3.BACK,-.68)

func enter(camera: Camera3D, center: Vector3, sway: float) -> void:
	_camera = camera
	_target = (PLATE.CENTER if center==Vector3.ZERO else center)+Vector3(-.015,-.010,.0)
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
	offset.x += .009*(1.-sway)*return_phase
	offset.y += .0014*sin(_breath)*return_phase*sway
	# Follow the plate spring during contact. The knuckles separate on the
	# rebound, giving a fast impact and softer return before the next tap.
	var stroke := PLATE.offset(_at)
	_shadow.global_position = _target+Vector3(.009-.011*distance,.004-.009*distance,stroke-.00041)
	_shadow.fade(1.-smoothstep(.0,.79,distance))
	offset.z -= stroke
	global_transform = Transform3D(base,_target+FACING*offset-base*CONTACT)
	var joint := _sleeve.global_position
	var elbow := _camera.to_global(Vector3(.314,-.49,.082))
	var tangent := ((elbow-joint).normalized()+global_basis.z*.87+global_basis.x*.35).normalized()
	var rest_axis := Basis(Vector3.UP,.419)
	var dir_local := _rig.global_basis.inverse()*tangent
	_sleeve.basis = Basis(Quaternion(rest_axis.z,dir_local))*rest_axis
	var axis := _sleeve.global_basis.inverse()*(elbow-joint)-Vector3.BACK*.062
	var curve := _sleeve.global_basis.inverse()*_camera.global_basis*Vector3(.016,-.057,.025)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",axis.normalized())
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",axis.length()+.062)
