extends MeshInstance3D
## A reusable indexed tube. Only plug positions change once the receiver leaves its cradle.

const LEAD := preload("res://desk/receiver_lead.gdshader")
const PATHS := preload("res://desk/lead_paths.png")
const SIDES := 10
const SHADE := preload("res://desk/lead_contact.gdshader")

var material := ShaderMaterial.new()
var shade := MeshInstance3D.new()
var _contact := ShaderMaterial.new()
var _ground := true
var _rim := Vector3.ZERO

static func head(red: bool) -> Vector3:
	return Vector3(-.1045,.0145,.142) if red else Vector3(-.094,.021,.046)

func _init(jack: Vector3, side: float, align: Basis) -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3.,-.25,-3.),Vector3(6.,3.,6.))
	material.shader = LEAD
	_contact.shader = SHADE
	shade.name = "ScarletContact" if side>0 else "IvoryContact"
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override = _contact
	shade.mesh = _ribbon()
	shade.custom_aabb = AABB(Vector3(-1.33,.75,-.53),Vector3(2.66,.063,1.06))
	var socket := head(side>0.)
	_shared("entry",socket)
	_shared("jack", jack)
	_shared("red",side>0.)
	_shared("path_table",PATHS)
	_shared("align",align)
	_shared("return_pin",jack+align*(Vector3(-.138,.079,-.069)-socket))
	material_override = material
	mesh = _tube(48 if side>0. else 44,side>0.)

func _notification(what: int) -> void:
	# The desk and monitor each place the shade on their own render layer.
	# Release any unclaimed ribbon if a preview does not use contact shadows.
	if what==NOTIFICATION_PREDELETE and is_instance_valid(shade) and shade.get_parent()==null:
		shade.free()

func _shared(key: StringName, data: Variant) -> void:
	material.set_shader_parameter(key,data)
	_contact.set_shader_parameter(key,data)

func on_hook() -> void:
	if not _ground:
		_ground = true
		_contact.set_shader_parameter("stowed",true)

func stretch(plug: Vector3, rim: Vector3, strain: Vector3, screen_left: Vector3, lift: float) -> void:
	if _ground:
		_ground = false
		_contact.set_shader_parameter("stowed",false)
	if _rim!=rim:
		_rim = rim
		_shared("rim",rim)
	_shared("plug", plug)
	_shared("outlet", strain.normalized())
	_shared("left",screen_left.normalized())
	_shared("lift",lift)

# A contact strip samples the very same centreline as the stretched lead.
# Its support is the oak surface. It fades under a lifted segment of coil.
func _ribbon() -> ArrayMesh:
	const ROWS := 256
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in ROWS+1:
		var t := float(i)/ROWS
		for edge in [-1.,1.]:
			xyz.append(Vector3(edge,0.,t))
			coords.append(Vector2(t,edge))
		if i<ROWS:
			var a := i*2
			triangles.append_array(PackedInt32Array([a,a+2,a+1,a+1,a+2,a+3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = triangles
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return strip

# Model the relaxed and extended winding once. The extended phone
# borrows turns from its shoulders as the middle of the spring stretches.
# The derivative travels with the phase so the outer normal stays radial.
static func _turn(t: float, lo: float, hi: float) -> Vector2:
	var u := clampf((t-lo)/(hi-lo),0.,1.)
	return Vector2(u*u*(3.-2.*u),6.*u*(1.-u)/(hi-lo))

static func _loaded(t: float, red: bool) -> Vector2:
	if not red:
		return Vector2(t,1.)*.719+_turn(t,.398,.845)*.281
	return (Vector2(t,1.)*.47+_turn(t,.42,.79)*.2385
			+_turn(t,.62,.803)*.1961+_turn(t,.0,.38)*.0954)

func _tube(turns: int, red: bool) -> ArrayMesh:
	var rings := turns*(20 if red else 16)
	material.set_shader_parameter("turns",float(turns))
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	var strain := PackedVector2Array()
	# Spend a few extra sections on the longest sweep. The sample
	# order is identical on both skins, with no remesh at runtime.
	var density := PackedFloat32Array()
	for i in rings+1:
		var t := float(i)/rings
		density.append(lerpf(t,_loaded(t,true).x,.404) if red else t)
	var low := 0
	for i in rings+1:
		var s := float(i)/rings
		while low<rings-1 and density[low+1]<s:
			low += 1
		var t := (low+inverse_lerp(density[low],density[low+1],s))/rings
		var extended := _loaded(t,red)
		for j in SIDES:
			strain.append(extended)
			var angle := TAU * j / SIDES
			coords.append(Vector2(t, angle))
			xyz.append(Vector3(.003*cos(angle),.003*sin(angle),t))
			if i == rings:
				continue
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			triangles.append_array(PackedInt32Array([a,a+SIDES,b,b,a+SIDES,b+SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = triangles
	arrays[Mesh.ARRAY_TEX_UV2] = strain
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return tube
