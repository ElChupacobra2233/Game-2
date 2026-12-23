extends Node3D
## Bind the wrist to each handset and aim the sleeve below the view while reaching.
const CUP := preload("res://desk/cup.gd")
const MODEL := preload("res://desk/grip.glb")
const SMALL := preload("res://desk/skin_beige.glb")
const SURFACE := preload("res://desk/grip.gdshader")
const UNIFORM := preload("res://desk/pencil/writing.gdshader")
const Flesh := preload("res://desk/skin.gd")
const FIBERS := preload("res://desk/hand_fibers.png")
const DERMIS := preload("res://desk/pencil/dermis.png")
const WRIST := Vector3(.0265,.0355,.0745)
const PARTS := ["Palm","Nail","Shirt","Cuff","Wool"]
# The neutral arm behind the hand.
const FOREARM := Basis(Vector3.UP,.419)
# How the right and the left hand lie on the handle, as a turn about it: over
# the set on its hook, and at the ear. The fingers go round the far side and the
# thumb stays on the near one.
const TAKE_ROLL := Vector2(.72,.32)
const HOLD_ROLL := Vector2(.45,-.45)
# Halfway to the ear the hand is this far tipped back. The wrist is then straight
# and the ear piece of the red set swings past below the sleeve.
const TIPPED := .35
# With the keypad in view the fingers would be out of the picture and the hand on
# the keys, so there it lies on the near side of the handle.
const KEYPAD_ROLL := -.20
# A hand on its way is turned over a little further, or the operator looks at the
# side of the thumb with all four fingers behind it.
const COME_ROLL := Vector2(.12,.42)
# On the way to the local set while the keypad is in view, from its lens.
const ROUND := [Vector3(.36,-.15,-.20),Vector3(.24,.055,-.386)]
# Where the elbow is, as the operator sees it: reaching out, holding the set,
# and reaching for the local set past the lens of the keypad.
const ELBOW := [Vector3(.32,-.37,.16),Vector3(.33,-.42,.08),Vector3(.52,-.40,-.06)]
var offset := Vector3.ZERO
var tilt := 0.
var _over := 0.
var _pressure := 0.
var _phase := 0.
var _stress := 0.
var _air := 1.
var _rig: Node3D
var _hand: MeshInstance3D
var _sleeve: MeshInstance3D
var _materials := {}
var _digits := Flesh.digits("red")

func _ready() -> void:
	visible = false
	_rig = MODEL.instantiate()
	add_child(_rig)
	_hand = _rig.get_node("Grip")
	_hand.lod_bias = 2.4
	_sleeve = _rig.get_node("Sleeve")
	_sleeve.position = WRIST
	_sleeve.lod_bias = 1.48
	_sleeve.custom_aabb = AABB(Vector3.ONE*-3.3,Vector3.ONE*6.6)
	_hand.custom_aabb = AABB(Vector3(-.073,-.044,-.074),Vector3(.143,.111,.202))
	for i in _hand.mesh.get_surface_count():
		var key: String = _hand.mesh.surface_get_material(i).resource_name
		var mat := Flesh.finish(SURFACE,key)
		mat.set_shader_parameter("joint",WRIST)
		mat.set_shader_parameter("arm",FOREARM.z)
		Flesh.hinge(mat,"red")
		_materials[key] = mat
		_hand.set_surface_override_material(i,mat)
	for i in _sleeve.mesh.get_surface_count():
		var key: String = _sleeve.mesh.surface_get_material(i).resource_name
		var mat := ShaderMaterial.new()
		mat.shader = UNIFORM
		mat.set_shader_parameter("fibers",FIBERS)
		mat.set_shader_parameter("dermis",DERMIS)
		mat.set_shader_parameter("part",PARTS.find(key))
		_materials[key] = mat
		_sleeve.set_surface_override_material(i,mat)

## The same hand in another pose. Its finishes stay.
func _shape(model: PackedScene, pose: String) -> void:
	_hand.mesh = Flesh.shape(model)
	for i in _hand.mesh.get_surface_count():
		var key: String = _hand.mesh.surface_get_material(i).resource_name
		_hand.set_surface_override_material(i,_materials[key])
		Flesh.hinge(_materials[key],pose)
	_digits = Flesh.digits(pose)

