extends Node3D
## The operator owns the right of way. The chair takes the impulse when the
## capsule brushes it. Nothing attached to the chair can block a ray or path.

const MODEL := preload("res://world/task_chair.glb")
const PARK := Vector2(-.448,1.683)
const HOME := Vector2(0.,1.06)
const CLEARANCE := .594
const MIN_EDGE := Vector2(-3.006,.902)
const MAX_EDGE := Vector2(2.966,2.868)
const VISITOR := Vector2(-2.055,2.626)
const MIN_GAP := .702
const RECEIVER_EDGE := Vector2(-2.944,2.004)
const RECEIVER_GAP := .404
const CART := Vector2(-1.256,2.716)
const CART_GAP := .764
const IDLE_YAW := -.365
const FAR := Vector2(12.,12.)
# A chair cannot fit between the fixed visitor and the west receiver.
# Follow the common tangent of the two clearance circles. Treating them
# separately wedges the caster between the cabinet and the visitor.
var _west_normal := Vector2.from_angle((VISITOR-RECEIVER_EDGE).angle()+
	acos((MIN_GAP-RECEIVER_GAP)/VISITOR.distance_to(RECEIVER_EDGE)))
var _vinyl := ShaderMaterial.new()
var wool := ShaderMaterial.new()
var _lap: Node3D
var _seat: Node3D
var _back: Node3D
var _casters: Array[Node3D] = []
var _loose := PARK
var _speed := Vector2.ZERO
var _body := FAR
var _last_body := FAR
var _yaw := IDLE_YAW
var _spin := 0.
var _blend := .0
var _target := .0
var _pressure := .0
var _heading := .0
var _lit := false
var _initialized := false
var _title := false
var _memory := {}
var _recording := false
var _start_yokes := PackedFloat32Array()

func _ready() -> void:
	name="OperatorChair"
	var unit: Node3D=MODEL.instantiate()
	add_child(unit)
	_vinyl.shader=preload("res://world/task_chair.gdshader")
	_vinyl.set_shader_parameter("vinyl",preload("res://world/finishes/vinyl.png"))
	for part: MeshInstance3D in unit.find_children("*","MeshInstance3D",true,false):
		part.material_override=_vinyl
	_seat=unit.get_node("Seat")
	_back=unit.get_node("Back")
	var wheel: Node3D=unit.get_node("Caster")
	for i in 5:
		var spoke := wheel
		if i:
			spoke=wheel.duplicate()
			unit.add_child(spoke)
		var a := TAU*i/5.+.17
		spoke.position=Vector3(sin(a),0.,cos(a))*.287
		spoke.rotation.y=1.28+a*.084
		_casters.append(spoke)
		_start_yokes.append(spoke.rotation.y)
	_lap=preload("res://world/lap.glb").instantiate()
	add_child(_lap)
	wool.shader=preload("res://world/lap.gdshader")
	wool.set_shader_parameter("patina",preload("res://world/finishes/grain.png"))
	wool.set_shader_parameter("fibers",preload("res://desk/hand_fibers.png"))
	for part: MeshInstance3D in _lap.find_children("*","MeshInstance3D",true,false):
		part.layers=4
		part.material_override=wool
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sync({},true)

func sync(state: Dictionary, restored: bool) -> void:
	var point: Vector3=state.get("operator_position",Vector3(FAR.x,0.,FAR.y))
	_body=Vector2(point.x,point.z)
	_target=clampf(float(state.get("seat_blend",0.)),0.,1.)
	# A glance moves the head first. On a full turn the swivel follows,
	# keeping the operator's lap below the lens as the hall comes into view.
	var angle:=float(state.get("operator_heading",0.))
	_heading=wrapf(angle-.63*sin(angle),-PI,PI)
	# The replacement's own chair carries the folded slicker.
	visible=not state.get("double",false)
	_lap.visible=visible and state.get("lap_allowed",false) and _target>.99
	var lit:bool=state.get("power",true) and state.get("lights",true)
	if lit!=_lit:
		_lit=lit
		_vinyl.set_shader_parameter("lit",lit)
	if _lap.visible:
		var lamp:bool=state.get("power",true) and state.get("lamp",true)
		if wool.get_shader_parameter("lit")!=lit: wool.set_shader_parameter("lit",lit)
		if wool.get_shader_parameter("lamp")!=lamp: wool.set_shader_parameter("lamp",lamp)
	var was_title := _title
	_title=state.get("title",false)
	if restored or _title!=was_title or not _initialized:
		_speed=Vector2.ZERO
		_spin=0.
		_loose=PARK
		_yaw=IDLE_YAW
		_last_body=_body
		_blend=_target
		_pressure=smoothstep(.37,.976,_target)
		_restore_swivel(state)
		if _blend<.016: _settle()
		_place(.0)
		_initialized=true

