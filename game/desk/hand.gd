extends Node3D
## Bind the wrist to each handset and aim the sleeve below the view while reaching.
const CUP := preload("res://desk/cup.gd")
const MODEL := preload("res://desk/grip.glb")
const SURFACE := preload("res://desk/grip.gdshader")
const UNIFORM := preload("res://desk/pencil/writing.gdshader")
const POROSITY := preload("res://desk/pores.png")
const SKIN := preload("res://desk/pencil/surface.png")
const FIBERS := preload("res://desk/hand_fibers.png")
const CREASES := preload("res://desk/creases.png")
const DERMIS := preload("res://desk/pencil/dermis.png")
const WRIST := Vector3(.029,.033,.069)
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool"]
const HOLD_ROLL := Vector2(-2.793,-2.725)
var offset := Vector3.ZERO
var tilt := 0.
var _pressure := 0.
var _phase := 0.
var _stress := 0.
var _air := 1.
var _rig: Node3D
var _hand: MeshInstance3D
var _sleeve: MeshInstance3D
var _materials := {}

func _ready() -> void:
	visible = false
	_rig = MODEL.instantiate()
	add_child(_rig)
	_hand = _rig.get_node("Grip")
	# Keep fine joint silhouettes but avoid subpixel faces at the ear.
	_hand.lod_bias = 1.12
	_sleeve = _rig.get_node("Sleeve")
	_sleeve.position = WRIST
	_sleeve.lod_bias = 1.48
	_sleeve.custom_aabb = AABB(Vector3.ONE*-3.3,Vector3.ONE*6.6)
	_hand.custom_aabb = AABB(Vector3(-.073,-.044,-.074),Vector3(.143,.111,.202))
	for part in [_hand,_sleeve]:
		for i in part.mesh.get_surface_count():
			var key = part.mesh.surface_get_material(i).resource_name
			var mat := ShaderMaterial.new()
			mat.shader = SURFACE if part==_hand else UNIFORM
			if part==_hand:
				mat.set_shader_parameter("knuckle",CREASES)
				mat.set_shader_parameter("joint",WRIST)
			mat.set_shader_parameter("marbling",SKIN)
			mat.set_shader_parameter("fibers",FIBERS)
			mat.set_shader_parameter("dermis",DERMIS)
			mat.set_shader_parameter("cutis",POROSITY)
			mat.set_shader_parameter("part",PARTS.find(key))
			_materials[key] = mat
			part.set_surface_override_material(i,mat)

func fit(casting: float) -> void:
	# The fingers wrap further around the smaller beige set. Keep the
	# operator's hand, cuff and wrist the same physical size for both.
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("casting",casting)

func reset() -> void:
	_phase = .0
	_stress = .0
	_pressure = .0
	_air = 1.
	offset = Vector3.ZERO
	tilt = .0

func illuminate(lamp: bool, overhead: bool) -> void:
	for key in _materials:
		var material: ShaderMaterial = _materials[key]
		if key in ["Palm","Nail"]:
			material.set_shader_parameter("lamp",lamp)
			material.set_shader_parameter("ceiling",overhead)
		else:
			material.set_shader_parameter("lit",lamp or overhead)

func contact(finish: ShaderMaterial, amount: float) -> void:
	# Share the hand's origin with the moving hard shell. The left hand
	# mirrors its grip, while the two cabinets can face different walls.
	if amount>0.:
		finish.set_shader_parameter("hand_space",_rig.global_transform.affine_inverse())
	finish.set_shader_parameter("clasp",amount)

func breathe(delta: float, lift: float, motion: float, danger: float, quiet: bool) -> void:
	# A few millimetres of travel, with a small catch as the room goes quiet.
	_stress = lerpf(_stress,danger,1.-exp(-delta*(2.7 if danger>_stress else .78)))
	_air = move_toward(_air,.0 if quiet else 1.,delta*(3.3 if quiet else .94))
	_phase = fmod(_phase+delta*_air*(1.61+.66*_stress),TAU*8.)
	var scale_by := smoothstep(.64,.99,lift)*motion
	if scale_by<=0.:
		offset = Vector3.ZERO
		tilt = .0
		_pressure = .0
		return
	var breath := sin(_phase)+.18*sin(_phase*2.-.43)
	var pulse := .00033*_stress*_air*sin(_phase*5.)
	offset = Vector3(.0016*sin(.5*_phase+.32),.0036*breath+pulse,.0021*cos(_phase))*scale_by
	tilt = scale_by*(.0075*sin(_phase-.51)+.003*sin(_phase*.625))
	_pressure = scale_by*clampf(.21+.47*_stress+.17*(1.-_air)+.139*sin(_phase*.875+.36),0.,1.)

func _set_cuff(orientation: Basis) -> void:
	# Keep the first fold on the proximal side of the wrist even when
	# the elbow moves past the camera during an oblique reach.
	var neutral:=Basis(Vector3.UP,.419).z
	var angle:=neutral.angle_to(orientation.z)
	if angle>.82:
		var limited:=neutral.slerp(orientation.z,.82/angle)
		orientation=Basis(Quaternion(orientation.z,limited))*orientation
	_sleeve.basis = orientation
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("hem",orientation)

