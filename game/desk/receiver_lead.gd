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
	_shared("jack", jack)
	_shared("red",side>0.)
	_shared("path_table",PATHS)
	_shared("align",align)
	_shared("return_pin",jack+align*Vector3(-.044,.058,-.135 if side>0. else -.115))
	material_override = material
	mesh = _tube(63 if side>0. else 44)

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

func _tube(turns: int) -> ArrayMesh:
	var rings := turns*16
	material.set_shader_parameter("turns",float(turns))
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in rings + 1:
		for j in SIDES:
			var t := float(i) / rings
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
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return tube