# A physical gesture can start on a chair that has rolled clear of the
# operator. Restore its pose in the same frame as the borrowed gesture.
func _restore_swivel(state: Dictionary) -> void:
	_recording=not _title and state.has("director_memory") and state.has("operator_position")
	_memory=state.director_memory if _recording else {}
	for i in _casters.size():
		_casters[i].rotation.y=_start_yokes[i]
	var saved:Variant=_memory.get("swivel")
	if not saved is Dictionary: return
	var pose:Variant=saved.get("pose")
	var drift:Variant=saved.get("drift")
	var wheels:Variant=saved.get("wheels")
	if not pose is Vector3 or not pose.is_finite(): return
	if not drift is Vector3 or not drift.is_finite(): return
	if not wheels is PackedFloat32Array or wheels.size()!=_casters.size(): return
	for angle in wheels:
		if not is_finite(angle): return
	var at:=Vector2(pose.x,pose.z)
	if _margin(at)<-.0001: return
	for i in _casters.size(): _casters[i].rotation.y=wheels[i]
	if _blend>=.016: return
	_loose=at
	_yaw=wrapf(pose.y,-PI,PI)
	_speed=Vector2(drift.x,drift.z).limit_length(2.47)
	_spin=clampf(drift.y,-2.8,2.8)

func _remember_swivel() -> void:
	if not _recording: return
	var wheels:=PackedFloat32Array()
	for wheel in _casters: wheels.append(wheel.rotation.y)
	_memory.swivel={"pose":Vector3(_loose.x,_yaw,_loose.y),
		"drift":Vector3(_speed.x,_spin,_speed.y),"wheels":wheels}

func _settle() -> void:
	# Preserve free motion in a clear aisle. A collision can make the
	# shortest push point through the cart or the back wall. Find the
	# nearest valid tangent instead of sliding after the load screen.
	if _loose.distance_to(_body)>=CLEARANCE-.0001: return
	_speed=Vector2.ZERO
	_spin=.0
	var start:=_loose
	_yield_to_operator(Vector2.ZERO)
	if _loose.distance_to(_body)>=CLEARANCE-.0001 and _margin(_loose)>=-.0001: return
	var closest:=INF
	for radius in [CLEARANCE+.001,CLEARANCE+.21,CLEARANCE+.54]:
		for i in 72:
			var point: Vector2=_body+Vector2.from_angle(TAU*i/72.)*radius
			var distance:=point.distance_squared_to(start)
			if distance<closest and _margin(point)>=.0:
				_loose=point
				closest=distance
		if closest<INF: return
	_loose=PARK

func advance(delta: float) -> void:
	if delta<=0. or not _initialized or not visible:
		return
	# Tolerate a caller that jumps straight from occupied to free. A
	# continuous blend from the camera can move the chair more slowly.
	var dt := minf(delta,.16)
	var travel := ((_body-_last_body)/dt).limit_length(2.8)
	var end := _body
	_last_body=end
	if _target==_blend and is_equal_approx(_pressure,_blend) and _speed==Vector2.ZERO and is_zero_approx(_spin):
		if _blend==0. and _loose.distance_squared_to(_body)>.354:
			return
		if _blend==1. and absf(angle_difference(_seat.rotation.y,_heading))<.0001:
			return
	var steps := ceili(dt*75.)
	var h := dt/steps
	for k in steps:
		_blend=move_toward(_blend,_target,3.55*h)
		if _blend>.975:
			_loose=PARK
			_yaw=IDLE_YAW
			_speed=Vector2.ZERO
			_spin=0.
		elif _blend<.025:
			var previous:=_loose
			_body=end-travel*h*(steps-1-k)
			_loose+=_speed*h
			_yaw=wrapf(_yaw+_spin*h,-PI,PI)
			_speed=_speed.move_toward(Vector2.ZERO,(.69+2.55*_speed.length())*h)
			_spin=move_toward(_spin,0.,(.524+3.*absf(_spin))*h)
			_yield_to_operator(travel,h)
			_loose=previous+(_loose-previous).limit_length(3.15*h)
		_pressure=move_toward(_pressure,smoothstep(.37,.976,_blend),6.3*h)
	_body=end
	_place(dt)

