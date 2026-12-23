extends "press.gd"
## Two independent pads on the tuning collar, one fingertip on the spring
## caps. The visible arm follows the same wheel angle as the receiver.
const WHEEL := 4
const TUNING := preload("res://desk/tuning.glb")
const SHADE := preload("res://desk/hand_shade.gdshader")
const AXLE := Vector3(0.017922014,-0.015553484,-0.027812192)
const RANGE := .182
# At the collar the hand stands on edge, the thumb over it and two fingers under it. The arm
# comes from the front, between the keyboard and the microphone, and leaves the dial in sight.
const LOW_WRIST := Vector3(.1384,.0535,.0118)
const LOW_ARM := Vector3(.840,.526,.133)
const LOW_ELBOW := Vector3(.1071,.0636,.5678)	# From the hand, ELBOW in skin_poses.py less AXLE.
var _pinch: Mesh
var _straight: Mesh

const BENDS := [
	Vector3(0.7127,0.898,-1.0436),
	Vector3(0.4827,0.7337,-1.2305),
	Vector3(0.0341,0.9778,-0.9053),
	Vector3(0.419,1.1305,-0.4512),
	Vector3(0.445,.74,-.74)]
# Centroids of the contact patch for each wrist rotation, in the radio plane,
# from tools/desk/skin_contact.py.
const PADS := [
	Vector3(-0.025032,0.000550,-0.009290),
	Vector3(-0.022708,0.008814,-0.008672),
	Vector3(-0.020952,0.013971,-0.009571),
	Vector3(-0.025371,-0.003769,-0.010573),
	Vector3.ZERO]
const STRIKE := [-0.012,0.012,0.0,-0.012]
const LAND := .061
const RELEASE := .118
const REST := .288

var target := -1
var age := .0
var _contact := Vector3.ZERO
var _start := Vector3.ZERO
var _orientation := Basis.IDENTITY
var _start_basis := Basis.IDENTITY
var _dial := Basis.IDENTITY
var _spin := .0
var _rub := .0
var _rest: Basis
var _seated:=false
var _unload:=.0
var _low:=.0	# How far the arm has gone over to the collar,
var _from:=.0	# and where it was when this reach began.
var _hop:=1.	# From one control to the next it goes over the microphone.
var _shade:=MeshInstance3D.new()	# Of the hand, on the dial
var _brass:Array[ShaderMaterial]=[]	# and on the cast wheel.


func _ready() -> void:
	super()
	_rest = _sleeve.basis
	_straight = _hand.mesh
	var bent := TUNING.instantiate()
	_pinch = bent.get_node("Grip").mesh
	bent.free()
	_sleeve.extra_cull_margin = .48
	var dial := QuadMesh.new()
	dial.size = Vector2(.0875,.0875)
	_shade.mesh = dial
	_shade.material_override = ShaderMaterial.new()
	_shade.material_override.shader = SHADE
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.top_level = true
	add_child(_shade)
	# Only a radio has a wheel. The rehearsal builds this hand without one.
	var wheel := get_parent().get("_mark") as MeshInstance3D
	for i in wheel.mesh.get_surface_count() if wheel!=null else 0:
		var finish := wheel.get_surface_override_material(i) as ShaderMaterial
		if finish!=null and finish.get_shader_parameter("iron"): _brass.append(finish)
	for finish in _brass+[_shade.material_override]:
		finish.set_shader_parameter("digits",Flesh.digits("pinch"))


func hide_finger() -> void:
	visible = false
	target = -1
	age = .0
	_cover(.0,global_transform)

## The hand keeps the light of the room from the dial and the brass under it.
func _cover(amount: float, dial: Transform3D) -> void:
	_shade.visible = amount>0.
	_shade.global_transform = dial
	_shade.material_override.set_shader_parameter("amount",amount)
	for finish in _brass+[_shade.material_override]:
		finish.set_shader_parameter("hand_space",_hand.global_transform.affine_inverse())
	for finish in _brass: finish.set_shader_parameter("clasp",amount)

func _shape(collar:bool)->void:
	var mesh:=_pinch if collar else _straight
	if _hand.mesh==mesh: return
	_hand.mesh=mesh
	_sleeve.position=LOW_WRIST if collar else WRIST
	_rest=_along(LOW_ARM if collar else ARM)
	for i in _hand.mesh.get_surface_count():
		var key: String = _hand.mesh.surface_get_material(i).resource_name
		_hand.set_surface_override_material(i,_materials[key])

