extends SpotLight3D
## The flashlight in the operator's right hand. The renderer draws its shadows,
## torch.gdshaderinc draws its beam and the light that comes back from the wall
## it falls on. The hand follows the eyes a moment late and never holds still.

const Room := preload("res://world/room.gd")
const HAND := Vector3(.14,-.13,-.08)
## Radiance of white paper one metre away, in the knot of the beam.
const POWER := 16.
## light_specular while it throws shadows and while it does not. Shaders tell
## this lamp from every other by it.
const CASTS := .609375
const PLAIN := .640625
## The beam crosses the line of sight about this far away.
const MEET := 3.4
const LAG := .085
const TRAIL := .13			# Radians by which the hand may fall behind.
const REACH := 11.
const WARM := .09			# Seconds for the coil to come up.

var sway := 1.
var hand := HAND			# What she carries (town/held) shows it in her left one.
## Somebody else holds it, there and pointing this way (-z). Null is her own hand.
var elsewhere: Variant = null
var _aim := Quaternion.IDENTITY
var _held := false
var _heat := 0.
var _clock := 0.
var _patch := Vector4.ZERO
var _face := Vector4(0.,0.,1.,.1)
var _told := Vector4.INF

func _init() -> void:
	name = "Flashlight"
	position = hand
	spot_range = 14.
	# The shaders divide this fall-off out again and keep the shadow.
	spot_attenuation = 2.
	spot_angle = 48.
	spot_angle_attenuation = .12
	light_color = Color("ffdca8")
	light_energy = 3.
	shadow_bias = .12
	casts(true)
	add_to_group(Room.LIVE)
	visible = false

func casts(shadows: bool) -> void:
	shadow_enabled = shadows
	light_specular = CASTS if shadows else PLAIN

func _ready() -> void:
	# After the eyes have moved, before anything reads the globals.
	process_priority = 800
	visibility_changed.connect(_switched)
	_tell()

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("torch_at",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("torch_patch",Vector4.ZERO)

func _switched() -> void:
	_held = false
	_heat = 0.
	if not is_visible_in_tree(): _tell()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	_heat = move_toward(_heat,1.,delta/WARM)
	_follow(delta)
	_tell()

func _follow(delta: float) -> void:
	var eye: Node3D = get_parent()
	if not eye: return
	if elsewhere is Transform3D:
		global_transform = elsewhere
		_held = false
		return
	position = hand
	var want := (eye.global_basis*Basis.looking_at(Vector3(0.,0.,-MEET)-hand)).get_rotation_quaternion()
	if not _held:
		_held = true
		_aim = want
	_aim = _aim.slerp(want,1.-exp(-delta/LAG))
	var behind := _aim.angle_to(want)
	if behind>TRAIL: _aim = want.slerp(_aim,TRAIL/behind)
	# Pulse, breath and the weight of three cells.
	var shake := Vector2(sin(_clock*1.31)+.6*sin(_clock*2.17+1.),sin(_clock*1.03+2.)+.5*sin(_clock*2.63))*.0034*sway
	global_basis = Basis(_aim)*Basis.from_euler(Vector3(shake.y,shake.x,.12*sin(_clock*.37)*sway))

## Find the wall that the beam meets, for the light it sends back.
func _tell() -> void:
	var at := Vector4.ZERO
	if is_visible_in_tree():
		var from := global_position
		var along := -global_basis.z.normalized()
		at = Vector4(from.x,from.y,from.z,POWER*_heat*_heat)
		_find(from,along,at.w)
		var roll := global_basis.get_euler().z
		RenderingServer.global_shader_parameter_set("torch_along",Vector4(along.x,along.y,along.z,roll))
		RenderingServer.global_shader_parameter_set("torch_face",_face)
	else:
		_patch = Vector4.ZERO
	if at==Vector4.ZERO and _told==at: return
	_told = at
	RenderingServer.global_shader_parameter_set("torch_at",at)
	RenderingServer.global_shader_parameter_set("torch_patch",_patch)

func _find(from: Vector3, along: Vector3, power: float) -> void:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var depth := REACH
	var normal := -along
	if space:
		var query := PhysicsRayQueryParameters3D.create(from,from+along*REACH)
		var body := get_parent()
		while body and not body is CollisionObject3D: body = body.get_parent()
		if body: query.exclude = [body.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			depth = from.distance_to(hit.position)
			normal = hit.normal
	var middle := from+along*maxf(depth-.02,.05)
	# Half of the beam lies within eight degrees of its axis.
	var radius := .14*depth
	# Light gathered by the patch, times what old paint gives back.
	var flux := power*.075*.16*maxf(.25,-along.dot(normal))
	var mix_ := 1. if _patch.w<=0. else .35
	var old := Vector3(_patch.x,_patch.y,_patch.z).lerp(middle,mix_)
	var face := Vector3(_face.x,_face.y,_face.z).lerp(normal,mix_)
	face = face.normalized() if face.length_squared()>.01 else normal
	_patch = Vector4(old.x,old.y,old.z,flux)
	_face = Vector4(face.x,face.y,face.z,lerpf(_face.w,radius*radius+.01,mix_))