func _west_margin(at: Vector2) -> float:
	if at.x>VISITOR.x-MIN_GAP*_west_normal.x:
		return INF
	return (VISITOR-at).dot(_west_normal)-MIN_GAP

func _margin(at: Vector2) -> float:
	var low := at-MIN_EDGE
	var high := MAX_EDGE-at
	var furniture:=minf(at.distance_to(VISITOR)-MIN_GAP,at.distance_to(CART)-CART_GAP)
	return minf(minf(minf(low.x,low.y),minf(high.x,high.y)),minf(furniture,_west_margin(at)))

func _yield_to_operator(travel: Vector2, dt:=0.) -> void:
	var offset := _loose-_body
	var d := offset.length()
	if d<CLEARANCE+.075:
		var n := offset.normalized() if d>.0001 else Vector2.LEFT
		var flow := maxf(0.,n.dot(travel))
		# On a square hit let the trailing wheels run around the nearest
		# free side before the operator can pin them against another chair.
		if flow>.08 and _margin(_loose+n*minf(flow*.32,.5))<.032:
			var tangent:=n.orthogonal()
			var left:=_margin(_loose+.38*tangent+.04*n)
			var right:=_margin(_loose-.38*tangent+.04*n)
			var current:=_speed.dot(tangent)
			var around:=1. if left+.31*current>=right else -1.
			var wanted:=around*minf(2.16,flow*1.43)
			_speed+=tangent*(move_toward(current,wanted,dt*13.)-current)
		if d<CLEARANCE:
			var impulse := maxf(0.,flow*1.04-_speed.dot(n))
			_loose+=n*(CLEARANCE-d)
			_speed=(_speed+impulse*n).limit_length(2.47)
			var torque := clampf(n.cross(travel),-.94,.94)
			if absf(torque)<.32:
				torque=.32 if torque>=0. else -.32
			_spin=clampf(_spin+impulse*torque,-2.8,2.8)
	var bounded := _loose.clamp(MIN_EDGE,MAX_EDGE)
	if bounded.x!=_loose.x:
		_speed.x*=-.11
	if bounded.y!=_loose.y:
		_speed.y*=-.11
	_loose=bounded
	_skirt(CART,CART_GAP)
	_skirt(VISITOR,MIN_GAP)
	var excess := _west_margin(_loose)
	if excess<0.:
		_loose+=_west_normal*excess
		_speed=_speed.slide(_west_normal)

func _skirt(point: Vector2, gap: float) -> void:
	var away := _loose-point
	if away.length_squared()<gap*gap:
		var n := away.normalized() if not away.is_zero_approx() else Vector2.RIGHT
		var limit := (MAX_EDGE.y-point.y)/gap
		if n.y>limit:
			n=Vector2((1. if n.x>=0. else -1.)*sqrt(1.-limit*limit),limit)
		_loose=point+gap*n
		_speed=_speed.slide(n)

func _place(dt: float) -> void:
	var q := smoothstep(0.,1.,_blend)
	var at := _loose.lerp(HOME,q)
	at.y+=.113*sin(q*PI)
	var displacement := at-Vector2(position.x,position.z)
	position=Vector3(at.x,0.,at.y)
	if dt>0. and displacement.length_squared()>.00000001:
		var turn := atan2(-displacement.x,-displacement.y)
		var sweep := minf(18.*dt,displacement.length()*35.)
		for spoke in _casters:
			spoke.rotation.y=rotate_toward(spoke.rotation.y,turn,sweep)
	var yaw := lerp_angle(_yaw,_heading,q)
	_lap.rotation.y=yaw
	var pivot := Basis(Vector3.UP,yaw)
	var settle := Vector3(0.,-.025*_pressure,0.)
	_seat.transform=Transform3D(pivot,settle)
	var hinge := Vector3(0.,.401,.255)
	var recoil := Basis(Vector3.RIGHT,.028*_pressure)
	_back.transform=Transform3D(pivot*recoil,settle+pivot*(hinge-recoil*hinge))
	_vinyl.set_shader_parameter("pressure",_pressure)
	_remember_swivel()
