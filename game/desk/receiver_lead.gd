extends MeshInstance3D
## A reusable indexed tube. Only plug positions change once the receiver leaves its cradle.

const LEAD := preload("res://desk/receiver_lead.gdshader")
const PATHS := preload("res://desk/lead_paths.png")
const SIDES := 8

var material := ShaderMaterial.new()
var _rim := Vector3.ZERO

func _init(jack: Vector3, side: float, align: Basis) -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3.,-.25,-3.),Vector3(6.,3.,6.))
	material.shader = LEAD
	material.set_shader_parameter("jack", jack)
	material.set_shader_parameter("red",side>0.)
	material.set_shader_parameter("path_table",PATHS)
	material.set_shader_parameter("align",align)
	material.set_shader_parameter("return_pin",jack+align*Vector3(-.044,.058,-.135 if side>0. else -.115))
	material.set_shader_parameter("tint", Color("821711" if side > 0 else "c4ab82"))
	material_override = material
	mesh = _tube(63 if side>0. else 44)

func stretch(plug: Vector3, rim: Vector3, strain: Vector3, screen_left: Vector3, lift: float) -> void:
	if _rim!=rim:
		_rim = rim
		material.set_shader_parameter("rim",rim)
	material.set_shader_parameter("plug", plug)
	material.set_shader_parameter("outlet", strain.normalized())
	material.set_shader_parameter("left",screen_left.normalized())
	material.set_shader_parameter("lift",lift)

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