func _roll(phone: Dictionary) -> float:
	# The right hand turns inward to take the weight. The left leaves
	# its index clear to pull the telephone away for a call back.
	var side: float = phone.side
	var hold := HOLD_ROLL.x if side>0. else HOLD_ROLL.y
	return lerpf(-2.105 if side>0. else -1.09,hold-.067*_pressure,smoothstep(.045,.826,phone.lift))

static func _pose(phone: Dictionary, receiver: Transform3D, roll: float) -> Transform3D:
	var target := receiver*Transform3D(phone.axis,Vector3(0,.024,0))
	# With the speaker by the index finger, the plug trails below
	# both hands. Only the right hand approaches over the bridge.
	if phone.side>0.: target.basis*=Basis(Vector3.UP,PI)
	target.basis = target.basis.orthonormalized()*Basis(Vector3.RIGHT,roll)
	return target

static func _over_table(point: Vector3) -> float:
	return (1.-smoothstep(.579,.795,absf(point.z)))*(1.-smoothstep(1.38,1.56,absf(point.x)))

static func _support(pose: Transform3D, side: float) -> float:
	var wrist := pose*(WRIST*Vector3(side,1.,1.))
	return maxf(.0,.871-wrist.y)*_over_table(wrist)

func clear_by(phone: Dictionary, receiver: Transform3D) -> float:
	# A downward glance can put the elbow-side fold below the desk
	# while the plug still clears it. Lift hand and receiver together.
	return _support(_pose(phone,receiver,_roll(phone)),phone.side)

func grip(phone: Dictionary, camera: Camera3D, coffee: CUP) -> void:
	var contact: float = phone.reach
	visible = contact>0. and camera!=null
	if not visible:
		return
	var side: float = phone.side
	var roll := _roll(phone)
	var target := _pose(phone,phone.handset.global_transform,roll)
	var screen := get_viewport().get_visible_rect().size
	if contact<1.:
		var approach := smoothstep(0.,1.,contact)
		var start := camera.project_position(screen*Vector2(.5+side*.38,1.28),.437)
		# In the keypad lens the bottom of the screen can be below the
		# worktop. Start closer along an off-screen ray, above the keys.
		if absf(start.z)<.98 and absf(start.x)<1.52 and start.y<.88:
			var from := camera.global_position
			var height := lerpf(.932,.867,smoothstep(.19,.53,absf(start.z)))
			var near := camera.project_position(screen*Vector2(.5+side*.76,1.65),.437)
			var t := clampf((from.y-height)/maxf(.001,from.y-near.y),.26,1.)
			var support := (1.-smoothstep(.66,.98,absf(start.z)))*(1.-smoothstep(.81,.88,start.y))
			start = start.lerp(from.lerp(near,t),support*(1.-smoothstep(1.37,1.52,absf(start.x))))
		target.origin = start.lerp(target.origin,approach)+Vector3.UP*.063*sin(PI*approach)
		target.basis = Basis(camera.global_basis.z,-.29*side*(1.-approach))*target.basis
		target.origin.y += _support(target,side)
		target.origin.y += coffee.clear_by(target.origin,.137)
	global_transform = target
	_rig.scale = Vector3(side,1.,1.)
	var joint := _sleeve.global_position
	# Aim the proximal cuff toward the floor before the elbow takes over.
	var rest_axis := Basis(Vector3.UP,.419)
	var down := _rig.global_basis.inverse()*camera.global_basis*Vector3(.24*side,-.76,.20).normalized()
	# While reaching across the desk, support the forearm above its front
	# edge. Let the elbow drop close to the ribs as the hand comes back.
	var supported := _over_table(joint)*(1.-smoothstep(.92,1.15,joint.y))
	var carry := smoothstep(.18,.84,phone.lift)
	var returning := carry*(1.-supported)
	# Bring the elbow in for a sideways reach. Otherwise the forearm
	# hides the entire grasp until the receiver is past the lamp.
	var wrist := camera.to_local(joint)
	var tuck := smoothstep(.16,.35,side*wrist.x/maxf(.31,-wrist.z))*(1.-carry)
	var room := smoothstep(.68,1.02,absf(camera.global_position.z))
	var low := lerpf(-.229,-.53,returning)-.082*tuck*room
	var below := wrist.y-lerpf(.075,.14,returning)
	var elbow := camera.to_global(Vector3((.285-.181*tuck)*side,minf(low,below),.12))
	var desired := (_rig.global_basis.inverse()*(elbow-joint)).normalized()
	var tangent := rest_axis.z.lerp(down,.52).normalized()
	# Avoid folding the cuff back on itself if the operator turns during a release.
	tangent = tangent.lerp(desired,.54*(1.-smoothstep(-.85,.22,tangent.dot(desired)))).normalized()
	_set_cuff(Basis(Quaternion(rest_axis.z,tangent))*rest_axis)
	var axis := _sleeve.global_basis.inverse()*(elbow-joint)-Vector3.BACK*.062
	var dir := axis.normalized()
	var sag := camera.global_basis*Vector3((.012-.080*tuck)*side,lerpf(-.024,-.034,returning),.046)
	var curve := _sleeve.global_basis.inverse()*(sag + Vector3.UP*.026*supported)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("looseness",1.-smoothstep(.64,1.,contact))
		_materials[key].set_shader_parameter("pressure",_pressure)
		_materials[key].set_shader_parameter("roll",roll)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",dir)
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",clampf(axis.length()+.062,.33,3.15))
