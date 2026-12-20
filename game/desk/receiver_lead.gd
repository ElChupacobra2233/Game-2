extends MeshInstance3D
## A reusable indexed tube. Only plug positions change once the receiver leaves its cradle.

const LEAD := preload("res://desk/receiver_lead.gdshader")
const RINGS := 22 * 10
const SIDES := 6

var material := ShaderMaterial.new()
var _rim := Vector3.ZERO

func _init(jack: Vector3, side: float) -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3.,-.25,-3.),Vector3(6.,3.,6.))
	material.shader = LEAD
	material.set_shader_parameter("jack", jack)
	material.set_shader_parameter("outward", side)
	material.set_shader_parameter("tint", Color("781c14" if side > 0 else "ad987c"))
	material_override = material
	mesh = _tube()

func stretch(plug: Vector3, rim: Vector3) -> void:
	if _rim!=rim:
		_rim = rim
		material.set_shader_parameter("rim",rim)
	material.set_shader_parameter("plug", plug)

func _tube() -> ArrayMesh:
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in RINGS + 1:
		for j in SIDES:
			var t := float(i) / RINGS
			var angle := TAU * j / SIDES
			coords.append(Vector2(t, angle))
			xyz.append(Vector3(.003*cos(angle),.003*sin(angle),t))
			if i == RINGS:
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
