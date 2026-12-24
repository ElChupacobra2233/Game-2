extends MeshInstance3D
## Wet soles on the landing, from the steps to the mat. All of them go in. Nobody
## speaks of them, and nothing asks for them.

const STEPS := [Vector3(.10,10.03,.05),Vector3(-.10,9.70,-.09),Vector3(.09,9.35,.03),Vector3(-.08,9.02,-.05),Vector3(.075,8.71,.08)]	# x, z, turned
const LONG := .285
const WIDE := .115

func _init() -> void:
	name = "Prints"
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS.size():
		var at: Vector3 = STEPS[i]
		var turn := Basis(Vector3.UP,at.z)
		var side := 1. if i%2==0 else -1.	# The right foot has its big toe on the left.
		for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			tool.set_uv(Vector2((corner.x-.5)*side,corner.y-.5))
			tool.set_color(Color(float(i)/8.,0.,0.))
			tool.add_vertex(Vector3(at.x,-.0425,at.y)+turn*Vector3((corner.x-.5)*WIDE*1.3,0.,(corner.y-.5)*LONG*1.2))
	mesh = tool.commit()
	var wet := ShaderMaterial.new()
	wet.shader = load("res://town/yard/prints.gdshader")
	wet.set_shader_parameter("weather",load("res://storm/weather.png"))
	wet.render_priority = 1
	material_override = wet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