func fit(casting: float) -> void:
	# The fingers wrap further around the smaller beige set. Keep the
	# operator's hand, cuff and wrist the same physical size for both.
	if casting<.9: _shape(SMALL,"beige")
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("casting",casting)

func reset() -> void:
	_phase = .0
	_stress = .0
	_pressure = .0
	_air = 1.
	offset = Vector3.ZERO
	tilt = .0

func contact(finish: ShaderMaterial, amount: float) -> void:
	# Share the hand's origin with the moving hard shell. The left hand
	# mirrors its grip, while the two cabinets can face different walls.
	if amount>0.:
		finish.set_shader_parameter("hand_space",_rig.global_transform.affine_inverse())
		finish.set_shader_parameter("digits",_digits)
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
	var neutral := FOREARM.z
	var angle:=neutral.angle_to(orientation.z)
	if angle>.82:
		var limited:=neutral.slerp(orientation.z,.82/angle)
		orientation=Basis(Quaternion(orientation.z,limited))*orientation
	_sleeve.basis = orientation
	# The heel of a bent hand pushes the cuff up the arm.
	_sleeve.position = WRIST+neutral*.0095*smoothstep(.45,.82,angle)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("hem",orientation)
		_materials[key].set_shader_parameter("joint",_sleeve.position)

## How the hand lies on the handle, that far on its way from the hook to the ear.
func _lie(phone: Dictionary, way: float) -> Basis:
	if phone.side<0.:
		return Basis(Vector3.RIGHT,lerpf(lerpf(TAKE_ROLL.y,KEYPAD_ROLL,_over),HOLD_ROLL.y-.067*_pressure,way))
	# The red set lies with its plug towards the left hand and hangs from the
	# ear by the other end. It changes ends under the open hand, which lies
	# squarely on it halfway.
	var roll := lerpf(TAKE_ROLL.x,HOLD_ROLL.x+.067*_pressure,way)*(1.-sin(PI*way))
	return Basis(Vector3.RIGHT,roll)*Basis(Vector3.UP,PI*way)

## What turns evenly from one pose to the other. Only the red hand tips against it.
func _steady(phone: Dictionary, way: float) -> Basis:
	return _lie(phone,way)*Basis(Vector3.RIGHT,-TIPPED*sin(PI*way)*maxf(0.,phone.side))

## The next pose of a receiver between its hook and the ear. The hand leads and
## the casting follows. On the way up the forearm turns the thumb over the top
## and on the way down back again, even where the other way round is shorter:
## that one would take the elbow through the operator.
func bring(phone: Dictionary, receiver: Basis, end: Basis, before: float, up: bool) -> Basis:
	var axis: Basis = phone.axis
	var sense := 1. if up else -1.
	var left := 1.-before if up else before
	var share := clampf(sense*(phone.way-before)/maxf(left,.000001),0.,1.)
	var hand := (receiver*axis).orthonormalized()*_steady(phone,before)
	var goal := (end*axis).orthonormalized()*_steady(phone,1. if up else 0.)
	if left>=1.: phone.about = hand*(FOREARM.z*Vector3(phone.side,1.,1.))*-phone.side
	var turn := (goal*hand.inverse()).get_rotation_quaternion()
	if turn.w<0.: turn = -turn
	var angle := turn.get_angle()
	if angle>.01:
		# Keep turning the same way when the operator looks round meanwhile.
		var about := turn.get_axis().normalized()*sense
		if about.dot(phone.about)<0. and TAU-angle<TAU*left:
			about = -about
			angle = TAU-angle
		phone.about = about
		hand = Basis(about*sense,angle*share)*hand
	else:
		hand = hand.slerp(goal,share)
	return (hand*_steady(phone,phone.way).inverse()*axis.inverse()).orthonormalized().scaled(Vector3.ONE*phone.casting)

func _pose(phone: Dictionary, receiver: Transform3D) -> Transform3D:
	var target := receiver*Transform3D(phone.axis,Vector3(0,.024,0))
	target.basis = target.basis.orthonormalized()*_lie(phone,phone.way)
	return target

static func _over_table(point: Vector3) -> float:
	return (1.-smoothstep(.579,.795,absf(point.z)))*(1.-smoothstep(1.38,1.56,absf(point.x)))

