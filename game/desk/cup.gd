extends MeshInstance3D
## Only the two shift timestamps matter. Loading a save never resets the heat.
const VAPOR := preload("res://desk/coffee.gdshader")
const WARM := 45.
const COOL := 468.
const SECOND := Vector3(1.067,.7605,.039)
const PLUME := Vector3(.238,.232,.274)

var rim := Vector3.ZERO
var _cup: MeshInstance3D
var _home := Vector3.ZERO
var _second := false
var _heat := -1.
var _phase := 0.
var _lit := false
var _wind := Vector2.ZERO
var _mist := ShaderMaterial.new()
var brew := ShaderMaterial.new()

func _init() -> void:
	brew.shader = preload("res://desk/brew.gdshader")

func equip(cup: MeshInstance3D) -> void:
	_cup = cup
	_home = cup.position
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = PLUME
	mesh = box
	_mist.shader = VAPOR
	_mist.set_shader_parameter("bounds",PLUME*.5)
	material_override = _mist
	# A little contact darkening where the clay foot sits on the laminate.
	var shade := MeshInstance3D.new()
	_cup.add_child(shade)
	var patch := PlaneMesh.new()
	patch.size = Vector2(.171,.171)
	shade.mesh = patch
	shade.position.y = .00035
	shade.cast_shadow = SHADOW_CASTING_SETTING_OFF
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([.0,.39,.55,1.])
	gradient.colors = PackedColorArray([Color(0.,0.,0.,.68),Color(0.,0.,0.,.61),Color(0.,0.,0.,.26),Color(0.,0.,0.,.0)])
	var map := GradientTexture2D.new()
	map.gradient = gradient
	map.width = 64
	map.height = 64
	map.fill = GradientTexture2D.FILL_RADIAL
	map.fill_from = Vector2(.5,.5)
	map.fill_to = Vector2(1.,.5)
	var contact := StandardMaterial3D.new()
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.albedo_texture = map
	shade.material_override = contact
	_place()

func _place() -> void:
	_wind = Vector2.ZERO
	_cup.position = SECOND if _second else _home
	_cup.rotation.y = -2.69 if _second else .0
	position = _cup.position+Vector3(0.,.094+PLUME.y*.5,.046)
	# Include the handle in a soft exclusion radius for a side pickup.
	rim = _cup.position+_cup.basis*Vector3(.019,.115,.006)

func clear_by(point: Vector3, reach: float) -> float:
	if point.x < .67 or point.y > 1.05:
		return 0.
	var distance := Vector2(point.x-rim.x,point.z-rim.z).length()
	return maxf(.0,rim.y+reach-point.y)*(1.-smoothstep(.089+reach,.171+reach,distance))

func sync(now: float, seen: Dictionary, afterimage: bool, lit: bool) -> void:
	var moved := seen.has("double") or afterimage
	if moved!=_second:
		_second = moved
		_place()
	var age := now-float(seen.get("double",now)) if moved else now
	var amount := 1.-smoothstep(WARM,COOL,age)
	if not is_equal_approx(_heat,amount):
		_heat = amount
		visible = _heat>.01
		_mist.set_shader_parameter("heat",_heat)
	if _lit!=lit:
		_lit = lit
		_mist.set_shader_parameter("light",1. if lit else .38)
		brew.set_shader_parameter("light",1. if lit else .35)

func drift(delta: float, fan: MeshInstance3D, speed: float) -> void:
	if not visible and speed==.0 and _wind.length_squared()<.0001:
		return
	var delta_xz := Vector2(position.x-fan.position.x,_cup.position.z-fan.position.z).normalized()
	var facing := Vector2(fan.basis.z.x,fan.basis.z.z)
	var strength := speed*smoothstep(.713,.996,delta_xz.dot(facing))
	var draft := strength*facing
	_wind = _wind.lerp(draft,1.-exp(-4.7*delta))
	_phase += delta
	brew.set_shader_parameter("wind",_wind)
	brew.set_shader_parameter("phase",_phase)
	if visible:
		_mist.set_shader_parameter("wind",_wind)
		_mist.set_shader_parameter("phase",_phase)