func reach(id: int, mark: Basis) -> void:
	# A run of detents is a single manipulation. Hold the wheel and let
	# the spring slip under the fingers between one channel and the next.
	_seated=visible and target==WHEEL and id==WHEEL and (_seated or age>=LAND) and age<=RELEASE
	age=.0
	if _seated: return
	if visible:
		_start=global_position
		_start_basis=global_basis
		_unload=_materials.Palm.get_shader_parameter("force")
	else:
		_unload=.0
		_shape(id==WHEEL)
		_low=float(id==WHEEL)
	_hop=1. if visible else 1.-_low
	_from=_low
	target=id
	_dial = mark
	_spin = .0
	_rub = .0
	var a: Vector3 = BENDS[id]
	_orientation = Basis(Vector3.UP,a.x)*Basis(Vector3.BACK,a.y)*Basis(Vector3.RIGHT,a.z)

func advance(delta: float, axes: Basis, center: Vector3, keys: Array[MeshInstance3D],
		mark: Basis, drag: bool) -> void:
	if target<0: return
	age += delta
	if drag and target==WHEEL:
		age = minf(age,RELEASE)
	elif age>=REST:
		hide_finger()
		return
	var down := 1. if _seated else smoothstep(.0,LAND,age)
	var up := smoothstep(RELEASE,REST,age)
	var force := down*(1.-up)
	var wrist_turn := Basis.IDENTITY
	if target==WHEEL:
		var twist := Vector3.UP.signed_angle_to(mark*(_dial.inverse()*Vector3.UP),axes.z)
		_dial = mark
		_spin = clampf(_spin+twist*.282,-RANGE,RANGE)
		# The spring can drive the dial through three detents on a wrap.
		# Allow slip under the pad instead of snapping the wrist through it.
		_rub = move_toward(_rub,_spin,delta*4.52)
		wrist_turn = Basis(Vector3.BACK,(-0.04+_rub)*force)
		_contact = center-axes.z*.0005+axes*wrist_turn*AXLE
	else:
		_contact = keys[target].global_position+axes*Vector3(STRIKE[target],.008,.0112)
	var base := axes*wrist_turn*Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)*_orientation
	var pos:Vector3 = _contact-axes*PADS[target]
	_low = lerpf(_from,float(target==WHEEL),down)
	# Off the collar it goes straight back, the fingers are still round it, and
	# high enough that they pass over the edge of the keyboard.
	var idle := center+axes*(Vector3(.088,.041,.34) if target==WHEEL else Vector3(.256,.134,.318))
	if not visible:
		_start = idle
		_start_basis = base
	var dest := _start.lerp(pos,down).lerp(idle,up)
	var arc := 4.*force*(1.-force)*(_hop if down<1. else 1.-_low)
	dest += axes*Vector3(.0,.128*arc,.032*arc)
	var basis_at_cap := _start_basis.slerp(base,down)
	# Unload the key before closing around the wheel. Changing the pose
	# at the bottom of the stroke would put the thumb into the mic stem.
	if down>=.41: _shape(target==WHEEL)
	var pinching:=_hand.mesh==_pinch
	var load_at_pad:=maxf(force,_unload*(1.-smoothstep(.0,.31,down)))
	var finger:=.0 if pinching else 1.-load_at_pad-2.98
	place(dest,basis_at_cap,.0,finger,.0 if pinching else load_at_pad)
	var joint := _sleeve.global_position
	var elbow := (center+axes*Vector3(.464,0.12,.618)).lerp(dest+axes*LOW_ELBOW,_low)
	var tangent := global_basis.inverse()*(elbow-joint).normalized()
	var axis := _rest.z.lerp(tangent,.62).normalized()
	_sleeve.basis = Basis(Quaternion(_rest.z,axis))*_rest
	_wrist(_rest.z)
	for key in ["Palm","Nail"]: _materials[key].set_shader_parameter("held",smoothstep(.985,1.,force) if pinching else 1.)
	_cover(smoothstep(.0,.6,force) if pinching else .0,Transform3D(axes,center-axes.z*.0133))
	var forearm := _sleeve.global_basis.inverse()*(elbow-joint)-Vector3.BACK*.062
	var dir := forearm.normalized()
	var curve := _sleeve.global_basis.inverse()*Vector3(.012,.022,.018)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",dir)
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",clampf(forearm.length()+.062,.317,1.16))