static func _support(pose: Transform3D, side: float) -> float:
	var wrist := pose*(WRIST*Vector3(side,1.,1.))
	return maxf(.0,.871-wrist.y)*_over_table(wrist)

func clear_by(phone: Dictionary, receiver: Transform3D) -> float:
	# A downward glance can put the elbow-side fold below the desk
	# while the plug still clears it. Lift hand and receiver together.
	return _support(_pose(phone,receiver),phone.side)

func grip(phone: Dictionary, camera: Camera3D, coffee: CUP) -> void:
	var contact: float = phone.reach
	visible = contact>0. and camera!=null
	if not visible:
		return
	var side: float = phone.side
	# The keypad has a lens of its own, a forearm's width above the telephone.
	var over := 1.-smoothstep(.45,.62,camera.global_position.distance_to(phone.body.global_position))
	_over = over
	var target := _pose(phone,phone.handset.global_transform)
	# How the hand lies on the handle, and how far that is from holding it.
	var lie: Basis = (phone.handset.global_basis*phone.axis).orthonormalized().inverse()*target.basis
	var slack := .85*absf(lie.x.z)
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
		var path := start.lerp(target.origin,approach)+Vector3.UP*.063*sin(PI*approach)
		var turned := -.29*side*(1.-approach)
		# There the hand keeps low, comes round the outer edge of the picture
		# and turns over the handset last.
		if over>0.:
			var low := camera.to_global(ROUND[0]*Vector3(side,1.,1.))
			var by := camera.to_global(ROUND[1]*Vector3(side,1.,1.))
			path = path.lerp(low.lerp(by,approach).lerp(by.lerp(target.origin,approach),approach),over)
			turned = lerpf(turned,-1.25*side*(1.-approach),over)
		target.basis = target.basis*Basis(Vector3.RIGHT,(COME_ROLL.x if side>0. else COME_ROLL.y)*(1.-approach)*(1.-over))
		target.origin = path
		target.basis = Basis(camera.global_basis.z,turned)*target.basis
		target.origin.y += _support(target,side)
		target.origin.y += coffee.clear_by(target.origin,.137)
	global_transform = target
	_rig.scale = Vector3(side,1.,1.)
	var joint := _rig.to_global(WRIST)
	# While reaching across the desk, support the forearm above its front
	# edge. Let the elbow drop close to the ribs as the hand comes back.
	var supported := _over_table(joint)*(1.-smoothstep(.92,1.15,joint.y))
	var carry := smoothstep(.18,.84,phone.lift)
	var returning := carry*(1.-supported)
	# The forearm comes in at the lower corner on the hand's own side and the
	# hand goes on in its line, clear of the set that it takes.
	var wrist := camera.to_local(joint)
	var at: Vector3 = ELBOW[0].lerp(ELBOW[1],returning)
	at.y = minf(at.y,wrist.y-lerpf(.075,.14,returning))
	var elbow := camera.to_global(at.lerp(ELBOW[2],over)*Vector3(side,1.,1.))
	var desired := (_rig.global_basis.inverse()*(elbow-joint)).normalized()
	_set_cuff(Basis(Quaternion(FOREARM.z,FOREARM.z.slerp(desired,.6)))*FOREARM)
	var axis := _sleeve.global_basis.inverse()*(elbow-_sleeve.global_position)-Vector3.BACK*.062
	var dir := axis.normalized()
	var sag := camera.global_basis*Vector3(.012*side,lerpf(-.024,-.034,returning),.046)
	var curve := _sleeve.global_basis.inverse()*(sag + Vector3.UP*.026*supported)
	for key in ["Palm","Nail"]:
		_materials[key].set_shader_parameter("looseness",1.-smoothstep(.64,1.,contact))
		_materials[key].set_shader_parameter("pressure",_pressure)
		_materials[key].set_shader_parameter("lie",lie)
		_materials[key].set_shader_parameter("slack",slack)
	for key in ["Shirt","Cuff","Wool"]:
		_materials[key].set_shader_parameter("direction",dir)
		_materials[key].set_shader_parameter("elbow",curve)
		_materials[key].set_shader_parameter("reach",clampf(axis.length()+.062,.33,3.15))
